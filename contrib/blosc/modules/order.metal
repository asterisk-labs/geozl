#include <metal_stdlib>
#include <metal_math>
#include <metal_texture>
using namespace metal;
uint turn_0(uint rows_0)
{
    uint t_0 = (rows_0 ^ (rows_0 >> 7U)) & 11141290U;
    uint _S1 = rows_0 ^ (t_0 ^ (t_0 << 7U));
    uint t_1 = (_S1 ^ (_S1 >> 14U)) & 52428U;
    return (_S1 ^ t_1) ^ (t_1 << 14U);
}

struct Job_0
{
    uint source_0;
    uint destination_0;
    uint elements_0;
    uint elementBytes_0;
    uint first_0;
    uint count_0;
    uint bits_0;
    uint reserved_0;
};

struct KernelContext_0
{
    Job_0 device* jobs_0;
    uchar device* from_0;
    uchar device* to_0;
};

void place_0(const Job_0 thread* job_0, uint lane_0, KernelContext_0 thread* kernelContext_0)
{
    uint index_0;
    uint _S2 = job_0->first_0 + job_0->count_0;
    uint _S3 = job_0->elements_0;
    uint _S4 = job_0->elements_0 / 8U;
    uint at_0 = job_0->first_0 + lane_0 * 8U;
    for(;;)
    {
        if(at_0 < _S2)
        {
        }
        else
        {
            break;
        }
        uint b_0 = 0U;
        for(;;)
        {
            uint _S5 = job_0->elementBytes_0;
            if(b_0 < (job_0->elementBytes_0))
            {
            }
            else
            {
                break;
            }
            uint _S6 = job_0->source_0 + b_0 * _S3;
            uint i_0 = 0U;
            uint low_0 = 0U;
            uint high_0 = 0U;
            for(;;)
            {
                if(i_0 < 8U)
                {
                }
                else
                {
                    break;
                }
                if((job_0->bits_0) != 0U)
                {
                    index_0 = at_0 / 8U + i_0 * _S4;
                }
                else
                {
                    index_0 = min(at_0 + i_0, _S2 - 1U);
                }
                uint value_0 = uint(kernelContext_0->from_0[_S6 + index_0]) << (i_0 % 4U * 8U);
                if(i_0 < 4U)
                {
                    low_0 = low_0 | value_0;
                }
                else
                {
                    high_0 = high_0 | value_0;
                }
                i_0 = i_0 + 1U;
            }
            uint high_1;
            if((job_0->bits_0) != 0U)
            {
                uint low_1 = turn_0(low_0);
                uint high_2 = turn_0(high_0);
                uint t_2 = (low_1 ^ (high_2 << 4U)) & 4042322160U;
                uint high_3 = high_2 ^ (t_2 >> 4U);
                index_0 = low_1 ^ t_2;
                high_1 = high_3;
            }
            else
            {
                index_0 = low_0;
                high_1 = high_0;
            }
            uint _S7 = job_0->destination_0 + at_0 * _S5 + b_0;
            uint i_1 = 0U;
            for(;;)
            {
                bool _S8;
                if(i_1 < 8U)
                {
                    _S8 = (at_0 + i_1) < _S2;
                }
                else
                {
                    _S8 = false;
                }
                if(_S8)
                {
                }
                else
                {
                    break;
                }
                uchar device* _S9 = kernelContext_0->to_0+(_S7 + i_1 * _S5);
                uint _S10;
                if(i_1 < 4U)
                {
                    _S10 = index_0;
                }
                else
                {
                    _S10 = high_1;
                }
                *_S9 = uchar(_S10 >> (i_1 % 4U * 8U));
                i_1 = i_1 + 1U;
            }
            b_0 = b_0 + 1U;
        }
        at_0 = at_0 + 256U;
    }
    return;
}

[[kernel]] void copy_bytes(uint3 sv_groupthreadid_0 [[thread_position_in_threadgroup]], uint3 group_0 [[threadgroup_position_in_grid]], Job_0 device* jobs_1 [[buffer(1)]], uchar device* from_1 [[buffer(0)]], uchar device* to_1 [[buffer(2)]])
{
    thread KernelContext_0 kernelContext_1;
    (&kernelContext_1)->jobs_0 = jobs_1;
    (&kernelContext_1)->from_0 = from_1;
    (&kernelContext_1)->to_0 = to_1;
    uint sv_groupindex_0 = (sv_groupthreadid_0[int(2)] + sv_groupthreadid_0[int(1)]) * 32U + sv_groupthreadid_0[int(0)];
    thread Job_0 job_1 = jobs_1[int(0)];
    uint _S11 = group_0.x * 16384U;
    (&job_1)->first_0 = _S11;
    if(_S11 >= ((&job_1)->elements_0))
    {
        return;
    }
    (&job_1)->count_0 = min(16384U, (&job_1)->elements_0 - (&job_1)->first_0);
    thread Job_0 _S12 = job_1;
    place_0(&_S12, sv_groupindex_0, &kernelContext_1);
    return;
}

[[kernel]] void order_blocks(uint3 sv_groupthreadid_1 [[thread_position_in_threadgroup]], uint3 group_1 [[threadgroup_position_in_grid]], Job_0 device* jobs_2 [[buffer(1)]], uchar device* from_2 [[buffer(0)]], uchar device* to_2 [[buffer(2)]])
{
    thread KernelContext_0 kernelContext_2;
    (&kernelContext_2)->jobs_0 = jobs_2;
    (&kernelContext_2)->from_0 = from_2;
    (&kernelContext_2)->to_0 = to_2;
    uint sv_groupindex_1 = (sv_groupthreadid_1[int(2)] + sv_groupthreadid_1[int(1)]) * 32U + sv_groupthreadid_1[int(0)];
    thread Job_0 _S13 = jobs_2[group_1.x];
    place_0(&_S13, sv_groupindex_1, &kernelContext_2);
    return;
}

