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

struct block_task_0
{
    uint payOff_0;
    uint outBase_0;
    uint count_0;
    uint pad_0;
};

struct band_frame_0
{
    uint payOff_1;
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
    uint outBase_1;
    uint width_0;
    uint height_0;
    uint frame_1;
    uint columns_0;
    uint pad_1;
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
    uint count_1;
    uint firstChunk_0;
};

struct raw_copy_0
{
    uint source_0;
    uint destination_0;
    uint count_2;
};

struct GlobalParams_0
{
    ByteAddressBuffer payload_0;
    StructuredBuffer<block_task_0> blocks_0;
    RWStructuredBuffer<ushort> output_0;
    RWByteAddressBuffer outputBytes_0;
    StructuredBuffer<band_frame_0> bandFrames_0;
    StructuredBuffer<strip_task_0> strips_0;
    RWStructuredBuffer<block_ref_0> bandBlocks_0;
    RWStructuredBuffer<uint> status_0;
    StructuredBuffer<block_chunk_0> blockChunks_0;
    RWStructuredBuffer<uint> chunkSizes_0;
    StructuredBuffer<ushort> rawValues_0;
    StructuredBuffer<raw_copy_0> rawCopies_0;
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

static __device__ uint WaveActiveBitOr_0(uint expr_2, uint _S6)
{
    uint _S7 = (_waveOr((make_uint4 (WaveGetActiveMask_0(_S6), 0U, 0U, 0U)).x, (expr_2)));
    return _S7;
}

static __device__ uint WaveReadLaneAt_0(uint value_0, int lane_0, uint _S8)
{
    uint _S9 = (__shfl_sync((WaveGetActiveMask_0(_S8)), (value_0), (lane_0)));
    return _S9;
}

static __device__ block_task_0 slang_ldg_0(block_task_0 * ptr_0)
{
    uint _S10 = __ldg(&ptr_0->payOff_0);
    uint _S11 = __ldg(&ptr_0->outBase_0);
    uint _S12 = __ldg(&ptr_0->count_0);
    uint _S13 = __ldg(&ptr_0->pad_0);
    block_task_0 _S14 = { _S10, _S11, _S12, _S13 };
    return _S14;
}

static __device__ uint load8_0(uint a_0)
{
    uint _S15 = (globalParams_0->payload_0).Load<uint >(uint(int(a_0 & 4294967292U)));
    return (_S15 >> ((a_0 & 3U) * 8U)) & 255U;
}

static __device__ uint load32_0(uint a_1)
{
    uint shift_0 = (a_1 & 3U) * 8U;
    uint _S16 = a_1 & 4294967292U;
    uint _S17 = (globalParams_0->payload_0).Load<uint >(uint(int(_S16)));
    if(shift_0 == 0U)
    {
        return _S17;
    }
    uint _S18 = (globalParams_0->payload_0).Load<uint >(uint(int(_S16 + 4U)));
    return (_S17 >> shift_0) | (_S18 << (32U - shift_0));
}

static __device__ uint low_mask_0(uint b_0)
{
    uint _S19;
    if(b_0 >= 32U)
    {
        _S19 = 4294967295U;
    }
    else
    {
        _S19 = (1U << b_0) - 1U;
    }
    return _S19;
}

static __device__ void load128_0(uint a_2, FixedArray<uint, 4>  * w_0)
{
    uint base_0 = a_2 & 4294967292U;
    uint shift_1 = (a_2 & 3U) * 8U;
    ByteAddressBuffer _S20 = globalParams_0->payload_0;
    uint _S21 = (globalParams_0->payload_0).Load<uint >(base_0);
    uint _S22 = (_S20).Load<uint >(base_0 + 4U);
    uint _S23 = (_S20).Load<uint >(base_0 + 8U);
    uint _S24 = (_S20).Load<uint >(base_0 + 12U);
    uint _S25 = (globalParams_0->payload_0).Load<uint >(uint(int(base_0 + 16U)));
    if(shift_1 == 0U)
    {
        (*w_0)[int(0)] = _S21;
        (*w_0)[int(1)] = _S22;
        (*w_0)[int(2)] = _S23;
        (*w_0)[int(3)] = _S24;
        return;
    }
    uint _S26 = 32U - shift_1;
    (*w_0)[int(0)] = (_S21 >> shift_1) | (_S22 << _S26);
    (*w_0)[int(1)] = (_S22 >> shift_1) | (_S23 << _S26);
    (*w_0)[int(2)] = (_S23 >> shift_1) | (_S24 << _S26);
    (*w_0)[int(3)] = (_S24 >> shift_1) | (_S25 << _S26);
    return;
}

static __device__ uint body_word_0(FixedArray<uint, 8>  * row_0, uint c_0)
{
    return (((*row_0)[c_0 >> int(1)]) >> ((c_0 & 1U) * 16U)) & 65535U;
}

static __device__ void pfor_lane_0(uint base_1, uint t_0, FixedArray<uint, 8>  * v_0, uint _S27)
{
    uint b_1 = load8_0(base_1);
    uint nexc_0 = load8_0(base_1 + 1U);
    FixedArray<uint, 8>  bitmap_0;
    bitmap_0[0U] = 0U;
    bitmap_0[1U] = 0U;
    bitmap_0[2U] = 0U;
    bitmap_0[3U] = 0U;
    bitmap_0[4U] = 0U;
    bitmap_0[5U] = 0U;
    bitmap_0[6U] = 0U;
    bitmap_0[7U] = 0U;
    uint _S28 = __ballot_sync(_S27, false);
    uint _S29 = __ballot_sync(_S27, false);
    uint _S30 = __ballot_sync(_S27, true);
    uint _S31 = base_1 + 2U;
    bool _S32 = nexc_0 != 0U;
    uint _S33 = __ballot_sync(_S30, _S32);
    uint body_0;
    uint eb_0;
    uint excStart_0;
    uint rank_0;
    uint off_0;
    if(_S32)
    {
        uint ebMode_0 = load8_0(_S31);
        uint eb_1 = ebMode_0 & 127U;
        uint posStart_0 = base_1 + 3U;
        bool _S34 = (ebMode_0 >> int(7)) == 0U;
        uint _S35 = __ballot_sync(_S33, _S34);
        if(_S34)
        {
            bool _S36 = t_0 < 8U;
            uint _S37 = __ballot_sync(_S35, _S36);
            if(_S36)
            {
                uint _S38 = load32_0(posStart_0 + t_0 * 4U);
                uint _S39 = __ballot_sync(_S35, true);
                body_0 = _S38;
                eb_0 = _S39;
            }
            else
            {
                uint _S40 = __ballot_sync(_S35, true);
                body_0 = 0U;
                eb_0 = _S40;
            }
            uint _S41 = WaveReadLaneAt_0(body_0, int(0), eb_0);
            bitmap_0[0U] = _S41;
            uint _S42 = WaveReadLaneAt_0(body_0, int(1), eb_0);
            bitmap_0[1U] = _S42;
            uint _S43 = WaveReadLaneAt_0(body_0, int(2), eb_0);
            bitmap_0[2U] = _S43;
            uint _S44 = WaveReadLaneAt_0(body_0, int(3), eb_0);
            bitmap_0[3U] = _S44;
            uint _S45 = WaveReadLaneAt_0(body_0, int(4), eb_0);
            bitmap_0[4U] = _S45;
            uint _S46 = WaveReadLaneAt_0(body_0, int(5), eb_0);
            bitmap_0[5U] = _S46;
            uint _S47 = WaveReadLaneAt_0(body_0, int(6), eb_0);
            bitmap_0[6U] = _S47;
            uint _S48 = WaveReadLaneAt_0(body_0, int(7), eb_0);
            bitmap_0[7U] = _S48;
            body_0 = posStart_0 + 32U;
        }
        else
        {
            uint _S49 = _S33 & (~_S35);
            uint _S50 = (nexc_0 + 32U - 1U) / 32U;
            body_0 = 0U;
            eb_0 = _S49;
            for(;;)
            {
                uint _S51 = 0U;
                bool _S52 = body_0 < _S50;
                uint _S53 = __ballot_sync(eb_0, _S52);
                if(_S52)
                {
                    uint _S54 = __ballot_sync(eb_0, true);
                    _S51 = _S54;
                }
                else
                {
                    break;
                }
                uint i_0 = body_0 * 32U + t_0;
                bool _S55 = i_0 < nexc_0;
                uint _S56 = __ballot_sync(_S51, _S55);
                if(_S55)
                {
                    uint _S57 = load8_0(posStart_0 + i_0);
                    uint _S58 = __ballot_sync(_S51, true);
                    excStart_0 = _S57;
                    rank_0 = _S58;
                }
                else
                {
                    uint _S59 = __ballot_sync(_S51, true);
                    excStart_0 = 65535U;
                    rank_0 = _S59;
                }
                uint _S60 = excStart_0 >> int(5);
                bool _S61 = _S60 == 0U;
                uint _S62 = __ballot_sync(rank_0, _S61);
                uint _S63;
                if(_S61)
                {
                    uint _S64 = 1U << (excStart_0 & 31U);
                    uint _S65 = __ballot_sync(rank_0, true);
                    off_0 = _S64;
                    _S63 = _S65;
                }
                else
                {
                    uint _S66 = __ballot_sync(rank_0, true);
                    off_0 = 0U;
                    _S63 = _S66;
                }
                uint _S67 = WaveActiveBitOr_0(off_0, _S63);
                bitmap_0[0U] = (bitmap_0[0U]) | _S67;
                bool _S68 = _S60 == 1U;
                uint _S69 = __ballot_sync(_S63, _S68);
                uint _S70;
                uint _S71;
                if(_S68)
                {
                    uint _S72 = 1U << (excStart_0 & 31U);
                    uint _S73 = __ballot_sync(_S63, true);
                    _S70 = _S72;
                    _S71 = _S73;
                }
                else
                {
                    uint _S74 = __ballot_sync(_S63, true);
                    _S70 = 0U;
                    _S71 = _S74;
                }
                uint _S75 = WaveActiveBitOr_0(_S70, _S71);
                bitmap_0[1U] = (bitmap_0[1U]) | _S75;
                bool _S76 = _S60 == 2U;
                uint _S77 = __ballot_sync(_S71, _S76);
                uint _S78;
                uint _S79;
                if(_S76)
                {
                    uint _S80 = 1U << (excStart_0 & 31U);
                    uint _S81 = __ballot_sync(_S71, true);
                    _S78 = _S80;
                    _S79 = _S81;
                }
                else
                {
                    uint _S82 = __ballot_sync(_S71, true);
                    _S78 = 0U;
                    _S79 = _S82;
                }
                uint _S83 = WaveActiveBitOr_0(_S78, _S79);
                bitmap_0[2U] = (bitmap_0[2U]) | _S83;
                bool _S84 = _S60 == 3U;
                uint _S85 = __ballot_sync(_S79, _S84);
                uint _S86;
                uint _S87;
                if(_S84)
                {
                    uint _S88 = 1U << (excStart_0 & 31U);
                    uint _S89 = __ballot_sync(_S79, true);
                    _S86 = _S88;
                    _S87 = _S89;
                }
                else
                {
                    uint _S90 = __ballot_sync(_S79, true);
                    _S86 = 0U;
                    _S87 = _S90;
                }
                uint _S91 = WaveActiveBitOr_0(_S86, _S87);
                bitmap_0[3U] = (bitmap_0[3U]) | _S91;
                bool _S92 = _S60 == 4U;
                uint _S93 = __ballot_sync(_S87, _S92);
                uint _S94;
                uint _S95;
                if(_S92)
                {
                    uint _S96 = 1U << (excStart_0 & 31U);
                    uint _S97 = __ballot_sync(_S87, true);
                    _S94 = _S96;
                    _S95 = _S97;
                }
                else
                {
                    uint _S98 = __ballot_sync(_S87, true);
                    _S94 = 0U;
                    _S95 = _S98;
                }
                uint _S99 = WaveActiveBitOr_0(_S94, _S95);
                bitmap_0[4U] = (bitmap_0[4U]) | _S99;
                bool _S100 = _S60 == 5U;
                uint _S101 = __ballot_sync(_S95, _S100);
                uint _S102;
                uint _S103;
                if(_S100)
                {
                    uint _S104 = 1U << (excStart_0 & 31U);
                    uint _S105 = __ballot_sync(_S95, true);
                    _S102 = _S104;
                    _S103 = _S105;
                }
                else
                {
                    uint _S106 = __ballot_sync(_S95, true);
                    _S102 = 0U;
                    _S103 = _S106;
                }
                uint _S107 = WaveActiveBitOr_0(_S102, _S103);
                bitmap_0[5U] = (bitmap_0[5U]) | _S107;
                bool _S108 = _S60 == 6U;
                uint _S109 = __ballot_sync(_S103, _S108);
                uint _S110;
                uint _S111;
                if(_S108)
                {
                    uint _S112 = 1U << (excStart_0 & 31U);
                    uint _S113 = __ballot_sync(_S103, true);
                    _S110 = _S112;
                    _S111 = _S113;
                }
                else
                {
                    uint _S114 = __ballot_sync(_S103, true);
                    _S110 = 0U;
                    _S111 = _S114;
                }
                uint _S115 = WaveActiveBitOr_0(_S110, _S111);
                bitmap_0[6U] = (bitmap_0[6U]) | _S115;
                bool _S116 = _S60 == 7U;
                uint _S117 = __ballot_sync(_S111, _S116);
                uint _S118;
                uint _S119;
                if(_S116)
                {
                    uint _S120 = 1U << (excStart_0 & 31U);
                    uint _S121 = __ballot_sync(_S111, true);
                    _S118 = _S120;
                    _S119 = _S121;
                }
                else
                {
                    uint _S122 = __ballot_sync(_S111, true);
                    _S118 = 0U;
                    _S119 = _S122;
                }
                uint _S123 = WaveActiveBitOr_0(_S118, _S119);
                bitmap_0[7U] = (bitmap_0[7U]) | _S123;
                uint _S124 = __ballot_sync(_S119, false);
                uint _S125 = __ballot_sync(_S119, false);
                uint _S126 = __ballot_sync(rank_0, true);
                uint _S127 = __ballot_sync(eb_0, true);
                body_0 = body_0 + 1U;
                eb_0 = _S127;
            }
            body_0 = posStart_0 + nexc_0;
        }
        uint _S128 = body_0;
        body_0 = body_0 + ((nexc_0 * eb_1 + 7U) >> int(3));
        eb_0 = eb_1;
        excStart_0 = _S128;
    }
    else
    {
        body_0 = _S31;
        eb_0 = 0U;
        excStart_0 = _S31;
    }
    uint i0_0 = t_0 * 8U;
    uint _S129 = t_0 >> int(2);
    uint _S130 = (t_0 & 3U) * 8U;
    uint _S131 = ((bitmap_0[_S129]) >> _S130) & 255U;
    if(0U < _S129)
    {
        rank_0 = (U32_countbits((bitmap_0[0U])));
    }
    else
    {
        rank_0 = 0U;
    }
    if(1U < _S129)
    {
        rank_0 = rank_0 + (U32_countbits((bitmap_0[1U])));
    }
    if(2U < _S129)
    {
        rank_0 = rank_0 + (U32_countbits((bitmap_0[2U])));
    }
    if(3U < _S129)
    {
        rank_0 = rank_0 + (U32_countbits((bitmap_0[3U])));
    }
    if(4U < _S129)
    {
        rank_0 = rank_0 + (U32_countbits((bitmap_0[4U])));
    }
    if(5U < _S129)
    {
        rank_0 = rank_0 + (U32_countbits((bitmap_0[5U])));
    }
    if(6U < _S129)
    {
        rank_0 = rank_0 + (U32_countbits((bitmap_0[6U])));
    }
    if(7U < _S129)
    {
        rank_0 = rank_0 + (U32_countbits((bitmap_0[7U])));
    }
    uint rank_1 = rank_0 + (U32_countbits(((bitmap_0[_S129]) & (low_mask_0(_S130)))));
    FixedArray<uint, 8>  row_1;
    row_1[0U] = 0U;
    row_1[1U] = 0U;
    row_1[2U] = 0U;
    row_1[3U] = 0U;
    row_1[4U] = 0U;
    row_1[5U] = 0U;
    row_1[6U] = 0U;
    row_1[7U] = 0U;
    if(b_1 != 0U)
    {
        uint bitpos_0 = i0_0 / 8U * b_1;
        uint off_1 = bitpos_0 % 16U;
        uint a_3 = body_0 + bitpos_0 / 16U * 16U + i0_0 % 8U * 2U;
        FixedArray<uint, 4>  w_1;
        load128_0(a_3, &w_1);
        row_1[int(0)] = w_1[int(0)];
        row_1[int(1)] = w_1[int(1)];
        row_1[int(2)] = w_1[int(2)];
        row_1[int(3)] = w_1[int(3)];
        if((off_1 + b_1) > 16U)
        {
            load128_0(a_3 + 16U, &w_1);
            row_1[int(4)] = w_1[int(0)];
            row_1[int(5)] = w_1[int(1)];
            row_1[int(6)] = w_1[int(2)];
            row_1[int(7)] = w_1[int(3)];
        }
        off_0 = off_1;
    }
    else
    {
        off_0 = 0U;
    }
    uint _S132 = low_mask_0(b_1);
    FixedArray<uint, 8>  _S133 = row_1;
    uint _S134 = body_word_0(&_S133, 0U);
    FixedArray<uint, 8>  _S135 = row_1;
    uint _S136 = body_word_0(&_S135, 8U);
    (*v_0)[0U] = ((_S134 | (_S136 << 16U)) >> off_0) & _S132;
    FixedArray<uint, 8>  _S137 = row_1;
    uint _S138 = body_word_0(&_S137, 1U);
    FixedArray<uint, 8>  _S139 = row_1;
    uint _S140 = body_word_0(&_S139, 9U);
    (*v_0)[1U] = ((_S138 | (_S140 << 16U)) >> off_0) & _S132;
    FixedArray<uint, 8>  _S141 = row_1;
    uint _S142 = body_word_0(&_S141, 2U);
    FixedArray<uint, 8>  _S143 = row_1;
    uint _S144 = body_word_0(&_S143, 10U);
    (*v_0)[2U] = ((_S142 | (_S144 << 16U)) >> off_0) & _S132;
    FixedArray<uint, 8>  _S145 = row_1;
    uint _S146 = body_word_0(&_S145, 3U);
    FixedArray<uint, 8>  _S147 = row_1;
    uint _S148 = body_word_0(&_S147, 11U);
    (*v_0)[3U] = ((_S146 | (_S148 << 16U)) >> off_0) & _S132;
    FixedArray<uint, 8>  _S149 = row_1;
    uint _S150 = body_word_0(&_S149, 4U);
    FixedArray<uint, 8>  _S151 = row_1;
    uint _S152 = body_word_0(&_S151, 12U);
    (*v_0)[4U] = ((_S150 | (_S152 << 16U)) >> off_0) & _S132;
    FixedArray<uint, 8>  _S153 = row_1;
    uint _S154 = body_word_0(&_S153, 5U);
    FixedArray<uint, 8>  _S155 = row_1;
    uint _S156 = body_word_0(&_S155, 13U);
    (*v_0)[5U] = ((_S154 | (_S156 << 16U)) >> off_0) & _S132;
    FixedArray<uint, 8>  _S157 = row_1;
    uint _S158 = body_word_0(&_S157, 6U);
    FixedArray<uint, 8>  _S159 = row_1;
    uint _S160 = body_word_0(&_S159, 14U);
    (*v_0)[6U] = ((_S158 | (_S160 << 16U)) >> off_0) & _S132;
    FixedArray<uint, 8>  _S161 = row_1;
    uint _S162 = body_word_0(&_S161, 7U);
    FixedArray<uint, 8>  _S163 = row_1;
    uint _S164 = body_word_0(&_S163, 15U);
    (*v_0)[7U] = ((_S162 | (_S164 << 16U)) >> off_0) & _S132;
    if(((_S131 >> 0U) & 1U) != 0U)
    {
        uint bitpos_1 = (rank_1 + (U32_countbits((_S131 & (low_mask_0(0U)))))) * eb_0;
        (*v_0)[0U] = ((*v_0)[0U]) | ((((load32_0(excStart_0 + (bitpos_1 >> int(3)))) >> (bitpos_1 & 7U)) & (low_mask_0(eb_0))) << b_1);
    }
    if(((_S131 >> 1U) & 1U) != 0U)
    {
        uint bitpos_2 = (rank_1 + (U32_countbits((_S131 & (low_mask_0(1U)))))) * eb_0;
        (*v_0)[1U] = ((*v_0)[1U]) | ((((load32_0(excStart_0 + (bitpos_2 >> int(3)))) >> (bitpos_2 & 7U)) & (low_mask_0(eb_0))) << b_1);
    }
    if(((_S131 >> 2U) & 1U) != 0U)
    {
        uint bitpos_3 = (rank_1 + (U32_countbits((_S131 & (low_mask_0(2U)))))) * eb_0;
        (*v_0)[2U] = ((*v_0)[2U]) | ((((load32_0(excStart_0 + (bitpos_3 >> int(3)))) >> (bitpos_3 & 7U)) & (low_mask_0(eb_0))) << b_1);
    }
    if(((_S131 >> 3U) & 1U) != 0U)
    {
        uint bitpos_4 = (rank_1 + (U32_countbits((_S131 & (low_mask_0(3U)))))) * eb_0;
        (*v_0)[3U] = ((*v_0)[3U]) | ((((load32_0(excStart_0 + (bitpos_4 >> int(3)))) >> (bitpos_4 & 7U)) & (low_mask_0(eb_0))) << b_1);
    }
    if(((_S131 >> 4U) & 1U) != 0U)
    {
        uint bitpos_5 = (rank_1 + (U32_countbits((_S131 & (low_mask_0(4U)))))) * eb_0;
        (*v_0)[4U] = ((*v_0)[4U]) | ((((load32_0(excStart_0 + (bitpos_5 >> int(3)))) >> (bitpos_5 & 7U)) & (low_mask_0(eb_0))) << b_1);
    }
    if(((_S131 >> 5U) & 1U) != 0U)
    {
        uint bitpos_6 = (rank_1 + (U32_countbits((_S131 & (low_mask_0(5U)))))) * eb_0;
        (*v_0)[5U] = ((*v_0)[5U]) | ((((load32_0(excStart_0 + (bitpos_6 >> int(3)))) >> (bitpos_6 & 7U)) & (low_mask_0(eb_0))) << b_1);
    }
    if(((_S131 >> 6U) & 1U) != 0U)
    {
        uint bitpos_7 = (rank_1 + (U32_countbits((_S131 & (low_mask_0(6U)))))) * eb_0;
        (*v_0)[6U] = ((*v_0)[6U]) | ((((load32_0(excStart_0 + (bitpos_7 >> int(3)))) >> (bitpos_7 & 7U)) & (low_mask_0(eb_0))) << b_1);
    }
    if(((_S131 >> 7U) & 1U) != 0U)
    {
        uint bitpos_8 = (rank_1 + (U32_countbits((_S131 & (low_mask_0(7U)))))) * eb_0;
        (*v_0)[7U] = ((*v_0)[7U]) | ((((load32_0(excStart_0 + (bitpos_8 >> int(3)))) >> (bitpos_8 & 7U)) & (low_mask_0(eb_0))) << b_1);
    }
    return;
}

static __device__ bool aligned_run_0(uint elt_0)
{
    return ((elt_0 * 2U) & 15U) == 0U;
}

static __device__ void store_run_0(uint elt_1, FixedArray<uint, 8>  * v_1)
{
    uint _S165 = elt_1 * 2U;
    uint _S166 = (((*v_1)[int(2)]) & 65535U) | (((*v_1)[int(3)]) << int(16));
    uint _S167 = (((*v_1)[int(4)]) & 65535U) | (((*v_1)[int(5)]) << int(16));
    uint _S168 = (((*v_1)[int(6)]) & 65535U) | (((*v_1)[int(7)]) << int(16));
    RWByteAddressBuffer _S169 = globalParams_0->outputBytes_0;
    globalParams_0->outputBytes_0.Store(_S165,(((*v_1)[int(0)]) & 65535U) | (((*v_1)[int(1)]) << int(16)));
    _S169.Store(_S165 + 4U,_S166);
    _S169.Store(_S165 + 8U,_S167);
    _S169.Store(_S165 + 12U,_S168);
    return;
}

extern "C" __global__ void unpack_blocks()
{
    uint _S170 = __ballot_sync(4294967295U, true);
    uint _S171 = threadIdx.x;
    uint t_1 = _S171 % 32U;
    block_task_0 _S172 = slang_ldg_0((&(globalParams_0->blocks_0)[blockIdx.x * 4U + _S171 / 32U]));
    FixedArray<uint, 8>  v_2;
    pfor_lane_0(_S172.payOff_0, t_1, &v_2, _S170);
    uint i0_1 = t_1 * 8U;
    uint elt_2 = _S172.outBase_0 + i0_1;
    bool _S173 = (i0_1 + 8U) <= (_S172.count_0);
    uint _S174 = __ballot_sync(_S170, _S173);
    bool _S175;
    if(_S173)
    {
        _S175 = aligned_run_0(elt_2);
    }
    else
    {
        _S175 = false;
    }
    if(_S175)
    {
        FixedArray<uint, 8>  _S176 = v_2;
        store_run_0(elt_2, &_S176);
    }
    else
    {
        if(i0_1 < (_S172.count_0))
        {
            *(&(globalParams_0->output_0)[elt_2]) = ushort(v_2[0U]);
        }
        if((i0_1 + 1U) < (_S172.count_0))
        {
            *(&(globalParams_0->output_0)[elt_2 + 1U]) = ushort(v_2[1U]);
        }
        if((i0_1 + 2U) < (_S172.count_0))
        {
            *(&(globalParams_0->output_0)[elt_2 + 2U]) = ushort(v_2[2U]);
        }
        if((i0_1 + 3U) < (_S172.count_0))
        {
            *(&(globalParams_0->output_0)[elt_2 + 3U]) = ushort(v_2[3U]);
        }
        if((i0_1 + 4U) < (_S172.count_0))
        {
            *(&(globalParams_0->output_0)[elt_2 + 4U]) = ushort(v_2[4U]);
        }
        if((i0_1 + 5U) < (_S172.count_0))
        {
            *(&(globalParams_0->output_0)[elt_2 + 5U]) = ushort(v_2[5U]);
        }
        if((i0_1 + 6U) < (_S172.count_0))
        {
            *(&(globalParams_0->output_0)[elt_2 + 6U]) = ushort(v_2[6U]);
        }
        if((i0_1 + 7U) < (_S172.count_0))
        {
            *(&(globalParams_0->output_0)[elt_2 + 7U]) = ushort(v_2[7U]);
        }
    }
    return;
}

static __device__ block_chunk_0 slang_ldg_1(block_chunk_0 * ptr_1)
{
    uint _S177 = __ldg(&ptr_1->frame_2);
    uint _S178 = __ldg(&ptr_1->first_0);
    uint _S179 = __ldg(&ptr_1->count_1);
    uint _S180 = __ldg(&ptr_1->firstChunk_0);
    block_chunk_0 _S181 = { _S177, _S178, _S179, _S180 };
    return _S181;
}

static __device__ band_frame_0 slang_ldg_2(band_frame_0 * ptr_2)
{
    uint _S182 = __ldg(&ptr_2->payOff_1);
    uint _S183 = __ldg(&ptr_2->paySize_0);
    uint _S184 = __ldg(&ptr_2->blockCount_0);
    uint _S185 = __ldg(&ptr_2->firstBlock_0);
    uint _S186 = __ldg(&ptr_2->frame_0);
    uint _S187 = __ldg(&ptr_2->pad0_0);
    uint _S188 = __ldg(&ptr_2->pad1_0);
    uint _S189 = __ldg(&ptr_2->pad2_0);
    band_frame_0 _S190 = { _S182, _S183, _S184, _S185, _S186, _S187, _S188, _S189 };
    return _S190;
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
    uint _S191 = f_0->blockCount_0;
    uint _S192 = f_0->paySize_0;
    bool _S193 = (f_0->blockCount_0) > (f_0->paySize_0 / 3U);
    (&r_0)->bad_0 = _S193;
    uint _S194;
    if(_S193)
    {
        _S194 = 0U;
    }
    else
    {
        _S194 = _S192 - 3U * _S191;
    }
    (&r_0)->bytes_0 = _S194;
    (&r_0)->cap_0 = _S194 + 1U;
    return r_0;
}

static __device__ uint block_size_0(band_frame_0 * f_1, uint k_0, bool * bad_1)
{
    uint at_0 = f_1->payOff_1 + 3U * k_0;
    uint b_2 = load8_0(at_0);
    uint nexc_1 = load8_0(at_0 + 1U);
    uint format_0 = load8_0(at_0 + 2U);
    uint size_0 = 32U * b_2;
    if(b_2 > 16U)
    {
        *bad_1 = true;
    }
    uint size_1;
    if(nexc_1 != 0U)
    {
        uint eb_2 = format_0 & 127U;
        bool _S195;
        if(eb_2 == 0U)
        {
            _S195 = true;
        }
        else
        {
            _S195 = (b_2 + eb_2) > 16U;
        }
        if(_S195)
        {
            *bad_1 = true;
        }
        if((format_0 >> int(7)) != 0U)
        {
            size_1 = nexc_1;
        }
        else
        {
            size_1 = 32U;
        }
        size_1 = size_0 + (size_1 + ((nexc_1 * eb_2 + 7U) >> int(3)));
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

static __device__ void size_chunk_0(uint index_0, uint t_2, uint _S196)
{
    uint _S197 = 0U;
    block_chunk_0 _S198 = slang_ldg_1((&(globalParams_0->blockChunks_0)[index_0]));
    bool _S199 = (_S198.count_1) == 0U;
    uint _S200 = __ballot_sync(_S196, _S199);
    if(_S199)
    {
        return;
    }
    else
    {
        uint _S201 = __ballot_sync(_S196, true);
        _S197 = _S201;
    }
    band_frame_0 _S202 = slang_ldg_2((&(globalParams_0->bandFrames_0)[_S198.frame_2]));
    band_frame_0 _S203 = _S202;
    frame_rest_0 _S204 = rest_of_0(&_S203);
    bool _S205 = !_S204.bad_0;
    uint _S206 = __ballot_sync(_S197, _S205);
    uint total_0;
    if(_S205)
    {
        total_0 = 0U;
        uint k0_0 = 0U;
        uint _S207 = _S206;
        for(;;)
        {
            uint _S208 = 0U;
            bool _S209 = k0_0 < (_S198.count_1);
            uint _S210 = __ballot_sync(_S207, _S209);
            if(_S209)
            {
                uint _S211 = __ballot_sync(_S207, true);
                _S208 = _S211;
            }
            else
            {
                break;
            }
            uint k_1 = k0_0 + t_2;
            bool bad_2 = false;
            bool _S212 = k_1 < (_S198.count_1);
            uint _S213 = __ballot_sync(_S208, _S212);
            uint size_2;
            uint _S214;
            if(_S212)
            {
                uint _S215 = _S198.first_0 + k_1;
                band_frame_0 _S216 = _S202;
                uint _S217 = block_size_0(&_S216, _S215, &bad_2);
                uint _S218 = __ballot_sync(_S208, true);
                size_2 = _S217;
                _S214 = _S218;
            }
            else
            {
                uint _S219 = __ballot_sync(_S208, true);
                size_2 = 0U;
                _S214 = _S219;
            }
            uint _S220 = WaveActiveSum_0(size_2, _S214);
            uint _S221 = (U32_min((total_0 + _S220), (_S204.cap_0)));
            uint _S222 = __ballot_sync(_S207, true);
            uint k0_1 = k0_0 + 32U;
            total_0 = _S221;
            k0_0 = k0_1;
            _S207 = _S222;
        }
    }
    else
    {
        total_0 = 0U;
    }
    if(t_2 == 0U)
    {
        *(&(globalParams_0->chunkSizes_0)[index_0]) = total_0;
    }
    return;
}

extern "C" __global__ void size_chunks()
{
    uint _S223 = __ballot_sync(4294967295U, true);
    uint _S224 = threadIdx.x;
    size_chunk_0(blockIdx.x * 4U + _S224 / 32U, _S224 % 32U, _S223);
    return;
}

static __device__ uint sat_add_0(uint a_4, uint b_3)
{
    uint sum_0 = a_4 + b_3;
    uint _S225;
    if(sum_0 < a_4)
    {
        _S225 = 4294967295U;
    }
    else
    {
        _S225 = sum_0;
    }
    return _S225;
}

static __device__ bool WaveActiveAnyTrue_0(bool condition_0, uint _S226)
{
    bool _S227 = ((__any_sync((WaveGetActiveMask_0(_S226)), (condition_0)) != 0));
    return _S227;
}

static __device__ void report_0(uint check_0, uint frame_3)
{
    uint _S228 = atomicMin((&(globalParams_0->status_0)[check_0]), frame_3);
    return;
}

static __device__ void plan_chunk_0(uint index_1, uint t_3, uint _S229)
{
    uint _S230 = 0U;
    uint _S231;
    block_chunk_0 _S232 = slang_ldg_1((&(globalParams_0->blockChunks_0)[index_1]));
    bool _S233 = (_S232.count_1) == 0U;
    uint _S234 = __ballot_sync(_S229, _S233);
    if(_S233)
    {
        return;
    }
    else
    {
        uint _S235 = __ballot_sync(_S229, true);
        _S230 = _S235;
    }
    band_frame_0 _S236 = slang_ldg_2((&(globalParams_0->bandFrames_0)[_S232.frame_2]));
    band_frame_0 _S237 = _S236;
    frame_rest_0 _S238 = rest_of_0(&_S237);
    uint _S239 = _S236.payOff_1 + 3U * _S236.blockCount_0;
    uint j_0 = _S232.firstChunk_0 + t_3;
    uint k0_2;
    k0_2 = _S230;
    uint carry_0 = 0U;
    for(;;)
    {
        bool _S240 = j_0 < index_1;
        uint _S241 = __ballot_sync(k0_2, _S240);
        if(_S240)
        {
            uint _S242 = __ballot_sync(k0_2, true);
        }
        else
        {
            uint _S243 = __ballot_sync(k0_2, false);
            uint _S244 = __ballot_sync(k0_2, false);
            uint _S245 = __ballot_sync(_S230, true);
            _S231 = _S245;
            break;
        }
        uint _S246 = (U32_min((sat_add_0(carry_0, *(&(globalParams_0->chunkSizes_0)[j_0]))), (_S238.cap_0)));
        uint _S247 = __ballot_sync(k0_2, true);
        j_0 = j_0 + 32U;
        k0_2 = _S247;
        carry_0 = _S246;
    }
    uint _S248 = (__shfl_xor_sync(0xffffffffu, (carry_0), (1U)));
    uint _S249 = (U32_min((sat_add_0(carry_0, _S248)), (_S238.cap_0)));
    uint _S250 = (__shfl_xor_sync(0xffffffffu, (_S249), (2U)));
    uint _S251 = (U32_min((sat_add_0(_S249, _S250)), (_S238.cap_0)));
    uint _S252 = (__shfl_xor_sync(0xffffffffu, (_S251), (4U)));
    uint _S253 = (U32_min((sat_add_0(_S251, _S252)), (_S238.cap_0)));
    uint _S254 = (__shfl_xor_sync(0xffffffffu, (_S253), (8U)));
    uint _S255 = (U32_min((sat_add_0(_S253, _S254)), (_S238.cap_0)));
    uint _S256 = (__shfl_xor_sync(0xffffffffu, (_S255), (16U)));
    uint _S257 = (U32_min((sat_add_0(_S255, _S256)), (_S238.cap_0)));
    uint _S258 = __ballot_sync(_S231, false);
    uint _S259 = __ballot_sync(_S231, false);
    uint _S260 = __ballot_sync(_S231, true);
    k0_2 = 0U;
    j_0 = _S260;
    carry_0 = _S257;
    bool anyBad_0 = false;
    for(;;)
    {
        uint _S261 = 0U;
        bool _S262 = k0_2 < (_S232.count_1);
        uint _S263 = __ballot_sync(j_0, _S262);
        if(_S262)
        {
            uint _S264 = __ballot_sync(j_0, true);
            _S261 = _S264;
        }
        else
        {
            break;
        }
        uint k_2 = k0_2 + t_3;
        bool bad_3 = _S238.bad_0;
        bool _S265 = k_2 < (_S232.count_1);
        uint _S266 = __ballot_sync(_S261, _S265);
        uint _S267;
        bool _S268;
        if(_S265)
        {
            bool _S269 = !_S238.bad_0;
            uint _S270 = __ballot_sync(_S261, true);
            _S268 = _S269;
            _S267 = _S270;
        }
        else
        {
            uint _S271 = __ballot_sync(_S261, true);
            _S268 = false;
            _S267 = _S271;
        }
        uint _S272 = __ballot_sync(_S267, _S268);
        uint size_3;
        uint _S273;
        if(_S268)
        {
            uint _S274 = _S232.first_0 + k_2;
            band_frame_0 _S275 = _S236;
            uint _S276 = block_size_0(&_S275, _S274, &bad_3);
            uint _S277 = __ballot_sync(_S267, true);
            size_3 = _S276;
            _S273 = _S277;
        }
        else
        {
            uint _S278 = __ballot_sync(_S267, true);
            size_3 = 0U;
            _S273 = _S278;
        }
        uint _S279 = WavePrefixSum_0(size_3, _S273);
        uint start_0 = carry_0 + _S279;
        bool _S280 = (start_0 + size_3) > (_S238.bytes_0);
        uint _S281 = __ballot_sync(_S273, _S280);
        uint _S282;
        if(_S280)
        {
            bad_3 = true;
            uint _S283 = __ballot_sync(_S273, true);
            _S282 = _S283;
        }
        else
        {
            uint _S284 = __ballot_sync(_S273, true);
            _S282 = _S284;
        }
        uint _S285 = __ballot_sync(_S282, _S265);
        uint _S286;
        if(_S265)
        {
            block_ref_0 ref_0;
            (&ref_0)->hdr_0 = _S236.payOff_1 + 3U * (_S232.first_0 + k_2);
            bool _S287 = bad_3;
            uint _S288 = __ballot_sync(_S285, bad_3);
            if(_S287)
            {
                uint _S289 = __ballot_sync(_S285, true);
                _S286 = 4294967295U;
            }
            else
            {
                uint _S290 = _S239 + start_0;
                uint _S291 = __ballot_sync(_S285, true);
                _S286 = _S290;
            }
            (&ref_0)->rest_0 = _S286;
            *(&(globalParams_0->bandBlocks_0)[_S236.firstBlock_0 + _S232.first_0 + k_2]) = ref_0;
            uint _S292 = __ballot_sync(_S282, true);
            _S286 = _S292;
        }
        else
        {
            uint _S293 = __ballot_sync(_S282, true);
            _S286 = _S293;
        }
        uint _S294 = __ballot_sync(_S286, anyBad_0);
        uint _S295;
        if(anyBad_0)
        {
            uint _S296 = __ballot_sync(_S286, true);
            _S295 = _S296;
            anyBad_0 = true;
        }
        else
        {
            uint _S297 = _S286 & (~_S294);
            bool _S298 = bad_3;
            uint _S299 = __ballot_sync(_S297, bad_3);
            bool _S300;
            if(_S298)
            {
                uint _S301 = __ballot_sync(_S297, true);
                _S300 = _S265;
                _S295 = _S301;
            }
            else
            {
                uint _S302 = __ballot_sync(_S297, true);
                _S300 = false;
                _S295 = _S302;
            }
            bool _S303 = WaveActiveAnyTrue_0(_S300, _S295);
            uint _S304 = __ballot_sync(_S286, true);
            _S295 = _S304;
            anyBad_0 = _S303;
        }
        uint _S305 = WaveActiveSum_0(size_3, _S295);
        uint _S306 = (U32_min((carry_0 + _S305), (_S238.cap_0)));
        uint _S307 = __ballot_sync(j_0, true);
        k0_2 = k0_2 + 32U;
        j_0 = _S307;
        carry_0 = _S306;
    }
    bool last_0 = (_S232.first_0 + _S232.count_1) == (_S236.blockCount_0);
    if(anyBad_0)
    {
        anyBad_0 = true;
    }
    else
    {
        anyBad_0 = _S238.bad_0;
    }
    if(anyBad_0)
    {
        anyBad_0 = true;
    }
    else
    {
        if(last_0)
        {
            anyBad_0 = carry_0 != (_S238.bytes_0);
        }
        else
        {
            anyBad_0 = false;
        }
    }
    if(anyBad_0)
    {
        anyBad_0 = t_3 == 0U;
    }
    else
    {
        anyBad_0 = false;
    }
    if(anyBad_0)
    {
        report_0(0U, _S236.frame_0);
    }
    return;
}

extern "C" __global__ void plan_blocks()
{
    uint _S308 = __ballot_sync(4294967295U, true);
    uint _S309 = threadIdx.x;
    plan_chunk_0(blockIdx.x * 4U + _S309 / 32U, _S309 % 32U, _S308);
    return;
}

static __device__ strip_task_0 slang_ldg_3(strip_task_0 * ptr_3)
{
    uint _S310 = __ldg(&ptr_3->firstBlock_1);
    uint _S311 = __ldg(&ptr_3->blockCount_1);
    uint _S312 = __ldg(&ptr_3->outBase_1);
    uint _S313 = __ldg(&ptr_3->width_0);
    uint _S314 = __ldg(&ptr_3->height_0);
    uint _S315 = __ldg(&ptr_3->frame_1);
    uint _S316 = __ldg(&ptr_3->columns_0);
    uint _S317 = __ldg(&ptr_3->pad_1);
    strip_task_0 _S318 = { _S310, _S311, _S312, _S313, _S314, _S315, _S316, _S317 };
    return _S318;
}

static __device__ uint wave_or_0(uint x_0)
{
    uint _S319 = (__shfl_xor_sync(0xffffffffu, (x_0), (1U)));
    uint _S320 = x_0 | _S319;
    uint _S321 = (__shfl_xor_sync(0xffffffffu, (_S320), (2U)));
    uint _S322 = _S320 | _S321;
    uint _S323 = (__shfl_xor_sync(0xffffffffu, (_S322), (4U)));
    uint _S324 = _S322 | _S323;
    uint _S325 = (__shfl_xor_sync(0xffffffffu, (_S324), (8U)));
    uint _S326 = _S324 | _S325;
    uint _S327 = (__shfl_xor_sync(0xffffffffu, (_S326), (16U)));
    return _S326 | _S327;
}

static __device__ void block_exceptions_0(uint rest_1, uint nexc_2, bool list_0, uint t_4, uint * flags_0, uint * rank_2, bool * bad_4)
{
    *flags_0 = 0U;
    *rank_2 = 0U;
    uint _S328 = t_4 >> int(2);
    uint shift_2 = (t_4 & 3U) * 8U;
    uint chunk_0;
    uint total_1;
    uint mine_0;
    if(!list_0)
    {
        if(t_4 < 8U)
        {
            chunk_0 = load32_0(rest_1 + t_4 * 4U);
        }
        else
        {
            chunk_0 = 0U;
        }
        uint m_0 = (__shfl_sync(0xffffffffu, (chunk_0), (0U)));
        uint n_0 = (U32_countbits((m_0)));
        if(0U < _S328)
        {
            *rank_2 = *rank_2 + n_0;
        }
        if(0U == _S328)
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
        if(1U < _S328)
        {
            *rank_2 = *rank_2 + n_1;
        }
        if(1U == _S328)
        {
            mine_0 = m_1;
        }
        uint m_2 = (__shfl_sync(0xffffffffu, (chunk_0), (2U)));
        uint n_2 = (U32_countbits((m_2)));
        uint total_3 = total_2 + n_2;
        if(2U < _S328)
        {
            *rank_2 = *rank_2 + n_2;
        }
        if(2U == _S328)
        {
            mine_0 = m_2;
        }
        uint m_3 = (__shfl_sync(0xffffffffu, (chunk_0), (3U)));
        uint n_3 = (U32_countbits((m_3)));
        uint total_4 = total_3 + n_3;
        if(3U < _S328)
        {
            *rank_2 = *rank_2 + n_3;
        }
        if(3U == _S328)
        {
            mine_0 = m_3;
        }
        uint m_4 = (__shfl_sync(0xffffffffu, (chunk_0), (4U)));
        uint n_4 = (U32_countbits((m_4)));
        uint total_5 = total_4 + n_4;
        if(4U < _S328)
        {
            *rank_2 = *rank_2 + n_4;
        }
        if(4U == _S328)
        {
            mine_0 = m_4;
        }
        uint m_5 = (__shfl_sync(0xffffffffu, (chunk_0), (5U)));
        uint n_5 = (U32_countbits((m_5)));
        uint total_6 = total_5 + n_5;
        if(5U < _S328)
        {
            *rank_2 = *rank_2 + n_5;
        }
        if(5U == _S328)
        {
            mine_0 = m_5;
        }
        uint m_6 = (__shfl_sync(0xffffffffu, (chunk_0), (6U)));
        uint n_6 = (U32_countbits((m_6)));
        uint total_7 = total_6 + n_6;
        if(6U < _S328)
        {
            *rank_2 = *rank_2 + n_6;
        }
        if(6U == _S328)
        {
            mine_0 = m_6;
        }
        uint m_7 = (__shfl_sync(0xffffffffu, (chunk_0), (7U)));
        uint n_7 = (U32_countbits((m_7)));
        uint total_8 = total_7 + n_7;
        if(7U < _S328)
        {
            *rank_2 = *rank_2 + n_7;
        }
        if(7U == _S328)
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
            uint _S329 = chunk_0 * 32U;
            if(_S329 < nexc_2)
            {
            }
            else
            {
                break;
            }
            uint i_1 = _S329 + t_4;
            bool _S330 = i_1 < nexc_2;
            uint p_0;
            if(_S330)
            {
                p_0 = load8_0(rest_1 + i_1);
            }
            else
            {
                p_0 = 65535U;
            }
            uint _S331 = (__shfl_up_sync(0xffffffffu, (p_0), (1U)));
            uint prev_0;
            if(t_4 == 0U)
            {
                prev_0 = last_1;
            }
            else
            {
                prev_0 = _S331;
            }
            bool _S332;
            if(_S330)
            {
                _S332 = i_1 != 0U;
            }
            else
            {
                _S332 = false;
            }
            bool _S333;
            if(_S332)
            {
                _S333 = prev_0 >= p_0;
            }
            else
            {
                _S333 = false;
            }
            if(_S333)
            {
                *bad_4 = true;
            }
            uint _S334 = (__shfl_sync(0xffffffffu, (p_0), (31U)));
            uint _S335 = p_0 >> int(5);
            uint _S336;
            if(_S335 == 0U)
            {
                _S336 = 1U << (p_0 & 31U);
            }
            else
            {
                _S336 = 0U;
            }
            uint m_8 = wave_or_0(_S336);
            uint n_8 = (U32_countbits((m_8)));
            uint total_9 = total_1 + n_8;
            if(0U < _S328)
            {
                *rank_2 = *rank_2 + n_8;
            }
            uint mine_1;
            if(0U == _S328)
            {
                mine_1 = mine_0 | m_8;
            }
            else
            {
                mine_1 = mine_0;
            }
            uint _S337;
            if(_S335 == 1U)
            {
                _S337 = 1U << (p_0 & 31U);
            }
            else
            {
                _S337 = 0U;
            }
            uint m_9 = wave_or_0(_S337);
            uint n_9 = (U32_countbits((m_9)));
            uint total_10 = total_9 + n_9;
            if(1U < _S328)
            {
                *rank_2 = *rank_2 + n_9;
            }
            uint mine_2;
            if(1U == _S328)
            {
                mine_2 = mine_1 | m_9;
            }
            else
            {
                mine_2 = mine_1;
            }
            uint _S338;
            if(_S335 == 2U)
            {
                _S338 = 1U << (p_0 & 31U);
            }
            else
            {
                _S338 = 0U;
            }
            uint m_10 = wave_or_0(_S338);
            uint n_10 = (U32_countbits((m_10)));
            uint total_11 = total_10 + n_10;
            if(2U < _S328)
            {
                *rank_2 = *rank_2 + n_10;
            }
            uint mine_3;
            if(2U == _S328)
            {
                mine_3 = mine_2 | m_10;
            }
            else
            {
                mine_3 = mine_2;
            }
            uint _S339;
            if(_S335 == 3U)
            {
                _S339 = 1U << (p_0 & 31U);
            }
            else
            {
                _S339 = 0U;
            }
            uint m_11 = wave_or_0(_S339);
            uint n_11 = (U32_countbits((m_11)));
            uint total_12 = total_11 + n_11;
            if(3U < _S328)
            {
                *rank_2 = *rank_2 + n_11;
            }
            uint mine_4;
            if(3U == _S328)
            {
                mine_4 = mine_3 | m_11;
            }
            else
            {
                mine_4 = mine_3;
            }
            uint _S340;
            if(_S335 == 4U)
            {
                _S340 = 1U << (p_0 & 31U);
            }
            else
            {
                _S340 = 0U;
            }
            uint m_12 = wave_or_0(_S340);
            uint n_12 = (U32_countbits((m_12)));
            uint total_13 = total_12 + n_12;
            if(4U < _S328)
            {
                *rank_2 = *rank_2 + n_12;
            }
            uint mine_5;
            if(4U == _S328)
            {
                mine_5 = mine_4 | m_12;
            }
            else
            {
                mine_5 = mine_4;
            }
            uint _S341;
            if(_S335 == 5U)
            {
                _S341 = 1U << (p_0 & 31U);
            }
            else
            {
                _S341 = 0U;
            }
            uint m_13 = wave_or_0(_S341);
            uint n_13 = (U32_countbits((m_13)));
            uint total_14 = total_13 + n_13;
            if(5U < _S328)
            {
                *rank_2 = *rank_2 + n_13;
            }
            uint mine_6;
            if(5U == _S328)
            {
                mine_6 = mine_5 | m_13;
            }
            else
            {
                mine_6 = mine_5;
            }
            uint _S342;
            if(_S335 == 6U)
            {
                _S342 = 1U << (p_0 & 31U);
            }
            else
            {
                _S342 = 0U;
            }
            uint m_14 = wave_or_0(_S342);
            uint n_14 = (U32_countbits((m_14)));
            uint total_15 = total_14 + n_14;
            if(6U < _S328)
            {
                *rank_2 = *rank_2 + n_14;
            }
            uint mine_7;
            if(6U == _S328)
            {
                mine_7 = mine_6 | m_14;
            }
            else
            {
                mine_7 = mine_6;
            }
            uint _S343;
            if(_S335 == 7U)
            {
                _S343 = 1U << (p_0 & 31U);
            }
            else
            {
                _S343 = 0U;
            }
            uint m_15 = wave_or_0(_S343);
            uint n_15 = (U32_countbits((m_15)));
            uint total_16 = total_15 + n_15;
            if(7U < _S328)
            {
                *rank_2 = *rank_2 + n_15;
            }
            if(7U == _S328)
            {
                mine_0 = mine_7 | m_15;
            }
            else
            {
                mine_0 = mine_7;
            }
            chunk_0 = chunk_0 + 1U;
            last_1 = _S334;
            total_1 = total_16;
        }
    }
    if(total_1 != nexc_2)
    {
        *bad_4 = true;
    }
    *flags_0 = (mine_0 >> shift_2) & 255U;
    *rank_2 = *rank_2 + (U32_countbits((mine_0 & (low_mask_0(shift_2)))));
    return;
}

static __device__ void block_lane_0(uint hdr_1, uint rest_2, uint t_5, FixedArray<uint, 8>  * v_3, bool * bad_5)
{
    uint b_4 = load8_0(hdr_1);
    uint nexc_3 = load8_0(hdr_1 + 1U);
    uint flags_1 = 0U;
    uint rank_3 = 0U;
    uint body_1;
    uint eb_3;
    uint excStart_1;
    if(nexc_3 != 0U)
    {
        uint format_1 = load8_0(hdr_1 + 2U);
        uint eb_4 = format_1 & 127U;
        bool list_1 = (format_1 >> int(7)) != 0U;
        block_exceptions_0(rest_2, nexc_3, list_1, t_5, &flags_1, &rank_3, bad_5);
        if(list_1)
        {
            body_1 = nexc_3;
        }
        else
        {
            body_1 = 32U;
        }
        uint excStart_2 = rest_2 + body_1;
        body_1 = excStart_2 + ((nexc_3 * eb_4 + 7U) >> int(3));
        eb_3 = eb_4;
        excStart_1 = excStart_2;
    }
    else
    {
        body_1 = rest_2;
        eb_3 = 0U;
        excStart_1 = rest_2;
    }
    uint i0_2 = t_5 * 8U;
    FixedArray<uint, 8>  row_2;
    row_2[0U] = 0U;
    row_2[1U] = 0U;
    row_2[2U] = 0U;
    row_2[3U] = 0U;
    row_2[4U] = 0U;
    row_2[5U] = 0U;
    row_2[6U] = 0U;
    row_2[7U] = 0U;
    uint off_2;
    if(b_4 != 0U)
    {
        uint bitpos_9 = i0_2 / 8U * b_4;
        uint off_3 = bitpos_9 % 16U;
        uint a_5 = body_1 + bitpos_9 / 16U * 16U + i0_2 % 8U * 2U;
        FixedArray<uint, 4>  w4_0;
        load128_0(a_5, &w4_0);
        row_2[int(0)] = w4_0[int(0)];
        row_2[int(1)] = w4_0[int(1)];
        row_2[int(2)] = w4_0[int(2)];
        row_2[int(3)] = w4_0[int(3)];
        if((off_3 + b_4) > 16U)
        {
            load128_0(a_5 + 16U, &w4_0);
            row_2[int(4)] = w4_0[int(0)];
            row_2[int(5)] = w4_0[int(1)];
            row_2[int(6)] = w4_0[int(2)];
            row_2[int(7)] = w4_0[int(3)];
        }
        off_2 = off_3;
    }
    else
    {
        off_2 = 0U;
    }
    uint _S344 = low_mask_0(b_4);
    FixedArray<uint, 8>  _S345 = row_2;
    uint _S346 = body_word_0(&_S345, 0U);
    FixedArray<uint, 8>  _S347 = row_2;
    uint _S348 = body_word_0(&_S347, 8U);
    (*v_3)[0U] = ((_S346 | (_S348 << 16U)) >> off_2) & _S344;
    FixedArray<uint, 8>  _S349 = row_2;
    uint _S350 = body_word_0(&_S349, 1U);
    FixedArray<uint, 8>  _S351 = row_2;
    uint _S352 = body_word_0(&_S351, 9U);
    (*v_3)[1U] = ((_S350 | (_S352 << 16U)) >> off_2) & _S344;
    FixedArray<uint, 8>  _S353 = row_2;
    uint _S354 = body_word_0(&_S353, 2U);
    FixedArray<uint, 8>  _S355 = row_2;
    uint _S356 = body_word_0(&_S355, 10U);
    (*v_3)[2U] = ((_S354 | (_S356 << 16U)) >> off_2) & _S344;
    FixedArray<uint, 8>  _S357 = row_2;
    uint _S358 = body_word_0(&_S357, 3U);
    FixedArray<uint, 8>  _S359 = row_2;
    uint _S360 = body_word_0(&_S359, 11U);
    (*v_3)[3U] = ((_S358 | (_S360 << 16U)) >> off_2) & _S344;
    FixedArray<uint, 8>  _S361 = row_2;
    uint _S362 = body_word_0(&_S361, 4U);
    FixedArray<uint, 8>  _S363 = row_2;
    uint _S364 = body_word_0(&_S363, 12U);
    (*v_3)[4U] = ((_S362 | (_S364 << 16U)) >> off_2) & _S344;
    FixedArray<uint, 8>  _S365 = row_2;
    uint _S366 = body_word_0(&_S365, 5U);
    FixedArray<uint, 8>  _S367 = row_2;
    uint _S368 = body_word_0(&_S367, 13U);
    (*v_3)[5U] = ((_S366 | (_S368 << 16U)) >> off_2) & _S344;
    FixedArray<uint, 8>  _S369 = row_2;
    uint _S370 = body_word_0(&_S369, 6U);
    FixedArray<uint, 8>  _S371 = row_2;
    uint _S372 = body_word_0(&_S371, 14U);
    (*v_3)[6U] = ((_S370 | (_S372 << 16U)) >> off_2) & _S344;
    FixedArray<uint, 8>  _S373 = row_2;
    uint _S374 = body_word_0(&_S373, 7U);
    FixedArray<uint, 8>  _S375 = row_2;
    uint _S376 = body_word_0(&_S375, 15U);
    (*v_3)[7U] = ((_S374 | (_S376 << 16U)) >> off_2) & _S344;
    if(flags_1 != 0U)
    {
        uint index_2 = rank_3 + (U32_countbits((flags_1 & (low_mask_0(0U)))));
        bool _S377;
        if(((flags_1 >> 0U) & 1U) != 0U)
        {
            _S377 = index_2 < nexc_3;
        }
        else
        {
            _S377 = false;
        }
        if(_S377)
        {
            uint bitpos_10 = index_2 * eb_3;
            (*v_3)[0U] = ((*v_3)[0U]) | ((((load32_0(excStart_1 + (bitpos_10 >> int(3)))) >> (bitpos_10 & 7U)) & (low_mask_0(eb_3))) << b_4);
        }
        uint index_3 = rank_3 + (U32_countbits((flags_1 & (low_mask_0(1U)))));
        if(((flags_1 >> 1U) & 1U) != 0U)
        {
            _S377 = index_3 < nexc_3;
        }
        else
        {
            _S377 = false;
        }
        if(_S377)
        {
            uint bitpos_11 = index_3 * eb_3;
            (*v_3)[1U] = ((*v_3)[1U]) | ((((load32_0(excStart_1 + (bitpos_11 >> int(3)))) >> (bitpos_11 & 7U)) & (low_mask_0(eb_3))) << b_4);
        }
        uint index_4 = rank_3 + (U32_countbits((flags_1 & (low_mask_0(2U)))));
        if(((flags_1 >> 2U) & 1U) != 0U)
        {
            _S377 = index_4 < nexc_3;
        }
        else
        {
            _S377 = false;
        }
        if(_S377)
        {
            uint bitpos_12 = index_4 * eb_3;
            (*v_3)[2U] = ((*v_3)[2U]) | ((((load32_0(excStart_1 + (bitpos_12 >> int(3)))) >> (bitpos_12 & 7U)) & (low_mask_0(eb_3))) << b_4);
        }
        uint index_5 = rank_3 + (U32_countbits((flags_1 & (low_mask_0(3U)))));
        if(((flags_1 >> 3U) & 1U) != 0U)
        {
            _S377 = index_5 < nexc_3;
        }
        else
        {
            _S377 = false;
        }
        if(_S377)
        {
            uint bitpos_13 = index_5 * eb_3;
            (*v_3)[3U] = ((*v_3)[3U]) | ((((load32_0(excStart_1 + (bitpos_13 >> int(3)))) >> (bitpos_13 & 7U)) & (low_mask_0(eb_3))) << b_4);
        }
        uint index_6 = rank_3 + (U32_countbits((flags_1 & (low_mask_0(4U)))));
        if(((flags_1 >> 4U) & 1U) != 0U)
        {
            _S377 = index_6 < nexc_3;
        }
        else
        {
            _S377 = false;
        }
        if(_S377)
        {
            uint bitpos_14 = index_6 * eb_3;
            (*v_3)[4U] = ((*v_3)[4U]) | ((((load32_0(excStart_1 + (bitpos_14 >> int(3)))) >> (bitpos_14 & 7U)) & (low_mask_0(eb_3))) << b_4);
        }
        uint index_7 = rank_3 + (U32_countbits((flags_1 & (low_mask_0(5U)))));
        if(((flags_1 >> 5U) & 1U) != 0U)
        {
            _S377 = index_7 < nexc_3;
        }
        else
        {
            _S377 = false;
        }
        if(_S377)
        {
            uint bitpos_15 = index_7 * eb_3;
            (*v_3)[5U] = ((*v_3)[5U]) | ((((load32_0(excStart_1 + (bitpos_15 >> int(3)))) >> (bitpos_15 & 7U)) & (low_mask_0(eb_3))) << b_4);
        }
        uint index_8 = rank_3 + (U32_countbits((flags_1 & (low_mask_0(6U)))));
        if(((flags_1 >> 6U) & 1U) != 0U)
        {
            _S377 = index_8 < nexc_3;
        }
        else
        {
            _S377 = false;
        }
        if(_S377)
        {
            uint bitpos_16 = index_8 * eb_3;
            (*v_3)[6U] = ((*v_3)[6U]) | ((((load32_0(excStart_1 + (bitpos_16 >> int(3)))) >> (bitpos_16 & 7U)) & (low_mask_0(eb_3))) << b_4);
        }
        uint index_9 = rank_3 + (U32_countbits((flags_1 & (low_mask_0(7U)))));
        if(((flags_1 >> 7U) & 1U) != 0U)
        {
            _S377 = index_9 < nexc_3;
        }
        else
        {
            _S377 = false;
        }
        if(_S377)
        {
            uint bitpos_17 = index_9 * eb_3;
            (*v_3)[7U] = ((*v_3)[7U]) | ((((load32_0(excStart_1 + (bitpos_17 >> int(3)))) >> (bitpos_17 & 7U)) & (low_mask_0(eb_3))) << b_4);
        }
    }
    return;
}

static __device__ uint unzigzag_0(uint v_4)
{
    return ((v_4 >> int(1)) ^ (0U - (v_4 & 1U))) & (low_mask_0(16U));
}

static __device__ void block_planar_0(uint t_6, uint h_0, FixedArray<uint, 8>  * v_5)
{
    uint _S378 = (*v_5)[1U] + (*v_5)[0U];
    (*v_5)[1U] = _S378;
    uint _S379 = (*v_5)[2U] + _S378;
    (*v_5)[2U] = _S379;
    uint _S380 = (*v_5)[3U] + _S379;
    (*v_5)[3U] = _S380;
    uint _S381 = (*v_5)[4U] + _S380;
    (*v_5)[4U] = _S381;
    uint _S382 = (*v_5)[5U] + _S381;
    (*v_5)[5U] = _S382;
    uint _S383 = (*v_5)[6U] + _S382;
    (*v_5)[6U] = _S383;
    (*v_5)[7U] = (*v_5)[7U] + _S383;
    if(h_0 == 16U)
    {
        uint _S384 = (__shfl_xor_sync(0xffffffffu, ((*v_5)[7U]), (16U)));
        if(t_6 >= 16U)
        {
            (*v_5)[0U] = (*v_5)[0U] + _S384;
            (*v_5)[1U] = (*v_5)[1U] + _S384;
            (*v_5)[2U] = (*v_5)[2U] + _S384;
            (*v_5)[3U] = (*v_5)[3U] + _S384;
            (*v_5)[4U] = (*v_5)[4U] + _S384;
            (*v_5)[5U] = (*v_5)[5U] + _S384;
            (*v_5)[6U] = (*v_5)[6U] + _S384;
            (*v_5)[7U] = (*v_5)[7U] + _S384;
        }
        uint _S385 = t_6 & 15U;
        uint u_0 = (__shfl_up_sync(0xffffffffu, ((*v_5)[0U]), (1U)));
        bool _S386 = _S385 >= 1U;
        if(_S386)
        {
            (*v_5)[0U] = (*v_5)[0U] + u_0;
        }
        uint u_1 = (__shfl_up_sync(0xffffffffu, ((*v_5)[1U]), (1U)));
        if(_S386)
        {
            (*v_5)[1U] = (*v_5)[1U] + u_1;
        }
        uint u_2 = (__shfl_up_sync(0xffffffffu, ((*v_5)[2U]), (1U)));
        if(_S386)
        {
            (*v_5)[2U] = (*v_5)[2U] + u_2;
        }
        uint u_3 = (__shfl_up_sync(0xffffffffu, ((*v_5)[3U]), (1U)));
        if(_S386)
        {
            (*v_5)[3U] = (*v_5)[3U] + u_3;
        }
        uint u_4 = (__shfl_up_sync(0xffffffffu, ((*v_5)[4U]), (1U)));
        if(_S386)
        {
            (*v_5)[4U] = (*v_5)[4U] + u_4;
        }
        uint u_5 = (__shfl_up_sync(0xffffffffu, ((*v_5)[5U]), (1U)));
        if(_S386)
        {
            (*v_5)[5U] = (*v_5)[5U] + u_5;
        }
        uint u_6 = (__shfl_up_sync(0xffffffffu, ((*v_5)[6U]), (1U)));
        if(_S386)
        {
            (*v_5)[6U] = (*v_5)[6U] + u_6;
        }
        uint u_7 = (__shfl_up_sync(0xffffffffu, ((*v_5)[7U]), (1U)));
        if(_S386)
        {
            (*v_5)[7U] = (*v_5)[7U] + u_7;
        }
        uint u_8 = (__shfl_up_sync(0xffffffffu, ((*v_5)[0U]), (2U)));
        bool _S387 = _S385 >= 2U;
        if(_S387)
        {
            (*v_5)[0U] = (*v_5)[0U] + u_8;
        }
        uint u_9 = (__shfl_up_sync(0xffffffffu, ((*v_5)[1U]), (2U)));
        if(_S387)
        {
            (*v_5)[1U] = (*v_5)[1U] + u_9;
        }
        uint u_10 = (__shfl_up_sync(0xffffffffu, ((*v_5)[2U]), (2U)));
        if(_S387)
        {
            (*v_5)[2U] = (*v_5)[2U] + u_10;
        }
        uint u_11 = (__shfl_up_sync(0xffffffffu, ((*v_5)[3U]), (2U)));
        if(_S387)
        {
            (*v_5)[3U] = (*v_5)[3U] + u_11;
        }
        uint u_12 = (__shfl_up_sync(0xffffffffu, ((*v_5)[4U]), (2U)));
        if(_S387)
        {
            (*v_5)[4U] = (*v_5)[4U] + u_12;
        }
        uint u_13 = (__shfl_up_sync(0xffffffffu, ((*v_5)[5U]), (2U)));
        if(_S387)
        {
            (*v_5)[5U] = (*v_5)[5U] + u_13;
        }
        uint u_14 = (__shfl_up_sync(0xffffffffu, ((*v_5)[6U]), (2U)));
        if(_S387)
        {
            (*v_5)[6U] = (*v_5)[6U] + u_14;
        }
        uint u_15 = (__shfl_up_sync(0xffffffffu, ((*v_5)[7U]), (2U)));
        if(_S387)
        {
            (*v_5)[7U] = (*v_5)[7U] + u_15;
        }
        uint u_16 = (__shfl_up_sync(0xffffffffu, ((*v_5)[0U]), (4U)));
        bool _S388 = _S385 >= 4U;
        if(_S388)
        {
            (*v_5)[0U] = (*v_5)[0U] + u_16;
        }
        uint u_17 = (__shfl_up_sync(0xffffffffu, ((*v_5)[1U]), (4U)));
        if(_S388)
        {
            (*v_5)[1U] = (*v_5)[1U] + u_17;
        }
        uint u_18 = (__shfl_up_sync(0xffffffffu, ((*v_5)[2U]), (4U)));
        if(_S388)
        {
            (*v_5)[2U] = (*v_5)[2U] + u_18;
        }
        uint u_19 = (__shfl_up_sync(0xffffffffu, ((*v_5)[3U]), (4U)));
        if(_S388)
        {
            (*v_5)[3U] = (*v_5)[3U] + u_19;
        }
        uint u_20 = (__shfl_up_sync(0xffffffffu, ((*v_5)[4U]), (4U)));
        if(_S388)
        {
            (*v_5)[4U] = (*v_5)[4U] + u_20;
        }
        uint u_21 = (__shfl_up_sync(0xffffffffu, ((*v_5)[5U]), (4U)));
        if(_S388)
        {
            (*v_5)[5U] = (*v_5)[5U] + u_21;
        }
        uint u_22 = (__shfl_up_sync(0xffffffffu, ((*v_5)[6U]), (4U)));
        if(_S388)
        {
            (*v_5)[6U] = (*v_5)[6U] + u_22;
        }
        uint u_23 = (__shfl_up_sync(0xffffffffu, ((*v_5)[7U]), (4U)));
        if(_S388)
        {
            (*v_5)[7U] = (*v_5)[7U] + u_23;
        }
        uint u_24 = (__shfl_up_sync(0xffffffffu, ((*v_5)[0U]), (8U)));
        bool _S389 = _S385 >= 8U;
        if(_S389)
        {
            (*v_5)[0U] = (*v_5)[0U] + u_24;
        }
        uint u_25 = (__shfl_up_sync(0xffffffffu, ((*v_5)[1U]), (8U)));
        if(_S389)
        {
            (*v_5)[1U] = (*v_5)[1U] + u_25;
        }
        uint u_26 = (__shfl_up_sync(0xffffffffu, ((*v_5)[2U]), (8U)));
        if(_S389)
        {
            (*v_5)[2U] = (*v_5)[2U] + u_26;
        }
        uint u_27 = (__shfl_up_sync(0xffffffffu, ((*v_5)[3U]), (8U)));
        if(_S389)
        {
            (*v_5)[3U] = (*v_5)[3U] + u_27;
        }
        uint u_28 = (__shfl_up_sync(0xffffffffu, ((*v_5)[4U]), (8U)));
        if(_S389)
        {
            (*v_5)[4U] = (*v_5)[4U] + u_28;
        }
        uint u_29 = (__shfl_up_sync(0xffffffffu, ((*v_5)[5U]), (8U)));
        if(_S389)
        {
            (*v_5)[5U] = (*v_5)[5U] + u_29;
        }
        uint u_30 = (__shfl_up_sync(0xffffffffu, ((*v_5)[6U]), (8U)));
        if(_S389)
        {
            (*v_5)[6U] = (*v_5)[6U] + u_30;
        }
        uint u_31 = (__shfl_up_sync(0xffffffffu, ((*v_5)[7U]), (8U)));
        if(_S389)
        {
            (*v_5)[7U] = (*v_5)[7U] + u_31;
        }
        return;
    }
    uint total_17 = (*v_5)[7U];
    uint d_0 = h_0;
    uint inclusive_0 = (*v_5)[7U];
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
        if(t_6 >= d_0)
        {
            inclusive_0 = inclusive_0 + u_32;
        }
        d_0 = d_0 * 2U;
    }
    uint _S390 = inclusive_0 - total_17;
    (*v_5)[0U] = (*v_5)[0U] + _S390;
    (*v_5)[1U] = (*v_5)[1U] + _S390;
    (*v_5)[2U] = (*v_5)[2U] + _S390;
    (*v_5)[3U] = (*v_5)[3U] + _S390;
    (*v_5)[4U] = (*v_5)[4U] + _S390;
    (*v_5)[5U] = (*v_5)[5U] + _S390;
    (*v_5)[6U] = (*v_5)[6U] + _S390;
    (*v_5)[7U] = (*v_5)[7U] + _S390;
    uint _S391 = t_6 % h_0;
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
        uint u_33 = (__shfl_up_sync(0xffffffffu, ((*v_5)[0U]), (d_0)));
        bool _S392 = _S391 >= d_0;
        if(_S392)
        {
            (*v_5)[0U] = (*v_5)[0U] + u_33;
        }
        uint u_34 = (__shfl_up_sync(0xffffffffu, ((*v_5)[1U]), (d_0)));
        if(_S392)
        {
            (*v_5)[1U] = (*v_5)[1U] + u_34;
        }
        uint u_35 = (__shfl_up_sync(0xffffffffu, ((*v_5)[2U]), (d_0)));
        if(_S392)
        {
            (*v_5)[2U] = (*v_5)[2U] + u_35;
        }
        uint u_36 = (__shfl_up_sync(0xffffffffu, ((*v_5)[3U]), (d_0)));
        if(_S392)
        {
            (*v_5)[3U] = (*v_5)[3U] + u_36;
        }
        uint u_37 = (__shfl_up_sync(0xffffffffu, ((*v_5)[4U]), (d_0)));
        if(_S392)
        {
            (*v_5)[4U] = (*v_5)[4U] + u_37;
        }
        uint u_38 = (__shfl_up_sync(0xffffffffu, ((*v_5)[5U]), (d_0)));
        if(_S392)
        {
            (*v_5)[5U] = (*v_5)[5U] + u_38;
        }
        uint u_39 = (__shfl_up_sync(0xffffffffu, ((*v_5)[6U]), (d_0)));
        if(_S392)
        {
            (*v_5)[6U] = (*v_5)[6U] + u_39;
        }
        uint u_40 = (__shfl_up_sync(0xffffffffu, ((*v_5)[7U]), (d_0)));
        if(_S392)
        {
            (*v_5)[7U] = (*v_5)[7U] + u_40;
        }
        d_0 = d_0 * 2U;
    }
    return;
}

static __device__ void store_block_row_0(uint elt_3, uint n_16, FixedArray<uint, 8>  * v_6)
{
    bool _S393;
    if(n_16 == 8U)
    {
        _S393 = aligned_run_0(elt_3);
    }
    else
    {
        _S393 = false;
    }
    if(_S393)
    {
        store_run_0(elt_3, v_6);
        return;
    }
    if(0U < n_16)
    {
        *(&(globalParams_0->output_0)[elt_3]) = ushort((*v_6)[0U]);
    }
    if(1U < n_16)
    {
        *(&(globalParams_0->output_0)[elt_3 + 1U]) = ushort((*v_6)[1U]);
    }
    if(2U < n_16)
    {
        *(&(globalParams_0->output_0)[elt_3 + 2U]) = ushort((*v_6)[2U]);
    }
    if(3U < n_16)
    {
        *(&(globalParams_0->output_0)[elt_3 + 3U]) = ushort((*v_6)[3U]);
    }
    if(4U < n_16)
    {
        *(&(globalParams_0->output_0)[elt_3 + 4U]) = ushort((*v_6)[4U]);
    }
    if(5U < n_16)
    {
        *(&(globalParams_0->output_0)[elt_3 + 5U]) = ushort((*v_6)[5U]);
    }
    if(6U < n_16)
    {
        *(&(globalParams_0->output_0)[elt_3 + 6U]) = ushort((*v_6)[6U]);
    }
    if(7U < n_16)
    {
        *(&(globalParams_0->output_0)[elt_3 + 7U]) = ushort((*v_6)[7U]);
    }
    return;
}

static __device__ void decode_strip_0(uint index_10, uint t_7, uint _S394)
{
    uint _S395 = 0U;
    uint _S396;
    strip_task_0 _S397 = slang_ldg_3((&(globalParams_0->strips_0)[index_10]));
    bool _S398 = (_S397.blockCount_1) == 0U;
    uint _S399 = __ballot_sync(_S394, _S398);
    if(_S398)
    {
        return;
    }
    else
    {
        uint _S400 = __ballot_sync(_S394, true);
        _S395 = _S400;
    }
    uint _S401 = 256U / _S397.height_0;
    uint _S402 = t_7 % _S397.height_0;
    uint _S403 = t_7 / _S397.height_0;
    uint _S404 = _S403 * 8U;
    bool bad_6 = false;
    uint k_3 = 0U;
    uint _S405;
    _S405 = _S395;
    uint carry_1 = 0U;
    for(;;)
    {
        uint _S406 = 0U;
        bool _S407 = k_3 < (_S397.blockCount_1);
        uint _S408 = __ballot_sync(_S405, _S407);
        if(_S407)
        {
            uint _S409 = __ballot_sync(_S405, true);
            _S406 = _S409;
        }
        else
        {
            uint _S410 = __ballot_sync(_S405, false);
            uint _S411 = __ballot_sync(_S405, false);
            uint _S412 = __ballot_sync(_S395, true);
            _S396 = _S412;
            break;
        }
        block_ref_0 * _S413 = (&(globalParams_0->bandBlocks_0)[_S397.firstBlock_1 + k_3]);
        block_ref_0 ref_1 = *_S413;
        FixedArray<uint, 8>  v_7;
        bool _S414 = ((*_S413).rest_0) == 4294967295U;
        uint _S415 = __ballot_sync(_S406, _S414);
        uint _S416;
        if(_S414)
        {
            v_7[0U] = 0U;
            v_7[1U] = 0U;
            v_7[2U] = 0U;
            v_7[3U] = 0U;
            v_7[4U] = 0U;
            v_7[5U] = 0U;
            v_7[6U] = 0U;
            v_7[7U] = 0U;
            uint _S417 = __ballot_sync(_S415, false);
            uint _S418 = __ballot_sync(_S415, false);
            uint _S419 = __ballot_sync(_S415, true);
            uint _S420 = __ballot_sync(_S406, true);
            _S416 = _S420;
        }
        else
        {
            uint _S421 = _S406 & (~_S415);
            block_lane_0(ref_1.hdr_0, ref_1.rest_0, t_7, &v_7, &bad_6);
            v_7[0U] = unzigzag_0(v_7[0U]);
            v_7[1U] = unzigzag_0(v_7[1U]);
            v_7[2U] = unzigzag_0(v_7[2U]);
            v_7[3U] = unzigzag_0(v_7[3U]);
            v_7[4U] = unzigzag_0(v_7[4U]);
            v_7[5U] = unzigzag_0(v_7[5U]);
            v_7[6U] = unzigzag_0(v_7[6U]);
            v_7[7U] = unzigzag_0(v_7[7U]);
            uint _S422 = __ballot_sync(_S421, false);
            uint _S423 = __ballot_sync(_S421, false);
            uint _S424 = __ballot_sync(_S421, true);
            uint _S425 = __ballot_sync(_S406, true);
            _S416 = _S425;
        }
        block_planar_0(t_7, _S397.height_0, &v_7);
        v_7[0U] = v_7[0U] + carry_1;
        v_7[1U] = v_7[1U] + carry_1;
        v_7[2U] = v_7[2U] + carry_1;
        v_7[3U] = v_7[3U] + carry_1;
        v_7[4U] = v_7[4U] + carry_1;
        v_7[5U] = v_7[5U] + carry_1;
        v_7[6U] = v_7[6U] + carry_1;
        v_7[7U] = v_7[7U] + carry_1;
        uint _S426 = __ballot_sync(_S416, false);
        uint _S427 = __ballot_sync(_S416, false);
        uint _S428 = __ballot_sync(_S416, true);
        uint _S429 = (__shfl_sync(0xffffffffu, (v_7[7U]), (_S402 + 32U - _S397.height_0)));
        uint x0_0 = k_3 * _S401;
        uint _S430 = (U32_min((_S401), (_S397.columns_0 - x0_0)));
        bool _S431 = _S404 < _S430;
        uint _S432 = __ballot_sync(_S428, _S431);
        if(_S431)
        {
            uint _S433 = _S397.outBase_1 + _S402 * _S397.width_0 + x0_0 + _S404;
            uint _S434 = (U32_min((8U), (_S430 - _S404)));
            FixedArray<uint, 8>  _S435 = v_7;
            store_block_row_0(_S433, _S434, &_S435);
            uint _S436 = __ballot_sync(_S428, true);
        }
        else
        {
            uint _S437 = __ballot_sync(_S428, true);
        }
        uint _S438 = __ballot_sync(_S405, true);
        k_3 = k_3 + 1U;
        _S405 = _S438;
        carry_1 = _S429;
    }
    bool _S439 = WaveActiveAnyTrue_0(bad_6, _S396);
    uint _S440 = __ballot_sync(_S396, _S439);
    bool _S441;
    if(_S439)
    {
        _S441 = t_7 == 0U;
    }
    else
    {
        _S441 = false;
    }
    if(_S441)
    {
        report_0(1U, _S397.frame_1);
    }
    return;
}

extern "C" __global__ void decode_strips()
{
    uint _S442 = __ballot_sync(4294967295U, true);
    uint _S443 = threadIdx.x;
    decode_strip_0(blockIdx.x * 4U + _S443 / 32U, _S443 % 32U, _S442);
    return;
}

static __device__ raw_copy_0 slang_ldg_4(raw_copy_0 * ptr_4)
{
    uint _S444 = __ldg(&ptr_4->source_0);
    uint _S445 = __ldg(&ptr_4->destination_0);
    uint _S446 = __ldg(&ptr_4->count_2);
    raw_copy_0 _S447 = { _S444, _S445, _S446 };
    return _S447;
}

extern "C" __global__ void copy_raw()
{
    raw_copy_0 _S448 = slang_ldg_4((&(globalParams_0->rawCopies_0)[blockIdx.x]));
    uint i_2 = threadIdx.x;
    for(;;)
    {
        if(i_2 < (_S448.count_2))
        {
        }
        else
        {
            break;
        }
        ushort * _S449 = (&(globalParams_0->output_0)[_S448.destination_0 + i_2]);
        ushort _S450 = __ldg((&(globalParams_0->rawValues_0)[_S448.source_0 + i_2]));
        *_S449 = _S450;
        i_2 = i_2 + 128U;
    }
    return;
}

