# Adding a codec

A codec lives in a folder under `core/src/codecs/`, shaped like a standard codec
in OpenZL's own `codecs/`, so it copies out whole if it ever graduates upstream.
Each codec has a folder of its own, even when it shares most of its code with
another. `planar_zigzag_pfor` includes what it needs from the folder of `pfor`.
The names are load bearing, `core/CMakeLists.txt` globs for `encode_*_binding.c`
and `decode_*_binding.c` in every folder there and finds each kernel by the name
of its binding.

## The CTid

The CTid is the codec's only identity on the wire; names never travel. The
[compatibility policy](compatibility.md) makes released CTids permanent.

Every id lives in `core/include/geozl/ctids.h`, lossless in `0x72D700` to
`0x72D77F`, near lossless in `0x72D780` to `0x72D7FF`. The band is not a
convention, `geozl_ctid_is_lossy` reads the kind straight off the id, so an id in
the wrong band makes the codec lie about whether it destroys data. Take the next
free one, never reuse or renumber.

## The codec header

The codec header is the only channel from encoder to decoder, the decoder never
sees a local param. Whatever the decode needs per tile is written on encode with
`ZL_Encoder_sendCodecHeader` and read on decode with `ZL_Decoder_getCodecHeader`,
inline in the two bindings. Keep it minimal. Most predictors carry a four byte
width, wp_static that width plus a shift and four coefficients, a quantizer its
dtype, flags and step, nodata its pattern, and for a sentinel three replacement
values after it, deinterleave nothing.

## The folder and the wiring

Four pairs of files, and the CTid.

**`encode_foo_kernel.{c,h}`, `decode_foo_kernel.{c,h}`.** The transform and its
inverse, pure C, no OpenZL, dispatch by element width. A codec with one numeric
stream in and one out names them `foo_encode` and `foo_decode`; a codec that
splits a stream names what it does instead, as `deinterleave_split` and
`nodata_mark_nan` do. They return `int`, nonzero for a geometry they refuse,
except where nothing can be refused and `void` is honest, or where a count is
the useful thing to say, which is what the nodata markers return.

Most depend only on `<stdint.h>`, `<stddef.h>` and `<string.h>`. The quantizers
and the wp_static trainer call into libm, which is why `core/CMakeLists.txt`
runs `find_library(GEOZL_LIBM m)`.
Anything that includes `common/scan.h` picks its path with `geozl_simd_has`, so
it needs `common/simd.c` at link time.

**`encode_foo_binding.{c,h}`, `decode_foo_binding.{c,h}`.** The typed encoder and
decoder. Each header declares its function, `EI_geozl_foo` or `DI_geozl_foo`, and
a macro `EI_FOO(id)` or `DI_FOO(id)` that expands to the descriptor. A macro
rather than a variable, so the descriptor is built at the one place it is
registered and there is nothing to keep alive.

The encoder reads its params, creates the outputs, runs the kernel, writes the
header, and commits. The decoder reads the header, rejects a wrong size or
stream shape with `ZL_ErrorCode_corruption`, then runs the kernel and commits.
Each refusal is `ZL_ERR(corruption, "...")` with a short reason, such as
`"header is %zu bytes, not 4 or 8"`, which reaches the caller's one line error
next to the node name. A row predictor whose header is a width and a plane count
passes its kernel to `common/predictor_binding.h`, and its bindings are one line
each.

The graph description inside the descriptor is shared. One numeric in, one
numeric out reuses `GEOZL_NUM1TO1_GRAPH` from `common/`, one in two out reuses
`GEOZL_NUM1TO2_GRAPH`. A codec whose stream types are its own carries a
`graph_foo.h`, which is what the three quantizers do. They are one in and one
out like a predictor, but the output is always an integer stream whatever went
in, so the shared macro does not describe them.

**`spec.md`.** The decoder contract. What a reader has to know to invert the
codec without seeing the encoder, so inputs, header layout, the widths accepted,
and for a near lossless codec the error bound. A simple codec settles into
`## Inputs`, `## Codec header`, `## Decoding` and `## Output`, which the
predictors all use. The quantizers are longer and organised around what they
refuse and where the bound ends, since that is what a reader of those needs.
Follow whichever the codec is closer to rather than padding out headings.

Then three edits, and one non-edit.

1. `ctids.h`, add the CTid in the right band.
2. `core/src/api/codec_list.h`, add `X(FOO, 0)` to `GEOZL_CODECS`, 1 for a lossy
   codec, and include the decode binding in `decoder_registry.c`, which builds
   `kDecoders` from the list. The registry then fails to compile when the CTid
   is outside the band its flag names or repeats a listed or retired id, and
   `-Wswitch` names an enumerator of `ctids.h` the list misses. Add a row at the
   end of `kSlots` in `fuzz/binding_fuzzer.c`, whose count is checked against
   the list.
3. `encoder_registry.c`, write the node builder and declare it in `geozl.h`. A
   width predictor is one line through `width_node` or `geometry_node`. Anything
   else registers the encoder and attaches its params, and refuses at the top
   whatever a caller can get wrong, since that is the one boundary a C caller
   crosses.
4. `core/CMakeLists.txt`, nothing. A `CONFIGURE_DEPENDS` glob takes any folder
   of `src/codecs/` holding an `encode_<name>_binding.c` for a codec and re-globs
   on build, so a new folder is picked up on its own and the four pairs come with
   it by the naming convention. A source outside that convention needs its own
   line in the `GEOZL_KERNELS` list below the glob, where the wp_static trainer,
   the spec parsers, the sqrt noise fit and `common/simd.c` already sit.

A codec that a GPU can decode has one more folder inside its own, `gpu/`. For
`foo` it holds `foo.slang`, the program that does the decoding, and
`foo_codec.c`, which tells the GPU decoder how to use it. That C file defines
`geozl_foo_gpu_codec`, a struct whose fields are explained in
`core/src/runtime/codec.h`, and `core/src/codecs/pfor/gpu/pfor_codec.c` is a good
one to start from. CMake compiles whatever C it finds in the folder.

The program includes `runtime/slang/payload.slang` first and
`runtime/slang/samples.slang` second, which put the compressed payload at
binding 0, the output samples at 1 and the same output as bytes at 2. On the C
side, `geozl_gpu_job_buffers` in `core/src/runtime/codec.h` fills these buffers,
`GEOZL_GPU_OWN_BUFFERS` marks the first codec buffer, and
`geozl_gpu_dispatch_add` appends a dispatch. Code from another codec is
included from its folder and never copied.

Most codecs need one batch of kernels. When some parts of a frame have to wait
for others, or do not all fit on the device, as in `wavelet`, `build` links
several batches through `next`. What the kernels write for a later batch goes in
buffers that the decoder puts in memory of its own, and `scratchBytes` says how
much of it they need together. The comments of `codec.h` say how to ask for it.

Three lists then need one entry each. `GEOZL_GPU_CODECS` in
`core/src/api/codec_list.h` takes `X(foo)`. `MODULES` in
`tools/build_gpu_modules.py` takes the program with its entry points and
element widths, and `LAYOUTS` in `tools/check_slang_layout.py` takes its buffer
names in the order the Slang file declares them. A program that needs compiler
flags of its own, or HIP functions that the prelude does not have, names them in
`PROGRAM_FLAGS` and `HIP_HEADERS` beside `MODULES`. If it joins buffers for WGSL,
as `wavelet` does, list their names and numbers in `WEBGPU_LAYOUTS` beside
`LAYOUTS`. After that, the modules need rebuilding as `core/README.md`
explains. `core/src/api/gpu_decode.c` does not change.

The tests on real cards start from `.github/workflows/gpu.yml` when a push to
`main` touches one of its paths, so `core/src/codecs/foo/**` goes there too,
next to the others.

### Rules for the program

One Slang source serves CUDA, HIP, Metal, Vulkan and WebGPU. Follow these seven
rules when writing its GPU program. Most of them come from a bug that only one of
those targets showed.

1. **Decode a frame with one codec.** A GPU codec reads one payload and writes
   its pixels. Combine CPU steps such as `Planar`, `Zigzag` and `Pfor` into a
   codec with its own CTid.
2. **Compile for every target.** Build CUDA, HIP, Metal, Vulkan and WebGPU with
   `tools/build_gpu_modules.py`. Put target-specific code in `__target_switch`
   or a target guard.
3. **Use waves of 32 threads.** Write `WAVE` and never the width of a card. The
   HIP prelude splits a 64-thread wave into two. Kernels assume that thread `x`
   of a group is lane `x % WAVE` of its wave. WebGPU does not promise this, so
   GeoZL checks it and refuses a GPU that differs.
4. **Mark shared writes.** Use `globallycoherent` when threads write a buffer
   that other threads read in the same dispatch. Add a barrier before the
   reads. Without these, a Radeon can return different wrong pixels each run.
5. **Use the shared payload and sample helpers.** Read the payload with `load8`,
   `load32` or `load128` from `payload.slang`. Access pixels through `output`,
   `store_run` or `load_run` from `samples.slang`. In WebGPU they pack narrow
   samples into words. On the other cards they are plain reads and writes.
6. **Keep WebGPU code behind its guard.** WGSL uses 32-bit integers and WebGPU
   guarantees eight storage buffers per stage. Put the code for those limits
   under `GEOZL_WGSL`, so the modules of the other cards stay byte identical.
   A file that only WebGPU includes must end in `webgpu.slang`. Then a change to
   it needs only a `wgsl` rebuild.
7. **Check pixels and damaged frames.** Compare GPU pixels with CPU pixels.
   Test a damaged frame beside a valid one, then decode the valid frame again.
   Add the new codec to `bindings/python/test/test_gpu.py`, and to `cases` in
   `tools/wasm/js/tests/webgpu.html` for the browser.

CI rebuilds all five targets and compares them byte for byte with
`core/modules`. Chrome compiles WGSL on a software GPU and builds its pipelines,
except those of `wavelet`, which take minutes there. CUDA, HIP and Vulkan tests
run on real cards, and Metal tests on GitHub's Macs, which have a virtual GPU.
WebGPU tests run by hand on a Mac.

## The Python side

Only if the codec is exposed, but read this before deciding it is not, because
the cross reader test below is the strongest check the project has and it needs
both sides.

The kernels are shared, not reimplemented. Python declares them in the `_CDEF`
block of `bindings/python/geozl/_ffi.py` and calls the same shared library the C
reader links. A signature in that block that disagrees with the header is not a
build error. cffi will read a return value that was never written and nothing
downstream notices, so a kernel whose signature changes is two edits, never one,
and `test_cdef.py` diffs the block against the headers to catch exactly this.

What Python adds is the encoder, the decoder and the header packing, in a module
under `lossless/` or `lossy/`. A spatial predictor is one call to
`spatial_predictor` in `_codec.py`, as `lossless/planar.py` shows. A quantizer
takes `quantizer` from the same place.
Anything else writes its own `CustomEncoder` and `CustomDecoder`, which is what
`lossless/nodata.py` does, and then repeats every check the C binding makes.
Export the pair from the package `__init__.py` and add the decoder to
`_DECODERS`, or `geozl.register_decoders` will not know about it.

## A place in a chain

A codec can stop at its node. For `geozl.chain` to take it, add a number to
`geozl_codec_kind` in `core/include/geozl/chain.h`, a name to `kNames` in
`core/src/api/chain.c` and a case to `build` in `core/src/api/chain_graph.c`. The
core knows quantizers, predictors and endings by the range of their numbers, so
the new one goes with its group and moves the ones after it. No frame carries
these numbers, but every binding has a copy of them to update.

In Python the codec is a class in `_chain_codecs.py`, listed in `CODECS` there
and exported from `__init__.py`. OpenZL codecs and their `CODECS` are in
`openzl.py`. `_chain.py` has `Chain` and `chain`. In R it is a constructor in
`R/chain.R`, listed in `.kinds` there, exported in `NAMESPACE` and described in
`man/geozl_chain.Rd`. OpenZL constructors are in `R/openzl.R`. In Julia it is
a struct in `src/codecs.jl`, or `src/openzl.jl` for OpenZL codecs, listed in
`_KINDS` in `src/chain.jl`. In JavaScript it is a line in
`CODECS` of `tools/wasm/js/geozl_api.js` and a member of `Codec` in
`geozl_api.d.ts`. Each API page of the site and the [guide](guide.html#chain)
have a table of the codecs.

`bindings/python/test/test_cdef.py` fails when a binding has other numbers
than `chain.h`.

If `profile` should try a new ending or predictor, add it to `kEnds` or
`predictor_at` in `chain.c`.

## Verifying

Syntax check the binding against the real OpenZL headers. They come from the
submodule, so a fresh clone runs `make submodules` first.

```bash
gcc -fsyntax-only -std=c11 -Icore/include -Icore/src -Iextern/openzl/include \
    core/src/codecs/foo/decode_foo_binding.c
```

Round trip the kernel in pure C across every element width and the edge tile
shapes, bit exact for lossless, within the bound for near lossless. Test the
kernel through the mask or the buffer it produces, not through a value it
returns, or the test only proves the function agrees with itself.

Cross reader is the real proof. A frame encoded in C decodes in Python and the
reverse, since both implement the same CTid, header, and kernel. Add the codec
to `bindings/python/test/test_cross_reader.py`.

`make test` runs the C suite then pytest, `make test-san` the same under ASan
and UBSan, and `make fuzz` builds the harnesses, the decode and binding fuzzers
plus the ones that drive the kernels directly.

## Where the checking goes

The decode binding reads the codec header and the decode kernel reads the
stream, so between them they are handed everything a forged frame can carry.
Which of the two refuses it is not free to choose.

Anything the kernel would compute on has to be checked by the kernel. Every
kernel is exported from `libgeozl_kernels`, which is what the Python bindings
load, so a caller can reach it without ever going through a frame or a binding.
A shift the kernel folds in 64 bits, a bin wider than its element, a dtype used
as a table index, an element width the dispatch does not know, all of that
belongs at the top of the kernel, and the binding checking it as well is fine
but does not count. A width the kernel cannot dispatch is still a call that has
to leave its output buffer readable.

The binding keeps what only it can see. Header length, field layout, the
relation between the header and the stream widths OpenZL reports.

The three quantizers do this with a `quant_<name>_check.h` that both ends
include, which is worth copying when a codec has more than a couple of
preconditions.

## Checklist

- [ ] four file pairs, plus `graph_foo.h` if the stream types are the codec's own
- [ ] CTid in `ctids.h`, in the right band
- [ ] `EI_FOO` and `DI_FOO` descriptor macros in the two binding headers
- [ ] `X(FOO, lossy)` in `GEOZL_CODECS`, `core/src/api/codec_list.h`, and a `kSlots`
      row in `fuzz/binding_fuzzer.c`
- [ ] node builder in `encoder_registry.c` and declared in `geozl.h`
- [ ] `core/CMakeLists.txt` only if the codec has a source outside the convention
- [ ] if GPU decoded, `gpu/foo.slang`, `gpu/foo_codec.c`, `GEOZL_GPU_CODECS`,
      `MODULES`, `LAYOUTS`, `WEBGPU_LAYOUTS` if WGSL has other buffers, and a push
      path in `.github/workflows/gpu.yml`, then follow the
      [seven rules](#rules-for-the-program) and rebuild the modules
- [ ] `spec.md`, enough for a reader to invert the codec without the encoder
- [ ] if exposed, the `_CDEF` block, the module, and the `__init__.py` exports
      including `_DECODERS`
- [ ] if a chain takes it, `chain.h`, `chain.c`, `chain_graph.c`, the list of
      codecs in Python, R, Julia and JavaScript, and the tables of the docs
- [ ] the catalog, all four, or `test_catalog.py` fails. The table in
      `docs/docs.html`, a section in the page of its family, the `CODECS` array in
      `docs/assets/js/main.js`, and a page under `docs/codecs/`
- [ ] round trip and cross reader pass
