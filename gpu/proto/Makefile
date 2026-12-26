# Prototype build. Set SLANGC for kernel builds. `make hosts-cuda` builds
# benchmarks without slangc when PTX was built elsewhere.

SLANGC ?= slangc
PYTHON ?= python3
# Extra cmake options for the static GeoZL, e.g. -DGEOZL_WERROR=ON.
CMAKE_FLAGS ?=
# SAN=ON builds the host tests and their static GeoZL with ASan and UBSan.
SAN ?= OFF
SLANG_VERSION := 2026.19
UNAME := $(shell uname -s)
CORE := ../../core
OPENZL := ../../extern/openzl
KERNELS := ../kernels
SLANG_DEPS := $(shell find $(KERNELS) -name '*.slang')
PFOR_PROGRAM := $(KERNELS)/programs/pfor.slang
PIVCO_PROGRAM := $(KERNELS)/programs/pivco.slang
SLANG_LAYOUT := ../../tools/check_slang_layout.py
entries = $(foreach e,$(1),-entry $(e) -stage compute)
PFOR_ENTRIES := $(call entries,unpack_blocks size_chunks plan_blocks decode_strips copy_raw)
PIVCO_ENTRIES := $(call entries,decode_symbols unpack_lane_blocks join_lanes scan_planes scan_rows scan_columns copy_raw)

# planar_zigzag_pfor needs only GeoZL's kernels.
PFOR_SRCS := pfor_bench.c bench.c \
	$(CORE)/src/gpu/pfor_plan.c \
	$(CORE)/src/gpu/pfor_plan_parallel.c \
	$(CORE)/src/pfor/encode_pfor_kernel.c \
	$(CORE)/src/pfor/decode_pfor_kernel.c \
	$(CORE)/src/planar_zigzag_pfor/encode_planar_zigzag_pfor_kernel.c \
	$(CORE)/src/planar_zigzag_pfor/decode_planar_zigzag_pfor_kernel.c \
	$(CORE)/src/common/simd.c
CFLAGS := -O3 -std=c11 -Wall -I$(CORE)/src
ifeq ($(UNAME),Linux)
CFLAGS += -D_POSIX_C_SOURCE=200809L
endif

# planar_zigzag_lanes runs real frames, so it links a static GeoZL with OpenZL
# inside, where the internal symbols the spy decoder and the planner use are
# reachable.
STATIC := $(CORE)/build-gpu
ifeq ($(SAN),ON)
STATIC := $(CORE)/build-gpu-san
override CMAKE_FLAGS += -DGEOZL_SANITIZE=ON
endif
PIVCO_LIBS := $(STATIC)/libgeozl.a $(STATIC)/openzl/libopenzl.a \
	$(STATIC)/openzl/zstd_build/lib/libzstd.a $(STATIC)/openzl/lz4_build/liblz4.a
PIVCO_SRCS := pivco_bench.c $(CORE)/src/gpu/pivco_capture.c \
	$(CORE)/src/gpu/pivco_plan.c $(CORE)/src/gpu/pivco_decode.c \
	$(CORE)/src/gpu/pivco_plan_parallel.c \
	$(CORE)/src/gpu/pfor_plan.c $(CORE)/src/gpu/frame_batch.c \
	$(CORE)/src/gpu/staging_arena.c \
	$(CORE)/src/gpu/planar_scan.c bench.c
DECODE_SRCS := decode_bench.c bench.c gpu.c $(CORE)/src/gpu/frame_batch.c \
	$(CORE)/src/gpu/staging_arena.c \
	$(CORE)/src/gpu/pfor_decode.c $(CORE)/src/gpu/pfor_capture.c \
	$(CORE)/src/gpu/pfor_plan.c $(CORE)/src/gpu/pfor_plan_parallel.c \
	$(CORE)/src/gpu/pivco_decode.c $(CORE)/src/gpu/pivco_capture.c \
	$(CORE)/src/gpu/pivco_plan.c $(CORE)/src/gpu/pivco_plan_parallel.c \
	$(CORE)/src/gpu/planar_scan.c
# The host side of the public decoder, without a backend or its kernels.
DECODER_SRCS := $(CORE)/src/gpu/decode.c $(CORE)/src/gpu/runtime.c \
	$(CORE)/src/gpu/frame_batch.c $(CORE)/src/gpu/staging_arena.c \
	$(CORE)/src/gpu/pfor_decode.c $(CORE)/src/gpu/pfor_capture.c \
	$(CORE)/src/gpu/pfor_plan.c $(CORE)/src/gpu/pfor_plan_parallel.c \
	$(CORE)/src/gpu/pivco_decode.c $(CORE)/src/gpu/pivco_capture.c \
	$(CORE)/src/gpu/pivco_plan.c $(CORE)/src/gpu/pivco_plan_parallel.c \
	$(CORE)/src/gpu/planar_scan.c
PIVCO_CFLAGS := -O3 -std=gnu11 -Wall -I$(CORE)/include -I$(CORE)/src \
	-I$(STATIC)/openzl/include -I$(OPENZL)/include -I$(OPENZL)/src
# Each binary links one backend; GPU_BACKEND names it for tests and benchmarks.
METAL_RUNTIME_SRCS := $(CORE)/src/gpu/runtime.c $(CORE)/src/gpu/runtime_metal.m
CUDA_RUNTIME_SRCS := $(CORE)/src/gpu/runtime.c $(CORE)/src/gpu/runtime_cuda.c
METAL_RUNTIME := $(METAL_RUNTIME_SRCS) -DGEOZL_GPU_METAL \
	-DGPU_BACKEND=GEOZL_GPU_BACKEND_METAL
CUDA_RUNTIME := $(CUDA_RUNTIME_SRCS) -DGEOZL_GPU_CUDA \
	-DGPU_BACKEND=GEOZL_GPU_BACKEND_CUDA
VULKAN_RUNTIME_SRCS := $(CORE)/src/gpu/runtime.c $(CORE)/src/gpu/runtime_vulkan.c
VULKAN_RUNTIME := $(VULKAN_RUNTIME_SRCS) -DGEOZL_GPU_VULKAN \
	-DGPU_BACKEND=GEOZL_GPU_BACKEND_VULKAN
HIP_RUNTIME_SRCS := $(CORE)/src/gpu/runtime.c $(CORE)/src/gpu/runtime_hip.c
HIP_RUNTIME := $(HIP_RUNTIME_SRCS) -DGEOZL_GPU_HIP \
	-DGPU_BACKEND=GEOZL_GPU_BACKEND_HIP
GPU_COMMON := gpu.c gpu.h $(CORE)/src/gpu/runtime.h \
	$(CORE)/src/gpu/runtime_internal.h
# Backend checks need a device; check runs without one.
CHECKS := build/test_bench build/test_pfor_capture build/test_pivco_capture \
	build/test_pivco_plan build/test_planar_scan build/test_runtime_validation \
	build/test_vulkan_memory build/test_c_api build/test_gpu_decode_mock
ifeq ($(SAN),ON)
# Every rule compiles and links in one command, so the flags reach the link.
SAN_FLAGS := -fsanitize=address,undefined,float-cast-overflow \
	-fno-sanitize-recover=all -fno-omit-frame-pointer -g
CFLAGS += $(SAN_FLAGS)
PIVCO_CFLAGS += $(SAN_FLAGS)
endif

.PHONY: metal cuda vulkan hosts-cuda check check-metal check-cuda check-slang check-pfor-metal \
	check-gpu-decode check-vulkan check-runtime-metal \
	check-pivco-metal check-pfor-cuda check-pivco-cuda check-pfor-vulkan \
	check-pivco-vulkan check-hip geozl-static
metal: check-slang build/pfor_metal build/pzp1.metal build/pzp2.metal build/pivco_metal build/pzv1.metal build/pzv2.metal build/pzv4.metal build/decode_metal
cuda: check-slang build/pfor_cuda build/pzp1.ptx build/pzp2.ptx build/pivco_cuda build/pzv1.ptx build/pzv2.ptx build/pzv4.ptx build/decode_cuda
vulkan: check-slang build/pfor_vulkan build/pzp1.spv build/pzp2.spv build/pivco_vulkan build/pzv1.spv build/pzv2.spv build/pzv4.spv build/decode_vulkan
hosts-cuda: build/pfor_cuda build/pivco_cuda build/decode_cuda
check-slang:
	@test "$$($(SLANGC) -version 2>&1 | head -n 1)" = "$(SLANG_VERSION)" || \
		{ echo "Slang $(SLANG_VERSION) is required"; exit 1; }
check: $(CHECKS)
	./build/test_bench
	./build/test_pfor_capture
	./build/test_pivco_capture
	./build/test_pivco_plan
	./build/test_planar_scan
	./build/test_runtime_validation
	./build/test_vulkan_memory
	./build/test_c_api
	./build/test_gpu_decode_mock
check-pfor-metal: build/test_pfor_decode_metal build/test_pfor_list_metal build/pzp1.metal build/pzp2.metal
	./build/test_pfor_decode_metal build/pzp1.metal build/pzp2.metal
	./build/test_pfor_list_metal build/pzp1.metal build/pzp2.metal
check-pivco-metal: build/test_pivco_decode_metal build/test_pivco_e2e_metal build/pzv1.metal build/pzv2.metal build/pzv4.metal
	./build/test_pivco_decode_metal build/pzv1.metal
	./build/test_pivco_e2e_metal build/pzv1.metal build/pzv2.metal build/pzv4.metal
check-pfor-cuda: build/test_pfor_decode_cuda build/test_pfor_list_cuda build/pzp1.ptx build/pzp2.ptx
	./build/test_pfor_decode_cuda build/pzp1.ptx build/pzp2.ptx
	./build/test_pfor_list_cuda build/pzp1.ptx build/pzp2.ptx
check-pivco-cuda: build/test_pivco_decode_cuda build/test_pivco_e2e_cuda build/pzv1.ptx build/pzv2.ptx build/pzv4.ptx
	./build/test_pivco_decode_cuda build/pzv1.ptx
	./build/test_pivco_e2e_cuda build/pzv1.ptx build/pzv2.ptx build/pzv4.ptx
check-metal: check-slang check-runtime-metal check-pfor-metal check-pivco-metal \
	check-gpu-decode
check-runtime-metal: build/test_runtime_metal
	./build/test_runtime_metal
check-pfor-vulkan: build/test_pfor_decode_vulkan build/test_pfor_list_vulkan build/pzp1.spv build/pzp2.spv
	./build/test_pfor_decode_vulkan build/pzp1.spv build/pzp2.spv
	./build/test_pfor_list_vulkan build/pzp1.spv build/pzp2.spv
check-pivco-vulkan: build/test_pivco_decode_vulkan build/test_pivco_e2e_vulkan build/pzv1.spv build/pzv2.spv build/pzv4.spv
	./build/test_pivco_decode_vulkan build/pzv1.spv
	./build/test_pivco_e2e_vulkan build/pzv1.spv build/pzv2.spv build/pzv4.spv
check-cuda: check-slang check-pfor-cuda check-pivco-cuda check-gpu-decode
check-vulkan: check-slang check-pfor-vulkan check-pivco-vulkan \
		build/test_gpu_decode build/test_gpu_export
	GEOZL_TEST_GPU=vulkan ./build/test_gpu_decode
	GEOZL_TEST_GPU=vulkan ./build/test_gpu_export
# slangc does not write HIP, so these run the modules the library ships.
HIP_MODULES := $(CORE)/src/gpu/modules
check-hip: build/test_pfor_decode_hip build/test_pfor_list_hip \
		build/test_pivco_decode_hip build/test_pivco_e2e_hip build/test_gpu_decode
	./build/test_pfor_decode_hip $(HIP_MODULES)/pfor1.hip $(HIP_MODULES)/pfor2.hip
	./build/test_pfor_list_hip $(HIP_MODULES)/pfor1.hip $(HIP_MODULES)/pfor2.hip
	./build/test_pivco_decode_hip $(HIP_MODULES)/pivco1.hip
	./build/test_pivco_e2e_hip $(HIP_MODULES)/pivco1.hip $(HIP_MODULES)/pivco2.hip \
		$(HIP_MODULES)/pivco4.hip
	GEOZL_TEST_GPU=hip ./build/test_gpu_decode
check-gpu-decode: build/test_gpu_decode
	./build/test_gpu_decode

build:
	mkdir -p build

# Both flavours link into build/, so a stamp names the last one and switching
# SAN relinks the host tests.
FLAVOUR := build/.san-$(SAN)
$(FLAVOUR): | build
	rm -f build/.san-*
	touch $@
$(CHECKS): $(FLAVOUR)

build/pzp%.metal: $(PFOR_PROGRAM) $(SLANG_DEPS) $(SLANG_LAYOUT) | build
	@test "$$($(SLANGC) -version 2>&1 | head -n 1)" = "$(SLANG_VERSION)" || \
		{ echo "Slang $(SLANG_VERSION) is required"; exit 1; }
	$(SLANGC) $< $(PFOR_ENTRIES) -target metal -D ELT_BYTES=$* \
		-reflection-json $@.json -o $@
	$(PYTHON) $(SLANG_LAYOUT) $@.json pfor
	@touch $@

build/pzp%.ptx: $(PFOR_PROGRAM) $(SLANG_DEPS) $(SLANG_LAYOUT) | build
	@test "$$($(SLANGC) -version 2>&1 | head -n 1)" = "$(SLANG_VERSION)" || \
		{ echo "Slang $(SLANG_VERSION) is required"; exit 1; }
	$(SLANGC) $< $(PFOR_ENTRIES) -target ptx -D ELT_BYTES=$* \
		-reflection-json $@.json -o $@
	$(PYTHON) $(SLANG_LAYOUT) $@.json pfor
	@touch $@

# Preserve entry point names for runtime lookup.
build/pzp%.spv: $(PFOR_PROGRAM) $(SLANG_DEPS) $(SLANG_LAYOUT) | build
	@test "$$($(SLANGC) -version 2>&1 | head -n 1)" = "$(SLANG_VERSION)" || \
		{ echo "Slang $(SLANG_VERSION) is required"; exit 1; }
	$(SLANGC) $< $(PFOR_ENTRIES) -target spirv -fvk-use-entrypoint-name -D VK_GROUP_BASE \
		-D ELT_BYTES=$* -reflection-json $@.json -o $@
	$(PYTHON) $(SLANG_LAYOUT) $@.json pfor
	@touch $@

build/pzv%.spv: $(PIVCO_PROGRAM) $(SLANG_DEPS) $(SLANG_LAYOUT) | build
	@test "$$($(SLANGC) -version 2>&1 | head -n 1)" = "$(SLANG_VERSION)" || \
		{ echo "Slang $(SLANG_VERSION) is required"; exit 1; }
	$(SLANGC) $< $(PIVCO_ENTRIES) -target spirv -fvk-use-entrypoint-name -D VK_GROUP_BASE \
		-D ELT_BYTES=$* -reflection-json $@.json -o $@
	$(PYTHON) $(SLANG_LAYOUT) $@.json pivco
	@touch $@

build/pzv%.metal: $(PIVCO_PROGRAM) $(SLANG_DEPS) $(SLANG_LAYOUT) | build
	@test "$$($(SLANGC) -version 2>&1 | head -n 1)" = "$(SLANG_VERSION)" || \
		{ echo "Slang $(SLANG_VERSION) is required"; exit 1; }
	$(SLANGC) $< $(PIVCO_ENTRIES) -target metal -D ELT_BYTES=$* \
		-reflection-json $@.json -o $@
	$(PYTHON) $(SLANG_LAYOUT) $@.json pivco
	@touch $@

build/pzv%.ptx: $(PIVCO_PROGRAM) $(SLANG_DEPS) $(SLANG_LAYOUT) | build
	@test "$$($(SLANGC) -version 2>&1 | head -n 1)" = "$(SLANG_VERSION)" || \
		{ echo "Slang $(SLANG_VERSION) is required"; exit 1; }
	$(SLANGC) $< $(PIVCO_ENTRIES) -target ptx -D ELT_BYTES=$* \
		-reflection-json $@.json -o $@
	$(PYTHON) $(SLANG_LAYOUT) $@.json pivco
	@touch $@

build/pfor_metal: $(PFOR_SRCS) $(GPU_COMMON) \
		$(METAL_RUNTIME_SRCS) bench.h | build
	clang $(CFLAGS) -fobjc-arc $(METAL_RUNTIME) gpu.c \
		$(PFOR_SRCS) -framework Metal -framework Foundation -o $@

build/pfor_cuda: $(PFOR_SRCS) $(GPU_COMMON) \
		$(CUDA_RUNTIME_SRCS) bench.h | build
	cc $(CFLAGS) -D_GNU_SOURCE $(CUDA_RUNTIME) gpu.c \
		$(PFOR_SRCS) -ldl -lpthread -lm -o $@

build/pfor_vulkan: $(PFOR_SRCS) $(GPU_COMMON) \
		$(VULKAN_RUNTIME_SRCS) bench.h | build
	cc $(CFLAGS) -D_GNU_SOURCE $(VULKAN_RUNTIME) gpu.c \
		$(PFOR_SRCS) -ldl -lpthread -lm -o $@

build/test_bench: test_bench.c bench.c bench.h \
		$(CORE)/src/gpu/pfor_plan.c $(CORE)/src/gpu/pfor_plan_parallel.c \
		$(CORE)/src/gpu/pfor_plan.h | build
	cc $(CFLAGS) test_bench.c bench.c $(CORE)/src/gpu/pfor_plan.c \
		$(CORE)/src/gpu/pfor_plan_parallel.c \
		-lpthread -lm -o $@

build/test_pivco_capture: ../../test/gpu/test_pivco_capture.c \
		../../test/gpu/capture_frame_builder.c \
		../../test/gpu/capture_frame_builder.h \
		$(CORE)/src/gpu/pivco_capture.c $(CORE)/src/gpu/pivco_capture.h \
		geozl-static | build
	cc $(PIVCO_CFLAGS) ../../test/gpu/test_pivco_capture.c \
		../../test/gpu/capture_frame_builder.c \
		$(CORE)/src/gpu/pivco_capture.c $(PIVCO_LIBS) -lm -o $@

build/test_pivco_plan: ../../test/gpu/test_pivco_plan.c \
		$(CORE)/src/gpu/pivco_plan.c $(CORE)/src/gpu/pivco_plan.h \
		$(CORE)/src/gpu/pivco_plan_parallel.c \
		$(CORE)/src/gpu/pfor_plan.c geozl-static | build
	cc $(PIVCO_CFLAGS) ../../test/gpu/test_pivco_plan.c \
		$(CORE)/src/gpu/pivco_plan.c $(CORE)/src/gpu/pivco_plan_parallel.c \
		$(CORE)/src/gpu/pfor_plan.c $(PIVCO_LIBS) -lpthread -lm -o $@

build/test_pfor_capture: ../../test/gpu/test_pfor_capture.c \
		../../test/gpu/capture_frame_builder.c \
		../../test/gpu/capture_frame_builder.h \
		$(CORE)/src/gpu/pfor_capture.c $(CORE)/src/gpu/pfor_capture.h \
		geozl-static | build
	cc $(PIVCO_CFLAGS) ../../test/gpu/test_pfor_capture.c \
		../../test/gpu/capture_frame_builder.c \
		$(CORE)/src/gpu/pfor_capture.c $(PIVCO_LIBS) -lm -o $@

build/test_planar_scan: ../../test/gpu/test_planar_scan.c \
		$(CORE)/src/gpu/planar_scan.c $(CORE)/src/gpu/planar_scan.h | build
	cc $(CFLAGS) ../../test/gpu/test_planar_scan.c \
		$(CORE)/src/gpu/planar_scan.c -o $@

build/test_runtime_validation: ../../test/gpu/test_runtime_validation.c \
		$(CORE)/src/gpu/runtime.h $(CORE)/src/gpu/runtime_internal.h | build
	cc $(CFLAGS) ../../test/gpu/test_runtime_validation.c -o $@

build/test_vulkan_memory: ../../test/gpu/test_vulkan_memory.c \
		$(VULKAN_RUNTIME_SRCS) $(CORE)/src/gpu/vulkan_api.h \
		$(CORE)/src/gpu/runtime.h $(CORE)/src/gpu/runtime_internal.h | build
	cc $(CFLAGS) -D_GNU_SOURCE -DGEOZL_GPU_VULKAN \
		../../test/gpu/test_vulkan_memory.c $(CORE)/src/gpu/runtime.c \
		-ldl -lpthread -lm -o $@

build/test_runtime_metal: ../../test/gpu/test_runtime_metal.m \
		$(METAL_RUNTIME_SRCS) $(CORE)/src/gpu/runtime.h \
		$(CORE)/src/gpu/runtime_internal.h $(CORE)/src/gpu/staging_arena.c \
		$(CORE)/src/gpu/staging_arena.h | build
	clang $(CFLAGS) -fobjc-arc $(METAL_RUNTIME) \
		$(CORE)/src/gpu/staging_arena.c ../../test/gpu/test_runtime_metal.m \
		-framework Metal -framework Foundation -o $@

build/test_pfor_decode_metal: ../../test/gpu/test_pfor_decode.c \
		$(CORE)/src/gpu/pfor_decode.c $(CORE)/src/gpu/frame_batch.c \
		$(CORE)/src/gpu/staging_arena.c \
		$(CORE)/src/gpu/pfor_capture.c $(CORE)/src/gpu/pfor_plan.c \
		$(CORE)/src/gpu/pfor_plan_parallel.c \
		$(CORE)/src/gpu/planar_scan.c $(METAL_RUNTIME_SRCS) \
		geozl-static | build
	clang $(PIVCO_CFLAGS) -fobjc-arc $(METAL_RUNTIME) \
		$(CORE)/src/gpu/pfor_decode.c $(CORE)/src/gpu/frame_batch.c \
		$(CORE)/src/gpu/staging_arena.c \
		$(CORE)/src/gpu/pfor_capture.c $(CORE)/src/gpu/pfor_plan.c \
		$(CORE)/src/gpu/pfor_plan_parallel.c \
		$(CORE)/src/gpu/planar_scan.c ../../test/gpu/test_pfor_decode.c \
		$(PIVCO_LIBS) -framework Metal -framework Foundation -o $@

build/test_pfor_list_metal: ../../test/gpu/test_pfor_list.c \
		$(CORE)/src/gpu/pfor_plan.c $(METAL_RUNTIME_SRCS) | build
	clang $(PIVCO_CFLAGS) -fobjc-arc $(METAL_RUNTIME) \
		$(CORE)/src/gpu/pfor_plan.c ../../test/gpu/test_pfor_list.c \
		-framework Metal -framework Foundation -o $@

build/test_pivco_decode_metal: ../../test/gpu/test_pivco_decode.c \
		$(CORE)/src/gpu/pivco_plan.c $(CORE)/src/gpu/pfor_plan.c \
		$(METAL_RUNTIME_SRCS) geozl-static | build
	clang $(PIVCO_CFLAGS) -fobjc-arc $(METAL_RUNTIME) \
		$(CORE)/src/gpu/pivco_plan.c $(CORE)/src/gpu/pfor_plan.c \
		../../test/gpu/test_pivco_decode.c $(PIVCO_LIBS) \
		-framework Metal -framework Foundation -o $@

build/test_pivco_e2e_metal: ../../test/gpu/test_pivco_e2e.c \
		$(CORE)/src/gpu/pivco_decode.c $(CORE)/src/gpu/frame_batch.c \
		$(CORE)/src/gpu/staging_arena.c \
		$(CORE)/src/gpu/pivco_capture.c $(CORE)/src/gpu/pivco_plan.c \
		$(CORE)/src/gpu/pivco_plan_parallel.c $(CORE)/src/gpu/pfor_plan.c \
		$(CORE)/src/gpu/planar_scan.c $(METAL_RUNTIME_SRCS) \
		geozl-static | build
	clang $(PIVCO_CFLAGS) -fobjc-arc $(METAL_RUNTIME) \
		$(CORE)/src/gpu/pivco_decode.c $(CORE)/src/gpu/frame_batch.c \
		$(CORE)/src/gpu/staging_arena.c \
		$(CORE)/src/gpu/pivco_capture.c $(CORE)/src/gpu/pivco_plan.c \
		$(CORE)/src/gpu/pivco_plan_parallel.c $(CORE)/src/gpu/pfor_plan.c \
		$(CORE)/src/gpu/planar_scan.c ../../test/gpu/test_pivco_e2e.c \
		$(PIVCO_LIBS) -lpthread -lm -framework Metal -framework Foundation -o $@

# Build runtime tests for CUDA, Vulkan and HIP. $(1) names the backend and $(2)
# supplies its sources and flags.
define RUNTIME_TESTS
build/test_pfor_decode_$(1): ../../test/gpu/test_pfor_decode.c \
		$(CORE)/src/gpu/pfor_decode.c $(CORE)/src/gpu/frame_batch.c \
		$(CORE)/src/gpu/staging_arena.c \
		$(CORE)/src/gpu/pfor_capture.c $(CORE)/src/gpu/pfor_plan.c \
		$(CORE)/src/gpu/pfor_plan_parallel.c \
		$(CORE)/src/gpu/planar_scan.c $(filter %.c,$(2)) \
		geozl-static | build
	cc $(PIVCO_CFLAGS) -D_GNU_SOURCE $(2) \
		$(CORE)/src/gpu/pfor_decode.c $(CORE)/src/gpu/frame_batch.c \
		$(CORE)/src/gpu/staging_arena.c \
		$(CORE)/src/gpu/pfor_capture.c $(CORE)/src/gpu/pfor_plan.c \
		$(CORE)/src/gpu/pfor_plan_parallel.c \
		$(CORE)/src/gpu/planar_scan.c ../../test/gpu/test_pfor_decode.c \
		$(PIVCO_LIBS) -ldl -lpthread -lm -o $$@

build/test_pfor_list_$(1): ../../test/gpu/test_pfor_list.c \
		$(CORE)/src/gpu/pfor_plan.c $(filter %.c,$(2)) | build
	cc $(PIVCO_CFLAGS) -D_GNU_SOURCE $(2) \
		$(CORE)/src/gpu/pfor_plan.c ../../test/gpu/test_pfor_list.c \
		-ldl -lpthread -lm -o $$@

build/test_pivco_decode_$(1): ../../test/gpu/test_pivco_decode.c \
		$(CORE)/src/gpu/pivco_plan.c $(CORE)/src/gpu/pfor_plan.c \
		$(filter %.c,$(2)) geozl-static | build
	cc $(PIVCO_CFLAGS) -D_GNU_SOURCE $(2) \
		$(CORE)/src/gpu/pivco_plan.c $(CORE)/src/gpu/pfor_plan.c \
		../../test/gpu/test_pivco_decode.c $(PIVCO_LIBS) \
		-ldl -lpthread -lm -o $$@

build/test_pivco_e2e_$(1): ../../test/gpu/test_pivco_e2e.c \
		$(CORE)/src/gpu/pivco_decode.c $(CORE)/src/gpu/frame_batch.c \
		$(CORE)/src/gpu/staging_arena.c \
		$(CORE)/src/gpu/pivco_capture.c $(CORE)/src/gpu/pivco_plan.c \
		$(CORE)/src/gpu/pivco_plan_parallel.c $(CORE)/src/gpu/pfor_plan.c \
		$(CORE)/src/gpu/planar_scan.c $(filter %.c,$(2)) \
		geozl-static | build
	cc $(PIVCO_CFLAGS) -D_GNU_SOURCE $(2) \
		$(CORE)/src/gpu/pivco_decode.c $(CORE)/src/gpu/frame_batch.c \
		$(CORE)/src/gpu/staging_arena.c \
		$(CORE)/src/gpu/pivco_capture.c $(CORE)/src/gpu/pivco_plan.c \
		$(CORE)/src/gpu/pivco_plan_parallel.c $(CORE)/src/gpu/pfor_plan.c \
		$(CORE)/src/gpu/planar_scan.c ../../test/gpu/test_pivco_e2e.c \
		$(PIVCO_LIBS) -ldl -lpthread -lm -o $$@
endef
$(eval $(call RUNTIME_TESTS,cuda,$(CUDA_RUNTIME)))
$(eval $(call RUNTIME_TESTS,vulkan,$(VULKAN_RUNTIME)))
$(eval $(call RUNTIME_TESTS,hip,$(HIP_RUNTIME)))

# CMake handles rebuilds. Reconfigure when CMAKE_FLAGS is set so an existing
# build uses them.
geozl-static:
	@if test ! -f $(STATIC)/CMakeCache.txt || test -n "$(CMAKE_FLAGS)"; then \
		cmake -S $(CORE) -B $(STATIC) -DCMAKE_BUILD_TYPE=Release \
		-DBUILD_SHARED_LIBS=OFF -DGEOZL_BUILD_KERNELS_SHARED=OFF -DGEOZL_BUILD_GPU=ON \
		$(CMAKE_FLAGS) >/dev/null; fi
	cmake --build $(STATIC) --target geozl

build/pivco_metal: $(PIVCO_SRCS) $(GPU_COMMON) \
		$(METAL_RUNTIME_SRCS) bench.h \
		$(CORE)/src/gpu/pivco_capture.h $(CORE)/src/gpu/pivco_plan.h \
		$(CORE)/src/gpu/pivco_decode.h $(CORE)/src/gpu/planar_scan.h \
		geozl-static | build
	clang $(PIVCO_CFLAGS) -fobjc-arc $(METAL_RUNTIME) gpu.c \
		$(PIVCO_SRCS) $(PIVCO_LIBS) -framework Metal -framework Foundation -o $@

build/pivco_cuda: $(PIVCO_SRCS) $(GPU_COMMON) \
		$(CUDA_RUNTIME_SRCS) bench.h \
		$(CORE)/src/gpu/pivco_capture.h $(CORE)/src/gpu/pivco_plan.h \
		$(CORE)/src/gpu/pivco_decode.h $(CORE)/src/gpu/planar_scan.h \
		geozl-static | build
	cc $(PIVCO_CFLAGS) -D_GNU_SOURCE $(CUDA_RUNTIME) gpu.c \
		$(PIVCO_SRCS) $(PIVCO_LIBS) -ldl -lpthread -lm -o $@

build/pivco_vulkan: $(PIVCO_SRCS) $(GPU_COMMON) \
		$(VULKAN_RUNTIME_SRCS) bench.h \
		$(CORE)/src/gpu/pivco_capture.h $(CORE)/src/gpu/pivco_plan.h \
		$(CORE)/src/gpu/pivco_decode.h $(CORE)/src/gpu/planar_scan.h \
		geozl-static | build
	cc $(PIVCO_CFLAGS) -D_GNU_SOURCE $(VULKAN_RUNTIME) gpu.c \
		$(PIVCO_SRCS) $(PIVCO_LIBS) -ldl -lpthread -lm -o $@

build/decode_metal: $(DECODE_SRCS) $(GPU_COMMON) $(METAL_RUNTIME_SRCS) bench.h \
		$(wildcard $(CORE)/src/gpu/*.h) geozl-static | build
	clang $(PIVCO_CFLAGS) -fobjc-arc $(METAL_RUNTIME) $(DECODE_SRCS) \
		$(PIVCO_LIBS) -lpthread -lm -framework Metal -framework Foundation -o $@

build/decode_cuda: $(DECODE_SRCS) $(GPU_COMMON) $(CUDA_RUNTIME_SRCS) bench.h \
		$(wildcard $(CORE)/src/gpu/*.h) geozl-static | build
	cc $(PIVCO_CFLAGS) -D_GNU_SOURCE $(CUDA_RUNTIME) $(DECODE_SRCS) \
		$(PIVCO_LIBS) -ldl -lpthread -lm -o $@

build/decode_vulkan: $(DECODE_SRCS) $(GPU_COMMON) $(VULKAN_RUNTIME_SRCS) \
		bench.h $(wildcard $(CORE)/src/gpu/*.h) geozl-static | build
	cc $(PIVCO_CFLAGS) -D_GNU_SOURCE $(VULKAN_RUNTIME) $(DECODE_SRCS) \
		$(PIVCO_LIBS) -ldl -lpthread -lm -o $@

build/api_metal: api_bench.c bench.c bench.h geozl-static | build
	clang $(PIVCO_CFLAGS) api_bench.c bench.c $(PIVCO_LIBS) \
		-lpthread -lm -framework Metal -framework Foundation -o $@

build/api_cuda: api_bench.c bench.c bench.h geozl-static | build
	cc $(PIVCO_CFLAGS) -D_GNU_SOURCE api_bench.c bench.c \
		$(PIVCO_LIBS) -ldl -lpthread -lm -o $@

# The C API calls that take an OpenZL compressor. This is the one place that
# links GeoZL and OpenZL statically, so their tests live here too.
build/test_c_api: ../../test/api/test_c_api.c geozl-static | build
ifeq ($(UNAME),Darwin)
	clang $(PIVCO_CFLAGS) ../../test/api/test_c_api.c $(PIVCO_LIBS) -lpthread \
		-lm -framework Metal -framework Foundation -o $@
else
	cc $(PIVCO_CFLAGS) -D_GNU_SOURCE ../../test/api/test_c_api.c $(PIVCO_LIBS) \
		-ldl -lpthread -lm -o $@
endif

# The public decoder, with its kernels inside the static library.
build/test_gpu_decode build/test_gpu_export: build/%: ../../test/gpu/%.c \
		../../test/gpu/capture_frame_builder.c \
		../../test/gpu/capture_frame_builder.h geozl-static | build
ifeq ($(UNAME),Darwin)
	clang $(PIVCO_CFLAGS) $< \
		../../test/gpu/capture_frame_builder.c $(PIVCO_LIBS) -lpthread -lm \
		-framework Metal -framework Foundation -o $@
else
	cc $(PIVCO_CFLAGS) -D_GNU_SOURCE $< \
		../../test/gpu/capture_frame_builder.c $(PIVCO_LIBS) \
		-ldl -lpthread -lm -o $@
endif

# Exercise every backend without a device, including waves and deferred errors.
build/test_gpu_decode_mock: ../../test/gpu/test_gpu_decode_mock.c \
		$(DECODER_SRCS) $(wildcard $(CORE)/src/gpu/*.h) geozl-static | build
	cc $(PIVCO_CFLAGS) -DGEOZL_GPU_CUDA -DGEOZL_GPU_METAL -DGEOZL_GPU_VULKAN \
		-DGEOZL_GPU_HIP \
		../../test/gpu/test_gpu_decode_mock.c $(DECODER_SRCS) $(PIVCO_LIBS) \
		-lpthread -lm -o $@
