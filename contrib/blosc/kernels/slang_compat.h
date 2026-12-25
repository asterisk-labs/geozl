// Included before Microsoft's headers, which guard these macros with #ifndef.
#ifndef ZS_SLANG_COMPAT_H
#define ZS_SLANG_COMPAT_H
#define __hlsl_dx_compiler 1
#define ZSTDGPU_PRAGMA_GNUC(x)
#define ZSTDGPU_PRAGMA_MSVC(x)
#define ZSTDGPU_WARN_PUSH_DXC()
#define ZSTDGPU_WARN_STOP_DXC(w)
#define ZSTDGPU_WARN_POP_DXC()
#define ZSTDGPU_WARN_DISABLE_DXC(w, statement) statement
#define ZSTDGPU_UNUSED(x)
#define ZSTDGPU_GLC
#define ZSTDGPU_RO_TYPED_BUFFER(ShaderType, StorageType) StructuredBuffer<StorageType>
#define ZSTDGPU_RW_TYPED_BUFFER(ShaderType, StorageType) RWStructuredBuffer<StorageType>
#define ZSTDGPU_RW_TYPED_BUFFER_GLC(ShaderType, StorageType) RWStructuredBuffer<StorageType>
// Some functions return buffers inside structs. Without inlining, Slang's SPIR-V reads through an undefined pointer.
// Apply this only to Vulkan because the same attribute makes DecompressSequences produce wrong bytes on Metal.
#ifdef ZS_VULKAN
#define inline [ForceInline]
#endif
// Slang has no Metal version of this one. The sum of ones is the same count.
#define WavePrefixCountBits(bit) WavePrefixSum((bit) ? 1u : 0u)
// Sum the low word in 16-bit parts so 128 lanes cannot overflow either part.
uint64_t ZS_WaveSum64(uint64_t value)
{
    const uint low = uint(value), high = uint(value >> 32);
    return uint64_t(WaveActiveSum(low & 0xffffu)) + (uint64_t(WaveActiveSum(low >> 16)) << 16)
         + (uint64_t(WaveActiveSum(high)) << 32);
}
// Vulkan groups must see each other's writes during a dispatch.
#ifdef ZS_VULKAN
#define ZS_COHERENT globallycoherent
#else
#define ZS_COHERENT
#endif
#endif
