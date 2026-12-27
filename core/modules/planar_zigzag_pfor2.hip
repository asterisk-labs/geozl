// Replaces Slang's CUDA prelude in generated HIP modules. On AMD wave64,
// wave intrinsics operate on one 32-lane half of the wave. hipRTC includes
// hip_runtime.h itself, but not the C headers.
#define SLANG_CUDA_CALL __device__ __forceinline__

typedef __SIZE_TYPE__ size_t;
typedef __UINT32_TYPE__ uint32_t;
typedef unsigned int uint;
typedef unsigned short ushort;
typedef unsigned char uchar;
typedef unsigned long long ulonglong;
typedef uint32_t WarpMask;

template <typename T, size_t SIZE> struct FixedArray {
  SLANG_CUDA_CALL const T &operator[](size_t i) const { return m_data[i]; }
  SLANG_CUDA_CALL T &operator[](size_t i) { return m_data[i]; }
  T m_data[SIZE];
};

// Match Slang's layout for host-filled SLANG_globalParams.
template <typename T> struct StructuredBuffer {
  SLANG_CUDA_CALL T &operator[](size_t i) const { return data[i]; }
  T *data;
  size_t count;
};

template <typename T> struct RWStructuredBuffer : StructuredBuffer<T> {};

struct ByteAddressBuffer {
  template <typename T> SLANG_CUDA_CALL T Load(size_t i) const {
    T v;
    __builtin_memcpy(&v, (const char *)data + i, sizeof(T));
    return v;
  }
  const uint32_t *data;
  size_t sizeInBytes;
};

struct RWByteAddressBuffer {
  template <typename T> SLANG_CUDA_CALL T Load(size_t i) const {
    T v;
    __builtin_memcpy(&v, (const char *)data + i, sizeof(T));
    return v;
  }
  template <typename T> SLANG_CUDA_CALL void Store(size_t i, T v) const {
    __builtin_memcpy((char *)data + i, &v, sizeof(T));
  }
  uint32_t *data;
  size_t sizeInBytes;
};

// Slang builds lane masks with __ballot_sync inside if/else, where CUDA waits
// for both branches and AMD sees only one. The masks are ignored here, and each
// operation uses the lanes active when it runs.
SLANG_CUDA_CALL uint32_t geozl_ballot(WarpMask, int pred) {
  return (uint32_t)(__ballot(pred) >> (__lane_id() & 32u));
}
SLANG_CUDA_CALL bool geozl_any(WarpMask mask, int pred) {
  return geozl_ballot(mask, pred) != 0;
}
template <typename T> SLANG_CUDA_CALL T geozl_shfl(WarpMask, T v, int src) {
  return __shfl(v, src, 32);
}
template <typename T>
SLANG_CUDA_CALL T geozl_shfl_up(WarpMask, T v, unsigned d) {
  return __shfl_up(v, d, 32);
}
template <typename T> SLANG_CUDA_CALL T geozl_shfl_xor(WarpMask, T v, int m) {
  return __shfl_xor(v, m, 32);
}

#define __ballot_sync geozl_ballot
#define __any_sync geozl_any
#define __shfl_sync geozl_shfl
#define __shfl_up_sync geozl_shfl_up
#define __shfl_xor_sync geozl_shfl_xor

// One shuffle per active lane, so these also work inside a branch.
template <typename T> SLANG_CUDA_CALL T _waveSum(WarpMask mask, T val) {
  mask = geozl_ballot(mask, 1);
  T acc = 0;
  for (uint32_t r = mask; r; r &= r - 1)
    acc += __shfl(val, __ffs(r) - 1, 32);
  return acc;
}
template <typename T> SLANG_CUDA_CALL T _waveOr(WarpMask mask, T val) {
  mask = geozl_ballot(mask, 1);
  T acc = 0;
  for (uint32_t r = mask; r; r &= r - 1)
    acc |= __shfl(val, __ffs(r) - 1, 32);
  return acc;
}
template <typename T> SLANG_CUDA_CALL T _wavePrefixSum(WarpMask mask, T val) {
  mask = geozl_ballot(mask, 1);
  const uint32_t below = mask & ((1u << (__lane_id() & 31u)) - 1u);
  T acc = 0;
  for (uint32_t r = mask; r; r &= r - 1) {
    const int src = __ffs(r) - 1;
    const T v = __shfl(val, src, 32);
    if (below & (1u << src))
      acc += v;
  }
  return acc;
}

template <typename T> SLANG_CUDA_CALL T _slang_select(bool c, T a, T b) {
  return c ? a : b;
}
SLANG_CUDA_CALL uint4 make_uint4(uint v) { return make_uint4(v, v, v, v); }
SLANG_CUDA_CALL uint32_t U32_countbits(uint32_t v) { return __popc(v); }
SLANG_CUDA_CALL uint32_t U32_firstbitlow(uint32_t v) { return __ffs(v) - 1; }
SLANG_CUDA_CALL uint32_t U32_min(uint32_t a, uint32_t b) {
  return a < b ? a : b;
}

struct band_frame_0
{
    uint payOff_0;
    uint paySize_0;
    uint blockCount_0;
    uint firstBlock_0;
    uint frame_0;
    uint pad0_0;
    uint pad1_0;
    uint pad2_0;
};

struct strip_task_0
{
    uint firstBlock_1;
    uint blockCount_1;
    uint outBase_0;
    uint width_0;
    uint height_0;
    uint frame_1;
    uint columns_0;
    uint pad_0;
};

struct block_ref_0
{
    uint hdr_0;
    uint rest_0;
};

struct block_chunk_0
{
    uint frame_2;
    uint first_0;
    uint count_0;
    uint firstChunk_0;
};

struct GlobalParams_0
{
    ByteAddressBuffer payload_0;
    RWStructuredBuffer<ushort> output_0;
    RWByteAddressBuffer outputBytes_0;
    StructuredBuffer<band_frame_0> bandFrames_0;
    StructuredBuffer<strip_task_0> strips_0;
    RWStructuredBuffer<block_ref_0> bandBlocks_0;
    RWStructuredBuffer<uint> status_0;
    StructuredBuffer<block_chunk_0> blockChunks_0;
    RWStructuredBuffer<uint> chunkSizes_0;
};

extern "C" { __constant__ GlobalParams_0 SLANG_globalParams; }
#define globalParams_0 (&SLANG_globalParams)
static __device__ uint WaveGetActiveMask_0(uint _S1)
{
    return _S1;
}

static __device__ uint WavePrefixSum_0(uint expr_0, uint _S2)
{
    uint _S3 = (_wavePrefixSum((make_uint4 (WaveGetActiveMask_0(_S2), 0U, 0U, 0U)).x, (expr_0)) );
    return _S3;
}

static __device__ uint WaveActiveSum_0(uint expr_1, uint _S4)
{
    uint _S5 = (_waveSum((make_uint4 (WaveGetActiveMask_0(_S4), 0U, 0U, 0U)).x, (expr_1)));
    return _S5;
}

static __device__ block_chunk_0 slang_ldg_0(block_chunk_0 * ptr_0)
{
    uint _S6 = __ldg(&ptr_0->frame_2);
    uint _S7 = __ldg(&ptr_0->first_0);
    uint _S8 = __ldg(&ptr_0->count_0);
    uint _S9 = __ldg(&ptr_0->firstChunk_0);
    block_chunk_0 _S10 = { _S6, _S7, _S8, _S9 };
    return _S10;
}

static __device__ band_frame_0 slang_ldg_1(band_frame_0 * ptr_1)
{
    uint _S11 = __ldg(&ptr_1->payOff_0);
    uint _S12 = __ldg(&ptr_1->paySize_0);
    uint _S13 = __ldg(&ptr_1->blockCount_0);
    uint _S14 = __ldg(&ptr_1->firstBlock_0);
    uint _S15 = __ldg(&ptr_1->frame_0);
    uint _S16 = __ldg(&ptr_1->pad0_0);
    uint _S17 = __ldg(&ptr_1->pad1_0);
    uint _S18 = __ldg(&ptr_1->pad2_0);
    band_frame_0 _S19 = { _S11, _S12, _S13, _S14, _S15, _S16, _S17, _S18 };
    return _S19;
}

struct frame_rest_0
{
    bool bad_0;
    uint bytes_0;
    uint cap_0;
};

static __device__ frame_rest_0 rest_of_0(band_frame_0 * f_0)
{
    frame_rest_0 r_0;
    uint _S20 = f_0->blockCount_0;
    uint _S21 = f_0->paySize_0;
    bool _S22 = (f_0->blockCount_0) > (f_0->paySize_0 / 3U);
    (&r_0)->bad_0 = _S22;
    uint _S23;
    if(_S22)
    {
        _S23 = 0U;
    }
    else
    {
        _S23 = _S21 - 3U * _S20;
    }
    (&r_0)->bytes_0 = _S23;
    (&r_0)->cap_0 = _S23 + 1U;
    return r_0;
}

static __device__ uint load8_0(uint a_0)
{
    uint _S24 = (globalParams_0->payload_0).Load<uint >(uint(int(a_0 & 4294967292U)));
    return (_S24 >> ((a_0 & 3U) * 8U)) & 255U;
}

static __device__ uint block_size_0(band_frame_0 * f_1, uint k_0, bool * bad_1)
{
    uint at_0 = f_1->payOff_0 + 3U * k_0;
    uint b_0 = load8_0(at_0);
    uint nexc_0 = load8_0(at_0 + 1U);
    uint format_0 = load8_0(at_0 + 2U);
    uint size_0 = 32U * b_0;
    if(b_0 > 16U)
    {
        *bad_1 = true;
    }
    uint size_1;
    if(nexc_0 != 0U)
    {
        uint eb_0 = format_0 & 127U;
        bool _S25;
        if(eb_0 == 0U)
        {
            _S25 = true;
        }
        else
        {
            _S25 = (b_0 + eb_0) > 16U;
        }
        if(_S25)
        {
            *bad_1 = true;
        }
        if((format_0 >> int(7)) != 0U)
        {
            size_1 = nexc_0;
        }
        else
        {
            size_1 = 32U;
        }
        size_1 = size_0 + (size_1 + ((nexc_0 * eb_0 + 7U) >> int(3)));
    }
    else
    {
        if(format_0 != 0U)
        {
            *bad_1 = true;
        }
        size_1 = size_0;
    }
    if(*bad_1)
    {
        size_1 = 0U;
    }
    return size_1;
}

static __device__ void size_chunk_0(uint index_0, uint t_0, uint _S26)
{
    uint _S27 = 0U;
    block_chunk_0 _S28 = slang_ldg_0((&(globalParams_0->blockChunks_0)[index_0]));
    bool _S29 = (_S28.count_0) == 0U;
    uint _S30 = __ballot_sync(_S26, _S29);
    if(_S29)
    {
        return;
    }
    else
    {
        uint _S31 = __ballot_sync(_S26, true);
        _S27 = _S31;
    }
    band_frame_0 _S32 = slang_ldg_1((&(globalParams_0->bandFrames_0)[_S28.frame_2]));
    band_frame_0 _S33 = _S32;
    frame_rest_0 _S34 = rest_of_0(&_S33);
    bool _S35 = !_S34.bad_0;
    uint _S36 = __ballot_sync(_S27, _S35);
    uint total_0;
    if(_S35)
    {
        total_0 = 0U;
        uint k0_0 = 0U;
        uint _S37 = _S36;
        for(;;)
        {
            uint _S38 = 0U;
            bool _S39 = k0_0 < (_S28.count_0);
            uint _S40 = __ballot_sync(_S37, _S39);
            if(_S39)
            {
                uint _S41 = __ballot_sync(_S37, true);
                _S38 = _S41;
            }
            else
            {
                break;
            }
            uint k_1 = k0_0 + t_0;
            bool bad_2 = false;
            bool _S42 = k_1 < (_S28.count_0);
            uint _S43 = __ballot_sync(_S38, _S42);
            uint size_2;
            uint _S44;
            if(_S42)
            {
                uint _S45 = _S28.first_0 + k_1;
                band_frame_0 _S46 = _S32;
                uint _S47 = block_size_0(&_S46, _S45, &bad_2);
                uint _S48 = __ballot_sync(_S38, true);
                size_2 = _S47;
                _S44 = _S48;
            }
            else
            {
                uint _S49 = __ballot_sync(_S38, true);
                size_2 = 0U;
                _S44 = _S49;
            }
            uint _S50 = WaveActiveSum_0(size_2, _S44);
            uint _S51 = (U32_min((total_0 + _S50), (_S34.cap_0)));
            uint _S52 = __ballot_sync(_S37, true);
            uint k0_1 = k0_0 + 32U;
            total_0 = _S51;
            k0_0 = k0_1;
            _S37 = _S52;
        }
    }
    else
    {
        total_0 = 0U;
    }
    if(t_0 == 0U)
    {
        *(&(globalParams_0->chunkSizes_0)[index_0]) = total_0;
    }
    return;
}

extern "C" __global__ void size_chunks()
{
    uint _S53 = __ballot_sync(4294967295U, true);
    uint _S54 = threadIdx.x;
    size_chunk_0(blockIdx.x * 4U + _S54 / 32U, _S54 % 32U, _S53);
    return;
}

static __device__ uint sat_add_0(uint a_1, uint b_1)
{
    uint sum_0 = a_1 + b_1;
    uint _S55;
    if(sum_0 < a_1)
    {
        _S55 = 4294967295U;
    }
    else
    {
        _S55 = sum_0;
    }
    return _S55;
}

static __device__ bool WaveActiveAnyTrue_0(bool condition_0, uint _S56)
{
    bool _S57 = ((__any_sync((WaveGetActiveMask_0(_S56)), (condition_0)) != 0));
    return _S57;
}

static __device__ void report_0(uint check_0, uint frame_3)
{
    uint _S58 = atomicMin((&(globalParams_0->status_0)[check_0]), frame_3);
    return;
}

static __device__ void plan_chunk_0(uint index_1, uint t_1, uint _S59)
{
    uint _S60 = 0U;
    uint _S61;
    block_chunk_0 _S62 = slang_ldg_0((&(globalParams_0->blockChunks_0)[index_1]));
    bool _S63 = (_S62.count_0) == 0U;
    uint _S64 = __ballot_sync(_S59, _S63);
    if(_S63)
    {
        return;
    }
    else
    {
        uint _S65 = __ballot_sync(_S59, true);
        _S60 = _S65;
    }
    band_frame_0 _S66 = slang_ldg_1((&(globalParams_0->bandFrames_0)[_S62.frame_2]));
    band_frame_0 _S67 = _S66;
    frame_rest_0 _S68 = rest_of_0(&_S67);
    uint _S69 = _S66.payOff_0 + 3U * _S66.blockCount_0;
    uint j_0 = _S62.firstChunk_0 + t_1;
    uint k0_2;
    k0_2 = _S60;
    uint carry_0 = 0U;
    for(;;)
    {
        bool _S70 = j_0 < index_1;
        uint _S71 = __ballot_sync(k0_2, _S70);
        if(_S70)
        {
            uint _S72 = __ballot_sync(k0_2, true);
        }
        else
        {
            uint _S73 = __ballot_sync(k0_2, false);
            uint _S74 = __ballot_sync(k0_2, false);
            uint _S75 = __ballot_sync(_S60, true);
            _S61 = _S75;
            break;
        }
        uint _S76 = (U32_min((sat_add_0(carry_0, *(&(globalParams_0->chunkSizes_0)[j_0]))), (_S68.cap_0)));
        uint _S77 = __ballot_sync(k0_2, true);
        j_0 = j_0 + 32U;
        k0_2 = _S77;
        carry_0 = _S76;
    }
    uint _S78 = (__shfl_xor_sync(0xffffffffu, (carry_0), (1U)));
    uint _S79 = (U32_min((sat_add_0(carry_0, _S78)), (_S68.cap_0)));
    uint _S80 = (__shfl_xor_sync(0xffffffffu, (_S79), (2U)));
    uint _S81 = (U32_min((sat_add_0(_S79, _S80)), (_S68.cap_0)));
    uint _S82 = (__shfl_xor_sync(0xffffffffu, (_S81), (4U)));
    uint _S83 = (U32_min((sat_add_0(_S81, _S82)), (_S68.cap_0)));
    uint _S84 = (__shfl_xor_sync(0xffffffffu, (_S83), (8U)));
    uint _S85 = (U32_min((sat_add_0(_S83, _S84)), (_S68.cap_0)));
    uint _S86 = (__shfl_xor_sync(0xffffffffu, (_S85), (16U)));
    uint _S87 = (U32_min((sat_add_0(_S85, _S86)), (_S68.cap_0)));
    uint _S88 = __ballot_sync(_S61, false);
    uint _S89 = __ballot_sync(_S61, false);
    uint _S90 = __ballot_sync(_S61, true);
    k0_2 = 0U;
    j_0 = _S90;
    carry_0 = _S87;
    bool anyBad_0 = false;
    for(;;)
    {
        uint _S91 = 0U;
        bool _S92 = k0_2 < (_S62.count_0);
        uint _S93 = __ballot_sync(j_0, _S92);
        if(_S92)
        {
            uint _S94 = __ballot_sync(j_0, true);
            _S91 = _S94;
        }
        else
        {
            break;
        }
        uint k_2 = k0_2 + t_1;
        bool bad_3 = _S68.bad_0;
        bool _S95 = k_2 < (_S62.count_0);
        uint _S96 = __ballot_sync(_S91, _S95);
        uint _S97;
        bool _S98;
        if(_S95)
        {
            bool _S99 = !_S68.bad_0;
            uint _S100 = __ballot_sync(_S91, true);
            _S98 = _S99;
            _S97 = _S100;
        }
        else
        {
            uint _S101 = __ballot_sync(_S91, true);
            _S98 = false;
            _S97 = _S101;
        }
        uint _S102 = __ballot_sync(_S97, _S98);
        uint size_3;
        uint _S103;
        if(_S98)
        {
            uint _S104 = _S62.first_0 + k_2;
            band_frame_0 _S105 = _S66;
            uint _S106 = block_size_0(&_S105, _S104, &bad_3);
            uint _S107 = __ballot_sync(_S97, true);
            size_3 = _S106;
            _S103 = _S107;
        }
        else
        {
            uint _S108 = __ballot_sync(_S97, true);
            size_3 = 0U;
            _S103 = _S108;
        }
        uint _S109 = WavePrefixSum_0(size_3, _S103);
        uint start_0 = carry_0 + _S109;
        bool _S110 = (start_0 + size_3) > (_S68.bytes_0);
        uint _S111 = __ballot_sync(_S103, _S110);
        uint _S112;
        if(_S110)
        {
            bad_3 = true;
            uint _S113 = __ballot_sync(_S103, true);
            _S112 = _S113;
        }
        else
        {
            uint _S114 = __ballot_sync(_S103, true);
            _S112 = _S114;
        }
        uint _S115 = __ballot_sync(_S112, _S95);
        uint _S116;
        if(_S95)
        {
            block_ref_0 ref_0;
            (&ref_0)->hdr_0 = _S66.payOff_0 + 3U * (_S62.first_0 + k_2);
            bool _S117 = bad_3;
            uint _S118 = __ballot_sync(_S115, bad_3);
            if(_S117)
            {
                uint _S119 = __ballot_sync(_S115, true);
                _S116 = 4294967295U;
            }
            else
            {
                uint _S120 = _S69 + start_0;
                uint _S121 = __ballot_sync(_S115, true);
                _S116 = _S120;
            }
            (&ref_0)->rest_0 = _S116;
            *(&(globalParams_0->bandBlocks_0)[_S66.firstBlock_0 + _S62.first_0 + k_2]) = ref_0;
            uint _S122 = __ballot_sync(_S112, true);
            _S116 = _S122;
        }
        else
        {
            uint _S123 = __ballot_sync(_S112, true);
            _S116 = _S123;
        }
        uint _S124 = __ballot_sync(_S116, anyBad_0);
        uint _S125;
        if(anyBad_0)
        {
            uint _S126 = __ballot_sync(_S116, true);
            _S125 = _S126;
            anyBad_0 = true;
        }
        else
        {
            uint _S127 = _S116 & (~_S124);
            bool _S128 = bad_3;
            uint _S129 = __ballot_sync(_S127, bad_3);
            bool _S130;
            if(_S128)
            {
                uint _S131 = __ballot_sync(_S127, true);
                _S130 = _S95;
                _S125 = _S131;
            }
            else
            {
                uint _S132 = __ballot_sync(_S127, true);
                _S130 = false;
                _S125 = _S132;
            }
            bool _S133 = WaveActiveAnyTrue_0(_S130, _S125);
            uint _S134 = __ballot_sync(_S116, true);
            _S125 = _S134;
            anyBad_0 = _S133;
        }
        uint _S135 = WaveActiveSum_0(size_3, _S125);
        uint _S136 = (U32_min((carry_0 + _S135), (_S68.cap_0)));
        uint _S137 = __ballot_sync(j_0, true);
        k0_2 = k0_2 + 32U;
        j_0 = _S137;
        carry_0 = _S136;
    }
    bool last_0 = (_S62.first_0 + _S62.count_0) == (_S66.blockCount_0);
    if(anyBad_0)
    {
        anyBad_0 = true;
    }
    else
    {
        anyBad_0 = _S68.bad_0;
    }
    if(anyBad_0)
    {
        anyBad_0 = true;
    }
    else
    {
        if(last_0)
        {
            anyBad_0 = carry_0 != (_S68.bytes_0);
        }
        else
        {
            anyBad_0 = false;
        }
    }
    if(anyBad_0)
    {
        anyBad_0 = t_1 == 0U;
    }
    else
    {
        anyBad_0 = false;
    }
    if(anyBad_0)
    {
        report_0(0U, _S66.frame_0);
    }
    return;
}

extern "C" __global__ void plan_blocks()
{
    uint _S138 = __ballot_sync(4294967295U, true);
    uint _S139 = threadIdx.x;
    plan_chunk_0(blockIdx.x * 4U + _S139 / 32U, _S139 % 32U, _S138);
    return;
}

static __device__ strip_task_0 slang_ldg_2(strip_task_0 * ptr_2)
{
    uint _S140 = __ldg(&ptr_2->firstBlock_1);
    uint _S141 = __ldg(&ptr_2->blockCount_1);
    uint _S142 = __ldg(&ptr_2->outBase_0);
    uint _S143 = __ldg(&ptr_2->width_0);
    uint _S144 = __ldg(&ptr_2->height_0);
    uint _S145 = __ldg(&ptr_2->frame_1);
    uint _S146 = __ldg(&ptr_2->columns_0);
    uint _S147 = __ldg(&ptr_2->pad_0);
    strip_task_0 _S148 = { _S140, _S141, _S142, _S143, _S144, _S145, _S146, _S147 };
    return _S148;
}

static __device__ uint load32_0(uint a_2)
{
    uint shift_0 = (a_2 & 3U) * 8U;
    uint _S149 = a_2 & 4294967292U;
    uint _S150 = (globalParams_0->payload_0).Load<uint >(uint(int(_S149)));
    if(shift_0 == 0U)
    {
        return _S150;
    }
    uint _S151 = (globalParams_0->payload_0).Load<uint >(uint(int(_S149 + 4U)));
    return (_S150 >> shift_0) | (_S151 << (32U - shift_0));
}

static __device__ uint wave_or_0(uint x_0)
{
    uint _S152 = (__shfl_xor_sync(0xffffffffu, (x_0), (1U)));
    uint _S153 = x_0 | _S152;
    uint _S154 = (__shfl_xor_sync(0xffffffffu, (_S153), (2U)));
    uint _S155 = _S153 | _S154;
    uint _S156 = (__shfl_xor_sync(0xffffffffu, (_S155), (4U)));
    uint _S157 = _S155 | _S156;
    uint _S158 = (__shfl_xor_sync(0xffffffffu, (_S157), (8U)));
    uint _S159 = _S157 | _S158;
    uint _S160 = (__shfl_xor_sync(0xffffffffu, (_S159), (16U)));
    return _S159 | _S160;
}

static __device__ uint low_mask_0(uint b_2)
{
    uint _S161;
    if(b_2 >= 32U)
    {
        _S161 = 4294967295U;
    }
    else
    {
        _S161 = (1U << b_2) - 1U;
    }
    return _S161;
}

static __device__ void load128_0(uint a_3, FixedArray<uint, 4>  * w_0)
{
    uint base_0 = a_3 & 4294967292U;
    uint shift_1 = (a_3 & 3U) * 8U;
    ByteAddressBuffer _S162 = globalParams_0->payload_0;
    uint _S163 = (globalParams_0->payload_0).Load<uint >(base_0);
    uint _S164 = (_S162).Load<uint >(base_0 + 4U);
    uint _S165 = (_S162).Load<uint >(base_0 + 8U);
    uint _S166 = (_S162).Load<uint >(base_0 + 12U);
    uint _S167 = (globalParams_0->payload_0).Load<uint >(uint(int(base_0 + 16U)));
    if(shift_1 == 0U)
    {
        (*w_0)[int(0)] = _S163;
        (*w_0)[int(1)] = _S164;
        (*w_0)[int(2)] = _S165;
        (*w_0)[int(3)] = _S166;
        return;
    }
    uint _S168 = 32U - shift_1;
    (*w_0)[int(0)] = (_S163 >> shift_1) | (_S164 << _S168);
    (*w_0)[int(1)] = (_S164 >> shift_1) | (_S165 << _S168);
    (*w_0)[int(2)] = (_S165 >> shift_1) | (_S166 << _S168);
    (*w_0)[int(3)] = (_S166 >> shift_1) | (_S167 << _S168);
    return;
}

static __device__ void block_exceptions_0(uint rest_1, uint nexc_1, bool list_0, uint t_2, uint * flags_0, uint * rank_0, bool * bad_4)
{
    *flags_0 = 0U;
    *rank_0 = 0U;
    uint _S169 = t_2 >> int(2);
    uint shift_2 = (t_2 & 3U) * 8U;
    uint chunk_0;
    uint total_1;
    uint mine_0;
    if(!list_0)
    {
        if(t_2 < 8U)
        {
            chunk_0 = load32_0(rest_1 + t_2 * 4U);
        }
        else
        {
            chunk_0 = 0U;
        }
        uint m_0 = (__shfl_sync(0xffffffffu, (chunk_0), (0U)));
        uint n_0 = (U32_countbits((m_0)));
        if(0U < _S169)
        {
            *rank_0 = *rank_0 + n_0;
        }
        if(0U == _S169)
        {
            mine_0 = m_0;
        }
        else
        {
            mine_0 = 0U;
        }
        uint m_1 = (__shfl_sync(0xffffffffu, (chunk_0), (1U)));
        uint n_1 = (U32_countbits((m_1)));
        uint total_2 = n_0 + n_1;
        if(1U < _S169)
        {
            *rank_0 = *rank_0 + n_1;
        }
        if(1U == _S169)
        {
            mine_0 = m_1;
        }
        uint m_2 = (__shfl_sync(0xffffffffu, (chunk_0), (2U)));
        uint n_2 = (U32_countbits((m_2)));
        uint total_3 = total_2 + n_2;
        if(2U < _S169)
        {
            *rank_0 = *rank_0 + n_2;
        }
        if(2U == _S169)
        {
            mine_0 = m_2;
        }
        uint m_3 = (__shfl_sync(0xffffffffu, (chunk_0), (3U)));
        uint n_3 = (U32_countbits((m_3)));
        uint total_4 = total_3 + n_3;
        if(3U < _S169)
        {
            *rank_0 = *rank_0 + n_3;
        }
        if(3U == _S169)
        {
            mine_0 = m_3;
        }
        uint m_4 = (__shfl_sync(0xffffffffu, (chunk_0), (4U)));
        uint n_4 = (U32_countbits((m_4)));
        uint total_5 = total_4 + n_4;
        if(4U < _S169)
        {
            *rank_0 = *rank_0 + n_4;
        }
        if(4U == _S169)
        {
            mine_0 = m_4;
        }
        uint m_5 = (__shfl_sync(0xffffffffu, (chunk_0), (5U)));
        uint n_5 = (U32_countbits((m_5)));
        uint total_6 = total_5 + n_5;
        if(5U < _S169)
        {
            *rank_0 = *rank_0 + n_5;
        }
        if(5U == _S169)
        {
            mine_0 = m_5;
        }
        uint m_6 = (__shfl_sync(0xffffffffu, (chunk_0), (6U)));
        uint n_6 = (U32_countbits((m_6)));
        uint total_7 = total_6 + n_6;
        if(6U < _S169)
        {
            *rank_0 = *rank_0 + n_6;
        }
        if(6U == _S169)
        {
            mine_0 = m_6;
        }
        uint m_7 = (__shfl_sync(0xffffffffu, (chunk_0), (7U)));
        uint n_7 = (U32_countbits((m_7)));
        uint total_8 = total_7 + n_7;
        if(7U < _S169)
        {
            *rank_0 = *rank_0 + n_7;
        }
        if(7U == _S169)
        {
            mine_0 = m_7;
        }
        total_1 = total_8;
    }
    else
    {
        chunk_0 = 0U;
        uint last_1 = 0U;
        total_1 = 0U;
        mine_0 = 0U;
        for(;;)
        {
            uint _S170 = chunk_0 * 32U;
            if(_S170 < nexc_1)
            {
            }
            else
            {
                break;
            }
            uint i_0 = _S170 + t_2;
            bool _S171 = i_0 < nexc_1;
            uint p_0;
            if(_S171)
            {
                p_0 = load8_0(rest_1 + i_0);
            }
            else
            {
                p_0 = 65535U;
            }
            uint _S172 = (__shfl_up_sync(0xffffffffu, (p_0), (1U)));
            uint prev_0;
            if(t_2 == 0U)
            {
                prev_0 = last_1;
            }
            else
            {
                prev_0 = _S172;
            }
            bool _S173;
            if(_S171)
            {
                _S173 = i_0 != 0U;
            }
            else
            {
                _S173 = false;
            }
            bool _S174;
            if(_S173)
            {
                _S174 = prev_0 >= p_0;
            }
            else
            {
                _S174 = false;
            }
            if(_S174)
            {
                *bad_4 = true;
            }
            uint _S175 = (__shfl_sync(0xffffffffu, (p_0), (31U)));
            uint _S176 = p_0 >> int(5);
            uint _S177;
            if(_S176 == 0U)
            {
                _S177 = 1U << (p_0 & 31U);
            }
            else
            {
                _S177 = 0U;
            }
            uint m_8 = wave_or_0(_S177);
            uint n_8 = (U32_countbits((m_8)));
            uint total_9 = total_1 + n_8;
            if(0U < _S169)
            {
                *rank_0 = *rank_0 + n_8;
            }
            uint mine_1;
            if(0U == _S169)
            {
                mine_1 = mine_0 | m_8;
            }
            else
            {
                mine_1 = mine_0;
            }
            uint _S178;
            if(_S176 == 1U)
            {
                _S178 = 1U << (p_0 & 31U);
            }
            else
            {
                _S178 = 0U;
            }
            uint m_9 = wave_or_0(_S178);
            uint n_9 = (U32_countbits((m_9)));
            uint total_10 = total_9 + n_9;
            if(1U < _S169)
            {
                *rank_0 = *rank_0 + n_9;
            }
            uint mine_2;
            if(1U == _S169)
            {
                mine_2 = mine_1 | m_9;
            }
            else
            {
                mine_2 = mine_1;
            }
            uint _S179;
            if(_S176 == 2U)
            {
                _S179 = 1U << (p_0 & 31U);
            }
            else
            {
                _S179 = 0U;
            }
            uint m_10 = wave_or_0(_S179);
            uint n_10 = (U32_countbits((m_10)));
            uint total_11 = total_10 + n_10;
            if(2U < _S169)
            {
                *rank_0 = *rank_0 + n_10;
            }
            uint mine_3;
            if(2U == _S169)
            {
                mine_3 = mine_2 | m_10;
            }
            else
            {
                mine_3 = mine_2;
            }
            uint _S180;
            if(_S176 == 3U)
            {
                _S180 = 1U << (p_0 & 31U);
            }
            else
            {
                _S180 = 0U;
            }
            uint m_11 = wave_or_0(_S180);
            uint n_11 = (U32_countbits((m_11)));
            uint total_12 = total_11 + n_11;
            if(3U < _S169)
            {
                *rank_0 = *rank_0 + n_11;
            }
            uint mine_4;
            if(3U == _S169)
            {
                mine_4 = mine_3 | m_11;
            }
            else
            {
                mine_4 = mine_3;
            }
            uint _S181;
            if(_S176 == 4U)
            {
                _S181 = 1U << (p_0 & 31U);
            }
            else
            {
                _S181 = 0U;
            }
            uint m_12 = wave_or_0(_S181);
            uint n_12 = (U32_countbits((m_12)));
            uint total_13 = total_12 + n_12;
            if(4U < _S169)
            {
                *rank_0 = *rank_0 + n_12;
            }
            uint mine_5;
            if(4U == _S169)
            {
                mine_5 = mine_4 | m_12;
            }
            else
            {
                mine_5 = mine_4;
            }
            uint _S182;
            if(_S176 == 5U)
            {
                _S182 = 1U << (p_0 & 31U);
            }
            else
            {
                _S182 = 0U;
            }
            uint m_13 = wave_or_0(_S182);
            uint n_13 = (U32_countbits((m_13)));
            uint total_14 = total_13 + n_13;
            if(5U < _S169)
            {
                *rank_0 = *rank_0 + n_13;
            }
            uint mine_6;
            if(5U == _S169)
            {
                mine_6 = mine_5 | m_13;
            }
            else
            {
                mine_6 = mine_5;
            }
            uint _S183;
            if(_S176 == 6U)
            {
                _S183 = 1U << (p_0 & 31U);
            }
            else
            {
                _S183 = 0U;
            }
            uint m_14 = wave_or_0(_S183);
            uint n_14 = (U32_countbits((m_14)));
            uint total_15 = total_14 + n_14;
            if(6U < _S169)
            {
                *rank_0 = *rank_0 + n_14;
            }
            uint mine_7;
            if(6U == _S169)
            {
                mine_7 = mine_6 | m_14;
            }
            else
            {
                mine_7 = mine_6;
            }
            uint _S184;
            if(_S176 == 7U)
            {
                _S184 = 1U << (p_0 & 31U);
            }
            else
            {
                _S184 = 0U;
            }
            uint m_15 = wave_or_0(_S184);
            uint n_15 = (U32_countbits((m_15)));
            uint total_16 = total_15 + n_15;
            if(7U < _S169)
            {
                *rank_0 = *rank_0 + n_15;
            }
            if(7U == _S169)
            {
                mine_0 = mine_7 | m_15;
            }
            else
            {
                mine_0 = mine_7;
            }
            chunk_0 = chunk_0 + 1U;
            last_1 = _S175;
            total_1 = total_16;
        }
    }
    if(total_1 != nexc_1)
    {
        *bad_4 = true;
    }
    *flags_0 = (mine_0 >> shift_2) & 255U;
    *rank_0 = *rank_0 + (U32_countbits((mine_0 & (low_mask_0(shift_2)))));
    return;
}

static __device__ uint body_word_0(FixedArray<uint, 8>  * row_0, uint c_0)
{
    return (((*row_0)[c_0 >> int(1)]) >> ((c_0 & 1U) * 16U)) & 65535U;
}

static __device__ void block_lane_0(uint hdr_1, uint rest_2, uint t_3, FixedArray<uint, 8>  * v_0, bool * bad_5)
{
    uint b_3 = load8_0(hdr_1);
    uint nexc_2 = load8_0(hdr_1 + 1U);
    uint flags_1 = 0U;
    uint rank_1 = 0U;
    uint body_0;
    uint eb_1;
    uint excStart_0;
    if(nexc_2 != 0U)
    {
        uint format_1 = load8_0(hdr_1 + 2U);
        uint eb_2 = format_1 & 127U;
        bool list_1 = (format_1 >> int(7)) != 0U;
        block_exceptions_0(rest_2, nexc_2, list_1, t_3, &flags_1, &rank_1, bad_5);
        if(list_1)
        {
            body_0 = nexc_2;
        }
        else
        {
            body_0 = 32U;
        }
        uint excStart_1 = rest_2 + body_0;
        body_0 = excStart_1 + ((nexc_2 * eb_2 + 7U) >> int(3));
        eb_1 = eb_2;
        excStart_0 = excStart_1;
    }
    else
    {
        body_0 = rest_2;
        eb_1 = 0U;
        excStart_0 = rest_2;
    }
    uint i0_0 = t_3 * 8U;
    FixedArray<uint, 8>  row_1;
    row_1[0U] = 0U;
    row_1[1U] = 0U;
    row_1[2U] = 0U;
    row_1[3U] = 0U;
    row_1[4U] = 0U;
    row_1[5U] = 0U;
    row_1[6U] = 0U;
    row_1[7U] = 0U;
    uint off_0;
    if(b_3 != 0U)
    {
        uint bitpos_0 = i0_0 / 8U * b_3;
        uint off_1 = bitpos_0 % 16U;
        uint a_4 = body_0 + bitpos_0 / 16U * 16U + i0_0 % 8U * 2U;
        FixedArray<uint, 4>  w4_0;
        load128_0(a_4, &w4_0);
        row_1[int(0)] = w4_0[int(0)];
        row_1[int(1)] = w4_0[int(1)];
        row_1[int(2)] = w4_0[int(2)];
        row_1[int(3)] = w4_0[int(3)];
        if((off_1 + b_3) > 16U)
        {
            load128_0(a_4 + 16U, &w4_0);
            row_1[int(4)] = w4_0[int(0)];
            row_1[int(5)] = w4_0[int(1)];
            row_1[int(6)] = w4_0[int(2)];
            row_1[int(7)] = w4_0[int(3)];
        }
        off_0 = off_1;
    }
    else
    {
        off_0 = 0U;
    }
    uint _S185 = low_mask_0(b_3);
    FixedArray<uint, 8>  _S186 = row_1;
    uint _S187 = body_word_0(&_S186, 0U);
    FixedArray<uint, 8>  _S188 = row_1;
    uint _S189 = body_word_0(&_S188, 8U);
    (*v_0)[0U] = ((_S187 | (_S189 << 16U)) >> off_0) & _S185;
    FixedArray<uint, 8>  _S190 = row_1;
    uint _S191 = body_word_0(&_S190, 1U);
    FixedArray<uint, 8>  _S192 = row_1;
    uint _S193 = body_word_0(&_S192, 9U);
    (*v_0)[1U] = ((_S191 | (_S193 << 16U)) >> off_0) & _S185;
    FixedArray<uint, 8>  _S194 = row_1;
    uint _S195 = body_word_0(&_S194, 2U);
    FixedArray<uint, 8>  _S196 = row_1;
    uint _S197 = body_word_0(&_S196, 10U);
    (*v_0)[2U] = ((_S195 | (_S197 << 16U)) >> off_0) & _S185;
    FixedArray<uint, 8>  _S198 = row_1;
    uint _S199 = body_word_0(&_S198, 3U);
    FixedArray<uint, 8>  _S200 = row_1;
    uint _S201 = body_word_0(&_S200, 11U);
    (*v_0)[3U] = ((_S199 | (_S201 << 16U)) >> off_0) & _S185;
    FixedArray<uint, 8>  _S202 = row_1;
    uint _S203 = body_word_0(&_S202, 4U);
    FixedArray<uint, 8>  _S204 = row_1;
    uint _S205 = body_word_0(&_S204, 12U);
    (*v_0)[4U] = ((_S203 | (_S205 << 16U)) >> off_0) & _S185;
    FixedArray<uint, 8>  _S206 = row_1;
    uint _S207 = body_word_0(&_S206, 5U);
    FixedArray<uint, 8>  _S208 = row_1;
    uint _S209 = body_word_0(&_S208, 13U);
    (*v_0)[5U] = ((_S207 | (_S209 << 16U)) >> off_0) & _S185;
    FixedArray<uint, 8>  _S210 = row_1;
    uint _S211 = body_word_0(&_S210, 6U);
    FixedArray<uint, 8>  _S212 = row_1;
    uint _S213 = body_word_0(&_S212, 14U);
    (*v_0)[6U] = ((_S211 | (_S213 << 16U)) >> off_0) & _S185;
    FixedArray<uint, 8>  _S214 = row_1;
    uint _S215 = body_word_0(&_S214, 7U);
    FixedArray<uint, 8>  _S216 = row_1;
    uint _S217 = body_word_0(&_S216, 15U);
    (*v_0)[7U] = ((_S215 | (_S217 << 16U)) >> off_0) & _S185;
    if(flags_1 != 0U)
    {
        uint index_2 = rank_1 + (U32_countbits((flags_1 & (low_mask_0(0U)))));
        bool _S218;
        if(((flags_1 >> 0U) & 1U) != 0U)
        {
            _S218 = index_2 < nexc_2;
        }
        else
        {
            _S218 = false;
        }
        if(_S218)
        {
            uint bitpos_1 = index_2 * eb_1;
            (*v_0)[0U] = ((*v_0)[0U]) | ((((load32_0(excStart_0 + (bitpos_1 >> int(3)))) >> (bitpos_1 & 7U)) & (low_mask_0(eb_1))) << b_3);
        }
        uint index_3 = rank_1 + (U32_countbits((flags_1 & (low_mask_0(1U)))));
        if(((flags_1 >> 1U) & 1U) != 0U)
        {
            _S218 = index_3 < nexc_2;
        }
        else
        {
            _S218 = false;
        }
        if(_S218)
        {
            uint bitpos_2 = index_3 * eb_1;
            (*v_0)[1U] = ((*v_0)[1U]) | ((((load32_0(excStart_0 + (bitpos_2 >> int(3)))) >> (bitpos_2 & 7U)) & (low_mask_0(eb_1))) << b_3);
        }
        uint index_4 = rank_1 + (U32_countbits((flags_1 & (low_mask_0(2U)))));
        if(((flags_1 >> 2U) & 1U) != 0U)
        {
            _S218 = index_4 < nexc_2;
        }
        else
        {
            _S218 = false;
        }
        if(_S218)
        {
            uint bitpos_3 = index_4 * eb_1;
            (*v_0)[2U] = ((*v_0)[2U]) | ((((load32_0(excStart_0 + (bitpos_3 >> int(3)))) >> (bitpos_3 & 7U)) & (low_mask_0(eb_1))) << b_3);
        }
        uint index_5 = rank_1 + (U32_countbits((flags_1 & (low_mask_0(3U)))));
        if(((flags_1 >> 3U) & 1U) != 0U)
        {
            _S218 = index_5 < nexc_2;
        }
        else
        {
            _S218 = false;
        }
        if(_S218)
        {
            uint bitpos_4 = index_5 * eb_1;
            (*v_0)[3U] = ((*v_0)[3U]) | ((((load32_0(excStart_0 + (bitpos_4 >> int(3)))) >> (bitpos_4 & 7U)) & (low_mask_0(eb_1))) << b_3);
        }
        uint index_6 = rank_1 + (U32_countbits((flags_1 & (low_mask_0(4U)))));
        if(((flags_1 >> 4U) & 1U) != 0U)
        {
            _S218 = index_6 < nexc_2;
        }
        else
        {
            _S218 = false;
        }
        if(_S218)
        {
            uint bitpos_5 = index_6 * eb_1;
            (*v_0)[4U] = ((*v_0)[4U]) | ((((load32_0(excStart_0 + (bitpos_5 >> int(3)))) >> (bitpos_5 & 7U)) & (low_mask_0(eb_1))) << b_3);
        }
        uint index_7 = rank_1 + (U32_countbits((flags_1 & (low_mask_0(5U)))));
        if(((flags_1 >> 5U) & 1U) != 0U)
        {
            _S218 = index_7 < nexc_2;
        }
        else
        {
            _S218 = false;
        }
        if(_S218)
        {
            uint bitpos_6 = index_7 * eb_1;
            (*v_0)[5U] = ((*v_0)[5U]) | ((((load32_0(excStart_0 + (bitpos_6 >> int(3)))) >> (bitpos_6 & 7U)) & (low_mask_0(eb_1))) << b_3);
        }
        uint index_8 = rank_1 + (U32_countbits((flags_1 & (low_mask_0(6U)))));
        if(((flags_1 >> 6U) & 1U) != 0U)
        {
            _S218 = index_8 < nexc_2;
        }
        else
        {
            _S218 = false;
        }
        if(_S218)
        {
            uint bitpos_7 = index_8 * eb_1;
            (*v_0)[6U] = ((*v_0)[6U]) | ((((load32_0(excStart_0 + (bitpos_7 >> int(3)))) >> (bitpos_7 & 7U)) & (low_mask_0(eb_1))) << b_3);
        }
        uint index_9 = rank_1 + (U32_countbits((flags_1 & (low_mask_0(7U)))));
        if(((flags_1 >> 7U) & 1U) != 0U)
        {
            _S218 = index_9 < nexc_2;
        }
        else
        {
            _S218 = false;
        }
        if(_S218)
        {
            uint bitpos_8 = index_9 * eb_1;
            (*v_0)[7U] = ((*v_0)[7U]) | ((((load32_0(excStart_0 + (bitpos_8 >> int(3)))) >> (bitpos_8 & 7U)) & (low_mask_0(eb_1))) << b_3);
        }
    }
    return;
}

static __device__ uint unzigzag_0(uint v_1)
{
    return ((v_1 >> int(1)) ^ (0U - (v_1 & 1U))) & (low_mask_0(16U));
}

static __device__ void block_planar_0(uint t_4, uint h_0, FixedArray<uint, 8>  * v_2)
{
    uint _S219 = (*v_2)[1U] + (*v_2)[0U];
    (*v_2)[1U] = _S219;
    uint _S220 = (*v_2)[2U] + _S219;
    (*v_2)[2U] = _S220;
    uint _S221 = (*v_2)[3U] + _S220;
    (*v_2)[3U] = _S221;
    uint _S222 = (*v_2)[4U] + _S221;
    (*v_2)[4U] = _S222;
    uint _S223 = (*v_2)[5U] + _S222;
    (*v_2)[5U] = _S223;
    uint _S224 = (*v_2)[6U] + _S223;
    (*v_2)[6U] = _S224;
    (*v_2)[7U] = (*v_2)[7U] + _S224;
    if(h_0 == 16U)
    {
        uint _S225 = (__shfl_xor_sync(0xffffffffu, ((*v_2)[7U]), (16U)));
        if(t_4 >= 16U)
        {
            (*v_2)[0U] = (*v_2)[0U] + _S225;
            (*v_2)[1U] = (*v_2)[1U] + _S225;
            (*v_2)[2U] = (*v_2)[2U] + _S225;
            (*v_2)[3U] = (*v_2)[3U] + _S225;
            (*v_2)[4U] = (*v_2)[4U] + _S225;
            (*v_2)[5U] = (*v_2)[5U] + _S225;
            (*v_2)[6U] = (*v_2)[6U] + _S225;
            (*v_2)[7U] = (*v_2)[7U] + _S225;
        }
        uint _S226 = t_4 & 15U;
        uint u_0 = (__shfl_up_sync(0xffffffffu, ((*v_2)[0U]), (1U)));
        bool _S227 = _S226 >= 1U;
        if(_S227)
        {
            (*v_2)[0U] = (*v_2)[0U] + u_0;
        }
        uint u_1 = (__shfl_up_sync(0xffffffffu, ((*v_2)[1U]), (1U)));
        if(_S227)
        {
            (*v_2)[1U] = (*v_2)[1U] + u_1;
        }
        uint u_2 = (__shfl_up_sync(0xffffffffu, ((*v_2)[2U]), (1U)));
        if(_S227)
        {
            (*v_2)[2U] = (*v_2)[2U] + u_2;
        }
        uint u_3 = (__shfl_up_sync(0xffffffffu, ((*v_2)[3U]), (1U)));
        if(_S227)
        {
            (*v_2)[3U] = (*v_2)[3U] + u_3;
        }
        uint u_4 = (__shfl_up_sync(0xffffffffu, ((*v_2)[4U]), (1U)));
        if(_S227)
        {
            (*v_2)[4U] = (*v_2)[4U] + u_4;
        }
        uint u_5 = (__shfl_up_sync(0xffffffffu, ((*v_2)[5U]), (1U)));
        if(_S227)
        {
            (*v_2)[5U] = (*v_2)[5U] + u_5;
        }
        uint u_6 = (__shfl_up_sync(0xffffffffu, ((*v_2)[6U]), (1U)));
        if(_S227)
        {
            (*v_2)[6U] = (*v_2)[6U] + u_6;
        }
        uint u_7 = (__shfl_up_sync(0xffffffffu, ((*v_2)[7U]), (1U)));
        if(_S227)
        {
            (*v_2)[7U] = (*v_2)[7U] + u_7;
        }
        uint u_8 = (__shfl_up_sync(0xffffffffu, ((*v_2)[0U]), (2U)));
        bool _S228 = _S226 >= 2U;
        if(_S228)
        {
            (*v_2)[0U] = (*v_2)[0U] + u_8;
        }
        uint u_9 = (__shfl_up_sync(0xffffffffu, ((*v_2)[1U]), (2U)));
        if(_S228)
        {
            (*v_2)[1U] = (*v_2)[1U] + u_9;
        }
        uint u_10 = (__shfl_up_sync(0xffffffffu, ((*v_2)[2U]), (2U)));
        if(_S228)
        {
            (*v_2)[2U] = (*v_2)[2U] + u_10;
        }
        uint u_11 = (__shfl_up_sync(0xffffffffu, ((*v_2)[3U]), (2U)));
        if(_S228)
        {
            (*v_2)[3U] = (*v_2)[3U] + u_11;
        }
        uint u_12 = (__shfl_up_sync(0xffffffffu, ((*v_2)[4U]), (2U)));
        if(_S228)
        {
            (*v_2)[4U] = (*v_2)[4U] + u_12;
        }
        uint u_13 = (__shfl_up_sync(0xffffffffu, ((*v_2)[5U]), (2U)));
        if(_S228)
        {
            (*v_2)[5U] = (*v_2)[5U] + u_13;
        }
        uint u_14 = (__shfl_up_sync(0xffffffffu, ((*v_2)[6U]), (2U)));
        if(_S228)
        {
            (*v_2)[6U] = (*v_2)[6U] + u_14;
        }
        uint u_15 = (__shfl_up_sync(0xffffffffu, ((*v_2)[7U]), (2U)));
        if(_S228)
        {
            (*v_2)[7U] = (*v_2)[7U] + u_15;
        }
        uint u_16 = (__shfl_up_sync(0xffffffffu, ((*v_2)[0U]), (4U)));
        bool _S229 = _S226 >= 4U;
        if(_S229)
        {
            (*v_2)[0U] = (*v_2)[0U] + u_16;
        }
        uint u_17 = (__shfl_up_sync(0xffffffffu, ((*v_2)[1U]), (4U)));
        if(_S229)
        {
            (*v_2)[1U] = (*v_2)[1U] + u_17;
        }
        uint u_18 = (__shfl_up_sync(0xffffffffu, ((*v_2)[2U]), (4U)));
        if(_S229)
        {
            (*v_2)[2U] = (*v_2)[2U] + u_18;
        }
        uint u_19 = (__shfl_up_sync(0xffffffffu, ((*v_2)[3U]), (4U)));
        if(_S229)
        {
            (*v_2)[3U] = (*v_2)[3U] + u_19;
        }
        uint u_20 = (__shfl_up_sync(0xffffffffu, ((*v_2)[4U]), (4U)));
        if(_S229)
        {
            (*v_2)[4U] = (*v_2)[4U] + u_20;
        }
        uint u_21 = (__shfl_up_sync(0xffffffffu, ((*v_2)[5U]), (4U)));
        if(_S229)
        {
            (*v_2)[5U] = (*v_2)[5U] + u_21;
        }
        uint u_22 = (__shfl_up_sync(0xffffffffu, ((*v_2)[6U]), (4U)));
        if(_S229)
        {
            (*v_2)[6U] = (*v_2)[6U] + u_22;
        }
        uint u_23 = (__shfl_up_sync(0xffffffffu, ((*v_2)[7U]), (4U)));
        if(_S229)
        {
            (*v_2)[7U] = (*v_2)[7U] + u_23;
        }
        uint u_24 = (__shfl_up_sync(0xffffffffu, ((*v_2)[0U]), (8U)));
        bool _S230 = _S226 >= 8U;
        if(_S230)
        {
            (*v_2)[0U] = (*v_2)[0U] + u_24;
        }
        uint u_25 = (__shfl_up_sync(0xffffffffu, ((*v_2)[1U]), (8U)));
        if(_S230)
        {
            (*v_2)[1U] = (*v_2)[1U] + u_25;
        }
        uint u_26 = (__shfl_up_sync(0xffffffffu, ((*v_2)[2U]), (8U)));
        if(_S230)
        {
            (*v_2)[2U] = (*v_2)[2U] + u_26;
        }
        uint u_27 = (__shfl_up_sync(0xffffffffu, ((*v_2)[3U]), (8U)));
        if(_S230)
        {
            (*v_2)[3U] = (*v_2)[3U] + u_27;
        }
        uint u_28 = (__shfl_up_sync(0xffffffffu, ((*v_2)[4U]), (8U)));
        if(_S230)
        {
            (*v_2)[4U] = (*v_2)[4U] + u_28;
        }
        uint u_29 = (__shfl_up_sync(0xffffffffu, ((*v_2)[5U]), (8U)));
        if(_S230)
        {
            (*v_2)[5U] = (*v_2)[5U] + u_29;
        }
        uint u_30 = (__shfl_up_sync(0xffffffffu, ((*v_2)[6U]), (8U)));
        if(_S230)
        {
            (*v_2)[6U] = (*v_2)[6U] + u_30;
        }
        uint u_31 = (__shfl_up_sync(0xffffffffu, ((*v_2)[7U]), (8U)));
        if(_S230)
        {
            (*v_2)[7U] = (*v_2)[7U] + u_31;
        }
        return;
    }
    uint total_17 = (*v_2)[7U];
    uint d_0 = h_0;
    uint inclusive_0 = (*v_2)[7U];
    for(;;)
    {
        if(d_0 < 32U)
        {
        }
        else
        {
            break;
        }
        uint u_32 = (__shfl_up_sync(0xffffffffu, (inclusive_0), (d_0)));
        if(t_4 >= d_0)
        {
            inclusive_0 = inclusive_0 + u_32;
        }
        d_0 = d_0 * 2U;
    }
    uint _S231 = inclusive_0 - total_17;
    (*v_2)[0U] = (*v_2)[0U] + _S231;
    (*v_2)[1U] = (*v_2)[1U] + _S231;
    (*v_2)[2U] = (*v_2)[2U] + _S231;
    (*v_2)[3U] = (*v_2)[3U] + _S231;
    (*v_2)[4U] = (*v_2)[4U] + _S231;
    (*v_2)[5U] = (*v_2)[5U] + _S231;
    (*v_2)[6U] = (*v_2)[6U] + _S231;
    (*v_2)[7U] = (*v_2)[7U] + _S231;
    uint _S232 = t_4 % h_0;
    d_0 = 1U;
    for(;;)
    {
        if(d_0 < h_0)
        {
        }
        else
        {
            break;
        }
        uint u_33 = (__shfl_up_sync(0xffffffffu, ((*v_2)[0U]), (d_0)));
        bool _S233 = _S232 >= d_0;
        if(_S233)
        {
            (*v_2)[0U] = (*v_2)[0U] + u_33;
        }
        uint u_34 = (__shfl_up_sync(0xffffffffu, ((*v_2)[1U]), (d_0)));
        if(_S233)
        {
            (*v_2)[1U] = (*v_2)[1U] + u_34;
        }
        uint u_35 = (__shfl_up_sync(0xffffffffu, ((*v_2)[2U]), (d_0)));
        if(_S233)
        {
            (*v_2)[2U] = (*v_2)[2U] + u_35;
        }
        uint u_36 = (__shfl_up_sync(0xffffffffu, ((*v_2)[3U]), (d_0)));
        if(_S233)
        {
            (*v_2)[3U] = (*v_2)[3U] + u_36;
        }
        uint u_37 = (__shfl_up_sync(0xffffffffu, ((*v_2)[4U]), (d_0)));
        if(_S233)
        {
            (*v_2)[4U] = (*v_2)[4U] + u_37;
        }
        uint u_38 = (__shfl_up_sync(0xffffffffu, ((*v_2)[5U]), (d_0)));
        if(_S233)
        {
            (*v_2)[5U] = (*v_2)[5U] + u_38;
        }
        uint u_39 = (__shfl_up_sync(0xffffffffu, ((*v_2)[6U]), (d_0)));
        if(_S233)
        {
            (*v_2)[6U] = (*v_2)[6U] + u_39;
        }
        uint u_40 = (__shfl_up_sync(0xffffffffu, ((*v_2)[7U]), (d_0)));
        if(_S233)
        {
            (*v_2)[7U] = (*v_2)[7U] + u_40;
        }
        d_0 = d_0 * 2U;
    }
    return;
}

static __device__ bool aligned_run_0(uint elt_0)
{
    return ((elt_0 * 2U) & 15U) == 0U;
}

static __device__ void store_run_0(uint elt_1, FixedArray<uint, 8>  * v_3)
{
    uint _S234 = elt_1 * 2U;
    uint _S235 = (((*v_3)[int(2)]) & 65535U) | (((*v_3)[int(3)]) << int(16));
    uint _S236 = (((*v_3)[int(4)]) & 65535U) | (((*v_3)[int(5)]) << int(16));
    uint _S237 = (((*v_3)[int(6)]) & 65535U) | (((*v_3)[int(7)]) << int(16));
    RWByteAddressBuffer _S238 = globalParams_0->outputBytes_0;
    globalParams_0->outputBytes_0.Store(_S234,(((*v_3)[int(0)]) & 65535U) | (((*v_3)[int(1)]) << int(16)));
    _S238.Store(_S234 + 4U,_S235);
    _S238.Store(_S234 + 8U,_S236);
    _S238.Store(_S234 + 12U,_S237);
    return;
}

static __device__ void store_block_row_0(uint elt_2, uint n_16, FixedArray<uint, 8>  * v_4)
{
    bool _S239;
    if(n_16 == 8U)
    {
        _S239 = aligned_run_0(elt_2);
    }
    else
    {
        _S239 = false;
    }
    if(_S239)
    {
        store_run_0(elt_2, v_4);
        return;
    }
    if(0U < n_16)
    {
        *(&(globalParams_0->output_0)[elt_2]) = ushort((*v_4)[0U]);
    }
    if(1U < n_16)
    {
        *(&(globalParams_0->output_0)[elt_2 + 1U]) = ushort((*v_4)[1U]);
    }
    if(2U < n_16)
    {
        *(&(globalParams_0->output_0)[elt_2 + 2U]) = ushort((*v_4)[2U]);
    }
    if(3U < n_16)
    {
        *(&(globalParams_0->output_0)[elt_2 + 3U]) = ushort((*v_4)[3U]);
    }
    if(4U < n_16)
    {
        *(&(globalParams_0->output_0)[elt_2 + 4U]) = ushort((*v_4)[4U]);
    }
    if(5U < n_16)
    {
        *(&(globalParams_0->output_0)[elt_2 + 5U]) = ushort((*v_4)[5U]);
    }
    if(6U < n_16)
    {
        *(&(globalParams_0->output_0)[elt_2 + 6U]) = ushort((*v_4)[6U]);
    }
    if(7U < n_16)
    {
        *(&(globalParams_0->output_0)[elt_2 + 7U]) = ushort((*v_4)[7U]);
    }
    return;
}

static __device__ void decode_strip_0(uint index_10, uint t_5, uint _S240)
{
    uint _S241 = 0U;
    uint _S242;
    strip_task_0 _S243 = slang_ldg_2((&(globalParams_0->strips_0)[index_10]));
    bool _S244 = (_S243.blockCount_1) == 0U;
    uint _S245 = __ballot_sync(_S240, _S244);
    if(_S244)
    {
        return;
    }
    else
    {
        uint _S246 = __ballot_sync(_S240, true);
        _S241 = _S246;
    }
    uint _S247 = 256U / _S243.height_0;
    uint _S248 = t_5 % _S243.height_0;
    uint _S249 = t_5 / _S243.height_0;
    uint _S250 = _S249 * 8U;
    bool bad_6 = false;
    uint k_3 = 0U;
    uint _S251;
    _S251 = _S241;
    uint carry_1 = 0U;
    for(;;)
    {
        uint _S252 = 0U;
        bool _S253 = k_3 < (_S243.blockCount_1);
        uint _S254 = __ballot_sync(_S251, _S253);
        if(_S253)
        {
            uint _S255 = __ballot_sync(_S251, true);
            _S252 = _S255;
        }
        else
        {
            uint _S256 = __ballot_sync(_S251, false);
            uint _S257 = __ballot_sync(_S251, false);
            uint _S258 = __ballot_sync(_S241, true);
            _S242 = _S258;
            break;
        }
        block_ref_0 * _S259 = (&(globalParams_0->bandBlocks_0)[_S243.firstBlock_1 + k_3]);
        block_ref_0 ref_1 = *_S259;
        FixedArray<uint, 8>  v_5;
        bool _S260 = ((*_S259).rest_0) == 4294967295U;
        uint _S261 = __ballot_sync(_S252, _S260);
        uint _S262;
        if(_S260)
        {
            v_5[0U] = 0U;
            v_5[1U] = 0U;
            v_5[2U] = 0U;
            v_5[3U] = 0U;
            v_5[4U] = 0U;
            v_5[5U] = 0U;
            v_5[6U] = 0U;
            v_5[7U] = 0U;
            uint _S263 = __ballot_sync(_S261, false);
            uint _S264 = __ballot_sync(_S261, false);
            uint _S265 = __ballot_sync(_S261, true);
            uint _S266 = __ballot_sync(_S252, true);
            _S262 = _S266;
        }
        else
        {
            uint _S267 = _S252 & (~_S261);
            block_lane_0(ref_1.hdr_0, ref_1.rest_0, t_5, &v_5, &bad_6);
            v_5[0U] = unzigzag_0(v_5[0U]);
            v_5[1U] = unzigzag_0(v_5[1U]);
            v_5[2U] = unzigzag_0(v_5[2U]);
            v_5[3U] = unzigzag_0(v_5[3U]);
            v_5[4U] = unzigzag_0(v_5[4U]);
            v_5[5U] = unzigzag_0(v_5[5U]);
            v_5[6U] = unzigzag_0(v_5[6U]);
            v_5[7U] = unzigzag_0(v_5[7U]);
            uint _S268 = __ballot_sync(_S267, false);
            uint _S269 = __ballot_sync(_S267, false);
            uint _S270 = __ballot_sync(_S267, true);
            uint _S271 = __ballot_sync(_S252, true);
            _S262 = _S271;
        }
        block_planar_0(t_5, _S243.height_0, &v_5);
        v_5[0U] = v_5[0U] + carry_1;
        v_5[1U] = v_5[1U] + carry_1;
        v_5[2U] = v_5[2U] + carry_1;
        v_5[3U] = v_5[3U] + carry_1;
        v_5[4U] = v_5[4U] + carry_1;
        v_5[5U] = v_5[5U] + carry_1;
        v_5[6U] = v_5[6U] + carry_1;
        v_5[7U] = v_5[7U] + carry_1;
        uint _S272 = __ballot_sync(_S262, false);
        uint _S273 = __ballot_sync(_S262, false);
        uint _S274 = __ballot_sync(_S262, true);
        uint _S275 = (__shfl_sync(0xffffffffu, (v_5[7U]), (_S248 + 32U - _S243.height_0)));
        uint x0_0 = k_3 * _S247;
        uint _S276 = (U32_min((_S247), (_S243.columns_0 - x0_0)));
        bool _S277 = _S250 < _S276;
        uint _S278 = __ballot_sync(_S274, _S277);
        if(_S277)
        {
            uint _S279 = _S243.outBase_0 + _S248 * _S243.width_0 + x0_0 + _S250;
            uint _S280 = (U32_min((8U), (_S276 - _S250)));
            FixedArray<uint, 8>  _S281 = v_5;
            store_block_row_0(_S279, _S280, &_S281);
            uint _S282 = __ballot_sync(_S274, true);
        }
        else
        {
            uint _S283 = __ballot_sync(_S274, true);
        }
        uint _S284 = __ballot_sync(_S251, true);
        k_3 = k_3 + 1U;
        _S251 = _S284;
        carry_1 = _S275;
    }
    bool _S285 = WaveActiveAnyTrue_0(bad_6, _S242);
    uint _S286 = __ballot_sync(_S242, _S285);
    bool _S287;
    if(_S285)
    {
        _S287 = t_5 == 0U;
    }
    else
    {
        _S287 = false;
    }
    if(_S287)
    {
        report_0(1U, _S243.frame_1);
    }
    return;
}

extern "C" __global__ void decode_strips()
{
    uint _S288 = __ballot_sync(4294967295U, true);
    uint _S289 = threadIdx.x;
    decode_strip_0(blockIdx.x * 4U + _S289 / 32U, _S289 % 32U, _S288);
    return;
}

