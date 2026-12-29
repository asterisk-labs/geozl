import ctypes.util
import importlib.metadata as md
import os
from pathlib import Path

from cffi import FFI

# The kernels are the transform, one implementation shared with the C reader.
# Python calls them here, packs the codec header itself, and drives the graph
# through openzl.ext.
_CDEF = """
int delta_w_encode(void* dst, const void* src, size_t width, size_t nb_elts, size_t elt_width);
int delta_w_decode(void* dst, const void* src, size_t width, size_t nb_elts, size_t elt_width);
int delta_n_encode(void* dst, const void* src, size_t width, size_t nb_elts, size_t elt_width);
int delta_n_decode(void* dst, const void* src, size_t width, size_t nb_elts, size_t elt_width);
int planar_encode(void* dst, const void* src, size_t width, size_t nb_elts, size_t elt_width);
int planar_decode(void* dst, const void* src, size_t width, size_t nb_elts, size_t elt_width);
size_t planar_zigzag_pfor_bound(size_t nb_elts, size_t elt_width, size_t width, uint32_t planes);
int planar_zigzag_pfor_encode(void* dst, size_t dst_capacity, size_t* out_size, const void* src, size_t width, size_t nb_elts, size_t elt_width, uint32_t planes);
int planar_zigzag_pfor_decode(void* dst, size_t width, size_t nb_elts, size_t elt_width, uint32_t planes, const void* src, size_t src_size);
int med_encode(void* dst, const void* src, size_t width, size_t nb_elts, size_t elt_width);
int med_decode(void* dst, const void* src, size_t width, size_t nb_elts, size_t elt_width);
int planar_zigzag_decode(void* dst, const void* src, size_t width, size_t nb_elts, size_t elt_width);
int med_zigzag_decode(void* dst, const void* src, size_t width, size_t nb_elts, size_t elt_width);
int average_encode(void* dst, const void* src, size_t width, size_t nb_elts, size_t elt_width);
int average_decode(void* dst, const void* src, size_t width, size_t nb_elts, size_t elt_width);

int wp_static_train(int16_t coeffs[4], uint8_t* shift, const void* src, size_t width, size_t nb_elts, size_t elt_width);
int wp_static_encode(void* dst, const void* src, size_t width, size_t nb_elts, size_t elt_width, const int16_t coeffs[4], uint8_t shift);
int wp_static_decode(void* dst, const void* src, size_t width, size_t nb_elts, size_t elt_width, const int16_t coeffs[4], uint8_t shift);

size_t pfor_bound(size_t nb_elts, size_t elt_width);
int pfor_encode(void* dst, size_t dst_capacity, size_t* out_size, const void* src, size_t nb_elts, size_t elt_width);
int pfor_decode(void* dst, size_t nb_elts, size_t elt_width, const void* src, size_t src_size);

void deinterleave_split(void* out0, void* out1, const void* src, size_t nb_elts, size_t elt_width);
void deinterleave_join(void* dst, const void* in0, const void* in1, size_t nb_elts, size_t elt_width);

int nodata_find_nan(uint64_t* pattern, const void* src, size_t nb_elts, size_t elt_width);
void nodata_mark_nan(uint8_t* mask, const void* src, size_t nb_elts, size_t elt_width);
void nodata_mark_value(uint8_t* mask, const void* src, size_t nb_elts, size_t elt_width, uint64_t pattern);
void nodata_fill(void* dst, const void* src, const uint8_t* mask, size_t width, size_t nb_elts, size_t elt_width);
void nodata_restore(void* dst, const void* values, const uint8_t* mask, size_t nb_elts, size_t elt_width, uint64_t pattern);
int nodata_guard_values(uint64_t repl[3], int dtype, uint64_t pattern);
int nodata_mark_guarded(uint8_t* mask, const void* src, size_t nb_elts, int dtype, uint64_t pattern, double radius);
int nodata_restore_guarded(void* dst, const void* values, const uint8_t* mask, size_t nb_elts, size_t elt_width, uint64_t pattern, const uint64_t repl[3]);

// The three quantizers. Scan and resolve differ per curve.
typedef struct { double max_error; } quant_linear_spec;
typedef struct { double maxAbs; int anyNegative; } quant_linear_stats;
typedef struct { unsigned char flags; double step; } quant_linear_params;
int quant_linear_spec_refused(const quant_linear_spec* sp, char* err, size_t err_size);
int quant_linear_scan(const void* src, int dtype, size_t nb_elts, quant_linear_stats* out);
int quant_linear_resolve(const quant_linear_spec* sp, int dtype, const quant_linear_stats* sc, quant_linear_params* out, char* err, size_t err_size);
int quant_linear_encode(void* dst, const void* src, const quant_linear_params* p, int dtype, size_t nb_elts);
int quant_linear_decode(void* dst, const void* src, const quant_linear_params* p, int dtype, size_t nb_elts);

typedef struct { double rel_err; } quant_log_spec;
typedef struct { unsigned char flags; double step; } quant_log_params;
typedef struct { double minAbs; double maxAbs; int anyNegative; int anySubnormal; } quant_log_stats;
int quant_log_spec_refused(const quant_log_spec* sp, char* err, size_t err_size);
int quant_log_scan(const void* src, int dtype, size_t nb_elts, quant_log_stats* out);
int quant_log_resolve(const quant_log_spec* sp, int dtype, const quant_log_stats* sc, quant_log_params* out, char* err, size_t err_size);
int quant_log_encode(void* dst, const void* src, const quant_log_params* p, int dtype, size_t nb_elts);
int quant_log_decode(void* dst, const void* src, const quant_log_params* p, int dtype, size_t nb_elts);

typedef struct { double k; double a; double b; } quant_sqrt_spec;
typedef struct { unsigned char flags; double step; double offset; } quant_sqrt_params;
typedef struct { double lo; double hi; int anyNegative; int anyNonFinite; } quant_sqrt_stats;
typedef struct { double a; double b; int ok; int blocks; int bins; double range; double colin; double resid; } quant_sqrt_noise;
int quant_sqrt_spec_refused(const quant_sqrt_spec* sp, char* err, size_t err_size);
int quant_sqrt_scan(const void* src, int dtype, size_t nb_elts, quant_sqrt_stats* out);
int quant_sqrt_resolve(const quant_sqrt_spec* sp, int dtype, const quant_sqrt_stats* sc, quant_sqrt_params* out, char* err, size_t err_size);
int quant_sqrt_encode(void* dst, const void* src, const quant_sqrt_params* p, int dtype, size_t nb_elts);
int quant_sqrt_decode(void* dst, const void* src, const quant_sqrt_params* p, int dtype, size_t nb_elts);

// wavelet, a codec of its own for tensors of satellite bands
#define WAVELET_MAX_GROUPS 8
#define WAVELET_MAX_GROUP_PLANES 8
typedef struct { unsigned char numPlanes; unsigned char planes[WAVELET_MAX_GROUP_PLANES]; unsigned char predictedBy; double rmse; } wavelet_group;
int wavelet_groups_refused(const wavelet_group* groups, size_t numGroups, size_t planes, char* err, size_t errSize);
size_t wavelet_encode_bound(size_t N, size_t Y, size_t X);
int wavelet_encode(uint8_t* dst, size_t* size, uint8_t* header, size_t* headerSize, const uint16_t* src, size_t N, size_t Y, size_t X, int dtype, uint16_t nodata, const wavelet_group* groups, size_t numGroups);
int wavelet_open(size_t shape[3], size_t* scratch, const uint8_t* header, size_t headerSize, const uint8_t* src, size_t size);
int wavelet_decode(uint16_t* dst, const uint8_t* header, size_t headerSize, const uint8_t* src, size_t size, unsigned want, void* scratch);

typedef struct { double* mu; double* s2; size_t n; size_t cap; size_t stride; size_t seen; int failed; } quant_sqrt_accum;
void quant_sqrt_accum_init(quant_sqrt_accum* acc);
void quant_sqrt_accum_free(quant_sqrt_accum* acc);
int quant_sqrt_accum_push(quant_sqrt_accum* acc, const void* src, int dtype, size_t width, size_t height);
int quant_sqrt_accum_solve(const quant_sqrt_accum* acc, quant_sqrt_noise* out, char* err, size_t err_size);

size_t geozl_coeffs_size(const uint32_t* counts, size_t nb_vecs);
size_t geozl_coeffs_pack(void* dst, size_t dst_capacity, const int32_t* const* vecs, const uint32_t* counts, size_t nb_vecs, char* err, size_t err_size);
int geozl_coeffs_parse(const void* src, size_t src_size, int32_t* dst, size_t dst_values, uint32_t* counts, size_t max_vecs, size_t* out_vecs, size_t* out_values);

int geozl_2d_frame_dsize_c(const void* frame, size_t frame_size, size_t* out_size);
size_t geozl_2d_compress_bound_c(size_t src_size, size_t coeffs_size);
const char* geozl_legacy_notice(void);
int geozl_2d_decompress_c(const void* frame, size_t frame_size, void* dst, size_t dst_capacity, size_t* out_size, int verify, char* err_ctx, size_t err_ctx_size);
int geozl_2d_frame_coeffs_c(const void* frame, size_t frame_size, void* dst, size_t dst_capacity, size_t* out_size);

#define GEOZL_CHAIN_MAX 64
typedef struct { int kind; int axis; double error; double a; double b; uint64_t nodata; uint64_t divisor; int level; int sort; size_t numGroups; wavelet_group groups[WAVELET_MAX_GROUPS]; } geozl_codec;
int geozl_2d_chain_check_c(const geozl_codec* chain, size_t length, char* err_ctx, size_t err_ctx_size);
int geozl_2d_chain_on_gpu_c(const geozl_codec* chain, size_t length, int dtype);
size_t geozl_2d_candidate_c(size_t index, int full, int dtype, const size_t* shape, size_t ndim, geozl_codec* chain, size_t capacity);
int geozl_2d_product_c(const char* name, double rmse, geozl_codec* codec);
int geozl_2d_compress_c(const geozl_codec* chain, size_t length, int dtype, const size_t* shape, size_t ndim, const void* src, const void* coeffs, size_t coeffs_size, void* dst, size_t dst_capacity, size_t* out_size, char* err_ctx, size_t err_ctx_size);
int geozl_2d_bench_c(const geozl_codec* chain, size_t length, int dtype, const size_t* shape, size_t ndim, const void* src, size_t reps, int checksum, int verify, size_t* comp_size, double* enc_sec, double* dec_sec, char* err_ctx, size_t err_ctx_size);

typedef struct GeozlGpu GeozlGpu;
typedef struct GeozlGpuMemory GeozlGpuMemory;
typedef struct { const void* data; size_t size; size_t decodedBytes; } GeozlGpuFrame;
typedef struct { size_t frame; size_t source; size_t sourceRow; size_t sourceStep; size_t destination; size_t destinationRow; size_t destinationStep; uint32_t width; uint32_t rows; } GeozlGpuCopy;
typedef struct { void* memory; size_t offset; size_t bytes; void* stream; } GeozlGpuTarget;
int geozl_gpu_available(int deviceType);
GeozlGpu* geozl_gpu_create(int deviceType, int device, size_t threads, size_t maxDecodedBytes, int verifyChecksums, char* error, size_t errorCapacity);
void geozl_gpu_destroy(GeozlGpu* gpu);
int geozl_gpu_decode(GeozlGpu* gpu, const GeozlGpuFrame frames[], size_t frameCount, const GeozlGpuCopy copies[], size_t copyCount, size_t sampleBytes, size_t elementBytes, const GeozlGpuTarget* target, const uint8_t forceHost[], uint8_t status[], char* error, size_t errorCapacity);
int geozl_gpu_synchronize(GeozlGpu* gpu, char* error, size_t errorCapacity);
GeozlGpuMemory* geozl_gpu_alloc(GeozlGpu* gpu, size_t bytes, char* error, size_t errorCapacity);
int geozl_gpu_sycl_device(const void* queue, char* error, size_t errorCapacity);
GeozlGpuMemory* geozl_gpu_alloc_sycl(GeozlGpu* gpu, size_t bytes, const void* queue, void** pointer, char* error, size_t errorCapacity);
void* geozl_gpu_pointer(const GeozlGpuMemory* memory);
void geozl_gpu_free(GeozlGpuMemory* memory);
int geozl_gpu_download(GeozlGpu* gpu, const GeozlGpuMemory* memory, size_t offset, void* dst, size_t bytes, char* error, size_t errorCapacity);
void* geozl_gpu_dlpack(GeozlGpuMemory* memory, size_t offset, size_t count, uint8_t code, uint8_t bits, int versioned, char* error, size_t errorCapacity);
int geozl_gpu_idle(const GeozlGpuMemory* memory);
void* geozl_gpu_capsule_destructor(void* isValid, void* getPointer);

// What geozl_gpu_dlpack returns when versioned is 0.
typedef struct { int32_t device_type; int32_t device_id; } DLDevice;
typedef struct { uint8_t code; uint8_t bits; uint16_t lanes; } DLDataType;
typedef struct { void* data; DLDevice device; int32_t ndim; DLDataType dtype; int64_t* shape; int64_t* strides; uint64_t byte_offset; } DLTensor;
typedef struct DLManagedTensor { DLTensor dl_tensor; void* manager_ctx; void (*deleter)(struct DLManagedTensor* self); } DLManagedTensor;

unsigned geozl_simd_built(void);
unsigned geozl_simd_cpu(void);
int geozl_simd_active(void);
const char* geozl_simd_name(int path);
const char* geozl_version(void);
"""

ffi = FFI()
ffi.cdef(_CDEF)

_LIB_GLOBS = ("*.so", "*.so.*", "*.dylib", "*.dll")


def _bundled(match, reject=None):
    lib_dir = Path(__file__).parent / "_lib"
    for pattern in _LIB_GLOBS:
        for path in sorted(lib_dir.glob(pattern)):
            if match in path.name and (reject is None or reject not in path.name):
                return str(path)
    return None


def _bundled_lib():
    return _bundled("geozl_kernels")


def _pep440(version):
    base, _, pre = version.partition("-")
    phase, _, number = pre.partition(".")
    return base + {"alpha": "a", "beta": "b", "rc": "rc"}.get(phase, phase) + number


def _same_release(path, handle):
    try:
        package = md.version("geozl")
    except md.PackageNotFoundError:
        return handle  # not installed, nothing to compare
    try:
        built = ffi.string(handle.geozl_version()).decode()
    except AttributeError:
        built = "a release without geozl_version"
    if _pep440(built) != package:
        raise OSError(f"{path} is geozl {built} but the package is {package}, "
                      "rebuild or reinstall so both come from one release")
    return handle


def _load_lib():
    candidate = (os.environ.get("GEOZL_LIB") or _bundled_lib()
                 or ctypes.util.find_library("geozl_kernels"))
    if candidate is None:
        raise OSError("libgeozl_kernels not found, set GEOZL_LIB to its path")
    return _same_release(candidate, ffi.dlopen(candidate))


lib = _load_lib()


# The 2d entries live in libgeozl (links OpenZL), loaded lazily.
_lib_full = None


def _load_lib_full():
    global _lib_full
    if _lib_full is None:
        candidate = (os.environ.get("GEOZL_FULL_LIB")
                     or _bundled("geozl", reject="kernels")
                     or ctypes.util.find_library("geozl"))
        if candidate is None:
            raise OSError("libgeozl not found, set GEOZL_FULL_LIB to its path")
        _lib_full = _same_release(candidate, ffi.dlopen(candidate))
    return _lib_full


def _ptr(buf):
    return ffi.from_buffer(buf)
