#include <metal_stdlib>
#include <metal_math>
#include <metal_texture>
using namespace metal;
struct cloud_passes_0
{
    array<int, int(4)> input_0;
    array<int, int(4)> result_0;
    array<int, int(4)> coef_0;
    int count_0;
    int length_0;
};

int times_0(int a_0, int b_0)
{
    return a_0 * (b_0 >> 15U) + ((a_0 * (b_0 & int(32767)) + int(16384)) >> 15U);
}

int cloud_passes_next_0(cloud_passes_0 thread* this_0, int t_0, int v_0, int c_0)
{
    this_0->coef_0[int(3)] = this_0->coef_0[int(2)];
    this_0->coef_0[int(2)] = this_0->coef_0[int(1)];
    this_0->coef_0[int(1)] = this_0->coef_0[int(0)];
    this_0->coef_0[int(0)] = c_0;
    int _S1;
    if(int(0) < (this_0->count_0))
    {
        int r_0 = this_0->input_0[int(0)] + times_0(this_0->coef_0[int(0)], v_0 - this_0->result_0[int(0)]);
        if(t_0 < (this_0->length_0))
        {
            _S1 = r_0;
        }
        else
        {
            _S1 = int(0);
        }
        this_0->result_0[int(0)] = _S1;
        this_0->input_0[int(0)] = v_0;
    }
    else
    {
        _S1 = v_0;
    }
    int _S2;
    if(int(1) < (this_0->count_0))
    {
        int r_1 = this_0->input_0[int(1)] + times_0(this_0->coef_0[int(1)], _S1 - this_0->result_0[int(1)]);
        if((t_0 + int(1)) < (this_0->length_0))
        {
            _S2 = r_1;
        }
        else
        {
            _S2 = int(0);
        }
        this_0->result_0[int(1)] = _S2;
        this_0->input_0[int(1)] = _S1;
        _S1 = _S2;
    }
    if(int(2) < (this_0->count_0))
    {
        int r_2 = this_0->input_0[int(2)] + times_0(this_0->coef_0[int(2)], _S1 - this_0->result_0[int(2)]);
        if((t_0 + int(2)) < (this_0->length_0))
        {
            _S2 = r_2;
        }
        else
        {
            _S2 = int(0);
        }
        this_0->result_0[int(2)] = _S2;
        this_0->input_0[int(2)] = _S1;
        _S1 = _S2;
    }
    if(int(3) < (this_0->count_0))
    {
        int r_3 = this_0->input_0[int(3)] + times_0(this_0->coef_0[int(3)], _S1 - this_0->result_0[int(3)]);
        if((t_0 + int(3)) < (this_0->length_0))
        {
            _S2 = r_3;
        }
        else
        {
            _S2 = int(0);
        }
        this_0->result_0[int(3)] = _S2;
        this_0->input_0[int(3)] = _S1;
        _S1 = _S2;
    }
    return _S1;
}

cloud_passes_0 cloud_passes_x24init_0(int count_1, int length_1)
{
    thread cloud_passes_0 _S3;
    (&_S3)->coef_0[int(0)] = int(0);
    (&_S3)->result_0[int(0)] = int(0);
    (&_S3)->input_0[int(0)] = int(0);
    (&_S3)->coef_0[int(1)] = int(0);
    (&_S3)->result_0[int(1)] = int(0);
    (&_S3)->input_0[int(1)] = int(0);
    (&_S3)->coef_0[int(2)] = int(0);
    (&_S3)->result_0[int(2)] = int(0);
    (&_S3)->input_0[int(2)] = int(0);
    (&_S3)->coef_0[int(3)] = int(0);
    (&_S3)->result_0[int(3)] = int(0);
    (&_S3)->input_0[int(3)] = int(0);
    (&_S3)->count_0 = count_1;
    (&_S3)->length_0 = length_1;
    return _S3;
}

struct cloud_passes_1
{
    array<int, int(1)> input_0;
    array<int, int(1)> result_0;
    array<int, int(1)> coef_0;
    int count_0;
    int length_0;
};

int cloud_passes_next_1(cloud_passes_1 thread* this_1, int t_1, int v_1, int c_1)
{
    this_1->coef_0[int(0)] = c_1;
    int r_4 = this_1->input_0[int(0)] + times_0(c_1, v_1 - this_1->result_0[int(0)]);
    int _S4;
    if(t_1 < (this_1->length_0))
    {
        _S4 = r_4;
    }
    else
    {
        _S4 = int(0);
    }
    this_1->result_0[int(0)] = _S4;
    this_1->input_0[int(0)] = v_1;
    return _S4;
}

cloud_passes_1 cloud_passes_x24init_1(int count_2, int length_2)
{
    thread cloud_passes_1 _S5;
    (&_S5)->coef_0[int(0)] = int(0);
    (&_S5)->result_0[int(0)] = int(0);
    (&_S5)->input_0[int(0)] = int(0);
    (&_S5)->count_0 = count_2;
    (&_S5)->length_0 = length_2;
    return _S5;
}

struct wavelet_strip_0
{
    uint word_0;
    uint bytes_0;
    uint lanes_0;
    uint components_0;
    uint rows_0;
    uint cols_0;
    uint depths_0;
    uint pair_0;
    uint low_0;
    uint tile_0;
    uint index_0;
    uint parts_0;
};

struct wavelet_tile_0
{
    int bands_0;
    int components_1;
    int classes_0;
    int depths_1;
    int paddedRows_0;
    int paddedCols_0;
    int rows_1;
    int cols_1;
    uint coefs_0;
    array<uint, int(8)> depthStart_0;
    array<uint, int(44)> scale_0;
    array<uint, int(14)> highStep_0;
    uint lowStep_0;
    uint lowShift_0;
    uint classMix_0;
    uint classMap_0;
    uint cloudHeight_0;
    array<int, int(24)> limits_0;
    array<uint, int(3)> filtered_0;
    array<uint, int(8)> ownFilter_0;
    uint ownTaps_0;
    uint mix_0;
    array<int, int(8)> mean_0;
    int pixelShift_0;
    int minPixel_0;
    int maxPixel_0;
    int aligned_0;
    array<int, int(16)> passes_0;
    array<int, int(16)> shift_0;
    uint refs_0;
    uint window_0;
    uint firstRef_0;
    uint refWeights_0;
    uint reduced_0;
    uint kind_0;
    uint stored_0;
    uint holes_0;
    int repeat_0;
    int top_0;
    int left_0;
    int tensorRows_0;
    int tensorCols_0;
    array<uint, int(8)> plane_0;
};

struct _Array_natural_vectorx3Cfloatx2C4x3E288_0
{
    array<packed_float4, int(288)> data_0;
};

struct _Array_natural_vectorx3Cuintx2C2x3E12288_0
{
    array<packed_uint2, int(12288)> data_1;
};

struct wavelet_tables_natural_0
{
    _Array_natural_vectorx3Cfloatx2C4x3E288_0 filterTaps_0;
    _Array_natural_vectorx3Cuintx2C2x3E12288_0 buckets_0;
    array<uint, int(290)> weights_0;
    array<uint, int(32)> offsets_0;
    array<ushort, int(5120)> symbols_0;
    array<ushort, int(64)> flags_0;
    array<ushort, int(32)> right_0;
    array<ushort, int(64)> inverse_0;
    array<char, int(252)> signs_0;
};

struct wavelet_ref_0
{
    uint plane_1;
    int stride_0;
    int rows_2;
    int cols_2;
    int repeat_1;
    int top_1;
    int left_1;
    int ratio_0;
    int centerRow_0;
    int centerCol_0;
    uint reduced_1;
    int reducedRows_0;
    int reducedCols_0;
};

struct KernelContext_0
{
    uint device* status_0;
    uint device* jobs_0;
    wavelet_strip_0 device* strips_0;
    uint32_t device* payload_0;
    wavelet_tile_0 device* tiles_0;
    uint device* stripStates_0;
    uint device* levels_0;
    int device* lows_0;
    wavelet_tables_natural_0 device* tables_0;
    ushort device* words_0;
    ushort device* contexts_0;
    packed_int4 device* matrices_0;
    uchar device* maps_0;
    int device* samples_0;
    uint device* ownTaps_1;
    wavelet_ref_0 device* refs_1;
    ushort device* output_0;
    ushort device* reduced_2;
    packed_uint4 device* refWeights_1;
    packed_int4 device* samples4_0;
    uint device* holes_1;
    int device* sharedSamples_0;
    array<uint, int(3)> threadgroup* ends_0;
    array<uint, int(22)> threadgroup* first_0;
    array<uint, int(32)> threadgroup* state_0;
    array<uint, int(176)> threadgroup* known_0;
    array<array<int, int(76)>, int(2)> threadgroup* row_low_0;
    array<array<int, int(72)>, int(2)> threadgroup* row_high_0;
    array<array<float, int(136)>, int(8)> threadgroup* smooth_0;
    array<array<int, int(136)>, int(2)> threadgroup* fresh_0;
    array<array<uint, int(136)>, int(2)> threadgroup* steep_0;
    array<array<int, int(134)>, int(8)> threadgroup* ring_0;
    array<array<array<int2, int(134)>, int(3)>, int(2)> threadgroup* others_0;
    array<uint, int(134)> threadgroup* slopes_0;
};

float at4_0(float4 v_2, int i_0)
{
    float _S6;
    if(i_0 == int(0))
    {
        _S6 = v_2.x;
    }
    else
    {
        if(i_0 == int(1))
        {
            _S6 = v_2.y;
        }
        else
        {
            if(i_0 == int(2))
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

int saturated_0(int v_3)
{
    return clamp(v_3, int(-32768), int(32767));
}

int far_sum_0(uint row_0, int y_0, int x_0, int tau_0, KernelContext_0 thread* kernelContext_0)
{
    int c_2 = int((*kernelContext_0->smooth_0)[y_0 & int(7)][x_0]);
    int _S7 = x_0 + int(1);
    int a_1 = saturated_0(int((*kernelContext_0->smooth_0)[y_0 & int(7)][_S7]) - c_2);
    int _S8 = x_0 + int(-1);
    int b_1 = saturated_0(int((*kernelContext_0->smooth_0)[y_0 & int(7)][_S8]) - c_2);
    uint _S9 = row_0 + 3U;
    int _S10 = - tau_0;
    int _S11 = x_0 + int(2);
    int a_2 = saturated_0(int((*kernelContext_0->smooth_0)[y_0 & int(7)][_S11]) - c_2);
    int _S12 = x_0 + int(-2);
    int b_2 = saturated_0(int((*kernelContext_0->smooth_0)[y_0 & int(7)][_S12]) - c_2);
    int a_3 = saturated_0(int((*kernelContext_0->smooth_0)[y_0 & int(7)][x_0 + int(3)]) - c_2);
    int b_3 = saturated_0(int((*kernelContext_0->smooth_0)[y_0 & int(7)][x_0 + int(-3)]) - c_2);
    int a_4 = saturated_0(int((*kernelContext_0->smooth_0)[(y_0 + int(1)) & int(7)][x_0]) - c_2);
    int b_4 = saturated_0(int((*kernelContext_0->smooth_0)[(y_0 + int(-1)) & int(7)][x_0]) - c_2);
    int a_5 = saturated_0(int((*kernelContext_0->smooth_0)[(y_0 + int(2)) & int(7)][x_0]) - c_2);
    int b_5 = saturated_0(int((*kernelContext_0->smooth_0)[(y_0 + int(-2)) & int(7)][x_0]) - c_2);
    uint _S13 = row_0 + 1U;
    uint _S14 = _S9 + 1U;
    int a_6 = saturated_0(int((*kernelContext_0->smooth_0)[(y_0 + int(3)) & int(7)][x_0]) - c_2);
    int b_6 = saturated_0(int((*kernelContext_0->smooth_0)[(y_0 + int(-3)) & int(7)][x_0]) - c_2);
    int a_7 = saturated_0(int((*kernelContext_0->smooth_0)[(y_0 + int(1)) & int(7)][_S7]) - c_2);
    int b_7 = saturated_0(int((*kernelContext_0->smooth_0)[(y_0 + int(-1)) & int(7)][_S8]) - c_2);
    int a_8 = saturated_0(int((*kernelContext_0->smooth_0)[(y_0 + int(1)) & int(7)][_S8]) - c_2);
    int b_8 = saturated_0(int((*kernelContext_0->smooth_0)[(y_0 + int(-1)) & int(7)][_S7]) - c_2);
    int a_9 = saturated_0(int((*kernelContext_0->smooth_0)[(y_0 + int(1)) & int(7)][_S11]) - c_2);
    int b_9 = saturated_0(int((*kernelContext_0->smooth_0)[(y_0 + int(-1)) & int(7)][_S12]) - c_2);
    uint _S15 = row_0 + 2U;
    uint _S16 = _S9 + 2U;
    int a_10 = saturated_0(int((*kernelContext_0->smooth_0)[(y_0 + int(1)) & int(7)][_S12]) - c_2);
    int b_10 = saturated_0(int((*kernelContext_0->smooth_0)[(y_0 + int(-1)) & int(7)][_S11]) - c_2);
    int a_11 = saturated_0(int((*kernelContext_0->smooth_0)[(y_0 + int(2)) & int(7)][_S7]) - c_2);
    int b_11 = saturated_0(int((*kernelContext_0->smooth_0)[(y_0 + int(-2)) & int(7)][_S8]) - c_2);
    int a_12 = saturated_0(int((*kernelContext_0->smooth_0)[(y_0 + int(2)) & int(7)][_S8]) - c_2);
    int b_12 = saturated_0(int((*kernelContext_0->smooth_0)[(y_0 + int(-2)) & int(7)][_S7]) - c_2);
    return int(at4_0(float4((&(kernelContext_0->tables_0+int(0))->filterTaps_0)->data_0[row_0]) , int(0))) * saturated_0(a_1 + b_1) + int(at4_0(float4((&(kernelContext_0->tables_0+int(0))->filterTaps_0)->data_0[_S9]) , int(0))) * (clamp(a_1, _S10, tau_0) + clamp(b_1, _S10, tau_0)) + (int(at4_0(float4((&(kernelContext_0->tables_0+int(0))->filterTaps_0)->data_0[row_0]) , int(1))) * saturated_0(a_2 + b_2) + int(at4_0(float4((&(kernelContext_0->tables_0+int(0))->filterTaps_0)->data_0[_S9]) , int(1))) * (clamp(a_2, _S10, tau_0) + clamp(b_2, _S10, tau_0))) + (int(at4_0(float4((&(kernelContext_0->tables_0+int(0))->filterTaps_0)->data_0[row_0]) , int(2))) * saturated_0(a_3 + b_3) + int(at4_0(float4((&(kernelContext_0->tables_0+int(0))->filterTaps_0)->data_0[_S9]) , int(2))) * (clamp(a_3, _S10, tau_0) + clamp(b_3, _S10, tau_0))) + (int(at4_0(float4((&(kernelContext_0->tables_0+int(0))->filterTaps_0)->data_0[row_0]) , int(3))) * saturated_0(a_4 + b_4) + int(at4_0(float4((&(kernelContext_0->tables_0+int(0))->filterTaps_0)->data_0[_S9]) , int(3))) * (clamp(a_4, _S10, tau_0) + clamp(b_4, _S10, tau_0))) + (int(at4_0(float4((&(kernelContext_0->tables_0+int(0))->filterTaps_0)->data_0[_S13]) , int(0))) * saturated_0(a_5 + b_5) + int(at4_0(float4((&(kernelContext_0->tables_0+int(0))->filterTaps_0)->data_0[_S14]) , int(0))) * (clamp(a_5, _S10, tau_0) + clamp(b_5, _S10, tau_0))) + (int(at4_0(float4((&(kernelContext_0->tables_0+int(0))->filterTaps_0)->data_0[_S13]) , int(1))) * saturated_0(a_6 + b_6) + int(at4_0(float4((&(kernelContext_0->tables_0+int(0))->filterTaps_0)->data_0[_S14]) , int(1))) * (clamp(a_6, _S10, tau_0) + clamp(b_6, _S10, tau_0))) + (int(at4_0(float4((&(kernelContext_0->tables_0+int(0))->filterTaps_0)->data_0[_S13]) , int(2))) * saturated_0(a_7 + b_7) + int(at4_0(float4((&(kernelContext_0->tables_0+int(0))->filterTaps_0)->data_0[_S14]) , int(2))) * (clamp(a_7, _S10, tau_0) + clamp(b_7, _S10, tau_0))) + (int(at4_0(float4((&(kernelContext_0->tables_0+int(0))->filterTaps_0)->data_0[_S13]) , int(3))) * saturated_0(a_8 + b_8) + int(at4_0(float4((&(kernelContext_0->tables_0+int(0))->filterTaps_0)->data_0[_S14]) , int(3))) * (clamp(a_8, _S10, tau_0) + clamp(b_8, _S10, tau_0))) + (int(at4_0(float4((&(kernelContext_0->tables_0+int(0))->filterTaps_0)->data_0[_S15]) , int(0))) * saturated_0(a_9 + b_9) + int(at4_0(float4((&(kernelContext_0->tables_0+int(0))->filterTaps_0)->data_0[_S16]) , int(0))) * (clamp(a_9, _S10, tau_0) + clamp(b_9, _S10, tau_0))) + (int(at4_0(float4((&(kernelContext_0->tables_0+int(0))->filterTaps_0)->data_0[_S15]) , int(1))) * saturated_0(a_10 + b_10) + int(at4_0(float4((&(kernelContext_0->tables_0+int(0))->filterTaps_0)->data_0[_S16]) , int(1))) * (clamp(a_10, _S10, tau_0) + clamp(b_10, _S10, tau_0))) + (int(at4_0(float4((&(kernelContext_0->tables_0+int(0))->filterTaps_0)->data_0[_S15]) , int(2))) * saturated_0(a_11 + b_11) + int(at4_0(float4((&(kernelContext_0->tables_0+int(0))->filterTaps_0)->data_0[_S16]) , int(2))) * (clamp(a_11, _S10, tau_0) + clamp(b_11, _S10, tau_0))) + (int(at4_0(float4((&(kernelContext_0->tables_0+int(0))->filterTaps_0)->data_0[_S15]) , int(3))) * saturated_0(a_12 + b_12) + int(at4_0(float4((&(kernelContext_0->tables_0+int(0))->filterTaps_0)->data_0[_S16]) , int(3))) * (clamp(a_12, _S10, tau_0) + clamp(b_12, _S10, tau_0)));
}

int smooth_change_0(uint table_0, int y_1, int x_1, int tau_1, float limit_0, KernelContext_0 thread* kernelContext_1)
{
    float4 _S17 = float4((&(kernelContext_1->tables_0+int(0))->filterTaps_0)->data_0[table_0]) ;
    float4 _S18 = float4((&(kernelContext_1->tables_0+int(0))->filterTaps_0)->data_0[table_0 + 1U]) ;
    float4 _S19 = float4((&(kernelContext_1->tables_0+int(0))->filterTaps_0)->data_0[table_0 + 2U]) ;
    float4 _S20 = float4((&(kernelContext_1->tables_0+int(0))->filterTaps_0)->data_0[table_0 + 3U]) ;
    float4 _S21 = float4((&(kernelContext_1->tables_0+int(0))->filterTaps_0)->data_0[table_0 + 4U]) ;
    float4 _S22 = float4((&(kernelContext_1->tables_0+int(0))->filterTaps_0)->data_0[table_0 + 5U]) ;
    thread array<int, int(7)> at_0;
    int _S23 = (y_1 - int(3)) & int(7);
    at_0[int(0)] = _S23;
    int _S24 = (y_1 + int(1) - int(3)) & int(7);
    at_0[int(1)] = _S24;
    int _S25 = (y_1 + int(2) - int(3)) & int(7);
    at_0[int(2)] = _S25;
    int _S26 = (y_1 + int(3) - int(3)) & int(7);
    at_0[int(3)] = _S26;
    int _S27 = (y_1 + int(4) - int(3)) & int(7);
    at_0[int(4)] = _S27;
    int _S28 = (y_1 + int(5) - int(3)) & int(7);
    at_0[int(5)] = _S28;
    int _S29 = (y_1 + int(6) - int(3)) & int(7);
    at_0[int(6)] = _S29;
    int _S30 = x_1 + int(1);
    float a_13 = (*kernelContext_1->smooth_0)[_S26][_S30] - (*kernelContext_1->smooth_0)[_S26][x_1];
    int _S31 = x_1 + int(-1);
    float b_13 = (*kernelContext_1->smooth_0)[_S26][_S31] - (*kernelContext_1->smooth_0)[_S26][x_1];
    float _S32 = - limit_0;
    int _S33 = x_1 + int(2);
    float a_14 = (*kernelContext_1->smooth_0)[_S26][_S33] - (*kernelContext_1->smooth_0)[_S26][x_1];
    int _S34 = x_1 + int(-2);
    float b_14 = (*kernelContext_1->smooth_0)[_S26][_S34] - (*kernelContext_1->smooth_0)[_S26][x_1];
    float a_15 = (*kernelContext_1->smooth_0)[_S26][x_1 + int(3)] - (*kernelContext_1->smooth_0)[_S26][x_1];
    float b_15 = (*kernelContext_1->smooth_0)[_S26][x_1 + int(-3)] - (*kernelContext_1->smooth_0)[_S26][x_1];
    float a_16 = (*kernelContext_1->smooth_0)[_S27][x_1] - (*kernelContext_1->smooth_0)[_S26][x_1];
    float b_16 = (*kernelContext_1->smooth_0)[_S25][x_1] - (*kernelContext_1->smooth_0)[_S26][x_1];
    float a_17 = (*kernelContext_1->smooth_0)[_S28][x_1] - (*kernelContext_1->smooth_0)[_S26][x_1];
    float b_17 = (*kernelContext_1->smooth_0)[_S24][x_1] - (*kernelContext_1->smooth_0)[_S26][x_1];
    float a_18 = (*kernelContext_1->smooth_0)[_S29][x_1] - (*kernelContext_1->smooth_0)[_S26][x_1];
    float b_18 = (*kernelContext_1->smooth_0)[_S23][x_1] - (*kernelContext_1->smooth_0)[_S26][x_1];
    float a_19 = (*kernelContext_1->smooth_0)[_S27][_S30] - (*kernelContext_1->smooth_0)[_S26][x_1];
    float b_19 = (*kernelContext_1->smooth_0)[_S25][_S31] - (*kernelContext_1->smooth_0)[_S26][x_1];
    float a_20 = (*kernelContext_1->smooth_0)[_S27][_S31] - (*kernelContext_1->smooth_0)[_S26][x_1];
    float b_20 = (*kernelContext_1->smooth_0)[_S25][_S30] - (*kernelContext_1->smooth_0)[_S26][x_1];
    float a_21 = (*kernelContext_1->smooth_0)[_S27][_S33] - (*kernelContext_1->smooth_0)[_S26][x_1];
    float b_21 = (*kernelContext_1->smooth_0)[_S25][_S34] - (*kernelContext_1->smooth_0)[_S26][x_1];
    float a_22 = (*kernelContext_1->smooth_0)[_S27][_S34] - (*kernelContext_1->smooth_0)[_S26][x_1];
    float b_22 = (*kernelContext_1->smooth_0)[_S25][_S33] - (*kernelContext_1->smooth_0)[_S26][x_1];
    float a_23 = (*kernelContext_1->smooth_0)[_S28][_S30] - (*kernelContext_1->smooth_0)[_S26][x_1];
    float b_23 = (*kernelContext_1->smooth_0)[_S24][_S31] - (*kernelContext_1->smooth_0)[_S26][x_1];
    float a_24 = (*kernelContext_1->smooth_0)[_S28][_S31] - (*kernelContext_1->smooth_0)[_S26][x_1];
    float b_24 = (*kernelContext_1->smooth_0)[_S24][_S30] - (*kernelContext_1->smooth_0)[_S26][x_1];
    float sum_0 = 32.0f + at4_0(_S17, int(0)) * (a_13 + b_13) + at4_0(_S20, int(0)) * (clamp(a_13, _S32, limit_0) + clamp(b_13, _S32, limit_0)) + at4_0(_S17, int(1)) * (a_14 + b_14) + at4_0(_S20, int(1)) * (clamp(a_14, _S32, limit_0) + clamp(b_14, _S32, limit_0)) + at4_0(_S17, int(2)) * (a_15 + b_15) + at4_0(_S20, int(2)) * (clamp(a_15, _S32, limit_0) + clamp(b_15, _S32, limit_0)) + at4_0(_S17, int(3)) * (a_16 + b_16) + at4_0(_S20, int(3)) * (clamp(a_16, _S32, limit_0) + clamp(b_16, _S32, limit_0)) + at4_0(_S18, int(0)) * (a_17 + b_17) + at4_0(_S21, int(0)) * (clamp(a_17, _S32, limit_0) + clamp(b_17, _S32, limit_0)) + at4_0(_S18, int(1)) * (a_18 + b_18) + at4_0(_S21, int(1)) * (clamp(a_18, _S32, limit_0) + clamp(b_18, _S32, limit_0)) + at4_0(_S18, int(2)) * (a_19 + b_19) + at4_0(_S21, int(2)) * (clamp(a_19, _S32, limit_0) + clamp(b_19, _S32, limit_0)) + at4_0(_S18, int(3)) * (a_20 + b_20) + at4_0(_S21, int(3)) * (clamp(a_20, _S32, limit_0) + clamp(b_20, _S32, limit_0)) + at4_0(_S19, int(0)) * (a_21 + b_21) + at4_0(_S22, int(0)) * (clamp(a_21, _S32, limit_0) + clamp(b_21, _S32, limit_0)) + at4_0(_S19, int(1)) * (a_22 + b_22) + at4_0(_S22, int(1)) * (clamp(a_22, _S32, limit_0) + clamp(b_22, _S32, limit_0)) + at4_0(_S19, int(2)) * (a_23 + b_23) + at4_0(_S22, int(2)) * (clamp(a_23, _S32, limit_0) + clamp(b_23, _S32, limit_0)) + at4_0(_S19, int(3)) * (a_24 + b_24) + at4_0(_S22, int(3)) * (clamp(a_24, _S32, limit_0) + clamp(b_24, _S32, limit_0));
    if((max(max(max(max(max(max(max(max(max(max(max(max(0.0f, abs(a_13) + abs(b_13)), abs(a_14) + abs(b_14)), abs(a_15) + abs(b_15)), abs(a_16) + abs(b_16)), abs(a_17) + abs(b_17)), abs(a_18) + abs(b_18)), abs(a_19) + abs(b_19)), abs(a_20) + abs(b_20)), abs(a_21) + abs(b_21)), abs(a_22) + abs(b_22)), abs(a_23) + abs(b_23)), abs(a_24) + abs(b_24))) > 10800.0f)
    {
        int _S35 = far_sum_0(table_0, y_1, x_1, tau_1, kernelContext_1);
        return (_S35 + int(32)) >> 6U;
    }
    return int(floor(sum_0 * 0.015625f));
}

struct column_of_0
{
    array<int, int(9)> l_0;
    array<int, int(5)> a_25;
    uint low_1;
    uint high_0;
    int stride_1;
    int rows_3;
    int j_0;
    bool on_0;
    bool second_0;
    bool turned_0;
};

int mirror_0(int i_1, int n_0, bool thread* odd_0)
{
    int j_1;
    if(i_1 < int(0))
    {
        int _S36 = int(2) * n_0;
        int _S37 = _S36 - int(1);
        int _S38 = (int(-1) - i_1) % _S36;
        j_1 = _S37 - _S38;
    }
    else
    {
        int _S39 = i_1 % (int(2) * n_0);
        j_1 = _S39;
    }
    bool _S40 = j_1 >= n_0;
    *odd_0 = _S40;
    if(_S40)
    {
        j_1 = int(2) * n_0 - int(1) - j_1;
    }
    return j_1;
}

column_of_0 column_of_x24init_0(uint i_2, uint tile_1, uint c_3, uint depth_0, int left_2, KernelContext_0 thread* kernelContext_2)
{
    int components_2 = (kernelContext_2->tiles_0+tile_1)->components_1;
    thread column_of_0 _S41;
    uint _S42 = depth_0 + 1U;
    (&_S41)->rows_3 = ((kernelContext_2->tiles_0+tile_1)->paddedRows_0) >> _S42;
    (&_S41)->stride_1 = ((kernelContext_2->tiles_0+tile_1)->paddedCols_0) >> _S42;
    bool _S43 = i_2 >= 76U;
    (&_S41)->second_0 = _S43;
    int _S44;
    if(_S43)
    {
        _S44 = int(i_2) - int(76);
    }
    else
    {
        _S44 = int(i_2);
    }
    (&_S41)->j_0 = _S44;
    if((&_S41)->second_0)
    {
        _S44 = int(2);
    }
    else
    {
        _S44 = int(4);
    }
    int reach_0 = _S44 + int(2);
    (&_S41)->on_0 = ((&_S41)->j_0) < (min(int(64), (&_S41)->stride_1 - left_2) + int(2) * reach_0);
    int column_0 = mirror_0(left_2 + (&_S41)->j_0 - reach_0, (&_S41)->stride_1, &(&_S41)->turned_0);
    bool _S45;
    if((&_S41)->turned_0)
    {
        _S45 = (&_S41)->second_0;
    }
    else
    {
        _S45 = false;
    }
    (&_S41)->turned_0 = _S45;
    uint area_0 = uint((&_S41)->rows_3 * (&_S41)->stride_1);
    uint subbands_0 = (kernelContext_2->tiles_0+tile_1)->coefs_0 + uint(components_2) * area_0;
    uint _S46;
    if((&_S41)->second_0)
    {
        _S46 = subbands_0;
    }
    else
    {
        _S46 = (kernelContext_2->tiles_0+tile_1)->depthStart_0[_S42];
    }
    uint _S47 = uint(column_0);
    (&_S41)->low_1 = _S46 + c_3 * area_0 + _S47;
    if((&_S41)->second_0)
    {
        _S44 = int(2);
    }
    else
    {
        _S44 = int(1);
    }
    (&_S41)->high_0 = subbands_0 + (uint(_S44 * components_2) + c_3) * area_0 + _S47;
    return _S41;
}

int mirrored_0(int i_3, int n_1)
{
    int j_2 = abs(i_3);
    int _S48;
    if(j_2 < n_1)
    {
        _S48 = j_2;
    }
    else
    {
        _S48 = int(2) * (n_1 - int(1)) - j_2;
    }
    return _S48;
}

struct five_rows_0
{
    array<uint, int(5)> row_1;
    uint sum_1;
};

five_rows_0 five_rows_x24init_0()
{
    thread five_rows_0 _S49;
    (&_S49)->row_1[0U] = 0U;
    (&_S49)->row_1[1U] = 0U;
    (&_S49)->row_1[2U] = 0U;
    (&_S49)->row_1[3U] = 0U;
    (&_S49)->row_1[4U] = 0U;
    (&_S49)->sum_1 = 0U;
    return _S49;
}

int mirror_1(int i_4, int n_2, bool thread* odd_1)
{
    int j_3;
    if(i_4 < int(0))
    {
        int _S50 = int(2) * n_2;
        int _S51 = _S50 - int(1);
        int _S52 = (int(-1) - i_4) % _S50;
        j_3 = _S51 - _S52;
    }
    else
    {
        int _S53 = i_4 % (int(2) * n_2);
        j_3 = _S53;
    }
    bool _S54 = j_3 >= n_2;
    *odd_1 = _S54;
    if(_S54)
    {
        j_3 = int(2) * n_2 - int(1) - j_3;
    }
    return j_3;
}

int mirror_2(int i_5, int n_3)
{
    thread bool odd_2;
    int _S55 = mirror_1(i_5, n_3, &odd_2);
    return _S55;
}

int own_memory_load_0(uint at_1, KernelContext_0 thread* kernelContext_3)
{
    return *(kernelContext_3->samples_0+at_1);
}

int column_of_low_at_0(const column_of_0 thread* this_2, int y_2, KernelContext_0 thread* kernelContext_4)
{
    int _S56 = this_2->rows_3;
    bool _S57;
    if(y_2 < (this_2->rows_3))
    {
        _S57 = y_2 >= int(0);
    }
    else
    {
        _S57 = false;
    }
    int row_2;
    if(_S57)
    {
        row_2 = y_2;
    }
    else
    {
        int _S58 = mirror_2(y_2, _S56);
        row_2 = _S58;
    }
    if(this_2->on_0)
    {
        int _S59 = own_memory_load_0(this_2->low_1 + uint(row_2 * this_2->stride_1), kernelContext_4);
        row_2 = _S59;
    }
    else
    {
        row_2 = int(0);
    }
    return row_2;
}

int column_of_high_at_0(const column_of_0 thread* this_3, int y_3, KernelContext_0 thread* kernelContext_5)
{
    thread bool odd_3 = false;
    bool _S60;
    if(y_3 < int(0))
    {
        _S60 = true;
    }
    else
    {
        _S60 = y_3 >= (this_3->rows_3);
    }
    int v_4;
    if(_S60)
    {
        int _S61 = mirror_0(y_3, this_3->rows_3, &odd_3);
        v_4 = _S61;
    }
    else
    {
        v_4 = y_3;
    }
    if(this_3->on_0)
    {
        int _S62 = own_memory_load_0(this_3->high_0 + uint(v_4 * this_3->stride_1), kernelContext_5);
        v_4 = _S62;
    }
    else
    {
        v_4 = int(0);
    }
    if(odd_3)
    {
        v_4 = - v_4;
    }
    return v_4;
}

void column_of_move_0(column_of_0 thread* this_4, int p_0, bool anywhere_0, KernelContext_0 thread* kernelContext_6)
{
    int _S63;
    if(anywhere_0)
    {
        int _S64 = p_0 - int(4);
        thread column_of_0 _S65 = *this_4;
        int _S66 = column_of_low_at_0(&_S65, _S64, kernelContext_6);
        _S63 = _S66;
    }
    else
    {
        _S63 = this_4->l_0[int(1)];
    }
    this_4->l_0[int(0)] = _S63;
    if(anywhere_0)
    {
        int _S67 = p_0 + int(1) - int(4);
        thread column_of_0 _S68 = *this_4;
        int _S69 = column_of_low_at_0(&_S68, _S67, kernelContext_6);
        _S63 = _S69;
    }
    else
    {
        _S63 = this_4->l_0[int(2)];
    }
    this_4->l_0[int(1)] = _S63;
    if(anywhere_0)
    {
        int _S70 = p_0 + int(2) - int(4);
        thread column_of_0 _S71 = *this_4;
        int _S72 = column_of_low_at_0(&_S71, _S70, kernelContext_6);
        _S63 = _S72;
    }
    else
    {
        _S63 = this_4->l_0[int(3)];
    }
    this_4->l_0[int(2)] = _S63;
    if(anywhere_0)
    {
        int _S73 = p_0 + int(3) - int(4);
        thread column_of_0 _S74 = *this_4;
        int _S75 = column_of_low_at_0(&_S74, _S73, kernelContext_6);
        _S63 = _S75;
    }
    else
    {
        _S63 = this_4->l_0[int(4)];
    }
    this_4->l_0[int(3)] = _S63;
    if(anywhere_0)
    {
        int _S76 = p_0 + int(4) - int(4);
        thread column_of_0 _S77 = *this_4;
        int _S78 = column_of_low_at_0(&_S77, _S76, kernelContext_6);
        _S63 = _S78;
    }
    else
    {
        _S63 = this_4->l_0[int(5)];
    }
    this_4->l_0[int(4)] = _S63;
    if(anywhere_0)
    {
        int _S79 = p_0 + int(5) - int(4);
        thread column_of_0 _S80 = *this_4;
        int _S81 = column_of_low_at_0(&_S80, _S79, kernelContext_6);
        _S63 = _S81;
    }
    else
    {
        _S63 = this_4->l_0[int(6)];
    }
    this_4->l_0[int(5)] = _S63;
    if(anywhere_0)
    {
        int _S82 = p_0 + int(6) - int(4);
        thread column_of_0 _S83 = *this_4;
        int _S84 = column_of_low_at_0(&_S83, _S82, kernelContext_6);
        _S63 = _S84;
    }
    else
    {
        _S63 = this_4->l_0[int(7)];
    }
    this_4->l_0[int(6)] = _S63;
    if(anywhere_0)
    {
        int _S85 = p_0 + int(7) - int(4);
        thread column_of_0 _S86 = *this_4;
        int _S87 = column_of_low_at_0(&_S86, _S85, kernelContext_6);
        _S63 = _S87;
    }
    else
    {
        _S63 = this_4->l_0[int(8)];
    }
    this_4->l_0[int(7)] = _S63;
    if(anywhere_0)
    {
        int _S88 = p_0 - int(2);
        thread column_of_0 _S89 = *this_4;
        int _S90 = column_of_high_at_0(&_S89, _S88, kernelContext_6);
        _S63 = _S90;
    }
    else
    {
        _S63 = this_4->a_25[int(1)];
    }
    this_4->a_25[int(0)] = _S63;
    if(anywhere_0)
    {
        int _S91 = p_0 + int(1) - int(2);
        thread column_of_0 _S92 = *this_4;
        int _S93 = column_of_high_at_0(&_S92, _S91, kernelContext_6);
        _S63 = _S93;
    }
    else
    {
        _S63 = this_4->a_25[int(2)];
    }
    this_4->a_25[int(1)] = _S63;
    if(anywhere_0)
    {
        int _S94 = p_0 + int(2) - int(2);
        thread column_of_0 _S95 = *this_4;
        int _S96 = column_of_high_at_0(&_S95, _S94, kernelContext_6);
        _S63 = _S96;
    }
    else
    {
        _S63 = this_4->a_25[int(3)];
    }
    this_4->a_25[int(2)] = _S63;
    if(anywhere_0)
    {
        int _S97 = p_0 + int(3) - int(2);
        thread column_of_0 _S98 = *this_4;
        int _S99 = column_of_high_at_0(&_S98, _S97, kernelContext_6);
        _S63 = _S99;
    }
    else
    {
        _S63 = this_4->a_25[int(4)];
    }
    this_4->a_25[int(3)] = _S63;
    int _S100 = p_0 + int(4);
    thread column_of_0 _S101 = *this_4;
    int _S102 = column_of_low_at_0(&_S101, _S100, kernelContext_6);
    this_4->l_0[int(8)] = _S102;
    int _S103 = p_0 + int(2);
    thread column_of_0 _S104 = *this_4;
    int _S105 = column_of_high_at_0(&_S104, _S103, kernelContext_6);
    this_4->a_25[int(4)] = _S105;
    return;
}

struct long_sum_0
{
    int high_1;
    int low_2;
};

long_sum_0 long_sum_x24init_0(int high_2, int low_3)
{
    thread long_sum_0 _S106;
    (&_S106)->high_1 = high_2;
    (&_S106)->low_2 = low_3;
    return _S106;
}

void long_sum_add_0(long_sum_0 thread* this_5, int tap_0, int x_2)
{
    this_5->high_1 = this_5->high_1 + tap_0 * (x_2 >> 13U);
    this_5->low_2 = this_5->low_2 + tap_0 * (x_2 & int(8191));
    return;
}

int2 both_0(const long_sum_0 thread* a_26, const long_sum_0 thread* b_25)
{
    return int2(a_26->high_1 + b_25->high_1 + ((a_26->low_2 + b_25->low_2 + int(32768)) >> 13U), a_26->high_1 - b_25->high_1 + ((a_26->low_2 - b_25->low_2 + int(32768)) >> 13U)) >> (uint2(3U) );
}

int2 pair_of_0(const array<int, int(9)> thread* l_1, const array<int, int(5)> thread* h_0)
{
    long_sum_0 _S107 = long_sum_x24init_0(int(0), int(0));
    thread long_sum_0 sum_2 = _S107;
    thread long_sum_0 apart_0 = _S107;
    long_sum_add_0(&sum_2, int(60490), (*l_1)[int(4)]);
    long_sum_add_0(&sum_2, int(2101), (*l_1)[int(5)] + (*l_1)[int(3)]);
    long_sum_add_0(&sum_2, int(988), (*l_1)[int(6)] + (*l_1)[int(2)]);
    long_sum_add_0(&sum_2, int(-619), (*l_1)[int(7)] + (*l_1)[int(1)]);
    long_sum_add_0(&sum_2, int(53), (*l_1)[int(8)] + (*l_1)[int(0)]);
    long_sum_add_0(&sum_2, int(-8960), (*h_0)[int(3)] - (*h_0)[int(1)]);
    long_sum_add_0(&sum_2, int(1552), (*h_0)[int(4)] - (*h_0)[int(0)]);
    long_sum_add_0(&apart_0, int(-10867), (*l_1)[int(5)] - (*l_1)[int(3)]);
    long_sum_add_0(&apart_0, int(1502), (*l_1)[int(6)] - (*l_1)[int(2)]);
    long_sum_add_0(&apart_0, int(-203), (*l_1)[int(7)] - (*l_1)[int(1)]);
    long_sum_add_0(&apart_0, int(27), (*l_1)[int(8)] - (*l_1)[int(0)]);
    long_sum_add_0(&apart_0, int(49364), (*h_0)[int(2)]);
    long_sum_add_0(&apart_0, int(-1210), (*h_0)[int(3)] + (*h_0)[int(1)]);
    long_sum_add_0(&apart_0, int(802), (*h_0)[int(4)] + (*h_0)[int(0)]);
    thread long_sum_0 _S108 = sum_2;
    thread long_sum_0 _S109 = apart_0;
    int2 _S110 = both_0(&_S108, &_S109);
    return _S110;
}

void column_of_give_0(const column_of_0 thread* this_6, KernelContext_0 thread* kernelContext_7)
{
    if(!this_6->on_0)
    {
        return;
    }
    int2 _S111 = pair_of_0(&this_6->l_0, &this_6->a_25);
    if(this_6->second_0)
    {
        int _S112 = this_6->j_0;
        bool _S113 = this_6->turned_0;
        int _S114;
        if(this_6->turned_0)
        {
            _S114 = - _S111.x;
        }
        else
        {
            _S114 = _S111.x;
        }
        (*kernelContext_7->row_high_0)[int(0)][this_6->j_0] = _S114;
        if(_S113)
        {
            _S114 = - _S111.y;
        }
        else
        {
            _S114 = _S111.y;
        }
        (*kernelContext_7->row_high_0)[int(1)][_S112] = _S114;
    }
    else
    {
        int _S115 = this_6->j_0;
        (*kernelContext_7->row_low_0)[int(0)][this_6->j_0] = _S111.x;
        (*kernelContext_7->row_low_0)[int(1)][_S115] = _S111.y;
    }
    return;
}

int2 pair_at_0(int r_5, int q_0, KernelContext_0 thread* kernelContext_8)
{
    thread array<int, int(9)> l_2;
    l_2[int(0)] = (*kernelContext_8->row_low_0)[r_5][q_0];
    int _S116 = q_0 + int(1);
    l_2[int(1)] = (*kernelContext_8->row_low_0)[r_5][_S116];
    int _S117 = q_0 + int(2);
    l_2[int(2)] = (*kernelContext_8->row_low_0)[r_5][_S117];
    int _S118 = q_0 + int(3);
    l_2[int(3)] = (*kernelContext_8->row_low_0)[r_5][_S118];
    int _S119 = q_0 + int(4);
    l_2[int(4)] = (*kernelContext_8->row_low_0)[r_5][_S119];
    l_2[int(5)] = (*kernelContext_8->row_low_0)[r_5][q_0 + int(5)];
    l_2[int(6)] = (*kernelContext_8->row_low_0)[r_5][q_0 + int(6)];
    l_2[int(7)] = (*kernelContext_8->row_low_0)[r_5][q_0 + int(7)];
    l_2[int(8)] = (*kernelContext_8->row_low_0)[r_5][q_0 + int(8)];
    thread array<int, int(5)> h_1;
    h_1[int(0)] = (*kernelContext_8->row_high_0)[r_5][q_0];
    h_1[int(1)] = (*kernelContext_8->row_high_0)[r_5][_S116];
    h_1[int(2)] = (*kernelContext_8->row_high_0)[r_5][_S117];
    h_1[int(3)] = (*kernelContext_8->row_high_0)[r_5][_S118];
    h_1[int(4)] = (*kernelContext_8->row_high_0)[r_5][_S119];
    thread array<int, int(9)> _S120 = l_2;
    thread array<int, int(5)> _S121 = h_1;
    int2 _S122 = pair_of_0(&_S120, &_S121);
    return _S122;
}

uint gradient_0(float a_27, float b_26, float c_4)
{
    return min((uint(abs(a_27 - c_4 + (b_26 - c_4))) + 1U) >> 1U, 1310U);
}

void five_rows_add_0(five_rows_0 thread* this_7, uint newest_0)
{
    this_7->sum_1 = this_7->sum_1 + (newest_0 - this_7->row_1[int(0)]);
    this_7->row_1[0U] = this_7->row_1[1U];
    this_7->row_1[1U] = this_7->row_1[2U];
    this_7->row_1[2U] = this_7->row_1[3U];
    this_7->row_1[3U] = this_7->row_1[4U];
    this_7->row_1[int(4)] = newest_0;
    return;
}

uint activity_of_0(uint sum_3, const array<int, int(7)> thread* limits_1)
{
    int _S123 = int(sum_3);
    int _S124;
    if(_S123 >= (*limits_1)[0U])
    {
        _S124 = int(1);
    }
    else
    {
        _S124 = int(0);
    }
    uint _S125 = uint(_S124);
    if(_S123 >= (*limits_1)[1U])
    {
        _S124 = int(1);
    }
    else
    {
        _S124 = int(0);
    }
    uint reached_0 = _S125 + uint(_S124);
    if(_S123 >= (*limits_1)[2U])
    {
        _S124 = int(1);
    }
    else
    {
        _S124 = int(0);
    }
    uint reached_1 = reached_0 + uint(_S124);
    if(_S123 >= (*limits_1)[3U])
    {
        _S124 = int(1);
    }
    else
    {
        _S124 = int(0);
    }
    uint reached_2 = reached_1 + uint(_S124);
    if(_S123 >= (*limits_1)[4U])
    {
        _S124 = int(1);
    }
    else
    {
        _S124 = int(0);
    }
    uint reached_3 = reached_2 + uint(_S124);
    if(_S123 >= (*limits_1)[5U])
    {
        _S124 = int(1);
    }
    else
    {
        _S124 = int(0);
    }
    uint reached_4 = reached_3 + uint(_S124);
    if(_S123 >= (*limits_1)[6U])
    {
        _S124 = int(1);
    }
    else
    {
        _S124 = int(0);
    }
    uint reached_5 = reached_4 + uint(_S124);
    return reached_5;
}

void wave_up_smooth_0(uint i_6, uint tile_2, uint c_5, int left_3, KernelContext_0 thread* kernelContext_9)
{
    int _S126;
    bool _S127;
    column_of_0 _S128 = column_of_x24init_0(i_6, tile_2, c_5, 1U, left_3, kernelContext_9);
    thread column_of_0 col_0 = _S128;
    int half_0 = (&col_0)->rows_3;
    int rows_4 = int(2) * (&col_0)->rows_3;
    int cols_3 = int(2) * (&col_0)->stride_1;
    int _S129 = min(int(64), (&col_0)->stride_1 - left_3);
    uint _S130 = (kernelContext_9->tiles_0+tile_2)->depthStart_0[int(1)] + c_5 * uint(rows_4) * uint(cols_3) + uint(int(2) * left_3);
    int pairs_0 = _S129 + int(4);
    int _S131 = int(i_6);
    int r_6;
    if(_S131 >= pairs_0)
    {
        r_6 = int(1);
    }
    else
    {
        r_6 = int(0);
    }
    int q_1 = _S131 - r_6 * pairs_0 - int(2);
    int _S132 = int(2) * (left_3 + q_1);
    int _S133 = mirrored_0(_S132, cols_3) / int(2) - left_3 + int(2);
    int _S134 = mirrored_0(_S132 + int(1), cols_3) / int(2) - left_3 + int(2);
    int tau_2 = (kernelContext_9->tiles_0+tile_2)->limits_0[int(15)];
    float _S135 = float((kernelContext_9->tiles_0+tile_2)->limits_0[int(15)]);
    uint _S136 = min(c_5, 2U) * 8U;
    thread array<int, int(7)> limits_2;
    limits_2[0U] = (kernelContext_9->tiles_0+tile_2)->limits_0[8U];
    limits_2[1U] = (kernelContext_9->tiles_0+tile_2)->limits_0[9U];
    limits_2[2U] = (kernelContext_9->tiles_0+tile_2)->limits_0[10U];
    limits_2[3U] = (kernelContext_9->tiles_0+tile_2)->limits_0[11U];
    limits_2[4U] = (kernelContext_9->tiles_0+tile_2)->limits_0[12U];
    limits_2[5U] = (kernelContext_9->tiles_0+tile_2)->limits_0[13U];
    limits_2[6U] = (kernelContext_9->tiles_0+tile_2)->limits_0[14U];
    int _S137 = _S131 + int(4);
    thread five_rows_0 gradients_0 = five_rows_x24init_0();
    int s_0 = int(-2);
    int before_0 = int(0);
    int now_0 = int(0);
    int next_0 = int(0);
    for(;;)
    {
        if(s_0 < (half_0 + int(2)))
        {
        }
        else
        {
            break;
        }
        if(s_0 < half_0)
        {
            bool _S138 = s_0 < int(0);
            int p_1;
            if(_S138)
            {
                p_1 = int(-1) - s_0;
            }
            else
            {
                p_1 = s_0;
            }
            column_of_move_0(&col_0, p_1, s_0 <= int(0), kernelContext_9);
            thread column_of_0 _S139 = col_0;
            column_of_give_0(&_S139, kernelContext_9);
            threadgroup_barrier(mem_flags::mem_threadgroup);
            if(i_6 < uint(int(2) * pairs_0))
            {
                int2 _S140 = pair_at_0(r_6, _S133, kernelContext_9);
                thread int2 o_0 = _S140;
                if(_S134 != _S133)
                {
                    int2 _S141 = pair_at_0(r_6, _S134, kernelContext_9);
                    o_0.y = _S141.y;
                }
                int _S142;
                if(_S138)
                {
                    _S142 = - (int(2) * p_1 + r_6);
                }
                else
                {
                    _S142 = int(2) * p_1 + r_6;
                }
                int first_1 = int(2) * q_1 + int(4);
                (*kernelContext_9->smooth_0)[_S142 & int(7)][first_1] = float((o_0.x + int(2)) >> 2U);
                int _S143 = first_1 + int(1);
                (*kernelContext_9->smooth_0)[_S142 & int(7)][_S143] = float((o_0.y + int(2)) >> 2U);
                (*kernelContext_9->fresh_0)[r_6][first_1] = o_0.x;
                (*kernelContext_9->fresh_0)[r_6][_S143] = o_0.y;
            }
        }
        else
        {
            threadgroup_barrier(mem_flags::mem_threadgroup);
            if(i_6 < 136U)
            {
                int y_4 = int(2) * s_0;
                int _S144 = int(2) * (rows_4 - int(1)) - y_4;
                (*kernelContext_9->smooth_0)[y_4 & int(7)][i_6] = (*kernelContext_9->smooth_0)[_S144 & int(7)][i_6];
                (*kernelContext_9->smooth_0)[(y_4 + int(1)) & int(7)][i_6] = (*kernelContext_9->smooth_0)[(_S144 - int(1)) & int(7)][i_6];
            }
        }
        threadgroup_barrier(mem_flags::mem_threadgroup);
        if(s_0 < int(-1))
        {
            s_0 = s_0 + int(1);
            continue;
        }
        int _S145 = int(2) * _S129;
        if(i_6 < uint(_S145 + int(4)))
        {
            int g_0 = _S131 + int(2);
            int4 at_2 = (int4((int(2) * s_0))  + int4(int(-2), int(-1), int(0), int(1))) & (int4(int(7)) );
            float a_28 = (*kernelContext_9->smooth_0)[at_2.y][g_0];
            float b_27 = (*kernelContext_9->smooth_0)[at_2.z][g_0];
            int _S146 = g_0 - int(1);
            int _S147 = g_0 + int(1);
            (*kernelContext_9->steep_0)[int(0)][g_0] = gradient_0((*kernelContext_9->smooth_0)[at_2.y][_S146], (*kernelContext_9->smooth_0)[at_2.y][_S147], (*kernelContext_9->smooth_0)[at_2.y][g_0]) + gradient_0((*kernelContext_9->smooth_0)[at_2.x][g_0], (*kernelContext_9->smooth_0)[at_2.z][g_0], (*kernelContext_9->smooth_0)[at_2.y][g_0]);
            (*kernelContext_9->steep_0)[int(1)][g_0] = gradient_0((*kernelContext_9->smooth_0)[at_2.z][_S146], (*kernelContext_9->smooth_0)[at_2.z][_S147], b_27) + gradient_0(a_28, (*kernelContext_9->smooth_0)[at_2.w][g_0], b_27);
        }
        threadgroup_barrier(mem_flags::mem_threadgroup);
        if(i_6 >= uint(_S145))
        {
            s_0 = s_0 + int(1);
            continue;
        }
        for(;;)
        {
            for(;;)
            {
                for(;;)
                {
                    int _S148 = int(2) * s_0 - int(3);
                    _S126 = _S148;
                    if(_S148 < int(-4))
                    {
                        break;
                    }
                    five_rows_add_0(&gradients_0, (*kernelContext_9->steep_0)[int(0)][_S137 - int(2)] + (*kernelContext_9->steep_0)[int(0)][_S137 - int(1)] + (*kernelContext_9->steep_0)[int(0)][_S137] + (*kernelContext_9->steep_0)[int(0)][_S137 + int(1)] + (*kernelContext_9->steep_0)[int(0)][_S137 + int(2)]);
                    if(_S148 < int(0))
                    {
                        _S127 = true;
                    }
                    else
                    {
                        _S127 = _S148 >= rows_4;
                    }
                    if(_S127)
                    {
                        break;
                    }
                    thread array<int, int(7)> _S149 = limits_2;
                    uint _S150 = activity_of_0((&gradients_0)->sum_1, &_S149);
                    int _S151 = smooth_change_0((_S136 + _S150) * 6U, _S148, _S137, tau_2, _S135, kernelContext_9);
                    int device* _S152 = kernelContext_9->samples_0+(_S130 + uint(_S148 * cols_3) + i_6);
                    *_S152 = before_0 + _S151;
                    break;
                }
                break;
            }
            for(;;)
            {
                for(;;)
                {
                    int y_5 = _S126 + int(1);
                    if(y_5 < int(-4))
                    {
                        break;
                    }
                    five_rows_add_0(&gradients_0, (*kernelContext_9->steep_0)[int(1)][_S137 - int(2)] + (*kernelContext_9->steep_0)[int(1)][_S137 - int(1)] + (*kernelContext_9->steep_0)[int(1)][_S137] + (*kernelContext_9->steep_0)[int(1)][_S137 + int(1)] + (*kernelContext_9->steep_0)[int(1)][_S137 + int(2)]);
                    if(y_5 < int(0))
                    {
                        _S127 = true;
                    }
                    else
                    {
                        _S127 = y_5 >= rows_4;
                    }
                    if(_S127)
                    {
                        break;
                    }
                    thread array<int, int(7)> _S153 = limits_2;
                    uint _S154 = activity_of_0((&gradients_0)->sum_1, &_S153);
                    int _S155 = smooth_change_0((_S136 + _S154) * 6U, y_5, _S137, tau_2, _S135, kernelContext_9);
                    int device* _S156 = kernelContext_9->samples_0+(_S130 + uint(y_5 * cols_3) + i_6);
                    *_S156 = now_0 + _S155;
                    break;
                }
                break;
            }
            break;
        }
        int _S157 = (*kernelContext_9->fresh_0)[int(0)][_S137];
        int _S158 = (*kernelContext_9->fresh_0)[int(1)][_S137];
        before_0 = next_0;
        now_0 = _S157;
        next_0 = _S158;
        s_0 = s_0 + int(1);
    }
    return;
}

int smooth_change_1(uint table_1, int y_6, int x_3, int tau_3, float limit_1, KernelContext_0 thread* kernelContext_10)
{
    float4 _S159 = float4((&(kernelContext_10->tables_0+int(0))->filterTaps_0)->data_0[table_1]) ;
    float4 _S160 = float4((&(kernelContext_10->tables_0+int(0))->filterTaps_0)->data_0[table_1 + 1U]) ;
    float4 _S161 = float4((&(kernelContext_10->tables_0+int(0))->filterTaps_0)->data_0[table_1 + 2U]) ;
    float4 _S162 = float4((&(kernelContext_10->tables_0+int(0))->filterTaps_0)->data_0[table_1 + 3U]) ;
    float4 _S163 = float4((&(kernelContext_10->tables_0+int(0))->filterTaps_0)->data_0[table_1 + 4U]) ;
    float4 _S164 = float4((&(kernelContext_10->tables_0+int(0))->filterTaps_0)->data_0[table_1 + 5U]) ;
    thread array<int, int(7)> at_3;
    int _S165 = (y_6 - int(3)) & int(7);
    at_3[int(0)] = _S165;
    int _S166 = (y_6 + int(1) - int(3)) & int(7);
    at_3[int(1)] = _S166;
    int _S167 = (y_6 + int(2) - int(3)) & int(7);
    at_3[int(2)] = _S167;
    int _S168 = (y_6 + int(3) - int(3)) & int(7);
    at_3[int(3)] = _S168;
    int _S169 = (y_6 + int(4) - int(3)) & int(7);
    at_3[int(4)] = _S169;
    int _S170 = (y_6 + int(5) - int(3)) & int(7);
    at_3[int(5)] = _S170;
    int _S171 = (y_6 + int(6) - int(3)) & int(7);
    at_3[int(6)] = _S171;
    int _S172 = x_3 + int(1);
    float a_29 = (*kernelContext_10->smooth_0)[_S168][_S172] - (*kernelContext_10->smooth_0)[_S168][x_3];
    int _S173 = x_3 + int(-1);
    float b_28 = (*kernelContext_10->smooth_0)[_S168][_S173] - (*kernelContext_10->smooth_0)[_S168][x_3];
    float _S174 = - limit_1;
    int _S175 = x_3 + int(2);
    float a_30 = (*kernelContext_10->smooth_0)[_S168][_S175] - (*kernelContext_10->smooth_0)[_S168][x_3];
    int _S176 = x_3 + int(-2);
    float b_29 = (*kernelContext_10->smooth_0)[_S168][_S176] - (*kernelContext_10->smooth_0)[_S168][x_3];
    float a_31 = (*kernelContext_10->smooth_0)[_S168][x_3 + int(3)] - (*kernelContext_10->smooth_0)[_S168][x_3];
    float b_30 = (*kernelContext_10->smooth_0)[_S168][x_3 + int(-3)] - (*kernelContext_10->smooth_0)[_S168][x_3];
    float a_32 = (*kernelContext_10->smooth_0)[_S169][x_3] - (*kernelContext_10->smooth_0)[_S168][x_3];
    float b_31 = (*kernelContext_10->smooth_0)[_S167][x_3] - (*kernelContext_10->smooth_0)[_S168][x_3];
    float a_33 = (*kernelContext_10->smooth_0)[_S170][x_3] - (*kernelContext_10->smooth_0)[_S168][x_3];
    float b_32 = (*kernelContext_10->smooth_0)[_S166][x_3] - (*kernelContext_10->smooth_0)[_S168][x_3];
    float a_34 = (*kernelContext_10->smooth_0)[_S171][x_3] - (*kernelContext_10->smooth_0)[_S168][x_3];
    float b_33 = (*kernelContext_10->smooth_0)[_S165][x_3] - (*kernelContext_10->smooth_0)[_S168][x_3];
    float a_35 = (*kernelContext_10->smooth_0)[_S169][_S172] - (*kernelContext_10->smooth_0)[_S168][x_3];
    float b_34 = (*kernelContext_10->smooth_0)[_S167][_S173] - (*kernelContext_10->smooth_0)[_S168][x_3];
    float a_36 = (*kernelContext_10->smooth_0)[_S169][_S173] - (*kernelContext_10->smooth_0)[_S168][x_3];
    float b_35 = (*kernelContext_10->smooth_0)[_S167][_S172] - (*kernelContext_10->smooth_0)[_S168][x_3];
    float a_37 = (*kernelContext_10->smooth_0)[_S169][_S175] - (*kernelContext_10->smooth_0)[_S168][x_3];
    float b_36 = (*kernelContext_10->smooth_0)[_S167][_S176] - (*kernelContext_10->smooth_0)[_S168][x_3];
    float a_38 = (*kernelContext_10->smooth_0)[_S169][_S176] - (*kernelContext_10->smooth_0)[_S168][x_3];
    float b_37 = (*kernelContext_10->smooth_0)[_S167][_S175] - (*kernelContext_10->smooth_0)[_S168][x_3];
    float a_39 = (*kernelContext_10->smooth_0)[_S170][_S172] - (*kernelContext_10->smooth_0)[_S168][x_3];
    float b_38 = (*kernelContext_10->smooth_0)[_S166][_S173] - (*kernelContext_10->smooth_0)[_S168][x_3];
    float a_40 = (*kernelContext_10->smooth_0)[_S170][_S173] - (*kernelContext_10->smooth_0)[_S168][x_3];
    float b_39 = (*kernelContext_10->smooth_0)[_S166][_S172] - (*kernelContext_10->smooth_0)[_S168][x_3];
    float sum_4 = 64.0f + at4_0(_S159, int(0)) * (a_29 + b_28) + at4_0(_S162, int(0)) * (clamp(a_29, _S174, limit_1) + clamp(b_28, _S174, limit_1)) + at4_0(_S159, int(1)) * (a_30 + b_29) + at4_0(_S162, int(1)) * (clamp(a_30, _S174, limit_1) + clamp(b_29, _S174, limit_1)) + at4_0(_S159, int(2)) * (a_31 + b_30) + at4_0(_S162, int(2)) * (clamp(a_31, _S174, limit_1) + clamp(b_30, _S174, limit_1)) + at4_0(_S159, int(3)) * (a_32 + b_31) + at4_0(_S162, int(3)) * (clamp(a_32, _S174, limit_1) + clamp(b_31, _S174, limit_1)) + at4_0(_S160, int(0)) * (a_33 + b_32) + at4_0(_S163, int(0)) * (clamp(a_33, _S174, limit_1) + clamp(b_32, _S174, limit_1)) + at4_0(_S160, int(1)) * (a_34 + b_33) + at4_0(_S163, int(1)) * (clamp(a_34, _S174, limit_1) + clamp(b_33, _S174, limit_1)) + at4_0(_S160, int(2)) * (a_35 + b_34) + at4_0(_S163, int(2)) * (clamp(a_35, _S174, limit_1) + clamp(b_34, _S174, limit_1)) + at4_0(_S160, int(3)) * (a_36 + b_35) + at4_0(_S163, int(3)) * (clamp(a_36, _S174, limit_1) + clamp(b_35, _S174, limit_1)) + at4_0(_S161, int(0)) * (a_37 + b_36) + at4_0(_S164, int(0)) * (clamp(a_37, _S174, limit_1) + clamp(b_36, _S174, limit_1)) + at4_0(_S161, int(1)) * (a_38 + b_37) + at4_0(_S164, int(1)) * (clamp(a_38, _S174, limit_1) + clamp(b_37, _S174, limit_1)) + at4_0(_S161, int(2)) * (a_39 + b_38) + at4_0(_S164, int(2)) * (clamp(a_39, _S174, limit_1) + clamp(b_38, _S174, limit_1)) + at4_0(_S161, int(3)) * (a_40 + b_39) + at4_0(_S164, int(3)) * (clamp(a_40, _S174, limit_1) + clamp(b_39, _S174, limit_1));
    if((max(max(max(max(max(max(max(max(max(max(max(max(0.0f, abs(a_29) + abs(b_28)), abs(a_30) + abs(b_29)), abs(a_31) + abs(b_30)), abs(a_32) + abs(b_31)), abs(a_33) + abs(b_32)), abs(a_34) + abs(b_33)), abs(a_35) + abs(b_34)), abs(a_36) + abs(b_35)), abs(a_37) + abs(b_36)), abs(a_38) + abs(b_37)), abs(a_39) + abs(b_38)), abs(a_40) + abs(b_39))) > 10800.0f)
    {
        int _S177 = far_sum_0(table_1, y_6, x_3, tau_3, kernelContext_10);
        return (_S177 + int(64)) >> 7U;
    }
    return int(floor(sum_4 * 0.0078125f));
}

void wave_up_smooth_1(uint i_7, uint tile_3, uint c_6, int left_4, KernelContext_0 thread* kernelContext_11)
{
    int _S178;
    bool _S179;
    column_of_0 _S180 = column_of_x24init_0(i_7, tile_3, c_6, 2U, left_4, kernelContext_11);
    thread column_of_0 col_1 = _S180;
    int half_1 = (&col_1)->rows_3;
    int rows_5 = int(2) * (&col_1)->rows_3;
    int cols_4 = int(2) * (&col_1)->stride_1;
    int _S181 = min(int(64), (&col_1)->stride_1 - left_4);
    uint _S182 = (kernelContext_11->tiles_0+tile_3)->depthStart_0[int(2)] + c_6 * uint(rows_5) * uint(cols_4) + uint(int(2) * left_4);
    int pairs_1 = _S181 + int(4);
    int _S183 = int(i_7);
    int r_7;
    if(_S183 >= pairs_1)
    {
        r_7 = int(1);
    }
    else
    {
        r_7 = int(0);
    }
    int q_2 = _S183 - r_7 * pairs_1 - int(2);
    int _S184 = int(2) * (left_4 + q_2);
    int _S185 = mirrored_0(_S184, cols_4) / int(2) - left_4 + int(2);
    int _S186 = mirrored_0(_S184 + int(1), cols_4) / int(2) - left_4 + int(2);
    int tau_4 = (kernelContext_11->tiles_0+tile_3)->limits_0[int(23)];
    float _S187 = float((kernelContext_11->tiles_0+tile_3)->limits_0[int(23)]);
    uint _S188 = (3U + min(c_6, 2U)) * 8U;
    thread array<int, int(7)> limits_3;
    limits_3[0U] = (kernelContext_11->tiles_0+tile_3)->limits_0[16U];
    limits_3[1U] = (kernelContext_11->tiles_0+tile_3)->limits_0[17U];
    limits_3[2U] = (kernelContext_11->tiles_0+tile_3)->limits_0[18U];
    limits_3[3U] = (kernelContext_11->tiles_0+tile_3)->limits_0[19U];
    limits_3[4U] = (kernelContext_11->tiles_0+tile_3)->limits_0[20U];
    limits_3[5U] = (kernelContext_11->tiles_0+tile_3)->limits_0[21U];
    limits_3[6U] = (kernelContext_11->tiles_0+tile_3)->limits_0[22U];
    int _S189 = _S183 + int(4);
    thread five_rows_0 gradients_1 = five_rows_x24init_0();
    int s_1 = int(-2);
    int before_1 = int(0);
    int now_1 = int(0);
    int next_1 = int(0);
    for(;;)
    {
        if(s_1 < (half_1 + int(2)))
        {
        }
        else
        {
            break;
        }
        if(s_1 < half_1)
        {
            bool _S190 = s_1 < int(0);
            int p_2;
            if(_S190)
            {
                p_2 = int(-1) - s_1;
            }
            else
            {
                p_2 = s_1;
            }
            column_of_move_0(&col_1, p_2, s_1 <= int(0), kernelContext_11);
            thread column_of_0 _S191 = col_1;
            column_of_give_0(&_S191, kernelContext_11);
            threadgroup_barrier(mem_flags::mem_threadgroup);
            if(i_7 < uint(int(2) * pairs_1))
            {
                int2 _S192 = pair_at_0(r_7, _S185, kernelContext_11);
                thread int2 o_1 = _S192;
                if(_S186 != _S185)
                {
                    int2 _S193 = pair_at_0(r_7, _S186, kernelContext_11);
                    o_1.y = _S193.y;
                }
                int _S194;
                if(_S190)
                {
                    _S194 = - (int(2) * p_2 + r_7);
                }
                else
                {
                    _S194 = int(2) * p_2 + r_7;
                }
                int first_2 = int(2) * q_2 + int(4);
                (*kernelContext_11->smooth_0)[_S194 & int(7)][first_2] = float((o_1.x + int(1)) >> 1U);
                int _S195 = first_2 + int(1);
                (*kernelContext_11->smooth_0)[_S194 & int(7)][_S195] = float((o_1.y + int(1)) >> 1U);
                (*kernelContext_11->fresh_0)[r_7][first_2] = o_1.x;
                (*kernelContext_11->fresh_0)[r_7][_S195] = o_1.y;
            }
        }
        else
        {
            threadgroup_barrier(mem_flags::mem_threadgroup);
            if(i_7 < 136U)
            {
                int y_7 = int(2) * s_1;
                int _S196 = int(2) * (rows_5 - int(1)) - y_7;
                (*kernelContext_11->smooth_0)[y_7 & int(7)][i_7] = (*kernelContext_11->smooth_0)[_S196 & int(7)][i_7];
                (*kernelContext_11->smooth_0)[(y_7 + int(1)) & int(7)][i_7] = (*kernelContext_11->smooth_0)[(_S196 - int(1)) & int(7)][i_7];
            }
        }
        threadgroup_barrier(mem_flags::mem_threadgroup);
        if(s_1 < int(-1))
        {
            s_1 = s_1 + int(1);
            continue;
        }
        int _S197 = int(2) * _S181;
        if(i_7 < uint(_S197 + int(4)))
        {
            int g_1 = _S183 + int(2);
            int4 at_4 = (int4((int(2) * s_1))  + int4(int(-2), int(-1), int(0), int(1))) & (int4(int(7)) );
            float a_41 = (*kernelContext_11->smooth_0)[at_4.y][g_1];
            float b_40 = (*kernelContext_11->smooth_0)[at_4.z][g_1];
            int _S198 = g_1 - int(1);
            int _S199 = g_1 + int(1);
            (*kernelContext_11->steep_0)[int(0)][g_1] = gradient_0((*kernelContext_11->smooth_0)[at_4.y][_S198], (*kernelContext_11->smooth_0)[at_4.y][_S199], (*kernelContext_11->smooth_0)[at_4.y][g_1]) + gradient_0((*kernelContext_11->smooth_0)[at_4.x][g_1], (*kernelContext_11->smooth_0)[at_4.z][g_1], (*kernelContext_11->smooth_0)[at_4.y][g_1]);
            (*kernelContext_11->steep_0)[int(1)][g_1] = gradient_0((*kernelContext_11->smooth_0)[at_4.z][_S198], (*kernelContext_11->smooth_0)[at_4.z][_S199], b_40) + gradient_0(a_41, (*kernelContext_11->smooth_0)[at_4.w][g_1], b_40);
        }
        threadgroup_barrier(mem_flags::mem_threadgroup);
        if(i_7 >= uint(_S197))
        {
            s_1 = s_1 + int(1);
            continue;
        }
        for(;;)
        {
            for(;;)
            {
                for(;;)
                {
                    int _S200 = int(2) * s_1 - int(3);
                    _S178 = _S200;
                    if(_S200 < int(-4))
                    {
                        break;
                    }
                    five_rows_add_0(&gradients_1, (*kernelContext_11->steep_0)[int(0)][_S189 - int(2)] + (*kernelContext_11->steep_0)[int(0)][_S189 - int(1)] + (*kernelContext_11->steep_0)[int(0)][_S189] + (*kernelContext_11->steep_0)[int(0)][_S189 + int(1)] + (*kernelContext_11->steep_0)[int(0)][_S189 + int(2)]);
                    if(_S200 < int(0))
                    {
                        _S179 = true;
                    }
                    else
                    {
                        _S179 = _S200 >= rows_5;
                    }
                    if(_S179)
                    {
                        break;
                    }
                    thread array<int, int(7)> _S201 = limits_3;
                    uint _S202 = activity_of_0((&gradients_1)->sum_1, &_S201);
                    int _S203 = smooth_change_1((_S188 + _S202) * 6U, _S200, _S189, tau_4, _S187, kernelContext_11);
                    int device* _S204 = kernelContext_11->samples_0+(_S182 + uint(_S200 * cols_4) + i_7);
                    *_S204 = before_1 + _S203;
                    break;
                }
                break;
            }
            for(;;)
            {
                for(;;)
                {
                    int y_8 = _S178 + int(1);
                    if(y_8 < int(-4))
                    {
                        break;
                    }
                    five_rows_add_0(&gradients_1, (*kernelContext_11->steep_0)[int(1)][_S189 - int(2)] + (*kernelContext_11->steep_0)[int(1)][_S189 - int(1)] + (*kernelContext_11->steep_0)[int(1)][_S189] + (*kernelContext_11->steep_0)[int(1)][_S189 + int(1)] + (*kernelContext_11->steep_0)[int(1)][_S189 + int(2)]);
                    if(y_8 < int(0))
                    {
                        _S179 = true;
                    }
                    else
                    {
                        _S179 = y_8 >= rows_5;
                    }
                    if(_S179)
                    {
                        break;
                    }
                    thread array<int, int(7)> _S205 = limits_3;
                    uint _S206 = activity_of_0((&gradients_1)->sum_1, &_S205);
                    int _S207 = smooth_change_1((_S188 + _S206) * 6U, y_8, _S189, tau_4, _S187, kernelContext_11);
                    int device* _S208 = kernelContext_11->samples_0+(_S182 + uint(y_8 * cols_4) + i_7);
                    *_S208 = now_1 + _S207;
                    break;
                }
                break;
            }
            break;
        }
        int _S209 = (*kernelContext_11->fresh_0)[int(0)][_S189];
        int _S210 = (*kernelContext_11->fresh_0)[int(1)][_S189];
        before_1 = next_1;
        now_1 = _S209;
        next_1 = _S210;
        s_1 = s_1 + int(1);
    }
    return;
}

int2 pair_of_1(const array<int, int(9)> thread* l_3, const array<int, int(5)> thread* h_2)
{
    long_sum_0 _S211 = long_sum_x24init_0(int(0), int(0));
    thread long_sum_0 sum_5 = _S211;
    thread long_sum_0 apart_1 = _S211;
    long_sum_add_0(&sum_5, int(56766), (*l_3)[int(4)]);
    long_sum_add_0(&sum_5, int(5029), (*l_3)[int(5)] + (*l_3)[int(3)]);
    long_sum_add_0(&sum_5, int(310), (*l_3)[int(6)] + (*l_3)[int(2)]);
    long_sum_add_0(&sum_5, int(-1089), (*l_3)[int(7)] + (*l_3)[int(1)]);
    long_sum_add_0(&sum_5, int(135), (*l_3)[int(8)] + (*l_3)[int(0)]);
    long_sum_add_0(&sum_5, int(-9540), (*h_2)[int(3)] - (*h_2)[int(1)]);
    long_sum_add_0(&sum_5, int(1931), (*h_2)[int(4)] - (*h_2)[int(0)]);
    long_sum_add_0(&apart_1, int(-11985), (*l_3)[int(5)] - (*l_3)[int(3)]);
    long_sum_add_0(&apart_1, int(2470), (*l_3)[int(6)] - (*l_3)[int(2)]);
    long_sum_add_0(&apart_1, int(-663), (*l_3)[int(7)] - (*l_3)[int(1)]);
    long_sum_add_0(&apart_1, int(131), (*l_3)[int(8)] - (*l_3)[int(0)]);
    long_sum_add_0(&apart_1, int(49020), (*h_2)[int(2)]);
    long_sum_add_0(&apart_1, int(-3608), (*h_2)[int(3)] + (*h_2)[int(1)]);
    long_sum_add_0(&apart_1, int(1877), (*h_2)[int(4)] + (*h_2)[int(0)]);
    thread long_sum_0 _S212 = sum_5;
    thread long_sum_0 _S213 = apart_1;
    int2 _S214 = both_0(&_S212, &_S213);
    return _S214;
}

int2 pair_at_1(int r_8, int q_3, KernelContext_0 thread* kernelContext_12)
{
    thread array<int, int(9)> l_4;
    l_4[int(0)] = (*kernelContext_12->row_low_0)[r_8][q_3];
    int _S215 = q_3 + int(1);
    l_4[int(1)] = (*kernelContext_12->row_low_0)[r_8][_S215];
    int _S216 = q_3 + int(2);
    l_4[int(2)] = (*kernelContext_12->row_low_0)[r_8][_S216];
    int _S217 = q_3 + int(3);
    l_4[int(3)] = (*kernelContext_12->row_low_0)[r_8][_S217];
    int _S218 = q_3 + int(4);
    l_4[int(4)] = (*kernelContext_12->row_low_0)[r_8][_S218];
    l_4[int(5)] = (*kernelContext_12->row_low_0)[r_8][q_3 + int(5)];
    l_4[int(6)] = (*kernelContext_12->row_low_0)[r_8][q_3 + int(6)];
    l_4[int(7)] = (*kernelContext_12->row_low_0)[r_8][q_3 + int(7)];
    l_4[int(8)] = (*kernelContext_12->row_low_0)[r_8][q_3 + int(8)];
    thread array<int, int(5)> h_3;
    h_3[int(0)] = (*kernelContext_12->row_high_0)[r_8][q_3];
    h_3[int(1)] = (*kernelContext_12->row_high_0)[r_8][_S215];
    h_3[int(2)] = (*kernelContext_12->row_high_0)[r_8][_S216];
    h_3[int(3)] = (*kernelContext_12->row_high_0)[r_8][_S217];
    h_3[int(4)] = (*kernelContext_12->row_high_0)[r_8][_S218];
    thread array<int, int(9)> _S219 = l_4;
    thread array<int, int(5)> _S220 = h_3;
    int2 _S221 = pair_of_1(&_S219, &_S220);
    return _S221;
}

void column_of_give_1(const column_of_0 thread* this_8, KernelContext_0 thread* kernelContext_13)
{
    if(!this_8->on_0)
    {
        return;
    }
    int2 _S222 = pair_of_1(&this_8->l_0, &this_8->a_25);
    if(this_8->second_0)
    {
        int _S223 = this_8->j_0;
        bool _S224 = this_8->turned_0;
        int _S225;
        if(this_8->turned_0)
        {
            _S225 = - _S222.x;
        }
        else
        {
            _S225 = _S222.x;
        }
        (*kernelContext_13->row_high_0)[int(0)][this_8->j_0] = _S225;
        if(_S224)
        {
            _S225 = - _S222.y;
        }
        else
        {
            _S225 = _S222.y;
        }
        (*kernelContext_13->row_high_0)[int(1)][_S223] = _S225;
    }
    else
    {
        int _S226 = this_8->j_0;
        (*kernelContext_13->row_low_0)[int(0)][this_8->j_0] = _S222.x;
        (*kernelContext_13->row_low_0)[int(1)][_S226] = _S222.y;
    }
    return;
}

int column_of_high_at_1(const column_of_0 thread* this_9, int y_9, KernelContext_0 thread* kernelContext_14)
{
    thread bool odd_4 = false;
    bool _S227;
    if(y_9 < int(0))
    {
        _S227 = true;
    }
    else
    {
        _S227 = y_9 >= (this_9->rows_3);
    }
    int v_5;
    if(_S227)
    {
        int _S228 = mirror_0(y_9, this_9->rows_3, &odd_4);
        v_5 = _S228;
    }
    else
    {
        v_5 = y_9;
    }
    if(this_9->on_0)
    {
        int _S229 = own_memory_load_0(this_9->high_0 + uint(v_5 * this_9->stride_1), kernelContext_14);
        v_5 = _S229;
    }
    else
    {
        v_5 = int(0);
    }
    if(odd_4)
    {
        v_5 = - v_5;
    }
    return v_5;
}

int column_of_low_at_1(const column_of_0 thread* this_10, int y_10, KernelContext_0 thread* kernelContext_15)
{
    int _S230 = this_10->rows_3;
    bool _S231;
    if(y_10 < (this_10->rows_3))
    {
        _S231 = y_10 >= int(0);
    }
    else
    {
        _S231 = false;
    }
    int row_3;
    if(_S231)
    {
        row_3 = y_10;
    }
    else
    {
        int _S232 = mirror_2(y_10, _S230);
        row_3 = _S232;
    }
    if(this_10->on_0)
    {
        int _S233 = own_memory_load_0(this_10->low_1 + uint(row_3 * this_10->stride_1), kernelContext_15);
        row_3 = _S233;
    }
    else
    {
        row_3 = int(0);
    }
    return row_3;
}

void column_of_give_2(const column_of_0 thread* this_11, KernelContext_0 thread* kernelContext_16)
{
    if(!this_11->on_0)
    {
        return;
    }
    int2 _S234 = pair_of_0(&this_11->l_0, &this_11->a_25);
    if(this_11->second_0)
    {
        int _S235 = this_11->j_0;
        bool _S236 = this_11->turned_0;
        int _S237;
        if(this_11->turned_0)
        {
            _S237 = - _S234.x;
        }
        else
        {
            _S237 = _S234.x;
        }
        (*kernelContext_16->row_high_0)[int(0)][this_11->j_0] = _S237;
        if(_S236)
        {
            _S237 = - _S234.y;
        }
        else
        {
            _S237 = _S234.y;
        }
        (*kernelContext_16->row_high_0)[int(1)][_S235] = _S237;
    }
    else
    {
        int _S238 = this_11->j_0;
        (*kernelContext_16->row_low_0)[int(0)][this_11->j_0] = _S234.x;
        (*kernelContext_16->row_low_0)[int(1)][_S238] = _S234.y;
    }
    return;
}

void column_of_move_1(column_of_0 thread* this_12, int p_3, bool anywhere_1, KernelContext_0 thread* kernelContext_17)
{
    int _S239;
    if(anywhere_1)
    {
        int _S240 = p_3 - int(4);
        thread column_of_0 _S241 = *this_12;
        int _S242 = column_of_low_at_1(&_S241, _S240, kernelContext_17);
        _S239 = _S242;
    }
    else
    {
        _S239 = this_12->l_0[int(1)];
    }
    this_12->l_0[int(0)] = _S239;
    if(anywhere_1)
    {
        int _S243 = p_3 + int(1) - int(4);
        thread column_of_0 _S244 = *this_12;
        int _S245 = column_of_low_at_1(&_S244, _S243, kernelContext_17);
        _S239 = _S245;
    }
    else
    {
        _S239 = this_12->l_0[int(2)];
    }
    this_12->l_0[int(1)] = _S239;
    if(anywhere_1)
    {
        int _S246 = p_3 + int(2) - int(4);
        thread column_of_0 _S247 = *this_12;
        int _S248 = column_of_low_at_1(&_S247, _S246, kernelContext_17);
        _S239 = _S248;
    }
    else
    {
        _S239 = this_12->l_0[int(3)];
    }
    this_12->l_0[int(2)] = _S239;
    if(anywhere_1)
    {
        int _S249 = p_3 + int(3) - int(4);
        thread column_of_0 _S250 = *this_12;
        int _S251 = column_of_low_at_1(&_S250, _S249, kernelContext_17);
        _S239 = _S251;
    }
    else
    {
        _S239 = this_12->l_0[int(4)];
    }
    this_12->l_0[int(3)] = _S239;
    if(anywhere_1)
    {
        int _S252 = p_3 + int(4) - int(4);
        thread column_of_0 _S253 = *this_12;
        int _S254 = column_of_low_at_1(&_S253, _S252, kernelContext_17);
        _S239 = _S254;
    }
    else
    {
        _S239 = this_12->l_0[int(5)];
    }
    this_12->l_0[int(4)] = _S239;
    if(anywhere_1)
    {
        int _S255 = p_3 + int(5) - int(4);
        thread column_of_0 _S256 = *this_12;
        int _S257 = column_of_low_at_1(&_S256, _S255, kernelContext_17);
        _S239 = _S257;
    }
    else
    {
        _S239 = this_12->l_0[int(6)];
    }
    this_12->l_0[int(5)] = _S239;
    if(anywhere_1)
    {
        int _S258 = p_3 + int(6) - int(4);
        thread column_of_0 _S259 = *this_12;
        int _S260 = column_of_low_at_1(&_S259, _S258, kernelContext_17);
        _S239 = _S260;
    }
    else
    {
        _S239 = this_12->l_0[int(7)];
    }
    this_12->l_0[int(6)] = _S239;
    if(anywhere_1)
    {
        int _S261 = p_3 + int(7) - int(4);
        thread column_of_0 _S262 = *this_12;
        int _S263 = column_of_low_at_1(&_S262, _S261, kernelContext_17);
        _S239 = _S263;
    }
    else
    {
        _S239 = this_12->l_0[int(8)];
    }
    this_12->l_0[int(7)] = _S239;
    if(anywhere_1)
    {
        int _S264 = p_3 - int(2);
        thread column_of_0 _S265 = *this_12;
        int _S266 = column_of_high_at_1(&_S265, _S264, kernelContext_17);
        _S239 = _S266;
    }
    else
    {
        _S239 = this_12->a_25[int(1)];
    }
    this_12->a_25[int(0)] = _S239;
    if(anywhere_1)
    {
        int _S267 = p_3 + int(1) - int(2);
        thread column_of_0 _S268 = *this_12;
        int _S269 = column_of_high_at_1(&_S268, _S267, kernelContext_17);
        _S239 = _S269;
    }
    else
    {
        _S239 = this_12->a_25[int(2)];
    }
    this_12->a_25[int(1)] = _S239;
    if(anywhere_1)
    {
        int _S270 = p_3 + int(2) - int(2);
        thread column_of_0 _S271 = *this_12;
        int _S272 = column_of_high_at_1(&_S271, _S270, kernelContext_17);
        _S239 = _S272;
    }
    else
    {
        _S239 = this_12->a_25[int(3)];
    }
    this_12->a_25[int(2)] = _S239;
    if(anywhere_1)
    {
        int _S273 = p_3 + int(3) - int(2);
        thread column_of_0 _S274 = *this_12;
        int _S275 = column_of_high_at_1(&_S274, _S273, kernelContext_17);
        _S239 = _S275;
    }
    else
    {
        _S239 = this_12->a_25[int(4)];
    }
    this_12->a_25[int(3)] = _S239;
    int _S276 = p_3 + int(4);
    thread column_of_0 _S277 = *this_12;
    int _S278 = column_of_low_at_1(&_S277, _S276, kernelContext_17);
    this_12->l_0[int(8)] = _S278;
    int _S279 = p_3 + int(2);
    thread column_of_0 _S280 = *this_12;
    int _S281 = column_of_high_at_1(&_S280, _S279, kernelContext_17);
    this_12->a_25[int(4)] = _S281;
    return;
}

column_of_0 column_of_x24init_1(uint i_8, uint tile_4, uint c_7, uint depth_1, int left_5, KernelContext_0 thread* kernelContext_18)
{
    int components_3 = (kernelContext_18->tiles_0+tile_4)->components_1;
    thread column_of_0 _S282;
    uint _S283 = depth_1 + 1U;
    (&_S282)->rows_3 = ((kernelContext_18->tiles_0+tile_4)->paddedRows_0) >> _S283;
    (&_S282)->stride_1 = ((kernelContext_18->tiles_0+tile_4)->paddedCols_0) >> _S283;
    bool _S284 = i_8 >= 72U;
    (&_S282)->second_0 = _S284;
    int _S285;
    if(_S284)
    {
        _S285 = int(i_8) - int(72);
    }
    else
    {
        _S285 = int(i_8);
    }
    (&_S282)->j_0 = _S285;
    if((&_S282)->second_0)
    {
        _S285 = int(2);
    }
    else
    {
        _S285 = int(4);
    }
    (&_S282)->on_0 = ((&_S282)->j_0) < (min(int(64), (&_S282)->stride_1 - left_5) + int(2) * _S285);
    int column_1 = mirror_0(left_5 + (&_S282)->j_0 - _S285, (&_S282)->stride_1, &(&_S282)->turned_0);
    bool _S286;
    if((&_S282)->turned_0)
    {
        _S286 = (&_S282)->second_0;
    }
    else
    {
        _S286 = false;
    }
    (&_S282)->turned_0 = _S286;
    uint area_1 = uint((&_S282)->rows_3 * (&_S282)->stride_1);
    uint subbands_1 = (kernelContext_18->tiles_0+tile_4)->coefs_0 + uint(components_3) * area_1;
    uint _S287;
    if((&_S282)->second_0)
    {
        _S287 = subbands_1;
    }
    else
    {
        _S287 = (kernelContext_18->tiles_0+tile_4)->depthStart_0[_S283];
    }
    uint _S288 = uint(column_1);
    (&_S282)->low_1 = _S287 + c_7 * area_1 + _S288;
    if((&_S282)->second_0)
    {
        _S285 = int(2);
    }
    else
    {
        _S285 = int(1);
    }
    (&_S282)->high_0 = subbands_1 + (uint(_S285 * components_3) + c_7) * area_1 + _S288;
    return _S282;
}

int shared_memory_load_0(uint at_5, KernelContext_0 thread* kernelContext_19)
{
    return *(kernelContext_19->sharedSamples_0+at_5);
}

int column_of_high_at_2(const column_of_0 thread* this_13, int y_11, KernelContext_0 thread* kernelContext_20)
{
    thread bool odd_5 = false;
    bool _S289;
    if(y_11 < int(0))
    {
        _S289 = true;
    }
    else
    {
        _S289 = y_11 >= (this_13->rows_3);
    }
    int v_6;
    if(_S289)
    {
        int _S290 = mirror_0(y_11, this_13->rows_3, &odd_5);
        v_6 = _S290;
    }
    else
    {
        v_6 = y_11;
    }
    if(this_13->on_0)
    {
        int _S291 = shared_memory_load_0(this_13->high_0 + uint(v_6 * this_13->stride_1), kernelContext_20);
        v_6 = _S291;
    }
    else
    {
        v_6 = int(0);
    }
    if(odd_5)
    {
        v_6 = - v_6;
    }
    return v_6;
}

int column_of_low_at_2(const column_of_0 thread* this_14, int y_12, KernelContext_0 thread* kernelContext_21)
{
    int _S292 = this_14->rows_3;
    bool _S293;
    if(y_12 < (this_14->rows_3))
    {
        _S293 = y_12 >= int(0);
    }
    else
    {
        _S293 = false;
    }
    int row_4;
    if(_S293)
    {
        row_4 = y_12;
    }
    else
    {
        int _S294 = mirror_2(y_12, _S292);
        row_4 = _S294;
    }
    if(this_14->on_0)
    {
        int _S295 = shared_memory_load_0(this_14->low_1 + uint(row_4 * this_14->stride_1), kernelContext_21);
        row_4 = _S295;
    }
    else
    {
        row_4 = int(0);
    }
    return row_4;
}

void column_of_give_3(const column_of_0 thread* this_15, KernelContext_0 thread* kernelContext_22)
{
    if(!this_15->on_0)
    {
        return;
    }
    int2 _S296 = pair_of_0(&this_15->l_0, &this_15->a_25);
    if(this_15->second_0)
    {
        int _S297 = this_15->j_0;
        bool _S298 = this_15->turned_0;
        int _S299;
        if(this_15->turned_0)
        {
            _S299 = - _S296.x;
        }
        else
        {
            _S299 = _S296.x;
        }
        (*kernelContext_22->row_high_0)[int(0)][this_15->j_0] = _S299;
        if(_S298)
        {
            _S299 = - _S296.y;
        }
        else
        {
            _S299 = _S296.y;
        }
        (*kernelContext_22->row_high_0)[int(1)][_S297] = _S299;
    }
    else
    {
        int _S300 = this_15->j_0;
        (*kernelContext_22->row_low_0)[int(0)][this_15->j_0] = _S296.x;
        (*kernelContext_22->row_low_0)[int(1)][_S300] = _S296.y;
    }
    return;
}

void column_of_move_2(column_of_0 thread* this_16, int p_4, bool anywhere_2, KernelContext_0 thread* kernelContext_23)
{
    int _S301;
    if(anywhere_2)
    {
        int _S302 = p_4 - int(4);
        thread column_of_0 _S303 = *this_16;
        int _S304 = column_of_low_at_2(&_S303, _S302, kernelContext_23);
        _S301 = _S304;
    }
    else
    {
        _S301 = this_16->l_0[int(1)];
    }
    this_16->l_0[int(0)] = _S301;
    if(anywhere_2)
    {
        int _S305 = p_4 + int(1) - int(4);
        thread column_of_0 _S306 = *this_16;
        int _S307 = column_of_low_at_2(&_S306, _S305, kernelContext_23);
        _S301 = _S307;
    }
    else
    {
        _S301 = this_16->l_0[int(2)];
    }
    this_16->l_0[int(1)] = _S301;
    if(anywhere_2)
    {
        int _S308 = p_4 + int(2) - int(4);
        thread column_of_0 _S309 = *this_16;
        int _S310 = column_of_low_at_2(&_S309, _S308, kernelContext_23);
        _S301 = _S310;
    }
    else
    {
        _S301 = this_16->l_0[int(3)];
    }
    this_16->l_0[int(2)] = _S301;
    if(anywhere_2)
    {
        int _S311 = p_4 + int(3) - int(4);
        thread column_of_0 _S312 = *this_16;
        int _S313 = column_of_low_at_2(&_S312, _S311, kernelContext_23);
        _S301 = _S313;
    }
    else
    {
        _S301 = this_16->l_0[int(4)];
    }
    this_16->l_0[int(3)] = _S301;
    if(anywhere_2)
    {
        int _S314 = p_4 + int(4) - int(4);
        thread column_of_0 _S315 = *this_16;
        int _S316 = column_of_low_at_2(&_S315, _S314, kernelContext_23);
        _S301 = _S316;
    }
    else
    {
        _S301 = this_16->l_0[int(5)];
    }
    this_16->l_0[int(4)] = _S301;
    if(anywhere_2)
    {
        int _S317 = p_4 + int(5) - int(4);
        thread column_of_0 _S318 = *this_16;
        int _S319 = column_of_low_at_2(&_S318, _S317, kernelContext_23);
        _S301 = _S319;
    }
    else
    {
        _S301 = this_16->l_0[int(6)];
    }
    this_16->l_0[int(5)] = _S301;
    if(anywhere_2)
    {
        int _S320 = p_4 + int(6) - int(4);
        thread column_of_0 _S321 = *this_16;
        int _S322 = column_of_low_at_2(&_S321, _S320, kernelContext_23);
        _S301 = _S322;
    }
    else
    {
        _S301 = this_16->l_0[int(7)];
    }
    this_16->l_0[int(6)] = _S301;
    if(anywhere_2)
    {
        int _S323 = p_4 + int(7) - int(4);
        thread column_of_0 _S324 = *this_16;
        int _S325 = column_of_low_at_2(&_S324, _S323, kernelContext_23);
        _S301 = _S325;
    }
    else
    {
        _S301 = this_16->l_0[int(8)];
    }
    this_16->l_0[int(7)] = _S301;
    if(anywhere_2)
    {
        int _S326 = p_4 - int(2);
        thread column_of_0 _S327 = *this_16;
        int _S328 = column_of_high_at_2(&_S327, _S326, kernelContext_23);
        _S301 = _S328;
    }
    else
    {
        _S301 = this_16->a_25[int(1)];
    }
    this_16->a_25[int(0)] = _S301;
    if(anywhere_2)
    {
        int _S329 = p_4 + int(1) - int(2);
        thread column_of_0 _S330 = *this_16;
        int _S331 = column_of_high_at_2(&_S330, _S329, kernelContext_23);
        _S301 = _S331;
    }
    else
    {
        _S301 = this_16->a_25[int(2)];
    }
    this_16->a_25[int(1)] = _S301;
    if(anywhere_2)
    {
        int _S332 = p_4 + int(2) - int(2);
        thread column_of_0 _S333 = *this_16;
        int _S334 = column_of_high_at_2(&_S333, _S332, kernelContext_23);
        _S301 = _S334;
    }
    else
    {
        _S301 = this_16->a_25[int(3)];
    }
    this_16->a_25[int(2)] = _S301;
    if(anywhere_2)
    {
        int _S335 = p_4 + int(3) - int(2);
        thread column_of_0 _S336 = *this_16;
        int _S337 = column_of_high_at_2(&_S336, _S335, kernelContext_23);
        _S301 = _S337;
    }
    else
    {
        _S301 = this_16->a_25[int(4)];
    }
    this_16->a_25[int(3)] = _S301;
    int _S338 = p_4 + int(4);
    thread column_of_0 _S339 = *this_16;
    int _S340 = column_of_low_at_2(&_S339, _S338, kernelContext_23);
    this_16->l_0[int(8)] = _S340;
    int _S341 = p_4 + int(2);
    thread column_of_0 _S342 = *this_16;
    int _S343 = column_of_high_at_2(&_S342, _S341, kernelContext_23);
    this_16->a_25[int(4)] = _S343;
    return;
}

column_of_0 column_of_x24init_2(uint i_9, uint tile_5, uint c_8, uint depth_2, int left_6, KernelContext_0 thread* kernelContext_24)
{
    int components_4 = (kernelContext_24->tiles_0+tile_5)->components_1;
    thread column_of_0 _S344;
    uint _S345 = depth_2 + 1U;
    (&_S344)->rows_3 = ((kernelContext_24->tiles_0+tile_5)->paddedRows_0) >> _S345;
    (&_S344)->stride_1 = ((kernelContext_24->tiles_0+tile_5)->paddedCols_0) >> _S345;
    bool _S346 = i_9 >= 40U;
    (&_S344)->second_0 = _S346;
    int _S347;
    if(_S346)
    {
        _S347 = int(i_9) - int(40);
    }
    else
    {
        _S347 = int(i_9);
    }
    (&_S344)->j_0 = _S347;
    if((&_S344)->second_0)
    {
        _S347 = int(2);
    }
    else
    {
        _S347 = int(4);
    }
    (&_S344)->on_0 = ((&_S344)->j_0) < (min(int(32), (&_S344)->stride_1 - left_6) + int(2) * _S347);
    int column_2 = mirror_0(left_6 + (&_S344)->j_0 - _S347, (&_S344)->stride_1, &(&_S344)->turned_0);
    bool _S348;
    if((&_S344)->turned_0)
    {
        _S348 = (&_S344)->second_0;
    }
    else
    {
        _S348 = false;
    }
    (&_S344)->turned_0 = _S348;
    uint area_2 = uint((&_S344)->rows_3 * (&_S344)->stride_1);
    uint subbands_2 = (kernelContext_24->tiles_0+tile_5)->coefs_0 + uint(components_4) * area_2;
    uint _S349;
    if((&_S344)->second_0)
    {
        _S349 = subbands_2;
    }
    else
    {
        _S349 = (kernelContext_24->tiles_0+tile_5)->depthStart_0[_S345];
    }
    uint _S350 = uint(column_2);
    (&_S344)->low_1 = _S349 + c_8 * area_2 + _S350;
    if((&_S344)->second_0)
    {
        _S347 = int(2);
    }
    else
    {
        _S347 = int(1);
    }
    (&_S344)->high_0 = subbands_2 + (uint(_S347 * components_4) + c_8) * area_2 + _S350;
    return _S344;
}

int pick_0(int4 v_7, uint i_10)
{
    int _S351;
    if(i_10 == 0U)
    {
        _S351 = v_7.x;
    }
    else
    {
        if(i_10 == 1U)
        {
            _S351 = v_7.y;
        }
        else
        {
            if(i_10 == 2U)
            {
                _S351 = v_7.z;
            }
            else
            {
                _S351 = v_7.w;
            }
        }
    }
    return _S351;
}

void unmix_classes_0(array<int2, int(8)> thread* v_8, uint first_3, KernelContext_0 thread* kernelContext_25)
{
    int2 _S352 = int2(int(8192)) ;
    uint2 _S353 = uint2(14U) ;
    int2 _S354 = int2(pick_0(int4(*(kernelContext_25->matrices_0+first_3)) , 0U)) ;
    int2 _S355 = int2(int(16383)) ;
    int2 _S356 = int2(pick_0(int4(*(kernelContext_25->matrices_0+first_3)) , 1U)) ;
    int2 _S357 = int2(pick_0(int4(*(kernelContext_25->matrices_0+first_3)) , 2U)) ;
    int2 _S358 = int2(pick_0(int4(*(kernelContext_25->matrices_0+first_3)) , 3U)) ;
    uint _S359 = first_3 + 1U;
    int2 _S360 = int2(pick_0(int4(*(kernelContext_25->matrices_0+_S359)) , 0U)) ;
    int2 _S361 = int2(pick_0(int4(*(kernelContext_25->matrices_0+_S359)) , 1U)) ;
    int2 _S362 = int2(pick_0(int4(*(kernelContext_25->matrices_0+_S359)) , 2U)) ;
    int2 _S363 = int2(pick_0(int4(*(kernelContext_25->matrices_0+_S359)) , 3U)) ;
    thread array<int2, int(8)> mixed_0;
    mixed_0[0U] = _S354 * (((*v_8)[0U]) >> _S353) + _S356 * (((*v_8)[1U]) >> _S353) + _S357 * (((*v_8)[2U]) >> _S353) + _S358 * (((*v_8)[3U]) >> _S353) + _S360 * (((*v_8)[4U]) >> _S353) + _S361 * (((*v_8)[5U]) >> _S353) + _S362 * (((*v_8)[6U]) >> _S353) + _S363 * (((*v_8)[7U]) >> _S353) + ((_S352 + _S354 * (((*v_8)[0U]) & _S355) + _S356 * (((*v_8)[1U]) & _S355) + _S357 * (((*v_8)[2U]) & _S355) + _S358 * (((*v_8)[3U]) & _S355) + _S360 * (((*v_8)[4U]) & _S355) + _S361 * (((*v_8)[5U]) & _S355) + _S362 * (((*v_8)[6U]) & _S355) + _S363 * (((*v_8)[7U]) & _S355)) >> _S353);
    uint _S364 = first_3 + 2U;
    int2 _S365 = int2(pick_0(int4(*(kernelContext_25->matrices_0+_S364)) , 0U)) ;
    int2 _S366 = int2(pick_0(int4(*(kernelContext_25->matrices_0+_S364)) , 1U)) ;
    int2 _S367 = int2(pick_0(int4(*(kernelContext_25->matrices_0+_S364)) , 2U)) ;
    int2 _S368 = int2(pick_0(int4(*(kernelContext_25->matrices_0+_S364)) , 3U)) ;
    uint _S369 = _S364 + 1U;
    int2 _S370 = int2(pick_0(int4(*(kernelContext_25->matrices_0+_S369)) , 0U)) ;
    int2 _S371 = int2(pick_0(int4(*(kernelContext_25->matrices_0+_S369)) , 1U)) ;
    int2 _S372 = int2(pick_0(int4(*(kernelContext_25->matrices_0+_S369)) , 2U)) ;
    int2 _S373 = int2(pick_0(int4(*(kernelContext_25->matrices_0+_S369)) , 3U)) ;
    mixed_0[1U] = _S365 * (((*v_8)[0U]) >> _S353) + _S366 * (((*v_8)[1U]) >> _S353) + _S367 * (((*v_8)[2U]) >> _S353) + _S368 * (((*v_8)[3U]) >> _S353) + _S370 * (((*v_8)[4U]) >> _S353) + _S371 * (((*v_8)[5U]) >> _S353) + _S372 * (((*v_8)[6U]) >> _S353) + _S373 * (((*v_8)[7U]) >> _S353) + ((_S352 + _S365 * (((*v_8)[0U]) & _S355) + _S366 * (((*v_8)[1U]) & _S355) + _S367 * (((*v_8)[2U]) & _S355) + _S368 * (((*v_8)[3U]) & _S355) + _S370 * (((*v_8)[4U]) & _S355) + _S371 * (((*v_8)[5U]) & _S355) + _S372 * (((*v_8)[6U]) & _S355) + _S373 * (((*v_8)[7U]) & _S355)) >> _S353);
    uint _S374 = first_3 + 4U;
    int2 _S375 = int2(pick_0(int4(*(kernelContext_25->matrices_0+_S374)) , 0U)) ;
    int2 _S376 = int2(pick_0(int4(*(kernelContext_25->matrices_0+_S374)) , 1U)) ;
    int2 _S377 = int2(pick_0(int4(*(kernelContext_25->matrices_0+_S374)) , 2U)) ;
    int2 _S378 = int2(pick_0(int4(*(kernelContext_25->matrices_0+_S374)) , 3U)) ;
    uint _S379 = _S374 + 1U;
    int2 _S380 = int2(pick_0(int4(*(kernelContext_25->matrices_0+_S379)) , 0U)) ;
    int2 _S381 = int2(pick_0(int4(*(kernelContext_25->matrices_0+_S379)) , 1U)) ;
    int2 _S382 = int2(pick_0(int4(*(kernelContext_25->matrices_0+_S379)) , 2U)) ;
    int2 _S383 = int2(pick_0(int4(*(kernelContext_25->matrices_0+_S379)) , 3U)) ;
    mixed_0[2U] = _S375 * (((*v_8)[0U]) >> _S353) + _S376 * (((*v_8)[1U]) >> _S353) + _S377 * (((*v_8)[2U]) >> _S353) + _S378 * (((*v_8)[3U]) >> _S353) + _S380 * (((*v_8)[4U]) >> _S353) + _S381 * (((*v_8)[5U]) >> _S353) + _S382 * (((*v_8)[6U]) >> _S353) + _S383 * (((*v_8)[7U]) >> _S353) + ((_S352 + _S375 * (((*v_8)[0U]) & _S355) + _S376 * (((*v_8)[1U]) & _S355) + _S377 * (((*v_8)[2U]) & _S355) + _S378 * (((*v_8)[3U]) & _S355) + _S380 * (((*v_8)[4U]) & _S355) + _S381 * (((*v_8)[5U]) & _S355) + _S382 * (((*v_8)[6U]) & _S355) + _S383 * (((*v_8)[7U]) & _S355)) >> _S353);
    uint _S384 = first_3 + 6U;
    int2 _S385 = int2(pick_0(int4(*(kernelContext_25->matrices_0+_S384)) , 0U)) ;
    int2 _S386 = int2(pick_0(int4(*(kernelContext_25->matrices_0+_S384)) , 1U)) ;
    int2 _S387 = int2(pick_0(int4(*(kernelContext_25->matrices_0+_S384)) , 2U)) ;
    int2 _S388 = int2(pick_0(int4(*(kernelContext_25->matrices_0+_S384)) , 3U)) ;
    uint _S389 = _S384 + 1U;
    int2 _S390 = int2(pick_0(int4(*(kernelContext_25->matrices_0+_S389)) , 0U)) ;
    int2 _S391 = int2(pick_0(int4(*(kernelContext_25->matrices_0+_S389)) , 1U)) ;
    int2 _S392 = int2(pick_0(int4(*(kernelContext_25->matrices_0+_S389)) , 2U)) ;
    int2 _S393 = int2(pick_0(int4(*(kernelContext_25->matrices_0+_S389)) , 3U)) ;
    mixed_0[3U] = _S385 * (((*v_8)[0U]) >> _S353) + _S386 * (((*v_8)[1U]) >> _S353) + _S387 * (((*v_8)[2U]) >> _S353) + _S388 * (((*v_8)[3U]) >> _S353) + _S390 * (((*v_8)[4U]) >> _S353) + _S391 * (((*v_8)[5U]) >> _S353) + _S392 * (((*v_8)[6U]) >> _S353) + _S393 * (((*v_8)[7U]) >> _S353) + ((_S352 + _S385 * (((*v_8)[0U]) & _S355) + _S386 * (((*v_8)[1U]) & _S355) + _S387 * (((*v_8)[2U]) & _S355) + _S388 * (((*v_8)[3U]) & _S355) + _S390 * (((*v_8)[4U]) & _S355) + _S391 * (((*v_8)[5U]) & _S355) + _S392 * (((*v_8)[6U]) & _S355) + _S393 * (((*v_8)[7U]) & _S355)) >> _S353);
    uint _S394 = first_3 + 8U;
    int2 _S395 = int2(pick_0(int4(*(kernelContext_25->matrices_0+_S394)) , 0U)) ;
    int2 _S396 = int2(pick_0(int4(*(kernelContext_25->matrices_0+_S394)) , 1U)) ;
    int2 _S397 = int2(pick_0(int4(*(kernelContext_25->matrices_0+_S394)) , 2U)) ;
    int2 _S398 = int2(pick_0(int4(*(kernelContext_25->matrices_0+_S394)) , 3U)) ;
    uint _S399 = _S394 + 1U;
    int2 _S400 = int2(pick_0(int4(*(kernelContext_25->matrices_0+_S399)) , 0U)) ;
    int2 _S401 = int2(pick_0(int4(*(kernelContext_25->matrices_0+_S399)) , 1U)) ;
    int2 _S402 = int2(pick_0(int4(*(kernelContext_25->matrices_0+_S399)) , 2U)) ;
    int2 _S403 = int2(pick_0(int4(*(kernelContext_25->matrices_0+_S399)) , 3U)) ;
    mixed_0[4U] = _S395 * (((*v_8)[0U]) >> _S353) + _S396 * (((*v_8)[1U]) >> _S353) + _S397 * (((*v_8)[2U]) >> _S353) + _S398 * (((*v_8)[3U]) >> _S353) + _S400 * (((*v_8)[4U]) >> _S353) + _S401 * (((*v_8)[5U]) >> _S353) + _S402 * (((*v_8)[6U]) >> _S353) + _S403 * (((*v_8)[7U]) >> _S353) + ((_S352 + _S395 * (((*v_8)[0U]) & _S355) + _S396 * (((*v_8)[1U]) & _S355) + _S397 * (((*v_8)[2U]) & _S355) + _S398 * (((*v_8)[3U]) & _S355) + _S400 * (((*v_8)[4U]) & _S355) + _S401 * (((*v_8)[5U]) & _S355) + _S402 * (((*v_8)[6U]) & _S355) + _S403 * (((*v_8)[7U]) & _S355)) >> _S353);
    uint _S404 = first_3 + 10U;
    int2 _S405 = int2(pick_0(int4(*(kernelContext_25->matrices_0+_S404)) , 0U)) ;
    int2 _S406 = int2(pick_0(int4(*(kernelContext_25->matrices_0+_S404)) , 1U)) ;
    int2 _S407 = int2(pick_0(int4(*(kernelContext_25->matrices_0+_S404)) , 2U)) ;
    int2 _S408 = int2(pick_0(int4(*(kernelContext_25->matrices_0+_S404)) , 3U)) ;
    uint _S409 = _S404 + 1U;
    int2 _S410 = int2(pick_0(int4(*(kernelContext_25->matrices_0+_S409)) , 0U)) ;
    int2 _S411 = int2(pick_0(int4(*(kernelContext_25->matrices_0+_S409)) , 1U)) ;
    int2 _S412 = int2(pick_0(int4(*(kernelContext_25->matrices_0+_S409)) , 2U)) ;
    int2 _S413 = int2(pick_0(int4(*(kernelContext_25->matrices_0+_S409)) , 3U)) ;
    mixed_0[5U] = _S405 * (((*v_8)[0U]) >> _S353) + _S406 * (((*v_8)[1U]) >> _S353) + _S407 * (((*v_8)[2U]) >> _S353) + _S408 * (((*v_8)[3U]) >> _S353) + _S410 * (((*v_8)[4U]) >> _S353) + _S411 * (((*v_8)[5U]) >> _S353) + _S412 * (((*v_8)[6U]) >> _S353) + _S413 * (((*v_8)[7U]) >> _S353) + ((_S352 + _S405 * (((*v_8)[0U]) & _S355) + _S406 * (((*v_8)[1U]) & _S355) + _S407 * (((*v_8)[2U]) & _S355) + _S408 * (((*v_8)[3U]) & _S355) + _S410 * (((*v_8)[4U]) & _S355) + _S411 * (((*v_8)[5U]) & _S355) + _S412 * (((*v_8)[6U]) & _S355) + _S413 * (((*v_8)[7U]) & _S355)) >> _S353);
    uint _S414 = first_3 + 12U;
    int2 _S415 = int2(pick_0(int4(*(kernelContext_25->matrices_0+_S414)) , 0U)) ;
    int2 _S416 = int2(pick_0(int4(*(kernelContext_25->matrices_0+_S414)) , 1U)) ;
    int2 _S417 = int2(pick_0(int4(*(kernelContext_25->matrices_0+_S414)) , 2U)) ;
    int2 _S418 = int2(pick_0(int4(*(kernelContext_25->matrices_0+_S414)) , 3U)) ;
    uint _S419 = _S414 + 1U;
    int2 _S420 = int2(pick_0(int4(*(kernelContext_25->matrices_0+_S419)) , 0U)) ;
    int2 _S421 = int2(pick_0(int4(*(kernelContext_25->matrices_0+_S419)) , 1U)) ;
    int2 _S422 = int2(pick_0(int4(*(kernelContext_25->matrices_0+_S419)) , 2U)) ;
    int2 _S423 = int2(pick_0(int4(*(kernelContext_25->matrices_0+_S419)) , 3U)) ;
    mixed_0[6U] = _S415 * (((*v_8)[0U]) >> _S353) + _S416 * (((*v_8)[1U]) >> _S353) + _S417 * (((*v_8)[2U]) >> _S353) + _S418 * (((*v_8)[3U]) >> _S353) + _S420 * (((*v_8)[4U]) >> _S353) + _S421 * (((*v_8)[5U]) >> _S353) + _S422 * (((*v_8)[6U]) >> _S353) + _S423 * (((*v_8)[7U]) >> _S353) + ((_S352 + _S415 * (((*v_8)[0U]) & _S355) + _S416 * (((*v_8)[1U]) & _S355) + _S417 * (((*v_8)[2U]) & _S355) + _S418 * (((*v_8)[3U]) & _S355) + _S420 * (((*v_8)[4U]) & _S355) + _S421 * (((*v_8)[5U]) & _S355) + _S422 * (((*v_8)[6U]) & _S355) + _S423 * (((*v_8)[7U]) & _S355)) >> _S353);
    uint _S424 = first_3 + 14U;
    int2 _S425 = int2(pick_0(int4(*(kernelContext_25->matrices_0+_S424)) , 0U)) ;
    int2 _S426 = int2(pick_0(int4(*(kernelContext_25->matrices_0+_S424)) , 1U)) ;
    int2 _S427 = int2(pick_0(int4(*(kernelContext_25->matrices_0+_S424)) , 2U)) ;
    int2 _S428 = int2(pick_0(int4(*(kernelContext_25->matrices_0+_S424)) , 3U)) ;
    uint _S429 = _S424 + 1U;
    int2 _S430 = int2(pick_0(int4(*(kernelContext_25->matrices_0+_S429)) , 0U)) ;
    int2 _S431 = int2(pick_0(int4(*(kernelContext_25->matrices_0+_S429)) , 1U)) ;
    int2 _S432 = int2(pick_0(int4(*(kernelContext_25->matrices_0+_S429)) , 2U)) ;
    int2 _S433 = int2(pick_0(int4(*(kernelContext_25->matrices_0+_S429)) , 3U)) ;
    mixed_0[7U] = _S425 * (((*v_8)[0U]) >> _S353) + _S426 * (((*v_8)[1U]) >> _S353) + _S427 * (((*v_8)[2U]) >> _S353) + _S428 * (((*v_8)[3U]) >> _S353) + _S430 * (((*v_8)[4U]) >> _S353) + _S431 * (((*v_8)[5U]) >> _S353) + _S432 * (((*v_8)[6U]) >> _S353) + _S433 * (((*v_8)[7U]) >> _S353) + ((_S352 + _S425 * (((*v_8)[0U]) & _S355) + _S426 * (((*v_8)[1U]) & _S355) + _S427 * (((*v_8)[2U]) & _S355) + _S428 * (((*v_8)[3U]) & _S355) + _S430 * (((*v_8)[4U]) & _S355) + _S431 * (((*v_8)[5U]) & _S355) + _S432 * (((*v_8)[6U]) & _S355) + _S433 * (((*v_8)[7U]) & _S355)) >> _S353);
    *v_8 = mixed_0;
    return;
}

void unmix_classes_1(array<int2, int(6)> thread* v_9, uint first_4, KernelContext_0 thread* kernelContext_26)
{
    int2 _S434 = int2(int(8192)) ;
    uint2 _S435 = uint2(14U) ;
    int2 _S436 = int2(pick_0(int4(*(kernelContext_26->matrices_0+first_4)) , 0U)) ;
    int2 _S437 = int2(int(16383)) ;
    int2 _S438 = int2(pick_0(int4(*(kernelContext_26->matrices_0+first_4)) , 1U)) ;
    int2 _S439 = int2(pick_0(int4(*(kernelContext_26->matrices_0+first_4)) , 2U)) ;
    int2 _S440 = int2(pick_0(int4(*(kernelContext_26->matrices_0+first_4)) , 3U)) ;
    uint _S441 = first_4 + 1U;
    int2 _S442 = int2(pick_0(int4(*(kernelContext_26->matrices_0+_S441)) , 0U)) ;
    int2 _S443 = int2(pick_0(int4(*(kernelContext_26->matrices_0+_S441)) , 1U)) ;
    thread array<int2, int(6)> mixed_1;
    mixed_1[0U] = _S436 * (((*v_9)[0U]) >> _S435) + _S438 * (((*v_9)[1U]) >> _S435) + _S439 * (((*v_9)[2U]) >> _S435) + _S440 * (((*v_9)[3U]) >> _S435) + _S442 * (((*v_9)[4U]) >> _S435) + _S443 * (((*v_9)[5U]) >> _S435) + ((_S434 + _S436 * (((*v_9)[0U]) & _S437) + _S438 * (((*v_9)[1U]) & _S437) + _S439 * (((*v_9)[2U]) & _S437) + _S440 * (((*v_9)[3U]) & _S437) + _S442 * (((*v_9)[4U]) & _S437) + _S443 * (((*v_9)[5U]) & _S437)) >> _S435);
    uint _S444 = first_4 + 2U;
    int2 _S445 = int2(pick_0(int4(*(kernelContext_26->matrices_0+_S444)) , 0U)) ;
    int2 _S446 = int2(pick_0(int4(*(kernelContext_26->matrices_0+_S444)) , 1U)) ;
    int2 _S447 = int2(pick_0(int4(*(kernelContext_26->matrices_0+_S444)) , 2U)) ;
    int2 _S448 = int2(pick_0(int4(*(kernelContext_26->matrices_0+_S444)) , 3U)) ;
    uint _S449 = _S444 + 1U;
    int2 _S450 = int2(pick_0(int4(*(kernelContext_26->matrices_0+_S449)) , 0U)) ;
    int2 _S451 = int2(pick_0(int4(*(kernelContext_26->matrices_0+_S449)) , 1U)) ;
    mixed_1[1U] = _S445 * (((*v_9)[0U]) >> _S435) + _S446 * (((*v_9)[1U]) >> _S435) + _S447 * (((*v_9)[2U]) >> _S435) + _S448 * (((*v_9)[3U]) >> _S435) + _S450 * (((*v_9)[4U]) >> _S435) + _S451 * (((*v_9)[5U]) >> _S435) + ((_S434 + _S445 * (((*v_9)[0U]) & _S437) + _S446 * (((*v_9)[1U]) & _S437) + _S447 * (((*v_9)[2U]) & _S437) + _S448 * (((*v_9)[3U]) & _S437) + _S450 * (((*v_9)[4U]) & _S437) + _S451 * (((*v_9)[5U]) & _S437)) >> _S435);
    uint _S452 = first_4 + 4U;
    int2 _S453 = int2(pick_0(int4(*(kernelContext_26->matrices_0+_S452)) , 0U)) ;
    int2 _S454 = int2(pick_0(int4(*(kernelContext_26->matrices_0+_S452)) , 1U)) ;
    int2 _S455 = int2(pick_0(int4(*(kernelContext_26->matrices_0+_S452)) , 2U)) ;
    int2 _S456 = int2(pick_0(int4(*(kernelContext_26->matrices_0+_S452)) , 3U)) ;
    uint _S457 = _S452 + 1U;
    int2 _S458 = int2(pick_0(int4(*(kernelContext_26->matrices_0+_S457)) , 0U)) ;
    int2 _S459 = int2(pick_0(int4(*(kernelContext_26->matrices_0+_S457)) , 1U)) ;
    mixed_1[2U] = _S453 * (((*v_9)[0U]) >> _S435) + _S454 * (((*v_9)[1U]) >> _S435) + _S455 * (((*v_9)[2U]) >> _S435) + _S456 * (((*v_9)[3U]) >> _S435) + _S458 * (((*v_9)[4U]) >> _S435) + _S459 * (((*v_9)[5U]) >> _S435) + ((_S434 + _S453 * (((*v_9)[0U]) & _S437) + _S454 * (((*v_9)[1U]) & _S437) + _S455 * (((*v_9)[2U]) & _S437) + _S456 * (((*v_9)[3U]) & _S437) + _S458 * (((*v_9)[4U]) & _S437) + _S459 * (((*v_9)[5U]) & _S437)) >> _S435);
    uint _S460 = first_4 + 6U;
    int2 _S461 = int2(pick_0(int4(*(kernelContext_26->matrices_0+_S460)) , 0U)) ;
    int2 _S462 = int2(pick_0(int4(*(kernelContext_26->matrices_0+_S460)) , 1U)) ;
    int2 _S463 = int2(pick_0(int4(*(kernelContext_26->matrices_0+_S460)) , 2U)) ;
    int2 _S464 = int2(pick_0(int4(*(kernelContext_26->matrices_0+_S460)) , 3U)) ;
    uint _S465 = _S460 + 1U;
    int2 _S466 = int2(pick_0(int4(*(kernelContext_26->matrices_0+_S465)) , 0U)) ;
    int2 _S467 = int2(pick_0(int4(*(kernelContext_26->matrices_0+_S465)) , 1U)) ;
    mixed_1[3U] = _S461 * (((*v_9)[0U]) >> _S435) + _S462 * (((*v_9)[1U]) >> _S435) + _S463 * (((*v_9)[2U]) >> _S435) + _S464 * (((*v_9)[3U]) >> _S435) + _S466 * (((*v_9)[4U]) >> _S435) + _S467 * (((*v_9)[5U]) >> _S435) + ((_S434 + _S461 * (((*v_9)[0U]) & _S437) + _S462 * (((*v_9)[1U]) & _S437) + _S463 * (((*v_9)[2U]) & _S437) + _S464 * (((*v_9)[3U]) & _S437) + _S466 * (((*v_9)[4U]) & _S437) + _S467 * (((*v_9)[5U]) & _S437)) >> _S435);
    uint _S468 = first_4 + 8U;
    int2 _S469 = int2(pick_0(int4(*(kernelContext_26->matrices_0+_S468)) , 0U)) ;
    int2 _S470 = int2(pick_0(int4(*(kernelContext_26->matrices_0+_S468)) , 1U)) ;
    int2 _S471 = int2(pick_0(int4(*(kernelContext_26->matrices_0+_S468)) , 2U)) ;
    int2 _S472 = int2(pick_0(int4(*(kernelContext_26->matrices_0+_S468)) , 3U)) ;
    uint _S473 = _S468 + 1U;
    int2 _S474 = int2(pick_0(int4(*(kernelContext_26->matrices_0+_S473)) , 0U)) ;
    int2 _S475 = int2(pick_0(int4(*(kernelContext_26->matrices_0+_S473)) , 1U)) ;
    mixed_1[4U] = _S469 * (((*v_9)[0U]) >> _S435) + _S470 * (((*v_9)[1U]) >> _S435) + _S471 * (((*v_9)[2U]) >> _S435) + _S472 * (((*v_9)[3U]) >> _S435) + _S474 * (((*v_9)[4U]) >> _S435) + _S475 * (((*v_9)[5U]) >> _S435) + ((_S434 + _S469 * (((*v_9)[0U]) & _S437) + _S470 * (((*v_9)[1U]) & _S437) + _S471 * (((*v_9)[2U]) & _S437) + _S472 * (((*v_9)[3U]) & _S437) + _S474 * (((*v_9)[4U]) & _S437) + _S475 * (((*v_9)[5U]) & _S437)) >> _S435);
    uint _S476 = first_4 + 10U;
    int2 _S477 = int2(pick_0(int4(*(kernelContext_26->matrices_0+_S476)) , 0U)) ;
    int2 _S478 = int2(pick_0(int4(*(kernelContext_26->matrices_0+_S476)) , 1U)) ;
    int2 _S479 = int2(pick_0(int4(*(kernelContext_26->matrices_0+_S476)) , 2U)) ;
    int2 _S480 = int2(pick_0(int4(*(kernelContext_26->matrices_0+_S476)) , 3U)) ;
    uint _S481 = _S476 + 1U;
    int2 _S482 = int2(pick_0(int4(*(kernelContext_26->matrices_0+_S481)) , 0U)) ;
    int2 _S483 = int2(pick_0(int4(*(kernelContext_26->matrices_0+_S481)) , 1U)) ;
    mixed_1[5U] = _S477 * (((*v_9)[0U]) >> _S435) + _S478 * (((*v_9)[1U]) >> _S435) + _S479 * (((*v_9)[2U]) >> _S435) + _S480 * (((*v_9)[3U]) >> _S435) + _S482 * (((*v_9)[4U]) >> _S435) + _S483 * (((*v_9)[5U]) >> _S435) + ((_S434 + _S477 * (((*v_9)[0U]) & _S437) + _S478 * (((*v_9)[1U]) & _S437) + _S479 * (((*v_9)[2U]) & _S437) + _S480 * (((*v_9)[3U]) & _S437) + _S482 * (((*v_9)[4U]) & _S437) + _S483 * (((*v_9)[5U]) & _S437)) >> _S435);
    *v_9 = mixed_1;
    return;
}

void unmix_classes_2(array<int2, int(4)> thread* v_10, uint first_5, KernelContext_0 thread* kernelContext_27)
{
    int2 _S484 = int2(int(8192)) ;
    uint2 _S485 = uint2(14U) ;
    int2 _S486 = int2(pick_0(int4(*(kernelContext_27->matrices_0+first_5)) , 0U)) ;
    int2 _S487 = int2(int(16383)) ;
    int2 _S488 = int2(pick_0(int4(*(kernelContext_27->matrices_0+first_5)) , 1U)) ;
    int2 _S489 = int2(pick_0(int4(*(kernelContext_27->matrices_0+first_5)) , 2U)) ;
    int2 _S490 = int2(pick_0(int4(*(kernelContext_27->matrices_0+first_5)) , 3U)) ;
    thread array<int2, int(4)> mixed_2;
    mixed_2[0U] = _S486 * (((*v_10)[0U]) >> _S485) + _S488 * (((*v_10)[1U]) >> _S485) + _S489 * (((*v_10)[2U]) >> _S485) + _S490 * (((*v_10)[3U]) >> _S485) + ((_S484 + _S486 * (((*v_10)[0U]) & _S487) + _S488 * (((*v_10)[1U]) & _S487) + _S489 * (((*v_10)[2U]) & _S487) + _S490 * (((*v_10)[3U]) & _S487)) >> _S485);
    uint _S491 = first_5 + 2U;
    int2 _S492 = int2(pick_0(int4(*(kernelContext_27->matrices_0+_S491)) , 0U)) ;
    int2 _S493 = int2(pick_0(int4(*(kernelContext_27->matrices_0+_S491)) , 1U)) ;
    int2 _S494 = int2(pick_0(int4(*(kernelContext_27->matrices_0+_S491)) , 2U)) ;
    int2 _S495 = int2(pick_0(int4(*(kernelContext_27->matrices_0+_S491)) , 3U)) ;
    mixed_2[1U] = _S492 * (((*v_10)[0U]) >> _S485) + _S493 * (((*v_10)[1U]) >> _S485) + _S494 * (((*v_10)[2U]) >> _S485) + _S495 * (((*v_10)[3U]) >> _S485) + ((_S484 + _S492 * (((*v_10)[0U]) & _S487) + _S493 * (((*v_10)[1U]) & _S487) + _S494 * (((*v_10)[2U]) & _S487) + _S495 * (((*v_10)[3U]) & _S487)) >> _S485);
    uint _S496 = first_5 + 4U;
    int2 _S497 = int2(pick_0(int4(*(kernelContext_27->matrices_0+_S496)) , 0U)) ;
    int2 _S498 = int2(pick_0(int4(*(kernelContext_27->matrices_0+_S496)) , 1U)) ;
    int2 _S499 = int2(pick_0(int4(*(kernelContext_27->matrices_0+_S496)) , 2U)) ;
    int2 _S500 = int2(pick_0(int4(*(kernelContext_27->matrices_0+_S496)) , 3U)) ;
    mixed_2[2U] = _S497 * (((*v_10)[0U]) >> _S485) + _S498 * (((*v_10)[1U]) >> _S485) + _S499 * (((*v_10)[2U]) >> _S485) + _S500 * (((*v_10)[3U]) >> _S485) + ((_S484 + _S497 * (((*v_10)[0U]) & _S487) + _S498 * (((*v_10)[1U]) & _S487) + _S499 * (((*v_10)[2U]) & _S487) + _S500 * (((*v_10)[3U]) & _S487)) >> _S485);
    uint _S501 = first_5 + 6U;
    int2 _S502 = int2(pick_0(int4(*(kernelContext_27->matrices_0+_S501)) , 0U)) ;
    int2 _S503 = int2(pick_0(int4(*(kernelContext_27->matrices_0+_S501)) , 1U)) ;
    int2 _S504 = int2(pick_0(int4(*(kernelContext_27->matrices_0+_S501)) , 2U)) ;
    int2 _S505 = int2(pick_0(int4(*(kernelContext_27->matrices_0+_S501)) , 3U)) ;
    mixed_2[3U] = _S502 * (((*v_10)[0U]) >> _S485) + _S503 * (((*v_10)[1U]) >> _S485) + _S504 * (((*v_10)[2U]) >> _S485) + _S505 * (((*v_10)[3U]) >> _S485) + ((_S484 + _S502 * (((*v_10)[0U]) & _S487) + _S503 * (((*v_10)[1U]) & _S487) + _S504 * (((*v_10)[2U]) & _S487) + _S505 * (((*v_10)[3U]) & _S487)) >> _S485);
    *v_10 = mixed_2;
    return;
}

void unmix_classes_3(array<int2, int(2)> thread* v_11, uint first_6, KernelContext_0 thread* kernelContext_28)
{
    int2 _S506 = int2(int(8192)) ;
    uint2 _S507 = uint2(14U) ;
    int2 _S508 = int2(pick_0(int4(*(kernelContext_28->matrices_0+first_6)) , 0U)) ;
    int2 _S509 = int2(int(16383)) ;
    int2 _S510 = int2(pick_0(int4(*(kernelContext_28->matrices_0+first_6)) , 1U)) ;
    thread array<int2, int(2)> mixed_3;
    mixed_3[0U] = _S508 * (((*v_11)[0U]) >> _S507) + _S510 * (((*v_11)[1U]) >> _S507) + ((_S506 + _S508 * (((*v_11)[0U]) & _S509) + _S510 * (((*v_11)[1U]) & _S509)) >> _S507);
    uint _S511 = first_6 + 2U;
    int2 _S512 = int2(pick_0(int4(*(kernelContext_28->matrices_0+_S511)) , 0U)) ;
    int2 _S513 = int2(pick_0(int4(*(kernelContext_28->matrices_0+_S511)) , 1U)) ;
    mixed_3[1U] = _S512 * (((*v_11)[0U]) >> _S507) + _S513 * (((*v_11)[1U]) >> _S507) + ((_S506 + _S512 * (((*v_11)[0U]) & _S509) + _S513 * (((*v_11)[1U]) & _S509)) >> _S507);
    *v_11 = mixed_3;
    return;
}

void unmix_classes_4(array<int2, int(1)> thread* v_12, uint first_7, KernelContext_0 thread* kernelContext_29)
{
    uint2 _S514 = uint2(14U) ;
    int2 _S515 = int2(pick_0(int4(*(kernelContext_29->matrices_0+first_7)) , 0U)) ;
    thread array<int2, int(1)> mixed_4;
    mixed_4[0U] = _S515 * (((*v_12)[0U]) >> _S514) + ((int2(int(8192))  + _S515 * (((*v_12)[0U]) & (int2(int(16383)) ))) >> _S514);
    *v_12 = mixed_4;
    return;
}

struct bit_stream_0
{
    uint next_2;
    uint last_0;
    uint raw_0;
    uint lane_0;
    uint below_0;
    uint states_0;
};

uint context_of_0(uint v_13)
{
    return uint(clamp(int((as_type<uint>((float(v_13)))) >> 21U) - int(528), int(0), int(63)));
}

uint shuffle_0(uint v_14, uint from_0)
{
    uint _S516 = (simd_shuffle((v_14), ushort((int(from_0)))));
    return _S516;
}

uint octet_sum_0(uint v_15, uint lane_1)
{
    uint _S517 = shuffle_0(v_15, lane_1 ^ 1U);
    uint _S518 = v_15 + _S517;
    uint _S519 = shuffle_0(_S518, lane_1 ^ 2U);
    uint _S520 = _S518 + _S519;
    uint _S521 = shuffle_0(_S520, lane_1 ^ 4U);
    return _S520 + _S521;
}

uint4 WaveActiveBallot_0(bool condition_0)
{
    ulong _S522 = (uint64_t(simd_ballot((condition_0))));
    return uint4(uint(_S522 & 4294967295ULL), uint(_S522 >> 32U), 0U, 0U);
}

uint ballot_0(bool on_1)
{
    uint4 _S523 = WaveActiveBallot_0(on_1);
    return _S523.x;
}

uint refill_0(bit_stream_0 thread* d_0, uint x_4, bool on_2, KernelContext_0 thread* kernelContext_30)
{
    bool need_0;
    if(on_2)
    {
        need_0 = x_4 < 65536U;
    }
    else
    {
        need_0 = false;
    }
    uint who_0 = ballot_0(need_0);
    uint _S524;
    if(need_0)
    {
        _S524 = (x_4 << 16U) | uint(kernelContext_30->words_0[min(d_0->next_2 + ((uint)popcount((who_0 & (d_0->below_0)))), d_0->last_0)]);
    }
    else
    {
        _S524 = x_4;
    }
    d_0->next_2 = d_0->next_2 + ((uint)popcount((who_0)));
    return _S524;
}

bool read_choices_0(bit_stream_0 thread* d_1, uint zero_0, bool on_3, KernelContext_0 thread* kernelContext_31)
{
    uint who_1 = ballot_0(on_3);
    uint rank_0 = ((uint)popcount((who_1 & (d_1->below_0))));
    uint _S525 = ((uint)popcount((who_1)));
    uint _S526 = rank_0 & (d_1->states_0 - 1U);
    bool result_1 = false;
    uint from_1 = 0U;
    for(;;)
    {
        if(from_1 < _S525)
        {
        }
        else
        {
            break;
        }
        bool now_2;
        if(on_3)
        {
            now_2 = (rank_0 - from_1) < (d_1->states_0);
        }
        else
        {
            now_2 = false;
        }
        uint x_5;
        if(now_2)
        {
            x_5 = (*kernelContext_31->state_0)[_S526];
        }
        else
        {
            x_5 = 0U;
        }
        uint slot_0 = x_5 & 4095U;
        bool one_0 = slot_0 >= zero_0;
        uint _S527;
        if(one_0)
        {
            _S527 = 4096U - zero_0;
        }
        else
        {
            _S527 = zero_0;
        }
        uint _S528 = _S527 * (x_5 >> 12U) + slot_0;
        uint _S529;
        if(one_0)
        {
            _S529 = zero_0;
        }
        else
        {
            _S529 = 0U;
        }
        uint _S530 = refill_0(d_1, _S528 - _S529, now_2, kernelContext_31);
        if(now_2)
        {
            (*kernelContext_31->state_0)[_S526] = _S530;
            result_1 = one_0;
        }
        threadgroup_barrier(mem_flags::mem_threadgroup);
        from_1 = from_1 + d_1->states_0;
    }
    return result_1;
}

bool read_flags_0(bit_stream_0 thread* d_2, uint v_16, bool on_4, bool thread* after_0, KernelContext_0 thread* kernelContext_32)
{
    uint sum_6 = octet_sum_0(v_16, d_2->lane_0);
    bool ask_0 = sum_6 < 4915U;
    *after_0 = false;
    bool leads_0;
    if(on_4)
    {
        leads_0 = ask_0;
    }
    else
    {
        leads_0 = false;
    }
    uint _S531 = ballot_0(leads_0);
    if(_S531 == 0U)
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
        leads_0 = ((d_2->lane_0) & 7U) == 0U;
    }
    else
    {
        leads_0 = false;
    }
    bool _S532 = read_choices_0(d_2, uint((kernelContext_32->tables_0+int(0))->flags_0[context_of_0(sum_6)]), leads_0, kernelContext_32);
    uint said_0 = ballot_0(_S532);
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
        leads_0 = ((said_0 >> ((d_2->lane_0) & 24U)) & 1U) != 0U;
    }
    else
    {
        leads_0 = false;
    }
    *after_0 = leads_0;
    if(on_4)
    {
        if(!ask_0)
        {
            leads_0 = true;
        }
        else
        {
            leads_0 = *after_0;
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
    uint symbol_0;
    uint size_0;
    uint from_2;
};

found_symbol_0 walk_0(uint context_0, uint slot_1, KernelContext_0 thread* kernelContext_33)
{
    uint at_6 = context_0 * 16U;
    thread found_symbol_0 f_0;
    (&f_0)->from_2 = 0U;
    (&f_0)->symbol_0 = 0U;
    (&f_0)->size_0 = uint((kernelContext_33->tables_0+int(0))->symbols_0[at_6]);
    for(;;)
    {
        bool _S533;
        if((slot_1 - (&f_0)->from_2) >= ((&f_0)->size_0))
        {
            _S533 = ((&f_0)->symbol_0) < 15U;
        }
        else
        {
            _S533 = false;
        }
        if(_S533)
        {
        }
        else
        {
            break;
        }
        (&f_0)->from_2 = (&f_0)->from_2 + (&f_0)->size_0;
        uint _S534 = (&f_0)->symbol_0 + 1U;
        (&f_0)->symbol_0 = _S534;
        (&f_0)->size_0 = uint((kernelContext_33->tables_0+int(0))->symbols_0[at_6 + _S534]);
    }
    return f_0;
}

uint bucket_of_0(uint x_6)
{
    return ((as_type<uint>((float(((~x_6) & 4095U) | 1U)))) >> 21U) - 508U;
}

uint read_symbols_0(bit_stream_0 thread* d_3, uint context_1, bool on_5, bool rare_0, KernelContext_0 thread* kernelContext_34)
{
    uint who_2 = ballot_0(on_5);
    uint rank_1 = ((uint)popcount((who_2 & (d_3->below_0))));
    uint _S535 = ((uint)popcount((who_2)));
    uint _S536 = rank_1 & (d_3->states_0 - 1U);
    uint symbol_1 = 0U;
    uint from_3 = 0U;
    for(;;)
    {
        if(from_3 < _S535)
        {
        }
        else
        {
            break;
        }
        bool now_3;
        if(on_5)
        {
            now_3 = (rank_1 - from_3) < (d_3->states_0);
        }
        else
        {
            now_3 = false;
        }
        uint x_7;
        if(now_3)
        {
            x_7 = (*kernelContext_34->state_0)[_S536];
        }
        else
        {
            x_7 = 0U;
        }
        uint slot_2 = x_7 & 4095U;
        thread found_symbol_0 f_1;
        if(rare_0)
        {
            found_symbol_0 _S537 = walk_0(context_1, slot_2, kernelContext_34);
            f_1 = _S537;
        }
        else
        {
            uint2 _S538 = uint2((&(kernelContext_34->tables_0+int(0))->buckets_0)->data_1[context_1 * 48U + bucket_of_0(x_7)]) ;
            uint _S539 = _S538.x;
            uint at_7 = _S539 & 65535U;
            bool second_1 = slot_2 >= at_7;
            uint _S540;
            if(second_1)
            {
                _S540 = (_S538.y) & 65535U;
            }
            else
            {
                _S540 = _S539 >> 16U;
            }
            (&f_1)->size_0 = _S540;
            uint _S541 = (_S538.y) >> 16U;
            int _S542;
            if(second_1)
            {
                _S542 = int(0);
            }
            else
            {
                _S542 = int(1);
            }
            (&f_1)->symbol_0 = _S541 - uint(_S542);
            uint _S543;
            if(second_1)
            {
                _S543 = 0U;
            }
            else
            {
                _S543 = _S539 >> 16U;
            }
            (&f_1)->from_2 = at_7 - _S543;
            bool _S544;
            if(now_3)
            {
                _S544 = ((&f_1)->size_0) == 0U;
            }
            else
            {
                _S544 = false;
            }
            if(_S544)
            {
                found_symbol_0 _S545 = walk_0(context_1, slot_2, kernelContext_34);
                f_1 = _S545;
            }
        }
        uint _S546 = refill_0(d_3, (&f_1)->size_0 * (x_7 >> 12U) + slot_2 - (&f_1)->from_2, now_3, kernelContext_34);
        if(now_3)
        {
            (*kernelContext_34->state_0)[_S536] = _S546;
            symbol_1 = (&f_1)->symbol_0;
        }
        threadgroup_barrier(mem_flags::mem_threadgroup);
        from_3 = from_3 + d_3->states_0;
    }
    return symbol_1;
}

uint raw_bits_0(uint context_2)
{
    return (max(context_2, 41U) - 41U) >> 2U;
}

bool some_0(bool on_6)
{
    uint _S547 = ballot_0(on_6);
    return _S547 != 0U;
}

uint firstbitlow_0(uint value_0)
{
    uint _S548;
    if(value_0 == 0U)
    {
        _S548 = 4294967295U;
    }
    else
    {
        uint _S549 = ctz(value_0);
        _S548 = _S549;
    }
    return _S548;
}

uint swapped_0(uint v_17)
{
    return (((v_17 << 24U) | ((v_17 & 65280U) << 8U)) | ((v_17 >> 8U) & 65280U)) | (v_17 >> 24U);
}

uint raw_window_0(uint p_5, KernelContext_0 thread* kernelContext_35)
{
    uint _S550 = p_5 + (*kernelContext_35->ends_0)[int(2)];
    int j_4 = int((*kernelContext_35->ends_0)[int(1)] - 1U - (_S550 >> 5U));
    int least_0 = int((*kernelContext_35->ends_0)[int(0)]);
    uint _S551 = as_type<uint>(kernelContext_35->payload_0[(uint(int(4U * uint(max(j_4, least_0)))))>>2]);
    uint _S552 = as_type<uint>(kernelContext_35->payload_0[(uint(int(4U * uint(max(j_4 - int(1), least_0)))))>>2]);
    uint _S553 = _S550 & 31U;
    return ((swapped_0(_S551)) >> _S553) | (((swapped_0(_S552)) << 1U) << (31U - _S553));
}

uint finish_0(bit_stream_0 thread* d_4, uint w_0, uint shift_1, bool on_7, KernelContext_0 thread* kernelContext_36)
{
    bool _S554;
    if(on_7)
    {
        if(w_0 == 15U)
        {
            _S554 = true;
        }
        else
        {
            _S554 = shift_1 != 0U;
        }
    }
    else
    {
        _S554 = false;
    }
    bool _S555 = some_0(_S554);
    if(!_S555)
    {
        return w_0;
    }
    if(on_7)
    {
        _S554 = w_0 == 15U;
    }
    else
    {
        _S554 = false;
    }
    uint _S556 = ballot_0(_S554);
    uint need_1;
    if(on_7)
    {
        need_1 = shift_1;
    }
    else
    {
        need_1 = 0U;
    }
    uint _S557 = d_4->raw_0;
    uint has_0 = ballot_0(((need_1 >> 0U) & 1U) != 0U);
    uint p_6 = _S557 + (((uint)popcount((has_0 & (d_4->below_0)))) << 0U);
    uint _S558 = ((uint)popcount((has_0))) << 0U;
    uint has_1 = ballot_0(((need_1 >> 1U) & 1U) != 0U);
    uint p_7 = p_6 + (((uint)popcount((has_1 & (d_4->below_0)))) << 1U);
    uint all_0 = _S558 + (((uint)popcount((has_1))) << 1U);
    uint has_2 = ballot_0(((need_1 >> 2U) & 1U) != 0U);
    uint p_8 = p_7 + (((uint)popcount((has_2 & (d_4->below_0)))) << 2U);
    uint all_1 = all_0 + (((uint)popcount((has_2))) << 2U);
    uint open_0 = _S556;
    uint p_9 = p_8;
    uint _S559 = w_0;
    uint all_2 = all_1;
    for(;;)
    {
        if(open_0 != 0U)
        {
        }
        else
        {
            break;
        }
        uint who_3 = firstbitlow_0(open_0);
        uint used_0;
        uint p_10;
        if((d_4->lane_0) == who_3)
        {
            uint _S560 = raw_window_0(p_9, kernelContext_36);
            uint n_4 = firstbitlow_0(_S560 | 16777216U);
            if(n_4 < 24U)
            {
                used_0 = n_4 + 1U;
            }
            else
            {
                used_0 = n_4;
            }
            uint _S561 = 1U << n_4;
            uint _S562 = raw_window_0(p_9 + used_0, kernelContext_36);
            uint _S563 = _S559 + ((_S561 | (_S562 & (_S561 - 1U))) - 1U);
            uint used_1 = used_0 + n_4;
            uint p_11 = p_9 + used_1;
            used_0 = used_1;
            p_10 = p_11;
            _S559 = _S563;
        }
        else
        {
            used_0 = 0U;
            p_10 = p_9;
        }
        uint length_3 = shuffle_0(used_0, who_3);
        if((d_4->lane_0) > who_3)
        {
            p_9 = p_10 + length_3;
        }
        else
        {
            p_9 = p_10;
        }
        uint all_3 = all_2 + length_3;
        open_0 = open_0 & (open_0 - 1U);
        all_2 = all_3;
    }
    d_4->raw_0 = d_4->raw_0 + all_2;
    if(need_1 != 0U)
    {
        uint _S564 = _S559 << shift_1;
        uint _S565 = raw_window_0(p_9, kernelContext_36);
        need_1 = _S564 | (_S565 & ((1U << shift_1) - 1U));
    }
    else
    {
        need_1 = _S559;
    }
    return need_1;
}

uint read_half_0(bit_stream_0 thread* d_5, uint v_18, bool on_8, uint thread* trellis_0, uint thread* context_3, KernelContext_0 thread* kernelContext_37)
{
    uint _S566;
    if(on_8)
    {
        _S566 = min(v_18, 16777215U);
    }
    else
    {
        _S566 = 0U;
    }
    uint row_5 = context_of_0(_S566);
    uint _S567 = (*trellis_0) & 1U;
    thread bool after_1;
    bool _S568 = read_flags_0(d_5, _S566, on_8, &after_1, kernelContext_37);
    uint _S569 = row_5 | (_S567 << 6U);
    *context_3 = _S569;
    int _S570;
    if(after_1)
    {
        _S570 = int(128);
    }
    else
    {
        _S570 = int(0);
    }
    uint _S571 = read_symbols_0(d_5, _S569 | uint(_S570), _S568, false, kernelContext_37);
    uint _S572 = finish_0(d_5, _S571, raw_bits_0(row_5), _S568, kernelContext_37);
    uint _S573 = min(_S572, 16384U);
    uint _S574 = (*trellis_0) >> 1U;
    if(_S567 != 0U)
    {
        _S570 = int(18);
    }
    else
    {
        _S570 = int(0);
    }
    uint _S575 = _S574 ^ uint(_S570);
    if((_S573 & 1U) != 0U)
    {
        _S570 = int(4);
    }
    else
    {
        _S570 = int(0);
    }
    *trellis_0 = _S575 ^ uint(_S570);
    if(_S573 != 0U)
    {
        _S566 = 2U * _S573 - _S567;
    }
    else
    {
        _S566 = 0U;
    }
    return _S566;
}

uint low_band_raw_bits_0(uint context_4)
{
    return (max(context_4, 40U) - 37U) >> 2U;
}

uint read_half_1(bit_stream_0 thread* d_6, uint v_19, bool on_9, uint thread* trellis_1, uint thread* context_5, KernelContext_0 thread* kernelContext_38)
{
    uint _S576;
    if(on_9)
    {
        _S576 = min(v_19, 16777215U);
    }
    else
    {
        _S576 = 0U;
    }
    uint row_6 = context_of_0(_S576);
    thread bool after_2;
    bool _S577 = read_flags_0(d_6, _S576, on_9, &after_2, kernelContext_38);
    *context_5 = row_6 | 0U;
    uint _S578 = read_symbols_0(d_6, 256U + row_6, _S577, true, kernelContext_38);
    uint _S579 = finish_0(d_6, _S578, low_band_raw_bits_0(row_6), _S577, kernelContext_38);
    return min(_S579, 268435456U);
}

struct cloud_line_0
{
    uint first_8;
    int side_0;
    int fraction_0;
    int blocks_0;
    int sides_0;
    int blockStep_0;
    int sideStep_0;
    int length_4;
    int shift_2;
    int height_0;
    int change_0;
};

cloud_line_0 cloud_line_x24init_0(uint tile_6, bool down_0, int line_0, int shift_3, KernelContext_0 thread* kernelContext_39)
{
    int rows_6 = (kernelContext_39->tiles_0+tile_6)->paddedRows_0 / int(64);
    int cols_5 = (kernelContext_39->tiles_0+tile_6)->paddedCols_0 / int(64);
    thread cloud_line_0 _S580;
    (&_S580)->first_8 = (kernelContext_39->tiles_0+tile_6)->cloudHeight_0;
    int _S581;
    if(down_0)
    {
        _S581 = rows_6;
    }
    else
    {
        _S581 = cols_5;
    }
    (&_S580)->blocks_0 = _S581;
    if(down_0)
    {
        _S581 = cols_5;
    }
    else
    {
        _S581 = rows_6;
    }
    (&_S580)->sides_0 = _S581;
    if(down_0)
    {
        _S581 = cols_5;
    }
    else
    {
        _S581 = int(1);
    }
    (&_S580)->blockStep_0 = _S581;
    if(down_0)
    {
        _S581 = int(1);
    }
    else
    {
        _S581 = cols_5;
    }
    (&_S580)->sideStep_0 = _S581;
    (&_S580)->length_4 = int(64) * (&_S580)->blocks_0;
    int at_8 = clamp(int(2) * line_0 - int(63), int(0), int(128) * ((&_S580)->sides_0 - int(1)));
    int _S582 = min(at_8 >> 7U, max((&_S580)->sides_0 - int(2), int(0)));
    (&_S580)->side_0 = _S582;
    (&_S580)->fraction_0 = at_8 - int(128) * _S582;
    (&_S580)->shift_2 = shift_3;
    (&_S580)->change_0 = int(0);
    (&_S580)->height_0 = int(0);
    return _S580;
}

int cloud_line_height_of_0(const cloud_line_0 thread* this_17, int block_0, KernelContext_0 thread* kernelContext_40)
{
    int _S583 = this_17->sideStep_0;
    uint at_9 = this_17->first_8 + uint(block_0 * this_17->blockStep_0) + uint(this_17->side_0 * this_17->sideStep_0);
    int _S584 = this_17->fraction_0;
    int v_20 = (int(128) - this_17->fraction_0) * int(kernelContext_40->maps_0[at_9]);
    int _S585;
    if((this_17->sides_0) > int(1))
    {
        _S585 = v_20 + _S584 * int(kernelContext_40->maps_0[at_9 + uint(_S583)]);
    }
    else
    {
        _S585 = v_20;
    }
    return _S585;
}

constant array<int, int(12)> fading_0 = { { int(0), int(645), int(2427), int(5120), int(8495), int(12326), int(16384), int(20442), int(24273), int(27648), int(30341), int(32123) } };
int cloud_line_at_0(cloud_line_0 thread* this_18, int p_12, KernelContext_0 thread* kernelContext_41)
{
    int last_1 = this_18->height_0;
    int v_21;
    if((p_12 & int(31)) == int(31))
    {
        int q_4 = int(2) * p_12 - int(63);
        int most_0 = int(128) * (this_18->blocks_0 - int(1));
        int block_1 = clamp(q_4 >> 7U, int(0), max(this_18->blocks_0 - int(2), int(0)));
        thread cloud_line_0 _S586 = *this_18;
        int _S587 = cloud_line_height_of_0(&_S586, block_1, kernelContext_41);
        if((this_18->blocks_0) > int(1))
        {
            int _S588 = block_1 + int(1);
            thread cloud_line_0 _S589 = *this_18;
            int _S590 = cloud_line_height_of_0(&_S589, _S588, kernelContext_41);
            v_21 = _S590;
        }
        else
        {
            v_21 = int(0);
        }
        int f_2 = clamp(q_4, int(0), most_0) - int(128) * block_1;
        this_18->height_0 = (int(128) - f_2) * _S587 + f_2 * v_21;
        bool _S591;
        if(q_4 > int(0))
        {
            _S591 = q_4 < most_0;
        }
        else
        {
            _S591 = false;
        }
        if(_S591)
        {
            v_21 = int(2) * (v_21 - _S587);
        }
        else
        {
            v_21 = int(0);
        }
        this_18->change_0 = v_21;
    }
    else
    {
        this_18->height_0 = this_18->height_0 - this_18->change_0;
    }
    if(p_12 == (this_18->length_4 - int(1)))
    {
        v_21 = int(2) * this_18->height_0;
    }
    else
    {
        v_21 = this_18->height_0 + last_1;
    }
    int v_22 = v_21 >> 3U;
    int _S592 = min(p_12, this_18->length_4 - int(1) - p_12);
    if(_S592 < int(12))
    {
        v_21 = (fading_0[_S592] * v_22 + int(16384)) >> 15U;
    }
    else
    {
        v_21 = v_22;
    }
    int w_1 = int(2) * ((v_21 * this_18->shift_2 + int(16384)) >> 15U);
    int w2_0 = (w_1 * w_1 + int(16384)) >> 15U;
    return w2_0 - w_1 - ((w2_0 * w_1 + int(16384)) >> 15U) + ((w2_0 * w2_0 + int(16384)) >> 15U);
}

void shift_row_0(uint tile_7, uint first_9, int row_7, int shift_4, int count_3, KernelContext_0 thread* kernelContext_42)
{
    int _S593;
    int4 done_0;
    int4 done_1;
    int4 done_2;
    int length_5 = (kernelContext_42->tiles_0+tile_7)->paddedCols_0;
    cloud_line_0 _S594 = cloud_line_x24init_0(tile_7, false, row_7, shift_4, kernelContext_42);
    thread cloud_line_0 line_1 = _S594;
    thread cloud_passes_0 passes_1 = cloud_passes_x24init_0(count_3, length_5);
    int4 _S595 = int4(int(0)) ;
    int t_2 = length_5;
    int4 done_3 = _S595;
    for(;;)
    {
        if(t_2 > (- count_3))
        {
        }
        else
        {
            break;
        }
        thread array<int4, int(4)> v_23;
        bool _S596 = t_2 > int(0);
        int4 _S597;
        if(_S596)
        {
            _S597 = int4(*(kernelContext_42->samples4_0+(first_9 / 4U + uint((t_2 - int(16)) / int(4))))) ;
        }
        else
        {
            _S597 = _S595;
        }
        v_23[int(0)] = _S597;
        int4 _S598;
        if(_S596)
        {
            _S598 = int4(*(kernelContext_42->samples4_0+(first_9 / 4U + uint((t_2 - int(16)) / int(4)) + 1U))) ;
        }
        else
        {
            _S598 = _S595;
        }
        v_23[int(1)] = _S598;
        int4 _S599;
        if(_S596)
        {
            _S599 = int4(*(kernelContext_42->samples4_0+(first_9 / 4U + uint((t_2 - int(16)) / int(4)) + 2U))) ;
        }
        else
        {
            _S599 = _S595;
        }
        v_23[int(2)] = _S599;
        int4 _S600;
        if(_S596)
        {
            _S600 = int4(*(kernelContext_42->samples4_0+(first_9 / 4U + uint((t_2 - int(16)) / int(4)) + 3U))) ;
        }
        else
        {
            _S600 = _S595;
        }
        v_23[int(3)] = _S600;
        int e_0 = int(3);
        int4 done_4 = done_3;
        for(;;)
        {
            if(e_0 >= int(0))
            {
            }
            else
            {
                break;
            }
            int4 _S601;
            if(e_0 == int(3))
            {
                _S601 = v_23[int(3)];
            }
            else
            {
                if(e_0 == int(2))
                {
                    _S601 = v_23[int(2)];
                }
                else
                {
                    if(e_0 == int(1))
                    {
                        _S601 = v_23[int(1)];
                    }
                    else
                    {
                        _S601 = v_23[int(0)];
                    }
                }
            }
            for(;;)
            {
                for(;;)
                {
                    for(;;)
                    {
                        int _S602 = t_2 - int(4) * (int(3) - e_0);
                        _S593 = _S602;
                        int to_0 = _S602 + count_3 - int(1);
                        int4 _S603 = _S601;
                        bool _S604;
                        if(_S602 > int(0))
                        {
                            _S604 = _S602 < length_5;
                        }
                        else
                        {
                            _S604 = false;
                        }
                        int _S605;
                        if(_S604)
                        {
                            int _S606 = cloud_line_at_0(&line_1, _S602, kernelContext_42);
                            _S605 = _S606;
                        }
                        else
                        {
                            _S605 = int(0);
                        }
                        int r_9 = cloud_passes_next_0(&passes_1, _S602, _S603[int(3)], _S605);
                        bool _S607;
                        if(to_0 < int(0))
                        {
                            _S607 = true;
                        }
                        else
                        {
                            _S607 = to_0 >= length_5;
                        }
                        if(_S607)
                        {
                            done_0 = done_4;
                            break;
                        }
                        int4 done_5 = int4(r_9, done_4.xyz);
                        if((to_0 & int(3)) == int(0))
                        {
                            *(kernelContext_42->samples4_0+(first_9 / 4U + uint(to_0 / int(4)))) = packed_int4(done_5) ;
                        }
                        done_0 = done_5;
                        break;
                    }
                    break;
                }
                for(;;)
                {
                    for(;;)
                    {
                        int p_13 = _S593 - int(1);
                        int to_1 = p_13 + count_3 - int(1);
                        int4 _S608 = _S601;
                        bool _S609;
                        if(p_13 > int(0))
                        {
                            _S609 = p_13 < length_5;
                        }
                        else
                        {
                            _S609 = false;
                        }
                        int _S610;
                        if(_S609)
                        {
                            int _S611 = cloud_line_at_0(&line_1, p_13, kernelContext_42);
                            _S610 = _S611;
                        }
                        else
                        {
                            _S610 = int(0);
                        }
                        int r_10 = cloud_passes_next_0(&passes_1, p_13, _S608[int(2)], _S610);
                        bool _S612;
                        if(to_1 < int(0))
                        {
                            _S612 = true;
                        }
                        else
                        {
                            _S612 = to_1 >= length_5;
                        }
                        if(_S612)
                        {
                            done_1 = done_0;
                            break;
                        }
                        int4 done_6 = int4(r_10, done_0.xyz);
                        if((to_1 & int(3)) == int(0))
                        {
                            *(kernelContext_42->samples4_0+(first_9 / 4U + uint(to_1 / int(4)))) = packed_int4(done_6) ;
                        }
                        done_1 = done_6;
                        break;
                    }
                    break;
                }
                for(;;)
                {
                    for(;;)
                    {
                        int p_14 = _S593 - int(2);
                        int to_2 = p_14 + count_3 - int(1);
                        int4 _S613 = _S601;
                        bool _S614;
                        if(p_14 > int(0))
                        {
                            _S614 = p_14 < length_5;
                        }
                        else
                        {
                            _S614 = false;
                        }
                        int _S615;
                        if(_S614)
                        {
                            int _S616 = cloud_line_at_0(&line_1, p_14, kernelContext_42);
                            _S615 = _S616;
                        }
                        else
                        {
                            _S615 = int(0);
                        }
                        int r_11 = cloud_passes_next_0(&passes_1, p_14, _S613[int(1)], _S615);
                        bool _S617;
                        if(to_2 < int(0))
                        {
                            _S617 = true;
                        }
                        else
                        {
                            _S617 = to_2 >= length_5;
                        }
                        if(_S617)
                        {
                            done_2 = done_1;
                            break;
                        }
                        int4 done_7 = int4(r_11, done_1.xyz);
                        if((to_2 & int(3)) == int(0))
                        {
                            *(kernelContext_42->samples4_0+(first_9 / 4U + uint(to_2 / int(4)))) = packed_int4(done_7) ;
                        }
                        done_2 = done_7;
                        break;
                    }
                    break;
                }
                for(;;)
                {
                    for(;;)
                    {
                        int p_15 = _S593 - int(3);
                        int to_3 = p_15 + count_3 - int(1);
                        int4 _S618 = _S601;
                        bool _S619;
                        if(p_15 > int(0))
                        {
                            _S619 = p_15 < length_5;
                        }
                        else
                        {
                            _S619 = false;
                        }
                        int _S620;
                        if(_S619)
                        {
                            int _S621 = cloud_line_at_0(&line_1, p_15, kernelContext_42);
                            _S620 = _S621;
                        }
                        else
                        {
                            _S620 = int(0);
                        }
                        int r_12 = cloud_passes_next_0(&passes_1, p_15, _S618[int(0)], _S620);
                        bool _S622;
                        if(to_3 < int(0))
                        {
                            _S622 = true;
                        }
                        else
                        {
                            _S622 = to_3 >= length_5;
                        }
                        if(_S622)
                        {
                            done_4 = done_2;
                            break;
                        }
                        int4 done_8 = int4(r_12, done_2.xyz);
                        if((to_3 & int(3)) == int(0))
                        {
                            *(kernelContext_42->samples4_0+(first_9 / 4U + uint(to_3 / int(4)))) = packed_int4(done_8) ;
                        }
                        done_4 = done_8;
                        break;
                    }
                    break;
                }
                break;
            }
            e_0 = e_0 - int(1);
        }
        t_2 = t_2 - int(16);
        done_3 = done_4;
    }
    return;
}

void shift_row_1(uint tile_8, uint first_10, int row_8, int shift_5, int count_4, KernelContext_0 thread* kernelContext_43)
{
    int _S623;
    int4 done_9;
    int4 done_10;
    int4 done_11;
    int length_6 = (kernelContext_43->tiles_0+tile_8)->paddedCols_0;
    cloud_line_0 _S624 = cloud_line_x24init_0(tile_8, false, row_8, shift_5, kernelContext_43);
    thread cloud_line_0 line_2 = _S624;
    thread cloud_passes_1 passes_2 = cloud_passes_x24init_1(count_4, length_6);
    int4 _S625 = int4(int(0)) ;
    int t_3 = length_6;
    int4 done_12 = _S625;
    for(;;)
    {
        if(t_3 > (- count_4))
        {
        }
        else
        {
            break;
        }
        thread array<int4, int(4)> v_24;
        bool _S626 = t_3 > int(0);
        int4 _S627;
        if(_S626)
        {
            _S627 = int4(*(kernelContext_43->samples4_0+(first_10 / 4U + uint((t_3 - int(16)) / int(4))))) ;
        }
        else
        {
            _S627 = _S625;
        }
        v_24[int(0)] = _S627;
        int4 _S628;
        if(_S626)
        {
            _S628 = int4(*(kernelContext_43->samples4_0+(first_10 / 4U + uint((t_3 - int(16)) / int(4)) + 1U))) ;
        }
        else
        {
            _S628 = _S625;
        }
        v_24[int(1)] = _S628;
        int4 _S629;
        if(_S626)
        {
            _S629 = int4(*(kernelContext_43->samples4_0+(first_10 / 4U + uint((t_3 - int(16)) / int(4)) + 2U))) ;
        }
        else
        {
            _S629 = _S625;
        }
        v_24[int(2)] = _S629;
        int4 _S630;
        if(_S626)
        {
            _S630 = int4(*(kernelContext_43->samples4_0+(first_10 / 4U + uint((t_3 - int(16)) / int(4)) + 3U))) ;
        }
        else
        {
            _S630 = _S625;
        }
        v_24[int(3)] = _S630;
        int e_1 = int(3);
        int4 done_13 = done_12;
        for(;;)
        {
            if(e_1 >= int(0))
            {
            }
            else
            {
                break;
            }
            int4 _S631;
            if(e_1 == int(3))
            {
                _S631 = v_24[int(3)];
            }
            else
            {
                if(e_1 == int(2))
                {
                    _S631 = v_24[int(2)];
                }
                else
                {
                    if(e_1 == int(1))
                    {
                        _S631 = v_24[int(1)];
                    }
                    else
                    {
                        _S631 = v_24[int(0)];
                    }
                }
            }
            for(;;)
            {
                for(;;)
                {
                    for(;;)
                    {
                        int _S632 = t_3 - int(4) * (int(3) - e_1);
                        _S623 = _S632;
                        int to_4 = _S632 + count_4 - int(1);
                        int4 _S633 = _S631;
                        bool _S634;
                        if(_S632 > int(0))
                        {
                            _S634 = _S632 < length_6;
                        }
                        else
                        {
                            _S634 = false;
                        }
                        int _S635;
                        if(_S634)
                        {
                            int _S636 = cloud_line_at_0(&line_2, _S632, kernelContext_43);
                            _S635 = _S636;
                        }
                        else
                        {
                            _S635 = int(0);
                        }
                        int r_13 = cloud_passes_next_1(&passes_2, _S632, _S633[int(3)], _S635);
                        bool _S637;
                        if(to_4 < int(0))
                        {
                            _S637 = true;
                        }
                        else
                        {
                            _S637 = to_4 >= length_6;
                        }
                        if(_S637)
                        {
                            done_9 = done_13;
                            break;
                        }
                        int4 done_14 = int4(r_13, done_13.xyz);
                        if((to_4 & int(3)) == int(0))
                        {
                            *(kernelContext_43->samples4_0+(first_10 / 4U + uint(to_4 / int(4)))) = packed_int4(done_14) ;
                        }
                        done_9 = done_14;
                        break;
                    }
                    break;
                }
                for(;;)
                {
                    for(;;)
                    {
                        int p_16 = _S623 - int(1);
                        int to_5 = p_16 + count_4 - int(1);
                        int4 _S638 = _S631;
                        bool _S639;
                        if(p_16 > int(0))
                        {
                            _S639 = p_16 < length_6;
                        }
                        else
                        {
                            _S639 = false;
                        }
                        int _S640;
                        if(_S639)
                        {
                            int _S641 = cloud_line_at_0(&line_2, p_16, kernelContext_43);
                            _S640 = _S641;
                        }
                        else
                        {
                            _S640 = int(0);
                        }
                        int r_14 = cloud_passes_next_1(&passes_2, p_16, _S638[int(2)], _S640);
                        bool _S642;
                        if(to_5 < int(0))
                        {
                            _S642 = true;
                        }
                        else
                        {
                            _S642 = to_5 >= length_6;
                        }
                        if(_S642)
                        {
                            done_10 = done_9;
                            break;
                        }
                        int4 done_15 = int4(r_14, done_9.xyz);
                        if((to_5 & int(3)) == int(0))
                        {
                            *(kernelContext_43->samples4_0+(first_10 / 4U + uint(to_5 / int(4)))) = packed_int4(done_15) ;
                        }
                        done_10 = done_15;
                        break;
                    }
                    break;
                }
                for(;;)
                {
                    for(;;)
                    {
                        int p_17 = _S623 - int(2);
                        int to_6 = p_17 + count_4 - int(1);
                        int4 _S643 = _S631;
                        bool _S644;
                        if(p_17 > int(0))
                        {
                            _S644 = p_17 < length_6;
                        }
                        else
                        {
                            _S644 = false;
                        }
                        int _S645;
                        if(_S644)
                        {
                            int _S646 = cloud_line_at_0(&line_2, p_17, kernelContext_43);
                            _S645 = _S646;
                        }
                        else
                        {
                            _S645 = int(0);
                        }
                        int r_15 = cloud_passes_next_1(&passes_2, p_17, _S643[int(1)], _S645);
                        bool _S647;
                        if(to_6 < int(0))
                        {
                            _S647 = true;
                        }
                        else
                        {
                            _S647 = to_6 >= length_6;
                        }
                        if(_S647)
                        {
                            done_11 = done_10;
                            break;
                        }
                        int4 done_16 = int4(r_15, done_10.xyz);
                        if((to_6 & int(3)) == int(0))
                        {
                            *(kernelContext_43->samples4_0+(first_10 / 4U + uint(to_6 / int(4)))) = packed_int4(done_16) ;
                        }
                        done_11 = done_16;
                        break;
                    }
                    break;
                }
                for(;;)
                {
                    for(;;)
                    {
                        int p_18 = _S623 - int(3);
                        int to_7 = p_18 + count_4 - int(1);
                        int4 _S648 = _S631;
                        bool _S649;
                        if(p_18 > int(0))
                        {
                            _S649 = p_18 < length_6;
                        }
                        else
                        {
                            _S649 = false;
                        }
                        int _S650;
                        if(_S649)
                        {
                            int _S651 = cloud_line_at_0(&line_2, p_18, kernelContext_43);
                            _S650 = _S651;
                        }
                        else
                        {
                            _S650 = int(0);
                        }
                        int r_16 = cloud_passes_next_1(&passes_2, p_18, _S648[int(0)], _S650);
                        bool _S652;
                        if(to_7 < int(0))
                        {
                            _S652 = true;
                        }
                        else
                        {
                            _S652 = to_7 >= length_6;
                        }
                        if(_S652)
                        {
                            done_13 = done_11;
                            break;
                        }
                        int4 done_17 = int4(r_16, done_11.xyz);
                        if((to_7 & int(3)) == int(0))
                        {
                            *(kernelContext_43->samples4_0+(first_10 / 4U + uint(to_7 / int(4)))) = packed_int4(done_17) ;
                        }
                        done_13 = done_17;
                        break;
                    }
                    break;
                }
                break;
            }
            e_1 = e_1 - int(1);
        }
        t_3 = t_3 - int(16);
        done_12 = done_13;
    }
    return;
}

void shift_column_0(uint tile_9, uint first_11, int stride_2, int column_3, int shift_6, int count_5, KernelContext_0 thread* kernelContext_44)
{
    int length_7 = (kernelContext_44->tiles_0+tile_9)->paddedRows_0;
    cloud_line_0 _S653 = cloud_line_x24init_0(tile_9, true, column_3, shift_6, kernelContext_44);
    thread cloud_line_0 line_3 = _S653;
    thread cloud_passes_0 passes_3 = cloud_passes_x24init_0(count_5, length_7);
    int t_4 = length_7;
    for(;;)
    {
        if(t_4 > (- count_5))
        {
        }
        else
        {
            break;
        }
        thread array<int, int(8)> v_25;
        bool _S654 = t_4 > int(0);
        int _S655;
        if(_S654)
        {
            _S655 = *(kernelContext_44->samples_0+(first_11 + uint((t_4 - int(1)) * stride_2)));
        }
        else
        {
            _S655 = int(0);
        }
        v_25[int(0)] = _S655;
        int _S656 = t_4 - int(1);
        bool _S657 = _S656 > int(0);
        int _S658;
        if(_S657)
        {
            _S658 = *(kernelContext_44->samples_0+(first_11 + uint((_S656 - int(1)) * stride_2)));
        }
        else
        {
            _S658 = int(0);
        }
        v_25[int(1)] = _S658;
        int _S659 = t_4 - int(2);
        bool _S660 = _S659 > int(0);
        int _S661;
        if(_S660)
        {
            _S661 = *(kernelContext_44->samples_0+(first_11 + uint((_S659 - int(1)) * stride_2)));
        }
        else
        {
            _S661 = int(0);
        }
        v_25[int(2)] = _S661;
        int _S662 = t_4 - int(3);
        bool _S663 = _S662 > int(0);
        int _S664;
        if(_S663)
        {
            _S664 = *(kernelContext_44->samples_0+(first_11 + uint((_S662 - int(1)) * stride_2)));
        }
        else
        {
            _S664 = int(0);
        }
        v_25[int(3)] = _S664;
        int _S665 = t_4 - int(4);
        bool _S666 = _S665 > int(0);
        int _S667;
        if(_S666)
        {
            _S667 = *(kernelContext_44->samples_0+(first_11 + uint((_S665 - int(1)) * stride_2)));
        }
        else
        {
            _S667 = int(0);
        }
        v_25[int(4)] = _S667;
        int _S668 = t_4 - int(5);
        bool _S669 = _S668 > int(0);
        int _S670;
        if(_S669)
        {
            _S670 = *(kernelContext_44->samples_0+(first_11 + uint((_S668 - int(1)) * stride_2)));
        }
        else
        {
            _S670 = int(0);
        }
        v_25[int(5)] = _S670;
        int _S671 = t_4 - int(6);
        bool _S672 = _S671 > int(0);
        int _S673;
        if(_S672)
        {
            _S673 = *(kernelContext_44->samples_0+(first_11 + uint((_S671 - int(1)) * stride_2)));
        }
        else
        {
            _S673 = int(0);
        }
        v_25[int(6)] = _S673;
        int _S674 = t_4 - int(7);
        bool _S675 = _S674 > int(0);
        int _S676;
        if(_S675)
        {
            _S676 = *(kernelContext_44->samples_0+(first_11 + uint((_S674 - int(1)) * stride_2)));
        }
        else
        {
            _S676 = int(0);
        }
        v_25[int(7)] = _S676;
        int to_8 = t_4 + count_5 - int(1);
        int _S677 = v_25[int(0)];
        bool _S678;
        if(_S654)
        {
            _S678 = t_4 < length_7;
        }
        else
        {
            _S678 = false;
        }
        int _S679;
        if(_S678)
        {
            int _S680 = cloud_line_at_0(&line_3, t_4, kernelContext_44);
            _S679 = _S680;
        }
        else
        {
            _S679 = int(0);
        }
        int r_17 = cloud_passes_next_0(&passes_3, t_4, _S677, _S679);
        bool _S681;
        if(to_8 >= int(0))
        {
            _S681 = to_8 < length_7;
        }
        else
        {
            _S681 = false;
        }
        if(_S681)
        {
            *(kernelContext_44->samples_0+(first_11 + uint(to_8 * stride_2))) = r_17;
        }
        int to_9 = _S656 + count_5 - int(1);
        int _S682 = v_25[int(1)];
        bool _S683;
        if(_S657)
        {
            _S683 = _S656 < length_7;
        }
        else
        {
            _S683 = false;
        }
        int _S684;
        if(_S683)
        {
            int _S685 = cloud_line_at_0(&line_3, _S656, kernelContext_44);
            _S684 = _S685;
        }
        else
        {
            _S684 = int(0);
        }
        int r_18 = cloud_passes_next_0(&passes_3, _S656, _S682, _S684);
        bool _S686;
        if(to_9 >= int(0))
        {
            _S686 = to_9 < length_7;
        }
        else
        {
            _S686 = false;
        }
        if(_S686)
        {
            *(kernelContext_44->samples_0+(first_11 + uint(to_9 * stride_2))) = r_18;
        }
        int to_10 = _S659 + count_5 - int(1);
        int _S687 = v_25[int(2)];
        bool _S688;
        if(_S660)
        {
            _S688 = _S659 < length_7;
        }
        else
        {
            _S688 = false;
        }
        int _S689;
        if(_S688)
        {
            int _S690 = cloud_line_at_0(&line_3, _S659, kernelContext_44);
            _S689 = _S690;
        }
        else
        {
            _S689 = int(0);
        }
        int r_19 = cloud_passes_next_0(&passes_3, _S659, _S687, _S689);
        bool _S691;
        if(to_10 >= int(0))
        {
            _S691 = to_10 < length_7;
        }
        else
        {
            _S691 = false;
        }
        if(_S691)
        {
            *(kernelContext_44->samples_0+(first_11 + uint(to_10 * stride_2))) = r_19;
        }
        int to_11 = _S662 + count_5 - int(1);
        int _S692 = v_25[int(3)];
        bool _S693;
        if(_S663)
        {
            _S693 = _S662 < length_7;
        }
        else
        {
            _S693 = false;
        }
        int _S694;
        if(_S693)
        {
            int _S695 = cloud_line_at_0(&line_3, _S662, kernelContext_44);
            _S694 = _S695;
        }
        else
        {
            _S694 = int(0);
        }
        int r_20 = cloud_passes_next_0(&passes_3, _S662, _S692, _S694);
        bool _S696;
        if(to_11 >= int(0))
        {
            _S696 = to_11 < length_7;
        }
        else
        {
            _S696 = false;
        }
        if(_S696)
        {
            *(kernelContext_44->samples_0+(first_11 + uint(to_11 * stride_2))) = r_20;
        }
        int to_12 = _S665 + count_5 - int(1);
        int _S697 = v_25[int(4)];
        bool _S698;
        if(_S666)
        {
            _S698 = _S665 < length_7;
        }
        else
        {
            _S698 = false;
        }
        int _S699;
        if(_S698)
        {
            int _S700 = cloud_line_at_0(&line_3, _S665, kernelContext_44);
            _S699 = _S700;
        }
        else
        {
            _S699 = int(0);
        }
        int r_21 = cloud_passes_next_0(&passes_3, _S665, _S697, _S699);
        bool _S701;
        if(to_12 >= int(0))
        {
            _S701 = to_12 < length_7;
        }
        else
        {
            _S701 = false;
        }
        if(_S701)
        {
            *(kernelContext_44->samples_0+(first_11 + uint(to_12 * stride_2))) = r_21;
        }
        int to_13 = _S668 + count_5 - int(1);
        int _S702 = v_25[int(5)];
        bool _S703;
        if(_S669)
        {
            _S703 = _S668 < length_7;
        }
        else
        {
            _S703 = false;
        }
        int _S704;
        if(_S703)
        {
            int _S705 = cloud_line_at_0(&line_3, _S668, kernelContext_44);
            _S704 = _S705;
        }
        else
        {
            _S704 = int(0);
        }
        int r_22 = cloud_passes_next_0(&passes_3, _S668, _S702, _S704);
        bool _S706;
        if(to_13 >= int(0))
        {
            _S706 = to_13 < length_7;
        }
        else
        {
            _S706 = false;
        }
        if(_S706)
        {
            *(kernelContext_44->samples_0+(first_11 + uint(to_13 * stride_2))) = r_22;
        }
        int to_14 = _S671 + count_5 - int(1);
        int _S707 = v_25[int(6)];
        bool _S708;
        if(_S672)
        {
            _S708 = _S671 < length_7;
        }
        else
        {
            _S708 = false;
        }
        int _S709;
        if(_S708)
        {
            int _S710 = cloud_line_at_0(&line_3, _S671, kernelContext_44);
            _S709 = _S710;
        }
        else
        {
            _S709 = int(0);
        }
        int r_23 = cloud_passes_next_0(&passes_3, _S671, _S707, _S709);
        bool _S711;
        if(to_14 >= int(0))
        {
            _S711 = to_14 < length_7;
        }
        else
        {
            _S711 = false;
        }
        if(_S711)
        {
            *(kernelContext_44->samples_0+(first_11 + uint(to_14 * stride_2))) = r_23;
        }
        int to_15 = _S674 + count_5 - int(1);
        int _S712 = v_25[int(7)];
        bool _S713;
        if(_S675)
        {
            _S713 = _S674 < length_7;
        }
        else
        {
            _S713 = false;
        }
        int _S714;
        if(_S713)
        {
            int _S715 = cloud_line_at_0(&line_3, _S674, kernelContext_44);
            _S714 = _S715;
        }
        else
        {
            _S714 = int(0);
        }
        int r_24 = cloud_passes_next_0(&passes_3, _S674, _S712, _S714);
        bool _S716;
        if(to_15 >= int(0))
        {
            _S716 = to_15 < length_7;
        }
        else
        {
            _S716 = false;
        }
        if(_S716)
        {
            *(kernelContext_44->samples_0+(first_11 + uint(to_15 * stride_2))) = r_24;
        }
        t_4 = t_4 - int(8);
    }
    return;
}

void shift_column_1(uint tile_10, uint first_12, int stride_3, int column_4, int shift_7, int count_6, KernelContext_0 thread* kernelContext_45)
{
    int length_8 = (kernelContext_45->tiles_0+tile_10)->paddedRows_0;
    cloud_line_0 _S717 = cloud_line_x24init_0(tile_10, true, column_4, shift_7, kernelContext_45);
    thread cloud_line_0 line_4 = _S717;
    thread cloud_passes_1 passes_4 = cloud_passes_x24init_1(count_6, length_8);
    int t_5 = length_8;
    for(;;)
    {
        if(t_5 > (- count_6))
        {
        }
        else
        {
            break;
        }
        thread array<int, int(8)> v_26;
        bool _S718 = t_5 > int(0);
        int _S719;
        if(_S718)
        {
            _S719 = *(kernelContext_45->samples_0+(first_12 + uint((t_5 - int(1)) * stride_3)));
        }
        else
        {
            _S719 = int(0);
        }
        v_26[int(0)] = _S719;
        int _S720 = t_5 - int(1);
        bool _S721 = _S720 > int(0);
        int _S722;
        if(_S721)
        {
            _S722 = *(kernelContext_45->samples_0+(first_12 + uint((_S720 - int(1)) * stride_3)));
        }
        else
        {
            _S722 = int(0);
        }
        v_26[int(1)] = _S722;
        int _S723 = t_5 - int(2);
        bool _S724 = _S723 > int(0);
        int _S725;
        if(_S724)
        {
            _S725 = *(kernelContext_45->samples_0+(first_12 + uint((_S723 - int(1)) * stride_3)));
        }
        else
        {
            _S725 = int(0);
        }
        v_26[int(2)] = _S725;
        int _S726 = t_5 - int(3);
        bool _S727 = _S726 > int(0);
        int _S728;
        if(_S727)
        {
            _S728 = *(kernelContext_45->samples_0+(first_12 + uint((_S726 - int(1)) * stride_3)));
        }
        else
        {
            _S728 = int(0);
        }
        v_26[int(3)] = _S728;
        int _S729 = t_5 - int(4);
        bool _S730 = _S729 > int(0);
        int _S731;
        if(_S730)
        {
            _S731 = *(kernelContext_45->samples_0+(first_12 + uint((_S729 - int(1)) * stride_3)));
        }
        else
        {
            _S731 = int(0);
        }
        v_26[int(4)] = _S731;
        int _S732 = t_5 - int(5);
        bool _S733 = _S732 > int(0);
        int _S734;
        if(_S733)
        {
            _S734 = *(kernelContext_45->samples_0+(first_12 + uint((_S732 - int(1)) * stride_3)));
        }
        else
        {
            _S734 = int(0);
        }
        v_26[int(5)] = _S734;
        int _S735 = t_5 - int(6);
        bool _S736 = _S735 > int(0);
        int _S737;
        if(_S736)
        {
            _S737 = *(kernelContext_45->samples_0+(first_12 + uint((_S735 - int(1)) * stride_3)));
        }
        else
        {
            _S737 = int(0);
        }
        v_26[int(6)] = _S737;
        int _S738 = t_5 - int(7);
        bool _S739 = _S738 > int(0);
        int _S740;
        if(_S739)
        {
            _S740 = *(kernelContext_45->samples_0+(first_12 + uint((_S738 - int(1)) * stride_3)));
        }
        else
        {
            _S740 = int(0);
        }
        v_26[int(7)] = _S740;
        int to_16 = t_5 + count_6 - int(1);
        int _S741 = v_26[int(0)];
        bool _S742;
        if(_S718)
        {
            _S742 = t_5 < length_8;
        }
        else
        {
            _S742 = false;
        }
        int _S743;
        if(_S742)
        {
            int _S744 = cloud_line_at_0(&line_4, t_5, kernelContext_45);
            _S743 = _S744;
        }
        else
        {
            _S743 = int(0);
        }
        int r_25 = cloud_passes_next_1(&passes_4, t_5, _S741, _S743);
        bool _S745;
        if(to_16 >= int(0))
        {
            _S745 = to_16 < length_8;
        }
        else
        {
            _S745 = false;
        }
        if(_S745)
        {
            *(kernelContext_45->samples_0+(first_12 + uint(to_16 * stride_3))) = r_25;
        }
        int to_17 = _S720 + count_6 - int(1);
        int _S746 = v_26[int(1)];
        bool _S747;
        if(_S721)
        {
            _S747 = _S720 < length_8;
        }
        else
        {
            _S747 = false;
        }
        int _S748;
        if(_S747)
        {
            int _S749 = cloud_line_at_0(&line_4, _S720, kernelContext_45);
            _S748 = _S749;
        }
        else
        {
            _S748 = int(0);
        }
        int r_26 = cloud_passes_next_1(&passes_4, _S720, _S746, _S748);
        bool _S750;
        if(to_17 >= int(0))
        {
            _S750 = to_17 < length_8;
        }
        else
        {
            _S750 = false;
        }
        if(_S750)
        {
            *(kernelContext_45->samples_0+(first_12 + uint(to_17 * stride_3))) = r_26;
        }
        int to_18 = _S723 + count_6 - int(1);
        int _S751 = v_26[int(2)];
        bool _S752;
        if(_S724)
        {
            _S752 = _S723 < length_8;
        }
        else
        {
            _S752 = false;
        }
        int _S753;
        if(_S752)
        {
            int _S754 = cloud_line_at_0(&line_4, _S723, kernelContext_45);
            _S753 = _S754;
        }
        else
        {
            _S753 = int(0);
        }
        int r_27 = cloud_passes_next_1(&passes_4, _S723, _S751, _S753);
        bool _S755;
        if(to_18 >= int(0))
        {
            _S755 = to_18 < length_8;
        }
        else
        {
            _S755 = false;
        }
        if(_S755)
        {
            *(kernelContext_45->samples_0+(first_12 + uint(to_18 * stride_3))) = r_27;
        }
        int to_19 = _S726 + count_6 - int(1);
        int _S756 = v_26[int(3)];
        bool _S757;
        if(_S727)
        {
            _S757 = _S726 < length_8;
        }
        else
        {
            _S757 = false;
        }
        int _S758;
        if(_S757)
        {
            int _S759 = cloud_line_at_0(&line_4, _S726, kernelContext_45);
            _S758 = _S759;
        }
        else
        {
            _S758 = int(0);
        }
        int r_28 = cloud_passes_next_1(&passes_4, _S726, _S756, _S758);
        bool _S760;
        if(to_19 >= int(0))
        {
            _S760 = to_19 < length_8;
        }
        else
        {
            _S760 = false;
        }
        if(_S760)
        {
            *(kernelContext_45->samples_0+(first_12 + uint(to_19 * stride_3))) = r_28;
        }
        int to_20 = _S729 + count_6 - int(1);
        int _S761 = v_26[int(4)];
        bool _S762;
        if(_S730)
        {
            _S762 = _S729 < length_8;
        }
        else
        {
            _S762 = false;
        }
        int _S763;
        if(_S762)
        {
            int _S764 = cloud_line_at_0(&line_4, _S729, kernelContext_45);
            _S763 = _S764;
        }
        else
        {
            _S763 = int(0);
        }
        int r_29 = cloud_passes_next_1(&passes_4, _S729, _S761, _S763);
        bool _S765;
        if(to_20 >= int(0))
        {
            _S765 = to_20 < length_8;
        }
        else
        {
            _S765 = false;
        }
        if(_S765)
        {
            *(kernelContext_45->samples_0+(first_12 + uint(to_20 * stride_3))) = r_29;
        }
        int to_21 = _S732 + count_6 - int(1);
        int _S766 = v_26[int(5)];
        bool _S767;
        if(_S733)
        {
            _S767 = _S732 < length_8;
        }
        else
        {
            _S767 = false;
        }
        int _S768;
        if(_S767)
        {
            int _S769 = cloud_line_at_0(&line_4, _S732, kernelContext_45);
            _S768 = _S769;
        }
        else
        {
            _S768 = int(0);
        }
        int r_30 = cloud_passes_next_1(&passes_4, _S732, _S766, _S768);
        bool _S770;
        if(to_21 >= int(0))
        {
            _S770 = to_21 < length_8;
        }
        else
        {
            _S770 = false;
        }
        if(_S770)
        {
            *(kernelContext_45->samples_0+(first_12 + uint(to_21 * stride_3))) = r_30;
        }
        int to_22 = _S735 + count_6 - int(1);
        int _S771 = v_26[int(6)];
        bool _S772;
        if(_S736)
        {
            _S772 = _S735 < length_8;
        }
        else
        {
            _S772 = false;
        }
        int _S773;
        if(_S772)
        {
            int _S774 = cloud_line_at_0(&line_4, _S735, kernelContext_45);
            _S773 = _S774;
        }
        else
        {
            _S773 = int(0);
        }
        int r_31 = cloud_passes_next_1(&passes_4, _S735, _S771, _S773);
        bool _S775;
        if(to_22 >= int(0))
        {
            _S775 = to_22 < length_8;
        }
        else
        {
            _S775 = false;
        }
        if(_S775)
        {
            *(kernelContext_45->samples_0+(first_12 + uint(to_22 * stride_3))) = r_31;
        }
        int to_23 = _S738 + count_6 - int(1);
        int _S776 = v_26[int(7)];
        bool _S777;
        if(_S739)
        {
            _S777 = _S738 < length_8;
        }
        else
        {
            _S777 = false;
        }
        int _S778;
        if(_S777)
        {
            int _S779 = cloud_line_at_0(&line_4, _S738, kernelContext_45);
            _S778 = _S779;
        }
        else
        {
            _S778 = int(0);
        }
        int r_32 = cloud_passes_next_1(&passes_4, _S738, _S776, _S778);
        bool _S780;
        if(to_23 >= int(0))
        {
            _S780 = to_23 < length_8;
        }
        else
        {
            _S780 = false;
        }
        if(_S780)
        {
            *(kernelContext_45->samples_0+(first_12 + uint(to_23 * stride_3))) = r_32;
        }
        t_5 = t_5 - int(8);
    }
    return;
}

int rounded_0(int v_27, int n_5)
{
    int _S781;
    if(n_5 > int(0))
    {
        _S781 = (v_27 + (int(1) << uint(n_5 - int(1)))) >> uint(n_5);
    }
    else
    {
        _S781 = v_27 << uint(- n_5);
    }
    return _S781;
}

uint to_pixel_0(int v_28, int pixelShift_1, int minPixel_1, int maxPixel_1)
{
    return uint(clamp(rounded_0(v_28, pixelShift_1), minPixel_1, maxPixel_1));
}

void store_pixel_0(uint tile_11, uint band_0, int y_13, int x_8, uint v_29, KernelContext_0 thread* kernelContext_46)
{
    int cols_6 = (kernelContext_46->tiles_0+tile_11)->tensorCols_0;
    int top_2 = (kernelContext_46->tiles_0+tile_11)->top_0 + y_13 * (kernelContext_46->tiles_0+tile_11)->repeat_0;
    int left_7 = (kernelContext_46->tiles_0+tile_11)->left_0 + x_8 * (kernelContext_46->tiles_0+tile_11)->repeat_0;
    int _S782 = min(top_2 + (kernelContext_46->tiles_0+tile_11)->repeat_0, (kernelContext_46->tiles_0+tile_11)->tensorRows_0);
    int _S783 = min(left_7 + (kernelContext_46->tiles_0+tile_11)->repeat_0, (kernelContext_46->tiles_0+tile_11)->tensorCols_0);
    int row_9 = max(top_2, int(0));
    for(;;)
    {
        if(row_9 < _S782)
        {
        }
        else
        {
            break;
        }
        int col_2 = max(left_7, int(0));
        for(;;)
        {
            if(col_2 < _S783)
            {
            }
            else
            {
                break;
            }
            *(kernelContext_46->output_0+((kernelContext_46->tiles_0+tile_11)->plane_0[band_0] + uint(row_9) * uint(cols_6) + uint(col_2))) = ushort(v_29);
            col_2 = col_2 + int(1);
        }
        row_9 = row_9 + int(1);
    }
    return;
}

void mix_part_0(uint tile_12, uint first_13, uint i_11, KernelContext_0 thread* kernelContext_47)
{
    int _S784 = (kernelContext_47->tiles_0+tile_12)->components_1;
    int _S785 = (kernelContext_47->tiles_0+tile_12)->bands_0;
    int rows_7 = (kernelContext_47->tiles_0+tile_12)->rows_1;
    int cols_7 = (kernelContext_47->tiles_0+tile_12)->cols_1;
    int paddedCols_1 = (kernelContext_47->tiles_0+tile_12)->paddedCols_0;
    uint area_3 = uint((kernelContext_47->tiles_0+tile_12)->paddedRows_0 * (kernelContext_47->tiles_0+tile_12)->paddedCols_0);
    uint _S786 = (kernelContext_47->tiles_0+tile_12)->depthStart_0[int(0)];
    int _S787 = (kernelContext_47->tiles_0+tile_12)->pixelShift_0;
    int _S788 = (kernelContext_47->tiles_0+tile_12)->minPixel_0;
    int _S789 = (kernelContext_47->tiles_0+tile_12)->maxPixel_0;
    bool _S790 = ((kernelContext_47->tiles_0+tile_12)->aligned_0) != int(0);
    uint _S791 = min(first_13 + 4096U, area_3);
    int window_1 = int((kernelContext_47->tiles_0+tile_12)->window_0);
    int _S792 = window_1 | int(1);
    int reducedCols_1 = (kernelContext_47->tiles_0+tile_12)->cols_1 + _S792 - int(1);
    uint _S793 = uint(((kernelContext_47->tiles_0+tile_12)->rows_1 + _S792 - int(1)) * reducedCols_1);
    thread array<int, int(8)> mean_1;
    thread array<uint, int(8)> from_4;
    uint n_6;
    if(((((kernelContext_47->tiles_0+tile_12)->filtered_0[int(0)]) >> 0U) & 1U) != 0U)
    {
        n_6 = (kernelContext_47->tiles_0+tile_12)->coefs_0;
    }
    else
    {
        n_6 = _S786;
    }
    from_4[0U] = n_6;
    mean_1[0U] = (kernelContext_47->tiles_0+tile_12)->mean_0[0U];
    if(((((kernelContext_47->tiles_0+tile_12)->filtered_0[int(0)]) >> 1U) & 1U) != 0U)
    {
        n_6 = (kernelContext_47->tiles_0+tile_12)->coefs_0;
    }
    else
    {
        n_6 = _S786;
    }
    from_4[1U] = area_3 + n_6;
    mean_1[1U] = (kernelContext_47->tiles_0+tile_12)->mean_0[1U];
    uint _S794 = 2U * area_3;
    if(((((kernelContext_47->tiles_0+tile_12)->filtered_0[int(0)]) >> 2U) & 1U) != 0U)
    {
        n_6 = (kernelContext_47->tiles_0+tile_12)->coefs_0;
    }
    else
    {
        n_6 = _S786;
    }
    from_4[2U] = _S794 + n_6;
    mean_1[2U] = (kernelContext_47->tiles_0+tile_12)->mean_0[2U];
    uint _S795 = 3U * area_3;
    if(((((kernelContext_47->tiles_0+tile_12)->filtered_0[int(0)]) >> 3U) & 1U) != 0U)
    {
        n_6 = (kernelContext_47->tiles_0+tile_12)->coefs_0;
    }
    else
    {
        n_6 = _S786;
    }
    from_4[3U] = _S795 + n_6;
    mean_1[3U] = (kernelContext_47->tiles_0+tile_12)->mean_0[3U];
    uint _S796 = 4U * area_3;
    if(((((kernelContext_47->tiles_0+tile_12)->filtered_0[int(0)]) >> 4U) & 1U) != 0U)
    {
        n_6 = (kernelContext_47->tiles_0+tile_12)->coefs_0;
    }
    else
    {
        n_6 = _S786;
    }
    from_4[4U] = _S796 + n_6;
    mean_1[4U] = (kernelContext_47->tiles_0+tile_12)->mean_0[4U];
    uint _S797 = 5U * area_3;
    if(((((kernelContext_47->tiles_0+tile_12)->filtered_0[int(0)]) >> 5U) & 1U) != 0U)
    {
        n_6 = (kernelContext_47->tiles_0+tile_12)->coefs_0;
    }
    else
    {
        n_6 = _S786;
    }
    from_4[5U] = _S797 + n_6;
    mean_1[5U] = (kernelContext_47->tiles_0+tile_12)->mean_0[5U];
    uint _S798 = 6U * area_3;
    if(((((kernelContext_47->tiles_0+tile_12)->filtered_0[int(0)]) >> 6U) & 1U) != 0U)
    {
        n_6 = (kernelContext_47->tiles_0+tile_12)->coefs_0;
    }
    else
    {
        n_6 = _S786;
    }
    from_4[6U] = _S798 + n_6;
    mean_1[6U] = (kernelContext_47->tiles_0+tile_12)->mean_0[6U];
    uint _S799 = 7U * area_3;
    if(((((kernelContext_47->tiles_0+tile_12)->filtered_0[int(0)]) >> 7U) & 1U) != 0U)
    {
        n_6 = (kernelContext_47->tiles_0+tile_12)->coefs_0;
    }
    else
    {
        n_6 = _S786;
    }
    from_4[7U] = _S799 + n_6;
    mean_1[7U] = (kernelContext_47->tiles_0+tile_12)->mean_0[7U];
    n_6 = first_13 + i_11;
    for(;;)
    {
        if(n_6 < _S791)
        {
        }
        else
        {
            break;
        }
        uint _S800 = uint(paddedCols_1);
        uint _S801 = n_6 / _S800;
        int y_14 = int(_S801);
        uint _S802 = n_6 % _S800;
        int x_9 = int(_S802);
        bool _S803;
        if(!_S790)
        {
            if(y_14 >= rows_7)
            {
                _S803 = true;
            }
            else
            {
                _S803 = x_9 >= cols_7;
            }
        }
        else
        {
            _S803 = false;
        }
        if(_S803)
        {
            n_6 = n_6 + 256U;
            continue;
        }
        thread array<int, int(8)> component_0;
        thread array<int, int(8)> mixed_5;
        uint _S804 = uint(_S784);
        int _S805;
        if(0U < _S804)
        {
            _S805 = *(kernelContext_47->samples_0+(from_4[0U] + n_6));
        }
        else
        {
            _S805 = int(0);
        }
        component_0[0U] = _S805;
        int _S806;
        if(1U < _S804)
        {
            _S806 = *(kernelContext_47->samples_0+(from_4[1U] + n_6));
        }
        else
        {
            _S806 = int(0);
        }
        component_0[1U] = _S806;
        int _S807;
        if(2U < _S804)
        {
            _S807 = *(kernelContext_47->samples_0+(from_4[2U] + n_6));
        }
        else
        {
            _S807 = int(0);
        }
        component_0[2U] = _S807;
        int _S808;
        if(3U < _S804)
        {
            _S808 = *(kernelContext_47->samples_0+(from_4[3U] + n_6));
        }
        else
        {
            _S808 = int(0);
        }
        component_0[3U] = _S808;
        int _S809;
        if(4U < _S804)
        {
            _S809 = *(kernelContext_47->samples_0+(from_4[4U] + n_6));
        }
        else
        {
            _S809 = int(0);
        }
        component_0[4U] = _S809;
        int _S810;
        if(5U < _S804)
        {
            _S810 = *(kernelContext_47->samples_0+(from_4[5U] + n_6));
        }
        else
        {
            _S810 = int(0);
        }
        component_0[5U] = _S810;
        int _S811;
        if(6U < _S804)
        {
            _S811 = *(kernelContext_47->samples_0+(from_4[6U] + n_6));
        }
        else
        {
            _S811 = int(0);
        }
        component_0[6U] = _S811;
        int _S812;
        if(7U < _S804)
        {
            _S812 = *(kernelContext_47->samples_0+(from_4[7U] + n_6));
        }
        else
        {
            _S812 = int(0);
        }
        component_0[7U] = _S812;
        int4 _S813 = int4(*(kernelContext_47->matrices_0+(kernelContext_47->tiles_0+tile_12)->mix_0)) ;
        int _S814 = pick_0(_S813, 0U);
        int _S815 = pick_0(_S813, 1U);
        int _S816 = pick_0(_S813, 2U);
        int _S817 = pick_0(_S813, 3U);
        int4 _S818 = int4(*(kernelContext_47->matrices_0+((kernelContext_47->tiles_0+tile_12)->mix_0 + 1U))) ;
        int _S819 = pick_0(_S818, 0U);
        int _S820 = pick_0(_S818, 1U);
        int _S821 = pick_0(_S818, 2U);
        int _S822 = pick_0(_S818, 3U);
        mixed_5[0U] = _S814 * ((component_0[0U]) >> 14U) + _S815 * ((component_0[1U]) >> 14U) + _S816 * ((component_0[2U]) >> 14U) + _S817 * ((component_0[3U]) >> 14U) + _S819 * ((component_0[4U]) >> 14U) + _S820 * ((component_0[5U]) >> 14U) + _S821 * ((component_0[6U]) >> 14U) + _S822 * ((component_0[7U]) >> 14U) + ((int(8192) + _S814 * ((component_0[0U]) & int(16383)) + _S815 * ((component_0[1U]) & int(16383)) + _S816 * ((component_0[2U]) & int(16383)) + _S817 * ((component_0[3U]) & int(16383)) + _S819 * ((component_0[4U]) & int(16383)) + _S820 * ((component_0[5U]) & int(16383)) + _S821 * ((component_0[6U]) & int(16383)) + _S822 * ((component_0[7U]) & int(16383))) >> 14U) + mean_1[0U];
        int4 _S823 = int4(*(kernelContext_47->matrices_0+((kernelContext_47->tiles_0+tile_12)->mix_0 + 2U))) ;
        int _S824 = pick_0(_S823, 0U);
        int _S825 = pick_0(_S823, 1U);
        int _S826 = pick_0(_S823, 2U);
        int _S827 = pick_0(_S823, 3U);
        int4 _S828 = int4(*(kernelContext_47->matrices_0+((kernelContext_47->tiles_0+tile_12)->mix_0 + 2U + 1U))) ;
        int _S829 = pick_0(_S828, 0U);
        int _S830 = pick_0(_S828, 1U);
        int _S831 = pick_0(_S828, 2U);
        int _S832 = pick_0(_S828, 3U);
        mixed_5[1U] = _S824 * ((component_0[0U]) >> 14U) + _S825 * ((component_0[1U]) >> 14U) + _S826 * ((component_0[2U]) >> 14U) + _S827 * ((component_0[3U]) >> 14U) + _S829 * ((component_0[4U]) >> 14U) + _S830 * ((component_0[5U]) >> 14U) + _S831 * ((component_0[6U]) >> 14U) + _S832 * ((component_0[7U]) >> 14U) + ((int(8192) + _S824 * ((component_0[0U]) & int(16383)) + _S825 * ((component_0[1U]) & int(16383)) + _S826 * ((component_0[2U]) & int(16383)) + _S827 * ((component_0[3U]) & int(16383)) + _S829 * ((component_0[4U]) & int(16383)) + _S830 * ((component_0[5U]) & int(16383)) + _S831 * ((component_0[6U]) & int(16383)) + _S832 * ((component_0[7U]) & int(16383))) >> 14U) + mean_1[1U];
        int4 _S833 = int4(*(kernelContext_47->matrices_0+((kernelContext_47->tiles_0+tile_12)->mix_0 + 4U))) ;
        int _S834 = pick_0(_S833, 0U);
        int _S835 = pick_0(_S833, 1U);
        int _S836 = pick_0(_S833, 2U);
        int _S837 = pick_0(_S833, 3U);
        int4 _S838 = int4(*(kernelContext_47->matrices_0+((kernelContext_47->tiles_0+tile_12)->mix_0 + 4U + 1U))) ;
        int _S839 = pick_0(_S838, 0U);
        int _S840 = pick_0(_S838, 1U);
        int _S841 = pick_0(_S838, 2U);
        int _S842 = pick_0(_S838, 3U);
        mixed_5[2U] = _S834 * ((component_0[0U]) >> 14U) + _S835 * ((component_0[1U]) >> 14U) + _S836 * ((component_0[2U]) >> 14U) + _S837 * ((component_0[3U]) >> 14U) + _S839 * ((component_0[4U]) >> 14U) + _S840 * ((component_0[5U]) >> 14U) + _S841 * ((component_0[6U]) >> 14U) + _S842 * ((component_0[7U]) >> 14U) + ((int(8192) + _S834 * ((component_0[0U]) & int(16383)) + _S835 * ((component_0[1U]) & int(16383)) + _S836 * ((component_0[2U]) & int(16383)) + _S837 * ((component_0[3U]) & int(16383)) + _S839 * ((component_0[4U]) & int(16383)) + _S840 * ((component_0[5U]) & int(16383)) + _S841 * ((component_0[6U]) & int(16383)) + _S842 * ((component_0[7U]) & int(16383))) >> 14U) + mean_1[2U];
        int4 _S843 = int4(*(kernelContext_47->matrices_0+((kernelContext_47->tiles_0+tile_12)->mix_0 + 6U))) ;
        int _S844 = pick_0(_S843, 0U);
        int _S845 = pick_0(_S843, 1U);
        int _S846 = pick_0(_S843, 2U);
        int _S847 = pick_0(_S843, 3U);
        int4 _S848 = int4(*(kernelContext_47->matrices_0+((kernelContext_47->tiles_0+tile_12)->mix_0 + 6U + 1U))) ;
        int _S849 = pick_0(_S848, 0U);
        int _S850 = pick_0(_S848, 1U);
        int _S851 = pick_0(_S848, 2U);
        int _S852 = pick_0(_S848, 3U);
        mixed_5[3U] = _S844 * ((component_0[0U]) >> 14U) + _S845 * ((component_0[1U]) >> 14U) + _S846 * ((component_0[2U]) >> 14U) + _S847 * ((component_0[3U]) >> 14U) + _S849 * ((component_0[4U]) >> 14U) + _S850 * ((component_0[5U]) >> 14U) + _S851 * ((component_0[6U]) >> 14U) + _S852 * ((component_0[7U]) >> 14U) + ((int(8192) + _S844 * ((component_0[0U]) & int(16383)) + _S845 * ((component_0[1U]) & int(16383)) + _S846 * ((component_0[2U]) & int(16383)) + _S847 * ((component_0[3U]) & int(16383)) + _S849 * ((component_0[4U]) & int(16383)) + _S850 * ((component_0[5U]) & int(16383)) + _S851 * ((component_0[6U]) & int(16383)) + _S852 * ((component_0[7U]) & int(16383))) >> 14U) + mean_1[3U];
        int4 _S853 = int4(*(kernelContext_47->matrices_0+((kernelContext_47->tiles_0+tile_12)->mix_0 + 8U))) ;
        int _S854 = pick_0(_S853, 0U);
        int _S855 = pick_0(_S853, 1U);
        int _S856 = pick_0(_S853, 2U);
        int _S857 = pick_0(_S853, 3U);
        int4 _S858 = int4(*(kernelContext_47->matrices_0+((kernelContext_47->tiles_0+tile_12)->mix_0 + 8U + 1U))) ;
        int _S859 = pick_0(_S858, 0U);
        int _S860 = pick_0(_S858, 1U);
        int _S861 = pick_0(_S858, 2U);
        int _S862 = pick_0(_S858, 3U);
        mixed_5[4U] = _S854 * ((component_0[0U]) >> 14U) + _S855 * ((component_0[1U]) >> 14U) + _S856 * ((component_0[2U]) >> 14U) + _S857 * ((component_0[3U]) >> 14U) + _S859 * ((component_0[4U]) >> 14U) + _S860 * ((component_0[5U]) >> 14U) + _S861 * ((component_0[6U]) >> 14U) + _S862 * ((component_0[7U]) >> 14U) + ((int(8192) + _S854 * ((component_0[0U]) & int(16383)) + _S855 * ((component_0[1U]) & int(16383)) + _S856 * ((component_0[2U]) & int(16383)) + _S857 * ((component_0[3U]) & int(16383)) + _S859 * ((component_0[4U]) & int(16383)) + _S860 * ((component_0[5U]) & int(16383)) + _S861 * ((component_0[6U]) & int(16383)) + _S862 * ((component_0[7U]) & int(16383))) >> 14U) + mean_1[4U];
        int4 _S863 = int4(*(kernelContext_47->matrices_0+((kernelContext_47->tiles_0+tile_12)->mix_0 + 10U))) ;
        int _S864 = pick_0(_S863, 0U);
        int _S865 = pick_0(_S863, 1U);
        int _S866 = pick_0(_S863, 2U);
        int _S867 = pick_0(_S863, 3U);
        int4 _S868 = int4(*(kernelContext_47->matrices_0+((kernelContext_47->tiles_0+tile_12)->mix_0 + 10U + 1U))) ;
        int _S869 = pick_0(_S868, 0U);
        int _S870 = pick_0(_S868, 1U);
        int _S871 = pick_0(_S868, 2U);
        int _S872 = pick_0(_S868, 3U);
        mixed_5[5U] = _S864 * ((component_0[0U]) >> 14U) + _S865 * ((component_0[1U]) >> 14U) + _S866 * ((component_0[2U]) >> 14U) + _S867 * ((component_0[3U]) >> 14U) + _S869 * ((component_0[4U]) >> 14U) + _S870 * ((component_0[5U]) >> 14U) + _S871 * ((component_0[6U]) >> 14U) + _S872 * ((component_0[7U]) >> 14U) + ((int(8192) + _S864 * ((component_0[0U]) & int(16383)) + _S865 * ((component_0[1U]) & int(16383)) + _S866 * ((component_0[2U]) & int(16383)) + _S867 * ((component_0[3U]) & int(16383)) + _S869 * ((component_0[4U]) & int(16383)) + _S870 * ((component_0[5U]) & int(16383)) + _S871 * ((component_0[6U]) & int(16383)) + _S872 * ((component_0[7U]) & int(16383))) >> 14U) + mean_1[5U];
        int4 _S873 = int4(*(kernelContext_47->matrices_0+((kernelContext_47->tiles_0+tile_12)->mix_0 + 12U))) ;
        int _S874 = pick_0(_S873, 0U);
        int _S875 = pick_0(_S873, 1U);
        int _S876 = pick_0(_S873, 2U);
        int _S877 = pick_0(_S873, 3U);
        int4 _S878 = int4(*(kernelContext_47->matrices_0+((kernelContext_47->tiles_0+tile_12)->mix_0 + 12U + 1U))) ;
        int _S879 = pick_0(_S878, 0U);
        int _S880 = pick_0(_S878, 1U);
        int _S881 = pick_0(_S878, 2U);
        int _S882 = pick_0(_S878, 3U);
        mixed_5[6U] = _S874 * ((component_0[0U]) >> 14U) + _S875 * ((component_0[1U]) >> 14U) + _S876 * ((component_0[2U]) >> 14U) + _S877 * ((component_0[3U]) >> 14U) + _S879 * ((component_0[4U]) >> 14U) + _S880 * ((component_0[5U]) >> 14U) + _S881 * ((component_0[6U]) >> 14U) + _S882 * ((component_0[7U]) >> 14U) + ((int(8192) + _S874 * ((component_0[0U]) & int(16383)) + _S875 * ((component_0[1U]) & int(16383)) + _S876 * ((component_0[2U]) & int(16383)) + _S877 * ((component_0[3U]) & int(16383)) + _S879 * ((component_0[4U]) & int(16383)) + _S880 * ((component_0[5U]) & int(16383)) + _S881 * ((component_0[6U]) & int(16383)) + _S882 * ((component_0[7U]) & int(16383))) >> 14U) + mean_1[6U];
        int4 _S883 = int4(*(kernelContext_47->matrices_0+((kernelContext_47->tiles_0+tile_12)->mix_0 + 14U))) ;
        int _S884 = pick_0(_S883, 0U);
        int _S885 = pick_0(_S883, 1U);
        int _S886 = pick_0(_S883, 2U);
        int _S887 = pick_0(_S883, 3U);
        int4 _S888 = int4(*(kernelContext_47->matrices_0+((kernelContext_47->tiles_0+tile_12)->mix_0 + 14U + 1U))) ;
        int _S889 = pick_0(_S888, 0U);
        int _S890 = pick_0(_S888, 1U);
        int _S891 = pick_0(_S888, 2U);
        int _S892 = pick_0(_S888, 3U);
        mixed_5[7U] = _S884 * ((component_0[0U]) >> 14U) + _S885 * ((component_0[1U]) >> 14U) + _S886 * ((component_0[2U]) >> 14U) + _S887 * ((component_0[3U]) >> 14U) + _S889 * ((component_0[4U]) >> 14U) + _S890 * ((component_0[5U]) >> 14U) + _S891 * ((component_0[6U]) >> 14U) + _S892 * ((component_0[7U]) >> 14U) + ((int(8192) + _S884 * ((component_0[0U]) & int(16383)) + _S885 * ((component_0[1U]) & int(16383)) + _S886 * ((component_0[2U]) & int(16383)) + _S887 * ((component_0[3U]) & int(16383)) + _S889 * ((component_0[4U]) & int(16383)) + _S890 * ((component_0[5U]) & int(16383)) + _S891 * ((component_0[6U]) & int(16383)) + _S892 * ((component_0[7U]) & int(16383))) >> 14U) + mean_1[7U];
        if(window_1 != int(0))
        {
            thread array<int, int(8)> sum_7;
            sum_7[0U] = int(256);
            sum_7[1U] = int(256);
            sum_7[2U] = int(256);
            sum_7[3U] = int(256);
            sum_7[4U] = int(256);
            sum_7[5U] = int(256);
            sum_7[6U] = int(256);
            sum_7[7U] = int(256);
            uint _S893 = (kernelContext_47->tiles_0+tile_12)->reduced_0 + uint(min(y_14, rows_7 - int(1)) * reducedCols_1) + uint(min(x_9, cols_7 - int(1)));
            uint r_33 = 0U;
            uint w_2 = (kernelContext_47->tiles_0+tile_12)->refWeights_0;
            for(;;)
            {
                if(r_33 < ((kernelContext_47->tiles_0+tile_12)->refs_0))
                {
                }
                else
                {
                    break;
                }
                int dy_0 = int(0);
                for(;;)
                {
                    if(dy_0 < window_1)
                    {
                    }
                    else
                    {
                        break;
                    }
                    int dx_0 = int(0);
                    uint w_3 = w_2;
                    for(;;)
                    {
                        if(dx_0 < window_1)
                        {
                        }
                        else
                        {
                            break;
                        }
                        int _S894 = int(*(kernelContext_47->reduced_2+(_S893 + r_33 * _S793 + uint(dy_0 * reducedCols_1) + uint(dx_0))));
                        uint4 _S895 = uint4(*(kernelContext_47->refWeights_1+w_3)) ;
                        int4 _S896 = int4(_S895);
                        int two_0 = pick_0(_S896, 0U);
                        sum_7[0U] = sum_7[0U] + ((two_0 << 16U) >> 16U) * _S894;
                        sum_7[1U] = sum_7[1U] + (two_0 >> 16U) * _S894;
                        int two_1 = pick_0(_S896, 1U);
                        sum_7[2U] = sum_7[2U] + ((two_1 << 16U) >> 16U) * _S894;
                        sum_7[3U] = sum_7[3U] + (two_1 >> 16U) * _S894;
                        int two_2 = pick_0(_S896, 2U);
                        sum_7[4U] = sum_7[4U] + ((two_2 << 16U) >> 16U) * _S894;
                        sum_7[5U] = sum_7[5U] + (two_2 >> 16U) * _S894;
                        int two_3 = pick_0(_S896, 3U);
                        sum_7[6U] = sum_7[6U] + ((two_3 << 16U) >> 16U) * _S894;
                        sum_7[7U] = sum_7[7U] + (two_3 >> 16U) * _S894;
                        uint w_4 = w_3 + 1U;
                        dx_0 = dx_0 + int(1);
                        w_3 = w_4;
                    }
                    dy_0 = dy_0 + int(1);
                    w_2 = w_3;
                }
                r_33 = r_33 + 1U;
            }
            int _S897 = - _S787;
            mixed_5[0U] = mixed_5[0U] + rounded_0((sum_7[0U]) >> 9U, _S897);
            mixed_5[1U] = mixed_5[1U] + rounded_0((sum_7[1U]) >> 9U, _S897);
            mixed_5[2U] = mixed_5[2U] + rounded_0((sum_7[2U]) >> 9U, _S897);
            mixed_5[3U] = mixed_5[3U] + rounded_0((sum_7[3U]) >> 9U, _S897);
            mixed_5[4U] = mixed_5[4U] + rounded_0((sum_7[4U]) >> 9U, _S897);
            mixed_5[5U] = mixed_5[5U] + rounded_0((sum_7[5U]) >> 9U, _S897);
            mixed_5[6U] = mixed_5[6U] + rounded_0((sum_7[6U]) >> 9U, _S897);
            mixed_5[7U] = mixed_5[7U] + rounded_0((sum_7[7U]) >> 9U, _S897);
        }
        uint _S898 = uint(_S785);
        if(0U < _S898)
        {
            if(_S790)
            {
                *(kernelContext_47->samples_0+(_S786 + n_6)) = mixed_5[0U];
            }
            else
            {
                store_pixel_0(tile_12, 0U, y_14, x_9, to_pixel_0(mixed_5[0U], _S787, _S788, _S789), kernelContext_47);
            }
        }
        if(1U < _S898)
        {
            if(_S790)
            {
                *(kernelContext_47->samples_0+(_S786 + area_3 + n_6)) = mixed_5[1U];
            }
            else
            {
                store_pixel_0(tile_12, 1U, y_14, x_9, to_pixel_0(mixed_5[1U], _S787, _S788, _S789), kernelContext_47);
            }
        }
        if(2U < _S898)
        {
            if(_S790)
            {
                *(kernelContext_47->samples_0+(_S786 + _S794 + n_6)) = mixed_5[2U];
            }
            else
            {
                store_pixel_0(tile_12, 2U, y_14, x_9, to_pixel_0(mixed_5[2U], _S787, _S788, _S789), kernelContext_47);
            }
        }
        if(3U < _S898)
        {
            if(_S790)
            {
                *(kernelContext_47->samples_0+(_S786 + _S795 + n_6)) = mixed_5[3U];
            }
            else
            {
                store_pixel_0(tile_12, 3U, y_14, x_9, to_pixel_0(mixed_5[3U], _S787, _S788, _S789), kernelContext_47);
            }
        }
        if(4U < _S898)
        {
            if(_S790)
            {
                *(kernelContext_47->samples_0+(_S786 + _S796 + n_6)) = mixed_5[4U];
            }
            else
            {
                store_pixel_0(tile_12, 4U, y_14, x_9, to_pixel_0(mixed_5[4U], _S787, _S788, _S789), kernelContext_47);
            }
        }
        if(5U < _S898)
        {
            if(_S790)
            {
                *(kernelContext_47->samples_0+(_S786 + _S797 + n_6)) = mixed_5[5U];
            }
            else
            {
                store_pixel_0(tile_12, 5U, y_14, x_9, to_pixel_0(mixed_5[5U], _S787, _S788, _S789), kernelContext_47);
            }
        }
        if(6U < _S898)
        {
            if(_S790)
            {
                *(kernelContext_47->samples_0+(_S786 + _S798 + n_6)) = mixed_5[6U];
            }
            else
            {
                store_pixel_0(tile_12, 6U, y_14, x_9, to_pixel_0(mixed_5[6U], _S787, _S788, _S789), kernelContext_47);
            }
        }
        if(7U < _S898)
        {
            if(_S790)
            {
                *(kernelContext_47->samples_0+(_S786 + _S799 + n_6)) = mixed_5[7U];
            }
            else
            {
                store_pixel_0(tile_12, 7U, y_14, x_9, to_pixel_0(mixed_5[7U], _S787, _S788, _S789), kernelContext_47);
            }
        }
        n_6 = n_6 + 256U;
    }
    return;
}

void mix_part_1(uint tile_13, uint first_14, uint i_12, KernelContext_0 thread* kernelContext_48)
{
    int _S899 = (kernelContext_48->tiles_0+tile_13)->components_1;
    int _S900 = (kernelContext_48->tiles_0+tile_13)->bands_0;
    int rows_8 = (kernelContext_48->tiles_0+tile_13)->rows_1;
    int cols_8 = (kernelContext_48->tiles_0+tile_13)->cols_1;
    int paddedCols_2 = (kernelContext_48->tiles_0+tile_13)->paddedCols_0;
    uint area_4 = uint((kernelContext_48->tiles_0+tile_13)->paddedRows_0 * (kernelContext_48->tiles_0+tile_13)->paddedCols_0);
    uint _S901 = (kernelContext_48->tiles_0+tile_13)->depthStart_0[int(0)];
    int _S902 = (kernelContext_48->tiles_0+tile_13)->pixelShift_0;
    int _S903 = (kernelContext_48->tiles_0+tile_13)->minPixel_0;
    int _S904 = (kernelContext_48->tiles_0+tile_13)->maxPixel_0;
    bool _S905 = ((kernelContext_48->tiles_0+tile_13)->aligned_0) != int(0);
    uint _S906 = min(first_14 + 4096U, area_4);
    int window_2 = int((kernelContext_48->tiles_0+tile_13)->window_0);
    int _S907 = window_2 | int(1);
    int reducedCols_2 = (kernelContext_48->tiles_0+tile_13)->cols_1 + _S907 - int(1);
    uint _S908 = uint(((kernelContext_48->tiles_0+tile_13)->rows_1 + _S907 - int(1)) * reducedCols_2);
    thread array<int, int(6)> mean_2;
    thread array<uint, int(6)> from_5;
    uint n_7;
    if(((((kernelContext_48->tiles_0+tile_13)->filtered_0[int(0)]) >> 0U) & 1U) != 0U)
    {
        n_7 = (kernelContext_48->tiles_0+tile_13)->coefs_0;
    }
    else
    {
        n_7 = _S901;
    }
    from_5[0U] = n_7;
    mean_2[0U] = (kernelContext_48->tiles_0+tile_13)->mean_0[0U];
    if(((((kernelContext_48->tiles_0+tile_13)->filtered_0[int(0)]) >> 1U) & 1U) != 0U)
    {
        n_7 = (kernelContext_48->tiles_0+tile_13)->coefs_0;
    }
    else
    {
        n_7 = _S901;
    }
    from_5[1U] = area_4 + n_7;
    mean_2[1U] = (kernelContext_48->tiles_0+tile_13)->mean_0[1U];
    uint _S909 = 2U * area_4;
    if(((((kernelContext_48->tiles_0+tile_13)->filtered_0[int(0)]) >> 2U) & 1U) != 0U)
    {
        n_7 = (kernelContext_48->tiles_0+tile_13)->coefs_0;
    }
    else
    {
        n_7 = _S901;
    }
    from_5[2U] = _S909 + n_7;
    mean_2[2U] = (kernelContext_48->tiles_0+tile_13)->mean_0[2U];
    uint _S910 = 3U * area_4;
    if(((((kernelContext_48->tiles_0+tile_13)->filtered_0[int(0)]) >> 3U) & 1U) != 0U)
    {
        n_7 = (kernelContext_48->tiles_0+tile_13)->coefs_0;
    }
    else
    {
        n_7 = _S901;
    }
    from_5[3U] = _S910 + n_7;
    mean_2[3U] = (kernelContext_48->tiles_0+tile_13)->mean_0[3U];
    uint _S911 = 4U * area_4;
    if(((((kernelContext_48->tiles_0+tile_13)->filtered_0[int(0)]) >> 4U) & 1U) != 0U)
    {
        n_7 = (kernelContext_48->tiles_0+tile_13)->coefs_0;
    }
    else
    {
        n_7 = _S901;
    }
    from_5[4U] = _S911 + n_7;
    mean_2[4U] = (kernelContext_48->tiles_0+tile_13)->mean_0[4U];
    uint _S912 = 5U * area_4;
    if(((((kernelContext_48->tiles_0+tile_13)->filtered_0[int(0)]) >> 5U) & 1U) != 0U)
    {
        n_7 = (kernelContext_48->tiles_0+tile_13)->coefs_0;
    }
    else
    {
        n_7 = _S901;
    }
    from_5[5U] = _S912 + n_7;
    mean_2[5U] = (kernelContext_48->tiles_0+tile_13)->mean_0[5U];
    n_7 = first_14 + i_12;
    for(;;)
    {
        if(n_7 < _S906)
        {
        }
        else
        {
            break;
        }
        uint _S913 = uint(paddedCols_2);
        uint _S914 = n_7 / _S913;
        int y_15 = int(_S914);
        uint _S915 = n_7 % _S913;
        int x_10 = int(_S915);
        bool _S916;
        if(!_S905)
        {
            if(y_15 >= rows_8)
            {
                _S916 = true;
            }
            else
            {
                _S916 = x_10 >= cols_8;
            }
        }
        else
        {
            _S916 = false;
        }
        if(_S916)
        {
            n_7 = n_7 + 256U;
            continue;
        }
        thread array<int, int(6)> component_1;
        thread array<int, int(6)> mixed_6;
        uint _S917 = uint(_S899);
        int _S918;
        if(0U < _S917)
        {
            _S918 = *(kernelContext_48->samples_0+(from_5[0U] + n_7));
        }
        else
        {
            _S918 = int(0);
        }
        component_1[0U] = _S918;
        int _S919;
        if(1U < _S917)
        {
            _S919 = *(kernelContext_48->samples_0+(from_5[1U] + n_7));
        }
        else
        {
            _S919 = int(0);
        }
        component_1[1U] = _S919;
        int _S920;
        if(2U < _S917)
        {
            _S920 = *(kernelContext_48->samples_0+(from_5[2U] + n_7));
        }
        else
        {
            _S920 = int(0);
        }
        component_1[2U] = _S920;
        int _S921;
        if(3U < _S917)
        {
            _S921 = *(kernelContext_48->samples_0+(from_5[3U] + n_7));
        }
        else
        {
            _S921 = int(0);
        }
        component_1[3U] = _S921;
        int _S922;
        if(4U < _S917)
        {
            _S922 = *(kernelContext_48->samples_0+(from_5[4U] + n_7));
        }
        else
        {
            _S922 = int(0);
        }
        component_1[4U] = _S922;
        int _S923;
        if(5U < _S917)
        {
            _S923 = *(kernelContext_48->samples_0+(from_5[5U] + n_7));
        }
        else
        {
            _S923 = int(0);
        }
        component_1[5U] = _S923;
        int4 _S924 = int4(*(kernelContext_48->matrices_0+(kernelContext_48->tiles_0+tile_13)->mix_0)) ;
        int _S925 = pick_0(_S924, 0U);
        int _S926 = pick_0(_S924, 1U);
        int _S927 = pick_0(_S924, 2U);
        int _S928 = pick_0(_S924, 3U);
        int4 _S929 = int4(*(kernelContext_48->matrices_0+((kernelContext_48->tiles_0+tile_13)->mix_0 + 1U))) ;
        int _S930 = pick_0(_S929, 0U);
        int _S931 = pick_0(_S929, 1U);
        mixed_6[0U] = _S925 * ((component_1[0U]) >> 14U) + _S926 * ((component_1[1U]) >> 14U) + _S927 * ((component_1[2U]) >> 14U) + _S928 * ((component_1[3U]) >> 14U) + _S930 * ((component_1[4U]) >> 14U) + _S931 * ((component_1[5U]) >> 14U) + ((int(8192) + _S925 * ((component_1[0U]) & int(16383)) + _S926 * ((component_1[1U]) & int(16383)) + _S927 * ((component_1[2U]) & int(16383)) + _S928 * ((component_1[3U]) & int(16383)) + _S930 * ((component_1[4U]) & int(16383)) + _S931 * ((component_1[5U]) & int(16383))) >> 14U) + mean_2[0U];
        int4 _S932 = int4(*(kernelContext_48->matrices_0+((kernelContext_48->tiles_0+tile_13)->mix_0 + 2U))) ;
        int _S933 = pick_0(_S932, 0U);
        int _S934 = pick_0(_S932, 1U);
        int _S935 = pick_0(_S932, 2U);
        int _S936 = pick_0(_S932, 3U);
        int4 _S937 = int4(*(kernelContext_48->matrices_0+((kernelContext_48->tiles_0+tile_13)->mix_0 + 2U + 1U))) ;
        int _S938 = pick_0(_S937, 0U);
        int _S939 = pick_0(_S937, 1U);
        mixed_6[1U] = _S933 * ((component_1[0U]) >> 14U) + _S934 * ((component_1[1U]) >> 14U) + _S935 * ((component_1[2U]) >> 14U) + _S936 * ((component_1[3U]) >> 14U) + _S938 * ((component_1[4U]) >> 14U) + _S939 * ((component_1[5U]) >> 14U) + ((int(8192) + _S933 * ((component_1[0U]) & int(16383)) + _S934 * ((component_1[1U]) & int(16383)) + _S935 * ((component_1[2U]) & int(16383)) + _S936 * ((component_1[3U]) & int(16383)) + _S938 * ((component_1[4U]) & int(16383)) + _S939 * ((component_1[5U]) & int(16383))) >> 14U) + mean_2[1U];
        int4 _S940 = int4(*(kernelContext_48->matrices_0+((kernelContext_48->tiles_0+tile_13)->mix_0 + 4U))) ;
        int _S941 = pick_0(_S940, 0U);
        int _S942 = pick_0(_S940, 1U);
        int _S943 = pick_0(_S940, 2U);
        int _S944 = pick_0(_S940, 3U);
        int4 _S945 = int4(*(kernelContext_48->matrices_0+((kernelContext_48->tiles_0+tile_13)->mix_0 + 4U + 1U))) ;
        int _S946 = pick_0(_S945, 0U);
        int _S947 = pick_0(_S945, 1U);
        mixed_6[2U] = _S941 * ((component_1[0U]) >> 14U) + _S942 * ((component_1[1U]) >> 14U) + _S943 * ((component_1[2U]) >> 14U) + _S944 * ((component_1[3U]) >> 14U) + _S946 * ((component_1[4U]) >> 14U) + _S947 * ((component_1[5U]) >> 14U) + ((int(8192) + _S941 * ((component_1[0U]) & int(16383)) + _S942 * ((component_1[1U]) & int(16383)) + _S943 * ((component_1[2U]) & int(16383)) + _S944 * ((component_1[3U]) & int(16383)) + _S946 * ((component_1[4U]) & int(16383)) + _S947 * ((component_1[5U]) & int(16383))) >> 14U) + mean_2[2U];
        int4 _S948 = int4(*(kernelContext_48->matrices_0+((kernelContext_48->tiles_0+tile_13)->mix_0 + 6U))) ;
        int _S949 = pick_0(_S948, 0U);
        int _S950 = pick_0(_S948, 1U);
        int _S951 = pick_0(_S948, 2U);
        int _S952 = pick_0(_S948, 3U);
        int4 _S953 = int4(*(kernelContext_48->matrices_0+((kernelContext_48->tiles_0+tile_13)->mix_0 + 6U + 1U))) ;
        int _S954 = pick_0(_S953, 0U);
        int _S955 = pick_0(_S953, 1U);
        mixed_6[3U] = _S949 * ((component_1[0U]) >> 14U) + _S950 * ((component_1[1U]) >> 14U) + _S951 * ((component_1[2U]) >> 14U) + _S952 * ((component_1[3U]) >> 14U) + _S954 * ((component_1[4U]) >> 14U) + _S955 * ((component_1[5U]) >> 14U) + ((int(8192) + _S949 * ((component_1[0U]) & int(16383)) + _S950 * ((component_1[1U]) & int(16383)) + _S951 * ((component_1[2U]) & int(16383)) + _S952 * ((component_1[3U]) & int(16383)) + _S954 * ((component_1[4U]) & int(16383)) + _S955 * ((component_1[5U]) & int(16383))) >> 14U) + mean_2[3U];
        int4 _S956 = int4(*(kernelContext_48->matrices_0+((kernelContext_48->tiles_0+tile_13)->mix_0 + 8U))) ;
        int _S957 = pick_0(_S956, 0U);
        int _S958 = pick_0(_S956, 1U);
        int _S959 = pick_0(_S956, 2U);
        int _S960 = pick_0(_S956, 3U);
        int4 _S961 = int4(*(kernelContext_48->matrices_0+((kernelContext_48->tiles_0+tile_13)->mix_0 + 8U + 1U))) ;
        int _S962 = pick_0(_S961, 0U);
        int _S963 = pick_0(_S961, 1U);
        mixed_6[4U] = _S957 * ((component_1[0U]) >> 14U) + _S958 * ((component_1[1U]) >> 14U) + _S959 * ((component_1[2U]) >> 14U) + _S960 * ((component_1[3U]) >> 14U) + _S962 * ((component_1[4U]) >> 14U) + _S963 * ((component_1[5U]) >> 14U) + ((int(8192) + _S957 * ((component_1[0U]) & int(16383)) + _S958 * ((component_1[1U]) & int(16383)) + _S959 * ((component_1[2U]) & int(16383)) + _S960 * ((component_1[3U]) & int(16383)) + _S962 * ((component_1[4U]) & int(16383)) + _S963 * ((component_1[5U]) & int(16383))) >> 14U) + mean_2[4U];
        int4 _S964 = int4(*(kernelContext_48->matrices_0+((kernelContext_48->tiles_0+tile_13)->mix_0 + 10U))) ;
        int _S965 = pick_0(_S964, 0U);
        int _S966 = pick_0(_S964, 1U);
        int _S967 = pick_0(_S964, 2U);
        int _S968 = pick_0(_S964, 3U);
        int4 _S969 = int4(*(kernelContext_48->matrices_0+((kernelContext_48->tiles_0+tile_13)->mix_0 + 10U + 1U))) ;
        int _S970 = pick_0(_S969, 0U);
        int _S971 = pick_0(_S969, 1U);
        mixed_6[5U] = _S965 * ((component_1[0U]) >> 14U) + _S966 * ((component_1[1U]) >> 14U) + _S967 * ((component_1[2U]) >> 14U) + _S968 * ((component_1[3U]) >> 14U) + _S970 * ((component_1[4U]) >> 14U) + _S971 * ((component_1[5U]) >> 14U) + ((int(8192) + _S965 * ((component_1[0U]) & int(16383)) + _S966 * ((component_1[1U]) & int(16383)) + _S967 * ((component_1[2U]) & int(16383)) + _S968 * ((component_1[3U]) & int(16383)) + _S970 * ((component_1[4U]) & int(16383)) + _S971 * ((component_1[5U]) & int(16383))) >> 14U) + mean_2[5U];
        if(window_2 != int(0))
        {
            thread array<int, int(6)> sum_8;
            sum_8[0U] = int(256);
            sum_8[1U] = int(256);
            sum_8[2U] = int(256);
            sum_8[3U] = int(256);
            sum_8[4U] = int(256);
            sum_8[5U] = int(256);
            uint _S972 = (kernelContext_48->tiles_0+tile_13)->reduced_0 + uint(min(y_15, rows_8 - int(1)) * reducedCols_2) + uint(min(x_10, cols_8 - int(1)));
            uint r_34 = 0U;
            uint w_5 = (kernelContext_48->tiles_0+tile_13)->refWeights_0;
            for(;;)
            {
                if(r_34 < ((kernelContext_48->tiles_0+tile_13)->refs_0))
                {
                }
                else
                {
                    break;
                }
                int dy_1 = int(0);
                for(;;)
                {
                    if(dy_1 < window_2)
                    {
                    }
                    else
                    {
                        break;
                    }
                    int dx_1 = int(0);
                    uint w_6 = w_5;
                    for(;;)
                    {
                        if(dx_1 < window_2)
                        {
                        }
                        else
                        {
                            break;
                        }
                        int _S973 = int(*(kernelContext_48->reduced_2+(_S972 + r_34 * _S908 + uint(dy_1 * reducedCols_2) + uint(dx_1))));
                        uint4 _S974 = uint4(*(kernelContext_48->refWeights_1+w_6)) ;
                        int4 _S975 = int4(_S974);
                        int two_4 = pick_0(_S975, 0U);
                        sum_8[0U] = sum_8[0U] + ((two_4 << 16U) >> 16U) * _S973;
                        sum_8[1U] = sum_8[1U] + (two_4 >> 16U) * _S973;
                        int two_5 = pick_0(_S975, 1U);
                        sum_8[2U] = sum_8[2U] + ((two_5 << 16U) >> 16U) * _S973;
                        sum_8[3U] = sum_8[3U] + (two_5 >> 16U) * _S973;
                        int two_6 = pick_0(_S975, 2U);
                        sum_8[4U] = sum_8[4U] + ((two_6 << 16U) >> 16U) * _S973;
                        sum_8[5U] = sum_8[5U] + (two_6 >> 16U) * _S973;
                        uint w_7 = w_6 + 1U;
                        dx_1 = dx_1 + int(1);
                        w_6 = w_7;
                    }
                    dy_1 = dy_1 + int(1);
                    w_5 = w_6;
                }
                r_34 = r_34 + 1U;
            }
            int _S976 = - _S902;
            mixed_6[0U] = mixed_6[0U] + rounded_0((sum_8[0U]) >> 9U, _S976);
            mixed_6[1U] = mixed_6[1U] + rounded_0((sum_8[1U]) >> 9U, _S976);
            mixed_6[2U] = mixed_6[2U] + rounded_0((sum_8[2U]) >> 9U, _S976);
            mixed_6[3U] = mixed_6[3U] + rounded_0((sum_8[3U]) >> 9U, _S976);
            mixed_6[4U] = mixed_6[4U] + rounded_0((sum_8[4U]) >> 9U, _S976);
            mixed_6[5U] = mixed_6[5U] + rounded_0((sum_8[5U]) >> 9U, _S976);
        }
        uint _S977 = uint(_S900);
        if(0U < _S977)
        {
            if(_S905)
            {
                *(kernelContext_48->samples_0+(_S901 + n_7)) = mixed_6[0U];
            }
            else
            {
                store_pixel_0(tile_13, 0U, y_15, x_10, to_pixel_0(mixed_6[0U], _S902, _S903, _S904), kernelContext_48);
            }
        }
        if(1U < _S977)
        {
            if(_S905)
            {
                *(kernelContext_48->samples_0+(_S901 + area_4 + n_7)) = mixed_6[1U];
            }
            else
            {
                store_pixel_0(tile_13, 1U, y_15, x_10, to_pixel_0(mixed_6[1U], _S902, _S903, _S904), kernelContext_48);
            }
        }
        if(2U < _S977)
        {
            if(_S905)
            {
                *(kernelContext_48->samples_0+(_S901 + _S909 + n_7)) = mixed_6[2U];
            }
            else
            {
                store_pixel_0(tile_13, 2U, y_15, x_10, to_pixel_0(mixed_6[2U], _S902, _S903, _S904), kernelContext_48);
            }
        }
        if(3U < _S977)
        {
            if(_S905)
            {
                *(kernelContext_48->samples_0+(_S901 + _S910 + n_7)) = mixed_6[3U];
            }
            else
            {
                store_pixel_0(tile_13, 3U, y_15, x_10, to_pixel_0(mixed_6[3U], _S902, _S903, _S904), kernelContext_48);
            }
        }
        if(4U < _S977)
        {
            if(_S905)
            {
                *(kernelContext_48->samples_0+(_S901 + _S911 + n_7)) = mixed_6[4U];
            }
            else
            {
                store_pixel_0(tile_13, 4U, y_15, x_10, to_pixel_0(mixed_6[4U], _S902, _S903, _S904), kernelContext_48);
            }
        }
        if(5U < _S977)
        {
            if(_S905)
            {
                *(kernelContext_48->samples_0+(_S901 + _S912 + n_7)) = mixed_6[5U];
            }
            else
            {
                store_pixel_0(tile_13, 5U, y_15, x_10, to_pixel_0(mixed_6[5U], _S902, _S903, _S904), kernelContext_48);
            }
        }
        n_7 = n_7 + 256U;
    }
    return;
}

void mix_part_2(uint tile_14, uint first_15, uint i_13, KernelContext_0 thread* kernelContext_49)
{
    int _S978 = (kernelContext_49->tiles_0+tile_14)->components_1;
    int _S979 = (kernelContext_49->tiles_0+tile_14)->bands_0;
    int rows_9 = (kernelContext_49->tiles_0+tile_14)->rows_1;
    int cols_9 = (kernelContext_49->tiles_0+tile_14)->cols_1;
    int paddedCols_3 = (kernelContext_49->tiles_0+tile_14)->paddedCols_0;
    uint area_5 = uint((kernelContext_49->tiles_0+tile_14)->paddedRows_0 * (kernelContext_49->tiles_0+tile_14)->paddedCols_0);
    uint _S980 = (kernelContext_49->tiles_0+tile_14)->depthStart_0[int(0)];
    int _S981 = (kernelContext_49->tiles_0+tile_14)->pixelShift_0;
    int _S982 = (kernelContext_49->tiles_0+tile_14)->minPixel_0;
    int _S983 = (kernelContext_49->tiles_0+tile_14)->maxPixel_0;
    bool _S984 = ((kernelContext_49->tiles_0+tile_14)->aligned_0) != int(0);
    uint _S985 = min(first_15 + 4096U, area_5);
    int window_3 = int((kernelContext_49->tiles_0+tile_14)->window_0);
    int _S986 = window_3 | int(1);
    int reducedCols_3 = (kernelContext_49->tiles_0+tile_14)->cols_1 + _S986 - int(1);
    uint _S987 = uint(((kernelContext_49->tiles_0+tile_14)->rows_1 + _S986 - int(1)) * reducedCols_3);
    thread array<int, int(4)> mean_3;
    thread array<uint, int(4)> from_6;
    uint n_8;
    if(((((kernelContext_49->tiles_0+tile_14)->filtered_0[int(0)]) >> 0U) & 1U) != 0U)
    {
        n_8 = (kernelContext_49->tiles_0+tile_14)->coefs_0;
    }
    else
    {
        n_8 = _S980;
    }
    from_6[0U] = n_8;
    mean_3[0U] = (kernelContext_49->tiles_0+tile_14)->mean_0[0U];
    if(((((kernelContext_49->tiles_0+tile_14)->filtered_0[int(0)]) >> 1U) & 1U) != 0U)
    {
        n_8 = (kernelContext_49->tiles_0+tile_14)->coefs_0;
    }
    else
    {
        n_8 = _S980;
    }
    from_6[1U] = area_5 + n_8;
    mean_3[1U] = (kernelContext_49->tiles_0+tile_14)->mean_0[1U];
    uint _S988 = 2U * area_5;
    if(((((kernelContext_49->tiles_0+tile_14)->filtered_0[int(0)]) >> 2U) & 1U) != 0U)
    {
        n_8 = (kernelContext_49->tiles_0+tile_14)->coefs_0;
    }
    else
    {
        n_8 = _S980;
    }
    from_6[2U] = _S988 + n_8;
    mean_3[2U] = (kernelContext_49->tiles_0+tile_14)->mean_0[2U];
    uint _S989 = 3U * area_5;
    if(((((kernelContext_49->tiles_0+tile_14)->filtered_0[int(0)]) >> 3U) & 1U) != 0U)
    {
        n_8 = (kernelContext_49->tiles_0+tile_14)->coefs_0;
    }
    else
    {
        n_8 = _S980;
    }
    from_6[3U] = _S989 + n_8;
    mean_3[3U] = (kernelContext_49->tiles_0+tile_14)->mean_0[3U];
    n_8 = first_15 + i_13;
    for(;;)
    {
        if(n_8 < _S985)
        {
        }
        else
        {
            break;
        }
        uint _S990 = uint(paddedCols_3);
        uint _S991 = n_8 / _S990;
        int y_16 = int(_S991);
        uint _S992 = n_8 % _S990;
        int x_11 = int(_S992);
        bool _S993;
        if(!_S984)
        {
            if(y_16 >= rows_9)
            {
                _S993 = true;
            }
            else
            {
                _S993 = x_11 >= cols_9;
            }
        }
        else
        {
            _S993 = false;
        }
        if(_S993)
        {
            n_8 = n_8 + 256U;
            continue;
        }
        thread array<int, int(4)> component_2;
        thread array<int, int(4)> mixed_7;
        uint _S994 = uint(_S978);
        int _S995;
        if(0U < _S994)
        {
            _S995 = *(kernelContext_49->samples_0+(from_6[0U] + n_8));
        }
        else
        {
            _S995 = int(0);
        }
        component_2[0U] = _S995;
        int _S996;
        if(1U < _S994)
        {
            _S996 = *(kernelContext_49->samples_0+(from_6[1U] + n_8));
        }
        else
        {
            _S996 = int(0);
        }
        component_2[1U] = _S996;
        int _S997;
        if(2U < _S994)
        {
            _S997 = *(kernelContext_49->samples_0+(from_6[2U] + n_8));
        }
        else
        {
            _S997 = int(0);
        }
        component_2[2U] = _S997;
        int _S998;
        if(3U < _S994)
        {
            _S998 = *(kernelContext_49->samples_0+(from_6[3U] + n_8));
        }
        else
        {
            _S998 = int(0);
        }
        component_2[3U] = _S998;
        int4 _S999 = int4(*(kernelContext_49->matrices_0+(kernelContext_49->tiles_0+tile_14)->mix_0)) ;
        int _S1000 = pick_0(_S999, 0U);
        int _S1001 = pick_0(_S999, 1U);
        int _S1002 = pick_0(_S999, 2U);
        int _S1003 = pick_0(_S999, 3U);
        mixed_7[0U] = _S1000 * ((component_2[0U]) >> 14U) + _S1001 * ((component_2[1U]) >> 14U) + _S1002 * ((component_2[2U]) >> 14U) + _S1003 * ((component_2[3U]) >> 14U) + ((int(8192) + _S1000 * ((component_2[0U]) & int(16383)) + _S1001 * ((component_2[1U]) & int(16383)) + _S1002 * ((component_2[2U]) & int(16383)) + _S1003 * ((component_2[3U]) & int(16383))) >> 14U) + mean_3[0U];
        int4 _S1004 = int4(*(kernelContext_49->matrices_0+((kernelContext_49->tiles_0+tile_14)->mix_0 + 2U))) ;
        int _S1005 = pick_0(_S1004, 0U);
        int _S1006 = pick_0(_S1004, 1U);
        int _S1007 = pick_0(_S1004, 2U);
        int _S1008 = pick_0(_S1004, 3U);
        mixed_7[1U] = _S1005 * ((component_2[0U]) >> 14U) + _S1006 * ((component_2[1U]) >> 14U) + _S1007 * ((component_2[2U]) >> 14U) + _S1008 * ((component_2[3U]) >> 14U) + ((int(8192) + _S1005 * ((component_2[0U]) & int(16383)) + _S1006 * ((component_2[1U]) & int(16383)) + _S1007 * ((component_2[2U]) & int(16383)) + _S1008 * ((component_2[3U]) & int(16383))) >> 14U) + mean_3[1U];
        int4 _S1009 = int4(*(kernelContext_49->matrices_0+((kernelContext_49->tiles_0+tile_14)->mix_0 + 4U))) ;
        int _S1010 = pick_0(_S1009, 0U);
        int _S1011 = pick_0(_S1009, 1U);
        int _S1012 = pick_0(_S1009, 2U);
        int _S1013 = pick_0(_S1009, 3U);
        mixed_7[2U] = _S1010 * ((component_2[0U]) >> 14U) + _S1011 * ((component_2[1U]) >> 14U) + _S1012 * ((component_2[2U]) >> 14U) + _S1013 * ((component_2[3U]) >> 14U) + ((int(8192) + _S1010 * ((component_2[0U]) & int(16383)) + _S1011 * ((component_2[1U]) & int(16383)) + _S1012 * ((component_2[2U]) & int(16383)) + _S1013 * ((component_2[3U]) & int(16383))) >> 14U) + mean_3[2U];
        int4 _S1014 = int4(*(kernelContext_49->matrices_0+((kernelContext_49->tiles_0+tile_14)->mix_0 + 6U))) ;
        int _S1015 = pick_0(_S1014, 0U);
        int _S1016 = pick_0(_S1014, 1U);
        int _S1017 = pick_0(_S1014, 2U);
        int _S1018 = pick_0(_S1014, 3U);
        mixed_7[3U] = _S1015 * ((component_2[0U]) >> 14U) + _S1016 * ((component_2[1U]) >> 14U) + _S1017 * ((component_2[2U]) >> 14U) + _S1018 * ((component_2[3U]) >> 14U) + ((int(8192) + _S1015 * ((component_2[0U]) & int(16383)) + _S1016 * ((component_2[1U]) & int(16383)) + _S1017 * ((component_2[2U]) & int(16383)) + _S1018 * ((component_2[3U]) & int(16383))) >> 14U) + mean_3[3U];
        if(window_3 != int(0))
        {
            thread array<int, int(4)> sum_9;
            sum_9[0U] = int(256);
            sum_9[1U] = int(256);
            sum_9[2U] = int(256);
            sum_9[3U] = int(256);
            uint _S1019 = (kernelContext_49->tiles_0+tile_14)->reduced_0 + uint(min(y_16, rows_9 - int(1)) * reducedCols_3) + uint(min(x_11, cols_9 - int(1)));
            uint r_35 = 0U;
            uint w_8 = (kernelContext_49->tiles_0+tile_14)->refWeights_0;
            for(;;)
            {
                if(r_35 < ((kernelContext_49->tiles_0+tile_14)->refs_0))
                {
                }
                else
                {
                    break;
                }
                int dy_2 = int(0);
                for(;;)
                {
                    if(dy_2 < window_3)
                    {
                    }
                    else
                    {
                        break;
                    }
                    int dx_2 = int(0);
                    uint w_9 = w_8;
                    for(;;)
                    {
                        if(dx_2 < window_3)
                        {
                        }
                        else
                        {
                            break;
                        }
                        int _S1020 = int(*(kernelContext_49->reduced_2+(_S1019 + r_35 * _S987 + uint(dy_2 * reducedCols_3) + uint(dx_2))));
                        uint4 _S1021 = uint4(*(kernelContext_49->refWeights_1+w_9)) ;
                        int4 _S1022 = int4(_S1021);
                        int two_7 = pick_0(_S1022, 0U);
                        sum_9[0U] = sum_9[0U] + ((two_7 << 16U) >> 16U) * _S1020;
                        sum_9[1U] = sum_9[1U] + (two_7 >> 16U) * _S1020;
                        int two_8 = pick_0(_S1022, 1U);
                        sum_9[2U] = sum_9[2U] + ((two_8 << 16U) >> 16U) * _S1020;
                        sum_9[3U] = sum_9[3U] + (two_8 >> 16U) * _S1020;
                        uint w_10 = w_9 + 1U;
                        dx_2 = dx_2 + int(1);
                        w_9 = w_10;
                    }
                    dy_2 = dy_2 + int(1);
                    w_8 = w_9;
                }
                r_35 = r_35 + 1U;
            }
            int _S1023 = - _S981;
            mixed_7[0U] = mixed_7[0U] + rounded_0((sum_9[0U]) >> 9U, _S1023);
            mixed_7[1U] = mixed_7[1U] + rounded_0((sum_9[1U]) >> 9U, _S1023);
            mixed_7[2U] = mixed_7[2U] + rounded_0((sum_9[2U]) >> 9U, _S1023);
            mixed_7[3U] = mixed_7[3U] + rounded_0((sum_9[3U]) >> 9U, _S1023);
        }
        uint _S1024 = uint(_S979);
        if(0U < _S1024)
        {
            if(_S984)
            {
                *(kernelContext_49->samples_0+(_S980 + n_8)) = mixed_7[0U];
            }
            else
            {
                store_pixel_0(tile_14, 0U, y_16, x_11, to_pixel_0(mixed_7[0U], _S981, _S982, _S983), kernelContext_49);
            }
        }
        if(1U < _S1024)
        {
            if(_S984)
            {
                *(kernelContext_49->samples_0+(_S980 + area_5 + n_8)) = mixed_7[1U];
            }
            else
            {
                store_pixel_0(tile_14, 1U, y_16, x_11, to_pixel_0(mixed_7[1U], _S981, _S982, _S983), kernelContext_49);
            }
        }
        if(2U < _S1024)
        {
            if(_S984)
            {
                *(kernelContext_49->samples_0+(_S980 + _S988 + n_8)) = mixed_7[2U];
            }
            else
            {
                store_pixel_0(tile_14, 2U, y_16, x_11, to_pixel_0(mixed_7[2U], _S981, _S982, _S983), kernelContext_49);
            }
        }
        if(3U < _S1024)
        {
            if(_S984)
            {
                *(kernelContext_49->samples_0+(_S980 + _S989 + n_8)) = mixed_7[3U];
            }
            else
            {
                store_pixel_0(tile_14, 3U, y_16, x_11, to_pixel_0(mixed_7[3U], _S981, _S982, _S983), kernelContext_49);
            }
        }
        n_8 = n_8 + 256U;
    }
    return;
}

void mix_part_3(uint tile_15, uint first_16, uint i_14, KernelContext_0 thread* kernelContext_50)
{
    int _S1025 = (kernelContext_50->tiles_0+tile_15)->components_1;
    int _S1026 = (kernelContext_50->tiles_0+tile_15)->bands_0;
    int rows_10 = (kernelContext_50->tiles_0+tile_15)->rows_1;
    int cols_10 = (kernelContext_50->tiles_0+tile_15)->cols_1;
    int paddedCols_4 = (kernelContext_50->tiles_0+tile_15)->paddedCols_0;
    uint area_6 = uint((kernelContext_50->tiles_0+tile_15)->paddedRows_0 * (kernelContext_50->tiles_0+tile_15)->paddedCols_0);
    uint _S1027 = (kernelContext_50->tiles_0+tile_15)->depthStart_0[int(0)];
    int _S1028 = (kernelContext_50->tiles_0+tile_15)->pixelShift_0;
    int _S1029 = (kernelContext_50->tiles_0+tile_15)->minPixel_0;
    int _S1030 = (kernelContext_50->tiles_0+tile_15)->maxPixel_0;
    bool _S1031 = ((kernelContext_50->tiles_0+tile_15)->aligned_0) != int(0);
    uint _S1032 = min(first_16 + 4096U, area_6);
    int window_4 = int((kernelContext_50->tiles_0+tile_15)->window_0);
    int _S1033 = window_4 | int(1);
    int reducedCols_4 = (kernelContext_50->tiles_0+tile_15)->cols_1 + _S1033 - int(1);
    uint _S1034 = uint(((kernelContext_50->tiles_0+tile_15)->rows_1 + _S1033 - int(1)) * reducedCols_4);
    thread array<int, int(2)> mean_4;
    thread array<uint, int(2)> from_7;
    uint n_9;
    if(((((kernelContext_50->tiles_0+tile_15)->filtered_0[int(0)]) >> 0U) & 1U) != 0U)
    {
        n_9 = (kernelContext_50->tiles_0+tile_15)->coefs_0;
    }
    else
    {
        n_9 = _S1027;
    }
    from_7[0U] = n_9;
    mean_4[0U] = (kernelContext_50->tiles_0+tile_15)->mean_0[0U];
    if(((((kernelContext_50->tiles_0+tile_15)->filtered_0[int(0)]) >> 1U) & 1U) != 0U)
    {
        n_9 = (kernelContext_50->tiles_0+tile_15)->coefs_0;
    }
    else
    {
        n_9 = _S1027;
    }
    from_7[1U] = area_6 + n_9;
    mean_4[1U] = (kernelContext_50->tiles_0+tile_15)->mean_0[1U];
    n_9 = first_16 + i_14;
    for(;;)
    {
        if(n_9 < _S1032)
        {
        }
        else
        {
            break;
        }
        uint _S1035 = uint(paddedCols_4);
        uint _S1036 = n_9 / _S1035;
        int y_17 = int(_S1036);
        uint _S1037 = n_9 % _S1035;
        int x_12 = int(_S1037);
        bool _S1038;
        if(!_S1031)
        {
            if(y_17 >= rows_10)
            {
                _S1038 = true;
            }
            else
            {
                _S1038 = x_12 >= cols_10;
            }
        }
        else
        {
            _S1038 = false;
        }
        if(_S1038)
        {
            n_9 = n_9 + 256U;
            continue;
        }
        thread array<int, int(2)> component_3;
        thread array<int, int(2)> mixed_8;
        uint _S1039 = uint(_S1025);
        int _S1040;
        if(0U < _S1039)
        {
            _S1040 = *(kernelContext_50->samples_0+(from_7[0U] + n_9));
        }
        else
        {
            _S1040 = int(0);
        }
        component_3[0U] = _S1040;
        int _S1041;
        if(1U < _S1039)
        {
            _S1041 = *(kernelContext_50->samples_0+(from_7[1U] + n_9));
        }
        else
        {
            _S1041 = int(0);
        }
        component_3[1U] = _S1041;
        int4 _S1042 = int4(*(kernelContext_50->matrices_0+(kernelContext_50->tiles_0+tile_15)->mix_0)) ;
        int _S1043 = pick_0(_S1042, 0U);
        int _S1044 = pick_0(_S1042, 1U);
        mixed_8[0U] = _S1043 * ((component_3[0U]) >> 14U) + _S1044 * ((component_3[1U]) >> 14U) + ((int(8192) + _S1043 * ((component_3[0U]) & int(16383)) + _S1044 * ((component_3[1U]) & int(16383))) >> 14U) + mean_4[0U];
        int4 _S1045 = int4(*(kernelContext_50->matrices_0+((kernelContext_50->tiles_0+tile_15)->mix_0 + 2U))) ;
        int _S1046 = pick_0(_S1045, 0U);
        int _S1047 = pick_0(_S1045, 1U);
        mixed_8[1U] = _S1046 * ((component_3[0U]) >> 14U) + _S1047 * ((component_3[1U]) >> 14U) + ((int(8192) + _S1046 * ((component_3[0U]) & int(16383)) + _S1047 * ((component_3[1U]) & int(16383))) >> 14U) + mean_4[1U];
        if(window_4 != int(0))
        {
            thread array<int, int(2)> sum_10;
            sum_10[0U] = int(256);
            sum_10[1U] = int(256);
            uint _S1048 = (kernelContext_50->tiles_0+tile_15)->reduced_0 + uint(min(y_17, rows_10 - int(1)) * reducedCols_4) + uint(min(x_12, cols_10 - int(1)));
            uint r_36 = 0U;
            uint w_11 = (kernelContext_50->tiles_0+tile_15)->refWeights_0;
            for(;;)
            {
                if(r_36 < ((kernelContext_50->tiles_0+tile_15)->refs_0))
                {
                }
                else
                {
                    break;
                }
                int dy_3 = int(0);
                for(;;)
                {
                    if(dy_3 < window_4)
                    {
                    }
                    else
                    {
                        break;
                    }
                    int dx_3 = int(0);
                    uint w_12 = w_11;
                    for(;;)
                    {
                        if(dx_3 < window_4)
                        {
                        }
                        else
                        {
                            break;
                        }
                        int _S1049 = int(*(kernelContext_50->reduced_2+(_S1048 + r_36 * _S1034 + uint(dy_3 * reducedCols_4) + uint(dx_3))));
                        uint4 _S1050 = uint4(*(kernelContext_50->refWeights_1+w_12)) ;
                        int two_9 = pick_0(int4(_S1050), 0U);
                        sum_10[0U] = sum_10[0U] + ((two_9 << 16U) >> 16U) * _S1049;
                        sum_10[1U] = sum_10[1U] + (two_9 >> 16U) * _S1049;
                        uint w_13 = w_12 + 1U;
                        dx_3 = dx_3 + int(1);
                        w_12 = w_13;
                    }
                    dy_3 = dy_3 + int(1);
                    w_11 = w_12;
                }
                r_36 = r_36 + 1U;
            }
            int _S1051 = - _S1028;
            mixed_8[0U] = mixed_8[0U] + rounded_0((sum_10[0U]) >> 9U, _S1051);
            mixed_8[1U] = mixed_8[1U] + rounded_0((sum_10[1U]) >> 9U, _S1051);
        }
        uint _S1052 = uint(_S1026);
        if(0U < _S1052)
        {
            if(_S1031)
            {
                *(kernelContext_50->samples_0+(_S1027 + n_9)) = mixed_8[0U];
            }
            else
            {
                store_pixel_0(tile_15, 0U, y_17, x_12, to_pixel_0(mixed_8[0U], _S1028, _S1029, _S1030), kernelContext_50);
            }
        }
        if(1U < _S1052)
        {
            if(_S1031)
            {
                *(kernelContext_50->samples_0+(_S1027 + area_6 + n_9)) = mixed_8[1U];
            }
            else
            {
                store_pixel_0(tile_15, 1U, y_17, x_12, to_pixel_0(mixed_8[1U], _S1028, _S1029, _S1030), kernelContext_50);
            }
        }
        n_9 = n_9 + 256U;
    }
    return;
}

void mix_part_4(uint tile_16, uint first_17, uint i_15, KernelContext_0 thread* kernelContext_51)
{
    int _S1053 = (kernelContext_51->tiles_0+tile_16)->components_1;
    int _S1054 = (kernelContext_51->tiles_0+tile_16)->bands_0;
    int rows_11 = (kernelContext_51->tiles_0+tile_16)->rows_1;
    int cols_11 = (kernelContext_51->tiles_0+tile_16)->cols_1;
    int paddedCols_5 = (kernelContext_51->tiles_0+tile_16)->paddedCols_0;
    uint _S1055 = (kernelContext_51->tiles_0+tile_16)->depthStart_0[int(0)];
    int _S1056 = (kernelContext_51->tiles_0+tile_16)->pixelShift_0;
    int _S1057 = (kernelContext_51->tiles_0+tile_16)->minPixel_0;
    int _S1058 = (kernelContext_51->tiles_0+tile_16)->maxPixel_0;
    bool _S1059 = ((kernelContext_51->tiles_0+tile_16)->aligned_0) != int(0);
    uint _S1060 = min(first_17 + 4096U, uint((kernelContext_51->tiles_0+tile_16)->paddedRows_0 * (kernelContext_51->tiles_0+tile_16)->paddedCols_0));
    int window_5 = int((kernelContext_51->tiles_0+tile_16)->window_0);
    int _S1061 = window_5 | int(1);
    int reducedCols_5 = (kernelContext_51->tiles_0+tile_16)->cols_1 + _S1061 - int(1);
    uint _S1062 = uint(((kernelContext_51->tiles_0+tile_16)->rows_1 + _S1061 - int(1)) * reducedCols_5);
    thread array<int, int(1)> mean_5;
    thread array<uint, int(1)> from_8;
    uint n_10;
    if(((((kernelContext_51->tiles_0+tile_16)->filtered_0[int(0)]) >> 0U) & 1U) != 0U)
    {
        n_10 = (kernelContext_51->tiles_0+tile_16)->coefs_0;
    }
    else
    {
        n_10 = _S1055;
    }
    from_8[0U] = n_10;
    mean_5[0U] = (kernelContext_51->tiles_0+tile_16)->mean_0[0U];
    n_10 = first_17 + i_15;
    for(;;)
    {
        if(n_10 < _S1060)
        {
        }
        else
        {
            break;
        }
        uint _S1063 = uint(paddedCols_5);
        uint _S1064 = n_10 / _S1063;
        int y_18 = int(_S1064);
        uint _S1065 = n_10 % _S1063;
        int x_13 = int(_S1065);
        bool _S1066;
        if(!_S1059)
        {
            if(y_18 >= rows_11)
            {
                _S1066 = true;
            }
            else
            {
                _S1066 = x_13 >= cols_11;
            }
        }
        else
        {
            _S1066 = false;
        }
        if(_S1066)
        {
            n_10 = n_10 + 256U;
            continue;
        }
        thread array<int, int(1)> component_4;
        thread array<int, int(1)> mixed_9;
        int _S1067;
        if(0U < uint(_S1053))
        {
            _S1067 = *(kernelContext_51->samples_0+(from_8[0U] + n_10));
        }
        else
        {
            _S1067 = int(0);
        }
        component_4[0U] = _S1067;
        int _S1068 = pick_0(int4(*(kernelContext_51->matrices_0+(kernelContext_51->tiles_0+tile_16)->mix_0)) , 0U);
        mixed_9[0U] = _S1068 * ((component_4[0U]) >> 14U) + ((int(8192) + _S1068 * ((component_4[0U]) & int(16383))) >> 14U) + mean_5[0U];
        if(window_5 != int(0))
        {
            thread array<int, int(1)> sum_11;
            sum_11[0U] = int(256);
            uint _S1069 = (kernelContext_51->tiles_0+tile_16)->reduced_0 + uint(min(y_18, rows_11 - int(1)) * reducedCols_5) + uint(min(x_13, cols_11 - int(1)));
            uint r_37 = 0U;
            uint w_14 = (kernelContext_51->tiles_0+tile_16)->refWeights_0;
            for(;;)
            {
                if(r_37 < ((kernelContext_51->tiles_0+tile_16)->refs_0))
                {
                }
                else
                {
                    break;
                }
                int dy_4 = int(0);
                for(;;)
                {
                    if(dy_4 < window_5)
                    {
                    }
                    else
                    {
                        break;
                    }
                    int dx_4 = int(0);
                    uint w_15 = w_14;
                    for(;;)
                    {
                        if(dx_4 < window_5)
                        {
                        }
                        else
                        {
                            break;
                        }
                        int _S1070 = int(*(kernelContext_51->reduced_2+(_S1069 + r_37 * _S1062 + uint(dy_4 * reducedCols_5) + uint(dx_4))));
                        uint4 _S1071 = uint4(*(kernelContext_51->refWeights_1+w_15)) ;
                        sum_11[0U] = sum_11[0U] + (((pick_0(int4(_S1071), 0U)) << 16U) >> 16U) * _S1070;
                        uint w_16 = w_15 + 1U;
                        dx_4 = dx_4 + int(1);
                        w_15 = w_16;
                    }
                    dy_4 = dy_4 + int(1);
                    w_14 = w_15;
                }
                r_37 = r_37 + 1U;
            }
            mixed_9[0U] = mixed_9[0U] + rounded_0((sum_11[0U]) >> 9U, - _S1056);
        }
        if(0U < uint(_S1054))
        {
            if(_S1059)
            {
                *(kernelContext_51->samples_0+(_S1055 + n_10)) = mixed_9[0U];
            }
            else
            {
                store_pixel_0(tile_16, 0U, y_18, x_13, to_pixel_0(mixed_9[0U], _S1056, _S1057, _S1058), kernelContext_51);
            }
        }
        n_10 = n_10 + 256U;
    }
    return;
}

void own_memory_store_0(uint at_10, int v_30, KernelContext_0 thread* kernelContext_52)
{
    *(kernelContext_52->samples_0+at_10) = v_30;
    return;
}

void wave_up_0(uint i_16, uint tile_17, uint c_9, uint depth_3, int left_8, KernelContext_0 thread* kernelContext_53)
{
    column_of_0 _S1072 = column_of_x24init_1(i_16, tile_17, c_9, depth_3, left_8, kernelContext_53);
    thread column_of_0 col_3 = _S1072;
    int _S1073 = min(int(64), (&col_3)->stride_1 - left_8);
    int _S1074 = int(i_16);
    int r_38;
    if(_S1074 >= _S1073)
    {
        r_38 = int(1);
    }
    else
    {
        r_38 = int(0);
    }
    int _S1075 = _S1074 - r_38 * _S1073;
    uint _S1076 = (kernelContext_53->tiles_0+tile_17)->depthStart_0[depth_3] + c_9 * 4U * uint((&col_3)->rows_3) * uint((&col_3)->stride_1) + uint(int(2) * left_8);
    int p_19 = int(0);
    for(;;)
    {
        if(p_19 < ((&col_3)->rows_3))
        {
        }
        else
        {
            break;
        }
        column_of_move_1(&col_3, p_19, p_19 == int(0), kernelContext_53);
        thread column_of_0 _S1077 = col_3;
        column_of_give_1(&_S1077, kernelContext_53);
        threadgroup_barrier(mem_flags::mem_threadgroup);
        if(_S1075 < _S1073)
        {
            int2 _S1078 = pair_at_1(r_38, _S1075, kernelContext_53);
            uint at_11 = _S1076 + uint((int(2) * p_19 + r_38) * int(2) * (&col_3)->stride_1) + uint(int(2) * _S1075);
            own_memory_store_0(at_11, _S1078.x, kernelContext_53);
            own_memory_store_0(at_11 + 1U, _S1078.y, kernelContext_53);
        }
        threadgroup_barrier(mem_flags::mem_threadgroup);
        p_19 = p_19 + int(1);
    }
    return;
}

struct component_job_0
{
    uint tile_18;
    uint component_5;
    int left_9;
};

uint job_at_0(uint kernel_0, uint number_0, KernelContext_0 thread* kernelContext_54)
{
    return kernelContext_54->jobs_0[kernelContext_54->jobs_0[kernel_0] + number_0];
}

uint tile_of_0(uint job_0)
{
    return job_0 & 65535U;
}

uint plane_of_0(uint job_1)
{
    return (job_1 >> 16U) & 15U;
}

uint part_of_0(uint job_2)
{
    return (job_2 >> 20U) & 2047U;
}

component_job_0 component_job_at_0(uint kernel_1, uint number_1, KernelContext_0 thread* kernelContext_55)
{
    uint _S1079 = job_at_0(kernel_1, number_1, kernelContext_55);
    thread component_job_0 j_5;
    (&j_5)->tile_18 = tile_of_0(_S1079);
    (&j_5)->component_5 = plane_of_0(_S1079);
    (&j_5)->left_9 = int(uint(int(part_of_0(_S1079))) * 128U);
    return j_5;
}

void wave_up_1(uint i_17, uint tile_19, uint c_10, uint depth_4, int left_10, KernelContext_0 thread* kernelContext_56)
{
    column_of_0 _S1080 = column_of_x24init_1(i_17, tile_19, c_10, depth_4, left_10, kernelContext_56);
    thread column_of_0 col_4 = _S1080;
    int _S1081 = min(int(64), (&col_4)->stride_1 - left_10);
    int _S1082 = int(i_17);
    int r_39;
    if(_S1082 >= _S1081)
    {
        r_39 = int(1);
    }
    else
    {
        r_39 = int(0);
    }
    int _S1083 = _S1082 - r_39 * _S1081;
    uint _S1084 = (kernelContext_56->tiles_0+tile_19)->depthStart_0[depth_4] + c_10 * 4U * uint((&col_4)->rows_3) * uint((&col_4)->stride_1) + uint(int(2) * left_10);
    int p_20 = int(0);
    for(;;)
    {
        if(p_20 < ((&col_4)->rows_3))
        {
        }
        else
        {
            break;
        }
        column_of_move_1(&col_4, p_20, p_20 == int(0), kernelContext_56);
        thread column_of_0 _S1085 = col_4;
        column_of_give_2(&_S1085, kernelContext_56);
        threadgroup_barrier(mem_flags::mem_threadgroup);
        if(_S1083 < _S1081)
        {
            int2 _S1086 = pair_at_0(r_39, _S1083, kernelContext_56);
            uint at_12 = _S1084 + uint((int(2) * p_20 + r_39) * int(2) * (&col_4)->stride_1) + uint(int(2) * _S1083);
            own_memory_store_0(at_12, _S1086.x, kernelContext_56);
            own_memory_store_0(at_12 + 1U, _S1086.y, kernelContext_56);
        }
        threadgroup_barrier(mem_flags::mem_threadgroup);
        p_20 = p_20 + int(1);
    }
    return;
}

void wave_up_any_0(uint i_18, uint number_2, KernelContext_0 thread* kernelContext_57)
{
    component_job_0 _S1087 = component_job_at_0(4U, number_2, kernelContext_57);
    if(((((kernelContext_57->tiles_0+_S1087.tile_18)->filtered_0[int(1)]) >> (_S1087.component_5)) & 1U) != 0U)
    {
        wave_up_smooth_0(i_18, _S1087.tile_18, _S1087.component_5, _S1087.left_9 / int(2), kernelContext_57);
    }
    else
    {
        wave_up_1(i_18, _S1087.tile_18, _S1087.component_5, 1U, _S1087.left_9 / int(2), kernelContext_57);
    }
    return;
}

void wave_up_any_1(uint i_19, uint number_3, KernelContext_0 thread* kernelContext_58)
{
    component_job_0 _S1088 = component_job_at_0(3U, number_3, kernelContext_58);
    if(((((kernelContext_58->tiles_0+_S1088.tile_18)->filtered_0[int(2)]) >> (_S1088.component_5)) & 1U) != 0U)
    {
        wave_up_smooth_1(i_19, _S1088.tile_18, _S1088.component_5, _S1088.left_9 / int(2), kernelContext_58);
    }
    else
    {
        wave_up_1(i_19, _S1088.tile_18, _S1088.component_5, 2U, _S1088.left_9 / int(2), kernelContext_58);
    }
    return;
}

void shared_memory_store_0(uint at_13, int v_31, KernelContext_0 thread* kernelContext_59)
{
    *(kernelContext_59->sharedSamples_0+at_13) = v_31;
    return;
}

void wave_up_2(uint i_20, uint tile_20, uint c_11, uint depth_5, int left_11, KernelContext_0 thread* kernelContext_60)
{
    column_of_0 _S1089 = column_of_x24init_2(i_20, tile_20, c_11, depth_5, left_11, kernelContext_60);
    thread column_of_0 col_5 = _S1089;
    int _S1090 = min(int(32), (&col_5)->stride_1 - left_11);
    int _S1091 = int(i_20);
    int r_40;
    if(_S1091 >= _S1090)
    {
        r_40 = int(1);
    }
    else
    {
        r_40 = int(0);
    }
    int _S1092 = _S1091 - r_40 * _S1090;
    uint _S1093 = (kernelContext_60->tiles_0+tile_20)->depthStart_0[depth_5] + c_11 * 4U * uint((&col_5)->rows_3) * uint((&col_5)->stride_1) + uint(int(2) * left_11);
    int p_21 = int(0);
    for(;;)
    {
        if(p_21 < ((&col_5)->rows_3))
        {
        }
        else
        {
            break;
        }
        column_of_move_2(&col_5, p_21, p_21 == int(0), kernelContext_60);
        thread column_of_0 _S1094 = col_5;
        column_of_give_3(&_S1094, kernelContext_60);
        threadgroup_barrier(mem_flags::mem_threadgroup);
        if(_S1092 < _S1090)
        {
            int2 _S1095 = pair_at_0(r_40, _S1092, kernelContext_60);
            uint at_14 = _S1093 + uint((int(2) * p_21 + r_40) * int(2) * (&col_5)->stride_1) + uint(int(2) * _S1092);
            shared_memory_store_0(at_14, _S1095.x, kernelContext_60);
            shared_memory_store_0(at_14 + 1U, _S1095.y, kernelContext_60);
        }
        threadgroup_barrier(mem_flags::mem_threadgroup);
        p_21 = p_21 + int(1);
    }
    return;
}

int byte_of_0(uint v_32, uint i_21)
{
    return int(v_32 << (24U - 8U * i_21)) >> 24U;
}

int scaled_0(int r_41, int step_0, int shift_8)
{
    return ((r_41 >> 11U) * step_0 + (((r_41 & int(2047)) * step_0 + (int(1) << uint(shift_8 - int(1)))) >> 11U)) >> uint(shift_8 - int(11));
}

int coefficient_0(uint level_0, uint context_6, uint step_1, KernelContext_0 thread* kernelContext_61)
{
    uint v_33 = level_0 & 32767U;
    if(v_33 == 0U)
    {
        return int(0);
    }
    int r_42 = int(64U * v_33) + byte_of_0((kernelContext_61->tables_0+int(0))->offsets_0[((context_6 >> 6U) & 1U) * 16U + (context_6 & 63U) / 4U], min((v_33 + 1U) >> 1U, 3U) - 1U);
    int _S1096;
    if((level_0 & 32768U) != 0U)
    {
        _S1096 = - r_42;
    }
    else
    {
        _S1096 = r_42;
    }
    return scaled_0(_S1096, int(step_1 & 65535U), int(step_1 >> 16U));
}

void coefficients_0(const wavelet_strip_0 thread* s_2, uint i_22, KernelContext_0 thread* kernelContext_62)
{
    uint n_11;
    uint _S1097 = s_2->components_0;
    uint _S1098 = s_2->tile_0;
    uint _S1099 = uint((kernelContext_62->tiles_0+s_2->tile_0)->paddedCols_0);
    uint _S1100 = (kernelContext_62->tiles_0+s_2->tile_0)->classMix_0;
    uint _S1101 = s_2->index_0 * 128U;
    uint _S1102 = s_2->rows_0;
    uint _S1103 = s_2->depths_0;
    uint _S1104 = s_2->components_0 * ((s_2->rows_0) >> (s_2->depths_0));
    uint _S1105 = s_2->cols_0;
    uint _S1106 = (s_2->cols_0) >> (s_2->depths_0);
    uint _S1107 = s_2->pair_0 + _S1104 * ((_S1106 + 1U) / 2U);
    int depth_6 = int(s_2->depths_0) - int(1);
    uint at_15 = _S1107;
    for(;;)
    {
        if(depth_6 >= int(0))
        {
        }
        else
        {
            break;
        }
        uint _S1108 = uint(depth_6 + int(1));
        uint rows_12 = _S1102 >> _S1108;
        uint cols_12 = _S1105 >> _S1108;
        uint tileCols_0 = _S1099 >> _S1108;
        uint left_12 = _S1101 >> _S1108;
        uint pairs_2 = (cols_12 + 1U) / 2U;
        uint _S1109 = rows_12 * pairs_2;
        uint _S1110 = (kernelContext_62->tiles_0+_S1098)->coefs_0 + _S1097 * rows_12 * tileCols_0 + left_12;
        if(depth_6 == int(0))
        {
            n_11 = 16U * uint((kernelContext_62->tiles_0+_S1098)->classes_0);
        }
        else
        {
            n_11 = 0U;
        }
        uint _S1111 = _S1100 + n_11;
        uint o_2 = 0U;
        for(;;)
        {
            if(o_2 < 3U)
            {
            }
            else
            {
                break;
            }
            uint _S1112 = (kernelContext_62->tiles_0+_S1098)->highStep_0[uint(int(2) * depth_6) + o_2 / 2U];
            uint n_12 = i_22;
            for(;;)
            {
                if(n_12 < _S1109)
                {
                }
                else
                {
                    break;
                }
                uint y_19 = n_12 / pairs_2;
                uint x_14 = n_12 % pairs_2;
                thread array<int2, int(8)> v_34;
                int2 _S1113 = int2(int(0)) ;
                v_34[0U] = _S1113;
                bool _S1114 = 0U < _S1097;
                uint pair_1;
                if(_S1114)
                {
                    pair_1 = *(kernelContext_62->levels_0+(at_15 + n_12));
                }
                else
                {
                    pair_1 = 0U;
                }
                uint any_0 = 0U | pair_1;
                if(pair_1 != 0U)
                {
                    uint both_1 = uint(*(kernelContext_62->contexts_0+(at_15 + n_12)));
                    int _S1115 = coefficient_0(pair_1 & 65535U, both_1 & 255U, _S1112, kernelContext_62);
                    v_34[0U].x = _S1115;
                    int _S1116 = coefficient_0(pair_1 >> 16U, both_1 >> 8U, _S1112, kernelContext_62);
                    v_34[0U].y = _S1116;
                }
                v_34[1U] = _S1113;
                bool _S1117 = 1U < _S1097;
                uint pair_2;
                if(_S1117)
                {
                    pair_2 = *(kernelContext_62->levels_0+(at_15 + _S1109 + n_12));
                }
                else
                {
                    pair_2 = 0U;
                }
                uint any_1 = any_0 | pair_2;
                if(pair_2 != 0U)
                {
                    uint both_2 = uint(*(kernelContext_62->contexts_0+(at_15 + _S1109 + n_12)));
                    int _S1118 = coefficient_0(pair_2 & 65535U, both_2 & 255U, _S1112, kernelContext_62);
                    v_34[1U].x = _S1118;
                    int _S1119 = coefficient_0(pair_2 >> 16U, both_2 >> 8U, _S1112, kernelContext_62);
                    v_34[1U].y = _S1119;
                }
                v_34[2U] = _S1113;
                bool _S1120 = 2U < _S1097;
                uint pair_3;
                if(_S1120)
                {
                    pair_3 = *(kernelContext_62->levels_0+(at_15 + 2U * _S1109 + n_12));
                }
                else
                {
                    pair_3 = 0U;
                }
                uint any_2 = any_1 | pair_3;
                if(pair_3 != 0U)
                {
                    uint both_3 = uint(*(kernelContext_62->contexts_0+(at_15 + 2U * _S1109 + n_12)));
                    int _S1121 = coefficient_0(pair_3 & 65535U, both_3 & 255U, _S1112, kernelContext_62);
                    v_34[2U].x = _S1121;
                    int _S1122 = coefficient_0(pair_3 >> 16U, both_3 >> 8U, _S1112, kernelContext_62);
                    v_34[2U].y = _S1122;
                }
                v_34[3U] = _S1113;
                bool _S1123 = 3U < _S1097;
                uint pair_4;
                if(_S1123)
                {
                    pair_4 = *(kernelContext_62->levels_0+(at_15 + 3U * _S1109 + n_12));
                }
                else
                {
                    pair_4 = 0U;
                }
                uint any_3 = any_2 | pair_4;
                if(pair_4 != 0U)
                {
                    uint both_4 = uint(*(kernelContext_62->contexts_0+(at_15 + 3U * _S1109 + n_12)));
                    int _S1124 = coefficient_0(pair_4 & 65535U, both_4 & 255U, _S1112, kernelContext_62);
                    v_34[3U].x = _S1124;
                    int _S1125 = coefficient_0(pair_4 >> 16U, both_4 >> 8U, _S1112, kernelContext_62);
                    v_34[3U].y = _S1125;
                }
                v_34[4U] = _S1113;
                bool _S1126 = 4U < _S1097;
                uint pair_5;
                if(_S1126)
                {
                    pair_5 = *(kernelContext_62->levels_0+(at_15 + 4U * _S1109 + n_12));
                }
                else
                {
                    pair_5 = 0U;
                }
                uint any_4 = any_3 | pair_5;
                if(pair_5 != 0U)
                {
                    uint both_5 = uint(*(kernelContext_62->contexts_0+(at_15 + 4U * _S1109 + n_12)));
                    int _S1127 = coefficient_0(pair_5 & 65535U, both_5 & 255U, _S1112, kernelContext_62);
                    v_34[4U].x = _S1127;
                    int _S1128 = coefficient_0(pair_5 >> 16U, both_5 >> 8U, _S1112, kernelContext_62);
                    v_34[4U].y = _S1128;
                }
                v_34[5U] = _S1113;
                bool _S1129 = 5U < _S1097;
                uint pair_6;
                if(_S1129)
                {
                    pair_6 = *(kernelContext_62->levels_0+(at_15 + 5U * _S1109 + n_12));
                }
                else
                {
                    pair_6 = 0U;
                }
                uint any_5 = any_4 | pair_6;
                if(pair_6 != 0U)
                {
                    uint both_6 = uint(*(kernelContext_62->contexts_0+(at_15 + 5U * _S1109 + n_12)));
                    int _S1130 = coefficient_0(pair_6 & 65535U, both_6 & 255U, _S1112, kernelContext_62);
                    v_34[5U].x = _S1130;
                    int _S1131 = coefficient_0(pair_6 >> 16U, both_6 >> 8U, _S1112, kernelContext_62);
                    v_34[5U].y = _S1131;
                }
                v_34[6U] = _S1113;
                bool _S1132 = 6U < _S1097;
                uint pair_7;
                if(_S1132)
                {
                    pair_7 = *(kernelContext_62->levels_0+(at_15 + 6U * _S1109 + n_12));
                }
                else
                {
                    pair_7 = 0U;
                }
                uint any_6 = any_5 | pair_7;
                if(pair_7 != 0U)
                {
                    uint both_7 = uint(*(kernelContext_62->contexts_0+(at_15 + 6U * _S1109 + n_12)));
                    int _S1133 = coefficient_0(pair_7 & 65535U, both_7 & 255U, _S1112, kernelContext_62);
                    v_34[6U].x = _S1133;
                    int _S1134 = coefficient_0(pair_7 >> 16U, both_7 >> 8U, _S1112, kernelContext_62);
                    v_34[6U].y = _S1134;
                }
                v_34[7U] = _S1113;
                bool _S1135 = 7U < _S1097;
                uint pair_8;
                if(_S1135)
                {
                    pair_8 = *(kernelContext_62->levels_0+(at_15 + 7U * _S1109 + n_12));
                }
                else
                {
                    pair_8 = 0U;
                }
                uint any_7 = any_6 | pair_8;
                if(pair_8 != 0U)
                {
                    uint both_8 = uint(*(kernelContext_62->contexts_0+(at_15 + 7U * _S1109 + n_12)));
                    int _S1136 = coefficient_0(pair_8 & 65535U, both_8 & 255U, _S1112, kernelContext_62);
                    v_34[7U].x = _S1136;
                    int _S1137 = coefficient_0(pair_8 >> 16U, both_8 >> 8U, _S1112, kernelContext_62);
                    v_34[7U].y = _S1137;
                }
                bool _S1138;
                if(any_7 != 0U)
                {
                    _S1138 = _S1100 != 4294967295U;
                }
                else
                {
                    _S1138 = false;
                }
                bool _S1139;
                if(_S1138)
                {
                    _S1139 = depth_6 < int(3);
                }
                else
                {
                    _S1139 = false;
                }
                if(_S1139)
                {
                    uint _S1140 = uint(int(3) - depth_6);
                    unmix_classes_0(&v_34, _S1111 + 16U * uint(kernelContext_62->maps_0[(kernelContext_62->tiles_0+_S1098)->classMap_0 + (y_19 >> _S1140) * (_S1099 / 16U) + ((left_12 + 2U * x_14) >> _S1140)]), kernelContext_62);
                }
                if(_S1114)
                {
                    uint first_18 = _S1110 + (o_2 * _S1097 * rows_12 + y_19) * tileCols_0 + 2U * x_14;
                    *(kernelContext_62->samples_0+first_18) = v_34[0U].x;
                    if(cols_12 > 1U)
                    {
                        *(kernelContext_62->samples_0+(first_18 + 1U)) = v_34[0U].y;
                    }
                }
                if(_S1117)
                {
                    uint first_19 = _S1110 + ((o_2 * _S1097 + 1U) * rows_12 + y_19) * tileCols_0 + 2U * x_14;
                    *(kernelContext_62->samples_0+first_19) = v_34[1U].x;
                    if(cols_12 > 1U)
                    {
                        *(kernelContext_62->samples_0+(first_19 + 1U)) = v_34[1U].y;
                    }
                }
                if(_S1120)
                {
                    uint first_20 = _S1110 + ((o_2 * _S1097 + 2U) * rows_12 + y_19) * tileCols_0 + 2U * x_14;
                    *(kernelContext_62->samples_0+first_20) = v_34[2U].x;
                    if(cols_12 > 1U)
                    {
                        *(kernelContext_62->samples_0+(first_20 + 1U)) = v_34[2U].y;
                    }
                }
                if(_S1123)
                {
                    uint first_21 = _S1110 + ((o_2 * _S1097 + 3U) * rows_12 + y_19) * tileCols_0 + 2U * x_14;
                    *(kernelContext_62->samples_0+first_21) = v_34[3U].x;
                    if(cols_12 > 1U)
                    {
                        *(kernelContext_62->samples_0+(first_21 + 1U)) = v_34[3U].y;
                    }
                }
                if(_S1126)
                {
                    uint first_22 = _S1110 + ((o_2 * _S1097 + 4U) * rows_12 + y_19) * tileCols_0 + 2U * x_14;
                    *(kernelContext_62->samples_0+first_22) = v_34[4U].x;
                    if(cols_12 > 1U)
                    {
                        *(kernelContext_62->samples_0+(first_22 + 1U)) = v_34[4U].y;
                    }
                }
                if(_S1129)
                {
                    uint first_23 = _S1110 + ((o_2 * _S1097 + 5U) * rows_12 + y_19) * tileCols_0 + 2U * x_14;
                    *(kernelContext_62->samples_0+first_23) = v_34[5U].x;
                    if(cols_12 > 1U)
                    {
                        *(kernelContext_62->samples_0+(first_23 + 1U)) = v_34[5U].y;
                    }
                }
                if(_S1132)
                {
                    uint first_24 = _S1110 + ((o_2 * _S1097 + 6U) * rows_12 + y_19) * tileCols_0 + 2U * x_14;
                    *(kernelContext_62->samples_0+first_24) = v_34[6U].x;
                    if(cols_12 > 1U)
                    {
                        *(kernelContext_62->samples_0+(first_24 + 1U)) = v_34[6U].y;
                    }
                }
                if(_S1135)
                {
                    uint first_25 = _S1110 + ((o_2 * _S1097 + 7U) * rows_12 + y_19) * tileCols_0 + 2U * x_14;
                    *(kernelContext_62->samples_0+first_25) = v_34[7U].x;
                    if(cols_12 > 1U)
                    {
                        *(kernelContext_62->samples_0+(first_25 + 1U)) = v_34[7U].y;
                    }
                }
                n_12 = n_12 + 256U;
            }
            uint at_16 = at_15 + _S1097 * _S1109;
            o_2 = o_2 + 1U;
            at_15 = at_16;
        }
        depth_6 = depth_6 - int(1);
    }
    uint shift_9 = (kernelContext_62->tiles_0+_S1098)->lowShift_0;
    uint _S1141 = (kernelContext_62->tiles_0+_S1098)->depthStart_0[_S1103];
    long _S1142 = long((kernelContext_62->tiles_0+_S1098)->lowStep_0);
    long _S1143 = 1LL << ((kernelContext_62->tiles_0+_S1098)->lowShift_0 - 1U);
    n_11 = i_22;
    for(;;)
    {
        if(n_11 < (_S1104 * _S1106))
        {
        }
        else
        {
            break;
        }
        uint _S1144 = n_11 / _S1106;
        uint _S1145 = _S1141 + _S1144 * (_S1099 >> _S1103) + (_S1101 >> _S1103);
        uint _S1146 = n_11 % _S1106;
        *(kernelContext_62->samples_0+(_S1145 + _S1146)) = int((long(*(kernelContext_62->lows_0+(s_2->low_0 + n_11))) * _S1142 + _S1143) >> shift_9);
        n_11 = n_11 + 256U;
    }
    return;
}

void coefficients_1(const wavelet_strip_0 thread* s_3, uint i_23, KernelContext_0 thread* kernelContext_63)
{
    uint n_13;
    uint _S1147 = s_3->components_0;
    uint _S1148 = s_3->tile_0;
    uint _S1149 = uint((kernelContext_63->tiles_0+s_3->tile_0)->paddedCols_0);
    uint _S1150 = (kernelContext_63->tiles_0+s_3->tile_0)->classMix_0;
    uint _S1151 = s_3->index_0 * 128U;
    uint _S1152 = s_3->rows_0;
    uint _S1153 = s_3->depths_0;
    uint _S1154 = s_3->components_0 * ((s_3->rows_0) >> (s_3->depths_0));
    uint _S1155 = s_3->cols_0;
    uint _S1156 = (s_3->cols_0) >> (s_3->depths_0);
    uint _S1157 = s_3->pair_0 + _S1154 * ((_S1156 + 1U) / 2U);
    int depth_7 = int(s_3->depths_0) - int(1);
    uint at_17 = _S1157;
    for(;;)
    {
        if(depth_7 >= int(0))
        {
        }
        else
        {
            break;
        }
        uint _S1158 = uint(depth_7 + int(1));
        uint rows_13 = _S1152 >> _S1158;
        uint cols_13 = _S1155 >> _S1158;
        uint tileCols_1 = _S1149 >> _S1158;
        uint left_13 = _S1151 >> _S1158;
        uint pairs_3 = (cols_13 + 1U) / 2U;
        uint _S1159 = rows_13 * pairs_3;
        uint _S1160 = (kernelContext_63->tiles_0+_S1148)->coefs_0 + _S1147 * rows_13 * tileCols_1 + left_13;
        if(depth_7 == int(0))
        {
            n_13 = 16U * uint((kernelContext_63->tiles_0+_S1148)->classes_0);
        }
        else
        {
            n_13 = 0U;
        }
        uint _S1161 = _S1150 + n_13;
        uint o_3 = 0U;
        for(;;)
        {
            if(o_3 < 3U)
            {
            }
            else
            {
                break;
            }
            uint _S1162 = (kernelContext_63->tiles_0+_S1148)->highStep_0[uint(int(2) * depth_7) + o_3 / 2U];
            uint n_14 = i_23;
            for(;;)
            {
                if(n_14 < _S1159)
                {
                }
                else
                {
                    break;
                }
                uint y_20 = n_14 / pairs_3;
                uint x_15 = n_14 % pairs_3;
                thread array<int2, int(6)> v_35;
                int2 _S1163 = int2(int(0)) ;
                v_35[0U] = _S1163;
                bool _S1164 = 0U < _S1147;
                uint pair_9;
                if(_S1164)
                {
                    pair_9 = *(kernelContext_63->levels_0+(at_17 + n_14));
                }
                else
                {
                    pair_9 = 0U;
                }
                uint any_8 = 0U | pair_9;
                if(pair_9 != 0U)
                {
                    uint both_9 = uint(*(kernelContext_63->contexts_0+(at_17 + n_14)));
                    int _S1165 = coefficient_0(pair_9 & 65535U, both_9 & 255U, _S1162, kernelContext_63);
                    v_35[0U].x = _S1165;
                    int _S1166 = coefficient_0(pair_9 >> 16U, both_9 >> 8U, _S1162, kernelContext_63);
                    v_35[0U].y = _S1166;
                }
                v_35[1U] = _S1163;
                bool _S1167 = 1U < _S1147;
                uint pair_10;
                if(_S1167)
                {
                    pair_10 = *(kernelContext_63->levels_0+(at_17 + _S1159 + n_14));
                }
                else
                {
                    pair_10 = 0U;
                }
                uint any_9 = any_8 | pair_10;
                if(pair_10 != 0U)
                {
                    uint both_10 = uint(*(kernelContext_63->contexts_0+(at_17 + _S1159 + n_14)));
                    int _S1168 = coefficient_0(pair_10 & 65535U, both_10 & 255U, _S1162, kernelContext_63);
                    v_35[1U].x = _S1168;
                    int _S1169 = coefficient_0(pair_10 >> 16U, both_10 >> 8U, _S1162, kernelContext_63);
                    v_35[1U].y = _S1169;
                }
                v_35[2U] = _S1163;
                bool _S1170 = 2U < _S1147;
                uint pair_11;
                if(_S1170)
                {
                    pair_11 = *(kernelContext_63->levels_0+(at_17 + 2U * _S1159 + n_14));
                }
                else
                {
                    pair_11 = 0U;
                }
                uint any_10 = any_9 | pair_11;
                if(pair_11 != 0U)
                {
                    uint both_11 = uint(*(kernelContext_63->contexts_0+(at_17 + 2U * _S1159 + n_14)));
                    int _S1171 = coefficient_0(pair_11 & 65535U, both_11 & 255U, _S1162, kernelContext_63);
                    v_35[2U].x = _S1171;
                    int _S1172 = coefficient_0(pair_11 >> 16U, both_11 >> 8U, _S1162, kernelContext_63);
                    v_35[2U].y = _S1172;
                }
                v_35[3U] = _S1163;
                bool _S1173 = 3U < _S1147;
                uint pair_12;
                if(_S1173)
                {
                    pair_12 = *(kernelContext_63->levels_0+(at_17 + 3U * _S1159 + n_14));
                }
                else
                {
                    pair_12 = 0U;
                }
                uint any_11 = any_10 | pair_12;
                if(pair_12 != 0U)
                {
                    uint both_12 = uint(*(kernelContext_63->contexts_0+(at_17 + 3U * _S1159 + n_14)));
                    int _S1174 = coefficient_0(pair_12 & 65535U, both_12 & 255U, _S1162, kernelContext_63);
                    v_35[3U].x = _S1174;
                    int _S1175 = coefficient_0(pair_12 >> 16U, both_12 >> 8U, _S1162, kernelContext_63);
                    v_35[3U].y = _S1175;
                }
                v_35[4U] = _S1163;
                bool _S1176 = 4U < _S1147;
                uint pair_13;
                if(_S1176)
                {
                    pair_13 = *(kernelContext_63->levels_0+(at_17 + 4U * _S1159 + n_14));
                }
                else
                {
                    pair_13 = 0U;
                }
                uint any_12 = any_11 | pair_13;
                if(pair_13 != 0U)
                {
                    uint both_13 = uint(*(kernelContext_63->contexts_0+(at_17 + 4U * _S1159 + n_14)));
                    int _S1177 = coefficient_0(pair_13 & 65535U, both_13 & 255U, _S1162, kernelContext_63);
                    v_35[4U].x = _S1177;
                    int _S1178 = coefficient_0(pair_13 >> 16U, both_13 >> 8U, _S1162, kernelContext_63);
                    v_35[4U].y = _S1178;
                }
                v_35[5U] = _S1163;
                bool _S1179 = 5U < _S1147;
                uint pair_14;
                if(_S1179)
                {
                    pair_14 = *(kernelContext_63->levels_0+(at_17 + 5U * _S1159 + n_14));
                }
                else
                {
                    pair_14 = 0U;
                }
                uint any_13 = any_12 | pair_14;
                if(pair_14 != 0U)
                {
                    uint both_14 = uint(*(kernelContext_63->contexts_0+(at_17 + 5U * _S1159 + n_14)));
                    int _S1180 = coefficient_0(pair_14 & 65535U, both_14 & 255U, _S1162, kernelContext_63);
                    v_35[5U].x = _S1180;
                    int _S1181 = coefficient_0(pair_14 >> 16U, both_14 >> 8U, _S1162, kernelContext_63);
                    v_35[5U].y = _S1181;
                }
                bool _S1182;
                if(any_13 != 0U)
                {
                    _S1182 = _S1150 != 4294967295U;
                }
                else
                {
                    _S1182 = false;
                }
                bool _S1183;
                if(_S1182)
                {
                    _S1183 = depth_7 < int(3);
                }
                else
                {
                    _S1183 = false;
                }
                if(_S1183)
                {
                    uint _S1184 = uint(int(3) - depth_7);
                    unmix_classes_1(&v_35, _S1161 + 16U * uint(kernelContext_63->maps_0[(kernelContext_63->tiles_0+_S1148)->classMap_0 + (y_20 >> _S1184) * (_S1149 / 16U) + ((left_13 + 2U * x_15) >> _S1184)]), kernelContext_63);
                }
                if(_S1164)
                {
                    uint first_26 = _S1160 + (o_3 * _S1147 * rows_13 + y_20) * tileCols_1 + 2U * x_15;
                    *(kernelContext_63->samples_0+first_26) = v_35[0U].x;
                    if(cols_13 > 1U)
                    {
                        *(kernelContext_63->samples_0+(first_26 + 1U)) = v_35[0U].y;
                    }
                }
                if(_S1167)
                {
                    uint first_27 = _S1160 + ((o_3 * _S1147 + 1U) * rows_13 + y_20) * tileCols_1 + 2U * x_15;
                    *(kernelContext_63->samples_0+first_27) = v_35[1U].x;
                    if(cols_13 > 1U)
                    {
                        *(kernelContext_63->samples_0+(first_27 + 1U)) = v_35[1U].y;
                    }
                }
                if(_S1170)
                {
                    uint first_28 = _S1160 + ((o_3 * _S1147 + 2U) * rows_13 + y_20) * tileCols_1 + 2U * x_15;
                    *(kernelContext_63->samples_0+first_28) = v_35[2U].x;
                    if(cols_13 > 1U)
                    {
                        *(kernelContext_63->samples_0+(first_28 + 1U)) = v_35[2U].y;
                    }
                }
                if(_S1173)
                {
                    uint first_29 = _S1160 + ((o_3 * _S1147 + 3U) * rows_13 + y_20) * tileCols_1 + 2U * x_15;
                    *(kernelContext_63->samples_0+first_29) = v_35[3U].x;
                    if(cols_13 > 1U)
                    {
                        *(kernelContext_63->samples_0+(first_29 + 1U)) = v_35[3U].y;
                    }
                }
                if(_S1176)
                {
                    uint first_30 = _S1160 + ((o_3 * _S1147 + 4U) * rows_13 + y_20) * tileCols_1 + 2U * x_15;
                    *(kernelContext_63->samples_0+first_30) = v_35[4U].x;
                    if(cols_13 > 1U)
                    {
                        *(kernelContext_63->samples_0+(first_30 + 1U)) = v_35[4U].y;
                    }
                }
                if(_S1179)
                {
                    uint first_31 = _S1160 + ((o_3 * _S1147 + 5U) * rows_13 + y_20) * tileCols_1 + 2U * x_15;
                    *(kernelContext_63->samples_0+first_31) = v_35[5U].x;
                    if(cols_13 > 1U)
                    {
                        *(kernelContext_63->samples_0+(first_31 + 1U)) = v_35[5U].y;
                    }
                }
                n_14 = n_14 + 256U;
            }
            uint at_18 = at_17 + _S1147 * _S1159;
            o_3 = o_3 + 1U;
            at_17 = at_18;
        }
        depth_7 = depth_7 - int(1);
    }
    uint shift_10 = (kernelContext_63->tiles_0+_S1148)->lowShift_0;
    uint _S1185 = (kernelContext_63->tiles_0+_S1148)->depthStart_0[_S1153];
    long _S1186 = long((kernelContext_63->tiles_0+_S1148)->lowStep_0);
    long _S1187 = 1LL << ((kernelContext_63->tiles_0+_S1148)->lowShift_0 - 1U);
    n_13 = i_23;
    for(;;)
    {
        if(n_13 < (_S1154 * _S1156))
        {
        }
        else
        {
            break;
        }
        uint _S1188 = n_13 / _S1156;
        uint _S1189 = _S1185 + _S1188 * (_S1149 >> _S1153) + (_S1151 >> _S1153);
        uint _S1190 = n_13 % _S1156;
        *(kernelContext_63->samples_0+(_S1189 + _S1190)) = int((long(*(kernelContext_63->lows_0+(s_3->low_0 + n_13))) * _S1186 + _S1187) >> shift_10);
        n_13 = n_13 + 256U;
    }
    return;
}

void coefficients_2(const wavelet_strip_0 thread* s_4, uint i_24, KernelContext_0 thread* kernelContext_64)
{
    uint n_15;
    uint _S1191 = s_4->components_0;
    uint _S1192 = s_4->tile_0;
    uint _S1193 = uint((kernelContext_64->tiles_0+s_4->tile_0)->paddedCols_0);
    uint _S1194 = (kernelContext_64->tiles_0+s_4->tile_0)->classMix_0;
    uint _S1195 = s_4->index_0 * 128U;
    uint _S1196 = s_4->rows_0;
    uint _S1197 = s_4->depths_0;
    uint _S1198 = s_4->components_0 * ((s_4->rows_0) >> (s_4->depths_0));
    uint _S1199 = s_4->cols_0;
    uint _S1200 = (s_4->cols_0) >> (s_4->depths_0);
    uint _S1201 = s_4->pair_0 + _S1198 * ((_S1200 + 1U) / 2U);
    int depth_8 = int(s_4->depths_0) - int(1);
    uint at_19 = _S1201;
    for(;;)
    {
        if(depth_8 >= int(0))
        {
        }
        else
        {
            break;
        }
        uint _S1202 = uint(depth_8 + int(1));
        uint rows_14 = _S1196 >> _S1202;
        uint cols_14 = _S1199 >> _S1202;
        uint tileCols_2 = _S1193 >> _S1202;
        uint left_14 = _S1195 >> _S1202;
        uint pairs_4 = (cols_14 + 1U) / 2U;
        uint _S1203 = rows_14 * pairs_4;
        uint _S1204 = (kernelContext_64->tiles_0+_S1192)->coefs_0 + _S1191 * rows_14 * tileCols_2 + left_14;
        if(depth_8 == int(0))
        {
            n_15 = 16U * uint((kernelContext_64->tiles_0+_S1192)->classes_0);
        }
        else
        {
            n_15 = 0U;
        }
        uint _S1205 = _S1194 + n_15;
        uint o_4 = 0U;
        for(;;)
        {
            if(o_4 < 3U)
            {
            }
            else
            {
                break;
            }
            uint _S1206 = (kernelContext_64->tiles_0+_S1192)->highStep_0[uint(int(2) * depth_8) + o_4 / 2U];
            uint n_16 = i_24;
            for(;;)
            {
                if(n_16 < _S1203)
                {
                }
                else
                {
                    break;
                }
                uint y_21 = n_16 / pairs_4;
                uint x_16 = n_16 % pairs_4;
                thread array<int2, int(4)> v_36;
                int2 _S1207 = int2(int(0)) ;
                v_36[0U] = _S1207;
                bool _S1208 = 0U < _S1191;
                uint pair_15;
                if(_S1208)
                {
                    pair_15 = *(kernelContext_64->levels_0+(at_19 + n_16));
                }
                else
                {
                    pair_15 = 0U;
                }
                uint any_14 = 0U | pair_15;
                if(pair_15 != 0U)
                {
                    uint both_15 = uint(*(kernelContext_64->contexts_0+(at_19 + n_16)));
                    int _S1209 = coefficient_0(pair_15 & 65535U, both_15 & 255U, _S1206, kernelContext_64);
                    v_36[0U].x = _S1209;
                    int _S1210 = coefficient_0(pair_15 >> 16U, both_15 >> 8U, _S1206, kernelContext_64);
                    v_36[0U].y = _S1210;
                }
                v_36[1U] = _S1207;
                bool _S1211 = 1U < _S1191;
                uint pair_16;
                if(_S1211)
                {
                    pair_16 = *(kernelContext_64->levels_0+(at_19 + _S1203 + n_16));
                }
                else
                {
                    pair_16 = 0U;
                }
                uint any_15 = any_14 | pair_16;
                if(pair_16 != 0U)
                {
                    uint both_16 = uint(*(kernelContext_64->contexts_0+(at_19 + _S1203 + n_16)));
                    int _S1212 = coefficient_0(pair_16 & 65535U, both_16 & 255U, _S1206, kernelContext_64);
                    v_36[1U].x = _S1212;
                    int _S1213 = coefficient_0(pair_16 >> 16U, both_16 >> 8U, _S1206, kernelContext_64);
                    v_36[1U].y = _S1213;
                }
                v_36[2U] = _S1207;
                bool _S1214 = 2U < _S1191;
                uint pair_17;
                if(_S1214)
                {
                    pair_17 = *(kernelContext_64->levels_0+(at_19 + 2U * _S1203 + n_16));
                }
                else
                {
                    pair_17 = 0U;
                }
                uint any_16 = any_15 | pair_17;
                if(pair_17 != 0U)
                {
                    uint both_17 = uint(*(kernelContext_64->contexts_0+(at_19 + 2U * _S1203 + n_16)));
                    int _S1215 = coefficient_0(pair_17 & 65535U, both_17 & 255U, _S1206, kernelContext_64);
                    v_36[2U].x = _S1215;
                    int _S1216 = coefficient_0(pair_17 >> 16U, both_17 >> 8U, _S1206, kernelContext_64);
                    v_36[2U].y = _S1216;
                }
                v_36[3U] = _S1207;
                bool _S1217 = 3U < _S1191;
                uint pair_18;
                if(_S1217)
                {
                    pair_18 = *(kernelContext_64->levels_0+(at_19 + 3U * _S1203 + n_16));
                }
                else
                {
                    pair_18 = 0U;
                }
                uint any_17 = any_16 | pair_18;
                if(pair_18 != 0U)
                {
                    uint both_18 = uint(*(kernelContext_64->contexts_0+(at_19 + 3U * _S1203 + n_16)));
                    int _S1218 = coefficient_0(pair_18 & 65535U, both_18 & 255U, _S1206, kernelContext_64);
                    v_36[3U].x = _S1218;
                    int _S1219 = coefficient_0(pair_18 >> 16U, both_18 >> 8U, _S1206, kernelContext_64);
                    v_36[3U].y = _S1219;
                }
                bool _S1220;
                if(any_17 != 0U)
                {
                    _S1220 = _S1194 != 4294967295U;
                }
                else
                {
                    _S1220 = false;
                }
                bool _S1221;
                if(_S1220)
                {
                    _S1221 = depth_8 < int(3);
                }
                else
                {
                    _S1221 = false;
                }
                if(_S1221)
                {
                    uint _S1222 = uint(int(3) - depth_8);
                    unmix_classes_2(&v_36, _S1205 + 16U * uint(kernelContext_64->maps_0[(kernelContext_64->tiles_0+_S1192)->classMap_0 + (y_21 >> _S1222) * (_S1193 / 16U) + ((left_14 + 2U * x_16) >> _S1222)]), kernelContext_64);
                }
                if(_S1208)
                {
                    uint first_32 = _S1204 + (o_4 * _S1191 * rows_14 + y_21) * tileCols_2 + 2U * x_16;
                    *(kernelContext_64->samples_0+first_32) = v_36[0U].x;
                    if(cols_14 > 1U)
                    {
                        *(kernelContext_64->samples_0+(first_32 + 1U)) = v_36[0U].y;
                    }
                }
                if(_S1211)
                {
                    uint first_33 = _S1204 + ((o_4 * _S1191 + 1U) * rows_14 + y_21) * tileCols_2 + 2U * x_16;
                    *(kernelContext_64->samples_0+first_33) = v_36[1U].x;
                    if(cols_14 > 1U)
                    {
                        *(kernelContext_64->samples_0+(first_33 + 1U)) = v_36[1U].y;
                    }
                }
                if(_S1214)
                {
                    uint first_34 = _S1204 + ((o_4 * _S1191 + 2U) * rows_14 + y_21) * tileCols_2 + 2U * x_16;
                    *(kernelContext_64->samples_0+first_34) = v_36[2U].x;
                    if(cols_14 > 1U)
                    {
                        *(kernelContext_64->samples_0+(first_34 + 1U)) = v_36[2U].y;
                    }
                }
                if(_S1217)
                {
                    uint first_35 = _S1204 + ((o_4 * _S1191 + 3U) * rows_14 + y_21) * tileCols_2 + 2U * x_16;
                    *(kernelContext_64->samples_0+first_35) = v_36[3U].x;
                    if(cols_14 > 1U)
                    {
                        *(kernelContext_64->samples_0+(first_35 + 1U)) = v_36[3U].y;
                    }
                }
                n_16 = n_16 + 256U;
            }
            uint at_20 = at_19 + _S1191 * _S1203;
            o_4 = o_4 + 1U;
            at_19 = at_20;
        }
        depth_8 = depth_8 - int(1);
    }
    uint shift_11 = (kernelContext_64->tiles_0+_S1192)->lowShift_0;
    uint _S1223 = (kernelContext_64->tiles_0+_S1192)->depthStart_0[_S1197];
    long _S1224 = long((kernelContext_64->tiles_0+_S1192)->lowStep_0);
    long _S1225 = 1LL << ((kernelContext_64->tiles_0+_S1192)->lowShift_0 - 1U);
    n_15 = i_24;
    for(;;)
    {
        if(n_15 < (_S1198 * _S1200))
        {
        }
        else
        {
            break;
        }
        uint _S1226 = n_15 / _S1200;
        uint _S1227 = _S1223 + _S1226 * (_S1193 >> _S1197) + (_S1195 >> _S1197);
        uint _S1228 = n_15 % _S1200;
        *(kernelContext_64->samples_0+(_S1227 + _S1228)) = int((long(*(kernelContext_64->lows_0+(s_4->low_0 + n_15))) * _S1224 + _S1225) >> shift_11);
        n_15 = n_15 + 256U;
    }
    return;
}

void coefficients_3(const wavelet_strip_0 thread* s_5, uint i_25, KernelContext_0 thread* kernelContext_65)
{
    uint n_17;
    uint _S1229 = s_5->components_0;
    uint _S1230 = s_5->tile_0;
    uint _S1231 = uint((kernelContext_65->tiles_0+s_5->tile_0)->paddedCols_0);
    uint _S1232 = (kernelContext_65->tiles_0+s_5->tile_0)->classMix_0;
    uint _S1233 = s_5->index_0 * 128U;
    uint _S1234 = s_5->rows_0;
    uint _S1235 = s_5->depths_0;
    uint _S1236 = s_5->components_0 * ((s_5->rows_0) >> (s_5->depths_0));
    uint _S1237 = s_5->cols_0;
    uint _S1238 = (s_5->cols_0) >> (s_5->depths_0);
    uint _S1239 = s_5->pair_0 + _S1236 * ((_S1238 + 1U) / 2U);
    int depth_9 = int(s_5->depths_0) - int(1);
    uint at_21 = _S1239;
    for(;;)
    {
        if(depth_9 >= int(0))
        {
        }
        else
        {
            break;
        }
        uint _S1240 = uint(depth_9 + int(1));
        uint rows_15 = _S1234 >> _S1240;
        uint cols_15 = _S1237 >> _S1240;
        uint tileCols_3 = _S1231 >> _S1240;
        uint left_15 = _S1233 >> _S1240;
        uint pairs_5 = (cols_15 + 1U) / 2U;
        uint _S1241 = rows_15 * pairs_5;
        uint _S1242 = (kernelContext_65->tiles_0+_S1230)->coefs_0 + _S1229 * rows_15 * tileCols_3 + left_15;
        if(depth_9 == int(0))
        {
            n_17 = 16U * uint((kernelContext_65->tiles_0+_S1230)->classes_0);
        }
        else
        {
            n_17 = 0U;
        }
        uint _S1243 = _S1232 + n_17;
        uint o_5 = 0U;
        for(;;)
        {
            if(o_5 < 3U)
            {
            }
            else
            {
                break;
            }
            uint _S1244 = (kernelContext_65->tiles_0+_S1230)->highStep_0[uint(int(2) * depth_9) + o_5 / 2U];
            uint n_18 = i_25;
            for(;;)
            {
                if(n_18 < _S1241)
                {
                }
                else
                {
                    break;
                }
                uint y_22 = n_18 / pairs_5;
                uint x_17 = n_18 % pairs_5;
                thread array<int2, int(2)> v_37;
                int2 _S1245 = int2(int(0)) ;
                v_37[0U] = _S1245;
                bool _S1246 = 0U < _S1229;
                uint pair_19;
                if(_S1246)
                {
                    pair_19 = *(kernelContext_65->levels_0+(at_21 + n_18));
                }
                else
                {
                    pair_19 = 0U;
                }
                uint any_18 = 0U | pair_19;
                if(pair_19 != 0U)
                {
                    uint both_19 = uint(*(kernelContext_65->contexts_0+(at_21 + n_18)));
                    int _S1247 = coefficient_0(pair_19 & 65535U, both_19 & 255U, _S1244, kernelContext_65);
                    v_37[0U].x = _S1247;
                    int _S1248 = coefficient_0(pair_19 >> 16U, both_19 >> 8U, _S1244, kernelContext_65);
                    v_37[0U].y = _S1248;
                }
                v_37[1U] = _S1245;
                bool _S1249 = 1U < _S1229;
                uint pair_20;
                if(_S1249)
                {
                    pair_20 = *(kernelContext_65->levels_0+(at_21 + _S1241 + n_18));
                }
                else
                {
                    pair_20 = 0U;
                }
                uint any_19 = any_18 | pair_20;
                if(pair_20 != 0U)
                {
                    uint both_20 = uint(*(kernelContext_65->contexts_0+(at_21 + _S1241 + n_18)));
                    int _S1250 = coefficient_0(pair_20 & 65535U, both_20 & 255U, _S1244, kernelContext_65);
                    v_37[1U].x = _S1250;
                    int _S1251 = coefficient_0(pair_20 >> 16U, both_20 >> 8U, _S1244, kernelContext_65);
                    v_37[1U].y = _S1251;
                }
                bool _S1252;
                if(any_19 != 0U)
                {
                    _S1252 = _S1232 != 4294967295U;
                }
                else
                {
                    _S1252 = false;
                }
                bool _S1253;
                if(_S1252)
                {
                    _S1253 = depth_9 < int(3);
                }
                else
                {
                    _S1253 = false;
                }
                if(_S1253)
                {
                    uint _S1254 = uint(int(3) - depth_9);
                    unmix_classes_3(&v_37, _S1243 + 16U * uint(kernelContext_65->maps_0[(kernelContext_65->tiles_0+_S1230)->classMap_0 + (y_22 >> _S1254) * (_S1231 / 16U) + ((left_15 + 2U * x_17) >> _S1254)]), kernelContext_65);
                }
                if(_S1246)
                {
                    uint first_36 = _S1242 + (o_5 * _S1229 * rows_15 + y_22) * tileCols_3 + 2U * x_17;
                    *(kernelContext_65->samples_0+first_36) = v_37[0U].x;
                    if(cols_15 > 1U)
                    {
                        *(kernelContext_65->samples_0+(first_36 + 1U)) = v_37[0U].y;
                    }
                }
                if(_S1249)
                {
                    uint first_37 = _S1242 + ((o_5 * _S1229 + 1U) * rows_15 + y_22) * tileCols_3 + 2U * x_17;
                    *(kernelContext_65->samples_0+first_37) = v_37[1U].x;
                    if(cols_15 > 1U)
                    {
                        *(kernelContext_65->samples_0+(first_37 + 1U)) = v_37[1U].y;
                    }
                }
                n_18 = n_18 + 256U;
            }
            uint at_22 = at_21 + _S1229 * _S1241;
            o_5 = o_5 + 1U;
            at_21 = at_22;
        }
        depth_9 = depth_9 - int(1);
    }
    uint shift_12 = (kernelContext_65->tiles_0+_S1230)->lowShift_0;
    uint _S1255 = (kernelContext_65->tiles_0+_S1230)->depthStart_0[_S1235];
    long _S1256 = long((kernelContext_65->tiles_0+_S1230)->lowStep_0);
    long _S1257 = 1LL << ((kernelContext_65->tiles_0+_S1230)->lowShift_0 - 1U);
    n_17 = i_25;
    for(;;)
    {
        if(n_17 < (_S1236 * _S1238))
        {
        }
        else
        {
            break;
        }
        uint _S1258 = n_17 / _S1238;
        uint _S1259 = _S1255 + _S1258 * (_S1231 >> _S1235) + (_S1233 >> _S1235);
        uint _S1260 = n_17 % _S1238;
        *(kernelContext_65->samples_0+(_S1259 + _S1260)) = int((long(*(kernelContext_65->lows_0+(s_5->low_0 + n_17))) * _S1256 + _S1257) >> shift_12);
        n_17 = n_17 + 256U;
    }
    return;
}

void coefficients_4(const wavelet_strip_0 thread* s_6, uint i_26, KernelContext_0 thread* kernelContext_66)
{
    uint n_19;
    uint _S1261 = s_6->components_0;
    uint _S1262 = s_6->tile_0;
    uint _S1263 = uint((kernelContext_66->tiles_0+s_6->tile_0)->paddedCols_0);
    uint _S1264 = (kernelContext_66->tiles_0+s_6->tile_0)->classMix_0;
    uint _S1265 = s_6->index_0 * 128U;
    uint _S1266 = s_6->rows_0;
    uint _S1267 = s_6->depths_0;
    uint _S1268 = s_6->components_0 * ((s_6->rows_0) >> (s_6->depths_0));
    uint _S1269 = s_6->cols_0;
    uint _S1270 = (s_6->cols_0) >> (s_6->depths_0);
    uint _S1271 = s_6->pair_0 + _S1268 * ((_S1270 + 1U) / 2U);
    int depth_10 = int(s_6->depths_0) - int(1);
    uint at_23 = _S1271;
    for(;;)
    {
        if(depth_10 >= int(0))
        {
        }
        else
        {
            break;
        }
        uint _S1272 = uint(depth_10 + int(1));
        uint rows_16 = _S1266 >> _S1272;
        uint cols_16 = _S1269 >> _S1272;
        uint tileCols_4 = _S1263 >> _S1272;
        uint left_16 = _S1265 >> _S1272;
        uint pairs_6 = (cols_16 + 1U) / 2U;
        uint _S1273 = rows_16 * pairs_6;
        uint _S1274 = (kernelContext_66->tiles_0+_S1262)->coefs_0 + _S1261 * rows_16 * tileCols_4 + left_16;
        if(depth_10 == int(0))
        {
            n_19 = 16U * uint((kernelContext_66->tiles_0+_S1262)->classes_0);
        }
        else
        {
            n_19 = 0U;
        }
        uint _S1275 = _S1264 + n_19;
        uint o_6 = 0U;
        for(;;)
        {
            if(o_6 < 3U)
            {
            }
            else
            {
                break;
            }
            uint _S1276 = (kernelContext_66->tiles_0+_S1262)->highStep_0[uint(int(2) * depth_10) + o_6 / 2U];
            uint n_20 = i_26;
            for(;;)
            {
                if(n_20 < _S1273)
                {
                }
                else
                {
                    break;
                }
                uint y_23 = n_20 / pairs_6;
                uint x_18 = n_20 % pairs_6;
                thread array<int2, int(1)> v_38;
                v_38[0U] = int2(int(0)) ;
                bool _S1277 = 0U < _S1261;
                uint pair_21;
                if(_S1277)
                {
                    pair_21 = *(kernelContext_66->levels_0+(at_23 + n_20));
                }
                else
                {
                    pair_21 = 0U;
                }
                uint any_20 = 0U | pair_21;
                if(pair_21 != 0U)
                {
                    uint both_21 = uint(*(kernelContext_66->contexts_0+(at_23 + n_20)));
                    int _S1278 = coefficient_0(pair_21 & 65535U, both_21 & 255U, _S1276, kernelContext_66);
                    v_38[0U].x = _S1278;
                    int _S1279 = coefficient_0(pair_21 >> 16U, both_21 >> 8U, _S1276, kernelContext_66);
                    v_38[0U].y = _S1279;
                }
                bool _S1280;
                if(any_20 != 0U)
                {
                    _S1280 = _S1264 != 4294967295U;
                }
                else
                {
                    _S1280 = false;
                }
                bool _S1281;
                if(_S1280)
                {
                    _S1281 = depth_10 < int(3);
                }
                else
                {
                    _S1281 = false;
                }
                if(_S1281)
                {
                    uint _S1282 = uint(int(3) - depth_10);
                    unmix_classes_4(&v_38, _S1275 + 16U * uint(kernelContext_66->maps_0[(kernelContext_66->tiles_0+_S1262)->classMap_0 + (y_23 >> _S1282) * (_S1263 / 16U) + ((left_16 + 2U * x_18) >> _S1282)]), kernelContext_66);
                }
                if(_S1277)
                {
                    uint first_38 = _S1274 + (o_6 * _S1261 * rows_16 + y_23) * tileCols_4 + 2U * x_18;
                    *(kernelContext_66->samples_0+first_38) = v_38[0U].x;
                    if(cols_16 > 1U)
                    {
                        *(kernelContext_66->samples_0+(first_38 + 1U)) = v_38[0U].y;
                    }
                }
                n_20 = n_20 + 256U;
            }
            uint at_24 = at_23 + _S1261 * _S1273;
            o_6 = o_6 + 1U;
            at_23 = at_24;
        }
        depth_10 = depth_10 - int(1);
    }
    uint shift_13 = (kernelContext_66->tiles_0+_S1262)->lowShift_0;
    uint _S1283 = (kernelContext_66->tiles_0+_S1262)->depthStart_0[_S1267];
    long _S1284 = long((kernelContext_66->tiles_0+_S1262)->lowStep_0);
    long _S1285 = 1LL << ((kernelContext_66->tiles_0+_S1262)->lowShift_0 - 1U);
    n_19 = i_26;
    for(;;)
    {
        if(n_19 < (_S1268 * _S1270))
        {
        }
        else
        {
            break;
        }
        uint _S1286 = n_19 / _S1270;
        uint _S1287 = _S1283 + _S1286 * (_S1263 >> _S1267) + (_S1265 >> _S1267);
        uint _S1288 = n_19 % _S1270;
        *(kernelContext_66->samples_0+(_S1287 + _S1288)) = int((long(*(kernelContext_66->lows_0+(s_6->low_0 + n_19))) * _S1284 + _S1285) >> shift_13);
        n_19 = n_19 + 256U;
    }
    return;
}

uint scale_at_0(uint of_0, KernelContext_0 thread* kernelContext_67)
{
    return ((*kernelContext_67->known_0)[of_0]) & 63U;
}

uint peak_at_0(uint of_1, KernelContext_0 thread* kernelContext_68)
{
    return ((*kernelContext_68->known_0)[of_1]) >> 6U;
}

uint helpers_0(uint component_6, uint subband_0, KernelContext_0 thread* kernelContext_69)
{
    uint kind_1;
    if(subband_0 != 0U)
    {
        kind_1 = (subband_0 - 1U) % 3U;
    }
    else
    {
        kind_1 = 0U;
    }
    uint own_0 = component_6 * 22U + subband_0;
    bool _S1289;
    if(subband_0 > 3U)
    {
        uint _S1290 = scale_at_0(own_0 - 3U, kernelContext_69);
        _S1289 = _S1290 != 0U;
    }
    else
    {
        _S1289 = false;
    }
    uint has_3;
    uint bits_0;
    if(_S1289)
    {
        uint _S1291 = peak_at_0(own_0 - 3U, kernelContext_69);
        uint bits_1 = 0U | _S1291;
        has_3 = 1U;
        bits_0 = bits_1;
    }
    else
    {
        has_3 = 0U;
        bits_0 = 0U;
    }
    if(component_6 > 0U)
    {
        uint _S1292 = scale_at_0(own_0 - 22U, kernelContext_69);
        _S1289 = _S1292 != 0U;
    }
    else
    {
        _S1289 = false;
    }
    if(_S1289)
    {
        uint has_4 = has_3 | 2U;
        uint _S1293 = peak_at_0(own_0 - 22U, kernelContext_69);
        uint bits_2 = bits_0 | _S1293;
        has_3 = has_4;
        bits_0 = bits_2;
    }
    if(component_6 > 1U)
    {
        uint _S1294 = scale_at_0(own_0 - 44U, kernelContext_69);
        _S1289 = _S1294 != 0U;
    }
    else
    {
        _S1289 = false;
    }
    if(_S1289)
    {
        uint has_5 = has_3 | 4U;
        uint _S1295 = peak_at_0(own_0 - 44U, kernelContext_69);
        uint bits_3 = bits_0 | _S1295;
        has_3 = has_5;
        bits_0 = bits_3;
    }
    if(kind_1 > 0U)
    {
        uint _S1296 = scale_at_0(own_0 - 1U, kernelContext_69);
        _S1289 = _S1296 != 0U;
    }
    else
    {
        _S1289 = false;
    }
    if(_S1289)
    {
        uint has_6 = has_3 | 8U;
        uint _S1297 = peak_at_0(own_0 - 1U, kernelContext_69);
        uint bits_4 = bits_0 | _S1297;
        has_3 = has_6;
        bits_0 = bits_4;
    }
    if(kind_1 > 1U)
    {
        uint _S1298 = scale_at_0(own_0 - 2U, kernelContext_69);
        _S1289 = _S1298 != 0U;
    }
    else
    {
        _S1289 = false;
    }
    if(_S1289)
    {
        uint has_7 = has_3 | 16U;
        uint _S1299 = peak_at_0(own_0 - 2U, kernelContext_69);
        bits_0 = bits_0 | _S1299;
        has_3 = has_7;
    }
    if(bits_0 > 1023U)
    {
        kind_1 = has_3 | 32U;
    }
    else
    {
        kind_1 = has_3;
    }
    return kind_1;
}

struct strip_band_0
{
    uint rows_17;
    uint half_2;
    uint keep_0;
    uint area_7;
    uint at_25;
};

uint halvings_of_0(const wavelet_strip_0 thread* s_7, uint subband_1)
{
    uint _S1300 = s_7->depths_0;
    uint _S1301;
    if(subband_1 != 0U)
    {
        _S1301 = min((subband_1 - 1U) / 3U, _S1300);
    }
    else
    {
        _S1301 = 0U;
    }
    return _S1300 - _S1301;
}

strip_band_0 band_of_0(uint lane_2, const wavelet_strip_0 thread* s_8, uint component_7, uint subband_2, KernelContext_0 thread* kernelContext_70)
{
    uint _S1302 = halvings_of_0(s_8, subband_2);
    uint cols_17 = (s_8->cols_0) >> _S1302;
    thread strip_band_0 h_4;
    (&h_4)->rows_17 = (s_8->rows_0) >> _S1302;
    (&h_4)->half_2 = (cols_17 + 1U) / 2U;
    uint _S1303 = 2U * lane_2;
    int _S1304;
    if(_S1303 < cols_17)
    {
        _S1304 = int(32767);
    }
    else
    {
        _S1304 = int(0);
    }
    int _S1305;
    if((_S1303 + 1U) < cols_17)
    {
        _S1305 = int(2147418112);
    }
    else
    {
        _S1305 = int(0);
    }
    (&h_4)->keep_0 = uint(_S1304 | _S1305);
    uint _S1306 = (&h_4)->rows_17 * (&h_4)->half_2;
    (&h_4)->area_7 = _S1306;
    (&h_4)->at_25 = s_8->pair_0 + (*kernelContext_70->first_0)[subband_2] + component_7 * _S1306;
    return h_4;
}

uint scale_at_1(uint of_2, KernelContext_0 thread* kernelContext_71)
{
    return ((*kernelContext_71->known_0)[of_2]) & 63U;
}

struct sign_weights_0
{
    array<uint, int(5)> w_17;
    int left_17;
    int right_1;
};

sign_weights_0 read_sign_weights_0(bit_stream_0 thread* d_7, uint depth_11, uint area_8, uint component_8, uint subband_3, uint past_0, KernelContext_0 thread* kernelContext_72)
{
    bool _S1307;
    int _S1308;
    bool _S1309;
    bool _S1310;
    uint _S1311 = (min(depth_11 - (subband_3 + 2U) / 3U, 3U) * 3U + (subband_3 - 1U) % 3U) * 21U;
    uint _S1312 = scale_at_1(component_8 * 22U + subband_3, kernelContext_72);
    int e_2 = (int(_S1312) - int(34)) >> 1U;
    thread array<int, int(21)> w_18;
    w_18[0U] = int((kernelContext_72->tables_0+int(0))->signs_0[_S1311]);
    w_18[1U] = int((kernelContext_72->tables_0+int(0))->signs_0[_S1311 + 1U]);
    w_18[2U] = int((kernelContext_72->tables_0+int(0))->signs_0[_S1311 + 2U]);
    w_18[3U] = int((kernelContext_72->tables_0+int(0))->signs_0[_S1311 + 3U]);
    w_18[4U] = int((kernelContext_72->tables_0+int(0))->signs_0[_S1311 + 4U]);
    w_18[5U] = int((kernelContext_72->tables_0+int(0))->signs_0[_S1311 + 5U]);
    w_18[6U] = int((kernelContext_72->tables_0+int(0))->signs_0[_S1311 + 6U]);
    w_18[7U] = int((kernelContext_72->tables_0+int(0))->signs_0[_S1311 + 7U]);
    w_18[8U] = int((kernelContext_72->tables_0+int(0))->signs_0[_S1311 + 8U]);
    w_18[9U] = int((kernelContext_72->tables_0+int(0))->signs_0[_S1311 + 9U]);
    w_18[10U] = int((kernelContext_72->tables_0+int(0))->signs_0[_S1311 + 10U]);
    w_18[11U] = int((kernelContext_72->tables_0+int(0))->signs_0[_S1311 + 11U]);
    w_18[12U] = int((kernelContext_72->tables_0+int(0))->signs_0[_S1311 + 12U]);
    w_18[13U] = int((kernelContext_72->tables_0+int(0))->signs_0[_S1311 + 13U]);
    w_18[14U] = int((kernelContext_72->tables_0+int(0))->signs_0[_S1311 + 14U]);
    w_18[15U] = int((kernelContext_72->tables_0+int(0))->signs_0[_S1311 + 15U]);
    w_18[16U] = int((kernelContext_72->tables_0+int(0))->signs_0[_S1311 + 16U]);
    w_18[17U] = int((kernelContext_72->tables_0+int(0))->signs_0[_S1311 + 17U]);
    w_18[18U] = int((kernelContext_72->tables_0+int(0))->signs_0[_S1311 + 18U]);
    w_18[19U] = int((kernelContext_72->tables_0+int(0))->signs_0[_S1311 + 19U]);
    w_18[20U] = int((kernelContext_72->tables_0+int(0))->signs_0[_S1311 + 20U]);
    uint _S1313;
    if(e_2 < int(0))
    {
        _S1313 = area_8 >> uint(- e_2);
    }
    else
    {
        _S1313 = area_8 << uint(e_2);
    }
    bool _S1314;
    if(_S1313 >= 256U)
    {
        uint _S1315 = d_7->raw_0;
        d_7->raw_0 = d_7->raw_0 + 1U;
        uint _S1316 = raw_window_0(_S1315, kernelContext_72);
        _S1314 = (_S1316 & 1U) != 0U;
    }
    else
    {
        _S1314 = false;
    }
    if(_S1314)
    {
        for(;;)
        {
            for(;;)
            {
                for(;;)
                {
                    bool _S1317 = ((past_0 >> 0U) & 1U) == 0U;
                    _S1307 = _S1317;
                    if(_S1317)
                    {
                        break;
                    }
                    uint _S1318 = raw_window_0(d_7->raw_0, kernelContext_72);
                    uint n_21 = firstbitlow_0(_S1318 | 64U);
                    uint _S1319 = 1U << n_21;
                    uint _S1320 = 2U * n_21;
                    uint x_19 = (((_S1319 | ((_S1318 >> (n_21 + 1U)) & (_S1319 - 1U))) - 1U) << 3U) | ((_S1318 >> (_S1320 + 1U)) & 7U);
                    d_7->raw_0 = d_7->raw_0 + (_S1320 + 4U);
                    int _S1321 = w_18[0U];
                    if((x_19 & 1U) != 0U)
                    {
                        _S1308 = - int(x_19 / 2U) - int(1);
                    }
                    else
                    {
                        _S1308 = int(x_19 / 2U);
                    }
                    w_18[0U] = clamp(_S1321 + _S1308, int(-127), int(127));
                    break;
                }
                break;
            }
            for(;;)
            {
                for(;;)
                {
                    if(_S1307)
                    {
                        break;
                    }
                    uint _S1322 = raw_window_0(d_7->raw_0, kernelContext_72);
                    uint n_22 = firstbitlow_0(_S1322 | 64U);
                    uint _S1323 = 1U << n_22;
                    uint _S1324 = 2U * n_22;
                    uint x_20 = (((_S1323 | ((_S1322 >> (n_22 + 1U)) & (_S1323 - 1U))) - 1U) << 3U) | ((_S1322 >> (_S1324 + 1U)) & 7U);
                    d_7->raw_0 = d_7->raw_0 + (_S1324 + 4U);
                    int _S1325 = w_18[1U];
                    if((x_20 & 1U) != 0U)
                    {
                        _S1308 = - int(x_20 / 2U) - int(1);
                    }
                    else
                    {
                        _S1308 = int(x_20 / 2U);
                    }
                    w_18[1U] = clamp(_S1325 + _S1308, int(-127), int(127));
                    break;
                }
                break;
            }
            for(;;)
            {
                for(;;)
                {
                    if(_S1307)
                    {
                        break;
                    }
                    uint _S1326 = raw_window_0(d_7->raw_0, kernelContext_72);
                    uint n_23 = firstbitlow_0(_S1326 | 64U);
                    uint _S1327 = 1U << n_23;
                    uint _S1328 = 2U * n_23;
                    uint x_21 = (((_S1327 | ((_S1326 >> (n_23 + 1U)) & (_S1327 - 1U))) - 1U) << 3U) | ((_S1326 >> (_S1328 + 1U)) & 7U);
                    d_7->raw_0 = d_7->raw_0 + (_S1328 + 4U);
                    int _S1329 = w_18[2U];
                    if((x_21 & 1U) != 0U)
                    {
                        _S1308 = - int(x_21 / 2U) - int(1);
                    }
                    else
                    {
                        _S1308 = int(x_21 / 2U);
                    }
                    w_18[2U] = clamp(_S1329 + _S1308, int(-127), int(127));
                    break;
                }
                break;
            }
            for(;;)
            {
                for(;;)
                {
                    if(_S1307)
                    {
                        break;
                    }
                    uint _S1330 = raw_window_0(d_7->raw_0, kernelContext_72);
                    uint n_24 = firstbitlow_0(_S1330 | 64U);
                    uint _S1331 = 1U << n_24;
                    uint _S1332 = 2U * n_24;
                    uint x_22 = (((_S1331 | ((_S1330 >> (n_24 + 1U)) & (_S1331 - 1U))) - 1U) << 3U) | ((_S1330 >> (_S1332 + 1U)) & 7U);
                    d_7->raw_0 = d_7->raw_0 + (_S1332 + 4U);
                    int _S1333 = w_18[3U];
                    if((x_22 & 1U) != 0U)
                    {
                        _S1308 = - int(x_22 / 2U) - int(1);
                    }
                    else
                    {
                        _S1308 = int(x_22 / 2U);
                    }
                    w_18[3U] = clamp(_S1333 + _S1308, int(-127), int(127));
                    break;
                }
                break;
            }
            for(;;)
            {
                for(;;)
                {
                    if(_S1307)
                    {
                        break;
                    }
                    uint _S1334 = raw_window_0(d_7->raw_0, kernelContext_72);
                    uint n_25 = firstbitlow_0(_S1334 | 64U);
                    uint _S1335 = 1U << n_25;
                    uint _S1336 = 2U * n_25;
                    uint x_23 = (((_S1335 | ((_S1334 >> (n_25 + 1U)) & (_S1335 - 1U))) - 1U) << 3U) | ((_S1334 >> (_S1336 + 1U)) & 7U);
                    d_7->raw_0 = d_7->raw_0 + (_S1336 + 4U);
                    int _S1337 = w_18[4U];
                    if((x_23 & 1U) != 0U)
                    {
                        _S1308 = - int(x_23 / 2U) - int(1);
                    }
                    else
                    {
                        _S1308 = int(x_23 / 2U);
                    }
                    w_18[4U] = clamp(_S1337 + _S1308, int(-127), int(127));
                    break;
                }
                break;
            }
            for(;;)
            {
                for(;;)
                {
                    bool _S1338 = ((past_0 >> 1U) & 1U) == 0U;
                    _S1309 = _S1338;
                    if(_S1338)
                    {
                        break;
                    }
                    uint _S1339 = raw_window_0(d_7->raw_0, kernelContext_72);
                    uint n_26 = firstbitlow_0(_S1339 | 64U);
                    uint _S1340 = 1U << n_26;
                    uint _S1341 = 2U * n_26;
                    uint x_24 = (((_S1340 | ((_S1339 >> (n_26 + 1U)) & (_S1340 - 1U))) - 1U) << 3U) | ((_S1339 >> (_S1341 + 1U)) & 7U);
                    d_7->raw_0 = d_7->raw_0 + (_S1341 + 4U);
                    int _S1342 = w_18[5U];
                    if((x_24 & 1U) != 0U)
                    {
                        _S1308 = - int(x_24 / 2U) - int(1);
                    }
                    else
                    {
                        _S1308 = int(x_24 / 2U);
                    }
                    w_18[5U] = clamp(_S1342 + _S1308, int(-127), int(127));
                    break;
                }
                break;
            }
            for(;;)
            {
                for(;;)
                {
                    if(_S1309)
                    {
                        break;
                    }
                    uint _S1343 = raw_window_0(d_7->raw_0, kernelContext_72);
                    uint n_27 = firstbitlow_0(_S1343 | 64U);
                    uint _S1344 = 1U << n_27;
                    uint _S1345 = 2U * n_27;
                    uint x_25 = (((_S1344 | ((_S1343 >> (n_27 + 1U)) & (_S1344 - 1U))) - 1U) << 3U) | ((_S1343 >> (_S1345 + 1U)) & 7U);
                    d_7->raw_0 = d_7->raw_0 + (_S1345 + 4U);
                    int _S1346 = w_18[6U];
                    if((x_25 & 1U) != 0U)
                    {
                        _S1308 = - int(x_25 / 2U) - int(1);
                    }
                    else
                    {
                        _S1308 = int(x_25 / 2U);
                    }
                    w_18[6U] = clamp(_S1346 + _S1308, int(-127), int(127));
                    break;
                }
                break;
            }
            for(;;)
            {
                for(;;)
                {
                    if(_S1309)
                    {
                        break;
                    }
                    uint _S1347 = raw_window_0(d_7->raw_0, kernelContext_72);
                    uint n_28 = firstbitlow_0(_S1347 | 64U);
                    uint _S1348 = 1U << n_28;
                    uint _S1349 = 2U * n_28;
                    uint x_26 = (((_S1348 | ((_S1347 >> (n_28 + 1U)) & (_S1348 - 1U))) - 1U) << 3U) | ((_S1347 >> (_S1349 + 1U)) & 7U);
                    d_7->raw_0 = d_7->raw_0 + (_S1349 + 4U);
                    int _S1350 = w_18[7U];
                    if((x_26 & 1U) != 0U)
                    {
                        _S1308 = - int(x_26 / 2U) - int(1);
                    }
                    else
                    {
                        _S1308 = int(x_26 / 2U);
                    }
                    w_18[7U] = clamp(_S1350 + _S1308, int(-127), int(127));
                    break;
                }
                break;
            }
            for(;;)
            {
                for(;;)
                {
                    if(_S1309)
                    {
                        break;
                    }
                    uint _S1351 = raw_window_0(d_7->raw_0, kernelContext_72);
                    uint n_29 = firstbitlow_0(_S1351 | 64U);
                    uint _S1352 = 1U << n_29;
                    uint _S1353 = 2U * n_29;
                    uint x_27 = (((_S1352 | ((_S1351 >> (n_29 + 1U)) & (_S1352 - 1U))) - 1U) << 3U) | ((_S1351 >> (_S1353 + 1U)) & 7U);
                    d_7->raw_0 = d_7->raw_0 + (_S1353 + 4U);
                    int _S1354 = w_18[8U];
                    if((x_27 & 1U) != 0U)
                    {
                        _S1308 = - int(x_27 / 2U) - int(1);
                    }
                    else
                    {
                        _S1308 = int(x_27 / 2U);
                    }
                    w_18[8U] = clamp(_S1354 + _S1308, int(-127), int(127));
                    break;
                }
                break;
            }
            for(;;)
            {
                for(;;)
                {
                    if(_S1309)
                    {
                        break;
                    }
                    uint _S1355 = raw_window_0(d_7->raw_0, kernelContext_72);
                    uint n_30 = firstbitlow_0(_S1355 | 64U);
                    uint _S1356 = 1U << n_30;
                    uint _S1357 = 2U * n_30;
                    uint x_28 = (((_S1356 | ((_S1355 >> (n_30 + 1U)) & (_S1356 - 1U))) - 1U) << 3U) | ((_S1355 >> (_S1357 + 1U)) & 7U);
                    d_7->raw_0 = d_7->raw_0 + (_S1357 + 4U);
                    int _S1358 = w_18[9U];
                    if((x_28 & 1U) != 0U)
                    {
                        _S1308 = - int(x_28 / 2U) - int(1);
                    }
                    else
                    {
                        _S1308 = int(x_28 / 2U);
                    }
                    w_18[9U] = clamp(_S1358 + _S1308, int(-127), int(127));
                    break;
                }
                break;
            }
            for(;;)
            {
                for(;;)
                {
                    bool _S1359 = ((past_0 >> 2U) & 1U) == 0U;
                    _S1310 = _S1359;
                    if(_S1359)
                    {
                        break;
                    }
                    uint _S1360 = raw_window_0(d_7->raw_0, kernelContext_72);
                    uint n_31 = firstbitlow_0(_S1360 | 64U);
                    uint _S1361 = 1U << n_31;
                    uint _S1362 = 2U * n_31;
                    uint x_29 = (((_S1361 | ((_S1360 >> (n_31 + 1U)) & (_S1361 - 1U))) - 1U) << 3U) | ((_S1360 >> (_S1362 + 1U)) & 7U);
                    d_7->raw_0 = d_7->raw_0 + (_S1362 + 4U);
                    int _S1363 = w_18[10U];
                    if((x_29 & 1U) != 0U)
                    {
                        _S1308 = - int(x_29 / 2U) - int(1);
                    }
                    else
                    {
                        _S1308 = int(x_29 / 2U);
                    }
                    w_18[10U] = clamp(_S1363 + _S1308, int(-127), int(127));
                    break;
                }
                break;
            }
            for(;;)
            {
                for(;;)
                {
                    if(_S1310)
                    {
                        break;
                    }
                    uint _S1364 = raw_window_0(d_7->raw_0, kernelContext_72);
                    uint n_32 = firstbitlow_0(_S1364 | 64U);
                    uint _S1365 = 1U << n_32;
                    uint _S1366 = 2U * n_32;
                    uint x_30 = (((_S1365 | ((_S1364 >> (n_32 + 1U)) & (_S1365 - 1U))) - 1U) << 3U) | ((_S1364 >> (_S1366 + 1U)) & 7U);
                    d_7->raw_0 = d_7->raw_0 + (_S1366 + 4U);
                    int _S1367 = w_18[11U];
                    if((x_30 & 1U) != 0U)
                    {
                        _S1308 = - int(x_30 / 2U) - int(1);
                    }
                    else
                    {
                        _S1308 = int(x_30 / 2U);
                    }
                    w_18[11U] = clamp(_S1367 + _S1308, int(-127), int(127));
                    break;
                }
                break;
            }
            for(;;)
            {
                for(;;)
                {
                    if(_S1310)
                    {
                        break;
                    }
                    uint _S1368 = raw_window_0(d_7->raw_0, kernelContext_72);
                    uint n_33 = firstbitlow_0(_S1368 | 64U);
                    uint _S1369 = 1U << n_33;
                    uint _S1370 = 2U * n_33;
                    uint x_31 = (((_S1369 | ((_S1368 >> (n_33 + 1U)) & (_S1369 - 1U))) - 1U) << 3U) | ((_S1368 >> (_S1370 + 1U)) & 7U);
                    d_7->raw_0 = d_7->raw_0 + (_S1370 + 4U);
                    int _S1371 = w_18[12U];
                    if((x_31 & 1U) != 0U)
                    {
                        _S1308 = - int(x_31 / 2U) - int(1);
                    }
                    else
                    {
                        _S1308 = int(x_31 / 2U);
                    }
                    w_18[12U] = clamp(_S1371 + _S1308, int(-127), int(127));
                    break;
                }
                break;
            }
            for(;;)
            {
                for(;;)
                {
                    if(_S1310)
                    {
                        break;
                    }
                    uint _S1372 = raw_window_0(d_7->raw_0, kernelContext_72);
                    uint n_34 = firstbitlow_0(_S1372 | 64U);
                    uint _S1373 = 1U << n_34;
                    uint _S1374 = 2U * n_34;
                    uint x_32 = (((_S1373 | ((_S1372 >> (n_34 + 1U)) & (_S1373 - 1U))) - 1U) << 3U) | ((_S1372 >> (_S1374 + 1U)) & 7U);
                    d_7->raw_0 = d_7->raw_0 + (_S1374 + 4U);
                    int _S1375 = w_18[13U];
                    if((x_32 & 1U) != 0U)
                    {
                        _S1308 = - int(x_32 / 2U) - int(1);
                    }
                    else
                    {
                        _S1308 = int(x_32 / 2U);
                    }
                    w_18[13U] = clamp(_S1375 + _S1308, int(-127), int(127));
                    break;
                }
                break;
            }
            for(;;)
            {
                for(;;)
                {
                    if(_S1310)
                    {
                        break;
                    }
                    uint _S1376 = raw_window_0(d_7->raw_0, kernelContext_72);
                    uint n_35 = firstbitlow_0(_S1376 | 64U);
                    uint _S1377 = 1U << n_35;
                    uint _S1378 = 2U * n_35;
                    uint x_33 = (((_S1377 | ((_S1376 >> (n_35 + 1U)) & (_S1377 - 1U))) - 1U) << 3U) | ((_S1376 >> (_S1378 + 1U)) & 7U);
                    d_7->raw_0 = d_7->raw_0 + (_S1378 + 4U);
                    int _S1379 = w_18[14U];
                    if((x_33 & 1U) != 0U)
                    {
                        _S1308 = - int(x_33 / 2U) - int(1);
                    }
                    else
                    {
                        _S1308 = int(x_33 / 2U);
                    }
                    w_18[14U] = clamp(_S1379 + _S1308, int(-127), int(127));
                    break;
                }
                break;
            }
            uint _S1380 = raw_window_0(d_7->raw_0, kernelContext_72);
            uint n_36 = firstbitlow_0(_S1380 | 64U);
            uint _S1381 = 1U << n_36;
            uint _S1382 = 2U * n_36;
            uint x_34 = (((_S1381 | ((_S1380 >> (n_36 + 1U)) & (_S1381 - 1U))) - 1U) << 3U) | ((_S1380 >> (_S1382 + 1U)) & 7U);
            d_7->raw_0 = d_7->raw_0 + (_S1382 + 4U);
            int _S1383 = w_18[15U];
            if((x_34 & 1U) != 0U)
            {
                _S1308 = - int(x_34 / 2U) - int(1);
            }
            else
            {
                _S1308 = int(x_34 / 2U);
            }
            w_18[15U] = clamp(_S1383 + _S1308, int(-127), int(127));
            uint _S1384 = raw_window_0(d_7->raw_0, kernelContext_72);
            uint n_37 = firstbitlow_0(_S1384 | 64U);
            uint _S1385 = 1U << n_37;
            uint _S1386 = 2U * n_37;
            uint x_35 = (((_S1385 | ((_S1384 >> (n_37 + 1U)) & (_S1385 - 1U))) - 1U) << 3U) | ((_S1384 >> (_S1386 + 1U)) & 7U);
            d_7->raw_0 = d_7->raw_0 + (_S1386 + 4U);
            int _S1387 = w_18[16U];
            if((x_35 & 1U) != 0U)
            {
                _S1308 = - int(x_35 / 2U) - int(1);
            }
            else
            {
                _S1308 = int(x_35 / 2U);
            }
            w_18[16U] = clamp(_S1387 + _S1308, int(-127), int(127));
            uint _S1388 = raw_window_0(d_7->raw_0, kernelContext_72);
            uint n_38 = firstbitlow_0(_S1388 | 64U);
            uint _S1389 = 1U << n_38;
            uint _S1390 = 2U * n_38;
            uint x_36 = (((_S1389 | ((_S1388 >> (n_38 + 1U)) & (_S1389 - 1U))) - 1U) << 3U) | ((_S1388 >> (_S1390 + 1U)) & 7U);
            d_7->raw_0 = d_7->raw_0 + (_S1390 + 4U);
            int _S1391 = w_18[17U];
            if((x_36 & 1U) != 0U)
            {
                _S1308 = - int(x_36 / 2U) - int(1);
            }
            else
            {
                _S1308 = int(x_36 / 2U);
            }
            w_18[17U] = clamp(_S1391 + _S1308, int(-127), int(127));
            uint _S1392 = raw_window_0(d_7->raw_0, kernelContext_72);
            uint n_39 = firstbitlow_0(_S1392 | 64U);
            uint _S1393 = 1U << n_39;
            uint _S1394 = 2U * n_39;
            uint x_37 = (((_S1393 | ((_S1392 >> (n_39 + 1U)) & (_S1393 - 1U))) - 1U) << 3U) | ((_S1392 >> (_S1394 + 1U)) & 7U);
            d_7->raw_0 = d_7->raw_0 + (_S1394 + 4U);
            int _S1395 = w_18[18U];
            if((x_37 & 1U) != 0U)
            {
                _S1308 = - int(x_37 / 2U) - int(1);
            }
            else
            {
                _S1308 = int(x_37 / 2U);
            }
            w_18[18U] = clamp(_S1395 + _S1308, int(-127), int(127));
            uint _S1396 = raw_window_0(d_7->raw_0, kernelContext_72);
            uint n_40 = firstbitlow_0(_S1396 | 64U);
            uint _S1397 = 1U << n_40;
            uint _S1398 = 2U * n_40;
            uint x_38 = (((_S1397 | ((_S1396 >> (n_40 + 1U)) & (_S1397 - 1U))) - 1U) << 3U) | ((_S1396 >> (_S1398 + 1U)) & 7U);
            d_7->raw_0 = d_7->raw_0 + (_S1398 + 4U);
            int _S1399 = w_18[19U];
            if((x_38 & 1U) != 0U)
            {
                _S1308 = - int(x_38 / 2U) - int(1);
            }
            else
            {
                _S1308 = int(x_38 / 2U);
            }
            w_18[19U] = clamp(_S1399 + _S1308, int(-127), int(127));
            uint _S1400 = raw_window_0(d_7->raw_0, kernelContext_72);
            uint n_41 = firstbitlow_0(_S1400 | 64U);
            uint _S1401 = 1U << n_41;
            uint _S1402 = 2U * n_41;
            uint x_39 = (((_S1401 | ((_S1400 >> (n_41 + 1U)) & (_S1401 - 1U))) - 1U) << 3U) | ((_S1400 >> (_S1402 + 1U)) & 7U);
            d_7->raw_0 = d_7->raw_0 + (_S1402 + 4U);
            int _S1403 = w_18[20U];
            if((x_39 & 1U) != 0U)
            {
                _S1308 = - int(x_39 / 2U) - int(1);
            }
            else
            {
                _S1308 = int(x_39 / 2U);
            }
            w_18[20U] = clamp(_S1403 + _S1308, int(-127), int(127));
            break;
        }
    }
    thread sign_weights_0 t_6;
    (&t_6)->w_17[0U] = ((uint((w_18[0U]) & int(255)) | (uint((w_18[5U]) & int(255)) << 8U)) | (uint((w_18[10U]) & int(255)) << 16U)) | (uint(w_18[15U]) << 24U);
    (&t_6)->w_17[1U] = ((uint((w_18[1U]) & int(255)) | (uint((w_18[6U]) & int(255)) << 8U)) | (uint((w_18[11U]) & int(255)) << 16U)) | (uint(w_18[16U]) << 24U);
    (&t_6)->w_17[2U] = ((uint((w_18[2U]) & int(255)) | (uint((w_18[7U]) & int(255)) << 8U)) | (uint((w_18[12U]) & int(255)) << 16U)) | (uint(w_18[17U]) << 24U);
    (&t_6)->w_17[3U] = ((uint((w_18[3U]) & int(255)) | (uint((w_18[8U]) & int(255)) << 8U)) | (uint((w_18[13U]) & int(255)) << 16U)) | (uint(w_18[18U]) << 24U);
    (&t_6)->w_17[4U] = ((uint((w_18[4U]) & int(255)) | (uint((w_18[9U]) & int(255)) << 8U)) | (uint((w_18[14U]) & int(255)) << 16U)) | 0U;
    (&t_6)->left_17 = w_18[int(19)];
    (&t_6)->right_1 = w_18[int(20)];
    return t_6;
}

uint scale_of_0(uint component_9, uint subband_4, bool there_0, KernelContext_0 thread* kernelContext_73)
{
    uint _S1404;
    if(there_0)
    {
        uint _S1405 = scale_at_0(component_9 * 22U + subband_4, kernelContext_73);
        _S1404 = _S1405;
    }
    else
    {
        _S1404 = 0U;
    }
    return _S1404;
}

uint scaled_weight_0(uint w_19, int h_5)
{
    ulong _S1406 = ulong(w_19);
    int _S1407;
    if((h_5 & int(1)) != int(0))
    {
        _S1407 = int(46341);
    }
    else
    {
        _S1407 = int(32768);
    }
    ulong v_39 = _S1406 * ulong(_S1407);
    int s_9 = int(21) - (h_5 >> 1U);
    ulong r_43;
    if(s_9 > int(0))
    {
        r_43 = (v_39 + (1ULL << uint(s_9 - int(1)))) >> uint(s_9);
    }
    else
    {
        r_43 = v_39 << uint(- s_9);
    }
    uint _S1408;
    if(r_43 < 4000000ULL)
    {
        _S1408 = uint(r_43);
    }
    else
    {
        _S1408 = 4000000U;
    }
    return _S1408;
}

uint weight_of_0(uint i_27, uint depths_2, uint component_10, uint subband_5, KernelContext_0 thread* kernelContext_74)
{
    bool _S1409 = subband_5 != 0U;
    uint kind_2;
    if(_S1409)
    {
        kind_2 = (subband_5 - 1U) % 3U;
    }
    else
    {
        kind_2 = 0U;
    }
    uint row_10;
    if(_S1409)
    {
        row_10 = 1U + kind_2 * 3U + min(depths_2 - (subband_5 + 2U) / 3U, 2U);
    }
    else
    {
        row_10 = 0U;
    }
    uint first_39 = row_10 * 29U;
    uint _S1410 = scale_at_1(component_10 * 22U + subband_5, kernelContext_74);
    int own_1 = int(_S1410);
    uint other_0;
    if(i_27 < 15U)
    {
        if(i_27 < 3U)
        {
            uint _S1411 = scale_of_0(component_10, subband_5 - 3U, subband_5 > 3U, kernelContext_74);
            other_0 = _S1411;
        }
        else
        {
            if(i_27 < 7U)
            {
                uint _S1412 = scale_of_0(component_10 - 1U, subband_5, component_10 > 0U, kernelContext_74);
                kind_2 = _S1412;
            }
            else
            {
                if(i_27 < 9U)
                {
                    uint _S1413 = scale_of_0(component_10 - 2U, subband_5, component_10 > 1U, kernelContext_74);
                    kind_2 = _S1413;
                }
                else
                {
                    if(i_27 < 12U)
                    {
                        uint _S1414 = scale_of_0(component_10, subband_5 - 1U, kind_2 > 0U, kernelContext_74);
                        kind_2 = _S1414;
                    }
                    else
                    {
                        uint _S1415 = scale_of_0(component_10, subband_5 - 2U, kind_2 > 1U, kernelContext_74);
                        kind_2 = _S1415;
                    }
                }
            }
            other_0 = kind_2;
        }
        uint w_20 = (kernelContext_74->tables_0+int(0))->weights_0[first_39 + 2U + i_27];
        if(other_0 != 0U)
        {
            kind_2 = min(scaled_weight_0(w_20, own_1 - int(other_0)), 65535U);
        }
        else
        {
            kind_2 = 0U;
        }
        return kind_2;
    }
    if(i_27 <= 16U)
    {
        bool _S1416 = i_27 == 15U;
        if(_S1416)
        {
            other_0 = first_39;
        }
        else
        {
            other_0 = first_39 + 22U;
        }
        int _S1417;
        if(_S1416)
        {
            _S1417 = int(1);
        }
        else
        {
            _S1417 = int(0);
        }
        return uint(_S1417) + scaled_weight_0((kernelContext_74->tables_0+int(0))->weights_0[other_0], int(0)) + scaled_weight_0((kernelContext_74->tables_0+int(0))->weights_0[other_0 + 1U], own_1 - int(34));
    }
    if(i_27 == 17U)
    {
        return min(((kernelContext_74->tables_0+int(0))->weights_0[first_39 + 21U] + 512U) >> 10U, 1023U);
    }
    if(i_27 < 27U)
    {
        if(i_27 < 22U)
        {
            other_0 = 17U + i_27 - 18U;
        }
        else
        {
            other_0 = 24U + i_27 - 22U;
        }
        return min(((kernelContext_74->tables_0+int(0))->weights_0[first_39 + other_0] + 32U) >> 6U, 65535U);
    }
    return 0U;
}

uint from_lane_0(uint v_40, uint lane_3)
{
    uint _S1418 = (simd_shuffle((v_40), ushort((int(lane_3)))));
    return _S1418;
}

uint2 near_of_0(uint pair_22, uint at_26)
{
    int2 m_0 = min(int2(int(pair_22 & 32767U), int((pair_22 >> 16U) & 32767U)), int2(int(16)) );
    int _S1419;
    if((pair_22 & 32768U) != 0U)
    {
        _S1419 = - m_0.x;
    }
    else
    {
        _S1419 = m_0.x;
    }
    int _S1420;
    if((pair_22 & 2147483648U) != 0U)
    {
        _S1420 = - m_0.y;
    }
    else
    {
        _S1420 = m_0.y;
    }
    return (uint2(int2(_S1419, _S1420)) & (uint2(255U) )) << (uint2((8U * at_26)) );
}

uint low_4(uint pair_23)
{
    return pair_23 & 65535U;
}

uint high_3(uint pair_24)
{
    return pair_24 >> 16U;
}

uint clipped_0(uint pair_25)
{
    return (min(low_4(pair_25), 1023U)) | ((min(high_3(pair_25), 1023U)) << 16U);
}

uint side_1(uint v_41, uint lane_4, int n_42)
{
    int from_9 = int(lane_4) + n_42;
    uint got_0 = shuffle_0(v_41, uint(from_9) & 31U);
    bool _S1421;
    if(from_9 < int(0))
    {
        _S1421 = true;
    }
    else
    {
        _S1421 = from_9 > int(31);
    }
    uint _S1422;
    if(_S1421)
    {
        _S1422 = 0U;
    }
    else
    {
        _S1422 = got_0;
    }
    return _S1422;
}

uint weigh_0(uint w_21, uint i_28, uint v_42)
{
    uint _S1423 = from_lane_0(w_21, i_28);
    return _S1423 * v_42;
}

uint beside_0(uint left_18, uint v_43, uint right_2)
{
    return high_3(left_18) + high_3(v_43) + ((v_43 + right_2) << 16U);
}

uint beside_1(uint v_44, uint lane_5)
{
    uint _S1424 = side_1(v_44, lane_5, int(-1));
    uint _S1425 = side_1(v_44, lane_5, int(1));
    return beside_0(_S1424, v_44, _S1425);
}

int dot4_0(uint a_42, uint b_41, int c_12)
{
    return c_12 + (int(a_42 << 24U) >> 24U) * (int(b_41 << 24U) >> 24U) + (int(a_42 << 16U) >> 24U) * (int(b_41 << 16U) >> 24U) + (int(a_42 << 8U) >> 24U) * (int(b_41 << 8U) >> 24U) + (int(a_42 << 0U) >> 24U) * (int(b_41 << 0U) >> 24U);
}

bool read_choices_1(bit_stream_0 thread* d_8, uint zero_1, bool on_10, KernelContext_0 thread* kernelContext_75)
{
    uint who_4 = ballot_0(on_10);
    uint rank_2 = ((uint)popcount((who_4 & (d_8->below_0))));
    uint _S1426 = ((uint)popcount((who_4)));
    uint _S1427 = rank_2 & (d_8->states_0 - 1U);
    bool result_2 = false;
    uint from_10 = 0U;
    for(;;)
    {
        if(from_10 < _S1426)
        {
        }
        else
        {
            break;
        }
        bool now_4;
        if(on_10)
        {
            now_4 = (rank_2 - from_10) < (d_8->states_0);
        }
        else
        {
            now_4 = false;
        }
        uint x_40;
        if(now_4)
        {
            x_40 = (*kernelContext_75->state_0)[_S1427];
        }
        else
        {
            x_40 = 0U;
        }
        uint slot_3 = x_40 & 4095U;
        bool one_1 = slot_3 >= zero_1;
        uint _S1428;
        if(one_1)
        {
            _S1428 = 4096U - zero_1;
        }
        else
        {
            _S1428 = zero_1;
        }
        uint _S1429 = _S1428 * (x_40 >> 12U) + slot_3;
        uint _S1430;
        if(one_1)
        {
            _S1430 = zero_1;
        }
        else
        {
            _S1430 = 0U;
        }
        uint _S1431 = refill_0(d_8, _S1429 - _S1430, now_4, kernelContext_75);
        if(now_4)
        {
            (*kernelContext_75->state_0)[_S1427] = _S1431;
            result_2 = one_1;
        }
        threadgroup_barrier(mem_flags::mem_threadgroup);
        from_10 = from_10 + d_8->states_0;
    }
    return result_2;
}

bool read_sign_0(bit_stream_0 thread* d_9, int sum_12, uint level_1, uint context_7, uint sure_0, uint scale_1, KernelContext_0 thread* kernelContext_76)
{
    int _S1432 = (sum_12 << 16U) >> 16U;
    uint _S1433 = min(4U * uint(abs(_S1432)), 65535U);
    uint _S1434 = shuffle_0(scale_1, context_7 & 31U);
    int _S1435;
    if((context_7 & 32U) != 0U)
    {
        _S1435 = int(16);
    }
    else
    {
        _S1435 = int(0);
    }
    uint _S1436 = shuffle_0(sure_0, min((_S1433 * ((((min(level_1, 64U)) << 9U) * ((_S1434 >> uint(_S1435)) & 65535U)) >> 16U)) >> 16U, 31U));
    bool _S1437 = level_1 != 0U;
    bool _S1438 = read_choices_1(d_9, _S1436, _S1437, kernelContext_76);
    bool _S1439;
    if(_S1437)
    {
        _S1439 = _S1438 != (_S1432 < int(0));
    }
    else
    {
        _S1439 = false;
    }
    return _S1439;
}

uint any_bits_0(uint v_45, uint lane_6)
{
    uint _S1440 = shuffle_0(v_45, lane_6 ^ 1U);
    uint _S1441 = v_45 | _S1440;
    uint _S1442 = shuffle_0(_S1441, lane_6 ^ 2U);
    uint _S1443 = _S1441 | _S1442;
    uint _S1444 = shuffle_0(_S1443, lane_6 ^ 4U);
    uint _S1445 = _S1443 | _S1444;
    uint _S1446 = shuffle_0(_S1445, lane_6 ^ 8U);
    uint _S1447 = _S1445 | _S1446;
    uint _S1448 = shuffle_0(_S1447, lane_6 ^ 16U);
    return _S1447 | _S1448;
}

bool read_band_0(bit_stream_0 thread* d_10, const wavelet_strip_0 thread* s_10, uint component_11, uint subband_6, KernelContext_0 thread* kernelContext_77)
{
    uint lane_7 = d_10->lane_0;
    uint _S1449 = helpers_0(component_11, subband_6, kernelContext_77);
    strip_band_0 _S1450 = band_of_0(lane_7, s_10, component_11, subband_6, kernelContext_77);
    uint _S1451 = s_10->components_0 * _S1450.area_7;
    thread uint evenState_0 = 0U;
    thread uint oddState_0 = 0U;
    uint _S1452 = _S1450.at_25 + lane_7;
    uint i_29 = 0U;
    uint past_1 = 0U;
    for(;;)
    {
        if(i_29 < (min(component_11, 3U)))
        {
        }
        else
        {
            break;
        }
        uint _S1453 = scale_at_1((component_11 - 1U - i_29) * 22U + subband_6, kernelContext_77);
        if(_S1453 != 0U)
        {
            past_1 = past_1 | (1U << i_29);
        }
        i_29 = i_29 + 1U;
    }
    uint _S1454 = uint((kernelContext_77->tables_0+int(0))->right_0[lane_7]);
    uint _S1455 = uint((kernelContext_77->tables_0+int(0))->inverse_0[lane_7]) | (uint((kernelContext_77->tables_0+int(0))->inverse_0[32U + lane_7]) << 16U);
    uint _S1456 = (_S1450.keep_0) | (((_S1450.keep_0) << 1U) & 2147516416U);
    uint _S1457 = s_10->cols_0;
    uint _S1458 = halvings_of_0(s_10, subband_6);
    uint cols_18 = _S1457 >> _S1458;
    uint _S1459 = s_10->depths_0;
    sign_weights_0 _S1460 = read_sign_weights_0(d_10, s_10->depths_0, _S1450.rows_17 * cols_18, component_11, subband_6, past_1, kernelContext_77);
    uint2 _S1461 = uint2(int2(int(0)) );
    uint _S1462 = weight_of_0(lane_7, _S1459, component_11, subband_6, kernelContext_77);
    uint bias_0 = from_lane_0(_S1462, 15U);
    bool _S1463 = (_S1449 & 1U) != 0U;
    uint parentAt_0;
    if(_S1463)
    {
        strip_band_0 _S1464 = band_of_0(lane_7, s_10, component_11, subband_6 - 3U, kernelContext_77);
        parentAt_0 = _S1464.at_25 + (lane_7 >> 1U);
    }
    else
    {
        parentAt_0 = 0U;
    }
    uint y_24 = 0U;
    uint2 nearDown_0 = _S1461;
    uint2 mine_0 = _S1461;
    uint at_27 = _S1452;
    uint subband1_0 = 0U;
    uint subband1Down_0 = 0U;
    uint subband1Up_0 = 0U;
    uint subband2_0 = 0U;
    uint subband2Down_0 = 0U;
    uint subband2Up_0 = 0U;
    uint parentDown_0 = 0U;
    uint parent_0 = 0U;
    uint joint_0 = bias_0;
    uint parentUp_0 = 0U;
    uint sides_1 = 0U;
    uint up_0 = 0U;
    uint up2_0 = 0U;
    uint seen_0 = 0U;
    uint component1_0 = 0U;
    uint component1Down_0 = 0U;
    uint component2Down_0 = 0U;
    uint component2_0 = 0U;
    uint2 near_0 = _S1461;
    for(;;)
    {
        if(y_24 <= (_S1450.rows_17))
        {
        }
        else
        {
            break;
        }
        bool _S1465 = y_24 < (_S1450.rows_17);
        uint keep_1;
        if(_S1465)
        {
            keep_1 = _S1450.keep_0;
        }
        else
        {
            keep_1 = 0U;
        }
        uint2 near_1 = (nearDown_0 & (uint2(16777215U) )) | mine_0;
        thread array<uint, int(3)> behind_0;
        behind_0[int(0)] = 0U;
        behind_0[int(1)] = 0U;
        behind_0[int(2)] = 0U;
        uint2 mine_1;
        if(_S1465)
        {
            if(((past_1 >> 0U) & 1U) != 0U)
            {
                uint _S1466 = (*(kernelContext_77->levels_0+(at_27 - _S1450.area_7))) & _S1456;
                behind_0[0U] = _S1466;
                mine_1 = _S1461 | (near_of_0(_S1466, 0U));
            }
            else
            {
                mine_1 = _S1461;
            }
            uint2 nearDown_1;
            if(((past_1 >> 1U) & 1U) != 0U)
            {
                uint _S1467 = (*(kernelContext_77->levels_0+(at_27 - 2U * _S1450.area_7))) & _S1456;
                behind_0[1U] = _S1467;
                nearDown_1 = mine_1 | (near_of_0(_S1467, 1U));
            }
            else
            {
                nearDown_1 = mine_1;
            }
            uint2 nearDown_2;
            if(((past_1 >> 2U) & 1U) != 0U)
            {
                uint _S1468 = (*(kernelContext_77->levels_0+(at_27 - 3U * _S1450.area_7))) & _S1456;
                behind_0[2U] = _S1468;
                nearDown_2 = nearDown_1 | (near_of_0(_S1468, 2U));
            }
            else
            {
                nearDown_2 = nearDown_1;
            }
            nearDown_0 = nearDown_2;
        }
        else
        {
            nearDown_0 = _S1461;
        }
        uint component1Down_1 = (behind_0[int(0)]) & keep_1;
        uint component2Down_1 = (behind_0[int(1)]) & keep_1;
        bool _S1469 = (_S1449 & 8U) != 0U;
        uint subband1Down_1;
        if(_S1469)
        {
            uint _S1470 = subband1_0;
            subband1Down_1 = (*(kernelContext_77->levels_0+(at_27 - _S1451))) & keep_1;
            subband1_0 = subband1Down_0;
            subband1Up_0 = _S1470;
        }
        else
        {
            subband1Down_1 = subband1Down_0;
        }
        bool _S1471 = (_S1449 & 16U) != 0U;
        uint subband2Down_1;
        if(_S1471)
        {
            uint _S1472 = subband2_0;
            subband2Down_1 = (*(kernelContext_77->levels_0+(at_27 - 2U * _S1451))) & keep_1;
            subband2_0 = subband2Down_0;
            subband2Up_0 = _S1472;
        }
        else
        {
            subband2Down_1 = subband2Down_0;
        }
        uint component1Down_2;
        uint component2Down_2;
        if((_S1449 & 32U) != 0U)
        {
            uint _S1473 = clipped_0(component2Down_1);
            uint _S1474 = clipped_0(subband1Down_1);
            uint _S1475 = clipped_0(subband2Down_1);
            component1Down_2 = clipped_0(component1Down_1);
            component2Down_2 = _S1473;
            subband1Down_0 = _S1474;
            subband2Down_0 = _S1475;
        }
        else
        {
            component1Down_2 = component1Down_1;
            component2Down_2 = component2Down_1;
            subband1Down_0 = subband1Down_1;
            subband2Down_0 = subband2Down_1;
        }
        int e_3;
        bool _S1476;
        if(_S1463)
        {
            uint _S1477 = y_24 & 1U;
            if(y_24 == 0U)
            {
                e_3 = int(1);
            }
            else
            {
                e_3 = int(0);
            }
            _S1476 = _S1477 != uint(e_3);
        }
        else
        {
            _S1476 = false;
        }
        uint parentUp_1;
        uint parentDown_1;
        uint joint_1;
        if(_S1476)
        {
            bool _S1478;
            if(lane_7 < (_S1450.half_2))
            {
                _S1478 = (y_24 + 1U) < (_S1450.rows_17);
            }
            else
            {
                _S1478 = false;
            }
            if(_S1478)
            {
                parentUp_1 = min(((*(kernelContext_77->levels_0+parentAt_0)) >> (16U * (lane_7 & 1U))) & 32767U, 1023U);
            }
            else
            {
                parentUp_1 = 0U;
            }
            uint parentAt_1 = parentAt_0 + (_S1450.half_2 + 1U) / 2U;
            uint left_19 = side_1(parentDown_0, lane_7, int(-1));
            uint right_3 = side_1(parentDown_0, lane_7, int(1));
            uint _S1479 = left_19 | (right_3 << 16U);
            uint _S1480 = weigh_0(_S1462, 0U, parentDown_0);
            uint _S1481 = bias_0 + _S1480;
            uint _S1482 = weigh_0(_S1462, 1U, left_19 + right_3 + parent_0 + parentUp_1);
            uint _S1483 = _S1481 + _S1482;
            uint _S1484 = parentUp_1;
            parentUp_1 = parent_0;
            parentDown_1 = _S1484;
            sides_1 = _S1479;
            joint_1 = _S1483;
            parent_0 = parentDown_0;
            parentAt_0 = parentAt_1;
        }
        else
        {
            parentUp_1 = parentUp_0;
            parentDown_1 = parentDown_0;
            joint_1 = joint_0;
        }
        if(y_24 == 0U)
        {
            at_27 = at_27 + _S1450.half_2;
            y_24 = y_24 + 1U;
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
        uint even_0;
        uint odd_6;
        if(_S1463)
        {
            if((y_24 & 1U) != 0U)
            {
                even_0 = parentUp_1;
            }
            else
            {
                even_0 = parentDown_1;
            }
            uint p_22 = sides_1 + even_0 * 65537U;
            uint f_3 = from_lane_0(_S1462, 2U);
            uint odd_7 = joint_1 + f_3 * high_3(p_22);
            even_0 = joint_1 + f_3 * low_4(p_22);
            odd_6 = odd_7;
        }
        else
        {
            even_0 = joint_1;
            odd_6 = joint_1;
        }
        uint even_1;
        uint odd_8;
        if((_S1449 & 2U) != 0U)
        {
            uint rows_18 = component1_0 + component1Down_2;
            uint f_4 = from_lane_0(_S1462, 3U);
            uint even_2 = even_0 + f_4 * low_4(component1Down_0);
            uint odd_9 = odd_6 + f_4 * high_3(component1Down_0);
            uint p_23 = beside_1(component1Down_0, lane_7);
            uint f_5 = from_lane_0(_S1462, 4U);
            uint even_3 = even_2 + f_5 * low_4(p_23);
            uint odd_10 = odd_9 + f_5 * high_3(p_23);
            uint f_6 = from_lane_0(_S1462, 5U);
            uint even_4 = even_3 + f_6 * low_4(rows_18);
            uint odd_11 = odd_10 + f_6 * high_3(rows_18);
            uint p_24 = beside_1(rows_18, lane_7);
            uint f_7 = from_lane_0(_S1462, 6U);
            uint odd_12 = odd_11 + f_7 * high_3(p_24);
            even_1 = even_4 + f_7 * low_4(p_24);
            odd_8 = odd_12;
        }
        else
        {
            even_1 = even_0;
            odd_8 = odd_6;
        }
        uint even_5;
        uint odd_13;
        if((_S1449 & 4U) != 0U)
        {
            uint f_8 = from_lane_0(_S1462, 7U);
            uint even_6 = even_1 + f_8 * low_4(component2Down_0);
            uint odd_14 = odd_8 + f_8 * high_3(component2Down_0);
            uint _S1485 = component2_0 + component2Down_2;
            uint _S1486 = beside_1(component2Down_0, lane_7);
            uint p_25 = _S1485 + _S1486;
            uint f_9 = from_lane_0(_S1462, 8U);
            uint odd_15 = odd_14 + f_9 * high_3(p_25);
            even_5 = even_6 + f_9 * low_4(p_25);
            odd_13 = odd_15;
        }
        else
        {
            even_5 = even_1;
            odd_13 = odd_8;
        }
        uint even_7;
        uint odd_16;
        if(_S1469)
        {
            uint f_10 = from_lane_0(_S1462, 9U);
            uint even_8 = even_5 + f_10 * low_4(subband1_0);
            uint odd_17 = odd_13 + f_10 * high_3(subband1_0);
            uint p_26 = beside_1(subband1_0, lane_7);
            uint f_11 = from_lane_0(_S1462, 10U);
            uint even_9 = even_8 + f_11 * low_4(p_26);
            uint odd_18 = odd_17 + f_11 * high_3(p_26);
            uint p_27 = subband1Up_0 + subband1Down_0;
            uint f_12 = from_lane_0(_S1462, 11U);
            uint odd_19 = odd_18 + f_12 * high_3(p_27);
            even_7 = even_9 + f_12 * low_4(p_27);
            odd_16 = odd_19;
        }
        else
        {
            even_7 = even_5;
            odd_16 = odd_13;
        }
        uint even_10;
        uint odd_20;
        if(_S1471)
        {
            uint f_13 = from_lane_0(_S1462, 12U);
            uint even_11 = even_7 + f_13 * low_4(subband2_0);
            uint odd_21 = odd_16 + f_13 * high_3(subband2_0);
            uint p_28 = beside_1(subband2_0, lane_7);
            uint f_14 = from_lane_0(_S1462, 13U);
            uint even_12 = even_11 + f_14 * low_4(p_28);
            uint odd_22 = odd_21 + f_14 * high_3(p_28);
            uint p_29 = subband2Up_0 + subband2Down_0;
            uint f_15 = from_lane_0(_S1462, 14U);
            uint odd_23 = odd_22 + f_15 * high_3(p_29);
            even_10 = even_12 + f_15 * low_4(p_29);
            odd_20 = odd_23;
        }
        else
        {
            even_10 = even_7;
            odd_20 = odd_16;
        }
        uint _S1487 = min(even_10, 4194303U);
        uint _S1488 = from_lane_0(_S1462, 16U);
        uint _S1489 = weigh_0(_S1462, 17U, min(odd_20, 4194303U));
        uint odd_24 = _S1488 + (_S1489 >> 10U);
        uint l_5 = side_1(up_0, lane_7, int(-1));
        uint r_44 = side_1(up_0, lane_7, int(1));
        uint close_0 = beside_0(l_5, up_0, r_44);
        uint far_0 = l_5 + r_44;
        uint _S1490 = weigh_0(_S1462, 18U, low_4(up_0));
        uint _S1491 = weigh_0(_S1462, 19U, low_4(close_0));
        uint _S1492 = _S1490 + _S1491;
        uint _S1493 = weigh_0(_S1462, 20U, low_4(up2_0));
        uint _S1494 = _S1492 + _S1493;
        uint _S1495 = weigh_0(_S1462, 21U, low_4(far_0));
        uint even_13 = _S1487 + (_S1494 + _S1495);
        uint _S1496 = weigh_0(_S1462, 22U, high_3(up_0));
        uint _S1497 = weigh_0(_S1462, 23U, high_3(close_0));
        uint _S1498 = _S1496 + _S1497;
        uint _S1499 = weigh_0(_S1462, 24U, high_3(up2_0));
        uint _S1500 = _S1498 + _S1499;
        uint _S1501 = weigh_0(_S1462, 25U, high_3(far_0));
        uint odd_25 = odd_24 + (_S1500 + _S1501);
        thread uint evenContext_0;
        uint _S1502 = read_half_0(d_10, even_13, (low_4(_S1450.keep_0)) != 0U, &evenState_0, &evenContext_0, kernelContext_77);
        uint _S1503 = min(_S1502, 1023U);
        uint _S1504 = side_1(_S1503, lane_7, int(1));
        uint _S1505 = weigh_0(_S1462, 26U, _S1503 + _S1504);
        thread uint oddContext_0;
        uint _S1506 = read_half_0(d_10, odd_25 + _S1505, (high_3(_S1450.keep_0)) != 0U, &oddState_0, &oddContext_0, kernelContext_77);
        uint row_11 = _S1502 | (_S1506 << 16U);
        uint seen_1 = seen_0 | (_S1502 | _S1506);
        bool _S1507 = some_0(row_11 != 0U);
        uint row_12;
        if(_S1507)
        {
            uint _S1508 = near_1.y;
            uint left_20 = side_1(_S1508, lane_7, int(-1));
            uint _S1509 = near_1.x;
            uint right_4 = side_1(_S1509, lane_7, int(1));
            int o_7 = dot4_0(_S1508, _S1460.w_17[int(0)], dot4_0(_S1509, _S1460.w_17[int(1)], dot4_0(right_4, _S1460.w_17[int(2)], dot4_0(near_0.y, _S1460.w_17[int(3)], dot4_0(nearDown_0.y, _S1460.w_17[int(4)], int(0))))));
            bool _S1510 = read_sign_0(d_10, dot4_0(_S1509, _S1460.w_17[int(0)], dot4_0(left_20, _S1460.w_17[int(1)], dot4_0(_S1508, _S1460.w_17[int(2)], dot4_0(near_0.x, _S1460.w_17[int(3)], dot4_0(nearDown_0.x, _S1460.w_17[int(4)], int(0)))))), _S1502, evenContext_0 & 63U, _S1454, _S1455, kernelContext_77);
            int _S1511 = min(int(_S1502), int(16));
            if(_S1510)
            {
                e_3 = - _S1511;
            }
            else
            {
                e_3 = _S1511;
            }
            int _S1512 = _S1460.left_17 * e_3;
            uint _S1513 = uint(e_3);
            uint _S1514 = side_1(_S1513, lane_7, int(1));
            bool _S1515 = read_sign_0(d_10, o_7 + (_S1512 + _S1460.right_1 * int(_S1514)), _S1506, oddContext_0 & 63U, _S1454, _S1455, kernelContext_77);
            int _S1516 = min(int(_S1506), int(16));
            int o_8;
            if(_S1515)
            {
                o_8 = - _S1516;
            }
            else
            {
                o_8 = _S1516;
            }
            uint2 _S1517 = uint2(_S1513, uint(o_8)) << (uint2(24U) );
            int _S1518;
            if(_S1510)
            {
                _S1518 = int(32768);
            }
            else
            {
                _S1518 = int(0);
            }
            uint _S1519 = uint(_S1518);
            if(_S1515)
            {
                i_29 = 2147483648U;
            }
            else
            {
                i_29 = 0U;
            }
            row_12 = row_11 | (_S1519 | i_29);
            mine_1 = _S1517;
        }
        else
        {
            row_12 = row_11;
            mine_1 = _S1461;
        }
        if(lane_7 < (_S1450.half_2))
        {
            uint _S1520 = at_27 - _S1450.half_2;
            *(kernelContext_77->levels_0+_S1520) = row_12;
            *(kernelContext_77->contexts_0+_S1520) = ushort(evenContext_0 | (oddContext_0 << 8U));
        }
        uint at_28 = at_27 + _S1450.half_2;
        uint _S1521 = _S1503 | ((min(_S1506, 1023U)) << 16U);
        uint _S1522 = up_0;
        mine_0 = mine_1;
        up_0 = _S1521;
        up2_0 = _S1522;
        at_27 = at_28;
        seen_0 = seen_1;
        y_24 = y_24 + 1U;
        parentDown_0 = parentDown_1;
        joint_0 = joint_1;
        parentUp_0 = parentUp_1;
        component1_0 = component1Down_0;
        component1Down_0 = component1Down_2;
        component2_0 = component2Down_0;
        component2Down_0 = component2Down_2;
        near_0 = near_1;
    }
    uint _S1523 = any_bits_0(seen_0, lane_7);
    threadgroup_barrier(mem_flags::mem_threadgroup);
    if(lane_7 == 0U)
    {
        (*kernelContext_77->known_0)[component_11 * 22U + subband_6] = ((*kernelContext_77->known_0)[component_11 * 22U + subband_6]) | ((min(_S1523, 65535U)) << 6U);
    }
    threadgroup_barrier(mem_flags::mem_device | mem_flags::mem_threadgroup | mem_flags::mem_texture | mem_flags::mem_threadgroup_imageblock);
    uint _S1524 = ballot_0(_S1523 > 32767U);
    return _S1524 == 0U;
}

uint running_sum_0(uint v_46, uint lane_8)
{
    uint got_1 = shuffle_0(v_46, (lane_8 - 1U) & 31U);
    uint _S1525;
    if(lane_8 >= 1U)
    {
        _S1525 = got_1;
    }
    else
    {
        _S1525 = 0U;
    }
    uint _S1526 = v_46 + _S1525;
    uint got_2 = shuffle_0(_S1526, (lane_8 - 2U) & 31U);
    if(lane_8 >= 2U)
    {
        _S1525 = got_2;
    }
    else
    {
        _S1525 = 0U;
    }
    uint _S1527 = _S1526 + _S1525;
    uint got_3 = shuffle_0(_S1527, (lane_8 - 4U) & 31U);
    if(lane_8 >= 4U)
    {
        _S1525 = got_3;
    }
    else
    {
        _S1525 = 0U;
    }
    uint _S1528 = _S1527 + _S1525;
    uint got_4 = shuffle_0(_S1528, (lane_8 - 8U) & 31U);
    if(lane_8 >= 8U)
    {
        _S1525 = got_4;
    }
    else
    {
        _S1525 = 0U;
    }
    uint _S1529 = _S1528 + _S1525;
    uint got_5 = shuffle_0(_S1529, (lane_8 - 16U) & 31U);
    if(lane_8 >= 16U)
    {
        _S1525 = got_5;
    }
    else
    {
        _S1525 = 0U;
    }
    uint _S1530 = _S1529 + _S1525;
    return _S1530;
}

bool read_band_1(bit_stream_0 thread* d_11, const wavelet_strip_0 thread* s_11, uint component_12, uint subband_7, KernelContext_0 thread* kernelContext_78)
{
    uint lane_9 = d_11->lane_0;
    uint _S1531 = helpers_0(component_12, subband_7, kernelContext_78);
    strip_band_0 _S1532 = band_of_0(lane_9, s_11, component_12, subband_7, kernelContext_78);
    uint _S1533 = s_11->components_0 * _S1532.area_7;
    thread uint evenState_1 = 0U;
    thread uint oddState_1 = 0U;
    uint _S1534 = _S1532.at_25 + lane_9;
    uint i_30 = 0U;
    uint past_2 = 0U;
    for(;;)
    {
        if(i_30 < (min(component_12, 2U)))
        {
        }
        else
        {
            break;
        }
        uint _S1535 = scale_at_1((component_12 - 1U - i_30) * 22U + subband_7, kernelContext_78);
        if(_S1535 != 0U)
        {
            past_2 = past_2 | (1U << i_30);
        }
        i_30 = i_30 + 1U;
    }
    uint _S1536 = (_S1532.keep_0) | (((_S1532.keep_0) << 1U) & 2147516416U);
    uint _S1537 = s_11->cols_0;
    uint _S1538 = halvings_of_0(s_11, subband_7);
    uint cols_19 = _S1537 >> _S1538;
    int2 _S1539 = int2(int(0)) ;
    uint _S1540 = weight_of_0(lane_9, s_11->depths_0, component_12, subband_7, kernelContext_78);
    uint bias_1 = from_lane_0(_S1540, 15U);
    bool _S1541 = (_S1531 & 1U) != 0U;
    uint parentAt_2;
    if(_S1541)
    {
        strip_band_0 _S1542 = band_of_0(lane_9, s_11, component_12, subband_7 - 3U, kernelContext_78);
        parentAt_2 = _S1542.at_25 + (lane_9 >> 1U);
    }
    else
    {
        parentAt_2 = 0U;
    }
    uint y_25 = 0U;
    uint at_29 = _S1534;
    uint subband1_1 = 0U;
    uint subband1Down_2 = 0U;
    uint subband1Up_1 = 0U;
    uint subband2_1 = 0U;
    uint subband2Down_2 = 0U;
    uint subband2Up_1 = 0U;
    uint parentDown_2 = 0U;
    uint parent_1 = 0U;
    uint joint_2 = bias_1;
    uint parentUp_2 = 0U;
    uint sides_2 = 0U;
    uint up_1 = 0U;
    uint up2_1 = 0U;
    bool good_0 = true;
    int2 above_0 = _S1539;
    uint component1_1 = 0U;
    uint component1Down_3 = 0U;
    uint component2Down_3 = 0U;
    uint component2_1 = 0U;
    for(;;)
    {
        if(y_25 <= (_S1532.rows_17))
        {
        }
        else
        {
            break;
        }
        bool _S1543 = y_25 < (_S1532.rows_17);
        uint keep_2;
        if(_S1543)
        {
            keep_2 = _S1532.keep_0;
        }
        else
        {
            keep_2 = 0U;
        }
        thread array<uint, int(3)> behind_1;
        behind_1[int(0)] = 0U;
        behind_1[int(1)] = 0U;
        behind_1[int(2)] = 0U;
        if(_S1543)
        {
            if(((past_2 >> 0U) & 1U) != 0U)
            {
                behind_1[0U] = (*(kernelContext_78->levels_0+(at_29 - _S1532.area_7))) & _S1536;
            }
            if(((past_2 >> 1U) & 1U) != 0U)
            {
                behind_1[1U] = (*(kernelContext_78->levels_0+(at_29 - 2U * _S1532.area_7))) & _S1536;
            }
            if(((past_2 >> 2U) & 1U) != 0U)
            {
                behind_1[2U] = (*(kernelContext_78->levels_0+(at_29 - 3U * _S1532.area_7))) & _S1536;
            }
        }
        uint component1Down_4 = (behind_1[int(0)]) & keep_2;
        uint component2Down_4 = (behind_1[int(1)]) & keep_2;
        bool _S1544 = (_S1531 & 8U) != 0U;
        uint subband1Down_3;
        if(_S1544)
        {
            uint _S1545 = subband1_1;
            subband1Down_3 = (*(kernelContext_78->levels_0+(at_29 - _S1533))) & keep_2;
            subband1_1 = subband1Down_2;
            subband1Up_1 = _S1545;
        }
        else
        {
            subband1Down_3 = subband1Down_2;
        }
        bool _S1546 = (_S1531 & 16U) != 0U;
        uint subband2Down_3;
        if(_S1546)
        {
            uint _S1547 = subband2_1;
            subband2Down_3 = (*(kernelContext_78->levels_0+(at_29 - 2U * _S1533))) & keep_2;
            subband2_1 = subband2Down_2;
            subband2Up_1 = _S1547;
        }
        else
        {
            subband2Down_3 = subband2Down_2;
        }
        uint component1Down_5;
        uint component2Down_5;
        if((_S1531 & 32U) != 0U)
        {
            uint _S1548 = clipped_0(component2Down_4);
            uint _S1549 = clipped_0(subband1Down_3);
            uint _S1550 = clipped_0(subband2Down_3);
            component1Down_5 = clipped_0(component1Down_4);
            component2Down_5 = _S1548;
            subband1Down_2 = _S1549;
            subband2Down_2 = _S1550;
        }
        else
        {
            component1Down_5 = component1Down_4;
            component2Down_5 = component2Down_4;
            subband1Down_2 = subband1Down_3;
            subband2Down_2 = subband2Down_3;
        }
        bool _S1551;
        int _S1552;
        if(_S1541)
        {
            uint _S1553 = y_25 & 1U;
            if(y_25 == 0U)
            {
                _S1552 = int(1);
            }
            else
            {
                _S1552 = int(0);
            }
            _S1551 = _S1553 != uint(_S1552);
        }
        else
        {
            _S1551 = false;
        }
        uint parentUp_3;
        uint parentDown_3;
        uint joint_3;
        bool _S1554;
        if(_S1551)
        {
            if(lane_9 < (_S1532.half_2))
            {
                _S1554 = (y_25 + 1U) < (_S1532.rows_17);
            }
            else
            {
                _S1554 = false;
            }
            if(_S1554)
            {
                parentUp_3 = min(((*(kernelContext_78->levels_0+parentAt_2)) >> (16U * (lane_9 & 1U))) & 32767U, 1023U);
            }
            else
            {
                parentUp_3 = 0U;
            }
            uint parentAt_3 = parentAt_2 + (_S1532.half_2 + 1U) / 2U;
            uint left_21 = side_1(parentDown_2, lane_9, int(-1));
            uint right_5 = side_1(parentDown_2, lane_9, int(1));
            uint _S1555 = left_21 | (right_5 << 16U);
            uint _S1556 = weigh_0(_S1540, 0U, parentDown_2);
            uint _S1557 = bias_1 + _S1556;
            uint _S1558 = weigh_0(_S1540, 1U, left_21 + right_5 + parent_1 + parentUp_3);
            uint _S1559 = _S1557 + _S1558;
            uint _S1560 = parentUp_3;
            parentUp_3 = parent_1;
            parentDown_3 = _S1560;
            sides_2 = _S1555;
            joint_3 = _S1559;
            parent_1 = parentDown_2;
            parentAt_2 = parentAt_3;
        }
        else
        {
            parentUp_3 = parentUp_2;
            parentDown_3 = parentDown_2;
            joint_3 = joint_2;
        }
        if(y_25 == 0U)
        {
            at_29 = at_29 + _S1532.half_2;
            y_25 = y_25 + 1U;
            parentDown_2 = parentDown_3;
            joint_2 = joint_3;
            parentUp_2 = parentUp_3;
            component1_1 = component1Down_3;
            component1Down_3 = component1Down_5;
            component2_1 = component2Down_3;
            component2Down_3 = component2Down_5;
            continue;
        }
        uint even_14;
        uint odd_26;
        if(_S1541)
        {
            if((y_25 & 1U) != 0U)
            {
                even_14 = parentUp_3;
            }
            else
            {
                even_14 = parentDown_3;
            }
            uint p_30 = sides_2 + even_14 * 65537U;
            uint f_16 = from_lane_0(_S1540, 2U);
            uint odd_27 = joint_3 + f_16 * high_3(p_30);
            even_14 = joint_3 + f_16 * low_4(p_30);
            odd_26 = odd_27;
        }
        else
        {
            even_14 = joint_3;
            odd_26 = joint_3;
        }
        uint even_15;
        uint odd_28;
        if((_S1531 & 2U) != 0U)
        {
            uint rows_19 = component1_1 + component1Down_5;
            uint f_17 = from_lane_0(_S1540, 3U);
            uint even_16 = even_14 + f_17 * low_4(component1Down_3);
            uint odd_29 = odd_26 + f_17 * high_3(component1Down_3);
            uint p_31 = beside_1(component1Down_3, lane_9);
            uint f_18 = from_lane_0(_S1540, 4U);
            uint even_17 = even_16 + f_18 * low_4(p_31);
            uint odd_30 = odd_29 + f_18 * high_3(p_31);
            uint f_19 = from_lane_0(_S1540, 5U);
            uint even_18 = even_17 + f_19 * low_4(rows_19);
            uint odd_31 = odd_30 + f_19 * high_3(rows_19);
            uint p_32 = beside_1(rows_19, lane_9);
            uint f_20 = from_lane_0(_S1540, 6U);
            uint odd_32 = odd_31 + f_20 * high_3(p_32);
            even_15 = even_18 + f_20 * low_4(p_32);
            odd_28 = odd_32;
        }
        else
        {
            even_15 = even_14;
            odd_28 = odd_26;
        }
        uint even_19;
        uint odd_33;
        if((_S1531 & 4U) != 0U)
        {
            uint f_21 = from_lane_0(_S1540, 7U);
            uint even_20 = even_15 + f_21 * low_4(component2Down_3);
            uint odd_34 = odd_28 + f_21 * high_3(component2Down_3);
            uint _S1561 = component2_1 + component2Down_5;
            uint _S1562 = beside_1(component2Down_3, lane_9);
            uint p_33 = _S1561 + _S1562;
            uint f_22 = from_lane_0(_S1540, 8U);
            uint odd_35 = odd_34 + f_22 * high_3(p_33);
            even_19 = even_20 + f_22 * low_4(p_33);
            odd_33 = odd_35;
        }
        else
        {
            even_19 = even_15;
            odd_33 = odd_28;
        }
        uint even_21;
        uint odd_36;
        if(_S1544)
        {
            uint f_23 = from_lane_0(_S1540, 9U);
            uint even_22 = even_19 + f_23 * low_4(subband1_1);
            uint odd_37 = odd_33 + f_23 * high_3(subband1_1);
            uint p_34 = beside_1(subband1_1, lane_9);
            uint f_24 = from_lane_0(_S1540, 10U);
            uint even_23 = even_22 + f_24 * low_4(p_34);
            uint odd_38 = odd_37 + f_24 * high_3(p_34);
            uint p_35 = subband1Up_1 + subband1Down_2;
            uint f_25 = from_lane_0(_S1540, 11U);
            uint odd_39 = odd_38 + f_25 * high_3(p_35);
            even_21 = even_23 + f_25 * low_4(p_35);
            odd_36 = odd_39;
        }
        else
        {
            even_21 = even_19;
            odd_36 = odd_33;
        }
        uint even_24;
        uint odd_40;
        if(_S1546)
        {
            uint f_26 = from_lane_0(_S1540, 12U);
            uint even_25 = even_21 + f_26 * low_4(subband2_1);
            uint odd_41 = odd_36 + f_26 * high_3(subband2_1);
            uint p_36 = beside_1(subband2_1, lane_9);
            uint f_27 = from_lane_0(_S1540, 13U);
            uint even_26 = even_25 + f_27 * low_4(p_36);
            uint odd_42 = odd_41 + f_27 * high_3(p_36);
            uint p_37 = subband2Up_1 + subband2Down_2;
            uint f_28 = from_lane_0(_S1540, 14U);
            uint odd_43 = odd_42 + f_28 * high_3(p_37);
            even_24 = even_26 + f_28 * low_4(p_37);
            odd_40 = odd_43;
        }
        else
        {
            even_24 = even_21;
            odd_40 = odd_36;
        }
        uint _S1563 = min(even_24, 4194303U);
        uint _S1564 = from_lane_0(_S1540, 16U);
        uint _S1565 = weigh_0(_S1540, 17U, min(odd_40, 4194303U));
        uint odd_44 = _S1564 + (_S1565 >> 10U);
        uint l_6 = side_1(up_1, lane_9, int(-1));
        uint r_45 = side_1(up_1, lane_9, int(1));
        uint close_1 = beside_0(l_6, up_1, r_45);
        uint far_1 = l_6 + r_45;
        uint _S1566 = weigh_0(_S1540, 18U, low_4(up_1));
        uint _S1567 = weigh_0(_S1540, 19U, low_4(close_1));
        uint _S1568 = _S1566 + _S1567;
        uint _S1569 = weigh_0(_S1540, 20U, low_4(up2_1));
        uint _S1570 = _S1568 + _S1569;
        uint _S1571 = weigh_0(_S1540, 21U, low_4(far_1));
        uint even_27 = _S1563 + (_S1570 + _S1571);
        uint _S1572 = weigh_0(_S1540, 22U, high_3(up_1));
        uint _S1573 = weigh_0(_S1540, 23U, high_3(close_1));
        uint _S1574 = _S1572 + _S1573;
        uint _S1575 = weigh_0(_S1540, 24U, high_3(up2_1));
        uint _S1576 = _S1574 + _S1575;
        uint _S1577 = weigh_0(_S1540, 25U, high_3(far_1));
        uint odd_45 = odd_44 + (_S1576 + _S1577);
        thread uint evenContext_1;
        uint _S1578 = read_half_1(d_11, even_27, (low_4(_S1532.keep_0)) != 0U, &evenState_1, &evenContext_1, kernelContext_78);
        uint _S1579 = min(_S1578, 1023U);
        uint _S1580 = side_1(_S1579, lane_9, int(1));
        uint _S1581 = weigh_0(_S1540, 26U, _S1579 + _S1580);
        thread uint oddContext_1;
        uint _S1582 = read_half_1(d_11, odd_45 + _S1581, (high_3(_S1532.keep_0)) != 0U, &oddState_1, &oddContext_1, kernelContext_78);
        bool _S1583 = _S1578 != 0U;
        uint who_5 = ballot_0(_S1583);
        uint oddWho_0 = ballot_0(_S1582 != 0U);
        uint _S1584 = raw_window_0(d_11->raw_0 + ((uint)popcount((who_5 & (d_11->below_0)))) + ((uint)popcount((oddWho_0 & (d_11->below_0)))), kernelContext_78);
        thread int2 v_47 = int2(int(_S1578), int(_S1582));
        if((_S1584 & 1U) != 0U)
        {
            v_47.x = - v_47.x;
        }
        if(_S1583)
        {
            _S1552 = int(1);
        }
        else
        {
            _S1552 = int(0);
        }
        if(((_S1584 >> uint(_S1552)) & 1U) != 0U)
        {
            v_47.y = - v_47.y;
        }
        d_11->raw_0 = d_11->raw_0 + (((uint)popcount((who_5))) + ((uint)popcount((oddWho_0))));
        uint _S1585 = running_sum_0(uint(v_47.x + v_47.y), lane_9);
        int right_6 = int(_S1585);
        int2 above_1 = above_0 + int2(right_6 - v_47.y, right_6);
        if(good_0)
        {
            _S1554 = (abs(above_1.x)) <= int(268435456);
        }
        else
        {
            _S1554 = false;
        }
        bool _S1586;
        if(_S1554)
        {
            _S1586 = (abs(above_1.y)) <= int(268435456);
        }
        else
        {
            _S1586 = false;
        }
        uint _S1587 = 2U * lane_9;
        uint to_24 = s_11->low_0 + (component_12 * _S1532.rows_17 + y_25 - 1U) * cols_19 + _S1587;
        if(_S1587 < cols_19)
        {
            *(kernelContext_78->lows_0+to_24) = above_1.x;
        }
        if((_S1587 + 1U) < cols_19)
        {
            *(kernelContext_78->lows_0+(to_24 + 1U)) = above_1.y;
        }
        uint _S1588 = _S1579 | ((min(_S1582, 1023U)) << 16U);
        if(lane_9 < (_S1532.half_2))
        {
            uint _S1589 = at_29 - _S1532.half_2;
            *(kernelContext_78->levels_0+_S1589) = _S1588;
            *(kernelContext_78->contexts_0+_S1589) = ushort(evenContext_1 | (oddContext_1 << 8U));
        }
        uint at_30 = at_29 + _S1532.half_2;
        uint _S1590 = up_1;
        up_1 = _S1588;
        up2_1 = _S1590;
        good_0 = _S1586;
        at_29 = at_30;
        above_0 = above_1;
        y_25 = y_25 + 1U;
        parentDown_2 = parentDown_3;
        joint_2 = joint_3;
        parentUp_2 = parentUp_3;
        component1_1 = component1Down_3;
        component1Down_3 = component1Down_5;
        component2_1 = component2Down_3;
        component2Down_3 = component2Down_5;
    }
    threadgroup_barrier(mem_flags::mem_threadgroup);
    if(lane_9 == 0U)
    {
        (*kernelContext_78->known_0)[component_12 * 22U + subband_7] = ((*kernelContext_78->known_0)[component_12 * 22U + subband_7]) | ((min(0U, 65535U)) << 6U);
    }
    threadgroup_barrier(mem_flags::mem_device | mem_flags::mem_threadgroup | mem_flags::mem_texture | mem_flags::mem_threadgroup_imageblock);
    bool _S1591 = !good_0;
    uint _S1592 = ballot_0(_S1591);
    return _S1592 == 0U;
}

uint pairs_before_0(const wavelet_strip_0 thread* s_12, uint subband_8)
{
    uint b_42 = 0U;
    uint pairs_7 = 0U;
    for(;;)
    {
        if(b_42 < subband_8)
        {
        }
        else
        {
            break;
        }
        uint _S1593 = halvings_of_0(s_12, b_42);
        uint pairs_8 = pairs_7 + s_12->components_0 * ((s_12->rows_0) >> _S1593) * ((((s_12->cols_0) >> _S1593) + 1U) / 2U);
        b_42 = b_42 + 1U;
        pairs_7 = pairs_8;
    }
    return pairs_7;
}

bit_stream_0 begin_strip_0(const wavelet_strip_0 thread* s_13, uint lane_10, KernelContext_0 thread* kernelContext_79)
{
    thread bit_stream_0 d_12;
    uint _S1594 = s_13->word_0;
    (&d_12)->last_0 = 2U * (s_13->word_0 + (s_13->bytes_0 + 3U) / 4U) - 1U;
    (&d_12)->next_2 = 2U * (s_13->word_0 + s_13->lanes_0);
    (&d_12)->raw_0 = 0U;
    (&d_12)->lane_0 = lane_10;
    (&d_12)->below_0 = (1U << lane_10) - 1U;
    (&d_12)->states_0 = s_13->lanes_0;
    uint i_31;
    if(lane_10 < (s_13->lanes_0))
    {
        uint _S1595 = as_type<uint>(kernelContext_79->payload_0[(uint(int(4U * (_S1594 + lane_10))))>>2]);
        i_31 = _S1595;
    }
    else
    {
        i_31 = 65536U;
    }
    (*kernelContext_79->state_0)[lane_10] = i_31;
    i_31 = lane_10;
    for(;;)
    {
        if(i_31 < 176U)
        {
        }
        else
        {
            break;
        }
        (*kernelContext_79->known_0)[i_31] = (((kernelContext_79->tiles_0+s_13->tile_0)->scale_0[i_31 / 4U]) >> (8U * (i_31 & 3U))) & 63U;
        i_31 = i_31 + 32U;
    }
    return d_12;
}

void restore_strip_0(bit_stream_0 thread* d_13, uint keep_3, KernelContext_0 thread* kernelContext_80)
{
    d_13->next_2 = *(kernelContext_80->stripStates_0+(keep_3 + 32U));
    d_13->raw_0 = *(kernelContext_80->stripStates_0+(keep_3 + 33U));
    (*kernelContext_80->state_0)[d_13->lane_0] = *(kernelContext_80->stripStates_0+(keep_3 + d_13->lane_0));
    uint i_32 = d_13->lane_0;
    for(;;)
    {
        if(i_32 < 176U)
        {
        }
        else
        {
            break;
        }
        (*kernelContext_80->known_0)[i_32] = *(kernelContext_80->stripStates_0+(keep_3 + 34U + i_32));
        i_32 = i_32 + 32U;
    }
    return;
}

uint bytes_read_0(const bit_stream_0 thread* d_14, const wavelet_strip_0 thread* s_14)
{
    return 2U * (d_14->next_2 - 2U * s_14->word_0) + (d_14->raw_0 + 7U) / 8U;
}

uint read_parts_0(bit_stream_0 thread* d_15, const wavelet_strip_0 thread* s_15, uint start_0, uint stop_0, KernelContext_0 thread* kernelContext_81)
{
    bool _S1596;
    uint _S1597 = s_15->depths_0;
    uint _S1598 = 1U + 3U * s_15->depths_0;
    uint _S1599 = s_15->components_0;
    uint _S1600 = min(s_15->components_0, (stop_0 + 3U) / 4U);
    uint component_13 = start_0 / 4U;
    for(;;)
    {
        if(component_13 < _S1600)
        {
        }
        else
        {
            break;
        }
        uint subband_9 = 0U;
        for(;;)
        {
            if(subband_9 < _S1598)
            {
            }
            else
            {
                break;
            }
            uint part_0 = 4U * component_13 + max(subband_9 + 4U, _S1598) - _S1598;
            if(part_0 < start_0)
            {
                _S1596 = true;
            }
            else
            {
                _S1596 = part_0 >= stop_0;
            }
            if(_S1596)
            {
                subband_9 = subband_9 + 1U;
                continue;
            }
            uint _S1601 = scale_at_1(component_13 * 22U + subband_9, kernelContext_81);
            if(_S1601 == 0U)
            {
                strip_band_0 _S1602 = band_of_0(d_15->lane_0, s_15, component_13, subband_9, kernelContext_81);
                uint i_33 = d_15->lane_0;
                for(;;)
                {
                    if(i_33 < (_S1602.area_7))
                    {
                    }
                    else
                    {
                        break;
                    }
                    *(kernelContext_81->levels_0+(_S1602.at_25 + i_33)) = 0U;
                    i_33 = i_33 + 32U;
                }
                uint _S1603;
                if(subband_9 == 0U)
                {
                    _S1603 = _S1602.rows_17 * ((s_15->cols_0) >> _S1597);
                }
                else
                {
                    _S1603 = 0U;
                }
                uint i_34 = d_15->lane_0;
                for(;;)
                {
                    if(i_34 < _S1603)
                    {
                    }
                    else
                    {
                        break;
                    }
                    *(kernelContext_81->lows_0+(s_15->low_0 + component_13 * _S1603 + i_34)) = int(0);
                    i_34 = i_34 + 32U;
                }
                threadgroup_barrier(mem_flags::mem_device | mem_flags::mem_threadgroup | mem_flags::mem_texture | mem_flags::mem_threadgroup_imageblock);
            }
            else
            {
                bool _S1604;
                if(subband_9 == 0U)
                {
                    bool _S1605 = read_band_1(d_15, s_15, component_13, subband_9, kernelContext_81);
                    _S1604 = _S1605;
                }
                else
                {
                    bool _S1606 = read_band_0(d_15, s_15, component_13, subband_9, kernelContext_81);
                    _S1604 = _S1606;
                }
                if(!_S1604)
                {
                    return 65U;
                }
            }
            thread bit_stream_0 _S1607 = *d_15;
            uint _S1608 = bytes_read_0(&_S1607, s_15);
            if(_S1608 > (s_15->bytes_0))
            {
                return 65U;
            }
            subband_9 = subband_9 + 1U;
        }
        component_13 = component_13 + 1U;
    }
    if(stop_0 < (4U * _S1599))
    {
        return stop_0;
    }
    uint _S1609 = ballot_0(((*kernelContext_81->state_0)[d_15->lane_0]) != 65536U);
    if(_S1609 == 0U)
    {
        thread bit_stream_0 _S1610 = *d_15;
        uint _S1611 = bytes_read_0(&_S1610, s_15);
        _S1596 = _S1611 == (s_15->bytes_0);
    }
    else
    {
        _S1596 = false;
    }
    if(_S1596)
    {
        component_13 = 64U;
    }
    else
    {
        component_13 = 65U;
    }
    return component_13;
}

void save_strip_0(const bit_stream_0 thread* d_16, uint keep_4, KernelContext_0 thread* kernelContext_82)
{
    uint _S1612 = d_16->lane_0;
    *(kernelContext_82->stripStates_0+(keep_4 + d_16->lane_0)) = (*kernelContext_82->state_0)[d_16->lane_0];
    if(_S1612 == 0U)
    {
        *(kernelContext_82->stripStates_0+(keep_4 + 32U)) = d_16->next_2;
    }
    if(_S1612 == 1U)
    {
        *(kernelContext_82->stripStates_0+(keep_4 + 33U)) = d_16->raw_0;
    }
    uint i_35 = _S1612;
    for(;;)
    {
        if(i_35 < 176U)
        {
        }
        else
        {
            break;
        }
        *(kernelContext_82->stripStates_0+(keep_4 + 34U + i_35)) = (*kernelContext_82->known_0)[i_35];
        i_35 = i_35 + 32U;
    }
    return;
}

[[kernel]] void unpack(uint3 group_0 [[threadgroup_position_in_grid]], uint3 thread_0 [[thread_position_in_threadgroup]], uint device* status_1 [[buffer(13)]], uint device* jobs_1 [[buffer(12)]], wavelet_strip_0 device* strips_1 [[buffer(5)]], uint32_t device* payload_1 [[buffer(0)]], wavelet_tile_0 device* tiles_1 [[buffer(4)]], uint device* stripStates_1 [[buffer(15)]], uint device* levels_1 [[buffer(16)]], int device* lows_1 [[buffer(18)]], wavelet_tables_natural_0 device* tables_1 [[buffer(14)]], ushort device* words_1 [[buffer(3)]], ushort device* contexts_1 [[buffer(17)]], packed_int4 device* matrices_1 [[buffer(6)]], uchar device* maps_1 [[buffer(8)]], int device* samples_1 [[buffer(19)]], uint device* ownTaps_2 [[buffer(7)]], wavelet_ref_0 device* refs_2 [[buffer(9)]], ushort device* output_1 [[buffer(1)]], ushort device* reduced_3 [[buffer(20)]], packed_uint4 device* refWeights_2 [[buffer(10)]], packed_int4 device* samples4_1 [[buffer(22)]], uint device* holes_2 [[buffer(11)]], int device* sharedSamples_1 [[buffer(21)]])
{
    thread KernelContext_0 kernelContext_83;
    (&kernelContext_83)->status_0 = status_1;
    (&kernelContext_83)->jobs_0 = jobs_1;
    (&kernelContext_83)->strips_0 = strips_1;
    (&kernelContext_83)->payload_0 = payload_1;
    (&kernelContext_83)->tiles_0 = tiles_1;
    (&kernelContext_83)->stripStates_0 = stripStates_1;
    (&kernelContext_83)->levels_0 = levels_1;
    (&kernelContext_83)->lows_0 = lows_1;
    (&kernelContext_83)->tables_0 = tables_1;
    (&kernelContext_83)->words_0 = words_1;
    (&kernelContext_83)->contexts_0 = contexts_1;
    (&kernelContext_83)->matrices_0 = matrices_1;
    (&kernelContext_83)->maps_0 = maps_1;
    (&kernelContext_83)->samples_0 = samples_1;
    (&kernelContext_83)->ownTaps_1 = ownTaps_2;
    (&kernelContext_83)->refs_1 = refs_2;
    (&kernelContext_83)->output_0 = output_1;
    (&kernelContext_83)->reduced_2 = reduced_3;
    (&kernelContext_83)->refWeights_1 = refWeights_2;
    (&kernelContext_83)->samples4_0 = samples4_1;
    (&kernelContext_83)->holes_1 = holes_2;
    (&kernelContext_83)->sharedSamples_0 = sharedSamples_1;
    threadgroup array<uint, int(3)> ends_1;
    (&kernelContext_83)->ends_0 = &ends_1;
    threadgroup array<uint, int(22)> first_40;
    (&kernelContext_83)->first_0 = &first_40;
    threadgroup array<uint, int(32)> state_1;
    (&kernelContext_83)->state_0 = &state_1;
    threadgroup array<uint, int(176)> known_1;
    (&kernelContext_83)->known_0 = &known_1;
    threadgroup array<array<int, int(76)>, int(2)> row_low_1;
    (&kernelContext_83)->row_low_0 = &row_low_1;
    threadgroup array<array<int, int(72)>, int(2)> row_high_1;
    (&kernelContext_83)->row_high_0 = &row_high_1;
    threadgroup array<array<float, int(136)>, int(8)> smooth_1;
    (&kernelContext_83)->smooth_0 = &smooth_1;
    threadgroup array<array<int, int(136)>, int(2)> fresh_1;
    (&kernelContext_83)->fresh_0 = &fresh_1;
    threadgroup array<array<uint, int(136)>, int(2)> steep_1;
    (&kernelContext_83)->steep_0 = &steep_1;
    threadgroup array<array<int, int(134)>, int(8)> ring_1;
    (&kernelContext_83)->ring_0 = &ring_1;
    threadgroup array<array<array<int2, int(134)>, int(3)>, int(2)> others_1;
    (&kernelContext_83)->others_0 = &others_1;
    threadgroup array<uint, int(134)> slopes_1;
    (&kernelContext_83)->slopes_0 = &slopes_1;
    uint number_4 = group_0.x;
    uint lane_11 = thread_0.x;
    uint _S1613 = 1U + number_4;
    uint device* _S1614 = status_1+_S1613;
    uint start_1 = *_S1614;
    uint keep_5 = number_4 * 210U;
    if((*_S1614) >= 64U)
    {
        return;
    }
    wavelet_strip_0 s_16 = (&kernelContext_83)->strips_0[(&kernelContext_83)->jobs_0[0U] + number_4];
    bool _S1615 = lane_11 == 0U;
    if(_S1615)
    {
        (*(&kernelContext_83)->ends_0)[int(0)] = s_16.word_0;
        (*(&kernelContext_83)->ends_0)[int(1)] = s_16.word_0 + (s_16.bytes_0 + 3U) / 4U;
        (*(&kernelContext_83)->ends_0)[int(2)] = 8U * ((0U - s_16.bytes_0) & 3U);
    }
    if(lane_11 < 22U)
    {
        thread wavelet_strip_0 _S1616 = s_16;
        uint _S1617 = pairs_before_0(&_S1616, lane_11);
        (*(&kernelContext_83)->first_0)[lane_11] = _S1617;
    }
    thread wavelet_strip_0 _S1618 = s_16;
    bit_stream_0 _S1619 = begin_strip_0(&_S1618, lane_11, &kernelContext_83);
    thread bit_stream_0 d_17 = _S1619;
    if(start_1 != 0U)
    {
        restore_strip_0(&d_17, keep_5, &kernelContext_83);
    }
    threadgroup_barrier(mem_flags::mem_threadgroup);
    uint _S1620 = start_1 + s_16.parts_0;
    thread wavelet_strip_0 _S1621 = s_16;
    uint _S1622 = read_parts_0(&d_17, &_S1621, start_1, _S1620, &kernelContext_83);
    if(_S1622 < 64U)
    {
        thread bit_stream_0 _S1623 = d_17;
        save_strip_0(&_S1623, keep_5, &kernelContext_83);
    }
    if(_S1615)
    {
        *((&kernelContext_83)->status_0+_S1613) = _S1622;
    }
    return;
}

[[kernel]] void dequantize(uint3 group_1 [[threadgroup_position_in_grid]], uint3 thread_1 [[thread_position_in_threadgroup]], uint device* status_2 [[buffer(13)]], uint device* jobs_2 [[buffer(12)]], wavelet_strip_0 device* strips_2 [[buffer(5)]], uint32_t device* payload_2 [[buffer(0)]], wavelet_tile_0 device* tiles_2 [[buffer(4)]], uint device* stripStates_2 [[buffer(15)]], uint device* levels_2 [[buffer(16)]], int device* lows_2 [[buffer(18)]], wavelet_tables_natural_0 device* tables_2 [[buffer(14)]], ushort device* words_2 [[buffer(3)]], ushort device* contexts_2 [[buffer(17)]], packed_int4 device* matrices_2 [[buffer(6)]], uchar device* maps_2 [[buffer(8)]], int device* samples_2 [[buffer(19)]], uint device* ownTaps_3 [[buffer(7)]], wavelet_ref_0 device* refs_3 [[buffer(9)]], ushort device* output_2 [[buffer(1)]], ushort device* reduced_4 [[buffer(20)]], packed_uint4 device* refWeights_3 [[buffer(10)]], packed_int4 device* samples4_2 [[buffer(22)]], uint device* holes_3 [[buffer(11)]], int device* sharedSamples_2 [[buffer(21)]])
{
    thread KernelContext_0 kernelContext_84;
    (&kernelContext_84)->status_0 = status_2;
    (&kernelContext_84)->jobs_0 = jobs_2;
    (&kernelContext_84)->strips_0 = strips_2;
    (&kernelContext_84)->payload_0 = payload_2;
    (&kernelContext_84)->tiles_0 = tiles_2;
    (&kernelContext_84)->stripStates_0 = stripStates_2;
    (&kernelContext_84)->levels_0 = levels_2;
    (&kernelContext_84)->lows_0 = lows_2;
    (&kernelContext_84)->tables_0 = tables_2;
    (&kernelContext_84)->words_0 = words_2;
    (&kernelContext_84)->contexts_0 = contexts_2;
    (&kernelContext_84)->matrices_0 = matrices_2;
    (&kernelContext_84)->maps_0 = maps_2;
    (&kernelContext_84)->samples_0 = samples_2;
    (&kernelContext_84)->ownTaps_1 = ownTaps_3;
    (&kernelContext_84)->refs_1 = refs_3;
    (&kernelContext_84)->output_0 = output_2;
    (&kernelContext_84)->reduced_2 = reduced_4;
    (&kernelContext_84)->refWeights_1 = refWeights_3;
    (&kernelContext_84)->samples4_0 = samples4_2;
    (&kernelContext_84)->holes_1 = holes_3;
    (&kernelContext_84)->sharedSamples_0 = sharedSamples_2;
    threadgroup array<uint, int(3)> ends_2;
    (&kernelContext_84)->ends_0 = &ends_2;
    threadgroup array<uint, int(22)> first_41;
    (&kernelContext_84)->first_0 = &first_41;
    threadgroup array<uint, int(32)> state_2;
    (&kernelContext_84)->state_0 = &state_2;
    threadgroup array<uint, int(176)> known_2;
    (&kernelContext_84)->known_0 = &known_2;
    threadgroup array<array<int, int(76)>, int(2)> row_low_2;
    (&kernelContext_84)->row_low_0 = &row_low_2;
    threadgroup array<array<int, int(72)>, int(2)> row_high_2;
    (&kernelContext_84)->row_high_0 = &row_high_2;
    threadgroup array<array<float, int(136)>, int(8)> smooth_2;
    (&kernelContext_84)->smooth_0 = &smooth_2;
    threadgroup array<array<int, int(136)>, int(2)> fresh_2;
    (&kernelContext_84)->fresh_0 = &fresh_2;
    threadgroup array<array<uint, int(136)>, int(2)> steep_2;
    (&kernelContext_84)->steep_0 = &steep_2;
    threadgroup array<array<int, int(134)>, int(8)> ring_2;
    (&kernelContext_84)->ring_0 = &ring_2;
    threadgroup array<array<array<int2, int(134)>, int(3)>, int(2)> others_2;
    (&kernelContext_84)->others_0 = &others_2;
    threadgroup array<uint, int(134)> slopes_2;
    (&kernelContext_84)->slopes_0 = &slopes_2;
    wavelet_strip_0 s_17 = strips_2[jobs_2[1U] + group_1.x];
    if((s_17.components_0) == 1U)
    {
        uint _S1624 = thread_1.x;
        thread wavelet_strip_0 _S1625 = s_17;
        coefficients_4(&_S1625, _S1624, &kernelContext_84);
    }
    else
    {
        if((s_17.components_0) == 2U)
        {
            uint _S1626 = thread_1.x;
            thread wavelet_strip_0 _S1627 = s_17;
            coefficients_3(&_S1627, _S1626, &kernelContext_84);
        }
        else
        {
            if((s_17.components_0) <= 4U)
            {
                uint _S1628 = thread_1.x;
                thread wavelet_strip_0 _S1629 = s_17;
                coefficients_2(&_S1629, _S1628, &kernelContext_84);
            }
            else
            {
                if((s_17.components_0) <= 6U)
                {
                    uint _S1630 = thread_1.x;
                    thread wavelet_strip_0 _S1631 = s_17;
                    coefficients_1(&_S1631, _S1630, &kernelContext_84);
                }
                else
                {
                    uint _S1632 = thread_1.x;
                    thread wavelet_strip_0 _S1633 = s_17;
                    coefficients_0(&_S1633, _S1632, &kernelContext_84);
                }
            }
        }
    }
    return;
}

[[kernel]] void synth_coarse(uint3 group_2 [[threadgroup_position_in_grid]], uint3 thread_2 [[thread_position_in_threadgroup]], uint device* status_3 [[buffer(13)]], uint device* jobs_3 [[buffer(12)]], wavelet_strip_0 device* strips_3 [[buffer(5)]], uint32_t device* payload_3 [[buffer(0)]], wavelet_tile_0 device* tiles_3 [[buffer(4)]], uint device* stripStates_3 [[buffer(15)]], uint device* levels_3 [[buffer(16)]], int device* lows_3 [[buffer(18)]], wavelet_tables_natural_0 device* tables_3 [[buffer(14)]], ushort device* words_3 [[buffer(3)]], ushort device* contexts_3 [[buffer(17)]], packed_int4 device* matrices_3 [[buffer(6)]], uchar device* maps_3 [[buffer(8)]], int device* samples_3 [[buffer(19)]], uint device* ownTaps_4 [[buffer(7)]], wavelet_ref_0 device* refs_4 [[buffer(9)]], ushort device* output_3 [[buffer(1)]], ushort device* reduced_5 [[buffer(20)]], packed_uint4 device* refWeights_4 [[buffer(10)]], packed_int4 device* samples4_3 [[buffer(22)]], uint device* holes_4 [[buffer(11)]], int device* sharedSamples_3 [[buffer(21)]])
{
    thread KernelContext_0 kernelContext_85;
    (&kernelContext_85)->status_0 = status_3;
    (&kernelContext_85)->jobs_0 = jobs_3;
    (&kernelContext_85)->strips_0 = strips_3;
    (&kernelContext_85)->payload_0 = payload_3;
    (&kernelContext_85)->tiles_0 = tiles_3;
    (&kernelContext_85)->stripStates_0 = stripStates_3;
    (&kernelContext_85)->levels_0 = levels_3;
    (&kernelContext_85)->lows_0 = lows_3;
    (&kernelContext_85)->tables_0 = tables_3;
    (&kernelContext_85)->words_0 = words_3;
    (&kernelContext_85)->contexts_0 = contexts_3;
    (&kernelContext_85)->matrices_0 = matrices_3;
    (&kernelContext_85)->maps_0 = maps_3;
    (&kernelContext_85)->samples_0 = samples_3;
    (&kernelContext_85)->ownTaps_1 = ownTaps_4;
    (&kernelContext_85)->refs_1 = refs_4;
    (&kernelContext_85)->output_0 = output_3;
    (&kernelContext_85)->reduced_2 = reduced_5;
    (&kernelContext_85)->refWeights_1 = refWeights_4;
    (&kernelContext_85)->samples4_0 = samples4_3;
    (&kernelContext_85)->holes_1 = holes_4;
    (&kernelContext_85)->sharedSamples_0 = sharedSamples_3;
    threadgroup array<uint, int(3)> ends_3;
    (&kernelContext_85)->ends_0 = &ends_3;
    threadgroup array<uint, int(22)> first_42;
    (&kernelContext_85)->first_0 = &first_42;
    threadgroup array<uint, int(32)> state_3;
    (&kernelContext_85)->state_0 = &state_3;
    threadgroup array<uint, int(176)> known_3;
    (&kernelContext_85)->known_0 = &known_3;
    threadgroup array<array<int, int(76)>, int(2)> row_low_3;
    (&kernelContext_85)->row_low_0 = &row_low_3;
    threadgroup array<array<int, int(72)>, int(2)> row_high_3;
    (&kernelContext_85)->row_high_0 = &row_high_3;
    threadgroup array<array<float, int(136)>, int(8)> smooth_3;
    (&kernelContext_85)->smooth_0 = &smooth_3;
    threadgroup array<array<int, int(136)>, int(2)> fresh_3;
    (&kernelContext_85)->fresh_0 = &fresh_3;
    threadgroup array<array<uint, int(136)>, int(2)> steep_3;
    (&kernelContext_85)->steep_0 = &steep_3;
    threadgroup array<array<int, int(134)>, int(8)> ring_3;
    (&kernelContext_85)->ring_0 = &ring_3;
    threadgroup array<array<array<int2, int(134)>, int(3)>, int(2)> others_3;
    (&kernelContext_85)->others_0 = &others_3;
    threadgroup array<uint, int(134)> slopes_3;
    (&kernelContext_85)->slopes_0 = &slopes_3;
    component_job_0 _S1634 = component_job_at_0(2U, group_2.x, &kernelContext_85);
    int depth_12 = ((&kernelContext_85)->tiles_0+_S1634.tile_18)->depths_1 - int(1);
    for(;;)
    {
        if(depth_12 > int(2))
        {
        }
        else
        {
            break;
        }
        wave_up_2(thread_2.x, _S1634.tile_18, _S1634.component_5, uint(depth_12), int(0), &kernelContext_85);
        threadgroup_barrier(mem_flags::mem_device | mem_flags::mem_threadgroup | mem_flags::mem_texture | mem_flags::mem_threadgroup_imageblock);
        depth_12 = depth_12 - int(1);
    }
    return;
}

[[kernel]] void synth_2(uint3 group_3 [[threadgroup_position_in_grid]], uint3 thread_3 [[thread_position_in_threadgroup]], uint device* status_4 [[buffer(13)]], uint device* jobs_4 [[buffer(12)]], wavelet_strip_0 device* strips_4 [[buffer(5)]], uint32_t device* payload_4 [[buffer(0)]], wavelet_tile_0 device* tiles_4 [[buffer(4)]], uint device* stripStates_4 [[buffer(15)]], uint device* levels_4 [[buffer(16)]], int device* lows_4 [[buffer(18)]], wavelet_tables_natural_0 device* tables_4 [[buffer(14)]], ushort device* words_4 [[buffer(3)]], ushort device* contexts_4 [[buffer(17)]], packed_int4 device* matrices_4 [[buffer(6)]], uchar device* maps_4 [[buffer(8)]], int device* samples_4 [[buffer(19)]], uint device* ownTaps_5 [[buffer(7)]], wavelet_ref_0 device* refs_5 [[buffer(9)]], ushort device* output_4 [[buffer(1)]], ushort device* reduced_6 [[buffer(20)]], packed_uint4 device* refWeights_5 [[buffer(10)]], packed_int4 device* samples4_4 [[buffer(22)]], uint device* holes_5 [[buffer(11)]], int device* sharedSamples_4 [[buffer(21)]])
{
    thread KernelContext_0 kernelContext_86;
    (&kernelContext_86)->status_0 = status_4;
    (&kernelContext_86)->jobs_0 = jobs_4;
    (&kernelContext_86)->strips_0 = strips_4;
    (&kernelContext_86)->payload_0 = payload_4;
    (&kernelContext_86)->tiles_0 = tiles_4;
    (&kernelContext_86)->stripStates_0 = stripStates_4;
    (&kernelContext_86)->levels_0 = levels_4;
    (&kernelContext_86)->lows_0 = lows_4;
    (&kernelContext_86)->tables_0 = tables_4;
    (&kernelContext_86)->words_0 = words_4;
    (&kernelContext_86)->contexts_0 = contexts_4;
    (&kernelContext_86)->matrices_0 = matrices_4;
    (&kernelContext_86)->maps_0 = maps_4;
    (&kernelContext_86)->samples_0 = samples_4;
    (&kernelContext_86)->ownTaps_1 = ownTaps_5;
    (&kernelContext_86)->refs_1 = refs_5;
    (&kernelContext_86)->output_0 = output_4;
    (&kernelContext_86)->reduced_2 = reduced_6;
    (&kernelContext_86)->refWeights_1 = refWeights_5;
    (&kernelContext_86)->samples4_0 = samples4_4;
    (&kernelContext_86)->holes_1 = holes_5;
    (&kernelContext_86)->sharedSamples_0 = sharedSamples_4;
    threadgroup array<uint, int(3)> ends_4;
    (&kernelContext_86)->ends_0 = &ends_4;
    threadgroup array<uint, int(22)> first_43;
    (&kernelContext_86)->first_0 = &first_43;
    threadgroup array<uint, int(32)> state_4;
    (&kernelContext_86)->state_0 = &state_4;
    threadgroup array<uint, int(176)> known_4;
    (&kernelContext_86)->known_0 = &known_4;
    threadgroup array<array<int, int(76)>, int(2)> row_low_4;
    (&kernelContext_86)->row_low_0 = &row_low_4;
    threadgroup array<array<int, int(72)>, int(2)> row_high_4;
    (&kernelContext_86)->row_high_0 = &row_high_4;
    threadgroup array<array<float, int(136)>, int(8)> smooth_4;
    (&kernelContext_86)->smooth_0 = &smooth_4;
    threadgroup array<array<int, int(136)>, int(2)> fresh_4;
    (&kernelContext_86)->fresh_0 = &fresh_4;
    threadgroup array<array<uint, int(136)>, int(2)> steep_4;
    (&kernelContext_86)->steep_0 = &steep_4;
    threadgroup array<array<int, int(134)>, int(8)> ring_4;
    (&kernelContext_86)->ring_0 = &ring_4;
    threadgroup array<array<array<int2, int(134)>, int(3)>, int(2)> others_4;
    (&kernelContext_86)->others_0 = &others_4;
    threadgroup array<uint, int(134)> slopes_4;
    (&kernelContext_86)->slopes_0 = &slopes_4;
    wave_up_any_1(thread_3.x, group_3.x, &kernelContext_86);
    return;
}

[[kernel]] void synth_1(uint3 group_4 [[threadgroup_position_in_grid]], uint3 thread_4 [[thread_position_in_threadgroup]], uint device* status_5 [[buffer(13)]], uint device* jobs_5 [[buffer(12)]], wavelet_strip_0 device* strips_5 [[buffer(5)]], uint32_t device* payload_5 [[buffer(0)]], wavelet_tile_0 device* tiles_5 [[buffer(4)]], uint device* stripStates_5 [[buffer(15)]], uint device* levels_5 [[buffer(16)]], int device* lows_5 [[buffer(18)]], wavelet_tables_natural_0 device* tables_5 [[buffer(14)]], ushort device* words_5 [[buffer(3)]], ushort device* contexts_5 [[buffer(17)]], packed_int4 device* matrices_5 [[buffer(6)]], uchar device* maps_5 [[buffer(8)]], int device* samples_5 [[buffer(19)]], uint device* ownTaps_6 [[buffer(7)]], wavelet_ref_0 device* refs_6 [[buffer(9)]], ushort device* output_5 [[buffer(1)]], ushort device* reduced_7 [[buffer(20)]], packed_uint4 device* refWeights_6 [[buffer(10)]], packed_int4 device* samples4_5 [[buffer(22)]], uint device* holes_6 [[buffer(11)]], int device* sharedSamples_5 [[buffer(21)]])
{
    thread KernelContext_0 kernelContext_87;
    (&kernelContext_87)->status_0 = status_5;
    (&kernelContext_87)->jobs_0 = jobs_5;
    (&kernelContext_87)->strips_0 = strips_5;
    (&kernelContext_87)->payload_0 = payload_5;
    (&kernelContext_87)->tiles_0 = tiles_5;
    (&kernelContext_87)->stripStates_0 = stripStates_5;
    (&kernelContext_87)->levels_0 = levels_5;
    (&kernelContext_87)->lows_0 = lows_5;
    (&kernelContext_87)->tables_0 = tables_5;
    (&kernelContext_87)->words_0 = words_5;
    (&kernelContext_87)->contexts_0 = contexts_5;
    (&kernelContext_87)->matrices_0 = matrices_5;
    (&kernelContext_87)->maps_0 = maps_5;
    (&kernelContext_87)->samples_0 = samples_5;
    (&kernelContext_87)->ownTaps_1 = ownTaps_6;
    (&kernelContext_87)->refs_1 = refs_6;
    (&kernelContext_87)->output_0 = output_5;
    (&kernelContext_87)->reduced_2 = reduced_7;
    (&kernelContext_87)->refWeights_1 = refWeights_6;
    (&kernelContext_87)->samples4_0 = samples4_5;
    (&kernelContext_87)->holes_1 = holes_6;
    (&kernelContext_87)->sharedSamples_0 = sharedSamples_5;
    threadgroup array<uint, int(3)> ends_5;
    (&kernelContext_87)->ends_0 = &ends_5;
    threadgroup array<uint, int(22)> first_44;
    (&kernelContext_87)->first_0 = &first_44;
    threadgroup array<uint, int(32)> state_5;
    (&kernelContext_87)->state_0 = &state_5;
    threadgroup array<uint, int(176)> known_5;
    (&kernelContext_87)->known_0 = &known_5;
    threadgroup array<array<int, int(76)>, int(2)> row_low_5;
    (&kernelContext_87)->row_low_0 = &row_low_5;
    threadgroup array<array<int, int(72)>, int(2)> row_high_5;
    (&kernelContext_87)->row_high_0 = &row_high_5;
    threadgroup array<array<float, int(136)>, int(8)> smooth_5;
    (&kernelContext_87)->smooth_0 = &smooth_5;
    threadgroup array<array<int, int(136)>, int(2)> fresh_5;
    (&kernelContext_87)->fresh_0 = &fresh_5;
    threadgroup array<array<uint, int(136)>, int(2)> steep_5;
    (&kernelContext_87)->steep_0 = &steep_5;
    threadgroup array<array<int, int(134)>, int(8)> ring_5;
    (&kernelContext_87)->ring_0 = &ring_5;
    threadgroup array<array<array<int2, int(134)>, int(3)>, int(2)> others_5;
    (&kernelContext_87)->others_0 = &others_5;
    threadgroup array<uint, int(134)> slopes_5;
    (&kernelContext_87)->slopes_0 = &slopes_5;
    wave_up_any_0(thread_4.x, group_4.x, &kernelContext_87);
    return;
}

[[kernel]] void synth_0(uint3 group_5 [[threadgroup_position_in_grid]], uint3 thread_5 [[thread_position_in_threadgroup]], uint device* status_6 [[buffer(13)]], uint device* jobs_6 [[buffer(12)]], wavelet_strip_0 device* strips_6 [[buffer(5)]], uint32_t device* payload_6 [[buffer(0)]], wavelet_tile_0 device* tiles_6 [[buffer(4)]], uint device* stripStates_6 [[buffer(15)]], uint device* levels_6 [[buffer(16)]], int device* lows_6 [[buffer(18)]], wavelet_tables_natural_0 device* tables_6 [[buffer(14)]], ushort device* words_6 [[buffer(3)]], ushort device* contexts_6 [[buffer(17)]], packed_int4 device* matrices_6 [[buffer(6)]], uchar device* maps_6 [[buffer(8)]], int device* samples_6 [[buffer(19)]], uint device* ownTaps_7 [[buffer(7)]], wavelet_ref_0 device* refs_7 [[buffer(9)]], ushort device* output_6 [[buffer(1)]], ushort device* reduced_8 [[buffer(20)]], packed_uint4 device* refWeights_7 [[buffer(10)]], packed_int4 device* samples4_6 [[buffer(22)]], uint device* holes_7 [[buffer(11)]], int device* sharedSamples_6 [[buffer(21)]])
{
    thread KernelContext_0 kernelContext_88;
    (&kernelContext_88)->status_0 = status_6;
    (&kernelContext_88)->jobs_0 = jobs_6;
    (&kernelContext_88)->strips_0 = strips_6;
    (&kernelContext_88)->payload_0 = payload_6;
    (&kernelContext_88)->tiles_0 = tiles_6;
    (&kernelContext_88)->stripStates_0 = stripStates_6;
    (&kernelContext_88)->levels_0 = levels_6;
    (&kernelContext_88)->lows_0 = lows_6;
    (&kernelContext_88)->tables_0 = tables_6;
    (&kernelContext_88)->words_0 = words_6;
    (&kernelContext_88)->contexts_0 = contexts_6;
    (&kernelContext_88)->matrices_0 = matrices_6;
    (&kernelContext_88)->maps_0 = maps_6;
    (&kernelContext_88)->samples_0 = samples_6;
    (&kernelContext_88)->ownTaps_1 = ownTaps_7;
    (&kernelContext_88)->refs_1 = refs_7;
    (&kernelContext_88)->output_0 = output_6;
    (&kernelContext_88)->reduced_2 = reduced_8;
    (&kernelContext_88)->refWeights_1 = refWeights_7;
    (&kernelContext_88)->samples4_0 = samples4_6;
    (&kernelContext_88)->holes_1 = holes_7;
    (&kernelContext_88)->sharedSamples_0 = sharedSamples_6;
    threadgroup array<uint, int(3)> ends_6;
    (&kernelContext_88)->ends_0 = &ends_6;
    threadgroup array<uint, int(22)> first_45;
    (&kernelContext_88)->first_0 = &first_45;
    threadgroup array<uint, int(32)> state_6;
    (&kernelContext_88)->state_0 = &state_6;
    threadgroup array<uint, int(176)> known_6;
    (&kernelContext_88)->known_0 = &known_6;
    threadgroup array<array<int, int(76)>, int(2)> row_low_6;
    (&kernelContext_88)->row_low_0 = &row_low_6;
    threadgroup array<array<int, int(72)>, int(2)> row_high_6;
    (&kernelContext_88)->row_high_0 = &row_high_6;
    threadgroup array<array<float, int(136)>, int(8)> smooth_6;
    (&kernelContext_88)->smooth_0 = &smooth_6;
    threadgroup array<array<int, int(136)>, int(2)> fresh_6;
    (&kernelContext_88)->fresh_0 = &fresh_6;
    threadgroup array<array<uint, int(136)>, int(2)> steep_6;
    (&kernelContext_88)->steep_0 = &steep_6;
    threadgroup array<array<int, int(134)>, int(8)> ring_6;
    (&kernelContext_88)->ring_0 = &ring_6;
    threadgroup array<array<array<int2, int(134)>, int(3)>, int(2)> others_6;
    (&kernelContext_88)->others_0 = &others_6;
    threadgroup array<uint, int(134)> slopes_6;
    (&kernelContext_88)->slopes_0 = &slopes_6;
    component_job_0 _S1635 = component_job_at_0(5U, group_5.x, &kernelContext_88);
    wave_up_0(thread_5.x, _S1635.tile_18, _S1635.component_5, 0U, _S1635.left_9 / int(2), &kernelContext_88);
    return;
}

uint slope_0(int a_43, int b_43, int twice_0)
{
    return min((uint(abs(a_43 + b_43 - twice_0)) + 1U) >> 1U, 1310U);
}

[[kernel]] void filter_own(uint3 group_6 [[threadgroup_position_in_grid]], uint3 thread_6 [[thread_position_in_threadgroup]], uint device* status_7 [[buffer(13)]], uint device* jobs_7 [[buffer(12)]], wavelet_strip_0 device* strips_7 [[buffer(5)]], uint32_t device* payload_7 [[buffer(0)]], wavelet_tile_0 device* tiles_7 [[buffer(4)]], uint device* stripStates_7 [[buffer(15)]], uint device* levels_7 [[buffer(16)]], int device* lows_7 [[buffer(18)]], wavelet_tables_natural_0 device* tables_7 [[buffer(14)]], ushort device* words_7 [[buffer(3)]], ushort device* contexts_7 [[buffer(17)]], packed_int4 device* matrices_7 [[buffer(6)]], uchar device* maps_7 [[buffer(8)]], int device* samples_7 [[buffer(19)]], uint device* ownTaps_8 [[buffer(7)]], wavelet_ref_0 device* refs_8 [[buffer(9)]], ushort device* output_7 [[buffer(1)]], ushort device* reduced_9 [[buffer(20)]], packed_uint4 device* refWeights_8 [[buffer(10)]], packed_int4 device* samples4_7 [[buffer(22)]], uint device* holes_8 [[buffer(11)]], int device* sharedSamples_7 [[buffer(21)]])
{
    thread KernelContext_0 kernelContext_89;
    (&kernelContext_89)->status_0 = status_7;
    (&kernelContext_89)->jobs_0 = jobs_7;
    (&kernelContext_89)->strips_0 = strips_7;
    (&kernelContext_89)->payload_0 = payload_7;
    (&kernelContext_89)->tiles_0 = tiles_7;
    (&kernelContext_89)->stripStates_0 = stripStates_7;
    (&kernelContext_89)->levels_0 = levels_7;
    (&kernelContext_89)->lows_0 = lows_7;
    (&kernelContext_89)->tables_0 = tables_7;
    (&kernelContext_89)->words_0 = words_7;
    (&kernelContext_89)->contexts_0 = contexts_7;
    (&kernelContext_89)->matrices_0 = matrices_7;
    (&kernelContext_89)->maps_0 = maps_7;
    (&kernelContext_89)->samples_0 = samples_7;
    (&kernelContext_89)->ownTaps_1 = ownTaps_8;
    (&kernelContext_89)->refs_1 = refs_8;
    (&kernelContext_89)->output_0 = output_7;
    (&kernelContext_89)->reduced_2 = reduced_9;
    (&kernelContext_89)->refWeights_1 = refWeights_8;
    (&kernelContext_89)->samples4_0 = samples4_7;
    (&kernelContext_89)->holes_1 = holes_8;
    (&kernelContext_89)->sharedSamples_0 = sharedSamples_7;
    threadgroup array<uint, int(3)> ends_7;
    (&kernelContext_89)->ends_0 = &ends_7;
    threadgroup array<uint, int(22)> first_46;
    (&kernelContext_89)->first_0 = &first_46;
    threadgroup array<uint, int(32)> state_7;
    (&kernelContext_89)->state_0 = &state_7;
    threadgroup array<uint, int(176)> known_7;
    (&kernelContext_89)->known_0 = &known_7;
    threadgroup array<array<int, int(76)>, int(2)> row_low_7;
    (&kernelContext_89)->row_low_0 = &row_low_7;
    threadgroup array<array<int, int(72)>, int(2)> row_high_7;
    (&kernelContext_89)->row_high_0 = &row_high_7;
    threadgroup array<array<float, int(136)>, int(8)> smooth_7;
    (&kernelContext_89)->smooth_0 = &smooth_7;
    threadgroup array<array<int, int(136)>, int(2)> fresh_7;
    (&kernelContext_89)->fresh_0 = &fresh_7;
    threadgroup array<array<uint, int(136)>, int(2)> steep_7;
    (&kernelContext_89)->steep_0 = &steep_7;
    threadgroup array<array<int, int(134)>, int(8)> ring_7;
    (&kernelContext_89)->ring_0 = &ring_7;
    threadgroup array<array<array<int2, int(134)>, int(3)>, int(2)> others_7;
    (&kernelContext_89)->others_0 = &others_7;
    threadgroup array<uint, int(134)> slopes_7;
    (&kernelContext_89)->slopes_0 = &slopes_7;
    uint i_36 = thread_6.x;
    component_job_0 _S1636 = component_job_at_0(6U, group_6.x, &kernelContext_89);
    int paddedRows_1 = ((&kernelContext_89)->tiles_0+_S1636.tile_18)->paddedRows_0;
    int paddedCols_6 = ((&kernelContext_89)->tiles_0+_S1636.tile_18)->paddedCols_0;
    int _S1637 = min(int(128), ((&kernelContext_89)->tiles_0+_S1636.tile_18)->paddedCols_0 - _S1636.left_9);
    uint area_9 = uint(((&kernelContext_89)->tiles_0+_S1636.tile_18)->paddedRows_0 * ((&kernelContext_89)->tiles_0+_S1636.tile_18)->paddedCols_0);
    uint _S1638 = _S1636.component_5 * area_9;
    uint _S1639 = ((&kernelContext_89)->tiles_0+_S1636.tile_18)->depthStart_0[int(0)] + _S1638;
    uint _S1640 = ((&kernelContext_89)->tiles_0+_S1636.tile_18)->coefs_0 + _S1638 + uint(_S1636.left_9);
    uint _S1641 = (((&kernelContext_89)->tiles_0+_S1636.tile_18)->ownFilter_0[_S1636.component_5]) & 15U;
    uint _S1642 = ((((&kernelContext_89)->tiles_0+_S1636.tile_18)->ownFilter_0[_S1636.component_5]) >> 4U) & 15U;
    uint _S1643 = ((&kernelContext_89)->tiles_0+_S1636.tile_18)->ownTaps_0 + ((((&kernelContext_89)->tiles_0+_S1636.tile_18)->ownFilter_0[_S1636.component_5]) >> 20U) * 9U;
    int _S1644 = ((&kernelContext_89)->tiles_0+_S1636.tile_18)->limits_0[int(7)];
    thread array<int, int(7)> limits_4;
    limits_4[0U] = ((&kernelContext_89)->tiles_0+_S1636.tile_18)->limits_0[0U];
    limits_4[1U] = ((&kernelContext_89)->tiles_0+_S1636.tile_18)->limits_0[1U];
    limits_4[2U] = ((&kernelContext_89)->tiles_0+_S1636.tile_18)->limits_0[2U];
    limits_4[3U] = ((&kernelContext_89)->tiles_0+_S1636.tile_18)->limits_0[3U];
    limits_4[4U] = ((&kernelContext_89)->tiles_0+_S1636.tile_18)->limits_0[4U];
    limits_4[5U] = ((&kernelContext_89)->tiles_0+_S1636.tile_18)->limits_0[5U];
    limits_4[6U] = ((&kernelContext_89)->tiles_0+_S1636.tile_18)->limits_0[6U];
    thread array<uint, int(3)> other_1;
    other_1[0U] = ((&kernelContext_89)->tiles_0+_S1636.tile_18)->depthStart_0[int(0)] + (((((&kernelContext_89)->tiles_0+_S1636.tile_18)->ownFilter_0[_S1636.component_5]) >> 8U) & 15U) * area_9;
    other_1[1U] = ((&kernelContext_89)->tiles_0+_S1636.tile_18)->depthStart_0[int(0)] + (((((&kernelContext_89)->tiles_0+_S1636.tile_18)->ownFilter_0[_S1636.component_5]) >> 12U) & 15U) * area_9;
    other_1[2U] = ((&kernelContext_89)->tiles_0+_S1636.tile_18)->depthStart_0[int(0)] + (((((&kernelContext_89)->tiles_0+_S1636.tile_18)->ownFilter_0[_S1636.component_5]) >> 16U) & 15U) * area_9;
    bool _S1645 = i_36 < uint(_S1637 + int(6));
    bool _S1646;
    if(i_36 >= 3U)
    {
        _S1646 = i_36 < uint(_S1637 + int(3));
    }
    else
    {
        _S1646 = false;
    }
    int _S1647 = int(i_36);
    uint _S1648 = uint(mirrored_0(_S1636.left_9 + _S1647 - int(3), paddedCols_6));
    thread array<int, int(7)> mine_2;
    mine_2[int(0)] = int(0);
    mine_2[int(1)] = int(0);
    mine_2[int(2)] = int(0);
    mine_2[int(3)] = int(0);
    mine_2[int(4)] = int(0);
    mine_2[int(5)] = int(0);
    mine_2[int(6)] = int(0);
    thread array<int, int(4)> sample_0;
    sample_0[int(0)] = int(0);
    sample_0[int(1)] = int(0);
    sample_0[int(2)] = int(0);
    sample_0[int(3)] = int(0);
    array<int, int(3)> _S1649 = { { int(0), int(0), int(0) } };
    thread array<array<int, int(3)>, int(3)> around_0;
    around_0[int(0)] = _S1649;
    around_0[int(1)] = _S1649;
    around_0[int(2)] = _S1649;
    thread five_rows_0 gradients_2 = five_rows_x24init_0();
    int y_26 = int(-6);
    for(;;)
    {
        if(y_26 < paddedRows_1)
        {
        }
        else
        {
            break;
        }
        mine_2[0U] = mine_2[1U];
        mine_2[1U] = mine_2[2U];
        mine_2[2U] = mine_2[3U];
        mine_2[3U] = mine_2[4U];
        mine_2[4U] = mine_2[5U];
        mine_2[5U] = mine_2[6U];
        sample_0[0U] = sample_0[1U];
        sample_0[1U] = sample_0[2U];
        sample_0[2U] = sample_0[3U];
        if(_S1645)
        {
            int _S1650 = y_26 + int(3);
            int device* _S1651 = (&kernelContext_89)->samples_0+(_S1639 + uint(mirrored_0(_S1650, paddedRows_1) * paddedCols_6) + _S1648);
            sample_0[int(3)] = *_S1651;
            int _S1652 = (*_S1651 + int(4)) >> 3U;
            mine_2[int(6)] = _S1652;
            (*(&kernelContext_89)->ring_0)[_S1650 & int(7)][i_36] = _S1652;
        }
        bool _S1653;
        if(y_26 >= int(-2))
        {
            _S1653 = _S1645;
        }
        else
        {
            _S1653 = false;
        }
        if(_S1653)
        {
            uint _S1654 = uint(mirrored_0(y_26 + int(1), paddedRows_1) * paddedCols_6);
            if(0U < _S1642)
            {
                around_0[0U][int(0)] = around_0[0U][int(1)];
                around_0[0U][int(1)] = around_0[0U][int(2)];
                int _S1655 = (*((&kernelContext_89)->samples_0+(other_1[0U] + _S1654 + _S1648)) + int(4)) >> 3U;
                around_0[0U][int(2)] = _S1655;
                (*(&kernelContext_89)->others_0)[y_26 & int(1)][0U][i_36] = int2(around_0[0U][int(0)] + _S1655, around_0[0U][int(1)]);
            }
            if(1U < _S1642)
            {
                around_0[1U][int(0)] = around_0[1U][int(1)];
                around_0[1U][int(1)] = around_0[1U][int(2)];
                int _S1656 = (*((&kernelContext_89)->samples_0+(other_1[1U] + _S1654 + _S1648)) + int(4)) >> 3U;
                around_0[1U][int(2)] = _S1656;
                (*(&kernelContext_89)->others_0)[y_26 & int(1)][1U][i_36] = int2(around_0[1U][int(0)] + _S1656, around_0[1U][int(1)]);
            }
            if(2U < _S1642)
            {
                around_0[2U][int(0)] = around_0[2U][int(1)];
                around_0[2U][int(1)] = around_0[2U][int(2)];
                int _S1657 = (*((&kernelContext_89)->samples_0+(other_1[2U] + _S1654 + _S1648)) + int(4)) >> 3U;
                around_0[2U][int(2)] = _S1657;
                (*(&kernelContext_89)->others_0)[y_26 & int(1)][2U][i_36] = int2(around_0[2U][int(0)] + _S1657, around_0[2U][int(1)]);
            }
        }
        threadgroup_barrier(mem_flags::mem_threadgroup);
        bool _S1658 = _S1641 > 1U;
        bool _S1659;
        if(_S1658)
        {
            if(y_26 >= int(-4))
            {
                _S1659 = i_36 > 0U;
            }
            else
            {
                _S1659 = false;
            }
            bool _S1660;
            if(_S1659)
            {
                _S1660 = i_36 < uint(_S1637 + int(5));
            }
            else
            {
                _S1660 = false;
            }
            if(_S1660)
            {
                int twice_1 = int(2) * mine_2[int(5)];
                (*(&kernelContext_89)->slopes_0)[i_36] = slope_0((*(&kernelContext_89)->ring_0)[uint((y_26 + int(2)) & int(7))][i_36 - 1U], (*(&kernelContext_89)->ring_0)[uint((y_26 + int(2)) & int(7))][i_36 + 1U], twice_1) + slope_0(mine_2[int(4)], mine_2[int(6)], twice_1);
            }
            threadgroup_barrier(mem_flags::mem_threadgroup);
        }
        if(!_S1646)
        {
            _S1659 = true;
        }
        else
        {
            _S1659 = y_26 < int(-4);
        }
        if(_S1659)
        {
            y_26 = y_26 + int(1);
            continue;
        }
        uint activity_0;
        if(_S1658)
        {
            five_rows_add_0(&gradients_2, (*(&kernelContext_89)->slopes_0)[i_36 - 2U] + (*(&kernelContext_89)->slopes_0)[i_36 - 1U] + (*(&kernelContext_89)->slopes_0)[i_36] + (*(&kernelContext_89)->slopes_0)[i_36 + 1U] + (*(&kernelContext_89)->slopes_0)[i_36 + 2U]);
            thread array<int, int(7)> _S1661 = limits_4;
            uint _S1662 = activity_of_0((&gradients_2)->sum_1, &_S1661);
            activity_0 = _S1662;
        }
        else
        {
            activity_0 = 0U;
        }
        if(y_26 < int(0))
        {
            y_26 = y_26 + int(1);
            continue;
        }
        thread array<uint, int(9)> taps_0;
        uint _S1663 = _S1643 + 9U * activity_0;
        taps_0[0U] = (&kernelContext_89)->ownTaps_1[_S1663];
        taps_0[1U] = (&kernelContext_89)->ownTaps_1[_S1663 + 1U];
        taps_0[2U] = (&kernelContext_89)->ownTaps_1[_S1663 + 2U];
        taps_0[3U] = (&kernelContext_89)->ownTaps_1[_S1663 + 3U];
        taps_0[4U] = (&kernelContext_89)->ownTaps_1[_S1663 + 4U];
        taps_0[5U] = (&kernelContext_89)->ownTaps_1[_S1663 + 5U];
        taps_0[6U] = (&kernelContext_89)->ownTaps_1[_S1663 + 6U];
        taps_0[7U] = (&kernelContext_89)->ownTaps_1[_S1663 + 7U];
        taps_0[8U] = (&kernelContext_89)->ownTaps_1[_S1663 + 8U];
        uint _S1664 = i_36 + 1U;
        int a_44 = saturated_0((*(&kernelContext_89)->ring_0)[y_26 & int(7)][_S1664] - mine_2[int(3)]);
        uint _S1665 = i_36 + 4294967295U;
        int b_44 = saturated_0((*(&kernelContext_89)->ring_0)[y_26 & int(7)][_S1665] - mine_2[int(3)]);
        int _S1666 = - _S1644;
        uint _S1667 = i_36 + 2U;
        int a_45 = saturated_0((*(&kernelContext_89)->ring_0)[y_26 & int(7)][_S1667] - mine_2[int(3)]);
        uint _S1668 = i_36 + 4294967294U;
        int b_45 = saturated_0((*(&kernelContext_89)->ring_0)[y_26 & int(7)][_S1668] - mine_2[int(3)]);
        int a_46 = saturated_0((*(&kernelContext_89)->ring_0)[y_26 & int(7)][i_36 + 3U] - mine_2[int(3)]);
        int b_46 = saturated_0((*(&kernelContext_89)->ring_0)[y_26 & int(7)][i_36 + 4294967293U] - mine_2[int(3)]);
        int a_47 = saturated_0(mine_2[int(4)] - mine_2[int(3)]);
        int b_47 = saturated_0(mine_2[int(2)] - mine_2[int(3)]);
        int a_48 = saturated_0(mine_2[int(5)] - mine_2[int(3)]);
        int b_48 = saturated_0(mine_2[int(1)] - mine_2[int(3)]);
        int a_49 = saturated_0(mine_2[int(6)] - mine_2[int(3)]);
        int b_49 = saturated_0(mine_2[int(0)] - mine_2[int(3)]);
        int a_50 = saturated_0((*(&kernelContext_89)->ring_0)[(y_26 + int(1)) & int(7)][_S1664] - mine_2[int(3)]);
        int b_50 = saturated_0((*(&kernelContext_89)->ring_0)[(y_26 + int(-1)) & int(7)][_S1665] - mine_2[int(3)]);
        int a_51 = saturated_0((*(&kernelContext_89)->ring_0)[(y_26 + int(1)) & int(7)][_S1665] - mine_2[int(3)]);
        int b_51 = saturated_0((*(&kernelContext_89)->ring_0)[(y_26 + int(-1)) & int(7)][_S1664] - mine_2[int(3)]);
        int a_52 = saturated_0((*(&kernelContext_89)->ring_0)[(y_26 + int(1)) & int(7)][_S1667] - mine_2[int(3)]);
        int b_52 = saturated_0((*(&kernelContext_89)->ring_0)[(y_26 + int(-1)) & int(7)][_S1668] - mine_2[int(3)]);
        int a_53 = saturated_0((*(&kernelContext_89)->ring_0)[(y_26 + int(1)) & int(7)][_S1668] - mine_2[int(3)]);
        int b_53 = saturated_0((*(&kernelContext_89)->ring_0)[(y_26 + int(-1)) & int(7)][_S1667] - mine_2[int(3)]);
        int a_54 = saturated_0((*(&kernelContext_89)->ring_0)[(y_26 + int(2)) & int(7)][_S1664] - mine_2[int(3)]);
        int b_54 = saturated_0((*(&kernelContext_89)->ring_0)[(y_26 + int(-2)) & int(7)][_S1665] - mine_2[int(3)]);
        int a_55 = saturated_0((*(&kernelContext_89)->ring_0)[(y_26 + int(2)) & int(7)][_S1665] - mine_2[int(3)]);
        int b_55 = saturated_0((*(&kernelContext_89)->ring_0)[(y_26 + int(-2)) & int(7)][_S1664] - mine_2[int(3)]);
        int sum_13 = int(16) + (byte_of_0(taps_0[int(0)], 0U) * saturated_0(a_44 + b_44) + byte_of_0(taps_0[int(3)], 0U) * (clamp(a_44, _S1666, _S1644) + clamp(b_44, _S1666, _S1644))) + (byte_of_0(taps_0[int(0)], 1U) * saturated_0(a_45 + b_45) + byte_of_0(taps_0[int(3)], 1U) * (clamp(a_45, _S1666, _S1644) + clamp(b_45, _S1666, _S1644))) + (byte_of_0(taps_0[int(0)], 2U) * saturated_0(a_46 + b_46) + byte_of_0(taps_0[int(3)], 2U) * (clamp(a_46, _S1666, _S1644) + clamp(b_46, _S1666, _S1644))) + (byte_of_0(taps_0[int(0)], 3U) * saturated_0(a_47 + b_47) + byte_of_0(taps_0[int(3)], 3U) * (clamp(a_47, _S1666, _S1644) + clamp(b_47, _S1666, _S1644))) + (byte_of_0(taps_0[int(1)], 0U) * saturated_0(a_48 + b_48) + byte_of_0(taps_0[int(4)], 0U) * (clamp(a_48, _S1666, _S1644) + clamp(b_48, _S1666, _S1644))) + (byte_of_0(taps_0[int(1)], 1U) * saturated_0(a_49 + b_49) + byte_of_0(taps_0[int(4)], 1U) * (clamp(a_49, _S1666, _S1644) + clamp(b_49, _S1666, _S1644))) + (byte_of_0(taps_0[int(1)], 2U) * saturated_0(a_50 + b_50) + byte_of_0(taps_0[int(4)], 2U) * (clamp(a_50, _S1666, _S1644) + clamp(b_50, _S1666, _S1644))) + (byte_of_0(taps_0[int(1)], 3U) * saturated_0(a_51 + b_51) + byte_of_0(taps_0[int(4)], 3U) * (clamp(a_51, _S1666, _S1644) + clamp(b_51, _S1666, _S1644))) + (byte_of_0(taps_0[int(2)], 0U) * saturated_0(a_52 + b_52) + byte_of_0(taps_0[int(5)], 0U) * (clamp(a_52, _S1666, _S1644) + clamp(b_52, _S1666, _S1644))) + (byte_of_0(taps_0[int(2)], 1U) * saturated_0(a_53 + b_53) + byte_of_0(taps_0[int(5)], 1U) * (clamp(a_53, _S1666, _S1644) + clamp(b_53, _S1666, _S1644))) + (byte_of_0(taps_0[int(2)], 2U) * saturated_0(a_54 + b_54) + byte_of_0(taps_0[int(5)], 2U) * (clamp(a_54, _S1666, _S1644) + clamp(b_54, _S1666, _S1644))) + (byte_of_0(taps_0[int(2)], 3U) * saturated_0(a_55 + b_55) + byte_of_0(taps_0[int(5)], 3U) * (clamp(a_55, _S1666, _S1644) + clamp(b_55, _S1666, _S1644)));
        int sum_14;
        if(0U < _S1642)
        {
            int _S1669 = (*(&kernelContext_89)->others_0)[y_26 & int(1)][0U][i_36].y;
            int _S1670 = int(2) * _S1669;
            sum_14 = sum_13 + (byte_of_0(taps_0[6U], 0U) * saturated_0((*(&kernelContext_89)->others_0)[y_26 & int(1)][0U][i_36 - 1U].y + (*(&kernelContext_89)->others_0)[y_26 & int(1)][0U][_S1664].y - _S1670) + byte_of_0(taps_0[6U], 1U) * saturated_0((*(&kernelContext_89)->others_0)[y_26 & int(1)][0U][i_36].x - _S1670) + byte_of_0(taps_0[6U], 2U) * saturated_0((*(&kernelContext_89)->others_0)[y_26 & int(1)][0U][i_36 - 1U].x + (*(&kernelContext_89)->others_0)[y_26 & int(1)][0U][_S1664].x - int(4) * _S1669));
        }
        else
        {
            sum_14 = sum_13;
        }
        int sum_15;
        if(1U < _S1642)
        {
            int _S1671 = (*(&kernelContext_89)->others_0)[y_26 & int(1)][1U][i_36].y;
            int _S1672 = int(2) * _S1671;
            sum_15 = sum_14 + (byte_of_0(taps_0[6U], 3U) * saturated_0((*(&kernelContext_89)->others_0)[y_26 & int(1)][1U][i_36 - 1U].y + (*(&kernelContext_89)->others_0)[y_26 & int(1)][1U][_S1664].y - _S1672) + byte_of_0(taps_0[7U], 0U) * saturated_0((*(&kernelContext_89)->others_0)[y_26 & int(1)][1U][i_36].x - _S1672) + byte_of_0(taps_0[7U], 1U) * saturated_0((*(&kernelContext_89)->others_0)[y_26 & int(1)][1U][i_36 - 1U].x + (*(&kernelContext_89)->others_0)[y_26 & int(1)][1U][_S1664].x - int(4) * _S1671));
        }
        else
        {
            sum_15 = sum_14;
        }
        int sum_16;
        if(2U < _S1642)
        {
            int _S1673 = (*(&kernelContext_89)->others_0)[y_26 & int(1)][2U][i_36].y;
            int _S1674 = int(2) * _S1673;
            sum_16 = sum_15 + (byte_of_0(taps_0[7U], 2U) * saturated_0((*(&kernelContext_89)->others_0)[y_26 & int(1)][2U][i_36 - 1U].y + (*(&kernelContext_89)->others_0)[y_26 & int(1)][2U][_S1664].y - _S1674) + byte_of_0(taps_0[7U], 3U) * saturated_0((*(&kernelContext_89)->others_0)[y_26 & int(1)][2U][i_36].x - _S1674) + byte_of_0(taps_0[8U], 0U) * saturated_0((*(&kernelContext_89)->others_0)[y_26 & int(1)][2U][i_36 - 1U].x + (*(&kernelContext_89)->others_0)[y_26 & int(1)][2U][_S1664].x - int(4) * _S1673));
        }
        else
        {
            sum_16 = sum_15;
        }
        *((&kernelContext_89)->samples_0+(_S1640 + uint(y_26 * paddedCols_6) + uint(_S1647) - 3U)) = sample_0[int(0)] + (sum_16 >> 5U);
        y_26 = y_26 + int(1);
    }
    return;
}

[[kernel]] void reduce(uint3 group_7 [[threadgroup_position_in_grid]], uint3 thread_7 [[thread_position_in_threadgroup]], uint device* status_8 [[buffer(13)]], uint device* jobs_8 [[buffer(12)]], wavelet_strip_0 device* strips_8 [[buffer(5)]], uint32_t device* payload_8 [[buffer(0)]], wavelet_tile_0 device* tiles_8 [[buffer(4)]], uint device* stripStates_8 [[buffer(15)]], uint device* levels_8 [[buffer(16)]], int device* lows_8 [[buffer(18)]], wavelet_tables_natural_0 device* tables_8 [[buffer(14)]], ushort device* words_8 [[buffer(3)]], ushort device* contexts_8 [[buffer(17)]], packed_int4 device* matrices_8 [[buffer(6)]], uchar device* maps_8 [[buffer(8)]], int device* samples_8 [[buffer(19)]], uint device* ownTaps_9 [[buffer(7)]], wavelet_ref_0 device* refs_9 [[buffer(9)]], ushort device* output_8 [[buffer(1)]], ushort device* reduced_10 [[buffer(20)]], packed_uint4 device* refWeights_9 [[buffer(10)]], packed_int4 device* samples4_8 [[buffer(22)]], uint device* holes_9 [[buffer(11)]], int device* sharedSamples_8 [[buffer(21)]])
{
    thread KernelContext_0 kernelContext_90;
    (&kernelContext_90)->status_0 = status_8;
    (&kernelContext_90)->jobs_0 = jobs_8;
    (&kernelContext_90)->strips_0 = strips_8;
    (&kernelContext_90)->payload_0 = payload_8;
    (&kernelContext_90)->tiles_0 = tiles_8;
    (&kernelContext_90)->stripStates_0 = stripStates_8;
    (&kernelContext_90)->levels_0 = levels_8;
    (&kernelContext_90)->lows_0 = lows_8;
    (&kernelContext_90)->tables_0 = tables_8;
    (&kernelContext_90)->words_0 = words_8;
    (&kernelContext_90)->contexts_0 = contexts_8;
    (&kernelContext_90)->matrices_0 = matrices_8;
    (&kernelContext_90)->maps_0 = maps_8;
    (&kernelContext_90)->samples_0 = samples_8;
    (&kernelContext_90)->ownTaps_1 = ownTaps_9;
    (&kernelContext_90)->refs_1 = refs_9;
    (&kernelContext_90)->output_0 = output_8;
    (&kernelContext_90)->reduced_2 = reduced_10;
    (&kernelContext_90)->refWeights_1 = refWeights_9;
    (&kernelContext_90)->samples4_0 = samples4_8;
    (&kernelContext_90)->holes_1 = holes_9;
    (&kernelContext_90)->sharedSamples_0 = sharedSamples_8;
    threadgroup array<uint, int(3)> ends_8;
    (&kernelContext_90)->ends_0 = &ends_8;
    threadgroup array<uint, int(22)> first_47;
    (&kernelContext_90)->first_0 = &first_47;
    threadgroup array<uint, int(32)> state_8;
    (&kernelContext_90)->state_0 = &state_8;
    threadgroup array<uint, int(176)> known_8;
    (&kernelContext_90)->known_0 = &known_8;
    threadgroup array<array<int, int(76)>, int(2)> row_low_8;
    (&kernelContext_90)->row_low_0 = &row_low_8;
    threadgroup array<array<int, int(72)>, int(2)> row_high_8;
    (&kernelContext_90)->row_high_0 = &row_high_8;
    threadgroup array<array<float, int(136)>, int(8)> smooth_8;
    (&kernelContext_90)->smooth_0 = &smooth_8;
    threadgroup array<array<int, int(136)>, int(2)> fresh_8;
    (&kernelContext_90)->fresh_0 = &fresh_8;
    threadgroup array<array<uint, int(136)>, int(2)> steep_8;
    (&kernelContext_90)->steep_0 = &steep_8;
    threadgroup array<array<int, int(134)>, int(8)> ring_8;
    (&kernelContext_90)->ring_0 = &ring_8;
    threadgroup array<array<array<int2, int(134)>, int(3)>, int(2)> others_8;
    (&kernelContext_90)->others_0 = &others_8;
    threadgroup array<uint, int(134)> slopes_8;
    (&kernelContext_90)->slopes_0 = &slopes_8;
    uint _S1675 = job_at_0(7U, group_7.x, &kernelContext_90);
    wavelet_ref_0 ref_0 = (&kernelContext_90)->refs_1[((&kernelContext_90)->tiles_0+tile_of_0(_S1675))->firstRef_0 + plane_of_0(_S1675)];
    uint first_48 = part_of_0(_S1675) * 4096U;
    uint _S1676 = min(first_48 + 4096U, uint(ref_0.reducedRows_0 * ref_0.reducedCols_0));
    int _S1677 = int(2) * ref_0.ratio_0;
    uint _S1678 = 2U * uint(ref_0.ratio_0 * ref_0.ratio_0 * ref_0.ratio_0 * ref_0.ratio_0);
    uint n_43 = first_48 + thread_7.x;
    for(;;)
    {
        if(n_43 < _S1676)
        {
        }
        else
        {
            break;
        }
        uint _S1679 = uint(ref_0.reducedCols_0);
        uint _S1680 = n_43 / _S1679;
        int centerRow_1 = ref_0.centerRow_0 + _S1677 * int(_S1680);
        uint _S1681 = n_43 % _S1679;
        int _S1682 = ref_0.centerCol_0 + _S1677 * int(_S1681);
        int y_27 = ((centerRow_1 - _S1677) >> 1U) + int(1);
        uint sum_17 = _S1678;
        for(;;)
        {
            int _S1683 = int(2) * y_27;
            if(_S1683 < (centerRow_1 + _S1677))
            {
            }
            else
            {
                break;
            }
            int _S1684 = mirror_2(y_27, ref_0.rows_2);
            uint _S1685 = ref_0.plane_1 + uint(max(_S1684 * ref_0.repeat_1 + ref_0.top_1, int(0)) * ref_0.stride_0);
            int x_41 = ((_S1682 - _S1677) >> 1U) + int(1);
            uint rowSum_0 = 0U;
            for(;;)
            {
                int _S1686 = int(2) * x_41;
                if(_S1686 < (_S1682 + _S1677))
                {
                }
                else
                {
                    break;
                }
                int _S1687 = mirror_2(x_41, ref_0.cols_2);
                uint rowSum_1 = rowSum_0 + uint(_S1677 - abs(_S1686 - _S1682)) * uint(*((&kernelContext_90)->output_0+(_S1685 + uint(max(_S1687 * ref_0.repeat_1 + ref_0.left_1, int(0))))));
                x_41 = x_41 + int(1);
                rowSum_0 = rowSum_1;
            }
            uint sum_18 = sum_17 + uint(_S1677 - abs(_S1683 - centerRow_1)) * rowSum_0;
            y_27 = y_27 + int(1);
            sum_17 = sum_18;
        }
        ushort device* _S1688 = (&kernelContext_90)->reduced_2+(ref_0.reduced_1 + n_43);
        uint _S1689 = sum_17 / (2U * _S1678);
        *_S1688 = ushort(_S1689);
        n_43 = n_43 + 256U;
    }
    return;
}

[[kernel]] void mix(uint3 group_8 [[threadgroup_position_in_grid]], uint3 thread_8 [[thread_position_in_threadgroup]], uint device* status_9 [[buffer(13)]], uint device* jobs_9 [[buffer(12)]], wavelet_strip_0 device* strips_9 [[buffer(5)]], uint32_t device* payload_9 [[buffer(0)]], wavelet_tile_0 device* tiles_9 [[buffer(4)]], uint device* stripStates_9 [[buffer(15)]], uint device* levels_9 [[buffer(16)]], int device* lows_9 [[buffer(18)]], wavelet_tables_natural_0 device* tables_9 [[buffer(14)]], ushort device* words_9 [[buffer(3)]], ushort device* contexts_9 [[buffer(17)]], packed_int4 device* matrices_9 [[buffer(6)]], uchar device* maps_9 [[buffer(8)]], int device* samples_9 [[buffer(19)]], uint device* ownTaps_10 [[buffer(7)]], wavelet_ref_0 device* refs_10 [[buffer(9)]], ushort device* output_9 [[buffer(1)]], ushort device* reduced_11 [[buffer(20)]], packed_uint4 device* refWeights_10 [[buffer(10)]], packed_int4 device* samples4_9 [[buffer(22)]], uint device* holes_10 [[buffer(11)]], int device* sharedSamples_9 [[buffer(21)]])
{
    thread KernelContext_0 kernelContext_91;
    (&kernelContext_91)->status_0 = status_9;
    (&kernelContext_91)->jobs_0 = jobs_9;
    (&kernelContext_91)->strips_0 = strips_9;
    (&kernelContext_91)->payload_0 = payload_9;
    (&kernelContext_91)->tiles_0 = tiles_9;
    (&kernelContext_91)->stripStates_0 = stripStates_9;
    (&kernelContext_91)->levels_0 = levels_9;
    (&kernelContext_91)->lows_0 = lows_9;
    (&kernelContext_91)->tables_0 = tables_9;
    (&kernelContext_91)->words_0 = words_9;
    (&kernelContext_91)->contexts_0 = contexts_9;
    (&kernelContext_91)->matrices_0 = matrices_9;
    (&kernelContext_91)->maps_0 = maps_9;
    (&kernelContext_91)->samples_0 = samples_9;
    (&kernelContext_91)->ownTaps_1 = ownTaps_10;
    (&kernelContext_91)->refs_1 = refs_10;
    (&kernelContext_91)->output_0 = output_9;
    (&kernelContext_91)->reduced_2 = reduced_11;
    (&kernelContext_91)->refWeights_1 = refWeights_10;
    (&kernelContext_91)->samples4_0 = samples4_9;
    (&kernelContext_91)->holes_1 = holes_10;
    (&kernelContext_91)->sharedSamples_0 = sharedSamples_9;
    threadgroup array<uint, int(3)> ends_9;
    (&kernelContext_91)->ends_0 = &ends_9;
    threadgroup array<uint, int(22)> first_49;
    (&kernelContext_91)->first_0 = &first_49;
    threadgroup array<uint, int(32)> state_9;
    (&kernelContext_91)->state_0 = &state_9;
    threadgroup array<uint, int(176)> known_9;
    (&kernelContext_91)->known_0 = &known_9;
    threadgroup array<array<int, int(76)>, int(2)> row_low_9;
    (&kernelContext_91)->row_low_0 = &row_low_9;
    threadgroup array<array<int, int(72)>, int(2)> row_high_9;
    (&kernelContext_91)->row_high_0 = &row_high_9;
    threadgroup array<array<float, int(136)>, int(8)> smooth_9;
    (&kernelContext_91)->smooth_0 = &smooth_9;
    threadgroup array<array<int, int(136)>, int(2)> fresh_9;
    (&kernelContext_91)->fresh_0 = &fresh_9;
    threadgroup array<array<uint, int(136)>, int(2)> steep_9;
    (&kernelContext_91)->steep_0 = &steep_9;
    threadgroup array<array<int, int(134)>, int(8)> ring_9;
    (&kernelContext_91)->ring_0 = &ring_9;
    threadgroup array<array<array<int2, int(134)>, int(3)>, int(2)> others_9;
    (&kernelContext_91)->others_0 = &others_9;
    threadgroup array<uint, int(134)> slopes_9;
    (&kernelContext_91)->slopes_0 = &slopes_9;
    uint _S1690 = job_at_0(8U, group_8.x, &kernelContext_91);
    uint tile_21 = tile_of_0(_S1690);
    uint first_50 = part_of_0(_S1690) * 4096U;
    if((((&kernelContext_91)->tiles_0+tile_21)->bands_0) == int(1))
    {
        mix_part_4(tile_21, first_50, thread_8.x, &kernelContext_91);
    }
    else
    {
        if((((&kernelContext_91)->tiles_0+tile_21)->bands_0) == int(2))
        {
            mix_part_3(tile_21, first_50, thread_8.x, &kernelContext_91);
        }
        else
        {
            if((((&kernelContext_91)->tiles_0+tile_21)->bands_0) <= int(4))
            {
                mix_part_2(tile_21, first_50, thread_8.x, &kernelContext_91);
            }
            else
            {
                if((((&kernelContext_91)->tiles_0+tile_21)->bands_0) <= int(6))
                {
                    mix_part_1(tile_21, first_50, thread_8.x, &kernelContext_91);
                }
                else
                {
                    mix_part_0(tile_21, first_50, thread_8.x, &kernelContext_91);
                }
            }
        }
    }
    return;
}

[[kernel]] void align_cols(uint3 group_9 [[threadgroup_position_in_grid]], uint3 thread_9 [[thread_position_in_threadgroup]], uint device* status_10 [[buffer(13)]], uint device* jobs_10 [[buffer(12)]], wavelet_strip_0 device* strips_10 [[buffer(5)]], uint32_t device* payload_10 [[buffer(0)]], wavelet_tile_0 device* tiles_10 [[buffer(4)]], uint device* stripStates_10 [[buffer(15)]], uint device* levels_10 [[buffer(16)]], int device* lows_10 [[buffer(18)]], wavelet_tables_natural_0 device* tables_10 [[buffer(14)]], ushort device* words_10 [[buffer(3)]], ushort device* contexts_10 [[buffer(17)]], packed_int4 device* matrices_10 [[buffer(6)]], uchar device* maps_10 [[buffer(8)]], int device* samples_10 [[buffer(19)]], uint device* ownTaps_11 [[buffer(7)]], wavelet_ref_0 device* refs_11 [[buffer(9)]], ushort device* output_10 [[buffer(1)]], ushort device* reduced_12 [[buffer(20)]], packed_uint4 device* refWeights_11 [[buffer(10)]], packed_int4 device* samples4_10 [[buffer(22)]], uint device* holes_11 [[buffer(11)]], int device* sharedSamples_10 [[buffer(21)]])
{
    thread KernelContext_0 kernelContext_92;
    (&kernelContext_92)->status_0 = status_10;
    (&kernelContext_92)->jobs_0 = jobs_10;
    (&kernelContext_92)->strips_0 = strips_10;
    (&kernelContext_92)->payload_0 = payload_10;
    (&kernelContext_92)->tiles_0 = tiles_10;
    (&kernelContext_92)->stripStates_0 = stripStates_10;
    (&kernelContext_92)->levels_0 = levels_10;
    (&kernelContext_92)->lows_0 = lows_10;
    (&kernelContext_92)->tables_0 = tables_10;
    (&kernelContext_92)->words_0 = words_10;
    (&kernelContext_92)->contexts_0 = contexts_10;
    (&kernelContext_92)->matrices_0 = matrices_10;
    (&kernelContext_92)->maps_0 = maps_10;
    (&kernelContext_92)->samples_0 = samples_10;
    (&kernelContext_92)->ownTaps_1 = ownTaps_11;
    (&kernelContext_92)->refs_1 = refs_11;
    (&kernelContext_92)->output_0 = output_10;
    (&kernelContext_92)->reduced_2 = reduced_12;
    (&kernelContext_92)->refWeights_1 = refWeights_11;
    (&kernelContext_92)->samples4_0 = samples4_10;
    (&kernelContext_92)->holes_1 = holes_11;
    (&kernelContext_92)->sharedSamples_0 = sharedSamples_10;
    threadgroup array<uint, int(3)> ends_10;
    (&kernelContext_92)->ends_0 = &ends_10;
    threadgroup array<uint, int(22)> first_51;
    (&kernelContext_92)->first_0 = &first_51;
    threadgroup array<uint, int(32)> state_10;
    (&kernelContext_92)->state_0 = &state_10;
    threadgroup array<uint, int(176)> known_10;
    (&kernelContext_92)->known_0 = &known_10;
    threadgroup array<array<int, int(76)>, int(2)> row_low_10;
    (&kernelContext_92)->row_low_0 = &row_low_10;
    threadgroup array<array<int, int(72)>, int(2)> row_high_10;
    (&kernelContext_92)->row_high_0 = &row_high_10;
    threadgroup array<array<float, int(136)>, int(8)> smooth_10;
    (&kernelContext_92)->smooth_0 = &smooth_10;
    threadgroup array<array<int, int(136)>, int(2)> fresh_10;
    (&kernelContext_92)->fresh_0 = &fresh_10;
    threadgroup array<array<uint, int(136)>, int(2)> steep_10;
    (&kernelContext_92)->steep_0 = &steep_10;
    threadgroup array<array<int, int(134)>, int(8)> ring_10;
    (&kernelContext_92)->ring_0 = &ring_10;
    threadgroup array<array<array<int2, int(134)>, int(3)>, int(2)> others_10;
    (&kernelContext_92)->others_0 = &others_10;
    threadgroup array<uint, int(134)> slopes_10;
    (&kernelContext_92)->slopes_0 = &slopes_10;
    uint _S1691 = job_at_0(9U, group_9.x, &kernelContext_92);
    uint tile_22 = tile_of_0(_S1691);
    uint band_1 = plane_of_0(_S1691);
    int column_5 = int(part_of_0(_S1691)) * int(128) + int(thread_9.x);
    int paddedCols_7 = ((&kernelContext_92)->tiles_0+tile_22)->paddedCols_0;
    if(column_5 >= (((&kernelContext_92)->tiles_0+tile_22)->paddedCols_0))
    {
        return;
    }
    uint first_52 = ((&kernelContext_92)->tiles_0+tile_22)->depthStart_0[int(0)] + band_1 * uint(((&kernelContext_92)->tiles_0+tile_22)->paddedRows_0) * uint(paddedCols_7) + uint(column_5);
    uint _S1692 = 2U * band_1;
    int shift_14 = ((&kernelContext_92)->tiles_0+tile_22)->shift_0[_S1692];
    int left_22 = ((&kernelContext_92)->tiles_0+tile_22)->passes_0[_S1692];
    if((((&kernelContext_92)->tiles_0+tile_22)->passes_0[_S1692]) == int(1))
    {
        shift_column_1(tile_22, first_52, paddedCols_7, column_5, shift_14, int(1), &kernelContext_92);
    }
    else
    {
        int left_23 = left_22;
        for(;;)
        {
            if(left_23 > int(0))
            {
            }
            else
            {
                break;
            }
            shift_column_0(tile_22, first_52, paddedCols_7, column_5, shift_14, min(left_23, int(4)), &kernelContext_92);
            left_23 = left_23 - int(4);
        }
    }
    return;
}

[[kernel]] void align_rows(uint3 group_10 [[threadgroup_position_in_grid]], uint3 thread_10 [[thread_position_in_threadgroup]], uint device* status_11 [[buffer(13)]], uint device* jobs_11 [[buffer(12)]], wavelet_strip_0 device* strips_11 [[buffer(5)]], uint32_t device* payload_11 [[buffer(0)]], wavelet_tile_0 device* tiles_11 [[buffer(4)]], uint device* stripStates_11 [[buffer(15)]], uint device* levels_11 [[buffer(16)]], int device* lows_11 [[buffer(18)]], wavelet_tables_natural_0 device* tables_11 [[buffer(14)]], ushort device* words_11 [[buffer(3)]], ushort device* contexts_11 [[buffer(17)]], packed_int4 device* matrices_11 [[buffer(6)]], uchar device* maps_11 [[buffer(8)]], int device* samples_11 [[buffer(19)]], uint device* ownTaps_12 [[buffer(7)]], wavelet_ref_0 device* refs_12 [[buffer(9)]], ushort device* output_11 [[buffer(1)]], ushort device* reduced_13 [[buffer(20)]], packed_uint4 device* refWeights_12 [[buffer(10)]], packed_int4 device* samples4_11 [[buffer(22)]], uint device* holes_12 [[buffer(11)]], int device* sharedSamples_11 [[buffer(21)]])
{
    thread KernelContext_0 kernelContext_93;
    (&kernelContext_93)->status_0 = status_11;
    (&kernelContext_93)->jobs_0 = jobs_11;
    (&kernelContext_93)->strips_0 = strips_11;
    (&kernelContext_93)->payload_0 = payload_11;
    (&kernelContext_93)->tiles_0 = tiles_11;
    (&kernelContext_93)->stripStates_0 = stripStates_11;
    (&kernelContext_93)->levels_0 = levels_11;
    (&kernelContext_93)->lows_0 = lows_11;
    (&kernelContext_93)->tables_0 = tables_11;
    (&kernelContext_93)->words_0 = words_11;
    (&kernelContext_93)->contexts_0 = contexts_11;
    (&kernelContext_93)->matrices_0 = matrices_11;
    (&kernelContext_93)->maps_0 = maps_11;
    (&kernelContext_93)->samples_0 = samples_11;
    (&kernelContext_93)->ownTaps_1 = ownTaps_12;
    (&kernelContext_93)->refs_1 = refs_12;
    (&kernelContext_93)->output_0 = output_11;
    (&kernelContext_93)->reduced_2 = reduced_13;
    (&kernelContext_93)->refWeights_1 = refWeights_12;
    (&kernelContext_93)->samples4_0 = samples4_11;
    (&kernelContext_93)->holes_1 = holes_12;
    (&kernelContext_93)->sharedSamples_0 = sharedSamples_11;
    threadgroup array<uint, int(3)> ends_11;
    (&kernelContext_93)->ends_0 = &ends_11;
    threadgroup array<uint, int(22)> first_53;
    (&kernelContext_93)->first_0 = &first_53;
    threadgroup array<uint, int(32)> state_11;
    (&kernelContext_93)->state_0 = &state_11;
    threadgroup array<uint, int(176)> known_11;
    (&kernelContext_93)->known_0 = &known_11;
    threadgroup array<array<int, int(76)>, int(2)> row_low_11;
    (&kernelContext_93)->row_low_0 = &row_low_11;
    threadgroup array<array<int, int(72)>, int(2)> row_high_11;
    (&kernelContext_93)->row_high_0 = &row_high_11;
    threadgroup array<array<float, int(136)>, int(8)> smooth_11;
    (&kernelContext_93)->smooth_0 = &smooth_11;
    threadgroup array<array<int, int(136)>, int(2)> fresh_11;
    (&kernelContext_93)->fresh_0 = &fresh_11;
    threadgroup array<array<uint, int(136)>, int(2)> steep_11;
    (&kernelContext_93)->steep_0 = &steep_11;
    threadgroup array<array<int, int(134)>, int(8)> ring_11;
    (&kernelContext_93)->ring_0 = &ring_11;
    threadgroup array<array<array<int2, int(134)>, int(3)>, int(2)> others_11;
    (&kernelContext_93)->others_0 = &others_11;
    threadgroup array<uint, int(134)> slopes_11;
    (&kernelContext_93)->slopes_0 = &slopes_11;
    uint _S1693 = job_at_0(10U, group_10.x, &kernelContext_93);
    uint tile_23 = tile_of_0(_S1693);
    uint band_2 = plane_of_0(_S1693);
    int row_13 = int(part_of_0(_S1693)) * int(64) + int(thread_10.x);
    uint first_54 = ((&kernelContext_93)->tiles_0+tile_23)->depthStart_0[int(0)] + (band_2 * uint(((&kernelContext_93)->tiles_0+tile_23)->paddedRows_0) + uint(row_13)) * uint(((&kernelContext_93)->tiles_0+tile_23)->paddedCols_0);
    uint _S1694 = 2U * band_2 + 1U;
    int shift_15 = ((&kernelContext_93)->tiles_0+tile_23)->shift_0[_S1694];
    int left_24 = ((&kernelContext_93)->tiles_0+tile_23)->passes_0[_S1694];
    if((((&kernelContext_93)->tiles_0+tile_23)->passes_0[_S1694]) == int(1))
    {
        shift_row_1(tile_23, first_54, row_13, shift_15, int(1), &kernelContext_93);
    }
    else
    {
        int left_25 = left_24;
        for(;;)
        {
            if(left_25 > int(0))
            {
            }
            else
            {
                break;
            }
            shift_row_0(tile_23, first_54, row_13, shift_15, min(left_25, int(4)), &kernelContext_93);
            left_25 = left_25 - int(4);
        }
    }
    return;
}

bool only_holes_0(uint job_3)
{
    return (job_3 >> 31U) != 0U;
}

[[kernel]] void store(uint3 group_11 [[threadgroup_position_in_grid]], uint3 thread_11 [[thread_position_in_threadgroup]], uint device* status_12 [[buffer(13)]], uint device* jobs_12 [[buffer(12)]], wavelet_strip_0 device* strips_12 [[buffer(5)]], uint32_t device* payload_12 [[buffer(0)]], wavelet_tile_0 device* tiles_12 [[buffer(4)]], uint device* stripStates_12 [[buffer(15)]], uint device* levels_12 [[buffer(16)]], int device* lows_12 [[buffer(18)]], wavelet_tables_natural_0 device* tables_12 [[buffer(14)]], ushort device* words_12 [[buffer(3)]], ushort device* contexts_12 [[buffer(17)]], packed_int4 device* matrices_12 [[buffer(6)]], uchar device* maps_12 [[buffer(8)]], int device* samples_12 [[buffer(19)]], uint device* ownTaps_13 [[buffer(7)]], wavelet_ref_0 device* refs_13 [[buffer(9)]], ushort device* output_12 [[buffer(1)]], ushort device* reduced_14 [[buffer(20)]], packed_uint4 device* refWeights_13 [[buffer(10)]], packed_int4 device* samples4_12 [[buffer(22)]], uint device* holes_13 [[buffer(11)]], int device* sharedSamples_12 [[buffer(21)]])
{
    thread KernelContext_0 kernelContext_94;
    (&kernelContext_94)->status_0 = status_12;
    (&kernelContext_94)->jobs_0 = jobs_12;
    (&kernelContext_94)->strips_0 = strips_12;
    (&kernelContext_94)->payload_0 = payload_12;
    (&kernelContext_94)->tiles_0 = tiles_12;
    (&kernelContext_94)->stripStates_0 = stripStates_12;
    (&kernelContext_94)->levels_0 = levels_12;
    (&kernelContext_94)->lows_0 = lows_12;
    (&kernelContext_94)->tables_0 = tables_12;
    (&kernelContext_94)->words_0 = words_12;
    (&kernelContext_94)->contexts_0 = contexts_12;
    (&kernelContext_94)->matrices_0 = matrices_12;
    (&kernelContext_94)->maps_0 = maps_12;
    (&kernelContext_94)->samples_0 = samples_12;
    (&kernelContext_94)->ownTaps_1 = ownTaps_13;
    (&kernelContext_94)->refs_1 = refs_13;
    (&kernelContext_94)->output_0 = output_12;
    (&kernelContext_94)->reduced_2 = reduced_14;
    (&kernelContext_94)->refWeights_1 = refWeights_13;
    (&kernelContext_94)->samples4_0 = samples4_12;
    (&kernelContext_94)->holes_1 = holes_13;
    (&kernelContext_94)->sharedSamples_0 = sharedSamples_12;
    threadgroup array<uint, int(3)> ends_12;
    (&kernelContext_94)->ends_0 = &ends_12;
    threadgroup array<uint, int(22)> first_55;
    (&kernelContext_94)->first_0 = &first_55;
    threadgroup array<uint, int(32)> state_12;
    (&kernelContext_94)->state_0 = &state_12;
    threadgroup array<uint, int(176)> known_12;
    (&kernelContext_94)->known_0 = &known_12;
    threadgroup array<array<int, int(76)>, int(2)> row_low_12;
    (&kernelContext_94)->row_low_0 = &row_low_12;
    threadgroup array<array<int, int(72)>, int(2)> row_high_12;
    (&kernelContext_94)->row_high_0 = &row_high_12;
    threadgroup array<array<float, int(136)>, int(8)> smooth_12;
    (&kernelContext_94)->smooth_0 = &smooth_12;
    threadgroup array<array<int, int(136)>, int(2)> fresh_12;
    (&kernelContext_94)->fresh_0 = &fresh_12;
    threadgroup array<array<uint, int(136)>, int(2)> steep_12;
    (&kernelContext_94)->steep_0 = &steep_12;
    threadgroup array<array<int, int(134)>, int(8)> ring_12;
    (&kernelContext_94)->ring_0 = &ring_12;
    threadgroup array<array<array<int2, int(134)>, int(3)>, int(2)> others_12;
    (&kernelContext_94)->others_0 = &others_12;
    threadgroup array<uint, int(134)> slopes_12;
    (&kernelContext_94)->slopes_0 = &slopes_12;
    uint _S1695 = job_at_0(11U, group_11.x, &kernelContext_94);
    uint tile_24 = tile_of_0(_S1695);
    uint band_3 = plane_of_0(_S1695);
    uint first_56 = part_of_0(_S1695) * 4096U;
    uint cols_20 = uint(((&kernelContext_94)->tiles_0+tile_24)->cols_1);
    uint _S1696 = uint(((&kernelContext_94)->tiles_0+tile_24)->rows_1) * cols_20;
    uint _S1697 = ((&kernelContext_94)->tiles_0+tile_24)->kind_0;
    uint paddedCols_8 = uint(((&kernelContext_94)->tiles_0+tile_24)->paddedCols_0);
    uint _S1698 = ((&kernelContext_94)->tiles_0+tile_24)->depthStart_0[int(0)] + band_3 * uint(((&kernelContext_94)->tiles_0+tile_24)->paddedRows_0) * paddedCols_8;
    uint n_44 = first_56 + thread_11.x;
    for(;;)
    {
        if(n_44 < (min(first_56 + 4096U, _S1696)))
        {
        }
        else
        {
            break;
        }
        uint y_28 = n_44 / cols_20;
        uint x_42 = n_44 % cols_20;
        uint v_48;
        if(only_holes_0(_S1695))
        {
            uint at_31 = band_3 * _S1696 + n_44;
            if((((&kernelContext_94)->holes_1[((&kernelContext_94)->tiles_0+tile_24)->holes_0 + at_31 / 32U] >> (at_31 & 31U)) & 1U) == 0U)
            {
                n_44 = n_44 + 256U;
                continue;
            }
            v_48 = 0U;
        }
        else
        {
            if(_S1697 == 0U)
            {
                v_48 = to_pixel_0(*((&kernelContext_94)->samples_0+(_S1698 + y_28 * paddedCols_8 + x_42)), ((&kernelContext_94)->tiles_0+tile_24)->pixelShift_0, ((&kernelContext_94)->tiles_0+tile_24)->minPixel_0, ((&kernelContext_94)->tiles_0+tile_24)->maxPixel_0);
            }
            else
            {
                if(_S1697 == 1U)
                {
                    v_48 = uint((&kernelContext_94)->words_0[((&kernelContext_94)->tiles_0+tile_24)->stored_0 + band_3 * _S1696 + n_44]);
                }
                else
                {
                    v_48 = 0U;
                }
            }
        }
        store_pixel_0(tile_24, band_3, int(y_28), int(x_42), v_48, &kernelContext_94);
        n_44 = n_44 + 256U;
    }
    return;
}

