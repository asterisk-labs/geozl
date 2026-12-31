# Changelog

All notable changes to this project are documented here.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/)
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

## [0.41.0] - 2026-12-31

### Added

- The npm package also has a wasm32 module, so it runs without WebAssembly Memory64,
  as in Safari and Node.js 22. `createGeoZL` loads the module that the runtime can
  run, and `memory64` chooses it by hand. Both write the same frames, and wasm32 takes
  tiles under 512 MiB. It uses OpenZL with `tools/wasm/openzl-32bit.patch`, which
  corrects its sizes and bit streams for 32-bit pointers.

### Fixed

- `QuantSqrt` now preserves integers when their error bound is below one. Rounding
  could change a sample when `x + a/b` was large. Frames written by older
  versions still decode as before.
- Python now accepts tiles with unaligned memory, such as arrays mapped after a
  file header.
- In Python, `pfor_encode` and `planar_zigzag_pfor_encode` now reject masked
  samples. They previously encoded masked values as data.
- In R, `max_output_size` and `dim` now accept `integer64` values. `Nodata` refuses
  one that a double cannot represent exactly, instead of rounding it.
- In R, `geozl_coeffs` returns -2147483648 as a double, because it is `NA` as an
  integer of R.
- `cmake --install` now installs the `OpenZL` headers included by `GeoZL` headers.

## [0.40.0] - 2026-12-29

### Breaking

- `EcL1C`, `EcL2A`, `EcLandsatL1` and `EcLandsatL2` are functions that return a
  `Wavelet` with the groups of bands of their product. They are written as before and
  give the same frames. Chains now print and save `Wavelet`.
- `geozl.lossy.Group` is now `geozl.Group`, with `bands` in place of `planes`, and
  `geozl.lossy.Wavelet` needs the type of the samples.
- In C, `GEOZL_CODEC_WAVELET` replaces the four `GEOZL_CODEC_EC_` kinds, and
  `geozl_2d_product_c` writes one with the groups of a product. `geozl_codec` has two
  more fields for them, and `geozl_node_wavelet` takes a type and a sample without
  data.

### Added

- `Wavelet` in a chain, in C and in every binding. It takes the bands of any satellite
  as a list of `Group`, each with its own error and the groups that predict it.
- `Wavelet` takes int16 samples, as MODIS and HLS have them. `Nodata(-28672)` or
  another value below all the others needs no mask there. GeoZL 0.39.0 refuses these
  frames, and a GPU decoder sends them to the CPU.
- In C, `GEOZL_NODATA_VALUE_LOWEST` makes `geozl_node_nodata` fill the holes with the
  lowest value of the type, which `geozl_node_wavelet` takes for no data.

### Changed

- `Wavelet` finds pixels 4 and 5 times larger than the finest ones and codes them
  once. A group with such pixels predicts only groups with pixels of the same size.
  GeoZL 0.39.0 reads these frames.

### Fixed

- A tile with `Nodata` of a value other than 0 before an `Ec` codec could come back
  with a larger error than the one asked for. The samples that filled the holes
  counted as pixels, and they had almost no error. Compress those tiles again to get
  the error you asked for.
- Python could crash at exit on an NVIDIA card when a program left a Vulkan
  `GpuDecoder` open. GeoZL now closes it before Python ends.
- Ctrl+C while a Python `GpuDecoder` was closing could crash the program.

## [0.39.0] - 2026-12-29

### Breaking

- Chains of codecs replace the text recipes in C and in every binding.
  `geozl.chain(geozl.Planar(), geozl.openzl.Zigzag(), geozl.openzl.Entropy())` lists the
  codecs in order and `geozl.compress(tile, chain)` runs them. `geozl.graph` and its
  `Graph` objects are gone, and so are the `error=` texts, `width=`, `planes=` and
  `prior=`. What `profile` returns has no attributes with those names either. The
  frame format does not change.
  [From recipes to chains](docs/compatibility.md#from-recipes-to-chains) gives the chain
  of each recipe.
- In JavaScript, `compress` takes the `chain`, the `shape` of the tile and its `dtype`
  as NumPy names it, such as `'uint16'`. `method`, `width`, `planes`, `error`,
  `nodataMode` and `nodataBits` are gone, and so are `DType` and `NoData`. An option
  that `compress` or `decompress` does not know is an error.
- The low-level quantizer nodes take numbers, as in
  `geozl.lossy.QuantLinear(2, "uint16")`. `Noise.recipe` is gone. Pass `a` and `b`.
  In C, `geozl_node_quant` takes a `geozl_codec` in place of a text.
- `geozl_2d_bench_c` takes a chain and the shape of the tile.
  `geozl_2d_candidate_c` replaces `geozl_2d_grid_c` and gives chains in place of names,
  so `GEOZL_2D_NAME_MAX` is gone.
- A quantizer refuses a tile with an infinity, unless `Nodata` marks it. It used to
  come back as a finite value.
- `compress`, `profile` and `fit_noise` refuse a NumPy masked array with masked
  samples, alone or in a list, and say how to fill them. They used to take the
  samples under the mask without saying so.
- A lossless tile with NaN gets a NoData mask only when its chain has `Nodata()`.
  NaN comes back either way.
- Remove `planar_zigzag` and `med_zigzag`, their C functions
  `geozl_node_planar_zigzag` and `geozl_node_med_zigzag`, and their Python
  classes `geozl.lossless.PlanarZigzag` and `geozl.lossless.MedZigzag`.
  Frames using either codec still decode, with a warning, until GeoZL 1.0.
  Compress their tiles again before then. A C program gets the warning from
  `geozl_legacy_notice`. Their CTids, `0x72D70F` and `0x72D711`, are retired.
- `GpuDecoder.decompress` now returns `geozl.GpuArray` instead of NumPy arrays.
  CUDA, HIP and Metal samples stay on the card, which needs room for all the
  arrays of one call. `torch.from_dlpack(x)` reads them without a copy. On Metal,
  this needs PyTorch 2.10 or later. `x.numpy()` copies them to the host. With
  CUDA and HIP the decoder uses their memory again once they are gone. See
  [From NumPy to GpuArray](docs/compatibility.md#from-numpy-to-gpuarray).
- `geozl_gpu_download` now takes `offset` before `dst` to select the first byte.
  With a `NULL` decoder, it copies without waiting.

### Added

- Chains take codecs of OpenZL through `geozl.openzl` in Python, `openzl` in R,
  `GeoZL.OpenZL` in Julia, `openzl.` names in JavaScript and `GEOZL_OPENZL_`
  constants in C.
- A chain can combine codecs in ways that had no recipe.
- `axis` in the codecs that compare neighbours, as in NumPy. `Planar(axis=0)`
  predicts each band from the one before.
- `profile` also tries the previous band and says which frames a GPU can decode.
- AMD GPU decoding through HIP on Linux x86-64, including Python wheels and
  `GpuDecoder("hip")`. It needs ROCm 7 or later at run time.
- GPU decoding on Windows with CUDA and Vulkan, also in the Python wheel.
- JavaScript `createGpuDecoder` decodes into a browser `GPUBuffer` with WebGPU.
- `contrib/blosc` decodes Blosc 1 chunks compressed with Zstd into GPU memory
  through CUDA, HIP, Metal and Vulkan. No package ships it.
- `geozl_gpu_alloc_export` makes a Vulkan target that another API can import
  without a copy. It returns a `dma_buf` on Linux or an NT handle on Windows.
  Level Zero imports both. CUDA imports the Windows handle.
- `geozl_gpu_alloc_sycl` makes a Vulkan target that SYCL kernels read without a
  copy, for PyTorch on Intel. `geozl_gpu_sycl_device` finds the queue's Vulkan
  device. GeoZL uses the SYCL and Level Zero libraries that the process has loaded,
  so it does not depend on them.
- Python `GpuDecoder(sycl_queue=queue)` shares memory with PyTorch on Intel.
  `torch.from_dlpack(x)` then gives an `xpu` tensor without a copy.
- `geozl_gpu_dlpack` describes GeoZL's CUDA, HIP, Metal or SYCL memory as a DLPack
  object, which another library reads without a copy. The object keeps the memory
  alive after the decoder is destroyed. `geozl_gpu_idle` tells when a decode may
  write to that memory again.
- `wavelet` codec, CTid `0x72D784`. It codes the bands of a satellite image
  together, predicts coarse bands from finer ones and holds a root mean square
  error. `EcL1C`, `EcL2A`, `EcLandsatL1` and `EcLandsatL2` use it with the groups
  of Sentinel-2 and of Landsat 8 and 9. `geozl.lossy.Wavelet` and
  `geozl_node_wavelet` take any set of groups, and `geozl.lossy.WaveletDecoder` and
  `geozl_register_wavelet` read some of them. GPUs decode its frames too.

### Changed

- `Planar()` or `Med()` followed by `openzl.Zigzag()` is stored as two codecs. Only
  `Planar(), openzl.Zigzag()` right before a final `Pfor()` or `Lanes()` stays one
  codec with it. Readers on OpenZL 0.3 decode these frames.
- Decompression contexts keep memory between tiles, a few times the size
  of recent tiles, until they are freed. `geozl_2d_decompress_c` keeps its
  contexts between calls, so reading many tiles no longer requests new
  memory from the system for each tile.
- The OpenZL pin moves from `v0.3.0` to `dev` commit `b7f498b`. The frame
  format does not change, and readers on OpenZL 0.3 decode the frames.
  `Entropy` codes 2-byte data in larger chunks, so its frames
  carry fewer tables. The R package again turns OpenZL aborts into R errors
  and sends logs to the R console.
- The C sources are in `core/src/api`, `codecs`, `runtime` and `common`, and
  a codec that a GPU can decode keeps its kernels in its own folder and
  describes them there, so adding one no longer changes the decoder.
  `planar_zigzag_pfor` and `planar_zigzag_lanes` each have their own folder and
  GPU program and include code from `pfor` and `lanes`, respectively. The API
  and the frames do not change.

### Fixed

- `QuantLog` and `QuantSqrt` could leave a sample outside its error bound when
  an int64 tile marked a negative NoData value close to the samples. GeoZL
  rounded that value when finding which samples could land on it.
- The R package did not compile on R 4.5 and older because its `FRAME` constant
  conflicted with a function in R's headers. The constant has been renamed.
- R's bit64 `integer64` tiles could silently store zeros with a quantizer or
  float dtype, or treat samples as NA with `dtype = "int64"`. GeoZL now reads
  their integer values and defaults to `int64`. A tile with bit64's NA now
  needs `Nodata`, as any integer tile with NA.
- R refused the lowest float32, a common NoData value, when written with NumPy's
  rounded decimal digits.
- R could not print some columns of a profile, nor the rows that `subset` keeps.
- Julia could not read a tile, a frame or a coefficient vector whose first index
  was not 1, as in OffsetArrays.jl.
- NaN came back as 0 when a tile was compressed with an error bound and a graph
  built from another tile without NaN. A quantizer now keeps the NaN of every tile.
- Decoding `lanes` and `planar_zigzag_lanes` frames could be slow on CPUs
  with AVX-512 when part of the context's scratch memory had never been
  written.
- Vulkan could return wrong samples for `planar_zigzag_lanes` and `lanes`
  frames on AMD Radeon GPUs.
- A GPU batch with one much taller or wider `planar_zigzag_lanes` frame was
  slow, because the small planes started groups they did not need.
- A small `planar_zigzag_lanes` frame with a very tall plane could keep the GPU busy
  for long. A plane of more than 262140 rows now decodes on the CPU on every device.
- A large frame that decodes on the CPU reached the GPU tensor slowly, because one
  group of threads copied all of it. Many groups now share the copy.
- The checked `memcpy` in macOS headers slowed `lanes` decoding by
  blocking vectorization of the loop that joins byte lanes into samples.
- `geozl.register_decoders` could crash Python on a context that already had a
  decoder for one of its codecs, such as a `WaveletDecoder` that reads some
  groups. The context dropped the new decoder and still pointed at it.
- `copy.copy` of a `GpuDecoder` shared its device and could crash Python when
  both copies closed. Copying or pickling one now raises `TypeError`.
- `GpuDecoder()` always failed on a Mac, because it asked for Vulkan. It now opens
  Metal there.
- `GpuDecoder.decompress` could name the wrong frame in a request with several
  batches or an empty frame. It now gives the frame's index in the input list.
- When OpenZL refused a frame that a GPU decode sends to the CPU, the error held
  OpenZL's whole trace with the folders of the build. It is now one line, as in
  `geozl.decompress`. Only `geozl_gpu_decode` says that a failure is of an earlier
  call.
- `GpuDecoder` and `geozl_gpu_create` could start enough host threads to use up the
  memory. Both now cap `threads` at 1024.
- `compress` could write a frame that nothing could open when one part of it took
  4 GiB, because OpenZL stores that size in 32 bits. `compress` now refuses the tile.

## [0.38.0] - 2026-12-21

### Added

- Linux arm64 wheels on PyPI, and a `libgeozl` archive for Linux arm64 that GeoZL.jl downloads.

## [0.37.0] - 2026-12-20

### Added

- Windows x86-64 wheels on PyPI, and a `libgeozl` archive for Windows in each
  release, which GeoZL.jl downloads. Both DLLs link the C runtime statically,
  so they need only DLLs that Windows ships. OpenZL publishes no Windows
  wheel, so there the codec classes are missing and the high-level API runs on
  the OpenZL inside libgeozl.

## [0.36.0] - 2026-12-19

### Added

- `geozl_gpu_download` waits for its decoder's queued work before copying a
  device allocation into host memory on CUDA, Metal or Vulkan.
- Python `geozl.GpuDecoder` decodes frames on a supported GPU and returns flat
  NumPy arrays. Frames without a GPU path decode on host threads.
- A recipe may start with `tokenize>`, which swaps each value for its index in
  a table of the values present. `profile` does not try it.
- Vulkan GPU decoding is available through `geozl_gpu_decode`. The runtime
  opens the loader when needed. By default, Linux GPU builds ship embedded
  SPIR-V modules without a Vulkan header dependency.
- `tools/build_gpu_modules.py` also writes HIP modules for AMD GPUs from
  Slang's CUDA output. No HIP runtime loads them yet.
- `geozl_gpu_decode` takes a `status` array after `forceHost`. It marks frames
  that fail on the host and decodes the rest. Pass `NULL` and rebuild.
- `gpu/proto/api_bench.c` benchmarks `geozl_gpu_decode`.
- The GPU plan fuzzer and the mock decode test cover 4-byte `lanes` frames.
- `make -C gpu/proto check SAN=ON` runs the GPU host tests under ASan and UBSan,
  and CI runs it on Linux.
- `geozl_version` returns the release a library was built from, and the Python
  package refuses a `libgeozl` or `libgeozl_kernels` from another release.
- First Rust bindings in `bindings/rust`, by Wei Ji (@weiji14). Not on
  crates.io yet.

### Changed

- The GPU PivCo kernel spreads large blocks over more threads and skips
  writing the parts that hold a single value.
- CUDA device buffers come from a stream-ordered pool, so back-to-back calls
  no longer wait on `cuMemFree`.
- Frames that `geozl_gpu_decode` sends to the host after capture decode on
  all its threads instead of one.
- `planar>zigzag>lanes` frames with planes the GPU cannot scan go to the host
  before capture.
- The standalone GPU decoders cut large raw frames into slices, so one frame
  no longer runs on a single GPU workgroup.
- The standalone GPU decoders report a corrupt frame as corrupt, not as an
  unsupported codec.
- A CUDA wait that failed in an earlier call is reported as such, as earlier
  kernel failures already were.
- Pin OpenZL to `v0.3.0`, the release of the `openzl` wheel and `openzl-sys`.
  R loses the OpenZL abort and log hooks until the next OpenZL release.
- `geozl_node_quant` takes `nodataMode` and `nodataBits` after `dtype`, as the
  `geozl_2d_*` calls do, and leaves a value sentinel out of the fit and the
  grid. Callers add `GEOZL_NODATA_NONE, 0` to keep the old behaviour.
- A plain `entropy` terminal is refused when the graph is built for 4- and
  8-byte elements, where every compress failed inside OpenZL, and the grid for
  those widths no longer offers it (56 names instead of 64).
- Every workflow pins its actions by commit SHA and emsdk by tag, and only
  the coverage badge job and the release publish job can write to the
  repository.
- The Python package is classified as beta, since nothing is stable before 1.0.
- The Python package supports Python 3.11 through 3.15.

### Fixed

- GPU capture rejects `lanes` frames over 256 MiB, as the CPU does.
- The standalone PivCo GPU decoder rejects planar frames whose plane geometry
  its scan cannot handle.
- CUDA rejects a target that extends past its allocation.
- When the pinned reserve left by an earlier call cannot be allocated, staging
  retries with the size the call needs instead of failing.
- A one-row tile of more than 2^32 samples is refused with a message instead of
  failing inside a 2D predictor, or of being coded as rows of the truncated
  width when the predictor node runs without a width.
- A graph built with `nodata=value` leaves the sentinel out when it resolves the
  lossy grid and fits a SQRT curve. A build tile with holes was refused (SQRT,
  or LINEAR with a `-FLT_MAX` sentinel) or gave a wider grid than its valid
  samples.
- A failed allocation while fitting a SQRT curve is reported as out of memory
  instead of a raster too small to measure.
- A `lanes` stream over 256 MiB fails with a message that names the limit.
- The deinterleave decoders refuse a frame that carries a codec header, which
  the encoder never writes.

## [0.35.0] - 2026-11-29

### Added

- CUDA and Metal decode 4-byte `lanes` frames (`id>lanes`,
  `planar>zigzag>lanes`) on the device, so `float32`, `int32` and `uint32`
  rasters no longer stage through the host. The frame format is unchanged, so
  existing frames gain this with the new library.

### Changed

- Release builds of the shared library leave out the debug information that
  OpenZL compiles in, so wheels and archives are much smaller.
  `RelWithDebInfo` builds keep it.

## [0.34.1] - 2026-11-29

### Fixed

- `LICENSE` now carries the standard BSD 3-Clause text. The previous file
  shortened the warranty disclaimer.

## [0.34.0] - 2026-11-20

### Breaking

- `geozl_2d_*` errors are one line: the code text, the reason and the node.
  OpenZL's transform id and stack trace, which carried build-machine paths,
  are gone, so code that matched the old "Code:" lines must match the new text.
- `geozl_2d_grid_c` returns -1 when it would write names into slots shorter
  than the new `GEOZL_2D_NAME_MAX`, instead of cutting them short.
- `geozl_2d_graph_open_c` refuses NaN nodata with an integer dtype, which the
  bindings already refused and which silently broke a lossy bound.
- Python `pickle`, `copy.copy` and `copy.deepcopy` refuse a `Graph` with
  `TypeError`. A copy used to share the native handle.

### Added

- `GEOZL_2D_NAME_MAX` in `geozl.h`, the slot size that holds any recipe name.

### Changed

- The codec guides now show Python, R and Julia side by side. A new walkthrough
  covers the full round trip, and the release checks its runnable examples.
- `gpu.h` states when inputs may be reused, what a target holds after a
  failure, the CUDA context a stream must belong to, how staging grows, and
  which calls may overlap. `geozl.h` states the alignment, NULL and threading
  rules of the `geozl_2d_*` calls.
- Python type hints accept the buffers, NumPy integers, floats and booleans
  the functions already took.
- Decoders name the reason they refuse a damaged frame, such as
  `header is 5 bytes, not 4 or 8`, next to the corruption code, which is
  unchanged.

### Fixed

- `geozl_2d_graph_open_c` refuses value nodata whose dtype width is not
  `eltWidth`, which failed every tile.
- The `geozl_2d_*` calls refuse NULL handles and NULL buffers with a size
  instead of crashing, accept a NULL `src` for an empty tile, and set
  `*outSize` to 0 on failure.
- A tile longer than one row that is not whole rows for a row predictor is
  code 21 with a reason instead of 55, and a `src` not aligned to its samples
  is code 21 instead of 70, also when a graph opens.
- `geozl_dtype_width` returns 0 for an unknown code instead of reading past
  its table.
- The quantizer node builders refuse NULL arguments and parameters their codec
  would reject, and every node builder refuses a NULL compressor.
- GeoZL no longer sets the build type of a project that adds it with
  `add_subdirectory`. The bundled zstd still sets an empty one to `Release`.
- The binding fuzzer turns off store on expansion, so its frames reach the
  GeoZL decoders.
- GPU decoding: a failed call no longer fails the next valid call with its own
  refusal, invalid arguments fail before the call waits on earlier work, and a
  decode or synchronize that overlaps another on the same `GeozlGpu` fails
  instead of corrupting it.
- Python threads that share a `Graph` take turns instead of crashing the
  process. `geozl.lossy.fit_noise` and `Noise` import without the openzl
  package and raise `GeoZLError`, and the quantizer nodes then raise
  `ModuleNotFoundError` for openzl. `Noise.recipe` refuses booleans and
  non-finite bounds, and `profile(prior="id")` reports its prior as `"none"`.
- R and Julia `profile` also report `prior = "id"` as `"none"` instead of
  printing "id + id".
- R `geozl_compress` refuses a graph whose `dtype` field was edited, which made
  it read past its input. Refusals with codes 21 and 30 also have class
  `geozl_invalid` and carry the code. A frame declaring more bytes than an R
  vector holds is a `geozl_error`, and `nodata` without a dtype or with
  `as = "raw"` is refused.
- Julia frames no longer keep the whole compress bound alive, a frame
  declaring more than Julia can allocate throws `GeoZLError`, and the long
  calls are GC-safe on Julia 1.12 and later.

## [0.33.0] - 2026-11-16

### Breaking

- Python, R and Julia now agree on shared argument checks and error categories.
  Frame bytes are unchanged.
- `lanes` and `planar>zigzag>lanes` limit decoded tiles to 256 MiB. Larger
  tiles need splitting; the frame layout is unchanged.
- R uses `dtype` instead of `datatype` in graph, profile, decompress and their
  results. Profile metadata uses `dims` and no longer has `itemsize`.
- Julia graphs are `Graph{T}`; `eltype(g)` returns `T`, and graphs and profiles
  expose `dtype`.
- Python requires whole-number widths and plane counts from 1 to 4294967295,
  and repetitions from 1 to 2147483647. Text rejects NUL characters; `verify`
  must be boolean, and `nodata` must fit the sample type.
- Library failures carry the ZL code through `GeoZLError` in Python and Julia
  and `geozl_error` in R. Codes 21 and 30 mean an invalid request in graph,
  compress and profile; a corrupt frame remains a library error.
- R and Julia profile now report the first failure when every recipe fails.
  Julia also uses `ArgumentError` for invalid inputs and output-size limits.
- Julia error messages start with `GeoZL.`; R and Julia compression errors
  include the method name.

### Added

- Python `compress` takes the graph by position too, as R and Julia do, and
  Julia `compress` takes it by name too.
- Graphs report `itemsize` in R and Julia, and a Python `Graph` prints its
  method, dtype, row width, planes and error as R and Julia print them.
- Julia lossless graphs accept 1-, 2-, 4- and 8-byte primitive values other
  than pointers, and compatible `Complex` values. Structs are rejected.
  `coeffs` also accepts a tuple of vectors.
- Julia writes the normalized error with Python's float spelling, such as
  `LINEAR:MAX_ERROR=2.0` and `1e+20`.

### Changed

- Updated the Python, R and Julia API pages and binding guides with the new
  argument rules, error types and examples.
- On x86, the GPU planner for `lanes` frames uses POPCNT for bitmap counts
  when available, with an inline fallback for older CPUs.

### Fixed

- R warns when an int64 or uint64 sample loses precision as a double, and
  stays quiet when the conversion is exact.
- Python refuses frames that decode to fewer bytes than declared.
- R validates `nodata` and `max_output_size`; Julia refuses a float16 sentinel
  on decompress.
- Corrupt frames remain library errors even when OpenZL reports code 30.
- R maps every NaN to `NA` when `nodata = NaN`.
- Python rejects fractional integer sentinels such as `Fraction(1, 2)`.

## [0.32.0] - 2026-11-10

### Breaking

- `planar_zigzag_pfor` changes its payload layout under CTid `0x72D710`.
  The previous layout is no longer supported. Regenerate existing frames before
  upgrading.
- `geozl.lossless.planar_zigzag_pfor_bound` now takes
  `(nb_elts, elt_width, width, planes=1)`. The C function
  `planar_zigzag_pfor_bound` now takes
  `(nbElts, eltWidth, width, planes)`. Pass the raster geometry when computing
  the bound.
- Rename the codec `transpose_pivco` to `lanes` and the fused codec
  `planar_zigzag_transpose_pivco` to `planar_zigzag_lanes`. Recipes end in
  `lanes` at every element width, as in `id>lanes` and `planar>zigzag>lanes`,
  and the `transpose>pivco` and bare `pivco` terminals are gone. The C names
  follow, `geozl_node_lanes`, `geozl_node_planar_zigzag_lanes`,
  `GEOZL_CTID_LANES` and `GEOZL_CTID_PLANAR_ZIGZAG_LANES`. CTids `0x72D713` and
  `0x72D712` and the frame format are unchanged, so existing frames decode.
- Remove `geozl_node_planar_zigzag_pivco` and `GEOZL_CTID_PLANAR_ZIGZAG_PIVCO`;
  use the `planar_zigzag_lanes` names.
- Merge `geozl_gpu_decode_ex` into `geozl_gpu_decode`, which now takes the
  `forceHost` argument before `error`. Pass `NULL` for automatic routing.
- Readers refuse the quantizer value layouts written by 0.14 to 0.18: every
  `quant_linear` values frame, and floating-point `quant_log` and `quant_sqrt`
  values frames. Integer `quant_log` and the integer `quant_sqrt` fallback are
  unchanged.
- Every recipe writes OpenZL frame format 27, so frames need an OpenZL 0.3
  reader. `geozl.coeffs` reports an error on a frame older than format 22
  instead of reporting no coefficients.
- The quantizer recipe parsers refuse `STORE` as an unknown key.
- `geozl_2d_frame_dsize_c` returns 0 or a `ZL_ErrorCode` and writes the size to
  a new `outSize` argument, so an empty frame and an unreadable one no longer
  both read as size 0. The R, Julia and WASM bindings report an unreadable frame
  from this call.
- `geozl_2d_grid_c` names its first argument `prior`, the profiler prior it has
  always taken.
- `geozl.lossless.DeltaW` takes only `width`. The codec reads only to the left
  and its header carries no plane count, so the `planes` argument it refused
  is gone.
- `geozl.Graph` and `geozl.ProfileResults` raise `TypeError` when called. They
  stay exported for `isinstance` and annotations, and `graph` and `profile`
  make them.
- The raw payload helpers move into `geozl.lossless` as `pfor_bound`,
  `pfor_encode`, `pfor_decode`, `planar_zigzag_pfor_bound`,
  `planar_zigzag_pfor_encode` and `planar_zigzag_pfor_decode`, in place of
  `bound`, `encode` and `decode` on the `pfor` and `planar_zigzag_pfor`
  submodules.

### Added

- `geozl_node_quant` builds a quantizer node from an error recipe and a sample
  raster, with the parse, SQRT fit and resolve `geozl_2d_graph_open_c` runs, so
  C callers no longer need the internal `quant_*_parse` and `quant_*_resolve`.
- `geozl_2d_compress_bound_c` returns an upper bound on every frame a compress
  call writes. Python, R, Julia, WASM and `geozl_2d_bench_c` size their output
  with it in place of a 1024 plus 1.5 times guess.
- Docstrings for every codec node and decoder in `geozl.lossless` and
  `geozl.lossy`.

### Changed

- GPU decoding of `planar>zigzag>pfor` now processes complete frames on the
  device and is faster. These frames no longer fall back to the host for small
  planes or CUDA grid limits. Malformed frames fail immediately on Metal and
  report on a later call or `geozl_gpu_synchronize` on CUDA.

### Removed

- Golden frames written by 0.13, 0.14 and 0.18.

### Fixed

- `geozl.register_decoders` raises `ModuleNotFoundError` naming `openzl` when
  the package imported without it, instead of a `NameError`.
- `geozl.lossy.QuantSqrt` refuses a recipe without `A` and `B` with a
  `ValueError` when built, instead of a `RuntimeError` from `cctx.compress`.
- The `geozl.compress` docstring, the API page and the C header state the lossy
  domain check exactly. Integer `LINEAR` and every `LOG` grid span the whole
  dtype, so only the sign is checked there.
- The WASM `decompress` reads a frame that decodes to zero bytes instead of
  calling it unreadable.

## [0.31.0] - 2026-11-05

### Changed

- Pin OpenZL to upstream `dev` commit `b7f498b`, where OpenZL landed its
  abort and logging hooks (#1253), in place of the PR snapshot `000f69b`.
  OpenZL's `range_pack` fix (#1245) had already landed. The new pin also
  includes OpenZL's later bitSplit and decompression changes.

## [0.30.0] - 2026-11-05

### Added

- `geozl/gpu.h` joins the supported C source API. The macOS wheel now includes
  the Metal runtime.
- Golden frames for the fused `planar_zigzag_pfor` and `med_zigzag` layouts.

### Changed

- Update the OpenZL submodule from v0.3.0 to upstream commit `000f69b`.
  OpenZL provides the `range_pack` header-write fix (with unchanged frame bytes)
  and the configurable abort and logging hooks; GeoZL consumes these upstream
  fixes without modifying OpenZL.

### Fixed

- The R package uses OpenZL's upstream hooks to route aborts through
  `Rf_error()` and logs through the R console. It no longer suppresses GCC's
  `-Wstringop-overflow` warning.
- The R source package excludes OpenZL's unused GNU Makefiles; `R CMD check`
  now passes its compiled-code and Makefile checks without warnings.
- GPU decode sends PFOR and PivCo frames whose payload another codec expands,
  such as `pfor>zstd`, to the host instead of failing the call.
- PivCo decoders reject counts above `UINT_MAX`, as their encoders do, so a
  small frame cannot request an unbounded allocation.

## [0.21.1] - 2026-11-05

### Changed

- CUDA decode calls on one stream can overlap. Keep the target alive until its
  work finishes. The decoder now uses two pinned staging arenas.
- Capture threads also plan their frames. On CUDA, eligible whole frames decode
  directly into the target.

## [0.21.0] - 2026-11-03

### Changed

- `geozl.profile` raises the reason when every recipe fails instead of returning
  no rows.
- `graph`, `compress`, `profile` and the raw PFOR helpers refuse object arrays.
- `lossless.Nodata` raises when `dtype` is given without `value`.
- LINEAR and SQRT charge more rounding, so f16 and f32 frames can differ from
  earlier ones. Older frames still decode.

### Added

- `geozl_gpu_decode_ex` accepts a per-frame `forceHost` array to decode selected
  frames on CPU before copying them to GPU memory.

### Removed

- The four decode-only codecs ported from pcodec, `binoffset`, `intmult`,
  `floatquant` and `floatmult`, and their retired writer stubs. CTids `0x72D708`
  through `0x72D70B` remain reserved; frames using them are no longer decoded.
- The Python package's sdist settings. Releases publish wheels only, and that
  sdist could not build a wheel.

### Fixed

- `geozl_2d_graph_open_c`, `geozl_2d_compress_c` and `geozl_2d_bench_c` refuse a
  lossy recipe whose dtype width differs from `eltWidth`. The scan read past the
  end of `src`.
- The same functions report an unknown `nodataMode` as `parameter_invalid`.
- `GEOZL_USE_SYSTEM_OPENZL` configures against an OpenZL install, whose exported
  targets need zstd and LZ4 found first.
- A `libgeozl` built on the vendored OpenZL no longer exports the symbols of the
  zstd and LZ4 it links.
- A static CMake build defines `GEOZL_STATIC` for its consumers, so Windows
  consumers no longer ask for `dllimport`.
- `GEOZL_BUILD_FUZZERS` with `GEOZL_BUILD_FULL=OFF` fails at configure instead of
  building no fuzzers.
- Notices now cover xxHash and pdqsort in `libgeozl`, musl and the Emscripten
  runtime in the npm package, and divsufsort and JoinPaths in the R source
  package.
- LINEAR charges f16 and f32 subnormal rounding, so tight bounds hold.
- LOG refuses integer bounds that need 2^53 or more levels, and a graph built
  without negatives refuses `-inf` under a nodata sentinel too.
- SQRT on f16 charges its binary32 rebuild. SQRT on f32 holds its bound near
  `-A/B` by using binary64 or refusing. SQRT refuses a step too small to square
  when resolving, and floors stored signed integers under the nonnegative flag.
- Recipes refuse subnormal numbers, hex included.
- `quant_sqrt_fit` and `quant_sqrt_accum_solve` refuse a null output, and `blocks`
  counts blocks measured rather than blocks kept.
- `delta_n`, `planar`, `planar_zigzag`, `med`, `med_zigzag`, `average` and
  `wp_static` frames over an empty stream decode.
- `wp_static_encode` refuses a shift of 64 or more.
- Planar GPU recipes with planes under 256 samples, and on CUDA shapes past the
  grid limits, decode through host staging instead of failing the batch.
- PFOR padding tasks no longer read unchecked payload bytes on the GPU.
- `geozl_gpu_decode` decodes multi-chunk frames entirely on the host before
  copying samples to the device, even when the first chunk uses a GPU codec.
- Python decoders refuse deinterleave lanes of unequal width or length and
  `delta_w` headers with a plane count, as C does.
- `geozl.decompress` reads frames of empty rasters. `graph` raises `ValueError`
  for planes over zero-width rows. `fit_noise` raises `ValueError` on an empty
  stack.
- R and Julia decode frames with zero output; R also compresses empty rasters.
- Any NumPy float NaN selects NaN mode, and NumPy sentinels outside an integer
  dtype raise `OverflowError`.
- `lossless.Nodata` keeps every NaN payload with the content checksum on.
- Julia accepts an array with a `Missing` eltype and no missing values without
  `nodata`.
- In the npm package, `wasmUrl` and `locateFile` accept URL objects, as declared.
- The API page names the recipes behind its numbers, labels its scatter as an
  older snapshot, and credits the Copernicus DEM.

## [0.20.0] - 2026-11-01

### Added

- A CUDA and Metal batch decoder for one- and two-byte PFOR and PivCo frames,
  with per-frame host fallback for other codecs.
- Fixed lane formats for planar and non-planar PivCo recipes, so their layout
  no longer depends on OpenZL's codec selection.

### Breaking

- Frame compatibility starts with this release. Earlier frames remain useful
  as regression fixtures but are outside the compatibility contract.
- Removed the development-only `blocked_transpose_zstd` codec. Its CTid remains
  reserved.
- `planar>zigzag>pivco` accepts one-byte elements. Wider elements use
  `planar>zigzag>transpose>pivco`.

## [0.20.0-alpha.3] - 2026-11-01

### Changed

- Removed the decoder check that compared intermediate stream sizes with final
  frame outputs. OpenZL graphs may legitimately make an intermediate stream
  larger than every output.

## [0.20.0-alpha.2] - 2026-11-01

### Fixed

- PivCo and PFOR decoders reject an internal element count larger than the
  frame's declared output before allocating memory.

### Breaking

- Frame compatibility starts with 0.20.0. The retired
  `blocked_transpose_zstd` experiment and its decoder were removed; CTid
  `0x72D70E` remains reserved.

## [0.20.0-alpha.1] - 2026-10-31

### Added

- `transpose_pivco` (CTid `0x72D713`) gives non-planar `pivco` recipes a fixed,
  GPU-readable lane format.
- `geozl/gpu.h` decodes a batch of frames into CUDA or Metal memory. Frames
  whose last codec is PFOR or PivCo, with one- or two-byte elements, decode on
  the device; the rest decode on the host into page-locked memory. Copies then
  place strided rectangles of samples into the caller's memory. Builds with
  `GEOZL_BUILD_GPU` carry their kernels, so they need no Slang.

### Changed

- The GPU path refuses PivCo frames with blocks under 1024 symbols, which would
  plan far more than they decode. GeoZL writes 32768-symbol blocks.
- The R package now reports that webR is unsupported instead of entering an
  OpenZL build that cannot target wasm32.
- PivCo recipes now use GeoZL's fixed lane format: each lane is PivCo or byte
  PFOR. They no longer depend on OpenZL choosing FSE, bit-pack or store from the
  input values.
- Renamed `planar_zigzag_pivco` to `planar_zigzag_transpose_pivco`. The old C
  function and CTid names remain as aliases.

### Breaking

- `planar>zigzag>pivco` now accepts only one-byte elements. For wider elements,
  use `planar>zigzag>transpose>pivco`. Existing CTid `0x72D712` frames remain
  readable; only the recipe spelling changed.
- Non-planar recipes ending in `pivco` or `transpose>pivco` now write CTid
  `0x72D713`. Readers from 0.19 reject these new frames; current readers still
  decode the standard-node frames written by 0.19.

## [0.19.0] - 2026-10-08

### Added

- `planar_zigzag_pivco` (CTID `0x72D712`), selected by
  `planar>zigzag>pivco`. It fuses planar prediction, Zigzag and byte-lane
  splitting, then uses PivCo or byte PFOR per lane. Frames require a 0.19 reader.
- `pivco` and `transpose>pivco` terminals. Each stream, the byte lanes for
  `transpose>pivco` and the 1-byte residual for `pivco`, goes to OpenZL 0.3's
  PivCo Huffman unless one value holds more than half of it, which goes to
  `entropy`. PivCo decodes faster, but Huffman spends at least a bit per
  symbol, so the dominated streams keep FSE. Their frames use OpenZL format
  27 and need a reader on OpenZL 0.3.
- `sparse` terminal for streams dominated by one value. It uses OpenZL's
  `sparse_num` codec and writes format 27 frames.
- Alpha support for Linux arm64, macOS x86-64, Windows x64 and arm64, and
  wasm64, built and tested in CI. No wheels are published for them yet.
  OpenZL publishes no Python wheel for these platforms, so there the package
  installs without `openzl` and runs the high-level API on the OpenZL inside
  `libgeozl`. `geozl.lossless` and `geozl.lossy` need `openzl` built from
  source.
- A wasm64 ES module with a JavaScript API for compression and decompression,
  published to npm as `@asterisk-labs/geozl`. It needs Node.js 24 or newer.
- R and Julia bindings for graph selection, compression, decompression,
  profiling and frame coefficients. Both write the same frames as Python.
- Release artifacts for GeoZL.jl on Linux x86-64 and macOS arm64.

### Changed

- OpenZL 0.3.0, and the Python package depends on OpenZL 0.3.x. Its decoders
  refuse crafted ROLZ and LZ streams that OpenZL 0.2 read out of bounds.
- Frames are written at OpenZL format 24, not the 27 OpenZL 0.3 defaults to, so
  0.18 readers still decode them. Readers accept formats up to 27.
- `quant_linear` no longer needs 128-bit integer arithmetic and now vectorizes
  the narrow integer paths.
- `quant_sqrt` uses a lookup table when decoding 8- and 16-bit integer indices.
- `geozl_node_nodata` uses `radius` in NaN mode: zero keeps distinct NaN
  payloads on a lossless path, while a nonzero radius masks every NaN before a
  lossy stage.

### Fixed

- Lossless NaN handling preserves payload bits, avoiding checksum failures.
  Older mixed-payload frames still need `verify=False`; discarded payloads
  cannot be recovered.

### Breaking

- Removed `STORE` from lossy recipes and `store=` from `Noise.recipe`. Stream
  layout is now selected by dtype and index range. Frames written by 0.14–0.18
  remain readable.
- Floating-point inputs no longer use integer-preserving value grids. Use an
  integer dtype when exact whole-number reconstruction is required.

## [0.18.0] - 2026-09-20

### Added

- `med_zigzag`, a fused implementation of `med>zigzag`. It applies the Zigzag
  mapping while producing the MED residuals, without an intermediate residual
  array, and undoes it inside the reconstruction on the way back.

### Changed

- `med` decodes four rows at a time, each one column behind the row above, so
  their dependency chains run concurrently. Its median is written with masks to
  keep the select off unpredictable branches. `med_zigzag` shares that
  traversal.
- MED candidates use `med_zigzag` in the two-dimensional graph builder.
  Explicit graphs can still use the individual codecs.
- Frames written with `med_zigzag` require a reader that knows its codec ID.
  New readers continue to accept frames produced by earlier releases.

## [0.17.0] - 2026-09-19

### Fixed

- Lossy compression no longer turns valid samples into NoData when quantization
  lands on the sentinel. NaN encoding is unchanged.

### Changed

- `geozl_node_nodata` now takes the raster dtype and the maximum error of the
  following stages. The Python API is unchanged.

## [0.16.0] - 2026-09-01

### Added

- `planar_zigzag`, a fused implementation of `planar>zigzag`. It applies the
  Zigzag mapping while producing the planar residuals, without an intermediate
  residual array.
- `planar_zigzag_pfor`, a fused implementation of
  `planar>zigzag>pfor`. It reconstructs one PFOR block at a time during decode
  instead of allocating transformed copies of the complete input.

### Changed

- Planar candidates use `planar_zigzag` in the two-dimensional graph builder.
  Candidates ending in PFOR use `planar_zigzag_pfor`. Explicit graphs can still
  use the individual codecs.
- The `planar_zigzag_pfor` encoder walks planes, rows and columns directly while
  filling PFOR blocks. This avoids recomputing row and plane positions for every
  sample.
- Prefix-sum kernels update their carry from the sum of the current vector,
  shortening the dependency between consecutive vectors.
- PFOR decoding includes scalar fast paths and SIMD unpackers selected by value
  width and packed bit width. Its block encode/decode entry points are shared
  with `planar_zigzag_pfor`.
- Frames written with the new fused codec require a reader that knows its codec
  ID. New readers continue to accept frames produced by earlier releases.

## [0.15.1] - 2026-08-30

### Fixed

- `quant_linear` accepts all-zero integer and floating-point domains. Zero is a
  finite sample and defines a valid grid; only domains without any finite
  sample are rejected.

## [0.15.0] - 2026-08-22

### Added

- Frames can carry application-defined `int32` vectors through
  `compress(..., coeffs=...)` and `geozl.coeffs(frame)`. They are stored in the
  header comment and can be read without decompressing the payload.
- C APIs pack, parse, attach and extract coefficient vectors. The blob format
  does not depend on OpenZL and is limited to its 10000-byte comment field.

## [0.14.0] - 2026-08-17

### Changed

- **Wire format.** An integer `quant_linear` frame now carries the grid index by
  default rather than the reconstructed value. The two describe the same grid,
  the same levels and the same bound; only the stream contents move. The index
  is `step` times smaller, which every terminal that charges for magnitude was
  paying for: on the benchmark raster at `MAX_ERROR=100`,
  `planar>zigzag>pfor` goes
  from 4.08x to 9.37x and decodes faster because there is less to unpack. An
  entropy terminal is unaffected, since its cost is the distribution and
  scaling every value by a constant does not change it. `STORE=VALUES` keeps
  the old contents and a decode that is a copy.
- **0.14.0 is the compatibility baseline.** A 0.13.x reader refuses a 0.14.0
  integer lossy frame rather than misreading it. See
  [compatibility](docs/compatibility.md), which also gains a checklist for
  changing the wire format of a codec that already ships.
- An integer frame now needs a whole step under either storage mode, which is
  the positive rule replacing "an integer frame storing indices is corrupt".
  Without it a forged header could declare a fractional step and leave the two
  ends on different grids in silence.
- This spends the one bit of redundancy an integer frame had. Flag bit 1 used to
  be implied by the dtype, so a flip in it was caught; now both values are legal
  and the frame checksum is what remains. `verify=False` skips that checksum.
- `STORE=INDEX` on integer input for `quant_log` is now **refused** instead of
  silently ignored. Rebuilding a level and then rounding it to a whole number
  spends both the index arithmetic budget and the rounding budget, and the grid
  charges for only one, so serving the request would overrun the declared bound.

### Fixed

- `quant_linear` refuses an error whose grid step overflows its frame header,
  instead of returning parameters its own kernels reject.

### Added

- `pfor`, a lossless terminal for fixed-width integer streams.
- `STORE=INDEX` for integer input on `quant_sqrt`, where it is requested rather
  than inherited: a sqrt index grows as the bound tightens instead of being held
  down by the sample, so a tight recipe on a narrow element is refused rather
  than made the default. The grid does not move with the choice.
- Golden frames for integer lossy output in both storage modes, across all three
  quantiser families. There were none before, so the wire form this release
  changes was the one form CI did not pin.
- Short Python error forms: a number selects `LINEAR`, a percentage string
  selects `LOG`, and zero selects lossless compression.
- `profile` returns list-like `ProfileResults`; printing it includes the input,
  benchmark settings and ranked graph table.

### Removed

- `store_lo` from the high-level 2D recipe grid.

## [0.13.1] - 2026-08-15

### Fixed

- Wheels include the required third-party licence notices.
- Linux wheels use the x86-64 baseline advertised by their platform tag.

### Added

- `max_output_size` for limiting Python decompression allocations.
- Compatibility fixtures for frames written by 0.13.0.

### Changed

- CI covers Python 3.11 through 3.14.
- Fuzz replay starts from versioned inputs when its cache is empty.
- Python depends on OpenZL 0.2.x.
- The package classifier moves from Alpha to Beta.

## [0.13.0] - 2026-08-15

### Fixed

- Python decoders accept the plane count in stacked predictor frames.

- Reused lossy graphs reject tiles outside their opening domain instead of
  silently saturating them. Declared NoData values are excluded from the check.

### Added

- Frame compatibility policy for releases beginning with 0.13.0.

- Stable C source API policy and a check for the 0.13 public signatures.

- Private vulnerability reporting instructions in `SECURITY.md`.

- Low-level Python predictor nodes accept `planes`, matching their C nodes.

- `fuzz/binding_fuzzer.c` builds valid frames around fuzzed codec headers and
  streams. `make fuzz-replay` runs saved corpora; `make fuzz-check` runs a new
  campaign and fails when libFuzzer writes a finding.

## [0.12.0] - 2026-08-14

### Added

- Stacked planes. The five predictors that read the row above (`planar`,
  `delta_n`, `average`, `med`, `wp_static`) take a plane count and restart at
  each boundary, so a `(B, Y, X)` cube is predicted band by band. Nothing is
  predicted across planes. `delta_w` only reads to its left and is unchanged.

- `geozl.graph(cube, method)` infers the count from the first axis, so a cube
  needs no new argument. `planes=` overrides it, and `profile` takes it too.

### Changed

- The five codec headers grow an optional trailing `uint32`, written only above
  one plane. A four byte header (thirteen for `wp_static`) still means one
  plane, so frames written by earlier versions decode byte for byte.

### Breaking

- `geozl_node_planar`, `geozl_node_delta_n`, `geozl_node_average`,
  `geozl_node_med` and `geozl_node_wp_static` take a `planes` argument, and
  `geozl_2d_compress_c`, `geozl_2d_graph_open_c` and `geozl_2d_bench_c` take one
  after `width`. Pass `1` for the old behaviour.

## [0.11.0] - 2026-08-08

### Changed

- The nodata codec header is the bit pattern and nothing else. One shape on the
  wire needs no code to tell shapes apart, and no count, since the values stream
  already carries it.

### Breaking

- The `all valid` and `all hole` wire codes are gone. A clean tile now writes a
  mask of all valid, which codes to nothing, and an all hole tile fills to two
  constant streams the backends collapse. 0.10.0 frames using either code no
  longer decode.
- The codec refuses an empty tile, at both readers. It used to write one the
  decoder could not read back.
- `nodata_broadcast` is gone, and with it the sample count the header carried.
  That count was the one number a nodata frame declared about itself, so the
  check that caught an overflowing one goes too, and a forged nodata header has
  nothing left to lie about.

## [0.10.0] - 2026-08-07

### Added

- `geozl.graph`, one built graph for many tiles. `compress` registered every
  node and built the DAG on each call, so a raster cut into 400 tiles paid for
  400 compressors. The handle owns the compressor and the CCtx and frees them
  with `ffi.gc`.
- `geozl_2d_graph_open_c`, `geozl_2d_compress_graph_c` and
  `geozl_2d_graph_close_c`, which are `geozl_2d_compress_c` split in two.
- `categorical` terminal. One pass takes the share the dominant symbol holds and
  routes to `constant` at 1, `field_lz` above 0.95, `entropy` below. A cloud
  mask sits near 0.97 and a land cover map near 0.50, so no fixed backend serves
  both. A function graph, so the frame records the arm and there is nothing to
  register on decode.
- `test_graph.py` and `test_categorical.py`.

### Changed

- The grid is 56 recipes, 32 at one byte per element. `categorical` applies at 1
  or 2 bytes, refused at build rather than in the branch, so it does not apply
  or not by what the tile happens to hold.

### Breaking

- `geozl.compress` takes `graph` and nothing else. The recipe, the width, the
  error recipe and the nodata declaration moved to `geozl.graph`.
- `geozl.decompress` returns flat `uint8`, without `dtype` and `width`. The
  caller finishes with `.view(dtype).reshape(shape)`.
- `geozl.profile` takes `prior`, not `method`. The word named a full recipe in
  one call and a predictor family in the other.
- A lossy graph freezes the plan cut against the raster it was built on, since
  the quantizer parameters are part of the graph. A tile reaching past that
  raster quantizes on the wrong grid, and one holding negatives where the raster
  had none decodes floored at zero. Pass the product, not the first tile.
- `geozl_terminal` codes after `zstd` shift by one. Nothing persists them.

## [0.9.0] - 2026-08-06

### Fixed

- `geozl.profile` reported a frame four bytes under the one `geozl.compress`
  writes, because the bench turned the content checksum off and compress does
  not. The ratio it ranks by is now the size you get, to the byte.
- The timed region covered creating the compressor and the DCtx, registering
  every node, graph and decoder, and refitting a curveless SQRT recipe, all on
  every rep. Compression and decompression are now an open, a run and a close,
  and the bench times reps of the run.
- A rep that finished inside a clock tick left the timing at zero, which macOS
  reaches at a microsecond. The bench falls back to the whole run over `reps`,
  and a throughput that is still unresolvable comes back as `inf`.
- `geozl_2d_bench_c` returned from `reps == 0` and from a failed allocation
  without touching `errCtx`. `geozl.profile` turned `reps=0` into an empty table
  and now raises.

### Added

- `verify` on `geozl.decompress` and `geozl_2d_decompress_c`, default on. Off
  skips both checksum verifications, worth 1 to 30 per cent of decode. It cannot
  add a checksum a frame does not carry.
- `verify` on `geozl.profile`, default off, which moves the decode column only.
- `checksum` on `geozl_2d_bench_c`. A bench that drops it stops measuring the
  frame compress writes. `geozl.profile` leaves it on.
- A `bytes` column on every `geozl.profile` row.

### Breaking

- `geozl_2d_decompress_c` takes `int verify` between `outSize` and `errCtx`.
- `geozl_2d_bench_c` takes `int checksum, int verify` between `reps` and
  `compSize`.

## [0.8.1] - 2026-08-04

### Fixed

- A declared nodata sentinel crossed into C as a `double`, so any int64 or
  uint64 value past 2^53 arrived truncated and masked nothing. It crosses as
  bits now.
- `geozl_row_width` folded a width past `nbElts` to one row instead of refusing
  it, so a forged header decoded into a different raster and still returned
  success. The fold moved to the encode side.
- The sdist reached the README through `../../`, which `pip` refused as a path
  traversal, and `testpaths` and the sdist `include` both named `tests` rather
  than `test`.
- ruff was configured in 0.8.0 and never run, and the notebook called `geozl`
  two cells before importing it. The fuzz seed corpus is unchanged.

### Added

- `test_cross_reader.py`. Every codec is written twice and nothing compared the
  two. Flipping the wire format leaves the 999 tests in `test_codecs.py` green
  and fails 68 of these.
- `test_cdef.py`, which diffs the hand written cdef in `_ffi.py` against the
  headers. ABI mode verifies nothing, so drift corrupts memory instead of
  raising.
- `py.typed` with the public entry points annotated, plus ruff, mypy and a
  `sanitize-full` job in CI. The existing sanitizer job is `FULL=OFF`, which
  leaves `2d.c` uncovered.

### Changed

- The sentinel conversion has one implementation, in `_dtype.py`, and a NaN
  sentinel takes the automatic path rather than matching one payload.
- ruff and mypy read one config each from the repository root, and neither walks
  into `extern`.

### Breaking

- `geozl_2d_compress_c` and `geozl_2d_bench_c` take `uint64_t nodataBits` where
  they took `double nodataValue`.
- A 0.8.0 frame written through the low level API with a row width of 0 or past
  the tile is refused. Frames from `geozl.compress` are unaffected.
- `nodata=3.5` on an integer tile raises instead of truncating, and one outside
  the dtype raises `OverflowError`.

## [0.8.0] - 2026-08-04

### Added

- `quant_log` codec, CTid `0x72D782`. Relative error bound, `LOG:MAX_ERROR=P%`.
- `quant_sqrt` codec, CTid `0x72D783`. Bound follows sensor noise `a + b*x`,
  `SQRT:MAX_ERROR=VN`, with `geozl.lossy.fit_noise` to measure the curve once
  over a stack so neighbouring tiles share a grid.
- `nodata` codec, CTid `0x72D70C`. Splits a tile into values and a validity
  mask in the spirit of GDAL, either by detecting NaN or by a declared sentinel.
- High-level Python API, `geozl.profile`, `geozl.compress` and
  `geozl.decompress`. Profile ranks the candidate graphs once, compress runs the
  one you name.
- Error recipes, `LINEAR:MAX_ERROR=V`, `LOG:MAX_ERROR=P%` and
  `SQRT:MAX_ERROR=VN`, shared by compress, profile and bench.
- C entry points `geozl_2d_decompress_c`, `geozl_2d_frame_dsize_c`,
  `geozl_2d_bench_c` and `geozl_2d_grid_c`.
- Six graph terminals where there was one, crossed with eight predictor
  branches. `entropy`, `field_lz`, `zstd`, `transpose>entropy`,
  `transpose>zstd`, `store_lo`.
- Runtime AVX2 dispatch, reported by `geozl.simd_info()`.
- C test suite under `test/`, seven new pytest files, and five new libFuzzer
  harnesses that drive the codecs directly and assert the bound. Coverage went
  from 38% to 97%.
- Documentation site under `docs/`, with a page per codec and a notebook.

### Changed

- The wheel ships `libgeozl` as well as the kernels, so `geozl.compress` works
  from a plain `pip install`.
- x86 release baseline raised to `-march=x86-64-v2`. AVX2 stays a runtime
  choice.
- `-ffp-contract=off` on geozl targets, so a `quant_sqrt` frame rebuilds to the
  same bits on arm64 as on x86.
- Quant encode precomputes the forward map for narrow integer inputs, and
  `quant_linear` decode is vectorized.
- CI caps the ISA by `GEOZL_SIMD` rather than compiler flags, so the sse2 and
  avx2 jobs exercise the two paths of the same binary the wheel ships.

### Removed

- The `"full"` method. There is no brute force sweep on the compress path,
  `geozl.profile` picks the graph instead.
- Python bindings for the pcodec-derived family, `BinOffset`, `IntMult`,
  `FloatQuant` and `FloatMult`. The C codecs stay registered so old frames still
  decode.
- `register_decoders` on `geozl.lossless` and `geozl.lossy`. Use
  `geozl.register_decoders`.
- The root `SPEC.md`. Each codec carries its own `spec.md`.

### Fixed

- Predictor kernels read past the end of a buffer when `width` did not divide
  `nbElts`. The geometry is rejected up front now and the kernels return `int`.
- The `wp_static` trainer kept its histograms in a `static` buffer, which two
  threads compressing at once shared.
- Codec headers were written as native integers, so a frame could not cross
  endianness.
- `nodata` marked only the NaN samples matching the first payload it saw, and
  sent a full mask even when nothing or everything was missing.
- Undefined behaviour in the quantizers found by the new fuzzers, including a
  float to int cast in `quant_log`, the u64 decode table, unclamped warped
  reconstructions, and a parameter set `quant_linear` accepted at one end and
  refused at the other.
- OpenZL errors were swallowed by the bindings instead of propagated.

### Breaking

- `quant_linear` moved from CTid `0x72D780` to `0x72D781`, and its header grew
  from 9 to 10 bytes. `0x72D780` is retired rather than reused, so a 0.7.x lossy
  frame fails to find a decoder instead of being read by the wrong one.
- Lossless frames written on a big-endian host by 0.7.x do not read here.
- `geozl_2d_compress` is replaced by `geozl_2d_compress_c`. It returns an error
  code rather than a `ZL_Report`, `method` is now a full graph recipe name, and
  `max_error` is now an error recipe string. `GEOZL_2D_LOSSLESS` is gone.
- `geozl_node_quant_linear` takes a resolved `quant_linear_params *` instead of
  a `double`.
- `geozl.lossy.QuantLinear` takes a recipe string instead of a float, so
  `QuantLinear(0.5, dtype)` becomes `QuantLinear("LINEAR:MAX_ERROR=0.5", dtype)`.

## [0.7.0] - 2026-07-15

First release.

### Added

- Six lossless spatial predictors, `delta_w` `0x72D701`, `delta_n` `0x72D702`,
  `planar` `0x72D703`, `med` `0x72D705`, `average` `0x72D706` and `wp_static`
  `0x72D707`, plus `deinterleave` `0x72D704` for two-lane interleaved streams.
- Four lossless codecs ported from pcodec, `binoffset` `0x72D708`, `intmult`
  `0x72D709`, `floatquant` `0x72D70A` and `floatmult` `0x72D70B`.
- One near-lossless codec, `quant_linear` `0x72D780`, a uniform grid under an
  absolute error bound.
- `geozl_2d_compress`, which sweeps the predictors with an OpenZL brute force
  selector and keeps the smallest frame.
- Python bindings for every codec, placeable in an `openzl.ext` graph, plus
  `register_decoders` for reading frames back.
- A libFuzzer harness over the decode path.

[Unreleased]: https://github.com/asterisk-labs/geozl/compare/v0.41.0...HEAD
[0.41.0]: https://github.com/asterisk-labs/geozl/compare/v0.40.0...v0.41.0
[0.40.0]: https://github.com/asterisk-labs/geozl/compare/v0.39.0...v0.40.0
[0.39.0]: https://github.com/asterisk-labs/geozl/compare/v0.38.0...v0.39.0
[0.38.0]: https://github.com/asterisk-labs/geozl/compare/v0.37.0...v0.38.0
[0.37.0]: https://github.com/asterisk-labs/geozl/compare/v0.36.0...v0.37.0
[0.36.0]: https://github.com/asterisk-labs/geozl/compare/v0.35.0...v0.36.0
[0.35.0]: https://github.com/asterisk-labs/geozl/compare/v0.34.1...v0.35.0
[0.34.1]: https://github.com/asterisk-labs/geozl/compare/v0.34.0...v0.34.1
[0.34.0]: https://github.com/asterisk-labs/geozl/compare/v0.33.0...v0.34.0
[0.33.0]: https://github.com/asterisk-labs/geozl/compare/v0.32.0...v0.33.0
[0.32.0]: https://github.com/asterisk-labs/geozl/compare/v0.31.0...v0.32.0
[0.31.0]: https://github.com/asterisk-labs/geozl/compare/v0.30.0...v0.31.0
[0.30.0]: https://github.com/asterisk-labs/geozl/compare/v0.21.1...v0.30.0
[0.21.1]: https://github.com/asterisk-labs/geozl/compare/v0.21.0...v0.21.1
[0.21.0]: https://github.com/asterisk-labs/geozl/compare/v0.20.0...v0.21.0
[0.20.0]: https://github.com/asterisk-labs/geozl/compare/v0.19.0...v0.20.0
[0.20.0-alpha.3]: https://github.com/asterisk-labs/geozl/compare/v0.20.0-alpha.2...v0.20.0-alpha.3
[0.20.0-alpha.2]: https://github.com/asterisk-labs/geozl/compare/v0.20.0-alpha.1...v0.20.0-alpha.2
[0.20.0-alpha.1]: https://github.com/asterisk-labs/geozl/compare/v0.19.0...v0.20.0-alpha.1
[0.19.0]: https://github.com/asterisk-labs/geozl/compare/v0.18.0...v0.19.0
[0.18.0]: https://github.com/asterisk-labs/geozl/compare/v0.17.0...v0.18.0
[0.17.0]: https://github.com/asterisk-labs/geozl/compare/v0.16.0...v0.17.0
[0.16.0]: https://github.com/asterisk-labs/geozl/compare/v0.15.1...v0.16.0
[0.15.1]: https://github.com/asterisk-labs/geozl/compare/v0.15.0...v0.15.1
[0.15.0]: https://github.com/asterisk-labs/geozl/compare/v0.14.0...v0.15.0
[0.14.0]: https://github.com/asterisk-labs/geozl/compare/v0.13.1...v0.14.0
[0.13.1]: https://github.com/asterisk-labs/geozl/compare/v0.13.0...v0.13.1
[0.13.0]: https://github.com/asterisk-labs/geozl/compare/v0.12.0...v0.13.0
[0.12.0]: https://github.com/asterisk-labs/geozl/compare/v0.11.0...v0.12.0
[0.11.0]: https://github.com/asterisk-labs/geozl/compare/v0.10.0...v0.11.0
[0.10.0]: https://github.com/asterisk-labs/geozl/compare/v0.9.0...v0.10.0
[0.9.0]: https://github.com/asterisk-labs/geozl/compare/v0.8.1...v0.9.0
[0.8.1]: https://github.com/asterisk-labs/geozl/compare/v0.8.0...v0.8.1
[0.8.0]: https://github.com/asterisk-labs/geozl/compare/v0.7.0...v0.8.0
[0.7.0]: https://github.com/asterisk-labs/geozl/releases/tag/v0.7.0
