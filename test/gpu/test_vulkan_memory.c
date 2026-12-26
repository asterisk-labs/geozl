// Checks which memory type each buffer gets, with the lists of real drivers.
// Level Zero imports a dma_buf as uncompressed.

#include "runtime/runtime_vulkan.c"

// L is device local, H is host visible and coherent, and C is host cached. U
// has AMD's device coherent and uncached flags.
enum {
  L = VK_MEMORY_PROPERTY_DEVICE_LOCAL_BIT,
  H = VK_MEMORY_PROPERTY_HOST_VISIBLE_BIT |
      VK_MEMORY_PROPERTY_HOST_COHERENT_BIT,
  C = VK_MEMORY_PROPERTY_HOST_CACHED_BIT,
  U = VK_MEMORY_PROPERTY_DEVICE_COHERENT_BIT_AMD |
      VK_MEMORY_PROPERTY_DEVICE_UNCACHED_BIT_AMD,
  TYPES = 6,
};

// bits marks the types a storage buffer may use. Type 0 of Xe2 is compressed.
static const struct {
  const char *name;
  int unified;
  uint32_t bits;
  int device, export, staging;
  VkFlags types[TYPES];
} drivers[] = {
    {"Intel Xe2", 0, 0xf, 0, 1, 2, {L, L, H | C, L | H}},
    {"Intel Xe2, integrated", 1, 0x7, 0, 1, 2, {L, L | H, L | H | C}},
    {"Intel Xe, integrated", 1, 0x3, 0, 1, 1, {L, L | H | C}},
    {"Intel Arc A", 0, 0x7, 0, 0, 1, {L, H | C, L | H}},
    {"Radeon", 0, 0x3d, 0, 0, 4, {L, L, H, L | H, H | C, L | U}},
    {"no local memory", 0, 0x1, 0, -1, 0, {H}},
};

int main(void) {
  static VulkanDevice device = {.memory.memoryTypeCount = TYPES};
  int failures = 0;
  for (size_t d = 0; d < sizeof(drivers) / sizeof(drivers[0]); ++d) {
    const uint32_t bits = drivers[d].bits;
    device.unified = drivers[d].unified;
    for (size_t i = 0; i < TYPES; ++i)
      device.memory.memoryTypes[i].propertyFlags = drivers[d].types[i];
    const int plain = pick_memory(&device, bits, MEMORY_DEVICE);
    const int export = pick_memory(&device, bits, MEMORY_EXPORT);
    const int staging = pick_memory(&device, bits, MEMORY_HOST);
    if (plain != drivers[d].device || export != drivers[d].export ||
        staging != drivers[d].staging) {
      fprintf(stderr,
              "test_vulkan_memory: %s, device %d, export %d, staging %d\n",
              drivers[d].name, plain, export, staging);
      ++failures;
    }
  }
  if (failures != 0)
    return 1;
  puts("test_vulkan_memory: ok");
  return 0;
}
