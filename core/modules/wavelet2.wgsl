// unpack 0r 8r 12u 13w 14r 15w 16w 17w 18w
// dequantize 4r 8r 12r 14r 16w 17w 18w 19w
// synth_coarse 4r 12r 19w
// synth_2 4r 12r 14r 19w
// synth_1 4r 12r 14r 19w
// synth_0 4r 12r 19w
// filter_own 4r 8r 12r 19w
// reduce 1w 4r 8r 12r 20w
// mix 1w 4r 8r 12r 19w 20w
// align_cols 4r 8r 12r 19w
// align_rows 4r 8r 12r 22w
// store 0r 1w 4r 8r 12r 19w
diagnostic(off, subgroup_uniformity);
enable subgroups;
struct GroupBase_std140_0
{
    @align(16) x_0 : u32,
};

@binding(0) @group(1) var<uniform> groupBase_0 : GroupBase_std140_0;
@binding(13) @group(0) var<storage, read_write> status_0 : array<u32>;

@binding(12) @group(0) var<uniform> firstJobs_0 : vec4<u32>;
@binding(8) @group(0) var<storage, read> arrays_0 : array<u32>;

@binding(0) @group(0) var<storage, read> payload_0 : array<u32>;

@binding(15) @group(0) var<storage, read_write> stripStates_0 : array<u32>;

@binding(16) @group(0) var<storage, read_write> levels_0 : array<u32>;

@binding(18) @group(0) var<storage, read_write> lows_0 : array<i32>;

struct halves_std430_0
{
    @align(4) pairs_0 : array<u32, i32(2560)>,
};

struct halves_std430_1
{
    @align(4) pairs_0 : array<u32, i32(32)>,
};

struct halves_std430_2
{
    @align(4) pairs_0 : array<u32, i32(16)>,
};

struct signed_bytes_std430_0
{
    @align(4) fours_0 : array<u32, i32(63)>,
};

struct wavelet_tables_std430_0
{
    @align(16) filterTaps_0 : array<vec4<f32>, i32(288)>,
    @align(16) buckets_0 : array<vec2<u32>, i32(12288)>,
    @align(16) weights_0 : array<u32, i32(290)>,
    @align(8) offsets_0 : array<u32, i32(32)>,
    @align(8) symbols_0 : halves_std430_0,
    @align(8) flags_0 : halves_std430_1,
    @align(8) right_0 : halves_std430_2,
    @align(8) inverse_0 : halves_std430_1,
    @align(8) signs_0 : signed_bytes_std430_0,
};

@binding(14) @group(0) var<storage, read> tables_0 : array<wavelet_tables_std430_0>;

@binding(17) @group(0) var<storage, read_write> contexts_word_0 : array<atomic<u32>>;

@binding(12) @group(0) var<storage, read> jobs_0 : array<u32>;

struct wavelet_tile_std430_0
{
    @align(4) bands_0 : i32,
    @align(4) components_0 : i32,
    @align(4) classes_0 : i32,
    @align(4) depths_0 : i32,
    @align(4) paddedRows_0 : i32,
    @align(4) paddedCols_0 : i32,
    @align(4) rows_0 : i32,
    @align(4) cols_0 : i32,
    @align(4) coefs_0 : u32,
    @align(4) depthStart_0 : array<u32, i32(8)>,
    @align(4) scale_0 : array<u32, i32(44)>,
    @align(4) highStep_0 : array<u32, i32(14)>,
    @align(4) lowStep_0 : u32,
    @align(4) lowShift_0 : u32,
    @align(4) classMix_0 : u32,
    @align(4) classMap_0 : u32,
    @align(4) cloudHeight_0 : u32,
    @align(4) limits_0 : array<i32, i32(24)>,
    @align(4) filtered_0 : array<u32, i32(3)>,
    @align(4) ownFilter_0 : array<u32, i32(8)>,
    @align(4) ownTaps_0 : u32,
    @align(4) mix_0 : u32,
    @align(4) mean_0 : array<i32, i32(8)>,
    @align(4) pixelShift_0 : i32,
    @align(4) minPixel_0 : i32,
    @align(4) maxPixel_0 : i32,
    @align(4) aligned_0 : i32,
    @align(4) passes_0 : array<i32, i32(16)>,
    @align(4) shift_0 : array<i32, i32(16)>,
    @align(4) refs_0 : u32,
    @align(4) window_0 : u32,
    @align(4) firstRef_0 : u32,
    @align(4) refWeights_0 : u32,
    @align(4) reduced_0 : u32,
    @align(4) kind_0 : u32,
    @align(4) stored_0 : u32,
    @align(4) holes_0 : u32,
    @align(4) repeat_0 : i32,
    @align(4) top_0 : i32,
    @align(4) left_0 : i32,
    @align(4) tensorRows_0 : i32,
    @align(4) tensorCols_0 : i32,
    @align(4) plane_0 : array<u32, i32(8)>,
};

@binding(4) @group(0) var<storage, read> tiles_0 : array<wavelet_tile_std430_0>;

@binding(19) @group(0) var<storage, read_write> samples_0 : array<i32>;

@binding(1) @group(0) var<storage, read_write> output_word_0 : array<atomic<u32>>;

@binding(20) @group(0) var<storage, read_write> reduced_word_0 : array<atomic<u32>>;

@binding(22) @group(0) var<storage, read_write> samples4_0 : array<vec4<i32>>;

struct cloud_passes_0
{
     input_0 : array<i32, i32(4)>,
     result_0 : array<i32, i32(4)>,
     coef_0 : array<i32, i32(4)>,
     count_0 : i32,
     length_0 : i32,
};

fn times_0( a_0 : i32,  b_0 : i32) -> i32
{
    return a_0 * ((b_0 >> (u32(15)))) + (((a_0 * ((b_0 & (i32(32767)))) + i32(16384)) >> (u32(15))));
}

fn cloud_passes_next_0( this_0 : ptr<function, cloud_passes_0>,  t_0 : i32,  v_0 : i32,  c_0 : i32) -> i32
{
    (*this_0).coef_0[i32(3)] = (*this_0).coef_0[i32(2)];
    (*this_0).coef_0[i32(2)] = (*this_0).coef_0[i32(1)];
    (*this_0).coef_0[i32(1)] = (*this_0).coef_0[i32(0)];
    (*this_0).coef_0[i32(0)] = c_0;
    var _S1 : i32;
    if(i32(0) < ((*this_0).count_0))
    {
        var r_0 : i32 = (*this_0).input_0[i32(0)] + times_0((*this_0).coef_0[i32(0)], v_0 - (*this_0).result_0[i32(0)]);
        if(t_0 < ((*this_0).length_0))
        {
            _S1 = r_0;
        }
        else
        {
            _S1 = i32(0);
        }
        (*this_0).result_0[i32(0)] = _S1;
        (*this_0).input_0[i32(0)] = v_0;
    }
    else
    {
        _S1 = v_0;
    }
    var _S2 : i32;
    if(i32(1) < ((*this_0).count_0))
    {
        var r_1 : i32 = (*this_0).input_0[i32(1)] + times_0((*this_0).coef_0[i32(1)], _S1 - (*this_0).result_0[i32(1)]);
        if((t_0 + i32(1)) < ((*this_0).length_0))
        {
            _S2 = r_1;
        }
        else
        {
            _S2 = i32(0);
        }
        (*this_0).result_0[i32(1)] = _S2;
        (*this_0).input_0[i32(1)] = _S1;
        _S1 = _S2;
    }
    if(i32(2) < ((*this_0).count_0))
    {
        var r_2 : i32 = (*this_0).input_0[i32(2)] + times_0((*this_0).coef_0[i32(2)], _S1 - (*this_0).result_0[i32(2)]);
        if((t_0 + i32(2)) < ((*this_0).length_0))
        {
            _S2 = r_2;
        }
        else
        {
            _S2 = i32(0);
        }
        (*this_0).result_0[i32(2)] = _S2;
        (*this_0).input_0[i32(2)] = _S1;
        _S1 = _S2;
    }
    if(i32(3) < ((*this_0).count_0))
    {
        var r_3 : i32 = (*this_0).input_0[i32(3)] + times_0((*this_0).coef_0[i32(3)], _S1 - (*this_0).result_0[i32(3)]);
        if((t_0 + i32(3)) < ((*this_0).length_0))
        {
            _S2 = r_3;
        }
        else
        {
            _S2 = i32(0);
        }
        (*this_0).result_0[i32(3)] = _S2;
        (*this_0).input_0[i32(3)] = _S1;
        _S1 = _S2;
    }
    return _S1;
}

fn cloud_passes_x24init_0( count_1 : i32,  length_1 : i32) -> cloud_passes_0
{
    var _S3 : cloud_passes_0;
    _S3.coef_0[i32(0)] = i32(0);
    _S3.result_0[i32(0)] = i32(0);
    _S3.input_0[i32(0)] = i32(0);
    _S3.coef_0[i32(1)] = i32(0);
    _S3.result_0[i32(1)] = i32(0);
    _S3.input_0[i32(1)] = i32(0);
    _S3.coef_0[i32(2)] = i32(0);
    _S3.result_0[i32(2)] = i32(0);
    _S3.input_0[i32(2)] = i32(0);
    _S3.coef_0[i32(3)] = i32(0);
    _S3.result_0[i32(3)] = i32(0);
    _S3.input_0[i32(3)] = i32(0);
    _S3.count_0 = count_1;
    _S3.length_0 = length_1;
    return _S3;
}

struct cloud_passes_1
{
     input_0 : array<i32, i32(1)>,
     result_0 : array<i32, i32(1)>,
     coef_0 : array<i32, i32(1)>,
     count_0 : i32,
     length_0 : i32,
};

fn cloud_passes_next_1( this_1 : ptr<function, cloud_passes_1>,  t_1 : i32,  v_1 : i32,  c_1 : i32) -> i32
{
    (*this_1).coef_0[i32(0)] = c_1;
    var r_4 : i32 = (*this_1).input_0[i32(0)] + times_0(c_1, v_1 - (*this_1).result_0[i32(0)]);
    var _S4 : i32;
    if(t_1 < ((*this_1).length_0))
    {
        _S4 = r_4;
    }
    else
    {
        _S4 = i32(0);
    }
    (*this_1).result_0[i32(0)] = _S4;
    (*this_1).input_0[i32(0)] = v_1;
    return _S4;
}

fn cloud_passes_x24init_1( count_2 : i32,  length_2 : i32) -> cloud_passes_1
{
    var _S5 : cloud_passes_1;
    _S5.coef_0[i32(0)] = i32(0);
    _S5.result_0[i32(0)] = i32(0);
    _S5.input_0[i32(0)] = i32(0);
    _S5.count_0 = count_2;
    _S5.length_0 = length_2;
    return _S5;
}

var<workgroup> smooth_0 : array<array<f32, i32(136)>, i32(8)>;

fn at4_0( v_2 : vec4<f32>,  i_0 : i32) -> f32
{
    var _S6 : f32;
    if(i_0 == i32(0))
    {
        _S6 = v_2.x;
    }
    else
    {
        if(i_0 == i32(1))
        {
            _S6 = v_2.y;
        }
        else
        {
            if(i_0 == i32(2))
            {
                _S6 = v_2.z;
            }
            else
            {
                _S6 = v_2.w;
            }
        }
    }
    return _S6;
}

fn saturated_0( v_3 : i32) -> i32
{
    return clamp(v_3, i32(-32768), i32(32767));
}

fn far_sum_0( row_0 : u32,  y_0 : i32,  x_1 : i32,  tau_0 : i32) -> i32
{
    var c_2 : i32 = i32(smooth_0[(y_0 & (i32(7)))][x_1]);
    var _S7 : i32 = x_1 + i32(1);
    var a_1 : i32 = saturated_0(i32(smooth_0[(y_0 & (i32(7)))][_S7]) - c_2);
    var _S8 : i32 = x_1 + i32(-1);
    var b_1 : i32 = saturated_0(i32(smooth_0[(y_0 & (i32(7)))][_S8]) - c_2);
    var _S9 : u32 = row_0 + u32(3);
    var _S10 : i32 = - tau_0;
    var _S11 : i32 = x_1 + i32(2);
    var a_2 : i32 = saturated_0(i32(smooth_0[(y_0 & (i32(7)))][_S11]) - c_2);
    var _S12 : i32 = x_1 + i32(-2);
    var b_2 : i32 = saturated_0(i32(smooth_0[(y_0 & (i32(7)))][_S12]) - c_2);
    var a_3 : i32 = saturated_0(i32(smooth_0[(y_0 & (i32(7)))][x_1 + i32(3)]) - c_2);
    var b_3 : i32 = saturated_0(i32(smooth_0[(y_0 & (i32(7)))][x_1 + i32(-3)]) - c_2);
    var a_4 : i32 = saturated_0(i32(smooth_0[((y_0 + i32(1)) & (i32(7)))][x_1]) - c_2);
    var b_4 : i32 = saturated_0(i32(smooth_0[((y_0 + i32(-1)) & (i32(7)))][x_1]) - c_2);
    var a_5 : i32 = saturated_0(i32(smooth_0[((y_0 + i32(2)) & (i32(7)))][x_1]) - c_2);
    var b_5 : i32 = saturated_0(i32(smooth_0[((y_0 + i32(-2)) & (i32(7)))][x_1]) - c_2);
    var _S13 : u32 = row_0 + u32(1);
    var _S14 : u32 = _S9 + u32(1);
    var a_6 : i32 = saturated_0(i32(smooth_0[((y_0 + i32(3)) & (i32(7)))][x_1]) - c_2);
    var b_6 : i32 = saturated_0(i32(smooth_0[((y_0 + i32(-3)) & (i32(7)))][x_1]) - c_2);
    var a_7 : i32 = saturated_0(i32(smooth_0[((y_0 + i32(1)) & (i32(7)))][_S7]) - c_2);
    var b_7 : i32 = saturated_0(i32(smooth_0[((y_0 + i32(-1)) & (i32(7)))][_S8]) - c_2);
    var a_8 : i32 = saturated_0(i32(smooth_0[((y_0 + i32(1)) & (i32(7)))][_S8]) - c_2);
    var b_8 : i32 = saturated_0(i32(smooth_0[((y_0 + i32(-1)) & (i32(7)))][_S7]) - c_2);
    var a_9 : i32 = saturated_0(i32(smooth_0[((y_0 + i32(1)) & (i32(7)))][_S11]) - c_2);
    var b_9 : i32 = saturated_0(i32(smooth_0[((y_0 + i32(-1)) & (i32(7)))][_S12]) - c_2);
    var _S15 : u32 = row_0 + u32(2);
    var _S16 : u32 = _S9 + u32(2);
    var a_10 : i32 = saturated_0(i32(smooth_0[((y_0 + i32(1)) & (i32(7)))][_S12]) - c_2);
    var b_10 : i32 = saturated_0(i32(smooth_0[((y_0 + i32(-1)) & (i32(7)))][_S11]) - c_2);
    var a_11 : i32 = saturated_0(i32(smooth_0[((y_0 + i32(2)) & (i32(7)))][_S7]) - c_2);
    var b_11 : i32 = saturated_0(i32(smooth_0[((y_0 + i32(-2)) & (i32(7)))][_S8]) - c_2);
    var a_12 : i32 = saturated_0(i32(smooth_0[((y_0 + i32(2)) & (i32(7)))][_S8]) - c_2);
    var b_12 : i32 = saturated_0(i32(smooth_0[((y_0 + i32(-2)) & (i32(7)))][_S7]) - c_2);
    return i32(at4_0(tables_0[i32(0)].filterTaps_0[row_0], i32(0))) * saturated_0(a_1 + b_1) + i32(at4_0(tables_0[i32(0)].filterTaps_0[_S9], i32(0))) * (clamp(a_1, _S10, tau_0) + clamp(b_1, _S10, tau_0)) + (i32(at4_0(tables_0[i32(0)].filterTaps_0[row_0], i32(1))) * saturated_0(a_2 + b_2) + i32(at4_0(tables_0[i32(0)].filterTaps_0[_S9], i32(1))) * (clamp(a_2, _S10, tau_0) + clamp(b_2, _S10, tau_0))) + (i32(at4_0(tables_0[i32(0)].filterTaps_0[row_0], i32(2))) * saturated_0(a_3 + b_3) + i32(at4_0(tables_0[i32(0)].filterTaps_0[_S9], i32(2))) * (clamp(a_3, _S10, tau_0) + clamp(b_3, _S10, tau_0))) + (i32(at4_0(tables_0[i32(0)].filterTaps_0[row_0], i32(3))) * saturated_0(a_4 + b_4) + i32(at4_0(tables_0[i32(0)].filterTaps_0[_S9], i32(3))) * (clamp(a_4, _S10, tau_0) + clamp(b_4, _S10, tau_0))) + (i32(at4_0(tables_0[i32(0)].filterTaps_0[_S13], i32(0))) * saturated_0(a_5 + b_5) + i32(at4_0(tables_0[i32(0)].filterTaps_0[_S14], i32(0))) * (clamp(a_5, _S10, tau_0) + clamp(b_5, _S10, tau_0))) + (i32(at4_0(tables_0[i32(0)].filterTaps_0[_S13], i32(1))) * saturated_0(a_6 + b_6) + i32(at4_0(tables_0[i32(0)].filterTaps_0[_S14], i32(1))) * (clamp(a_6, _S10, tau_0) + clamp(b_6, _S10, tau_0))) + (i32(at4_0(tables_0[i32(0)].filterTaps_0[_S13], i32(2))) * saturated_0(a_7 + b_7) + i32(at4_0(tables_0[i32(0)].filterTaps_0[_S14], i32(2))) * (clamp(a_7, _S10, tau_0) + clamp(b_7, _S10, tau_0))) + (i32(at4_0(tables_0[i32(0)].filterTaps_0[_S13], i32(3))) * saturated_0(a_8 + b_8) + i32(at4_0(tables_0[i32(0)].filterTaps_0[_S14], i32(3))) * (clamp(a_8, _S10, tau_0) + clamp(b_8, _S10, tau_0))) + (i32(at4_0(tables_0[i32(0)].filterTaps_0[_S15], i32(0))) * saturated_0(a_9 + b_9) + i32(at4_0(tables_0[i32(0)].filterTaps_0[_S16], i32(0))) * (clamp(a_9, _S10, tau_0) + clamp(b_9, _S10, tau_0))) + (i32(at4_0(tables_0[i32(0)].filterTaps_0[_S15], i32(1))) * saturated_0(a_10 + b_10) + i32(at4_0(tables_0[i32(0)].filterTaps_0[_S16], i32(1))) * (clamp(a_10, _S10, tau_0) + clamp(b_10, _S10, tau_0))) + (i32(at4_0(tables_0[i32(0)].filterTaps_0[_S15], i32(2))) * saturated_0(a_11 + b_11) + i32(at4_0(tables_0[i32(0)].filterTaps_0[_S16], i32(2))) * (clamp(a_11, _S10, tau_0) + clamp(b_11, _S10, tau_0))) + (i32(at4_0(tables_0[i32(0)].filterTaps_0[_S15], i32(3))) * saturated_0(a_12 + b_12) + i32(at4_0(tables_0[i32(0)].filterTaps_0[_S16], i32(3))) * (clamp(a_12, _S10, tau_0) + clamp(b_12, _S10, tau_0)));
}

fn smooth_change_0( table_0 : u32,  y_1 : i32,  x_2 : i32,  tau_1 : i32,  limit_0 : f32) -> i32
{
    var at_0 : array<i32, i32(7)>;
    var _S17 : i32 = ((y_1 - i32(3)) & (i32(7)));
    at_0[i32(0)] = _S17;
    var _S18 : i32 = ((y_1 + i32(1) - i32(3)) & (i32(7)));
    at_0[i32(1)] = _S18;
    var _S19 : i32 = ((y_1 + i32(2) - i32(3)) & (i32(7)));
    at_0[i32(2)] = _S19;
    var _S20 : i32 = ((y_1 + i32(3) - i32(3)) & (i32(7)));
    at_0[i32(3)] = _S20;
    var _S21 : i32 = ((y_1 + i32(4) - i32(3)) & (i32(7)));
    at_0[i32(4)] = _S21;
    var _S22 : i32 = ((y_1 + i32(5) - i32(3)) & (i32(7)));
    at_0[i32(5)] = _S22;
    var _S23 : i32 = ((y_1 + i32(6) - i32(3)) & (i32(7)));
    at_0[i32(6)] = _S23;
    var _S24 : i32 = x_2 + i32(1);
    var a_13 : f32 = smooth_0[_S20][_S24] - smooth_0[_S20][x_2];
    var _S25 : i32 = x_2 + i32(-1);
    var b_13 : f32 = smooth_0[_S20][_S25] - smooth_0[_S20][x_2];
    var _S26 : f32 = - limit_0;
    var _S27 : i32 = x_2 + i32(2);
    var a_14 : f32 = smooth_0[_S20][_S27] - smooth_0[_S20][x_2];
    var _S28 : i32 = x_2 + i32(-2);
    var b_14 : f32 = smooth_0[_S20][_S28] - smooth_0[_S20][x_2];
    var a_15 : f32 = smooth_0[_S20][x_2 + i32(3)] - smooth_0[_S20][x_2];
    var b_15 : f32 = smooth_0[_S20][x_2 + i32(-3)] - smooth_0[_S20][x_2];
    var a_16 : f32 = smooth_0[_S21][x_2] - smooth_0[_S20][x_2];
    var b_16 : f32 = smooth_0[_S19][x_2] - smooth_0[_S20][x_2];
    var a_17 : f32 = smooth_0[_S22][x_2] - smooth_0[_S20][x_2];
    var b_17 : f32 = smooth_0[_S18][x_2] - smooth_0[_S20][x_2];
    var a_18 : f32 = smooth_0[_S23][x_2] - smooth_0[_S20][x_2];
    var b_18 : f32 = smooth_0[_S17][x_2] - smooth_0[_S20][x_2];
    var a_19 : f32 = smooth_0[_S21][_S24] - smooth_0[_S20][x_2];
    var b_19 : f32 = smooth_0[_S19][_S25] - smooth_0[_S20][x_2];
    var a_20 : f32 = smooth_0[_S21][_S25] - smooth_0[_S20][x_2];
    var b_20 : f32 = smooth_0[_S19][_S24] - smooth_0[_S20][x_2];
    var a_21 : f32 = smooth_0[_S21][_S27] - smooth_0[_S20][x_2];
    var b_21 : f32 = smooth_0[_S19][_S28] - smooth_0[_S20][x_2];
    var a_22 : f32 = smooth_0[_S21][_S28] - smooth_0[_S20][x_2];
    var b_22 : f32 = smooth_0[_S19][_S27] - smooth_0[_S20][x_2];
    var a_23 : f32 = smooth_0[_S22][_S24] - smooth_0[_S20][x_2];
    var b_23 : f32 = smooth_0[_S18][_S25] - smooth_0[_S20][x_2];
    var a_24 : f32 = smooth_0[_S22][_S25] - smooth_0[_S20][x_2];
    var b_24 : f32 = smooth_0[_S18][_S24] - smooth_0[_S20][x_2];
    var sum_0 : f32 = 32.0f + at4_0(tables_0[i32(0)].filterTaps_0[table_0], i32(0)) * (a_13 + b_13) + at4_0(tables_0[i32(0)].filterTaps_0[table_0 + u32(3)], i32(0)) * (clamp(a_13, _S26, limit_0) + clamp(b_13, _S26, limit_0)) + at4_0(tables_0[i32(0)].filterTaps_0[table_0], i32(1)) * (a_14 + b_14) + at4_0(tables_0[i32(0)].filterTaps_0[table_0 + u32(3)], i32(1)) * (clamp(a_14, _S26, limit_0) + clamp(b_14, _S26, limit_0)) + at4_0(tables_0[i32(0)].filterTaps_0[table_0], i32(2)) * (a_15 + b_15) + at4_0(tables_0[i32(0)].filterTaps_0[table_0 + u32(3)], i32(2)) * (clamp(a_15, _S26, limit_0) + clamp(b_15, _S26, limit_0)) + at4_0(tables_0[i32(0)].filterTaps_0[table_0], i32(3)) * (a_16 + b_16) + at4_0(tables_0[i32(0)].filterTaps_0[table_0 + u32(3)], i32(3)) * (clamp(a_16, _S26, limit_0) + clamp(b_16, _S26, limit_0)) + at4_0(tables_0[i32(0)].filterTaps_0[table_0 + u32(1)], i32(0)) * (a_17 + b_17) + at4_0(tables_0[i32(0)].filterTaps_0[table_0 + u32(4)], i32(0)) * (clamp(a_17, _S26, limit_0) + clamp(b_17, _S26, limit_0)) + at4_0(tables_0[i32(0)].filterTaps_0[table_0 + u32(1)], i32(1)) * (a_18 + b_18) + at4_0(tables_0[i32(0)].filterTaps_0[table_0 + u32(4)], i32(1)) * (clamp(a_18, _S26, limit_0) + clamp(b_18, _S26, limit_0)) + at4_0(tables_0[i32(0)].filterTaps_0[table_0 + u32(1)], i32(2)) * (a_19 + b_19) + at4_0(tables_0[i32(0)].filterTaps_0[table_0 + u32(4)], i32(2)) * (clamp(a_19, _S26, limit_0) + clamp(b_19, _S26, limit_0)) + at4_0(tables_0[i32(0)].filterTaps_0[table_0 + u32(1)], i32(3)) * (a_20 + b_20) + at4_0(tables_0[i32(0)].filterTaps_0[table_0 + u32(4)], i32(3)) * (clamp(a_20, _S26, limit_0) + clamp(b_20, _S26, limit_0)) + at4_0(tables_0[i32(0)].filterTaps_0[table_0 + u32(2)], i32(0)) * (a_21 + b_21) + at4_0(tables_0[i32(0)].filterTaps_0[table_0 + u32(5)], i32(0)) * (clamp(a_21, _S26, limit_0) + clamp(b_21, _S26, limit_0)) + at4_0(tables_0[i32(0)].filterTaps_0[table_0 + u32(2)], i32(1)) * (a_22 + b_22) + at4_0(tables_0[i32(0)].filterTaps_0[table_0 + u32(5)], i32(1)) * (clamp(a_22, _S26, limit_0) + clamp(b_22, _S26, limit_0)) + at4_0(tables_0[i32(0)].filterTaps_0[table_0 + u32(2)], i32(2)) * (a_23 + b_23) + at4_0(tables_0[i32(0)].filterTaps_0[table_0 + u32(5)], i32(2)) * (clamp(a_23, _S26, limit_0) + clamp(b_23, _S26, limit_0)) + at4_0(tables_0[i32(0)].filterTaps_0[table_0 + u32(2)], i32(3)) * (a_24 + b_24) + at4_0(tables_0[i32(0)].filterTaps_0[table_0 + u32(5)], i32(3)) * (clamp(a_24, _S26, limit_0) + clamp(b_24, _S26, limit_0));
    if((max(max(max(max(max(max(max(max(max(max(max(max(0.0f, abs(a_13) + abs(b_13)), abs(a_14) + abs(b_14)), abs(a_15) + abs(b_15)), abs(a_16) + abs(b_16)), abs(a_17) + abs(b_17)), abs(a_18) + abs(b_18)), abs(a_19) + abs(b_19)), abs(a_20) + abs(b_20)), abs(a_21) + abs(b_21)), abs(a_22) + abs(b_22)), abs(a_23) + abs(b_23)), abs(a_24) + abs(b_24))) > 10800.0f)
    {
        return ((far_sum_0(table_0, y_1, x_2, tau_1) + i32(32)) >> (u32(6)));
    }
    return i32(floor(sum_0 * 0.015625f));
}

struct column_of_0
{
     l_0 : array<i32, i32(9)>,
     a_25 : array<i32, i32(5)>,
     low_0 : u32,
     high_0 : u32,
     stride_0 : i32,
     rows_1 : i32,
     j_0 : i32,
     on_0 : bool,
     second_0 : bool,
     turned_0 : bool,
};

fn mirror_0( i_1 : i32,  n_0 : i32,  odd_0 : ptr<function, bool>) -> i32
{
    var j_1 : i32;
    if(i_1 < i32(0))
    {
        var _S29 : i32 = i32(2) * n_0;
        var _S30 : i32 = _S29 - i32(1);
        var _S31 : i32 = (i32(-1) - i_1) % _S29;
        j_1 = _S30 - _S31;
    }
    else
    {
        var _S32 : i32 = i_1 % (i32(2) * n_0);
        j_1 = _S32;
    }
    var _S33 : bool = j_1 >= n_0;
    (*odd_0) = _S33;
    if(_S33)
    {
        j_1 = i32(2) * n_0 - i32(1) - j_1;
    }
    return j_1;
}

fn column_of_x24init_0( i_2 : u32,  tile_0 : u32,  c_3 : u32,  depth_0 : u32,  left_1 : i32) -> column_of_0
{
    var components_1 : i32 = tiles_0[tile_0].components_0;
    var _S34 : column_of_0;
    var _S35 : u32 = depth_0 + u32(1);
    _S34.rows_1 = ((tiles_0[tile_0].paddedRows_0) >> (_S35));
    _S34.stride_0 = ((tiles_0[tile_0].paddedCols_0) >> (_S35));
    var _S36 : bool = i_2 >= u32(76);
    _S34.second_0 = _S36;
    var _S37 : i32;
    if(_S36)
    {
        _S37 = i32(i_2) - i32(76);
    }
    else
    {
        _S37 = i32(i_2);
    }
    _S34.j_0 = _S37;
    if(_S34.second_0)
    {
        _S37 = i32(2);
    }
    else
    {
        _S37 = i32(4);
    }
    var reach_0 : i32 = _S37 + i32(2);
    _S34.on_0 = (_S34.j_0) < (min(i32(64), _S34.stride_0 - left_1) + i32(2) * reach_0);
    var _S38 : i32 = left_1 + _S34.j_0 - reach_0;
    var _S39 : bool = _S34.turned_0;
    var column_0 : i32 = mirror_0(_S38, _S34.stride_0, &(_S39));
    _S34.turned_0 = _S39;
    var _S40 : bool;
    if(_S39)
    {
        _S40 = _S34.second_0;
    }
    else
    {
        _S40 = false;
    }
    _S34.turned_0 = _S40;
    var area_0 : u32 = u32(_S34.rows_1 * _S34.stride_0);
    var subbands_0 : u32 = tiles_0[tile_0].coefs_0 + u32(components_1) * area_0;
    var _S41 : u32;
    if(_S34.second_0)
    {
        _S41 = subbands_0;
    }
    else
    {
        _S41 = tiles_0[tile_0].depthStart_0[_S35];
    }
    var _S42 : u32 = u32(column_0);
    _S34.low_0 = _S41 + c_3 * area_0 + _S42;
    if(_S34.second_0)
    {
        _S37 = i32(2);
    }
    else
    {
        _S37 = i32(1);
    }
    _S34.high_0 = subbands_0 + (u32(_S37 * components_1) + c_3) * area_0 + _S42;
    return _S34;
}

fn mirrored_0( i_3 : i32,  n_1 : i32) -> i32
{
    var j_2 : i32 = abs(i_3);
    var _S43 : i32;
    if(j_2 < n_1)
    {
        _S43 = j_2;
    }
    else
    {
        _S43 = i32(2) * (n_1 - i32(1)) - j_2;
    }
    return _S43;
}

struct five_rows_0
{
     row_1 : array<u32, i32(5)>,
     sum_1 : u32,
};

fn five_rows_x24init_0() -> five_rows_0
{
    var _S44 : five_rows_0;
    _S44.row_1[u32(0)] = u32(0);
    _S44.row_1[u32(1)] = u32(0);
    _S44.row_1[u32(2)] = u32(0);
    _S44.row_1[u32(3)] = u32(0);
    _S44.row_1[u32(4)] = u32(0);
    _S44.sum_1 = u32(0);
    return _S44;
}

fn mirror_1( i_4 : i32,  n_2 : i32,  odd_1 : ptr<function, bool>) -> i32
{
    var j_3 : i32;
    if(i_4 < i32(0))
    {
        var _S45 : i32 = i32(2) * n_2;
        var _S46 : i32 = _S45 - i32(1);
        var _S47 : i32 = (i32(-1) - i_4) % _S45;
        j_3 = _S46 - _S47;
    }
    else
    {
        var _S48 : i32 = i_4 % (i32(2) * n_2);
        j_3 = _S48;
    }
    var _S49 : bool = j_3 >= n_2;
    (*odd_1) = _S49;
    if(_S49)
    {
        j_3 = i32(2) * n_2 - i32(1) - j_3;
    }
    return j_3;
}

fn mirror_2( i_5 : i32,  n_3 : i32) -> i32
{
    var odd_2 : bool;
    var _S50 : i32 = mirror_1(i_5, n_3, &(odd_2));
    return _S50;
}

fn own_memory_load_0( at_1 : u32) -> i32
{
    return samples_0[at_1];
}

fn column_of_low_at_0( this_2 : column_of_0,  y_2 : i32) -> i32
{
    var _S51 : bool;
    if(y_2 < (this_2.rows_1))
    {
        _S51 = y_2 >= i32(0);
    }
    else
    {
        _S51 = false;
    }
    var row_2 : i32;
    if(_S51)
    {
        row_2 = y_2;
    }
    else
    {
        var _S52 : i32 = mirror_2(y_2, this_2.rows_1);
        row_2 = _S52;
    }
    if(this_2.on_0)
    {
        row_2 = own_memory_load_0(this_2.low_0 + u32(row_2 * this_2.stride_0));
    }
    else
    {
        row_2 = i32(0);
    }
    return row_2;
}

fn mirror_3( i_6 : i32,  n_4 : i32,  odd_3 : ptr<function, bool>) -> i32
{
    var j_4 : i32;
    if(i_6 < i32(0))
    {
        var _S53 : i32 = i32(2) * n_4;
        var _S54 : i32 = _S53 - i32(1);
        var _S55 : i32 = (i32(-1) - i_6) % _S53;
        j_4 = _S54 - _S55;
    }
    else
    {
        var _S56 : i32 = i_6 % (i32(2) * n_4);
        j_4 = _S56;
    }
    var _S57 : bool = j_4 >= n_4;
    (*odd_3) = _S57;
    if(_S57)
    {
        j_4 = i32(2) * n_4 - i32(1) - j_4;
    }
    return j_4;
}

fn column_of_high_at_0( this_3 : column_of_0,  y_3 : i32) -> i32
{
    var odd_4 : bool = false;
    var _S58 : bool;
    if(y_3 < i32(0))
    {
        _S58 = true;
    }
    else
    {
        _S58 = y_3 >= (this_3.rows_1);
    }
    var v_4 : i32;
    if(_S58)
    {
        var _S59 : i32 = mirror_3(y_3, this_3.rows_1, &(odd_4));
        v_4 = _S59;
    }
    else
    {
        v_4 = y_3;
    }
    if(this_3.on_0)
    {
        v_4 = own_memory_load_0(this_3.high_0 + u32(v_4 * this_3.stride_0));
    }
    else
    {
        v_4 = i32(0);
    }
    if(odd_4)
    {
        v_4 = - v_4;
    }
    return v_4;
}

fn column_of_move_0( this_4 : ptr<function, column_of_0>,  p_0 : i32,  anywhere_0 : bool)
{
    var _S60 : i32;
    if(anywhere_0)
    {
        var _S61 : i32 = column_of_low_at_0((*this_4), p_0 - i32(4));
        _S60 = _S61;
    }
    else
    {
        _S60 = (*this_4).l_0[i32(1)];
    }
    (*this_4).l_0[i32(0)] = _S60;
    if(anywhere_0)
    {
        var _S62 : i32 = column_of_low_at_0((*this_4), p_0 + i32(1) - i32(4));
        _S60 = _S62;
    }
    else
    {
        _S60 = (*this_4).l_0[i32(2)];
    }
    (*this_4).l_0[i32(1)] = _S60;
    if(anywhere_0)
    {
        var _S63 : i32 = column_of_low_at_0((*this_4), p_0 + i32(2) - i32(4));
        _S60 = _S63;
    }
    else
    {
        _S60 = (*this_4).l_0[i32(3)];
    }
    (*this_4).l_0[i32(2)] = _S60;
    if(anywhere_0)
    {
        var _S64 : i32 = column_of_low_at_0((*this_4), p_0 + i32(3) - i32(4));
        _S60 = _S64;
    }
    else
    {
        _S60 = (*this_4).l_0[i32(4)];
    }
    (*this_4).l_0[i32(3)] = _S60;
    if(anywhere_0)
    {
        var _S65 : i32 = column_of_low_at_0((*this_4), p_0 + i32(4) - i32(4));
        _S60 = _S65;
    }
    else
    {
        _S60 = (*this_4).l_0[i32(5)];
    }
    (*this_4).l_0[i32(4)] = _S60;
    if(anywhere_0)
    {
        var _S66 : i32 = column_of_low_at_0((*this_4), p_0 + i32(5) - i32(4));
        _S60 = _S66;
    }
    else
    {
        _S60 = (*this_4).l_0[i32(6)];
    }
    (*this_4).l_0[i32(5)] = _S60;
    if(anywhere_0)
    {
        var _S67 : i32 = column_of_low_at_0((*this_4), p_0 + i32(6) - i32(4));
        _S60 = _S67;
    }
    else
    {
        _S60 = (*this_4).l_0[i32(7)];
    }
    (*this_4).l_0[i32(6)] = _S60;
    if(anywhere_0)
    {
        var _S68 : i32 = column_of_low_at_0((*this_4), p_0 + i32(7) - i32(4));
        _S60 = _S68;
    }
    else
    {
        _S60 = (*this_4).l_0[i32(8)];
    }
    (*this_4).l_0[i32(7)] = _S60;
    if(anywhere_0)
    {
        var _S69 : i32 = column_of_high_at_0((*this_4), p_0 - i32(2));
        _S60 = _S69;
    }
    else
    {
        _S60 = (*this_4).a_25[i32(1)];
    }
    (*this_4).a_25[i32(0)] = _S60;
    if(anywhere_0)
    {
        var _S70 : i32 = column_of_high_at_0((*this_4), p_0 + i32(1) - i32(2));
        _S60 = _S70;
    }
    else
    {
        _S60 = (*this_4).a_25[i32(2)];
    }
    (*this_4).a_25[i32(1)] = _S60;
    if(anywhere_0)
    {
        var _S71 : i32 = column_of_high_at_0((*this_4), p_0 + i32(2) - i32(2));
        _S60 = _S71;
    }
    else
    {
        _S60 = (*this_4).a_25[i32(3)];
    }
    (*this_4).a_25[i32(2)] = _S60;
    if(anywhere_0)
    {
        var _S72 : i32 = column_of_high_at_0((*this_4), p_0 + i32(3) - i32(2));
        _S60 = _S72;
    }
    else
    {
        _S60 = (*this_4).a_25[i32(4)];
    }
    (*this_4).a_25[i32(3)] = _S60;
    var _S73 : i32 = column_of_low_at_0((*this_4), p_0 + i32(4));
    (*this_4).l_0[i32(8)] = _S73;
    var _S74 : i32 = column_of_high_at_0((*this_4), p_0 + i32(2));
    (*this_4).a_25[i32(4)] = _S74;
    return;
}

struct long_sum_0
{
     high_1 : i32,
     low_1 : i32,
};

fn long_sum_x24init_0( high_2 : i32,  low_2 : i32) -> long_sum_0
{
    var _S75 : long_sum_0;
    _S75.high_1 = high_2;
    _S75.low_1 = low_2;
    return _S75;
}

fn long_sum_add_0( this_5 : ptr<function, long_sum_0>,  tap_0 : i32,  x_3 : i32)
{
    (*this_5).high_1 = (*this_5).high_1 + tap_0 * ((x_3 >> (u32(13))));
    (*this_5).low_1 = (*this_5).low_1 + tap_0 * ((x_3 & (i32(8191))));
    return;
}

fn both_0( a_26 : long_sum_0,  b_25 : long_sum_0) -> vec2<i32>
{
    return (vec2<i32>(a_26.high_1 + b_25.high_1 + (((a_26.low_1 + b_25.low_1 + i32(32768)) >> (u32(13)))), a_26.high_1 - b_25.high_1 + (((a_26.low_1 - b_25.low_1 + i32(32768)) >> (u32(13))))) >> (vec2<u32>(u32(3))));
}

fn pair_of_0( l_1 : array<i32, i32(9)>,  h_0 : array<i32, i32(5)>) -> vec2<i32>
{
    var _S76 : long_sum_0 = long_sum_x24init_0(i32(0), i32(0));
    var sum_2 : long_sum_0 = _S76;
    var apart_0 : long_sum_0 = _S76;
    long_sum_add_0(&(sum_2), i32(60490), l_1[i32(4)]);
    long_sum_add_0(&(sum_2), i32(2101), l_1[i32(5)] + l_1[i32(3)]);
    long_sum_add_0(&(sum_2), i32(988), l_1[i32(6)] + l_1[i32(2)]);
    long_sum_add_0(&(sum_2), i32(-619), l_1[i32(7)] + l_1[i32(1)]);
    long_sum_add_0(&(sum_2), i32(53), l_1[i32(8)] + l_1[i32(0)]);
    long_sum_add_0(&(sum_2), i32(-8960), h_0[i32(3)] - h_0[i32(1)]);
    long_sum_add_0(&(sum_2), i32(1552), h_0[i32(4)] - h_0[i32(0)]);
    long_sum_add_0(&(apart_0), i32(-10867), l_1[i32(5)] - l_1[i32(3)]);
    long_sum_add_0(&(apart_0), i32(1502), l_1[i32(6)] - l_1[i32(2)]);
    long_sum_add_0(&(apart_0), i32(-203), l_1[i32(7)] - l_1[i32(1)]);
    long_sum_add_0(&(apart_0), i32(27), l_1[i32(8)] - l_1[i32(0)]);
    long_sum_add_0(&(apart_0), i32(49364), h_0[i32(2)]);
    long_sum_add_0(&(apart_0), i32(-1210), h_0[i32(3)] + h_0[i32(1)]);
    long_sum_add_0(&(apart_0), i32(802), h_0[i32(4)] + h_0[i32(0)]);
    return both_0(sum_2, apart_0);
}

var<workgroup> row_high_0 : array<array<i32, i32(72)>, i32(2)>;

var<workgroup> row_low_0 : array<array<i32, i32(76)>, i32(2)>;

fn column_of_give_0( this_6 : column_of_0)
{
    if(!this_6.on_0)
    {
        return;
    }
    var o_0 : vec2<i32> = pair_of_0(this_6.l_0, this_6.a_25);
    if(this_6.second_0)
    {
        var _S77 : i32;
        if(this_6.turned_0)
        {
            _S77 = - o_0.x;
        }
        else
        {
            _S77 = o_0.x;
        }
        row_high_0[i32(0)][this_6.j_0] = _S77;
        if(this_6.turned_0)
        {
            _S77 = - o_0.y;
        }
        else
        {
            _S77 = o_0.y;
        }
        row_high_0[i32(1)][this_6.j_0] = _S77;
    }
    else
    {
        row_low_0[i32(0)][this_6.j_0] = o_0.x;
        row_low_0[i32(1)][this_6.j_0] = o_0.y;
    }
    return;
}

fn pair_at_0( r_5 : i32,  q_0 : i32) -> vec2<i32>
{
    var l_2 : array<i32, i32(9)>;
    l_2[i32(0)] = row_low_0[r_5][q_0];
    var _S78 : i32 = q_0 + i32(1);
    l_2[i32(1)] = row_low_0[r_5][_S78];
    var _S79 : i32 = q_0 + i32(2);
    l_2[i32(2)] = row_low_0[r_5][_S79];
    var _S80 : i32 = q_0 + i32(3);
    l_2[i32(3)] = row_low_0[r_5][_S80];
    var _S81 : i32 = q_0 + i32(4);
    l_2[i32(4)] = row_low_0[r_5][_S81];
    l_2[i32(5)] = row_low_0[r_5][q_0 + i32(5)];
    l_2[i32(6)] = row_low_0[r_5][q_0 + i32(6)];
    l_2[i32(7)] = row_low_0[r_5][q_0 + i32(7)];
    l_2[i32(8)] = row_low_0[r_5][q_0 + i32(8)];
    var h_1 : array<i32, i32(5)>;
    h_1[i32(0)] = row_high_0[r_5][q_0];
    h_1[i32(1)] = row_high_0[r_5][_S78];
    h_1[i32(2)] = row_high_0[r_5][_S79];
    h_1[i32(3)] = row_high_0[r_5][_S80];
    h_1[i32(4)] = row_high_0[r_5][_S81];
    return pair_of_0(l_2, h_1);
}

var<workgroup> fresh_0 : array<array<i32, i32(136)>, i32(2)>;

var<workgroup> steep_0 : array<array<u32, i32(136)>, i32(2)>;

fn gradient_0( a_27 : f32,  b_26 : f32,  c_4 : f32) -> u32
{
    return min(((u32(abs(a_27 - c_4 + (b_26 - c_4))) + u32(1)) >> (u32(1))), u32(1310));
}

fn five_rows_add_0( this_7 : ptr<function, five_rows_0>,  newest_0 : u32)
{
    (*this_7).sum_1 = (*this_7).sum_1 + (newest_0 - (*this_7).row_1[i32(0)]);
    (*this_7).row_1[u32(0)] = (*this_7).row_1[u32(1)];
    (*this_7).row_1[u32(1)] = (*this_7).row_1[u32(2)];
    (*this_7).row_1[u32(2)] = (*this_7).row_1[u32(3)];
    (*this_7).row_1[u32(3)] = (*this_7).row_1[u32(4)];
    (*this_7).row_1[i32(4)] = newest_0;
    return;
}

fn activity_of_0( sum_3 : u32,  limits_1 : array<i32, i32(7)>) -> u32
{
    var _S82 : i32 = i32(sum_3);
    var _S83 : i32;
    if(_S82 >= (limits_1[u32(0)]))
    {
        _S83 = i32(1);
    }
    else
    {
        _S83 = i32(0);
    }
    var _S84 : u32 = u32(_S83);
    if(_S82 >= (limits_1[u32(1)]))
    {
        _S83 = i32(1);
    }
    else
    {
        _S83 = i32(0);
    }
    var reached_0 : u32 = _S84 + u32(_S83);
    if(_S82 >= (limits_1[u32(2)]))
    {
        _S83 = i32(1);
    }
    else
    {
        _S83 = i32(0);
    }
    var reached_1 : u32 = reached_0 + u32(_S83);
    if(_S82 >= (limits_1[u32(3)]))
    {
        _S83 = i32(1);
    }
    else
    {
        _S83 = i32(0);
    }
    var reached_2 : u32 = reached_1 + u32(_S83);
    if(_S82 >= (limits_1[u32(4)]))
    {
        _S83 = i32(1);
    }
    else
    {
        _S83 = i32(0);
    }
    var reached_3 : u32 = reached_2 + u32(_S83);
    if(_S82 >= (limits_1[u32(5)]))
    {
        _S83 = i32(1);
    }
    else
    {
        _S83 = i32(0);
    }
    var reached_4 : u32 = reached_3 + u32(_S83);
    if(_S82 >= (limits_1[u32(6)]))
    {
        _S83 = i32(1);
    }
    else
    {
        _S83 = i32(0);
    }
    var reached_5 : u32 = reached_4 + u32(_S83);
    return reached_5;
}

fn wave_up_smooth_0( i_7 : u32,  tile_1 : u32,  c_5 : u32,  left_2 : i32)
{
    var _S85 : i32;
    var _S86 : bool;
    var _S87 : column_of_0 = column_of_x24init_0(i_7, tile_1, c_5, u32(1), left_2);
    var col_0 : column_of_0 = _S87;
    var half_0 : i32 = ((tiles_0[tile_1].paddedRows_0) >> (u32(2)));
    var rows_2 : i32 = i32(2) * half_0;
    var cols_1 : i32 = i32(2) * col_0.stride_0;
    var _S88 : i32 = min(i32(64), col_0.stride_0 - left_2);
    var _S89 : u32 = tiles_0[tile_1].depthStart_0[i32(1)] + c_5 * u32(rows_2) * u32(cols_1) + u32(i32(2) * left_2);
    var pairs_1 : i32 = _S88 + i32(4);
    var _S90 : i32 = i32(i_7);
    var r_6 : i32;
    if(_S90 >= pairs_1)
    {
        r_6 = i32(1);
    }
    else
    {
        r_6 = i32(0);
    }
    var q_1 : i32 = _S90 - r_6 * pairs_1 - i32(2);
    var _S91 : i32 = i32(2) * (left_2 + q_1);
    var _S92 : i32 = mirrored_0(_S91, cols_1) / i32(2) - left_2 + i32(2);
    var _S93 : i32 = mirrored_0(_S91 + i32(1), cols_1) / i32(2) - left_2 + i32(2);
    var tau_2 : i32 = tiles_0[tile_1].limits_0[i32(15)];
    var _S94 : f32 = f32(tiles_0[tile_1].limits_0[i32(15)]);
    var _S95 : u32 = min(c_5, u32(2)) * u32(8);
    var limits_2 : array<i32, i32(7)>;
    limits_2[u32(0)] = tiles_0[tile_1].limits_0[u32(8)];
    limits_2[u32(1)] = tiles_0[tile_1].limits_0[u32(9)];
    limits_2[u32(2)] = tiles_0[tile_1].limits_0[u32(10)];
    limits_2[u32(3)] = tiles_0[tile_1].limits_0[u32(11)];
    limits_2[u32(4)] = tiles_0[tile_1].limits_0[u32(12)];
    limits_2[u32(5)] = tiles_0[tile_1].limits_0[u32(13)];
    limits_2[u32(6)] = tiles_0[tile_1].limits_0[u32(14)];
    var _S96 : i32 = _S90 + i32(4);
    var gradients_0 : five_rows_0 = five_rows_x24init_0();
    var s_0 : i32 = i32(-2);
    var before_0 : i32 = i32(0);
    var now_0 : i32 = i32(0);
    var next_0 : i32 = i32(0);
    loop
    {
        if(s_0 < (half_0 + i32(2)))
        {
        }
        else
        {
            break;
        }
        var before_1 : i32;
        var now_1 : i32;
        if(s_0 < half_0)
        {
            var _S97 : bool = s_0 < i32(0);
            if(_S97)
            {
                before_1 = i32(-1) - s_0;
            }
            else
            {
                before_1 = s_0;
            }
            column_of_move_0(&(col_0), before_1, s_0 <= i32(0));
            column_of_give_0(col_0);
            workgroupBarrier();
            if(i_7 < u32(i32(2) * pairs_1))
            {
                var o_1 : vec2<i32> = pair_at_0(r_6, _S92);
                if(_S93 != _S92)
                {
                    o_1[i32(1)] = pair_at_0(r_6, _S93).y;
                }
                if(_S97)
                {
                    now_1 = - (i32(2) * before_1 + r_6);
                }
                else
                {
                    now_1 = i32(2) * before_1 + r_6;
                }
                var first_0 : i32 = i32(2) * q_1 + i32(4);
                smooth_0[(now_1 & (i32(7)))][first_0] = f32(((o_1.x + i32(2)) >> (u32(2))));
                var _S98 : i32 = first_0 + i32(1);
                smooth_0[(now_1 & (i32(7)))][_S98] = f32(((o_1.y + i32(2)) >> (u32(2))));
                fresh_0[r_6][first_0] = o_1.x;
                fresh_0[r_6][_S98] = o_1.y;
            }
        }
        else
        {
            workgroupBarrier();
            if(i_7 < u32(136))
            {
                var y_4 : i32 = i32(2) * s_0;
                var _S99 : i32 = i32(2) * (rows_2 - i32(1)) - y_4;
                smooth_0[(y_4 & (i32(7)))][i_7] = smooth_0[(_S99 & (i32(7)))][i_7];
                smooth_0[((y_4 + i32(1)) & (i32(7)))][i_7] = smooth_0[((_S99 - i32(1)) & (i32(7)))][i_7];
            }
        }
        workgroupBarrier();
        if(s_0 < i32(-1))
        {
            s_0 = s_0 + i32(1);
            continue;
        }
        var _S100 : i32 = i32(2) * _S88;
        if(i_7 < u32(_S100 + i32(4)))
        {
            var g_0 : i32 = _S90 + i32(2);
            var at_2 : vec4<i32> = ((vec4<i32>((i32(2) * s_0)) + vec4<i32>(i32(-2), i32(-1), i32(0), i32(1))) & (vec4<i32>(i32(7))));
            var _S101 : i32 = g_0 - i32(1);
            var _S102 : i32 = g_0 + i32(1);
            steep_0[i32(0)][g_0] = gradient_0(smooth_0[at_2.y][_S101], smooth_0[at_2.y][_S102], smooth_0[at_2.y][g_0]) + gradient_0(smooth_0[at_2.x][g_0], smooth_0[at_2.z][g_0], smooth_0[at_2.y][g_0]);
            steep_0[i32(1)][g_0] = gradient_0(smooth_0[at_2.z][_S101], smooth_0[at_2.z][_S102], smooth_0[at_2.z][g_0]) + gradient_0(smooth_0[at_2.y][g_0], smooth_0[at_2.w][g_0], smooth_0[at_2.z][g_0]);
        }
        workgroupBarrier();
        var next_1 : i32;
        if(!(i_7 >= u32(_S100)))
        {
            loop
            {
                loop
                {
                    loop
                    {
                        var _S103 : i32 = i32(2) * s_0 - i32(3);
                        _S85 = _S103;
                        if(_S103 < i32(-4))
                        {
                            break;
                        }
                        five_rows_add_0(&(gradients_0), steep_0[i32(0)][_S96 - i32(2)] + steep_0[i32(0)][_S96 - i32(1)] + steep_0[i32(0)][_S96] + steep_0[i32(0)][_S96 + i32(1)] + steep_0[i32(0)][_S96 + i32(2)]);
                        if(_S103 < i32(0))
                        {
                            _S86 = true;
                        }
                        else
                        {
                            _S86 = _S103 >= rows_2;
                        }
                        if(_S86)
                        {
                            break;
                        }
                        var change_0 : i32 = smooth_change_0((_S95 + activity_of_0(gradients_0.sum_1, limits_2)) * u32(6), _S103, _S96, tau_2, _S94);
                        samples_0[_S89 + u32(_S103 * cols_1) + i_7] = before_0 + change_0;
                        break;
                    }
                    break;
                }
                loop
                {
                    loop
                    {
                        var y_5 : i32 = _S85 + i32(1);
                        if(y_5 < i32(-4))
                        {
                            break;
                        }
                        five_rows_add_0(&(gradients_0), steep_0[i32(1)][_S96 - i32(2)] + steep_0[i32(1)][_S96 - i32(1)] + steep_0[i32(1)][_S96] + steep_0[i32(1)][_S96 + i32(1)] + steep_0[i32(1)][_S96 + i32(2)]);
                        if(y_5 < i32(0))
                        {
                            _S86 = true;
                        }
                        else
                        {
                            _S86 = y_5 >= rows_2;
                        }
                        if(_S86)
                        {
                            break;
                        }
                        var change_1 : i32 = smooth_change_0((_S95 + activity_of_0(gradients_0.sum_1, limits_2)) * u32(6), y_5, _S96, tau_2, _S94);
                        samples_0[_S89 + u32(y_5 * cols_1) + i_7] = now_0 + change_1;
                        break;
                    }
                    break;
                }
                break;
            }
            before_1 = next_0;
            now_1 = fresh_0[i32(0)][_S96];
            next_1 = fresh_0[i32(1)][_S96];
        }
        else
        {
            before_1 = before_0;
            now_1 = now_0;
            next_1 = next_0;
        }
        before_0 = before_1;
        now_0 = now_1;
        next_0 = next_1;
        s_0 = s_0 + i32(1);
    }
    return;
}

fn smooth_change_1( table_1 : u32,  y_6 : i32,  x_4 : i32,  tau_3 : i32,  limit_1 : f32) -> i32
{
    var at_3 : array<i32, i32(7)>;
    var _S104 : i32 = ((y_6 - i32(3)) & (i32(7)));
    at_3[i32(0)] = _S104;
    var _S105 : i32 = ((y_6 + i32(1) - i32(3)) & (i32(7)));
    at_3[i32(1)] = _S105;
    var _S106 : i32 = ((y_6 + i32(2) - i32(3)) & (i32(7)));
    at_3[i32(2)] = _S106;
    var _S107 : i32 = ((y_6 + i32(3) - i32(3)) & (i32(7)));
    at_3[i32(3)] = _S107;
    var _S108 : i32 = ((y_6 + i32(4) - i32(3)) & (i32(7)));
    at_3[i32(4)] = _S108;
    var _S109 : i32 = ((y_6 + i32(5) - i32(3)) & (i32(7)));
    at_3[i32(5)] = _S109;
    var _S110 : i32 = ((y_6 + i32(6) - i32(3)) & (i32(7)));
    at_3[i32(6)] = _S110;
    var _S111 : i32 = x_4 + i32(1);
    var a_28 : f32 = smooth_0[_S107][_S111] - smooth_0[_S107][x_4];
    var _S112 : i32 = x_4 + i32(-1);
    var b_27 : f32 = smooth_0[_S107][_S112] - smooth_0[_S107][x_4];
    var _S113 : f32 = - limit_1;
    var _S114 : i32 = x_4 + i32(2);
    var a_29 : f32 = smooth_0[_S107][_S114] - smooth_0[_S107][x_4];
    var _S115 : i32 = x_4 + i32(-2);
    var b_28 : f32 = smooth_0[_S107][_S115] - smooth_0[_S107][x_4];
    var a_30 : f32 = smooth_0[_S107][x_4 + i32(3)] - smooth_0[_S107][x_4];
    var b_29 : f32 = smooth_0[_S107][x_4 + i32(-3)] - smooth_0[_S107][x_4];
    var a_31 : f32 = smooth_0[_S108][x_4] - smooth_0[_S107][x_4];
    var b_30 : f32 = smooth_0[_S106][x_4] - smooth_0[_S107][x_4];
    var a_32 : f32 = smooth_0[_S109][x_4] - smooth_0[_S107][x_4];
    var b_31 : f32 = smooth_0[_S105][x_4] - smooth_0[_S107][x_4];
    var a_33 : f32 = smooth_0[_S110][x_4] - smooth_0[_S107][x_4];
    var b_32 : f32 = smooth_0[_S104][x_4] - smooth_0[_S107][x_4];
    var a_34 : f32 = smooth_0[_S108][_S111] - smooth_0[_S107][x_4];
    var b_33 : f32 = smooth_0[_S106][_S112] - smooth_0[_S107][x_4];
    var a_35 : f32 = smooth_0[_S108][_S112] - smooth_0[_S107][x_4];
    var b_34 : f32 = smooth_0[_S106][_S111] - smooth_0[_S107][x_4];
    var a_36 : f32 = smooth_0[_S108][_S114] - smooth_0[_S107][x_4];
    var b_35 : f32 = smooth_0[_S106][_S115] - smooth_0[_S107][x_4];
    var a_37 : f32 = smooth_0[_S108][_S115] - smooth_0[_S107][x_4];
    var b_36 : f32 = smooth_0[_S106][_S114] - smooth_0[_S107][x_4];
    var a_38 : f32 = smooth_0[_S109][_S111] - smooth_0[_S107][x_4];
    var b_37 : f32 = smooth_0[_S105][_S112] - smooth_0[_S107][x_4];
    var a_39 : f32 = smooth_0[_S109][_S112] - smooth_0[_S107][x_4];
    var b_38 : f32 = smooth_0[_S105][_S111] - smooth_0[_S107][x_4];
    var sum_4 : f32 = 64.0f + at4_0(tables_0[i32(0)].filterTaps_0[table_1], i32(0)) * (a_28 + b_27) + at4_0(tables_0[i32(0)].filterTaps_0[table_1 + u32(3)], i32(0)) * (clamp(a_28, _S113, limit_1) + clamp(b_27, _S113, limit_1)) + at4_0(tables_0[i32(0)].filterTaps_0[table_1], i32(1)) * (a_29 + b_28) + at4_0(tables_0[i32(0)].filterTaps_0[table_1 + u32(3)], i32(1)) * (clamp(a_29, _S113, limit_1) + clamp(b_28, _S113, limit_1)) + at4_0(tables_0[i32(0)].filterTaps_0[table_1], i32(2)) * (a_30 + b_29) + at4_0(tables_0[i32(0)].filterTaps_0[table_1 + u32(3)], i32(2)) * (clamp(a_30, _S113, limit_1) + clamp(b_29, _S113, limit_1)) + at4_0(tables_0[i32(0)].filterTaps_0[table_1], i32(3)) * (a_31 + b_30) + at4_0(tables_0[i32(0)].filterTaps_0[table_1 + u32(3)], i32(3)) * (clamp(a_31, _S113, limit_1) + clamp(b_30, _S113, limit_1)) + at4_0(tables_0[i32(0)].filterTaps_0[table_1 + u32(1)], i32(0)) * (a_32 + b_31) + at4_0(tables_0[i32(0)].filterTaps_0[table_1 + u32(4)], i32(0)) * (clamp(a_32, _S113, limit_1) + clamp(b_31, _S113, limit_1)) + at4_0(tables_0[i32(0)].filterTaps_0[table_1 + u32(1)], i32(1)) * (a_33 + b_32) + at4_0(tables_0[i32(0)].filterTaps_0[table_1 + u32(4)], i32(1)) * (clamp(a_33, _S113, limit_1) + clamp(b_32, _S113, limit_1)) + at4_0(tables_0[i32(0)].filterTaps_0[table_1 + u32(1)], i32(2)) * (a_34 + b_33) + at4_0(tables_0[i32(0)].filterTaps_0[table_1 + u32(4)], i32(2)) * (clamp(a_34, _S113, limit_1) + clamp(b_33, _S113, limit_1)) + at4_0(tables_0[i32(0)].filterTaps_0[table_1 + u32(1)], i32(3)) * (a_35 + b_34) + at4_0(tables_0[i32(0)].filterTaps_0[table_1 + u32(4)], i32(3)) * (clamp(a_35, _S113, limit_1) + clamp(b_34, _S113, limit_1)) + at4_0(tables_0[i32(0)].filterTaps_0[table_1 + u32(2)], i32(0)) * (a_36 + b_35) + at4_0(tables_0[i32(0)].filterTaps_0[table_1 + u32(5)], i32(0)) * (clamp(a_36, _S113, limit_1) + clamp(b_35, _S113, limit_1)) + at4_0(tables_0[i32(0)].filterTaps_0[table_1 + u32(2)], i32(1)) * (a_37 + b_36) + at4_0(tables_0[i32(0)].filterTaps_0[table_1 + u32(5)], i32(1)) * (clamp(a_37, _S113, limit_1) + clamp(b_36, _S113, limit_1)) + at4_0(tables_0[i32(0)].filterTaps_0[table_1 + u32(2)], i32(2)) * (a_38 + b_37) + at4_0(tables_0[i32(0)].filterTaps_0[table_1 + u32(5)], i32(2)) * (clamp(a_38, _S113, limit_1) + clamp(b_37, _S113, limit_1)) + at4_0(tables_0[i32(0)].filterTaps_0[table_1 + u32(2)], i32(3)) * (a_39 + b_38) + at4_0(tables_0[i32(0)].filterTaps_0[table_1 + u32(5)], i32(3)) * (clamp(a_39, _S113, limit_1) + clamp(b_38, _S113, limit_1));
    if((max(max(max(max(max(max(max(max(max(max(max(max(0.0f, abs(a_28) + abs(b_27)), abs(a_29) + abs(b_28)), abs(a_30) + abs(b_29)), abs(a_31) + abs(b_30)), abs(a_32) + abs(b_31)), abs(a_33) + abs(b_32)), abs(a_34) + abs(b_33)), abs(a_35) + abs(b_34)), abs(a_36) + abs(b_35)), abs(a_37) + abs(b_36)), abs(a_38) + abs(b_37)), abs(a_39) + abs(b_38))) > 10800.0f)
    {
        return ((far_sum_0(table_1, y_6, x_4, tau_3) + i32(64)) >> (u32(7)));
    }
    return i32(floor(sum_4 * 0.0078125f));
}

fn wave_up_smooth_1( i_8 : u32,  tile_2 : u32,  c_6 : u32,  left_3 : i32)
{
    var _S116 : i32;
    var _S117 : bool;
    var _S118 : column_of_0 = column_of_x24init_0(i_8, tile_2, c_6, u32(2), left_3);
    var col_1 : column_of_0 = _S118;
    var half_1 : i32 = ((tiles_0[tile_2].paddedRows_0) >> (u32(3)));
    var rows_3 : i32 = i32(2) * half_1;
    var cols_2 : i32 = i32(2) * col_1.stride_0;
    var _S119 : i32 = min(i32(64), col_1.stride_0 - left_3);
    var _S120 : u32 = tiles_0[tile_2].depthStart_0[i32(2)] + c_6 * u32(rows_3) * u32(cols_2) + u32(i32(2) * left_3);
    var pairs_2 : i32 = _S119 + i32(4);
    var _S121 : i32 = i32(i_8);
    var r_7 : i32;
    if(_S121 >= pairs_2)
    {
        r_7 = i32(1);
    }
    else
    {
        r_7 = i32(0);
    }
    var q_2 : i32 = _S121 - r_7 * pairs_2 - i32(2);
    var _S122 : i32 = i32(2) * (left_3 + q_2);
    var _S123 : i32 = mirrored_0(_S122, cols_2) / i32(2) - left_3 + i32(2);
    var _S124 : i32 = mirrored_0(_S122 + i32(1), cols_2) / i32(2) - left_3 + i32(2);
    var tau_4 : i32 = tiles_0[tile_2].limits_0[i32(23)];
    var _S125 : f32 = f32(tiles_0[tile_2].limits_0[i32(23)]);
    var _S126 : u32 = (u32(3) + min(c_6, u32(2))) * u32(8);
    var limits_3 : array<i32, i32(7)>;
    limits_3[u32(0)] = tiles_0[tile_2].limits_0[u32(16)];
    limits_3[u32(1)] = tiles_0[tile_2].limits_0[u32(17)];
    limits_3[u32(2)] = tiles_0[tile_2].limits_0[u32(18)];
    limits_3[u32(3)] = tiles_0[tile_2].limits_0[u32(19)];
    limits_3[u32(4)] = tiles_0[tile_2].limits_0[u32(20)];
    limits_3[u32(5)] = tiles_0[tile_2].limits_0[u32(21)];
    limits_3[u32(6)] = tiles_0[tile_2].limits_0[u32(22)];
    var _S127 : i32 = _S121 + i32(4);
    var gradients_1 : five_rows_0 = five_rows_x24init_0();
    var s_1 : i32 = i32(-2);
    var before_2 : i32 = i32(0);
    var now_2 : i32 = i32(0);
    var next_2 : i32 = i32(0);
    loop
    {
        if(s_1 < (half_1 + i32(2)))
        {
        }
        else
        {
            break;
        }
        var before_3 : i32;
        var now_3 : i32;
        if(s_1 < half_1)
        {
            var _S128 : bool = s_1 < i32(0);
            if(_S128)
            {
                before_3 = i32(-1) - s_1;
            }
            else
            {
                before_3 = s_1;
            }
            column_of_move_0(&(col_1), before_3, s_1 <= i32(0));
            column_of_give_0(col_1);
            workgroupBarrier();
            if(i_8 < u32(i32(2) * pairs_2))
            {
                var o_2 : vec2<i32> = pair_at_0(r_7, _S123);
                if(_S124 != _S123)
                {
                    o_2[i32(1)] = pair_at_0(r_7, _S124).y;
                }
                if(_S128)
                {
                    now_3 = - (i32(2) * before_3 + r_7);
                }
                else
                {
                    now_3 = i32(2) * before_3 + r_7;
                }
                var first_1 : i32 = i32(2) * q_2 + i32(4);
                smooth_0[(now_3 & (i32(7)))][first_1] = f32(((o_2.x + i32(1)) >> (u32(1))));
                var _S129 : i32 = first_1 + i32(1);
                smooth_0[(now_3 & (i32(7)))][_S129] = f32(((o_2.y + i32(1)) >> (u32(1))));
                fresh_0[r_7][first_1] = o_2.x;
                fresh_0[r_7][_S129] = o_2.y;
            }
        }
        else
        {
            workgroupBarrier();
            if(i_8 < u32(136))
            {
                var y_7 : i32 = i32(2) * s_1;
                var _S130 : i32 = i32(2) * (rows_3 - i32(1)) - y_7;
                smooth_0[(y_7 & (i32(7)))][i_8] = smooth_0[(_S130 & (i32(7)))][i_8];
                smooth_0[((y_7 + i32(1)) & (i32(7)))][i_8] = smooth_0[((_S130 - i32(1)) & (i32(7)))][i_8];
            }
        }
        workgroupBarrier();
        if(s_1 < i32(-1))
        {
            s_1 = s_1 + i32(1);
            continue;
        }
        var _S131 : i32 = i32(2) * _S119;
        if(i_8 < u32(_S131 + i32(4)))
        {
            var g_1 : i32 = _S121 + i32(2);
            var at_4 : vec4<i32> = ((vec4<i32>((i32(2) * s_1)) + vec4<i32>(i32(-2), i32(-1), i32(0), i32(1))) & (vec4<i32>(i32(7))));
            var _S132 : i32 = g_1 - i32(1);
            var _S133 : i32 = g_1 + i32(1);
            steep_0[i32(0)][g_1] = gradient_0(smooth_0[at_4.y][_S132], smooth_0[at_4.y][_S133], smooth_0[at_4.y][g_1]) + gradient_0(smooth_0[at_4.x][g_1], smooth_0[at_4.z][g_1], smooth_0[at_4.y][g_1]);
            steep_0[i32(1)][g_1] = gradient_0(smooth_0[at_4.z][_S132], smooth_0[at_4.z][_S133], smooth_0[at_4.z][g_1]) + gradient_0(smooth_0[at_4.y][g_1], smooth_0[at_4.w][g_1], smooth_0[at_4.z][g_1]);
        }
        workgroupBarrier();
        var next_3 : i32;
        if(!(i_8 >= u32(_S131)))
        {
            loop
            {
                loop
                {
                    loop
                    {
                        var _S134 : i32 = i32(2) * s_1 - i32(3);
                        _S116 = _S134;
                        if(_S134 < i32(-4))
                        {
                            break;
                        }
                        five_rows_add_0(&(gradients_1), steep_0[i32(0)][_S127 - i32(2)] + steep_0[i32(0)][_S127 - i32(1)] + steep_0[i32(0)][_S127] + steep_0[i32(0)][_S127 + i32(1)] + steep_0[i32(0)][_S127 + i32(2)]);
                        if(_S134 < i32(0))
                        {
                            _S117 = true;
                        }
                        else
                        {
                            _S117 = _S134 >= rows_3;
                        }
                        if(_S117)
                        {
                            break;
                        }
                        var change_2 : i32 = smooth_change_1((_S126 + activity_of_0(gradients_1.sum_1, limits_3)) * u32(6), _S134, _S127, tau_4, _S125);
                        samples_0[_S120 + u32(_S134 * cols_2) + i_8] = before_2 + change_2;
                        break;
                    }
                    break;
                }
                loop
                {
                    loop
                    {
                        var y_8 : i32 = _S116 + i32(1);
                        if(y_8 < i32(-4))
                        {
                            break;
                        }
                        five_rows_add_0(&(gradients_1), steep_0[i32(1)][_S127 - i32(2)] + steep_0[i32(1)][_S127 - i32(1)] + steep_0[i32(1)][_S127] + steep_0[i32(1)][_S127 + i32(1)] + steep_0[i32(1)][_S127 + i32(2)]);
                        if(y_8 < i32(0))
                        {
                            _S117 = true;
                        }
                        else
                        {
                            _S117 = y_8 >= rows_3;
                        }
                        if(_S117)
                        {
                            break;
                        }
                        var change_3 : i32 = smooth_change_1((_S126 + activity_of_0(gradients_1.sum_1, limits_3)) * u32(6), y_8, _S127, tau_4, _S125);
                        samples_0[_S120 + u32(y_8 * cols_2) + i_8] = now_2 + change_3;
                        break;
                    }
                    break;
                }
                break;
            }
            before_3 = next_2;
            now_3 = fresh_0[i32(0)][_S127];
            next_3 = fresh_0[i32(1)][_S127];
        }
        else
        {
            before_3 = before_2;
            now_3 = now_2;
            next_3 = next_2;
        }
        before_2 = before_3;
        now_2 = now_3;
        next_2 = next_3;
        s_1 = s_1 + i32(1);
    }
    return;
}

fn long_sum_add_1( this_8 : ptr<function, long_sum_0>,  tap_1 : i32,  x_5 : i32)
{
    (*this_8).high_1 = (*this_8).high_1 + tap_1 * ((x_5 >> (u32(13))));
    (*this_8).low_1 = (*this_8).low_1 + tap_1 * ((x_5 & (i32(8191))));
    return;
}

fn pair_of_1( l_3 : array<i32, i32(9)>,  h_2 : array<i32, i32(5)>) -> vec2<i32>
{
    var _S135 : long_sum_0 = long_sum_x24init_0(i32(0), i32(0));
    var sum_5 : long_sum_0 = _S135;
    var apart_1 : long_sum_0 = _S135;
    long_sum_add_1(&(sum_5), i32(56766), l_3[i32(4)]);
    long_sum_add_1(&(sum_5), i32(5029), l_3[i32(5)] + l_3[i32(3)]);
    long_sum_add_1(&(sum_5), i32(310), l_3[i32(6)] + l_3[i32(2)]);
    long_sum_add_1(&(sum_5), i32(-1089), l_3[i32(7)] + l_3[i32(1)]);
    long_sum_add_1(&(sum_5), i32(135), l_3[i32(8)] + l_3[i32(0)]);
    long_sum_add_1(&(sum_5), i32(-9540), h_2[i32(3)] - h_2[i32(1)]);
    long_sum_add_1(&(sum_5), i32(1931), h_2[i32(4)] - h_2[i32(0)]);
    long_sum_add_1(&(apart_1), i32(-11985), l_3[i32(5)] - l_3[i32(3)]);
    long_sum_add_1(&(apart_1), i32(2470), l_3[i32(6)] - l_3[i32(2)]);
    long_sum_add_1(&(apart_1), i32(-663), l_3[i32(7)] - l_3[i32(1)]);
    long_sum_add_1(&(apart_1), i32(131), l_3[i32(8)] - l_3[i32(0)]);
    long_sum_add_1(&(apart_1), i32(49020), h_2[i32(2)]);
    long_sum_add_1(&(apart_1), i32(-3608), h_2[i32(3)] + h_2[i32(1)]);
    long_sum_add_1(&(apart_1), i32(1877), h_2[i32(4)] + h_2[i32(0)]);
    return both_0(sum_5, apart_1);
}

fn pair_at_1( r_8 : i32,  q_3 : i32) -> vec2<i32>
{
    var l_4 : array<i32, i32(9)>;
    l_4[i32(0)] = row_low_0[r_8][q_3];
    var _S136 : i32 = q_3 + i32(1);
    l_4[i32(1)] = row_low_0[r_8][_S136];
    var _S137 : i32 = q_3 + i32(2);
    l_4[i32(2)] = row_low_0[r_8][_S137];
    var _S138 : i32 = q_3 + i32(3);
    l_4[i32(3)] = row_low_0[r_8][_S138];
    var _S139 : i32 = q_3 + i32(4);
    l_4[i32(4)] = row_low_0[r_8][_S139];
    l_4[i32(5)] = row_low_0[r_8][q_3 + i32(5)];
    l_4[i32(6)] = row_low_0[r_8][q_3 + i32(6)];
    l_4[i32(7)] = row_low_0[r_8][q_3 + i32(7)];
    l_4[i32(8)] = row_low_0[r_8][q_3 + i32(8)];
    var h_3 : array<i32, i32(5)>;
    h_3[i32(0)] = row_high_0[r_8][q_3];
    h_3[i32(1)] = row_high_0[r_8][_S136];
    h_3[i32(2)] = row_high_0[r_8][_S137];
    h_3[i32(3)] = row_high_0[r_8][_S138];
    h_3[i32(4)] = row_high_0[r_8][_S139];
    return pair_of_1(l_4, h_3);
}

fn column_of_give_1( this_9 : column_of_0)
{
    if(!this_9.on_0)
    {
        return;
    }
    var o_3 : vec2<i32> = pair_of_1(this_9.l_0, this_9.a_25);
    if(this_9.second_0)
    {
        var _S140 : i32;
        if(this_9.turned_0)
        {
            _S140 = - o_3.x;
        }
        else
        {
            _S140 = o_3.x;
        }
        row_high_0[i32(0)][this_9.j_0] = _S140;
        if(this_9.turned_0)
        {
            _S140 = - o_3.y;
        }
        else
        {
            _S140 = o_3.y;
        }
        row_high_0[i32(1)][this_9.j_0] = _S140;
    }
    else
    {
        row_low_0[i32(0)][this_9.j_0] = o_3.x;
        row_low_0[i32(1)][this_9.j_0] = o_3.y;
    }
    return;
}

fn mirror_4( i_9 : i32,  n_5 : i32,  odd_5 : ptr<function, bool>) -> i32
{
    var j_5 : i32;
    if(i_9 < i32(0))
    {
        var _S141 : i32 = i32(2) * n_5;
        var _S142 : i32 = _S141 - i32(1);
        var _S143 : i32 = (i32(-1) - i_9) % _S141;
        j_5 = _S142 - _S143;
    }
    else
    {
        var _S144 : i32 = i_9 % (i32(2) * n_5);
        j_5 = _S144;
    }
    var _S145 : bool = j_5 >= n_5;
    (*odd_5) = _S145;
    if(_S145)
    {
        j_5 = i32(2) * n_5 - i32(1) - j_5;
    }
    return j_5;
}

fn column_of_high_at_1( this_10 : column_of_0,  y_9 : i32) -> i32
{
    var odd_6 : bool = false;
    var _S146 : bool;
    if(y_9 < i32(0))
    {
        _S146 = true;
    }
    else
    {
        _S146 = y_9 >= (this_10.rows_1);
    }
    var v_5 : i32;
    if(_S146)
    {
        var _S147 : i32 = mirror_4(y_9, this_10.rows_1, &(odd_6));
        v_5 = _S147;
    }
    else
    {
        v_5 = y_9;
    }
    if(this_10.on_0)
    {
        v_5 = own_memory_load_0(this_10.high_0 + u32(v_5 * this_10.stride_0));
    }
    else
    {
        v_5 = i32(0);
    }
    if(odd_6)
    {
        v_5 = - v_5;
    }
    return v_5;
}

fn column_of_low_at_1( this_11 : column_of_0,  y_10 : i32) -> i32
{
    var _S148 : bool;
    if(y_10 < (this_11.rows_1))
    {
        _S148 = y_10 >= i32(0);
    }
    else
    {
        _S148 = false;
    }
    var row_3 : i32;
    if(_S148)
    {
        row_3 = y_10;
    }
    else
    {
        var _S149 : i32 = mirror_2(y_10, this_11.rows_1);
        row_3 = _S149;
    }
    if(this_11.on_0)
    {
        row_3 = own_memory_load_0(this_11.low_0 + u32(row_3 * this_11.stride_0));
    }
    else
    {
        row_3 = i32(0);
    }
    return row_3;
}

fn column_of_give_2( this_12 : column_of_0)
{
    if(!this_12.on_0)
    {
        return;
    }
    var o_4 : vec2<i32> = pair_of_0(this_12.l_0, this_12.a_25);
    if(this_12.second_0)
    {
        var _S150 : i32;
        if(this_12.turned_0)
        {
            _S150 = - o_4.x;
        }
        else
        {
            _S150 = o_4.x;
        }
        row_high_0[i32(0)][this_12.j_0] = _S150;
        if(this_12.turned_0)
        {
            _S150 = - o_4.y;
        }
        else
        {
            _S150 = o_4.y;
        }
        row_high_0[i32(1)][this_12.j_0] = _S150;
    }
    else
    {
        row_low_0[i32(0)][this_12.j_0] = o_4.x;
        row_low_0[i32(1)][this_12.j_0] = o_4.y;
    }
    return;
}

fn column_of_move_1( this_13 : ptr<function, column_of_0>,  p_1 : i32,  anywhere_1 : bool)
{
    var _S151 : i32;
    if(anywhere_1)
    {
        var _S152 : i32 = column_of_low_at_1((*this_13), p_1 - i32(4));
        _S151 = _S152;
    }
    else
    {
        _S151 = (*this_13).l_0[i32(1)];
    }
    (*this_13).l_0[i32(0)] = _S151;
    if(anywhere_1)
    {
        var _S153 : i32 = column_of_low_at_1((*this_13), p_1 + i32(1) - i32(4));
        _S151 = _S153;
    }
    else
    {
        _S151 = (*this_13).l_0[i32(2)];
    }
    (*this_13).l_0[i32(1)] = _S151;
    if(anywhere_1)
    {
        var _S154 : i32 = column_of_low_at_1((*this_13), p_1 + i32(2) - i32(4));
        _S151 = _S154;
    }
    else
    {
        _S151 = (*this_13).l_0[i32(3)];
    }
    (*this_13).l_0[i32(2)] = _S151;
    if(anywhere_1)
    {
        var _S155 : i32 = column_of_low_at_1((*this_13), p_1 + i32(3) - i32(4));
        _S151 = _S155;
    }
    else
    {
        _S151 = (*this_13).l_0[i32(4)];
    }
    (*this_13).l_0[i32(3)] = _S151;
    if(anywhere_1)
    {
        var _S156 : i32 = column_of_low_at_1((*this_13), p_1 + i32(4) - i32(4));
        _S151 = _S156;
    }
    else
    {
        _S151 = (*this_13).l_0[i32(5)];
    }
    (*this_13).l_0[i32(4)] = _S151;
    if(anywhere_1)
    {
        var _S157 : i32 = column_of_low_at_1((*this_13), p_1 + i32(5) - i32(4));
        _S151 = _S157;
    }
    else
    {
        _S151 = (*this_13).l_0[i32(6)];
    }
    (*this_13).l_0[i32(5)] = _S151;
    if(anywhere_1)
    {
        var _S158 : i32 = column_of_low_at_1((*this_13), p_1 + i32(6) - i32(4));
        _S151 = _S158;
    }
    else
    {
        _S151 = (*this_13).l_0[i32(7)];
    }
    (*this_13).l_0[i32(6)] = _S151;
    if(anywhere_1)
    {
        var _S159 : i32 = column_of_low_at_1((*this_13), p_1 + i32(7) - i32(4));
        _S151 = _S159;
    }
    else
    {
        _S151 = (*this_13).l_0[i32(8)];
    }
    (*this_13).l_0[i32(7)] = _S151;
    if(anywhere_1)
    {
        var _S160 : i32 = column_of_high_at_1((*this_13), p_1 - i32(2));
        _S151 = _S160;
    }
    else
    {
        _S151 = (*this_13).a_25[i32(1)];
    }
    (*this_13).a_25[i32(0)] = _S151;
    if(anywhere_1)
    {
        var _S161 : i32 = column_of_high_at_1((*this_13), p_1 + i32(1) - i32(2));
        _S151 = _S161;
    }
    else
    {
        _S151 = (*this_13).a_25[i32(2)];
    }
    (*this_13).a_25[i32(1)] = _S151;
    if(anywhere_1)
    {
        var _S162 : i32 = column_of_high_at_1((*this_13), p_1 + i32(2) - i32(2));
        _S151 = _S162;
    }
    else
    {
        _S151 = (*this_13).a_25[i32(3)];
    }
    (*this_13).a_25[i32(2)] = _S151;
    if(anywhere_1)
    {
        var _S163 : i32 = column_of_high_at_1((*this_13), p_1 + i32(3) - i32(2));
        _S151 = _S163;
    }
    else
    {
        _S151 = (*this_13).a_25[i32(4)];
    }
    (*this_13).a_25[i32(3)] = _S151;
    var _S164 : i32 = column_of_low_at_1((*this_13), p_1 + i32(4));
    (*this_13).l_0[i32(8)] = _S164;
    var _S165 : i32 = column_of_high_at_1((*this_13), p_1 + i32(2));
    (*this_13).a_25[i32(4)] = _S165;
    return;
}

fn column_of_move_2( this_14 : ptr<function, column_of_0>,  p_2 : i32,  anywhere_2 : bool)
{
    var _S166 : i32;
    if(anywhere_2)
    {
        var _S167 : i32 = column_of_low_at_1((*this_14), p_2 - i32(4));
        _S166 = _S167;
    }
    else
    {
        _S166 = (*this_14).l_0[i32(1)];
    }
    (*this_14).l_0[i32(0)] = _S166;
    if(anywhere_2)
    {
        var _S168 : i32 = column_of_low_at_1((*this_14), p_2 + i32(1) - i32(4));
        _S166 = _S168;
    }
    else
    {
        _S166 = (*this_14).l_0[i32(2)];
    }
    (*this_14).l_0[i32(1)] = _S166;
    if(anywhere_2)
    {
        var _S169 : i32 = column_of_low_at_1((*this_14), p_2 + i32(2) - i32(4));
        _S166 = _S169;
    }
    else
    {
        _S166 = (*this_14).l_0[i32(3)];
    }
    (*this_14).l_0[i32(2)] = _S166;
    if(anywhere_2)
    {
        var _S170 : i32 = column_of_low_at_1((*this_14), p_2 + i32(3) - i32(4));
        _S166 = _S170;
    }
    else
    {
        _S166 = (*this_14).l_0[i32(4)];
    }
    (*this_14).l_0[i32(3)] = _S166;
    if(anywhere_2)
    {
        var _S171 : i32 = column_of_low_at_1((*this_14), p_2 + i32(4) - i32(4));
        _S166 = _S171;
    }
    else
    {
        _S166 = (*this_14).l_0[i32(5)];
    }
    (*this_14).l_0[i32(4)] = _S166;
    if(anywhere_2)
    {
        var _S172 : i32 = column_of_low_at_1((*this_14), p_2 + i32(5) - i32(4));
        _S166 = _S172;
    }
    else
    {
        _S166 = (*this_14).l_0[i32(6)];
    }
    (*this_14).l_0[i32(5)] = _S166;
    if(anywhere_2)
    {
        var _S173 : i32 = column_of_low_at_1((*this_14), p_2 + i32(6) - i32(4));
        _S166 = _S173;
    }
    else
    {
        _S166 = (*this_14).l_0[i32(7)];
    }
    (*this_14).l_0[i32(6)] = _S166;
    if(anywhere_2)
    {
        var _S174 : i32 = column_of_low_at_1((*this_14), p_2 + i32(7) - i32(4));
        _S166 = _S174;
    }
    else
    {
        _S166 = (*this_14).l_0[i32(8)];
    }
    (*this_14).l_0[i32(7)] = _S166;
    if(anywhere_2)
    {
        var _S175 : i32 = column_of_high_at_1((*this_14), p_2 - i32(2));
        _S166 = _S175;
    }
    else
    {
        _S166 = (*this_14).a_25[i32(1)];
    }
    (*this_14).a_25[i32(0)] = _S166;
    if(anywhere_2)
    {
        var _S176 : i32 = column_of_high_at_1((*this_14), p_2 + i32(1) - i32(2));
        _S166 = _S176;
    }
    else
    {
        _S166 = (*this_14).a_25[i32(2)];
    }
    (*this_14).a_25[i32(1)] = _S166;
    if(anywhere_2)
    {
        var _S177 : i32 = column_of_high_at_1((*this_14), p_2 + i32(2) - i32(2));
        _S166 = _S177;
    }
    else
    {
        _S166 = (*this_14).a_25[i32(3)];
    }
    (*this_14).a_25[i32(2)] = _S166;
    if(anywhere_2)
    {
        var _S178 : i32 = column_of_high_at_1((*this_14), p_2 + i32(3) - i32(2));
        _S166 = _S178;
    }
    else
    {
        _S166 = (*this_14).a_25[i32(4)];
    }
    (*this_14).a_25[i32(3)] = _S166;
    var _S179 : i32 = column_of_low_at_1((*this_14), p_2 + i32(4));
    (*this_14).l_0[i32(8)] = _S179;
    var _S180 : i32 = column_of_high_at_1((*this_14), p_2 + i32(2));
    (*this_14).a_25[i32(4)] = _S180;
    return;
}

fn mirror_5( i_10 : i32,  n_6 : i32,  odd_7 : ptr<function, bool>) -> i32
{
    var j_6 : i32;
    if(i_10 < i32(0))
    {
        var _S181 : i32 = i32(2) * n_6;
        var _S182 : i32 = _S181 - i32(1);
        var _S183 : i32 = (i32(-1) - i_10) % _S181;
        j_6 = _S182 - _S183;
    }
    else
    {
        var _S184 : i32 = i_10 % (i32(2) * n_6);
        j_6 = _S184;
    }
    var _S185 : bool = j_6 >= n_6;
    (*odd_7) = _S185;
    if(_S185)
    {
        j_6 = i32(2) * n_6 - i32(1) - j_6;
    }
    return j_6;
}

fn column_of_x24init_1( i_11 : u32,  tile_3 : u32,  c_7 : u32,  depth_1 : u32,  left_4 : i32) -> column_of_0
{
    var components_2 : i32 = tiles_0[tile_3].components_0;
    var _S186 : column_of_0;
    var _S187 : u32 = depth_1 + u32(1);
    _S186.rows_1 = ((tiles_0[tile_3].paddedRows_0) >> (_S187));
    _S186.stride_0 = ((tiles_0[tile_3].paddedCols_0) >> (_S187));
    var _S188 : bool = i_11 >= u32(72);
    _S186.second_0 = _S188;
    var _S189 : i32;
    if(_S188)
    {
        _S189 = i32(i_11) - i32(72);
    }
    else
    {
        _S189 = i32(i_11);
    }
    _S186.j_0 = _S189;
    if(_S186.second_0)
    {
        _S189 = i32(2);
    }
    else
    {
        _S189 = i32(4);
    }
    _S186.on_0 = (_S186.j_0) < (min(i32(64), _S186.stride_0 - left_4) + i32(2) * _S189);
    var _S190 : i32 = left_4 + _S186.j_0 - _S189;
    var _S191 : bool = _S186.turned_0;
    var column_1 : i32 = mirror_5(_S190, _S186.stride_0, &(_S191));
    _S186.turned_0 = _S191;
    var _S192 : bool;
    if(_S191)
    {
        _S192 = _S186.second_0;
    }
    else
    {
        _S192 = false;
    }
    _S186.turned_0 = _S192;
    var area_1 : u32 = u32(_S186.rows_1 * _S186.stride_0);
    var subbands_1 : u32 = tiles_0[tile_3].coefs_0 + u32(components_2) * area_1;
    var _S193 : u32;
    if(_S186.second_0)
    {
        _S193 = subbands_1;
    }
    else
    {
        _S193 = tiles_0[tile_3].depthStart_0[_S187];
    }
    var _S194 : u32 = u32(column_1);
    _S186.low_0 = _S193 + c_7 * area_1 + _S194;
    if(_S186.second_0)
    {
        _S189 = i32(2);
    }
    else
    {
        _S189 = i32(1);
    }
    _S186.high_0 = subbands_1 + (u32(_S189 * components_2) + c_7) * area_1 + _S194;
    return _S186;
}

fn mirror_6( i_12 : i32,  n_7 : i32,  odd_8 : ptr<function, bool>) -> i32
{
    var j_7 : i32;
    if(i_12 < i32(0))
    {
        var _S195 : i32 = i32(2) * n_7;
        var _S196 : i32 = _S195 - i32(1);
        var _S197 : i32 = (i32(-1) - i_12) % _S195;
        j_7 = _S196 - _S197;
    }
    else
    {
        var _S198 : i32 = i_12 % (i32(2) * n_7);
        j_7 = _S198;
    }
    var _S199 : bool = j_7 >= n_7;
    (*odd_8) = _S199;
    if(_S199)
    {
        j_7 = i32(2) * n_7 - i32(1) - j_7;
    }
    return j_7;
}

fn shared_memory_load_0( at_5 : u32) -> i32
{
    return samples_0[at_5];
}

fn column_of_high_at_2( this_15 : column_of_0,  y_11 : i32) -> i32
{
    var odd_9 : bool = false;
    var _S200 : bool;
    if(y_11 < i32(0))
    {
        _S200 = true;
    }
    else
    {
        _S200 = y_11 >= (this_15.rows_1);
    }
    var v_6 : i32;
    if(_S200)
    {
        var _S201 : i32 = mirror_6(y_11, this_15.rows_1, &(odd_9));
        v_6 = _S201;
    }
    else
    {
        v_6 = y_11;
    }
    if(this_15.on_0)
    {
        v_6 = shared_memory_load_0(this_15.high_0 + u32(v_6 * this_15.stride_0));
    }
    else
    {
        v_6 = i32(0);
    }
    if(odd_9)
    {
        v_6 = - v_6;
    }
    return v_6;
}

fn column_of_low_at_2( this_16 : column_of_0,  y_12 : i32) -> i32
{
    var _S202 : bool;
    if(y_12 < (this_16.rows_1))
    {
        _S202 = y_12 >= i32(0);
    }
    else
    {
        _S202 = false;
    }
    var row_4 : i32;
    if(_S202)
    {
        row_4 = y_12;
    }
    else
    {
        var _S203 : i32 = mirror_2(y_12, this_16.rows_1);
        row_4 = _S203;
    }
    if(this_16.on_0)
    {
        row_4 = shared_memory_load_0(this_16.low_0 + u32(row_4 * this_16.stride_0));
    }
    else
    {
        row_4 = i32(0);
    }
    return row_4;
}

fn column_of_give_3( this_17 : column_of_0)
{
    if(!this_17.on_0)
    {
        return;
    }
    var o_5 : vec2<i32> = pair_of_0(this_17.l_0, this_17.a_25);
    if(this_17.second_0)
    {
        var _S204 : i32;
        if(this_17.turned_0)
        {
            _S204 = - o_5.x;
        }
        else
        {
            _S204 = o_5.x;
        }
        row_high_0[i32(0)][this_17.j_0] = _S204;
        if(this_17.turned_0)
        {
            _S204 = - o_5.y;
        }
        else
        {
            _S204 = o_5.y;
        }
        row_high_0[i32(1)][this_17.j_0] = _S204;
    }
    else
    {
        row_low_0[i32(0)][this_17.j_0] = o_5.x;
        row_low_0[i32(1)][this_17.j_0] = o_5.y;
    }
    return;
}

fn column_of_move_3( this_18 : ptr<function, column_of_0>,  p_3 : i32,  anywhere_3 : bool)
{
    var _S205 : i32;
    if(anywhere_3)
    {
        var _S206 : i32 = column_of_low_at_2((*this_18), p_3 - i32(4));
        _S205 = _S206;
    }
    else
    {
        _S205 = (*this_18).l_0[i32(1)];
    }
    (*this_18).l_0[i32(0)] = _S205;
    if(anywhere_3)
    {
        var _S207 : i32 = column_of_low_at_2((*this_18), p_3 + i32(1) - i32(4));
        _S205 = _S207;
    }
    else
    {
        _S205 = (*this_18).l_0[i32(2)];
    }
    (*this_18).l_0[i32(1)] = _S205;
    if(anywhere_3)
    {
        var _S208 : i32 = column_of_low_at_2((*this_18), p_3 + i32(2) - i32(4));
        _S205 = _S208;
    }
    else
    {
        _S205 = (*this_18).l_0[i32(3)];
    }
    (*this_18).l_0[i32(2)] = _S205;
    if(anywhere_3)
    {
        var _S209 : i32 = column_of_low_at_2((*this_18), p_3 + i32(3) - i32(4));
        _S205 = _S209;
    }
    else
    {
        _S205 = (*this_18).l_0[i32(4)];
    }
    (*this_18).l_0[i32(3)] = _S205;
    if(anywhere_3)
    {
        var _S210 : i32 = column_of_low_at_2((*this_18), p_3 + i32(4) - i32(4));
        _S205 = _S210;
    }
    else
    {
        _S205 = (*this_18).l_0[i32(5)];
    }
    (*this_18).l_0[i32(4)] = _S205;
    if(anywhere_3)
    {
        var _S211 : i32 = column_of_low_at_2((*this_18), p_3 + i32(5) - i32(4));
        _S205 = _S211;
    }
    else
    {
        _S205 = (*this_18).l_0[i32(6)];
    }
    (*this_18).l_0[i32(5)] = _S205;
    if(anywhere_3)
    {
        var _S212 : i32 = column_of_low_at_2((*this_18), p_3 + i32(6) - i32(4));
        _S205 = _S212;
    }
    else
    {
        _S205 = (*this_18).l_0[i32(7)];
    }
    (*this_18).l_0[i32(6)] = _S205;
    if(anywhere_3)
    {
        var _S213 : i32 = column_of_low_at_2((*this_18), p_3 + i32(7) - i32(4));
        _S205 = _S213;
    }
    else
    {
        _S205 = (*this_18).l_0[i32(8)];
    }
    (*this_18).l_0[i32(7)] = _S205;
    if(anywhere_3)
    {
        var _S214 : i32 = column_of_high_at_2((*this_18), p_3 - i32(2));
        _S205 = _S214;
    }
    else
    {
        _S205 = (*this_18).a_25[i32(1)];
    }
    (*this_18).a_25[i32(0)] = _S205;
    if(anywhere_3)
    {
        var _S215 : i32 = column_of_high_at_2((*this_18), p_3 + i32(1) - i32(2));
        _S205 = _S215;
    }
    else
    {
        _S205 = (*this_18).a_25[i32(2)];
    }
    (*this_18).a_25[i32(1)] = _S205;
    if(anywhere_3)
    {
        var _S216 : i32 = column_of_high_at_2((*this_18), p_3 + i32(2) - i32(2));
        _S205 = _S216;
    }
    else
    {
        _S205 = (*this_18).a_25[i32(3)];
    }
    (*this_18).a_25[i32(2)] = _S205;
    if(anywhere_3)
    {
        var _S217 : i32 = column_of_high_at_2((*this_18), p_3 + i32(3) - i32(2));
        _S205 = _S217;
    }
    else
    {
        _S205 = (*this_18).a_25[i32(4)];
    }
    (*this_18).a_25[i32(3)] = _S205;
    var _S218 : i32 = column_of_low_at_2((*this_18), p_3 + i32(4));
    (*this_18).l_0[i32(8)] = _S218;
    var _S219 : i32 = column_of_high_at_2((*this_18), p_3 + i32(2));
    (*this_18).a_25[i32(4)] = _S219;
    return;
}

fn mirror_7( i_13 : i32,  n_8 : i32,  odd_10 : ptr<function, bool>) -> i32
{
    var j_8 : i32;
    if(i_13 < i32(0))
    {
        var _S220 : i32 = i32(2) * n_8;
        var _S221 : i32 = _S220 - i32(1);
        var _S222 : i32 = (i32(-1) - i_13) % _S220;
        j_8 = _S221 - _S222;
    }
    else
    {
        var _S223 : i32 = i_13 % (i32(2) * n_8);
        j_8 = _S223;
    }
    var _S224 : bool = j_8 >= n_8;
    (*odd_10) = _S224;
    if(_S224)
    {
        j_8 = i32(2) * n_8 - i32(1) - j_8;
    }
    return j_8;
}

fn column_of_x24init_2( i_14 : u32,  tile_4 : u32,  c_8 : u32,  depth_2 : u32,  left_5 : i32) -> column_of_0
{
    var components_3 : i32 = tiles_0[tile_4].components_0;
    var _S225 : column_of_0;
    var _S226 : u32 = depth_2 + u32(1);
    _S225.rows_1 = ((tiles_0[tile_4].paddedRows_0) >> (_S226));
    _S225.stride_0 = ((tiles_0[tile_4].paddedCols_0) >> (_S226));
    var _S227 : bool = i_14 >= u32(40);
    _S225.second_0 = _S227;
    var _S228 : i32;
    if(_S227)
    {
        _S228 = i32(i_14) - i32(40);
    }
    else
    {
        _S228 = i32(i_14);
    }
    _S225.j_0 = _S228;
    if(_S225.second_0)
    {
        _S228 = i32(2);
    }
    else
    {
        _S228 = i32(4);
    }
    _S225.on_0 = (_S225.j_0) < (min(i32(32), _S225.stride_0 - left_5) + i32(2) * _S228);
    var _S229 : i32 = left_5 + _S225.j_0 - _S228;
    var _S230 : bool = _S225.turned_0;
    var column_2 : i32 = mirror_7(_S229, _S225.stride_0, &(_S230));
    _S225.turned_0 = _S230;
    var _S231 : bool;
    if(_S230)
    {
        _S231 = _S225.second_0;
    }
    else
    {
        _S231 = false;
    }
    _S225.turned_0 = _S231;
    var area_2 : u32 = u32(_S225.rows_1 * _S225.stride_0);
    var subbands_2 : u32 = tiles_0[tile_4].coefs_0 + u32(components_3) * area_2;
    var _S232 : u32;
    if(_S225.second_0)
    {
        _S232 = subbands_2;
    }
    else
    {
        _S232 = tiles_0[tile_4].depthStart_0[_S226];
    }
    var _S233 : u32 = u32(column_2);
    _S225.low_0 = _S232 + c_8 * area_2 + _S233;
    if(_S225.second_0)
    {
        _S228 = i32(2);
    }
    else
    {
        _S228 = i32(1);
    }
    _S225.high_0 = subbands_2 + (u32(_S228 * components_3) + c_8) * area_2 + _S233;
    return _S225;
}

fn array_of_operatorx5Bx5D_get_0( i_15 : u32) -> vec4<i32>
{
    var _S234 : u32 = i_15 * u32(16);
    var _S235 : u32 = arrays_0[(_S234)/4];
    var _S236 : i32 = bitcast<i32>(_S235);
    var _S237 : u32 = arrays_0[(_S234 + u32(4))/4];
    var _S238 : i32 = bitcast<i32>(_S237);
    var _S239 : u32 = arrays_0[(_S234 + u32(8))/4];
    var _S240 : i32 = bitcast<i32>(_S239);
    var _S241 : u32 = arrays_0[(_S234 + u32(12))/4];
    return vec4<i32>(_S236, _S238, _S240, bitcast<i32>(_S241));
}

fn pick_0( v_7 : vec4<i32>,  i_16 : u32) -> i32
{
    var _S242 : i32;
    if(i_16 == u32(0))
    {
        _S242 = v_7.x;
    }
    else
    {
        if(i_16 == u32(1))
        {
            _S242 = v_7.y;
        }
        else
        {
            if(i_16 == u32(2))
            {
                _S242 = v_7.z;
            }
            else
            {
                _S242 = v_7.w;
            }
        }
    }
    return _S242;
}

fn unmix_classes_0( v_8 : ptr<function, array<vec2<i32>, i32(8)>>,  first_2 : u32)
{
    var _S243 : vec2<i32> = vec2<i32>(i32(8192));
    var _S244 : vec4<i32> = array_of_operatorx5Bx5D_get_0(first_2);
    var _S245 : vec2<u32> = vec2<u32>(u32(14));
    var _S246 : vec2<i32> = vec2<i32>(pick_0(_S244, u32(0)));
    var _S247 : vec2<i32> = vec2<i32>(i32(16383));
    var _S248 : vec2<i32> = vec2<i32>(pick_0(_S244, u32(1)));
    var _S249 : vec2<i32> = vec2<i32>(pick_0(_S244, u32(2)));
    var _S250 : vec2<i32> = vec2<i32>(pick_0(_S244, u32(3)));
    var _S251 : vec4<i32> = array_of_operatorx5Bx5D_get_0(first_2 + u32(1));
    var _S252 : vec2<i32> = vec2<i32>(pick_0(_S251, u32(0)));
    var _S253 : vec2<i32> = vec2<i32>(pick_0(_S251, u32(1)));
    var _S254 : vec2<i32> = vec2<i32>(pick_0(_S251, u32(2)));
    var _S255 : vec2<i32> = vec2<i32>(pick_0(_S251, u32(3)));
    var mixed_0 : array<vec2<i32>, i32(8)>;
    mixed_0[u32(0)] = _S246 * ((((*v_8)[u32(0)]) >> (_S245))) + _S248 * ((((*v_8)[u32(1)]) >> (_S245))) + _S249 * ((((*v_8)[u32(2)]) >> (_S245))) + _S250 * ((((*v_8)[u32(3)]) >> (_S245))) + _S252 * ((((*v_8)[u32(4)]) >> (_S245))) + _S253 * ((((*v_8)[u32(5)]) >> (_S245))) + _S254 * ((((*v_8)[u32(6)]) >> (_S245))) + _S255 * ((((*v_8)[u32(7)]) >> (_S245))) + (((_S243 + _S246 * ((((*v_8)[u32(0)]) & (_S247))) + _S248 * ((((*v_8)[u32(1)]) & (_S247))) + _S249 * ((((*v_8)[u32(2)]) & (_S247))) + _S250 * ((((*v_8)[u32(3)]) & (_S247))) + _S252 * ((((*v_8)[u32(4)]) & (_S247))) + _S253 * ((((*v_8)[u32(5)]) & (_S247))) + _S254 * ((((*v_8)[u32(6)]) & (_S247))) + _S255 * ((((*v_8)[u32(7)]) & (_S247)))) >> (_S245)));
    var _S256 : u32 = first_2 + u32(2);
    var _S257 : vec4<i32> = array_of_operatorx5Bx5D_get_0(_S256);
    var _S258 : vec2<i32> = vec2<i32>(pick_0(_S257, u32(0)));
    var _S259 : vec2<i32> = vec2<i32>(pick_0(_S257, u32(1)));
    var _S260 : vec2<i32> = vec2<i32>(pick_0(_S257, u32(2)));
    var _S261 : vec2<i32> = vec2<i32>(pick_0(_S257, u32(3)));
    var _S262 : vec4<i32> = array_of_operatorx5Bx5D_get_0(_S256 + u32(1));
    var _S263 : vec2<i32> = vec2<i32>(pick_0(_S262, u32(0)));
    var _S264 : vec2<i32> = vec2<i32>(pick_0(_S262, u32(1)));
    var _S265 : vec2<i32> = vec2<i32>(pick_0(_S262, u32(2)));
    var _S266 : vec2<i32> = vec2<i32>(pick_0(_S262, u32(3)));
    mixed_0[u32(1)] = _S258 * ((((*v_8)[u32(0)]) >> (_S245))) + _S259 * ((((*v_8)[u32(1)]) >> (_S245))) + _S260 * ((((*v_8)[u32(2)]) >> (_S245))) + _S261 * ((((*v_8)[u32(3)]) >> (_S245))) + _S263 * ((((*v_8)[u32(4)]) >> (_S245))) + _S264 * ((((*v_8)[u32(5)]) >> (_S245))) + _S265 * ((((*v_8)[u32(6)]) >> (_S245))) + _S266 * ((((*v_8)[u32(7)]) >> (_S245))) + (((_S243 + _S258 * ((((*v_8)[u32(0)]) & (_S247))) + _S259 * ((((*v_8)[u32(1)]) & (_S247))) + _S260 * ((((*v_8)[u32(2)]) & (_S247))) + _S261 * ((((*v_8)[u32(3)]) & (_S247))) + _S263 * ((((*v_8)[u32(4)]) & (_S247))) + _S264 * ((((*v_8)[u32(5)]) & (_S247))) + _S265 * ((((*v_8)[u32(6)]) & (_S247))) + _S266 * ((((*v_8)[u32(7)]) & (_S247)))) >> (_S245)));
    var _S267 : u32 = first_2 + u32(4);
    var _S268 : vec4<i32> = array_of_operatorx5Bx5D_get_0(_S267);
    var _S269 : vec2<i32> = vec2<i32>(pick_0(_S268, u32(0)));
    var _S270 : vec2<i32> = vec2<i32>(pick_0(_S268, u32(1)));
    var _S271 : vec2<i32> = vec2<i32>(pick_0(_S268, u32(2)));
    var _S272 : vec2<i32> = vec2<i32>(pick_0(_S268, u32(3)));
    var _S273 : vec4<i32> = array_of_operatorx5Bx5D_get_0(_S267 + u32(1));
    var _S274 : vec2<i32> = vec2<i32>(pick_0(_S273, u32(0)));
    var _S275 : vec2<i32> = vec2<i32>(pick_0(_S273, u32(1)));
    var _S276 : vec2<i32> = vec2<i32>(pick_0(_S273, u32(2)));
    var _S277 : vec2<i32> = vec2<i32>(pick_0(_S273, u32(3)));
    mixed_0[u32(2)] = _S269 * ((((*v_8)[u32(0)]) >> (_S245))) + _S270 * ((((*v_8)[u32(1)]) >> (_S245))) + _S271 * ((((*v_8)[u32(2)]) >> (_S245))) + _S272 * ((((*v_8)[u32(3)]) >> (_S245))) + _S274 * ((((*v_8)[u32(4)]) >> (_S245))) + _S275 * ((((*v_8)[u32(5)]) >> (_S245))) + _S276 * ((((*v_8)[u32(6)]) >> (_S245))) + _S277 * ((((*v_8)[u32(7)]) >> (_S245))) + (((_S243 + _S269 * ((((*v_8)[u32(0)]) & (_S247))) + _S270 * ((((*v_8)[u32(1)]) & (_S247))) + _S271 * ((((*v_8)[u32(2)]) & (_S247))) + _S272 * ((((*v_8)[u32(3)]) & (_S247))) + _S274 * ((((*v_8)[u32(4)]) & (_S247))) + _S275 * ((((*v_8)[u32(5)]) & (_S247))) + _S276 * ((((*v_8)[u32(6)]) & (_S247))) + _S277 * ((((*v_8)[u32(7)]) & (_S247)))) >> (_S245)));
    var _S278 : u32 = first_2 + u32(6);
    var _S279 : vec4<i32> = array_of_operatorx5Bx5D_get_0(_S278);
    var _S280 : vec2<i32> = vec2<i32>(pick_0(_S279, u32(0)));
    var _S281 : vec2<i32> = vec2<i32>(pick_0(_S279, u32(1)));
    var _S282 : vec2<i32> = vec2<i32>(pick_0(_S279, u32(2)));
    var _S283 : vec2<i32> = vec2<i32>(pick_0(_S279, u32(3)));
    var _S284 : vec4<i32> = array_of_operatorx5Bx5D_get_0(_S278 + u32(1));
    var _S285 : vec2<i32> = vec2<i32>(pick_0(_S284, u32(0)));
    var _S286 : vec2<i32> = vec2<i32>(pick_0(_S284, u32(1)));
    var _S287 : vec2<i32> = vec2<i32>(pick_0(_S284, u32(2)));
    var _S288 : vec2<i32> = vec2<i32>(pick_0(_S284, u32(3)));
    mixed_0[u32(3)] = _S280 * ((((*v_8)[u32(0)]) >> (_S245))) + _S281 * ((((*v_8)[u32(1)]) >> (_S245))) + _S282 * ((((*v_8)[u32(2)]) >> (_S245))) + _S283 * ((((*v_8)[u32(3)]) >> (_S245))) + _S285 * ((((*v_8)[u32(4)]) >> (_S245))) + _S286 * ((((*v_8)[u32(5)]) >> (_S245))) + _S287 * ((((*v_8)[u32(6)]) >> (_S245))) + _S288 * ((((*v_8)[u32(7)]) >> (_S245))) + (((_S243 + _S280 * ((((*v_8)[u32(0)]) & (_S247))) + _S281 * ((((*v_8)[u32(1)]) & (_S247))) + _S282 * ((((*v_8)[u32(2)]) & (_S247))) + _S283 * ((((*v_8)[u32(3)]) & (_S247))) + _S285 * ((((*v_8)[u32(4)]) & (_S247))) + _S286 * ((((*v_8)[u32(5)]) & (_S247))) + _S287 * ((((*v_8)[u32(6)]) & (_S247))) + _S288 * ((((*v_8)[u32(7)]) & (_S247)))) >> (_S245)));
    var _S289 : u32 = first_2 + u32(8);
    var _S290 : vec4<i32> = array_of_operatorx5Bx5D_get_0(_S289);
    var _S291 : vec2<i32> = vec2<i32>(pick_0(_S290, u32(0)));
    var _S292 : vec2<i32> = vec2<i32>(pick_0(_S290, u32(1)));
    var _S293 : vec2<i32> = vec2<i32>(pick_0(_S290, u32(2)));
    var _S294 : vec2<i32> = vec2<i32>(pick_0(_S290, u32(3)));
    var _S295 : vec4<i32> = array_of_operatorx5Bx5D_get_0(_S289 + u32(1));
    var _S296 : vec2<i32> = vec2<i32>(pick_0(_S295, u32(0)));
    var _S297 : vec2<i32> = vec2<i32>(pick_0(_S295, u32(1)));
    var _S298 : vec2<i32> = vec2<i32>(pick_0(_S295, u32(2)));
    var _S299 : vec2<i32> = vec2<i32>(pick_0(_S295, u32(3)));
    mixed_0[u32(4)] = _S291 * ((((*v_8)[u32(0)]) >> (_S245))) + _S292 * ((((*v_8)[u32(1)]) >> (_S245))) + _S293 * ((((*v_8)[u32(2)]) >> (_S245))) + _S294 * ((((*v_8)[u32(3)]) >> (_S245))) + _S296 * ((((*v_8)[u32(4)]) >> (_S245))) + _S297 * ((((*v_8)[u32(5)]) >> (_S245))) + _S298 * ((((*v_8)[u32(6)]) >> (_S245))) + _S299 * ((((*v_8)[u32(7)]) >> (_S245))) + (((_S243 + _S291 * ((((*v_8)[u32(0)]) & (_S247))) + _S292 * ((((*v_8)[u32(1)]) & (_S247))) + _S293 * ((((*v_8)[u32(2)]) & (_S247))) + _S294 * ((((*v_8)[u32(3)]) & (_S247))) + _S296 * ((((*v_8)[u32(4)]) & (_S247))) + _S297 * ((((*v_8)[u32(5)]) & (_S247))) + _S298 * ((((*v_8)[u32(6)]) & (_S247))) + _S299 * ((((*v_8)[u32(7)]) & (_S247)))) >> (_S245)));
    var _S300 : u32 = first_2 + u32(10);
    var _S301 : vec4<i32> = array_of_operatorx5Bx5D_get_0(_S300);
    var _S302 : vec2<i32> = vec2<i32>(pick_0(_S301, u32(0)));
    var _S303 : vec2<i32> = vec2<i32>(pick_0(_S301, u32(1)));
    var _S304 : vec2<i32> = vec2<i32>(pick_0(_S301, u32(2)));
    var _S305 : vec2<i32> = vec2<i32>(pick_0(_S301, u32(3)));
    var _S306 : vec4<i32> = array_of_operatorx5Bx5D_get_0(_S300 + u32(1));
    var _S307 : vec2<i32> = vec2<i32>(pick_0(_S306, u32(0)));
    var _S308 : vec2<i32> = vec2<i32>(pick_0(_S306, u32(1)));
    var _S309 : vec2<i32> = vec2<i32>(pick_0(_S306, u32(2)));
    var _S310 : vec2<i32> = vec2<i32>(pick_0(_S306, u32(3)));
    mixed_0[u32(5)] = _S302 * ((((*v_8)[u32(0)]) >> (_S245))) + _S303 * ((((*v_8)[u32(1)]) >> (_S245))) + _S304 * ((((*v_8)[u32(2)]) >> (_S245))) + _S305 * ((((*v_8)[u32(3)]) >> (_S245))) + _S307 * ((((*v_8)[u32(4)]) >> (_S245))) + _S308 * ((((*v_8)[u32(5)]) >> (_S245))) + _S309 * ((((*v_8)[u32(6)]) >> (_S245))) + _S310 * ((((*v_8)[u32(7)]) >> (_S245))) + (((_S243 + _S302 * ((((*v_8)[u32(0)]) & (_S247))) + _S303 * ((((*v_8)[u32(1)]) & (_S247))) + _S304 * ((((*v_8)[u32(2)]) & (_S247))) + _S305 * ((((*v_8)[u32(3)]) & (_S247))) + _S307 * ((((*v_8)[u32(4)]) & (_S247))) + _S308 * ((((*v_8)[u32(5)]) & (_S247))) + _S309 * ((((*v_8)[u32(6)]) & (_S247))) + _S310 * ((((*v_8)[u32(7)]) & (_S247)))) >> (_S245)));
    var _S311 : u32 = first_2 + u32(12);
    var _S312 : vec4<i32> = array_of_operatorx5Bx5D_get_0(_S311);
    var _S313 : vec2<i32> = vec2<i32>(pick_0(_S312, u32(0)));
    var _S314 : vec2<i32> = vec2<i32>(pick_0(_S312, u32(1)));
    var _S315 : vec2<i32> = vec2<i32>(pick_0(_S312, u32(2)));
    var _S316 : vec2<i32> = vec2<i32>(pick_0(_S312, u32(3)));
    var _S317 : vec4<i32> = array_of_operatorx5Bx5D_get_0(_S311 + u32(1));
    var _S318 : vec2<i32> = vec2<i32>(pick_0(_S317, u32(0)));
    var _S319 : vec2<i32> = vec2<i32>(pick_0(_S317, u32(1)));
    var _S320 : vec2<i32> = vec2<i32>(pick_0(_S317, u32(2)));
    var _S321 : vec2<i32> = vec2<i32>(pick_0(_S317, u32(3)));
    mixed_0[u32(6)] = _S313 * ((((*v_8)[u32(0)]) >> (_S245))) + _S314 * ((((*v_8)[u32(1)]) >> (_S245))) + _S315 * ((((*v_8)[u32(2)]) >> (_S245))) + _S316 * ((((*v_8)[u32(3)]) >> (_S245))) + _S318 * ((((*v_8)[u32(4)]) >> (_S245))) + _S319 * ((((*v_8)[u32(5)]) >> (_S245))) + _S320 * ((((*v_8)[u32(6)]) >> (_S245))) + _S321 * ((((*v_8)[u32(7)]) >> (_S245))) + (((_S243 + _S313 * ((((*v_8)[u32(0)]) & (_S247))) + _S314 * ((((*v_8)[u32(1)]) & (_S247))) + _S315 * ((((*v_8)[u32(2)]) & (_S247))) + _S316 * ((((*v_8)[u32(3)]) & (_S247))) + _S318 * ((((*v_8)[u32(4)]) & (_S247))) + _S319 * ((((*v_8)[u32(5)]) & (_S247))) + _S320 * ((((*v_8)[u32(6)]) & (_S247))) + _S321 * ((((*v_8)[u32(7)]) & (_S247)))) >> (_S245)));
    var _S322 : u32 = first_2 + u32(14);
    var _S323 : vec4<i32> = array_of_operatorx5Bx5D_get_0(_S322);
    var _S324 : vec2<i32> = vec2<i32>(pick_0(_S323, u32(0)));
    var _S325 : vec2<i32> = vec2<i32>(pick_0(_S323, u32(1)));
    var _S326 : vec2<i32> = vec2<i32>(pick_0(_S323, u32(2)));
    var _S327 : vec2<i32> = vec2<i32>(pick_0(_S323, u32(3)));
    var _S328 : vec4<i32> = array_of_operatorx5Bx5D_get_0(_S322 + u32(1));
    var _S329 : vec2<i32> = vec2<i32>(pick_0(_S328, u32(0)));
    var _S330 : vec2<i32> = vec2<i32>(pick_0(_S328, u32(1)));
    var _S331 : vec2<i32> = vec2<i32>(pick_0(_S328, u32(2)));
    var _S332 : vec2<i32> = vec2<i32>(pick_0(_S328, u32(3)));
    mixed_0[u32(7)] = _S324 * ((((*v_8)[u32(0)]) >> (_S245))) + _S325 * ((((*v_8)[u32(1)]) >> (_S245))) + _S326 * ((((*v_8)[u32(2)]) >> (_S245))) + _S327 * ((((*v_8)[u32(3)]) >> (_S245))) + _S329 * ((((*v_8)[u32(4)]) >> (_S245))) + _S330 * ((((*v_8)[u32(5)]) >> (_S245))) + _S331 * ((((*v_8)[u32(6)]) >> (_S245))) + _S332 * ((((*v_8)[u32(7)]) >> (_S245))) + (((_S243 + _S324 * ((((*v_8)[u32(0)]) & (_S247))) + _S325 * ((((*v_8)[u32(1)]) & (_S247))) + _S326 * ((((*v_8)[u32(2)]) & (_S247))) + _S327 * ((((*v_8)[u32(3)]) & (_S247))) + _S329 * ((((*v_8)[u32(4)]) & (_S247))) + _S330 * ((((*v_8)[u32(5)]) & (_S247))) + _S331 * ((((*v_8)[u32(6)]) & (_S247))) + _S332 * ((((*v_8)[u32(7)]) & (_S247)))) >> (_S245)));
    (*v_8) = mixed_0;
    return;
}

fn unmix_classes_1( v_9 : ptr<function, array<vec2<i32>, i32(6)>>,  first_3 : u32)
{
    var _S333 : vec2<i32> = vec2<i32>(i32(8192));
    var _S334 : vec4<i32> = array_of_operatorx5Bx5D_get_0(first_3);
    var _S335 : vec2<u32> = vec2<u32>(u32(14));
    var _S336 : vec2<i32> = vec2<i32>(pick_0(_S334, u32(0)));
    var _S337 : vec2<i32> = vec2<i32>(i32(16383));
    var _S338 : vec2<i32> = vec2<i32>(pick_0(_S334, u32(1)));
    var _S339 : vec2<i32> = vec2<i32>(pick_0(_S334, u32(2)));
    var _S340 : vec2<i32> = vec2<i32>(pick_0(_S334, u32(3)));
    var _S341 : vec4<i32> = array_of_operatorx5Bx5D_get_0(first_3 + u32(1));
    var _S342 : vec2<i32> = vec2<i32>(pick_0(_S341, u32(0)));
    var _S343 : vec2<i32> = vec2<i32>(pick_0(_S341, u32(1)));
    var mixed_1 : array<vec2<i32>, i32(6)>;
    mixed_1[u32(0)] = _S336 * ((((*v_9)[u32(0)]) >> (_S335))) + _S338 * ((((*v_9)[u32(1)]) >> (_S335))) + _S339 * ((((*v_9)[u32(2)]) >> (_S335))) + _S340 * ((((*v_9)[u32(3)]) >> (_S335))) + _S342 * ((((*v_9)[u32(4)]) >> (_S335))) + _S343 * ((((*v_9)[u32(5)]) >> (_S335))) + (((_S333 + _S336 * ((((*v_9)[u32(0)]) & (_S337))) + _S338 * ((((*v_9)[u32(1)]) & (_S337))) + _S339 * ((((*v_9)[u32(2)]) & (_S337))) + _S340 * ((((*v_9)[u32(3)]) & (_S337))) + _S342 * ((((*v_9)[u32(4)]) & (_S337))) + _S343 * ((((*v_9)[u32(5)]) & (_S337)))) >> (_S335)));
    var _S344 : u32 = first_3 + u32(2);
    var _S345 : vec4<i32> = array_of_operatorx5Bx5D_get_0(_S344);
    var _S346 : vec2<i32> = vec2<i32>(pick_0(_S345, u32(0)));
    var _S347 : vec2<i32> = vec2<i32>(pick_0(_S345, u32(1)));
    var _S348 : vec2<i32> = vec2<i32>(pick_0(_S345, u32(2)));
    var _S349 : vec2<i32> = vec2<i32>(pick_0(_S345, u32(3)));
    var _S350 : vec4<i32> = array_of_operatorx5Bx5D_get_0(_S344 + u32(1));
    var _S351 : vec2<i32> = vec2<i32>(pick_0(_S350, u32(0)));
    var _S352 : vec2<i32> = vec2<i32>(pick_0(_S350, u32(1)));
    mixed_1[u32(1)] = _S346 * ((((*v_9)[u32(0)]) >> (_S335))) + _S347 * ((((*v_9)[u32(1)]) >> (_S335))) + _S348 * ((((*v_9)[u32(2)]) >> (_S335))) + _S349 * ((((*v_9)[u32(3)]) >> (_S335))) + _S351 * ((((*v_9)[u32(4)]) >> (_S335))) + _S352 * ((((*v_9)[u32(5)]) >> (_S335))) + (((_S333 + _S346 * ((((*v_9)[u32(0)]) & (_S337))) + _S347 * ((((*v_9)[u32(1)]) & (_S337))) + _S348 * ((((*v_9)[u32(2)]) & (_S337))) + _S349 * ((((*v_9)[u32(3)]) & (_S337))) + _S351 * ((((*v_9)[u32(4)]) & (_S337))) + _S352 * ((((*v_9)[u32(5)]) & (_S337)))) >> (_S335)));
    var _S353 : u32 = first_3 + u32(4);
    var _S354 : vec4<i32> = array_of_operatorx5Bx5D_get_0(_S353);
    var _S355 : vec2<i32> = vec2<i32>(pick_0(_S354, u32(0)));
    var _S356 : vec2<i32> = vec2<i32>(pick_0(_S354, u32(1)));
    var _S357 : vec2<i32> = vec2<i32>(pick_0(_S354, u32(2)));
    var _S358 : vec2<i32> = vec2<i32>(pick_0(_S354, u32(3)));
    var _S359 : vec4<i32> = array_of_operatorx5Bx5D_get_0(_S353 + u32(1));
    var _S360 : vec2<i32> = vec2<i32>(pick_0(_S359, u32(0)));
    var _S361 : vec2<i32> = vec2<i32>(pick_0(_S359, u32(1)));
    mixed_1[u32(2)] = _S355 * ((((*v_9)[u32(0)]) >> (_S335))) + _S356 * ((((*v_9)[u32(1)]) >> (_S335))) + _S357 * ((((*v_9)[u32(2)]) >> (_S335))) + _S358 * ((((*v_9)[u32(3)]) >> (_S335))) + _S360 * ((((*v_9)[u32(4)]) >> (_S335))) + _S361 * ((((*v_9)[u32(5)]) >> (_S335))) + (((_S333 + _S355 * ((((*v_9)[u32(0)]) & (_S337))) + _S356 * ((((*v_9)[u32(1)]) & (_S337))) + _S357 * ((((*v_9)[u32(2)]) & (_S337))) + _S358 * ((((*v_9)[u32(3)]) & (_S337))) + _S360 * ((((*v_9)[u32(4)]) & (_S337))) + _S361 * ((((*v_9)[u32(5)]) & (_S337)))) >> (_S335)));
    var _S362 : u32 = first_3 + u32(6);
    var _S363 : vec4<i32> = array_of_operatorx5Bx5D_get_0(_S362);
    var _S364 : vec2<i32> = vec2<i32>(pick_0(_S363, u32(0)));
    var _S365 : vec2<i32> = vec2<i32>(pick_0(_S363, u32(1)));
    var _S366 : vec2<i32> = vec2<i32>(pick_0(_S363, u32(2)));
    var _S367 : vec2<i32> = vec2<i32>(pick_0(_S363, u32(3)));
    var _S368 : vec4<i32> = array_of_operatorx5Bx5D_get_0(_S362 + u32(1));
    var _S369 : vec2<i32> = vec2<i32>(pick_0(_S368, u32(0)));
    var _S370 : vec2<i32> = vec2<i32>(pick_0(_S368, u32(1)));
    mixed_1[u32(3)] = _S364 * ((((*v_9)[u32(0)]) >> (_S335))) + _S365 * ((((*v_9)[u32(1)]) >> (_S335))) + _S366 * ((((*v_9)[u32(2)]) >> (_S335))) + _S367 * ((((*v_9)[u32(3)]) >> (_S335))) + _S369 * ((((*v_9)[u32(4)]) >> (_S335))) + _S370 * ((((*v_9)[u32(5)]) >> (_S335))) + (((_S333 + _S364 * ((((*v_9)[u32(0)]) & (_S337))) + _S365 * ((((*v_9)[u32(1)]) & (_S337))) + _S366 * ((((*v_9)[u32(2)]) & (_S337))) + _S367 * ((((*v_9)[u32(3)]) & (_S337))) + _S369 * ((((*v_9)[u32(4)]) & (_S337))) + _S370 * ((((*v_9)[u32(5)]) & (_S337)))) >> (_S335)));
    var _S371 : u32 = first_3 + u32(8);
    var _S372 : vec4<i32> = array_of_operatorx5Bx5D_get_0(_S371);
    var _S373 : vec2<i32> = vec2<i32>(pick_0(_S372, u32(0)));
    var _S374 : vec2<i32> = vec2<i32>(pick_0(_S372, u32(1)));
    var _S375 : vec2<i32> = vec2<i32>(pick_0(_S372, u32(2)));
    var _S376 : vec2<i32> = vec2<i32>(pick_0(_S372, u32(3)));
    var _S377 : vec4<i32> = array_of_operatorx5Bx5D_get_0(_S371 + u32(1));
    var _S378 : vec2<i32> = vec2<i32>(pick_0(_S377, u32(0)));
    var _S379 : vec2<i32> = vec2<i32>(pick_0(_S377, u32(1)));
    mixed_1[u32(4)] = _S373 * ((((*v_9)[u32(0)]) >> (_S335))) + _S374 * ((((*v_9)[u32(1)]) >> (_S335))) + _S375 * ((((*v_9)[u32(2)]) >> (_S335))) + _S376 * ((((*v_9)[u32(3)]) >> (_S335))) + _S378 * ((((*v_9)[u32(4)]) >> (_S335))) + _S379 * ((((*v_9)[u32(5)]) >> (_S335))) + (((_S333 + _S373 * ((((*v_9)[u32(0)]) & (_S337))) + _S374 * ((((*v_9)[u32(1)]) & (_S337))) + _S375 * ((((*v_9)[u32(2)]) & (_S337))) + _S376 * ((((*v_9)[u32(3)]) & (_S337))) + _S378 * ((((*v_9)[u32(4)]) & (_S337))) + _S379 * ((((*v_9)[u32(5)]) & (_S337)))) >> (_S335)));
    var _S380 : u32 = first_3 + u32(10);
    var _S381 : vec4<i32> = array_of_operatorx5Bx5D_get_0(_S380);
    var _S382 : vec2<i32> = vec2<i32>(pick_0(_S381, u32(0)));
    var _S383 : vec2<i32> = vec2<i32>(pick_0(_S381, u32(1)));
    var _S384 : vec2<i32> = vec2<i32>(pick_0(_S381, u32(2)));
    var _S385 : vec2<i32> = vec2<i32>(pick_0(_S381, u32(3)));
    var _S386 : vec4<i32> = array_of_operatorx5Bx5D_get_0(_S380 + u32(1));
    var _S387 : vec2<i32> = vec2<i32>(pick_0(_S386, u32(0)));
    var _S388 : vec2<i32> = vec2<i32>(pick_0(_S386, u32(1)));
    mixed_1[u32(5)] = _S382 * ((((*v_9)[u32(0)]) >> (_S335))) + _S383 * ((((*v_9)[u32(1)]) >> (_S335))) + _S384 * ((((*v_9)[u32(2)]) >> (_S335))) + _S385 * ((((*v_9)[u32(3)]) >> (_S335))) + _S387 * ((((*v_9)[u32(4)]) >> (_S335))) + _S388 * ((((*v_9)[u32(5)]) >> (_S335))) + (((_S333 + _S382 * ((((*v_9)[u32(0)]) & (_S337))) + _S383 * ((((*v_9)[u32(1)]) & (_S337))) + _S384 * ((((*v_9)[u32(2)]) & (_S337))) + _S385 * ((((*v_9)[u32(3)]) & (_S337))) + _S387 * ((((*v_9)[u32(4)]) & (_S337))) + _S388 * ((((*v_9)[u32(5)]) & (_S337)))) >> (_S335)));
    (*v_9) = mixed_1;
    return;
}

fn unmix_classes_2( v_10 : ptr<function, array<vec2<i32>, i32(4)>>,  first_4 : u32)
{
    var _S389 : vec2<i32> = vec2<i32>(i32(8192));
    var _S390 : vec4<i32> = array_of_operatorx5Bx5D_get_0(first_4);
    var _S391 : vec2<u32> = vec2<u32>(u32(14));
    var _S392 : vec2<i32> = vec2<i32>(pick_0(_S390, u32(0)));
    var _S393 : vec2<i32> = vec2<i32>(i32(16383));
    var _S394 : vec2<i32> = vec2<i32>(pick_0(_S390, u32(1)));
    var _S395 : vec2<i32> = vec2<i32>(pick_0(_S390, u32(2)));
    var _S396 : vec2<i32> = vec2<i32>(pick_0(_S390, u32(3)));
    var mixed_2 : array<vec2<i32>, i32(4)>;
    mixed_2[u32(0)] = _S392 * ((((*v_10)[u32(0)]) >> (_S391))) + _S394 * ((((*v_10)[u32(1)]) >> (_S391))) + _S395 * ((((*v_10)[u32(2)]) >> (_S391))) + _S396 * ((((*v_10)[u32(3)]) >> (_S391))) + (((_S389 + _S392 * ((((*v_10)[u32(0)]) & (_S393))) + _S394 * ((((*v_10)[u32(1)]) & (_S393))) + _S395 * ((((*v_10)[u32(2)]) & (_S393))) + _S396 * ((((*v_10)[u32(3)]) & (_S393)))) >> (_S391)));
    var _S397 : vec4<i32> = array_of_operatorx5Bx5D_get_0(first_4 + u32(2));
    var _S398 : vec2<i32> = vec2<i32>(pick_0(_S397, u32(0)));
    var _S399 : vec2<i32> = vec2<i32>(pick_0(_S397, u32(1)));
    var _S400 : vec2<i32> = vec2<i32>(pick_0(_S397, u32(2)));
    var _S401 : vec2<i32> = vec2<i32>(pick_0(_S397, u32(3)));
    mixed_2[u32(1)] = _S398 * ((((*v_10)[u32(0)]) >> (_S391))) + _S399 * ((((*v_10)[u32(1)]) >> (_S391))) + _S400 * ((((*v_10)[u32(2)]) >> (_S391))) + _S401 * ((((*v_10)[u32(3)]) >> (_S391))) + (((_S389 + _S398 * ((((*v_10)[u32(0)]) & (_S393))) + _S399 * ((((*v_10)[u32(1)]) & (_S393))) + _S400 * ((((*v_10)[u32(2)]) & (_S393))) + _S401 * ((((*v_10)[u32(3)]) & (_S393)))) >> (_S391)));
    var _S402 : vec4<i32> = array_of_operatorx5Bx5D_get_0(first_4 + u32(4));
    var _S403 : vec2<i32> = vec2<i32>(pick_0(_S402, u32(0)));
    var _S404 : vec2<i32> = vec2<i32>(pick_0(_S402, u32(1)));
    var _S405 : vec2<i32> = vec2<i32>(pick_0(_S402, u32(2)));
    var _S406 : vec2<i32> = vec2<i32>(pick_0(_S402, u32(3)));
    mixed_2[u32(2)] = _S403 * ((((*v_10)[u32(0)]) >> (_S391))) + _S404 * ((((*v_10)[u32(1)]) >> (_S391))) + _S405 * ((((*v_10)[u32(2)]) >> (_S391))) + _S406 * ((((*v_10)[u32(3)]) >> (_S391))) + (((_S389 + _S403 * ((((*v_10)[u32(0)]) & (_S393))) + _S404 * ((((*v_10)[u32(1)]) & (_S393))) + _S405 * ((((*v_10)[u32(2)]) & (_S393))) + _S406 * ((((*v_10)[u32(3)]) & (_S393)))) >> (_S391)));
    var _S407 : vec4<i32> = array_of_operatorx5Bx5D_get_0(first_4 + u32(6));
    var _S408 : vec2<i32> = vec2<i32>(pick_0(_S407, u32(0)));
    var _S409 : vec2<i32> = vec2<i32>(pick_0(_S407, u32(1)));
    var _S410 : vec2<i32> = vec2<i32>(pick_0(_S407, u32(2)));
    var _S411 : vec2<i32> = vec2<i32>(pick_0(_S407, u32(3)));
    mixed_2[u32(3)] = _S408 * ((((*v_10)[u32(0)]) >> (_S391))) + _S409 * ((((*v_10)[u32(1)]) >> (_S391))) + _S410 * ((((*v_10)[u32(2)]) >> (_S391))) + _S411 * ((((*v_10)[u32(3)]) >> (_S391))) + (((_S389 + _S408 * ((((*v_10)[u32(0)]) & (_S393))) + _S409 * ((((*v_10)[u32(1)]) & (_S393))) + _S410 * ((((*v_10)[u32(2)]) & (_S393))) + _S411 * ((((*v_10)[u32(3)]) & (_S393)))) >> (_S391)));
    (*v_10) = mixed_2;
    return;
}

fn unmix_classes_3( v_11 : ptr<function, array<vec2<i32>, i32(2)>>,  first_5 : u32)
{
    var _S412 : vec2<i32> = vec2<i32>(i32(8192));
    var _S413 : vec4<i32> = array_of_operatorx5Bx5D_get_0(first_5);
    var _S414 : vec2<u32> = vec2<u32>(u32(14));
    var _S415 : vec2<i32> = vec2<i32>(pick_0(_S413, u32(0)));
    var _S416 : vec2<i32> = vec2<i32>(i32(16383));
    var _S417 : vec2<i32> = vec2<i32>(pick_0(_S413, u32(1)));
    var mixed_3 : array<vec2<i32>, i32(2)>;
    mixed_3[u32(0)] = _S415 * ((((*v_11)[u32(0)]) >> (_S414))) + _S417 * ((((*v_11)[u32(1)]) >> (_S414))) + (((_S412 + _S415 * ((((*v_11)[u32(0)]) & (_S416))) + _S417 * ((((*v_11)[u32(1)]) & (_S416)))) >> (_S414)));
    var _S418 : vec4<i32> = array_of_operatorx5Bx5D_get_0(first_5 + u32(2));
    var _S419 : vec2<i32> = vec2<i32>(pick_0(_S418, u32(0)));
    var _S420 : vec2<i32> = vec2<i32>(pick_0(_S418, u32(1)));
    mixed_3[u32(1)] = _S419 * ((((*v_11)[u32(0)]) >> (_S414))) + _S420 * ((((*v_11)[u32(1)]) >> (_S414))) + (((_S412 + _S419 * ((((*v_11)[u32(0)]) & (_S416))) + _S420 * ((((*v_11)[u32(1)]) & (_S416)))) >> (_S414)));
    (*v_11) = mixed_3;
    return;
}

fn unmix_classes_4( v_12 : ptr<function, array<vec2<i32>, i32(1)>>,  first_6 : u32)
{
    var _S421 : vec2<u32> = vec2<u32>(u32(14));
    var _S422 : vec2<i32> = vec2<i32>(pick_0(array_of_operatorx5Bx5D_get_0(first_6), u32(0)));
    var mixed_4 : array<vec2<i32>, i32(1)>;
    mixed_4[u32(0)] = _S422 * ((((*v_12)[u32(0)]) >> (_S421))) + (((vec2<i32>(i32(8192)) + _S422 * ((((*v_12)[u32(0)]) & (vec2<i32>(i32(16383)))))) >> (_S421)));
    (*v_12) = mixed_4;
    return;
}

struct bit_stream_0
{
     next_4 : u32,
     last_0 : u32,
     raw_0 : u32,
     lane_0 : u32,
     below_0 : u32,
     states_0 : u32,
};

fn context_of_0( v_13 : u32) -> u32
{
    return u32(clamp(i32(((bitcast<u32>((f32(v_13)))) >> (u32(21)))) - i32(528), i32(0), i32(63)));
}

fn shuffle_0( v_14 : u32,  from_0 : u32) -> u32
{
    var _S423 : u32 = subgroupShuffle(v_14, i32(from_0));
    return _S423;
}

fn octet_sum_0( v_15 : u32,  lane_1 : u32) -> u32
{
    var _S424 : u32 = shuffle_0(v_15, (lane_1 ^ (u32(1))));
    var _S425 : u32 = v_15 + _S424;
    var _S426 : u32 = shuffle_0(_S425, (lane_1 ^ (u32(2))));
    var _S427 : u32 = _S425 + _S426;
    var _S428 : u32 = shuffle_0(_S427, (lane_1 ^ (u32(4))));
    return _S427 + _S428;
}

var<workgroup> common_0 : u32;

fn agreed_0( v_16 : u32) -> u32
{
    var _S429 : bool = subgroupElect();
    if(_S429)
    {
        common_0 = v_16;
    }
    var _S430 : u32 = (workgroupUniformLoad(&((common_0))));
    return _S430;
}

fn ballot_0( on_1 : bool) -> u32
{
    var _S431 : vec4<u32> = subgroupBallot(on_1);
    var _S432 : u32 = agreed_0(_S431.x);
    return _S432;
}

fn halves_operatorx5Bx5D_get_0( _S433 : i32,  _S434 : u32) -> u32
{
    return ((((tables_0[_S433].flags_0.pairs_0[_S434 / u32(2)]) >> ((u32(16) * ((_S434 & (u32(1)))))))) & (u32(65535)));
}

var<workgroup> state_0 : array<u32, i32(32)>;

fn payload_halves_operatorx5Bx5D_get_0( i_17 : u32) -> u32
{
    var _S435 : u32 = payload_0[(u32(i32(u32(4) * (i_17 / u32(2)))))/4];
    return (((_S435 >> ((u32(16) * ((i_17 & (u32(1)))))))) & (u32(65535)));
}

fn refill_0( d_0 : ptr<function, bit_stream_0>,  x_6 : u32,  on_2 : bool) -> u32
{
    var need_0 : bool;
    if(on_2)
    {
        need_0 = x_6 < u32(65536);
    }
    else
    {
        need_0 = false;
    }
    var who_0 : u32 = ballot_0(need_0);
    var _S436 : u32;
    if(need_0)
    {
        _S436 = (((x_6 << (u32(16)))) | ((payload_halves_operatorx5Bx5D_get_0(min((*d_0).next_4 + countOneBits((who_0 & (((*d_0).below_0)))), (*d_0).last_0)))));
    }
    else
    {
        _S436 = x_6;
    }
    (*d_0).next_4 = (*d_0).next_4 + countOneBits(who_0);
    return _S436;
}

var<workgroup> stripLanes_0 : u32;

fn read_choices_0( d_1 : ptr<function, bit_stream_0>,  zero_0 : u32,  on_3 : bool) -> bool
{
    var who_1 : u32 = ballot_0(on_3);
    var rank_0 : u32 = countOneBits((who_1 & (((*d_1).below_0))));
    var _S437 : u32 = countOneBits(who_1);
    var _S438 : u32 = (rank_0 & (((*d_1).states_0 - u32(1))));
    var result_1 : bool = false;
    var from_1 : u32 = u32(0);
    loop
    {
        if(from_1 < _S437)
        {
        }
        else
        {
            break;
        }
        var now_4 : bool;
        if(on_3)
        {
            now_4 = (rank_0 - from_1) < ((*d_1).states_0);
        }
        else
        {
            now_4 = false;
        }
        var x_7 : u32;
        if(now_4)
        {
            x_7 = state_0[_S438];
        }
        else
        {
            x_7 = u32(0);
        }
        var slot_0 : u32 = (x_7 & (u32(4095)));
        var one_0 : bool = slot_0 >= zero_0;
        var _S439 : u32;
        if(one_0)
        {
            _S439 = u32(4096) - zero_0;
        }
        else
        {
            _S439 = zero_0;
        }
        var _S440 : u32 = _S439 * ((x_7 >> (u32(12)))) + slot_0;
        var _S441 : u32;
        if(one_0)
        {
            _S441 = zero_0;
        }
        else
        {
            _S441 = u32(0);
        }
        var x_8 : u32 = refill_0(&((*d_1)), _S440 - _S441, now_4);
        if(now_4)
        {
            state_0[_S438] = x_8;
            result_1 = one_0;
        }
        workgroupBarrier();
        var _S442 : u32 = (workgroupUniformLoad(&((stripLanes_0))));
        from_1 = from_1 + _S442;
    }
    return result_1;
}

fn read_flags_0( d_2 : ptr<function, bit_stream_0>,  v_17 : u32,  on_4 : bool,  after_0 : ptr<function, bool>) -> bool
{
    var sum_6 : u32 = octet_sum_0(v_17, (*d_2).lane_0);
    var ask_0 : bool = sum_6 < u32(4915);
    (*after_0) = false;
    var leads_0 : bool;
    if(on_4)
    {
        leads_0 = ask_0;
    }
    else
    {
        leads_0 = false;
    }
    var _S443 : u32 = ballot_0(leads_0);
    if(_S443 == u32(0))
    {
        return on_4;
    }
    if(on_4)
    {
        leads_0 = ask_0;
    }
    else
    {
        leads_0 = false;
    }
    if(leads_0)
    {
        leads_0 = ((((*d_2).lane_0) & (u32(7)))) == u32(0);
    }
    else
    {
        leads_0 = false;
    }
    var _S444 : bool = read_choices_0(&((*d_2)), halves_operatorx5Bx5D_get_0(i32(0), context_of_0(sum_6)), leads_0);
    var said_0 : u32 = ballot_0(_S444);
    if(on_4)
    {
        leads_0 = ask_0;
    }
    else
    {
        leads_0 = false;
    }
    if(leads_0)
    {
        leads_0 = ((((said_0 >> (((((*d_2).lane_0) & (u32(24))))))) & (u32(1)))) != u32(0);
    }
    else
    {
        leads_0 = false;
    }
    (*after_0) = leads_0;
    if(on_4)
    {
        if(!ask_0)
        {
            leads_0 = true;
        }
        else
        {
            leads_0 = (*after_0);
        }
    }
    else
    {
        leads_0 = false;
    }
    return leads_0;
}

struct found_symbol_0
{
     symbol_0 : u32,
     size_0 : u32,
     from_2 : u32,
};

fn halves_operatorx5Bx5D_get_1( _S445 : i32,  _S446 : u32) -> u32
{
    return ((((tables_0[_S445].symbols_0.pairs_0[_S446 / u32(2)]) >> ((u32(16) * ((_S446 & (u32(1)))))))) & (u32(65535)));
}

fn walk_0( context_0 : u32,  slot_1 : u32) -> found_symbol_0
{
    var at_6 : u32 = context_0 * u32(16);
    var f_0 : found_symbol_0;
    f_0.from_2 = u32(0);
    f_0.symbol_0 = u32(0);
    f_0.size_0 = halves_operatorx5Bx5D_get_1(i32(0), at_6);
    loop
    {
        var _S447 : bool;
        if((slot_1 - f_0.from_2) >= (f_0.size_0))
        {
            _S447 = (f_0.symbol_0) < u32(15);
        }
        else
        {
            _S447 = false;
        }
        if(_S447)
        {
        }
        else
        {
            break;
        }
        f_0.from_2 = f_0.from_2 + f_0.size_0;
        var _S448 : u32 = f_0.symbol_0 + u32(1);
        f_0.symbol_0 = _S448;
        f_0.size_0 = halves_operatorx5Bx5D_get_1(i32(0), at_6 + _S448);
    }
    return f_0;
}

fn bucket_of_0( x_9 : u32) -> u32
{
    return (((bitcast<u32>((f32(((((~x_9) & (u32(4095)))) | (u32(1))))))) >> (u32(21)))) - u32(508);
}

fn read_symbols_0( d_3 : ptr<function, bit_stream_0>,  context_1 : u32,  on_5 : bool,  rare_0 : bool) -> u32
{
    var who_2 : u32 = ballot_0(on_5);
    var rank_1 : u32 = countOneBits((who_2 & (((*d_3).below_0))));
    var _S449 : u32 = countOneBits(who_2);
    var _S450 : u32 = (rank_1 & (((*d_3).states_0 - u32(1))));
    var symbol_1 : u32 = u32(0);
    var from_3 : u32 = u32(0);
    loop
    {
        if(from_3 < _S449)
        {
        }
        else
        {
            break;
        }
        var now_5 : bool;
        if(on_5)
        {
            now_5 = (rank_1 - from_3) < ((*d_3).states_0);
        }
        else
        {
            now_5 = false;
        }
        var x_10 : u32;
        if(now_5)
        {
            x_10 = state_0[_S450];
        }
        else
        {
            x_10 = u32(0);
        }
        var slot_2 : u32 = (x_10 & (u32(4095)));
        var f_1 : found_symbol_0;
        if(rare_0)
        {
            f_1 = walk_0(context_1, slot_2);
        }
        else
        {
            var b_39 : vec2<u32> = tables_0[i32(0)].buckets_0[context_1 * u32(48) + bucket_of_0(x_10)];
            var _S451 : u32 = tables_0[i32(0)].buckets_0[context_1 * u32(48) + bucket_of_0(x_10)].x;
            var at_7 : u32 = (_S451 & (u32(65535)));
            var second_1 : bool = slot_2 >= at_7;
            var _S452 : u32;
            if(second_1)
            {
                _S452 = ((b_39.y) & (u32(65535)));
            }
            else
            {
                _S452 = (_S451 >> (u32(16)));
            }
            f_1.size_0 = _S452;
            var _S453 : u32 = ((b_39.y) >> (u32(16)));
            var _S454 : i32;
            if(second_1)
            {
                _S454 = i32(0);
            }
            else
            {
                _S454 = i32(1);
            }
            f_1.symbol_0 = _S453 - u32(_S454);
            var _S455 : u32;
            if(second_1)
            {
                _S455 = u32(0);
            }
            else
            {
                _S455 = (_S451 >> (u32(16)));
            }
            f_1.from_2 = at_7 - _S455;
            var _S456 : bool;
            if(now_5)
            {
                _S456 = (f_1.size_0) == u32(0);
            }
            else
            {
                _S456 = false;
            }
            if(_S456)
            {
                f_1 = walk_0(context_1, slot_2);
            }
        }
        var x_11 : u32 = refill_0(&((*d_3)), f_1.size_0 * ((x_10 >> (u32(12)))) + slot_2 - f_1.from_2, now_5);
        if(now_5)
        {
            state_0[_S450] = x_11;
            symbol_1 = f_1.symbol_0;
        }
        workgroupBarrier();
        var _S457 : u32 = (workgroupUniformLoad(&((stripLanes_0))));
        from_3 = from_3 + _S457;
    }
    return symbol_1;
}

fn raw_bits_0( context_2 : u32) -> u32
{
    return ((max(context_2, u32(41)) - u32(41)) >> (u32(2)));
}

fn some_0( on_6 : bool) -> bool
{
    var _S458 : u32 = ballot_0(on_6);
    return _S458 != u32(0);
}

fn firstbitlow_0( value_0 : u32) -> u32
{
    var _S459 : u32 = firstTrailingBit(value_0);
    return _S459;
}

var<workgroup> ends_0 : array<u32, i32(3)>;

fn swapped_0( v_18 : u32) -> u32
{
    return (((((((v_18 << (u32(24)))) | (((((v_18 & (u32(65280)))) << (u32(8))))))) | (((((v_18 >> (u32(8)))) & (u32(65280))))))) | (((v_18 >> (u32(24))))));
}

fn raw_window_0( p_4 : u32) -> u32
{
    var _S460 : u32 = p_4 + ends_0[i32(2)];
    var j_9 : i32 = i32(ends_0[i32(1)] - u32(1) - ((_S460 >> (u32(5)))));
    var least_0 : i32 = i32(ends_0[i32(0)]);
    var _S461 : u32 = payload_0[(u32(i32(u32(4) * u32(max(j_9, least_0)))))/4];
    var _S462 : u32 = payload_0[(u32(i32(u32(4) * u32(max(j_9 - i32(1), least_0)))))/4];
    var _S463 : u32 = (_S460 & (u32(31)));
    return ((((swapped_0(_S461)) >> (_S463))) | ((((((swapped_0(_S462)) << (u32(1)))) << ((u32(31) - _S463))))));
}

fn finish_0( d_4 : ptr<function, bit_stream_0>,  w_0 : u32,  shift_1 : u32,  on_7 : bool) -> u32
{
    var _S464 : bool;
    if(on_7)
    {
        if(w_0 == u32(15))
        {
            _S464 = true;
        }
        else
        {
            _S464 = shift_1 != u32(0);
        }
    }
    else
    {
        _S464 = false;
    }
    var _S465 : bool = some_0(_S464);
    if(!_S465)
    {
        return w_0;
    }
    if(on_7)
    {
        _S464 = w_0 == u32(15);
    }
    else
    {
        _S464 = false;
    }
    var _S466 : u32 = ballot_0(_S464);
    var need_1 : u32;
    if(on_7)
    {
        need_1 = shift_1;
    }
    else
    {
        need_1 = u32(0);
    }
    var _S467 : u32 = (*d_4).raw_0;
    var has_0 : u32 = ballot_0(((((need_1 >> (u32(0)))) & (u32(1)))) != u32(0));
    var p_5 : u32 = _S467 + (((countOneBits((has_0 & (((*d_4).below_0))))) << (u32(0))));
    var _S468 : u32 = ((countOneBits(has_0)) << (u32(0)));
    var has_1 : u32 = ballot_0(((((need_1 >> (u32(1)))) & (u32(1)))) != u32(0));
    var p_6 : u32 = p_5 + (((countOneBits((has_1 & (((*d_4).below_0))))) << (u32(1))));
    var all_0 : u32 = _S468 + (((countOneBits(has_1)) << (u32(1))));
    var has_2 : u32 = ballot_0(((((need_1 >> (u32(2)))) & (u32(1)))) != u32(0));
    var p_7 : u32 = p_6 + (((countOneBits((has_2 & (((*d_4).below_0))))) << (u32(2))));
    var all_1 : u32 = all_0 + (((countOneBits(has_2)) << (u32(2))));
    var open_0 : u32 = _S466;
    var p_8 : u32 = p_7;
    var _S469 : u32 = w_0;
    var all_2 : u32 = all_1;
    loop
    {
        if(open_0 != u32(0))
        {
        }
        else
        {
            break;
        }
        var who_3 : u32 = firstbitlow_0(open_0);
        var used_0 : u32;
        var p_9 : u32;
        if(((*d_4).lane_0) == who_3)
        {
            var n_9 : u32 = firstbitlow_0(((raw_window_0(p_8)) | (u32(16777216))));
            if(n_9 < u32(24))
            {
                used_0 = n_9 + u32(1);
            }
            else
            {
                used_0 = n_9;
            }
            var _S470 : u32 = (u32(1) << (n_9));
            var _S471 : u32 = _S469 + (((_S470 | ((((raw_window_0(p_8 + used_0)) & ((_S470 - u32(1)))))))) - u32(1));
            var used_1 : u32 = used_0 + n_9;
            var p_10 : u32 = p_8 + used_1;
            used_0 = used_1;
            p_9 = p_10;
            _S469 = _S471;
        }
        else
        {
            used_0 = u32(0);
            p_9 = p_8;
        }
        var length_3 : u32 = shuffle_0(used_0, who_3);
        if(((*d_4).lane_0) > who_3)
        {
            p_8 = p_9 + length_3;
        }
        else
        {
            p_8 = p_9;
        }
        var all_3 : u32 = all_2 + length_3;
        open_0 = (open_0 & ((open_0 - u32(1))));
        all_2 = all_3;
    }
    (*d_4).raw_0 = (*d_4).raw_0 + all_2;
    if(need_1 != u32(0))
    {
        need_1 = (((_S469 << (shift_1))) | ((((raw_window_0(p_8)) & ((((u32(1) << (shift_1))) - u32(1)))))));
    }
    else
    {
        need_1 = _S469;
    }
    return need_1;
}

fn read_half_0( d_5 : ptr<function, bit_stream_0>,  v_19 : u32,  on_8 : bool,  trellis_0 : ptr<function, u32>,  context_3 : ptr<function, u32>) -> u32
{
    var _S472 : u32;
    if(on_8)
    {
        _S472 = min(v_19, u32(16777215));
    }
    else
    {
        _S472 = u32(0);
    }
    var row_5 : u32 = context_of_0(_S472);
    var _S473 : u32 = ((*trellis_0) & (u32(1)));
    var after_1 : bool;
    var here_0 : bool = read_flags_0(&((*d_5)), _S472, on_8, &(after_1));
    var _S474 : u32 = (row_5 | (((_S473 << (u32(6))))));
    (*context_3) = _S474;
    var _S475 : i32;
    if(after_1)
    {
        _S475 = i32(128);
    }
    else
    {
        _S475 = i32(0);
    }
    var got_0 : u32 = read_symbols_0(&((*d_5)), (_S474 | (u32(_S475))), here_0, false);
    var _S476 : u32 = finish_0(&((*d_5)), got_0, raw_bits_0(row_5), here_0);
    var _S477 : u32 = min(_S476, u32(16384));
    var _S478 : u32 = ((*trellis_0) >> (u32(1)));
    if(_S473 != u32(0))
    {
        _S475 = i32(18);
    }
    else
    {
        _S475 = i32(0);
    }
    var _S479 : u32 = (_S478 ^ (u32(_S475)));
    if(((_S477 & (u32(1)))) != u32(0))
    {
        _S475 = i32(4);
    }
    else
    {
        _S475 = i32(0);
    }
    (*trellis_0) = (_S479 ^ (u32(_S475)));
    if(_S477 != u32(0))
    {
        _S472 = u32(2) * _S477 - _S473;
    }
    else
    {
        _S472 = u32(0);
    }
    return _S472;
}

fn low_band_raw_bits_0( context_4 : u32) -> u32
{
    return ((max(context_4, u32(40)) - u32(37)) >> (u32(2)));
}

fn read_half_1( d_6 : ptr<function, bit_stream_0>,  v_20 : u32,  on_9 : bool,  trellis_1 : ptr<function, u32>,  context_5 : ptr<function, u32>) -> u32
{
    var _S480 : u32;
    if(on_9)
    {
        _S480 = min(v_20, u32(16777215));
    }
    else
    {
        _S480 = u32(0);
    }
    var row_6 : u32 = context_of_0(_S480);
    var after_2 : bool;
    var here_1 : bool = read_flags_0(&((*d_6)), _S480, on_9, &(after_2));
    (*context_5) = (row_6 | (u32(0)));
    var got_1 : u32 = read_symbols_0(&((*d_6)), u32(256) + row_6, here_1, true);
    var _S481 : u32 = finish_0(&((*d_6)), got_1, low_band_raw_bits_0(row_6), here_1);
    return min(_S481, u32(268435456));
}

fn narrow_mask_0() -> u32
{
    return u32(65535);
}

struct cloud_line_0
{
     first_7 : u32,
     side_0 : i32,
     fraction_0 : i32,
     blocks_0 : i32,
     sides_0 : i32,
     blockStep_0 : i32,
     sideStep_0 : i32,
     length_4 : i32,
     shift_2 : i32,
     height_0 : i32,
     change_4 : i32,
};

fn cloud_line_x24init_0( tile_5 : u32,  down_0 : bool,  line_0 : i32,  shift_3 : i32) -> cloud_line_0
{
    var rows_4 : i32 = tiles_0[tile_5].paddedRows_0 / i32(64);
    var cols_3 : i32 = tiles_0[tile_5].paddedCols_0 / i32(64);
    var _S482 : cloud_line_0;
    _S482.first_7 = tiles_0[tile_5].cloudHeight_0;
    var _S483 : i32;
    if(down_0)
    {
        _S483 = rows_4;
    }
    else
    {
        _S483 = cols_3;
    }
    _S482.blocks_0 = _S483;
    if(down_0)
    {
        _S483 = cols_3;
    }
    else
    {
        _S483 = rows_4;
    }
    _S482.sides_0 = _S483;
    if(down_0)
    {
        _S483 = cols_3;
    }
    else
    {
        _S483 = i32(1);
    }
    _S482.blockStep_0 = _S483;
    if(down_0)
    {
        _S483 = i32(1);
    }
    else
    {
        _S483 = cols_3;
    }
    _S482.sideStep_0 = _S483;
    _S482.length_4 = i32(64) * _S482.blocks_0;
    var at_8 : i32 = clamp(i32(2) * line_0 - i32(63), i32(0), i32(128) * (_S482.sides_0 - i32(1)));
    var _S484 : i32 = min((at_8 >> (u32(7))), max(_S482.sides_0 - i32(2), i32(0)));
    _S482.side_0 = _S484;
    _S482.fraction_0 = at_8 - i32(128) * _S484;
    _S482.shift_2 = shift_3;
    _S482.change_4 = i32(0);
    _S482.height_0 = i32(0);
    return _S482;
}

fn byte_array_operatorx5Bx5D_get_0( i_18 : u32) -> u32
{
    var _S485 : u32 = arrays_0[(u32(i32((i_18 & (u32(4294967292))))))/4];
    return (((_S485 >> ((u32(8) * ((i_18 & (u32(3)))))))) & (u32(255)));
}

fn cloud_line_height_of_0( this_19 : cloud_line_0,  block_0 : i32) -> i32
{
    var at_9 : u32 = this_19.first_7 + u32(block_0 * this_19.blockStep_0) + u32(this_19.side_0 * this_19.sideStep_0);
    var v_21 : i32 = (i32(128) - this_19.fraction_0) * i32(byte_array_operatorx5Bx5D_get_0(at_9));
    var _S486 : i32;
    if((this_19.sides_0) > i32(1))
    {
        _S486 = v_21 + this_19.fraction_0 * i32(byte_array_operatorx5Bx5D_get_0(at_9 + u32(this_19.sideStep_0)));
    }
    else
    {
        _S486 = v_21;
    }
    return _S486;
}

var<private> fading_0 : array<i32, i32(12)> = array<i32, i32(12)>( i32(0), i32(645), i32(2427), i32(5120), i32(8495), i32(12326), i32(16384), i32(20442), i32(24273), i32(27648), i32(30341), i32(32123) );
fn cloud_line_at_0( this_20 : ptr<function, cloud_line_0>,  p_11 : i32) -> i32
{
    var last_1 : i32 = (*this_20).height_0;
    var v_22 : i32;
    if(((p_11 & (i32(31)))) == i32(31))
    {
        var q_4 : i32 = i32(2) * p_11 - i32(63);
        var most_0 : i32 = i32(128) * ((*this_20).blocks_0 - i32(1));
        var block_1 : i32 = clamp((q_4 >> (u32(7))), i32(0), max((*this_20).blocks_0 - i32(2), i32(0)));
        var a_40 : i32 = cloud_line_height_of_0((*this_20), block_1);
        if(((*this_20).blocks_0) > i32(1))
        {
            v_22 = cloud_line_height_of_0((*this_20), block_1 + i32(1));
        }
        else
        {
            v_22 = i32(0);
        }
        var f_2 : i32 = clamp(q_4, i32(0), most_0) - i32(128) * block_1;
        (*this_20).height_0 = (i32(128) - f_2) * a_40 + f_2 * v_22;
        var _S487 : bool;
        if(q_4 > i32(0))
        {
            _S487 = q_4 < most_0;
        }
        else
        {
            _S487 = false;
        }
        if(_S487)
        {
            v_22 = i32(2) * (v_22 - a_40);
        }
        else
        {
            v_22 = i32(0);
        }
        (*this_20).change_4 = v_22;
    }
    else
    {
        (*this_20).height_0 = (*this_20).height_0 - (*this_20).change_4;
    }
    if(p_11 == ((*this_20).length_4 - i32(1)))
    {
        v_22 = i32(2) * (*this_20).height_0;
    }
    else
    {
        v_22 = (*this_20).height_0 + last_1;
    }
    var v_23 : i32 = (v_22 >> (u32(3)));
    var _S488 : i32 = min(p_11, (*this_20).length_4 - i32(1) - p_11);
    if(_S488 < i32(12))
    {
        v_22 = ((fading_0[_S488] * v_23 + i32(16384)) >> (u32(15)));
    }
    else
    {
        v_22 = v_23;
    }
    var w_1 : i32 = i32(2) * (((v_22 * (*this_20).shift_2 + i32(16384)) >> (u32(15))));
    var w2_0 : i32 = ((w_1 * w_1 + i32(16384)) >> (u32(15)));
    return w2_0 - w_1 - (((w2_0 * w_1 + i32(16384)) >> (u32(15)))) + (((w2_0 * w2_0 + i32(16384)) >> (u32(15))));
}

fn shift_row_0( tile_6 : u32,  first_8 : u32,  row_7 : i32,  shift_4 : i32,  count_3 : i32)
{
    var _S489 : i32;
    var done_0 : vec4<i32>;
    var done_1 : vec4<i32>;
    var done_2 : vec4<i32>;
    var length_5 : i32 = tiles_0[tile_6].paddedCols_0;
    var line_1 : cloud_line_0 = cloud_line_x24init_0(tile_6, false, row_7, shift_4);
    var passes_1 : cloud_passes_0 = cloud_passes_x24init_0(count_3, tiles_0[tile_6].paddedCols_0);
    var _S490 : vec4<i32> = vec4<i32>(i32(0));
    var t_2 : i32 = tiles_0[tile_6].paddedCols_0;
    var done_3 : vec4<i32> = _S490;
    loop
    {
        if(t_2 > (- count_3))
        {
        }
        else
        {
            break;
        }
        var v_24 : array<vec4<i32>, i32(4)>;
        var _S491 : bool = t_2 > i32(0);
        var _S492 : vec4<i32>;
        if(_S491)
        {
            _S492 = samples4_0[first_8 / u32(4) + u32((t_2 - i32(16)) / i32(4))];
        }
        else
        {
            _S492 = _S490;
        }
        v_24[i32(0)] = _S492;
        var _S493 : vec4<i32>;
        if(_S491)
        {
            _S493 = samples4_0[first_8 / u32(4) + u32((t_2 - i32(16)) / i32(4)) + u32(1)];
        }
        else
        {
            _S493 = _S490;
        }
        v_24[i32(1)] = _S493;
        var _S494 : vec4<i32>;
        if(_S491)
        {
            _S494 = samples4_0[first_8 / u32(4) + u32((t_2 - i32(16)) / i32(4)) + u32(2)];
        }
        else
        {
            _S494 = _S490;
        }
        v_24[i32(2)] = _S494;
        var _S495 : vec4<i32>;
        if(_S491)
        {
            _S495 = samples4_0[first_8 / u32(4) + u32((t_2 - i32(16)) / i32(4)) + u32(3)];
        }
        else
        {
            _S495 = _S490;
        }
        v_24[i32(3)] = _S495;
        var e_0 : i32 = i32(3);
        var done_4 : vec4<i32> = done_3;
        loop
        {
            if(e_0 >= i32(0))
            {
            }
            else
            {
                break;
            }
            var _S496 : vec4<i32>;
            if(e_0 == i32(3))
            {
                _S496 = v_24[i32(3)];
            }
            else
            {
                if(e_0 == i32(2))
                {
                    _S496 = v_24[i32(2)];
                }
                else
                {
                    if(e_0 == i32(1))
                    {
                        _S496 = v_24[i32(1)];
                    }
                    else
                    {
                        _S496 = v_24[i32(0)];
                    }
                }
            }
            loop
            {
                loop
                {
                    loop
                    {
                        var _S497 : i32 = t_2 - i32(4) * (i32(3) - e_0);
                        _S489 = _S497;
                        var to_0 : i32 = _S497 + count_3 - i32(1);
                        var _S498 : vec4<i32> = _S496;
                        var _S499 : bool;
                        if(_S497 > i32(0))
                        {
                            _S499 = _S497 < length_5;
                        }
                        else
                        {
                            _S499 = false;
                        }
                        var _S500 : i32;
                        if(_S499)
                        {
                            var _S501 : i32 = cloud_line_at_0(&(line_1), _S497);
                            _S500 = _S501;
                        }
                        else
                        {
                            _S500 = i32(0);
                        }
                        var r_9 : i32 = cloud_passes_next_0(&(passes_1), _S497, _S498[i32(3)], _S500);
                        var _S502 : bool;
                        if(to_0 < i32(0))
                        {
                            _S502 = true;
                        }
                        else
                        {
                            _S502 = to_0 >= length_5;
                        }
                        if(_S502)
                        {
                            done_0 = done_4;
                            break;
                        }
                        var done_5 : vec4<i32> = vec4<i32>(r_9, done_4.xyz);
                        if(((to_0 & (i32(3)))) == i32(0))
                        {
                            samples4_0[first_8 / u32(4) + u32(to_0 / i32(4))] = done_5;
                        }
                        done_0 = done_5;
                        break;
                    }
                    break;
                }
                loop
                {
                    loop
                    {
                        var p_12 : i32 = _S489 - i32(1);
                        var to_1 : i32 = p_12 + count_3 - i32(1);
                        var _S503 : vec4<i32> = _S496;
                        var _S504 : bool;
                        if(p_12 > i32(0))
                        {
                            _S504 = p_12 < length_5;
                        }
                        else
                        {
                            _S504 = false;
                        }
                        var _S505 : i32;
                        if(_S504)
                        {
                            var _S506 : i32 = cloud_line_at_0(&(line_1), p_12);
                            _S505 = _S506;
                        }
                        else
                        {
                            _S505 = i32(0);
                        }
                        var r_10 : i32 = cloud_passes_next_0(&(passes_1), p_12, _S503[i32(2)], _S505);
                        var _S507 : bool;
                        if(to_1 < i32(0))
                        {
                            _S507 = true;
                        }
                        else
                        {
                            _S507 = to_1 >= length_5;
                        }
                        if(_S507)
                        {
                            done_1 = done_0;
                            break;
                        }
                        var done_6 : vec4<i32> = vec4<i32>(r_10, done_0.xyz);
                        if(((to_1 & (i32(3)))) == i32(0))
                        {
                            samples4_0[first_8 / u32(4) + u32(to_1 / i32(4))] = done_6;
                        }
                        done_1 = done_6;
                        break;
                    }
                    break;
                }
                loop
                {
                    loop
                    {
                        var p_13 : i32 = _S489 - i32(2);
                        var to_2 : i32 = p_13 + count_3 - i32(1);
                        var _S508 : vec4<i32> = _S496;
                        var _S509 : bool;
                        if(p_13 > i32(0))
                        {
                            _S509 = p_13 < length_5;
                        }
                        else
                        {
                            _S509 = false;
                        }
                        var _S510 : i32;
                        if(_S509)
                        {
                            var _S511 : i32 = cloud_line_at_0(&(line_1), p_13);
                            _S510 = _S511;
                        }
                        else
                        {
                            _S510 = i32(0);
                        }
                        var r_11 : i32 = cloud_passes_next_0(&(passes_1), p_13, _S508[i32(1)], _S510);
                        var _S512 : bool;
                        if(to_2 < i32(0))
                        {
                            _S512 = true;
                        }
                        else
                        {
                            _S512 = to_2 >= length_5;
                        }
                        if(_S512)
                        {
                            done_2 = done_1;
                            break;
                        }
                        var done_7 : vec4<i32> = vec4<i32>(r_11, done_1.xyz);
                        if(((to_2 & (i32(3)))) == i32(0))
                        {
                            samples4_0[first_8 / u32(4) + u32(to_2 / i32(4))] = done_7;
                        }
                        done_2 = done_7;
                        break;
                    }
                    break;
                }
                loop
                {
                    loop
                    {
                        var p_14 : i32 = _S489 - i32(3);
                        var to_3 : i32 = p_14 + count_3 - i32(1);
                        var _S513 : vec4<i32> = _S496;
                        var _S514 : bool;
                        if(p_14 > i32(0))
                        {
                            _S514 = p_14 < length_5;
                        }
                        else
                        {
                            _S514 = false;
                        }
                        var _S515 : i32;
                        if(_S514)
                        {
                            var _S516 : i32 = cloud_line_at_0(&(line_1), p_14);
                            _S515 = _S516;
                        }
                        else
                        {
                            _S515 = i32(0);
                        }
                        var r_12 : i32 = cloud_passes_next_0(&(passes_1), p_14, _S513[i32(0)], _S515);
                        var _S517 : bool;
                        if(to_3 < i32(0))
                        {
                            _S517 = true;
                        }
                        else
                        {
                            _S517 = to_3 >= length_5;
                        }
                        if(_S517)
                        {
                            done_4 = done_2;
                            break;
                        }
                        var done_8 : vec4<i32> = vec4<i32>(r_12, done_2.xyz);
                        if(((to_3 & (i32(3)))) == i32(0))
                        {
                            samples4_0[first_8 / u32(4) + u32(to_3 / i32(4))] = done_8;
                        }
                        done_4 = done_8;
                        break;
                    }
                    break;
                }
                break;
            }
            e_0 = e_0 - i32(1);
        }
        t_2 = t_2 - i32(16);
        done_3 = done_4;
    }
    return;
}

fn shift_row_1( tile_7 : u32,  first_9 : u32,  row_8 : i32,  shift_5 : i32,  count_4 : i32)
{
    var _S518 : i32;
    var done_9 : vec4<i32>;
    var done_10 : vec4<i32>;
    var done_11 : vec4<i32>;
    var length_6 : i32 = tiles_0[tile_7].paddedCols_0;
    var line_2 : cloud_line_0 = cloud_line_x24init_0(tile_7, false, row_8, shift_5);
    var passes_2 : cloud_passes_1 = cloud_passes_x24init_1(count_4, tiles_0[tile_7].paddedCols_0);
    var _S519 : vec4<i32> = vec4<i32>(i32(0));
    var t_3 : i32 = tiles_0[tile_7].paddedCols_0;
    var done_12 : vec4<i32> = _S519;
    loop
    {
        if(t_3 > (- count_4))
        {
        }
        else
        {
            break;
        }
        var v_25 : array<vec4<i32>, i32(4)>;
        var _S520 : bool = t_3 > i32(0);
        var _S521 : vec4<i32>;
        if(_S520)
        {
            _S521 = samples4_0[first_9 / u32(4) + u32((t_3 - i32(16)) / i32(4))];
        }
        else
        {
            _S521 = _S519;
        }
        v_25[i32(0)] = _S521;
        var _S522 : vec4<i32>;
        if(_S520)
        {
            _S522 = samples4_0[first_9 / u32(4) + u32((t_3 - i32(16)) / i32(4)) + u32(1)];
        }
        else
        {
            _S522 = _S519;
        }
        v_25[i32(1)] = _S522;
        var _S523 : vec4<i32>;
        if(_S520)
        {
            _S523 = samples4_0[first_9 / u32(4) + u32((t_3 - i32(16)) / i32(4)) + u32(2)];
        }
        else
        {
            _S523 = _S519;
        }
        v_25[i32(2)] = _S523;
        var _S524 : vec4<i32>;
        if(_S520)
        {
            _S524 = samples4_0[first_9 / u32(4) + u32((t_3 - i32(16)) / i32(4)) + u32(3)];
        }
        else
        {
            _S524 = _S519;
        }
        v_25[i32(3)] = _S524;
        var e_1 : i32 = i32(3);
        var done_13 : vec4<i32> = done_12;
        loop
        {
            if(e_1 >= i32(0))
            {
            }
            else
            {
                break;
            }
            var _S525 : vec4<i32>;
            if(e_1 == i32(3))
            {
                _S525 = v_25[i32(3)];
            }
            else
            {
                if(e_1 == i32(2))
                {
                    _S525 = v_25[i32(2)];
                }
                else
                {
                    if(e_1 == i32(1))
                    {
                        _S525 = v_25[i32(1)];
                    }
                    else
                    {
                        _S525 = v_25[i32(0)];
                    }
                }
            }
            loop
            {
                loop
                {
                    loop
                    {
                        var _S526 : i32 = t_3 - i32(4) * (i32(3) - e_1);
                        _S518 = _S526;
                        var to_4 : i32 = _S526 + count_4 - i32(1);
                        var _S527 : vec4<i32> = _S525;
                        var _S528 : bool;
                        if(_S526 > i32(0))
                        {
                            _S528 = _S526 < length_6;
                        }
                        else
                        {
                            _S528 = false;
                        }
                        var _S529 : i32;
                        if(_S528)
                        {
                            var _S530 : i32 = cloud_line_at_0(&(line_2), _S526);
                            _S529 = _S530;
                        }
                        else
                        {
                            _S529 = i32(0);
                        }
                        var r_13 : i32 = cloud_passes_next_1(&(passes_2), _S526, _S527[i32(3)], _S529);
                        var _S531 : bool;
                        if(to_4 < i32(0))
                        {
                            _S531 = true;
                        }
                        else
                        {
                            _S531 = to_4 >= length_6;
                        }
                        if(_S531)
                        {
                            done_9 = done_13;
                            break;
                        }
                        var done_14 : vec4<i32> = vec4<i32>(r_13, done_13.xyz);
                        if(((to_4 & (i32(3)))) == i32(0))
                        {
                            samples4_0[first_9 / u32(4) + u32(to_4 / i32(4))] = done_14;
                        }
                        done_9 = done_14;
                        break;
                    }
                    break;
                }
                loop
                {
                    loop
                    {
                        var p_15 : i32 = _S518 - i32(1);
                        var to_5 : i32 = p_15 + count_4 - i32(1);
                        var _S532 : vec4<i32> = _S525;
                        var _S533 : bool;
                        if(p_15 > i32(0))
                        {
                            _S533 = p_15 < length_6;
                        }
                        else
                        {
                            _S533 = false;
                        }
                        var _S534 : i32;
                        if(_S533)
                        {
                            var _S535 : i32 = cloud_line_at_0(&(line_2), p_15);
                            _S534 = _S535;
                        }
                        else
                        {
                            _S534 = i32(0);
                        }
                        var r_14 : i32 = cloud_passes_next_1(&(passes_2), p_15, _S532[i32(2)], _S534);
                        var _S536 : bool;
                        if(to_5 < i32(0))
                        {
                            _S536 = true;
                        }
                        else
                        {
                            _S536 = to_5 >= length_6;
                        }
                        if(_S536)
                        {
                            done_10 = done_9;
                            break;
                        }
                        var done_15 : vec4<i32> = vec4<i32>(r_14, done_9.xyz);
                        if(((to_5 & (i32(3)))) == i32(0))
                        {
                            samples4_0[first_9 / u32(4) + u32(to_5 / i32(4))] = done_15;
                        }
                        done_10 = done_15;
                        break;
                    }
                    break;
                }
                loop
                {
                    loop
                    {
                        var p_16 : i32 = _S518 - i32(2);
                        var to_6 : i32 = p_16 + count_4 - i32(1);
                        var _S537 : vec4<i32> = _S525;
                        var _S538 : bool;
                        if(p_16 > i32(0))
                        {
                            _S538 = p_16 < length_6;
                        }
                        else
                        {
                            _S538 = false;
                        }
                        var _S539 : i32;
                        if(_S538)
                        {
                            var _S540 : i32 = cloud_line_at_0(&(line_2), p_16);
                            _S539 = _S540;
                        }
                        else
                        {
                            _S539 = i32(0);
                        }
                        var r_15 : i32 = cloud_passes_next_1(&(passes_2), p_16, _S537[i32(1)], _S539);
                        var _S541 : bool;
                        if(to_6 < i32(0))
                        {
                            _S541 = true;
                        }
                        else
                        {
                            _S541 = to_6 >= length_6;
                        }
                        if(_S541)
                        {
                            done_11 = done_10;
                            break;
                        }
                        var done_16 : vec4<i32> = vec4<i32>(r_15, done_10.xyz);
                        if(((to_6 & (i32(3)))) == i32(0))
                        {
                            samples4_0[first_9 / u32(4) + u32(to_6 / i32(4))] = done_16;
                        }
                        done_11 = done_16;
                        break;
                    }
                    break;
                }
                loop
                {
                    loop
                    {
                        var p_17 : i32 = _S518 - i32(3);
                        var to_7 : i32 = p_17 + count_4 - i32(1);
                        var _S542 : vec4<i32> = _S525;
                        var _S543 : bool;
                        if(p_17 > i32(0))
                        {
                            _S543 = p_17 < length_6;
                        }
                        else
                        {
                            _S543 = false;
                        }
                        var _S544 : i32;
                        if(_S543)
                        {
                            var _S545 : i32 = cloud_line_at_0(&(line_2), p_17);
                            _S544 = _S545;
                        }
                        else
                        {
                            _S544 = i32(0);
                        }
                        var r_16 : i32 = cloud_passes_next_1(&(passes_2), p_17, _S542[i32(0)], _S544);
                        var _S546 : bool;
                        if(to_7 < i32(0))
                        {
                            _S546 = true;
                        }
                        else
                        {
                            _S546 = to_7 >= length_6;
                        }
                        if(_S546)
                        {
                            done_13 = done_11;
                            break;
                        }
                        var done_17 : vec4<i32> = vec4<i32>(r_16, done_11.xyz);
                        if(((to_7 & (i32(3)))) == i32(0))
                        {
                            samples4_0[first_9 / u32(4) + u32(to_7 / i32(4))] = done_17;
                        }
                        done_13 = done_17;
                        break;
                    }
                    break;
                }
                break;
            }
            e_1 = e_1 - i32(1);
        }
        t_3 = t_3 - i32(16);
        done_12 = done_13;
    }
    return;
}

fn shift_column_0( tile_8 : u32,  first_10 : u32,  stride_1 : i32,  column_3 : i32,  shift_6 : i32,  count_5 : i32)
{
    var length_7 : i32 = tiles_0[tile_8].paddedRows_0;
    var line_3 : cloud_line_0 = cloud_line_x24init_0(tile_8, true, column_3, shift_6);
    var passes_3 : cloud_passes_0 = cloud_passes_x24init_0(count_5, tiles_0[tile_8].paddedRows_0);
    var t_4 : i32 = tiles_0[tile_8].paddedRows_0;
    loop
    {
        if(t_4 > (- count_5))
        {
        }
        else
        {
            break;
        }
        var v_26 : array<i32, i32(8)>;
        var _S547 : bool = t_4 > i32(0);
        var _S548 : i32;
        if(_S547)
        {
            _S548 = samples_0[first_10 + u32((t_4 - i32(1)) * stride_1)];
        }
        else
        {
            _S548 = i32(0);
        }
        v_26[i32(0)] = _S548;
        var _S549 : i32 = t_4 - i32(1);
        var _S550 : bool = _S549 > i32(0);
        var _S551 : i32;
        if(_S550)
        {
            _S551 = samples_0[first_10 + u32((_S549 - i32(1)) * stride_1)];
        }
        else
        {
            _S551 = i32(0);
        }
        v_26[i32(1)] = _S551;
        var _S552 : i32 = t_4 - i32(2);
        var _S553 : bool = _S552 > i32(0);
        var _S554 : i32;
        if(_S553)
        {
            _S554 = samples_0[first_10 + u32((_S552 - i32(1)) * stride_1)];
        }
        else
        {
            _S554 = i32(0);
        }
        v_26[i32(2)] = _S554;
        var _S555 : i32 = t_4 - i32(3);
        var _S556 : bool = _S555 > i32(0);
        var _S557 : i32;
        if(_S556)
        {
            _S557 = samples_0[first_10 + u32((_S555 - i32(1)) * stride_1)];
        }
        else
        {
            _S557 = i32(0);
        }
        v_26[i32(3)] = _S557;
        var _S558 : i32 = t_4 - i32(4);
        var _S559 : bool = _S558 > i32(0);
        var _S560 : i32;
        if(_S559)
        {
            _S560 = samples_0[first_10 + u32((_S558 - i32(1)) * stride_1)];
        }
        else
        {
            _S560 = i32(0);
        }
        v_26[i32(4)] = _S560;
        var _S561 : i32 = t_4 - i32(5);
        var _S562 : bool = _S561 > i32(0);
        var _S563 : i32;
        if(_S562)
        {
            _S563 = samples_0[first_10 + u32((_S561 - i32(1)) * stride_1)];
        }
        else
        {
            _S563 = i32(0);
        }
        v_26[i32(5)] = _S563;
        var _S564 : i32 = t_4 - i32(6);
        var _S565 : bool = _S564 > i32(0);
        var _S566 : i32;
        if(_S565)
        {
            _S566 = samples_0[first_10 + u32((_S564 - i32(1)) * stride_1)];
        }
        else
        {
            _S566 = i32(0);
        }
        v_26[i32(6)] = _S566;
        var _S567 : i32 = t_4 - i32(7);
        var _S568 : bool = _S567 > i32(0);
        var _S569 : i32;
        if(_S568)
        {
            _S569 = samples_0[first_10 + u32((_S567 - i32(1)) * stride_1)];
        }
        else
        {
            _S569 = i32(0);
        }
        v_26[i32(7)] = _S569;
        var to_8 : i32 = t_4 + count_5 - i32(1);
        var _S570 : i32 = v_26[i32(0)];
        var _S571 : bool;
        if(_S547)
        {
            _S571 = t_4 < length_7;
        }
        else
        {
            _S571 = false;
        }
        var _S572 : i32;
        if(_S571)
        {
            var _S573 : i32 = cloud_line_at_0(&(line_3), t_4);
            _S572 = _S573;
        }
        else
        {
            _S572 = i32(0);
        }
        var r_17 : i32 = cloud_passes_next_0(&(passes_3), t_4, _S570, _S572);
        var _S574 : bool;
        if(to_8 >= i32(0))
        {
            _S574 = to_8 < length_7;
        }
        else
        {
            _S574 = false;
        }
        if(_S574)
        {
            samples_0[first_10 + u32(to_8 * stride_1)] = r_17;
        }
        var to_9 : i32 = _S549 + count_5 - i32(1);
        var _S575 : i32 = v_26[i32(1)];
        var _S576 : bool;
        if(_S550)
        {
            _S576 = _S549 < length_7;
        }
        else
        {
            _S576 = false;
        }
        var _S577 : i32;
        if(_S576)
        {
            var _S578 : i32 = cloud_line_at_0(&(line_3), _S549);
            _S577 = _S578;
        }
        else
        {
            _S577 = i32(0);
        }
        var r_18 : i32 = cloud_passes_next_0(&(passes_3), _S549, _S575, _S577);
        var _S579 : bool;
        if(to_9 >= i32(0))
        {
            _S579 = to_9 < length_7;
        }
        else
        {
            _S579 = false;
        }
        if(_S579)
        {
            samples_0[first_10 + u32(to_9 * stride_1)] = r_18;
        }
        var to_10 : i32 = _S552 + count_5 - i32(1);
        var _S580 : i32 = v_26[i32(2)];
        var _S581 : bool;
        if(_S553)
        {
            _S581 = _S552 < length_7;
        }
        else
        {
            _S581 = false;
        }
        var _S582 : i32;
        if(_S581)
        {
            var _S583 : i32 = cloud_line_at_0(&(line_3), _S552);
            _S582 = _S583;
        }
        else
        {
            _S582 = i32(0);
        }
        var r_19 : i32 = cloud_passes_next_0(&(passes_3), _S552, _S580, _S582);
        var _S584 : bool;
        if(to_10 >= i32(0))
        {
            _S584 = to_10 < length_7;
        }
        else
        {
            _S584 = false;
        }
        if(_S584)
        {
            samples_0[first_10 + u32(to_10 * stride_1)] = r_19;
        }
        var to_11 : i32 = _S555 + count_5 - i32(1);
        var _S585 : i32 = v_26[i32(3)];
        var _S586 : bool;
        if(_S556)
        {
            _S586 = _S555 < length_7;
        }
        else
        {
            _S586 = false;
        }
        var _S587 : i32;
        if(_S586)
        {
            var _S588 : i32 = cloud_line_at_0(&(line_3), _S555);
            _S587 = _S588;
        }
        else
        {
            _S587 = i32(0);
        }
        var r_20 : i32 = cloud_passes_next_0(&(passes_3), _S555, _S585, _S587);
        var _S589 : bool;
        if(to_11 >= i32(0))
        {
            _S589 = to_11 < length_7;
        }
        else
        {
            _S589 = false;
        }
        if(_S589)
        {
            samples_0[first_10 + u32(to_11 * stride_1)] = r_20;
        }
        var to_12 : i32 = _S558 + count_5 - i32(1);
        var _S590 : i32 = v_26[i32(4)];
        var _S591 : bool;
        if(_S559)
        {
            _S591 = _S558 < length_7;
        }
        else
        {
            _S591 = false;
        }
        var _S592 : i32;
        if(_S591)
        {
            var _S593 : i32 = cloud_line_at_0(&(line_3), _S558);
            _S592 = _S593;
        }
        else
        {
            _S592 = i32(0);
        }
        var r_21 : i32 = cloud_passes_next_0(&(passes_3), _S558, _S590, _S592);
        var _S594 : bool;
        if(to_12 >= i32(0))
        {
            _S594 = to_12 < length_7;
        }
        else
        {
            _S594 = false;
        }
        if(_S594)
        {
            samples_0[first_10 + u32(to_12 * stride_1)] = r_21;
        }
        var to_13 : i32 = _S561 + count_5 - i32(1);
        var _S595 : i32 = v_26[i32(5)];
        var _S596 : bool;
        if(_S562)
        {
            _S596 = _S561 < length_7;
        }
        else
        {
            _S596 = false;
        }
        var _S597 : i32;
        if(_S596)
        {
            var _S598 : i32 = cloud_line_at_0(&(line_3), _S561);
            _S597 = _S598;
        }
        else
        {
            _S597 = i32(0);
        }
        var r_22 : i32 = cloud_passes_next_0(&(passes_3), _S561, _S595, _S597);
        var _S599 : bool;
        if(to_13 >= i32(0))
        {
            _S599 = to_13 < length_7;
        }
        else
        {
            _S599 = false;
        }
        if(_S599)
        {
            samples_0[first_10 + u32(to_13 * stride_1)] = r_22;
        }
        var to_14 : i32 = _S564 + count_5 - i32(1);
        var _S600 : i32 = v_26[i32(6)];
        var _S601 : bool;
        if(_S565)
        {
            _S601 = _S564 < length_7;
        }
        else
        {
            _S601 = false;
        }
        var _S602 : i32;
        if(_S601)
        {
            var _S603 : i32 = cloud_line_at_0(&(line_3), _S564);
            _S602 = _S603;
        }
        else
        {
            _S602 = i32(0);
        }
        var r_23 : i32 = cloud_passes_next_0(&(passes_3), _S564, _S600, _S602);
        var _S604 : bool;
        if(to_14 >= i32(0))
        {
            _S604 = to_14 < length_7;
        }
        else
        {
            _S604 = false;
        }
        if(_S604)
        {
            samples_0[first_10 + u32(to_14 * stride_1)] = r_23;
        }
        var to_15 : i32 = _S567 + count_5 - i32(1);
        var _S605 : i32 = v_26[i32(7)];
        var _S606 : bool;
        if(_S568)
        {
            _S606 = _S567 < length_7;
        }
        else
        {
            _S606 = false;
        }
        var _S607 : i32;
        if(_S606)
        {
            var _S608 : i32 = cloud_line_at_0(&(line_3), _S567);
            _S607 = _S608;
        }
        else
        {
            _S607 = i32(0);
        }
        var r_24 : i32 = cloud_passes_next_0(&(passes_3), _S567, _S605, _S607);
        var _S609 : bool;
        if(to_15 >= i32(0))
        {
            _S609 = to_15 < length_7;
        }
        else
        {
            _S609 = false;
        }
        if(_S609)
        {
            samples_0[first_10 + u32(to_15 * stride_1)] = r_24;
        }
        t_4 = t_4 - i32(8);
    }
    return;
}

fn shift_column_1( tile_9 : u32,  first_11 : u32,  stride_2 : i32,  column_4 : i32,  shift_7 : i32,  count_6 : i32)
{
    var length_8 : i32 = tiles_0[tile_9].paddedRows_0;
    var line_4 : cloud_line_0 = cloud_line_x24init_0(tile_9, true, column_4, shift_7);
    var passes_4 : cloud_passes_1 = cloud_passes_x24init_1(count_6, tiles_0[tile_9].paddedRows_0);
    var t_5 : i32 = tiles_0[tile_9].paddedRows_0;
    loop
    {
        if(t_5 > (- count_6))
        {
        }
        else
        {
            break;
        }
        var v_27 : array<i32, i32(8)>;
        var _S610 : bool = t_5 > i32(0);
        var _S611 : i32;
        if(_S610)
        {
            _S611 = samples_0[first_11 + u32((t_5 - i32(1)) * stride_2)];
        }
        else
        {
            _S611 = i32(0);
        }
        v_27[i32(0)] = _S611;
        var _S612 : i32 = t_5 - i32(1);
        var _S613 : bool = _S612 > i32(0);
        var _S614 : i32;
        if(_S613)
        {
            _S614 = samples_0[first_11 + u32((_S612 - i32(1)) * stride_2)];
        }
        else
        {
            _S614 = i32(0);
        }
        v_27[i32(1)] = _S614;
        var _S615 : i32 = t_5 - i32(2);
        var _S616 : bool = _S615 > i32(0);
        var _S617 : i32;
        if(_S616)
        {
            _S617 = samples_0[first_11 + u32((_S615 - i32(1)) * stride_2)];
        }
        else
        {
            _S617 = i32(0);
        }
        v_27[i32(2)] = _S617;
        var _S618 : i32 = t_5 - i32(3);
        var _S619 : bool = _S618 > i32(0);
        var _S620 : i32;
        if(_S619)
        {
            _S620 = samples_0[first_11 + u32((_S618 - i32(1)) * stride_2)];
        }
        else
        {
            _S620 = i32(0);
        }
        v_27[i32(3)] = _S620;
        var _S621 : i32 = t_5 - i32(4);
        var _S622 : bool = _S621 > i32(0);
        var _S623 : i32;
        if(_S622)
        {
            _S623 = samples_0[first_11 + u32((_S621 - i32(1)) * stride_2)];
        }
        else
        {
            _S623 = i32(0);
        }
        v_27[i32(4)] = _S623;
        var _S624 : i32 = t_5 - i32(5);
        var _S625 : bool = _S624 > i32(0);
        var _S626 : i32;
        if(_S625)
        {
            _S626 = samples_0[first_11 + u32((_S624 - i32(1)) * stride_2)];
        }
        else
        {
            _S626 = i32(0);
        }
        v_27[i32(5)] = _S626;
        var _S627 : i32 = t_5 - i32(6);
        var _S628 : bool = _S627 > i32(0);
        var _S629 : i32;
        if(_S628)
        {
            _S629 = samples_0[first_11 + u32((_S627 - i32(1)) * stride_2)];
        }
        else
        {
            _S629 = i32(0);
        }
        v_27[i32(6)] = _S629;
        var _S630 : i32 = t_5 - i32(7);
        var _S631 : bool = _S630 > i32(0);
        var _S632 : i32;
        if(_S631)
        {
            _S632 = samples_0[first_11 + u32((_S630 - i32(1)) * stride_2)];
        }
        else
        {
            _S632 = i32(0);
        }
        v_27[i32(7)] = _S632;
        var to_16 : i32 = t_5 + count_6 - i32(1);
        var _S633 : i32 = v_27[i32(0)];
        var _S634 : bool;
        if(_S610)
        {
            _S634 = t_5 < length_8;
        }
        else
        {
            _S634 = false;
        }
        var _S635 : i32;
        if(_S634)
        {
            var _S636 : i32 = cloud_line_at_0(&(line_4), t_5);
            _S635 = _S636;
        }
        else
        {
            _S635 = i32(0);
        }
        var r_25 : i32 = cloud_passes_next_1(&(passes_4), t_5, _S633, _S635);
        var _S637 : bool;
        if(to_16 >= i32(0))
        {
            _S637 = to_16 < length_8;
        }
        else
        {
            _S637 = false;
        }
        if(_S637)
        {
            samples_0[first_11 + u32(to_16 * stride_2)] = r_25;
        }
        var to_17 : i32 = _S612 + count_6 - i32(1);
        var _S638 : i32 = v_27[i32(1)];
        var _S639 : bool;
        if(_S613)
        {
            _S639 = _S612 < length_8;
        }
        else
        {
            _S639 = false;
        }
        var _S640 : i32;
        if(_S639)
        {
            var _S641 : i32 = cloud_line_at_0(&(line_4), _S612);
            _S640 = _S641;
        }
        else
        {
            _S640 = i32(0);
        }
        var r_26 : i32 = cloud_passes_next_1(&(passes_4), _S612, _S638, _S640);
        var _S642 : bool;
        if(to_17 >= i32(0))
        {
            _S642 = to_17 < length_8;
        }
        else
        {
            _S642 = false;
        }
        if(_S642)
        {
            samples_0[first_11 + u32(to_17 * stride_2)] = r_26;
        }
        var to_18 : i32 = _S615 + count_6 - i32(1);
        var _S643 : i32 = v_27[i32(2)];
        var _S644 : bool;
        if(_S616)
        {
            _S644 = _S615 < length_8;
        }
        else
        {
            _S644 = false;
        }
        var _S645 : i32;
        if(_S644)
        {
            var _S646 : i32 = cloud_line_at_0(&(line_4), _S615);
            _S645 = _S646;
        }
        else
        {
            _S645 = i32(0);
        }
        var r_27 : i32 = cloud_passes_next_1(&(passes_4), _S615, _S643, _S645);
        var _S647 : bool;
        if(to_18 >= i32(0))
        {
            _S647 = to_18 < length_8;
        }
        else
        {
            _S647 = false;
        }
        if(_S647)
        {
            samples_0[first_11 + u32(to_18 * stride_2)] = r_27;
        }
        var to_19 : i32 = _S618 + count_6 - i32(1);
        var _S648 : i32 = v_27[i32(3)];
        var _S649 : bool;
        if(_S619)
        {
            _S649 = _S618 < length_8;
        }
        else
        {
            _S649 = false;
        }
        var _S650 : i32;
        if(_S649)
        {
            var _S651 : i32 = cloud_line_at_0(&(line_4), _S618);
            _S650 = _S651;
        }
        else
        {
            _S650 = i32(0);
        }
        var r_28 : i32 = cloud_passes_next_1(&(passes_4), _S618, _S648, _S650);
        var _S652 : bool;
        if(to_19 >= i32(0))
        {
            _S652 = to_19 < length_8;
        }
        else
        {
            _S652 = false;
        }
        if(_S652)
        {
            samples_0[first_11 + u32(to_19 * stride_2)] = r_28;
        }
        var to_20 : i32 = _S621 + count_6 - i32(1);
        var _S653 : i32 = v_27[i32(4)];
        var _S654 : bool;
        if(_S622)
        {
            _S654 = _S621 < length_8;
        }
        else
        {
            _S654 = false;
        }
        var _S655 : i32;
        if(_S654)
        {
            var _S656 : i32 = cloud_line_at_0(&(line_4), _S621);
            _S655 = _S656;
        }
        else
        {
            _S655 = i32(0);
        }
        var r_29 : i32 = cloud_passes_next_1(&(passes_4), _S621, _S653, _S655);
        var _S657 : bool;
        if(to_20 >= i32(0))
        {
            _S657 = to_20 < length_8;
        }
        else
        {
            _S657 = false;
        }
        if(_S657)
        {
            samples_0[first_11 + u32(to_20 * stride_2)] = r_29;
        }
        var to_21 : i32 = _S624 + count_6 - i32(1);
        var _S658 : i32 = v_27[i32(5)];
        var _S659 : bool;
        if(_S625)
        {
            _S659 = _S624 < length_8;
        }
        else
        {
            _S659 = false;
        }
        var _S660 : i32;
        if(_S659)
        {
            var _S661 : i32 = cloud_line_at_0(&(line_4), _S624);
            _S660 = _S661;
        }
        else
        {
            _S660 = i32(0);
        }
        var r_30 : i32 = cloud_passes_next_1(&(passes_4), _S624, _S658, _S660);
        var _S662 : bool;
        if(to_21 >= i32(0))
        {
            _S662 = to_21 < length_8;
        }
        else
        {
            _S662 = false;
        }
        if(_S662)
        {
            samples_0[first_11 + u32(to_21 * stride_2)] = r_30;
        }
        var to_22 : i32 = _S627 + count_6 - i32(1);
        var _S663 : i32 = v_27[i32(6)];
        var _S664 : bool;
        if(_S628)
        {
            _S664 = _S627 < length_8;
        }
        else
        {
            _S664 = false;
        }
        var _S665 : i32;
        if(_S664)
        {
            var _S666 : i32 = cloud_line_at_0(&(line_4), _S627);
            _S665 = _S666;
        }
        else
        {
            _S665 = i32(0);
        }
        var r_31 : i32 = cloud_passes_next_1(&(passes_4), _S627, _S663, _S665);
        var _S667 : bool;
        if(to_22 >= i32(0))
        {
            _S667 = to_22 < length_8;
        }
        else
        {
            _S667 = false;
        }
        if(_S667)
        {
            samples_0[first_11 + u32(to_22 * stride_2)] = r_31;
        }
        var to_23 : i32 = _S630 + count_6 - i32(1);
        var _S668 : i32 = v_27[i32(7)];
        var _S669 : bool;
        if(_S631)
        {
            _S669 = _S630 < length_8;
        }
        else
        {
            _S669 = false;
        }
        var _S670 : i32;
        if(_S669)
        {
            var _S671 : i32 = cloud_line_at_0(&(line_4), _S630);
            _S670 = _S671;
        }
        else
        {
            _S670 = i32(0);
        }
        var r_32 : i32 = cloud_passes_next_1(&(passes_4), _S630, _S668, _S670);
        var _S672 : bool;
        if(to_23 >= i32(0))
        {
            _S672 = to_23 < length_8;
        }
        else
        {
            _S672 = false;
        }
        if(_S672)
        {
            samples_0[first_11 + u32(to_23 * stride_2)] = r_32;
        }
        t_5 = t_5 - i32(8);
    }
    return;
}

fn RWNarrow_operatorx5Bx5D_get_0( _S673 : u32) -> u32
{
    var a_41 : u32 = _S673 * u32(2);
    var _S674 : u32 = atomicLoad(&(reduced_word_0[(a_41 >> (u32(2)))]));
    return (((_S674 >> ((((a_41 & (u32(3)))) * u32(8))))) & ((narrow_mask_0())));
}

fn array_of_operatorx5Bx5D_get_1( i_19 : u32) -> vec4<u32>
{
    var _S675 : u32 = i_19 * u32(16);
    var _S676 : u32 = arrays_0[(_S675)/4];
    var _S677 : u32 = arrays_0[(_S675 + u32(4))/4];
    var _S678 : u32 = arrays_0[(_S675 + u32(8))/4];
    var _S679 : u32 = arrays_0[(_S675 + u32(12))/4];
    return vec4<u32>(_S676, _S677, _S678, _S679);
}

fn rounded_0( v_28 : i32,  n_10 : i32) -> i32
{
    var _S680 : i32;
    if(n_10 > i32(0))
    {
        _S680 = ((v_28 + ((i32(1) << (u32(n_10 - i32(1)))))) >> (u32(n_10)));
    }
    else
    {
        _S680 = (v_28 << (u32(- n_10)));
    }
    return _S680;
}

fn to_pixel_0( v_29 : i32,  pixelShift_1 : i32,  minPixel_1 : i32,  maxPixel_1 : i32) -> u32
{
    return u32(clamp(rounded_0(v_29, pixelShift_1), minPixel_1, maxPixel_1));
}

fn store_pixel_0( tile_10 : u32,  band_0 : u32,  y_13 : i32,  x_12 : i32,  v_30 : u32)
{
    var cols_4 : i32 = tiles_0[tile_10].tensorCols_0;
    var top_1 : i32 = tiles_0[tile_10].top_0 + y_13 * tiles_0[tile_10].repeat_0;
    var left_6 : i32 = tiles_0[tile_10].left_0 + x_12 * tiles_0[tile_10].repeat_0;
    var _S681 : i32 = min(top_1 + tiles_0[tile_10].repeat_0, tiles_0[tile_10].tensorRows_0);
    var _S682 : i32 = min(left_6 + tiles_0[tile_10].repeat_0, tiles_0[tile_10].tensorCols_0);
    var row_9 : i32 = max(top_1, i32(0));
    loop
    {
        if(row_9 < _S681)
        {
        }
        else
        {
            break;
        }
        var col_2 : i32 = max(left_6, i32(0));
        loop
        {
            if(col_2 < _S682)
            {
            }
            else
            {
                break;
            }
            var a_42 : u32 = (tiles_0[tile_10].plane_0[band_0] + u32(row_9) * u32(cols_4) + u32(col_2)) * u32(2);
            var shift_8 : u32 = ((a_42 & (u32(3)))) * u32(8);
            var mask_0 : u32 = narrow_mask_0();
            var _S683 : u32 = (a_42 >> (u32(2)));
            var _S684 : u32 = atomicAnd(&(output_word_0[_S683]), ~((mask_0 << (shift_8))));
            var _S685 : u32 = atomicOr(&(output_word_0[_S683]), (((v_30 & (mask_0))) << (shift_8)));
            col_2 = col_2 + i32(1);
        }
        row_9 = row_9 + i32(1);
    }
    return;
}

fn mix_part_0( tile_11 : u32,  first_12 : u32,  i_20 : u32)
{
    var _S686 : i32 = tiles_0[tile_11].components_0;
    var _S687 : i32 = tiles_0[tile_11].bands_0;
    var rows_5 : i32 = tiles_0[tile_11].rows_0;
    var cols_5 : i32 = tiles_0[tile_11].cols_0;
    var paddedCols_1 : i32 = tiles_0[tile_11].paddedCols_0;
    var area_3 : u32 = u32(tiles_0[tile_11].paddedRows_0 * tiles_0[tile_11].paddedCols_0);
    var _S688 : u32 = tiles_0[tile_11].depthStart_0[i32(0)];
    var _S689 : i32 = tiles_0[tile_11].pixelShift_0;
    var _S690 : i32 = tiles_0[tile_11].minPixel_0;
    var _S691 : i32 = tiles_0[tile_11].maxPixel_0;
    var _S692 : bool = (tiles_0[tile_11].aligned_0) != i32(0);
    var _S693 : u32 = min(first_12 + u32(4096), area_3);
    var window_1 : i32 = i32(tiles_0[tile_11].window_0);
    var _S694 : i32 = (window_1 | (i32(1)));
    var reducedCols_0 : i32 = tiles_0[tile_11].cols_0 + _S694 - i32(1);
    var _S695 : u32 = u32((tiles_0[tile_11].rows_0 + _S694 - i32(1)) * reducedCols_0);
    var mean_1 : array<i32, i32(8)>;
    var from_4 : array<u32, i32(8)>;
    var n_11 : u32;
    if((((((tiles_0[tile_11].filtered_0[i32(0)]) >> (u32(0)))) & (u32(1)))) != u32(0))
    {
        n_11 = tiles_0[tile_11].coefs_0;
    }
    else
    {
        n_11 = _S688;
    }
    from_4[u32(0)] = n_11;
    mean_1[u32(0)] = tiles_0[tile_11].mean_0[u32(0)];
    if((((((tiles_0[tile_11].filtered_0[i32(0)]) >> (u32(1)))) & (u32(1)))) != u32(0))
    {
        n_11 = tiles_0[tile_11].coefs_0;
    }
    else
    {
        n_11 = _S688;
    }
    from_4[u32(1)] = area_3 + n_11;
    mean_1[u32(1)] = tiles_0[tile_11].mean_0[u32(1)];
    var _S696 : u32 = u32(2) * area_3;
    if((((((tiles_0[tile_11].filtered_0[i32(0)]) >> (u32(2)))) & (u32(1)))) != u32(0))
    {
        n_11 = tiles_0[tile_11].coefs_0;
    }
    else
    {
        n_11 = _S688;
    }
    from_4[u32(2)] = _S696 + n_11;
    mean_1[u32(2)] = tiles_0[tile_11].mean_0[u32(2)];
    var _S697 : u32 = u32(3) * area_3;
    if((((((tiles_0[tile_11].filtered_0[i32(0)]) >> (u32(3)))) & (u32(1)))) != u32(0))
    {
        n_11 = tiles_0[tile_11].coefs_0;
    }
    else
    {
        n_11 = _S688;
    }
    from_4[u32(3)] = _S697 + n_11;
    mean_1[u32(3)] = tiles_0[tile_11].mean_0[u32(3)];
    var _S698 : u32 = u32(4) * area_3;
    if((((((tiles_0[tile_11].filtered_0[i32(0)]) >> (u32(4)))) & (u32(1)))) != u32(0))
    {
        n_11 = tiles_0[tile_11].coefs_0;
    }
    else
    {
        n_11 = _S688;
    }
    from_4[u32(4)] = _S698 + n_11;
    mean_1[u32(4)] = tiles_0[tile_11].mean_0[u32(4)];
    var _S699 : u32 = u32(5) * area_3;
    if((((((tiles_0[tile_11].filtered_0[i32(0)]) >> (u32(5)))) & (u32(1)))) != u32(0))
    {
        n_11 = tiles_0[tile_11].coefs_0;
    }
    else
    {
        n_11 = _S688;
    }
    from_4[u32(5)] = _S699 + n_11;
    mean_1[u32(5)] = tiles_0[tile_11].mean_0[u32(5)];
    var _S700 : u32 = u32(6) * area_3;
    if((((((tiles_0[tile_11].filtered_0[i32(0)]) >> (u32(6)))) & (u32(1)))) != u32(0))
    {
        n_11 = tiles_0[tile_11].coefs_0;
    }
    else
    {
        n_11 = _S688;
    }
    from_4[u32(6)] = _S700 + n_11;
    mean_1[u32(6)] = tiles_0[tile_11].mean_0[u32(6)];
    var _S701 : u32 = u32(7) * area_3;
    if((((((tiles_0[tile_11].filtered_0[i32(0)]) >> (u32(7)))) & (u32(1)))) != u32(0))
    {
        n_11 = tiles_0[tile_11].coefs_0;
    }
    else
    {
        n_11 = _S688;
    }
    from_4[u32(7)] = _S701 + n_11;
    mean_1[u32(7)] = tiles_0[tile_11].mean_0[u32(7)];
    n_11 = first_12 + i_20;
    loop
    {
        if(n_11 < _S693)
        {
        }
        else
        {
            break;
        }
        var _S702 : u32 = u32(paddedCols_1);
        var _S703 : u32 = n_11 / _S702;
        var y_14 : i32 = i32(_S703);
        var _S704 : u32 = n_11 % _S702;
        var x_13 : i32 = i32(_S704);
        var _S705 : bool;
        if(!_S692)
        {
            if(y_14 >= rows_5)
            {
                _S705 = true;
            }
            else
            {
                _S705 = x_13 >= cols_5;
            }
        }
        else
        {
            _S705 = false;
        }
        if(_S705)
        {
            n_11 = n_11 + u32(256);
            continue;
        }
        var component_0 : array<i32, i32(8)>;
        var mixed_5 : array<i32, i32(8)>;
        var _S706 : u32 = u32(_S686);
        var _S707 : i32;
        if(u32(0) < _S706)
        {
            _S707 = samples_0[from_4[u32(0)] + n_11];
        }
        else
        {
            _S707 = i32(0);
        }
        component_0[u32(0)] = _S707;
        var _S708 : i32;
        if(u32(1) < _S706)
        {
            _S708 = samples_0[from_4[u32(1)] + n_11];
        }
        else
        {
            _S708 = i32(0);
        }
        component_0[u32(1)] = _S708;
        var _S709 : i32;
        if(u32(2) < _S706)
        {
            _S709 = samples_0[from_4[u32(2)] + n_11];
        }
        else
        {
            _S709 = i32(0);
        }
        component_0[u32(2)] = _S709;
        var _S710 : i32;
        if(u32(3) < _S706)
        {
            _S710 = samples_0[from_4[u32(3)] + n_11];
        }
        else
        {
            _S710 = i32(0);
        }
        component_0[u32(3)] = _S710;
        var _S711 : i32;
        if(u32(4) < _S706)
        {
            _S711 = samples_0[from_4[u32(4)] + n_11];
        }
        else
        {
            _S711 = i32(0);
        }
        component_0[u32(4)] = _S711;
        var _S712 : i32;
        if(u32(5) < _S706)
        {
            _S712 = samples_0[from_4[u32(5)] + n_11];
        }
        else
        {
            _S712 = i32(0);
        }
        component_0[u32(5)] = _S712;
        var _S713 : i32;
        if(u32(6) < _S706)
        {
            _S713 = samples_0[from_4[u32(6)] + n_11];
        }
        else
        {
            _S713 = i32(0);
        }
        component_0[u32(6)] = _S713;
        var _S714 : i32;
        if(u32(7) < _S706)
        {
            _S714 = samples_0[from_4[u32(7)] + n_11];
        }
        else
        {
            _S714 = i32(0);
        }
        component_0[u32(7)] = _S714;
        var _S715 : vec4<i32> = array_of_operatorx5Bx5D_get_0(tiles_0[tile_11].mix_0);
        var _S716 : i32 = pick_0(_S715, u32(0));
        var _S717 : i32 = pick_0(_S715, u32(1));
        var _S718 : i32 = pick_0(_S715, u32(2));
        var _S719 : i32 = pick_0(_S715, u32(3));
        var _S720 : vec4<i32> = array_of_operatorx5Bx5D_get_0(tiles_0[tile_11].mix_0 + u32(1));
        var _S721 : i32 = pick_0(_S720, u32(0));
        var _S722 : i32 = pick_0(_S720, u32(1));
        var _S723 : i32 = pick_0(_S720, u32(2));
        var _S724 : i32 = pick_0(_S720, u32(3));
        mixed_5[u32(0)] = _S716 * (((component_0[u32(0)]) >> (u32(14)))) + _S717 * (((component_0[u32(1)]) >> (u32(14)))) + _S718 * (((component_0[u32(2)]) >> (u32(14)))) + _S719 * (((component_0[u32(3)]) >> (u32(14)))) + _S721 * (((component_0[u32(4)]) >> (u32(14)))) + _S722 * (((component_0[u32(5)]) >> (u32(14)))) + _S723 * (((component_0[u32(6)]) >> (u32(14)))) + _S724 * (((component_0[u32(7)]) >> (u32(14)))) + (((i32(8192) + _S716 * (((component_0[u32(0)]) & (i32(16383)))) + _S717 * (((component_0[u32(1)]) & (i32(16383)))) + _S718 * (((component_0[u32(2)]) & (i32(16383)))) + _S719 * (((component_0[u32(3)]) & (i32(16383)))) + _S721 * (((component_0[u32(4)]) & (i32(16383)))) + _S722 * (((component_0[u32(5)]) & (i32(16383)))) + _S723 * (((component_0[u32(6)]) & (i32(16383)))) + _S724 * (((component_0[u32(7)]) & (i32(16383))))) >> (u32(14)))) + mean_1[u32(0)];
        var _S725 : vec4<i32> = array_of_operatorx5Bx5D_get_0(tiles_0[tile_11].mix_0 + u32(2));
        var _S726 : i32 = pick_0(_S725, u32(0));
        var _S727 : i32 = pick_0(_S725, u32(1));
        var _S728 : i32 = pick_0(_S725, u32(2));
        var _S729 : i32 = pick_0(_S725, u32(3));
        var _S730 : vec4<i32> = array_of_operatorx5Bx5D_get_0(tiles_0[tile_11].mix_0 + u32(2) + u32(1));
        var _S731 : i32 = pick_0(_S730, u32(0));
        var _S732 : i32 = pick_0(_S730, u32(1));
        var _S733 : i32 = pick_0(_S730, u32(2));
        var _S734 : i32 = pick_0(_S730, u32(3));
        mixed_5[u32(1)] = _S726 * (((component_0[u32(0)]) >> (u32(14)))) + _S727 * (((component_0[u32(1)]) >> (u32(14)))) + _S728 * (((component_0[u32(2)]) >> (u32(14)))) + _S729 * (((component_0[u32(3)]) >> (u32(14)))) + _S731 * (((component_0[u32(4)]) >> (u32(14)))) + _S732 * (((component_0[u32(5)]) >> (u32(14)))) + _S733 * (((component_0[u32(6)]) >> (u32(14)))) + _S734 * (((component_0[u32(7)]) >> (u32(14)))) + (((i32(8192) + _S726 * (((component_0[u32(0)]) & (i32(16383)))) + _S727 * (((component_0[u32(1)]) & (i32(16383)))) + _S728 * (((component_0[u32(2)]) & (i32(16383)))) + _S729 * (((component_0[u32(3)]) & (i32(16383)))) + _S731 * (((component_0[u32(4)]) & (i32(16383)))) + _S732 * (((component_0[u32(5)]) & (i32(16383)))) + _S733 * (((component_0[u32(6)]) & (i32(16383)))) + _S734 * (((component_0[u32(7)]) & (i32(16383))))) >> (u32(14)))) + mean_1[u32(1)];
        var _S735 : vec4<i32> = array_of_operatorx5Bx5D_get_0(tiles_0[tile_11].mix_0 + u32(4));
        var _S736 : i32 = pick_0(_S735, u32(0));
        var _S737 : i32 = pick_0(_S735, u32(1));
        var _S738 : i32 = pick_0(_S735, u32(2));
        var _S739 : i32 = pick_0(_S735, u32(3));
        var _S740 : vec4<i32> = array_of_operatorx5Bx5D_get_0(tiles_0[tile_11].mix_0 + u32(4) + u32(1));
        var _S741 : i32 = pick_0(_S740, u32(0));
        var _S742 : i32 = pick_0(_S740, u32(1));
        var _S743 : i32 = pick_0(_S740, u32(2));
        var _S744 : i32 = pick_0(_S740, u32(3));
        mixed_5[u32(2)] = _S736 * (((component_0[u32(0)]) >> (u32(14)))) + _S737 * (((component_0[u32(1)]) >> (u32(14)))) + _S738 * (((component_0[u32(2)]) >> (u32(14)))) + _S739 * (((component_0[u32(3)]) >> (u32(14)))) + _S741 * (((component_0[u32(4)]) >> (u32(14)))) + _S742 * (((component_0[u32(5)]) >> (u32(14)))) + _S743 * (((component_0[u32(6)]) >> (u32(14)))) + _S744 * (((component_0[u32(7)]) >> (u32(14)))) + (((i32(8192) + _S736 * (((component_0[u32(0)]) & (i32(16383)))) + _S737 * (((component_0[u32(1)]) & (i32(16383)))) + _S738 * (((component_0[u32(2)]) & (i32(16383)))) + _S739 * (((component_0[u32(3)]) & (i32(16383)))) + _S741 * (((component_0[u32(4)]) & (i32(16383)))) + _S742 * (((component_0[u32(5)]) & (i32(16383)))) + _S743 * (((component_0[u32(6)]) & (i32(16383)))) + _S744 * (((component_0[u32(7)]) & (i32(16383))))) >> (u32(14)))) + mean_1[u32(2)];
        var _S745 : vec4<i32> = array_of_operatorx5Bx5D_get_0(tiles_0[tile_11].mix_0 + u32(6));
        var _S746 : i32 = pick_0(_S745, u32(0));
        var _S747 : i32 = pick_0(_S745, u32(1));
        var _S748 : i32 = pick_0(_S745, u32(2));
        var _S749 : i32 = pick_0(_S745, u32(3));
        var _S750 : vec4<i32> = array_of_operatorx5Bx5D_get_0(tiles_0[tile_11].mix_0 + u32(6) + u32(1));
        var _S751 : i32 = pick_0(_S750, u32(0));
        var _S752 : i32 = pick_0(_S750, u32(1));
        var _S753 : i32 = pick_0(_S750, u32(2));
        var _S754 : i32 = pick_0(_S750, u32(3));
        mixed_5[u32(3)] = _S746 * (((component_0[u32(0)]) >> (u32(14)))) + _S747 * (((component_0[u32(1)]) >> (u32(14)))) + _S748 * (((component_0[u32(2)]) >> (u32(14)))) + _S749 * (((component_0[u32(3)]) >> (u32(14)))) + _S751 * (((component_0[u32(4)]) >> (u32(14)))) + _S752 * (((component_0[u32(5)]) >> (u32(14)))) + _S753 * (((component_0[u32(6)]) >> (u32(14)))) + _S754 * (((component_0[u32(7)]) >> (u32(14)))) + (((i32(8192) + _S746 * (((component_0[u32(0)]) & (i32(16383)))) + _S747 * (((component_0[u32(1)]) & (i32(16383)))) + _S748 * (((component_0[u32(2)]) & (i32(16383)))) + _S749 * (((component_0[u32(3)]) & (i32(16383)))) + _S751 * (((component_0[u32(4)]) & (i32(16383)))) + _S752 * (((component_0[u32(5)]) & (i32(16383)))) + _S753 * (((component_0[u32(6)]) & (i32(16383)))) + _S754 * (((component_0[u32(7)]) & (i32(16383))))) >> (u32(14)))) + mean_1[u32(3)];
        var _S755 : vec4<i32> = array_of_operatorx5Bx5D_get_0(tiles_0[tile_11].mix_0 + u32(8));
        var _S756 : i32 = pick_0(_S755, u32(0));
        var _S757 : i32 = pick_0(_S755, u32(1));
        var _S758 : i32 = pick_0(_S755, u32(2));
        var _S759 : i32 = pick_0(_S755, u32(3));
        var _S760 : vec4<i32> = array_of_operatorx5Bx5D_get_0(tiles_0[tile_11].mix_0 + u32(8) + u32(1));
        var _S761 : i32 = pick_0(_S760, u32(0));
        var _S762 : i32 = pick_0(_S760, u32(1));
        var _S763 : i32 = pick_0(_S760, u32(2));
        var _S764 : i32 = pick_0(_S760, u32(3));
        mixed_5[u32(4)] = _S756 * (((component_0[u32(0)]) >> (u32(14)))) + _S757 * (((component_0[u32(1)]) >> (u32(14)))) + _S758 * (((component_0[u32(2)]) >> (u32(14)))) + _S759 * (((component_0[u32(3)]) >> (u32(14)))) + _S761 * (((component_0[u32(4)]) >> (u32(14)))) + _S762 * (((component_0[u32(5)]) >> (u32(14)))) + _S763 * (((component_0[u32(6)]) >> (u32(14)))) + _S764 * (((component_0[u32(7)]) >> (u32(14)))) + (((i32(8192) + _S756 * (((component_0[u32(0)]) & (i32(16383)))) + _S757 * (((component_0[u32(1)]) & (i32(16383)))) + _S758 * (((component_0[u32(2)]) & (i32(16383)))) + _S759 * (((component_0[u32(3)]) & (i32(16383)))) + _S761 * (((component_0[u32(4)]) & (i32(16383)))) + _S762 * (((component_0[u32(5)]) & (i32(16383)))) + _S763 * (((component_0[u32(6)]) & (i32(16383)))) + _S764 * (((component_0[u32(7)]) & (i32(16383))))) >> (u32(14)))) + mean_1[u32(4)];
        var _S765 : vec4<i32> = array_of_operatorx5Bx5D_get_0(tiles_0[tile_11].mix_0 + u32(10));
        var _S766 : i32 = pick_0(_S765, u32(0));
        var _S767 : i32 = pick_0(_S765, u32(1));
        var _S768 : i32 = pick_0(_S765, u32(2));
        var _S769 : i32 = pick_0(_S765, u32(3));
        var _S770 : vec4<i32> = array_of_operatorx5Bx5D_get_0(tiles_0[tile_11].mix_0 + u32(10) + u32(1));
        var _S771 : i32 = pick_0(_S770, u32(0));
        var _S772 : i32 = pick_0(_S770, u32(1));
        var _S773 : i32 = pick_0(_S770, u32(2));
        var _S774 : i32 = pick_0(_S770, u32(3));
        mixed_5[u32(5)] = _S766 * (((component_0[u32(0)]) >> (u32(14)))) + _S767 * (((component_0[u32(1)]) >> (u32(14)))) + _S768 * (((component_0[u32(2)]) >> (u32(14)))) + _S769 * (((component_0[u32(3)]) >> (u32(14)))) + _S771 * (((component_0[u32(4)]) >> (u32(14)))) + _S772 * (((component_0[u32(5)]) >> (u32(14)))) + _S773 * (((component_0[u32(6)]) >> (u32(14)))) + _S774 * (((component_0[u32(7)]) >> (u32(14)))) + (((i32(8192) + _S766 * (((component_0[u32(0)]) & (i32(16383)))) + _S767 * (((component_0[u32(1)]) & (i32(16383)))) + _S768 * (((component_0[u32(2)]) & (i32(16383)))) + _S769 * (((component_0[u32(3)]) & (i32(16383)))) + _S771 * (((component_0[u32(4)]) & (i32(16383)))) + _S772 * (((component_0[u32(5)]) & (i32(16383)))) + _S773 * (((component_0[u32(6)]) & (i32(16383)))) + _S774 * (((component_0[u32(7)]) & (i32(16383))))) >> (u32(14)))) + mean_1[u32(5)];
        var _S775 : vec4<i32> = array_of_operatorx5Bx5D_get_0(tiles_0[tile_11].mix_0 + u32(12));
        var _S776 : i32 = pick_0(_S775, u32(0));
        var _S777 : i32 = pick_0(_S775, u32(1));
        var _S778 : i32 = pick_0(_S775, u32(2));
        var _S779 : i32 = pick_0(_S775, u32(3));
        var _S780 : vec4<i32> = array_of_operatorx5Bx5D_get_0(tiles_0[tile_11].mix_0 + u32(12) + u32(1));
        var _S781 : i32 = pick_0(_S780, u32(0));
        var _S782 : i32 = pick_0(_S780, u32(1));
        var _S783 : i32 = pick_0(_S780, u32(2));
        var _S784 : i32 = pick_0(_S780, u32(3));
        mixed_5[u32(6)] = _S776 * (((component_0[u32(0)]) >> (u32(14)))) + _S777 * (((component_0[u32(1)]) >> (u32(14)))) + _S778 * (((component_0[u32(2)]) >> (u32(14)))) + _S779 * (((component_0[u32(3)]) >> (u32(14)))) + _S781 * (((component_0[u32(4)]) >> (u32(14)))) + _S782 * (((component_0[u32(5)]) >> (u32(14)))) + _S783 * (((component_0[u32(6)]) >> (u32(14)))) + _S784 * (((component_0[u32(7)]) >> (u32(14)))) + (((i32(8192) + _S776 * (((component_0[u32(0)]) & (i32(16383)))) + _S777 * (((component_0[u32(1)]) & (i32(16383)))) + _S778 * (((component_0[u32(2)]) & (i32(16383)))) + _S779 * (((component_0[u32(3)]) & (i32(16383)))) + _S781 * (((component_0[u32(4)]) & (i32(16383)))) + _S782 * (((component_0[u32(5)]) & (i32(16383)))) + _S783 * (((component_0[u32(6)]) & (i32(16383)))) + _S784 * (((component_0[u32(7)]) & (i32(16383))))) >> (u32(14)))) + mean_1[u32(6)];
        var _S785 : vec4<i32> = array_of_operatorx5Bx5D_get_0(tiles_0[tile_11].mix_0 + u32(14));
        var _S786 : i32 = pick_0(_S785, u32(0));
        var _S787 : i32 = pick_0(_S785, u32(1));
        var _S788 : i32 = pick_0(_S785, u32(2));
        var _S789 : i32 = pick_0(_S785, u32(3));
        var _S790 : vec4<i32> = array_of_operatorx5Bx5D_get_0(tiles_0[tile_11].mix_0 + u32(14) + u32(1));
        var _S791 : i32 = pick_0(_S790, u32(0));
        var _S792 : i32 = pick_0(_S790, u32(1));
        var _S793 : i32 = pick_0(_S790, u32(2));
        var _S794 : i32 = pick_0(_S790, u32(3));
        mixed_5[u32(7)] = _S786 * (((component_0[u32(0)]) >> (u32(14)))) + _S787 * (((component_0[u32(1)]) >> (u32(14)))) + _S788 * (((component_0[u32(2)]) >> (u32(14)))) + _S789 * (((component_0[u32(3)]) >> (u32(14)))) + _S791 * (((component_0[u32(4)]) >> (u32(14)))) + _S792 * (((component_0[u32(5)]) >> (u32(14)))) + _S793 * (((component_0[u32(6)]) >> (u32(14)))) + _S794 * (((component_0[u32(7)]) >> (u32(14)))) + (((i32(8192) + _S786 * (((component_0[u32(0)]) & (i32(16383)))) + _S787 * (((component_0[u32(1)]) & (i32(16383)))) + _S788 * (((component_0[u32(2)]) & (i32(16383)))) + _S789 * (((component_0[u32(3)]) & (i32(16383)))) + _S791 * (((component_0[u32(4)]) & (i32(16383)))) + _S792 * (((component_0[u32(5)]) & (i32(16383)))) + _S793 * (((component_0[u32(6)]) & (i32(16383)))) + _S794 * (((component_0[u32(7)]) & (i32(16383))))) >> (u32(14)))) + mean_1[u32(7)];
        if(window_1 != i32(0))
        {
            var sum_7 : array<i32, i32(8)>;
            sum_7[u32(0)] = i32(256);
            sum_7[u32(1)] = i32(256);
            sum_7[u32(2)] = i32(256);
            sum_7[u32(3)] = i32(256);
            sum_7[u32(4)] = i32(256);
            sum_7[u32(5)] = i32(256);
            sum_7[u32(6)] = i32(256);
            sum_7[u32(7)] = i32(256);
            var _S795 : u32 = tiles_0[tile_11].reduced_0 + u32(min(y_14, rows_5 - i32(1)) * reducedCols_0) + u32(min(x_13, cols_5 - i32(1)));
            var r_33 : u32 = u32(0);
            var w_2 : u32 = tiles_0[tile_11].refWeights_0;
            loop
            {
                if(r_33 < (tiles_0[tile_11].refs_0))
                {
                }
                else
                {
                    break;
                }
                var dy_0 : i32 = i32(0);
                loop
                {
                    if(dy_0 < window_1)
                    {
                    }
                    else
                    {
                        break;
                    }
                    var dx_0 : i32 = i32(0);
                    var w_3 : u32 = w_2;
                    loop
                    {
                        if(dx_0 < window_1)
                        {
                        }
                        else
                        {
                            break;
                        }
                        var _S796 : u32 = RWNarrow_operatorx5Bx5D_get_0(_S795 + r_33 * _S695 + u32(dy_0 * reducedCols_0) + u32(dx_0));
                        var _S797 : i32 = i32(_S796);
                        var _S798 : vec4<u32> = array_of_operatorx5Bx5D_get_1(w_3);
                        var _S799 : vec4<i32> = vec4<i32>(_S798);
                        var two_0 : i32 = pick_0(_S799, u32(0));
                        sum_7[u32(0)] = sum_7[u32(0)] + ((((two_0 << (u32(16)))) >> (u32(16)))) * _S797;
                        sum_7[u32(1)] = sum_7[u32(1)] + ((two_0 >> (u32(16)))) * _S797;
                        var two_1 : i32 = pick_0(_S799, u32(1));
                        sum_7[u32(2)] = sum_7[u32(2)] + ((((two_1 << (u32(16)))) >> (u32(16)))) * _S797;
                        sum_7[u32(3)] = sum_7[u32(3)] + ((two_1 >> (u32(16)))) * _S797;
                        var two_2 : i32 = pick_0(_S799, u32(2));
                        sum_7[u32(4)] = sum_7[u32(4)] + ((((two_2 << (u32(16)))) >> (u32(16)))) * _S797;
                        sum_7[u32(5)] = sum_7[u32(5)] + ((two_2 >> (u32(16)))) * _S797;
                        var two_3 : i32 = pick_0(_S799, u32(3));
                        sum_7[u32(6)] = sum_7[u32(6)] + ((((two_3 << (u32(16)))) >> (u32(16)))) * _S797;
                        sum_7[u32(7)] = sum_7[u32(7)] + ((two_3 >> (u32(16)))) * _S797;
                        var w_4 : u32 = w_3 + u32(1);
                        dx_0 = dx_0 + i32(1);
                        w_3 = w_4;
                    }
                    dy_0 = dy_0 + i32(1);
                    w_2 = w_3;
                }
                r_33 = r_33 + u32(1);
            }
            var _S800 : i32 = - _S689;
            mixed_5[u32(0)] = mixed_5[u32(0)] + rounded_0(((sum_7[u32(0)]) >> (u32(9))), _S800);
            mixed_5[u32(1)] = mixed_5[u32(1)] + rounded_0(((sum_7[u32(1)]) >> (u32(9))), _S800);
            mixed_5[u32(2)] = mixed_5[u32(2)] + rounded_0(((sum_7[u32(2)]) >> (u32(9))), _S800);
            mixed_5[u32(3)] = mixed_5[u32(3)] + rounded_0(((sum_7[u32(3)]) >> (u32(9))), _S800);
            mixed_5[u32(4)] = mixed_5[u32(4)] + rounded_0(((sum_7[u32(4)]) >> (u32(9))), _S800);
            mixed_5[u32(5)] = mixed_5[u32(5)] + rounded_0(((sum_7[u32(5)]) >> (u32(9))), _S800);
            mixed_5[u32(6)] = mixed_5[u32(6)] + rounded_0(((sum_7[u32(6)]) >> (u32(9))), _S800);
            mixed_5[u32(7)] = mixed_5[u32(7)] + rounded_0(((sum_7[u32(7)]) >> (u32(9))), _S800);
        }
        var _S801 : u32 = u32(_S687);
        if(u32(0) < _S801)
        {
            if(_S692)
            {
                samples_0[_S688 + n_11] = mixed_5[u32(0)];
            }
            else
            {
                store_pixel_0(tile_11, u32(0), y_14, x_13, to_pixel_0(mixed_5[u32(0)], _S689, _S690, _S691));
            }
        }
        if(u32(1) < _S801)
        {
            if(_S692)
            {
                samples_0[_S688 + area_3 + n_11] = mixed_5[u32(1)];
            }
            else
            {
                store_pixel_0(tile_11, u32(1), y_14, x_13, to_pixel_0(mixed_5[u32(1)], _S689, _S690, _S691));
            }
        }
        if(u32(2) < _S801)
        {
            if(_S692)
            {
                samples_0[_S688 + _S696 + n_11] = mixed_5[u32(2)];
            }
            else
            {
                store_pixel_0(tile_11, u32(2), y_14, x_13, to_pixel_0(mixed_5[u32(2)], _S689, _S690, _S691));
            }
        }
        if(u32(3) < _S801)
        {
            if(_S692)
            {
                samples_0[_S688 + _S697 + n_11] = mixed_5[u32(3)];
            }
            else
            {
                store_pixel_0(tile_11, u32(3), y_14, x_13, to_pixel_0(mixed_5[u32(3)], _S689, _S690, _S691));
            }
        }
        if(u32(4) < _S801)
        {
            if(_S692)
            {
                samples_0[_S688 + _S698 + n_11] = mixed_5[u32(4)];
            }
            else
            {
                store_pixel_0(tile_11, u32(4), y_14, x_13, to_pixel_0(mixed_5[u32(4)], _S689, _S690, _S691));
            }
        }
        if(u32(5) < _S801)
        {
            if(_S692)
            {
                samples_0[_S688 + _S699 + n_11] = mixed_5[u32(5)];
            }
            else
            {
                store_pixel_0(tile_11, u32(5), y_14, x_13, to_pixel_0(mixed_5[u32(5)], _S689, _S690, _S691));
            }
        }
        if(u32(6) < _S801)
        {
            if(_S692)
            {
                samples_0[_S688 + _S700 + n_11] = mixed_5[u32(6)];
            }
            else
            {
                store_pixel_0(tile_11, u32(6), y_14, x_13, to_pixel_0(mixed_5[u32(6)], _S689, _S690, _S691));
            }
        }
        if(u32(7) < _S801)
        {
            if(_S692)
            {
                samples_0[_S688 + _S701 + n_11] = mixed_5[u32(7)];
            }
            else
            {
                store_pixel_0(tile_11, u32(7), y_14, x_13, to_pixel_0(mixed_5[u32(7)], _S689, _S690, _S691));
            }
        }
        n_11 = n_11 + u32(256);
    }
    return;
}

fn mix_part_1( tile_12 : u32,  first_13 : u32,  i_21 : u32)
{
    var _S802 : i32 = tiles_0[tile_12].components_0;
    var _S803 : i32 = tiles_0[tile_12].bands_0;
    var rows_6 : i32 = tiles_0[tile_12].rows_0;
    var cols_6 : i32 = tiles_0[tile_12].cols_0;
    var paddedCols_2 : i32 = tiles_0[tile_12].paddedCols_0;
    var area_4 : u32 = u32(tiles_0[tile_12].paddedRows_0 * tiles_0[tile_12].paddedCols_0);
    var _S804 : u32 = tiles_0[tile_12].depthStart_0[i32(0)];
    var _S805 : i32 = tiles_0[tile_12].pixelShift_0;
    var _S806 : i32 = tiles_0[tile_12].minPixel_0;
    var _S807 : i32 = tiles_0[tile_12].maxPixel_0;
    var _S808 : bool = (tiles_0[tile_12].aligned_0) != i32(0);
    var _S809 : u32 = min(first_13 + u32(4096), area_4);
    var window_2 : i32 = i32(tiles_0[tile_12].window_0);
    var _S810 : i32 = (window_2 | (i32(1)));
    var reducedCols_1 : i32 = tiles_0[tile_12].cols_0 + _S810 - i32(1);
    var _S811 : u32 = u32((tiles_0[tile_12].rows_0 + _S810 - i32(1)) * reducedCols_1);
    var mean_2 : array<i32, i32(6)>;
    var from_5 : array<u32, i32(6)>;
    var n_12 : u32;
    if((((((tiles_0[tile_12].filtered_0[i32(0)]) >> (u32(0)))) & (u32(1)))) != u32(0))
    {
        n_12 = tiles_0[tile_12].coefs_0;
    }
    else
    {
        n_12 = _S804;
    }
    from_5[u32(0)] = n_12;
    mean_2[u32(0)] = tiles_0[tile_12].mean_0[u32(0)];
    if((((((tiles_0[tile_12].filtered_0[i32(0)]) >> (u32(1)))) & (u32(1)))) != u32(0))
    {
        n_12 = tiles_0[tile_12].coefs_0;
    }
    else
    {
        n_12 = _S804;
    }
    from_5[u32(1)] = area_4 + n_12;
    mean_2[u32(1)] = tiles_0[tile_12].mean_0[u32(1)];
    var _S812 : u32 = u32(2) * area_4;
    if((((((tiles_0[tile_12].filtered_0[i32(0)]) >> (u32(2)))) & (u32(1)))) != u32(0))
    {
        n_12 = tiles_0[tile_12].coefs_0;
    }
    else
    {
        n_12 = _S804;
    }
    from_5[u32(2)] = _S812 + n_12;
    mean_2[u32(2)] = tiles_0[tile_12].mean_0[u32(2)];
    var _S813 : u32 = u32(3) * area_4;
    if((((((tiles_0[tile_12].filtered_0[i32(0)]) >> (u32(3)))) & (u32(1)))) != u32(0))
    {
        n_12 = tiles_0[tile_12].coefs_0;
    }
    else
    {
        n_12 = _S804;
    }
    from_5[u32(3)] = _S813 + n_12;
    mean_2[u32(3)] = tiles_0[tile_12].mean_0[u32(3)];
    var _S814 : u32 = u32(4) * area_4;
    if((((((tiles_0[tile_12].filtered_0[i32(0)]) >> (u32(4)))) & (u32(1)))) != u32(0))
    {
        n_12 = tiles_0[tile_12].coefs_0;
    }
    else
    {
        n_12 = _S804;
    }
    from_5[u32(4)] = _S814 + n_12;
    mean_2[u32(4)] = tiles_0[tile_12].mean_0[u32(4)];
    var _S815 : u32 = u32(5) * area_4;
    if((((((tiles_0[tile_12].filtered_0[i32(0)]) >> (u32(5)))) & (u32(1)))) != u32(0))
    {
        n_12 = tiles_0[tile_12].coefs_0;
    }
    else
    {
        n_12 = _S804;
    }
    from_5[u32(5)] = _S815 + n_12;
    mean_2[u32(5)] = tiles_0[tile_12].mean_0[u32(5)];
    n_12 = first_13 + i_21;
    loop
    {
        if(n_12 < _S809)
        {
        }
        else
        {
            break;
        }
        var _S816 : u32 = u32(paddedCols_2);
        var _S817 : u32 = n_12 / _S816;
        var y_15 : i32 = i32(_S817);
        var _S818 : u32 = n_12 % _S816;
        var x_14 : i32 = i32(_S818);
        var _S819 : bool;
        if(!_S808)
        {
            if(y_15 >= rows_6)
            {
                _S819 = true;
            }
            else
            {
                _S819 = x_14 >= cols_6;
            }
        }
        else
        {
            _S819 = false;
        }
        if(_S819)
        {
            n_12 = n_12 + u32(256);
            continue;
        }
        var component_1 : array<i32, i32(6)>;
        var mixed_6 : array<i32, i32(6)>;
        var _S820 : u32 = u32(_S802);
        var _S821 : i32;
        if(u32(0) < _S820)
        {
            _S821 = samples_0[from_5[u32(0)] + n_12];
        }
        else
        {
            _S821 = i32(0);
        }
        component_1[u32(0)] = _S821;
        var _S822 : i32;
        if(u32(1) < _S820)
        {
            _S822 = samples_0[from_5[u32(1)] + n_12];
        }
        else
        {
            _S822 = i32(0);
        }
        component_1[u32(1)] = _S822;
        var _S823 : i32;
        if(u32(2) < _S820)
        {
            _S823 = samples_0[from_5[u32(2)] + n_12];
        }
        else
        {
            _S823 = i32(0);
        }
        component_1[u32(2)] = _S823;
        var _S824 : i32;
        if(u32(3) < _S820)
        {
            _S824 = samples_0[from_5[u32(3)] + n_12];
        }
        else
        {
            _S824 = i32(0);
        }
        component_1[u32(3)] = _S824;
        var _S825 : i32;
        if(u32(4) < _S820)
        {
            _S825 = samples_0[from_5[u32(4)] + n_12];
        }
        else
        {
            _S825 = i32(0);
        }
        component_1[u32(4)] = _S825;
        var _S826 : i32;
        if(u32(5) < _S820)
        {
            _S826 = samples_0[from_5[u32(5)] + n_12];
        }
        else
        {
            _S826 = i32(0);
        }
        component_1[u32(5)] = _S826;
        var _S827 : vec4<i32> = array_of_operatorx5Bx5D_get_0(tiles_0[tile_12].mix_0);
        var _S828 : i32 = pick_0(_S827, u32(0));
        var _S829 : i32 = pick_0(_S827, u32(1));
        var _S830 : i32 = pick_0(_S827, u32(2));
        var _S831 : i32 = pick_0(_S827, u32(3));
        var _S832 : vec4<i32> = array_of_operatorx5Bx5D_get_0(tiles_0[tile_12].mix_0 + u32(1));
        var _S833 : i32 = pick_0(_S832, u32(0));
        var _S834 : i32 = pick_0(_S832, u32(1));
        mixed_6[u32(0)] = _S828 * (((component_1[u32(0)]) >> (u32(14)))) + _S829 * (((component_1[u32(1)]) >> (u32(14)))) + _S830 * (((component_1[u32(2)]) >> (u32(14)))) + _S831 * (((component_1[u32(3)]) >> (u32(14)))) + _S833 * (((component_1[u32(4)]) >> (u32(14)))) + _S834 * (((component_1[u32(5)]) >> (u32(14)))) + (((i32(8192) + _S828 * (((component_1[u32(0)]) & (i32(16383)))) + _S829 * (((component_1[u32(1)]) & (i32(16383)))) + _S830 * (((component_1[u32(2)]) & (i32(16383)))) + _S831 * (((component_1[u32(3)]) & (i32(16383)))) + _S833 * (((component_1[u32(4)]) & (i32(16383)))) + _S834 * (((component_1[u32(5)]) & (i32(16383))))) >> (u32(14)))) + mean_2[u32(0)];
        var _S835 : vec4<i32> = array_of_operatorx5Bx5D_get_0(tiles_0[tile_12].mix_0 + u32(2));
        var _S836 : i32 = pick_0(_S835, u32(0));
        var _S837 : i32 = pick_0(_S835, u32(1));
        var _S838 : i32 = pick_0(_S835, u32(2));
        var _S839 : i32 = pick_0(_S835, u32(3));
        var _S840 : vec4<i32> = array_of_operatorx5Bx5D_get_0(tiles_0[tile_12].mix_0 + u32(2) + u32(1));
        var _S841 : i32 = pick_0(_S840, u32(0));
        var _S842 : i32 = pick_0(_S840, u32(1));
        mixed_6[u32(1)] = _S836 * (((component_1[u32(0)]) >> (u32(14)))) + _S837 * (((component_1[u32(1)]) >> (u32(14)))) + _S838 * (((component_1[u32(2)]) >> (u32(14)))) + _S839 * (((component_1[u32(3)]) >> (u32(14)))) + _S841 * (((component_1[u32(4)]) >> (u32(14)))) + _S842 * (((component_1[u32(5)]) >> (u32(14)))) + (((i32(8192) + _S836 * (((component_1[u32(0)]) & (i32(16383)))) + _S837 * (((component_1[u32(1)]) & (i32(16383)))) + _S838 * (((component_1[u32(2)]) & (i32(16383)))) + _S839 * (((component_1[u32(3)]) & (i32(16383)))) + _S841 * (((component_1[u32(4)]) & (i32(16383)))) + _S842 * (((component_1[u32(5)]) & (i32(16383))))) >> (u32(14)))) + mean_2[u32(1)];
        var _S843 : vec4<i32> = array_of_operatorx5Bx5D_get_0(tiles_0[tile_12].mix_0 + u32(4));
        var _S844 : i32 = pick_0(_S843, u32(0));
        var _S845 : i32 = pick_0(_S843, u32(1));
        var _S846 : i32 = pick_0(_S843, u32(2));
        var _S847 : i32 = pick_0(_S843, u32(3));
        var _S848 : vec4<i32> = array_of_operatorx5Bx5D_get_0(tiles_0[tile_12].mix_0 + u32(4) + u32(1));
        var _S849 : i32 = pick_0(_S848, u32(0));
        var _S850 : i32 = pick_0(_S848, u32(1));
        mixed_6[u32(2)] = _S844 * (((component_1[u32(0)]) >> (u32(14)))) + _S845 * (((component_1[u32(1)]) >> (u32(14)))) + _S846 * (((component_1[u32(2)]) >> (u32(14)))) + _S847 * (((component_1[u32(3)]) >> (u32(14)))) + _S849 * (((component_1[u32(4)]) >> (u32(14)))) + _S850 * (((component_1[u32(5)]) >> (u32(14)))) + (((i32(8192) + _S844 * (((component_1[u32(0)]) & (i32(16383)))) + _S845 * (((component_1[u32(1)]) & (i32(16383)))) + _S846 * (((component_1[u32(2)]) & (i32(16383)))) + _S847 * (((component_1[u32(3)]) & (i32(16383)))) + _S849 * (((component_1[u32(4)]) & (i32(16383)))) + _S850 * (((component_1[u32(5)]) & (i32(16383))))) >> (u32(14)))) + mean_2[u32(2)];
        var _S851 : vec4<i32> = array_of_operatorx5Bx5D_get_0(tiles_0[tile_12].mix_0 + u32(6));
        var _S852 : i32 = pick_0(_S851, u32(0));
        var _S853 : i32 = pick_0(_S851, u32(1));
        var _S854 : i32 = pick_0(_S851, u32(2));
        var _S855 : i32 = pick_0(_S851, u32(3));
        var _S856 : vec4<i32> = array_of_operatorx5Bx5D_get_0(tiles_0[tile_12].mix_0 + u32(6) + u32(1));
        var _S857 : i32 = pick_0(_S856, u32(0));
        var _S858 : i32 = pick_0(_S856, u32(1));
        mixed_6[u32(3)] = _S852 * (((component_1[u32(0)]) >> (u32(14)))) + _S853 * (((component_1[u32(1)]) >> (u32(14)))) + _S854 * (((component_1[u32(2)]) >> (u32(14)))) + _S855 * (((component_1[u32(3)]) >> (u32(14)))) + _S857 * (((component_1[u32(4)]) >> (u32(14)))) + _S858 * (((component_1[u32(5)]) >> (u32(14)))) + (((i32(8192) + _S852 * (((component_1[u32(0)]) & (i32(16383)))) + _S853 * (((component_1[u32(1)]) & (i32(16383)))) + _S854 * (((component_1[u32(2)]) & (i32(16383)))) + _S855 * (((component_1[u32(3)]) & (i32(16383)))) + _S857 * (((component_1[u32(4)]) & (i32(16383)))) + _S858 * (((component_1[u32(5)]) & (i32(16383))))) >> (u32(14)))) + mean_2[u32(3)];
        var _S859 : vec4<i32> = array_of_operatorx5Bx5D_get_0(tiles_0[tile_12].mix_0 + u32(8));
        var _S860 : i32 = pick_0(_S859, u32(0));
        var _S861 : i32 = pick_0(_S859, u32(1));
        var _S862 : i32 = pick_0(_S859, u32(2));
        var _S863 : i32 = pick_0(_S859, u32(3));
        var _S864 : vec4<i32> = array_of_operatorx5Bx5D_get_0(tiles_0[tile_12].mix_0 + u32(8) + u32(1));
        var _S865 : i32 = pick_0(_S864, u32(0));
        var _S866 : i32 = pick_0(_S864, u32(1));
        mixed_6[u32(4)] = _S860 * (((component_1[u32(0)]) >> (u32(14)))) + _S861 * (((component_1[u32(1)]) >> (u32(14)))) + _S862 * (((component_1[u32(2)]) >> (u32(14)))) + _S863 * (((component_1[u32(3)]) >> (u32(14)))) + _S865 * (((component_1[u32(4)]) >> (u32(14)))) + _S866 * (((component_1[u32(5)]) >> (u32(14)))) + (((i32(8192) + _S860 * (((component_1[u32(0)]) & (i32(16383)))) + _S861 * (((component_1[u32(1)]) & (i32(16383)))) + _S862 * (((component_1[u32(2)]) & (i32(16383)))) + _S863 * (((component_1[u32(3)]) & (i32(16383)))) + _S865 * (((component_1[u32(4)]) & (i32(16383)))) + _S866 * (((component_1[u32(5)]) & (i32(16383))))) >> (u32(14)))) + mean_2[u32(4)];
        var _S867 : vec4<i32> = array_of_operatorx5Bx5D_get_0(tiles_0[tile_12].mix_0 + u32(10));
        var _S868 : i32 = pick_0(_S867, u32(0));
        var _S869 : i32 = pick_0(_S867, u32(1));
        var _S870 : i32 = pick_0(_S867, u32(2));
        var _S871 : i32 = pick_0(_S867, u32(3));
        var _S872 : vec4<i32> = array_of_operatorx5Bx5D_get_0(tiles_0[tile_12].mix_0 + u32(10) + u32(1));
        var _S873 : i32 = pick_0(_S872, u32(0));
        var _S874 : i32 = pick_0(_S872, u32(1));
        mixed_6[u32(5)] = _S868 * (((component_1[u32(0)]) >> (u32(14)))) + _S869 * (((component_1[u32(1)]) >> (u32(14)))) + _S870 * (((component_1[u32(2)]) >> (u32(14)))) + _S871 * (((component_1[u32(3)]) >> (u32(14)))) + _S873 * (((component_1[u32(4)]) >> (u32(14)))) + _S874 * (((component_1[u32(5)]) >> (u32(14)))) + (((i32(8192) + _S868 * (((component_1[u32(0)]) & (i32(16383)))) + _S869 * (((component_1[u32(1)]) & (i32(16383)))) + _S870 * (((component_1[u32(2)]) & (i32(16383)))) + _S871 * (((component_1[u32(3)]) & (i32(16383)))) + _S873 * (((component_1[u32(4)]) & (i32(16383)))) + _S874 * (((component_1[u32(5)]) & (i32(16383))))) >> (u32(14)))) + mean_2[u32(5)];
        if(window_2 != i32(0))
        {
            var sum_8 : array<i32, i32(6)>;
            sum_8[u32(0)] = i32(256);
            sum_8[u32(1)] = i32(256);
            sum_8[u32(2)] = i32(256);
            sum_8[u32(3)] = i32(256);
            sum_8[u32(4)] = i32(256);
            sum_8[u32(5)] = i32(256);
            var _S875 : u32 = tiles_0[tile_12].reduced_0 + u32(min(y_15, rows_6 - i32(1)) * reducedCols_1) + u32(min(x_14, cols_6 - i32(1)));
            var r_34 : u32 = u32(0);
            var w_5 : u32 = tiles_0[tile_12].refWeights_0;
            loop
            {
                if(r_34 < (tiles_0[tile_12].refs_0))
                {
                }
                else
                {
                    break;
                }
                var dy_1 : i32 = i32(0);
                loop
                {
                    if(dy_1 < window_2)
                    {
                    }
                    else
                    {
                        break;
                    }
                    var dx_1 : i32 = i32(0);
                    var w_6 : u32 = w_5;
                    loop
                    {
                        if(dx_1 < window_2)
                        {
                        }
                        else
                        {
                            break;
                        }
                        var _S876 : u32 = RWNarrow_operatorx5Bx5D_get_0(_S875 + r_34 * _S811 + u32(dy_1 * reducedCols_1) + u32(dx_1));
                        var _S877 : i32 = i32(_S876);
                        var _S878 : vec4<u32> = array_of_operatorx5Bx5D_get_1(w_6);
                        var _S879 : vec4<i32> = vec4<i32>(_S878);
                        var two_4 : i32 = pick_0(_S879, u32(0));
                        sum_8[u32(0)] = sum_8[u32(0)] + ((((two_4 << (u32(16)))) >> (u32(16)))) * _S877;
                        sum_8[u32(1)] = sum_8[u32(1)] + ((two_4 >> (u32(16)))) * _S877;
                        var two_5 : i32 = pick_0(_S879, u32(1));
                        sum_8[u32(2)] = sum_8[u32(2)] + ((((two_5 << (u32(16)))) >> (u32(16)))) * _S877;
                        sum_8[u32(3)] = sum_8[u32(3)] + ((two_5 >> (u32(16)))) * _S877;
                        var two_6 : i32 = pick_0(_S879, u32(2));
                        sum_8[u32(4)] = sum_8[u32(4)] + ((((two_6 << (u32(16)))) >> (u32(16)))) * _S877;
                        sum_8[u32(5)] = sum_8[u32(5)] + ((two_6 >> (u32(16)))) * _S877;
                        var w_7 : u32 = w_6 + u32(1);
                        dx_1 = dx_1 + i32(1);
                        w_6 = w_7;
                    }
                    dy_1 = dy_1 + i32(1);
                    w_5 = w_6;
                }
                r_34 = r_34 + u32(1);
            }
            var _S880 : i32 = - _S805;
            mixed_6[u32(0)] = mixed_6[u32(0)] + rounded_0(((sum_8[u32(0)]) >> (u32(9))), _S880);
            mixed_6[u32(1)] = mixed_6[u32(1)] + rounded_0(((sum_8[u32(1)]) >> (u32(9))), _S880);
            mixed_6[u32(2)] = mixed_6[u32(2)] + rounded_0(((sum_8[u32(2)]) >> (u32(9))), _S880);
            mixed_6[u32(3)] = mixed_6[u32(3)] + rounded_0(((sum_8[u32(3)]) >> (u32(9))), _S880);
            mixed_6[u32(4)] = mixed_6[u32(4)] + rounded_0(((sum_8[u32(4)]) >> (u32(9))), _S880);
            mixed_6[u32(5)] = mixed_6[u32(5)] + rounded_0(((sum_8[u32(5)]) >> (u32(9))), _S880);
        }
        var _S881 : u32 = u32(_S803);
        if(u32(0) < _S881)
        {
            if(_S808)
            {
                samples_0[_S804 + n_12] = mixed_6[u32(0)];
            }
            else
            {
                store_pixel_0(tile_12, u32(0), y_15, x_14, to_pixel_0(mixed_6[u32(0)], _S805, _S806, _S807));
            }
        }
        if(u32(1) < _S881)
        {
            if(_S808)
            {
                samples_0[_S804 + area_4 + n_12] = mixed_6[u32(1)];
            }
            else
            {
                store_pixel_0(tile_12, u32(1), y_15, x_14, to_pixel_0(mixed_6[u32(1)], _S805, _S806, _S807));
            }
        }
        if(u32(2) < _S881)
        {
            if(_S808)
            {
                samples_0[_S804 + _S812 + n_12] = mixed_6[u32(2)];
            }
            else
            {
                store_pixel_0(tile_12, u32(2), y_15, x_14, to_pixel_0(mixed_6[u32(2)], _S805, _S806, _S807));
            }
        }
        if(u32(3) < _S881)
        {
            if(_S808)
            {
                samples_0[_S804 + _S813 + n_12] = mixed_6[u32(3)];
            }
            else
            {
                store_pixel_0(tile_12, u32(3), y_15, x_14, to_pixel_0(mixed_6[u32(3)], _S805, _S806, _S807));
            }
        }
        if(u32(4) < _S881)
        {
            if(_S808)
            {
                samples_0[_S804 + _S814 + n_12] = mixed_6[u32(4)];
            }
            else
            {
                store_pixel_0(tile_12, u32(4), y_15, x_14, to_pixel_0(mixed_6[u32(4)], _S805, _S806, _S807));
            }
        }
        if(u32(5) < _S881)
        {
            if(_S808)
            {
                samples_0[_S804 + _S815 + n_12] = mixed_6[u32(5)];
            }
            else
            {
                store_pixel_0(tile_12, u32(5), y_15, x_14, to_pixel_0(mixed_6[u32(5)], _S805, _S806, _S807));
            }
        }
        n_12 = n_12 + u32(256);
    }
    return;
}

fn mix_part_2( tile_13 : u32,  first_14 : u32,  i_22 : u32)
{
    var _S882 : i32 = tiles_0[tile_13].components_0;
    var _S883 : i32 = tiles_0[tile_13].bands_0;
    var rows_7 : i32 = tiles_0[tile_13].rows_0;
    var cols_7 : i32 = tiles_0[tile_13].cols_0;
    var paddedCols_3 : i32 = tiles_0[tile_13].paddedCols_0;
    var area_5 : u32 = u32(tiles_0[tile_13].paddedRows_0 * tiles_0[tile_13].paddedCols_0);
    var _S884 : u32 = tiles_0[tile_13].depthStart_0[i32(0)];
    var _S885 : i32 = tiles_0[tile_13].pixelShift_0;
    var _S886 : i32 = tiles_0[tile_13].minPixel_0;
    var _S887 : i32 = tiles_0[tile_13].maxPixel_0;
    var _S888 : bool = (tiles_0[tile_13].aligned_0) != i32(0);
    var _S889 : u32 = min(first_14 + u32(4096), area_5);
    var window_3 : i32 = i32(tiles_0[tile_13].window_0);
    var _S890 : i32 = (window_3 | (i32(1)));
    var reducedCols_2 : i32 = tiles_0[tile_13].cols_0 + _S890 - i32(1);
    var _S891 : u32 = u32((tiles_0[tile_13].rows_0 + _S890 - i32(1)) * reducedCols_2);
    var mean_3 : array<i32, i32(4)>;
    var from_6 : array<u32, i32(4)>;
    var n_13 : u32;
    if((((((tiles_0[tile_13].filtered_0[i32(0)]) >> (u32(0)))) & (u32(1)))) != u32(0))
    {
        n_13 = tiles_0[tile_13].coefs_0;
    }
    else
    {
        n_13 = _S884;
    }
    from_6[u32(0)] = n_13;
    mean_3[u32(0)] = tiles_0[tile_13].mean_0[u32(0)];
    if((((((tiles_0[tile_13].filtered_0[i32(0)]) >> (u32(1)))) & (u32(1)))) != u32(0))
    {
        n_13 = tiles_0[tile_13].coefs_0;
    }
    else
    {
        n_13 = _S884;
    }
    from_6[u32(1)] = area_5 + n_13;
    mean_3[u32(1)] = tiles_0[tile_13].mean_0[u32(1)];
    var _S892 : u32 = u32(2) * area_5;
    if((((((tiles_0[tile_13].filtered_0[i32(0)]) >> (u32(2)))) & (u32(1)))) != u32(0))
    {
        n_13 = tiles_0[tile_13].coefs_0;
    }
    else
    {
        n_13 = _S884;
    }
    from_6[u32(2)] = _S892 + n_13;
    mean_3[u32(2)] = tiles_0[tile_13].mean_0[u32(2)];
    var _S893 : u32 = u32(3) * area_5;
    if((((((tiles_0[tile_13].filtered_0[i32(0)]) >> (u32(3)))) & (u32(1)))) != u32(0))
    {
        n_13 = tiles_0[tile_13].coefs_0;
    }
    else
    {
        n_13 = _S884;
    }
    from_6[u32(3)] = _S893 + n_13;
    mean_3[u32(3)] = tiles_0[tile_13].mean_0[u32(3)];
    n_13 = first_14 + i_22;
    loop
    {
        if(n_13 < _S889)
        {
        }
        else
        {
            break;
        }
        var _S894 : u32 = u32(paddedCols_3);
        var _S895 : u32 = n_13 / _S894;
        var y_16 : i32 = i32(_S895);
        var _S896 : u32 = n_13 % _S894;
        var x_15 : i32 = i32(_S896);
        var _S897 : bool;
        if(!_S888)
        {
            if(y_16 >= rows_7)
            {
                _S897 = true;
            }
            else
            {
                _S897 = x_15 >= cols_7;
            }
        }
        else
        {
            _S897 = false;
        }
        if(_S897)
        {
            n_13 = n_13 + u32(256);
            continue;
        }
        var component_2 : array<i32, i32(4)>;
        var mixed_7 : array<i32, i32(4)>;
        var _S898 : u32 = u32(_S882);
        var _S899 : i32;
        if(u32(0) < _S898)
        {
            _S899 = samples_0[from_6[u32(0)] + n_13];
        }
        else
        {
            _S899 = i32(0);
        }
        component_2[u32(0)] = _S899;
        var _S900 : i32;
        if(u32(1) < _S898)
        {
            _S900 = samples_0[from_6[u32(1)] + n_13];
        }
        else
        {
            _S900 = i32(0);
        }
        component_2[u32(1)] = _S900;
        var _S901 : i32;
        if(u32(2) < _S898)
        {
            _S901 = samples_0[from_6[u32(2)] + n_13];
        }
        else
        {
            _S901 = i32(0);
        }
        component_2[u32(2)] = _S901;
        var _S902 : i32;
        if(u32(3) < _S898)
        {
            _S902 = samples_0[from_6[u32(3)] + n_13];
        }
        else
        {
            _S902 = i32(0);
        }
        component_2[u32(3)] = _S902;
        var _S903 : vec4<i32> = array_of_operatorx5Bx5D_get_0(tiles_0[tile_13].mix_0);
        var _S904 : i32 = pick_0(_S903, u32(0));
        var _S905 : i32 = pick_0(_S903, u32(1));
        var _S906 : i32 = pick_0(_S903, u32(2));
        var _S907 : i32 = pick_0(_S903, u32(3));
        mixed_7[u32(0)] = _S904 * (((component_2[u32(0)]) >> (u32(14)))) + _S905 * (((component_2[u32(1)]) >> (u32(14)))) + _S906 * (((component_2[u32(2)]) >> (u32(14)))) + _S907 * (((component_2[u32(3)]) >> (u32(14)))) + (((i32(8192) + _S904 * (((component_2[u32(0)]) & (i32(16383)))) + _S905 * (((component_2[u32(1)]) & (i32(16383)))) + _S906 * (((component_2[u32(2)]) & (i32(16383)))) + _S907 * (((component_2[u32(3)]) & (i32(16383))))) >> (u32(14)))) + mean_3[u32(0)];
        var _S908 : vec4<i32> = array_of_operatorx5Bx5D_get_0(tiles_0[tile_13].mix_0 + u32(2));
        var _S909 : i32 = pick_0(_S908, u32(0));
        var _S910 : i32 = pick_0(_S908, u32(1));
        var _S911 : i32 = pick_0(_S908, u32(2));
        var _S912 : i32 = pick_0(_S908, u32(3));
        mixed_7[u32(1)] = _S909 * (((component_2[u32(0)]) >> (u32(14)))) + _S910 * (((component_2[u32(1)]) >> (u32(14)))) + _S911 * (((component_2[u32(2)]) >> (u32(14)))) + _S912 * (((component_2[u32(3)]) >> (u32(14)))) + (((i32(8192) + _S909 * (((component_2[u32(0)]) & (i32(16383)))) + _S910 * (((component_2[u32(1)]) & (i32(16383)))) + _S911 * (((component_2[u32(2)]) & (i32(16383)))) + _S912 * (((component_2[u32(3)]) & (i32(16383))))) >> (u32(14)))) + mean_3[u32(1)];
        var _S913 : vec4<i32> = array_of_operatorx5Bx5D_get_0(tiles_0[tile_13].mix_0 + u32(4));
        var _S914 : i32 = pick_0(_S913, u32(0));
        var _S915 : i32 = pick_0(_S913, u32(1));
        var _S916 : i32 = pick_0(_S913, u32(2));
        var _S917 : i32 = pick_0(_S913, u32(3));
        mixed_7[u32(2)] = _S914 * (((component_2[u32(0)]) >> (u32(14)))) + _S915 * (((component_2[u32(1)]) >> (u32(14)))) + _S916 * (((component_2[u32(2)]) >> (u32(14)))) + _S917 * (((component_2[u32(3)]) >> (u32(14)))) + (((i32(8192) + _S914 * (((component_2[u32(0)]) & (i32(16383)))) + _S915 * (((component_2[u32(1)]) & (i32(16383)))) + _S916 * (((component_2[u32(2)]) & (i32(16383)))) + _S917 * (((component_2[u32(3)]) & (i32(16383))))) >> (u32(14)))) + mean_3[u32(2)];
        var _S918 : vec4<i32> = array_of_operatorx5Bx5D_get_0(tiles_0[tile_13].mix_0 + u32(6));
        var _S919 : i32 = pick_0(_S918, u32(0));
        var _S920 : i32 = pick_0(_S918, u32(1));
        var _S921 : i32 = pick_0(_S918, u32(2));
        var _S922 : i32 = pick_0(_S918, u32(3));
        mixed_7[u32(3)] = _S919 * (((component_2[u32(0)]) >> (u32(14)))) + _S920 * (((component_2[u32(1)]) >> (u32(14)))) + _S921 * (((component_2[u32(2)]) >> (u32(14)))) + _S922 * (((component_2[u32(3)]) >> (u32(14)))) + (((i32(8192) + _S919 * (((component_2[u32(0)]) & (i32(16383)))) + _S920 * (((component_2[u32(1)]) & (i32(16383)))) + _S921 * (((component_2[u32(2)]) & (i32(16383)))) + _S922 * (((component_2[u32(3)]) & (i32(16383))))) >> (u32(14)))) + mean_3[u32(3)];
        if(window_3 != i32(0))
        {
            var sum_9 : array<i32, i32(4)>;
            sum_9[u32(0)] = i32(256);
            sum_9[u32(1)] = i32(256);
            sum_9[u32(2)] = i32(256);
            sum_9[u32(3)] = i32(256);
            var _S923 : u32 = tiles_0[tile_13].reduced_0 + u32(min(y_16, rows_7 - i32(1)) * reducedCols_2) + u32(min(x_15, cols_7 - i32(1)));
            var r_35 : u32 = u32(0);
            var w_8 : u32 = tiles_0[tile_13].refWeights_0;
            loop
            {
                if(r_35 < (tiles_0[tile_13].refs_0))
                {
                }
                else
                {
                    break;
                }
                var dy_2 : i32 = i32(0);
                loop
                {
                    if(dy_2 < window_3)
                    {
                    }
                    else
                    {
                        break;
                    }
                    var dx_2 : i32 = i32(0);
                    var w_9 : u32 = w_8;
                    loop
                    {
                        if(dx_2 < window_3)
                        {
                        }
                        else
                        {
                            break;
                        }
                        var _S924 : u32 = RWNarrow_operatorx5Bx5D_get_0(_S923 + r_35 * _S891 + u32(dy_2 * reducedCols_2) + u32(dx_2));
                        var _S925 : i32 = i32(_S924);
                        var _S926 : vec4<u32> = array_of_operatorx5Bx5D_get_1(w_9);
                        var _S927 : vec4<i32> = vec4<i32>(_S926);
                        var two_7 : i32 = pick_0(_S927, u32(0));
                        sum_9[u32(0)] = sum_9[u32(0)] + ((((two_7 << (u32(16)))) >> (u32(16)))) * _S925;
                        sum_9[u32(1)] = sum_9[u32(1)] + ((two_7 >> (u32(16)))) * _S925;
                        var two_8 : i32 = pick_0(_S927, u32(1));
                        sum_9[u32(2)] = sum_9[u32(2)] + ((((two_8 << (u32(16)))) >> (u32(16)))) * _S925;
                        sum_9[u32(3)] = sum_9[u32(3)] + ((two_8 >> (u32(16)))) * _S925;
                        var w_10 : u32 = w_9 + u32(1);
                        dx_2 = dx_2 + i32(1);
                        w_9 = w_10;
                    }
                    dy_2 = dy_2 + i32(1);
                    w_8 = w_9;
                }
                r_35 = r_35 + u32(1);
            }
            var _S928 : i32 = - _S885;
            mixed_7[u32(0)] = mixed_7[u32(0)] + rounded_0(((sum_9[u32(0)]) >> (u32(9))), _S928);
            mixed_7[u32(1)] = mixed_7[u32(1)] + rounded_0(((sum_9[u32(1)]) >> (u32(9))), _S928);
            mixed_7[u32(2)] = mixed_7[u32(2)] + rounded_0(((sum_9[u32(2)]) >> (u32(9))), _S928);
            mixed_7[u32(3)] = mixed_7[u32(3)] + rounded_0(((sum_9[u32(3)]) >> (u32(9))), _S928);
        }
        var _S929 : u32 = u32(_S883);
        if(u32(0) < _S929)
        {
            if(_S888)
            {
                samples_0[_S884 + n_13] = mixed_7[u32(0)];
            }
            else
            {
                store_pixel_0(tile_13, u32(0), y_16, x_15, to_pixel_0(mixed_7[u32(0)], _S885, _S886, _S887));
            }
        }
        if(u32(1) < _S929)
        {
            if(_S888)
            {
                samples_0[_S884 + area_5 + n_13] = mixed_7[u32(1)];
            }
            else
            {
                store_pixel_0(tile_13, u32(1), y_16, x_15, to_pixel_0(mixed_7[u32(1)], _S885, _S886, _S887));
            }
        }
        if(u32(2) < _S929)
        {
            if(_S888)
            {
                samples_0[_S884 + _S892 + n_13] = mixed_7[u32(2)];
            }
            else
            {
                store_pixel_0(tile_13, u32(2), y_16, x_15, to_pixel_0(mixed_7[u32(2)], _S885, _S886, _S887));
            }
        }
        if(u32(3) < _S929)
        {
            if(_S888)
            {
                samples_0[_S884 + _S893 + n_13] = mixed_7[u32(3)];
            }
            else
            {
                store_pixel_0(tile_13, u32(3), y_16, x_15, to_pixel_0(mixed_7[u32(3)], _S885, _S886, _S887));
            }
        }
        n_13 = n_13 + u32(256);
    }
    return;
}

fn mix_part_3( tile_14 : u32,  first_15 : u32,  i_23 : u32)
{
    var _S930 : i32 = tiles_0[tile_14].components_0;
    var _S931 : i32 = tiles_0[tile_14].bands_0;
    var rows_8 : i32 = tiles_0[tile_14].rows_0;
    var cols_8 : i32 = tiles_0[tile_14].cols_0;
    var paddedCols_4 : i32 = tiles_0[tile_14].paddedCols_0;
    var area_6 : u32 = u32(tiles_0[tile_14].paddedRows_0 * tiles_0[tile_14].paddedCols_0);
    var _S932 : u32 = tiles_0[tile_14].depthStart_0[i32(0)];
    var _S933 : i32 = tiles_0[tile_14].pixelShift_0;
    var _S934 : i32 = tiles_0[tile_14].minPixel_0;
    var _S935 : i32 = tiles_0[tile_14].maxPixel_0;
    var _S936 : bool = (tiles_0[tile_14].aligned_0) != i32(0);
    var _S937 : u32 = min(first_15 + u32(4096), area_6);
    var window_4 : i32 = i32(tiles_0[tile_14].window_0);
    var _S938 : i32 = (window_4 | (i32(1)));
    var reducedCols_3 : i32 = tiles_0[tile_14].cols_0 + _S938 - i32(1);
    var _S939 : u32 = u32((tiles_0[tile_14].rows_0 + _S938 - i32(1)) * reducedCols_3);
    var mean_4 : array<i32, i32(2)>;
    var from_7 : array<u32, i32(2)>;
    var n_14 : u32;
    if((((((tiles_0[tile_14].filtered_0[i32(0)]) >> (u32(0)))) & (u32(1)))) != u32(0))
    {
        n_14 = tiles_0[tile_14].coefs_0;
    }
    else
    {
        n_14 = _S932;
    }
    from_7[u32(0)] = n_14;
    mean_4[u32(0)] = tiles_0[tile_14].mean_0[u32(0)];
    if((((((tiles_0[tile_14].filtered_0[i32(0)]) >> (u32(1)))) & (u32(1)))) != u32(0))
    {
        n_14 = tiles_0[tile_14].coefs_0;
    }
    else
    {
        n_14 = _S932;
    }
    from_7[u32(1)] = area_6 + n_14;
    mean_4[u32(1)] = tiles_0[tile_14].mean_0[u32(1)];
    n_14 = first_15 + i_23;
    loop
    {
        if(n_14 < _S937)
        {
        }
        else
        {
            break;
        }
        var _S940 : u32 = u32(paddedCols_4);
        var _S941 : u32 = n_14 / _S940;
        var y_17 : i32 = i32(_S941);
        var _S942 : u32 = n_14 % _S940;
        var x_16 : i32 = i32(_S942);
        var _S943 : bool;
        if(!_S936)
        {
            if(y_17 >= rows_8)
            {
                _S943 = true;
            }
            else
            {
                _S943 = x_16 >= cols_8;
            }
        }
        else
        {
            _S943 = false;
        }
        if(_S943)
        {
            n_14 = n_14 + u32(256);
            continue;
        }
        var component_3 : array<i32, i32(2)>;
        var mixed_8 : array<i32, i32(2)>;
        var _S944 : u32 = u32(_S930);
        var _S945 : i32;
        if(u32(0) < _S944)
        {
            _S945 = samples_0[from_7[u32(0)] + n_14];
        }
        else
        {
            _S945 = i32(0);
        }
        component_3[u32(0)] = _S945;
        var _S946 : i32;
        if(u32(1) < _S944)
        {
            _S946 = samples_0[from_7[u32(1)] + n_14];
        }
        else
        {
            _S946 = i32(0);
        }
        component_3[u32(1)] = _S946;
        var _S947 : vec4<i32> = array_of_operatorx5Bx5D_get_0(tiles_0[tile_14].mix_0);
        var _S948 : i32 = pick_0(_S947, u32(0));
        var _S949 : i32 = pick_0(_S947, u32(1));
        mixed_8[u32(0)] = _S948 * (((component_3[u32(0)]) >> (u32(14)))) + _S949 * (((component_3[u32(1)]) >> (u32(14)))) + (((i32(8192) + _S948 * (((component_3[u32(0)]) & (i32(16383)))) + _S949 * (((component_3[u32(1)]) & (i32(16383))))) >> (u32(14)))) + mean_4[u32(0)];
        var _S950 : vec4<i32> = array_of_operatorx5Bx5D_get_0(tiles_0[tile_14].mix_0 + u32(2));
        var _S951 : i32 = pick_0(_S950, u32(0));
        var _S952 : i32 = pick_0(_S950, u32(1));
        mixed_8[u32(1)] = _S951 * (((component_3[u32(0)]) >> (u32(14)))) + _S952 * (((component_3[u32(1)]) >> (u32(14)))) + (((i32(8192) + _S951 * (((component_3[u32(0)]) & (i32(16383)))) + _S952 * (((component_3[u32(1)]) & (i32(16383))))) >> (u32(14)))) + mean_4[u32(1)];
        if(window_4 != i32(0))
        {
            var sum_10 : array<i32, i32(2)>;
            sum_10[u32(0)] = i32(256);
            sum_10[u32(1)] = i32(256);
            var _S953 : u32 = tiles_0[tile_14].reduced_0 + u32(min(y_17, rows_8 - i32(1)) * reducedCols_3) + u32(min(x_16, cols_8 - i32(1)));
            var r_36 : u32 = u32(0);
            var w_11 : u32 = tiles_0[tile_14].refWeights_0;
            loop
            {
                if(r_36 < (tiles_0[tile_14].refs_0))
                {
                }
                else
                {
                    break;
                }
                var dy_3 : i32 = i32(0);
                loop
                {
                    if(dy_3 < window_4)
                    {
                    }
                    else
                    {
                        break;
                    }
                    var dx_3 : i32 = i32(0);
                    var w_12 : u32 = w_11;
                    loop
                    {
                        if(dx_3 < window_4)
                        {
                        }
                        else
                        {
                            break;
                        }
                        var _S954 : u32 = RWNarrow_operatorx5Bx5D_get_0(_S953 + r_36 * _S939 + u32(dy_3 * reducedCols_3) + u32(dx_3));
                        var _S955 : i32 = i32(_S954);
                        var _S956 : vec4<u32> = array_of_operatorx5Bx5D_get_1(w_12);
                        var two_9 : i32 = pick_0(vec4<i32>(_S956), u32(0));
                        sum_10[u32(0)] = sum_10[u32(0)] + ((((two_9 << (u32(16)))) >> (u32(16)))) * _S955;
                        sum_10[u32(1)] = sum_10[u32(1)] + ((two_9 >> (u32(16)))) * _S955;
                        var w_13 : u32 = w_12 + u32(1);
                        dx_3 = dx_3 + i32(1);
                        w_12 = w_13;
                    }
                    dy_3 = dy_3 + i32(1);
                    w_11 = w_12;
                }
                r_36 = r_36 + u32(1);
            }
            var _S957 : i32 = - _S933;
            mixed_8[u32(0)] = mixed_8[u32(0)] + rounded_0(((sum_10[u32(0)]) >> (u32(9))), _S957);
            mixed_8[u32(1)] = mixed_8[u32(1)] + rounded_0(((sum_10[u32(1)]) >> (u32(9))), _S957);
        }
        var _S958 : u32 = u32(_S931);
        if(u32(0) < _S958)
        {
            if(_S936)
            {
                samples_0[_S932 + n_14] = mixed_8[u32(0)];
            }
            else
            {
                store_pixel_0(tile_14, u32(0), y_17, x_16, to_pixel_0(mixed_8[u32(0)], _S933, _S934, _S935));
            }
        }
        if(u32(1) < _S958)
        {
            if(_S936)
            {
                samples_0[_S932 + area_6 + n_14] = mixed_8[u32(1)];
            }
            else
            {
                store_pixel_0(tile_14, u32(1), y_17, x_16, to_pixel_0(mixed_8[u32(1)], _S933, _S934, _S935));
            }
        }
        n_14 = n_14 + u32(256);
    }
    return;
}

fn mix_part_4( tile_15 : u32,  first_16 : u32,  i_24 : u32)
{
    var _S959 : i32 = tiles_0[tile_15].components_0;
    var _S960 : i32 = tiles_0[tile_15].bands_0;
    var rows_9 : i32 = tiles_0[tile_15].rows_0;
    var cols_9 : i32 = tiles_0[tile_15].cols_0;
    var paddedCols_5 : i32 = tiles_0[tile_15].paddedCols_0;
    var _S961 : u32 = tiles_0[tile_15].depthStart_0[i32(0)];
    var _S962 : i32 = tiles_0[tile_15].pixelShift_0;
    var _S963 : i32 = tiles_0[tile_15].minPixel_0;
    var _S964 : i32 = tiles_0[tile_15].maxPixel_0;
    var _S965 : bool = (tiles_0[tile_15].aligned_0) != i32(0);
    var _S966 : u32 = min(first_16 + u32(4096), u32(tiles_0[tile_15].paddedRows_0 * tiles_0[tile_15].paddedCols_0));
    var window_5 : i32 = i32(tiles_0[tile_15].window_0);
    var _S967 : i32 = (window_5 | (i32(1)));
    var reducedCols_4 : i32 = tiles_0[tile_15].cols_0 + _S967 - i32(1);
    var _S968 : u32 = u32((tiles_0[tile_15].rows_0 + _S967 - i32(1)) * reducedCols_4);
    var mean_5 : array<i32, i32(1)>;
    var from_8 : array<u32, i32(1)>;
    var n_15 : u32;
    if((((((tiles_0[tile_15].filtered_0[i32(0)]) >> (u32(0)))) & (u32(1)))) != u32(0))
    {
        n_15 = tiles_0[tile_15].coefs_0;
    }
    else
    {
        n_15 = _S961;
    }
    from_8[u32(0)] = n_15;
    mean_5[u32(0)] = tiles_0[tile_15].mean_0[u32(0)];
    n_15 = first_16 + i_24;
    loop
    {
        if(n_15 < _S966)
        {
        }
        else
        {
            break;
        }
        var _S969 : u32 = u32(paddedCols_5);
        var _S970 : u32 = n_15 / _S969;
        var y_18 : i32 = i32(_S970);
        var _S971 : u32 = n_15 % _S969;
        var x_17 : i32 = i32(_S971);
        var _S972 : bool;
        if(!_S965)
        {
            if(y_18 >= rows_9)
            {
                _S972 = true;
            }
            else
            {
                _S972 = x_17 >= cols_9;
            }
        }
        else
        {
            _S972 = false;
        }
        if(_S972)
        {
            n_15 = n_15 + u32(256);
            continue;
        }
        var component_4 : array<i32, i32(1)>;
        var mixed_9 : array<i32, i32(1)>;
        var _S973 : i32;
        if(u32(0) < u32(_S959))
        {
            _S973 = samples_0[from_8[u32(0)] + n_15];
        }
        else
        {
            _S973 = i32(0);
        }
        component_4[u32(0)] = _S973;
        var _S974 : i32 = pick_0(array_of_operatorx5Bx5D_get_0(tiles_0[tile_15].mix_0), u32(0));
        mixed_9[u32(0)] = _S974 * (((component_4[u32(0)]) >> (u32(14)))) + (((i32(8192) + _S974 * (((component_4[u32(0)]) & (i32(16383))))) >> (u32(14)))) + mean_5[u32(0)];
        if(window_5 != i32(0))
        {
            var sum_11 : array<i32, i32(1)>;
            sum_11[u32(0)] = i32(256);
            var _S975 : u32 = tiles_0[tile_15].reduced_0 + u32(min(y_18, rows_9 - i32(1)) * reducedCols_4) + u32(min(x_17, cols_9 - i32(1)));
            var r_37 : u32 = u32(0);
            var w_14 : u32 = tiles_0[tile_15].refWeights_0;
            loop
            {
                if(r_37 < (tiles_0[tile_15].refs_0))
                {
                }
                else
                {
                    break;
                }
                var dy_4 : i32 = i32(0);
                loop
                {
                    if(dy_4 < window_5)
                    {
                    }
                    else
                    {
                        break;
                    }
                    var dx_4 : i32 = i32(0);
                    var w_15 : u32 = w_14;
                    loop
                    {
                        if(dx_4 < window_5)
                        {
                        }
                        else
                        {
                            break;
                        }
                        var _S976 : u32 = RWNarrow_operatorx5Bx5D_get_0(_S975 + r_37 * _S968 + u32(dy_4 * reducedCols_4) + u32(dx_4));
                        var _S977 : i32 = i32(_S976);
                        var _S978 : vec4<u32> = array_of_operatorx5Bx5D_get_1(w_15);
                        sum_11[u32(0)] = sum_11[u32(0)] + (((((pick_0(vec4<i32>(_S978), u32(0))) << (u32(16)))) >> (u32(16)))) * _S977;
                        var w_16 : u32 = w_15 + u32(1);
                        dx_4 = dx_4 + i32(1);
                        w_15 = w_16;
                    }
                    dy_4 = dy_4 + i32(1);
                    w_14 = w_15;
                }
                r_37 = r_37 + u32(1);
            }
            mixed_9[u32(0)] = mixed_9[u32(0)] + rounded_0(((sum_11[u32(0)]) >> (u32(9))), - _S962);
        }
        if(u32(0) < u32(_S960))
        {
            if(_S965)
            {
                samples_0[_S961 + n_15] = mixed_9[u32(0)];
            }
            else
            {
                store_pixel_0(tile_15, u32(0), y_18, x_17, to_pixel_0(mixed_9[u32(0)], _S962, _S963, _S964));
            }
        }
        n_15 = n_15 + u32(256);
    }
    return;
}

struct wavelet_ref_0
{
     plane_1 : u32,
     stride_3 : i32,
     rows_10 : i32,
     cols_10 : i32,
     repeat_1 : i32,
     top_2 : i32,
     left_7 : i32,
     ratio_0 : i32,
     centerRow_0 : i32,
     centerCol_0 : i32,
     reduced_1 : u32,
     reducedRows_0 : i32,
     reducedCols_5 : i32,
};

fn array_of_operatorx5Bx5D_get_2( i_25 : u32) -> wavelet_ref_0
{
    var _S979 : u32 = i_25 * u32(52);
    var _S980 : u32 = arrays_0[(_S979)/4];
    var _S981 : u32 = arrays_0[(_S979 + u32(4))/4];
    var _S982 : i32 = bitcast<i32>(_S981);
    var _S983 : u32 = arrays_0[(_S979 + u32(8))/4];
    var _S984 : i32 = bitcast<i32>(_S983);
    var _S985 : u32 = arrays_0[(_S979 + u32(12))/4];
    var _S986 : i32 = bitcast<i32>(_S985);
    var _S987 : u32 = arrays_0[(_S979 + u32(16))/4];
    var _S988 : i32 = bitcast<i32>(_S987);
    var _S989 : u32 = arrays_0[(_S979 + u32(20))/4];
    var _S990 : i32 = bitcast<i32>(_S989);
    var _S991 : u32 = arrays_0[(_S979 + u32(24))/4];
    var _S992 : i32 = bitcast<i32>(_S991);
    var _S993 : u32 = arrays_0[(_S979 + u32(28))/4];
    var _S994 : i32 = bitcast<i32>(_S993);
    var _S995 : u32 = arrays_0[(_S979 + u32(32))/4];
    var _S996 : i32 = bitcast<i32>(_S995);
    var _S997 : u32 = arrays_0[(_S979 + u32(36))/4];
    var _S998 : i32 = bitcast<i32>(_S997);
    var _S999 : u32 = arrays_0[(_S979 + u32(40))/4];
    var _S1000 : u32 = arrays_0[(_S979 + u32(44))/4];
    var _S1001 : i32 = bitcast<i32>(_S1000);
    var _S1002 : u32 = arrays_0[(_S979 + u32(48))/4];
    var _S1003 : wavelet_ref_0 = wavelet_ref_0( _S980, _S982, _S984, _S986, _S988, _S990, _S992, _S994, _S996, _S998, _S999, _S1001, bitcast<i32>(_S1002) );
    return _S1003;
}

fn array_of_operatorx5Bx5D_get_3( i_26 : u32) -> u32
{
    var _S1004 : u32 = arrays_0[(i_26 * u32(4))/4];
    return _S1004;
}

fn own_memory_store_0( at_10 : u32,  v_31 : i32)
{
    samples_0[at_10] = v_31;
    return;
}

fn wave_up_0( i_27 : u32,  tile_16 : u32,  c_9 : u32,  depth_3 : u32,  left_8 : i32)
{
    var _S1005 : column_of_0 = column_of_x24init_1(i_27, tile_16, c_9, depth_3, left_8);
    var col_3 : column_of_0 = _S1005;
    var _S1006 : i32 = min(i32(64), col_3.stride_0 - left_8);
    var _S1007 : i32 = i32(i_27);
    var r_38 : i32;
    if(_S1007 >= _S1006)
    {
        r_38 = i32(1);
    }
    else
    {
        r_38 = i32(0);
    }
    var _S1008 : i32 = _S1007 - r_38 * _S1006;
    var _S1009 : u32 = tiles_0[tile_16].depthStart_0[depth_3] + c_9 * u32(4) * u32(col_3.rows_1) * u32(col_3.stride_0) + u32(i32(2) * left_8);
    var p_18 : i32 = i32(0);
    loop
    {
        if(p_18 < (((tiles_0[tile_16].paddedRows_0) >> ((depth_3 + u32(1))))))
        {
        }
        else
        {
            break;
        }
        column_of_move_2(&(col_3), p_18, p_18 == i32(0));
        column_of_give_1(col_3);
        workgroupBarrier();
        if(_S1008 < _S1006)
        {
            var o_6 : vec2<i32> = pair_at_1(r_38, _S1008);
            var at_11 : u32 = _S1009 + u32((i32(2) * p_18 + r_38) * i32(2) * col_3.stride_0) + u32(i32(2) * _S1008);
            own_memory_store_0(at_11, o_6.x);
            own_memory_store_0(at_11 + u32(1), o_6.y);
        }
        workgroupBarrier();
        p_18 = p_18 + i32(1);
    }
    return;
}

struct component_job_0
{
     tile_17 : u32,
     component_5 : u32,
     left_9 : i32,
};

fn job_at_0( kernel_0 : u32,  number_0 : u32) -> u32
{
    return jobs_0[jobs_0[kernel_0] + number_0];
}

fn tile_of_0( job_0 : u32) -> u32
{
    return (job_0 & (u32(65535)));
}

fn plane_of_0( job_1 : u32) -> u32
{
    return (((job_1 >> (u32(16)))) & (u32(15)));
}

fn part_of_0( job_2 : u32) -> u32
{
    return (((job_2 >> (u32(20)))) & (u32(2047)));
}

fn component_job_at_0( kernel_1 : u32,  number_1 : u32) -> component_job_0
{
    var job_3 : u32 = job_at_0(kernel_1, number_1);
    var j_10 : component_job_0;
    j_10.tile_17 = tile_of_0(job_3);
    j_10.component_5 = plane_of_0(job_3);
    j_10.left_9 = i32(u32(i32(part_of_0(job_3))) * u32(128));
    return j_10;
}

fn wave_up_1( i_28 : u32,  tile_18 : u32,  c_10 : u32,  depth_4 : u32,  left_10 : i32)
{
    var _S1010 : column_of_0 = column_of_x24init_1(i_28, tile_18, c_10, depth_4, left_10);
    var col_4 : column_of_0 = _S1010;
    var _S1011 : i32 = min(i32(64), col_4.stride_0 - left_10);
    var _S1012 : i32 = i32(i_28);
    var r_39 : i32;
    if(_S1012 >= _S1011)
    {
        r_39 = i32(1);
    }
    else
    {
        r_39 = i32(0);
    }
    var _S1013 : i32 = _S1012 - r_39 * _S1011;
    var _S1014 : u32 = tiles_0[tile_18].depthStart_0[depth_4] + c_10 * u32(4) * u32(col_4.rows_1) * u32(col_4.stride_0) + u32(i32(2) * left_10);
    var p_19 : i32 = i32(0);
    loop
    {
        if(p_19 < (((tiles_0[tile_18].paddedRows_0) >> ((depth_4 + u32(1))))))
        {
        }
        else
        {
            break;
        }
        column_of_move_1(&(col_4), p_19, p_19 == i32(0));
        column_of_give_2(col_4);
        workgroupBarrier();
        if(_S1013 < _S1011)
        {
            var o_7 : vec2<i32> = pair_at_0(r_39, _S1013);
            var at_12 : u32 = _S1014 + u32((i32(2) * p_19 + r_39) * i32(2) * col_4.stride_0) + u32(i32(2) * _S1013);
            own_memory_store_0(at_12, o_7.x);
            own_memory_store_0(at_12 + u32(1), o_7.y);
        }
        workgroupBarrier();
        p_19 = p_19 + i32(1);
    }
    return;
}

fn wave_up_any_0( i_29 : u32,  number_2 : u32)
{
    var j_11 : component_job_0 = component_job_at_0(u32(4), number_2);
    if((((((tiles_0[j_11.tile_17].filtered_0[i32(1)]) >> ((j_11.component_5)))) & (u32(1)))) != u32(0))
    {
        wave_up_smooth_0(i_29, j_11.tile_17, j_11.component_5, j_11.left_9 / i32(2));
    }
    else
    {
        wave_up_1(i_29, j_11.tile_17, j_11.component_5, u32(1), j_11.left_9 / i32(2));
    }
    return;
}

fn wave_up_any_1( i_30 : u32,  number_3 : u32)
{
    var j_12 : component_job_0 = component_job_at_0(u32(3), number_3);
    if((((((tiles_0[j_12.tile_17].filtered_0[i32(2)]) >> ((j_12.component_5)))) & (u32(1)))) != u32(0))
    {
        wave_up_smooth_1(i_30, j_12.tile_17, j_12.component_5, j_12.left_9 / i32(2));
    }
    else
    {
        wave_up_1(i_30, j_12.tile_17, j_12.component_5, u32(2), j_12.left_9 / i32(2));
    }
    return;
}

fn shared_memory_store_0( at_13 : u32,  v_32 : i32)
{
    samples_0[at_13] = v_32;
    return;
}

fn wave_up_2( i_31 : u32,  tile_19 : u32,  c_11 : u32,  depth_5 : u32,  left_11 : i32)
{
    var _S1015 : column_of_0 = column_of_x24init_2(i_31, tile_19, c_11, depth_5, left_11);
    var col_5 : column_of_0 = _S1015;
    var _S1016 : i32 = min(i32(32), col_5.stride_0 - left_11);
    var _S1017 : i32 = i32(i_31);
    var r_40 : i32;
    if(_S1017 >= _S1016)
    {
        r_40 = i32(1);
    }
    else
    {
        r_40 = i32(0);
    }
    var _S1018 : i32 = _S1017 - r_40 * _S1016;
    var _S1019 : u32 = tiles_0[tile_19].depthStart_0[depth_5] + c_11 * u32(4) * u32(col_5.rows_1) * u32(col_5.stride_0) + u32(i32(2) * left_11);
    var p_20 : i32 = i32(0);
    loop
    {
        if(p_20 < (((tiles_0[tile_19].paddedRows_0) >> ((depth_5 + u32(1))))))
        {
        }
        else
        {
            break;
        }
        column_of_move_3(&(col_5), p_20, p_20 == i32(0));
        column_of_give_3(col_5);
        workgroupBarrier();
        if(_S1018 < _S1016)
        {
            var o_8 : vec2<i32> = pair_at_0(r_40, _S1018);
            var at_14 : u32 = _S1019 + u32((i32(2) * p_20 + r_40) * i32(2) * col_5.stride_0) + u32(i32(2) * _S1018);
            shared_memory_store_0(at_14, o_8.x);
            shared_memory_store_0(at_14 + u32(1), o_8.y);
        }
        workgroupBarrier();
        p_20 = p_20 + i32(1);
    }
    return;
}

struct wavelet_strip_0
{
     word_0 : u32,
     bytes_0 : u32,
     lanes_0 : u32,
     components_4 : u32,
     rows_11 : u32,
     cols_11 : u32,
     depths_1 : u32,
     pair_0 : u32,
     low_3 : u32,
     tile_20 : u32,
     index_0 : u32,
     parts_0 : u32,
};

fn RWNarrow_operatorx5Bx5D_get_1( _S1020 : u32) -> u32
{
    var a_43 : u32 = _S1020 * u32(2);
    var _S1021 : u32 = atomicLoad(&(contexts_word_0[(a_43 >> (u32(2)))]));
    return (((_S1021 >> ((((a_43 & (u32(3)))) * u32(8))))) & ((narrow_mask_0())));
}

fn byte_of_0( v_33 : u32,  i_32 : u32) -> i32
{
    return (i32((v_33 << ((u32(24) - u32(8) * i_32)))) >> (u32(24)));
}

fn scaled_0( r_41 : i32,  step_0 : i32,  shift_9 : i32) -> i32
{
    return ((((r_41 >> (u32(11)))) * step_0 + (((((r_41 & (i32(2047)))) * step_0 + ((i32(1) << (u32(shift_9 - i32(1)))))) >> (u32(11))))) >> (u32(shift_9 - i32(11))));
}

fn coefficient_0( level_0 : u32,  context_6 : u32,  step_1 : u32) -> i32
{
    var v_34 : u32 = (level_0 & (u32(32767)));
    if(v_34 == u32(0))
    {
        return i32(0);
    }
    var r_42 : i32 = i32(u32(64) * v_34) + byte_of_0(tables_0[i32(0)].offsets_0[((((context_6 >> (u32(6)))) & (u32(1)))) * u32(16) + ((context_6 & (u32(63)))) / u32(4)], min(((v_34 + u32(1)) >> (u32(1))), u32(3)) - u32(1));
    var _S1022 : i32;
    if(((level_0 & (u32(32768)))) != u32(0))
    {
        _S1022 = - r_42;
    }
    else
    {
        _S1022 = r_42;
    }
    return scaled_0(_S1022, i32((step_1 & (u32(65535)))), i32((step_1 >> (u32(16)))));
}

struct wide_words_0
{
     low_4 : u32,
     high_3 : u32,
};

struct int64_t_0
{
     v_35 : wide_words_0,
};

fn wide_words_x24init_0( low_5 : u32,  high_4 : u32) -> wide_words_0
{
    var _S1023 : wide_words_0;
    _S1023.low_4 = low_5;
    _S1023.high_3 = high_4;
    return _S1023;
}

fn int64_t_x24init_0( n_16 : u32) -> int64_t_0
{
    var _S1024 : int64_t_0;
    _S1024.v_35 = wide_words_x24init_0(n_16, u32(0));
    return _S1024;
}

fn int64_t_x24init_1( n_17 : i32) -> int64_t_0
{
    var _S1025 : int64_t_0;
    _S1025.v_35 = wide_words_x24init_0(u32(n_17), u32((n_17 >> (u32(31)))));
    return _S1025;
}

fn wide_words_left_0( this_21 : wide_words_0,  n_18 : u32) -> wide_words_0
{
    var _S1026 : wide_words_0;
    if(n_18 >= u32(32))
    {
        _S1026 = wide_words_x24init_0(u32(0), ((this_21.low_4) << ((n_18 - u32(32)))));
    }
    else
    {
        if(n_18 == u32(0))
        {
            _S1026 = this_21;
        }
        else
        {
            _S1026 = wide_words_x24init_0(((this_21.low_4) << (n_18)), ((((this_21.high_3) << (n_18))) | ((((this_21.low_4) >> ((u32(32) - n_18)))))));
        }
    }
    return _S1026;
}

fn int64_t_x24init_2( v_36 : wide_words_0) -> int64_t_0
{
    var _S1027 : int64_t_0;
    _S1027.v_35 = v_36;
    return _S1027;
}

fn x3Cx3C_0( a_44 : int64_t_0,  n_19 : u32) -> int64_t_0
{
    return int64_t_x24init_2(wide_words_left_0(a_44.v_35, n_19));
}

fn wide_words_times_0( this_22 : wide_words_0,  b_40 : wide_words_0) -> wide_words_0
{
    var al_0 : u32 = ((this_22.low_4) & (u32(65535)));
    var ah_0 : u32 = ((this_22.low_4) >> (u32(16)));
    var bl_0 : u32 = ((b_40.low_4) & (u32(65535)));
    var bh_0 : u32 = ((b_40.low_4) >> (u32(16)));
    var first_17 : u32 = al_0 * bl_0;
    var second_2 : u32 = ah_0 * bl_0 + ((first_17 >> (u32(16))));
    var third_0 : u32 = al_0 * bh_0 + ((second_2 & (u32(65535))));
    return wide_words_x24init_0((((third_0 << (u32(16)))) | (((first_17 & (u32(65535)))))), ah_0 * bh_0 + ((second_2 >> (u32(16)))) + ((third_0 >> (u32(16)))) + this_22.low_4 * b_40.high_3 + this_22.high_3 * b_40.low_4);
}

fn x2A_0( a_45 : int64_t_0,  b_41 : int64_t_0) -> int64_t_0
{
    return int64_t_x24init_2(wide_words_times_0(a_45.v_35, b_41.v_35));
}

fn wide_words_plus_0( this_23 : wide_words_0,  b_42 : wide_words_0) -> wide_words_0
{
    var sum_12 : u32 = this_23.low_4 + b_42.low_4;
    var _S1028 : u32 = this_23.high_3 + b_42.high_3;
    var _S1029 : u32;
    if(sum_12 < (this_23.low_4))
    {
        _S1029 = u32(1);
    }
    else
    {
        _S1029 = u32(0);
    }
    return wide_words_x24init_0(sum_12, _S1028 + _S1029);
}

fn x2B_0( a_46 : int64_t_0,  b_43 : int64_t_0) -> int64_t_0
{
    return int64_t_x24init_2(wide_words_plus_0(a_46.v_35, b_43.v_35));
}

fn wide_words_right_0( this_24 : wide_words_0,  n_20 : u32,  sign_0 : u32) -> wide_words_0
{
    var _S1030 : wide_words_0;
    if(n_20 > u32(32))
    {
        _S1030 = wide_words_x24init_0(((((this_24.high_3) >> ((n_20 - u32(32))))) | (((sign_0 << ((u32(64) - n_20)))))), sign_0);
    }
    else
    {
        if(n_20 == u32(32))
        {
            _S1030 = wide_words_x24init_0(this_24.high_3, sign_0);
        }
        else
        {
            if(n_20 == u32(0))
            {
                _S1030 = this_24;
            }
            else
            {
                var _S1031 : u32 = u32(32) - n_20;
                _S1030 = wide_words_x24init_0(((((this_24.low_4) >> (n_20))) | ((((this_24.high_3) << (_S1031))))), ((((this_24.high_3) >> (n_20))) | (((sign_0 << (_S1031))))));
            }
        }
    }
    return _S1030;
}

fn x3Ex3E_0( a_47 : int64_t_0,  n_21 : u32) -> int64_t_0
{
    return int64_t_x24init_2(wide_words_right_0(a_47.v_35, n_21, u32((i32(a_47.v_35.high_3) >> (u32(31))))));
}

fn int_x24init_0( n_22 : int64_t_0) -> i32
{
    return i32(n_22.v_35.low_4);
}

fn coefficients_0( s_2 : wavelet_strip_0,  i_33 : u32)
{
    var n_23 : u32;
    var _S1032 : u32 = u32(tiles_0[s_2.tile_20].paddedCols_0);
    var _S1033 : u32 = tiles_0[s_2.tile_20].classMix_0;
    var _S1034 : u32 = s_2.index_0 * u32(128);
    var _S1035 : u32 = s_2.components_4 * (((s_2.rows_11) >> ((s_2.depths_1))));
    var _S1036 : u32 = ((s_2.cols_11) >> ((s_2.depths_1)));
    var _S1037 : u32 = s_2.pair_0 + _S1035 * ((_S1036 + u32(1)) / u32(2));
    var depth_6 : i32 = i32(s_2.depths_1) - i32(1);
    var at_15 : u32 = _S1037;
    loop
    {
        if(depth_6 >= i32(0))
        {
        }
        else
        {
            break;
        }
        var _S1038 : u32 = u32(depth_6 + i32(1));
        var rows_12 : u32 = ((s_2.rows_11) >> (_S1038));
        var cols_12 : u32 = ((s_2.cols_11) >> (_S1038));
        var tileCols_0 : u32 = (_S1032 >> (_S1038));
        var left_12 : u32 = (_S1034 >> (_S1038));
        var pairs_3 : u32 = (cols_12 + u32(1)) / u32(2);
        var _S1039 : u32 = rows_12 * pairs_3;
        var _S1040 : u32 = tiles_0[s_2.tile_20].coefs_0 + s_2.components_4 * rows_12 * tileCols_0 + left_12;
        if(depth_6 == i32(0))
        {
            n_23 = u32(16) * u32(tiles_0[s_2.tile_20].classes_0);
        }
        else
        {
            n_23 = u32(0);
        }
        var _S1041 : u32 = _S1033 + n_23;
        var o_9 : u32 = u32(0);
        loop
        {
            if(o_9 < u32(3))
            {
            }
            else
            {
                break;
            }
            var _S1042 : u32 = tiles_0[s_2.tile_20].highStep_0[u32(i32(2) * depth_6) + o_9 / u32(2)];
            var n_24 : u32 = i_33;
            loop
            {
                if(n_24 < _S1039)
                {
                }
                else
                {
                    break;
                }
                var y_19 : u32 = n_24 / pairs_3;
                var x_18 : u32 = n_24 % pairs_3;
                var v_37 : array<vec2<i32>, i32(8)>;
                var _S1043 : vec2<i32> = vec2<i32>(i32(0));
                v_37[u32(0)] = _S1043;
                var _S1044 : bool = u32(0) < (s_2.components_4);
                var pair_1 : u32;
                if(_S1044)
                {
                    pair_1 = levels_0[at_15 + n_24];
                }
                else
                {
                    pair_1 = u32(0);
                }
                var any_0 : u32 = (u32(0) | (pair_1));
                if(pair_1 != u32(0))
                {
                    var _S1045 : u32 = RWNarrow_operatorx5Bx5D_get_1(at_15 + n_24);
                    v_37[u32(0)][i32(0)] = coefficient_0((pair_1 & (u32(65535))), (_S1045 & (u32(255))), _S1042);
                    v_37[u32(0)][i32(1)] = coefficient_0((pair_1 >> (u32(16))), (_S1045 >> (u32(8))), _S1042);
                }
                v_37[u32(1)] = _S1043;
                var _S1046 : bool = u32(1) < (s_2.components_4);
                var pair_2 : u32;
                if(_S1046)
                {
                    pair_2 = levels_0[at_15 + _S1039 + n_24];
                }
                else
                {
                    pair_2 = u32(0);
                }
                var any_1 : u32 = (any_0 | (pair_2));
                if(pair_2 != u32(0))
                {
                    var _S1047 : u32 = RWNarrow_operatorx5Bx5D_get_1(at_15 + _S1039 + n_24);
                    v_37[u32(1)][i32(0)] = coefficient_0((pair_2 & (u32(65535))), (_S1047 & (u32(255))), _S1042);
                    v_37[u32(1)][i32(1)] = coefficient_0((pair_2 >> (u32(16))), (_S1047 >> (u32(8))), _S1042);
                }
                v_37[u32(2)] = _S1043;
                var _S1048 : bool = u32(2) < (s_2.components_4);
                var pair_3 : u32;
                if(_S1048)
                {
                    pair_3 = levels_0[at_15 + u32(2) * _S1039 + n_24];
                }
                else
                {
                    pair_3 = u32(0);
                }
                var any_2 : u32 = (any_1 | (pair_3));
                if(pair_3 != u32(0))
                {
                    var _S1049 : u32 = RWNarrow_operatorx5Bx5D_get_1(at_15 + u32(2) * _S1039 + n_24);
                    v_37[u32(2)][i32(0)] = coefficient_0((pair_3 & (u32(65535))), (_S1049 & (u32(255))), _S1042);
                    v_37[u32(2)][i32(1)] = coefficient_0((pair_3 >> (u32(16))), (_S1049 >> (u32(8))), _S1042);
                }
                v_37[u32(3)] = _S1043;
                var _S1050 : bool = u32(3) < (s_2.components_4);
                var pair_4 : u32;
                if(_S1050)
                {
                    pair_4 = levels_0[at_15 + u32(3) * _S1039 + n_24];
                }
                else
                {
                    pair_4 = u32(0);
                }
                var any_3 : u32 = (any_2 | (pair_4));
                if(pair_4 != u32(0))
                {
                    var _S1051 : u32 = RWNarrow_operatorx5Bx5D_get_1(at_15 + u32(3) * _S1039 + n_24);
                    v_37[u32(3)][i32(0)] = coefficient_0((pair_4 & (u32(65535))), (_S1051 & (u32(255))), _S1042);
                    v_37[u32(3)][i32(1)] = coefficient_0((pair_4 >> (u32(16))), (_S1051 >> (u32(8))), _S1042);
                }
                v_37[u32(4)] = _S1043;
                var _S1052 : bool = u32(4) < (s_2.components_4);
                var pair_5 : u32;
                if(_S1052)
                {
                    pair_5 = levels_0[at_15 + u32(4) * _S1039 + n_24];
                }
                else
                {
                    pair_5 = u32(0);
                }
                var any_4 : u32 = (any_3 | (pair_5));
                if(pair_5 != u32(0))
                {
                    var _S1053 : u32 = RWNarrow_operatorx5Bx5D_get_1(at_15 + u32(4) * _S1039 + n_24);
                    v_37[u32(4)][i32(0)] = coefficient_0((pair_5 & (u32(65535))), (_S1053 & (u32(255))), _S1042);
                    v_37[u32(4)][i32(1)] = coefficient_0((pair_5 >> (u32(16))), (_S1053 >> (u32(8))), _S1042);
                }
                v_37[u32(5)] = _S1043;
                var _S1054 : bool = u32(5) < (s_2.components_4);
                var pair_6 : u32;
                if(_S1054)
                {
                    pair_6 = levels_0[at_15 + u32(5) * _S1039 + n_24];
                }
                else
                {
                    pair_6 = u32(0);
                }
                var any_5 : u32 = (any_4 | (pair_6));
                if(pair_6 != u32(0))
                {
                    var _S1055 : u32 = RWNarrow_operatorx5Bx5D_get_1(at_15 + u32(5) * _S1039 + n_24);
                    v_37[u32(5)][i32(0)] = coefficient_0((pair_6 & (u32(65535))), (_S1055 & (u32(255))), _S1042);
                    v_37[u32(5)][i32(1)] = coefficient_0((pair_6 >> (u32(16))), (_S1055 >> (u32(8))), _S1042);
                }
                v_37[u32(6)] = _S1043;
                var _S1056 : bool = u32(6) < (s_2.components_4);
                var pair_7 : u32;
                if(_S1056)
                {
                    pair_7 = levels_0[at_15 + u32(6) * _S1039 + n_24];
                }
                else
                {
                    pair_7 = u32(0);
                }
                var any_6 : u32 = (any_5 | (pair_7));
                if(pair_7 != u32(0))
                {
                    var _S1057 : u32 = RWNarrow_operatorx5Bx5D_get_1(at_15 + u32(6) * _S1039 + n_24);
                    v_37[u32(6)][i32(0)] = coefficient_0((pair_7 & (u32(65535))), (_S1057 & (u32(255))), _S1042);
                    v_37[u32(6)][i32(1)] = coefficient_0((pair_7 >> (u32(16))), (_S1057 >> (u32(8))), _S1042);
                }
                v_37[u32(7)] = _S1043;
                var _S1058 : bool = u32(7) < (s_2.components_4);
                var pair_8 : u32;
                if(_S1058)
                {
                    pair_8 = levels_0[at_15 + u32(7) * _S1039 + n_24];
                }
                else
                {
                    pair_8 = u32(0);
                }
                var any_7 : u32 = (any_6 | (pair_8));
                if(pair_8 != u32(0))
                {
                    var _S1059 : u32 = RWNarrow_operatorx5Bx5D_get_1(at_15 + u32(7) * _S1039 + n_24);
                    v_37[u32(7)][i32(0)] = coefficient_0((pair_8 & (u32(65535))), (_S1059 & (u32(255))), _S1042);
                    v_37[u32(7)][i32(1)] = coefficient_0((pair_8 >> (u32(16))), (_S1059 >> (u32(8))), _S1042);
                }
                var _S1060 : bool;
                if(any_7 != u32(0))
                {
                    _S1060 = _S1033 != u32(4294967295);
                }
                else
                {
                    _S1060 = false;
                }
                var _S1061 : bool;
                if(_S1060)
                {
                    _S1061 = depth_6 < i32(3);
                }
                else
                {
                    _S1061 = false;
                }
                if(_S1061)
                {
                    var _S1062 : u32 = u32(i32(3) - depth_6);
                    unmix_classes_0(&(v_37), _S1041 + u32(16) * byte_array_operatorx5Bx5D_get_0(tiles_0[s_2.tile_20].classMap_0 + ((y_19 >> (_S1062))) * (_S1032 / u32(16)) + (((left_12 + u32(2) * x_18) >> (_S1062)))));
                }
                if(_S1044)
                {
                    var first_18 : u32 = _S1040 + (o_9 * s_2.components_4 * rows_12 + y_19) * tileCols_0 + u32(2) * x_18;
                    samples_0[first_18] = v_37[u32(0)].x;
                    if(cols_12 > u32(1))
                    {
                        samples_0[first_18 + u32(1)] = v_37[u32(0)].y;
                    }
                }
                if(_S1046)
                {
                    var first_19 : u32 = _S1040 + ((o_9 * s_2.components_4 + u32(1)) * rows_12 + y_19) * tileCols_0 + u32(2) * x_18;
                    samples_0[first_19] = v_37[u32(1)].x;
                    if(cols_12 > u32(1))
                    {
                        samples_0[first_19 + u32(1)] = v_37[u32(1)].y;
                    }
                }
                if(_S1048)
                {
                    var first_20 : u32 = _S1040 + ((o_9 * s_2.components_4 + u32(2)) * rows_12 + y_19) * tileCols_0 + u32(2) * x_18;
                    samples_0[first_20] = v_37[u32(2)].x;
                    if(cols_12 > u32(1))
                    {
                        samples_0[first_20 + u32(1)] = v_37[u32(2)].y;
                    }
                }
                if(_S1050)
                {
                    var first_21 : u32 = _S1040 + ((o_9 * s_2.components_4 + u32(3)) * rows_12 + y_19) * tileCols_0 + u32(2) * x_18;
                    samples_0[first_21] = v_37[u32(3)].x;
                    if(cols_12 > u32(1))
                    {
                        samples_0[first_21 + u32(1)] = v_37[u32(3)].y;
                    }
                }
                if(_S1052)
                {
                    var first_22 : u32 = _S1040 + ((o_9 * s_2.components_4 + u32(4)) * rows_12 + y_19) * tileCols_0 + u32(2) * x_18;
                    samples_0[first_22] = v_37[u32(4)].x;
                    if(cols_12 > u32(1))
                    {
                        samples_0[first_22 + u32(1)] = v_37[u32(4)].y;
                    }
                }
                if(_S1054)
                {
                    var first_23 : u32 = _S1040 + ((o_9 * s_2.components_4 + u32(5)) * rows_12 + y_19) * tileCols_0 + u32(2) * x_18;
                    samples_0[first_23] = v_37[u32(5)].x;
                    if(cols_12 > u32(1))
                    {
                        samples_0[first_23 + u32(1)] = v_37[u32(5)].y;
                    }
                }
                if(_S1056)
                {
                    var first_24 : u32 = _S1040 + ((o_9 * s_2.components_4 + u32(6)) * rows_12 + y_19) * tileCols_0 + u32(2) * x_18;
                    samples_0[first_24] = v_37[u32(6)].x;
                    if(cols_12 > u32(1))
                    {
                        samples_0[first_24 + u32(1)] = v_37[u32(6)].y;
                    }
                }
                if(_S1058)
                {
                    var first_25 : u32 = _S1040 + ((o_9 * s_2.components_4 + u32(7)) * rows_12 + y_19) * tileCols_0 + u32(2) * x_18;
                    samples_0[first_25] = v_37[u32(7)].x;
                    if(cols_12 > u32(1))
                    {
                        samples_0[first_25 + u32(1)] = v_37[u32(7)].y;
                    }
                }
                n_24 = n_24 + u32(256);
            }
            var at_16 : u32 = at_15 + s_2.components_4 * _S1039;
            o_9 = o_9 + u32(1);
            at_15 = at_16;
        }
        depth_6 = depth_6 - i32(1);
    }
    var shift_10 : u32 = tiles_0[s_2.tile_20].lowShift_0;
    var _S1063 : u32 = tiles_0[s_2.tile_20].depthStart_0[s_2.depths_1];
    var _S1064 : int64_t_0 = int64_t_x24init_0(tiles_0[s_2.tile_20].lowStep_0);
    var _S1065 : int64_t_0 = x3Cx3C_0(int64_t_x24init_1(i32(1)), tiles_0[s_2.tile_20].lowShift_0 - u32(1));
    n_23 = i_33;
    loop
    {
        if(n_23 < (_S1035 * _S1036))
        {
        }
        else
        {
            break;
        }
        var _S1066 : u32 = n_23 / _S1036;
        var _S1067 : u32 = _S1063 + _S1066 * ((_S1032 >> ((s_2.depths_1)))) + ((_S1034 >> ((s_2.depths_1))));
        var _S1068 : u32 = n_23 % _S1036;
        samples_0[_S1067 + _S1068] = int_x24init_0(x3Ex3E_0(x2B_0(x2A_0(int64_t_x24init_1(lows_0[s_2.low_3 + n_23]), _S1064), _S1065), shift_10));
        n_23 = n_23 + u32(256);
    }
    return;
}

fn coefficients_1( s_3 : wavelet_strip_0,  i_34 : u32)
{
    var n_25 : u32;
    var _S1069 : u32 = u32(tiles_0[s_3.tile_20].paddedCols_0);
    var _S1070 : u32 = tiles_0[s_3.tile_20].classMix_0;
    var _S1071 : u32 = s_3.index_0 * u32(128);
    var _S1072 : u32 = s_3.components_4 * (((s_3.rows_11) >> ((s_3.depths_1))));
    var _S1073 : u32 = ((s_3.cols_11) >> ((s_3.depths_1)));
    var _S1074 : u32 = s_3.pair_0 + _S1072 * ((_S1073 + u32(1)) / u32(2));
    var depth_7 : i32 = i32(s_3.depths_1) - i32(1);
    var at_17 : u32 = _S1074;
    loop
    {
        if(depth_7 >= i32(0))
        {
        }
        else
        {
            break;
        }
        var _S1075 : u32 = u32(depth_7 + i32(1));
        var rows_13 : u32 = ((s_3.rows_11) >> (_S1075));
        var cols_13 : u32 = ((s_3.cols_11) >> (_S1075));
        var tileCols_1 : u32 = (_S1069 >> (_S1075));
        var left_13 : u32 = (_S1071 >> (_S1075));
        var pairs_4 : u32 = (cols_13 + u32(1)) / u32(2);
        var _S1076 : u32 = rows_13 * pairs_4;
        var _S1077 : u32 = tiles_0[s_3.tile_20].coefs_0 + s_3.components_4 * rows_13 * tileCols_1 + left_13;
        if(depth_7 == i32(0))
        {
            n_25 = u32(16) * u32(tiles_0[s_3.tile_20].classes_0);
        }
        else
        {
            n_25 = u32(0);
        }
        var _S1078 : u32 = _S1070 + n_25;
        var o_10 : u32 = u32(0);
        loop
        {
            if(o_10 < u32(3))
            {
            }
            else
            {
                break;
            }
            var _S1079 : u32 = tiles_0[s_3.tile_20].highStep_0[u32(i32(2) * depth_7) + o_10 / u32(2)];
            var n_26 : u32 = i_34;
            loop
            {
                if(n_26 < _S1076)
                {
                }
                else
                {
                    break;
                }
                var y_20 : u32 = n_26 / pairs_4;
                var x_19 : u32 = n_26 % pairs_4;
                var v_38 : array<vec2<i32>, i32(6)>;
                var _S1080 : vec2<i32> = vec2<i32>(i32(0));
                v_38[u32(0)] = _S1080;
                var _S1081 : bool = u32(0) < (s_3.components_4);
                var pair_9 : u32;
                if(_S1081)
                {
                    pair_9 = levels_0[at_17 + n_26];
                }
                else
                {
                    pair_9 = u32(0);
                }
                var any_8 : u32 = (u32(0) | (pair_9));
                if(pair_9 != u32(0))
                {
                    var _S1082 : u32 = RWNarrow_operatorx5Bx5D_get_1(at_17 + n_26);
                    v_38[u32(0)][i32(0)] = coefficient_0((pair_9 & (u32(65535))), (_S1082 & (u32(255))), _S1079);
                    v_38[u32(0)][i32(1)] = coefficient_0((pair_9 >> (u32(16))), (_S1082 >> (u32(8))), _S1079);
                }
                v_38[u32(1)] = _S1080;
                var _S1083 : bool = u32(1) < (s_3.components_4);
                var pair_10 : u32;
                if(_S1083)
                {
                    pair_10 = levels_0[at_17 + _S1076 + n_26];
                }
                else
                {
                    pair_10 = u32(0);
                }
                var any_9 : u32 = (any_8 | (pair_10));
                if(pair_10 != u32(0))
                {
                    var _S1084 : u32 = RWNarrow_operatorx5Bx5D_get_1(at_17 + _S1076 + n_26);
                    v_38[u32(1)][i32(0)] = coefficient_0((pair_10 & (u32(65535))), (_S1084 & (u32(255))), _S1079);
                    v_38[u32(1)][i32(1)] = coefficient_0((pair_10 >> (u32(16))), (_S1084 >> (u32(8))), _S1079);
                }
                v_38[u32(2)] = _S1080;
                var _S1085 : bool = u32(2) < (s_3.components_4);
                var pair_11 : u32;
                if(_S1085)
                {
                    pair_11 = levels_0[at_17 + u32(2) * _S1076 + n_26];
                }
                else
                {
                    pair_11 = u32(0);
                }
                var any_10 : u32 = (any_9 | (pair_11));
                if(pair_11 != u32(0))
                {
                    var _S1086 : u32 = RWNarrow_operatorx5Bx5D_get_1(at_17 + u32(2) * _S1076 + n_26);
                    v_38[u32(2)][i32(0)] = coefficient_0((pair_11 & (u32(65535))), (_S1086 & (u32(255))), _S1079);
                    v_38[u32(2)][i32(1)] = coefficient_0((pair_11 >> (u32(16))), (_S1086 >> (u32(8))), _S1079);
                }
                v_38[u32(3)] = _S1080;
                var _S1087 : bool = u32(3) < (s_3.components_4);
                var pair_12 : u32;
                if(_S1087)
                {
                    pair_12 = levels_0[at_17 + u32(3) * _S1076 + n_26];
                }
                else
                {
                    pair_12 = u32(0);
                }
                var any_11 : u32 = (any_10 | (pair_12));
                if(pair_12 != u32(0))
                {
                    var _S1088 : u32 = RWNarrow_operatorx5Bx5D_get_1(at_17 + u32(3) * _S1076 + n_26);
                    v_38[u32(3)][i32(0)] = coefficient_0((pair_12 & (u32(65535))), (_S1088 & (u32(255))), _S1079);
                    v_38[u32(3)][i32(1)] = coefficient_0((pair_12 >> (u32(16))), (_S1088 >> (u32(8))), _S1079);
                }
                v_38[u32(4)] = _S1080;
                var _S1089 : bool = u32(4) < (s_3.components_4);
                var pair_13 : u32;
                if(_S1089)
                {
                    pair_13 = levels_0[at_17 + u32(4) * _S1076 + n_26];
                }
                else
                {
                    pair_13 = u32(0);
                }
                var any_12 : u32 = (any_11 | (pair_13));
                if(pair_13 != u32(0))
                {
                    var _S1090 : u32 = RWNarrow_operatorx5Bx5D_get_1(at_17 + u32(4) * _S1076 + n_26);
                    v_38[u32(4)][i32(0)] = coefficient_0((pair_13 & (u32(65535))), (_S1090 & (u32(255))), _S1079);
                    v_38[u32(4)][i32(1)] = coefficient_0((pair_13 >> (u32(16))), (_S1090 >> (u32(8))), _S1079);
                }
                v_38[u32(5)] = _S1080;
                var _S1091 : bool = u32(5) < (s_3.components_4);
                var pair_14 : u32;
                if(_S1091)
                {
                    pair_14 = levels_0[at_17 + u32(5) * _S1076 + n_26];
                }
                else
                {
                    pair_14 = u32(0);
                }
                var any_13 : u32 = (any_12 | (pair_14));
                if(pair_14 != u32(0))
                {
                    var _S1092 : u32 = RWNarrow_operatorx5Bx5D_get_1(at_17 + u32(5) * _S1076 + n_26);
                    v_38[u32(5)][i32(0)] = coefficient_0((pair_14 & (u32(65535))), (_S1092 & (u32(255))), _S1079);
                    v_38[u32(5)][i32(1)] = coefficient_0((pair_14 >> (u32(16))), (_S1092 >> (u32(8))), _S1079);
                }
                var _S1093 : bool;
                if(any_13 != u32(0))
                {
                    _S1093 = _S1070 != u32(4294967295);
                }
                else
                {
                    _S1093 = false;
                }
                var _S1094 : bool;
                if(_S1093)
                {
                    _S1094 = depth_7 < i32(3);
                }
                else
                {
                    _S1094 = false;
                }
                if(_S1094)
                {
                    var _S1095 : u32 = u32(i32(3) - depth_7);
                    unmix_classes_1(&(v_38), _S1078 + u32(16) * byte_array_operatorx5Bx5D_get_0(tiles_0[s_3.tile_20].classMap_0 + ((y_20 >> (_S1095))) * (_S1069 / u32(16)) + (((left_13 + u32(2) * x_19) >> (_S1095)))));
                }
                if(_S1081)
                {
                    var first_26 : u32 = _S1077 + (o_10 * s_3.components_4 * rows_13 + y_20) * tileCols_1 + u32(2) * x_19;
                    samples_0[first_26] = v_38[u32(0)].x;
                    if(cols_13 > u32(1))
                    {
                        samples_0[first_26 + u32(1)] = v_38[u32(0)].y;
                    }
                }
                if(_S1083)
                {
                    var first_27 : u32 = _S1077 + ((o_10 * s_3.components_4 + u32(1)) * rows_13 + y_20) * tileCols_1 + u32(2) * x_19;
                    samples_0[first_27] = v_38[u32(1)].x;
                    if(cols_13 > u32(1))
                    {
                        samples_0[first_27 + u32(1)] = v_38[u32(1)].y;
                    }
                }
                if(_S1085)
                {
                    var first_28 : u32 = _S1077 + ((o_10 * s_3.components_4 + u32(2)) * rows_13 + y_20) * tileCols_1 + u32(2) * x_19;
                    samples_0[first_28] = v_38[u32(2)].x;
                    if(cols_13 > u32(1))
                    {
                        samples_0[first_28 + u32(1)] = v_38[u32(2)].y;
                    }
                }
                if(_S1087)
                {
                    var first_29 : u32 = _S1077 + ((o_10 * s_3.components_4 + u32(3)) * rows_13 + y_20) * tileCols_1 + u32(2) * x_19;
                    samples_0[first_29] = v_38[u32(3)].x;
                    if(cols_13 > u32(1))
                    {
                        samples_0[first_29 + u32(1)] = v_38[u32(3)].y;
                    }
                }
                if(_S1089)
                {
                    var first_30 : u32 = _S1077 + ((o_10 * s_3.components_4 + u32(4)) * rows_13 + y_20) * tileCols_1 + u32(2) * x_19;
                    samples_0[first_30] = v_38[u32(4)].x;
                    if(cols_13 > u32(1))
                    {
                        samples_0[first_30 + u32(1)] = v_38[u32(4)].y;
                    }
                }
                if(_S1091)
                {
                    var first_31 : u32 = _S1077 + ((o_10 * s_3.components_4 + u32(5)) * rows_13 + y_20) * tileCols_1 + u32(2) * x_19;
                    samples_0[first_31] = v_38[u32(5)].x;
                    if(cols_13 > u32(1))
                    {
                        samples_0[first_31 + u32(1)] = v_38[u32(5)].y;
                    }
                }
                n_26 = n_26 + u32(256);
            }
            var at_18 : u32 = at_17 + s_3.components_4 * _S1076;
            o_10 = o_10 + u32(1);
            at_17 = at_18;
        }
        depth_7 = depth_7 - i32(1);
    }
    var shift_11 : u32 = tiles_0[s_3.tile_20].lowShift_0;
    var _S1096 : u32 = tiles_0[s_3.tile_20].depthStart_0[s_3.depths_1];
    var _S1097 : int64_t_0 = int64_t_x24init_0(tiles_0[s_3.tile_20].lowStep_0);
    var _S1098 : int64_t_0 = x3Cx3C_0(int64_t_x24init_1(i32(1)), tiles_0[s_3.tile_20].lowShift_0 - u32(1));
    n_25 = i_34;
    loop
    {
        if(n_25 < (_S1072 * _S1073))
        {
        }
        else
        {
            break;
        }
        var _S1099 : u32 = n_25 / _S1073;
        var _S1100 : u32 = _S1096 + _S1099 * ((_S1069 >> ((s_3.depths_1)))) + ((_S1071 >> ((s_3.depths_1))));
        var _S1101 : u32 = n_25 % _S1073;
        samples_0[_S1100 + _S1101] = int_x24init_0(x3Ex3E_0(x2B_0(x2A_0(int64_t_x24init_1(lows_0[s_3.low_3 + n_25]), _S1097), _S1098), shift_11));
        n_25 = n_25 + u32(256);
    }
    return;
}

fn coefficients_2( s_4 : wavelet_strip_0,  i_35 : u32)
{
    var n_27 : u32;
    var _S1102 : u32 = u32(tiles_0[s_4.tile_20].paddedCols_0);
    var _S1103 : u32 = tiles_0[s_4.tile_20].classMix_0;
    var _S1104 : u32 = s_4.index_0 * u32(128);
    var _S1105 : u32 = s_4.components_4 * (((s_4.rows_11) >> ((s_4.depths_1))));
    var _S1106 : u32 = ((s_4.cols_11) >> ((s_4.depths_1)));
    var _S1107 : u32 = s_4.pair_0 + _S1105 * ((_S1106 + u32(1)) / u32(2));
    var depth_8 : i32 = i32(s_4.depths_1) - i32(1);
    var at_19 : u32 = _S1107;
    loop
    {
        if(depth_8 >= i32(0))
        {
        }
        else
        {
            break;
        }
        var _S1108 : u32 = u32(depth_8 + i32(1));
        var rows_14 : u32 = ((s_4.rows_11) >> (_S1108));
        var cols_14 : u32 = ((s_4.cols_11) >> (_S1108));
        var tileCols_2 : u32 = (_S1102 >> (_S1108));
        var left_14 : u32 = (_S1104 >> (_S1108));
        var pairs_5 : u32 = (cols_14 + u32(1)) / u32(2);
        var _S1109 : u32 = rows_14 * pairs_5;
        var _S1110 : u32 = tiles_0[s_4.tile_20].coefs_0 + s_4.components_4 * rows_14 * tileCols_2 + left_14;
        if(depth_8 == i32(0))
        {
            n_27 = u32(16) * u32(tiles_0[s_4.tile_20].classes_0);
        }
        else
        {
            n_27 = u32(0);
        }
        var _S1111 : u32 = _S1103 + n_27;
        var o_11 : u32 = u32(0);
        loop
        {
            if(o_11 < u32(3))
            {
            }
            else
            {
                break;
            }
            var _S1112 : u32 = tiles_0[s_4.tile_20].highStep_0[u32(i32(2) * depth_8) + o_11 / u32(2)];
            var n_28 : u32 = i_35;
            loop
            {
                if(n_28 < _S1109)
                {
                }
                else
                {
                    break;
                }
                var y_21 : u32 = n_28 / pairs_5;
                var x_20 : u32 = n_28 % pairs_5;
                var v_39 : array<vec2<i32>, i32(4)>;
                var _S1113 : vec2<i32> = vec2<i32>(i32(0));
                v_39[u32(0)] = _S1113;
                var _S1114 : bool = u32(0) < (s_4.components_4);
                var pair_15 : u32;
                if(_S1114)
                {
                    pair_15 = levels_0[at_19 + n_28];
                }
                else
                {
                    pair_15 = u32(0);
                }
                var any_14 : u32 = (u32(0) | (pair_15));
                if(pair_15 != u32(0))
                {
                    var _S1115 : u32 = RWNarrow_operatorx5Bx5D_get_1(at_19 + n_28);
                    v_39[u32(0)][i32(0)] = coefficient_0((pair_15 & (u32(65535))), (_S1115 & (u32(255))), _S1112);
                    v_39[u32(0)][i32(1)] = coefficient_0((pair_15 >> (u32(16))), (_S1115 >> (u32(8))), _S1112);
                }
                v_39[u32(1)] = _S1113;
                var _S1116 : bool = u32(1) < (s_4.components_4);
                var pair_16 : u32;
                if(_S1116)
                {
                    pair_16 = levels_0[at_19 + _S1109 + n_28];
                }
                else
                {
                    pair_16 = u32(0);
                }
                var any_15 : u32 = (any_14 | (pair_16));
                if(pair_16 != u32(0))
                {
                    var _S1117 : u32 = RWNarrow_operatorx5Bx5D_get_1(at_19 + _S1109 + n_28);
                    v_39[u32(1)][i32(0)] = coefficient_0((pair_16 & (u32(65535))), (_S1117 & (u32(255))), _S1112);
                    v_39[u32(1)][i32(1)] = coefficient_0((pair_16 >> (u32(16))), (_S1117 >> (u32(8))), _S1112);
                }
                v_39[u32(2)] = _S1113;
                var _S1118 : bool = u32(2) < (s_4.components_4);
                var pair_17 : u32;
                if(_S1118)
                {
                    pair_17 = levels_0[at_19 + u32(2) * _S1109 + n_28];
                }
                else
                {
                    pair_17 = u32(0);
                }
                var any_16 : u32 = (any_15 | (pair_17));
                if(pair_17 != u32(0))
                {
                    var _S1119 : u32 = RWNarrow_operatorx5Bx5D_get_1(at_19 + u32(2) * _S1109 + n_28);
                    v_39[u32(2)][i32(0)] = coefficient_0((pair_17 & (u32(65535))), (_S1119 & (u32(255))), _S1112);
                    v_39[u32(2)][i32(1)] = coefficient_0((pair_17 >> (u32(16))), (_S1119 >> (u32(8))), _S1112);
                }
                v_39[u32(3)] = _S1113;
                var _S1120 : bool = u32(3) < (s_4.components_4);
                var pair_18 : u32;
                if(_S1120)
                {
                    pair_18 = levels_0[at_19 + u32(3) * _S1109 + n_28];
                }
                else
                {
                    pair_18 = u32(0);
                }
                var any_17 : u32 = (any_16 | (pair_18));
                if(pair_18 != u32(0))
                {
                    var _S1121 : u32 = RWNarrow_operatorx5Bx5D_get_1(at_19 + u32(3) * _S1109 + n_28);
                    v_39[u32(3)][i32(0)] = coefficient_0((pair_18 & (u32(65535))), (_S1121 & (u32(255))), _S1112);
                    v_39[u32(3)][i32(1)] = coefficient_0((pair_18 >> (u32(16))), (_S1121 >> (u32(8))), _S1112);
                }
                var _S1122 : bool;
                if(any_17 != u32(0))
                {
                    _S1122 = _S1103 != u32(4294967295);
                }
                else
                {
                    _S1122 = false;
                }
                var _S1123 : bool;
                if(_S1122)
                {
                    _S1123 = depth_8 < i32(3);
                }
                else
                {
                    _S1123 = false;
                }
                if(_S1123)
                {
                    var _S1124 : u32 = u32(i32(3) - depth_8);
                    unmix_classes_2(&(v_39), _S1111 + u32(16) * byte_array_operatorx5Bx5D_get_0(tiles_0[s_4.tile_20].classMap_0 + ((y_21 >> (_S1124))) * (_S1102 / u32(16)) + (((left_14 + u32(2) * x_20) >> (_S1124)))));
                }
                if(_S1114)
                {
                    var first_32 : u32 = _S1110 + (o_11 * s_4.components_4 * rows_14 + y_21) * tileCols_2 + u32(2) * x_20;
                    samples_0[first_32] = v_39[u32(0)].x;
                    if(cols_14 > u32(1))
                    {
                        samples_0[first_32 + u32(1)] = v_39[u32(0)].y;
                    }
                }
                if(_S1116)
                {
                    var first_33 : u32 = _S1110 + ((o_11 * s_4.components_4 + u32(1)) * rows_14 + y_21) * tileCols_2 + u32(2) * x_20;
                    samples_0[first_33] = v_39[u32(1)].x;
                    if(cols_14 > u32(1))
                    {
                        samples_0[first_33 + u32(1)] = v_39[u32(1)].y;
                    }
                }
                if(_S1118)
                {
                    var first_34 : u32 = _S1110 + ((o_11 * s_4.components_4 + u32(2)) * rows_14 + y_21) * tileCols_2 + u32(2) * x_20;
                    samples_0[first_34] = v_39[u32(2)].x;
                    if(cols_14 > u32(1))
                    {
                        samples_0[first_34 + u32(1)] = v_39[u32(2)].y;
                    }
                }
                if(_S1120)
                {
                    var first_35 : u32 = _S1110 + ((o_11 * s_4.components_4 + u32(3)) * rows_14 + y_21) * tileCols_2 + u32(2) * x_20;
                    samples_0[first_35] = v_39[u32(3)].x;
                    if(cols_14 > u32(1))
                    {
                        samples_0[first_35 + u32(1)] = v_39[u32(3)].y;
                    }
                }
                n_28 = n_28 + u32(256);
            }
            var at_20 : u32 = at_19 + s_4.components_4 * _S1109;
            o_11 = o_11 + u32(1);
            at_19 = at_20;
        }
        depth_8 = depth_8 - i32(1);
    }
    var shift_12 : u32 = tiles_0[s_4.tile_20].lowShift_0;
    var _S1125 : u32 = tiles_0[s_4.tile_20].depthStart_0[s_4.depths_1];
    var _S1126 : int64_t_0 = int64_t_x24init_0(tiles_0[s_4.tile_20].lowStep_0);
    var _S1127 : int64_t_0 = x3Cx3C_0(int64_t_x24init_1(i32(1)), tiles_0[s_4.tile_20].lowShift_0 - u32(1));
    n_27 = i_35;
    loop
    {
        if(n_27 < (_S1105 * _S1106))
        {
        }
        else
        {
            break;
        }
        var _S1128 : u32 = n_27 / _S1106;
        var _S1129 : u32 = _S1125 + _S1128 * ((_S1102 >> ((s_4.depths_1)))) + ((_S1104 >> ((s_4.depths_1))));
        var _S1130 : u32 = n_27 % _S1106;
        samples_0[_S1129 + _S1130] = int_x24init_0(x3Ex3E_0(x2B_0(x2A_0(int64_t_x24init_1(lows_0[s_4.low_3 + n_27]), _S1126), _S1127), shift_12));
        n_27 = n_27 + u32(256);
    }
    return;
}

fn coefficients_3( s_5 : wavelet_strip_0,  i_36 : u32)
{
    var n_29 : u32;
    var _S1131 : u32 = u32(tiles_0[s_5.tile_20].paddedCols_0);
    var _S1132 : u32 = tiles_0[s_5.tile_20].classMix_0;
    var _S1133 : u32 = s_5.index_0 * u32(128);
    var _S1134 : u32 = s_5.components_4 * (((s_5.rows_11) >> ((s_5.depths_1))));
    var _S1135 : u32 = ((s_5.cols_11) >> ((s_5.depths_1)));
    var _S1136 : u32 = s_5.pair_0 + _S1134 * ((_S1135 + u32(1)) / u32(2));
    var depth_9 : i32 = i32(s_5.depths_1) - i32(1);
    var at_21 : u32 = _S1136;
    loop
    {
        if(depth_9 >= i32(0))
        {
        }
        else
        {
            break;
        }
        var _S1137 : u32 = u32(depth_9 + i32(1));
        var rows_15 : u32 = ((s_5.rows_11) >> (_S1137));
        var cols_15 : u32 = ((s_5.cols_11) >> (_S1137));
        var tileCols_3 : u32 = (_S1131 >> (_S1137));
        var left_15 : u32 = (_S1133 >> (_S1137));
        var pairs_6 : u32 = (cols_15 + u32(1)) / u32(2);
        var _S1138 : u32 = rows_15 * pairs_6;
        var _S1139 : u32 = tiles_0[s_5.tile_20].coefs_0 + s_5.components_4 * rows_15 * tileCols_3 + left_15;
        if(depth_9 == i32(0))
        {
            n_29 = u32(16) * u32(tiles_0[s_5.tile_20].classes_0);
        }
        else
        {
            n_29 = u32(0);
        }
        var _S1140 : u32 = _S1132 + n_29;
        var o_12 : u32 = u32(0);
        loop
        {
            if(o_12 < u32(3))
            {
            }
            else
            {
                break;
            }
            var _S1141 : u32 = tiles_0[s_5.tile_20].highStep_0[u32(i32(2) * depth_9) + o_12 / u32(2)];
            var n_30 : u32 = i_36;
            loop
            {
                if(n_30 < _S1138)
                {
                }
                else
                {
                    break;
                }
                var y_22 : u32 = n_30 / pairs_6;
                var x_21 : u32 = n_30 % pairs_6;
                var v_40 : array<vec2<i32>, i32(2)>;
                var _S1142 : vec2<i32> = vec2<i32>(i32(0));
                v_40[u32(0)] = _S1142;
                var _S1143 : bool = u32(0) < (s_5.components_4);
                var pair_19 : u32;
                if(_S1143)
                {
                    pair_19 = levels_0[at_21 + n_30];
                }
                else
                {
                    pair_19 = u32(0);
                }
                var any_18 : u32 = (u32(0) | (pair_19));
                if(pair_19 != u32(0))
                {
                    var _S1144 : u32 = RWNarrow_operatorx5Bx5D_get_1(at_21 + n_30);
                    v_40[u32(0)][i32(0)] = coefficient_0((pair_19 & (u32(65535))), (_S1144 & (u32(255))), _S1141);
                    v_40[u32(0)][i32(1)] = coefficient_0((pair_19 >> (u32(16))), (_S1144 >> (u32(8))), _S1141);
                }
                v_40[u32(1)] = _S1142;
                var _S1145 : bool = u32(1) < (s_5.components_4);
                var pair_20 : u32;
                if(_S1145)
                {
                    pair_20 = levels_0[at_21 + _S1138 + n_30];
                }
                else
                {
                    pair_20 = u32(0);
                }
                var any_19 : u32 = (any_18 | (pair_20));
                if(pair_20 != u32(0))
                {
                    var _S1146 : u32 = RWNarrow_operatorx5Bx5D_get_1(at_21 + _S1138 + n_30);
                    v_40[u32(1)][i32(0)] = coefficient_0((pair_20 & (u32(65535))), (_S1146 & (u32(255))), _S1141);
                    v_40[u32(1)][i32(1)] = coefficient_0((pair_20 >> (u32(16))), (_S1146 >> (u32(8))), _S1141);
                }
                var _S1147 : bool;
                if(any_19 != u32(0))
                {
                    _S1147 = _S1132 != u32(4294967295);
                }
                else
                {
                    _S1147 = false;
                }
                var _S1148 : bool;
                if(_S1147)
                {
                    _S1148 = depth_9 < i32(3);
                }
                else
                {
                    _S1148 = false;
                }
                if(_S1148)
                {
                    var _S1149 : u32 = u32(i32(3) - depth_9);
                    unmix_classes_3(&(v_40), _S1140 + u32(16) * byte_array_operatorx5Bx5D_get_0(tiles_0[s_5.tile_20].classMap_0 + ((y_22 >> (_S1149))) * (_S1131 / u32(16)) + (((left_15 + u32(2) * x_21) >> (_S1149)))));
                }
                if(_S1143)
                {
                    var first_36 : u32 = _S1139 + (o_12 * s_5.components_4 * rows_15 + y_22) * tileCols_3 + u32(2) * x_21;
                    samples_0[first_36] = v_40[u32(0)].x;
                    if(cols_15 > u32(1))
                    {
                        samples_0[first_36 + u32(1)] = v_40[u32(0)].y;
                    }
                }
                if(_S1145)
                {
                    var first_37 : u32 = _S1139 + ((o_12 * s_5.components_4 + u32(1)) * rows_15 + y_22) * tileCols_3 + u32(2) * x_21;
                    samples_0[first_37] = v_40[u32(1)].x;
                    if(cols_15 > u32(1))
                    {
                        samples_0[first_37 + u32(1)] = v_40[u32(1)].y;
                    }
                }
                n_30 = n_30 + u32(256);
            }
            var at_22 : u32 = at_21 + s_5.components_4 * _S1138;
            o_12 = o_12 + u32(1);
            at_21 = at_22;
        }
        depth_9 = depth_9 - i32(1);
    }
    var shift_13 : u32 = tiles_0[s_5.tile_20].lowShift_0;
    var _S1150 : u32 = tiles_0[s_5.tile_20].depthStart_0[s_5.depths_1];
    var _S1151 : int64_t_0 = int64_t_x24init_0(tiles_0[s_5.tile_20].lowStep_0);
    var _S1152 : int64_t_0 = x3Cx3C_0(int64_t_x24init_1(i32(1)), tiles_0[s_5.tile_20].lowShift_0 - u32(1));
    n_29 = i_36;
    loop
    {
        if(n_29 < (_S1134 * _S1135))
        {
        }
        else
        {
            break;
        }
        var _S1153 : u32 = n_29 / _S1135;
        var _S1154 : u32 = _S1150 + _S1153 * ((_S1131 >> ((s_5.depths_1)))) + ((_S1133 >> ((s_5.depths_1))));
        var _S1155 : u32 = n_29 % _S1135;
        samples_0[_S1154 + _S1155] = int_x24init_0(x3Ex3E_0(x2B_0(x2A_0(int64_t_x24init_1(lows_0[s_5.low_3 + n_29]), _S1151), _S1152), shift_13));
        n_29 = n_29 + u32(256);
    }
    return;
}

fn coefficients_4( s_6 : wavelet_strip_0,  i_37 : u32)
{
    var n_31 : u32;
    var _S1156 : u32 = u32(tiles_0[s_6.tile_20].paddedCols_0);
    var _S1157 : u32 = tiles_0[s_6.tile_20].classMix_0;
    var _S1158 : u32 = s_6.index_0 * u32(128);
    var _S1159 : u32 = s_6.components_4 * (((s_6.rows_11) >> ((s_6.depths_1))));
    var _S1160 : u32 = ((s_6.cols_11) >> ((s_6.depths_1)));
    var _S1161 : u32 = s_6.pair_0 + _S1159 * ((_S1160 + u32(1)) / u32(2));
    var depth_10 : i32 = i32(s_6.depths_1) - i32(1);
    var at_23 : u32 = _S1161;
    loop
    {
        if(depth_10 >= i32(0))
        {
        }
        else
        {
            break;
        }
        var _S1162 : u32 = u32(depth_10 + i32(1));
        var rows_16 : u32 = ((s_6.rows_11) >> (_S1162));
        var cols_16 : u32 = ((s_6.cols_11) >> (_S1162));
        var tileCols_4 : u32 = (_S1156 >> (_S1162));
        var left_16 : u32 = (_S1158 >> (_S1162));
        var pairs_7 : u32 = (cols_16 + u32(1)) / u32(2);
        var _S1163 : u32 = rows_16 * pairs_7;
        var _S1164 : u32 = tiles_0[s_6.tile_20].coefs_0 + s_6.components_4 * rows_16 * tileCols_4 + left_16;
        if(depth_10 == i32(0))
        {
            n_31 = u32(16) * u32(tiles_0[s_6.tile_20].classes_0);
        }
        else
        {
            n_31 = u32(0);
        }
        var _S1165 : u32 = _S1157 + n_31;
        var o_13 : u32 = u32(0);
        loop
        {
            if(o_13 < u32(3))
            {
            }
            else
            {
                break;
            }
            var _S1166 : u32 = tiles_0[s_6.tile_20].highStep_0[u32(i32(2) * depth_10) + o_13 / u32(2)];
            var n_32 : u32 = i_37;
            loop
            {
                if(n_32 < _S1163)
                {
                }
                else
                {
                    break;
                }
                var y_23 : u32 = n_32 / pairs_7;
                var x_22 : u32 = n_32 % pairs_7;
                var v_41 : array<vec2<i32>, i32(1)>;
                v_41[u32(0)] = vec2<i32>(i32(0));
                var _S1167 : bool = u32(0) < (s_6.components_4);
                var pair_21 : u32;
                if(_S1167)
                {
                    pair_21 = levels_0[at_23 + n_32];
                }
                else
                {
                    pair_21 = u32(0);
                }
                var any_20 : u32 = (u32(0) | (pair_21));
                if(pair_21 != u32(0))
                {
                    var _S1168 : u32 = RWNarrow_operatorx5Bx5D_get_1(at_23 + n_32);
                    v_41[u32(0)][i32(0)] = coefficient_0((pair_21 & (u32(65535))), (_S1168 & (u32(255))), _S1166);
                    v_41[u32(0)][i32(1)] = coefficient_0((pair_21 >> (u32(16))), (_S1168 >> (u32(8))), _S1166);
                }
                var _S1169 : bool;
                if(any_20 != u32(0))
                {
                    _S1169 = _S1157 != u32(4294967295);
                }
                else
                {
                    _S1169 = false;
                }
                var _S1170 : bool;
                if(_S1169)
                {
                    _S1170 = depth_10 < i32(3);
                }
                else
                {
                    _S1170 = false;
                }
                if(_S1170)
                {
                    var _S1171 : u32 = u32(i32(3) - depth_10);
                    unmix_classes_4(&(v_41), _S1165 + u32(16) * byte_array_operatorx5Bx5D_get_0(tiles_0[s_6.tile_20].classMap_0 + ((y_23 >> (_S1171))) * (_S1156 / u32(16)) + (((left_16 + u32(2) * x_22) >> (_S1171)))));
                }
                if(_S1167)
                {
                    var first_38 : u32 = _S1164 + (o_13 * s_6.components_4 * rows_16 + y_23) * tileCols_4 + u32(2) * x_22;
                    samples_0[first_38] = v_41[u32(0)].x;
                    if(cols_16 > u32(1))
                    {
                        samples_0[first_38 + u32(1)] = v_41[u32(0)].y;
                    }
                }
                n_32 = n_32 + u32(256);
            }
            var at_24 : u32 = at_23 + s_6.components_4 * _S1163;
            o_13 = o_13 + u32(1);
            at_23 = at_24;
        }
        depth_10 = depth_10 - i32(1);
    }
    var shift_14 : u32 = tiles_0[s_6.tile_20].lowShift_0;
    var _S1172 : u32 = tiles_0[s_6.tile_20].depthStart_0[s_6.depths_1];
    var _S1173 : int64_t_0 = int64_t_x24init_0(tiles_0[s_6.tile_20].lowStep_0);
    var _S1174 : int64_t_0 = x3Cx3C_0(int64_t_x24init_1(i32(1)), tiles_0[s_6.tile_20].lowShift_0 - u32(1));
    n_31 = i_37;
    loop
    {
        if(n_31 < (_S1159 * _S1160))
        {
        }
        else
        {
            break;
        }
        var _S1175 : u32 = n_31 / _S1160;
        var _S1176 : u32 = _S1172 + _S1175 * ((_S1156 >> ((s_6.depths_1)))) + ((_S1158 >> ((s_6.depths_1))));
        var _S1177 : u32 = n_31 % _S1160;
        samples_0[_S1176 + _S1177] = int_x24init_0(x3Ex3E_0(x2B_0(x2A_0(int64_t_x24init_1(lows_0[s_6.low_3 + n_31]), _S1173), _S1174), shift_14));
        n_31 = n_31 + u32(256);
    }
    return;
}

var<workgroup> known_0 : array<u32, i32(176)>;

fn scale_at_0( of_0 : u32) -> u32
{
    return ((known_0[of_0]) & (u32(63)));
}

fn peak_at_0( of_1 : u32) -> u32
{
    return ((known_0[of_1]) >> (u32(6)));
}

fn helpers_0( component_6 : u32,  subband_0 : u32) -> u32
{
    var kind_1 : u32;
    if(subband_0 != u32(0))
    {
        kind_1 = (subband_0 - u32(1)) % u32(3);
    }
    else
    {
        kind_1 = u32(0);
    }
    var own_0 : u32 = component_6 * u32(22) + subband_0;
    var _S1178 : bool;
    if(subband_0 > u32(3))
    {
        _S1178 = (scale_at_0(own_0 - u32(3))) != u32(0);
    }
    else
    {
        _S1178 = false;
    }
    var has_3 : u32;
    var bits_0 : u32;
    if(_S1178)
    {
        var bits_1 : u32 = (u32(0) | ((peak_at_0(own_0 - u32(3)))));
        has_3 = u32(1);
        bits_0 = bits_1;
    }
    else
    {
        has_3 = u32(0);
        bits_0 = u32(0);
    }
    if(component_6 > u32(0))
    {
        _S1178 = (scale_at_0(own_0 - u32(22))) != u32(0);
    }
    else
    {
        _S1178 = false;
    }
    if(_S1178)
    {
        var bits_2 : u32 = (bits_0 | ((peak_at_0(own_0 - u32(22)))));
        has_3 = (has_3 | (u32(2)));
        bits_0 = bits_2;
    }
    if(component_6 > u32(1))
    {
        _S1178 = (scale_at_0(own_0 - u32(44))) != u32(0);
    }
    else
    {
        _S1178 = false;
    }
    if(_S1178)
    {
        var bits_3 : u32 = (bits_0 | ((peak_at_0(own_0 - u32(44)))));
        has_3 = (has_3 | (u32(4)));
        bits_0 = bits_3;
    }
    if(kind_1 > u32(0))
    {
        _S1178 = (scale_at_0(own_0 - u32(1))) != u32(0);
    }
    else
    {
        _S1178 = false;
    }
    if(_S1178)
    {
        var bits_4 : u32 = (bits_0 | ((peak_at_0(own_0 - u32(1)))));
        has_3 = (has_3 | (u32(8)));
        bits_0 = bits_4;
    }
    if(kind_1 > u32(1))
    {
        _S1178 = (scale_at_0(own_0 - u32(2))) != u32(0);
    }
    else
    {
        _S1178 = false;
    }
    if(_S1178)
    {
        var has_4 : u32 = (has_3 | (u32(16)));
        bits_0 = (bits_0 | ((peak_at_0(own_0 - u32(2)))));
        has_3 = has_4;
    }
    if(bits_0 > u32(1023))
    {
        kind_1 = (has_3 | (u32(32)));
    }
    else
    {
        kind_1 = has_3;
    }
    return kind_1;
}

struct strip_band_0
{
     rows_17 : u32,
     half_2 : u32,
     keep_0 : u32,
     area_7 : u32,
     at_25 : u32,
};

fn halvings_of_0( s_7 : wavelet_strip_0,  subband_1 : u32) -> u32
{
    var _S1179 : u32;
    if(subband_1 != u32(0))
    {
        _S1179 = min((subband_1 - u32(1)) / u32(3), s_7.depths_1);
    }
    else
    {
        _S1179 = u32(0);
    }
    return s_7.depths_1 - _S1179;
}

var<workgroup> first_39 : array<u32, i32(22)>;

fn band_of_0( lane_2 : u32,  s_8 : wavelet_strip_0,  component_7 : u32,  subband_2 : u32) -> strip_band_0
{
    var halvings_0 : u32 = halvings_of_0(s_8, subband_2);
    var cols_17 : u32 = ((s_8.cols_11) >> (halvings_0));
    var h_4 : strip_band_0;
    h_4.rows_17 = ((s_8.rows_11) >> (halvings_0));
    h_4.half_2 = (cols_17 + u32(1)) / u32(2);
    var _S1180 : u32 = u32(2) * lane_2;
    var _S1181 : i32;
    if(_S1180 < cols_17)
    {
        _S1181 = i32(32767);
    }
    else
    {
        _S1181 = i32(0);
    }
    var _S1182 : i32;
    if((_S1180 + u32(1)) < cols_17)
    {
        _S1182 = i32(2147418112);
    }
    else
    {
        _S1182 = i32(0);
    }
    h_4.keep_0 = u32((_S1181 | (_S1182)));
    var _S1183 : u32 = h_4.rows_17 * h_4.half_2;
    h_4.area_7 = _S1183;
    h_4.at_25 = s_8.pair_0 + first_39[subband_2] + component_7 * _S1183;
    return h_4;
}

fn halves_operatorx5Bx5D_get_2( _S1184 : i32,  _S1185 : u32) -> u32
{
    return ((((tables_0[_S1184].right_0.pairs_0[_S1185 / u32(2)]) >> ((u32(16) * ((_S1185 & (u32(1)))))))) & (u32(65535)));
}

fn halves_operatorx5Bx5D_get_3( _S1186 : i32,  _S1187 : u32) -> u32
{
    return ((((tables_0[_S1186].inverse_0.pairs_0[_S1187 / u32(2)]) >> ((u32(16) * ((_S1187 & (u32(1)))))))) & (u32(65535)));
}

struct sign_weights_0
{
     w_17 : array<u32, i32(5)>,
     left_17 : i32,
     right_1 : i32,
};

fn signed_bytes_operatorx5Bx5D_get_0( _S1188 : i32,  _S1189 : u32) -> i32
{
    return byte_of_0(tables_0[_S1188].signs_0.fours_0[_S1189 / u32(4)], (_S1189 & (u32(3))));
}

fn read_sign_weights_0( d_7 : ptr<function, bit_stream_0>,  depth_11 : u32,  area_8 : u32,  component_8 : u32,  subband_3 : u32,  past_0 : u32) -> sign_weights_0
{
    var _S1190 : bool;
    var _S1191 : i32;
    var _S1192 : bool;
    var _S1193 : bool;
    var _S1194 : u32 = (min(depth_11 - (subband_3 + u32(2)) / u32(3), u32(3)) * u32(3) + (subband_3 - u32(1)) % u32(3)) * u32(21);
    var e_2 : i32 = ((i32(scale_at_0(component_8 * u32(22) + subband_3)) - i32(34)) >> (u32(1)));
    var w_18 : array<i32, i32(21)>;
    w_18[u32(0)] = signed_bytes_operatorx5Bx5D_get_0(i32(0), _S1194);
    w_18[u32(1)] = signed_bytes_operatorx5Bx5D_get_0(i32(0), _S1194 + u32(1));
    w_18[u32(2)] = signed_bytes_operatorx5Bx5D_get_0(i32(0), _S1194 + u32(2));
    w_18[u32(3)] = signed_bytes_operatorx5Bx5D_get_0(i32(0), _S1194 + u32(3));
    w_18[u32(4)] = signed_bytes_operatorx5Bx5D_get_0(i32(0), _S1194 + u32(4));
    w_18[u32(5)] = signed_bytes_operatorx5Bx5D_get_0(i32(0), _S1194 + u32(5));
    w_18[u32(6)] = signed_bytes_operatorx5Bx5D_get_0(i32(0), _S1194 + u32(6));
    w_18[u32(7)] = signed_bytes_operatorx5Bx5D_get_0(i32(0), _S1194 + u32(7));
    w_18[u32(8)] = signed_bytes_operatorx5Bx5D_get_0(i32(0), _S1194 + u32(8));
    w_18[u32(9)] = signed_bytes_operatorx5Bx5D_get_0(i32(0), _S1194 + u32(9));
    w_18[u32(10)] = signed_bytes_operatorx5Bx5D_get_0(i32(0), _S1194 + u32(10));
    w_18[u32(11)] = signed_bytes_operatorx5Bx5D_get_0(i32(0), _S1194 + u32(11));
    w_18[u32(12)] = signed_bytes_operatorx5Bx5D_get_0(i32(0), _S1194 + u32(12));
    w_18[u32(13)] = signed_bytes_operatorx5Bx5D_get_0(i32(0), _S1194 + u32(13));
    w_18[u32(14)] = signed_bytes_operatorx5Bx5D_get_0(i32(0), _S1194 + u32(14));
    w_18[u32(15)] = signed_bytes_operatorx5Bx5D_get_0(i32(0), _S1194 + u32(15));
    w_18[u32(16)] = signed_bytes_operatorx5Bx5D_get_0(i32(0), _S1194 + u32(16));
    w_18[u32(17)] = signed_bytes_operatorx5Bx5D_get_0(i32(0), _S1194 + u32(17));
    w_18[u32(18)] = signed_bytes_operatorx5Bx5D_get_0(i32(0), _S1194 + u32(18));
    w_18[u32(19)] = signed_bytes_operatorx5Bx5D_get_0(i32(0), _S1194 + u32(19));
    w_18[u32(20)] = signed_bytes_operatorx5Bx5D_get_0(i32(0), _S1194 + u32(20));
    var _S1195 : u32;
    if(e_2 < i32(0))
    {
        _S1195 = (area_8 >> (u32(- e_2)));
    }
    else
    {
        _S1195 = (area_8 << (u32(e_2)));
    }
    var _S1196 : bool;
    if(_S1195 >= u32(256))
    {
        var _S1197 : u32 = (*d_7).raw_0;
        (*d_7).raw_0 = (*d_7).raw_0 + u32(1);
        _S1196 = (((raw_window_0(_S1197)) & (u32(1)))) != u32(0);
    }
    else
    {
        _S1196 = false;
    }
    if(_S1196)
    {
        loop
        {
            loop
            {
                loop
                {
                    var _S1198 : bool = ((((past_0 >> (u32(0)))) & (u32(1)))) == u32(0);
                    _S1190 = _S1198;
                    if(_S1198)
                    {
                        break;
                    }
                    var p_21 : u32 = raw_window_0((*d_7).raw_0);
                    var n_33 : u32 = firstbitlow_0((p_21 | (u32(64))));
                    var _S1199 : u32 = (u32(1) << (n_33));
                    var _S1200 : u32 = u32(2) * n_33;
                    var x_23 : u32 = ((((((_S1199 | (((((p_21 >> ((n_33 + u32(1))))) & ((_S1199 - u32(1)))))))) - u32(1)) << (u32(3)))) | (((((p_21 >> ((_S1200 + u32(1))))) & (u32(7))))));
                    (*d_7).raw_0 = (*d_7).raw_0 + (_S1200 + u32(4));
                    var _S1201 : i32 = w_18[u32(0)];
                    if(((x_23 & (u32(1)))) != u32(0))
                    {
                        _S1191 = - i32(x_23 / u32(2)) - i32(1);
                    }
                    else
                    {
                        _S1191 = i32(x_23 / u32(2));
                    }
                    w_18[u32(0)] = clamp(_S1201 + _S1191, i32(-127), i32(127));
                    break;
                }
                break;
            }
            loop
            {
                loop
                {
                    if(_S1190)
                    {
                        break;
                    }
                    var p_22 : u32 = raw_window_0((*d_7).raw_0);
                    var n_34 : u32 = firstbitlow_0((p_22 | (u32(64))));
                    var _S1202 : u32 = (u32(1) << (n_34));
                    var _S1203 : u32 = u32(2) * n_34;
                    var x_24 : u32 = ((((((_S1202 | (((((p_22 >> ((n_34 + u32(1))))) & ((_S1202 - u32(1)))))))) - u32(1)) << (u32(3)))) | (((((p_22 >> ((_S1203 + u32(1))))) & (u32(7))))));
                    (*d_7).raw_0 = (*d_7).raw_0 + (_S1203 + u32(4));
                    var _S1204 : i32 = w_18[u32(1)];
                    if(((x_24 & (u32(1)))) != u32(0))
                    {
                        _S1191 = - i32(x_24 / u32(2)) - i32(1);
                    }
                    else
                    {
                        _S1191 = i32(x_24 / u32(2));
                    }
                    w_18[u32(1)] = clamp(_S1204 + _S1191, i32(-127), i32(127));
                    break;
                }
                break;
            }
            loop
            {
                loop
                {
                    if(_S1190)
                    {
                        break;
                    }
                    var p_23 : u32 = raw_window_0((*d_7).raw_0);
                    var n_35 : u32 = firstbitlow_0((p_23 | (u32(64))));
                    var _S1205 : u32 = (u32(1) << (n_35));
                    var _S1206 : u32 = u32(2) * n_35;
                    var x_25 : u32 = ((((((_S1205 | (((((p_23 >> ((n_35 + u32(1))))) & ((_S1205 - u32(1)))))))) - u32(1)) << (u32(3)))) | (((((p_23 >> ((_S1206 + u32(1))))) & (u32(7))))));
                    (*d_7).raw_0 = (*d_7).raw_0 + (_S1206 + u32(4));
                    var _S1207 : i32 = w_18[u32(2)];
                    if(((x_25 & (u32(1)))) != u32(0))
                    {
                        _S1191 = - i32(x_25 / u32(2)) - i32(1);
                    }
                    else
                    {
                        _S1191 = i32(x_25 / u32(2));
                    }
                    w_18[u32(2)] = clamp(_S1207 + _S1191, i32(-127), i32(127));
                    break;
                }
                break;
            }
            loop
            {
                loop
                {
                    if(_S1190)
                    {
                        break;
                    }
                    var p_24 : u32 = raw_window_0((*d_7).raw_0);
                    var n_36 : u32 = firstbitlow_0((p_24 | (u32(64))));
                    var _S1208 : u32 = (u32(1) << (n_36));
                    var _S1209 : u32 = u32(2) * n_36;
                    var x_26 : u32 = ((((((_S1208 | (((((p_24 >> ((n_36 + u32(1))))) & ((_S1208 - u32(1)))))))) - u32(1)) << (u32(3)))) | (((((p_24 >> ((_S1209 + u32(1))))) & (u32(7))))));
                    (*d_7).raw_0 = (*d_7).raw_0 + (_S1209 + u32(4));
                    var _S1210 : i32 = w_18[u32(3)];
                    if(((x_26 & (u32(1)))) != u32(0))
                    {
                        _S1191 = - i32(x_26 / u32(2)) - i32(1);
                    }
                    else
                    {
                        _S1191 = i32(x_26 / u32(2));
                    }
                    w_18[u32(3)] = clamp(_S1210 + _S1191, i32(-127), i32(127));
                    break;
                }
                break;
            }
            loop
            {
                loop
                {
                    if(_S1190)
                    {
                        break;
                    }
                    var p_25 : u32 = raw_window_0((*d_7).raw_0);
                    var n_37 : u32 = firstbitlow_0((p_25 | (u32(64))));
                    var _S1211 : u32 = (u32(1) << (n_37));
                    var _S1212 : u32 = u32(2) * n_37;
                    var x_27 : u32 = ((((((_S1211 | (((((p_25 >> ((n_37 + u32(1))))) & ((_S1211 - u32(1)))))))) - u32(1)) << (u32(3)))) | (((((p_25 >> ((_S1212 + u32(1))))) & (u32(7))))));
                    (*d_7).raw_0 = (*d_7).raw_0 + (_S1212 + u32(4));
                    var _S1213 : i32 = w_18[u32(4)];
                    if(((x_27 & (u32(1)))) != u32(0))
                    {
                        _S1191 = - i32(x_27 / u32(2)) - i32(1);
                    }
                    else
                    {
                        _S1191 = i32(x_27 / u32(2));
                    }
                    w_18[u32(4)] = clamp(_S1213 + _S1191, i32(-127), i32(127));
                    break;
                }
                break;
            }
            loop
            {
                loop
                {
                    var _S1214 : bool = ((((past_0 >> (u32(1)))) & (u32(1)))) == u32(0);
                    _S1192 = _S1214;
                    if(_S1214)
                    {
                        break;
                    }
                    var p_26 : u32 = raw_window_0((*d_7).raw_0);
                    var n_38 : u32 = firstbitlow_0((p_26 | (u32(64))));
                    var _S1215 : u32 = (u32(1) << (n_38));
                    var _S1216 : u32 = u32(2) * n_38;
                    var x_28 : u32 = ((((((_S1215 | (((((p_26 >> ((n_38 + u32(1))))) & ((_S1215 - u32(1)))))))) - u32(1)) << (u32(3)))) | (((((p_26 >> ((_S1216 + u32(1))))) & (u32(7))))));
                    (*d_7).raw_0 = (*d_7).raw_0 + (_S1216 + u32(4));
                    var _S1217 : i32 = w_18[u32(5)];
                    if(((x_28 & (u32(1)))) != u32(0))
                    {
                        _S1191 = - i32(x_28 / u32(2)) - i32(1);
                    }
                    else
                    {
                        _S1191 = i32(x_28 / u32(2));
                    }
                    w_18[u32(5)] = clamp(_S1217 + _S1191, i32(-127), i32(127));
                    break;
                }
                break;
            }
            loop
            {
                loop
                {
                    if(_S1192)
                    {
                        break;
                    }
                    var p_27 : u32 = raw_window_0((*d_7).raw_0);
                    var n_39 : u32 = firstbitlow_0((p_27 | (u32(64))));
                    var _S1218 : u32 = (u32(1) << (n_39));
                    var _S1219 : u32 = u32(2) * n_39;
                    var x_29 : u32 = ((((((_S1218 | (((((p_27 >> ((n_39 + u32(1))))) & ((_S1218 - u32(1)))))))) - u32(1)) << (u32(3)))) | (((((p_27 >> ((_S1219 + u32(1))))) & (u32(7))))));
                    (*d_7).raw_0 = (*d_7).raw_0 + (_S1219 + u32(4));
                    var _S1220 : i32 = w_18[u32(6)];
                    if(((x_29 & (u32(1)))) != u32(0))
                    {
                        _S1191 = - i32(x_29 / u32(2)) - i32(1);
                    }
                    else
                    {
                        _S1191 = i32(x_29 / u32(2));
                    }
                    w_18[u32(6)] = clamp(_S1220 + _S1191, i32(-127), i32(127));
                    break;
                }
                break;
            }
            loop
            {
                loop
                {
                    if(_S1192)
                    {
                        break;
                    }
                    var p_28 : u32 = raw_window_0((*d_7).raw_0);
                    var n_40 : u32 = firstbitlow_0((p_28 | (u32(64))));
                    var _S1221 : u32 = (u32(1) << (n_40));
                    var _S1222 : u32 = u32(2) * n_40;
                    var x_30 : u32 = ((((((_S1221 | (((((p_28 >> ((n_40 + u32(1))))) & ((_S1221 - u32(1)))))))) - u32(1)) << (u32(3)))) | (((((p_28 >> ((_S1222 + u32(1))))) & (u32(7))))));
                    (*d_7).raw_0 = (*d_7).raw_0 + (_S1222 + u32(4));
                    var _S1223 : i32 = w_18[u32(7)];
                    if(((x_30 & (u32(1)))) != u32(0))
                    {
                        _S1191 = - i32(x_30 / u32(2)) - i32(1);
                    }
                    else
                    {
                        _S1191 = i32(x_30 / u32(2));
                    }
                    w_18[u32(7)] = clamp(_S1223 + _S1191, i32(-127), i32(127));
                    break;
                }
                break;
            }
            loop
            {
                loop
                {
                    if(_S1192)
                    {
                        break;
                    }
                    var p_29 : u32 = raw_window_0((*d_7).raw_0);
                    var n_41 : u32 = firstbitlow_0((p_29 | (u32(64))));
                    var _S1224 : u32 = (u32(1) << (n_41));
                    var _S1225 : u32 = u32(2) * n_41;
                    var x_31 : u32 = ((((((_S1224 | (((((p_29 >> ((n_41 + u32(1))))) & ((_S1224 - u32(1)))))))) - u32(1)) << (u32(3)))) | (((((p_29 >> ((_S1225 + u32(1))))) & (u32(7))))));
                    (*d_7).raw_0 = (*d_7).raw_0 + (_S1225 + u32(4));
                    var _S1226 : i32 = w_18[u32(8)];
                    if(((x_31 & (u32(1)))) != u32(0))
                    {
                        _S1191 = - i32(x_31 / u32(2)) - i32(1);
                    }
                    else
                    {
                        _S1191 = i32(x_31 / u32(2));
                    }
                    w_18[u32(8)] = clamp(_S1226 + _S1191, i32(-127), i32(127));
                    break;
                }
                break;
            }
            loop
            {
                loop
                {
                    if(_S1192)
                    {
                        break;
                    }
                    var p_30 : u32 = raw_window_0((*d_7).raw_0);
                    var n_42 : u32 = firstbitlow_0((p_30 | (u32(64))));
                    var _S1227 : u32 = (u32(1) << (n_42));
                    var _S1228 : u32 = u32(2) * n_42;
                    var x_32 : u32 = ((((((_S1227 | (((((p_30 >> ((n_42 + u32(1))))) & ((_S1227 - u32(1)))))))) - u32(1)) << (u32(3)))) | (((((p_30 >> ((_S1228 + u32(1))))) & (u32(7))))));
                    (*d_7).raw_0 = (*d_7).raw_0 + (_S1228 + u32(4));
                    var _S1229 : i32 = w_18[u32(9)];
                    if(((x_32 & (u32(1)))) != u32(0))
                    {
                        _S1191 = - i32(x_32 / u32(2)) - i32(1);
                    }
                    else
                    {
                        _S1191 = i32(x_32 / u32(2));
                    }
                    w_18[u32(9)] = clamp(_S1229 + _S1191, i32(-127), i32(127));
                    break;
                }
                break;
            }
            loop
            {
                loop
                {
                    var _S1230 : bool = ((((past_0 >> (u32(2)))) & (u32(1)))) == u32(0);
                    _S1193 = _S1230;
                    if(_S1230)
                    {
                        break;
                    }
                    var p_31 : u32 = raw_window_0((*d_7).raw_0);
                    var n_43 : u32 = firstbitlow_0((p_31 | (u32(64))));
                    var _S1231 : u32 = (u32(1) << (n_43));
                    var _S1232 : u32 = u32(2) * n_43;
                    var x_33 : u32 = ((((((_S1231 | (((((p_31 >> ((n_43 + u32(1))))) & ((_S1231 - u32(1)))))))) - u32(1)) << (u32(3)))) | (((((p_31 >> ((_S1232 + u32(1))))) & (u32(7))))));
                    (*d_7).raw_0 = (*d_7).raw_0 + (_S1232 + u32(4));
                    var _S1233 : i32 = w_18[u32(10)];
                    if(((x_33 & (u32(1)))) != u32(0))
                    {
                        _S1191 = - i32(x_33 / u32(2)) - i32(1);
                    }
                    else
                    {
                        _S1191 = i32(x_33 / u32(2));
                    }
                    w_18[u32(10)] = clamp(_S1233 + _S1191, i32(-127), i32(127));
                    break;
                }
                break;
            }
            loop
            {
                loop
                {
                    if(_S1193)
                    {
                        break;
                    }
                    var p_32 : u32 = raw_window_0((*d_7).raw_0);
                    var n_44 : u32 = firstbitlow_0((p_32 | (u32(64))));
                    var _S1234 : u32 = (u32(1) << (n_44));
                    var _S1235 : u32 = u32(2) * n_44;
                    var x_34 : u32 = ((((((_S1234 | (((((p_32 >> ((n_44 + u32(1))))) & ((_S1234 - u32(1)))))))) - u32(1)) << (u32(3)))) | (((((p_32 >> ((_S1235 + u32(1))))) & (u32(7))))));
                    (*d_7).raw_0 = (*d_7).raw_0 + (_S1235 + u32(4));
                    var _S1236 : i32 = w_18[u32(11)];
                    if(((x_34 & (u32(1)))) != u32(0))
                    {
                        _S1191 = - i32(x_34 / u32(2)) - i32(1);
                    }
                    else
                    {
                        _S1191 = i32(x_34 / u32(2));
                    }
                    w_18[u32(11)] = clamp(_S1236 + _S1191, i32(-127), i32(127));
                    break;
                }
                break;
            }
            loop
            {
                loop
                {
                    if(_S1193)
                    {
                        break;
                    }
                    var p_33 : u32 = raw_window_0((*d_7).raw_0);
                    var n_45 : u32 = firstbitlow_0((p_33 | (u32(64))));
                    var _S1237 : u32 = (u32(1) << (n_45));
                    var _S1238 : u32 = u32(2) * n_45;
                    var x_35 : u32 = ((((((_S1237 | (((((p_33 >> ((n_45 + u32(1))))) & ((_S1237 - u32(1)))))))) - u32(1)) << (u32(3)))) | (((((p_33 >> ((_S1238 + u32(1))))) & (u32(7))))));
                    (*d_7).raw_0 = (*d_7).raw_0 + (_S1238 + u32(4));
                    var _S1239 : i32 = w_18[u32(12)];
                    if(((x_35 & (u32(1)))) != u32(0))
                    {
                        _S1191 = - i32(x_35 / u32(2)) - i32(1);
                    }
                    else
                    {
                        _S1191 = i32(x_35 / u32(2));
                    }
                    w_18[u32(12)] = clamp(_S1239 + _S1191, i32(-127), i32(127));
                    break;
                }
                break;
            }
            loop
            {
                loop
                {
                    if(_S1193)
                    {
                        break;
                    }
                    var p_34 : u32 = raw_window_0((*d_7).raw_0);
                    var n_46 : u32 = firstbitlow_0((p_34 | (u32(64))));
                    var _S1240 : u32 = (u32(1) << (n_46));
                    var _S1241 : u32 = u32(2) * n_46;
                    var x_36 : u32 = ((((((_S1240 | (((((p_34 >> ((n_46 + u32(1))))) & ((_S1240 - u32(1)))))))) - u32(1)) << (u32(3)))) | (((((p_34 >> ((_S1241 + u32(1))))) & (u32(7))))));
                    (*d_7).raw_0 = (*d_7).raw_0 + (_S1241 + u32(4));
                    var _S1242 : i32 = w_18[u32(13)];
                    if(((x_36 & (u32(1)))) != u32(0))
                    {
                        _S1191 = - i32(x_36 / u32(2)) - i32(1);
                    }
                    else
                    {
                        _S1191 = i32(x_36 / u32(2));
                    }
                    w_18[u32(13)] = clamp(_S1242 + _S1191, i32(-127), i32(127));
                    break;
                }
                break;
            }
            loop
            {
                loop
                {
                    if(_S1193)
                    {
                        break;
                    }
                    var p_35 : u32 = raw_window_0((*d_7).raw_0);
                    var n_47 : u32 = firstbitlow_0((p_35 | (u32(64))));
                    var _S1243 : u32 = (u32(1) << (n_47));
                    var _S1244 : u32 = u32(2) * n_47;
                    var x_37 : u32 = ((((((_S1243 | (((((p_35 >> ((n_47 + u32(1))))) & ((_S1243 - u32(1)))))))) - u32(1)) << (u32(3)))) | (((((p_35 >> ((_S1244 + u32(1))))) & (u32(7))))));
                    (*d_7).raw_0 = (*d_7).raw_0 + (_S1244 + u32(4));
                    var _S1245 : i32 = w_18[u32(14)];
                    if(((x_37 & (u32(1)))) != u32(0))
                    {
                        _S1191 = - i32(x_37 / u32(2)) - i32(1);
                    }
                    else
                    {
                        _S1191 = i32(x_37 / u32(2));
                    }
                    w_18[u32(14)] = clamp(_S1245 + _S1191, i32(-127), i32(127));
                    break;
                }
                break;
            }
            var p_36 : u32 = raw_window_0((*d_7).raw_0);
            var n_48 : u32 = firstbitlow_0((p_36 | (u32(64))));
            var _S1246 : u32 = (u32(1) << (n_48));
            var _S1247 : u32 = u32(2) * n_48;
            var x_38 : u32 = ((((((_S1246 | (((((p_36 >> ((n_48 + u32(1))))) & ((_S1246 - u32(1)))))))) - u32(1)) << (u32(3)))) | (((((p_36 >> ((_S1247 + u32(1))))) & (u32(7))))));
            (*d_7).raw_0 = (*d_7).raw_0 + (_S1247 + u32(4));
            var _S1248 : i32 = w_18[u32(15)];
            if(((x_38 & (u32(1)))) != u32(0))
            {
                _S1191 = - i32(x_38 / u32(2)) - i32(1);
            }
            else
            {
                _S1191 = i32(x_38 / u32(2));
            }
            w_18[u32(15)] = clamp(_S1248 + _S1191, i32(-127), i32(127));
            var p_37 : u32 = raw_window_0((*d_7).raw_0);
            var n_49 : u32 = firstbitlow_0((p_37 | (u32(64))));
            var _S1249 : u32 = (u32(1) << (n_49));
            var _S1250 : u32 = u32(2) * n_49;
            var x_39 : u32 = ((((((_S1249 | (((((p_37 >> ((n_49 + u32(1))))) & ((_S1249 - u32(1)))))))) - u32(1)) << (u32(3)))) | (((((p_37 >> ((_S1250 + u32(1))))) & (u32(7))))));
            (*d_7).raw_0 = (*d_7).raw_0 + (_S1250 + u32(4));
            var _S1251 : i32 = w_18[u32(16)];
            if(((x_39 & (u32(1)))) != u32(0))
            {
                _S1191 = - i32(x_39 / u32(2)) - i32(1);
            }
            else
            {
                _S1191 = i32(x_39 / u32(2));
            }
            w_18[u32(16)] = clamp(_S1251 + _S1191, i32(-127), i32(127));
            var p_38 : u32 = raw_window_0((*d_7).raw_0);
            var n_50 : u32 = firstbitlow_0((p_38 | (u32(64))));
            var _S1252 : u32 = (u32(1) << (n_50));
            var _S1253 : u32 = u32(2) * n_50;
            var x_40 : u32 = ((((((_S1252 | (((((p_38 >> ((n_50 + u32(1))))) & ((_S1252 - u32(1)))))))) - u32(1)) << (u32(3)))) | (((((p_38 >> ((_S1253 + u32(1))))) & (u32(7))))));
            (*d_7).raw_0 = (*d_7).raw_0 + (_S1253 + u32(4));
            var _S1254 : i32 = w_18[u32(17)];
            if(((x_40 & (u32(1)))) != u32(0))
            {
                _S1191 = - i32(x_40 / u32(2)) - i32(1);
            }
            else
            {
                _S1191 = i32(x_40 / u32(2));
            }
            w_18[u32(17)] = clamp(_S1254 + _S1191, i32(-127), i32(127));
            var p_39 : u32 = raw_window_0((*d_7).raw_0);
            var n_51 : u32 = firstbitlow_0((p_39 | (u32(64))));
            var _S1255 : u32 = (u32(1) << (n_51));
            var _S1256 : u32 = u32(2) * n_51;
            var x_41 : u32 = ((((((_S1255 | (((((p_39 >> ((n_51 + u32(1))))) & ((_S1255 - u32(1)))))))) - u32(1)) << (u32(3)))) | (((((p_39 >> ((_S1256 + u32(1))))) & (u32(7))))));
            (*d_7).raw_0 = (*d_7).raw_0 + (_S1256 + u32(4));
            var _S1257 : i32 = w_18[u32(18)];
            if(((x_41 & (u32(1)))) != u32(0))
            {
                _S1191 = - i32(x_41 / u32(2)) - i32(1);
            }
            else
            {
                _S1191 = i32(x_41 / u32(2));
            }
            w_18[u32(18)] = clamp(_S1257 + _S1191, i32(-127), i32(127));
            var p_40 : u32 = raw_window_0((*d_7).raw_0);
            var n_52 : u32 = firstbitlow_0((p_40 | (u32(64))));
            var _S1258 : u32 = (u32(1) << (n_52));
            var _S1259 : u32 = u32(2) * n_52;
            var x_42 : u32 = ((((((_S1258 | (((((p_40 >> ((n_52 + u32(1))))) & ((_S1258 - u32(1)))))))) - u32(1)) << (u32(3)))) | (((((p_40 >> ((_S1259 + u32(1))))) & (u32(7))))));
            (*d_7).raw_0 = (*d_7).raw_0 + (_S1259 + u32(4));
            var _S1260 : i32 = w_18[u32(19)];
            if(((x_42 & (u32(1)))) != u32(0))
            {
                _S1191 = - i32(x_42 / u32(2)) - i32(1);
            }
            else
            {
                _S1191 = i32(x_42 / u32(2));
            }
            w_18[u32(19)] = clamp(_S1260 + _S1191, i32(-127), i32(127));
            var p_41 : u32 = raw_window_0((*d_7).raw_0);
            var n_53 : u32 = firstbitlow_0((p_41 | (u32(64))));
            var _S1261 : u32 = (u32(1) << (n_53));
            var _S1262 : u32 = u32(2) * n_53;
            var x_43 : u32 = ((((((_S1261 | (((((p_41 >> ((n_53 + u32(1))))) & ((_S1261 - u32(1)))))))) - u32(1)) << (u32(3)))) | (((((p_41 >> ((_S1262 + u32(1))))) & (u32(7))))));
            (*d_7).raw_0 = (*d_7).raw_0 + (_S1262 + u32(4));
            var _S1263 : i32 = w_18[u32(20)];
            if(((x_43 & (u32(1)))) != u32(0))
            {
                _S1191 = - i32(x_43 / u32(2)) - i32(1);
            }
            else
            {
                _S1191 = i32(x_43 / u32(2));
            }
            w_18[u32(20)] = clamp(_S1263 + _S1191, i32(-127), i32(127));
            break;
        }
    }
    var t_6 : sign_weights_0;
    t_6.w_17[u32(0)] = (((((u32(((w_18[u32(0)]) & (i32(255)))) | (((u32(((w_18[u32(5)]) & (i32(255)))) << (u32(8))))))) | (((u32(((w_18[u32(10)]) & (i32(255)))) << (u32(16))))))) | (((u32(w_18[u32(15)]) << (u32(24))))));
    t_6.w_17[u32(1)] = (((((u32(((w_18[u32(1)]) & (i32(255)))) | (((u32(((w_18[u32(6)]) & (i32(255)))) << (u32(8))))))) | (((u32(((w_18[u32(11)]) & (i32(255)))) << (u32(16))))))) | (((u32(w_18[u32(16)]) << (u32(24))))));
    t_6.w_17[u32(2)] = (((((u32(((w_18[u32(2)]) & (i32(255)))) | (((u32(((w_18[u32(7)]) & (i32(255)))) << (u32(8))))))) | (((u32(((w_18[u32(12)]) & (i32(255)))) << (u32(16))))))) | (((u32(w_18[u32(17)]) << (u32(24))))));
    t_6.w_17[u32(3)] = (((((u32(((w_18[u32(3)]) & (i32(255)))) | (((u32(((w_18[u32(8)]) & (i32(255)))) << (u32(8))))))) | (((u32(((w_18[u32(13)]) & (i32(255)))) << (u32(16))))))) | (((u32(w_18[u32(18)]) << (u32(24))))));
    t_6.w_17[u32(4)] = (((((u32(((w_18[u32(4)]) & (i32(255)))) | (((u32(((w_18[u32(9)]) & (i32(255)))) << (u32(8))))))) | (((u32(((w_18[u32(14)]) & (i32(255)))) << (u32(16))))))) | (u32(0)));
    t_6.left_17 = w_18[i32(19)];
    t_6.right_1 = w_18[i32(20)];
    return t_6;
}

fn scale_of_0( component_9 : u32,  subband_4 : u32,  there_0 : bool) -> u32
{
    var _S1264 : u32;
    if(there_0)
    {
        _S1264 = scale_at_0(component_9 * u32(22) + subband_4);
    }
    else
    {
        _S1264 = u32(0);
    }
    return _S1264;
}

struct uint64_t_0
{
     v_42 : wide_words_0,
};

fn uint64_t_x24init_0( n_54 : u32) -> uint64_t_0
{
    var _S1265 : uint64_t_0;
    _S1265.v_42 = wide_words_x24init_0(n_54, u32(0));
    return _S1265;
}

fn uint64_t_x24init_1( n_55 : i32) -> uint64_t_0
{
    var _S1266 : uint64_t_0;
    _S1266.v_42 = wide_words_x24init_0(u32(n_55), u32((n_55 >> (u32(31)))));
    return _S1266;
}

fn uint64_t_x24init_2( v_43 : wide_words_0) -> uint64_t_0
{
    var _S1267 : uint64_t_0;
    _S1267.v_42 = v_43;
    return _S1267;
}

fn x2A_1( a_48 : uint64_t_0,  b_44 : uint64_t_0) -> uint64_t_0
{
    return uint64_t_x24init_2(wide_words_times_0(a_48.v_42, b_44.v_42));
}

fn x3Cx3C_1( a_49 : uint64_t_0,  n_56 : u32) -> uint64_t_0
{
    return uint64_t_x24init_2(wide_words_left_0(a_49.v_42, n_56));
}

fn x2B_1( a_50 : uint64_t_0,  b_45 : uint64_t_0) -> uint64_t_0
{
    return uint64_t_x24init_2(wide_words_plus_0(a_50.v_42, b_45.v_42));
}

fn x3Ex3E_1( a_51 : uint64_t_0,  n_57 : u32) -> uint64_t_0
{
    return uint64_t_x24init_2(wide_words_right_0(a_51.v_42, n_57, u32(0)));
}

fn x3C_0( a_52 : uint64_t_0,  b_46 : uint64_t_0) -> bool
{
    var _S1268 : bool;
    if((a_52.v_42.high_3) < (b_46.v_42.high_3))
    {
        _S1268 = true;
    }
    else
    {
        if((a_52.v_42.high_3) == (b_46.v_42.high_3))
        {
            _S1268 = (a_52.v_42.low_4) < (b_46.v_42.low_4);
        }
        else
        {
            _S1268 = false;
        }
    }
    return _S1268;
}

fn uint_x24init_0( n_58 : uint64_t_0) -> u32
{
    return n_58.v_42.low_4;
}

fn scaled_weight_0( w_19 : u32,  h_5 : i32) -> u32
{
    var _S1269 : uint64_t_0 = uint64_t_x24init_0(w_19);
    var _S1270 : i32;
    if(((h_5 & (i32(1)))) != i32(0))
    {
        _S1270 = i32(46341);
    }
    else
    {
        _S1270 = i32(32768);
    }
    var v_44 : uint64_t_0 = x2A_1(_S1269, uint64_t_x24init_1(_S1270));
    var s_9 : i32 = i32(21) - ((h_5 >> (u32(1))));
    var r_43 : uint64_t_0;
    if(s_9 > i32(0))
    {
        r_43 = x3Ex3E_1(x2B_1(v_44, x3Cx3C_1(uint64_t_x24init_1(i32(1)), u32(s_9 - i32(1)))), u32(s_9));
    }
    else
    {
        r_43 = x3Cx3C_1(v_44, u32(- s_9));
    }
    var _S1271 : u32;
    if(x3C_0(r_43, uint64_t_x24init_1(i32(4000000))))
    {
        _S1271 = uint_x24init_0(r_43);
    }
    else
    {
        _S1271 = u32(4000000);
    }
    return _S1271;
}

fn weight_of_0( i_38 : u32,  depths_2 : u32,  component_10 : u32,  subband_5 : u32) -> u32
{
    var _S1272 : bool = subband_5 != u32(0);
    var kind_2 : u32;
    if(_S1272)
    {
        kind_2 = (subband_5 - u32(1)) % u32(3);
    }
    else
    {
        kind_2 = u32(0);
    }
    var row_10 : u32;
    if(_S1272)
    {
        row_10 = u32(1) + kind_2 * u32(3) + min(depths_2 - (subband_5 + u32(2)) / u32(3), u32(2));
    }
    else
    {
        row_10 = u32(0);
    }
    var first_40 : u32 = row_10 * u32(29);
    var own_1 : i32 = i32(scale_at_0(component_10 * u32(22) + subband_5));
    var other_0 : u32;
    if(i_38 < u32(15))
    {
        if(i_38 < u32(3))
        {
            other_0 = scale_of_0(component_10, subband_5 - u32(3), subband_5 > u32(3));
        }
        else
        {
            if(i_38 < u32(7))
            {
                kind_2 = scale_of_0(component_10 - u32(1), subband_5, component_10 > u32(0));
            }
            else
            {
                if(i_38 < u32(9))
                {
                    kind_2 = scale_of_0(component_10 - u32(2), subband_5, component_10 > u32(1));
                }
                else
                {
                    if(i_38 < u32(12))
                    {
                        kind_2 = scale_of_0(component_10, subband_5 - u32(1), kind_2 > u32(0));
                    }
                    else
                    {
                        kind_2 = scale_of_0(component_10, subband_5 - u32(2), kind_2 > u32(1));
                    }
                }
            }
            other_0 = kind_2;
        }
        var w_20 : u32 = tables_0[i32(0)].weights_0[first_40 + u32(2) + i_38];
        if(other_0 != u32(0))
        {
            kind_2 = min(scaled_weight_0(w_20, own_1 - i32(other_0)), u32(65535));
        }
        else
        {
            kind_2 = u32(0);
        }
        return kind_2;
    }
    if(i_38 <= u32(16))
    {
        var _S1273 : bool = i_38 == u32(15);
        if(_S1273)
        {
            other_0 = first_40;
        }
        else
        {
            other_0 = first_40 + u32(22);
        }
        var _S1274 : i32;
        if(_S1273)
        {
            _S1274 = i32(1);
        }
        else
        {
            _S1274 = i32(0);
        }
        return u32(_S1274) + scaled_weight_0(tables_0[i32(0)].weights_0[other_0], i32(0)) + scaled_weight_0(tables_0[i32(0)].weights_0[other_0 + u32(1)], own_1 - i32(34));
    }
    if(i_38 == u32(17))
    {
        return min(((tables_0[i32(0)].weights_0[first_40 + u32(21)] + u32(512)) >> (u32(10))), u32(1023));
    }
    if(i_38 < u32(27))
    {
        if(i_38 < u32(22))
        {
            other_0 = u32(17) + i_38 - u32(18);
        }
        else
        {
            other_0 = u32(24) + i_38 - u32(22);
        }
        return min(((tables_0[i32(0)].weights_0[first_40 + other_0] + u32(32)) >> (u32(6))), u32(65535));
    }
    return u32(0);
}

fn from_lane_0( v_45 : u32,  lane_3 : u32) -> u32
{
    var _S1275 : u32 = subgroupShuffle(v_45, i32(lane_3));
    return _S1275;
}

fn near_of_0( pair_22 : u32,  at_26 : u32) -> vec2<u32>
{
    var m_0 : vec2<i32> = min(vec2<i32>(i32((pair_22 & (u32(32767)))), i32((((pair_22 >> (u32(16)))) & (u32(32767))))), vec2<i32>(i32(16)));
    var _S1276 : i32;
    if(((pair_22 & (u32(32768)))) != u32(0))
    {
        _S1276 = - m_0.x;
    }
    else
    {
        _S1276 = m_0.x;
    }
    var _S1277 : i32;
    if(((pair_22 & (u32(2147483648)))) != u32(0))
    {
        _S1277 = - m_0.y;
    }
    else
    {
        _S1277 = m_0.y;
    }
    return (((vec2<u32>(vec2<i32>(_S1276, _S1277)) & (vec2<u32>(u32(255))))) << (vec2<u32>((u32(8) * at_26))));
}

fn low_6( pair_23 : u32) -> u32
{
    return (pair_23 & (u32(65535)));
}

fn high_5( pair_24 : u32) -> u32
{
    return (pair_24 >> (u32(16)));
}

fn clipped_0( pair_25 : u32) -> u32
{
    return ((min(low_6(pair_25), u32(1023))) | ((((min(high_5(pair_25), u32(1023))) << (u32(16))))));
}

fn side_1( v_46 : u32,  lane_4 : u32,  n_59 : i32) -> u32
{
    var from_9 : i32 = i32(lane_4) + n_59;
    var got_2 : u32 = shuffle_0(v_46, (u32(from_9) & (u32(31))));
    var _S1278 : bool;
    if(from_9 < i32(0))
    {
        _S1278 = true;
    }
    else
    {
        _S1278 = from_9 > i32(31);
    }
    var _S1279 : u32;
    if(_S1278)
    {
        _S1279 = u32(0);
    }
    else
    {
        _S1279 = got_2;
    }
    return _S1279;
}

fn weigh_0( w_21 : u32,  i_39 : u32,  v_47 : u32) -> u32
{
    var _S1280 : u32 = from_lane_0(w_21, i_39);
    return _S1280 * v_47;
}

fn beside_0( left_18 : u32,  v_48 : u32,  right_2 : u32) -> u32
{
    return high_5(left_18) + high_5(v_48) + (((v_48 + right_2) << (u32(16))));
}

fn beside_1( v_49 : u32,  lane_5 : u32) -> u32
{
    var _S1281 : u32 = side_1(v_49, lane_5, i32(-1));
    var _S1282 : u32 = side_1(v_49, lane_5, i32(1));
    return beside_0(_S1281, v_49, _S1282);
}

fn dot4_0( a_53 : u32,  b_47 : u32,  c_12 : i32) -> i32
{
    return c_12 + ((i32((a_53 << (u32(24)))) >> (u32(24)))) * ((i32((b_47 << (u32(24)))) >> (u32(24)))) + ((i32((a_53 << (u32(16)))) >> (u32(24)))) * ((i32((b_47 << (u32(16)))) >> (u32(24)))) + ((i32((a_53 << (u32(8)))) >> (u32(24)))) * ((i32((b_47 << (u32(8)))) >> (u32(24)))) + ((i32((a_53 << (u32(0)))) >> (u32(24)))) * ((i32((b_47 << (u32(0)))) >> (u32(24))));
}

fn read_choices_1( d_8 : ptr<function, bit_stream_0>,  zero_1 : u32,  on_10 : bool) -> bool
{
    var who_4 : u32 = ballot_0(on_10);
    var rank_2 : u32 = countOneBits((who_4 & (((*d_8).below_0))));
    var _S1283 : u32 = countOneBits(who_4);
    var _S1284 : u32 = (rank_2 & (((*d_8).states_0 - u32(1))));
    var result_2 : bool = false;
    var from_10 : u32 = u32(0);
    loop
    {
        if(from_10 < _S1283)
        {
        }
        else
        {
            break;
        }
        var now_6 : bool;
        if(on_10)
        {
            now_6 = (rank_2 - from_10) < ((*d_8).states_0);
        }
        else
        {
            now_6 = false;
        }
        var x_44 : u32;
        if(now_6)
        {
            x_44 = state_0[_S1284];
        }
        else
        {
            x_44 = u32(0);
        }
        var slot_3 : u32 = (x_44 & (u32(4095)));
        var one_1 : bool = slot_3 >= zero_1;
        var _S1285 : u32;
        if(one_1)
        {
            _S1285 = u32(4096) - zero_1;
        }
        else
        {
            _S1285 = zero_1;
        }
        var _S1286 : u32 = _S1285 * ((x_44 >> (u32(12)))) + slot_3;
        var _S1287 : u32;
        if(one_1)
        {
            _S1287 = zero_1;
        }
        else
        {
            _S1287 = u32(0);
        }
        var x_45 : u32 = refill_0(&((*d_8)), _S1286 - _S1287, now_6);
        if(now_6)
        {
            state_0[_S1284] = x_45;
            result_2 = one_1;
        }
        workgroupBarrier();
        var _S1288 : u32 = (workgroupUniformLoad(&((stripLanes_0))));
        from_10 = from_10 + _S1288;
    }
    return result_2;
}

fn read_sign_0( d_9 : ptr<function, bit_stream_0>,  sum_13 : i32,  level_1 : u32,  context_7 : u32,  sure_0 : u32,  scale_1 : u32) -> bool
{
    var _S1289 : i32 = (((sum_13 << (u32(16)))) >> (u32(16)));
    var _S1290 : u32 = min(u32(4) * u32(abs(_S1289)), u32(65535));
    var _S1291 : u32 = shuffle_0(scale_1, (context_7 & (u32(31))));
    var _S1292 : i32;
    if(((context_7 & (u32(32)))) != u32(0))
    {
        _S1292 = i32(16);
    }
    else
    {
        _S1292 = i32(0);
    }
    var _S1293 : u32 = shuffle_0(sure_0, min(((_S1290 * ((((((min(level_1, u32(64))) << (u32(9)))) * ((((_S1291 >> (u32(_S1292)))) & (u32(65535))))) >> (u32(16))))) >> (u32(16))), u32(31)));
    var _S1294 : bool = level_1 != u32(0);
    var wrong_0 : bool = read_choices_1(&((*d_9)), _S1293, _S1294);
    var _S1295 : bool;
    if(_S1294)
    {
        _S1295 = wrong_0 != (_S1289 < i32(0));
    }
    else
    {
        _S1295 = false;
    }
    return _S1295;
}

fn any_bits_0( v_50 : u32,  lane_6 : u32) -> u32
{
    var _S1296 : u32 = shuffle_0(v_50, (lane_6 ^ (u32(1))));
    var _S1297 : u32 = (v_50 | (_S1296));
    var _S1298 : u32 = shuffle_0(_S1297, (lane_6 ^ (u32(2))));
    var _S1299 : u32 = (_S1297 | (_S1298));
    var _S1300 : u32 = shuffle_0(_S1299, (lane_6 ^ (u32(4))));
    var _S1301 : u32 = (_S1299 | (_S1300));
    var _S1302 : u32 = shuffle_0(_S1301, (lane_6 ^ (u32(8))));
    var _S1303 : u32 = (_S1301 | (_S1302));
    var _S1304 : u32 = shuffle_0(_S1303, (lane_6 ^ (u32(16))));
    return (_S1303 | (_S1304));
}

fn read_band_0( d_10 : ptr<function, bit_stream_0>,  s_10 : wavelet_strip_0,  component_11 : u32,  subband_6 : u32) -> bool
{
    var lane_7 : u32 = (*d_10).lane_0;
    var has_5 : u32 = helpers_0(component_11, subband_6);
    var h_6 : strip_band_0 = band_of_0((*d_10).lane_0, s_10, component_11, subband_6);
    var _S1305 : u32 = s_10.components_4 * h_6.area_7;
    var evenState_0 : u32 = u32(0);
    var oddState_0 : u32 = u32(0);
    var _S1306 : u32 = h_6.at_25 + (*d_10).lane_0;
    var i_40 : u32 = u32(0);
    var past_1 : u32 = u32(0);
    loop
    {
        if(i_40 < (min(component_11, u32(3))))
        {
        }
        else
        {
            break;
        }
        if((scale_at_0((component_11 - u32(1) - i_40) * u32(22) + subband_6)) != u32(0))
        {
            past_1 = (past_1 | (((u32(1) << (i_40)))));
        }
        i_40 = i_40 + u32(1);
    }
    var _S1307 : u32 = halves_operatorx5Bx5D_get_2(i32(0), lane_7);
    var _S1308 : u32 = ((halves_operatorx5Bx5D_get_3(i32(0), lane_7)) | ((((halves_operatorx5Bx5D_get_3(i32(0), u32(32) + lane_7)) << (u32(16))))));
    var _S1309 : u32 = ((h_6.keep_0) | ((((((h_6.keep_0) << (u32(1)))) & (u32(2147516416))))));
    var _S1310 : u32 = halvings_of_0(s_10, subband_6);
    var cols_18 : u32 = ((s_10.cols_11) >> (_S1310));
    var _S1311 : sign_weights_0 = read_sign_weights_0(&((*d_10)), s_10.depths_1, h_6.rows_17 * cols_18, component_11, subband_6, past_1);
    var _S1312 : vec2<u32> = vec2<u32>(vec2<i32>(i32(0)));
    var w_22 : u32 = weight_of_0(lane_7, s_10.depths_1, component_11, subband_6);
    var bias_0 : u32 = from_lane_0(w_22, u32(15));
    var _S1313 : bool = ((has_5 & (u32(1)))) != u32(0);
    var parentAt_0 : u32;
    if(_S1313)
    {
        parentAt_0 = band_of_0(lane_7, s_10, component_11, subband_6 - u32(3)).at_25 + ((lane_7 >> (u32(1))));
    }
    else
    {
        parentAt_0 = u32(0);
    }
    var y_24 : u32 = u32(0);
    var nearDown_0 : vec2<u32> = _S1312;
    var mine_0 : vec2<u32> = _S1312;
    var at_27 : u32 = _S1306;
    var subband1_0 : u32 = u32(0);
    var subband1Down_0 : u32 = u32(0);
    var subband1Up_0 : u32 = u32(0);
    var subband2_0 : u32 = u32(0);
    var subband2Down_0 : u32 = u32(0);
    var subband2Up_0 : u32 = u32(0);
    var parentDown_0 : u32 = u32(0);
    var parent_0 : u32 = u32(0);
    var joint_0 : u32 = bias_0;
    var parentUp_0 : u32 = u32(0);
    var sides_1 : u32 = u32(0);
    var up_0 : u32 = u32(0);
    var up2_0 : u32 = u32(0);
    var seen_0 : u32 = u32(0);
    var component1_0 : u32 = u32(0);
    var component1Down_0 : u32 = u32(0);
    var component2Down_0 : u32 = u32(0);
    var component2_0 : u32 = u32(0);
    var near_0 : vec2<u32> = _S1312;
    loop
    {
        if(y_24 <= (((s_10.rows_11) >> (_S1310))))
        {
        }
        else
        {
            break;
        }
        var _S1314 : bool = y_24 < (h_6.rows_17);
        var keep_1 : u32;
        if(_S1314)
        {
            keep_1 = h_6.keep_0;
        }
        else
        {
            keep_1 = u32(0);
        }
        var near_1 : vec2<u32> = (((nearDown_0 & (vec2<u32>(u32(16777215))))) | (mine_0));
        var behind_0 : array<u32, i32(3)>;
        behind_0[i32(0)] = u32(0);
        behind_0[i32(1)] = u32(0);
        behind_0[i32(2)] = u32(0);
        var mine_1 : vec2<u32>;
        if(_S1314)
        {
            if(((((past_1 >> (u32(0)))) & (u32(1)))) != u32(0))
            {
                var _S1315 : u32 = (levels_0[at_27 - h_6.area_7] & (_S1309));
                behind_0[u32(0)] = _S1315;
                mine_1 = (_S1312 | ((near_of_0(_S1315, u32(0)))));
            }
            else
            {
                mine_1 = _S1312;
            }
            var nearDown_1 : vec2<u32>;
            if(((((past_1 >> (u32(1)))) & (u32(1)))) != u32(0))
            {
                var _S1316 : u32 = (levels_0[at_27 - u32(2) * h_6.area_7] & (_S1309));
                behind_0[u32(1)] = _S1316;
                nearDown_1 = (mine_1 | ((near_of_0(_S1316, u32(1)))));
            }
            else
            {
                nearDown_1 = mine_1;
            }
            var nearDown_2 : vec2<u32>;
            if(((((past_1 >> (u32(2)))) & (u32(1)))) != u32(0))
            {
                var _S1317 : u32 = (levels_0[at_27 - u32(3) * h_6.area_7] & (_S1309));
                behind_0[u32(2)] = _S1317;
                nearDown_2 = (nearDown_1 | ((near_of_0(_S1317, u32(2)))));
            }
            else
            {
                nearDown_2 = nearDown_1;
            }
            nearDown_0 = nearDown_2;
        }
        else
        {
            nearDown_0 = _S1312;
        }
        var component1Down_1 : u32 = ((behind_0[i32(0)]) & (keep_1));
        var component2Down_1 : u32 = ((behind_0[i32(1)]) & (keep_1));
        var _S1318 : bool = ((has_5 & (u32(8)))) != u32(0);
        var subband1Down_1 : u32;
        if(_S1318)
        {
            var _S1319 : u32 = subband1_0;
            subband1Down_1 = (levels_0[at_27 - _S1305] & (keep_1));
            subband1_0 = subband1Down_0;
            subband1Up_0 = _S1319;
        }
        else
        {
            subband1Down_1 = subband1Down_0;
        }
        var _S1320 : bool = ((has_5 & (u32(16)))) != u32(0);
        var subband2Down_1 : u32;
        if(_S1320)
        {
            var _S1321 : u32 = subband2_0;
            subband2Down_1 = (levels_0[at_27 - u32(2) * _S1305] & (keep_1));
            subband2_0 = subband2Down_0;
            subband2Up_0 = _S1321;
        }
        else
        {
            subband2Down_1 = subband2Down_0;
        }
        var component1Down_2 : u32;
        var component2Down_2 : u32;
        if(((has_5 & (u32(32)))) != u32(0))
        {
            var _S1322 : u32 = clipped_0(component2Down_1);
            var _S1323 : u32 = clipped_0(subband1Down_1);
            var _S1324 : u32 = clipped_0(subband2Down_1);
            component1Down_2 = clipped_0(component1Down_1);
            component2Down_2 = _S1322;
            subband1Down_0 = _S1323;
            subband2Down_0 = _S1324;
        }
        else
        {
            component1Down_2 = component1Down_1;
            component2Down_2 = component2Down_1;
            subband1Down_0 = subband1Down_1;
            subband2Down_0 = subband2Down_1;
        }
        var e_3 : i32;
        var _S1325 : bool;
        if(_S1313)
        {
            var _S1326 : u32 = (y_24 & (u32(1)));
            if(y_24 == u32(0))
            {
                e_3 = i32(1);
            }
            else
            {
                e_3 = i32(0);
            }
            _S1325 = _S1326 != u32(e_3);
        }
        else
        {
            _S1325 = false;
        }
        var parentUp_1 : u32;
        var parentDown_1 : u32;
        var joint_1 : u32;
        if(_S1325)
        {
            var _S1327 : bool;
            if(lane_7 < (h_6.half_2))
            {
                _S1327 = (y_24 + u32(1)) < (h_6.rows_17);
            }
            else
            {
                _S1327 = false;
            }
            if(_S1327)
            {
                parentUp_1 = min((((levels_0[parentAt_0] >> ((u32(16) * ((lane_7 & (u32(1)))))))) & (u32(32767))), u32(1023));
            }
            else
            {
                parentUp_1 = u32(0);
            }
            var parentAt_1 : u32 = parentAt_0 + (h_6.half_2 + u32(1)) / u32(2);
            var left_19 : u32 = side_1(parentDown_0, lane_7, i32(-1));
            var right_3 : u32 = side_1(parentDown_0, lane_7, i32(1));
            var _S1328 : u32 = (left_19 | (((right_3 << (u32(16))))));
            var _S1329 : u32 = weigh_0(w_22, u32(0), parentDown_0);
            var _S1330 : u32 = bias_0 + _S1329;
            var _S1331 : u32 = weigh_0(w_22, u32(1), left_19 + right_3 + parent_0 + parentUp_1);
            var _S1332 : u32 = _S1330 + _S1331;
            var _S1333 : u32 = parentUp_1;
            parentUp_1 = parent_0;
            parentDown_1 = _S1333;
            sides_1 = _S1328;
            joint_1 = _S1332;
            parent_0 = parentDown_0;
            parentAt_0 = parentAt_1;
        }
        else
        {
            parentUp_1 = parentUp_0;
            parentDown_1 = parentDown_0;
            joint_1 = joint_0;
        }
        if(y_24 == u32(0))
        {
            at_27 = at_27 + h_6.half_2;
            y_24 = y_24 + u32(1);
            parentDown_0 = parentDown_1;
            joint_0 = joint_1;
            parentUp_0 = parentUp_1;
            component1_0 = component1Down_0;
            component1Down_0 = component1Down_2;
            component2_0 = component2Down_0;
            component2Down_0 = component2Down_2;
            near_0 = near_1;
            continue;
        }
        var even_0 : u32;
        var odd_11 : u32;
        if(_S1313)
        {
            if(((y_24 & (u32(1)))) != u32(0))
            {
                even_0 = parentUp_1;
            }
            else
            {
                even_0 = parentDown_1;
            }
            var p_42 : u32 = sides_1 + even_0 * u32(65537);
            var f_3 : u32 = from_lane_0(w_22, u32(2));
            var odd_12 : u32 = joint_1 + f_3 * high_5(p_42);
            even_0 = joint_1 + f_3 * low_6(p_42);
            odd_11 = odd_12;
        }
        else
        {
            even_0 = joint_1;
            odd_11 = joint_1;
        }
        var even_1 : u32;
        var odd_13 : u32;
        if(((has_5 & (u32(2)))) != u32(0))
        {
            var rows_18 : u32 = component1_0 + component1Down_2;
            var f_4 : u32 = from_lane_0(w_22, u32(3));
            var even_2 : u32 = even_0 + f_4 * low_6(component1Down_0);
            var odd_14 : u32 = odd_11 + f_4 * high_5(component1Down_0);
            var p_43 : u32 = beside_1(component1Down_0, lane_7);
            var f_5 : u32 = from_lane_0(w_22, u32(4));
            var even_3 : u32 = even_2 + f_5 * low_6(p_43);
            var odd_15 : u32 = odd_14 + f_5 * high_5(p_43);
            var f_6 : u32 = from_lane_0(w_22, u32(5));
            var even_4 : u32 = even_3 + f_6 * low_6(rows_18);
            var odd_16 : u32 = odd_15 + f_6 * high_5(rows_18);
            var p_44 : u32 = beside_1(rows_18, lane_7);
            var f_7 : u32 = from_lane_0(w_22, u32(6));
            var odd_17 : u32 = odd_16 + f_7 * high_5(p_44);
            even_1 = even_4 + f_7 * low_6(p_44);
            odd_13 = odd_17;
        }
        else
        {
            even_1 = even_0;
            odd_13 = odd_11;
        }
        var even_5 : u32;
        var odd_18 : u32;
        if(((has_5 & (u32(4)))) != u32(0))
        {
            var f_8 : u32 = from_lane_0(w_22, u32(7));
            var even_6 : u32 = even_1 + f_8 * low_6(component2Down_0);
            var odd_19 : u32 = odd_13 + f_8 * high_5(component2Down_0);
            var _S1334 : u32 = component2_0 + component2Down_2;
            var _S1335 : u32 = beside_1(component2Down_0, lane_7);
            var p_45 : u32 = _S1334 + _S1335;
            var f_9 : u32 = from_lane_0(w_22, u32(8));
            var odd_20 : u32 = odd_19 + f_9 * high_5(p_45);
            even_5 = even_6 + f_9 * low_6(p_45);
            odd_18 = odd_20;
        }
        else
        {
            even_5 = even_1;
            odd_18 = odd_13;
        }
        var even_7 : u32;
        var odd_21 : u32;
        if(_S1318)
        {
            var f_10 : u32 = from_lane_0(w_22, u32(9));
            var even_8 : u32 = even_5 + f_10 * low_6(subband1_0);
            var odd_22 : u32 = odd_18 + f_10 * high_5(subband1_0);
            var p_46 : u32 = beside_1(subband1_0, lane_7);
            var f_11 : u32 = from_lane_0(w_22, u32(10));
            var even_9 : u32 = even_8 + f_11 * low_6(p_46);
            var odd_23 : u32 = odd_22 + f_11 * high_5(p_46);
            var p_47 : u32 = subband1Up_0 + subband1Down_0;
            var f_12 : u32 = from_lane_0(w_22, u32(11));
            var odd_24 : u32 = odd_23 + f_12 * high_5(p_47);
            even_7 = even_9 + f_12 * low_6(p_47);
            odd_21 = odd_24;
        }
        else
        {
            even_7 = even_5;
            odd_21 = odd_18;
        }
        var even_10 : u32;
        var odd_25 : u32;
        if(_S1320)
        {
            var f_13 : u32 = from_lane_0(w_22, u32(12));
            var even_11 : u32 = even_7 + f_13 * low_6(subband2_0);
            var odd_26 : u32 = odd_21 + f_13 * high_5(subband2_0);
            var p_48 : u32 = beside_1(subband2_0, lane_7);
            var f_14 : u32 = from_lane_0(w_22, u32(13));
            var even_12 : u32 = even_11 + f_14 * low_6(p_48);
            var odd_27 : u32 = odd_26 + f_14 * high_5(p_48);
            var p_49 : u32 = subband2Up_0 + subband2Down_0;
            var f_15 : u32 = from_lane_0(w_22, u32(14));
            var odd_28 : u32 = odd_27 + f_15 * high_5(p_49);
            even_10 = even_12 + f_15 * low_6(p_49);
            odd_25 = odd_28;
        }
        else
        {
            even_10 = even_7;
            odd_25 = odd_21;
        }
        var _S1336 : u32 = min(even_10, u32(4194303));
        var _S1337 : u32 = from_lane_0(w_22, u32(16));
        var _S1338 : u32 = weigh_0(w_22, u32(17), min(odd_25, u32(4194303)));
        var odd_29 : u32 = _S1337 + ((_S1338 >> (u32(10))));
        var l_5 : u32 = side_1(up_0, lane_7, i32(-1));
        var r_44 : u32 = side_1(up_0, lane_7, i32(1));
        var close_0 : u32 = beside_0(l_5, up_0, r_44);
        var far_0 : u32 = l_5 + r_44;
        var _S1339 : u32 = weigh_0(w_22, u32(18), low_6(up_0));
        var _S1340 : u32 = weigh_0(w_22, u32(19), low_6(close_0));
        var _S1341 : u32 = _S1339 + _S1340;
        var _S1342 : u32 = weigh_0(w_22, u32(20), low_6(up2_0));
        var _S1343 : u32 = _S1341 + _S1342;
        var _S1344 : u32 = weigh_0(w_22, u32(21), low_6(far_0));
        var even_13 : u32 = _S1336 + (_S1343 + _S1344);
        var _S1345 : u32 = weigh_0(w_22, u32(22), high_5(up_0));
        var _S1346 : u32 = weigh_0(w_22, u32(23), high_5(close_0));
        var _S1347 : u32 = _S1345 + _S1346;
        var _S1348 : u32 = weigh_0(w_22, u32(24), high_5(up2_0));
        var _S1349 : u32 = _S1347 + _S1348;
        var _S1350 : u32 = weigh_0(w_22, u32(25), high_5(far_0));
        var odd_30 : u32 = odd_29 + (_S1349 + _S1350);
        var evenContext_0 : u32;
        var evenLevel_0 : u32 = read_half_0(&((*d_10)), even_13, (low_6(h_6.keep_0)) != u32(0), &(evenState_0), &(evenContext_0));
        var _S1351 : u32 = min(evenLevel_0, u32(1023));
        var _S1352 : u32 = side_1(_S1351, lane_7, i32(1));
        var _S1353 : u32 = weigh_0(w_22, u32(26), _S1351 + _S1352);
        var oddContext_0 : u32;
        var oddLevel_0 : u32 = read_half_0(&((*d_10)), odd_30 + _S1353, (high_5(h_6.keep_0)) != u32(0), &(oddState_0), &(oddContext_0));
        var row_11 : u32 = (evenLevel_0 | (((oddLevel_0 << (u32(16))))));
        var seen_1 : u32 = (seen_0 | (((evenLevel_0 | (oddLevel_0)))));
        var _S1354 : bool = some_0(row_11 != u32(0));
        var row_12 : u32;
        if(_S1354)
        {
            var _S1355 : u32 = near_1.y;
            var left_20 : u32 = side_1(_S1355, lane_7, i32(-1));
            var _S1356 : u32 = near_1.x;
            var right_4 : u32 = side_1(_S1356, lane_7, i32(1));
            var o_14 : i32 = dot4_0(_S1355, _S1311.w_17[i32(0)], dot4_0(_S1356, _S1311.w_17[i32(1)], dot4_0(right_4, _S1311.w_17[i32(2)], dot4_0(near_0.y, _S1311.w_17[i32(3)], dot4_0(nearDown_0.y, _S1311.w_17[i32(4)], i32(0))))));
            var minus_0 : bool = read_sign_0(&((*d_10)), dot4_0(_S1356, _S1311.w_17[i32(0)], dot4_0(left_20, _S1311.w_17[i32(1)], dot4_0(_S1355, _S1311.w_17[i32(2)], dot4_0(near_0.x, _S1311.w_17[i32(3)], dot4_0(nearDown_0.x, _S1311.w_17[i32(4)], i32(0)))))), evenLevel_0, (evenContext_0 & (u32(63))), _S1307, _S1308);
            var _S1357 : i32 = min(i32(evenLevel_0), i32(16));
            if(minus_0)
            {
                e_3 = - _S1357;
            }
            else
            {
                e_3 = _S1357;
            }
            var _S1358 : i32 = _S1311.left_17 * e_3;
            var _S1359 : u32 = u32(e_3);
            var _S1360 : u32 = side_1(_S1359, lane_7, i32(1));
            var oddMinus_0 : bool = read_sign_0(&((*d_10)), o_14 + (_S1358 + _S1311.right_1 * i32(_S1360)), oddLevel_0, (oddContext_0 & (u32(63))), _S1307, _S1308);
            var _S1361 : i32 = min(i32(oddLevel_0), i32(16));
            var o_15 : i32;
            if(oddMinus_0)
            {
                o_15 = - _S1361;
            }
            else
            {
                o_15 = _S1361;
            }
            var _S1362 : vec2<u32> = (vec2<u32>(_S1359, u32(o_15)) << (vec2<u32>(u32(24))));
            var _S1363 : i32;
            if(minus_0)
            {
                _S1363 = i32(32768);
            }
            else
            {
                _S1363 = i32(0);
            }
            var _S1364 : u32 = u32(_S1363);
            if(oddMinus_0)
            {
                i_40 = u32(2147483648);
            }
            else
            {
                i_40 = u32(0);
            }
            row_12 = (row_11 | (((_S1364 | (i_40)))));
            mine_1 = _S1362;
        }
        else
        {
            row_12 = row_11;
            mine_1 = _S1312;
        }
        if(lane_7 < (h_6.half_2))
        {
            var _S1365 : u32 = at_27 - h_6.half_2;
            levels_0[_S1365] = row_12;
            var _S1366 : u32 = (evenContext_0 | (((oddContext_0 << (u32(8))))));
            var a_54 : u32 = _S1365 * u32(2);
            var shift_15 : u32 = ((a_54 & (u32(3)))) * u32(8);
            var mask_1 : u32 = narrow_mask_0();
            var _S1367 : u32 = (a_54 >> (u32(2)));
            var _S1368 : u32 = atomicAnd(&(contexts_word_0[_S1367]), ~((mask_1 << (shift_15))));
            var _S1369 : u32 = atomicOr(&(contexts_word_0[_S1367]), (((_S1366 & (mask_1))) << (shift_15)));
        }
        var at_28 : u32 = at_27 + h_6.half_2;
        var _S1370 : u32 = (_S1351 | ((((min(oddLevel_0, u32(1023))) << (u32(16))))));
        var _S1371 : u32 = up_0;
        mine_0 = mine_1;
        up_0 = _S1370;
        up2_0 = _S1371;
        at_27 = at_28;
        seen_0 = seen_1;
        y_24 = y_24 + u32(1);
        parentDown_0 = parentDown_1;
        joint_0 = joint_1;
        parentUp_0 = parentUp_1;
        component1_0 = component1Down_0;
        component1Down_0 = component1Down_2;
        component2_0 = component2Down_0;
        component2Down_0 = component2Down_2;
        near_0 = near_1;
    }
    var _S1372 : u32 = any_bits_0(seen_0, lane_7);
    workgroupBarrier();
    if(lane_7 == u32(0))
    {
        known_0[component_11 * u32(22) + subband_6] = ((known_0[component_11 * u32(22) + subband_6]) | ((((min(_S1372, u32(65535))) << (u32(6))))));
    }
    storageBarrier(); textureBarrier(); workgroupBarrier();;
    var _S1373 : u32 = ballot_0(_S1372 > u32(32767));
    return _S1373 == u32(0);
}

fn running_sum_0( v_51 : u32,  lane_8 : u32) -> u32
{
    var got_3 : u32 = shuffle_0(v_51, ((lane_8 - u32(1)) & (u32(31))));
    var _S1374 : u32;
    if(lane_8 >= u32(1))
    {
        _S1374 = got_3;
    }
    else
    {
        _S1374 = u32(0);
    }
    var _S1375 : u32 = v_51 + _S1374;
    var got_4 : u32 = shuffle_0(_S1375, ((lane_8 - u32(2)) & (u32(31))));
    if(lane_8 >= u32(2))
    {
        _S1374 = got_4;
    }
    else
    {
        _S1374 = u32(0);
    }
    var _S1376 : u32 = _S1375 + _S1374;
    var got_5 : u32 = shuffle_0(_S1376, ((lane_8 - u32(4)) & (u32(31))));
    if(lane_8 >= u32(4))
    {
        _S1374 = got_5;
    }
    else
    {
        _S1374 = u32(0);
    }
    var _S1377 : u32 = _S1376 + _S1374;
    var got_6 : u32 = shuffle_0(_S1377, ((lane_8 - u32(8)) & (u32(31))));
    if(lane_8 >= u32(8))
    {
        _S1374 = got_6;
    }
    else
    {
        _S1374 = u32(0);
    }
    var _S1378 : u32 = _S1377 + _S1374;
    var got_7 : u32 = shuffle_0(_S1378, ((lane_8 - u32(16)) & (u32(31))));
    if(lane_8 >= u32(16))
    {
        _S1374 = got_7;
    }
    else
    {
        _S1374 = u32(0);
    }
    var _S1379 : u32 = _S1378 + _S1374;
    return _S1379;
}

fn read_band_1( d_11 : ptr<function, bit_stream_0>,  s_11 : wavelet_strip_0,  component_12 : u32,  subband_7 : u32) -> bool
{
    var lane_9 : u32 = (*d_11).lane_0;
    var has_6 : u32 = helpers_0(component_12, subband_7);
    var h_7 : strip_band_0 = band_of_0((*d_11).lane_0, s_11, component_12, subband_7);
    var _S1380 : u32 = s_11.components_4 * h_7.area_7;
    var evenState_1 : u32 = u32(0);
    var oddState_1 : u32 = u32(0);
    var _S1381 : u32 = h_7.at_25 + (*d_11).lane_0;
    var i_41 : u32 = u32(0);
    var past_2 : u32 = u32(0);
    loop
    {
        if(i_41 < (min(component_12, u32(2))))
        {
        }
        else
        {
            break;
        }
        if((scale_at_0((component_12 - u32(1) - i_41) * u32(22) + subband_7)) != u32(0))
        {
            past_2 = (past_2 | (((u32(1) << (i_41)))));
        }
        i_41 = i_41 + u32(1);
    }
    var _S1382 : u32 = ((h_7.keep_0) | ((((((h_7.keep_0) << (u32(1)))) & (u32(2147516416))))));
    var _S1383 : u32 = halvings_of_0(s_11, subband_7);
    var cols_19 : u32 = ((s_11.cols_11) >> (_S1383));
    var _S1384 : vec2<i32> = vec2<i32>(i32(0));
    var w_23 : u32 = weight_of_0(lane_9, s_11.depths_1, component_12, subband_7);
    var bias_1 : u32 = from_lane_0(w_23, u32(15));
    var _S1385 : bool = ((has_6 & (u32(1)))) != u32(0);
    var parentAt_2 : u32;
    if(_S1385)
    {
        parentAt_2 = band_of_0(lane_9, s_11, component_12, subband_7 - u32(3)).at_25 + ((lane_9 >> (u32(1))));
    }
    else
    {
        parentAt_2 = u32(0);
    }
    var y_25 : u32 = u32(0);
    var at_29 : u32 = _S1381;
    var subband1_1 : u32 = u32(0);
    var subband1Down_2 : u32 = u32(0);
    var subband1Up_1 : u32 = u32(0);
    var subband2_1 : u32 = u32(0);
    var subband2Down_2 : u32 = u32(0);
    var subband2Up_1 : u32 = u32(0);
    var parentDown_2 : u32 = u32(0);
    var parent_1 : u32 = u32(0);
    var joint_2 : u32 = bias_1;
    var parentUp_2 : u32 = u32(0);
    var sides_2 : u32 = u32(0);
    var up_1 : u32 = u32(0);
    var up2_1 : u32 = u32(0);
    var good_0 : bool = true;
    var above_0 : vec2<i32> = _S1384;
    var component1_1 : u32 = u32(0);
    var component1Down_3 : u32 = u32(0);
    var component2Down_3 : u32 = u32(0);
    var component2_1 : u32 = u32(0);
    loop
    {
        if(y_25 <= (((s_11.rows_11) >> (_S1383))))
        {
        }
        else
        {
            break;
        }
        var _S1386 : bool = y_25 < (h_7.rows_17);
        var keep_2 : u32;
        if(_S1386)
        {
            keep_2 = h_7.keep_0;
        }
        else
        {
            keep_2 = u32(0);
        }
        var behind_1 : array<u32, i32(3)>;
        behind_1[i32(0)] = u32(0);
        behind_1[i32(1)] = u32(0);
        behind_1[i32(2)] = u32(0);
        if(_S1386)
        {
            if(((((past_2 >> (u32(0)))) & (u32(1)))) != u32(0))
            {
                behind_1[u32(0)] = (levels_0[at_29 - h_7.area_7] & (_S1382));
            }
            if(((((past_2 >> (u32(1)))) & (u32(1)))) != u32(0))
            {
                behind_1[u32(1)] = (levels_0[at_29 - u32(2) * h_7.area_7] & (_S1382));
            }
            if(((((past_2 >> (u32(2)))) & (u32(1)))) != u32(0))
            {
                behind_1[u32(2)] = (levels_0[at_29 - u32(3) * h_7.area_7] & (_S1382));
            }
        }
        var component1Down_4 : u32 = ((behind_1[i32(0)]) & (keep_2));
        var component2Down_4 : u32 = ((behind_1[i32(1)]) & (keep_2));
        var _S1387 : bool = ((has_6 & (u32(8)))) != u32(0);
        var subband1Down_3 : u32;
        if(_S1387)
        {
            var _S1388 : u32 = subband1_1;
            subband1Down_3 = (levels_0[at_29 - _S1380] & (keep_2));
            subband1_1 = subband1Down_2;
            subband1Up_1 = _S1388;
        }
        else
        {
            subband1Down_3 = subband1Down_2;
        }
        var _S1389 : bool = ((has_6 & (u32(16)))) != u32(0);
        var subband2Down_3 : u32;
        if(_S1389)
        {
            var _S1390 : u32 = subband2_1;
            subband2Down_3 = (levels_0[at_29 - u32(2) * _S1380] & (keep_2));
            subband2_1 = subband2Down_2;
            subband2Up_1 = _S1390;
        }
        else
        {
            subband2Down_3 = subband2Down_2;
        }
        var component1Down_5 : u32;
        var component2Down_5 : u32;
        if(((has_6 & (u32(32)))) != u32(0))
        {
            var _S1391 : u32 = clipped_0(component2Down_4);
            var _S1392 : u32 = clipped_0(subband1Down_3);
            var _S1393 : u32 = clipped_0(subband2Down_3);
            component1Down_5 = clipped_0(component1Down_4);
            component2Down_5 = _S1391;
            subband1Down_2 = _S1392;
            subband2Down_2 = _S1393;
        }
        else
        {
            component1Down_5 = component1Down_4;
            component2Down_5 = component2Down_4;
            subband1Down_2 = subband1Down_3;
            subband2Down_2 = subband2Down_3;
        }
        var _S1394 : bool;
        var _S1395 : i32;
        if(_S1385)
        {
            var _S1396 : u32 = (y_25 & (u32(1)));
            if(y_25 == u32(0))
            {
                _S1395 = i32(1);
            }
            else
            {
                _S1395 = i32(0);
            }
            _S1394 = _S1396 != u32(_S1395);
        }
        else
        {
            _S1394 = false;
        }
        var parentUp_3 : u32;
        var parentDown_3 : u32;
        var joint_3 : u32;
        var _S1397 : bool;
        if(_S1394)
        {
            if(lane_9 < (h_7.half_2))
            {
                _S1397 = (y_25 + u32(1)) < (h_7.rows_17);
            }
            else
            {
                _S1397 = false;
            }
            if(_S1397)
            {
                parentUp_3 = min((((levels_0[parentAt_2] >> ((u32(16) * ((lane_9 & (u32(1)))))))) & (u32(32767))), u32(1023));
            }
            else
            {
                parentUp_3 = u32(0);
            }
            var parentAt_3 : u32 = parentAt_2 + (h_7.half_2 + u32(1)) / u32(2);
            var left_21 : u32 = side_1(parentDown_2, lane_9, i32(-1));
            var right_5 : u32 = side_1(parentDown_2, lane_9, i32(1));
            var _S1398 : u32 = (left_21 | (((right_5 << (u32(16))))));
            var _S1399 : u32 = weigh_0(w_23, u32(0), parentDown_2);
            var _S1400 : u32 = bias_1 + _S1399;
            var _S1401 : u32 = weigh_0(w_23, u32(1), left_21 + right_5 + parent_1 + parentUp_3);
            var _S1402 : u32 = _S1400 + _S1401;
            var _S1403 : u32 = parentUp_3;
            parentUp_3 = parent_1;
            parentDown_3 = _S1403;
            sides_2 = _S1398;
            joint_3 = _S1402;
            parent_1 = parentDown_2;
            parentAt_2 = parentAt_3;
        }
        else
        {
            parentUp_3 = parentUp_2;
            parentDown_3 = parentDown_2;
            joint_3 = joint_2;
        }
        if(y_25 == u32(0))
        {
            at_29 = at_29 + h_7.half_2;
            y_25 = y_25 + u32(1);
            parentDown_2 = parentDown_3;
            joint_2 = joint_3;
            parentUp_2 = parentUp_3;
            component1_1 = component1Down_3;
            component1Down_3 = component1Down_5;
            component2_1 = component2Down_3;
            component2Down_3 = component2Down_5;
            continue;
        }
        var even_14 : u32;
        var odd_31 : u32;
        if(_S1385)
        {
            if(((y_25 & (u32(1)))) != u32(0))
            {
                even_14 = parentUp_3;
            }
            else
            {
                even_14 = parentDown_3;
            }
            var p_50 : u32 = sides_2 + even_14 * u32(65537);
            var f_16 : u32 = from_lane_0(w_23, u32(2));
            var odd_32 : u32 = joint_3 + f_16 * high_5(p_50);
            even_14 = joint_3 + f_16 * low_6(p_50);
            odd_31 = odd_32;
        }
        else
        {
            even_14 = joint_3;
            odd_31 = joint_3;
        }
        var even_15 : u32;
        var odd_33 : u32;
        if(((has_6 & (u32(2)))) != u32(0))
        {
            var rows_19 : u32 = component1_1 + component1Down_5;
            var f_17 : u32 = from_lane_0(w_23, u32(3));
            var even_16 : u32 = even_14 + f_17 * low_6(component1Down_3);
            var odd_34 : u32 = odd_31 + f_17 * high_5(component1Down_3);
            var p_51 : u32 = beside_1(component1Down_3, lane_9);
            var f_18 : u32 = from_lane_0(w_23, u32(4));
            var even_17 : u32 = even_16 + f_18 * low_6(p_51);
            var odd_35 : u32 = odd_34 + f_18 * high_5(p_51);
            var f_19 : u32 = from_lane_0(w_23, u32(5));
            var even_18 : u32 = even_17 + f_19 * low_6(rows_19);
            var odd_36 : u32 = odd_35 + f_19 * high_5(rows_19);
            var p_52 : u32 = beside_1(rows_19, lane_9);
            var f_20 : u32 = from_lane_0(w_23, u32(6));
            var odd_37 : u32 = odd_36 + f_20 * high_5(p_52);
            even_15 = even_18 + f_20 * low_6(p_52);
            odd_33 = odd_37;
        }
        else
        {
            even_15 = even_14;
            odd_33 = odd_31;
        }
        var even_19 : u32;
        var odd_38 : u32;
        if(((has_6 & (u32(4)))) != u32(0))
        {
            var f_21 : u32 = from_lane_0(w_23, u32(7));
            var even_20 : u32 = even_15 + f_21 * low_6(component2Down_3);
            var odd_39 : u32 = odd_33 + f_21 * high_5(component2Down_3);
            var _S1404 : u32 = component2_1 + component2Down_5;
            var _S1405 : u32 = beside_1(component2Down_3, lane_9);
            var p_53 : u32 = _S1404 + _S1405;
            var f_22 : u32 = from_lane_0(w_23, u32(8));
            var odd_40 : u32 = odd_39 + f_22 * high_5(p_53);
            even_19 = even_20 + f_22 * low_6(p_53);
            odd_38 = odd_40;
        }
        else
        {
            even_19 = even_15;
            odd_38 = odd_33;
        }
        var even_21 : u32;
        var odd_41 : u32;
        if(_S1387)
        {
            var f_23 : u32 = from_lane_0(w_23, u32(9));
            var even_22 : u32 = even_19 + f_23 * low_6(subband1_1);
            var odd_42 : u32 = odd_38 + f_23 * high_5(subband1_1);
            var p_54 : u32 = beside_1(subband1_1, lane_9);
            var f_24 : u32 = from_lane_0(w_23, u32(10));
            var even_23 : u32 = even_22 + f_24 * low_6(p_54);
            var odd_43 : u32 = odd_42 + f_24 * high_5(p_54);
            var p_55 : u32 = subband1Up_1 + subband1Down_2;
            var f_25 : u32 = from_lane_0(w_23, u32(11));
            var odd_44 : u32 = odd_43 + f_25 * high_5(p_55);
            even_21 = even_23 + f_25 * low_6(p_55);
            odd_41 = odd_44;
        }
        else
        {
            even_21 = even_19;
            odd_41 = odd_38;
        }
        var even_24 : u32;
        var odd_45 : u32;
        if(_S1389)
        {
            var f_26 : u32 = from_lane_0(w_23, u32(12));
            var even_25 : u32 = even_21 + f_26 * low_6(subband2_1);
            var odd_46 : u32 = odd_41 + f_26 * high_5(subband2_1);
            var p_56 : u32 = beside_1(subband2_1, lane_9);
            var f_27 : u32 = from_lane_0(w_23, u32(13));
            var even_26 : u32 = even_25 + f_27 * low_6(p_56);
            var odd_47 : u32 = odd_46 + f_27 * high_5(p_56);
            var p_57 : u32 = subband2Up_1 + subband2Down_2;
            var f_28 : u32 = from_lane_0(w_23, u32(14));
            var odd_48 : u32 = odd_47 + f_28 * high_5(p_57);
            even_24 = even_26 + f_28 * low_6(p_57);
            odd_45 = odd_48;
        }
        else
        {
            even_24 = even_21;
            odd_45 = odd_41;
        }
        var _S1406 : u32 = min(even_24, u32(4194303));
        var _S1407 : u32 = from_lane_0(w_23, u32(16));
        var _S1408 : u32 = weigh_0(w_23, u32(17), min(odd_45, u32(4194303)));
        var odd_49 : u32 = _S1407 + ((_S1408 >> (u32(10))));
        var l_6 : u32 = side_1(up_1, lane_9, i32(-1));
        var r_45 : u32 = side_1(up_1, lane_9, i32(1));
        var close_1 : u32 = beside_0(l_6, up_1, r_45);
        var far_1 : u32 = l_6 + r_45;
        var _S1409 : u32 = weigh_0(w_23, u32(18), low_6(up_1));
        var _S1410 : u32 = weigh_0(w_23, u32(19), low_6(close_1));
        var _S1411 : u32 = _S1409 + _S1410;
        var _S1412 : u32 = weigh_0(w_23, u32(20), low_6(up2_1));
        var _S1413 : u32 = _S1411 + _S1412;
        var _S1414 : u32 = weigh_0(w_23, u32(21), low_6(far_1));
        var even_27 : u32 = _S1406 + (_S1413 + _S1414);
        var _S1415 : u32 = weigh_0(w_23, u32(22), high_5(up_1));
        var _S1416 : u32 = weigh_0(w_23, u32(23), high_5(close_1));
        var _S1417 : u32 = _S1415 + _S1416;
        var _S1418 : u32 = weigh_0(w_23, u32(24), high_5(up2_1));
        var _S1419 : u32 = _S1417 + _S1418;
        var _S1420 : u32 = weigh_0(w_23, u32(25), high_5(far_1));
        var odd_50 : u32 = odd_49 + (_S1419 + _S1420);
        var evenContext_1 : u32;
        var evenLevel_1 : u32 = read_half_1(&((*d_11)), even_27, (low_6(h_7.keep_0)) != u32(0), &(evenState_1), &(evenContext_1));
        var _S1421 : u32 = min(evenLevel_1, u32(1023));
        var _S1422 : u32 = side_1(_S1421, lane_9, i32(1));
        var _S1423 : u32 = weigh_0(w_23, u32(26), _S1421 + _S1422);
        var oddContext_1 : u32;
        var oddLevel_1 : u32 = read_half_1(&((*d_11)), odd_50 + _S1423, (high_5(h_7.keep_0)) != u32(0), &(oddState_1), &(oddContext_1));
        var _S1424 : bool = evenLevel_1 != u32(0);
        var who_5 : u32 = ballot_0(_S1424);
        var oddWho_0 : u32 = ballot_0(oddLevel_1 != u32(0));
        var minus_1 : u32 = raw_window_0((*d_11).raw_0 + countOneBits((who_5 & (((*d_11).below_0)))) + countOneBits((oddWho_0 & (((*d_11).below_0)))));
        var v_52 : vec2<i32> = vec2<i32>(i32(evenLevel_1), i32(oddLevel_1));
        if(((minus_1 & (u32(1)))) != u32(0))
        {
            v_52[i32(0)] = - v_52.x;
        }
        if(_S1424)
        {
            _S1395 = i32(1);
        }
        else
        {
            _S1395 = i32(0);
        }
        if(((((minus_1 >> (u32(_S1395)))) & (u32(1)))) != u32(0))
        {
            v_52[i32(1)] = - v_52.y;
        }
        (*d_11).raw_0 = (*d_11).raw_0 + (countOneBits(who_5) + countOneBits(oddWho_0));
        var _S1425 : u32 = running_sum_0(u32(v_52.x + v_52.y), lane_9);
        var right_6 : i32 = i32(_S1425);
        var above_1 : vec2<i32> = above_0 + vec2<i32>(right_6 - v_52.y, right_6);
        if(good_0)
        {
            _S1397 = (abs(above_1.x)) <= i32(268435456);
        }
        else
        {
            _S1397 = false;
        }
        var _S1426 : bool;
        if(_S1397)
        {
            _S1426 = (abs(above_1.y)) <= i32(268435456);
        }
        else
        {
            _S1426 = false;
        }
        var _S1427 : u32 = u32(2) * lane_9;
        var to_24 : u32 = s_11.low_3 + (component_12 * h_7.rows_17 + y_25 - u32(1)) * cols_19 + _S1427;
        if(_S1427 < cols_19)
        {
            lows_0[to_24] = above_1.x;
        }
        if((_S1427 + u32(1)) < cols_19)
        {
            lows_0[to_24 + u32(1)] = above_1.y;
        }
        var _S1428 : u32 = (_S1421 | ((((min(oddLevel_1, u32(1023))) << (u32(16))))));
        if(lane_9 < (h_7.half_2))
        {
            var _S1429 : u32 = at_29 - h_7.half_2;
            levels_0[_S1429] = _S1428;
            var _S1430 : u32 = (evenContext_1 | (((oddContext_1 << (u32(8))))));
            var a_55 : u32 = _S1429 * u32(2);
            var shift_16 : u32 = ((a_55 & (u32(3)))) * u32(8);
            var mask_2 : u32 = narrow_mask_0();
            var _S1431 : u32 = (a_55 >> (u32(2)));
            var _S1432 : u32 = atomicAnd(&(contexts_word_0[_S1431]), ~((mask_2 << (shift_16))));
            var _S1433 : u32 = atomicOr(&(contexts_word_0[_S1431]), (((_S1430 & (mask_2))) << (shift_16)));
        }
        var at_30 : u32 = at_29 + h_7.half_2;
        var _S1434 : u32 = up_1;
        up_1 = _S1428;
        up2_1 = _S1434;
        good_0 = _S1426;
        at_29 = at_30;
        above_0 = above_1;
        y_25 = y_25 + u32(1);
        parentDown_2 = parentDown_3;
        joint_2 = joint_3;
        parentUp_2 = parentUp_3;
        component1_1 = component1Down_3;
        component1Down_3 = component1Down_5;
        component2_1 = component2Down_3;
        component2Down_3 = component2Down_5;
    }
    workgroupBarrier();
    if(lane_9 == u32(0))
    {
        known_0[component_12 * u32(22) + subband_7] = ((known_0[component_12 * u32(22) + subband_7]) | ((((min(u32(0), u32(65535))) << (u32(6))))));
    }
    storageBarrier(); textureBarrier(); workgroupBarrier();;
    var _S1435 : bool = !good_0;
    var _S1436 : u32 = ballot_0(_S1435);
    return _S1436 == u32(0);
}

fn array_of_operatorx5Bx5D_get_4( i_42 : u32) -> wavelet_strip_0
{
    var _S1437 : u32 = i_42 * u32(48);
    var _S1438 : u32 = arrays_0[(_S1437)/4];
    var _S1439 : u32 = arrays_0[(_S1437 + u32(4))/4];
    var _S1440 : u32 = arrays_0[(_S1437 + u32(8))/4];
    var _S1441 : u32 = arrays_0[(_S1437 + u32(12))/4];
    var _S1442 : u32 = arrays_0[(_S1437 + u32(16))/4];
    var _S1443 : u32 = arrays_0[(_S1437 + u32(20))/4];
    var _S1444 : u32 = arrays_0[(_S1437 + u32(24))/4];
    var _S1445 : u32 = arrays_0[(_S1437 + u32(28))/4];
    var _S1446 : u32 = arrays_0[(_S1437 + u32(32))/4];
    var _S1447 : u32 = arrays_0[(_S1437 + u32(36))/4];
    var _S1448 : u32 = arrays_0[(_S1437 + u32(40))/4];
    var _S1449 : u32 = arrays_0[(_S1437 + u32(44))/4];
    var _S1450 : wavelet_strip_0 = wavelet_strip_0( _S1438, _S1439, _S1440, _S1441, _S1442, _S1443, _S1444, _S1445, _S1446, _S1447, _S1448, _S1449 );
    return _S1450;
}

fn pairs_before_0( s_12 : wavelet_strip_0,  subband_8 : u32) -> u32
{
    var b_48 : u32 = u32(0);
    var pairs_8 : u32 = u32(0);
    loop
    {
        if(b_48 < subband_8)
        {
        }
        else
        {
            break;
        }
        var halvings_1 : u32 = halvings_of_0(s_12, b_48);
        var pairs_9 : u32 = pairs_8 + s_12.components_4 * (((s_12.rows_11) >> (halvings_1))) * (((((s_12.cols_11) >> (halvings_1))) + u32(1)) / u32(2));
        b_48 = b_48 + u32(1);
        pairs_8 = pairs_9;
    }
    return pairs_8;
}

fn scales_of_0( tile_21 : u32,  i_43 : u32) -> u32
{
    var _S1451 : u32 = arrays_0[(u32(i32(tile_21 * u32(728) + u32(68) + u32(4) * i_43)))/4];
    return _S1451;
}

fn begin_strip_0( s_13 : wavelet_strip_0,  lane_10 : u32) -> bit_stream_0
{
    var d_12 : bit_stream_0;
    d_12.last_0 = u32(2) * (s_13.word_0 + (s_13.bytes_0 + u32(3)) / u32(4)) - u32(1);
    d_12.next_4 = u32(2) * (s_13.word_0 + s_13.lanes_0);
    d_12.raw_0 = u32(0);
    d_12.lane_0 = lane_10;
    d_12.below_0 = ((u32(1) << (lane_10))) - u32(1);
    d_12.states_0 = s_13.lanes_0;
    var i_44 : u32;
    if(lane_10 < (s_13.lanes_0))
    {
        var _S1452 : u32 = payload_0[(u32(i32(u32(4) * (s_13.word_0 + lane_10))))/4];
        i_44 = _S1452;
    }
    else
    {
        i_44 = u32(65536);
    }
    state_0[lane_10] = i_44;
    i_44 = lane_10;
    loop
    {
        if(i_44 < u32(176))
        {
        }
        else
        {
            break;
        }
        known_0[i_44] = ((((scales_of_0(s_13.tile_20, i_44 / u32(4))) >> ((u32(8) * ((i_44 & (u32(3)))))))) & (u32(63)));
        i_44 = i_44 + u32(32);
    }
    return d_12;
}

fn restore_strip_0( d_13 : ptr<function, bit_stream_0>,  keep_3 : u32)
{
    (*d_13).next_4 = stripStates_0[keep_3 + u32(32)];
    (*d_13).raw_0 = stripStates_0[keep_3 + u32(33)];
    state_0[(*d_13).lane_0] = stripStates_0[keep_3 + (*d_13).lane_0];
    var i_45 : u32 = (*d_13).lane_0;
    loop
    {
        if(i_45 < u32(176))
        {
        }
        else
        {
            break;
        }
        known_0[i_45] = stripStates_0[keep_3 + u32(34) + i_45];
        i_45 = i_45 + u32(32);
    }
    return;
}

fn bytes_read_0( d_14 : bit_stream_0,  s_14 : wavelet_strip_0) -> u32
{
    return u32(2) * (d_14.next_4 - u32(2) * s_14.word_0) + (d_14.raw_0 + u32(7)) / u32(8);
}

fn read_parts_0( d_15 : ptr<function, bit_stream_0>,  s_15 : wavelet_strip_0,  start_0 : u32,  stop_0 : u32) -> u32
{
    var _S1453 : bool;
    var _S1454 : u32 = u32(1) + u32(3) * s_15.depths_1;
    var _S1455 : u32 = min(s_15.components_4, (stop_0 + u32(3)) / u32(4));
    var component_13 : u32 = start_0 / u32(4);
    loop
    {
        if(component_13 < _S1455)
        {
        }
        else
        {
            break;
        }
        var subband_9 : u32 = u32(0);
        loop
        {
            if(subband_9 < _S1454)
            {
            }
            else
            {
                break;
            }
            var part_0 : u32 = u32(4) * component_13 + max(subband_9 + u32(4), _S1454) - _S1454;
            if(part_0 < start_0)
            {
                _S1453 = true;
            }
            else
            {
                _S1453 = part_0 >= stop_0;
            }
            if(_S1453)
            {
                subband_9 = subband_9 + u32(1);
                continue;
            }
            var _S1456 : u32 = agreed_0(scale_at_0(component_13 * u32(22) + subband_9));
            if(_S1456 == u32(0))
            {
                var h_8 : strip_band_0 = band_of_0((*d_15).lane_0, s_15, component_13, subband_9);
                var i_46 : u32 = (*d_15).lane_0;
                loop
                {
                    if(i_46 < (h_8.area_7))
                    {
                    }
                    else
                    {
                        break;
                    }
                    levels_0[h_8.at_25 + i_46] = u32(0);
                    i_46 = i_46 + u32(32);
                }
                var _S1457 : u32;
                if(subband_9 == u32(0))
                {
                    _S1457 = h_8.rows_17 * (((s_15.cols_11) >> ((s_15.depths_1))));
                }
                else
                {
                    _S1457 = u32(0);
                }
                var i_47 : u32 = (*d_15).lane_0;
                loop
                {
                    if(i_47 < _S1457)
                    {
                    }
                    else
                    {
                        break;
                    }
                    lows_0[s_15.low_3 + component_13 * _S1457 + i_47] = i32(0);
                    i_47 = i_47 + u32(32);
                }
                storageBarrier(); textureBarrier(); workgroupBarrier();;
            }
            else
            {
                var _S1458 : bool;
                if(subband_9 == u32(0))
                {
                    var _S1459 : bool = read_band_1(&((*d_15)), s_15, component_13, subband_9);
                    _S1458 = _S1459;
                }
                else
                {
                    var _S1460 : bool = read_band_0(&((*d_15)), s_15, component_13, subband_9);
                    _S1458 = _S1460;
                }
                if(!_S1458)
                {
                    return u32(65);
                }
            }
            var _S1461 : u32 = agreed_0(bytes_read_0((*d_15), s_15));
            if(_S1461 > (s_15.bytes_0))
            {
                return u32(65);
            }
            subband_9 = subband_9 + u32(1);
        }
        component_13 = component_13 + u32(1);
    }
    if(stop_0 < (u32(4) * s_15.components_4))
    {
        return stop_0;
    }
    var _S1462 : u32 = ballot_0((state_0[(*d_15).lane_0]) != u32(65536));
    if(_S1462 == u32(0))
    {
        _S1453 = (bytes_read_0((*d_15), s_15)) == (s_15.bytes_0);
    }
    else
    {
        _S1453 = false;
    }
    if(_S1453)
    {
        component_13 = u32(64);
    }
    else
    {
        component_13 = u32(65);
    }
    return component_13;
}

fn save_strip_0( d_16 : bit_stream_0,  keep_4 : u32)
{
    stripStates_0[keep_4 + d_16.lane_0] = state_0[d_16.lane_0];
    if((d_16.lane_0) == u32(0))
    {
        stripStates_0[keep_4 + u32(32)] = d_16.next_4;
    }
    if((d_16.lane_0) == u32(1))
    {
        stripStates_0[keep_4 + u32(33)] = d_16.raw_0;
    }
    var i_48 : u32 = d_16.lane_0;
    loop
    {
        if(i_48 < u32(176))
        {
        }
        else
        {
            break;
        }
        stripStates_0[keep_4 + u32(34) + i_48] = known_0[i_48];
        i_48 = i_48 + u32(32);
    }
    return;
}

@compute
@workgroup_size(32, 1, 1)
fn unpack(@builtin(workgroup_id) group_0 : vec3<u32>, @builtin(local_invocation_id) thread_0 : vec3<u32>)
{
    var number_4 : u32 = group_0.x + groupBase_0.x_0;
    var lane_11 : u32 = thread_0.x;
    var _S1463 : u32 = u32(1) + number_4;
    var start_1 : u32 = agreed_0(status_0[_S1463]);
    var keep_5 : u32 = number_4 * u32(210);
    if(start_1 >= u32(64))
    {
        return;
    }
    var _S1464 : wavelet_strip_0 = array_of_operatorx5Bx5D_get_4(firstJobs_0.x + number_4);
    var _S1465 : bool = lane_11 == u32(0);
    if(_S1465)
    {
        ends_0[i32(0)] = _S1464.word_0;
        ends_0[i32(1)] = _S1464.word_0 + (_S1464.bytes_0 + u32(3)) / u32(4);
        ends_0[i32(2)] = u32(8) * (((u32(0) - _S1464.bytes_0) & (u32(3))));
    }
    if(_S1465)
    {
        stripLanes_0 = _S1464.lanes_0;
    }
    if(lane_11 < u32(22))
    {
        first_39[lane_11] = pairs_before_0(_S1464, lane_11);
    }
    var _S1466 : bit_stream_0 = begin_strip_0(_S1464, lane_11);
    var d_17 : bit_stream_0 = _S1466;
    if(start_1 != u32(0))
    {
        restore_strip_0(&(d_17), keep_5);
    }
    workgroupBarrier();
    var now_7 : u32 = read_parts_0(&(d_17), _S1464, start_1, start_1 + _S1464.parts_0);
    if(now_7 < u32(64))
    {
        save_strip_0(d_17, keep_5);
    }
    if(_S1465)
    {
        status_0[_S1463] = now_7;
    }
    return;
}

@compute
@workgroup_size(256, 1, 1)
fn dequantize(@builtin(workgroup_id) group_1 : vec3<u32>, @builtin(local_invocation_id) thread_1 : vec3<u32>)
{
    var _S1467 : wavelet_strip_0 = array_of_operatorx5Bx5D_get_4(jobs_0[u32(1)] + (group_1.x + groupBase_0.x_0));
    if((_S1467.components_4) == u32(1))
    {
        coefficients_4(_S1467, thread_1.x);
    }
    else
    {
        if((_S1467.components_4) == u32(2))
        {
            coefficients_3(_S1467, thread_1.x);
        }
        else
        {
            if((_S1467.components_4) <= u32(4))
            {
                coefficients_2(_S1467, thread_1.x);
            }
            else
            {
                if((_S1467.components_4) <= u32(6))
                {
                    coefficients_1(_S1467, thread_1.x);
                }
                else
                {
                    coefficients_0(_S1467, thread_1.x);
                }
            }
        }
    }
    return;
}

@compute
@workgroup_size(96, 1, 1)
fn synth_coarse(@builtin(workgroup_id) group_2 : vec3<u32>, @builtin(local_invocation_id) thread_2 : vec3<u32>)
{
    var j_13 : component_job_0 = component_job_at_0(u32(2), group_2.x + groupBase_0.x_0);
    var depth_12 : i32 = tiles_0[j_13.tile_17].depths_0 - i32(1);
    loop
    {
        if(depth_12 > i32(2))
        {
        }
        else
        {
            break;
        }
        wave_up_2(thread_2.x, j_13.tile_17, j_13.component_5, u32(depth_12), i32(0));
        storageBarrier(); textureBarrier(); workgroupBarrier();;
        depth_12 = depth_12 - i32(1);
    }
    return;
}

fn five_rows_add_1( this_25 : ptr<function, five_rows_0>,  newest_1 : u32)
{
    (*this_25).sum_1 = (*this_25).sum_1 + (newest_1 - (*this_25).row_1[i32(0)]);
    (*this_25).row_1[u32(0)] = (*this_25).row_1[u32(1)];
    (*this_25).row_1[u32(1)] = (*this_25).row_1[u32(2)];
    (*this_25).row_1[u32(2)] = (*this_25).row_1[u32(3)];
    (*this_25).row_1[u32(3)] = (*this_25).row_1[u32(4)];
    (*this_25).row_1[i32(4)] = newest_1;
    return;
}

@compute
@workgroup_size(160, 1, 1)
fn synth_2(@builtin(workgroup_id) group_3 : vec3<u32>, @builtin(local_invocation_id) thread_3 : vec3<u32>)
{
    wave_up_any_1(thread_3.x, group_3.x + groupBase_0.x_0);
    return;
}

@compute
@workgroup_size(160, 1, 1)
fn synth_1(@builtin(workgroup_id) group_4 : vec3<u32>, @builtin(local_invocation_id) thread_4 : vec3<u32>)
{
    wave_up_any_0(thread_4.x, group_4.x + groupBase_0.x_0);
    return;
}

@compute
@workgroup_size(160, 1, 1)
fn synth_0(@builtin(workgroup_id) group_5 : vec3<u32>, @builtin(local_invocation_id) thread_5 : vec3<u32>)
{
    var j_14 : component_job_0 = component_job_at_0(u32(5), group_5.x + groupBase_0.x_0);
    wave_up_0(thread_5.x, j_14.tile_17, j_14.component_5, u32(0), j_14.left_9 / i32(2));
    return;
}

var<workgroup> ring_0 : array<array<i32, i32(134)>, i32(8)>;

var<workgroup> others_0 : array<array<array<vec2<i32>, i32(134)>, i32(3)>, i32(2)>;

var<workgroup> slopes_0 : array<u32, i32(134)>;

fn slope_0( a_56 : i32,  b_49 : i32,  twice_0 : i32) -> u32
{
    return min(((u32(abs(a_56 + b_49 - twice_0)) + u32(1)) >> (u32(1))), u32(1310));
}

@compute
@workgroup_size(160, 1, 1)
fn filter_own(@builtin(workgroup_id) group_6 : vec3<u32>, @builtin(local_invocation_id) thread_6 : vec3<u32>)
{
    var i_49 : u32 = thread_6.x;
    var j_15 : component_job_0 = component_job_at_0(u32(6), group_6.x + groupBase_0.x_0);
    var paddedRows_1 : i32 = tiles_0[j_15.tile_17].paddedRows_0;
    var paddedCols_6 : i32 = tiles_0[j_15.tile_17].paddedCols_0;
    var _S1468 : i32 = min(i32(128), tiles_0[j_15.tile_17].paddedCols_0 - j_15.left_9);
    var area_9 : u32 = u32(tiles_0[j_15.tile_17].paddedRows_0 * tiles_0[j_15.tile_17].paddedCols_0);
    var _S1469 : u32 = j_15.component_5 * area_9;
    var _S1470 : u32 = tiles_0[j_15.tile_17].depthStart_0[i32(0)] + _S1469;
    var _S1471 : u32 = tiles_0[j_15.tile_17].coefs_0 + _S1469 + u32(j_15.left_9);
    var _S1472 : u32 = ((tiles_0[j_15.tile_17].ownFilter_0[j_15.component_5]) & (u32(15)));
    var _S1473 : u32 = ((((tiles_0[j_15.tile_17].ownFilter_0[j_15.component_5]) >> (u32(4)))) & (u32(15)));
    var _S1474 : u32 = tiles_0[j_15.tile_17].ownTaps_0 + (((tiles_0[j_15.tile_17].ownFilter_0[j_15.component_5]) >> (u32(20)))) * u32(9);
    var _S1475 : i32 = tiles_0[j_15.tile_17].limits_0[i32(7)];
    var limits_4 : array<i32, i32(7)>;
    limits_4[u32(0)] = tiles_0[j_15.tile_17].limits_0[u32(0)];
    limits_4[u32(1)] = tiles_0[j_15.tile_17].limits_0[u32(1)];
    limits_4[u32(2)] = tiles_0[j_15.tile_17].limits_0[u32(2)];
    limits_4[u32(3)] = tiles_0[j_15.tile_17].limits_0[u32(3)];
    limits_4[u32(4)] = tiles_0[j_15.tile_17].limits_0[u32(4)];
    limits_4[u32(5)] = tiles_0[j_15.tile_17].limits_0[u32(5)];
    limits_4[u32(6)] = tiles_0[j_15.tile_17].limits_0[u32(6)];
    var other_1 : array<u32, i32(3)>;
    other_1[u32(0)] = tiles_0[j_15.tile_17].depthStart_0[i32(0)] + (((((tiles_0[j_15.tile_17].ownFilter_0[j_15.component_5]) >> (u32(8)))) & (u32(15)))) * area_9;
    other_1[u32(1)] = tiles_0[j_15.tile_17].depthStart_0[i32(0)] + (((((tiles_0[j_15.tile_17].ownFilter_0[j_15.component_5]) >> (u32(12)))) & (u32(15)))) * area_9;
    other_1[u32(2)] = tiles_0[j_15.tile_17].depthStart_0[i32(0)] + (((((tiles_0[j_15.tile_17].ownFilter_0[j_15.component_5]) >> (u32(16)))) & (u32(15)))) * area_9;
    var _S1476 : bool = i_49 < u32(_S1468 + i32(6));
    var _S1477 : bool;
    if(i_49 >= u32(3))
    {
        _S1477 = i_49 < u32(_S1468 + i32(3));
    }
    else
    {
        _S1477 = false;
    }
    var _S1478 : i32 = i32(i_49);
    var _S1479 : u32 = u32(mirrored_0(j_15.left_9 + _S1478 - i32(3), paddedCols_6));
    var mine_2 : array<i32, i32(7)>;
    mine_2[i32(0)] = i32(0);
    mine_2[i32(1)] = i32(0);
    mine_2[i32(2)] = i32(0);
    mine_2[i32(3)] = i32(0);
    mine_2[i32(4)] = i32(0);
    mine_2[i32(5)] = i32(0);
    mine_2[i32(6)] = i32(0);
    var sample_0 : array<i32, i32(4)>;
    sample_0[i32(0)] = i32(0);
    sample_0[i32(1)] = i32(0);
    sample_0[i32(2)] = i32(0);
    sample_0[i32(3)] = i32(0);
    var _S1480 : array<i32, i32(3)> = array<i32, i32(3)>( i32(0), i32(0), i32(0) );
    var around_0 : array<array<i32, i32(3)>, i32(3)>;
    around_0[i32(0)] = _S1480;
    around_0[i32(1)] = _S1480;
    around_0[i32(2)] = _S1480;
    var gradients_2 : five_rows_0 = five_rows_x24init_0();
    var y_26 : i32 = i32(-6);
    loop
    {
        if(y_26 < paddedRows_1)
        {
        }
        else
        {
            break;
        }
        mine_2[u32(0)] = mine_2[u32(1)];
        mine_2[u32(1)] = mine_2[u32(2)];
        mine_2[u32(2)] = mine_2[u32(3)];
        mine_2[u32(3)] = mine_2[u32(4)];
        mine_2[u32(4)] = mine_2[u32(5)];
        mine_2[u32(5)] = mine_2[u32(6)];
        sample_0[u32(0)] = sample_0[u32(1)];
        sample_0[u32(1)] = sample_0[u32(2)];
        sample_0[u32(2)] = sample_0[u32(3)];
        if(_S1476)
        {
            var _S1481 : i32 = y_26 + i32(3);
            sample_0[i32(3)] = samples_0[_S1470 + u32(mirrored_0(_S1481, paddedRows_1) * paddedCols_6) + _S1479];
            var _S1482 : i32 = ((samples_0[_S1470 + u32(mirrored_0(_S1481, paddedRows_1) * paddedCols_6) + _S1479] + i32(4)) >> (u32(3)));
            mine_2[i32(6)] = _S1482;
            ring_0[(_S1481 & (i32(7)))][i_49] = _S1482;
        }
        var _S1483 : bool;
        if(y_26 >= i32(-2))
        {
            _S1483 = _S1476;
        }
        else
        {
            _S1483 = false;
        }
        if(_S1483)
        {
            var _S1484 : u32 = u32(mirrored_0(y_26 + i32(1), paddedRows_1) * paddedCols_6);
            if(u32(0) < _S1473)
            {
                around_0[u32(0)][i32(0)] = around_0[u32(0)][i32(1)];
                around_0[u32(0)][i32(1)] = around_0[u32(0)][i32(2)];
                var _S1485 : i32 = ((samples_0[other_1[u32(0)] + _S1484 + _S1479] + i32(4)) >> (u32(3)));
                around_0[u32(0)][i32(2)] = _S1485;
                others_0[(y_26 & (i32(1)))][u32(0)][i_49] = vec2<i32>(around_0[u32(0)][i32(0)] + _S1485, around_0[u32(0)][i32(1)]);
            }
            if(u32(1) < _S1473)
            {
                around_0[u32(1)][i32(0)] = around_0[u32(1)][i32(1)];
                around_0[u32(1)][i32(1)] = around_0[u32(1)][i32(2)];
                var _S1486 : i32 = ((samples_0[other_1[u32(1)] + _S1484 + _S1479] + i32(4)) >> (u32(3)));
                around_0[u32(1)][i32(2)] = _S1486;
                others_0[(y_26 & (i32(1)))][u32(1)][i_49] = vec2<i32>(around_0[u32(1)][i32(0)] + _S1486, around_0[u32(1)][i32(1)]);
            }
            if(u32(2) < _S1473)
            {
                around_0[u32(2)][i32(0)] = around_0[u32(2)][i32(1)];
                around_0[u32(2)][i32(1)] = around_0[u32(2)][i32(2)];
                var _S1487 : i32 = ((samples_0[other_1[u32(2)] + _S1484 + _S1479] + i32(4)) >> (u32(3)));
                around_0[u32(2)][i32(2)] = _S1487;
                others_0[(y_26 & (i32(1)))][u32(2)][i_49] = vec2<i32>(around_0[u32(2)][i32(0)] + _S1487, around_0[u32(2)][i32(1)]);
            }
        }
        workgroupBarrier();
        var _S1488 : bool = _S1472 > u32(1);
        var _S1489 : bool;
        if(_S1488)
        {
            if(y_26 >= i32(-4))
            {
                _S1489 = i_49 > u32(0);
            }
            else
            {
                _S1489 = false;
            }
            var _S1490 : bool;
            if(_S1489)
            {
                _S1490 = i_49 < u32(_S1468 + i32(5));
            }
            else
            {
                _S1490 = false;
            }
            if(_S1490)
            {
                var twice_1 : i32 = i32(2) * mine_2[i32(5)];
                slopes_0[i_49] = slope_0(ring_0[u32(((y_26 + i32(2)) & (i32(7))))][i_49 - u32(1)], ring_0[u32(((y_26 + i32(2)) & (i32(7))))][i_49 + u32(1)], twice_1) + slope_0(mine_2[i32(4)], mine_2[i32(6)], twice_1);
            }
            workgroupBarrier();
        }
        if(!_S1477)
        {
            _S1489 = true;
        }
        else
        {
            _S1489 = y_26 < i32(-4);
        }
        if(!_S1489)
        {
            var activity_0 : u32;
            if(_S1488)
            {
                five_rows_add_1(&(gradients_2), slopes_0[i_49 - u32(2)] + slopes_0[i_49 - u32(1)] + slopes_0[i_49] + slopes_0[i_49 + u32(1)] + slopes_0[i_49 + u32(2)]);
                activity_0 = activity_of_0(gradients_2.sum_1, limits_4);
            }
            else
            {
                activity_0 = u32(0);
            }
            if(!(y_26 < i32(0)))
            {
                var taps_0 : array<u32, i32(9)>;
                var _S1491 : u32 = _S1474 + u32(9) * activity_0;
                taps_0[u32(0)] = array_of_operatorx5Bx5D_get_3(_S1491);
                taps_0[u32(1)] = array_of_operatorx5Bx5D_get_3(_S1491 + u32(1));
                taps_0[u32(2)] = array_of_operatorx5Bx5D_get_3(_S1491 + u32(2));
                taps_0[u32(3)] = array_of_operatorx5Bx5D_get_3(_S1491 + u32(3));
                taps_0[u32(4)] = array_of_operatorx5Bx5D_get_3(_S1491 + u32(4));
                taps_0[u32(5)] = array_of_operatorx5Bx5D_get_3(_S1491 + u32(5));
                taps_0[u32(6)] = array_of_operatorx5Bx5D_get_3(_S1491 + u32(6));
                taps_0[u32(7)] = array_of_operatorx5Bx5D_get_3(_S1491 + u32(7));
                taps_0[u32(8)] = array_of_operatorx5Bx5D_get_3(_S1491 + u32(8));
                var _S1492 : u32 = i_49 + u32(1);
                var a_57 : i32 = saturated_0(ring_0[(y_26 & (i32(7)))][_S1492] - mine_2[i32(3)]);
                var _S1493 : u32 = i_49 + u32(4294967295);
                var b_50 : i32 = saturated_0(ring_0[(y_26 & (i32(7)))][_S1493] - mine_2[i32(3)]);
                var _S1494 : i32 = - _S1475;
                var _S1495 : u32 = i_49 + u32(2);
                var a_58 : i32 = saturated_0(ring_0[(y_26 & (i32(7)))][_S1495] - mine_2[i32(3)]);
                var _S1496 : u32 = i_49 + u32(4294967294);
                var b_51 : i32 = saturated_0(ring_0[(y_26 & (i32(7)))][_S1496] - mine_2[i32(3)]);
                var a_59 : i32 = saturated_0(ring_0[(y_26 & (i32(7)))][i_49 + u32(3)] - mine_2[i32(3)]);
                var b_52 : i32 = saturated_0(ring_0[(y_26 & (i32(7)))][i_49 + u32(4294967293)] - mine_2[i32(3)]);
                var a_60 : i32 = saturated_0(mine_2[i32(4)] - mine_2[i32(3)]);
                var b_53 : i32 = saturated_0(mine_2[i32(2)] - mine_2[i32(3)]);
                var a_61 : i32 = saturated_0(mine_2[i32(5)] - mine_2[i32(3)]);
                var b_54 : i32 = saturated_0(mine_2[i32(1)] - mine_2[i32(3)]);
                var a_62 : i32 = saturated_0(mine_2[i32(6)] - mine_2[i32(3)]);
                var b_55 : i32 = saturated_0(mine_2[i32(0)] - mine_2[i32(3)]);
                var a_63 : i32 = saturated_0(ring_0[((y_26 + i32(1)) & (i32(7)))][_S1492] - mine_2[i32(3)]);
                var b_56 : i32 = saturated_0(ring_0[((y_26 + i32(-1)) & (i32(7)))][_S1493] - mine_2[i32(3)]);
                var a_64 : i32 = saturated_0(ring_0[((y_26 + i32(1)) & (i32(7)))][_S1493] - mine_2[i32(3)]);
                var b_57 : i32 = saturated_0(ring_0[((y_26 + i32(-1)) & (i32(7)))][_S1492] - mine_2[i32(3)]);
                var a_65 : i32 = saturated_0(ring_0[((y_26 + i32(1)) & (i32(7)))][_S1495] - mine_2[i32(3)]);
                var b_58 : i32 = saturated_0(ring_0[((y_26 + i32(-1)) & (i32(7)))][_S1496] - mine_2[i32(3)]);
                var a_66 : i32 = saturated_0(ring_0[((y_26 + i32(1)) & (i32(7)))][_S1496] - mine_2[i32(3)]);
                var b_59 : i32 = saturated_0(ring_0[((y_26 + i32(-1)) & (i32(7)))][_S1495] - mine_2[i32(3)]);
                var a_67 : i32 = saturated_0(ring_0[((y_26 + i32(2)) & (i32(7)))][_S1492] - mine_2[i32(3)]);
                var b_60 : i32 = saturated_0(ring_0[((y_26 + i32(-2)) & (i32(7)))][_S1493] - mine_2[i32(3)]);
                var a_68 : i32 = saturated_0(ring_0[((y_26 + i32(2)) & (i32(7)))][_S1493] - mine_2[i32(3)]);
                var b_61 : i32 = saturated_0(ring_0[((y_26 + i32(-2)) & (i32(7)))][_S1492] - mine_2[i32(3)]);
                var sum_14 : i32 = i32(16) + (byte_of_0(taps_0[i32(0)], u32(0)) * saturated_0(a_57 + b_50) + byte_of_0(taps_0[i32(3)], u32(0)) * (clamp(a_57, _S1494, _S1475) + clamp(b_50, _S1494, _S1475))) + (byte_of_0(taps_0[i32(0)], u32(1)) * saturated_0(a_58 + b_51) + byte_of_0(taps_0[i32(3)], u32(1)) * (clamp(a_58, _S1494, _S1475) + clamp(b_51, _S1494, _S1475))) + (byte_of_0(taps_0[i32(0)], u32(2)) * saturated_0(a_59 + b_52) + byte_of_0(taps_0[i32(3)], u32(2)) * (clamp(a_59, _S1494, _S1475) + clamp(b_52, _S1494, _S1475))) + (byte_of_0(taps_0[i32(0)], u32(3)) * saturated_0(a_60 + b_53) + byte_of_0(taps_0[i32(3)], u32(3)) * (clamp(a_60, _S1494, _S1475) + clamp(b_53, _S1494, _S1475))) + (byte_of_0(taps_0[i32(1)], u32(0)) * saturated_0(a_61 + b_54) + byte_of_0(taps_0[i32(4)], u32(0)) * (clamp(a_61, _S1494, _S1475) + clamp(b_54, _S1494, _S1475))) + (byte_of_0(taps_0[i32(1)], u32(1)) * saturated_0(a_62 + b_55) + byte_of_0(taps_0[i32(4)], u32(1)) * (clamp(a_62, _S1494, _S1475) + clamp(b_55, _S1494, _S1475))) + (byte_of_0(taps_0[i32(1)], u32(2)) * saturated_0(a_63 + b_56) + byte_of_0(taps_0[i32(4)], u32(2)) * (clamp(a_63, _S1494, _S1475) + clamp(b_56, _S1494, _S1475))) + (byte_of_0(taps_0[i32(1)], u32(3)) * saturated_0(a_64 + b_57) + byte_of_0(taps_0[i32(4)], u32(3)) * (clamp(a_64, _S1494, _S1475) + clamp(b_57, _S1494, _S1475))) + (byte_of_0(taps_0[i32(2)], u32(0)) * saturated_0(a_65 + b_58) + byte_of_0(taps_0[i32(5)], u32(0)) * (clamp(a_65, _S1494, _S1475) + clamp(b_58, _S1494, _S1475))) + (byte_of_0(taps_0[i32(2)], u32(1)) * saturated_0(a_66 + b_59) + byte_of_0(taps_0[i32(5)], u32(1)) * (clamp(a_66, _S1494, _S1475) + clamp(b_59, _S1494, _S1475))) + (byte_of_0(taps_0[i32(2)], u32(2)) * saturated_0(a_67 + b_60) + byte_of_0(taps_0[i32(5)], u32(2)) * (clamp(a_67, _S1494, _S1475) + clamp(b_60, _S1494, _S1475))) + (byte_of_0(taps_0[i32(2)], u32(3)) * saturated_0(a_68 + b_61) + byte_of_0(taps_0[i32(5)], u32(3)) * (clamp(a_68, _S1494, _S1475) + clamp(b_61, _S1494, _S1475)));
                var sum_15 : i32;
                if(u32(0) < _S1473)
                {
                    var _S1497 : i32 = others_0[(y_26 & (i32(1)))][u32(0)][i_49].y;
                    var _S1498 : i32 = i32(2) * _S1497;
                    sum_15 = sum_14 + (byte_of_0(taps_0[u32(6)], u32(0)) * saturated_0(others_0[(y_26 & (i32(1)))][u32(0)][i_49 - u32(1)].y + others_0[(y_26 & (i32(1)))][u32(0)][_S1492].y - _S1498) + byte_of_0(taps_0[u32(6)], u32(1)) * saturated_0(others_0[(y_26 & (i32(1)))][u32(0)][i_49].x - _S1498) + byte_of_0(taps_0[u32(6)], u32(2)) * saturated_0(others_0[(y_26 & (i32(1)))][u32(0)][i_49 - u32(1)].x + others_0[(y_26 & (i32(1)))][u32(0)][_S1492].x - i32(4) * _S1497));
                }
                else
                {
                    sum_15 = sum_14;
                }
                var sum_16 : i32;
                if(u32(1) < _S1473)
                {
                    var _S1499 : i32 = others_0[(y_26 & (i32(1)))][u32(1)][i_49].y;
                    var _S1500 : i32 = i32(2) * _S1499;
                    sum_16 = sum_15 + (byte_of_0(taps_0[u32(6)], u32(3)) * saturated_0(others_0[(y_26 & (i32(1)))][u32(1)][i_49 - u32(1)].y + others_0[(y_26 & (i32(1)))][u32(1)][_S1492].y - _S1500) + byte_of_0(taps_0[u32(7)], u32(0)) * saturated_0(others_0[(y_26 & (i32(1)))][u32(1)][i_49].x - _S1500) + byte_of_0(taps_0[u32(7)], u32(1)) * saturated_0(others_0[(y_26 & (i32(1)))][u32(1)][i_49 - u32(1)].x + others_0[(y_26 & (i32(1)))][u32(1)][_S1492].x - i32(4) * _S1499));
                }
                else
                {
                    sum_16 = sum_15;
                }
                var sum_17 : i32;
                if(u32(2) < _S1473)
                {
                    var _S1501 : i32 = others_0[(y_26 & (i32(1)))][u32(2)][i_49].y;
                    var _S1502 : i32 = i32(2) * _S1501;
                    sum_17 = sum_16 + (byte_of_0(taps_0[u32(7)], u32(2)) * saturated_0(others_0[(y_26 & (i32(1)))][u32(2)][i_49 - u32(1)].y + others_0[(y_26 & (i32(1)))][u32(2)][_S1492].y - _S1502) + byte_of_0(taps_0[u32(7)], u32(3)) * saturated_0(others_0[(y_26 & (i32(1)))][u32(2)][i_49].x - _S1502) + byte_of_0(taps_0[u32(8)], u32(0)) * saturated_0(others_0[(y_26 & (i32(1)))][u32(2)][i_49 - u32(1)].x + others_0[(y_26 & (i32(1)))][u32(2)][_S1492].x - i32(4) * _S1501));
                }
                else
                {
                    sum_17 = sum_16;
                }
                samples_0[_S1471 + u32(y_26 * paddedCols_6) + u32(_S1478) - u32(3)] = sample_0[i32(0)] + ((sum_17 >> (u32(5))));
            }
        }
        y_26 = y_26 + i32(1);
    }
    return;
}

fn RWNarrow_operatorx5Bx5D_get_2( _S1503 : u32) -> u32
{
    var a_69 : u32 = _S1503 * u32(2);
    var _S1504 : u32 = atomicLoad(&(output_word_0[(a_69 >> (u32(2)))]));
    return (((_S1504 >> ((((a_69 & (u32(3)))) * u32(8))))) & ((narrow_mask_0())));
}

@compute
@workgroup_size(256, 1, 1)
fn reduce(@builtin(workgroup_id) group_7 : vec3<u32>, @builtin(local_invocation_id) thread_7 : vec3<u32>)
{
    var job_4 : u32 = job_at_0(u32(7), group_7.x + groupBase_0.x_0);
    var _S1505 : wavelet_ref_0 = array_of_operatorx5Bx5D_get_2(tiles_0[tile_of_0(job_4)].firstRef_0 + plane_of_0(job_4));
    var first_41 : u32 = part_of_0(job_4) * u32(4096);
    var _S1506 : u32 = min(first_41 + u32(4096), u32(_S1505.reducedRows_0 * _S1505.reducedCols_5));
    var _S1507 : i32 = i32(2) * _S1505.ratio_0;
    var _S1508 : u32 = u32(2) * u32(_S1505.ratio_0 * _S1505.ratio_0 * _S1505.ratio_0 * _S1505.ratio_0);
    var n_60 : u32 = first_41 + thread_7.x;
    loop
    {
        if(n_60 < _S1506)
        {
        }
        else
        {
            break;
        }
        var _S1509 : u32 = u32(_S1505.reducedCols_5);
        var _S1510 : u32 = n_60 / _S1509;
        var centerRow_1 : i32 = _S1505.centerRow_0 + _S1507 * i32(_S1510);
        var _S1511 : u32 = n_60 % _S1509;
        var _S1512 : i32 = _S1505.centerCol_0 + _S1507 * i32(_S1511);
        var y_27 : i32 = (((centerRow_1 - _S1507) >> (u32(1)))) + i32(1);
        var sum_18 : u32 = _S1508;
        loop
        {
            var _S1513 : i32 = i32(2) * y_27;
            if(_S1513 < (centerRow_1 + _S1507))
            {
            }
            else
            {
                break;
            }
            var _S1514 : i32 = mirror_2(y_27, _S1505.rows_10);
            var _S1515 : u32 = _S1505.plane_1 + u32(max(_S1514 * _S1505.repeat_1 + _S1505.top_2, i32(0)) * _S1505.stride_3);
            var x_46 : i32 = (((_S1512 - _S1507) >> (u32(1)))) + i32(1);
            var rowSum_0 : u32 = u32(0);
            loop
            {
                var _S1516 : i32 = i32(2) * x_46;
                if(_S1516 < (_S1512 + _S1507))
                {
                }
                else
                {
                    break;
                }
                var _S1517 : i32 = mirror_2(x_46, _S1505.cols_10);
                var _S1518 : u32 = u32(_S1507 - abs(_S1516 - _S1512));
                var _S1519 : u32 = RWNarrow_operatorx5Bx5D_get_2(_S1515 + u32(max(_S1517 * _S1505.repeat_1 + _S1505.left_7, i32(0))));
                var rowSum_1 : u32 = rowSum_0 + _S1518 * _S1519;
                x_46 = x_46 + i32(1);
                rowSum_0 = rowSum_1;
            }
            var sum_19 : u32 = sum_18 + u32(_S1507 - abs(_S1513 - centerRow_1)) * rowSum_0;
            y_27 = y_27 + i32(1);
            sum_18 = sum_19;
        }
        var _S1520 : u32 = _S1505.reduced_1 + n_60;
        var _S1521 : u32 = sum_18 / (u32(2) * _S1508);
        var a_70 : u32 = _S1520 * u32(2);
        var shift_17 : u32 = ((a_70 & (u32(3)))) * u32(8);
        var mask_3 : u32 = narrow_mask_0();
        var _S1522 : u32 = (a_70 >> (u32(2)));
        var _S1523 : u32 = atomicAnd(&(reduced_word_0[_S1522]), ~((mask_3 << (shift_17))));
        var _S1524 : u32 = atomicOr(&(reduced_word_0[_S1522]), (((_S1521 & (mask_3))) << (shift_17)));
        n_60 = n_60 + u32(256);
    }
    return;
}

@compute
@workgroup_size(256, 1, 1)
fn mix(@builtin(workgroup_id) group_8 : vec3<u32>, @builtin(local_invocation_id) thread_8 : vec3<u32>)
{
    var job_5 : u32 = job_at_0(u32(8), group_8.x + groupBase_0.x_0);
    var tile_22 : u32 = tile_of_0(job_5);
    var first_42 : u32 = part_of_0(job_5) * u32(4096);
    if((tiles_0[tile_22].bands_0) == i32(1))
    {
        mix_part_4(tile_22, first_42, thread_8.x);
    }
    else
    {
        if((tiles_0[tile_22].bands_0) == i32(2))
        {
            mix_part_3(tile_22, first_42, thread_8.x);
        }
        else
        {
            if((tiles_0[tile_22].bands_0) <= i32(4))
            {
                mix_part_2(tile_22, first_42, thread_8.x);
            }
            else
            {
                if((tiles_0[tile_22].bands_0) <= i32(6))
                {
                    mix_part_1(tile_22, first_42, thread_8.x);
                }
                else
                {
                    mix_part_0(tile_22, first_42, thread_8.x);
                }
            }
        }
    }
    return;
}

@compute
@workgroup_size(128, 1, 1)
fn align_cols(@builtin(workgroup_id) group_9 : vec3<u32>, @builtin(local_invocation_id) thread_9 : vec3<u32>)
{
    var job_6 : u32 = job_at_0(u32(9), group_9.x + groupBase_0.x_0);
    var tile_23 : u32 = tile_of_0(job_6);
    var band_1 : u32 = plane_of_0(job_6);
    var column_5 : i32 = i32(part_of_0(job_6)) * i32(128) + i32(thread_9.x);
    var paddedCols_7 : i32 = tiles_0[tile_23].paddedCols_0;
    if(column_5 >= (tiles_0[tile_23].paddedCols_0))
    {
        return;
    }
    var first_43 : u32 = tiles_0[tile_23].depthStart_0[i32(0)] + band_1 * u32(tiles_0[tile_23].paddedRows_0) * u32(paddedCols_7) + u32(column_5);
    var _S1525 : u32 = u32(2) * band_1;
    var shift_18 : i32 = tiles_0[tile_23].shift_0[_S1525];
    var left_22 : i32 = tiles_0[tile_23].passes_0[_S1525];
    if((tiles_0[tile_23].passes_0[_S1525]) == i32(1))
    {
        shift_column_1(tile_23, first_43, paddedCols_7, column_5, shift_18, i32(1));
    }
    else
    {
        var left_23 : i32 = left_22;
        loop
        {
            if(left_23 > i32(0))
            {
            }
            else
            {
                break;
            }
            shift_column_0(tile_23, first_43, paddedCols_7, column_5, shift_18, min(left_23, i32(4)));
            left_23 = left_23 - i32(4);
        }
    }
    return;
}

@compute
@workgroup_size(64, 1, 1)
fn align_rows(@builtin(workgroup_id) group_10 : vec3<u32>, @builtin(local_invocation_id) thread_10 : vec3<u32>)
{
    var job_7 : u32 = job_at_0(u32(10), group_10.x + groupBase_0.x_0);
    var tile_24 : u32 = tile_of_0(job_7);
    var band_2 : u32 = plane_of_0(job_7);
    var row_13 : i32 = i32(part_of_0(job_7)) * i32(64) + i32(thread_10.x);
    var first_44 : u32 = tiles_0[tile_24].depthStart_0[i32(0)] + (band_2 * u32(tiles_0[tile_24].paddedRows_0) + u32(row_13)) * u32(tiles_0[tile_24].paddedCols_0);
    var _S1526 : u32 = u32(2) * band_2 + u32(1);
    var shift_19 : i32 = tiles_0[tile_24].shift_0[_S1526];
    var left_24 : i32 = tiles_0[tile_24].passes_0[_S1526];
    if((tiles_0[tile_24].passes_0[_S1526]) == i32(1))
    {
        shift_row_1(tile_24, first_44, row_13, shift_19, i32(1));
    }
    else
    {
        var left_25 : i32 = left_24;
        loop
        {
            if(left_25 > i32(0))
            {
            }
            else
            {
                break;
            }
            shift_row_0(tile_24, first_44, row_13, shift_19, min(left_25, i32(4)));
            left_25 = left_25 - i32(4);
        }
    }
    return;
}

fn only_holes_0( job_8 : u32) -> bool
{
    return ((job_8 >> (u32(31)))) != u32(0);
}

@compute
@workgroup_size(256, 1, 1)
fn store(@builtin(workgroup_id) group_11 : vec3<u32>, @builtin(local_invocation_id) thread_11 : vec3<u32>)
{
    var job_9 : u32 = job_at_0(u32(11), group_11.x + groupBase_0.x_0);
    var tile_25 : u32 = tile_of_0(job_9);
    var band_3 : u32 = plane_of_0(job_9);
    var first_45 : u32 = part_of_0(job_9) * u32(4096);
    var cols_20 : u32 = u32(tiles_0[tile_25].cols_0);
    var _S1527 : u32 = u32(tiles_0[tile_25].rows_0) * cols_20;
    var _S1528 : u32 = tiles_0[tile_25].kind_0;
    var paddedCols_8 : u32 = u32(tiles_0[tile_25].paddedCols_0);
    var _S1529 : u32 = tiles_0[tile_25].depthStart_0[i32(0)] + band_3 * u32(tiles_0[tile_25].paddedRows_0) * paddedCols_8;
    var n_61 : u32 = first_45 + thread_11.x;
    loop
    {
        if(n_61 < (min(first_45 + u32(4096), _S1527)))
        {
        }
        else
        {
            break;
        }
        var y_28 : u32 = n_61 / cols_20;
        var x_47 : u32 = n_61 % cols_20;
        var v_53 : u32;
        if(only_holes_0(job_9))
        {
            var at_31 : u32 = band_3 * _S1527 + n_61;
            if((((((array_of_operatorx5Bx5D_get_3(tiles_0[tile_25].holes_0 + at_31 / u32(32))) >> (((at_31 & (u32(31))))))) & (u32(1)))) == u32(0))
            {
                n_61 = n_61 + u32(256);
                continue;
            }
            v_53 = u32(0);
        }
        else
        {
            if(_S1528 == u32(0))
            {
                v_53 = to_pixel_0(samples_0[_S1529 + y_28 * paddedCols_8 + x_47], tiles_0[tile_25].pixelShift_0, tiles_0[tile_25].minPixel_0, tiles_0[tile_25].maxPixel_0);
            }
            else
            {
                if(_S1528 == u32(1))
                {
                    v_53 = payload_halves_operatorx5Bx5D_get_0(tiles_0[tile_25].stored_0 + band_3 * _S1527 + n_61);
                }
                else
                {
                    v_53 = u32(0);
                }
            }
        }
        store_pixel_0(tile_25, band_3, i32(y_28), i32(x_47), v_53);
        n_61 = n_61 + u32(256);
    }
    return;
}

