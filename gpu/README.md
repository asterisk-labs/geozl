# GPU decode

`gpu/` holds the Slang kernels and local benchmarks for GeoZL's GPU decoder.
The host code in `../core/src/gpu/` turns compressed OpenZL frames into work
for CUDA, HIP, Metal or Vulkan and places decoded samples in device memory. The
public batch API is in `../core/include/geozl/gpu.h`.

## One batch

`geozl_gpu_decode` receives compressed frames, copy rectangles and a device
target. The CPU first reads each frame header with OpenZL to choose a route.
For a device route, capture lets OpenZL reach the final codec, then saves its
inputs and header before that codec builds the decoded raster. Other frames
decode with OpenZL into host staging.

The host then checks the captured metadata and makes a plan for the kernels.
It prepares block tasks for plain PFOR and lane and tree tasks for PivCo. For
`planar>zigzag>pfor`, it lays out strips and leaves block checks to the GPU.
After the runtime uploads payloads and task data as needed, the decoder
kernels produce samples in device memory. The `place` kernel then copies the
requested rectangles from device output or staged host output into the
target. Some CUDA, HIP and Vulkan batches write device output directly there.

The rules for device routing, checksums, target alignment and CUDA and HIP
streams are in [`gpu.h`](../core/include/geozl/gpu.h) and the
[GPU API guide](../docs/api-gpu.html).

## Backends

| Backend | Runtime file | Module kind | Notes |
| --- | --- | --- | --- |
| CUDA | `runtime_cuda.c` | PTX | Queues work on the caller's stream. |
| HIP | `runtime_hip.c` | HIP source | Queues work on the caller's stream. |
| Metal | `runtime_metal.m` | Metal source | Finishes each call. |
| Vulkan | `runtime_vulkan.c` | SPIR-V | Finishes each call. |

`runtime.c` validates common operations and dispatches to the available
runtimes. `runtime_hip.c` includes `runtime_cuda.c` and holds the HIP differences.
`GEOZL_GPU_HIP` is on by default in x86-64 Linux GPU builds and off
elsewhere. Building needs no ROCm. At run time HIP loads `libamdhip64.so.7` and
`libhiprtc.so.7` from ROCm 7 or later, also looking in `/opt/rocm/lib`.
hipRTC compiles the shipped HIP source for the card at first use.
Vulkan opens its loader at run time and reports unsupported device
features and limits when it opens a device. Its `vulkan_api.h` declarations
let it build without Vulkan headers. Linux GPU builds include Vulkan, and
`-DGEOZL_GPU_VULKAN=ON` adds it on macOS through MoltenVK.

How each kernel splits its work is described in
[GPU internals](../docs/gpu-internals.html).

## Layout

| Path | Contents |
| --- | --- |
| `kernels/programs/pfor.slang` | PFOR decoder program |
| `kernels/programs/pivco.slang` | PivCo decoder program |
| `kernels/programs/place.slang` | Rectangle copy program |
| `kernels/stages/` | Codec and inverse transform stages |
| `kernels/common/` | Shared payload access and constants |
| `kernels/hip/prelude.h` | Wave support for generated HIP modules |
| `../core/src/gpu/modules/` | Generated modules and source hashes |
| `../core/src/gpu/decode.c` | Public batch decoder |
| `../core/src/gpu/` | Capture, planning and backend runtimes |
| `../test/gpu/` | Host and device tests |
| `proto/gpu.c`, `proto/gpu.h` | Benchmark timing adapter |
| `proto/pfor_bench.c`, `proto/pivco_bench.c` | CPU and GPU benchmarks |
| `proto/run_all.sh` | Benchmark driver |

## Rebuilding kernels

`../tools/build_gpu_modules.py` compiles the Slang programs into
`../core/src/gpu/modules/`. It requires Slang 2026.19, checks reflected
buffer layouts and records source and module hashes in `sources.sha256`.
From `gpu/`, rebuild each target after a kernel change.

```sh
python3 ../tools/build_gpu_modules.py /path/to/slangc metal \
  ../core/src/gpu/modules
python3 ../tools/build_gpu_modules.py /path/to/slangc ptx \
  ../core/src/gpu/modules
python3 ../tools/build_gpu_modules.py /path/to/slangc spv \
  ../core/src/gpu/modules
python3 ../tools/build_gpu_modules.py /path/to/slangc hip \
  ../core/src/gpu/modules
python3 ../tools/build_gpu_modules.py --check
```

The driver must support the NVRTC version used to generate PTX. The
checked-in PTX uses NVRTC 12.2.

## Running

The `proto/` Makefile builds separate modules in `proto/build/` for its tests
and benchmarks. From `gpu/`, choose the commands for your backend.

```sh
cd proto
make check                            # host tests, no GPU required
make metal SLANGC=/path/to/slangc     # macOS benchmark binaries
make cuda SLANGC=/path/to/slangc      # Linux benchmark binaries
make vulkan SLANGC=/path/to/slangc    # Linux benchmark binaries
make hosts-cuda                       # CUDA hosts if PTX exists already
make check-metal SLANGC=/path/to/slangc
make check-cuda SLANGC=/path/to/slangc
make check-vulkan SLANGC=/path/to/slangc
make check-gpu-decode                 # public batch decoder
REAL=/path/to/cells.u16 BACKEND=metal ./run_all.sh
REAL=/path/to/cells.u16 BACKEND=cuda ./run_all.sh
REAL=/path/to/cells.u16 BACKEND=vulkan ./run_all.sh
```

The benchmark driver runs synthetic data and the file named by `REAL`.
That file holds raw little-endian `uint16` cells, each shaped
`4 x 1056 x 1056`, and `run_all.sh` reads 24 of them. Set `GPU` to select a
device for the prototype benchmarks. `GEOZL_TEST_GPU=vulkan` runs
`test_gpu_decode` on Vulkan and fails if the build lacks it.
`make check-hip` runs the device tests on an AMD card using the shipped modules.

The `data` and `cpu` rows describe the input and CPU reference decode.
Where present, `plan` reports host planning, `passes` lists kernel times,
and `check` verifies the output. In the kernel benchmarks, `gpu kernel`
sums dispatch time and `gpu + transfer` times the full batch run, including
transfers. Host planning, batch creation and the final verification copy
are outside both timings. The frame decoder benchmark instead reports
`first`, `best` and `median` call times. Throughput uses the raw output size.
