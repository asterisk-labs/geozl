// Vulkan splits dispatches at the device's X group limit. Each part adds its
// starting group from a push constant. Other targets use the group index.

#ifdef VK_GROUP_BASE
struct GroupBase {
  uint x;
};
[[vk::push_constant]] ConstantBuffer<GroupBase> groupBase;
#define GROUP_X(group) ((group).x + groupBase.x)
#else
#define GROUP_X(group) ((group).x)
#endif
