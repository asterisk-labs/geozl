# Preparing GeoZL 0.40.0

This checklist prepares a local release candidate. Pushing a `v*` tag starts
publication, so review the candidate and its CI artifacts first.

## Compatibility

- Never reassign a shipped CTid.
- The golden corpus holds one frame per wire layout the current readers decode.
  Rerun `python tools/write_golden.py` after any wire change. It keeps frames
  marked legacy from earlier releases and rewrites the others.
- The C source API and ABI are not promised before 1.0, so consumers should
  rebuild after an update.
- Prebuilt Python wheels target Linux x86-64 with CUDA, HIP and Vulkan, Linux arm64
  and Windows x86-64 with CUDA and Vulkan, and macOS arm64 with Metal. The platform
  matrix also checks source builds elsewhere.
- The OpenZL pin is `dev` commit `b7f498b`, newer than the `v0.3.0`
  release behind the Python `openzl` 0.3.x dependency and the `openzl-sys`
  0.3.0 crate. Check frame compatibility with both before changing the pin.
  Move the pin to the next OpenZL release once one exists.

## Validate the candidate

Run these against the exact source that would be tagged:

```bash
make test-san
make -C bench check CMAKE_FLAGS=-DGEOZL_WERROR=ON
make fuzz-replay
ruff check .
mypy
make r
make r-check
make julia
make wasm-test
python tools/build_gpu_modules.py --check
python contrib/blosc/build_modules.py --check
cmake -S contrib/blosc -B build-blosc -DGEOZL_WERROR=ON
cmake --build build-blosc && build-blosc/test_chunk
```

Run `make -C bench check-metal` and `check-cuda` on machines with those
devices and `make -C bench check-hip` on an AMD card. Run `make webgpu-test` on
a Mac, where it must say that it decoded, because the CI has no GPU for a
browser and only compiles the programs. Run
`make -C bench check-vulkan` on Linux with an Intel or AMD card, where
`test_gpu_export` must print `exported and read back`. The virtual Radeon in CI
exports the memory, but the CI host cannot read it. On Windows with an NVIDIA
card, it must print the same after reading through CUDA. Run
`build-blosc/test_blosc` on every card, with `GEOZL_TEST_GPU` naming its
backend.

CI runs the Python GPU tests on its cards, but only the Mac and the T4 with Linux
have PyTorch there. Run them with PyTorch on the other cards too, and set
`GEOZL_TEST_GPU` to `cuda`, `hip` or `vulkan`.

```bash
GEOZL_TEST_GPU=cuda python -m pytest bindings/python/test/test_gpu.py
```

`make r` compares R with Python, and `make r-check` leaves that
comparison out. Require `Status: OK` from `make r-check`. Run the CI platform
matrix for Linux arm64, macOS x86-64 and Windows.

Build the Python wheels and npm package, inspect them with
`bindings/python/check_wheel.py` and `npm pack ./core/build-wasm/wasm`, then
install and smoke-test the artifacts in clean environments.

## Version and publication

1. Move the candidate notes into the dated 0.40.0 changelog entry. State the
   compatibility direction of any wire change.
2. Set `VERSION` and update the version named in `.claude/skills/geozl/SKILL.md`.
   Run `python tools/sync_r_vendor.py` to synchronize R, Julia, npm and Rust.
   `test_release.py` checks their versions. Then build the Rust crates once, which
   updates their versions in `Cargo.lock`.
3. Re-run the validation gates on that exact tree. Review the release
   workflow's dry-run artifacts.
4. Push a `v0.40.0` tag only when publication is intended. The tag workflow
   publishes PyPI wheels and a GitHub release, then npm. R and Julia use their
   own package channels.
