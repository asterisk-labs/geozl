# Working on the geozl repository

For changes inside `github.com/asterisk-labs/geozl`. Sources: `Makefile`,
`core/CMakeLists.txt`, `docs/adding-a-codec.md`, `docs/README.md`, `.github/workflows/`,
the test suites.

## Contents

1. Repository map
2. Setup, build and test commands
3. Test suites and the guards that matter
4. Adding a codec
5. Where validation belongs
6. The Python side of a codec
7. Documentation site rules
8. Conventions
9. CI, fuzzing and releases

## 1. Repository map

```text
core/
  include/geozl/        public headers: geozl.h, chain.h, ctids.h, dtype.h, coeffs.h, export.h, gpu.h, quant_*_params.h, wavelet_params.h
  src/api/              what a caller reaches
    2d.c                geozl_2d_compress_c, geozl_2d_bench_c, geozl_2d_decompress_c
    chain.c             names and rules of the codecs in a chain, the chains that profile tries
    chain_graph.c       builds the OpenZL graph of a chain
    quant.c             scans a tile for a quantizer, fits QuantSqrt, cuts the steps
    products.c          the groups of bands of each satellite product that has a name
    encoder_registry.c  geozl_node_* builders
    decoder_registry.c  kDecoders built from codec_list.h, compile-time CTid checks, geozl_register_decoders
    codec_list.h        GEOZL_CODECS, active codecs and lossy flags; GEOZL_GPU_CODECS, GPU folders
    gpu_decode.c        GPU batch decoder (GEOZL_BUILD_GPU)
    gpu_dlpack.c        DLPack objects over the memory it allocates
    gpu_sycl.c          targets that a SYCL queue reads, for PyTorch on Intel (GEOZL_BUILD_GPU)
  src/codecs/<codec>/   encode_<codec>_{kernel,binding}.{c,h}, decode_..., spec.md
                        (wavelet/ has its decoder in decode/, its encoder in encode/ and the
                        rules of its groups in groups.c)
    gpu/                Slang kernels in pfor, planar_zigzag_pfor, lanes, planar_zigzag_lanes and wavelet
                        <codec>_codec.c describes the kernels to the decoder
  src/legacy/           decoders of codecs that GeoZL no longer writes, kept until 1.0
  src/runtime/          CUDA, HIP, Vulkan and Metal, no codec in it; codec.h declares GeozlGpuCodec
  src/common/           simd.c/h, scan.h, vprefix.h, vshift.h, raster.h, endian.h, fail.h, fp.h, half.h, graph_num1to{1,2}.h, predictor_binding.h
  modules/              compiled Slang kernels, written by tools/build_gpu_modules.py
  CMakeLists.txt        codec discovery by file name
bindings/python/
  geozl/_ffi.py         hand-written cffi cdef (ABI mode) and library loading
  geozl/_chain.py       Chain and chain
  geozl/_chain_codecs.py GeoZL codec classes and CODECS
  geozl/openzl.py       OpenZL codec classes and CODECS
  geozl/_2d.py          profile, compress, decompress
  geozl/_codec.py       spatial_predictor and quantizer factories
  geozl/_error.py       GeoZLError and the class each ZL error code raises
  geozl/_gpu.py _gpu_array.py  GpuDecoder and the arrays that it returns
  geozl/_dtype.py _coeffs.py _simd.py
  geozl/lossless/ lossy/  one module per exposed codec
  test/                 pytest suites, golden/ frames and manifest
  pyproject.toml        hatchling, version from ../../VERSION
bindings/r/ bindings/julia/  R and Julia packages
tools/wasm/             JavaScript package, wasm64 and wasm32
tools/wavelet_tables/   fits the tables of the wavelet codec to images
bench/                  GPU benchmarks and the Makefile that runs test/gpu
contrib/blosc/          Blosc chunks with Zstd opened on the GPU, in no package
test/*.c                standalone C kernel tests (no OpenZL)
test/api/               C API tests that take an OpenZL compressor, built by bench
fuzz/                   libFuzzer harnesses, replay/ inputs kept in git
docs/                   static site (no build step), compatibility.md, c-api.md, adding-a-codec.md, notebooks/
extern/openzl           OpenZL submodule (commit `b7f498b`)
licenses/ NOTICE        vendored notices shipped in wheels
VERSION CHANGELOG.md    single version source and Keep a Changelog history
```

## 2. Setup, build and test commands

Requirements: Python 3.11+, a C11 compiler, Git, Make, CMake, Ninja.

```bash
python -m pip install cmake ninja numpy cffi openzl pytest ruff mypy
make submodules                 # git submodule update --init --recursive
make python FULL=ON             # build, stage libs into bindings/python/geozl/_lib, pip install -e
make test                       # test-c, then pytest bindings/python
ruff check .
mypy
```

| Target | What it does |
| --- | --- |
| `make` or `make python` | build, stage libraries, editable install, import smoke test |
| `make build` | CMake build only (`core/build`) |
| `make lib` | build and copy `libgeozl_kernels` and `libgeozl` next to the binding |
| `make test-c` | compile every `test/test_*.c` against all kernels and run them (no CMake, no OpenZL) |
| `make test` | `test-c` plus pytest |
| `make test-san` | both suites under ASan and UBSan in `core/build-san` |
| `make exhaustive` | C tests over every value of a type, and one tile above 4 GiB that takes 13 GB of memory (`GEOZL_EXHAUSTIVE=1`, minutes) |
| `make fuzz`, `fuzz-check`, `fuzz-replay`, `fuzz-build`, `clean-fuzz` | libFuzzer runs, CI-style check, replay of `fuzz/replay` and cached corpora |
| `make wasm`, `wasm-test`, `r`, `r-vendor`, `r-check`, `julia` | the other bindings (`make help`) |
| `make webgpu-test` | compare GPU and CPU pixels, or check WGSL in Chrome |
| `make install PREFIX=/opt/x` | `cmake --install` |
| `make clean` | remove builds, staged libraries, caches |

Variables: `BUILD=Debug`, `PYTHON=python3.12`, `GEN='Unix Makefiles'`, `FULL=OFF`
(kernels only: no `libgeozl`, so `geozl.compress` and every high-level test are
unavailable), `SAN=ON`, `FUZZ_TIME=600`, `FUZZ_JOBS=8`,
`CMAKE_FLAGS=-DGEOZL_USE_SYSTEM_OPENZL=ON`, `CLANG=/path/to/clang` (on macOS the fuzzers
need Homebrew LLVM).

Single tests:

```bash
python -m pytest bindings/python/test/test_2d.py::test_error_bound_holds -q
make test-c                                   # all C tests; binaries land in core/build/ctest/
```

After editing C sources, rerun `make python FULL=ON` (or `make lib`) before pytest,
otherwise Python keeps loading the previously staged libraries.

## 3. Test suites and the guards that matter

| File | Guards |
| --- | --- |
| `test_2d.py` | high-level API contract: a chain serves every tile and thread, any order of codecs, every axis, `Planar`, `Zigzag` and a GPU ending as one codec, what `profile` tries, its bytes equal to those of `compress` |
| `test_chain.py` | a chain prints the code that builds it, goes through pickle and JSON, and refuses an order that no tile can use |
| `test_arguments.py` | the argument rules Python shares with R and Julia, such as one real number for an error or a sentinel, whole-number `reps`, `verify` and `full` a bool |
| `test_errors.py` | `GeoZLError` and its `code`, codes 21 and 30 also a `ValueError`, the first profile failure, a short decoded frame, pickling |
| `test_api_contract.py` | `dir` of `geozl` and `geozl.openzl` shows only the public names, `ProfileResults` refuses direct construction, `geozl_2d_frame_dsize_c` tells an empty frame from an unreadable one, and no chain writes past `geozl_2d_compress_bound_c` on noise at any dtype |
| `test_codecs.py` | every predictor bit exact across 11 dtypes, shapes and patterns; quantizer bounds; checksum refusal |
| `test_cross_reader.py` | **the strongest check**: C-written frames decode with Python decoders and the reverse, byte for byte on lossy frames |
| `test_cdef.py` | the `_CDEF` block in `_ffi.py` matches the C headers, functions and struct fields alike (ABI mode verifies nothing; drift corrupts memory silently), and each codec has its number of `chain.h` |
| `test_golden.py` | every golden frame decodes to the recorded hashes |
| `test_malformed.py`, `test_headers.py` | decoders refuse forged headers and streams |
| `test_catalog.py` | the codec catalog agrees across `ctids.h`, README, `docs/docs.html`, `docs/assets/js/main.js`, `docs/codecs/*.html` |
| `test_docs.py` | every Python signature in a `<code class="sig">` block of `docs/api-python.html` equals `inspect.signature` of the live object, and every public name in `geozl`, `geozl.openzl`, `geozl.lossless` and `geozl.lossy` (decoders aside) has one; the codecs of a chain are the rows of two tables there, those of GeoZL and those of OpenZL; the `<code class="proto">` blocks of `docs/api-c.html` hold exactly the `GEOZL_API` prototypes of the public headers; `api-r.html`, `api-julia.html` and `api-js.html` show every function exported by `NAMESPACE`, the Julia sources and `geozl_api.d.ts`, and every codec of `openzl` in R, of `GeoZL.OpenZL` in Julia and of the types in `geozl_api.d.ts`; the notebook mentions `profile`, `chain`, `compress`, `decompress`; every notebook installs geozl unpinned with `-U`; local links resolve; `SKILL.md` names `VERSION` and its links resolve |
| `test_release.py` | `VERSION` has a `## [X.Y.Z] - date` entry and compare links in `CHANGELOG.md` |
| `test_licenses.py` | `licenses/` copies equal the vendored upstream texts and `NOTICE` lists them |
| `test_simd.py`, `test_ffi.py` | SIMD capping via `GEOZL_SIMD` in fresh processes; library lookup errors; the package and `fit_noise` with `openzl` hidden |
| `test_nodes.py`, `test_nodata.py`, `test_noise.py`, `test_categorical.py`, `test_tokenize.py`, `test_coeffs.py`, `test_wpstatic.py`, `test_deinterleave.py`, `test_planar_zigzag_pfor.py`, `test_planar_zigzag_lanes.py`, `test_wavelet.py`, `test_legacy.py` | feature suites |

C tests (`test/`): per-kernel round trips (`test_pfor.c`, `test_planar_zigzag*.c`,
`test_nodata.c`, `test_planes.c`), quantizer bound walks (`test_quant_*.c`), dtype table
agreement, header endianness, coefficient blobs, multithreaded `wp_static` training.
`test/api/test_c_api.c` links GeoZL and OpenZL statically and runs in
`make -C bench check`. It checks `geozl_node_quant` against the 2d path, the
frame size call, the compress bound and decompression contexts kept between calls.

`make -C bench check-hip` runs the device tests on an AMD card.

Test through the buffer or mask a kernel produces, not a value it returns, or the test
only proves the function agrees with itself.

## 4. Adding a codec

A codec is a self-contained folder `core/src/codecs/<name>/`, shaped like an OpenZL codec
so it could move upstream. A codec may include code from a simpler codec's folder,
but each has its own folder. File names are load bearing: CMake globs
`encode_*_binding.c` and `decode_*_binding.c` in every folder and derives the
kernels.

Checklist (from `docs/adding-a-codec.md`):

- [ ] Four file pairs: `encode_<name>_kernel.{c,h}`, `decode_<name>_kernel.{c,h}` (pure C,
      no OpenZL, dispatch by element width), `encode_<name>_binding.{c,h}`,
      `decode_<name>_binding.{c,h}` (typed OpenZL encoder and decoder). Reuse
      `GEOZL_NUM1TO1_GRAPH` or `GEOZL_NUM1TO2_GRAPH` from `common/` when they describe the
      streams; add `graph_<name>.h` when the stream types are the codec's own (the three
      quantizers carry one because their output is always an integer stream, and serial
      outputs such as `pfor` need their own).
- [ ] Binding headers declare `EI_geozl_<name>` / `DI_geozl_<name>` and the descriptor
      macros `EI_<NAME>(id)` / `DI_<NAME>(id)`.
- [ ] CTid in `core/include/geozl/ctids.h`: next free id in the right band, lossless
      `0x72D700` to `0x72D77F`, lossy `0x72D780` to `0x72D7FF`. Never reuse or renumber.
- [ ] `X(<NAME>, lossy)` in `GEOZL_CODECS` (`core/src/api/codec_list.h`) and the decode
      binding included in `decoder_registry.c`; a `kSlots` row at the end of
      `fuzz/binding_fuzzer.c`. A wrong band or a CTid listed twice or retired fails
      the build, a missing slot fails the fuzzer build, and `-Wswitch` names an
      enumerator the list misses.
- [ ] Node builder in `encoder_registry.c`, declared in `geozl.h` with `GEOZL_API`
      (a width predictor is one line through `geometry_node` or `width_node`); refuse bad
      caller input at the top.
- [ ] `core/CMakeLists.txt` only for sources outside the naming convention (in the
      `GEOZL_KERNELS` list, next to the `wp_static` trainer, spec parsers, SQRT fit,
      `common/simd.c` and the folders of `wavelet`).
- [ ] For GPU decoding, add `gpu/<name>.slang` and `gpu/<name>_codec.c`, and
      entries in `GEOZL_GPU_CODECS`, `MODULES` and `LAYOUTS`. Include
      `payload.slang` first and `samples.slang` second in the program, add
      `core/src/codecs/<name>/**` to the paths in `.github/workflows/gpu.yml`,
      follow the seven rules in `docs/adding-a-codec.md` and rebuild each target.
      CI rebuilds and compares them byte for byte.
- [ ] `spec.md`: enough for a reader to invert the
      codec without the encoder
      (`## Inputs`, `## Codec header`, `## Decoding`, `## Output` for simple codecs).
- [ ] Codec header: the only channel from encoder to decoder. Write it with
      `ZL_Encoder_sendCodecHeader`, read with `ZL_Decoder_getCodecHeader`, keep it minimal,
      little endian (`common/endian.h`).
- [ ] If exposed to Python: `_CDEF` entries, a module under `lossless/` or `lossy/`,
      exports in the package `__init__.py`, and the decoder in `_DECODERS`.
- [ ] Catalog in all five places or `test_catalog.py` fails (section 7).
- [ ] Round trips in C across every element width and edge shapes, bit exact for
      lossless and within the bound for lossy; add the codec to `test_cross_reader.py`.
- [ ] `CHANGELOG.md` entry under `## [Unreleased]`.

Syntax-check a binding against the real OpenZL headers:

```bash
gcc -fsyntax-only -std=c11 -Icore/include -Icore/src -Iextern/openzl/include \
    core/src/codecs/<folder>/decode_<name>_binding.c
```

To let `geozl.chain` take the codec, besides its node or in place of it:

- C: a number in `geozl_codec_kind` (`core/include/geozl/chain.h`), its name in `kNames`
  (`core/src/api/chain.c`) and a case in `build` (`core/src/api/chain_graph.c`). The core
  knows quantizers, predictors and endings by the range of their numbers, so put the new
  one with its group and move the ones after it. Frames never carry these numbers.
- Python: a class in `_chain_codecs.py`, its `CODECS`, and the exports in `__init__.py`.
  The codecs of OpenZL and their own `CODECS` are in `openzl.py`.
- R: `.kinds` and a constructor in `R/chain.R`, `NAMESPACE`, `man/geozl_chain.Rd`. The
  constructors of OpenZL's codecs are in `R/openzl.R`.
- Julia: a struct in `src/codecs.jl`, or `src/openzl.jl` for a codec of OpenZL, listed in
  `_KINDS` of `src/chain.jl`.
- JavaScript: `CODECS` in `tools/wasm/js/geozl_api.js` and `Codec` in `geozl_api.d.ts`.
- Docs: the codec table of each API page and of `docs/guide.html#chain`.

`bindings/python/test/test_cdef.py` fails when a binding has other numbers
than `chain.h`.

If `profile` should try a new ending or predictor, add it to `kEnds` or `predictor_at` in
`chain.c` and update the counts of candidates in `test_2d.py`.

## 5. Where validation belongs

- Everything a **kernel** computes on is checked by the kernel: shifts, bin widths, dtype
  codes used as table indices, unknown element widths. Kernels are exported from
  `libgeozl_kernels` and reachable from Python without any frame or binding. A refused
  call still leaves its output buffer readable.
- The **decode binding** checks what only it sees: header length, field layout, and the
  relation between header values and the stream widths OpenZL reports; it rejects with
  `ZL_ERR(corruption, "<short reason>", ...)`, not `ZL_ERR_IF`, whose stringified
  condition would put `%` and expanded macros into the one-line error.
- Codecs with several preconditions share a `<name>_check.h` between both ends (the
  quantizers' `quant_<name>_check.h`, `pfor/pfor_check.h`).
- Anything read from the wire that drives an allocation is bounded by the payload size
  first (PFOR: at most 128 elements per payload byte).

## 6. The Python side of a codec

Python reuses the C kernels and reimplements only the OpenZL encoder, decoder and header
packing, so the cross-reader test can compare two independent bindings.

- Spatial predictor: one call in a short module. The last argument is the docstring of the
  node.

  ```python
  from .._codec import spatial_predictor

  Planar, PlanarDecoder = spatial_predictor(
      0x72D703, "geozl.lossless.planar", "planar_encode", "planar_decode",
      """Predict each sample as left plus above minus upper left.""")
  ```

  Pass `supports_planes=False` for codecs that only read left.
- Quantizer: a small class over `quantizer(ctid, name, prefix, doubles, no_grid)`, as in
  `lossy/quant_linear.py`.
- Anything else: write `CustomEncoder` and `CustomDecoder` subclasses (see
  `lossless/nodata.py`, `lossless/pfor.py`) and repeat every check the C binding makes.
- A kernel signature change is two edits, header and `_CDEF`, never one.

## 7. Documentation site rules

- `docs/` contains directly maintained static HTML, CSS and JavaScript. The
  landing page has its own styles; the other pages share `style.css` and
  `dark.css`. Pages open from disk. Preview with
  `python3 -m http.server 8000 --directory docs`.
- The codec catalog appears five times: `ctids.h` (checked one way, a codec may exist in
  C before it is documented), the table in `docs/docs.html`, a section in the page of its
  family, the `CODECS` array in `docs/assets/js/main.js`, and a codec page whose file name uses
  hyphens (`docs/codecs/delta-n.html`, `docs/codecs/planar-zigzag-pfor.html`). Codec
  families carry colours: purple predictors, green stream splitters, orange near lossless.
- The API section is `docs/api.html`, an overview, and one page per language,
  `api-python.html`, `api-c.html`, `api-r.html`, `api-julia.html` and `api-js.html`, with
  its own sidebar and pager. A new or changed Python signature goes on `api-python.html`,
  a `GEOZL_API` prototype on `api-c.html`, and a new R, Julia or JavaScript export on its
  page, in the same change, or `test_docs.py` fails.
- Each page marks its own nav entry with `class="here"` in the HTML.

## 8. Conventions

- C11, `GEOZL_WARN` (`-Wall -Wextra` and a stricter set, `core/CMakeLists.txt`) on geozl
  targets and fuzzers (`GEOZL_WERROR=ON` in CI), `GEOZL_PRINTF` from
  `common/printf_attr.h` on printf-like helpers, hidden visibility with `GEOZL_API` on
  public symbols, `-ffp-contract=off` everywhere so reconstructions are bit identical
  across CPUs.
- Wire integers are little endian; never write native structs.
- Kernels return `int` (nonzero refuses the geometry) unless nothing can be refused.
- SIMD: runtime dispatch through `geozl_simd_has`; AVX2 via target attributes so x86
  wheels keep the base ISA; `-DGEOZL_NO_SIMD` forces scalar; frames must be identical on
  every path.
- Python: ruff (line length 100, target py311, rules `E F I B UP NPY`), mypy with
  `disallow_untyped_defs` on the public modules; cffi plumbing modules are relaxed.
- Comments explain why in full sentences; docstrings are short.
- Commit subjects in this repository are short, lowercase and imperative, for example
  `add fused planar Zigzag codecs`, `fix FULL=OFF planar PFOR tests`.
- `CHANGELOG.md` follows Keep a Changelog with `Added`, `Changed`, `Fixed`, `Removed`,
  `Breaking`; wire-format entries say which compatibility direction survives.
- `VERSION` is the only version source; `.githooks/pre-commit` validates its format once
  `git config core.hooksPath .githooks` is set.

## 9. CI, fuzzing and releases

CI (`.github/workflows/ci.yml`) on every push and pull request:

- Tests on Python 3.11 to 3.15 with `make python FULL=ON`; ruff and mypy on 3.12; Python
  coverage badge committed on `main`.
- Golden frame decode on macOS arm64.
- Sanitizers with `FULL=OFF` and with the full library (the latter covers `2d.c`).
- Strict build with warnings as errors.
- ISA matrix: scalar (`-DGEOZL_NO_SIMD`), sse2 and avx2 (runtime cap `GEOZL_SIMD`), neon (macOS).

Platforms (`platforms.yml`, alpha): Linux arm64, macOS x86-64 and Windows, where OpenZL
publishes no Python wheel, plus wasm64, wasm32 and R on Windows.

Fuzzing (`fuzz.yml`): replay of `fuzz/replay` on relevant pushes and pull requests; nightly
`make fuzz-check` at 420 seconds per target with a cached corpus. Targets: `decode`,
`binding` (valid frames around fuzzed headers), `roundtrip` (any chain on any tile),
`quant_linear`, `quant_log`, `quant_sqrt`, `pfor`, `coeffs`, and `gpu_plan` and
`wavelet_plan` for the host side of the GPU decoder.

Releases (`release.yml`) on tags `v*`: the tag must equal `VERSION`; wheels for
manylinux 2.28 x86-64 and arm64, macOS 11 arm64 and Windows x86-64 are built, repaired, smoke tested (import, SIMD
report, profile, compress, decompress round trip), the CPU example notebooks run
against the Linux wheel, and the wheels are published to PyPI with
trusted publishing, plus a GitHub release with the wheels and native `libgeozl` archives;
the wasm package then goes to npm. For stable releases, the `julia` job uses
`JULIA_REGISTRY_TOKEN` to start AsteriskRegistry's Register workflow and waits for the Julia
version. Record the release in `CHANGELOG.md` and `VERSION` first.

Example notebooks: they install the latest geozl and Rumi, so a release must not break
them. `tools/run_notebooks.py` runs them without their install cell, against the geozl
of the environment, each in a temporary directory, and fails on any error.
`make test-notebooks` runs the CPU ones and is the release job's check. Before tagging,
run `make test-notebooks-gpu` on a CUDA machine for the GPU ones (Rumi and the Sentinel-2
benchmark), with a Rumi that accepts the new geozl. `--write` stores the outputs and
renders the pages. `tools/notebook-requirements.txt` lists what they import.

Security: malformed frames that crash, hang or exhaust resources are vulnerabilities.
Report privately to `hello@asterisk.coop` with `[geozl security]` in the subject.
