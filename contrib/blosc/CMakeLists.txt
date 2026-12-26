cmake_minimum_required(VERSION 3.21)

project(geozl_blosc
    DESCRIPTION "Blosc 1 chunks with Zstd on any GPU"
    LANGUAGES   C
)

# Standalone builds add GeoZL as a static library because its shared library
# does not export the GPU runtime.
if(NOT TARGET geozl)
    if(NOT CMAKE_BUILD_TYPE AND NOT CMAKE_CONFIGURATION_TYPES)
        set(CMAKE_BUILD_TYPE Release CACHE STRING "" FORCE)
    endif()
    set(BUILD_SHARED_LIBS OFF)
    set(GEOZL_BUILD_FULL ON CACHE BOOL "" FORCE)
    set(GEOZL_BUILD_KERNELS_SHARED OFF CACHE BOOL "" FORCE)
    set(GEOZL_BUILD_GPU ON CACHE BOOL "" FORCE)
    if(GEOZL_SANITIZE)
        add_compile_options(-fsanitize=address,undefined
                            -fno-sanitize-recover=all -fno-omit-frame-pointer)
        add_link_options(-fsanitize=address,undefined)
    endif()
    add_subdirectory(../../core geozl)
endif()
get_target_property(geozl_type geozl TYPE)
get_target_property(geozl_definitions geozl COMPILE_DEFINITIONS)
if(NOT geozl_type STREQUAL "STATIC_LIBRARY"
   OR NOT geozl_definitions MATCHES "GEOZL_GPU_")
    message(FATAL_ERROR
        "contrib/blosc needs GeoZL as a static library with GEOZL_BUILD_GPU=ON")
endif()

set(GEOZL_CORE ${CMAKE_CURRENT_SOURCE_DIR}/../../core)
set(CMAKE_C_STANDARD 11)
set(CMAKE_C_STANDARD_REQUIRED ON)
set(CMAKE_C_EXTENSIONS OFF)
set(CMAKE_POSITION_INDEPENDENT_CODE ON)

if(APPLE)
    set(kinds metal)
else()
    set(kinds ptx)
endif()
if(GEOZL_GPU_VULKAN)
    list(APPEND kinds spv)
endif()
if(GEOZL_GPU_HIP)
    list(APPEND kinds hip)
endif()
set(modules "")
foreach(kind IN LISTS kinds)
    file(GLOB files CONFIGURE_DEPENDS ${CMAKE_CURRENT_SOURCE_DIR}/modules/*.${kind})
    list(APPEND modules ${files})
endforeach()
string(REPLACE ";" "," extensions "${kinds}")
set(embedded ${CMAKE_CURRENT_BINARY_DIR}/blosc_modules.c)
add_custom_command(
    OUTPUT ${embedded}
    COMMAND ${CMAKE_COMMAND} -DMODULE_DIR=${CMAKE_CURRENT_SOURCE_DIR}/modules
            -DEXTENSIONS=${extensions} -DOUTPUT=${embedded}
            -P ${GEOZL_CORE}/src/runtime/embed_modules.cmake
    DEPENDS ${modules} ${GEOZL_CORE}/src/runtime/embed_modules.cmake
    VERBATIM)
# GeoZL's script names the table, and GeoZL already has one with that name.
set_source_files_properties(${embedded} PROPERTIES COMPILE_DEFINITIONS
    "geozl_gpu_modules=geozl_blosc_modules;geozl_gpu_module_count=geozl_blosc_module_count")

add_library(geozl_blosc STATIC
    src/blosc.c
    src/chunk.c
    src/launch.c
    src/zstd_decode.c
    ${embedded})
target_include_directories(geozl_blosc
    PUBLIC ${CMAKE_CURRENT_SOURCE_DIR}
    PRIVATE ${GEOZL_CORE}/src)
find_package(Threads REQUIRED)
target_link_libraries(geozl_blosc PUBLIC geozl PRIVATE Threads::Threads)
if(CMAKE_C_COMPILER_FRONTEND_VARIANT STREQUAL "MSVC")
    target_compile_options(geozl_blosc PRIVATE
        /W4 $<$<BOOL:${GEOZL_WERROR}>:/WX>)
elseif(CMAKE_C_COMPILER_ID MATCHES "GNU|Clang")
    target_compile_options(geozl_blosc PRIVATE
        -Wall -Wextra -Wformat=2 -Wshadow -Wstrict-prototypes
        -Wmissing-prototypes -Wvla -Wundef -Wwrite-strings
        -Wimplicit-fallthrough -Wpointer-arith -Wredundant-decls
        $<$<BOOL:${GEOZL_WERROR}>:-Werror>)
endif()

option(GEOZL_BLOSC_TESTS "Build the tests of this folder" ${PROJECT_IS_TOP_LEVEL})
if(GEOZL_BLOSC_TESTS)
    set(chunks test/cpu_blosc.c test/random_chunk.c)
    # test_chunk runs without a GPU, so it does not link GeoZL.
    add_executable(test_chunk test/test_chunk.c src/chunk.c ${chunks})
    target_include_directories(test_chunk PRIVATE
        . src ${GEOZL_CORE}/include)
    target_link_libraries(test_chunk PRIVATE libzstd_static)
    # The test needs a separate decoder to cap GPU allocations.
    add_library(limited_blosc OBJECT
        src/blosc.c src/launch.c src/zstd_decode.c)
    target_include_directories(limited_blosc PRIVATE . ${GEOZL_CORE}/src)
    target_compile_definitions(limited_blosc PRIVATE
        geozl_gpu_memory_create=limited_memory_create
        geozl_gpu_memory_destroy=limited_memory_destroy)
    target_link_libraries(limited_blosc PRIVATE geozl)
    add_executable(test_blosc test/test_blosc.c ${chunks})
    target_include_directories(test_blosc PRIVATE ${GEOZL_CORE}/src)
    target_link_libraries(test_blosc PRIVATE
        limited_blosc geozl_blosc libzstd_static)
endif()
