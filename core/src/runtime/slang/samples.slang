// The decoded samples, as elements and as bytes. Include after payload.slang,
// so every codec program finds them at bindings 1 and 2.

#ifndef ELT_BYTES
#define ELT_BYTES 2
#endif

#if ELT_BYTES == 1
typedef uint8_t Elt;
#elif ELT_BYTES == 2
typedef uint16_t Elt;
#elif ELT_BYTES == 4
typedef uint32_t Elt;
#else
#error "ELT_BYTES must be 1, 2 or 4"
#endif

#ifdef GEOZL_WGSL
RWNarrow<ELT_BYTES> output;
#else
RWStructuredBuffer<Elt> output;
#endif
RWByteAddressBuffer outputBytes;
#ifdef GEOZL_WGSL
#define outputBytes output
#endif

uint unzigzag(uint v) {
  return ((v >> 1) ^ (0u - (v & 1u))) & low_mask(8u * ELT_BYTES);
}

bool aligned_run(uint elt) {
  return ((elt * ELT_BYTES) & (CPT * ELT_BYTES - 1u)) == 0;
}

void store_run(uint elt, uint v[CPT]) {
#if ELT_BYTES == 1
  outputBytes.Store2(
      elt,
      uint2((v[0] & 0xFFu) | ((v[1] & 0xFFu) << 8) |
                ((v[2] & 0xFFu) << 16) | (v[3] << 24),
            (v[4] & 0xFFu) | ((v[5] & 0xFFu) << 8) |
                ((v[6] & 0xFFu) << 16) | (v[7] << 24)));
#elif ELT_BYTES == 4
  outputBytes.Store4(elt * 4u, uint4(v[0], v[1], v[2], v[3]));
  outputBytes.Store4(elt * 4u + 16u, uint4(v[4], v[5], v[6], v[7]));
#else
  outputBytes.Store4(
      elt * 2u,
      uint4((v[0] & 0xFFFFu) | (v[1] << 16),
            (v[2] & 0xFFFFu) | (v[3] << 16),
            (v[4] & 0xFFFFu) | (v[5] << 16),
            (v[6] & 0xFFFFu) | (v[7] << 16)));
#endif
}

void load_run(uint elt, out uint v[CPT]) {
#if ELT_BYTES == 1
  uint2 w = outputBytes.Load2(elt);
  [ForceUnroll]
  for (uint c = 0; c < 4; ++c) {
    v[c] = (w.x >> (c * 8u)) & 0xFFu;
    v[4 + c] = (w.y >> (c * 8u)) & 0xFFu;
  }
#elif ELT_BYTES == 4
  uint4 a = outputBytes.Load4(elt * 4u);
  uint4 b = outputBytes.Load4(elt * 4u + 16u);
  v[0] = a.x;
  v[1] = a.y;
  v[2] = a.z;
  v[3] = a.w;
  v[4] = b.x;
  v[5] = b.y;
  v[6] = b.z;
  v[7] = b.w;
#else
  uint4 w = outputBytes.Load4(elt * 2u);
  v[0] = w.x & 0xFFFFu;
  v[1] = w.x >> 16;
  v[2] = w.y & 0xFFFFu;
  v[3] = w.y >> 16;
  v[4] = w.z & 0xFFFFu;
  v[5] = w.z >> 16;
  v[6] = w.w & 0xFFFFu;
  v[7] = w.w >> 16;
#endif
}
