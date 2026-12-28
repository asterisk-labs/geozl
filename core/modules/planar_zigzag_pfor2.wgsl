// size_chunks 0r 3r 7r 8w
// plan_blocks 0r 3r 5w 6w 7r 8w
// decode_strips 0r 1w 4r 5w 6w
diagnostic(off, subgroup_uniformity);
enable subgroups;
struct GroupBase_std140_0
{
    @align(16) x_0 : u32,
};

@binding(0) @group(1) var<uniform> groupBase_0 : GroupBase_std140_0;
struct block_chunk_std430_0
{
    @align(4) frame_0 : u32,
    @align(4) first_0 : u32,
    @align(4) count_0 : u32,
    @align(4) firstChunk_0 : u32,
};

@binding(7) @group(0) var<storage, read> blockChunks_0 : array<block_chunk_std430_0>;

struct band_frame_std430_0
{
    @align(4) payOff_0 : u32,
    @align(4) paySize_0 : u32,
    @align(4) blockCount_0 : u32,
    @align(4) firstBlock_0 : u32,
    @align(4) frame_1 : u32,
    @align(4) pad0_0 : u32,
    @align(4) pad1_0 : u32,
    @align(4) pad2_0 : u32,
};

@binding(3) @group(0) var<storage, read> bandFrames_0 : array<band_frame_std430_0>;

@binding(0) @group(0) var<storage, read> payload_0 : array<u32>;

@binding(8) @group(0) var<storage, read_write> chunkSizes_0 : array<u32>;

struct block_ref_std430_0
{
    @align(4) hdr_0 : u32,
    @align(4) rest_0 : u32,
};

@binding(5) @group(0) var<storage, read_write> bandBlocks_0 : array<block_ref_std430_0>;

@binding(6) @group(0) var<storage, read_write> status_0 : array<atomic<u32>>;

struct strip_task_std430_0
{
    @align(4) firstBlock_1 : u32,
    @align(4) blockCount_1 : u32,
    @align(4) outBase_0 : u32,
    @align(4) width_0 : u32,
    @align(4) height_0 : u32,
    @align(4) frame_2 : u32,
    @align(4) columns_0 : u32,
    @align(4) pad_0 : u32,
};

@binding(4) @group(0) var<storage, read> strips_0 : array<strip_task_std430_0>;

@binding(1) @group(0) var<storage, read_write> output_word_0 : array<atomic<u32>>;

fn narrow_mask_0() -> u32
{
    return u32(65535);
}

struct frame_rest_0
{
     bad_0 : bool,
     bytes_0 : u32,
     cap_0 : u32,
};

fn rest_of_0( f_0 : ptr<function, band_frame_std430_0>) -> frame_rest_0
{
    var r_0 : frame_rest_0;
    var _S1 : u32 = (*f_0).blockCount_0;
    var _S2 : u32 = (*f_0).paySize_0;
    var _S3 : bool = ((*f_0).blockCount_0) > ((*f_0).paySize_0 / u32(3));
    r_0.bad_0 = _S3;
    var _S4 : u32;
    if(_S3)
    {
        _S4 = u32(0);
    }
    else
    {
        _S4 = _S2 - u32(3) * _S1;
    }
    r_0.bytes_0 = _S4;
    r_0.cap_0 = _S4 + u32(1);
    return r_0;
}

fn load8_0( a_0 : u32) -> u32
{
    var _S5 : u32 = payload_0[(u32(i32((a_0 & (u32(4294967292))))))/4];
    return (((_S5 >> ((((a_0 & (u32(3)))) * u32(8))))) & (u32(255)));
}

fn block_size_0( f_1 : ptr<function, band_frame_std430_0>,  k_0 : u32,  bad_1 : ptr<function, bool>) -> u32
{
    var at_0 : u32 = (*f_1).payOff_0 + u32(3) * k_0;
    var b_0 : u32 = load8_0(at_0);
    var nexc_0 : u32 = load8_0(at_0 + u32(1));
    var format_0 : u32 = load8_0(at_0 + u32(2));
    var size_0 : u32 = u32(32) * b_0;
    if(b_0 > u32(16))
    {
        (*bad_1) = true;
    }
    var size_1 : u32;
    if(nexc_0 != u32(0))
    {
        var eb_0 : u32 = (format_0 & (u32(127)));
        var _S6 : bool;
        if(eb_0 == u32(0))
        {
            _S6 = true;
        }
        else
        {
            _S6 = (b_0 + eb_0) > u32(16);
        }
        if(_S6)
        {
            (*bad_1) = true;
        }
        if(((format_0 >> (u32(7)))) != u32(0))
        {
            size_1 = nexc_0;
        }
        else
        {
            size_1 = u32(32);
        }
        size_1 = size_0 + (size_1 + (((nexc_0 * eb_0 + u32(7)) >> (u32(3)))));
    }
    else
    {
        if(format_0 != u32(0))
        {
            (*bad_1) = true;
        }
        size_1 = size_0;
    }
    if((*bad_1))
    {
        size_1 = u32(0);
    }
    return size_1;
}

fn size_chunk_0( index_0 : u32,  t_0 : u32)
{
    var c_0 : block_chunk_std430_0 = blockChunks_0[index_0];
    if((c_0.count_0) == u32(0))
    {
        return;
    }
    var _S7 : band_frame_std430_0 = bandFrames_0[c_0.frame_0];
    var _S8 : frame_rest_0 = rest_of_0(&(_S7));
    var total_0 : u32;
    if(!_S8.bad_0)
    {
        total_0 = u32(0);
        var k0_0 : u32 = u32(0);
        loop
        {
            if(k0_0 < (c_0.count_0))
            {
            }
            else
            {
                break;
            }
            var k_1 : u32 = k0_0 + t_0;
            var bad_2 : bool = false;
            var size_2 : u32;
            if(k_1 < (c_0.count_0))
            {
                var _S9 : u32 = block_size_0(&(_S7), c_0.first_0 + k_1, &(bad_2));
                size_2 = _S9;
            }
            else
            {
                size_2 = u32(0);
            }
            var _S10 : u32 = subgroupAdd(size_2);
            var _S11 : u32 = min(total_0 + _S10, _S8.cap_0);
            var k0_1 : u32 = k0_0 + u32(32);
            total_0 = _S11;
            k0_0 = k0_1;
        }
    }
    else
    {
        total_0 = u32(0);
    }
    if(t_0 == u32(0))
    {
        chunkSizes_0[index_0] = total_0;
    }
    return;
}

@compute
@workgroup_size(128, 1, 1)
fn size_chunks(@builtin(workgroup_id) group_0 : vec3<u32>, @builtin(local_invocation_id) thread_0 : vec3<u32>)
{
    var _S12 : u32 = thread_0.x;
    size_chunk_0((group_0.x + groupBase_0.x_0) * u32(4) + _S12 / u32(32), _S12 % u32(32));
    return;
}

fn sat_add_0( a_1 : u32,  b_1 : u32) -> u32
{
    var sum_0 : u32 = a_1 + b_1;
    var _S13 : u32;
    if(sum_0 < a_1)
    {
        _S13 = u32(4294967295);
    }
    else
    {
        _S13 = sum_0;
    }
    return _S13;
}

fn report_0( check_0 : u32,  frame_3 : u32)
{
    var _S14 : u32 = atomicMin(&(status_0[check_0]), frame_3);
    return;
}

struct block_ref_0
{
     hdr_0 : u32,
     rest_0 : u32,
};

fn plan_chunk_0( index_1 : u32,  t_1 : u32)
{
    var c_1 : block_chunk_std430_0 = blockChunks_0[index_1];
    if((c_1.count_0) == u32(0))
    {
        return;
    }
    var _S15 : band_frame_std430_0 = bandFrames_0[c_1.frame_0];
    var _S16 : frame_rest_0 = rest_of_0(&(_S15));
    var _S17 : u32 = _S15.payOff_0;
    var _S18 : u32 = _S15.blockCount_0;
    var _S19 : u32 = _S15.payOff_0 + u32(3) * _S15.blockCount_0;
    var j_0 : u32 = c_1.firstChunk_0 + t_1;
    var carry_0 : u32 = u32(0);
    loop
    {
        if(j_0 < index_1)
        {
        }
        else
        {
            break;
        }
        var _S20 : u32 = min(sat_add_0(carry_0, chunkSizes_0[j_0]), _S16.cap_0);
        j_0 = j_0 + u32(32);
        carry_0 = _S20;
    }
    var _S21 : u32 = (subgroupShuffleXor((carry_0), (u32(1))));
    var _S22 : u32 = min(sat_add_0(carry_0, _S21), _S16.cap_0);
    var _S23 : u32 = (subgroupShuffleXor((_S22), (u32(2))));
    var _S24 : u32 = min(sat_add_0(_S22, _S23), _S16.cap_0);
    var _S25 : u32 = (subgroupShuffleXor((_S24), (u32(4))));
    var _S26 : u32 = min(sat_add_0(_S24, _S25), _S16.cap_0);
    var _S27 : u32 = (subgroupShuffleXor((_S26), (u32(8))));
    var _S28 : u32 = min(sat_add_0(_S26, _S27), _S16.cap_0);
    var _S29 : u32 = (subgroupShuffleXor((_S28), (u32(16))));
    var _S30 : u32 = min(sat_add_0(_S28, _S29), _S16.cap_0);
    var k0_2 : u32 = u32(0);
    carry_0 = _S30;
    var anyBad_0 : bool = false;
    loop
    {
        if(k0_2 < (c_1.count_0))
        {
        }
        else
        {
            break;
        }
        var k_2 : u32 = k0_2 + t_1;
        var bad_3 : bool = _S16.bad_0;
        var _S31 : bool = k_2 < (c_1.count_0);
        var _S32 : bool;
        if(_S31)
        {
            _S32 = !_S16.bad_0;
        }
        else
        {
            _S32 = false;
        }
        var size_3 : u32;
        if(_S32)
        {
            var _S33 : u32 = block_size_0(&(_S15), c_1.first_0 + k_2, &(bad_3));
            size_3 = _S33;
        }
        else
        {
            size_3 = u32(0);
        }
        var _S34 : u32 = subgroupExclusiveAdd(size_3);
        var start_0 : u32 = carry_0 + _S34;
        if((start_0 + size_3) > (_S16.bytes_0))
        {
            bad_3 = true;
        }
        if(_S31)
        {
            var ref_0 : block_ref_0;
            ref_0.hdr_0 = _S17 + u32(3) * (c_1.first_0 + k_2);
            if(bad_3)
            {
                j_0 = u32(4294967295);
            }
            else
            {
                j_0 = _S19 + start_0;
            }
            ref_0.rest_0 = j_0;
            bandBlocks_0[_S15.firstBlock_0 + c_1.first_0 + k_2].hdr_0 = ref_0.hdr_0;
            bandBlocks_0[_S15.firstBlock_0 + c_1.first_0 + k_2].rest_0 = ref_0.rest_0;
        }
        if(anyBad_0)
        {
            anyBad_0 = true;
        }
        else
        {
            var _S35 : bool;
            if(bad_3)
            {
                _S35 = _S31;
            }
            else
            {
                _S35 = false;
            }
            var _S36 : bool = subgroupAny(_S35);
            anyBad_0 = _S36;
        }
        var _S37 : u32 = subgroupAdd(size_3);
        var _S38 : u32 = min(carry_0 + _S37, _S16.cap_0);
        k0_2 = k0_2 + u32(32);
        carry_0 = _S38;
    }
    var last_0 : bool = (c_1.first_0 + c_1.count_0) == _S18;
    if(anyBad_0)
    {
        anyBad_0 = true;
    }
    else
    {
        anyBad_0 = _S16.bad_0;
    }
    if(anyBad_0)
    {
        anyBad_0 = true;
    }
    else
    {
        if(last_0)
        {
            anyBad_0 = carry_0 != (_S16.bytes_0);
        }
        else
        {
            anyBad_0 = false;
        }
    }
    if(anyBad_0)
    {
        anyBad_0 = t_1 == u32(0);
    }
    else
    {
        anyBad_0 = false;
    }
    if(anyBad_0)
    {
        report_0(u32(0), _S15.frame_1);
    }
    return;
}

@compute
@workgroup_size(128, 1, 1)
fn plan_blocks(@builtin(workgroup_id) group_1 : vec3<u32>, @builtin(local_invocation_id) thread_1 : vec3<u32>)
{
    var _S39 : u32 = thread_1.x;
    plan_chunk_0((group_1.x + groupBase_0.x_0) * u32(4) + _S39 / u32(32), _S39 % u32(32));
    return;
}

fn load32_0( a_2 : u32) -> u32
{
    var shift_0 : u32 = ((a_2 & (u32(3)))) * u32(8);
    var _S40 : u32 = (a_2 & (u32(4294967292)));
    var _S41 : u32 = payload_0[(u32(i32(_S40)))/4];
    if(shift_0 == u32(0))
    {
        return _S41;
    }
    var _S42 : u32 = payload_0[(u32(i32(_S40 + u32(4))))/4];
    return (((_S41 >> (shift_0))) | (((_S42 << ((u32(32) - shift_0))))));
}

fn low_mask_0( b_2 : u32) -> u32
{
    var _S43 : u32;
    if(b_2 >= u32(32))
    {
        _S43 = u32(4294967295);
    }
    else
    {
        _S43 = ((u32(1) << (b_2))) - u32(1);
    }
    return _S43;
}

fn load128_0( a_3 : u32,  w_0 : ptr<function, array<u32, i32(4)>>)
{
    var base_0 : u32 = (a_3 & (u32(4294967292)));
    var shift_1 : u32 = ((a_3 & (u32(3)))) * u32(8);
    var _S44 : u32 = payload_0[(base_0)/4];
    var _S45 : u32 = payload_0[(base_0 + u32(4))/4];
    var _S46 : u32 = payload_0[(base_0 + u32(8))/4];
    var _S47 : u32 = payload_0[(base_0 + u32(12))/4];
    var _S48 : u32 = payload_0[(u32(i32(base_0 + u32(16))))/4];
    if(shift_1 == u32(0))
    {
        (*w_0)[i32(0)] = _S44;
        (*w_0)[i32(1)] = _S45;
        (*w_0)[i32(2)] = _S46;
        (*w_0)[i32(3)] = _S47;
        return;
    }
    var _S49 : u32 = u32(32) - shift_1;
    (*w_0)[i32(0)] = (((_S44 >> (shift_1))) | (((_S45 << (_S49)))));
    (*w_0)[i32(1)] = (((_S45 >> (shift_1))) | (((_S46 << (_S49)))));
    (*w_0)[i32(2)] = (((_S46 >> (shift_1))) | (((_S47 << (_S49)))));
    (*w_0)[i32(3)] = (((_S47 >> (shift_1))) | (((_S48 << (_S49)))));
    return;
}

fn block_exceptions_0( rest_1 : u32,  nexc_1 : u32,  list_0 : bool,  t_2 : u32,  flags_0 : ptr<function, u32>,  rank_0 : ptr<function, u32>,  bad_4 : ptr<function, bool>)
{
    (*flags_0) = u32(0);
    (*rank_0) = u32(0);
    var _S50 : u32 = (t_2 >> (u32(2)));
    var shift_2 : u32 = ((t_2 & (u32(3)))) * u32(8);
    if(!list_0)
    {
        var a_4 : array<u32, i32(4)>;
        load128_0(rest_1, &(a_4));
        var w_1 : array<u32, i32(8)>;
        w_1[i32(0)] = a_4[i32(0)];
        w_1[i32(1)] = a_4[i32(1)];
        w_1[i32(2)] = a_4[i32(2)];
        w_1[i32(3)] = a_4[i32(3)];
        load128_0(rest_1 + u32(16), &(a_4));
        w_1[i32(4)] = a_4[i32(0)];
        w_1[i32(5)] = a_4[i32(1)];
        w_1[i32(6)] = a_4[i32(2)];
        w_1[i32(7)] = a_4[i32(3)];
        var n_0 : u32 = countOneBits(w_1[u32(0)]);
        if(u32(0) < _S50)
        {
            (*rank_0) = (*rank_0) + n_0;
        }
        if(u32(0) == _S50)
        {
            (*flags_0) = ((((w_1[u32(0)]) >> (shift_2))) & (u32(255)));
            (*rank_0) = (*rank_0) + countOneBits(((w_1[u32(0)]) & ((low_mask_0(shift_2)))));
        }
        var n_1 : u32 = countOneBits(w_1[u32(1)]);
        var total_1 : u32 = n_0 + n_1;
        if(u32(1) < _S50)
        {
            (*rank_0) = (*rank_0) + n_1;
        }
        if(u32(1) == _S50)
        {
            (*flags_0) = ((((w_1[u32(1)]) >> (shift_2))) & (u32(255)));
            (*rank_0) = (*rank_0) + countOneBits(((w_1[u32(1)]) & ((low_mask_0(shift_2)))));
        }
        var n_2 : u32 = countOneBits(w_1[u32(2)]);
        var total_2 : u32 = total_1 + n_2;
        if(u32(2) < _S50)
        {
            (*rank_0) = (*rank_0) + n_2;
        }
        if(u32(2) == _S50)
        {
            (*flags_0) = ((((w_1[u32(2)]) >> (shift_2))) & (u32(255)));
            (*rank_0) = (*rank_0) + countOneBits(((w_1[u32(2)]) & ((low_mask_0(shift_2)))));
        }
        var n_3 : u32 = countOneBits(w_1[u32(3)]);
        var total_3 : u32 = total_2 + n_3;
        if(u32(3) < _S50)
        {
            (*rank_0) = (*rank_0) + n_3;
        }
        if(u32(3) == _S50)
        {
            (*flags_0) = ((((w_1[u32(3)]) >> (shift_2))) & (u32(255)));
            (*rank_0) = (*rank_0) + countOneBits(((w_1[u32(3)]) & ((low_mask_0(shift_2)))));
        }
        var n_4 : u32 = countOneBits(w_1[u32(4)]);
        var total_4 : u32 = total_3 + n_4;
        if(u32(4) < _S50)
        {
            (*rank_0) = (*rank_0) + n_4;
        }
        if(u32(4) == _S50)
        {
            (*flags_0) = ((((w_1[u32(4)]) >> (shift_2))) & (u32(255)));
            (*rank_0) = (*rank_0) + countOneBits(((w_1[u32(4)]) & ((low_mask_0(shift_2)))));
        }
        var n_5 : u32 = countOneBits(w_1[u32(5)]);
        var total_5 : u32 = total_4 + n_5;
        if(u32(5) < _S50)
        {
            (*rank_0) = (*rank_0) + n_5;
        }
        if(u32(5) == _S50)
        {
            (*flags_0) = ((((w_1[u32(5)]) >> (shift_2))) & (u32(255)));
            (*rank_0) = (*rank_0) + countOneBits(((w_1[u32(5)]) & ((low_mask_0(shift_2)))));
        }
        var n_6 : u32 = countOneBits(w_1[u32(6)]);
        var total_6 : u32 = total_5 + n_6;
        if(u32(6) < _S50)
        {
            (*rank_0) = (*rank_0) + n_6;
        }
        if(u32(6) == _S50)
        {
            (*flags_0) = ((((w_1[u32(6)]) >> (shift_2))) & (u32(255)));
            (*rank_0) = (*rank_0) + countOneBits(((w_1[u32(6)]) & ((low_mask_0(shift_2)))));
        }
        var n_7 : u32 = countOneBits(w_1[u32(7)]);
        var total_7 : u32 = total_6 + n_7;
        if(u32(7) < _S50)
        {
            (*rank_0) = (*rank_0) + n_7;
        }
        if(u32(7) == _S50)
        {
            (*flags_0) = ((((w_1[u32(7)]) >> (shift_2))) & (u32(255)));
            (*rank_0) = (*rank_0) + countOneBits(((w_1[u32(7)]) & ((low_mask_0(shift_2)))));
        }
        if(total_7 != nexc_1)
        {
            (*bad_4) = true;
        }
    }
    else
    {
        var _S51 : u32 = t_2 * u32(8);
        var i0_0 : u32 = u32(0);
        var prev_0 : u32 = u32(0);
        loop
        {
            var _S52 : bool = i0_0 < nexc_1;
            if(_S52)
            {
            }
            else
            {
                break;
            }
            var _S53 : u32 = load32_0(rest_1 + i0_0);
            var prev_1 : u32;
            var _S54 : bool;
            if(_S52)
            {
                var p_0 : u32 = (((_S53 >> (u32(0)))) & (u32(255)));
                if(i0_0 != u32(0))
                {
                    _S54 = p_0 <= prev_0;
                }
                else
                {
                    _S54 = false;
                }
                if(_S54)
                {
                    (*bad_4) = true;
                }
                if(p_0 < _S51)
                {
                    prev_1 = u32(1);
                }
                else
                {
                    prev_1 = u32(0);
                }
                (*rank_0) = (*rank_0) + prev_1;
                var d_0 : u32 = p_0 - _S51;
                if(d_0 < u32(8))
                {
                    (*flags_0) = ((*flags_0) | (((u32(1) << (d_0)))));
                }
                prev_1 = p_0;
            }
            else
            {
                prev_1 = prev_0;
            }
            var i_0 : u32 = i0_0 + u32(1);
            var prev_2 : u32;
            if(i_0 < nexc_1)
            {
                var p_1 : u32 = (((_S53 >> (u32(8)))) & (u32(255)));
                if(i_0 != u32(0))
                {
                    _S54 = p_1 <= prev_1;
                }
                else
                {
                    _S54 = false;
                }
                if(_S54)
                {
                    (*bad_4) = true;
                }
                if(p_1 < _S51)
                {
                    prev_2 = u32(1);
                }
                else
                {
                    prev_2 = u32(0);
                }
                (*rank_0) = (*rank_0) + prev_2;
                var d_1 : u32 = p_1 - _S51;
                if(d_1 < u32(8))
                {
                    (*flags_0) = ((*flags_0) | (((u32(1) << (d_1)))));
                }
                prev_2 = p_1;
            }
            else
            {
                prev_2 = prev_1;
            }
            var i_1 : u32 = i0_0 + u32(2);
            var prev_3 : u32;
            if(i_1 < nexc_1)
            {
                var p_2 : u32 = (((_S53 >> (u32(16)))) & (u32(255)));
                if(i_1 != u32(0))
                {
                    _S54 = p_2 <= prev_2;
                }
                else
                {
                    _S54 = false;
                }
                if(_S54)
                {
                    (*bad_4) = true;
                }
                if(p_2 < _S51)
                {
                    prev_3 = u32(1);
                }
                else
                {
                    prev_3 = u32(0);
                }
                (*rank_0) = (*rank_0) + prev_3;
                var d_2 : u32 = p_2 - _S51;
                if(d_2 < u32(8))
                {
                    (*flags_0) = ((*flags_0) | (((u32(1) << (d_2)))));
                }
                prev_3 = p_2;
            }
            else
            {
                prev_3 = prev_2;
            }
            var i_2 : u32 = i0_0 + u32(3);
            if(i_2 < nexc_1)
            {
                var p_3 : u32 = (((_S53 >> (u32(24)))) & (u32(255)));
                if(i_2 != u32(0))
                {
                    _S54 = p_3 <= prev_3;
                }
                else
                {
                    _S54 = false;
                }
                if(_S54)
                {
                    (*bad_4) = true;
                }
                var _S55 : u32;
                if(p_3 < _S51)
                {
                    _S55 = u32(1);
                }
                else
                {
                    _S55 = u32(0);
                }
                (*rank_0) = (*rank_0) + _S55;
                var d_3 : u32 = p_3 - _S51;
                if(d_3 < u32(8))
                {
                    (*flags_0) = ((*flags_0) | (((u32(1) << (d_3)))));
                }
                prev_0 = p_3;
            }
            else
            {
                prev_0 = prev_3;
            }
            i0_0 = i0_0 + u32(4);
        }
    }
    return;
}

fn body_word_0( row_0 : array<u32, i32(8)>,  c_2 : u32) -> u32
{
    return ((((row_0[(c_2 >> (u32(1)))]) >> ((((c_2 & (u32(1)))) * u32(16))))) & (u32(65535)));
}

fn block_lane_0( hdr_1 : u32,  rest_2 : u32,  t_3 : u32,  v_0 : ptr<function, array<u32, i32(8)>>,  bad_5 : ptr<function, bool>)
{
    var b_3 : u32 = load8_0(hdr_1);
    var nexc_2 : u32 = load8_0(hdr_1 + u32(1));
    var flags_1 : u32 = u32(0);
    var rank_1 : u32 = u32(0);
    var body_0 : u32;
    var eb_1 : u32;
    var excStart_0 : u32;
    if(nexc_2 != u32(0))
    {
        var format_1 : u32 = load8_0(hdr_1 + u32(2));
        var eb_2 : u32 = (format_1 & (u32(127)));
        var list_1 : bool = ((format_1 >> (u32(7)))) != u32(0);
        block_exceptions_0(rest_2, nexc_2, list_1, t_3, &(flags_1), &(rank_1), &((*bad_5)));
        if(list_1)
        {
            body_0 = nexc_2;
        }
        else
        {
            body_0 = u32(32);
        }
        var excStart_1 : u32 = rest_2 + body_0;
        body_0 = excStart_1 + (((nexc_2 * eb_2 + u32(7)) >> (u32(3))));
        eb_1 = eb_2;
        excStart_0 = excStart_1;
    }
    else
    {
        body_0 = rest_2;
        eb_1 = u32(0);
        excStart_0 = rest_2;
    }
    var i0_1 : u32 = t_3 * u32(8);
    var row_1 : array<u32, i32(8)>;
    row_1[u32(0)] = u32(0);
    row_1[u32(1)] = u32(0);
    row_1[u32(2)] = u32(0);
    row_1[u32(3)] = u32(0);
    row_1[u32(4)] = u32(0);
    row_1[u32(5)] = u32(0);
    row_1[u32(6)] = u32(0);
    row_1[u32(7)] = u32(0);
    var off_0 : u32;
    if(b_3 != u32(0))
    {
        var bitpos_0 : u32 = i0_1 / u32(8) * b_3;
        var off_1 : u32 = bitpos_0 % u32(16);
        var a_5 : u32 = body_0 + bitpos_0 / u32(16) * u32(16) + i0_1 % u32(8) * u32(2);
        var w4_0 : array<u32, i32(4)>;
        load128_0(a_5, &(w4_0));
        row_1[i32(0)] = w4_0[i32(0)];
        row_1[i32(1)] = w4_0[i32(1)];
        row_1[i32(2)] = w4_0[i32(2)];
        row_1[i32(3)] = w4_0[i32(3)];
        if((off_1 + b_3) > u32(16))
        {
            load128_0(a_5 + u32(16), &(w4_0));
            row_1[i32(4)] = w4_0[i32(0)];
            row_1[i32(5)] = w4_0[i32(1)];
            row_1[i32(6)] = w4_0[i32(2)];
            row_1[i32(7)] = w4_0[i32(3)];
        }
        off_0 = off_1;
    }
    else
    {
        off_0 = u32(0);
    }
    var _S56 : u32 = low_mask_0(b_3);
    (*v_0)[u32(0)] = ((((((body_word_0(row_1, u32(0))) | ((((body_word_0(row_1, u32(8))) << (u32(16))))))) >> (off_0))) & (_S56));
    (*v_0)[u32(1)] = ((((((body_word_0(row_1, u32(1))) | ((((body_word_0(row_1, u32(9))) << (u32(16))))))) >> (off_0))) & (_S56));
    (*v_0)[u32(2)] = ((((((body_word_0(row_1, u32(2))) | ((((body_word_0(row_1, u32(10))) << (u32(16))))))) >> (off_0))) & (_S56));
    (*v_0)[u32(3)] = ((((((body_word_0(row_1, u32(3))) | ((((body_word_0(row_1, u32(11))) << (u32(16))))))) >> (off_0))) & (_S56));
    (*v_0)[u32(4)] = ((((((body_word_0(row_1, u32(4))) | ((((body_word_0(row_1, u32(12))) << (u32(16))))))) >> (off_0))) & (_S56));
    (*v_0)[u32(5)] = ((((((body_word_0(row_1, u32(5))) | ((((body_word_0(row_1, u32(13))) << (u32(16))))))) >> (off_0))) & (_S56));
    (*v_0)[u32(6)] = ((((((body_word_0(row_1, u32(6))) | ((((body_word_0(row_1, u32(14))) << (u32(16))))))) >> (off_0))) & (_S56));
    (*v_0)[u32(7)] = ((((((body_word_0(row_1, u32(7))) | ((((body_word_0(row_1, u32(15))) << (u32(16))))))) >> (off_0))) & (_S56));
    if(flags_1 != u32(0))
    {
        var index_2 : u32 = rank_1 + countOneBits((flags_1 & ((low_mask_0(u32(0))))));
        var _S57 : bool;
        if(((((flags_1 >> (u32(0)))) & (u32(1)))) != u32(0))
        {
            _S57 = index_2 < nexc_2;
        }
        else
        {
            _S57 = false;
        }
        if(_S57)
        {
            var bitpos_1 : u32 = index_2 * eb_1;
            (*v_0)[u32(0)] = (((*v_0)[u32(0)]) | ((((((((load32_0(excStart_0 + ((bitpos_1 >> (u32(3)))))) >> (((bitpos_1 & (u32(7))))))) & ((low_mask_0(eb_1))))) << (b_3)))));
        }
        var index_3 : u32 = rank_1 + countOneBits((flags_1 & ((low_mask_0(u32(1))))));
        if(((((flags_1 >> (u32(1)))) & (u32(1)))) != u32(0))
        {
            _S57 = index_3 < nexc_2;
        }
        else
        {
            _S57 = false;
        }
        if(_S57)
        {
            var bitpos_2 : u32 = index_3 * eb_1;
            (*v_0)[u32(1)] = (((*v_0)[u32(1)]) | ((((((((load32_0(excStart_0 + ((bitpos_2 >> (u32(3)))))) >> (((bitpos_2 & (u32(7))))))) & ((low_mask_0(eb_1))))) << (b_3)))));
        }
        var index_4 : u32 = rank_1 + countOneBits((flags_1 & ((low_mask_0(u32(2))))));
        if(((((flags_1 >> (u32(2)))) & (u32(1)))) != u32(0))
        {
            _S57 = index_4 < nexc_2;
        }
        else
        {
            _S57 = false;
        }
        if(_S57)
        {
            var bitpos_3 : u32 = index_4 * eb_1;
            (*v_0)[u32(2)] = (((*v_0)[u32(2)]) | ((((((((load32_0(excStart_0 + ((bitpos_3 >> (u32(3)))))) >> (((bitpos_3 & (u32(7))))))) & ((low_mask_0(eb_1))))) << (b_3)))));
        }
        var index_5 : u32 = rank_1 + countOneBits((flags_1 & ((low_mask_0(u32(3))))));
        if(((((flags_1 >> (u32(3)))) & (u32(1)))) != u32(0))
        {
            _S57 = index_5 < nexc_2;
        }
        else
        {
            _S57 = false;
        }
        if(_S57)
        {
            var bitpos_4 : u32 = index_5 * eb_1;
            (*v_0)[u32(3)] = (((*v_0)[u32(3)]) | ((((((((load32_0(excStart_0 + ((bitpos_4 >> (u32(3)))))) >> (((bitpos_4 & (u32(7))))))) & ((low_mask_0(eb_1))))) << (b_3)))));
        }
        var index_6 : u32 = rank_1 + countOneBits((flags_1 & ((low_mask_0(u32(4))))));
        if(((((flags_1 >> (u32(4)))) & (u32(1)))) != u32(0))
        {
            _S57 = index_6 < nexc_2;
        }
        else
        {
            _S57 = false;
        }
        if(_S57)
        {
            var bitpos_5 : u32 = index_6 * eb_1;
            (*v_0)[u32(4)] = (((*v_0)[u32(4)]) | ((((((((load32_0(excStart_0 + ((bitpos_5 >> (u32(3)))))) >> (((bitpos_5 & (u32(7))))))) & ((low_mask_0(eb_1))))) << (b_3)))));
        }
        var index_7 : u32 = rank_1 + countOneBits((flags_1 & ((low_mask_0(u32(5))))));
        if(((((flags_1 >> (u32(5)))) & (u32(1)))) != u32(0))
        {
            _S57 = index_7 < nexc_2;
        }
        else
        {
            _S57 = false;
        }
        if(_S57)
        {
            var bitpos_6 : u32 = index_7 * eb_1;
            (*v_0)[u32(5)] = (((*v_0)[u32(5)]) | ((((((((load32_0(excStart_0 + ((bitpos_6 >> (u32(3)))))) >> (((bitpos_6 & (u32(7))))))) & ((low_mask_0(eb_1))))) << (b_3)))));
        }
        var index_8 : u32 = rank_1 + countOneBits((flags_1 & ((low_mask_0(u32(6))))));
        if(((((flags_1 >> (u32(6)))) & (u32(1)))) != u32(0))
        {
            _S57 = index_8 < nexc_2;
        }
        else
        {
            _S57 = false;
        }
        if(_S57)
        {
            var bitpos_7 : u32 = index_8 * eb_1;
            (*v_0)[u32(6)] = (((*v_0)[u32(6)]) | ((((((((load32_0(excStart_0 + ((bitpos_7 >> (u32(3)))))) >> (((bitpos_7 & (u32(7))))))) & ((low_mask_0(eb_1))))) << (b_3)))));
        }
        var index_9 : u32 = rank_1 + countOneBits((flags_1 & ((low_mask_0(u32(7))))));
        if(((((flags_1 >> (u32(7)))) & (u32(1)))) != u32(0))
        {
            _S57 = index_9 < nexc_2;
        }
        else
        {
            _S57 = false;
        }
        if(_S57)
        {
            var bitpos_8 : u32 = index_9 * eb_1;
            (*v_0)[u32(7)] = (((*v_0)[u32(7)]) | ((((((((load32_0(excStart_0 + ((bitpos_8 >> (u32(3)))))) >> (((bitpos_8 & (u32(7))))))) & ((low_mask_0(eb_1))))) << (b_3)))));
        }
    }
    return;
}

fn unzigzag_0( v_1 : u32) -> u32
{
    return (((((v_1 >> (u32(1)))) ^ ((u32(0) - ((v_1 & (u32(1)))))))) & ((low_mask_0(u32(16)))));
}

fn block_planar_0( t_4 : u32,  h_0 : u32,  v_2 : ptr<function, array<u32, i32(8)>>)
{
    var _S58 : u32 = (*v_2)[u32(1)] + (*v_2)[u32(0)];
    (*v_2)[u32(1)] = _S58;
    var _S59 : u32 = (*v_2)[u32(2)] + _S58;
    (*v_2)[u32(2)] = _S59;
    var _S60 : u32 = (*v_2)[u32(3)] + _S59;
    (*v_2)[u32(3)] = _S60;
    var _S61 : u32 = (*v_2)[u32(4)] + _S60;
    (*v_2)[u32(4)] = _S61;
    var _S62 : u32 = (*v_2)[u32(5)] + _S61;
    (*v_2)[u32(5)] = _S62;
    var _S63 : u32 = (*v_2)[u32(6)] + _S62;
    (*v_2)[u32(6)] = _S63;
    (*v_2)[u32(7)] = (*v_2)[u32(7)] + _S63;
    if(h_0 == u32(16))
    {
        var _S64 : u32 = (subgroupShuffleXor(((*v_2)[u32(7)]), (u32(16))));
        if(t_4 >= u32(16))
        {
            (*v_2)[u32(0)] = (*v_2)[u32(0)] + _S64;
            (*v_2)[u32(1)] = (*v_2)[u32(1)] + _S64;
            (*v_2)[u32(2)] = (*v_2)[u32(2)] + _S64;
            (*v_2)[u32(3)] = (*v_2)[u32(3)] + _S64;
            (*v_2)[u32(4)] = (*v_2)[u32(4)] + _S64;
            (*v_2)[u32(5)] = (*v_2)[u32(5)] + _S64;
            (*v_2)[u32(6)] = (*v_2)[u32(6)] + _S64;
            (*v_2)[u32(7)] = (*v_2)[u32(7)] + _S64;
        }
        var _S65 : u32 = (t_4 & (u32(15)));
        var u_0 : u32 = (subgroupShuffleUp(((*v_2)[u32(0)]), (u32(1))));
        var _S66 : bool = _S65 >= u32(1);
        if(_S66)
        {
            (*v_2)[u32(0)] = (*v_2)[u32(0)] + u_0;
        }
        var u_1 : u32 = (subgroupShuffleUp(((*v_2)[u32(1)]), (u32(1))));
        if(_S66)
        {
            (*v_2)[u32(1)] = (*v_2)[u32(1)] + u_1;
        }
        var u_2 : u32 = (subgroupShuffleUp(((*v_2)[u32(2)]), (u32(1))));
        if(_S66)
        {
            (*v_2)[u32(2)] = (*v_2)[u32(2)] + u_2;
        }
        var u_3 : u32 = (subgroupShuffleUp(((*v_2)[u32(3)]), (u32(1))));
        if(_S66)
        {
            (*v_2)[u32(3)] = (*v_2)[u32(3)] + u_3;
        }
        var u_4 : u32 = (subgroupShuffleUp(((*v_2)[u32(4)]), (u32(1))));
        if(_S66)
        {
            (*v_2)[u32(4)] = (*v_2)[u32(4)] + u_4;
        }
        var u_5 : u32 = (subgroupShuffleUp(((*v_2)[u32(5)]), (u32(1))));
        if(_S66)
        {
            (*v_2)[u32(5)] = (*v_2)[u32(5)] + u_5;
        }
        var u_6 : u32 = (subgroupShuffleUp(((*v_2)[u32(6)]), (u32(1))));
        if(_S66)
        {
            (*v_2)[u32(6)] = (*v_2)[u32(6)] + u_6;
        }
        var u_7 : u32 = (subgroupShuffleUp(((*v_2)[u32(7)]), (u32(1))));
        if(_S66)
        {
            (*v_2)[u32(7)] = (*v_2)[u32(7)] + u_7;
        }
        var u_8 : u32 = (subgroupShuffleUp(((*v_2)[u32(0)]), (u32(2))));
        var _S67 : bool = _S65 >= u32(2);
        if(_S67)
        {
            (*v_2)[u32(0)] = (*v_2)[u32(0)] + u_8;
        }
        var u_9 : u32 = (subgroupShuffleUp(((*v_2)[u32(1)]), (u32(2))));
        if(_S67)
        {
            (*v_2)[u32(1)] = (*v_2)[u32(1)] + u_9;
        }
        var u_10 : u32 = (subgroupShuffleUp(((*v_2)[u32(2)]), (u32(2))));
        if(_S67)
        {
            (*v_2)[u32(2)] = (*v_2)[u32(2)] + u_10;
        }
        var u_11 : u32 = (subgroupShuffleUp(((*v_2)[u32(3)]), (u32(2))));
        if(_S67)
        {
            (*v_2)[u32(3)] = (*v_2)[u32(3)] + u_11;
        }
        var u_12 : u32 = (subgroupShuffleUp(((*v_2)[u32(4)]), (u32(2))));
        if(_S67)
        {
            (*v_2)[u32(4)] = (*v_2)[u32(4)] + u_12;
        }
        var u_13 : u32 = (subgroupShuffleUp(((*v_2)[u32(5)]), (u32(2))));
        if(_S67)
        {
            (*v_2)[u32(5)] = (*v_2)[u32(5)] + u_13;
        }
        var u_14 : u32 = (subgroupShuffleUp(((*v_2)[u32(6)]), (u32(2))));
        if(_S67)
        {
            (*v_2)[u32(6)] = (*v_2)[u32(6)] + u_14;
        }
        var u_15 : u32 = (subgroupShuffleUp(((*v_2)[u32(7)]), (u32(2))));
        if(_S67)
        {
            (*v_2)[u32(7)] = (*v_2)[u32(7)] + u_15;
        }
        var u_16 : u32 = (subgroupShuffleUp(((*v_2)[u32(0)]), (u32(4))));
        var _S68 : bool = _S65 >= u32(4);
        if(_S68)
        {
            (*v_2)[u32(0)] = (*v_2)[u32(0)] + u_16;
        }
        var u_17 : u32 = (subgroupShuffleUp(((*v_2)[u32(1)]), (u32(4))));
        if(_S68)
        {
            (*v_2)[u32(1)] = (*v_2)[u32(1)] + u_17;
        }
        var u_18 : u32 = (subgroupShuffleUp(((*v_2)[u32(2)]), (u32(4))));
        if(_S68)
        {
            (*v_2)[u32(2)] = (*v_2)[u32(2)] + u_18;
        }
        var u_19 : u32 = (subgroupShuffleUp(((*v_2)[u32(3)]), (u32(4))));
        if(_S68)
        {
            (*v_2)[u32(3)] = (*v_2)[u32(3)] + u_19;
        }
        var u_20 : u32 = (subgroupShuffleUp(((*v_2)[u32(4)]), (u32(4))));
        if(_S68)
        {
            (*v_2)[u32(4)] = (*v_2)[u32(4)] + u_20;
        }
        var u_21 : u32 = (subgroupShuffleUp(((*v_2)[u32(5)]), (u32(4))));
        if(_S68)
        {
            (*v_2)[u32(5)] = (*v_2)[u32(5)] + u_21;
        }
        var u_22 : u32 = (subgroupShuffleUp(((*v_2)[u32(6)]), (u32(4))));
        if(_S68)
        {
            (*v_2)[u32(6)] = (*v_2)[u32(6)] + u_22;
        }
        var u_23 : u32 = (subgroupShuffleUp(((*v_2)[u32(7)]), (u32(4))));
        if(_S68)
        {
            (*v_2)[u32(7)] = (*v_2)[u32(7)] + u_23;
        }
        var u_24 : u32 = (subgroupShuffleUp(((*v_2)[u32(0)]), (u32(8))));
        var _S69 : bool = _S65 >= u32(8);
        if(_S69)
        {
            (*v_2)[u32(0)] = (*v_2)[u32(0)] + u_24;
        }
        var u_25 : u32 = (subgroupShuffleUp(((*v_2)[u32(1)]), (u32(8))));
        if(_S69)
        {
            (*v_2)[u32(1)] = (*v_2)[u32(1)] + u_25;
        }
        var u_26 : u32 = (subgroupShuffleUp(((*v_2)[u32(2)]), (u32(8))));
        if(_S69)
        {
            (*v_2)[u32(2)] = (*v_2)[u32(2)] + u_26;
        }
        var u_27 : u32 = (subgroupShuffleUp(((*v_2)[u32(3)]), (u32(8))));
        if(_S69)
        {
            (*v_2)[u32(3)] = (*v_2)[u32(3)] + u_27;
        }
        var u_28 : u32 = (subgroupShuffleUp(((*v_2)[u32(4)]), (u32(8))));
        if(_S69)
        {
            (*v_2)[u32(4)] = (*v_2)[u32(4)] + u_28;
        }
        var u_29 : u32 = (subgroupShuffleUp(((*v_2)[u32(5)]), (u32(8))));
        if(_S69)
        {
            (*v_2)[u32(5)] = (*v_2)[u32(5)] + u_29;
        }
        var u_30 : u32 = (subgroupShuffleUp(((*v_2)[u32(6)]), (u32(8))));
        if(_S69)
        {
            (*v_2)[u32(6)] = (*v_2)[u32(6)] + u_30;
        }
        var u_31 : u32 = (subgroupShuffleUp(((*v_2)[u32(7)]), (u32(8))));
        if(_S69)
        {
            (*v_2)[u32(7)] = (*v_2)[u32(7)] + u_31;
        }
        return;
    }
    var total_8 : u32 = (*v_2)[u32(7)];
    var d_4 : u32 = h_0;
    var inclusive_0 : u32 = (*v_2)[u32(7)];
    loop
    {
        if(d_4 < u32(32))
        {
        }
        else
        {
            break;
        }
        var u_32 : u32 = (subgroupShuffleUp((inclusive_0), (d_4)));
        if(t_4 >= d_4)
        {
            inclusive_0 = inclusive_0 + u_32;
        }
        d_4 = d_4 * u32(2);
    }
    var _S70 : u32 = inclusive_0 - total_8;
    (*v_2)[u32(0)] = (*v_2)[u32(0)] + _S70;
    (*v_2)[u32(1)] = (*v_2)[u32(1)] + _S70;
    (*v_2)[u32(2)] = (*v_2)[u32(2)] + _S70;
    (*v_2)[u32(3)] = (*v_2)[u32(3)] + _S70;
    (*v_2)[u32(4)] = (*v_2)[u32(4)] + _S70;
    (*v_2)[u32(5)] = (*v_2)[u32(5)] + _S70;
    (*v_2)[u32(6)] = (*v_2)[u32(6)] + _S70;
    (*v_2)[u32(7)] = (*v_2)[u32(7)] + _S70;
    var _S71 : u32 = t_4 % h_0;
    d_4 = u32(1);
    loop
    {
        if(d_4 < h_0)
        {
        }
        else
        {
            break;
        }
        var u_33 : u32 = (subgroupShuffleUp(((*v_2)[u32(0)]), (d_4)));
        var _S72 : bool = _S71 >= d_4;
        if(_S72)
        {
            (*v_2)[u32(0)] = (*v_2)[u32(0)] + u_33;
        }
        var u_34 : u32 = (subgroupShuffleUp(((*v_2)[u32(1)]), (d_4)));
        if(_S72)
        {
            (*v_2)[u32(1)] = (*v_2)[u32(1)] + u_34;
        }
        var u_35 : u32 = (subgroupShuffleUp(((*v_2)[u32(2)]), (d_4)));
        if(_S72)
        {
            (*v_2)[u32(2)] = (*v_2)[u32(2)] + u_35;
        }
        var u_36 : u32 = (subgroupShuffleUp(((*v_2)[u32(3)]), (d_4)));
        if(_S72)
        {
            (*v_2)[u32(3)] = (*v_2)[u32(3)] + u_36;
        }
        var u_37 : u32 = (subgroupShuffleUp(((*v_2)[u32(4)]), (d_4)));
        if(_S72)
        {
            (*v_2)[u32(4)] = (*v_2)[u32(4)] + u_37;
        }
        var u_38 : u32 = (subgroupShuffleUp(((*v_2)[u32(5)]), (d_4)));
        if(_S72)
        {
            (*v_2)[u32(5)] = (*v_2)[u32(5)] + u_38;
        }
        var u_39 : u32 = (subgroupShuffleUp(((*v_2)[u32(6)]), (d_4)));
        if(_S72)
        {
            (*v_2)[u32(6)] = (*v_2)[u32(6)] + u_39;
        }
        var u_40 : u32 = (subgroupShuffleUp(((*v_2)[u32(7)]), (d_4)));
        if(_S72)
        {
            (*v_2)[u32(7)] = (*v_2)[u32(7)] + u_40;
        }
        d_4 = d_4 * u32(2);
    }
    return;
}

fn wave_at_0( x_1 : u32,  lane_0 : u32) -> u32
{
    var _S73 : u32 = subgroupShuffle(x_1, i32(lane_0));
    return _S73;
}

fn aligned_run_0( elt_0 : u32) -> bool
{
    return (((elt_0 * u32(2)) & (u32(15)))) == u32(0);
}

fn RWNarrow_Store_0( _S74 : u32,  _S75 : u32)
{
    atomicStore(&(output_word_0[(_S74 >> (u32(2)))]), _S75);
    return;
}

fn RWNarrow_Store2_0( _S76 : u32,  _S77 : vec2<u32>)
{
    RWNarrow_Store_0(_S76, _S77.x);
    RWNarrow_Store_0(_S76 + u32(4), _S77.y);
    return;
}

fn RWNarrow_Store4_0( _S78 : u32,  _S79 : vec4<u32>)
{
    RWNarrow_Store2_0(_S78, _S79.xy);
    RWNarrow_Store2_0(_S78 + u32(8), _S79.zw);
    return;
}

fn store_run_0( elt_1 : u32,  v_3 : array<u32, i32(8)>)
{
    RWNarrow_Store4_0(elt_1 * u32(2), vec4<u32>(((((v_3[i32(0)]) & (u32(65535)))) | ((((v_3[i32(1)]) << (u32(16)))))), ((((v_3[i32(2)]) & (u32(65535)))) | ((((v_3[i32(3)]) << (u32(16)))))), ((((v_3[i32(4)]) & (u32(65535)))) | ((((v_3[i32(5)]) << (u32(16)))))), ((((v_3[i32(6)]) & (u32(65535)))) | ((((v_3[i32(7)]) << (u32(16))))))));
    return;
}

fn store_block_row_0( elt_2 : u32,  n_8 : u32,  v_4 : array<u32, i32(8)>)
{
    var _S80 : bool;
    if(n_8 == u32(8))
    {
        _S80 = aligned_run_0(elt_2);
    }
    else
    {
        _S80 = false;
    }
    if(_S80)
    {
        store_run_0(elt_2, v_4);
        return;
    }
    if(u32(0) < n_8)
    {
        var a_6 : u32 = elt_2 * u32(2);
        var shift_3 : u32 = ((a_6 & (u32(3)))) * u32(8);
        var mask_0 : u32 = narrow_mask_0();
        var _S81 : u32 = (a_6 >> (u32(2)));
        var _S82 : u32 = atomicAnd(&(output_word_0[_S81]), ~((mask_0 << (shift_3))));
        var _S83 : u32 = atomicOr(&(output_word_0[_S81]), ((((v_4[u32(0)]) & (mask_0))) << (shift_3)));
    }
    if(u32(1) < n_8)
    {
        var a_7 : u32 = (elt_2 + u32(1)) * u32(2);
        var shift_4 : u32 = ((a_7 & (u32(3)))) * u32(8);
        var mask_1 : u32 = narrow_mask_0();
        var _S84 : u32 = (a_7 >> (u32(2)));
        var _S85 : u32 = atomicAnd(&(output_word_0[_S84]), ~((mask_1 << (shift_4))));
        var _S86 : u32 = atomicOr(&(output_word_0[_S84]), ((((v_4[u32(1)]) & (mask_1))) << (shift_4)));
    }
    if(u32(2) < n_8)
    {
        var a_8 : u32 = (elt_2 + u32(2)) * u32(2);
        var shift_5 : u32 = ((a_8 & (u32(3)))) * u32(8);
        var mask_2 : u32 = narrow_mask_0();
        var _S87 : u32 = (a_8 >> (u32(2)));
        var _S88 : u32 = atomicAnd(&(output_word_0[_S87]), ~((mask_2 << (shift_5))));
        var _S89 : u32 = atomicOr(&(output_word_0[_S87]), ((((v_4[u32(2)]) & (mask_2))) << (shift_5)));
    }
    if(u32(3) < n_8)
    {
        var a_9 : u32 = (elt_2 + u32(3)) * u32(2);
        var shift_6 : u32 = ((a_9 & (u32(3)))) * u32(8);
        var mask_3 : u32 = narrow_mask_0();
        var _S90 : u32 = (a_9 >> (u32(2)));
        var _S91 : u32 = atomicAnd(&(output_word_0[_S90]), ~((mask_3 << (shift_6))));
        var _S92 : u32 = atomicOr(&(output_word_0[_S90]), ((((v_4[u32(3)]) & (mask_3))) << (shift_6)));
    }
    if(u32(4) < n_8)
    {
        var a_10 : u32 = (elt_2 + u32(4)) * u32(2);
        var shift_7 : u32 = ((a_10 & (u32(3)))) * u32(8);
        var mask_4 : u32 = narrow_mask_0();
        var _S93 : u32 = (a_10 >> (u32(2)));
        var _S94 : u32 = atomicAnd(&(output_word_0[_S93]), ~((mask_4 << (shift_7))));
        var _S95 : u32 = atomicOr(&(output_word_0[_S93]), ((((v_4[u32(4)]) & (mask_4))) << (shift_7)));
    }
    if(u32(5) < n_8)
    {
        var a_11 : u32 = (elt_2 + u32(5)) * u32(2);
        var shift_8 : u32 = ((a_11 & (u32(3)))) * u32(8);
        var mask_5 : u32 = narrow_mask_0();
        var _S96 : u32 = (a_11 >> (u32(2)));
        var _S97 : u32 = atomicAnd(&(output_word_0[_S96]), ~((mask_5 << (shift_8))));
        var _S98 : u32 = atomicOr(&(output_word_0[_S96]), ((((v_4[u32(5)]) & (mask_5))) << (shift_8)));
    }
    if(u32(6) < n_8)
    {
        var a_12 : u32 = (elt_2 + u32(6)) * u32(2);
        var shift_9 : u32 = ((a_12 & (u32(3)))) * u32(8);
        var mask_6 : u32 = narrow_mask_0();
        var _S99 : u32 = (a_12 >> (u32(2)));
        var _S100 : u32 = atomicAnd(&(output_word_0[_S99]), ~((mask_6 << (shift_9))));
        var _S101 : u32 = atomicOr(&(output_word_0[_S99]), ((((v_4[u32(6)]) & (mask_6))) << (shift_9)));
    }
    if(u32(7) < n_8)
    {
        var a_13 : u32 = (elt_2 + u32(7)) * u32(2);
        var shift_10 : u32 = ((a_13 & (u32(3)))) * u32(8);
        var mask_7 : u32 = narrow_mask_0();
        var _S102 : u32 = (a_13 >> (u32(2)));
        var _S103 : u32 = atomicAnd(&(output_word_0[_S102]), ~((mask_7 << (shift_10))));
        var _S104 : u32 = atomicOr(&(output_word_0[_S102]), ((((v_4[u32(7)]) & (mask_7))) << (shift_10)));
    }
    return;
}

fn decode_strip_0( index_10 : u32,  t_5 : u32)
{
    var strip_0 : strip_task_std430_0 = strips_0[index_10];
    if((strip_0.blockCount_1) == u32(0))
    {
        return;
    }
    var _S105 : u32 = u32(256) / strip_0.height_0;
    var _S106 : u32 = t_5 % strip_0.height_0;
    var _S107 : u32 = t_5 / strip_0.height_0;
    var _S108 : u32 = _S107 * u32(8);
    var bad_6 : bool = false;
    var k_3 : u32 = u32(0);
    var carry_1 : u32 = u32(0);
    loop
    {
        if(k_3 < (strip_0.blockCount_1))
        {
        }
        else
        {
            break;
        }
        var ref_1 : block_ref_std430_0 = bandBlocks_0[strip_0.firstBlock_1 + k_3];
        var v_5 : array<u32, i32(8)>;
        if((bandBlocks_0[strip_0.firstBlock_1 + k_3].rest_0) == u32(4294967295))
        {
            v_5[u32(0)] = u32(0);
            v_5[u32(1)] = u32(0);
            v_5[u32(2)] = u32(0);
            v_5[u32(3)] = u32(0);
            v_5[u32(4)] = u32(0);
            v_5[u32(5)] = u32(0);
            v_5[u32(6)] = u32(0);
            v_5[u32(7)] = u32(0);
        }
        else
        {
            block_lane_0(ref_1.hdr_0, ref_1.rest_0, t_5, &(v_5), &(bad_6));
            v_5[u32(0)] = unzigzag_0(v_5[u32(0)]);
            v_5[u32(1)] = unzigzag_0(v_5[u32(1)]);
            v_5[u32(2)] = unzigzag_0(v_5[u32(2)]);
            v_5[u32(3)] = unzigzag_0(v_5[u32(3)]);
            v_5[u32(4)] = unzigzag_0(v_5[u32(4)]);
            v_5[u32(5)] = unzigzag_0(v_5[u32(5)]);
            v_5[u32(6)] = unzigzag_0(v_5[u32(6)]);
            v_5[u32(7)] = unzigzag_0(v_5[u32(7)]);
        }
        block_planar_0(t_5, strip_0.height_0, &(v_5));
        v_5[u32(0)] = v_5[u32(0)] + carry_1;
        v_5[u32(1)] = v_5[u32(1)] + carry_1;
        v_5[u32(2)] = v_5[u32(2)] + carry_1;
        v_5[u32(3)] = v_5[u32(3)] + carry_1;
        v_5[u32(4)] = v_5[u32(4)] + carry_1;
        v_5[u32(5)] = v_5[u32(5)] + carry_1;
        v_5[u32(6)] = v_5[u32(6)] + carry_1;
        var _S109 : u32 = v_5[u32(7)] + carry_1;
        v_5[u32(7)] = _S109;
        var _S110 : u32 = wave_at_0(_S109, _S106 + u32(32) - strip_0.height_0);
        var x0_0 : u32 = k_3 * _S105;
        var _S111 : u32 = min(_S105, strip_0.columns_0 - x0_0);
        if(_S108 < _S111)
        {
            store_block_row_0(strip_0.outBase_0 + _S106 * strip_0.width_0 + x0_0 + _S108, min(u32(8), _S111 - _S108), v_5);
        }
        k_3 = k_3 + u32(1);
        carry_1 = _S110;
    }
    var _S112 : bool = subgroupAny(bad_6);
    var _S113 : bool;
    if(_S112)
    {
        _S113 = t_5 == u32(0);
    }
    else
    {
        _S113 = false;
    }
    if(_S113)
    {
        report_0(u32(1), strip_0.frame_2);
    }
    return;
}

@compute
@workgroup_size(128, 1, 1)
fn decode_strips(@builtin(workgroup_id) group_2 : vec3<u32>, @builtin(local_invocation_id) thread_2 : vec3<u32>)
{
    var _S114 : u32 = thread_2.x;
    decode_strip_0((group_2.x + groupBase_0.x_0) * u32(4) + _S114 / u32(32), _S114 % u32(32));
    return;
}

