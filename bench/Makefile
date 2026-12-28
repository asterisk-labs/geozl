# GPU tests and benchmarks. Set SLANGC for kernel builds. `make hosts-cuda`
# builds the CUDA benchmarks without slangc when PTX was built elsewhere.

SLANGC ?= slangc
PYTHON ?= python3
# Extra cmake options for the static GeoZL, e.g. -DGEOZL_WERROR=ON.
CMAKE_FLAGS ?=
# SAN=ON builds the host tests and their static GeoZL with ASan and UBSan.
SAN ?= OFF
UNAME := $(shell uname -s)
CORE := ../core
OPENZL := ../extern/openzl
RUNTIME := $(CORE)/src/runtime
TESTS := ../test/gpu
SLANG_DEPS := $(shell find $(CORE)/src -name '*.slang') \
	../tools/build_gpu_modules.py ../tools/check_slang_layout.py

# Everything links a static GeoZL with the GPU decoder and OpenZL inside, where
# the internal symbols are reachable.
STATIC := $(CORE)/build-gpu
ifeq ($(SAN),ON)
STATIC := $(CORE)/build-gpu-san
override CMAKE_FLAGS += -DGEOZL_SANITIZE=ON
endif
LIBS := $(STATIC)/libgeozl.a $(STATIC)/openzl/libopenzl.a \
	$(STATIC)/openzl/zstd_build/lib/libzstd.a \
	$(STATIC)/openzl/lz4_build/liblz4.a -lpthread -lm
CFLAGS := -O3 -std=gnu11 -Wall -I$(TESTS) -I$(CORE)/include -I$(CORE)/src \
	-I$(STATIC)/openzl/include -I$(OPENZL)/include -I$(OPENZL)/src
ifeq ($(UNAME),Darwin)
LIBS += -framework Metal -framework Foundation
else
CFLAGS += -D_GNU_SOURCE
LIBS += -ldl
endif
ifeq ($(SAN),ON)
# Every rule compiles and links in one command, so the flags reach the link.
CFLAGS += -fsanitize=address,undefined,float-cast-overflow \
	-fno-sanitize-recover=all -fno-omit-frame-pointer -g
endif

# The tests of the kernels and the benchmarks run on one backend and read their
# modules from a folder.
BACKENDS := metal cuda vulkan hip
BACKEND_metal := GEOZL_GPU_BACKEND_METAL
BACKEND_cuda := GEOZL_GPU_BACKEND_CUDA
BACKEND_vulkan := GEOZL_GPU_BACKEND_VULKAN
BACKEND_hip := GEOZL_GPU_BACKEND_HIP
MODULES := build/modules
KERNEL_TESTS := test_pfor_decode test_pfor_list test_pivco_decode test_pivco_e2e
BENCHES := pfor pivco decode
# These need no device.
CHECKS := test_bench test_pfor_capture test_pivco_capture test_pivco_plan \
	test_planar_scan test_runtime_validation test_vulkan_memory test_c_api \
	test_gpu_decode_mock
# SYCL is only on Linux and Windows.
ifeq ($(UNAME),Linux)
CHECKS += test_gpu_sycl
endif

.PHONY: metal cuda vulkan hosts-cuda check check-metal check-cuda \
	check-vulkan check-hip check-gpu-decode check-runtime-metal \
	$(BACKENDS:%=check-kernels-%) geozl-static
metal: $(MODULES)/.metal $(BENCHES:%=build/%_metal)
cuda: $(MODULES)/.ptx $(BENCHES:%=build/%_cuda)
vulkan: $(MODULES)/.spv $(BENCHES:%=build/%_vulkan)
hosts-cuda: $(BENCHES:%=build/%_cuda)

check: $(CHECKS:%=build/%)
	@set -e; for test in $^; do ./$$test; done
check-metal: check-runtime-metal check-kernels-metal check-gpu-decode
check-cuda: check-kernels-cuda check-gpu-decode
check-vulkan: check-kernels-vulkan build/test_gpu_decode build/test_gpu_export
	GEOZL_TEST_GPU=vulkan ./build/test_gpu_decode
	GEOZL_TEST_GPU=vulkan ./build/test_gpu_export
check-hip: check-kernels-hip build/test_gpu_decode
	GEOZL_TEST_GPU=hip ./build/test_gpu_decode
check-gpu-decode: build/test_gpu_decode
	./build/test_gpu_decode
check-runtime-metal: build/test_runtime_metal
	./build/test_runtime_metal

build:
	mkdir -p build

$(MODULES)/.%: $(SLANG_DEPS)
	$(PYTHON) ../tools/build_gpu_modules.py $(SLANGC) $* $(MODULES)
	touch $@

# CMake handles rebuilds, and every binary links again after it. Reconfigure
# when CMAKE_FLAGS is set so an existing build uses them.
geozl-static:
	@if test ! -f $(STATIC)/CMakeCache.txt || test -n "$(CMAKE_FLAGS)"; then \
		cmake -S $(CORE) -B $(STATIC) -DCMAKE_BUILD_TYPE=Release \
		-DBUILD_SHARED_LIBS=OFF -DGEOZL_BUILD_KERNELS_SHARED=OFF -DGEOZL_BUILD_GPU=ON \
		$(CMAKE_FLAGS) >/dev/null; fi
	cmake --build $(STATIC) --target geozl

check-kernels-metal: $(MODULES)/.metal
check-kernels-cuda: $(MODULES)/.ptx
check-kernels-vulkan: $(MODULES)/.spv
# HIP needs more than slangc, so its tests run the modules in the repository.
check-kernels-hip: MODULES := $(CORE)/modules

define BACKEND_RULES
check-kernels-$(1): $(KERNEL_TESTS:%=build/%_$(1))
	@set -e; for test in $(KERNEL_TESTS); do \
		./build/$$$${test}_$(1) $$(MODULES); done
$(KERNEL_TESTS:%=build/%_$(1)): build/%_$(1): $(TESTS)/%.c \
		$(TESTS)/codec_runner.c geozl-static | build
	$(CC) $(CFLAGS) -DGPU_BACKEND=$(BACKEND_$(1)) $$(filter %.c,$$^) \
		$(LIBS) -o $$@
$(BENCHES:%=build/%_$(1)): build/%_$(1): %_bench.c bench.c gpu.c \
		$(TESTS)/codec_runner.c geozl-static | build
	$(CC) $(CFLAGS) -DGPU_BACKEND=$(BACKEND_$(1)) $$(filter %.c,$$^) \
		$(LIBS) -o $$@
endef
$(foreach backend,$(BACKENDS),$(eval $(call BACKEND_RULES,$(backend))))

build/api_metal build/api_cuda: api_bench.c bench.c geozl-static | build
	$(CC) $(CFLAGS) $(filter %.c,$^) $(LIBS) -o $@

build/test_bench: test_bench.c bench.c geozl-static | build
	$(CC) $(CFLAGS) $(filter %.c,$^) $(LIBS) -o $@

# The C API calls that take an OpenZL compressor. This is the one place that
# links GeoZL and OpenZL statically, so their tests live here too.
build/test_c_api: ../test/api/test_c_api.c geozl-static | build
	$(CC) $(CFLAGS) $< $(LIBS) -o $@

build/test_pfor_capture build/test_pivco_capture build/test_gpu_decode \
		build/test_gpu_export: build/%: $(TESTS)/%.c \
		$(TESTS)/capture_frame_builder.c geozl-static | build
	$(CC) $(CFLAGS) $(filter %.c,$^) $(LIBS) -o $@

build/test_pivco_plan build/test_planar_scan build/test_runtime_validation: \
		build/%: $(TESTS)/%.c geozl-static | build
	$(CC) $(CFLAGS) $< $(LIBS) -o $@

build/test_runtime_metal: $(TESTS)/test_runtime_metal.m geozl-static | build
	$(CC) $(CFLAGS) -fobjc-arc $< $(LIBS) -o $@

# Includes the Vulkan runtime, which macOS builds of GeoZL leave out.
build/test_vulkan_memory: $(TESTS)/test_vulkan_memory.c \
		$(RUNTIME)/runtime.c geozl-static | build
	$(CC) $(CFLAGS) -DGEOZL_GPU_VULKAN $(filter %.c,$^) -ldl -lpthread -lm -o $@

# Replaces the four backends, so it builds the decoder again without them.
build/test_gpu_decode_mock: $(TESTS)/test_gpu_decode_mock.c \
		$(CORE)/src/api/gpu_decode.c $(CORE)/src/api/gpu_dlpack.c \
		$(RUNTIME)/codec.c $(RUNTIME)/runtime.c $(RUNTIME)/staging_arena.c \
		$(wildcard $(CORE)/src/codecs/*/gpu/*.c) geozl-static | build
	$(CC) $(CFLAGS) -DGEOZL_GPU_CUDA -DGEOZL_GPU_METAL -DGEOZL_GPU_VULKAN \
		-DGEOZL_GPU_HIP $(filter %.c,$^) $(LIBS) -o $@

# Stand-ins for Intel's libraries, with their names. The one in older lacks a
# method.
FAKE_SYCL = $(CXX) $(filter-out -std=gnu11,$(CFLAGS)) -std=c++17 -fPIC -shared
build/libsycl.so.%: $(TESTS)/fake_sycl.cpp $(TESTS)/fake_sycl.h | build
	$(FAKE_SYCL) -DFAKE_SYCL=$* -Wl,-soname,$(@F) $< -o $@
build/older/libsycl.so.8: $(TESTS)/fake_sycl.cpp $(TESTS)/fake_sycl.h | build
	mkdir -p $(@D)
	$(FAKE_SYCL) -DFAKE_SYCL=8 -Dget_context=other -Wl,-soname,$(@F) $< -o $@
build/libze_loader.so.1: $(TESTS)/fake_level_zero.c $(TESTS)/fake_sycl.h \
		$(RUNTIME)/sycl_api.h | build
	$(CC) $(CFLAGS) -fPIC -shared -Wl,-soname,$(@F) $< -o $@
build/test_gpu_sycl: $(TESTS)/test_gpu_sycl.c geozl-static \
		build/libsycl.so.8 build/libsycl.so.9 build/older/libsycl.so.8 \
		build/libze_loader.so.1 | build
	$(CC) $(CFLAGS) $< $(LIBS) -o $@
