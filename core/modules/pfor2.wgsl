// unpack_blocks 0r 1w 3r
diagnostic(off, subgroup_uniformity);
enable subgroups;
struct GroupBase_std140_0
{
    @align(16) x_0 : u32,
};

@binding(0) @group(1) var<uniform> groupBase_0 : GroupBase_std140_0;
struct block_task_std430_0
{
    @align(4) payOff_0 : u32,
    @align(4) outBase_0 : u32,
    @align(4) count_0 : u32,
    @align(4) pad_0 : u32,
};

@binding(3) @group(0) var<storage, read> blocks_0 : array<block_task_std430_0>;

@binding(0) @group(0) var<storage, read> payload_0 : array<u32>;

@binding(1) @group(0) var<storage, read_write> output_word_0 : array<atomic<u32>>;

fn narrow_mask_0() -> u32
{
    return u32(65535);
}

fn load8_0( a_0 : u32) -> u32
{
    var _S1 : u32 = payload_0[(u32(i32((a_0 & (u32(4294967292))))))/4];
    return (((_S1 >> ((((a_0 & (u32(3)))) * u32(8))))) & (u32(255)));
}

fn load32_0( a_1 : u32) -> u32
{
    var shift_0 : u32 = ((a_1 & (u32(3)))) * u32(8);
    var _S2 : u32 = (a_1 & (u32(4294967292)));
    var _S3 : u32 = payload_0[(u32(i32(_S2)))/4];
    if(shift_0 == u32(0))
    {
        return _S3;
    }
    var _S4 : u32 = payload_0[(u32(i32(_S2 + u32(4))))/4];
    return (((_S3 >> (shift_0))) | (((_S4 << ((u32(32) - shift_0))))));
}

fn low_mask_0( b_0 : u32) -> u32
{
    var _S5 : u32;
    if(b_0 >= u32(32))
    {
        _S5 = u32(4294967295);
    }
    else
    {
        _S5 = ((u32(1) << (b_0))) - u32(1);
    }
    return _S5;
}

fn load128_0( a_2 : u32,  w_0 : ptr<function, array<u32, i32(4)>>)
{
    var base_0 : u32 = (a_2 & (u32(4294967292)));
    var shift_1 : u32 = ((a_2 & (u32(3)))) * u32(8);
    var _S6 : u32 = payload_0[(base_0)/4];
    var _S7 : u32 = payload_0[(base_0 + u32(4))/4];
    var _S8 : u32 = payload_0[(base_0 + u32(8))/4];
    var _S9 : u32 = payload_0[(base_0 + u32(12))/4];
    var _S10 : u32 = payload_0[(u32(i32(base_0 + u32(16))))/4];
    if(shift_1 == u32(0))
    {
        (*w_0)[i32(0)] = _S6;
        (*w_0)[i32(1)] = _S7;
        (*w_0)[i32(2)] = _S8;
        (*w_0)[i32(3)] = _S9;
        return;
    }
    var _S11 : u32 = u32(32) - shift_1;
    (*w_0)[i32(0)] = (((_S6 >> (shift_1))) | (((_S7 << (_S11)))));
    (*w_0)[i32(1)] = (((_S7 >> (shift_1))) | (((_S8 << (_S11)))));
    (*w_0)[i32(2)] = (((_S8 >> (shift_1))) | (((_S9 << (_S11)))));
    (*w_0)[i32(3)] = (((_S9 >> (shift_1))) | (((_S10 << (_S11)))));
    return;
}

fn body_word_0( row_0 : array<u32, i32(8)>,  c_0 : u32) -> u32
{
    return ((((row_0[(c_0 >> (u32(1)))]) >> ((((c_0 & (u32(1)))) * u32(16))))) & (u32(65535)));
}

fn pfor_lane_0( base_1 : u32,  t_0 : u32,  v_0 : ptr<function, array<u32, i32(8)>>)
{
    var b_1 : u32 = load8_0(base_1);
    var nexc_0 : u32 = load8_0(base_1 + u32(1));
    var bitmap_0 : array<u32, i32(8)>;
    bitmap_0[u32(0)] = u32(0);
    bitmap_0[u32(1)] = u32(0);
    bitmap_0[u32(2)] = u32(0);
    bitmap_0[u32(3)] = u32(0);
    bitmap_0[u32(4)] = u32(0);
    bitmap_0[u32(5)] = u32(0);
    bitmap_0[u32(6)] = u32(0);
    bitmap_0[u32(7)] = u32(0);
    var _S12 : u32 = base_1 + u32(2);
    var body_0 : u32;
    var eb_0 : u32;
    var excStart_0 : u32;
    var rank_0 : u32;
    var off_0 : u32;
    if(nexc_0 != u32(0))
    {
        var ebMode_0 : u32 = load8_0(_S12);
        var eb_1 : u32 = (ebMode_0 & (u32(127)));
        var posStart_0 : u32 = base_1 + u32(3);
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
            var _S13 : u32 = subgroupShuffle(body_0, i32(0));
            bitmap_0[u32(0)] = _S13;
            var _S14 : u32 = subgroupShuffle(body_0, i32(1));
            bitmap_0[u32(1)] = _S14;
            var _S15 : u32 = subgroupShuffle(body_0, i32(2));
            bitmap_0[u32(2)] = _S15;
            var _S16 : u32 = subgroupShuffle(body_0, i32(3));
            bitmap_0[u32(3)] = _S16;
            var _S17 : u32 = subgroupShuffle(body_0, i32(4));
            bitmap_0[u32(4)] = _S17;
            var _S18 : u32 = subgroupShuffle(body_0, i32(5));
            bitmap_0[u32(5)] = _S18;
            var _S19 : u32 = subgroupShuffle(body_0, i32(6));
            bitmap_0[u32(6)] = _S19;
            var _S20 : u32 = subgroupShuffle(body_0, i32(7));
            bitmap_0[u32(7)] = _S20;
            body_0 = posStart_0 + u32(32);
        }
        else
        {
            var _S21 : u32 = (nexc_0 + u32(32) - u32(1)) / u32(32);
            body_0 = u32(0);
            loop
            {
                if(body_0 < _S21)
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
                var _S22 : u32 = (eb_0 >> (u32(5)));
                if(_S22 == u32(0))
                {
                    excStart_0 = (u32(1) << (((eb_0 & (u32(31))))));
                }
                else
                {
                    excStart_0 = u32(0);
                }
                var _S23 : u32 = subgroupOr(excStart_0);
                bitmap_0[u32(0)] = ((bitmap_0[u32(0)]) | (_S23));
                if(_S22 == u32(1))
                {
                    rank_0 = (u32(1) << (((eb_0 & (u32(31))))));
                }
                else
                {
                    rank_0 = u32(0);
                }
                var _S24 : u32 = subgroupOr(rank_0);
                bitmap_0[u32(1)] = ((bitmap_0[u32(1)]) | (_S24));
                if(_S22 == u32(2))
                {
                    off_0 = (u32(1) << (((eb_0 & (u32(31))))));
                }
                else
                {
                    off_0 = u32(0);
                }
                var _S25 : u32 = subgroupOr(off_0);
                bitmap_0[u32(2)] = ((bitmap_0[u32(2)]) | (_S25));
                var _S26 : u32;
                if(_S22 == u32(3))
                {
                    _S26 = (u32(1) << (((eb_0 & (u32(31))))));
                }
                else
                {
                    _S26 = u32(0);
                }
                var _S27 : u32 = subgroupOr(_S26);
                bitmap_0[u32(3)] = ((bitmap_0[u32(3)]) | (_S27));
                var _S28 : u32;
                if(_S22 == u32(4))
                {
                    _S28 = (u32(1) << (((eb_0 & (u32(31))))));
                }
                else
                {
                    _S28 = u32(0);
                }
                var _S29 : u32 = subgroupOr(_S28);
                bitmap_0[u32(4)] = ((bitmap_0[u32(4)]) | (_S29));
                var _S30 : u32;
                if(_S22 == u32(5))
                {
                    _S30 = (u32(1) << (((eb_0 & (u32(31))))));
                }
                else
                {
                    _S30 = u32(0);
                }
                var _S31 : u32 = subgroupOr(_S30);
                bitmap_0[u32(5)] = ((bitmap_0[u32(5)]) | (_S31));
                var _S32 : u32;
                if(_S22 == u32(6))
                {
                    _S32 = (u32(1) << (((eb_0 & (u32(31))))));
                }
                else
                {
                    _S32 = u32(0);
                }
                var _S33 : u32 = subgroupOr(_S32);
                bitmap_0[u32(6)] = ((bitmap_0[u32(6)]) | (_S33));
                var _S34 : u32;
                if(_S22 == u32(7))
                {
                    _S34 = (u32(1) << (((eb_0 & (u32(31))))));
                }
                else
                {
                    _S34 = u32(0);
                }
                var _S35 : u32 = subgroupOr(_S34);
                bitmap_0[u32(7)] = ((bitmap_0[u32(7)]) | (_S35));
                body_0 = body_0 + u32(1);
            }
            body_0 = posStart_0 + nexc_0;
        }
        var _S36 : u32 = body_0;
        body_0 = body_0 + (((nexc_0 * eb_1 + u32(7)) >> (u32(3))));
        eb_0 = eb_1;
        excStart_0 = _S36;
    }
    else
    {
        body_0 = _S12;
        eb_0 = u32(0);
        excStart_0 = _S12;
    }
    var i0_0 : u32 = t_0 * u32(8);
    var _S37 : u32 = (t_0 >> (u32(2)));
    var _S38 : u32 = ((t_0 & (u32(3)))) * u32(8);
    var _S39 : u32 = ((((bitmap_0[_S37]) >> (_S38))) & (u32(255)));
    if(u32(0) < _S37)
    {
        rank_0 = countOneBits(bitmap_0[u32(0)]);
    }
    else
    {
        rank_0 = u32(0);
    }
    if(u32(1) < _S37)
    {
        rank_0 = rank_0 + countOneBits(bitmap_0[u32(1)]);
    }
    if(u32(2) < _S37)
    {
        rank_0 = rank_0 + countOneBits(bitmap_0[u32(2)]);
    }
    if(u32(3) < _S37)
    {
        rank_0 = rank_0 + countOneBits(bitmap_0[u32(3)]);
    }
    if(u32(4) < _S37)
    {
        rank_0 = rank_0 + countOneBits(bitmap_0[u32(4)]);
    }
    if(u32(5) < _S37)
    {
        rank_0 = rank_0 + countOneBits(bitmap_0[u32(5)]);
    }
    if(u32(6) < _S37)
    {
        rank_0 = rank_0 + countOneBits(bitmap_0[u32(6)]);
    }
    if(u32(7) < _S37)
    {
        rank_0 = rank_0 + countOneBits(bitmap_0[u32(7)]);
    }
    var rank_1 : u32 = rank_0 + countOneBits(((bitmap_0[_S37]) & ((low_mask_0(_S38)))));
    var row_1 : array<u32, i32(8)>;
    row_1[u32(0)] = u32(0);
    row_1[u32(1)] = u32(0);
    row_1[u32(2)] = u32(0);
    row_1[u32(3)] = u32(0);
    row_1[u32(4)] = u32(0);
    row_1[u32(5)] = u32(0);
    row_1[u32(6)] = u32(0);
    row_1[u32(7)] = u32(0);
    if(b_1 != u32(0))
    {
        var bitpos_0 : u32 = i0_0 / u32(8) * b_1;
        var off_1 : u32 = bitpos_0 % u32(16);
        var a_3 : u32 = body_0 + bitpos_0 / u32(16) * u32(16) + i0_0 % u32(8) * u32(2);
        var w_1 : array<u32, i32(4)>;
        load128_0(a_3, &(w_1));
        row_1[i32(0)] = w_1[i32(0)];
        row_1[i32(1)] = w_1[i32(1)];
        row_1[i32(2)] = w_1[i32(2)];
        row_1[i32(3)] = w_1[i32(3)];
        if((off_1 + b_1) > u32(16))
        {
            load128_0(a_3 + u32(16), &(w_1));
            row_1[i32(4)] = w_1[i32(0)];
            row_1[i32(5)] = w_1[i32(1)];
            row_1[i32(6)] = w_1[i32(2)];
            row_1[i32(7)] = w_1[i32(3)];
        }
        off_0 = off_1;
    }
    else
    {
        off_0 = u32(0);
    }
    var _S40 : u32 = low_mask_0(b_1);
    (*v_0)[u32(0)] = ((((((body_word_0(row_1, u32(0))) | ((((body_word_0(row_1, u32(8))) << (u32(16))))))) >> (off_0))) & (_S40));
    (*v_0)[u32(1)] = ((((((body_word_0(row_1, u32(1))) | ((((body_word_0(row_1, u32(9))) << (u32(16))))))) >> (off_0))) & (_S40));
    (*v_0)[u32(2)] = ((((((body_word_0(row_1, u32(2))) | ((((body_word_0(row_1, u32(10))) << (u32(16))))))) >> (off_0))) & (_S40));
    (*v_0)[u32(3)] = ((((((body_word_0(row_1, u32(3))) | ((((body_word_0(row_1, u32(11))) << (u32(16))))))) >> (off_0))) & (_S40));
    (*v_0)[u32(4)] = ((((((body_word_0(row_1, u32(4))) | ((((body_word_0(row_1, u32(12))) << (u32(16))))))) >> (off_0))) & (_S40));
    (*v_0)[u32(5)] = ((((((body_word_0(row_1, u32(5))) | ((((body_word_0(row_1, u32(13))) << (u32(16))))))) >> (off_0))) & (_S40));
    (*v_0)[u32(6)] = ((((((body_word_0(row_1, u32(6))) | ((((body_word_0(row_1, u32(14))) << (u32(16))))))) >> (off_0))) & (_S40));
    (*v_0)[u32(7)] = ((((((body_word_0(row_1, u32(7))) | ((((body_word_0(row_1, u32(15))) << (u32(16))))))) >> (off_0))) & (_S40));
    if(((((_S39 >> (u32(0)))) & (u32(1)))) != u32(0))
    {
        var bitpos_1 : u32 = (rank_1 + countOneBits((_S39 & ((low_mask_0(u32(0))))))) * eb_0;
        (*v_0)[u32(0)] = (((*v_0)[u32(0)]) | ((((((((load32_0(excStart_0 + ((bitpos_1 >> (u32(3)))))) >> (((bitpos_1 & (u32(7))))))) & ((low_mask_0(eb_0))))) << (b_1)))));
    }
    if(((((_S39 >> (u32(1)))) & (u32(1)))) != u32(0))
    {
        var bitpos_2 : u32 = (rank_1 + countOneBits((_S39 & ((low_mask_0(u32(1))))))) * eb_0;
        (*v_0)[u32(1)] = (((*v_0)[u32(1)]) | ((((((((load32_0(excStart_0 + ((bitpos_2 >> (u32(3)))))) >> (((bitpos_2 & (u32(7))))))) & ((low_mask_0(eb_0))))) << (b_1)))));
    }
    if(((((_S39 >> (u32(2)))) & (u32(1)))) != u32(0))
    {
        var bitpos_3 : u32 = (rank_1 + countOneBits((_S39 & ((low_mask_0(u32(2))))))) * eb_0;
        (*v_0)[u32(2)] = (((*v_0)[u32(2)]) | ((((((((load32_0(excStart_0 + ((bitpos_3 >> (u32(3)))))) >> (((bitpos_3 & (u32(7))))))) & ((low_mask_0(eb_0))))) << (b_1)))));
    }
    if(((((_S39 >> (u32(3)))) & (u32(1)))) != u32(0))
    {
        var bitpos_4 : u32 = (rank_1 + countOneBits((_S39 & ((low_mask_0(u32(3))))))) * eb_0;
        (*v_0)[u32(3)] = (((*v_0)[u32(3)]) | ((((((((load32_0(excStart_0 + ((bitpos_4 >> (u32(3)))))) >> (((bitpos_4 & (u32(7))))))) & ((low_mask_0(eb_0))))) << (b_1)))));
    }
    if(((((_S39 >> (u32(4)))) & (u32(1)))) != u32(0))
    {
        var bitpos_5 : u32 = (rank_1 + countOneBits((_S39 & ((low_mask_0(u32(4))))))) * eb_0;
        (*v_0)[u32(4)] = (((*v_0)[u32(4)]) | ((((((((load32_0(excStart_0 + ((bitpos_5 >> (u32(3)))))) >> (((bitpos_5 & (u32(7))))))) & ((low_mask_0(eb_0))))) << (b_1)))));
    }
    if(((((_S39 >> (u32(5)))) & (u32(1)))) != u32(0))
    {
        var bitpos_6 : u32 = (rank_1 + countOneBits((_S39 & ((low_mask_0(u32(5))))))) * eb_0;
        (*v_0)[u32(5)] = (((*v_0)[u32(5)]) | ((((((((load32_0(excStart_0 + ((bitpos_6 >> (u32(3)))))) >> (((bitpos_6 & (u32(7))))))) & ((low_mask_0(eb_0))))) << (b_1)))));
    }
    if(((((_S39 >> (u32(6)))) & (u32(1)))) != u32(0))
    {
        var bitpos_7 : u32 = (rank_1 + countOneBits((_S39 & ((low_mask_0(u32(6))))))) * eb_0;
        (*v_0)[u32(6)] = (((*v_0)[u32(6)]) | ((((((((load32_0(excStart_0 + ((bitpos_7 >> (u32(3)))))) >> (((bitpos_7 & (u32(7))))))) & ((low_mask_0(eb_0))))) << (b_1)))));
    }
    if(((((_S39 >> (u32(7)))) & (u32(1)))) != u32(0))
    {
        var bitpos_8 : u32 = (rank_1 + countOneBits((_S39 & ((low_mask_0(u32(7))))))) * eb_0;
        (*v_0)[u32(7)] = (((*v_0)[u32(7)]) | ((((((((load32_0(excStart_0 + ((bitpos_8 >> (u32(3)))))) >> (((bitpos_8 & (u32(7))))))) & ((low_mask_0(eb_0))))) << (b_1)))));
    }
    return;
}

fn aligned_run_0( elt_0 : u32) -> bool
{
    return (((elt_0 * u32(2)) & (u32(15)))) == u32(0);
}

fn RWNarrow_Store_0( _S41 : u32,  _S42 : u32)
{
    atomicStore(&(output_word_0[(_S41 >> (u32(2)))]), _S42);
    return;
}

fn RWNarrow_Store2_0( _S43 : u32,  _S44 : vec2<u32>)
{
    RWNarrow_Store_0(_S43, _S44.x);
    RWNarrow_Store_0(_S43 + u32(4), _S44.y);
    return;
}

fn RWNarrow_Store4_0( _S45 : u32,  _S46 : vec4<u32>)
{
    RWNarrow_Store2_0(_S45, _S46.xy);
    RWNarrow_Store2_0(_S45 + u32(8), _S46.zw);
    return;
}

fn store_run_0( elt_1 : u32,  v_1 : array<u32, i32(8)>)
{
    RWNarrow_Store4_0(elt_1 * u32(2), vec4<u32>(((((v_1[i32(0)]) & (u32(65535)))) | ((((v_1[i32(1)]) << (u32(16)))))), ((((v_1[i32(2)]) & (u32(65535)))) | ((((v_1[i32(3)]) << (u32(16)))))), ((((v_1[i32(4)]) & (u32(65535)))) | ((((v_1[i32(5)]) << (u32(16)))))), ((((v_1[i32(6)]) & (u32(65535)))) | ((((v_1[i32(7)]) << (u32(16))))))));
    return;
}

@compute
@workgroup_size(128, 1, 1)
fn unpack_blocks(@builtin(workgroup_id) group_0 : vec3<u32>, @builtin(local_invocation_id) thread_0 : vec3<u32>)
{
    var _S47 : u32 = thread_0.x;
    var t_1 : u32 = _S47 % u32(32);
    var task_0 : block_task_std430_0 = blocks_0[(group_0.x + groupBase_0.x_0) * u32(4) + _S47 / u32(32)];
    var v_2 : array<u32, i32(8)>;
    pfor_lane_0(task_0.payOff_0, t_1, &(v_2));
    var i0_1 : u32 = t_1 * u32(8);
    var elt_2 : u32 = task_0.outBase_0 + i0_1;
    var _S48 : bool;
    if((i0_1 + u32(8)) <= (task_0.count_0))
    {
        _S48 = aligned_run_0(elt_2);
    }
    else
    {
        _S48 = false;
    }
    if(_S48)
    {
        store_run_0(elt_2, v_2);
    }
    else
    {
        if(i0_1 < (task_0.count_0))
        {
            var _S49 : u32 = v_2[u32(0)];
            var a_4 : u32 = elt_2 * u32(2);
            var shift_2 : u32 = ((a_4 & (u32(3)))) * u32(8);
            var mask_0 : u32 = narrow_mask_0();
            var _S50 : u32 = (a_4 >> (u32(2)));
            var _S51 : u32 = atomicAnd(&(output_word_0[_S50]), ~((mask_0 << (shift_2))));
            var _S52 : u32 = atomicOr(&(output_word_0[_S50]), (((_S49 & (mask_0))) << (shift_2)));
        }
        if((i0_1 + u32(1)) < (task_0.count_0))
        {
            var _S53 : u32 = v_2[u32(1)];
            var a_5 : u32 = (elt_2 + u32(1)) * u32(2);
            var shift_3 : u32 = ((a_5 & (u32(3)))) * u32(8);
            var mask_1 : u32 = narrow_mask_0();
            var _S54 : u32 = (a_5 >> (u32(2)));
            var _S55 : u32 = atomicAnd(&(output_word_0[_S54]), ~((mask_1 << (shift_3))));
            var _S56 : u32 = atomicOr(&(output_word_0[_S54]), (((_S53 & (mask_1))) << (shift_3)));
        }
        if((i0_1 + u32(2)) < (task_0.count_0))
        {
            var _S57 : u32 = v_2[u32(2)];
            var a_6 : u32 = (elt_2 + u32(2)) * u32(2);
            var shift_4 : u32 = ((a_6 & (u32(3)))) * u32(8);
            var mask_2 : u32 = narrow_mask_0();
            var _S58 : u32 = (a_6 >> (u32(2)));
            var _S59 : u32 = atomicAnd(&(output_word_0[_S58]), ~((mask_2 << (shift_4))));
            var _S60 : u32 = atomicOr(&(output_word_0[_S58]), (((_S57 & (mask_2))) << (shift_4)));
        }
        if((i0_1 + u32(3)) < (task_0.count_0))
        {
            var _S61 : u32 = v_2[u32(3)];
            var a_7 : u32 = (elt_2 + u32(3)) * u32(2);
            var shift_5 : u32 = ((a_7 & (u32(3)))) * u32(8);
            var mask_3 : u32 = narrow_mask_0();
            var _S62 : u32 = (a_7 >> (u32(2)));
            var _S63 : u32 = atomicAnd(&(output_word_0[_S62]), ~((mask_3 << (shift_5))));
            var _S64 : u32 = atomicOr(&(output_word_0[_S62]), (((_S61 & (mask_3))) << (shift_5)));
        }
        if((i0_1 + u32(4)) < (task_0.count_0))
        {
            var _S65 : u32 = v_2[u32(4)];
            var a_8 : u32 = (elt_2 + u32(4)) * u32(2);
            var shift_6 : u32 = ((a_8 & (u32(3)))) * u32(8);
            var mask_4 : u32 = narrow_mask_0();
            var _S66 : u32 = (a_8 >> (u32(2)));
            var _S67 : u32 = atomicAnd(&(output_word_0[_S66]), ~((mask_4 << (shift_6))));
            var _S68 : u32 = atomicOr(&(output_word_0[_S66]), (((_S65 & (mask_4))) << (shift_6)));
        }
        if((i0_1 + u32(5)) < (task_0.count_0))
        {
            var _S69 : u32 = v_2[u32(5)];
            var a_9 : u32 = (elt_2 + u32(5)) * u32(2);
            var shift_7 : u32 = ((a_9 & (u32(3)))) * u32(8);
            var mask_5 : u32 = narrow_mask_0();
            var _S70 : u32 = (a_9 >> (u32(2)));
            var _S71 : u32 = atomicAnd(&(output_word_0[_S70]), ~((mask_5 << (shift_7))));
            var _S72 : u32 = atomicOr(&(output_word_0[_S70]), (((_S69 & (mask_5))) << (shift_7)));
        }
        if((i0_1 + u32(6)) < (task_0.count_0))
        {
            var _S73 : u32 = v_2[u32(6)];
            var a_10 : u32 = (elt_2 + u32(6)) * u32(2);
            var shift_8 : u32 = ((a_10 & (u32(3)))) * u32(8);
            var mask_6 : u32 = narrow_mask_0();
            var _S74 : u32 = (a_10 >> (u32(2)));
            var _S75 : u32 = atomicAnd(&(output_word_0[_S74]), ~((mask_6 << (shift_8))));
            var _S76 : u32 = atomicOr(&(output_word_0[_S74]), (((_S73 & (mask_6))) << (shift_8)));
        }
        if((i0_1 + u32(7)) < (task_0.count_0))
        {
            var _S77 : u32 = v_2[u32(7)];
            var a_11 : u32 = (elt_2 + u32(7)) * u32(2);
            var shift_9 : u32 = ((a_11 & (u32(3)))) * u32(8);
            var mask_7 : u32 = narrow_mask_0();
            var _S78 : u32 = (a_11 >> (u32(2)));
            var _S79 : u32 = atomicAnd(&(output_word_0[_S78]), ~((mask_7 << (shift_9))));
            var _S80 : u32 = atomicOr(&(output_word_0[_S78]), (((_S77 & (mask_7))) << (shift_9)));
        }
    }
    return;
}

