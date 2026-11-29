# GPU decode

Decode-only implementation for the PFOR- and PivCo-backed lossless graphs.
PFOR supports 1- and 2-byte elements and PivCo 1-, 2- and 4-byte elements,
so `float32` and `int32` `lanes` frames decode on the device too, without
changing their frame format, and
`core/include/geozl/gpu.h` exposes it for readers such as Rumi.

The kernels are written in [Slang](https://shader-slang.org) and compiled to
Metal source or CUDA PTX. OpenZL checks the outer frame and its compressed
checksum on the CPU. The capture layer intercepts the supported codec inputs
and stops before the raster is materialized; the host planner then validates
the PFOR or PivCo streams and builds the GPU task lists. Planning splits a
batch into one contiguous frame range per planning thread and merges the task
lists in input order. A `planar>zigzag>pfor` frame keeps the three header bytes
of every block at the front of its payload, so the host only lays out its
bands and strips from the codec header, and the GPU finds and checks its
blocks.

## Layout

| Path | What it is |
|---|---|
| `kernels/programs/pfor.slang` | PFOR-backed decoder program |
| `kernels/programs/pivco.slang` | PivCo-backed decoder program |
| `kernels/programs/place.slang` | copies decoded rectangles into the caller's memory |
| `../core/src/gpu/modules/` | compiled programs the library embeds, from `tools/build_gpu_modules.py` |
| `../core/src/gpu/decode.c` | the `geozl/gpu.h` batch decoder |
| `kernels/stages/` | PFOR, PivCo, the `planar_zigzag_pfor` band decoder and inverse planar/Zigzag stages |
| `kernels/common/` | shared payload access and constants |
| `../core/src/gpu/` | frame capture, GPU task planning and the backend runtimes |
| `../test/gpu/` | capture and planning tests, and decode tests that run the kernels on a device |
| `proto/gpu.c`, `gpu.h` | benchmark timing adapter |
| `proto/pfor_bench.c`, `proto/pivco_bench.c` | CPU/GPU benchmarks and verification |
| `proto/run_all.sh` | benchmark driver |

PFOR assigns one wave to each 256-value block of an `id>pfor` frame. A
`planar>zigzag>pfor` frame runs three kernels instead. `size_chunks` and
`plan_blocks` give one wave to each chunk of 256 blocks of a frame. The first
adds up the block sizes from the headers, and the second starts from the
chunks before it, finds where each block starts with a prefix sum, validates
every header and marks a bad block, so no later kernel reads outside the
frame. `decode_strips` gives one wave to each strip of a band, which walks
its blocks from the left, undoes Zigzag and planar in registers, carries each
row's prefix across block boundaries and stores every sample once. The kernels
report a malformed frame in a small status buffer, which names the first frame
that failed each of their checks.

PivCo rebuilds each Huffman block from the leaves to the root. Each lane of a
wave consumes one bitmap byte at a time and merges eight symbols; alternate tree levels use
the lane and output allocations as ping-pong storage. It then decodes any PFOR
byte lanes, joins the lanes and runs inverse planar, one pass for planes up to
256 columns and separate row and column passes for wider planes.

The runtime keeps compiled kernels in a program and device allocations in a
batch. A device-only output marked `GEOZL_GPU_RESULT` can be moved into an
owning `GeozlGpuMemory`. The result remains valid after its batch and program
are destroyed; copying it back to the host is a separate operation.

`runtime.c` validates every call, keeps the shared batch state and forwards to
the backend chosen by `GeozlGpuBackendId`. `runtime_metal.m` and
`runtime_cuda.c` hold only device code behind a `GeozlGpuBackendOps` table, and
each compiles in under `GEOZL_GPU_METAL` or `GEOZL_GPU_CUDA`. A Vulkan or HIP
backend adds one such file, an id and a Slang target; capture, planning and the
decoders stay the same. Each backend also provides staging: page-locked host
memory uploaded to CUDA without another host copy, and a shared Metal buffer
the device reads directly. The kernels assume 32-wide waves, so a backend must
provide them or reject the device, as Metal does.

A program may run only one batch at a time. CUDA stores its buffer pointers in
module globals, so callers that need concurrent work must create one decoder
per stream. Decoder creation also compiles the generated Metal source or JITs
the PTX; reuse a decoder instead of creating one for every batch.

The driver JITs PTX only up to its own PTX version, so build PTX with an NVRTC no
newer than the oldest driver to support. PTX from NVRTC 12.8 (`.version 8.7`)
fails on a 550 driver, which accepts 8.4; the runtime error carries the JIT log.

`geozl_pfor_gpu_decode()` and `geozl_pivco_gpu_decode()` are complete paths over
that runtime. They take complete GeoZL frames, check and plan them on the CPU,
except the blocks of `planar>zigzag>pfor`, which the GPU finds and checks, and
return one contiguous `GeozlGpuMemory` in frame order. The GPU path
recognizes `id>pfor`, `planar>zigzag>pfor`, `id>lanes` and the fused
`planar>zigzag>lanes` codec. PivCo
capture is keyed by the fixed GeoZL CTids `0x72D713` and `0x72D712`; it does not
depend on OpenZL's choice of standard entropy nodes. The planar codec already
splits each residual element into byte lanes internally.

Capture and planning write the kernel inputs into staging that the decoder
keeps between calls, so a run uploads them without a host copy. The first call
sizes that staging. It stays at the largest batch seen, including the capture
bound of frame plus output bytes, until the decoder is destroyed.

If OpenZL stores a frame raw because compression does not make it smaller,
capture decodes that frame on the CPU and copies it into the device result
without changing the rest of the batch. These lower-level PFOR and PivCo
decoders take a maximum output size, checked before host or device allocation.

The compressed-frame checksum is checked before capture. The content checksum
is not checked because the reconstructed samples remain on the device.

## Decoding into device memory

`geozl_gpu_decode` takes compressed frames, the bytes each decodes to, and
copies of strided sample rectangles into a CUDA pointer or Metal buffer. The
device path supports `id>pfor`, `planar>zigzag>pfor`, `id>lanes` and
`planar>zigzag>lanes` for one- and
two-byte samples. Other graphs, including quantized, NoData and zstd frames,
decode with OpenZL into host staging. `planar>zigzag>lanes` frames also use
host staging when their planes are shorter than 256 samples or, on CUDA, exceed
the grid limits. Malformed codec metadata rejects the call. The GPU checks the
blocks of a `planar>zigzag>pfor` frame, so Metal rejects a malformed one in the
same call, and CUDA in a later call or in `geozl_gpu_synchronize`. Host threads capture and decode
frames from a shared counter, and the thread that captures a frame plans it.

The decoder is created with a nonzero limit for the sum of decoded frame bytes
in one call. Copies may interleave samples, but no two copies may write the
same target sample. On CUDA, keep the target and stream alive until queued work
finishes. The decoder identifies streams by handle, so a destroyed stream must
not have work pending.

Device frames usually decode into scratch, then `place` copies the requested
rectangles into the target. On CUDA, eligible whole frames decode directly into
the target; PivCo still uses scratch for temporary samples. CUDA queues work on
the caller's stream and uses two staging arenas. Calls on the same stream can
overlap, but a call waits before reusing an arena from two calls earlier.
Changing streams, synchronizing or destroying the decoder waits for pending
work. Metal finishes each batch before returning. Programs keep finished device
allocations for the next batch, so steady calls neither allocate nor free device
memory.

The kernels ship in the library as PTX and Metal source, embedded at build
time from `core/src/gpu/modules`. Regenerate them with
`tools/build_gpu_modules.py` after a kernel change: Metal source anywhere
slangc runs, PTX with the NVRTC of the oldest CUDA to support. The checked-in
PTX comes from NVRTC 12.2. The script records the compiler inputs and hashes of
every generated module in `modules/sources.sha256`; CI checks both the sources
and the embedded outputs.

## Running

```sh
cd proto
make metal SLANGC=/path/to/slangc      # macOS, Slang 2026.19
make cuda SLANGC=/path/to/slangc       # Linux, Slang 2026.19
make hosts-cuda                        # driver only, PTX built elsewhere
make check                             # capture, planner and validation, no GPU
make check-runtime-metal               # Metal runtime and staging
make check-pfor-metal SLANGC=...       # full PFOR decode and wire edge cases
make check-pivco-metal SLANGC=...      # PivCo block-tail regression
make check-cuda SLANGC=...             # the same decode checks on CUDA
make check-gpu-decode                  # geozl/gpu.h with mixed codecs and copies
BACKEND=metal ./run_all.sh
```

The PivCo benchmark builds a static GeoZL in `core/build-gpu`.
Shader builds check Slang's reflected buffer order against the host bindings.
`--input synthetic` generates test cells. `REAL` may point to raw little-endian
uint16 data with shape `N x 4 x 1056 x 1056`. `GPU=n` selects a CUDA device.

`kernel` measures dispatch execution. `+ transfer` runs from input submission
until the output is ready on the device. Planning, resource creation and the
final verification copy are excluded.
