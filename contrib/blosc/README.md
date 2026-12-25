# Blosc on the GPU

Many Zarr stores hold Blosc chunks compressed with Zstd, among them the
Sentinel products that ESA publishes in Zarr. To put such a chunk in GPU
memory, a program normally decompresses it on the CPU and then uploads all
its bytes. This folder sends the compressed chunk to the card and decompresses
it there, on NVIDIA, AMD, Intel and Apple cards. It reads Blosc chunks but
cannot write them.

The code is separate from GeoZL's format, so it has no CTid,
`geozl.decompress` does not know it, and GeoZL's packages do not ship it. It
lives in this repository because it runs on GeoZL's GPU runtime and is tested
on the same cards. The Zstd kernels come from Microsoft, whose own README says
they are in development and not meant for production. The same holds for this
folder.

## Using it

Add this directory to a CMake project and link the `geozl_blosc` target. When
the project has no `geozl` target yet, this folder builds GeoZL itself. A
project that already has one must build it as a static library with
`GEOZL_BUILD_GPU=ON`, because the shared library does not export the GPU
runtime.

```cmake
add_subdirectory(geozl/contrib/blosc)
target_link_libraries(my_target PRIVATE geozl_blosc)
```

A call takes a list of chunks and gives each one its place in a GPU target.

```c
#include "geozl_blosc.h"

char error[256];
const int device = GEOZL_GPU_DEVICE_VULKAN;
const size_t bytes = 2 * chunk_bytes;
GeozlGpu *gpu = geozl_gpu_create(device, 0, 0, bytes, 1, error, sizeof(error));
GeozlBlosc *blosc = geozl_blosc_create(device, 0, 8, error, sizeof(error));
GeozlGpuMemory *memory = geozl_gpu_alloc(gpu, bytes, error, sizeof(error));

const GeozlBloscChunk chunks[] = {
    {first, first_size, chunk_bytes, 0},
    {second, second_size, chunk_bytes, chunk_bytes},
};
const GeozlGpuTarget target = {geozl_gpu_pointer(memory), 0, bytes, NULL};
uint8_t status[2];
const int failed = geozl_blosc_decode(blosc, chunks, 2, &target, status, error,
                                      sizeof(error));

geozl_gpu_free(memory);
geozl_blosc_destroy(blosc);
geozl_gpu_destroy(gpu);
```

Here `chunk_bytes` is the decoded size of one chunk, which in Zarr is its number
of elements times the size of its type. The example leaves out the checks of
the three pointers. On CUDA and HIP the target may also be memory that the
program already has, such as a tensor.

If a chunk cannot be opened, it gets its own status, and the other chunks are
still decoded correctly. Without a status array such a chunk fails the call,
and the error names the chunk and the reason. The exact rules are in
`geozl_blosc.h`.

## What it opens

| Chunk | Result |
| --- | --- |
| Zstd with byte shuffle, bit shuffle or none, in split or whole blocks | Opens |
| Stored by Blosc without compressing | Opens |
| Compressed with LZ4, BloscLZ, Snappy or Zlib | `GEOZL_BLOSC_UNSUPPORTED` |
| Zstd in blocks over 1 MB, or in pieces over 1 MB when they are split | `GEOZL_BLOSC_UNSUPPORTED` |
| Zstd with a dictionary | `GEOZL_BLOSC_UNSUPPORTED` |
| Damaged, or written by Blosc 2 | `GEOZL_BLOSC_DAMAGED` |

The 1 MB limit exists because one GPU group writes an entire Zstd frame, and
some systems reset a card if a group occupies it for too long. c-blosc never
picks larger blocks by itself.

## One call

Blosc cuts a chunk into blocks and shuffles each one, and it may split a block
into one piece for each byte of an element. Each piece is a Zstd frame of its
own, or is stored when it does not compress. The host reads that layout, checks
every size and offset, copies the pieces one after another with a few threads
and uploads them once.

The card decodes all the frames at the same time, so a call with many chunks
makes much better use of it than one call per chunk. A last kernel undoes the
shuffle and writes each block in its place in the target. The work goes in
passes of up to 512 MB of decoded bytes, and a pass is cut in half when the
card has no room for it.

## The Zstd kernels

They come from the `zstd` folder of Microsoft's DirectStorage repository, at
commit `1a68f63`, and keep their MIT licence in `kernels/zstd/LICENSE`. They
were written for Direct3D 12, and here Slang compiles them for CUDA, HIP, Metal
and Vulkan.

Those kernels trust their input, so three of ours surround them. `CheckFrames`
reads every frame first and leaves out the damaged ones. `SettleFrames` drops
frames whose blocks prove invalid halfway through decoding, and
`CheckChecksums` compares checksums for frames that have one. A few checks also
had to go inside Microsoft's files, where the names we add start with `zs_`,
`kZs_`, `ZS_` or `Zs`.

## Layout

| Path | Contents |
| --- | --- |
| `geozl_blosc.h` | Public calls |
| `src/blosc.c` | The passes of a call |
| `src/chunk.c` | Layout of a Blosc chunk |
| `src/zstd_decode.c` | Launches of the Zstd kernels |
| `src/launch.c` | Loading and queueing of kernels |
| `kernels/order.slang` | Kernel that undoes the shuffle |
| `kernels/Check*.slang`, `kernels/SettleFrames.slang` | Our checks around the Zstd kernels |
| `kernels/zstd/` | Microsoft's kernels |
| `modules/` | Compiled kernels and source hashes |
| `test/` | Host and card tests |

## Rebuilding kernels

`build_modules.py` compiles the kernels into `modules/` with Slang 2026.19, and
writes `src/kernels.h`, the table of the buffers that each kernel binds. After
a kernel change, rebuild every target from this folder.

```sh
python3 build_modules.py /path/to/slangc ptx modules
python3 build_modules.py /path/to/slangc hip modules
python3 build_modules.py /path/to/slangc spv modules
python3 build_modules.py /path/to/slangc metal modules
python3 build_modules.py --check
```

## Testing

```sh
cmake -S . -B build
cmake --build build
build/test_chunk                      # no GPU required
GEOZL_TEST_GPU=vulkan build/test_blosc
```

`test_blosc` opens random, damaged and real c-blosc chunks on the card and
compares every byte with what the CPU reads. `GEOZL_TEST_GPU` also takes
`cuda`, `hip` and `metal`.
