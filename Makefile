# make            build, stage the kernels lib, editable install, smoke load
# make build      build libgeozl.a and the kernels lib only
# make test       run the C tests under test/ then pytest
# make test-c     run the C tests only, builds straight from source
# make test-rust  run the Rust tests only
# make exhaustive the C tests over every value of a type and above 4 GiB, minutes
# make test-san   run both suites against an ASan and UBSan build
# make docs-examples run the Python, R and Julia examples in docs/
# make wasm       build the JavaScript package, wasm64 and wasm32
# make wasm-test  build it and run the Node tests on both
# make webgpu-test check WebGPU in Chrome
# make r          test the R package from the checkout
# make r-vendor   copy the native sources into the R source package
# make r-check    vendor, build and R CMD check the R source package
# make julia      test the Julia package against this checkout's libgeozl
# make rust       generate the Rust bindings
# make fuzz       build and run the fuzzers, report in fuzz/out (needs clang)
# make fuzz-check same, but exits non-zero on any finding, for CI
# make fuzz-replay replay the saved inputs once and exit
# make fuzz-build build the fuzzers without running them
# make clean-fuzz remove fuzz output, the working corpus and the build tree
# make install    cmake --install into PREFIX (/usr/local)
# make clean      remove all build output, caches and generated files
# make submodules fetch or update OpenZL (zstd + lz4)

# geozl build. `make help` lists the targets and the variables.
# Vendors OpenZL as a submodule, fetched on first build.

PYTHON ?= python
PREFIX ?= /usr/local
BUILD  ?= Release
GEN    ?= Ninja
FULL   ?= ON
SAN    ?= OFF
EMCMAKE ?= emcmake
CARGO  ?= cargo
CMAKE  ?= cmake
JULIA  ?= julia

# Seconds per fuzz target, and libFuzzer worker processes. FUZZ_JOBS=0 keeps it
# in one process, which is what you want when reading the log.
FUZZ_TIME ?= 60
FUZZ_JOBS ?= 0

CORE       := core
FUZZ_OUT   := fuzz/out
FUZZ_CORPUS := fuzz/corpus
# Small inputs kept in git. The cached corpus adds depth when available.
FUZZ_SEEDS := fuzz/replay
FUZZ_TARGETS := roundtrip quant_linear quant_log quant_sqrt pfor decode binding coeffs gpu_plan wavelet_plan
OPENZL     := extern/openzl
WASM_BUILD_DIR := core/build-wasm
WASM32_BUILD_DIR := core/build-wasm32
PY_DIR     := bindings/python
R_DIR      := bindings/r
JL_DIR     := bindings/julia
RUST_DIR   := bindings/rust
R_BUILD    := core/build-r
PY_LIB_DIR := $(PY_DIR)/geozl/_lib
UNAME      := $(shell uname -s)

# The sanitized build gets its own tree, and the test run preloads the ASan
# runtime because the interpreter that dlopens the kernels lib is not instrumented.
ifeq ($(SAN),ON)
  BUILD_DIR := core/build-san
  ifeq ($(UNAME),Darwin)
    SAN_RT := $(shell $(CC) -print-runtime-dir)/libclang_rt.asan_osx_dynamic.dylib
    SAN_PRELOAD := DYLD_INSERT_LIBRARIES=$(SAN_RT)
  else
    # libstdc++ too, so ASan can resolve __cxa_throw when a codec callback raises
    # a Python exception back through the openzl C++ layer.
    SAN_RT := $(shell $(CC) -print-file-name=libasan.so):$(shell $(CC) -print-file-name=libstdc++.so)
    SAN_PRELOAD := LD_PRELOAD=$(SAN_RT)
  endif
  # macOS strips DYLD_* from spawned children, so pass the path through a plain
  # var the test can reinject as the preload.
  SAN_ENV := $(SAN_PRELOAD) GEOZL_ASAN_RT=$(SAN_RT) \
             ASAN_OPTIONS=detect_leaks=0:abort_on_error=1 \
             UBSAN_OPTIONS=halt_on_error=1:print_stacktrace=1
else
  BUILD_DIR := core/build
endif

ifeq ($(UNAME),Darwin)
  KERNELS := libgeozl_kernels.dylib
  FULLLIB := libgeozl.dylib
else ifeq ($(OS),Windows_NT)
  KERNELS := geozl_kernels.dll
  FULLLIB := geozl.dll
else
  KERNELS := libgeozl_kernels.so
  FULLLIB := libgeozl.so
endif

CMAKE_FLAGS ?=
CMAKE_OPTS  := -G $(GEN) -DCMAKE_BUILD_TYPE=$(BUILD) \
               -DGEOZL_BUILD_FULL=$(FULL) -DGEOZL_BUILD_KERNELS_SHARED=ON \
               -DGEOZL_SANITIZE=$(SAN) $(CMAKE_FLAGS)

# Standalone C tests. The kernels carry no OpenZL dependency, so these compile
# and run straight from source without configuring cmake, which keeps the first
# half of `make test` useful on a tree whose submodule is not fetched yet.
CTEST_DIR     := $(BUILD_DIR)/ctest
CTEST_SRCS    := $(wildcard test/test_*.c)
CTEST_BINS    := $(patsubst test/%.c,$(CTEST_DIR)/%,$(CTEST_SRCS))
# scan.h dispatches through geozl_simd_now, so anything including it needs
# simd.c at link time. Listed by hand, like train_wp_static.c, because neither
# matches the kernel glob.
# The wavelet codec has many files, so only its own test builds them.
WAVELET       := $(CORE)/src/codecs/wavelet
CTEST_WAVELET := $(wildcard $(WAVELET)/*_kernel.c) $(WAVELET)/layout.c \
                 $(wildcard $(WAVELET)/decode/*.c $(WAVELET)/encode/*.c)
CTEST_KERNELS := $(filter-out $(CTEST_WAVELET), \
                   $(wildcard $(CORE)/src/codecs/*/encode_*_kernel.c) \
                   $(wildcard $(CORE)/src/codecs/*/decode_*_kernel.c)) \
                 $(CORE)/src/api/chain.c \
                 $(CORE)/src/api/coeffs.c \
                 $(CORE)/src/api/products.c \
                 $(CORE)/src/api/quant.c \
                 $(WAVELET)/groups.c \
                 $(CORE)/src/codecs/wp_static/train_wp_static.c \
                 $(CORE)/src/codecs/quant_linear/quant_linear_spec.c \
                 $(CORE)/src/codecs/quant_sqrt/quant_sqrt_spec.c \
                 $(CORE)/src/codecs/quant_sqrt/quant_sqrt_fit.c \
                 $(CORE)/src/codecs/quant_log/quant_log_spec.c \
                 $(CORE)/src/common/simd.c
# Headers are prerequisites too. Without them a change to endian.h or a codec
# header leaves every test binary stale, and they pass against the old code.
CTEST_HEADERS := $(wildcard $(CORE)/include/geozl/*.h) \
                 $(wildcard $(CORE)/src/*/*.h) \
                 $(wildcard $(CORE)/src/codecs/*/*.h) \
                 $(wildcard $(WAVELET)/*/*.h)
# include/ too: the quant kernels take their parameter blocks from
# geozl/quant_*_params.h, public because the node builders over them are.
# -ffp-contract=off for the same reason core/CMakeLists.txt sets it, the
# reconstruction has to be the same bits on every machine that reads a frame.
CTEST_OPT     ?= -O1
CTEST_CFLAGS  := -std=c11 $(CTEST_OPT) -g -ffp-contract=off -Wall -Wextra \
                 -I$(CORE)/include -I$(CORE)/src

# No SAN_ENV here, the test binaries are instrumented themselves. Leak
# detection is left on, that is how a missing free in a kernel shows up.
ifeq ($(SAN),ON)
  # float-cast-overflow is not part of undefined in gcc, and a double that does
  # not fit the integer it is cast to is exactly how a forged parameter block
  # reaches undefined behaviour. Without no-recover a UBSan report only prints
  # and the test still passes.
  CTEST_CFLAGS += -fsanitize=address,undefined,float-cast-overflow \
                  -fno-sanitize-recover=all -fno-omit-frame-pointer
  # Neither checker sees a variable that is read before it is set. Where the
  # compiler can, each one starts as rubbish, so the tests go wrong instead.
  CTEST_CFLAGS += $(shell $(CC) -ftrivial-auto-var-init=pattern -x c -c \
                    /dev/null -o /dev/null 2>/dev/null && \
                    echo -ftrivial-auto-var-init=pattern)
endif
ifeq ($(OS),Windows_NT)
  CTEST_LIBS := -lm
else
  CTEST_LIBS := -lm -lpthread
endif

.PHONY: all build configure lib python test test-c test-san test-notebooks test-notebooks-gpu docs-examples \
        wasm wasm64 wasm32 wasm-test webgpu-test fuzz fuzz-build \
        fuzz-seed fuzz-report fuzz-check fuzz-replay clean-fuzz \
        exhaustive r r-vendor r-check julia rust \
        install submodules clean help

all: python

# A fresh clone has an empty submodule, fetch it so a bare make works.
$(OPENZL)/CMakeLists.txt:
	git submodule update --init --recursive

submodules:
	git submodule update --init --recursive

$(BUILD_DIR)/CMakeCache.txt: $(OPENZL)/CMakeLists.txt
	cmake -S $(CORE) -B $(BUILD_DIR) $(CMAKE_OPTS)

configure: $(OPENZL)/CMakeLists.txt
	cmake -S $(CORE) -B $(BUILD_DIR) $(CMAKE_OPTS)

build: $(BUILD_DIR)/CMakeCache.txt
	cmake --build $(BUILD_DIR)

# CMake cache booleans may be spelled ON, 1 or TRUE. Normalize them before
# validating build artifacts.
cmake_true = case "$$$(1)" in ""|0|[Oo][Ff][Ff]|[Nn][Oo]|[Ff][Aa][Ll][Ss][Ee]|[Nn]|*-NOTFOUND) $(1)=OFF;; *) $(1)=ON;; esac;

# Stage the kernels lib next to the binding, cffi loads it from there.
lib: build
	@mkdir -p $(PY_LIB_DIR)
	@rm -f $(PY_LIB_DIR)/libgeozl_kernels* $(PY_LIB_DIR)/geozl_kernels*.dll
	@shared=$$(sed -n 's/^GEOZL_BUILD_KERNELS_SHARED:BOOL=//p' $(BUILD_DIR)/CMakeCache.txt); \
	  $(call cmake_true,shared) \
	  [ "$$shared" = ON ] || { \
	    echo "$(BUILD_DIR) does not build the shared kernels library"; exit 1; }; \
	  lib=$$(find $(BUILD_DIR) \( -name 'libgeozl_kernels*.dylib' \
	        -o -name 'libgeozl_kernels*.so*' -o -name 'geozl_kernels*.dll' \) | head -1); \
	  [ -n "$$lib" ] || { echo "no $(KERNELS) under $(BUILD_DIR)"; exit 1; }; \
	  cp -a "$$lib" $(PY_LIB_DIR)/
	@rm -f $(PY_LIB_DIR)/libgeozl.dylib $(PY_LIB_DIR)/libgeozl.so* $(PY_LIB_DIR)/geozl.dll
	@full=$$(sed -n 's/^GEOZL_BUILD_FULL:BOOL=//p' $(BUILD_DIR)/CMakeCache.txt); \
	  $(call cmake_true,full) \
	  type=$$(sed -n 's/^GEOZL_LIB_TYPE:INTERNAL=//p' $(BUILD_DIR)/CMakeCache.txt); \
	  if [ "$$full" != ON ]; then \
	    echo "note: no $(FULLLIB) (FULL=OFF), geozl.compress unavailable"; \
	  elif [ -n "$$type" ] && [ "$$type" != "SHARED" ]; then \
	    echo "$(BUILD_DIR) builds geozl $$type, which the binding cannot load"; \
	    echo "  any $(FULLLIB) left in there is from an earlier configure, not this build"; \
	    echo "  rm -rf $(BUILD_DIR) && make lib"; exit 1; \
	  else \
	    lib=$$(find $(BUILD_DIR) \( -name 'libgeozl.dylib' \
	            -o -name 'libgeozl.so*' -o -name 'geozl.dll' \) | head -1); \
	    [ -n "$$lib" ] || { echo "no $(FULLLIB) under $(BUILD_DIR), but GEOZL_BUILD_FULL is ON"; exit 1; }; \
	    cp -a "$$lib" $(PY_LIB_DIR)/; \
	  fi

python: lib
	@$(PYTHON) -c 'import numpy, cffi' 2>/dev/null \
	  || { echo "missing runtime deps, install: numpy cffi"; exit 1; }
	$(PYTHON) -m pip install -e $(PY_DIR) -q
	$(SAN_ENV) $(PYTHON) -c "import geozl; print('geozl', geozl.__version__)"

RUST_ENV = GEOZL_LIB_DIR=$(abspath $(BUILD_DIR)) \
           $(if $(filter Darwin,$(UNAME)),DYLD_LIBRARY_PATH,LD_LIBRARY_PATH)=$(abspath $(BUILD_DIR))

rust: lib
	GEOZL_WRITE_BINDINGS=1 $(RUST_ENV) $(CARGO) build --manifest-path $(RUST_DIR)/Cargo.toml

# Every test/test_*.c links against all kernels but wavelet's, so a new test can
# call any of them without touching this file.
$(CTEST_DIR)/test_wavelet: CTEST_KERNELS += $(CTEST_WAVELET)
$(CTEST_DIR)/test_wavelet: $(CTEST_WAVELET)
$(CTEST_DIR)/%: test/%.c $(CTEST_KERNELS) $(CTEST_HEADERS)
	@mkdir -p $(CTEST_DIR)
	@$(CC) $(CTEST_CFLAGS) $(CFLAGS) $< $(CTEST_KERNELS) $(CTEST_LIBS) -o $@

test-c: $(CTEST_BINS)
	@if [ -z "$(CTEST_BINS)" ]; then echo "no C tests under test/"; else \
	  for t in $(CTEST_BINS); do "$$t" || exit 1; done; fi

test-rust: rust
	git diff --exit-code bindings/rust/geozl-sys/src/geozl.rs \
        || { echo "src/geozl.rs differs from the committed file, commit the regenerated bindings"; exit 1; }
	$(RUST_ENV) $(CARGO) test --manifest-path $(RUST_DIR)/Cargo.toml

test: test-c python
	@$(PYTHON) -c 'import pytest' 2>/dev/null || { echo "pytest not installed"; exit 1; }
	@$(SAN_ENV) $(PYTHON) -m pytest -q $(PY_DIR)

test-san:
	$(MAKE) test SAN=ON

# The example notebooks against this checkout, without their install cell. They
# download data and take minutes, so they are not part of test. A release runs
# the CPU ones before it publishes; run the GPU ones on a CUDA machine first.
test-notebooks: python
	$(PYTHON) tools/run_notebooks.py

test-notebooks-gpu: python
	$(PYTHON) tools/run_notebooks.py --gpu

docs-examples:
	$(PYTHON) tools/check_docs_examples.py $(DOCS_EXAMPLES_ARGS)

WASM_FLAGS = -G $(GEN) -DCMAKE_BUILD_TYPE=$(BUILD) -DGEOZL_BUILD_FULL=ON \
	      -DGEOZL_BUILD_WASM=ON \
	      -DGEOZL_BUILD_KERNELS_SHARED=OFF \
	      -DZSTD_BUILD_SHARED=OFF
OPENZL32       := $(WASM32_BUILD_DIR)/openzl
OPENZL32_PATCH := tools/wasm/openzl-32bit.patch
# git moves this file when the submodule goes to another commit.
OPENZL_HEAD    := $(shell git -C $(OPENZL) rev-parse --path-format=absolute --git-path HEAD 2>/dev/null)

# wasm32 needs OpenZL patched, in a copy that leaves the submodule as it is.
$(OPENZL32)/.patched: $(OPENZL32_PATCH) $(OPENZL)/CMakeLists.txt $(OPENZL_HEAD)
	rm -rf $(OPENZL32) && mkdir -p $(OPENZL32)
	cd $(OPENZL) && cp -R CMakeLists.txt build-scripts deps include src tools $(abspath $(OPENZL32))
	patch -s -F0 -p1 -d $(OPENZL32) < $(OPENZL32_PATCH)
	touch $@

# The package has both modules, and geozl_api.js loads the one that runs.
wasm: wasm64 wasm32
	cp $(WASM32_BUILD_DIR)/wasm/geozl32.js $(WASM32_BUILD_DIR)/wasm/geozl32.wasm $(WASM_BUILD_DIR)/wasm

wasm64: $(OPENZL)/CMakeLists.txt
	$(EMCMAKE) $(CMAKE) -S $(CORE) -B $(WASM_BUILD_DIR) $(WASM_FLAGS)
	$(CMAKE) --build $(WASM_BUILD_DIR) --target geozl_wasm

wasm32: $(OPENZL32)/.patched
	$(EMCMAKE) $(CMAKE) -S $(CORE) -B $(WASM32_BUILD_DIR) $(WASM_FLAGS) \
	      -DGEOZL_WASM32=ON -DGEOZL_OPENZL_DIR=$(abspath $(OPENZL32))
	$(CMAKE) --build $(WASM32_BUILD_DIR) --target geozl_wasm_module

WASM_BITS := 64 32

# One shell command, since make alone would run the folder `node` of emsdk.
wasm-test: wasm
	for bits in $(WASM_BITS); do \
		GEOZL_WASM_BITS=$$bits GEOZL_GOLDEN_DIR=$(abspath $(PY_DIR)/test/golden) \
			node --test $(WASM_BUILD_DIR)/wasm/tests/geozl_api.test.js || exit 1; \
	done; \
	node --test $(WASM_BUILD_DIR)/wasm/tests/wasm32.test.js

webgpu-test: wasm
	for bits in $(WASM_BITS); do \
		GEOZL_WASM_BITS=$$bits GEOZL_GOLDEN_DIR=$(abspath $(PY_DIR)/test/golden) \
			node $(WASM_BUILD_DIR)/wasm/tests/webgpu.js || exit 1; \
	done

# The R package builds GeoZL and OpenZL from source with their CMake files. From
# a checkout it reads them in place; its source package carries a copy, which
# r-vendor refreshes. The tests compare frames with Python's when $(PYTHON) has
# geozl.
BINDINGS_PYTHON = $$($(PYTHON) -c 'import geozl, sys; print(sys.executable)' 2>/dev/null)

r: $(OPENZL)/CMakeLists.txt
	Rscript -e 'roxygen2::roxygenise("$(R_DIR)")'
	GEOZL_PYTHON=$(BINDINGS_PYTHON) GEOZL_GOLDEN_DIR=$(abspath $(PY_DIR)/test/golden) \
		Rscript -e 'testthat::test_local("$(R_DIR)", reporter = "summary", stop_on_failure = TRUE)'

# The Julia package loads the libgeozl `make lib` builds here; a release ships
# it as an artifact.
julia: lib
	GEOZL_LIB_PATH=$(abspath $(BUILD_DIR)/$(FULLLIB)) GEOZL_PYTHON=$(BINDINGS_PYTHON) \
		GEOZL_GOLDEN_DIR=$(abspath $(PY_DIR)/test/golden) \
		$(JULIA) --project=$(JL_DIR) -e 'using Pkg; Pkg.test()'

r-vendor: $(OPENZL)/CMakeLists.txt
	$(PYTHON) tools/sync_r_vendor.py

r-check: r-vendor
	rm -rf $(R_BUILD) && mkdir -p $(R_BUILD)
	cd $(R_BUILD) && R CMD build $(abspath $(R_DIR))
	cd $(R_BUILD) && GEOZL_GOLDEN_DIR=$(abspath $(PY_DIR)/test/golden) \
		_R_CHECK_CRAN_INCOMING_REMOTE_=false R CMD check --no-manual geozl_*.tar.gz
	@sh tools/r_check_status.sh $(R_BUILD)/geozl.Rcheck/00check.log

# Every bit pattern a float32 can hold. Fuzzing says nobody found a
# counterexample, this says there is not one. The walks sit in the same test
# files and stride by default, GEOZL_EXHAUSTIVE opens them up. Minutes, so it is
# not part of test-c. Methodology from Fallin and Burtscher, arXiv:2407.15037,
# who tested LC the same way.
#
# -O2 because the walk is four billion iterations, and a clean ctest tree because
# the flags changed and the binaries alone do not say so.
exhaustive:
	@rm -rf $(CTEST_DIR)
	@GEOZL_EXHAUSTIVE=1 $(MAKE) test-c CTEST_OPT=-O2
	@$(MAKE) -C bench build/test_c_api
	@cd bench && GEOZL_EXHAUSTIVE=1 ./build/test_c_api

# Apple Command Line Tools clang has no fuzzer runtime, so on macOS default to
# Homebrew LLVM. Override with CLANG=/path/to/clang.
ifeq ($(UNAME),Darwin)
  BREW_LLVM := $(shell brew --prefix llvm 2>/dev/null)/bin/clang
  CLANG ?= $(if $(wildcard $(BREW_LLVM)),$(BREW_LLVM),clang)
else
  CLANG ?= clang
endif

fuzz-build: $(OPENZL)/CMakeLists.txt
	cmake -S $(CORE) -B core/build-fuzz -G $(GEN) -DCMAKE_BUILD_TYPE=$(BUILD) \
	      -DGEOZL_BUILD_FULL=ON -DGEOZL_SANITIZE=ON -DGEOZL_BUILD_FUZZERS=ON \
	      -DCMAKE_C_COMPILER=$(CLANG) -DCMAKE_CXX_COMPILER=$(CLANG)++
	cmake --build core/build-fuzz --target geozl_decode_fuzzer geozl_binding_fuzzer \
	      geozl_roundtrip_fuzzer geozl_quant_linear_fuzzer \
	      geozl_quant_log_fuzzer geozl_quant_sqrt_fuzzer geozl_pfor_fuzzer \
	      geozl_coeffs_fuzzer geozl_gpu_plan_fuzzer \
	      geozl_wavelet_plan_fuzzer

fuzz-seed: python
	@$(PYTHON) fuzz/gen_corpus.py $(FUZZ_CORPUS)/decode
	@$(PYTHON) fuzz/gen_quant_log_seeds.py $(FUZZ_CORPUS)/quant_log
	@for t in $(FUZZ_TARGETS); do \
	  mkdir -p $(FUZZ_CORPUS)/$$t; \
	  [ -d $(FUZZ_SEEDS)/$$t ] && cp -a $(FUZZ_SEEDS)/$$t/. $(FUZZ_CORPUS)/$$t/ || true; \
	done

# libFuzzer writes its per job logs to the working directory and its findings to
# artifact_prefix, so the runs happen from inside fuzz/out and nothing lands in
# the repo root.
#
# A forged size field must come back as a null allocation, which OpenZL handles.
# libFuzzer's malloc hook kills the run at 2 GB, but it only sees allocations ASan
# granted, so ASan has to refuse first: its limit sits below libFuzzer's.
FUZZ_ASAN := allocator_may_return_null=1:max_allocation_size_mb=1024

# fuzz/corpus/<target> is where each one writes what it found, and it is not
# transient. A long run is worth nothing if the next one starts cold, so
# clean-fuzz is the only thing that removes it.
fuzz: fuzz-build fuzz-seed
	@mkdir -p $(FUZZ_OUT)
	@for t in $(FUZZ_TARGETS); do \
	  d=$(abspath $(FUZZ_CORPUS))/$$t; mkdir -p $$d; \
	  echo "$$t fuzzer, $(FUZZ_TIME)s"; \
	  (cd $(FUZZ_OUT) && ASAN_OPTIONS=$(FUZZ_ASAN) \
	    $(abspath core/build-fuzz)/geozl_$${t}_fuzzer $$d \
	    -max_total_time=$(FUZZ_TIME) -max_len=4096 -jobs=$(FUZZ_JOBS) \
	    -artifact_prefix=$(abspath $(FUZZ_OUT))/ > $$t.log 2>&1) \
	    || : > $(abspath $(FUZZ_OUT))/crash-$$t-exit; \
	done

fuzz-report:
	@{ \
	  echo "geozl fuzz report"; \
	  echo "$(FUZZ_TIME)s per target, jobs $(FUZZ_JOBS)"; \
	  for t in $(FUZZ_TARGETS); do \
	    echo; echo "== $$t =="; \
	    grep -hE 'INITED|DONE|Loaded . modules' \
	      $(FUZZ_OUT)/$$t.log 2>/dev/null | head -4 || true; \
	    grep -hB2 -A12 -E 'runtime error|ERROR:|SUMMARY:' \
	      $(FUZZ_OUT)/$$t.log 2>/dev/null | head -30 || true; \
	  done; \
	  echo; echo "== findings =="; \
	  found=$$(ls -1 $(FUZZ_OUT) 2>/dev/null | grep -E '^(crash|oom|leak|timeout)-'); \
	  if [ -z "$$found" ]; then echo "none"; else \
	    for f in $$found; do \
	      echo "--- $$f ($$(wc -c < $(FUZZ_OUT)/$$f) bytes)"; \
	      od -An -tx1 -v $(FUZZ_OUT)/$$f | head -16; \
	    done; \
	  fi; \
	} > $(FUZZ_OUT)/report.txt
	@cat $(FUZZ_OUT)/report.txt
	@echo; echo "full report in $(FUZZ_OUT)/report.txt"


fuzz-check: fuzz fuzz-report
	@found=$$(ls -1 $(FUZZ_OUT) 2>/dev/null | grep -E '^(crash|oom|leak|timeout)-' || true); \
	if [ -n "$$found" ]; then \
	  echo "fuzzing found:"; echo "$$found"; exit 1; \
	fi; \
	echo "no findings in $(FUZZ_TIME)s per target"

# Replay the versioned inputs and include the cached corpus when present.
fuzz-replay: fuzz-build
	@mkdir -p $(FUZZ_OUT)
	@failed=""; \
	for t in $(FUZZ_TARGETS); do \
	  s=$(abspath $(FUZZ_SEEDS))/$$t; c=$(abspath $(FUZZ_CORPUS))/$$t; \
	  if [ -z "$$(ls -A $$s 2>/dev/null)" ]; then \
	    echo "missing replay input for $$t"; exit 1; \
	  fi; \
	  dirs=$$s; \
	  test -n "$$(ls -A $$c 2>/dev/null)" && dirs="$$dirs $$c"; \
	  echo "$$t replay"; \
	  (cd $(FUZZ_OUT) && ASAN_OPTIONS=$(FUZZ_ASAN) \
	    $(abspath core/build-fuzz)/geozl_$${t}_fuzzer $$dirs \
	    -runs=0 -max_len=4096 \
	    -artifact_prefix=$(abspath $(FUZZ_OUT))/ > $$t.log 2>&1) \
	    || { failed="$$failed $$t"; tail -30 $(FUZZ_OUT)/$$t.log; }; \
	done; \
	if [ -n "$$failed" ]; then echo "failed:$$failed"; exit 1; fi; \
	echo "all replay inputs passed"

clean-fuzz:
	rm -rf $(FUZZ_OUT) $(FUZZ_CORPUS) core/build-fuzz
	rm -f crash-* leak-* timeout-* oom-* fuzz-*.log

install: build
	cmake --install $(BUILD_DIR) --prefix $(PREFIX)

clean: clean-fuzz
	rm -rf core/build core/build-san $(WASM_BUILD_DIR) $(WASM32_BUILD_DIR) $(R_BUILD)
	cd $(R_DIR) && ./cleanup
	rm -rf $(PY_DIR)/build $(PY_DIR)/*.egg-info .pytest_cache
	rm -f $(PY_LIB_DIR)/libgeozl_kernels* $(PY_LIB_DIR)/geozl_kernels*.dll
	rm -f $(PY_LIB_DIR)/libgeozl.dylib $(PY_LIB_DIR)/libgeozl.so* $(PY_LIB_DIR)/geozl.dll
	find . -type d -name __pycache__ -prune -exec rm -rf {} +
	find . -type f -name '*.pyc' -delete
	$(CARGO) clean --manifest-path $(RUST_DIR)/Cargo.toml || rm -rf $(RUST_DIR)/target

help:
	@echo "make            build, stage the kernels lib, editable install, smoke load"
	@echo "make build      build libgeozl.a and the kernels lib only"
	@echo "make test       run the C tests under test/ then pytest"
	@echo "make test-c     run the C tests only, builds straight from source"
	@echo "make test-rust  run the Rust tests only"
	@echo "make exhaustive the C tests over every value of a type and above 4 GiB, minutes"
	@echo "make test-san   run both suites against an ASan and UBSan build"
	@echo "make test-notebooks     run the CPU example notebooks, minutes"
	@echo "make test-notebooks-gpu run the GPU example notebooks on a CUDA machine"
	@echo "make docs-examples run the Python, R and Julia docs examples"
	@echo "make wasm       build the JavaScript package, wasm64 and wasm32"
	@echo "make wasm-test  build it and run the Node tests on both"
	@echo "make webgpu-test check WebGPU in Chrome"
	@echo "make r          test the R package from the checkout"
	@echo "make r-vendor   copy the native sources into the R source package"
	@echo "make r-check    vendor, build and R CMD check the R source package"
	@echo "make julia      test the Julia package against this checkout's libgeozl"
	@echo "make rust       generate the Rust bindings"
	@echo "make fuzz       build and run the fuzzers, report in fuzz/out (needs clang)"
	@echo "make fuzz-check run the fuzzers and fail on a finding"
	@echo "make fuzz-replay run each saved corpus once"
	@echo "make fuzz-build build the fuzzers without running them"
	@echo "make clean-fuzz remove fuzz output, every corpus and the build tree"
	@echo "make install    cmake --install into PREFIX ($(PREFIX))"
	@echo "make clean      remove all build output, caches and generated files"
	@echo "make submodules fetch or update OpenZL (zstd + lz4)"
	@echo ""
	@echo "vars  BUILD=Debug  PYTHON=python3.12  GEN='Unix Makefiles'  PREFIX=/opt"
	@echo "      FULL=OFF (kernels lib only, no OpenZL compile)"
	@echo "      SAN=ON (ASan and UBSan, Linux and macOS, separate build-san tree)"
	@echo "      FUZZ_TIME=600 FUZZ_JOBS=8 (seconds per fuzz target, worker count)"
	@echo "      CMAKE_FLAGS=-DGEOZL_USE_SYSTEM_OPENZL=ON"
