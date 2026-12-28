// Vulkan and WebGPU split large X dispatches. Add each part's starting group
// from a push constant or uniform so kernels keep their global group index.

#if defined(VK_GROUP_BASE) || defined(GEOZL_WGSL)
struct GroupBase {
  uint x;
};
#ifdef GEOZL_WGSL
[[vk::binding(0, 1)]] ConstantBuffer<GroupBase> groupBase;
#else
[[vk::push_constant]] ConstantBuffer<GroupBase> groupBase;
#endif
#define GROUP_X(group) ((group).x + groupBase.x)
#else
#define GROUP_X(group) ((group).x)
#endif
