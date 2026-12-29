# GeoZL core

This is the C library. `include/` has the public headers, `src/` the code, and
`modules/` the GPU kernels already compiled. The code is split in five folders,
and each one uses only the ones below it in this table.

| Folder | Contents |
| --- | --- |
| `src/api/` | What a caller reaches, including chains, codec registries and the GPU batch decoder |
| `src/legacy/` | The decoders of codecs that GeoZL no longer writes, kept until 1.0 |
| `src/codecs/` | One folder per codec, with its kernels, its OpenZL bindings and its spec |
| `src/runtime/` | The code that talks to CUDA, HIP, Vulkan, Metal and WebGPU, and knows no codec |
| `src/common/` | Small helpers such as SIMD dispatch, endian loads and prefix scans |

A codec keeps its files in its own folder. When a GPU can decode it, that folder
has a `gpu/` folder inside, with the Slang kernels and the C code that plans
their work. `src/api/codec_list.h` names those folders, and in each one a struct
declared in `src/runtime/codec.h` tells the decoder how to use the kernels.
`pfor`, `planar_zigzag_pfor`, `lanes`, `planar_zigzag_lanes` and `wavelet` have a
`gpu/` folder.

A codec that builds on a simpler one includes the code from that folder instead
of copying it. `lanes` packs some of its lanes with the PFOR kernels in
`codecs/pfor/`, and `planar_zigzag_pfor` decodes the same PFOR blocks.
`planar_zigzag_lanes` uses the lane code in `codecs/lanes/` and the kernel in
`codecs/planar/`.

`wavelet` has far more code than the others, so its CPU decoder is in `decode/` and
its encoder in `encode/`.

The library embeds the compiled kernels of `modules/`, so you need no Slang to
build it or to use it. The rest of this page follows a batch through the GPU
decoder and explains how to rebuild those kernels after a change.

## One batch

`geozl_gpu_decode` receives compressed frames, copy rectangles and a device
target. The CPU first reads each frame header with OpenZL to choose a route.
For a device route, capture lets OpenZL reach the final codec, then saves its
inputs and header before that codec builds the decoded raster. Other frames
decode with OpenZL into host staging.

The host then checks the captured metadata and makes a plan for the kernels.
It prepares block tasks for plain PFOR and lane and tree tasks for PivCo. For
`planar_zigzag_pfor`, it lays out strips and leaves block checks to the GPU.
For `wavelet`, it reads the header of every tile and puts the tiles that predict
others first.
After the runtime uploads payloads and task data as needed, the decoder
kernels produce samples in device memory. The `place` kernel then copies the
requested rectangles from device output or staged host output into the
target. Some CUDA, HIP and Vulkan batches write device output directly there.

The rules for device routing, checksums, target alignment and CUDA and HIP
streams are in [`gpu.h`](include/geozl/gpu.h) and the
[GPU API guide](../docs/api-gpu.html).

## Backends

| Backend | Runtime file | Module kind | Notes |
| --- | --- | --- | --- |
| CUDA | `runtime_cuda.c` | PTX | Queues work on the caller's stream. |
| HIP | `runtime_hip.c` | HIP source | Queues work on the caller's stream. |
| Metal | `runtime_metal.m` | Metal source | Finishes each call. |
| Vulkan | `runtime_vulkan.c` | SPIR-V | Finishes each call. |
| WebGPU | `runtime_webgpu.c`, `runtime_webgpu.js` | WGSL | Queues work on the page's device. |

The runtimes are in `src/runtime/`, where `runtime.c` validates common operations
and dispatches to the ones available. `runtime_hip.c` includes `runtime_cuda.c`
and holds the HIP differences.
`GEOZL_GPU_HIP` is on by default in x86-64 Linux GPU builds and off
elsewhere. Building needs no ROCm. At run time HIP loads `libamdhip64.so.7` and
`libhiprtc.so.7` from ROCm 7 or later, also looking in `/opt/rocm/lib`.
hipRTC compiles the shipped HIP source for the card at first use.
Vulkan opens its loader at run time and reports unsupported device
features and limits when it opens a device. Its `vulkan_api.h` declarations
let it build without Vulkan headers. Linux and Windows GPU builds include Vulkan,
and `-DGEOZL_GPU_VULKAN=ON` adds it on macOS through MoltenVK.

How each kernel splits its work is described in
[GPU internals](../docs/gpu-internals.html).

## Rebuilding kernels

`tools/build_gpu_modules.py` compiles the Slang programs into `modules/`. It
requires Slang 2026.19, checks reflected buffer layouts and records source and
module hashes in `sources.sha256`. After a kernel change, rebuild every target
from the repository root. After changing a file that ends in `webgpu.slang`,
rebuild only `wgsl`.

```sh
python3 tools/build_gpu_modules.py /path/to/slangc metal core/modules
python3 tools/build_gpu_modules.py /path/to/slangc ptx core/modules
python3 tools/build_gpu_modules.py /path/to/slangc spv core/modules
python3 tools/build_gpu_modules.py /path/to/slangc hip core/modules
python3 tools/build_gpu_modules.py /path/to/slangc wgsl core/modules
python3 tools/build_gpu_modules.py --check
```

The driver must support the NVRTC version used to generate PTX. The
checked-in PTX uses NVRTC 12.2.

[bench/README.md](../bench/README.md) has the commands that run the GPU tests and
the benchmarks.
