# Compatibility

## Frames

GeoZL makes no compatibility promise before 1.0. A release may change a codec
layout, and its readers may refuse frames that earlier releases wrote.

Released CTids are never reassigned to another codec. An incompatible codec
layout receives a new CTid, unless it replaces the old layout in place before
1.0, as recorded below. Encoders may produce different bytes without breaking
compatibility, and older readers may not understand codecs introduced later.

CTids `0x72D708` through `0x72D70B`, `0x72D70E`, `0x72D70F`, `0x72D711` and
`0x72D780` are retired and reserved. Current readers reject frames using them,
except `0x72D70F` and `0x72D711`, which they read until GeoZL 1.0, as
[Codecs removed](#codecs-removed) explains.

The golden corpus in `bindings/python/test/golden` holds one frame per wire
layout the current readers decode. `tools/write_golden.py` writes them with the
current code and keeps the ones marked `"legacy": true`, which an earlier
release wrote. CI decodes the corpus on x86-64 and arm64, and the R, Julia and
WASM tests decode the same frames.

Every codec with an encoder is covered in each header form and storage mode it
writes. A retired codec keeps its frames as long as its decoder. Any other
layout that is removed loses its frame with it.

### Changing the wire format of an existing codec

Adding a codec is covered by [adding a codec](adding-a-codec.md). Changing one
that already ships needs these steps:

1. Regenerate the golden corpus with `tools/write_golden.py`, so it holds one
   frame per wire layout the changed readers decode.
2. Confirm an older reader **refuses** the new frame rather than misreading it.
3. Decide whether the change needs a new CTid or only widens which flag values
   are legal, and record the reasoning here rather than only in the changelog.
4. Say which direction of compatibility survives, in the changelog entry.
5. Count what redundancy the frame loses. A flag that was implied by another
   field used to make a bit flip detectable; once both values are legal it is
   not, and the only thing left is the frame checksum.

### Layouts changed in place

`wavelet`, CTid `0x72D784`, takes int16 samples too. In GeoZL 0.39.0 it took only
uint16. The codec header of an int16 frame ends with four more bytes, which say
what sample has no data and where the type ends, as
`core/src/codecs/wavelet/spec.md` describes. A uint16 frame where 0 has no data does
not have them, and its layout is still the one of 0.39.0. That is every uint16 frame
of a chain. Only the nodes `geozl_node_wavelet` and `geozl.lossy.Wavelet` can name
another sample in uint16, and then the four bytes are there too.

So the frames without them survive in both directions, and GeoZL 0.39.0 refuses the
others on the CPU, on the GPU and in the browser, because there the header has to end
with the last group. No reader takes one for the other, which is why the CTid
stays. A header is still refused when a byte is missing or left over, and also when
the four bytes say what their absence says.

`planar_zigzag_pfor`, CTid `0x72D710`, changed its payload layout in place. It
keeps its CTid, its name and its 17-byte codec header. Each plane is now cut
into bands of 16 rows and each band into strips of 1024 columns, the prediction
restarts at every band and strip, each PFOR block is a two-dimensional tile of a
band, and the three header bytes of every block come first, as
`core/src/codecs/planar_zigzag_pfor/spec.md` describes.
The earlier layout packed Zigzag planar residuals in raster order into
256-sample blocks. Frames written with it no longer decode, apart from the
small case below, and no reader keeps a decoder for them.

It kept its CTid because GeoZL is still in development and no frames of the
old layout need to survive, so a second CTid, a legacy decoder and a second
codec name would cost more than they protect. The golden corpus holds only the
new layout.

Neither direction of compatibility survives, and both readers find a decoder
under the same CTid, so only their payload checks and the frame checksums tell
the layouts apart. Readers on either side refuse nearly every frame of the
other layout, because the block headers at the front throw off the walk
through the payload. A frame that fits in one block and has exceptions parses
as valid in both layouts. It still decodes correctly when it is a single row,
but a frame of several rows decodes to wrong samples. The content checksum
catches that on a CPU, and a GPU, which never checks it, does not.

### Codecs removed

When GeoZL retires a codec that a release wrote, it deletes the encoder and
keeps the decoder in `core/src/legacy` until 1.0. Reading such a frame gives the
right samples and a warning. The tile must be compressed again before moving to
1.0. A codec that no release wrote is deleted with its decoder.

`planar_zigzag` (CTid `0x72D70F`, `7526159` in decimal) and `med_zigzag`
(CTid `0x72D711`, `7526161` in decimal) are there. They combined a predictor and
Zigzag. The guide of [`core/src/legacy`](../core/src/legacy/README.md) says
which releases and recipes wrote them, how to find their frames and how to
compress the tiles again.

In their place GeoZL now writes the predictor and OpenZL's Zigzag as two codecs.
GeoZL 0.19 through 0.38 use OpenZL 0.3 and read these frames. Readers on an earlier
OpenZL version refuse them.

## APIs

The C source API in `geozl/geozl.h` and `geozl/gpu.h`, the C ABI and the Python
API may change in any release before 1.0. Recompile C applications after an
update. See [C API stability](c-api.md).

### From one codec for each satellite to groups

In GeoZL 0.39.0 a chain had one codec for each satellite product, with its groups
of bands inside the library. Now there is one codec, `Wavelet`, and the groups are
its argument. `EcL2A(rmse=20)` is written as before and gives the same frame, but it
is a function that returns the `Wavelet` of that product, and that is what a chain
prints and saves.

`Chain.from_list` still reads a chain that 0.39.0 saved with one of the four names.
GeoZL 0.39.0 cannot read a saved chain with `Wavelet`. It can read its frames, except
those of int16 samples. A chain with one of the four that Python pickled does not load
either, so save chains with `to_list`.

| GeoZL 0.39.0 | Now |
| --- | --- |
| `geozl.EcL2A`, a class with an `rmse` | a function that returns a `geozl.Wavelet` with its `groups` |
| `geozl.lossy.Group(planes, rmse)` | `geozl.Group(bands, rmse)` |
| `geozl.lossy.Wavelet(width, planes, groups)` | the same with `"uint16"` at the end |
| `GEOZL_CODEC_EC_L1C` and the other three kinds of C | `GEOZL_CODEC_WAVELET` with its groups, which `geozl_2d_product_c` writes by name |
| `geozl_node_wavelet(c, width, planes, groups, numGroups)` | the same with `GEOZL_DT_U16, 0` at the end |

### From recipes to chains

GeoZL 0.38 named a graph with text and built it from the first tile. A chain lists
codecs as objects, with those of OpenZL in `geozl.openzl`, and the same one serves tiles
of different shapes. The wire format stays the same.

Replace each recipe word with its codec in the same order. For example,
`"planar>zigzag>pfor"` becomes
`geozl.chain(geozl.Planar(), geozl.openzl.Zigzag(), geozl.Pfor())`.
The names are the same in R, as in `openzl$Zigzag()`, and in Julia, as in
`GeoZL.OpenZL.Zigzag()`. Both count axes from 1, starting with the pixels of a
row. There, `axis=-2` is `axis = 2`. For a tile of bands, rows and columns,
`axis=0` is `axis = 3`.

| Word in GeoZL 0.38 | Codec |
| --- | --- |
| `id` | none |
| `planar` | `geozl.Planar()` |
| `med` | `geozl.Med()` |
| `average` | `geozl.Average()` |
| `wp_static` | `geozl.WpStatic()` |
| `delta_w` | `geozl.Delta()` |
| `delta_n` | `geozl.Delta(axis=-2)` |
| `delta_1d` | `geozl.openzl.DeltaInt()` |
| `tokenize` | `geozl.openzl.TokenizeNumeric(sort=True)` |
| `zigzag` | `geozl.openzl.Zigzag()` |
| `transpose` | `geozl.openzl.TransposeSplit()` |
| `entropy` | `geozl.openzl.Entropy()` |
| `zstd` | `geozl.openzl.Zstd()` |
| `field_lz` | `geozl.openzl.FieldLz()` |
| `pfor` | `geozl.Pfor()` |
| `lanes` | `geozl.Lanes()` |
| `categorical` | `geozl.Categorical()` |
| `sparse` | `geozl.Sparse()` |

The other arguments become codecs or come from the tile.

| GeoZL 0.38 | Now |
| --- | --- |
| `error=2` or `error="LINEAR:MAX_ERROR=2"` | `geozl.QuantLinear(2)` before the predictor |
| `error="1%"` or `error="LOG:MAX_ERROR=1%"` | `geozl.QuantLog("1%")` before the predictor |
| `error="SQRT:MAX_ERROR=1N,A=4,B=1"` | `geozl.QuantSqrt(1, a=4, b=1)` before the predictor |
| `error=noise.recipe(1)` | `geozl.QuantSqrt(1, a=noise.a, b=noise.b)` before the predictor |
| `nodata=-9999` | `geozl.Nodata(-9999)` at the front |
| `width=Y * X, planes=1` | `axis=0` in the predictor |
| `width=512` for a flat tile | `tile.reshape(-1, 512)` |
| `geozl.profile(tile, prior=None)` | `geozl.profile(tile, full=True)` |
| `geozl.profile(tile)[0]["graph"]` | `geozl.profile(tile)[0]["chain"]` |

Some results change too.

- A quantizer chooses a grid for each tile instead of keeping the one of the first
  tile. The same float can come back slightly different in two tiles, always within the
  bound. A tile with values outside the range of the first one is no longer refused.
- `QuantSqrt` without `a` and `b` fits the noise of every tile. Fit it once with
  `geozl.lossy.fit_noise` when the tiles are of one product.
- NaN under a quantizer comes back as NaN in every tile. An infinity is refused unless
  `Nodata` marks it.
- A lossless chain stores NaN like any other sample. `Nodata()` puts them in a mask,
  which GeoZL 0.38 did by itself.
- On a tile of four axes, such as `(time, band, row, column)`, `Planar()` stays inside
  each band. GeoZL 0.38 took only the first axis as planes, so the first row of a band
  looked at the last one of the band before.

In C, `geozl_2d_compress_c` takes the codecs as an array and replaces
`geozl_2d_graph_open_c` and the three calls that used its graph. In JavaScript the
chain is a list of objects, as in `{name: 'Planar', axis: -2}`.

### From NumPy to GpuArray

In GeoZL 0.38, `GpuDecoder.decompress` returned NumPy arrays on the host. Now it
returns `geozl.GpuArray`. CUDA, HIP and Metal samples stay on the card. Vulkan
samples come to host memory because PyTorch cannot read its buffers directly. On
Intel, `GpuDecoder(sycl_queue=queue)` shares the Vulkan memory with PyTorch.

When the samples stay on the card, all the arrays from one call must fit there.
GeoZL 0.38 needed room for one batch. If they do not fit, use fewer frames per
call. With CUDA and HIP the decoder uses the memory again once the arrays and
their tensors are gone. On Metal, `torch.from_dlpack` needs PyTorch 2.10 or
later. PyTorch 2.9 reads the wrong array without an error.

| GeoZL 0.38 | Now |
| --- | --- |
| `x` as a NumPy array | `x.numpy()` |
| `torch.from_numpy(x).to("cuda")` | `torch.from_dlpack(x)` |
| `x.reshape(shape)` | `torch.from_dlpack(x).reshape(shape)` or `x.numpy().reshape(shape)` |
| `geozl_gpu_download(gpu, memory, dst, ...)` | `geozl_gpu_download(gpu, memory, 0, dst, ...)` |

## OpenZL

GeoZL frames are OpenZL frames, so OpenZL container compatibility follows
OpenZL. The Python package supports OpenZL 0.3.x.

GeoZL writes OpenZL frame format 27, so its frames need a reader on OpenZL 0.3.
`lanes` and `planar_zigzag_lanes` call the kernels of the pinned OpenZL, so a change
to that bitstream would need another CTid here.
