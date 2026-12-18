// The X index of a work group. Vulkan devices may allow as few as 65535 groups
// in X, so the SPIR-V build runs larger dispatches as several, each passing
// its first group in a push constant. Other targets launch whole grids.

#ifdef VK_GROUP_BASE
struct GroupBase {
  uint x;
};
[[vk::push_constant]] ConstantBuffer<GroupBase> groupBase;
#define GROUP_X(group) ((group).x + groupBase.x)
#else
#define GROUP_X(group) ((group).x)
#endif
