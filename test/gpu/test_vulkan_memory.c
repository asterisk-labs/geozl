// Checks which memory type each buffer gets, with the lists of real drivers,
// what an exported target asks a driver for and how a GPU of another API is
// found. Level Zero imports a dma_buf as uncompressed, while an NT handle
// describes its memory.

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
  int device, export, nt, staging;
  VkFlags types[TYPES];
} drivers[] = {
    {"Intel Xe2", 0, 0xf, 0, 1, 0, 2, {L, L, H | C, L | H}},
    {"Intel Xe2, integrated", 1, 0x7, 0, 1, 0, 2, {L, L | H, L | H | C}},
    {"Intel Xe, integrated", 1, 0x3, 0, 1, 0, 1, {L, L | H | C}},
    {"Intel Arc A", 0, 0x7, 0, 0, 0, 1, {L, H | C, L | H}},
    {"Radeon", 0, 0x3d, 0, 0, 0, 4, {L, L, H, L | H, H | C, L | U}},
    {"no local memory", 0, 0x1, 0, -1, -1, 0, {H}},
};

// A driver that records what the runtime asks for. Its buffer needs more bytes
// than the target and its last memory type is only local.
enum { ASKED = 5000, NEEDED = 8192, HANDLE_NUMBER = 77 };

static struct {
  VkResult result;
  int buffers, memories, wrong;
} driver;

static VkResult fake_create_buffer(VkDevice device,
                                   const VkBufferCreateInfo *info,
                                   const void *callbacks, VkBuffer *buffer) {
  (void)device;
  (void)callbacks;
  const VkExternalMemoryBufferCreateInfo *external = info->pNext;
  driver.wrong |=
      info->size != ASKED || info->usage != VULKAN_BUFFER_USAGE ||
      external->sType != VK_STRUCTURE_TYPE_EXTERNAL_MEMORY_BUFFER_CREATE_INFO ||
      external->handleTypes != EXPORT_TYPE;
  ++driver.buffers;
  *buffer = (VkBuffer)&driver.buffers;
  return VK_SUCCESS;
}

static void fake_requirements(VkDevice device, VkBuffer buffer,
                              VkMemoryRequirements *requirements) {
  (void)device;
  (void)buffer;
  *requirements = (VkMemoryRequirements){NEEDED, 256, 0x3};
}

static VkResult fake_allocate(VkDevice device, const VkMemoryAllocateInfo *info,
                              const void *callbacks, VkDeviceMemory *memory) {
  (void)device;
  (void)callbacks;
  const VkExportMemoryAllocateInfo *export = info->pNext;
  const VkMemoryDedicatedAllocateInfo *dedicated = export->pNext;
  driver.wrong |=
      info->allocationSize != NEEDED || info->memoryTypeIndex != 1 ||
      export->sType != VK_STRUCTURE_TYPE_EXPORT_MEMORY_ALLOCATE_INFO ||
      export->handleTypes != EXPORT_TYPE ||
      dedicated->sType != VK_STRUCTURE_TYPE_MEMORY_DEDICATED_ALLOCATE_INFO ||
      dedicated->buffer != (VkBuffer)&driver.buffers;
  ++driver.memories;
  *memory = (VkDeviceMemory)&driver.memories;
  return VK_SUCCESS;
}

static VkResult fake_bind(VkDevice device, VkBuffer buffer,
                          VkDeviceMemory memory, VkDeviceSize offset) {
  (void)device;
  driver.wrong |= buffer != (VkBuffer)&driver.buffers ||
                  memory != (VkDeviceMemory)&driver.memories || offset != 0;
  return VK_SUCCESS;
}

static VkResult fake_export(VkDevice device, const ExportInfo *info,
                            ExportHandle *handle) {
  (void)device;
  driver.wrong |= info->sType != EXPORT_INFO ||
                  info->memory != (VkDeviceMemory)&driver.memories ||
                  info->handleType != EXPORT_TYPE;
  *handle = (ExportHandle)HANDLE_NUMBER;
  return driver.result;
}

static void fake_destroy_buffer(VkDevice device, VkBuffer buffer,
                                const void *callbacks) {
  (void)device;
  (void)buffer;
  (void)callbacks;
  --driver.buffers;
}

static void fake_free(VkDevice device, VkDeviceMemory memory,
                      const void *callbacks) {
  (void)device;
  (void)memory;
  (void)callbacks;
  --driver.memories;
}

static int check_export(void) {
  static VulkanDevice device = {
      .refs = 1,
      .lock = PTHREAD_MUTEX_INITIALIZER,
      .copyFamily = UINT32_MAX,
      .uuid = "sixteen letters",
      .luid = "seven l",
      .exportMemory = fake_export,
      .memory = {.memoryTypeCount = 2, .memoryTypes = {{H, 0}, {L, 0}}},
      .vk = {.vkCreateBuffer = fake_create_buffer,
             .vkGetBufferMemoryRequirements = fake_requirements,
             .vkAllocateMemory = fake_allocate,
             .vkBindBufferMemory = fake_bind,
             .vkDestroyBuffer = fake_destroy_buffer,
             .vkFreeMemory = fake_free}};
  VulkanProgram program = {.base.ops = &geozl_gpu_vulkan_ops,
                           .device = &device};
  char error[128] = "";
  GeozlGpuExport out = {.handle = -1};
  GeozlGpuMemory *memory = geozl_gpu_memory_create_export(
      &program.base, ASKED, &out, error, sizeof(error));
  const int good = memory != NULL && out.handle == HANDLE_NUMBER &&
                   out.bytes == NEEDED && device.refs == 2 &&
                   memcmp(out.uuid, device.uuid, sizeof(out.uuid)) == 0 &&
                   memcmp(out.luid, device.luid, sizeof(out.luid)) == 0;
  geozl_gpu_memory_destroy(memory);

  driver.result = VK_ERROR_TOO_MANY_OBJECTS;
  out = (GeozlGpuExport){.handle = -1};
  memory = geozl_gpu_memory_create_export(&program.base, ASKED, &out, error,
                                          sizeof(error));
  if (good && memory == NULL && out.handle == -1 &&
      strcmp(error, EXPORT_CALL ": VK_ERROR_TOO_MANY_OBJECTS") == 0 &&
      driver.wrong == 0 && driver.buffers == 0 && driver.memories == 0 &&
      device.refs == 1)
    return 0;
  fprintf(stderr,
          "test_vulkan_memory: an export was %s, and a refused one gave "
          "memory %p, handle %d and \"%s\". Wrong calls %d, %d buffers and %d "
          "memories left\n",
          good ? "good" : "bad", (void *)memory, (int)out.handle, error,
          driver.wrong, driver.buffers, driver.memories);
  return 1;
}

// Device 1 is a driver over Direct3D, with the LUID of device 2. Device 3 has a
// LUID that is not valid.
static const struct {
  uint8_t uuid[16];
  uint8_t luid[8];
  VkBool32 luidValid;
} gpus[] = {{{1}, {1}, 1}, {{2}, {7}, 1}, {{3}, {7}, 1}, {{4}, {9}, 0}};

static void fake_properties(VkPhysicalDevice physical,
                            VkPhysicalDeviceProperties2 *properties) {
  const size_t i = (size_t)(uintptr_t)physical;
  VkPhysicalDeviceIDProperties *identity = properties->pNext;
  memcpy(identity->deviceUUID, gpus[i].uuid, sizeof(gpus[i].uuid));
  memcpy(identity->deviceLUID, gpus[i].luid, sizeof(gpus[i].luid));
  identity->deviceLUIDValid = gpus[i].luidValid;
}

static int check_find(void) {
  static const struct {
    const char *name;
    uint8_t uuid[16];
    uint8_t luid[8];
    int want;
  } wanted[] = {
      {"both ids", {3}, {7}, 2},
      {"a uuid", {4}, {0}, 3},
      {"a LUID", {0}, {1}, 0},
      {"another uuid with a LUID", {8}, {1}, 0},
      {"a LUID of two drivers", {0}, {7}, 1},
      {"a LUID that is not valid", {0}, {9}, -1},
      {"no ids", {0}, {0}, -1},
      {"unknown ids", {8}, {8}, -1},
  };
  int wrong = 0;
  for (size_t i = 0; i < 4; ++i)
    physicals[i] = (VkPhysicalDevice)(uintptr_t)i;
  vulkanInstance = (VkInstance)&driver;
  physicalCount = 4;
  vki.vkGetPhysicalDeviceProperties2 = fake_properties;
  for (size_t i = 0; i < sizeof(wanted) / sizeof(wanted[0]); ++i) {
    char error[64] = "";
    const int found =
        geozl_gpu_find_device(GEOZL_GPU_BACKEND_VULKAN, wanted[i].uuid,
                              wanted[i].luid, error, sizeof(error));
    if (found == wanted[i].want && (found < 0) == (error[0] != '\0'))
      continue;
    fprintf(stderr, "test_vulkan_memory: %s found device %d, \"%s\"\n",
            wanted[i].name, found, error);
    ++wrong;
  }
  return wrong;
}

int main(void) {
  static VulkanDevice device = {.memory.memoryTypeCount = TYPES};
  int failures = 0;
  for (size_t d = 0; d < sizeof(drivers) / sizeof(drivers[0]); ++d) {
    const uint32_t bits = drivers[d].bits;
    device.unified = drivers[d].unified;
    for (size_t i = 0; i < TYPES; ++i)
      device.memory.memoryTypes[i].propertyFlags = drivers[d].types[i];
    const int plain = pick_memory(&device, bits, MEMORY_DEVICE);
    const int export = pick_exportable(&device, bits, 0);
    const int nt = pick_exportable(&device, bits, 1);
    const int staging = pick_memory(&device, bits, MEMORY_HOST);
    if (plain != drivers[d].device || export != drivers[d].export ||
        nt != drivers[d].nt || staging != drivers[d].staging) {
      fprintf(
          stderr,
          "test_vulkan_memory: %s, device %d, export %d, nt %d, staging %d\n",
          drivers[d].name, plain, export, nt, staging);
      ++failures;
    }
  }
  failures += check_export() + check_find();
  if (failures != 0)
    return 1;
  puts("test_vulkan_memory: ok");
  return 0;
}
