#include "chain_graph.h"
#include "products.h"

#include "common/fail.h"
#include "common/half.h"
#include "geozl/dtype.h"
#include "geozl/geozl.h"

#include "openzl/codecs/zl_constant.h"
#include "openzl/codecs/zl_conversion.h"
#include "openzl/codecs/zl_entropy.h"
#include "openzl/codecs/zl_field_lz.h"
#include "openzl/codecs/zl_generic.h"
#include "openzl/codecs/zl_illegal.h"
#include "openzl/codecs/zl_sparse_num.h"
#include "openzl/codecs/zl_store.h"
#include "openzl/codecs/zl_tokenize.h"
#include "openzl/codecs/zl_transpose.h"
#include "openzl/codecs/zl_zigzag.h"
#include "openzl/codecs/zl_zstd.h"
#include "openzl/zl_graph_api.h"
#include "openzl/zl_input.h"

#include <math.h>
#include <string.h>

// Above this share of one value, Categorical takes field LZ. It was measured on
// synthetic class maps.
#define CATEGORICAL_LZ 0.95

// Above this share of one value, Sparse stores the runs of it.
#define SPARSE_DOMINANT 0.5

// Count the dominant value with Boyer-Moore followed by an exact pass.
static size_t dominant_count(const void *src, size_t n, size_t eltWidth) {
  const unsigned char *p = (const unsigned char *)src;
  uint64_t cand = 0;
  size_t votes = 0;
  for (size_t i = 0; i < n; ++i) {
    uint64_t v = 0;
    memcpy(&v, p + i * eltWidth, eltWidth);
    if (votes == 0) {
      cand = v;
      votes = 1;
    } else if (v == cand) {
      ++votes;
    } else {
      --votes;
    }
  }
  size_t hits = 0;
  for (size_t i = 0; i < n; ++i) {
    uint64_t v = 0;
    memcpy(&v, p + i * eltWidth, eltWidth);
    hits += (v == cand);
  }
  return hits;
}

// The same count for byte streams. Four histograms so consecutive equal bytes
// do not wait on each other's increment.
static size_t dominant_count_u8(const unsigned char *p, size_t n) {
  size_t h[4][256] = {{0}};
  size_t i = 0;
  for (; i + 4 <= n; i += 4) {
    h[0][p[i]]++;
    h[1][p[i + 1]]++;
    h[2][p[i + 2]]++;
    h[3][p[i + 3]]++;
  }
  for (; i < n; ++i)
    h[0][p[i]]++;
  size_t hits = 0;
  for (int s = 0; s < 256; ++s) {
    const size_t c = h[0][s] + h[1][s] + h[2][s] + h[3][s];
    hits = c > hits ? c : hits;
  }
  return hits;
}

// Select constant, field LZ or entropy by the dominant symbol's share.
static ZL_Report categorical_fg(ZL_Graph *g, ZL_Edge *inputs[],
                                size_t nbInputs) {
  (void)g;
  (void)nbInputs;
  const ZL_Input *in = ZL_Edge_getData(inputs[0]);
  const size_t n = ZL_Input_numElts(in);
  // ZL_GRAPH_CONSTANT refuses an empty stream, and an empty one has no dominant
  // symbol to measure.
  if (n == 0)
    return ZL_Edge_setDestination(inputs[0], ZL_GRAPH_ENTROPY);

  const size_t hits =
      dominant_count(ZL_Input_ptr(in), n, ZL_Input_eltWidth(in));
  ZL_GraphID dst = ZL_GRAPH_ENTROPY;
  if (hits == n)
    dst = ZL_GRAPH_CONSTANT;
  else if ((double)hits > CATEGORICAL_LZ * (double)n)
    dst = ZL_GRAPH_FIELD_LZ;
  return ZL_Edge_setDestination(inputs[0], dst);
}

// Select sparse_num for dominated streams.
static ZL_Report sparse_fg(ZL_Graph *g, ZL_Edge *inputs[], size_t nbInputs) {
  (void)nbInputs;
  const ZL_Input *in = ZL_Edge_getData(inputs[0]);
  const size_t n = ZL_Input_numElts(in);
  const size_t w = ZL_Input_eltWidth(in);
  const size_t hits = w == 1 ? dominant_count_u8(ZL_Input_ptr(in), n)
                             : dominant_count(ZL_Input_ptr(in), n, w);
  ZL_GraphID dst = w <= 2 ? ZL_GRAPH_ENTROPY : ZL_GRAPH_NUMERIC;
  if ((double)hits > SPARSE_DOMINANT * (double)n)
    dst = ZL_Graph_getCustomGraphs(g).graphids[0];
  return ZL_Edge_setDestination(inputs[0], dst);
}

static ZL_GraphID function_graph(ZL_Compressor *c, const char *name,
                                 ZL_FunctionGraphFn fn,
                                 const ZL_GraphID used[3]) {
  static const ZL_Type numeric = ZL_Type_numeric;
  const ZL_FunctionGraphDesc desc = {
      .name = name,
      .graph_f = fn,
      .inputTypeMasks = &numeric,
      .nbInputs = 1,
      .customGraphs = used,
      .nbCustomGraphs = 3,
  };
  return ZL_Compressor_registerFunctionGraph(c, &desc);
}

// A node and the graphs that take its outputs. Any of them can be illegal.
static ZL_GraphID node_graph2(ZL_Compressor *c, ZL_NodeID node,
                              ZL_GraphID first, ZL_GraphID second) {
  if (!ZL_NodeID_isValid(node) || !ZL_GraphID_isValid(first) ||
      !ZL_GraphID_isValid(second))
    return ZL_GRAPH_ILLEGAL;
  return ZL_Compressor_registerStaticGraph_fromNode(
      c, node, ZL_GRAPHLIST(first, second));
}

static ZL_GraphID node_graph(ZL_Compressor *c, ZL_NodeID node,
                             ZL_GraphID next) {
  if (!ZL_NodeID_isValid(node) || !ZL_GraphID_isValid(next))
    return ZL_GRAPH_ILLEGAL;
  return ZL_Compressor_registerStaticGraph_fromNode1o(c, node, next);
}

typedef struct {
  ZL_Compressor *c;
  const geozl_codec *chain;
  size_t length;
  const geozl_tile *tile;
  geozl_codec quant;         // the quantizer of the chain with its a and b
  geozl_quant_params params; // and its grid
  int nanHoles;              // the quantizer meets a NaN that no Nodata marks
  char *err;
  size_t errSize;
} builder;

// What a codec receives, samples of at most width bytes. Tokenize writes its
// indices in fewer when they fit. Transpose leaves plain bytes, which OpenZL
// tells apart from numbers of one byte.
typedef struct {
  size_t width;
  int bytes;
} stream;

static ZL_NodeID predictor_node(ZL_Compressor *c, int kind,
                                const geozl_axis *at) {
  switch (kind) {
  case GEOZL_CODEC_DELTA:
    return at->width == 1 ? geozl_node_delta_w(c, at->length)
                          : geozl_node_delta_n(c, at->width, at->planes);
  case GEOZL_CODEC_PLANAR:
    return geozl_node_planar(c, at->width, at->planes);
  case GEOZL_CODEC_MED:
    return geozl_node_med(c, at->width, at->planes);
  case GEOZL_CODEC_AVERAGE:
    return geozl_node_average(c, at->width, at->planes);
  default:
    return geozl_node_wp_static(c, at->width, at->planes);
  }
}

// The value of a sample from its low bits, without casts from unsigned to
// signed that C leaves to the compiler.
static double sample_value(int dtype, uint64_t bits) {
  const uint64_t sign = (uint64_t)1 << (8 * geozl_dtype_width(dtype) - 1);
  bits &= sign | (sign - 1);
  switch (dtype) {
  case GEOZL_DT_I8:
  case GEOZL_DT_I16:
  case GEOZL_DT_I32:
  case GEOZL_DT_I64:
    return (double)(bits & (sign - 1)) - ((bits & sign) ? (double)sign : 0.0);
  case GEOZL_DT_F16:
    return (double)geozl_half_to_float((uint16_t)bits);
  case GEOZL_DT_F32: {
    const uint32_t u = (uint32_t)bits;
    float f;
    memcpy(&f, &u, sizeof f);
    return (double)f;
  }
  case GEOZL_DT_F64: {
    double d;
    memcpy(&d, &bits, sizeof d);
    return d;
  }
  default:
    return (double)bits;
  }
}

static size_t row_length(const geozl_tile *tile) {
  return tile->ndim == 0 ? tile->numElts : tile->shape[tile->ndim - 1];
}

// Put a mask before rest, which takes the tile without its holes.
static ZL_GraphID mask_graph(const builder *b, geozl_nodata_mode mode,
                             uint64_t bits, double reach, ZL_GraphID rest) {
  const size_t row = row_length(b->tile);
  const ZL_NodeID node =
      geozl_node_nodata(b->c, row <= UINT32_MAX ? (uint32_t)row : 0, mode, bits,
                        b->tile->dtype, reach);
  return node_graph2(b->c, node, rest, ZL_GRAPH_COMPRESS_GENERIC);
}

static ZL_GraphID nodata_graph(const builder *b, ZL_GraphID rest) {
  // The decoder refuses an empty mask.
  if (geozl_chain_skips_nodata(b->chain) || b->tile->numElts == 0)
    return rest;
  const uint64_t bits = b->chain[0].nodata;
  const int next = b->chain[1].kind;
  const double hole = sample_value(b->tile->dtype, bits);
  const double reach = geozl_codec_is_quant(next)
                           ? geozl_quant_reach(&b->quant, hole)
                       : geozl_codec_is_ec(next) ? INFINITY
                                                 : 0.0;
  return mask_graph(b, isnan(hole) ? GEOZL_NODATA_NAN : GEOZL_NODATA_VALUE,
                    bits, reach, rest);
}

static ZL_GraphID quant_graph(const builder *b, ZL_GraphID rest) {
  const ZL_GraphID graph = node_graph(
      b->c, geozl_quant_node(b->c, &b->params, b->tile->dtype), rest);
  return b->nanHoles ? mask_graph(b, GEOZL_NODATA_NAN, 0, INFINITY, graph)
                     : graph;
}

// Entropy coding reads samples of 1 or 2 bytes.
static int too_wide(const builder *b, int kind, stream in) {
  return in.width > 2 &&
         geozl_fail(b->err, b->errSize,
                    "%s takes samples of 1 or 2 bytes, and these have %zu. Put "
                    "Transpose before it",
                    geozl_codec_name(kind), in.width);
}

// The graph of the chain from codec i on.
static ZL_GraphID build(const builder *b, size_t i, stream in) {
  ZL_Compressor *c = b->c;
  const geozl_codec *codec = &b->chain[i];
  if (in.bytes && codec->kind != GEOZL_CODEC_TRANSPOSE &&
      codec->kind != GEOZL_CODEC_ENTROPY && codec->kind != GEOZL_CODEC_ZSTD) {
    in.bytes = 0;
    return node_graph(c, ZL_NODE_CONVERT_SERIAL_TO_NUM8, build(b, i, in));
  }

  switch (codec->kind) {
  case GEOZL_CODEC_NODATA:
    return nodata_graph(b, build(b, i + 1, in));

  case GEOZL_CODEC_QUANT_LINEAR:
  case GEOZL_CODEC_QUANT_LOG:
  case GEOZL_CODEC_QUANT_SQRT:
    return quant_graph(b, build(b, i + 1, in));

  case GEOZL_CODEC_TOKENIZE: {
    in.width = in.width < 4 ? in.width : 4;
    const ZL_GraphID indices = build(b, i + 1, in);
    if (!ZL_GraphID_isValid(indices))
      return ZL_GRAPH_ILLEGAL;
    // The table is sorted by unsigned bit pattern. Close values of one sign get
    // close indices, not across zero.
    return ZL_Compressor_registerTokenizeGraph(c, ZL_Type_numeric, true,
                                               ZL_GRAPH_NUMERIC, indices);
  }

  case GEOZL_CODEC_DELTA:
  case GEOZL_CODEC_PLANAR:
  case GEOZL_CODEC_MED:
  case GEOZL_CODEC_AVERAGE:
  case GEOZL_CODEC_WP_STATIC: {
    geozl_axis at;
    if (geozl_axis_refused(codec, b->tile, &at, b->err, b->errSize))
      return ZL_GRAPH_ILLEGAL;
    // Planar, Zigzag and the ending are one codec when a GPU can decode it.
    if (codec->kind == GEOZL_CODEC_PLANAR && i + 3 == b->length &&
        codec[1].kind == GEOZL_CODEC_ZIGZAG) {
      if (codec[2].kind == GEOZL_CODEC_PFOR)
        return node_graph(c,
                          geozl_node_planar_zigzag_pfor(c, at.width, at.planes),
                          ZL_GRAPH_STORE);
      if (codec[2].kind == GEOZL_CODEC_LANES)
        return node_graph2(
            c, geozl_node_planar_zigzag_lanes(c, at.width, at.planes),
            ZL_GRAPH_ENTROPY, ZL_GRAPH_STORE);
    }
    return node_graph(c, predictor_node(c, codec->kind, &at),
                      build(b, i + 1, in));
  }

  case GEOZL_CODEC_ZIGZAG:
    return node_graph(c, ZL_NODE_ZIGZAG, build(b, i + 1, in));

  case GEOZL_CODEC_TRANSPOSE: {
    if (in.width == 1)
      return build(b, i + 1, in);
    const stream one = {.width = 1, .bytes = 1};
    const ZL_GraphID each = build(b, i + 1, one);
    if (!ZL_GraphID_isValid(each))
      return ZL_GRAPH_ILLEGAL;
    return node_graph(c, ZL_NODE_CONVERT_NUM_TO_STRUCT_LE,
                      ZL_Compressor_registerTransposeSplitGraph(c, each));
  }

  case GEOZL_CODEC_ENTROPY:
    return too_wide(b, codec->kind, in) ? ZL_GRAPH_ILLEGAL : ZL_GRAPH_ENTROPY;

  case GEOZL_CODEC_ZSTD:
    return in.bytes
               ? ZL_GRAPH_ZSTD
               : node_graph(c, ZL_NODE_CONVERT_NUM_TO_SERIAL, ZL_GRAPH_ZSTD);

  case GEOZL_CODEC_FIELD_LZ:
    return ZL_GRAPH_FIELD_LZ;

  case GEOZL_CODEC_CATEGORICAL: {
    if (too_wide(b, codec->kind, in))
      return ZL_GRAPH_ILLEGAL;
    const ZL_GraphID used[3] = {ZL_GRAPH_CONSTANT, ZL_GRAPH_FIELD_LZ,
                                ZL_GRAPH_ENTROPY};
    return function_graph(c, "geozl_categorical", categorical_fg, used);
  }

  case GEOZL_CODEC_SPARSE: {
    // Run lengths and literals use OpenZL's numeric graph.
    const ZL_GraphID used[3] = {node_graph2(c, ZL_NODE_SPARSE_NUM_AUTO,
                                            ZL_GRAPH_NUMERIC, ZL_GRAPH_NUMERIC),
                                ZL_GRAPH_ENTROPY, ZL_GRAPH_NUMERIC};
    if (!ZL_GraphID_isValid(used[0]))
      return ZL_GRAPH_ILLEGAL;
    return function_graph(c, "geozl_sparse", sparse_fg, used);
  }

  case GEOZL_CODEC_PFOR:
    return node_graph(c, geozl_node_pfor(c), ZL_GRAPH_STORE);

  case GEOZL_CODEC_LANES:
    return node_graph2(c, geozl_node_lanes(c), ZL_GRAPH_ENTROPY,
                       ZL_GRAPH_STORE);

  default:
    return geozl_product_graph(c, codec, b->tile, b->err, b->errSize);
  }
}

ZL_GraphID geozl_chain_graph(ZL_Compressor *c, const geozl_codec *chain,
                             size_t length, const geozl_tile *tile, char *err,
                             size_t errSize) {
  builder b = {.c = c,
               .chain = chain,
               .length = length,
               .tile = tile,
               .err = err,
               .errSize = errSize};
  const int marked = chain[0].kind == GEOZL_CODEC_NODATA;
  if (geozl_codec_is_quant(chain[marked].kind)) {
    const int nanMarked =
        marked && isnan(sample_value(tile->dtype, chain[0].nodata));
    const geozl_samples in = {.src = tile->src,
                              .numElts = tile->numElts,
                              .dtype = tile->dtype,
                              .skipValue = marked && !nanMarked,
                              .value = chain[0].nodata};
    geozl_range range;
    b.quant = chain[marked];
    if (geozl_quant_scan(&in, &range, err, errSize) != 0 ||
        geozl_quant_fit(&b.quant, &in, &range, row_length(tile), err,
                        errSize) != 0 ||
        geozl_quant_resolve(&b.quant, tile->dtype, &range, &b.params, err,
                            errSize) != 0)
      return ZL_GRAPH_ILLEGAL;
    b.nanHoles = range.anyNan && !nanMarked;
  }
  const stream samples = {.width = geozl_dtype_width(tile->dtype)};
  return build(&b, 0, samples);
}
