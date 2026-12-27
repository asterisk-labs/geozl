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

struct GlobalParams_0
{
    ByteAddressBuffer payload_0;
    RWStructuredBuffer<ushort> output_0;
    RWByteAddressBuffer outputBytes_0;
    StructuredBuffer<block_task_0> blocks_0;
};

extern "C" { __constant__ GlobalParams_0 SLANG_globalParams; }
#define globalParams_0 (&SLANG_globalParams)
static __device__ uint WaveGetActiveMask_0(uint _S1)
{
    return _S1;
}

static __device__ uint WaveActiveBitOr_0(uint expr_0, uint _S2)
{
    uint _S3 = (_waveOr((make_uint4 (WaveGetActiveMask_0(_S2), 0U, 0U, 0U)).x, (expr_0)));
    return _S3;
}

static __device__ uint WaveReadLaneAt_0(uint value_0, int lane_0, uint _S4)
{
    uint _S5 = (__shfl_sync((WaveGetActiveMask_0(_S4)), (value_0), (lane_0)));
    return _S5;
}

static __device__ block_task_0 slang_ldg_0(block_task_0 * ptr_0)
{
    uint _S6 = __ldg(&ptr_0->payOff_0);
    uint _S7 = __ldg(&ptr_0->outBase_0);
    uint _S8 = __ldg(&ptr_0->count_0);
    uint _S9 = __ldg(&ptr_0->pad_0);
    block_task_0 _S10 = { _S6, _S7, _S8, _S9 };
    return _S10;
}

static __device__ uint load8_0(uint a_0)
{
    uint _S11 = (globalParams_0->payload_0).Load<uint >(uint(int(a_0 & 4294967292U)));
    return (_S11 >> ((a_0 & 3U) * 8U)) & 255U;
}

static __device__ uint load32_0(uint a_1)
{
    uint shift_0 = (a_1 & 3U) * 8U;
    uint _S12 = a_1 & 4294967292U;
    uint _S13 = (globalParams_0->payload_0).Load<uint >(uint(int(_S12)));
    if(shift_0 == 0U)
    {
        return _S13;
    }
    uint _S14 = (globalParams_0->payload_0).Load<uint >(uint(int(_S12 + 4U)));
    return (_S13 >> shift_0) | (_S14 << (32U - shift_0));
}

static __device__ uint low_mask_0(uint b_0)
{
    uint _S15;
    if(b_0 >= 32U)
    {
        _S15 = 4294967295U;
    }
    else
    {
        _S15 = (1U << b_0) - 1U;
    }
    return _S15;
}

static __device__ void load128_0(uint a_2, FixedArray<uint, 4>  * w_0)
{
    uint base_0 = a_2 & 4294967292U;
    uint shift_1 = (a_2 & 3U) * 8U;
    ByteAddressBuffer _S16 = globalParams_0->payload_0;
    uint _S17 = (globalParams_0->payload_0).Load<uint >(base_0);
    uint _S18 = (_S16).Load<uint >(base_0 + 4U);
    uint _S19 = (_S16).Load<uint >(base_0 + 8U);
    uint _S20 = (_S16).Load<uint >(base_0 + 12U);
    uint _S21 = (globalParams_0->payload_0).Load<uint >(uint(int(base_0 + 16U)));
    if(shift_1 == 0U)
    {
        (*w_0)[int(0)] = _S17;
        (*w_0)[int(1)] = _S18;
        (*w_0)[int(2)] = _S19;
        (*w_0)[int(3)] = _S20;
        return;
    }
    uint _S22 = 32U - shift_1;
    (*w_0)[int(0)] = (_S17 >> shift_1) | (_S18 << _S22);
    (*w_0)[int(1)] = (_S18 >> shift_1) | (_S19 << _S22);
    (*w_0)[int(2)] = (_S19 >> shift_1) | (_S20 << _S22);
    (*w_0)[int(3)] = (_S20 >> shift_1) | (_S21 << _S22);
    return;
}

static __device__ uint body_word_0(FixedArray<uint, 8>  * row_0, uint c_0)
{
    return (((*row_0)[c_0 >> int(1)]) >> ((c_0 & 1U) * 16U)) & 65535U;
}

static __device__ void pfor_lane_0(uint base_1, uint t_0, FixedArray<uint, 8>  * v_0, uint _S23)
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
    uint _S24 = __ballot_sync(_S23, false);
    uint _S25 = __ballot_sync(_S23, false);
    uint _S26 = __ballot_sync(_S23, true);
    uint _S27 = base_1 + 2U;
    bool _S28 = nexc_0 != 0U;
    uint _S29 = __ballot_sync(_S26, _S28);
    uint body_0;
    uint eb_0;
    uint excStart_0;
    uint rank_0;
    uint off_0;
    if(_S28)
    {
        uint ebMode_0 = load8_0(_S27);
        uint eb_1 = ebMode_0 & 127U;
        uint posStart_0 = base_1 + 3U;
        bool _S30 = (ebMode_0 >> int(7)) == 0U;
        uint _S31 = __ballot_sync(_S29, _S30);
        if(_S30)
        {
            bool _S32 = t_0 < 8U;
            uint _S33 = __ballot_sync(_S31, _S32);
            if(_S32)
            {
                uint _S34 = load32_0(posStart_0 + t_0 * 4U);
                uint _S35 = __ballot_sync(_S31, true);
                body_0 = _S34;
                eb_0 = _S35;
            }
            else
            {
                uint _S36 = __ballot_sync(_S31, true);
                body_0 = 0U;
                eb_0 = _S36;
            }
            uint _S37 = WaveReadLaneAt_0(body_0, int(0), eb_0);
            bitmap_0[0U] = _S37;
            uint _S38 = WaveReadLaneAt_0(body_0, int(1), eb_0);
            bitmap_0[1U] = _S38;
            uint _S39 = WaveReadLaneAt_0(body_0, int(2), eb_0);
            bitmap_0[2U] = _S39;
            uint _S40 = WaveReadLaneAt_0(body_0, int(3), eb_0);
            bitmap_0[3U] = _S40;
            uint _S41 = WaveReadLaneAt_0(body_0, int(4), eb_0);
            bitmap_0[4U] = _S41;
            uint _S42 = WaveReadLaneAt_0(body_0, int(5), eb_0);
            bitmap_0[5U] = _S42;
            uint _S43 = WaveReadLaneAt_0(body_0, int(6), eb_0);
            bitmap_0[6U] = _S43;
            uint _S44 = WaveReadLaneAt_0(body_0, int(7), eb_0);
            bitmap_0[7U] = _S44;
            body_0 = posStart_0 + 32U;
        }
        else
        {
            uint _S45 = _S29 & (~_S31);
            uint _S46 = (nexc_0 + 32U - 1U) / 32U;
            body_0 = 0U;
            eb_0 = _S45;
            for(;;)
            {
                uint _S47 = 0U;
                bool _S48 = body_0 < _S46;
                uint _S49 = __ballot_sync(eb_0, _S48);
                if(_S48)
                {
                    uint _S50 = __ballot_sync(eb_0, true);
                    _S47 = _S50;
                }
                else
                {
                    break;
                }
                uint i_0 = body_0 * 32U + t_0;
                bool _S51 = i_0 < nexc_0;
                uint _S52 = __ballot_sync(_S47, _S51);
                if(_S51)
                {
                    uint _S53 = load8_0(posStart_0 + i_0);
                    uint _S54 = __ballot_sync(_S47, true);
                    excStart_0 = _S53;
                    rank_0 = _S54;
                }
                else
                {
                    uint _S55 = __ballot_sync(_S47, true);
                    excStart_0 = 65535U;
                    rank_0 = _S55;
                }
                uint _S56 = excStart_0 >> int(5);
                bool _S57 = _S56 == 0U;
                uint _S58 = __ballot_sync(rank_0, _S57);
                uint _S59;
                if(_S57)
                {
                    uint _S60 = 1U << (excStart_0 & 31U);
                    uint _S61 = __ballot_sync(rank_0, true);
                    off_0 = _S60;
                    _S59 = _S61;
                }
                else
                {
                    uint _S62 = __ballot_sync(rank_0, true);
                    off_0 = 0U;
                    _S59 = _S62;
                }
                uint _S63 = WaveActiveBitOr_0(off_0, _S59);
                bitmap_0[0U] = (bitmap_0[0U]) | _S63;
                bool _S64 = _S56 == 1U;
                uint _S65 = __ballot_sync(_S59, _S64);
                uint _S66;
                uint _S67;
                if(_S64)
                {
                    uint _S68 = 1U << (excStart_0 & 31U);
                    uint _S69 = __ballot_sync(_S59, true);
                    _S66 = _S68;
                    _S67 = _S69;
                }
                else
                {
                    uint _S70 = __ballot_sync(_S59, true);
                    _S66 = 0U;
                    _S67 = _S70;
                }
                uint _S71 = WaveActiveBitOr_0(_S66, _S67);
                bitmap_0[1U] = (bitmap_0[1U]) | _S71;
                bool _S72 = _S56 == 2U;
                uint _S73 = __ballot_sync(_S67, _S72);
                uint _S74;
                uint _S75;
                if(_S72)
                {
                    uint _S76 = 1U << (excStart_0 & 31U);
                    uint _S77 = __ballot_sync(_S67, true);
                    _S74 = _S76;
                    _S75 = _S77;
                }
                else
                {
                    uint _S78 = __ballot_sync(_S67, true);
                    _S74 = 0U;
                    _S75 = _S78;
                }
                uint _S79 = WaveActiveBitOr_0(_S74, _S75);
                bitmap_0[2U] = (bitmap_0[2U]) | _S79;
                bool _S80 = _S56 == 3U;
                uint _S81 = __ballot_sync(_S75, _S80);
                uint _S82;
                uint _S83;
                if(_S80)
                {
                    uint _S84 = 1U << (excStart_0 & 31U);
                    uint _S85 = __ballot_sync(_S75, true);
                    _S82 = _S84;
                    _S83 = _S85;
                }
                else
                {
                    uint _S86 = __ballot_sync(_S75, true);
                    _S82 = 0U;
                    _S83 = _S86;
                }
                uint _S87 = WaveActiveBitOr_0(_S82, _S83);
                bitmap_0[3U] = (bitmap_0[3U]) | _S87;
                bool _S88 = _S56 == 4U;
                uint _S89 = __ballot_sync(_S83, _S88);
                uint _S90;
                uint _S91;
                if(_S88)
                {
                    uint _S92 = 1U << (excStart_0 & 31U);
                    uint _S93 = __ballot_sync(_S83, true);
                    _S90 = _S92;
                    _S91 = _S93;
                }
                else
                {
                    uint _S94 = __ballot_sync(_S83, true);
                    _S90 = 0U;
                    _S91 = _S94;
                }
                uint _S95 = WaveActiveBitOr_0(_S90, _S91);
                bitmap_0[4U] = (bitmap_0[4U]) | _S95;
                bool _S96 = _S56 == 5U;
                uint _S97 = __ballot_sync(_S91, _S96);
                uint _S98;
                uint _S99;
                if(_S96)
                {
                    uint _S100 = 1U << (excStart_0 & 31U);
                    uint _S101 = __ballot_sync(_S91, true);
                    _S98 = _S100;
                    _S99 = _S101;
                }
                else
                {
                    uint _S102 = __ballot_sync(_S91, true);
                    _S98 = 0U;
                    _S99 = _S102;
                }
                uint _S103 = WaveActiveBitOr_0(_S98, _S99);
                bitmap_0[5U] = (bitmap_0[5U]) | _S103;
                bool _S104 = _S56 == 6U;
                uint _S105 = __ballot_sync(_S99, _S104);
                uint _S106;
                uint _S107;
                if(_S104)
                {
                    uint _S108 = 1U << (excStart_0 & 31U);
                    uint _S109 = __ballot_sync(_S99, true);
                    _S106 = _S108;
                    _S107 = _S109;
                }
                else
                {
                    uint _S110 = __ballot_sync(_S99, true);
                    _S106 = 0U;
                    _S107 = _S110;
                }
                uint _S111 = WaveActiveBitOr_0(_S106, _S107);
                bitmap_0[6U] = (bitmap_0[6U]) | _S111;
                bool _S112 = _S56 == 7U;
                uint _S113 = __ballot_sync(_S107, _S112);
                uint _S114;
                uint _S115;
                if(_S112)
                {
                    uint _S116 = 1U << (excStart_0 & 31U);
                    uint _S117 = __ballot_sync(_S107, true);
                    _S114 = _S116;
                    _S115 = _S117;
                }
                else
                {
                    uint _S118 = __ballot_sync(_S107, true);
                    _S114 = 0U;
                    _S115 = _S118;
                }
                uint _S119 = WaveActiveBitOr_0(_S114, _S115);
                bitmap_0[7U] = (bitmap_0[7U]) | _S119;
                uint _S120 = __ballot_sync(_S115, false);
                uint _S121 = __ballot_sync(_S115, false);
                uint _S122 = __ballot_sync(rank_0, true);
                uint _S123 = __ballot_sync(eb_0, true);
                body_0 = body_0 + 1U;
                eb_0 = _S123;
            }
            body_0 = posStart_0 + nexc_0;
        }
        uint _S124 = body_0;
        body_0 = body_0 + ((nexc_0 * eb_1 + 7U) >> int(3));
        eb_0 = eb_1;
        excStart_0 = _S124;
    }
    else
    {
        body_0 = _S27;
        eb_0 = 0U;
        excStart_0 = _S27;
    }
    uint i0_0 = t_0 * 8U;
    uint _S125 = t_0 >> int(2);
    uint _S126 = (t_0 & 3U) * 8U;
    uint _S127 = ((bitmap_0[_S125]) >> _S126) & 255U;
    if(0U < _S125)
    {
        rank_0 = (U32_countbits((bitmap_0[0U])));
    }
    else
    {
        rank_0 = 0U;
    }
    if(1U < _S125)
    {
        rank_0 = rank_0 + (U32_countbits((bitmap_0[1U])));
    }
    if(2U < _S125)
    {
        rank_0 = rank_0 + (U32_countbits((bitmap_0[2U])));
    }
    if(3U < _S125)
    {
        rank_0 = rank_0 + (U32_countbits((bitmap_0[3U])));
    }
    if(4U < _S125)
    {
        rank_0 = rank_0 + (U32_countbits((bitmap_0[4U])));
    }
    if(5U < _S125)
    {
        rank_0 = rank_0 + (U32_countbits((bitmap_0[5U])));
    }
    if(6U < _S125)
    {
        rank_0 = rank_0 + (U32_countbits((bitmap_0[6U])));
    }
    if(7U < _S125)
    {
        rank_0 = rank_0 + (U32_countbits((bitmap_0[7U])));
    }
    uint rank_1 = rank_0 + (U32_countbits(((bitmap_0[_S125]) & (low_mask_0(_S126)))));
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
    uint _S128 = low_mask_0(b_1);
    FixedArray<uint, 8>  _S129 = row_1;
    uint _S130 = body_word_0(&_S129, 0U);
    FixedArray<uint, 8>  _S131 = row_1;
    uint _S132 = body_word_0(&_S131, 8U);
    (*v_0)[0U] = ((_S130 | (_S132 << 16U)) >> off_0) & _S128;
    FixedArray<uint, 8>  _S133 = row_1;
    uint _S134 = body_word_0(&_S133, 1U);
    FixedArray<uint, 8>  _S135 = row_1;
    uint _S136 = body_word_0(&_S135, 9U);
    (*v_0)[1U] = ((_S134 | (_S136 << 16U)) >> off_0) & _S128;
    FixedArray<uint, 8>  _S137 = row_1;
    uint _S138 = body_word_0(&_S137, 2U);
    FixedArray<uint, 8>  _S139 = row_1;
    uint _S140 = body_word_0(&_S139, 10U);
    (*v_0)[2U] = ((_S138 | (_S140 << 16U)) >> off_0) & _S128;
    FixedArray<uint, 8>  _S141 = row_1;
    uint _S142 = body_word_0(&_S141, 3U);
    FixedArray<uint, 8>  _S143 = row_1;
    uint _S144 = body_word_0(&_S143, 11U);
    (*v_0)[3U] = ((_S142 | (_S144 << 16U)) >> off_0) & _S128;
    FixedArray<uint, 8>  _S145 = row_1;
    uint _S146 = body_word_0(&_S145, 4U);
    FixedArray<uint, 8>  _S147 = row_1;
    uint _S148 = body_word_0(&_S147, 12U);
    (*v_0)[4U] = ((_S146 | (_S148 << 16U)) >> off_0) & _S128;
    FixedArray<uint, 8>  _S149 = row_1;
    uint _S150 = body_word_0(&_S149, 5U);
    FixedArray<uint, 8>  _S151 = row_1;
    uint _S152 = body_word_0(&_S151, 13U);
    (*v_0)[5U] = ((_S150 | (_S152 << 16U)) >> off_0) & _S128;
    FixedArray<uint, 8>  _S153 = row_1;
    uint _S154 = body_word_0(&_S153, 6U);
    FixedArray<uint, 8>  _S155 = row_1;
    uint _S156 = body_word_0(&_S155, 14U);
    (*v_0)[6U] = ((_S154 | (_S156 << 16U)) >> off_0) & _S128;
    FixedArray<uint, 8>  _S157 = row_1;
    uint _S158 = body_word_0(&_S157, 7U);
    FixedArray<uint, 8>  _S159 = row_1;
    uint _S160 = body_word_0(&_S159, 15U);
    (*v_0)[7U] = ((_S158 | (_S160 << 16U)) >> off_0) & _S128;
    if(((_S127 >> 0U) & 1U) != 0U)
    {
        uint bitpos_1 = (rank_1 + (U32_countbits((_S127 & (low_mask_0(0U)))))) * eb_0;
        (*v_0)[0U] = ((*v_0)[0U]) | ((((load32_0(excStart_0 + (bitpos_1 >> int(3)))) >> (bitpos_1 & 7U)) & (low_mask_0(eb_0))) << b_1);
    }
    if(((_S127 >> 1U) & 1U) != 0U)
    {
        uint bitpos_2 = (rank_1 + (U32_countbits((_S127 & (low_mask_0(1U)))))) * eb_0;
        (*v_0)[1U] = ((*v_0)[1U]) | ((((load32_0(excStart_0 + (bitpos_2 >> int(3)))) >> (bitpos_2 & 7U)) & (low_mask_0(eb_0))) << b_1);
    }
    if(((_S127 >> 2U) & 1U) != 0U)
    {
        uint bitpos_3 = (rank_1 + (U32_countbits((_S127 & (low_mask_0(2U)))))) * eb_0;
        (*v_0)[2U] = ((*v_0)[2U]) | ((((load32_0(excStart_0 + (bitpos_3 >> int(3)))) >> (bitpos_3 & 7U)) & (low_mask_0(eb_0))) << b_1);
    }
    if(((_S127 >> 3U) & 1U) != 0U)
    {
        uint bitpos_4 = (rank_1 + (U32_countbits((_S127 & (low_mask_0(3U)))))) * eb_0;
        (*v_0)[3U] = ((*v_0)[3U]) | ((((load32_0(excStart_0 + (bitpos_4 >> int(3)))) >> (bitpos_4 & 7U)) & (low_mask_0(eb_0))) << b_1);
    }
    if(((_S127 >> 4U) & 1U) != 0U)
    {
        uint bitpos_5 = (rank_1 + (U32_countbits((_S127 & (low_mask_0(4U)))))) * eb_0;
        (*v_0)[4U] = ((*v_0)[4U]) | ((((load32_0(excStart_0 + (bitpos_5 >> int(3)))) >> (bitpos_5 & 7U)) & (low_mask_0(eb_0))) << b_1);
    }
    if(((_S127 >> 5U) & 1U) != 0U)
    {
        uint bitpos_6 = (rank_1 + (U32_countbits((_S127 & (low_mask_0(5U)))))) * eb_0;
        (*v_0)[5U] = ((*v_0)[5U]) | ((((load32_0(excStart_0 + (bitpos_6 >> int(3)))) >> (bitpos_6 & 7U)) & (low_mask_0(eb_0))) << b_1);
    }
    if(((_S127 >> 6U) & 1U) != 0U)
    {
        uint bitpos_7 = (rank_1 + (U32_countbits((_S127 & (low_mask_0(6U)))))) * eb_0;
        (*v_0)[6U] = ((*v_0)[6U]) | ((((load32_0(excStart_0 + (bitpos_7 >> int(3)))) >> (bitpos_7 & 7U)) & (low_mask_0(eb_0))) << b_1);
    }
    if(((_S127 >> 7U) & 1U) != 0U)
    {
        uint bitpos_8 = (rank_1 + (U32_countbits((_S127 & (low_mask_0(7U)))))) * eb_0;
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
    uint _S161 = elt_1 * 2U;
    uint _S162 = (((*v_1)[int(2)]) & 65535U) | (((*v_1)[int(3)]) << int(16));
    uint _S163 = (((*v_1)[int(4)]) & 65535U) | (((*v_1)[int(5)]) << int(16));
    uint _S164 = (((*v_1)[int(6)]) & 65535U) | (((*v_1)[int(7)]) << int(16));
    RWByteAddressBuffer _S165 = globalParams_0->outputBytes_0;
    globalParams_0->outputBytes_0.Store(_S161,(((*v_1)[int(0)]) & 65535U) | (((*v_1)[int(1)]) << int(16)));
    _S165.Store(_S161 + 4U,_S162);
    _S165.Store(_S161 + 8U,_S163);
    _S165.Store(_S161 + 12U,_S164);
    return;
}

extern "C" __global__ void unpack_blocks()
{
    uint _S166 = __ballot_sync(4294967295U, true);
    uint _S167 = threadIdx.x;
    uint t_1 = _S167 % 32U;
    block_task_0 _S168 = slang_ldg_0((&(globalParams_0->blocks_0)[blockIdx.x * 4U + _S167 / 32U]));
    FixedArray<uint, 8>  v_2;
    pfor_lane_0(_S168.payOff_0, t_1, &v_2, _S166);
    uint i0_1 = t_1 * 8U;
    uint elt_2 = _S168.outBase_0 + i0_1;
    bool _S169 = (i0_1 + 8U) <= (_S168.count_0);
    uint _S170 = __ballot_sync(_S166, _S169);
    bool _S171;
    if(_S169)
    {
        _S171 = aligned_run_0(elt_2);
    }
    else
    {
        _S171 = false;
    }
    if(_S171)
    {
        FixedArray<uint, 8>  _S172 = v_2;
        store_run_0(elt_2, &_S172);
    }
    else
    {
        if(i0_1 < (_S168.count_0))
        {
            *(&(globalParams_0->output_0)[elt_2]) = ushort(v_2[0U]);
        }
        if((i0_1 + 1U) < (_S168.count_0))
        {
            *(&(globalParams_0->output_0)[elt_2 + 1U]) = ushort(v_2[1U]);
        }
        if((i0_1 + 2U) < (_S168.count_0))
        {
            *(&(globalParams_0->output_0)[elt_2 + 2U]) = ushort(v_2[2U]);
        }
        if((i0_1 + 3U) < (_S168.count_0))
        {
            *(&(globalParams_0->output_0)[elt_2 + 3U]) = ushort(v_2[3U]);
        }
        if((i0_1 + 4U) < (_S168.count_0))
        {
            *(&(globalParams_0->output_0)[elt_2 + 4U]) = ushort(v_2[4U]);
        }
        if((i0_1 + 5U) < (_S168.count_0))
        {
            *(&(globalParams_0->output_0)[elt_2 + 5U]) = ushort(v_2[5U]);
        }
        if((i0_1 + 6U) < (_S168.count_0))
        {
            *(&(globalParams_0->output_0)[elt_2 + 6U]) = ushort(v_2[6U]);
        }
        if((i0_1 + 7U) < (_S168.count_0))
        {
            *(&(globalParams_0->output_0)[elt_2 + 7U]) = ushort(v_2[7U]);
        }
    }
    return;
}

