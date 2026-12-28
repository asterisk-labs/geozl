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

@binding(2) @group(0) var<storage, read_write> target_0 : array<vec4<u32>>;

@binding(0) @group(0) var<storage, read> source_1 : array<vec4<u32>>;

@compute
@workgroup_size(128, 1, 1)
fn place(@builtin(workgroup_id) group_0 : vec3<u32>, @builtin(local_invocation_id) thread_0 : vec3<u32>)
{
    var c_0 : place_copy_std430_0 = copies_0[group_0.x + groupBase_0.x_0];
    var _S1 : u32 = group_0.y * u32(4);
    var _S2 : u32 = min(c_0.rows_0, _S1 + u32(4));
    var r_0 : u32 = _S1;
    loop
    {
        if(r_0 < _S2)
        {
        }
        else
        {
            break;
        }
        var _S3 : u32 = c_0.source_0 + r_0 * c_0.sourceRow_0;
        var _S4 : u32 = c_0.destination_0 + r_0 * c_0.destinationRow_0;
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
            target_0[_S4 + x_1 * c_0.destinationStep_0] = source_1[_S3 + x_1 * c_0.sourceStep_0];
            x_1 = x_1 + u32(128);
        }
        r_0 = r_0 + u32(1);
    }
    return;
}

