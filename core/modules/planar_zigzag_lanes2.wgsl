// decode_symbols 0r 3r 4r 5r 6r 7w 9w
// unpack_lane_blocks 0r 7w 10r
// join_lanes 1w 7w 11r
// scan_planes 1w 12r
// scan_rows 1w 12r
// scan_columns 1w 12r
diagnostic(off, subgroup_uniformity);
enable subgroups;
struct GroupBase_std140_0
{
    @align(16) x_0 : u32,
};

@binding(0) @group(1) var<uniform> groupBase_0 : GroupBase_std140_0;
struct pivco_block_std430_0
{
    @align(4) nodeBase_0 : u32,
    @align(4) treeBase_0 : u32,
    @align(4) symbolBase_0 : u32,
    @align(4) outBase_0 : u32,
    @align(4) length_0 : u32,
    @align(4) nodeCount_0 : u32,
};

@binding(6) @group(0) var<storage, read> pivcoBlocks_0 : array<pivco_block_std430_0>;

struct tree_node_std430_0
{
    @align(4) links_0 : u32,
    @align(4) leaf_0 : u32,
};

@binding(4) @group(0) var<storage, read> trees_0 : array<tree_node_std430_0>;

struct node_bits_std430_0
{
    @align(4) offset_0 : u32,
    @align(4) count_0 : u32,
    @align(4) output_0 : u32,
};

@binding(5) @group(0) var<storage, read> nodes_0 : array<node_bits_std430_0>;

@binding(3) @group(0) var<storage, read> symbols_0 : array<u32>;

@binding(0) @group(0) var<storage, read> payload_0 : array<u32>;

@binding(7) @group(0) var<storage, read_write> lanes_word_0 : array<atomic<u32>>;

@binding(9) @group(0) var<storage, read_write> scratch_word_0 : array<atomic<u32>>;

struct lane_block_std430_0
{
    @align(4) payOff_0 : u32,
    @align(4) outBase_1 : u32,
};

@binding(10) @group(0) var<storage, read> laneBlocks_0 : array<lane_block_std430_0>;

struct join_task_std430_0
{
    @align(4) laneBase_0 : u32,
    @align(4) laneStride_0 : u32,
    @align(4) count_1 : u32,
    @align(4) outBase_2 : u32,
    @align(4) start_0 : u32,
};

@binding(11) @group(0) var<storage, read> joins_0 : array<join_task_std430_0>;

@binding(1) @group(0) var<storage, read_write> output_word_0 : array<atomic<u32>>;

struct plane_task_std430_0
{
    @align(4) outBase_3 : u32,
    @align(4) width_0 : u32,
    @align(4) rows_0 : u32,
    @align(4) firstColumn_0 : u32,
};

@binding(12) @group(0) var<storage, read> planes_0 : array<plane_task_std430_0>;

fn narrow_mask_0() -> u32
{
    return u32(65535);
}

fn firstbitlow_0( value_0 : u32) -> u32
{
    var _S1 : u32 = firstTrailingBit(value_0);
    return _S1;
}

var<workgroup> levelFirst_0 : array<u32, i32(13)>;

var<workgroup> levelEnd_0 : array<u32, i32(13)>;

var<workgroup> treeLinks_0 : array<u32, i32(511)>;

var<workgroup> treeLeaf_0 : array<u32, i32(511)>;

var<workgroup> nodeOffset_0 : array<u32, i32(511)>;

var<workgroup> nodeCount_1 : array<u32, i32(511)>;

var<workgroup> nodeOutput_0 : array<u32, i32(511)>;

fn symbol_at_0( symbolBase_1 : u32,  rank_0 : u32) -> u32
{
    var a_0 : u32 = symbolBase_1 + rank_0;
    var _S2 : u32 = symbols_0[(u32(i32((a_0 & (u32(4294967292))))))/4];
    return (((_S2 >> ((((a_0 & (u32(3)))) * u32(8))))) & (u32(255)));
}

var<workgroup> blockSymbols_0 : array<u32, i32(64)>;

var<workgroup> mergeSelect_0 : array<u32, i32(16)>;

fn is_split_0( node_0 : u32) -> bool
{
    return (nodeCount_1[node_0]) > u32(1024);
}

fn is_leaf_0( node_1 : u32) -> bool
{
    return (((treeLeaf_0[node_1]) & (u32(65536)))) != u32(0);
}

fn part_range_0( count_2 : u32,  wave_0 : u32) -> vec2<u32>
{
    var size_0 : u32 = ((count_2 + u32(4) - u32(1)) / u32(4) + u32(256) - u32(1)) / u32(256) * u32(256);
    var _S3 : u32 = min(wave_0 * size_0, count_2);
    return vec2<u32>(_S3, min(_S3 + size_0, count_2));
}

fn load32_0( a_1 : u32) -> u32
{
    var shift_0 : u32 = ((a_1 & (u32(3)))) * u32(8);
    var _S4 : u32 = (a_1 & (u32(4294967292)));
    var _S5 : u32 = payload_0[(u32(i32(_S4)))/4];
    if(shift_0 == u32(0))
    {
        return _S5;
    }
    var _S6 : u32 = payload_0[(u32(i32(_S4 + u32(4))))/4];
    return (((_S5 >> (shift_0))) | (((_S6 << ((u32(32) - shift_0))))));
}

fn low_mask_0( b_0 : u32) -> u32
{
    var _S7 : u32;
    if(b_0 >= u32(32))
    {
        _S7 = u32(4294967295);
    }
    else
    {
        _S7 = ((u32(1) << (b_0))) - u32(1);
    }
    return _S7;
}

fn range_ones_0( node_2 : u32,  begin_0 : u32,  end_0 : u32,  lane_0 : u32) -> u32
{
    var bit_0 : u32 = begin_0 + lane_0 * u32(32);
    var ones_0 : u32 = u32(0);
    loop
    {
        if(bit_0 < end_0)
        {
        }
        else
        {
            break;
        }
        var ones_1 : u32 = ones_0 + countOneBits(((load32_0(nodeOffset_0[node_2] + ((bit_0 >> (u32(3)))))) & ((low_mask_0(min(u32(32), end_0 - bit_0))))));
        bit_0 = bit_0 + u32(1024);
        ones_0 = ones_1;
    }
    var _S8 : u32 = subgroupAdd(ones_0);
    return _S8;
}

var<workgroup> partOnes_0 : array<u32, i32(256)>;

fn constant_leaf_0( leaf_1 : u32) -> bool
{
    var _S9 : bool;
    if(((leaf_1 & (u32(65536)))) != u32(0))
    {
        _S9 = ((((leaf_1 >> (u32(8)))) & (u32(255)))) == u32(0);
    }
    else
    {
        _S9 = false;
    }
    return _S9;
}

fn leaf_symbol_0( rank_1 : u32) -> u32
{
    return ((((blockSymbols_0[(rank_1 >> (u32(2)))]) >> ((((rank_1 & (u32(3)))) * u32(8))))) & (u32(255)));
}

fn funnel_0( lo_0 : u32,  hi_0 : u32,  sh_0 : u32) -> u32
{
    return (((lo_0 >> (sh_0))) | (((((hi_0 << ((u32(31) - sh_0)))) << (u32(1))))));
}

fn window_words_0( w0_0 : u32,  w1_0 : u32,  w2_0 : u32,  a_2 : u32) -> vec2<u32>
{
    var sh_1 : u32 = ((a_2 & (u32(3)))) * u32(8);
    return vec2<u32>(funnel_0(w0_0, w1_0, sh_1), funnel_0(w1_0, w2_0, sh_1));
}

struct wide_words_0
{
     low_0 : u32,
     high_0 : u32,
};

fn wide_words_x24init_0( low_1 : u32,  high_1 : u32) -> wide_words_0
{
    var _S10 : wide_words_0;
    _S10.low_0 = low_1;
    _S10.high_0 = high_1;
    return _S10;
}

struct uint64_t_0
{
     v_0 : wide_words_0,
};

fn uint64_t_x24init_0( n_0 : u32) -> uint64_t_0
{
    var _S11 : uint64_t_0;
    _S11.v_0 = wide_words_x24init_0(n_0, u32(0));
    return _S11;
}

fn wide_words_left_0( this_0 : wide_words_0,  n_1 : u32) -> wide_words_0
{
    var _S12 : wide_words_0;
    if(n_1 >= u32(32))
    {
        _S12 = wide_words_x24init_0(u32(0), ((this_0.low_0) << ((n_1 - u32(32)))));
    }
    else
    {
        if(n_1 == u32(0))
        {
            _S12 = this_0;
        }
        else
        {
            _S12 = wide_words_x24init_0(((this_0.low_0) << (n_1)), ((((this_0.high_0) << (n_1))) | ((((this_0.low_0) >> ((u32(32) - n_1)))))));
        }
    }
    return _S12;
}

fn uint64_t_x24init_1( v_1 : wide_words_0) -> uint64_t_0
{
    var _S13 : uint64_t_0;
    _S13.v_0 = v_1;
    return _S13;
}

fn x3Cx3C_0( a_3 : uint64_t_0,  n_2 : u32) -> uint64_t_0
{
    return uint64_t_x24init_1(wide_words_left_0(a_3.v_0, n_2));
}

fn x7C_0( a_4 : uint64_t_0,  b_1 : uint64_t_0) -> uint64_t_0
{
    return uint64_t_x24init_1(wide_words_x24init_0(((a_4.v_0.low_0) | ((b_1.v_0.low_0))), ((a_4.v_0.high_0) | ((b_1.v_0.high_0)))));
}

fn wide_words_right_0( this_1 : wide_words_0,  n_3 : u32,  sign_0 : u32) -> wide_words_0
{
    var _S14 : wide_words_0;
    if(n_3 > u32(32))
    {
        _S14 = wide_words_x24init_0(((((this_1.high_0) >> ((n_3 - u32(32))))) | (((sign_0 << ((u32(64) - n_3)))))), sign_0);
    }
    else
    {
        if(n_3 == u32(32))
        {
            _S14 = wide_words_x24init_0(this_1.high_0, sign_0);
        }
        else
        {
            if(n_3 == u32(0))
            {
                _S14 = this_1;
            }
            else
            {
                var _S15 : u32 = u32(32) - n_3;
                _S14 = wide_words_x24init_0(((((this_1.low_0) >> (n_3))) | ((((this_1.high_0) << (_S15))))), ((((this_1.high_0) >> (n_3))) | (((sign_0 << (_S15))))));
            }
        }
    }
    return _S14;
}

fn x3Ex3E_0( a_5 : uint64_t_0,  n_4 : u32) -> uint64_t_0
{
    return uint64_t_x24init_1(wide_words_right_0(a_5.v_0, n_4, u32(0)));
}

fn uint_x24init_0( n_5 : uint64_t_0) -> u32
{
    return n_5.v_0.low_0;
}

fn leaf_group_0( node_3 : u32,  leaf_2 : u32,  p0_0 : u32) -> vec2<u32>
{
    var flatDepth_0 : u32 = (((leaf_2 >> (u32(8)))) & (u32(255)));
    var first_0 : u32 = (leaf_2 & (u32(255)));
    if(flatDepth_0 == u32(0))
    {
        var _S16 : u32 = leaf_symbol_0(first_0) * u32(16843009);
        return vec2<u32>(_S16, _S16);
    }
    var v_2 : vec2<u32> = vec2<u32>(u32(0), u32(0));
    var a_6 : u32 = nodeOffset_0[node_3] + p0_0 / u32(8) * flatDepth_0;
    var base_0 : u32 = (a_6 & (u32(4294967292)));
    var w_0 : vec2<u32> = window_words_0(load32_0(base_0), load32_0(base_0 + u32(4)), load32_0(base_0 + u32(8)), a_6);
    var _S17 : uint64_t_0 = x7C_0(uint64_t_x24init_0(w_0.x), x3Cx3C_0(uint64_t_x24init_0(w_0.y), u32(32)));
    var _S18 : u32 = low_mask_0(flatDepth_0);
    v_2[i32(0)] = ((((((((v_2[i32(0)]) | ((((leaf_symbol_0(first_0 + (((uint_x24init_0(x3Ex3E_0(_S17, u32(0)))) & (_S18))))) << (u32(0))))))) | ((((leaf_symbol_0(first_0 + (((uint_x24init_0(x3Ex3E_0(_S17, flatDepth_0))) & (_S18))))) << (u32(8))))))) | ((((leaf_symbol_0(first_0 + (((uint_x24init_0(x3Ex3E_0(_S17, u32(2) * flatDepth_0))) & (_S18))))) << (u32(16))))))) | ((((leaf_symbol_0(first_0 + (((uint_x24init_0(x3Ex3E_0(_S17, u32(3) * flatDepth_0))) & (_S18))))) << (u32(24))))));
    v_2[i32(1)] = ((((((((v_2[i32(1)]) | ((((leaf_symbol_0(first_0 + (((uint_x24init_0(x3Ex3E_0(_S17, u32(4) * flatDepth_0))) & (_S18))))) << (u32(0))))))) | ((((leaf_symbol_0(first_0 + (((uint_x24init_0(x3Ex3E_0(_S17, u32(5) * flatDepth_0))) & (_S18))))) << (u32(8))))))) | ((((leaf_symbol_0(first_0 + (((uint_x24init_0(x3Ex3E_0(_S17, u32(6) * flatDepth_0))) & (_S18))))) << (u32(16))))))) | ((((leaf_symbol_0(first_0 + (((uint_x24init_0(x3Ex3E_0(_S17, u32(7) * flatDepth_0))) & (_S18))))) << (u32(24))))));
    return v_2;
}

fn word_mask_0( q_0 : i32,  begin_1 : u32,  end_1 : u32) -> u32
{
    var first_1 : i32 = clamp(i32(begin_1) - q_0, i32(0), i32(4));
    var last_0 : i32 = clamp(i32(end_1) - q_0, i32(0), i32(4));
    if(first_1 >= last_0)
    {
        return u32(0);
    }
    var hiMask_0 : u32;
    if(last_0 >= i32(4))
    {
        hiMask_0 = u32(4294967295);
    }
    else
    {
        hiMask_0 = ((u32(1) << ((u32(last_0) * u32(8))))) - u32(1);
    }
    return (hiMask_0 & ((~(((u32(1) << ((u32(first_1) * u32(8))))) - u32(1)))));
}

fn RWNarrow_Store_0( _S19 : u32,  _S20 : u32)
{
    atomicStore(&(lanes_word_0[(_S19 >> (u32(2)))]), _S20);
    return;
}

fn RWNarrow_Store_1( _S21 : u32,  _S22 : u32)
{
    atomicStore(&(scratch_word_0[(_S21 >> (u32(2)))]), _S22);
    return;
}

fn RWNarrow_InterlockedAnd_0( _S23 : u32,  _S24 : u32)
{
    var _S25 : u32 = atomicAnd(&(lanes_word_0[(_S23 >> (u32(2)))]), _S24);
    return;
}

fn RWNarrow_InterlockedOr_0( _S26 : u32,  _S27 : u32)
{
    var _S28 : u32 = atomicOr(&(lanes_word_0[(_S26 >> (u32(2)))]), _S27);
    return;
}

fn RWNarrow_InterlockedAnd_1( _S29 : u32,  _S30 : u32)
{
    var _S31 : u32 = atomicAnd(&(scratch_word_0[(_S29 >> (u32(2)))]), _S30);
    return;
}

fn RWNarrow_InterlockedOr_1( _S32 : u32,  _S33 : u32)
{
    var _S34 : u32 = atomicOr(&(scratch_word_0[(_S32 >> (u32(2)))]), _S33);
    return;
}

fn store_word_0( toLanes_0 : bool,  a_7 : u32,  value_1 : u32,  mask_0 : u32)
{
    if(mask_0 == u32(4294967295))
    {
        if(toLanes_0)
        {
            RWNarrow_Store_0(a_7, value_1);
        }
        else
        {
            RWNarrow_Store_1(a_7, value_1);
        }
    }
    else
    {
        if(mask_0 != u32(0))
        {
            if(toLanes_0)
            {
                RWNarrow_InterlockedAnd_0(a_7, ~mask_0);
                RWNarrow_InterlockedOr_0(a_7, (value_1 & (mask_0)));
            }
            else
            {
                RWNarrow_InterlockedAnd_1(a_7, ~mask_0);
                RWNarrow_InterlockedOr_1(a_7, (value_1 & (mask_0)));
            }
        }
    }
    return;
}

fn emit8_0( toLanes_1 : bool,  outputBase_0 : u32,  begin_2 : u32,  end_2 : u32,  p0_1 : u32,  v_3 : vec2<u32>,  lane_1 : u32,  carry_0 : ptr<function, u32>)
{
    var s_0 : u32 = (outputBase_0 & (u32(3)));
    var sh_2 : u32 = s_0 * u32(8);
    var _S35 : u32 = v_3.y;
    var prev_0 : u32 = subgroupShuffle(_S35, i32((lane_1 + u32(32) - u32(1)) % u32(32)));
    var prev_1 : u32;
    if(lane_1 == u32(0))
    {
        prev_1 = (*carry_0);
    }
    else
    {
        prev_1 = prev_0;
    }
    var _S36 : u32 = subgroupShuffle(_S35, i32(31));
    (*carry_0) = _S36;
    var _S37 : u32 = v_3.x;
    var _S38 : u32 = u32(31) - sh_2;
    var w1_1 : u32 = (((_S35 << (sh_2))) | (((((_S37 >> (_S38))) >> (u32(1))))));
    var q_1 : i32 = i32(p0_1) - i32(s_0);
    var a_8 : u32 = ((outputBase_0 & (u32(4294967292)))) + p0_1;
    store_word_0(toLanes_1, a_8, (((_S37 << (sh_2))) | (((((prev_1 >> (_S38))) >> (u32(1)))))), word_mask_0(q_1, begin_2, end_2));
    store_word_0(toLanes_1, a_8 + u32(4), w1_1, word_mask_0(q_1 + i32(4), begin_2, end_2));
    return;
}

fn flush_tail_0( toLanes_2 : bool,  outputBase_1 : u32,  begin_3 : u32,  end_3 : u32,  pEnd_0 : u32,  carry_1 : u32,  lane_2 : u32)
{
    var s_1 : u32 = (outputBase_1 & (u32(3)));
    var _S39 : bool;
    if(lane_2 == u32(0))
    {
        _S39 = s_1 != u32(0);
    }
    else
    {
        _S39 = false;
    }
    if(_S39)
    {
        store_word_0(toLanes_2, ((outputBase_1 & (u32(4294967292)))) + pEnd_0, (carry_1 >> ((u32(32) - s_1 * u32(8)))), word_mask_0(i32(pEnd_0) - i32(s_1), begin_3, end_3));
    }
    return;
}

fn load8_0( a_9 : u32) -> u32
{
    var _S40 : u32 = payload_0[(u32(i32((a_9 & (u32(4294967292))))))/4];
    return (((_S40 >> ((((a_9 & (u32(3)))) * u32(8))))) & (u32(255)));
}

fn RWNarrow_Load_0( _S41 : u32) -> u32
{
    var _S42 : u32 = atomicLoad(&(lanes_word_0[(_S41 >> (u32(2)))]));
    return _S42;
}

fn RWNarrow_Load_1( _S43 : u32) -> u32
{
    var _S44 : u32 = atomicLoad(&(scratch_word_0[(_S43 >> (u32(2)))]));
    return _S44;
}

fn load_window_0( fromLanes_0 : bool,  a_10 : u32) -> vec2<u32>
{
    var base_1 : u32 = (a_10 & (u32(4294967292)));
    if(fromLanes_0)
    {
        var _S45 : u32 = RWNarrow_Load_0(base_1);
        var _S46 : u32 = RWNarrow_Load_0(base_1 + u32(4));
        var _S47 : u32 = RWNarrow_Load_0(base_1 + u32(8));
        return window_words_0(_S45, _S46, _S47, a_10);
    }
    var _S48 : u32 = RWNarrow_Load_1(base_1);
    var _S49 : u32 = RWNarrow_Load_1(base_1 + u32(4));
    var _S50 : u32 = RWNarrow_Load_1(base_1 + u32(8));
    return window_words_0(_S48, _S49, _S50, a_10);
}

fn merge4_0( left_0 : ptr<function, vec2<u32>>,  right_0 : ptr<function, vec2<u32>>,  bits_0 : u32) -> u32
{
    var _S51 : u32 = (*left_0).x;
    var _S52 : u32 = (*right_0).x;
    var takeRight_0 : bool = ((((bits_0 >> (u32(0)))) & (u32(1)))) != u32(0);
    var _S53 : u32;
    if(takeRight_0)
    {
        _S53 = _S52;
    }
    else
    {
        _S53 = _S51;
    }
    var out_0 : u32 = (u32(0) | (((((_S53 & (u32(255)))) << (u32(0))))));
    if(takeRight_0)
    {
        _S53 = (_S52 >> (u32(8)));
    }
    else
    {
        _S53 = _S52;
    }
    var _S54 : u32;
    if(takeRight_0)
    {
        _S54 = _S51;
    }
    else
    {
        _S54 = (_S51 >> (u32(8)));
    }
    var takeRight_1 : bool = ((((bits_0 >> (u32(1)))) & (u32(1)))) != u32(0);
    var _S55 : u32;
    if(takeRight_1)
    {
        _S55 = _S53;
    }
    else
    {
        _S55 = _S54;
    }
    var out_1 : u32 = (out_0 | (((((_S55 & (u32(255)))) << (u32(8))))));
    if(takeRight_1)
    {
        _S53 = (_S53 >> (u32(8)));
    }
    if(takeRight_1)
    {
    }
    else
    {
        _S54 = (_S54 >> (u32(8)));
    }
    var takeRight_2 : bool = ((((bits_0 >> (u32(2)))) & (u32(1)))) != u32(0);
    if(takeRight_2)
    {
        _S55 = _S53;
    }
    else
    {
        _S55 = _S54;
    }
    var out_2 : u32 = (out_1 | (((((_S55 & (u32(255)))) << (u32(16))))));
    if(takeRight_2)
    {
        _S53 = (_S53 >> (u32(8)));
    }
    if(takeRight_2)
    {
    }
    else
    {
        _S54 = (_S54 >> (u32(8)));
    }
    if(((((bits_0 >> (u32(3)))) & (u32(1)))) != u32(0))
    {
    }
    else
    {
        _S53 = _S54;
    }
    var out_3 : u32 = (out_2 | (((((_S53 & (u32(255)))) << (u32(24))))));
    var ones_2 : u32 = countOneBits((bits_0 & (u32(15))));
    if(ones_2 == u32(4))
    {
        _S53 = (*right_0).y;
    }
    else
    {
        _S53 = funnel_0((*right_0).x, (*right_0).y, ((ones_2 & (u32(3)))) * u32(8));
    }
    (*right_0)[i32(0)] = _S53;
    if(ones_2 == u32(0))
    {
        _S53 = (*left_0).y;
    }
    else
    {
        _S53 = funnel_0((*left_0).x, (*left_0).y, (((u32(4) - ones_2) & (u32(3)))) * u32(8));
    }
    (*left_0)[i32(0)] = _S53;
    return out_3;
}

fn merge8_0( left_1 : vec2<u32>,  right_1 : vec2<u32>,  bits_1 : u32) -> vec2<u32>
{
    var _S56 : vec2<u32> = left_1;
    var _S57 : vec2<u32> = right_1;
    var lo_1 : u32 = merge4_0(&(_S56), &(_S57), bits_1);
    var hi_1 : u32 = merge4_0(&(_S56), &(_S57), (bits_1 >> (u32(4))));
    return vec2<u32>(lo_1, hi_1);
}

fn decode_range_0( node_4 : u32,  begin_4 : u32,  end_4 : u32,  onesStart_0 : u32,  lane_3 : u32)
{
    var leaf_3 : u32 = treeLeaf_0[node_4];
    var depth_0 : u32 = ((treeLeaf_0[node_4]) >> (u32(24)));
    var outputBase_2 : u32 = nodeOutput_0[node_4];
    var toLanes_3 : bool = ((depth_0 & (u32(1)))) == u32(0);
    var chunks_0 : u32 = (end_4 - begin_4 + u32(256) - u32(1)) / u32(256);
    var pEnd_1 : u32 = begin_4 + chunks_0 * u32(256);
    var carry_2 : u32 = u32(0);
    var chunk_0 : u32;
    var v_4 : vec2<u32>;
    if((((treeLeaf_0[node_4]) & (u32(65536)))) != u32(0))
    {
        var _S58 : bool;
        if(depth_0 != u32(0))
        {
            _S58 = constant_leaf_0(leaf_3);
        }
        else
        {
            _S58 = false;
        }
        if(_S58)
        {
            return;
        }
        chunk_0 = u32(0);
        loop
        {
            if(chunk_0 < chunks_0)
            {
            }
            else
            {
                break;
            }
            var p0_2 : u32 = begin_4 + (chunk_0 * u32(32) + lane_3) * u32(8);
            const _S59 : vec2<u32> = vec2<u32>(u32(0), u32(0));
            if(p0_2 < end_4)
            {
                v_4 = leaf_group_0(node_4, leaf_3, p0_2);
            }
            else
            {
                v_4 = _S59;
            }
            emit8_0(toLanes_3, outputBase_2, begin_4, end_4, p0_2, v_4, lane_3, &(carry_2));
            chunk_0 = chunk_0 + u32(1);
        }
        flush_tail_0(toLanes_3, outputBase_2, begin_4, end_4, pEnd_1, carry_2, lane_3);
        return;
    }
    var left_2 : u32 = ((treeLinks_0[node_4]) & (u32(65535)));
    var _S60 : u32 = nodeCount_1[left_2];
    var leftConst_0 : bool = constant_leaf_0(treeLeaf_0[left_2]);
    var rightConst_0 : bool = constant_leaf_0(treeLeaf_0[((treeLinks_0[node_4]) >> (u32(16)))]);
    var _S61 : u32;
    if(leftConst_0)
    {
        _S61 = leaf_symbol_0(((treeLeaf_0[left_2]) & (u32(255))));
    }
    else
    {
        _S61 = u32(0);
    }
    var _S62 : u32;
    if(rightConst_0)
    {
        _S62 = leaf_symbol_0(((treeLeaf_0[((treeLinks_0[node_4]) >> (u32(16)))]) & (u32(255))));
    }
    else
    {
        _S62 = u32(0);
    }
    var _S63 : u32 = ((end_4 - u32(1)) >> (u32(3)));
    var ones_3 : u32 = onesStart_0;
    chunk_0 = u32(0);
    loop
    {
        if(chunk_0 < chunks_0)
        {
        }
        else
        {
            break;
        }
        var byteIndex_0 : u32 = ((begin_4 >> (u32(3)))) + chunk_0 * u32(32) + lane_3;
        var p0_3 : u32 = byteIndex_0 * u32(8);
        var bits_2 : u32 = ((load8_0(nodeOffset_0[node_4] + min(byteIndex_0, _S63))) & ((low_mask_0(min(u32(8), end_4 - min(p0_3, end_4))))));
        var laneOnes_0 : u32 = countOneBits(bits_2);
        var _S64 : u32 = subgroupExclusiveAdd(laneOnes_0);
        var onesBefore_0 : u32 = ones_3 + _S64;
        var zerosBefore_0 : u32 = p0_3 - onesBefore_0;
        const _S65 : vec2<u32> = vec2<u32>(u32(0), u32(0));
        if(p0_3 < end_4)
        {
            if(leftConst_0)
            {
                var _S66 : u32 = _S61 * u32(16843009);
                v_4 = vec2<u32>(_S66, _S66);
            }
            else
            {
                var _S67 : vec2<u32> = load_window_0(!toLanes_3, outputBase_2 + zerosBefore_0);
                v_4 = _S67;
            }
            var rw_0 : vec2<u32>;
            if(rightConst_0)
            {
                var _S68 : u32 = _S62 * u32(16843009);
                rw_0 = vec2<u32>(_S68, _S68);
            }
            else
            {
                var _S69 : vec2<u32> = load_window_0(!toLanes_3, outputBase_2 + _S60 + onesBefore_0);
                rw_0 = _S69;
            }
            v_4 = merge8_0(v_4, rw_0, bits_2);
        }
        else
        {
            v_4 = _S65;
        }
        emit8_0(toLanes_3, outputBase_2, begin_4, end_4, p0_3, v_4, lane_3, &(carry_2));
        var _S70 : u32 = subgroupShuffle(onesBefore_0 + laneOnes_0, i32(31));
        var chunk_1 : u32 = chunk_0 + u32(1);
        ones_3 = _S70;
        chunk_0 = chunk_1;
    }
    flush_tail_0(toLanes_3, outputBase_2, begin_4, end_4, pEnd_1, carry_2, lane_3);
    return;
}

@compute
@workgroup_size(128, 1, 1)
fn decode_symbols(@builtin(workgroup_id) group_0 : vec3<u32>, @builtin(local_invocation_id) thread_0 : vec3<u32>)
{
    var _S71 : u32;
    var hit_0 : bool;
    var hit_1 : bool;
    var _S72 : pivco_block_std430_0 = pivcoBlocks_0[group_0.x + groupBase_0.x_0];
    var _S73 : u32 = thread_0.x;
    if(_S73 <= u32(12))
    {
        levelFirst_0[_S73] = u32(0);
        levelEnd_0[_S73] = u32(0);
    }
    var n_6 : u32 = _S73;
    loop
    {
        _S71 = _S72.nodeCount_0;
        if(n_6 < (_S72.nodeCount_0))
        {
        }
        else
        {
            break;
        }
        var tn_0 : tree_node_std430_0 = trees_0[_S72.treeBase_0 + n_6];
        var nb_0 : node_bits_std430_0 = nodes_0[_S72.nodeBase_0 + n_6];
        treeLinks_0[n_6] = tn_0.links_0;
        treeLeaf_0[n_6] = tn_0.leaf_0;
        nodeOffset_0[n_6] = nb_0.offset_0;
        nodeCount_1[n_6] = nb_0.count_0;
        nodeOutput_0[n_6] = nb_0.output_0;
        n_6 = n_6 + u32(128);
    }
    if(_S73 < u32(64))
    {
        var _S74 : u32 = _S73 * u32(4);
        blockSymbols_0[_S73] = (((((((u32(0) | ((((symbol_at_0(_S72.symbolBase_0, _S74)) << (u32(0))))))) | ((((symbol_at_0(_S72.symbolBase_0, _S74 + u32(1))) << (u32(8))))))) | ((((symbol_at_0(_S72.symbolBase_0, _S74 + u32(2))) << (u32(16))))))) | ((((symbol_at_0(_S72.symbolBase_0, _S74 + u32(3))) << (u32(24))))));
    }
    var first_2 : u32;
    var slot_0 : u32;
    var first_3 : u32;
    var slot_1 : u32;
    var mask_1 : u32;
    var slot_2 : u32;
    if(_S73 < u32(16))
    {
        first_2 = u32(0);
        slot_0 = u32(4);
        first_3 = u32(0);
        slot_1 = u32(0);
        loop
        {
            if(first_2 < u32(4))
            {
            }
            else
            {
                break;
            }
            var takeRight_3 : bool = ((((_S73 >> (first_2))) & (u32(1)))) != u32(0);
            if(takeRight_3)
            {
                n_6 = slot_0;
            }
            else
            {
                n_6 = first_3;
            }
            var select_0 : u32 = (slot_1 | (((n_6 << ((u32(4) * first_2))))));
            if(takeRight_3)
            {
                mask_1 = u32(1);
            }
            else
            {
                mask_1 = u32(0);
            }
            var r_0 : u32 = slot_0 + mask_1;
            if(takeRight_3)
            {
                slot_2 = u32(0);
            }
            else
            {
                slot_2 = u32(1);
            }
            var l_0 : u32 = first_3 + slot_2;
            first_2 = first_2 + u32(1);
            slot_0 = r_0;
            first_3 = l_0;
            slot_1 = select_0;
        }
        mergeSelect_0[_S73] = slot_1;
    }
    workgroupBarrier();
    n_6 = _S73;
    loop
    {
        if(n_6 < _S71)
        {
        }
        else
        {
            break;
        }
        var d_0 : u32 = ((treeLeaf_0[n_6]) >> (u32(24)));
        if(n_6 == u32(0))
        {
            hit_0 = true;
        }
        else
        {
            hit_0 = (((treeLeaf_0[n_6 - u32(1)]) >> (u32(24)))) != d_0;
        }
        if(hit_0)
        {
            levelFirst_0[d_0] = n_6;
        }
        var _S75 : u32 = n_6 + u32(1);
        if(_S75 == _S71)
        {
            hit_1 = true;
        }
        else
        {
            hit_1 = (((treeLeaf_0[_S75]) >> (u32(24)))) != d_0;
        }
        if(hit_1)
        {
            levelEnd_0[d_0] = _S75;
        }
        n_6 = n_6 + u32(128);
    }
    workgroupBarrier();
    var _S76 : u32 = _S73 / u32(32);
    var _S77 : u32 = _S73 % u32(32);
    var depth_1 : i32 = i32(12);
    loop
    {
        if(depth_1 >= i32(0))
        {
        }
        else
        {
            break;
        }
        var lo_2 : u32 = levelFirst_0[depth_1];
        var _S78 : u32 = levelEnd_0[depth_1];
        first_2 = levelFirst_0[depth_1];
        slot_0 = u32(0);
        loop
        {
            if(first_2 < _S78)
            {
            }
            else
            {
                break;
            }
            var n_7 : u32 = first_2 + _S77;
            if(n_7 < _S78)
            {
                hit_0 = is_split_0(n_7);
            }
            else
            {
                hit_0 = false;
            }
            if(hit_0)
            {
                hit_1 = !is_leaf_0(n_7);
            }
            else
            {
                hit_1 = false;
            }
            var _S79 : vec4<u32> = subgroupBallot(hit_1);
            mask_1 = _S79.x;
            slot_2 = slot_0;
            loop
            {
                if(mask_1 != u32(0))
                {
                }
                else
                {
                    break;
                }
                var node_5 : u32 = first_2 + firstbitlow_0(mask_1);
                if(slot_2 < u32(64))
                {
                    var r_1 : vec2<u32> = part_range_0(nodeCount_1[node_5], _S76);
                    var ones_4 : u32 = range_ones_0(node_5, r_1.x, r_1.y, _S77);
                    if(_S77 == u32(0))
                    {
                        partOnes_0[slot_2 * u32(4) + _S76] = ones_4;
                    }
                }
                var slot_3 : u32 = slot_2 + u32(1);
                mask_1 = (mask_1 & ((mask_1 - u32(1))));
                slot_2 = slot_3;
            }
            first_2 = first_2 + u32(32);
            slot_0 = slot_2;
        }
        workgroupBarrier();
        first_3 = lo_2;
        slot_1 = u32(0);
        loop
        {
            if(first_3 < _S78)
            {
            }
            else
            {
                break;
            }
            var n_8 : u32 = first_3 + _S77;
            if(n_8 < _S78)
            {
                hit_0 = is_split_0(n_8);
            }
            else
            {
                hit_0 = false;
            }
            var _S80 : vec4<u32> = subgroupBallot(hit_0);
            mask_1 = _S80.x;
            slot_2 = slot_1;
            loop
            {
                if(mask_1 != u32(0))
                {
                }
                else
                {
                    break;
                }
                var node_6 : u32 = first_3 + firstbitlow_0(mask_1);
                var slot_4 : u32;
                var carry_3 : u32;
                if(!is_leaf_0(node_6))
                {
                    if(slot_2 >= u32(64))
                    {
                        if(_S76 == (slot_2 % u32(4)))
                        {
                            decode_range_0(node_6, u32(0), nodeCount_1[node_6], u32(0), _S77);
                        }
                        slot_2 = slot_2 + u32(1);
                        mask_1 = (mask_1 & ((mask_1 - u32(1))));
                        continue;
                    }
                    slot_4 = u32(0);
                    carry_3 = u32(0);
                    loop
                    {
                        if(slot_4 < _S76)
                        {
                        }
                        else
                        {
                            break;
                        }
                        var carry_4 : u32 = carry_3 + partOnes_0[slot_2 * u32(4) + slot_4];
                        slot_4 = slot_4 + u32(1);
                        carry_3 = carry_4;
                    }
                    slot_4 = slot_2 + u32(1);
                }
                else
                {
                    carry_3 = u32(0);
                    slot_4 = slot_2;
                }
                var r_2 : vec2<u32> = part_range_0(nodeCount_1[node_6], _S76);
                var _S81 : u32 = r_2.x;
                var _S82 : u32 = r_2.y;
                if(_S81 < _S82)
                {
                    decode_range_0(node_6, _S81, _S82, carry_3, _S77);
                }
                slot_2 = slot_4;
                mask_1 = (mask_1 & ((mask_1 - u32(1))));
            }
            first_3 = first_3 + u32(32);
            slot_1 = slot_2;
        }
        mask_1 = lo_2 + _S76;
        loop
        {
            if(mask_1 < _S78)
            {
            }
            else
            {
                break;
            }
            if(!is_split_0(mask_1))
            {
                hit_0 = (nodeCount_1[mask_1]) != u32(0);
            }
            else
            {
                hit_0 = false;
            }
            if(hit_0)
            {
                decode_range_0(mask_1, u32(0), nodeCount_1[mask_1], u32(0), _S77);
            }
            mask_1 = mask_1 + u32(4);
        }
        storageBarrier(); textureBarrier(); workgroupBarrier();;
        depth_1 = depth_1 - i32(1);
    }
    return;
}

fn load128_0( a_11 : u32,  w_1 : ptr<function, array<u32, i32(4)>>)
{
    var base_2 : u32 = (a_11 & (u32(4294967292)));
    var shift_1 : u32 = ((a_11 & (u32(3)))) * u32(8);
    var _S83 : u32 = payload_0[(base_2)/4];
    var _S84 : u32 = payload_0[(base_2 + u32(4))/4];
    var _S85 : u32 = payload_0[(base_2 + u32(8))/4];
    var _S86 : u32 = payload_0[(base_2 + u32(12))/4];
    var _S87 : u32 = payload_0[(u32(i32(base_2 + u32(16))))/4];
    if(shift_1 == u32(0))
    {
        (*w_1)[i32(0)] = _S83;
        (*w_1)[i32(1)] = _S84;
        (*w_1)[i32(2)] = _S85;
        (*w_1)[i32(3)] = _S86;
        return;
    }
    var _S88 : u32 = u32(32) - shift_1;
    (*w_1)[i32(0)] = (((_S83 >> (shift_1))) | (((_S84 << (_S88)))));
    (*w_1)[i32(1)] = (((_S84 >> (shift_1))) | (((_S85 << (_S88)))));
    (*w_1)[i32(2)] = (((_S85 >> (shift_1))) | (((_S86 << (_S88)))));
    (*w_1)[i32(3)] = (((_S86 >> (shift_1))) | (((_S87 << (_S88)))));
    return;
}

fn body_word_0( row_0 : array<u32, i32(8)>,  c_0 : u32) -> u32
{
    return ((((row_0[(c_0 >> (u32(2)))]) >> ((((c_0 & (u32(3)))) * u32(8))))) & (u32(255)));
}

fn pfor_lane_0( base_3 : u32,  t_0 : u32,  v_5 : ptr<function, array<u32, i32(8)>>)
{
    var b_2 : u32 = load8_0(base_3);
    var nexc_0 : u32 = load8_0(base_3 + u32(1));
    var bitmap_0 : array<u32, i32(8)>;
    bitmap_0[u32(0)] = u32(0);
    bitmap_0[u32(1)] = u32(0);
    bitmap_0[u32(2)] = u32(0);
    bitmap_0[u32(3)] = u32(0);
    bitmap_0[u32(4)] = u32(0);
    bitmap_0[u32(5)] = u32(0);
    bitmap_0[u32(6)] = u32(0);
    bitmap_0[u32(7)] = u32(0);
    var _S89 : u32 = base_3 + u32(2);
    var body_0 : u32;
    var eb_0 : u32;
    var excStart_0 : u32;
    var rank_2 : u32;
    var off_0 : u32;
    if(nexc_0 != u32(0))
    {
        var ebMode_0 : u32 = load8_0(_S89);
        var eb_1 : u32 = (ebMode_0 & (u32(127)));
        var posStart_0 : u32 = base_3 + u32(3);
        if(((ebMode_0 >> (u32(7)))) == u32(0))
        {
            if(t_0 < u32(8))
            {
                body_0 = load32_0(posStart_0 + t_0 * u32(4));
            }
            else
            {
                body_0 = u32(0);
            }
            var _S90 : u32 = subgroupShuffle(body_0, i32(0));
            bitmap_0[u32(0)] = _S90;
            var _S91 : u32 = subgroupShuffle(body_0, i32(1));
            bitmap_0[u32(1)] = _S91;
            var _S92 : u32 = subgroupShuffle(body_0, i32(2));
            bitmap_0[u32(2)] = _S92;
            var _S93 : u32 = subgroupShuffle(body_0, i32(3));
            bitmap_0[u32(3)] = _S93;
            var _S94 : u32 = subgroupShuffle(body_0, i32(4));
            bitmap_0[u32(4)] = _S94;
            var _S95 : u32 = subgroupShuffle(body_0, i32(5));
            bitmap_0[u32(5)] = _S95;
            var _S96 : u32 = subgroupShuffle(body_0, i32(6));
            bitmap_0[u32(6)] = _S96;
            var _S97 : u32 = subgroupShuffle(body_0, i32(7));
            bitmap_0[u32(7)] = _S97;
            body_0 = posStart_0 + u32(32);
        }
        else
        {
            var _S98 : u32 = (nexc_0 + u32(32) - u32(1)) / u32(32);
            body_0 = u32(0);
            loop
            {
                if(body_0 < _S98)
                {
                }
                else
                {
                    break;
                }
                var i_0 : u32 = body_0 * u32(32) + t_0;
                if(i_0 < nexc_0)
                {
                    eb_0 = load8_0(posStart_0 + i_0);
                }
                else
                {
                    eb_0 = u32(65535);
                }
                var _S99 : u32 = (eb_0 >> (u32(5)));
                if(_S99 == u32(0))
                {
                    excStart_0 = (u32(1) << (((eb_0 & (u32(31))))));
                }
                else
                {
                    excStart_0 = u32(0);
                }
                var _S100 : u32 = subgroupOr(excStart_0);
                bitmap_0[u32(0)] = ((bitmap_0[u32(0)]) | (_S100));
                if(_S99 == u32(1))
                {
                    rank_2 = (u32(1) << (((eb_0 & (u32(31))))));
                }
                else
                {
                    rank_2 = u32(0);
                }
                var _S101 : u32 = subgroupOr(rank_2);
                bitmap_0[u32(1)] = ((bitmap_0[u32(1)]) | (_S101));
                if(_S99 == u32(2))
                {
                    off_0 = (u32(1) << (((eb_0 & (u32(31))))));
                }
                else
                {
                    off_0 = u32(0);
                }
                var _S102 : u32 = subgroupOr(off_0);
                bitmap_0[u32(2)] = ((bitmap_0[u32(2)]) | (_S102));
                var _S103 : u32;
                if(_S99 == u32(3))
                {
                    _S103 = (u32(1) << (((eb_0 & (u32(31))))));
                }
                else
                {
                    _S103 = u32(0);
                }
                var _S104 : u32 = subgroupOr(_S103);
                bitmap_0[u32(3)] = ((bitmap_0[u32(3)]) | (_S104));
                var _S105 : u32;
                if(_S99 == u32(4))
                {
                    _S105 = (u32(1) << (((eb_0 & (u32(31))))));
                }
                else
                {
                    _S105 = u32(0);
                }
                var _S106 : u32 = subgroupOr(_S105);
                bitmap_0[u32(4)] = ((bitmap_0[u32(4)]) | (_S106));
                var _S107 : u32;
                if(_S99 == u32(5))
                {
                    _S107 = (u32(1) << (((eb_0 & (u32(31))))));
                }
                else
                {
                    _S107 = u32(0);
                }
                var _S108 : u32 = subgroupOr(_S107);
                bitmap_0[u32(5)] = ((bitmap_0[u32(5)]) | (_S108));
                var _S109 : u32;
                if(_S99 == u32(6))
                {
                    _S109 = (u32(1) << (((eb_0 & (u32(31))))));
                }
                else
                {
                    _S109 = u32(0);
                }
                var _S110 : u32 = subgroupOr(_S109);
                bitmap_0[u32(6)] = ((bitmap_0[u32(6)]) | (_S110));
                var _S111 : u32;
                if(_S99 == u32(7))
                {
                    _S111 = (u32(1) << (((eb_0 & (u32(31))))));
                }
                else
                {
                    _S111 = u32(0);
                }
                var _S112 : u32 = subgroupOr(_S111);
                bitmap_0[u32(7)] = ((bitmap_0[u32(7)]) | (_S112));
                body_0 = body_0 + u32(1);
            }
            body_0 = posStart_0 + nexc_0;
        }
        var _S113 : u32 = body_0;
        body_0 = body_0 + (((nexc_0 * eb_1 + u32(7)) >> (u32(3))));
        eb_0 = eb_1;
        excStart_0 = _S113;
    }
    else
    {
        body_0 = _S89;
        eb_0 = u32(0);
        excStart_0 = _S89;
    }
    var i0_0 : u32 = t_0 * u32(8);
    var _S114 : u32 = (t_0 >> (u32(2)));
    var _S115 : u32 = ((t_0 & (u32(3)))) * u32(8);
    var _S116 : u32 = ((((bitmap_0[_S114]) >> (_S115))) & (u32(255)));
    if(u32(0) < _S114)
    {
        rank_2 = countOneBits(bitmap_0[u32(0)]);
    }
    else
    {
        rank_2 = u32(0);
    }
    if(u32(1) < _S114)
    {
        rank_2 = rank_2 + countOneBits(bitmap_0[u32(1)]);
    }
    if(u32(2) < _S114)
    {
        rank_2 = rank_2 + countOneBits(bitmap_0[u32(2)]);
    }
    if(u32(3) < _S114)
    {
        rank_2 = rank_2 + countOneBits(bitmap_0[u32(3)]);
    }
    if(u32(4) < _S114)
    {
        rank_2 = rank_2 + countOneBits(bitmap_0[u32(4)]);
    }
    if(u32(5) < _S114)
    {
        rank_2 = rank_2 + countOneBits(bitmap_0[u32(5)]);
    }
    if(u32(6) < _S114)
    {
        rank_2 = rank_2 + countOneBits(bitmap_0[u32(6)]);
    }
    if(u32(7) < _S114)
    {
        rank_2 = rank_2 + countOneBits(bitmap_0[u32(7)]);
    }
    var rank_3 : u32 = rank_2 + countOneBits(((bitmap_0[_S114]) & ((low_mask_0(_S115)))));
    var row_1 : array<u32, i32(8)>;
    row_1[u32(0)] = u32(0);
    row_1[u32(1)] = u32(0);
    row_1[u32(2)] = u32(0);
    row_1[u32(3)] = u32(0);
    row_1[u32(4)] = u32(0);
    row_1[u32(5)] = u32(0);
    row_1[u32(6)] = u32(0);
    row_1[u32(7)] = u32(0);
    if(b_2 != u32(0))
    {
        var bitpos_0 : u32 = i0_0 / u32(16) * b_2;
        var off_1 : u32 = bitpos_0 % u32(8);
        var a_12 : u32 = body_0 + bitpos_0 / u32(8) * u32(16) + i0_0 % u32(16);
        var w_2 : array<u32, i32(4)>;
        load128_0(a_12, &(w_2));
        row_1[i32(0)] = w_2[i32(0)];
        row_1[i32(1)] = w_2[i32(1)];
        row_1[i32(2)] = w_2[i32(2)];
        row_1[i32(3)] = w_2[i32(3)];
        if((off_1 + b_2) > u32(8))
        {
            load128_0(a_12 + u32(16), &(w_2));
            row_1[i32(4)] = w_2[i32(0)];
            row_1[i32(5)] = w_2[i32(1)];
            row_1[i32(6)] = w_2[i32(2)];
            row_1[i32(7)] = w_2[i32(3)];
        }
        off_0 = off_1;
    }
    else
    {
        off_0 = u32(0);
    }
    var _S117 : u32 = low_mask_0(b_2);
    (*v_5)[u32(0)] = ((((((body_word_0(row_1, u32(0))) | ((((body_word_0(row_1, u32(16))) << (u32(8))))))) >> (off_0))) & (_S117));
    (*v_5)[u32(1)] = ((((((body_word_0(row_1, u32(1))) | ((((body_word_0(row_1, u32(17))) << (u32(8))))))) >> (off_0))) & (_S117));
    (*v_5)[u32(2)] = ((((((body_word_0(row_1, u32(2))) | ((((body_word_0(row_1, u32(18))) << (u32(8))))))) >> (off_0))) & (_S117));
    (*v_5)[u32(3)] = ((((((body_word_0(row_1, u32(3))) | ((((body_word_0(row_1, u32(19))) << (u32(8))))))) >> (off_0))) & (_S117));
    (*v_5)[u32(4)] = ((((((body_word_0(row_1, u32(4))) | ((((body_word_0(row_1, u32(20))) << (u32(8))))))) >> (off_0))) & (_S117));
    (*v_5)[u32(5)] = ((((((body_word_0(row_1, u32(5))) | ((((body_word_0(row_1, u32(21))) << (u32(8))))))) >> (off_0))) & (_S117));
    (*v_5)[u32(6)] = ((((((body_word_0(row_1, u32(6))) | ((((body_word_0(row_1, u32(22))) << (u32(8))))))) >> (off_0))) & (_S117));
    (*v_5)[u32(7)] = ((((((body_word_0(row_1, u32(7))) | ((((body_word_0(row_1, u32(23))) << (u32(8))))))) >> (off_0))) & (_S117));
    if(((((_S116 >> (u32(0)))) & (u32(1)))) != u32(0))
    {
        var bitpos_1 : u32 = (rank_3 + countOneBits((_S116 & ((low_mask_0(u32(0))))))) * eb_0;
        (*v_5)[u32(0)] = (((*v_5)[u32(0)]) | ((((((((load32_0(excStart_0 + ((bitpos_1 >> (u32(3)))))) >> (((bitpos_1 & (u32(7))))))) & ((low_mask_0(eb_0))))) << (b_2)))));
    }
    if(((((_S116 >> (u32(1)))) & (u32(1)))) != u32(0))
    {
        var bitpos_2 : u32 = (rank_3 + countOneBits((_S116 & ((low_mask_0(u32(1))))))) * eb_0;
        (*v_5)[u32(1)] = (((*v_5)[u32(1)]) | ((((((((load32_0(excStart_0 + ((bitpos_2 >> (u32(3)))))) >> (((bitpos_2 & (u32(7))))))) & ((low_mask_0(eb_0))))) << (b_2)))));
    }
    if(((((_S116 >> (u32(2)))) & (u32(1)))) != u32(0))
    {
        var bitpos_3 : u32 = (rank_3 + countOneBits((_S116 & ((low_mask_0(u32(2))))))) * eb_0;
        (*v_5)[u32(2)] = (((*v_5)[u32(2)]) | ((((((((load32_0(excStart_0 + ((bitpos_3 >> (u32(3)))))) >> (((bitpos_3 & (u32(7))))))) & ((low_mask_0(eb_0))))) << (b_2)))));
    }
    if(((((_S116 >> (u32(3)))) & (u32(1)))) != u32(0))
    {
        var bitpos_4 : u32 = (rank_3 + countOneBits((_S116 & ((low_mask_0(u32(3))))))) * eb_0;
        (*v_5)[u32(3)] = (((*v_5)[u32(3)]) | ((((((((load32_0(excStart_0 + ((bitpos_4 >> (u32(3)))))) >> (((bitpos_4 & (u32(7))))))) & ((low_mask_0(eb_0))))) << (b_2)))));
    }
    if(((((_S116 >> (u32(4)))) & (u32(1)))) != u32(0))
    {
        var bitpos_5 : u32 = (rank_3 + countOneBits((_S116 & ((low_mask_0(u32(4))))))) * eb_0;
        (*v_5)[u32(4)] = (((*v_5)[u32(4)]) | ((((((((load32_0(excStart_0 + ((bitpos_5 >> (u32(3)))))) >> (((bitpos_5 & (u32(7))))))) & ((low_mask_0(eb_0))))) << (b_2)))));
    }
    if(((((_S116 >> (u32(5)))) & (u32(1)))) != u32(0))
    {
        var bitpos_6 : u32 = (rank_3 + countOneBits((_S116 & ((low_mask_0(u32(5))))))) * eb_0;
        (*v_5)[u32(5)] = (((*v_5)[u32(5)]) | ((((((((load32_0(excStart_0 + ((bitpos_6 >> (u32(3)))))) >> (((bitpos_6 & (u32(7))))))) & ((low_mask_0(eb_0))))) << (b_2)))));
    }
    if(((((_S116 >> (u32(6)))) & (u32(1)))) != u32(0))
    {
        var bitpos_7 : u32 = (rank_3 + countOneBits((_S116 & ((low_mask_0(u32(6))))))) * eb_0;
        (*v_5)[u32(6)] = (((*v_5)[u32(6)]) | ((((((((load32_0(excStart_0 + ((bitpos_7 >> (u32(3)))))) >> (((bitpos_7 & (u32(7))))))) & ((low_mask_0(eb_0))))) << (b_2)))));
    }
    if(((((_S116 >> (u32(7)))) & (u32(1)))) != u32(0))
    {
        var bitpos_8 : u32 = (rank_3 + countOneBits((_S116 & ((low_mask_0(u32(7))))))) * eb_0;
        (*v_5)[u32(7)] = (((*v_5)[u32(7)]) | ((((((((load32_0(excStart_0 + ((bitpos_8 >> (u32(3)))))) >> (((bitpos_8 & (u32(7))))))) & ((low_mask_0(eb_0))))) << (b_2)))));
    }
    return;
}

fn RWNarrow_Store2_0( _S118 : u32,  _S119 : vec2<u32>)
{
    RWNarrow_Store_0(_S118, _S119.x);
    RWNarrow_Store_0(_S118 + u32(4), _S119.y);
    return;
}

@compute
@workgroup_size(128, 1, 1)
fn unpack_lane_blocks(@builtin(workgroup_id) group_1 : vec3<u32>, @builtin(local_invocation_id) thread_1 : vec3<u32>)
{
    var _S120 : u32 = thread_1.x;
    var t_1 : u32 = _S120 % u32(32);
    var blk_0 : lane_block_std430_0 = laneBlocks_0[(group_1.x + groupBase_0.x_0) * u32(4) + _S120 / u32(32)];
    var v_6 : array<u32, i32(8)>;
    pfor_lane_0(blk_0.payOff_0, t_1, &(v_6));
    RWNarrow_Store2_0(blk_0.outBase_1 + t_1 * u32(8), vec2<u32>(((((((v_6[i32(0)]) | ((((v_6[i32(1)]) << (u32(8))))))) | ((((v_6[i32(2)]) << (u32(16))))))) | ((((v_6[i32(3)]) << (u32(24)))))), ((((((v_6[i32(4)]) | ((((v_6[i32(5)]) << (u32(8))))))) | ((((v_6[i32(6)]) << (u32(16))))))) | ((((v_6[i32(7)]) << (u32(24))))))));
    return;
}

fn unzigzag_0( v_7 : u32) -> u32
{
    return (((((v_7 >> (u32(1)))) ^ ((u32(0) - ((v_7 & (u32(1)))))))) & ((low_mask_0(u32(16)))));
}

fn aligned_run_0( elt_0 : u32) -> bool
{
    return (((elt_0 * u32(2)) & (u32(15)))) == u32(0);
}

fn RWNarrow_Store_2( _S121 : u32,  _S122 : u32)
{
    atomicStore(&(output_word_0[(_S121 >> (u32(2)))]), _S122);
    return;
}

fn RWNarrow_Store2_1( _S123 : u32,  _S124 : vec2<u32>)
{
    RWNarrow_Store_2(_S123, _S124.x);
    RWNarrow_Store_2(_S123 + u32(4), _S124.y);
    return;
}

fn RWNarrow_Store4_0( _S125 : u32,  _S126 : vec4<u32>)
{
    RWNarrow_Store2_1(_S125, _S126.xy);
    RWNarrow_Store2_1(_S125 + u32(8), _S126.zw);
    return;
}

fn store_run_0( elt_1 : u32,  v_8 : array<u32, i32(8)>)
{
    RWNarrow_Store4_0(elt_1 * u32(2), vec4<u32>(((((v_8[i32(0)]) & (u32(65535)))) | ((((v_8[i32(1)]) << (u32(16)))))), ((((v_8[i32(2)]) & (u32(65535)))) | ((((v_8[i32(3)]) << (u32(16)))))), ((((v_8[i32(4)]) & (u32(65535)))) | ((((v_8[i32(5)]) << (u32(16)))))), ((((v_8[i32(6)]) & (u32(65535)))) | ((((v_8[i32(7)]) << (u32(16))))))));
    return;
}

fn RWNarrow_Load2_0( _S127 : u32) -> vec2<u32>
{
    var _S128 : u32 = RWNarrow_Load_0(_S127);
    var _S129 : u32 = RWNarrow_Load_0(_S127 + u32(4));
    return vec2<u32>(_S128, _S129);
}

@compute
@workgroup_size(128, 1, 1)
fn join_lanes(@builtin(workgroup_id) group_2 : vec3<u32>, @builtin(local_invocation_id) thread_2 : vec3<u32>)
{
    var f_0 : join_task_std430_0 = joins_0[group_2.x + groupBase_0.x_0];
    var i0_1 : u32 = f_0.start_0 + thread_2.x * u32(8);
    if(i0_1 >= (f_0.count_1))
    {
        return;
    }
    var v_9 : array<u32, i32(8)>;
    var _S130 : vec2<u32> = RWNarrow_Load2_0(f_0.laneBase_0 + i0_1);
    var _S131 : u32 = _S130.x;
    var _S132 : u32 = (u32(0) | (((((((_S131 >> (u32(0)))) & (u32(255)))) << (u32(0))))));
    var _S133 : u32 = _S130.y;
    var _S134 : u32 = (u32(0) | (((((((_S133 >> (u32(0)))) & (u32(255)))) << (u32(0))))));
    var _S135 : u32 = (u32(0) | (((((((_S131 >> (u32(8)))) & (u32(255)))) << (u32(0))))));
    var _S136 : u32 = (u32(0) | (((((((_S133 >> (u32(8)))) & (u32(255)))) << (u32(0))))));
    var _S137 : u32 = (u32(0) | (((((((_S131 >> (u32(16)))) & (u32(255)))) << (u32(0))))));
    var _S138 : u32 = (u32(0) | (((((((_S133 >> (u32(16)))) & (u32(255)))) << (u32(0))))));
    var _S139 : u32 = (u32(0) | (((((((_S131 >> (u32(24)))) & (u32(255)))) << (u32(0))))));
    var _S140 : u32 = (u32(0) | (((((((_S133 >> (u32(24)))) & (u32(255)))) << (u32(0))))));
    var _S141 : vec2<u32> = RWNarrow_Load2_0(f_0.laneBase_0 + f_0.laneStride_0 + i0_1);
    var _S142 : u32 = _S141.x;
    var _S143 : u32 = _S141.y;
    var _S144 : u32 = (_S134 | (((((((_S143 >> (u32(0)))) & (u32(255)))) << (u32(8))))));
    var _S145 : u32 = (_S135 | (((((((_S142 >> (u32(8)))) & (u32(255)))) << (u32(8))))));
    var _S146 : u32 = (_S136 | (((((((_S143 >> (u32(8)))) & (u32(255)))) << (u32(8))))));
    var _S147 : u32 = (_S137 | (((((((_S142 >> (u32(16)))) & (u32(255)))) << (u32(8))))));
    var _S148 : u32 = (_S138 | (((((((_S143 >> (u32(16)))) & (u32(255)))) << (u32(8))))));
    var _S149 : u32 = (_S139 | (((((((_S142 >> (u32(24)))) & (u32(255)))) << (u32(8))))));
    var _S150 : u32 = (_S140 | (((((((_S143 >> (u32(24)))) & (u32(255)))) << (u32(8))))));
    v_9[u32(0)] = unzigzag_0((_S132 | (((((((_S142 >> (u32(0)))) & (u32(255)))) << (u32(8)))))));
    v_9[u32(1)] = unzigzag_0(_S145);
    v_9[u32(2)] = unzigzag_0(_S147);
    v_9[u32(3)] = unzigzag_0(_S149);
    v_9[u32(4)] = unzigzag_0(_S144);
    v_9[u32(5)] = unzigzag_0(_S146);
    v_9[u32(6)] = unzigzag_0(_S148);
    v_9[u32(7)] = unzigzag_0(_S150);
    var elt_2 : u32 = f_0.outBase_2 + i0_1;
    var _S151 : bool;
    if((i0_1 + u32(8)) <= (f_0.count_1))
    {
        _S151 = aligned_run_0(elt_2);
    }
    else
    {
        _S151 = false;
    }
    if(_S151)
    {
        store_run_0(elt_2, v_9);
    }
    else
    {
        if(i0_1 < (f_0.count_1))
        {
            var _S152 : u32 = v_9[u32(0)];
            var a_13 : u32 = elt_2 * u32(2);
            var shift_2 : u32 = ((a_13 & (u32(3)))) * u32(8);
            var mask_2 : u32 = narrow_mask_0();
            var _S153 : u32 = (a_13 >> (u32(2)));
            var _S154 : u32 = atomicAnd(&(output_word_0[_S153]), ~((mask_2 << (shift_2))));
            var _S155 : u32 = atomicOr(&(output_word_0[_S153]), (((_S152 & (mask_2))) << (shift_2)));
        }
        if((i0_1 + u32(1)) < (f_0.count_1))
        {
            var _S156 : u32 = v_9[u32(1)];
            var a_14 : u32 = (elt_2 + u32(1)) * u32(2);
            var shift_3 : u32 = ((a_14 & (u32(3)))) * u32(8);
            var mask_3 : u32 = narrow_mask_0();
            var _S157 : u32 = (a_14 >> (u32(2)));
            var _S158 : u32 = atomicAnd(&(output_word_0[_S157]), ~((mask_3 << (shift_3))));
            var _S159 : u32 = atomicOr(&(output_word_0[_S157]), (((_S156 & (mask_3))) << (shift_3)));
        }
        if((i0_1 + u32(2)) < (f_0.count_1))
        {
            var _S160 : u32 = v_9[u32(2)];
            var a_15 : u32 = (elt_2 + u32(2)) * u32(2);
            var shift_4 : u32 = ((a_15 & (u32(3)))) * u32(8);
            var mask_4 : u32 = narrow_mask_0();
            var _S161 : u32 = (a_15 >> (u32(2)));
            var _S162 : u32 = atomicAnd(&(output_word_0[_S161]), ~((mask_4 << (shift_4))));
            var _S163 : u32 = atomicOr(&(output_word_0[_S161]), (((_S160 & (mask_4))) << (shift_4)));
        }
        if((i0_1 + u32(3)) < (f_0.count_1))
        {
            var _S164 : u32 = v_9[u32(3)];
            var a_16 : u32 = (elt_2 + u32(3)) * u32(2);
            var shift_5 : u32 = ((a_16 & (u32(3)))) * u32(8);
            var mask_5 : u32 = narrow_mask_0();
            var _S165 : u32 = (a_16 >> (u32(2)));
            var _S166 : u32 = atomicAnd(&(output_word_0[_S165]), ~((mask_5 << (shift_5))));
            var _S167 : u32 = atomicOr(&(output_word_0[_S165]), (((_S164 & (mask_5))) << (shift_5)));
        }
        if((i0_1 + u32(4)) < (f_0.count_1))
        {
            var _S168 : u32 = v_9[u32(4)];
            var a_17 : u32 = (elt_2 + u32(4)) * u32(2);
            var shift_6 : u32 = ((a_17 & (u32(3)))) * u32(8);
            var mask_6 : u32 = narrow_mask_0();
            var _S169 : u32 = (a_17 >> (u32(2)));
            var _S170 : u32 = atomicAnd(&(output_word_0[_S169]), ~((mask_6 << (shift_6))));
            var _S171 : u32 = atomicOr(&(output_word_0[_S169]), (((_S168 & (mask_6))) << (shift_6)));
        }
        if((i0_1 + u32(5)) < (f_0.count_1))
        {
            var _S172 : u32 = v_9[u32(5)];
            var a_18 : u32 = (elt_2 + u32(5)) * u32(2);
            var shift_7 : u32 = ((a_18 & (u32(3)))) * u32(8);
            var mask_7 : u32 = narrow_mask_0();
            var _S173 : u32 = (a_18 >> (u32(2)));
            var _S174 : u32 = atomicAnd(&(output_word_0[_S173]), ~((mask_7 << (shift_7))));
            var _S175 : u32 = atomicOr(&(output_word_0[_S173]), (((_S172 & (mask_7))) << (shift_7)));
        }
        if((i0_1 + u32(6)) < (f_0.count_1))
        {
            var _S176 : u32 = v_9[u32(6)];
            var a_19 : u32 = (elt_2 + u32(6)) * u32(2);
            var shift_8 : u32 = ((a_19 & (u32(3)))) * u32(8);
            var mask_8 : u32 = narrow_mask_0();
            var _S177 : u32 = (a_19 >> (u32(2)));
            var _S178 : u32 = atomicAnd(&(output_word_0[_S177]), ~((mask_8 << (shift_8))));
            var _S179 : u32 = atomicOr(&(output_word_0[_S177]), (((_S176 & (mask_8))) << (shift_8)));
        }
        if((i0_1 + u32(7)) < (f_0.count_1))
        {
            var _S180 : u32 = v_9[u32(7)];
            var a_20 : u32 = (elt_2 + u32(7)) * u32(2);
            var shift_9 : u32 = ((a_20 & (u32(3)))) * u32(8);
            var mask_9 : u32 = narrow_mask_0();
            var _S181 : u32 = (a_20 >> (u32(2)));
            var _S182 : u32 = atomicAnd(&(output_word_0[_S181]), ~((mask_9 << (shift_9))));
            var _S183 : u32 = atomicOr(&(output_word_0[_S181]), (((_S180 & (mask_9))) << (shift_9)));
        }
    }
    return;
}

fn RWNarrow_Load_2( _S184 : u32) -> u32
{
    var _S185 : u32 = atomicLoad(&(output_word_0[(_S184 >> (u32(2)))]));
    return _S185;
}

fn RWNarrow_Load2_1( _S186 : u32) -> vec2<u32>
{
    var _S187 : u32 = RWNarrow_Load_2(_S186);
    var _S188 : u32 = RWNarrow_Load_2(_S186 + u32(4));
    return vec2<u32>(_S187, _S188);
}

fn RWNarrow_Load4_0( _S189 : u32) -> vec4<u32>
{
    var _S190 : vec2<u32> = RWNarrow_Load2_1(_S189);
    var _S191 : vec2<u32> = RWNarrow_Load2_1(_S189 + u32(8));
    return vec4<u32>(_S190, _S191);
}

fn load_run_0( elt_3 : u32,  v_10 : ptr<function, array<u32, i32(8)>>)
{
    var _S192 : vec4<u32> = RWNarrow_Load4_0(elt_3 * u32(2));
    var _S193 : u32 = _S192.x;
    (*v_10)[i32(0)] = (_S193 & (u32(65535)));
    (*v_10)[i32(1)] = (_S193 >> (u32(16)));
    var _S194 : u32 = _S192.y;
    (*v_10)[i32(2)] = (_S194 & (u32(65535)));
    (*v_10)[i32(3)] = (_S194 >> (u32(16)));
    var _S195 : u32 = _S192.z;
    (*v_10)[i32(4)] = (_S195 & (u32(65535)));
    (*v_10)[i32(5)] = (_S195 >> (u32(16)));
    var _S196 : u32 = _S192.w;
    (*v_10)[i32(6)] = (_S196 & (u32(65535)));
    (*v_10)[i32(7)] = (_S196 >> (u32(16)));
    return;
}

fn RWNarrow_operatorx5Bx5D_get_0( _S197 : u32) -> u32
{
    var a_21 : u32 = _S197 * u32(2);
    var _S198 : u32 = atomicLoad(&(output_word_0[(a_21 >> (u32(2)))]));
    return (((_S198 >> ((((a_21 & (u32(3)))) * u32(8))))) & ((narrow_mask_0())));
}

fn load_row_0( o0_0 : u32,  x0_0 : u32,  width_1 : u32,  r_3 : ptr<function, array<u32, i32(8)>>)
{
    var _S199 : bool;
    if((x0_0 + u32(8)) <= width_1)
    {
        _S199 = aligned_run_0(o0_0 + x0_0);
    }
    else
    {
        _S199 = false;
    }
    if(_S199)
    {
        load_run_0(o0_0 + x0_0, &((*r_3)));
    }
    else
    {
        var _S200 : u32;
        if(x0_0 < width_1)
        {
            var _S201 : u32 = RWNarrow_operatorx5Bx5D_get_0(o0_0 + x0_0);
            _S200 = _S201;
        }
        else
        {
            _S200 = u32(0);
        }
        (*r_3)[u32(0)] = _S200;
        if((x0_0 + u32(1)) < width_1)
        {
            var _S202 : u32 = RWNarrow_operatorx5Bx5D_get_0(o0_0 + x0_0 + u32(1));
            _S200 = _S202;
        }
        else
        {
            _S200 = u32(0);
        }
        (*r_3)[u32(1)] = _S200;
        if((x0_0 + u32(2)) < width_1)
        {
            var _S203 : u32 = RWNarrow_operatorx5Bx5D_get_0(o0_0 + x0_0 + u32(2));
            _S200 = _S203;
        }
        else
        {
            _S200 = u32(0);
        }
        (*r_3)[u32(2)] = _S200;
        if((x0_0 + u32(3)) < width_1)
        {
            var _S204 : u32 = RWNarrow_operatorx5Bx5D_get_0(o0_0 + x0_0 + u32(3));
            _S200 = _S204;
        }
        else
        {
            _S200 = u32(0);
        }
        (*r_3)[u32(3)] = _S200;
        if((x0_0 + u32(4)) < width_1)
        {
            var _S205 : u32 = RWNarrow_operatorx5Bx5D_get_0(o0_0 + x0_0 + u32(4));
            _S200 = _S205;
        }
        else
        {
            _S200 = u32(0);
        }
        (*r_3)[u32(4)] = _S200;
        if((x0_0 + u32(5)) < width_1)
        {
            var _S206 : u32 = RWNarrow_operatorx5Bx5D_get_0(o0_0 + x0_0 + u32(5));
            _S200 = _S206;
        }
        else
        {
            _S200 = u32(0);
        }
        (*r_3)[u32(5)] = _S200;
        if((x0_0 + u32(6)) < width_1)
        {
            var _S207 : u32 = RWNarrow_operatorx5Bx5D_get_0(o0_0 + x0_0 + u32(6));
            _S200 = _S207;
        }
        else
        {
            _S200 = u32(0);
        }
        (*r_3)[u32(6)] = _S200;
        if((x0_0 + u32(7)) < width_1)
        {
            var _S208 : u32 = RWNarrow_operatorx5Bx5D_get_0(o0_0 + x0_0 + u32(7));
            _S200 = _S208;
        }
        else
        {
            _S200 = u32(0);
        }
        (*r_3)[u32(7)] = _S200;
    }
    return;
}

fn store_row_0( o0_1 : u32,  x0_1 : u32,  width_2 : u32,  r_4 : array<u32, i32(8)>)
{
    var _S209 : bool;
    if((x0_1 + u32(8)) <= width_2)
    {
        _S209 = aligned_run_0(o0_1 + x0_1);
    }
    else
    {
        _S209 = false;
    }
    if(_S209)
    {
        store_run_0(o0_1 + x0_1, r_4);
    }
    else
    {
        if(x0_1 < width_2)
        {
            var a_22 : u32 = (o0_1 + x0_1) * u32(2);
            var shift_10 : u32 = ((a_22 & (u32(3)))) * u32(8);
            var mask_10 : u32 = narrow_mask_0();
            var _S210 : u32 = (a_22 >> (u32(2)));
            var _S211 : u32 = atomicAnd(&(output_word_0[_S210]), ~((mask_10 << (shift_10))));
            var _S212 : u32 = atomicOr(&(output_word_0[_S210]), ((((r_4[u32(0)]) & (mask_10))) << (shift_10)));
        }
        if((x0_1 + u32(1)) < width_2)
        {
            var a_23 : u32 = (o0_1 + x0_1 + u32(1)) * u32(2);
            var shift_11 : u32 = ((a_23 & (u32(3)))) * u32(8);
            var mask_11 : u32 = narrow_mask_0();
            var _S213 : u32 = (a_23 >> (u32(2)));
            var _S214 : u32 = atomicAnd(&(output_word_0[_S213]), ~((mask_11 << (shift_11))));
            var _S215 : u32 = atomicOr(&(output_word_0[_S213]), ((((r_4[u32(1)]) & (mask_11))) << (shift_11)));
        }
        if((x0_1 + u32(2)) < width_2)
        {
            var a_24 : u32 = (o0_1 + x0_1 + u32(2)) * u32(2);
            var shift_12 : u32 = ((a_24 & (u32(3)))) * u32(8);
            var mask_12 : u32 = narrow_mask_0();
            var _S216 : u32 = (a_24 >> (u32(2)));
            var _S217 : u32 = atomicAnd(&(output_word_0[_S216]), ~((mask_12 << (shift_12))));
            var _S218 : u32 = atomicOr(&(output_word_0[_S216]), ((((r_4[u32(2)]) & (mask_12))) << (shift_12)));
        }
        if((x0_1 + u32(3)) < width_2)
        {
            var a_25 : u32 = (o0_1 + x0_1 + u32(3)) * u32(2);
            var shift_13 : u32 = ((a_25 & (u32(3)))) * u32(8);
            var mask_13 : u32 = narrow_mask_0();
            var _S219 : u32 = (a_25 >> (u32(2)));
            var _S220 : u32 = atomicAnd(&(output_word_0[_S219]), ~((mask_13 << (shift_13))));
            var _S221 : u32 = atomicOr(&(output_word_0[_S219]), ((((r_4[u32(3)]) & (mask_13))) << (shift_13)));
        }
        if((x0_1 + u32(4)) < width_2)
        {
            var a_26 : u32 = (o0_1 + x0_1 + u32(4)) * u32(2);
            var shift_14 : u32 = ((a_26 & (u32(3)))) * u32(8);
            var mask_14 : u32 = narrow_mask_0();
            var _S222 : u32 = (a_26 >> (u32(2)));
            var _S223 : u32 = atomicAnd(&(output_word_0[_S222]), ~((mask_14 << (shift_14))));
            var _S224 : u32 = atomicOr(&(output_word_0[_S222]), ((((r_4[u32(4)]) & (mask_14))) << (shift_14)));
        }
        if((x0_1 + u32(5)) < width_2)
        {
            var a_27 : u32 = (o0_1 + x0_1 + u32(5)) * u32(2);
            var shift_15 : u32 = ((a_27 & (u32(3)))) * u32(8);
            var mask_15 : u32 = narrow_mask_0();
            var _S225 : u32 = (a_27 >> (u32(2)));
            var _S226 : u32 = atomicAnd(&(output_word_0[_S225]), ~((mask_15 << (shift_15))));
            var _S227 : u32 = atomicOr(&(output_word_0[_S225]), ((((r_4[u32(5)]) & (mask_15))) << (shift_15)));
        }
        if((x0_1 + u32(6)) < width_2)
        {
            var a_28 : u32 = (o0_1 + x0_1 + u32(6)) * u32(2);
            var shift_16 : u32 = ((a_28 & (u32(3)))) * u32(8);
            var mask_16 : u32 = narrow_mask_0();
            var _S228 : u32 = (a_28 >> (u32(2)));
            var _S229 : u32 = atomicAnd(&(output_word_0[_S228]), ~((mask_16 << (shift_16))));
            var _S230 : u32 = atomicOr(&(output_word_0[_S228]), ((((r_4[u32(6)]) & (mask_16))) << (shift_16)));
        }
        if((x0_1 + u32(7)) < width_2)
        {
            var a_29 : u32 = (o0_1 + x0_1 + u32(7)) * u32(2);
            var shift_17 : u32 = ((a_29 & (u32(3)))) * u32(8);
            var mask_17 : u32 = narrow_mask_0();
            var _S231 : u32 = (a_29 >> (u32(2)));
            var _S232 : u32 = atomicAnd(&(output_word_0[_S231]), ~((mask_17 << (shift_17))));
            var _S233 : u32 = atomicOr(&(output_word_0[_S231]), ((((r_4[u32(7)]) & (mask_17))) << (shift_17)));
        }
    }
    return;
}

@compute
@workgroup_size(128, 1, 1)
fn scan_planes(@builtin(workgroup_id) group_3 : vec3<u32>, @builtin(local_invocation_id) thread_3 : vec3<u32>)
{
    var _S234 : u32 = thread_3.x;
    var t_2 : u32 = _S234 % u32(32);
    var task_0 : plane_task_std430_0 = planes_0[(group_3.x + groupBase_0.x_0) * u32(4) + _S234 / u32(32)];
    var _S235 : bool;
    if((task_0.width_0) > u32(256))
    {
        _S235 = true;
    }
    else
    {
        _S235 = (task_0.rows_0) == u32(0);
    }
    if(_S235)
    {
        return;
    }
    var x0_2 : u32 = t_2 * u32(8);
    var column_0 : array<u32, i32(8)>;
    var next_0 : array<u32, i32(8)>;
    column_0[u32(0)] = u32(0);
    column_0[u32(1)] = u32(0);
    column_0[u32(2)] = u32(0);
    column_0[u32(3)] = u32(0);
    column_0[u32(4)] = u32(0);
    column_0[u32(5)] = u32(0);
    column_0[u32(6)] = u32(0);
    column_0[u32(7)] = u32(0);
    load_row_0(task_0.outBase_3, x0_2, task_0.width_0, &(next_0));
    var y_0 : u32 = u32(0);
    loop
    {
        if(y_0 < (task_0.rows_0))
        {
        }
        else
        {
            break;
        }
        var o0_2 : u32 = task_0.outBase_3 + y_0 * task_0.width_0;
        var r_5 : array<u32, i32(8)>;
        r_5[u32(0)] = next_0[u32(0)];
        r_5[u32(1)] = next_0[u32(1)];
        r_5[u32(2)] = next_0[u32(2)];
        r_5[u32(3)] = next_0[u32(3)];
        r_5[u32(4)] = next_0[u32(4)];
        r_5[u32(5)] = next_0[u32(5)];
        r_5[u32(6)] = next_0[u32(6)];
        r_5[u32(7)] = next_0[u32(7)];
        var _S236 : u32 = y_0 + u32(1);
        if(_S236 < (task_0.rows_0))
        {
            load_row_0(o0_2 + task_0.width_0, x0_2, task_0.width_0, &(next_0));
        }
        var local_0 : u32 = r_5[u32(0)] + r_5[u32(1)];
        var local_1 : u32 = local_0 + r_5[u32(2)];
        var local_2 : u32 = local_1 + r_5[u32(3)];
        var local_3 : u32 = local_2 + r_5[u32(4)];
        var local_4 : u32 = local_3 + r_5[u32(5)];
        var local_5 : u32 = local_4 + r_5[u32(6)];
        var local_6 : u32 = local_5 + r_5[u32(7)];
        var _S237 : u32 = subgroupExclusiveAdd(local_6);
        var _S238 : u32 = column_0[u32(0)] + (r_5[u32(0)] + _S237);
        column_0[u32(0)] = _S238;
        r_5[u32(0)] = _S238;
        var _S239 : u32 = column_0[u32(1)] + (local_0 + _S237);
        column_0[u32(1)] = _S239;
        r_5[u32(1)] = _S239;
        var _S240 : u32 = column_0[u32(2)] + (local_1 + _S237);
        column_0[u32(2)] = _S240;
        r_5[u32(2)] = _S240;
        var _S241 : u32 = column_0[u32(3)] + (local_2 + _S237);
        column_0[u32(3)] = _S241;
        r_5[u32(3)] = _S241;
        var _S242 : u32 = column_0[u32(4)] + (local_3 + _S237);
        column_0[u32(4)] = _S242;
        r_5[u32(4)] = _S242;
        var _S243 : u32 = column_0[u32(5)] + (local_4 + _S237);
        column_0[u32(5)] = _S243;
        r_5[u32(5)] = _S243;
        var _S244 : u32 = column_0[u32(6)] + (local_5 + _S237);
        column_0[u32(6)] = _S244;
        r_5[u32(6)] = _S244;
        var _S245 : u32 = column_0[u32(7)] + (local_6 + _S237);
        column_0[u32(7)] = _S245;
        r_5[u32(7)] = _S245;
        store_row_0(o0_2, x0_2, task_0.width_0, r_5);
        y_0 = _S236;
    }
    return;
}

@compute
@workgroup_size(128, 1, 1)
fn scan_rows(@builtin(workgroup_id) group_4 : vec3<u32>, @builtin(local_invocation_id) thread_4 : vec3<u32>)
{
    var _S246 : u32 = thread_4.x;
    var _S247 : u32 = _S246 % u32(32);
    var task_1 : plane_task_std430_0 = planes_0[group_4.x + groupBase_0.x_0];
    var y_1 : u32 = group_4.y * u32(4) + _S246 / u32(32);
    var _S248 : bool;
    if((task_1.width_0) <= u32(256))
    {
        _S248 = true;
    }
    else
    {
        _S248 = (task_1.firstColumn_0) != u32(0);
    }
    if(_S248)
    {
        _S248 = true;
    }
    else
    {
        _S248 = y_1 >= (task_1.rows_0);
    }
    if(_S248)
    {
        return;
    }
    var _S249 : u32 = task_1.outBase_3 + y_1 * task_1.width_0;
    var _S250 : u32 = (task_1.width_0 + u32(256) - u32(1)) / u32(256);
    var segment_0 : u32 = u32(0);
    var rowCarry_0 : u32 = u32(0);
    loop
    {
        if(segment_0 < _S250)
        {
        }
        else
        {
            break;
        }
        var xs_0 : u32 = segment_0 * u32(256) + _S247 * u32(8);
        var r_6 : array<u32, i32(8)>;
        load_row_0(_S249, xs_0, task_1.width_0, &(r_6));
        var local_7 : u32 = r_6[u32(0)] + r_6[u32(1)];
        var local_8 : u32 = local_7 + r_6[u32(2)];
        var local_9 : u32 = local_8 + r_6[u32(3)];
        var local_10 : u32 = local_9 + r_6[u32(4)];
        var local_11 : u32 = local_10 + r_6[u32(5)];
        var local_12 : u32 = local_11 + r_6[u32(6)];
        var local_13 : u32 = local_12 + r_6[u32(7)];
        var _S251 : u32 = subgroupExclusiveAdd(local_13);
        var _S252 : u32 = _S251 + rowCarry_0;
        var _S253 : u32 = subgroupAdd(local_13);
        var rowCarry_1 : u32 = rowCarry_0 + _S253;
        r_6[u32(0)] = r_6[u32(0)] + _S252;
        r_6[u32(1)] = local_7 + _S252;
        r_6[u32(2)] = local_8 + _S252;
        r_6[u32(3)] = local_9 + _S252;
        r_6[u32(4)] = local_10 + _S252;
        r_6[u32(5)] = local_11 + _S252;
        r_6[u32(6)] = local_12 + _S252;
        r_6[u32(7)] = local_13 + _S252;
        store_row_0(_S249, xs_0, task_1.width_0, r_6);
        segment_0 = segment_0 + u32(1);
        rowCarry_0 = rowCarry_1;
    }
    return;
}

@compute
@workgroup_size(128, 1, 1)
fn scan_columns(@builtin(workgroup_id) group_5 : vec3<u32>, @builtin(local_invocation_id) thread_5 : vec3<u32>)
{
    var task_2 : plane_task_std430_0 = planes_0[group_5.x + groupBase_0.x_0];
    var x_1 : u32 = task_2.firstColumn_0 + group_5.y * u32(128) + thread_5.x;
    var _S254 : bool;
    if((task_2.width_0) <= u32(256))
    {
        _S254 = true;
    }
    else
    {
        _S254 = x_1 >= (task_2.width_0);
    }
    if(_S254)
    {
        return;
    }
    var y_2 : u32 = u32(0);
    var carry_5 : u32 = u32(0);
    loop
    {
        if(y_2 < (task_2.rows_0))
        {
        }
        else
        {
            break;
        }
        var o_0 : u32 = task_2.outBase_3 + y_2 * task_2.width_0 + x_1;
        var _S255 : u32 = RWNarrow_operatorx5Bx5D_get_0(o_0);
        var carry_6 : u32 = carry_5 + _S255;
        var a_30 : u32 = o_0 * u32(2);
        var shift_18 : u32 = ((a_30 & (u32(3)))) * u32(8);
        var mask_18 : u32 = narrow_mask_0();
        var _S256 : u32 = (a_30 >> (u32(2)));
        var _S257 : u32 = atomicAnd(&(output_word_0[_S256]), ~((mask_18 << (shift_18))));
        var _S258 : u32 = atomicOr(&(output_word_0[_S256]), (((carry_6 & (mask_18))) << (shift_18)));
        y_2 = y_2 + u32(1);
        carry_5 = carry_6;
    }
    return;
}

