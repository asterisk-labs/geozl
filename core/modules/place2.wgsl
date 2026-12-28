// place 0r 1r 2w
diagnostic(off, subgroup_uniformity);
struct GroupBase_std140_0
{
    @align(16) x_0 : u32,
};

@binding(0) @group(1) var<uniform> groupBase_0 : GroupBase_std140_0;
struct place_copy_std430_0
{
    @align(4) source_0 : u32,
    @align(4) sourceRow_0 : u32,
    @align(4) sourceStep_0 : u32,
    @align(4) destination_0 : u32,
    @align(4) destinationRow_0 : u32,
    @align(4) destinationStep_0 : u32,
    @align(4) width_0 : u32,
    @align(4) rows_0 : u32,
};

@binding(1) @group(0) var<storage, read> copies_0 : array<place_copy_std430_0>;

@binding(0) @group(0) var<storage, read> source_word_0 : array<u32>;

@binding(2) @group(0) var<storage, read_write> target_word_0 : array<atomic<u32>>;

fn narrow_mask_0() -> u32
{
    return u32(65535);
}

fn Narrow_operatorx5Bx5D_get_0( _S1 : u32) -> u32
{
    var a_0 : u32 = _S1 * u32(2);
    return (((source_word_0[(a_0 >> (u32(2)))] >> ((((a_0 & (u32(3)))) * u32(8))))) & ((narrow_mask_0())));
}

@compute
@workgroup_size(128, 1, 1)
fn place(@builtin(workgroup_id) group_0 : vec3<u32>, @builtin(local_invocation_id) thread_0 : vec3<u32>)
{
    var c_0 : place_copy_std430_0 = copies_0[group_0.x + groupBase_0.x_0];
    var _S2 : u32 = group_0.y * u32(4);
    var _S3 : u32 = min(c_0.rows_0, _S2 + u32(4));
    var r_0 : u32 = _S2;
    loop
    {
        if(r_0 < _S3)
        {
        }
        else
        {
            break;
        }
        var _S4 : u32 = c_0.source_0 + r_0 * c_0.sourceRow_0;
        var _S5 : u32 = c_0.destination_0 + r_0 * c_0.destinationRow_0;
        var x_1 : u32 = thread_0.x;
        loop
        {
            if(x_1 < (c_0.width_0))
            {
            }
            else
            {
                break;
            }
            var _S6 : u32 = Narrow_operatorx5Bx5D_get_0(_S4 + x_1 * c_0.sourceStep_0);
            var a_1 : u32 = (_S5 + x_1 * c_0.destinationStep_0) * u32(2);
            var shift_0 : u32 = ((a_1 & (u32(3)))) * u32(8);
            var mask_0 : u32 = narrow_mask_0();
            var _S7 : u32 = (a_1 >> (u32(2)));
            var _S8 : u32 = atomicAnd(&(target_word_0[_S7]), ~((mask_0 << (shift_0))));
            var _S9 : u32 = atomicOr(&(target_word_0[_S7]), (((_S6 & (mask_0))) << (shift_0)));
            x_1 = x_1 + u32(128);
        }
        r_0 = r_0 + u32(1);
    }
    return;
}

