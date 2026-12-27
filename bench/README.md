# GPU tests and benchmarks

The benchmarks of the GPU decoder live here, together with the Makefile that
builds them and runs the tests of `test/gpu/`. It compiles its own copy of the
kernels into `bench/build/`, so a kernel can be tried before its modules are
rebuilt. The binaries link the GeoZL library built from this checkout and load
the GPU kernels from the folder passed with `--modules`. `decode_bench` and
`api_bench` select a codec by its name with `--codec`. Run it from the
repository root with the commands for your backend.

```sh
make -C bench check                           # host tests, no GPU required
make -C bench metal SLANGC=/path/to/slangc    # macOS benchmark binaries
make -C bench cuda SLANGC=/path/to/slangc     # Linux benchmark binaries
make -C bench vulkan SLANGC=/path/to/slangc   # Linux benchmark binaries
make -C bench hosts-cuda                      # CUDA hosts if PTX exists already
make -C bench check-metal SLANGC=/path/to/slangc
make -C bench check-cuda SLANGC=/path/to/slangc
make -C bench check-vulkan SLANGC=/path/to/slangc
make -C bench check-gpu-decode                # public batch decoder
REAL=/path/to/cells.u16 BACKEND=metal ./bench/run_all.sh
REAL=/path/to/cells.u16 BACKEND=cuda ./bench/run_all.sh
REAL=/path/to/cells.u16 BACKEND=vulkan ./bench/run_all.sh
```

The benchmark driver runs synthetic data and the file named by `REAL`.
That file holds raw little-endian `uint16` cells, each shaped
`4 x 1056 x 1056`, and `run_all.sh` reads 24 of them. Set `GPU` to select a
device for the prototype benchmarks. `GEOZL_TEST_GPU=vulkan` runs
`test_gpu_decode` on Vulkan and fails if the build lacks it.
`make -C bench check-hip` runs the device tests on an AMD card using the
shipped modules.

The `data` and `cpu` rows describe the input and CPU reference decode.
Where present, `plan` reports host planning, `passes` lists kernel times,
and `check` verifies the output. In the kernel benchmarks, `gpu kernel`
sums dispatch time and `gpu + transfer` times the full batch run, including
transfers. Host planning, batch creation and the final verification copy
are outside both timings. The frame decoder benchmark instead reports
`first`, `best` and `median` call times. Throughput uses the raw output size.
