# GPU decode

GeoZL decodes lossless PFOR and PivCo graphs on CUDA, Metal and Vulkan.
`core/include/geozl/gpu.h` provides the batch API. PFOR handles 1- and 2-byte
elements. PivCo handles 1-, 2- and 4-byte elements, including `float32` and
`int32` `lanes` frames.

The kernels are written in [Slang](https://shader-slang.org) and ship as Metal
source, CUDA PTX and SPIR-V for Vulkan. OpenZL parses each frame on the CPU. Capture saves codec
inputs before OpenZL builds the raster. Host planning checks the PFOR or PivCo
streams and builds GPU tasks. For `planar>zigzag>pfor`, the host lays out bands
and strips from the codec header. The GPU finds and checks its blocks.

## Layout

| Path | Contents |
| --- | --- |
| `kernels/programs/pfor.slang` | PFOR decoder program |
| `kernels/programs/pivco.slang` | PivCo decoder program |
| `kernels/programs/place.slang` | rectangle copy program |
| `kernels/stages/` | codec and inverse transform stages |
| `kernels/common/` | shared payload access and constants |
| `kernels/hip/prelude.h` | wave64 support for generated HIP modules |
| `../core/src/gpu/modules/` | generated modules |
| `../core/src/gpu/decode.c` | `geozl/gpu.h` batch decoder |
| `../core/src/gpu/` | capture, planning and backend runtimes |
| `../test/gpu/` | host and device tests |
| `proto/gpu.c`, `gpu.h` | benchmark timing adapter |
| `proto/pfor_bench.c`, `proto/pivco_bench.c` | CPU/GPU benchmarks |
| `proto/run_all.sh` | benchmark driver |

PFOR gives one wave to each 256-value block of an `id>pfor` frame. A
`planar>zigzag>pfor` frame runs three kernels. `size_chunks` sums the block
sizes in each chunk. A frame has at most 1024 chunks. `plan_blocks` finds block
offsets and checks headers. `decode_strips` gives one wave to each strip of a
band, undoes Zigzag and planar in registers and stores each sample once. A
status buffer names the first frame that failed each check.

PivCo rebuilds each Huffman block from the leaves to the root. It decodes any
PFOR byte lanes before joining them. Planar output then runs through inverse
planar. Eligible planes up to 256 columns take one pass. Wider planes use
separate row and column passes.

`runtime.c` validates calls and dispatches them through `GeozlGpuBackendOps`.
`runtime_metal.m`, `runtime_cuda.c` and `runtime_vulkan.c` provide the
backends. The kernels use 32-lane groups. Metal rejects devices that cannot
provide them, and Vulkan requires full 32-lane subgroups through subgroup size
control.

The Vulkan runtime opens the loader at run time and declares the part of the
API it uses in `vulkan_api.h`, so building needs no Vulkan SDK.
`tools/check_vulkan_api.py` compares that file with the official headers. A
device needs Vulkan 1.2, 64-, 16- and 8-bit integers, 8- and 16-bit storage
buffers and the basic, vote, arithmetic, ballot and shuffle subgroup
operations. GPUs come before CPU implementations in device numbering, so device
0 is a GPU whenever there is one. Each device gets one `VkDevice`, shared by
every decoder on it. Uploads and downloads use a transfer-only queue when the
device has one, because copies on a compute queue may not use the copy
engines. Some devices, Intel's among them, allow only 65535 work groups in X,
so a wider dispatch runs in parts. The SPIR-V build defines `VK_GROUP_BASE`,
and `kernels/common/group.slang` then adds each part's first group, read from
a push constant, to the group index. The other targets compile to the same
code as without it. Like CUDA, Vulkan sends planes that need more than 65535
rows of work groups to the host.

The build script also writes HIP modules from Slang's CUDA target. It replaces
Slang's prelude with `kernels/hip/prelude.h`, which runs wave intrinsics on a
32-lane half of an AMD wave64. No HIP runtime exists yet.

`geozl_pfor_gpu_decode()` and `geozl_pivco_gpu_decode()` are internal decoders
for the tests and benchmarks. They take a maximum output size and return one
`GeozlGpuMemory` in frame order that outlives its batch and program.

## Decoding into device memory

`geozl_gpu_decode` takes compressed frames and their decoded byte counts. It
copies strided sample rectangles into a CUDA pointer or Metal buffer. A frame
with one chunk can decode on the device when its last codec is `id>pfor`,
`planar>zigzag>pfor`, `id>lanes` or `planar>zigzag>lanes`. Other frames decode
with OpenZL into host staging. This includes raw and multi-chunk frames. A
multi-plane `planar>zigzag>lanes` frame also uses the host when each plane is
shorter than 256 samples or exceeds the CUDA grid limits. Frames use the host
when `elementBytes` differs from `sampleBytes` or `forceHost` selects them.
Host frames decode on all the decoder's threads. With a `status` array, a frame
that fails on the host is marked and its copies are skipped. Without one, it
fails the call.

With checksums enabled, device frames check the compressed checksum and host
frames check both checksums. Metal and Vulkan report a bad
`planar>zigzag>pfor` block in the same call. CUDA reports it in a later call
or in `geozl_gpu_synchronize`.

A decoder compiles the one-byte copy kernel when created and every other
kernel on first use. Reuse the decoder. It runs one call at a time and caps the
decoded bytes of a call. Host staging reuses its chunks across calls. Use one
decoder per stream for concurrent work. No two copies may write the same target
sample.

Device frames decode into scratch, then `place` copies the rectangles into the
target. On CUDA and Vulkan, when every device frame is copied whole into its
own span, frames decode straight into the target. CUDA queues work on the
caller's stream and alternates two staging arenas, so a call waits for the one
two calls back. Keep the target and stream alive until queued work finishes.
Changing streams, synchronizing or destroying the decoder waits for it. Metal
and Vulkan finish each call before returning and ignore the stream. A Vulkan
target is a buffer from `geozl_gpu_alloc` on the same device, and its offset
must be a multiple of the device's storage buffer offset alignment. On CUDA 11.2 and later, device buffers come from a
stream-ordered pool that keeps its memory until the decoder is destroyed.

The library embeds the modules in `core/src/gpu/modules`, Metal source on
macOS and PTX and SPIR-V on Linux. `-DGEOZL_GPU_VULKAN=ON` adds Vulkan on macOS,
where it runs through MoltenVK.
Regenerate them with `tools/build_gpu_modules.py` after a kernel change. Metal
source builds wherever slangc runs. The driver JITs PTX only up to its own PTX
version, so build PTX with the NVRTC of the oldest CUDA to support. The
checked-in PTX comes from NVRTC 12.2, and a load error carries the JIT log. The
script records the compiler inputs and module hashes in
`modules/sources.sha256`, which CI checks.

## Running

```sh
cd proto
make metal SLANGC=/path/to/slangc      # macOS, Slang 2026.19
make cuda SLANGC=/path/to/slangc       # Linux, Slang 2026.19
make vulkan SLANGC=/path/to/slangc     # Linux, Slang 2026.19
make hosts-cuda                        # driver only, PTX built elsewhere
make check                             # capture, planner and validation, no GPU
make check-runtime-metal               # Metal runtime and staging
make check-pfor-metal SLANGC=...       # full PFOR decode and wire edge cases
make check-pivco-metal SLANGC=...      # PivCo block-tail regression
make check-cuda SLANGC=...             # the same decode checks on CUDA
make check-vulkan SLANGC=...           # and on Vulkan
make check-gpu-decode                  # mixed codec copies through geozl/gpu.h
BACKEND=metal ./run_all.sh
BACKEND=vulkan ./run_all.sh
```

The PivCo benchmark builds a static GeoZL in `core/build-gpu`.
Shader builds check Slang's reflected buffer order against the host bindings.
`--input synthetic` generates test cells. `REAL` may point to raw little-endian
uint16 data with shape `N x 4 x 1056 x 1056`. `GPU=n` selects a CUDA or Vulkan
device. `GEOZL_TEST_GPU=vulkan` runs `test_gpu_decode` on Vulkan and fails if
the build lacks it, and `api_bench --vulkan` times the public decoder there.

`kernel` measures dispatch execution. `+ transfer` runs from input submission
until the output is ready on the device. Planning, resource creation and the
final verification copy are excluded.
