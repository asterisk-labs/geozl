#include "platform.h"
#include "runtime_internal.h"
#include "vulkan_api.h"

#include <stdint.h>
#include <stdlib.h>
#include <string.h>

_Static_assert(sizeof(void *) == 8, "the Vulkan runtime needs a 64-bit host");

#define VULKAN_MAX_DEVICES 16
#define VULKAN_SPARES 16
#define VULKAN_WAVE 32u
#define SPIRV_MAGIC 0x07230203u
#define VULKAN_BUFFER_USAGE                                                    \
  (VK_BUFFER_USAGE_TRANSFER_SRC_BIT | VK_BUFFER_USAGE_TRANSFER_DST_BIT |       \
   VK_BUFFER_USAGE_STORAGE_BUFFER_BIT)

// An exported target is a dma_buf on Linux and an NT handle on Windows.
#ifdef _WIN32
#define EXPORT_NT 1
#define EXPORT_TYPE VK_EXTERNAL_MEMORY_HANDLE_TYPE_OPAQUE_WIN32_BIT
#define EXPORT_INFO VK_STRUCTURE_TYPE_MEMORY_GET_WIN32_HANDLE_INFO_KHR
#define EXPORT_CALL "vkGetMemoryWin32HandleKHR"
typedef VkMemoryGetWin32HandleInfoKHR ExportInfo;
typedef PFN_vkGetMemoryWin32HandleKHR ExportCall;
typedef void *ExportHandle;
static const char *const exportExtensions[] = {"VK_KHR_external_memory_win32"};
#else
#define EXPORT_NT 0
#define EXPORT_TYPE VK_EXTERNAL_MEMORY_HANDLE_TYPE_DMA_BUF_BIT_EXT
#define EXPORT_INFO VK_STRUCTURE_TYPE_MEMORY_GET_FD_INFO_KHR
#define EXPORT_CALL "vkGetMemoryFdKHR"
typedef VkMemoryGetFdInfoKHR ExportInfo;
typedef PFN_vkGetMemoryFdKHR ExportCall;
typedef int ExportHandle;
static const char *const exportExtensions[] = {
    "VK_KHR_external_memory_fd", "VK_EXT_external_memory_dma_buf"};
#endif
#define EXPORT_EXTENSIONS                                                      \
  (sizeof(exportExtensions) / sizeof(exportExtensions[0]))

#define VK_DECLARE(name, result, args) result(*name) args;

typedef PFN_vkVoidFunction (*GetInstanceProcAddr)(VkInstance, const char *);

typedef struct {
  VK_INSTANCE_API(VK_DECLARE)
} InstanceApi;

typedef struct {
  VK_DEVICE_API(VK_DECLARE)
} DeviceApi;

enum { MEMORY_DEVICE, MEMORY_EXPORT, MEMORY_HOST };

typedef struct {
  VkBuffer buffer;
  VkDeviceMemory memory;
  VkDeviceSize size;
  VkFlags flags;
  void *mapped;
} VulkanAlloc;

typedef struct VulkanMemory VulkanMemory;

// Programs and allocations on one physical device share a VkDevice. The lock
// protects submissions, spare buffers and owned allocations.
typedef struct {
  int index;
  size_t refs;
  DeviceApi vk;
  VkPhysicalDevice physical;
  VkDevice device;
  VkQueue queue;
  VkPhysicalDeviceMemoryProperties memory;
  uint32_t family;
  uint32_t timestampBits;
  // On discrete devices, a transfer-only queue can move data alongside
  // compute work. UINT32_MAX means there is no separate copy queue.
  uint32_t copyFamily;
  uint32_t copyTimestampBits;
  VkQueue copyQueue;
  int hostReset;
  double timestampPeriod;
  VkDeviceSize alignment;
  uint32_t maxRange;
  uint32_t maxGroups[2];
  uint32_t maxBindings;
  uint32_t maxSubgroups;
  int requireSize;
  int unified;
  uint8_t uuid[16];
  uint8_t luid[8];
  // NULL when the device cannot export memory.
  ExportCall exportMemory;
  pthread_mutex_t lock;
  VulkanAlloc spares[VULKAN_SPARES];
  VulkanMemory *owned;
  char name[256];
} VulkanDevice;

typedef struct {
  GeozlGpuProgram base;
  VulkanDevice *device;
  VkShaderModule module;
  VkDescriptorSetLayout setLayout;
  VkPipelineLayout layout;
  VkPipeline pipelines[GEOZL_GPU_MAX_KERNELS];
  uint32_t localSize[GEOZL_GPU_MAX_KERNELS];
  uint32_t bindings;
} VulkanProgram;

typedef struct {
  GeozlGpuStaging base;
  VulkanDevice *device;
  VulkanAlloc alloc;
} VulkanStaging;

struct VulkanMemory {
  GeozlGpuMemory base;
  VulkanDevice *device;
  VulkanAlloc alloc;
  int owned;
  VulkanMemory *next;
};

typedef struct {
  GeozlGpuBatch base;
  VkBuffer buffers[GEOZL_GPU_MAX_BUFFERS];
  VkDeviceSize offsets[GEOZL_GPU_MAX_BUFFERS];
  // Inputs and outputs that cannot bind in place copy through these buffers.
  VulkanAlloc owned[GEOZL_GPU_MAX_BUFFERS];
  VulkanAlloc transfer;
  size_t transferOffsets[GEOZL_GPU_MAX_BUFFERS];
  VkDescriptorPool pool;
  VkDescriptorSet set;
  VkCommandPool commandPool;
  VkCommandBuffer command;
  VkCommandPool copyPool;
  VkCommandBuffer upload;
  VkCommandBuffer download;
  VkSemaphore uploaded;
  VkSemaphore computed;
  VkFence fence;
  VkQueryPool queries;
  int pending;
} VulkanBatch;

static pthread_mutex_t vulkanLock = PTHREAD_MUTEX_INITIALIZER;
static void *vulkanLibrary;
static GetInstanceProcAddr getInstanceProcAddr;
static VkInstance vulkanInstance;
static uint32_t vulkanVersion;
static InstanceApi vki;
static VkPhysicalDevice physicals[VULKAN_MAX_DEVICES];
static uint32_t physicalCount;
static VulkanDevice *devices[VULKAN_MAX_DEVICES];

static const char *result_name(VkResult result) {
  switch (result) {
  case VK_NOT_READY:
    return "VK_NOT_READY";
  case VK_TIMEOUT:
    return "VK_TIMEOUT";
  case VK_INCOMPLETE:
    return "VK_INCOMPLETE";
  case VK_ERROR_OUT_OF_HOST_MEMORY:
    return "VK_ERROR_OUT_OF_HOST_MEMORY";
  case VK_ERROR_OUT_OF_DEVICE_MEMORY:
    return "VK_ERROR_OUT_OF_DEVICE_MEMORY";
  case VK_ERROR_INITIALIZATION_FAILED:
    return "VK_ERROR_INITIALIZATION_FAILED";
  case VK_ERROR_DEVICE_LOST:
    return "VK_ERROR_DEVICE_LOST";
  case VK_ERROR_MEMORY_MAP_FAILED:
    return "VK_ERROR_MEMORY_MAP_FAILED";
  case VK_ERROR_LAYER_NOT_PRESENT:
    return "VK_ERROR_LAYER_NOT_PRESENT";
  case VK_ERROR_EXTENSION_NOT_PRESENT:
    return "VK_ERROR_EXTENSION_NOT_PRESENT";
  case VK_ERROR_FEATURE_NOT_PRESENT:
    return "VK_ERROR_FEATURE_NOT_PRESENT";
  case VK_ERROR_INCOMPATIBLE_DRIVER:
    return "VK_ERROR_INCOMPATIBLE_DRIVER";
  case VK_ERROR_TOO_MANY_OBJECTS:
    return "VK_ERROR_TOO_MANY_OBJECTS";
  case VK_ERROR_OUT_OF_POOL_MEMORY:
    return "VK_ERROR_OUT_OF_POOL_MEMORY";
  default:
    return "Vulkan error";
  }
}

static int vk_ok(VkResult result, const char *operation, char *error,
                 size_t errorCapacity) {
  if (result == VK_SUCCESS)
    return 1;
  geozl_gpu_error(error, errorCapacity, "%s: %s", operation,
                  result_name(result));
  return 0;
}

static int has_extension(const VkExtensionProperties *extensions,
                         uint32_t count, const char *name) {
  for (uint32_t i = 0; i < count; ++i) {
    if (strcmp(extensions[i].extensionName, name) == 0)
      return 1;
  }
  return 0;
}

static int open_loader_locked(char *error, size_t errorCapacity) {
  if (vulkanLibrary != NULL)
    return 0;
  static const char *const names[] = {
#ifdef __APPLE__
      "libvulkan.1.dylib",
      "/usr/local/lib/libvulkan.1.dylib",
      "/opt/homebrew/lib/libvulkan.1.dylib",
#elif defined(_WIN32)
      "vulkan-1.dll",
#else
      "libvulkan.so.1",
#endif
  };
  void *library = NULL;
  for (size_t i = 0; i < sizeof(names) / sizeof(names[0]) && library == NULL;
       ++i)
    library = dlopen(names[i], RTLD_NOW | RTLD_LOCAL);
  if (library == NULL)
    return geozl_gpu_error(error, errorCapacity, "no Vulkan loader: %s",
                           dlerror());
  void *address = dlsym(library, "vkGetInstanceProcAddr");
  if (address == NULL) {
    dlclose(library);
    return geozl_gpu_error(error, errorCapacity,
                           "the Vulkan loader lacks vkGetInstanceProcAddr");
  }
  memcpy(&getInstanceProcAddr, &address, sizeof(address));
  vulkanLibrary = library;
  return 0;
}

// List non-CPU devices before CPU implementations, keeping loader order.
static int list_devices_locked(char *error, size_t errorCapacity) {
  uint32_t count = 0;
  if (!vk_ok(vki.vkEnumeratePhysicalDevices(vulkanInstance, &count, NULL),
             "vkEnumeratePhysicalDevices", error, errorCapacity))
    return 1;
  VkPhysicalDevice *found =
      calloc(count == 0 ? 1 : count, sizeof(VkPhysicalDevice));
  if (found == NULL)
    return geozl_gpu_error(error, errorCapacity, "out of memory");
  const VkResult result =
      vki.vkEnumeratePhysicalDevices(vulkanInstance, &count, found);
  if (result != VK_SUCCESS && result != VK_INCOMPLETE) {
    free(found);
    return !vk_ok(result, "vkEnumeratePhysicalDevices", error, errorCapacity);
  }
  physicalCount = 0;
  for (int cpu = 0; cpu < 2; ++cpu) {
    for (uint32_t i = 0; i < count && physicalCount < VULKAN_MAX_DEVICES; ++i) {
      VkPhysicalDeviceProperties2 properties = {
          .sType = VK_STRUCTURE_TYPE_PHYSICAL_DEVICE_PROPERTIES_2};
      vki.vkGetPhysicalDeviceProperties2(found[i], &properties);
      if ((properties.properties.deviceType == VK_PHYSICAL_DEVICE_TYPE_CPU) ==
          cpu)
        physicals[physicalCount++] = found[i];
    }
  }
  free(found);
  return 0;
}

static int create_instance_locked(char *error, size_t errorCapacity) {
  if (vulkanInstance != NULL)
    return 0;
  if (open_loader_locked(error, errorCapacity) != 0)
    return 1;
  VkResult (*enumerateVersion)(uint32_t *) = NULL;
  VkResult (*enumerateExtensions)(const char *, uint32_t *,
                                  VkExtensionProperties *) = NULL;
  VkResult (*createInstance)(const VkInstanceCreateInfo *, const void *,
                             VkInstance *) = NULL;
  PFN_vkVoidFunction function =
      getInstanceProcAddr(NULL, "vkEnumerateInstanceVersion");
  memcpy(&enumerateVersion, &function, sizeof(function));
  function =
      getInstanceProcAddr(NULL, "vkEnumerateInstanceExtensionProperties");
  memcpy(&enumerateExtensions, &function, sizeof(function));
  function = getInstanceProcAddr(NULL, "vkCreateInstance");
  memcpy(&createInstance, &function, sizeof(function));
  uint32_t version = VK_API_VERSION(1, 0);
  if (enumerateVersion != NULL)
    enumerateVersion(&version);
  if (enumerateExtensions == NULL || createInstance == NULL ||
      version < VK_API_VERSION(1, 2))
    return geozl_gpu_error(error, errorCapacity,
                           "the Vulkan loader does not support Vulkan 1.2");

  // MoltenVK devices require portability enumeration.
  uint32_t count = 0;
  VkExtensionProperties *extensions = NULL;
  if (enumerateExtensions(NULL, &count, NULL) == VK_SUCCESS && count != 0) {
    extensions = calloc(count, sizeof(*extensions));
    if (extensions == NULL ||
        enumerateExtensions(NULL, &count, extensions) != VK_SUCCESS)
      count = 0;
  }
  const int portability =
      has_extension(extensions, count, "VK_KHR_portability_enumeration");
  free(extensions);
  const char *const enabled[] = {"VK_KHR_portability_enumeration"};
  vulkanVersion = version >= VK_API_VERSION(1, 3) ? VK_API_VERSION(1, 3)
                                                  : VK_API_VERSION(1, 2);
  const VkApplicationInfo application = {
      .sType = VK_STRUCTURE_TYPE_APPLICATION_INFO,
      .pApplicationName = "geozl",
      .pEngineName = "geozl",
      .apiVersion = vulkanVersion,
  };
  const VkInstanceCreateInfo info = {
      .sType = VK_STRUCTURE_TYPE_INSTANCE_CREATE_INFO,
      .flags =
          portability ? VK_INSTANCE_CREATE_ENUMERATE_PORTABILITY_BIT_KHR : 0,
      .pApplicationInfo = &application,
      .enabledExtensionCount = portability ? 1u : 0u,
      .ppEnabledExtensionNames = enabled,
  };
  VkInstance instance = NULL;
  if (!vk_ok(createInstance(&info, NULL, &instance), "vkCreateInstance", error,
             errorCapacity))
    return 1;
#define VK_RESOLVE_INSTANCE(name, result, args)                                \
  do {                                                                         \
    PFN_vkVoidFunction resolved = getInstanceProcAddr(instance, #name);        \
    if (resolved == NULL) {                                                    \
      geozl_gpu_error(error, errorCapacity, "the Vulkan loader lacks %s",      \
                      #name);                                                  \
      goto missing;                                                            \
    }                                                                          \
    memcpy(&vki.name, &resolved, sizeof(resolved));                            \
  } while (0);
  VK_INSTANCE_API(VK_RESOLVE_INSTANCE)
#undef VK_RESOLVE_INSTANCE
  vulkanInstance = instance;
  if (list_devices_locked(error, errorCapacity) != 0) {
    vki.vkDestroyInstance(instance, NULL);
    vulkanInstance = NULL;
    return 1;
  }
  return 0;

missing:;
  void (*destroy)(VkInstance, const void *) = NULL;
  function = getInstanceProcAddr(instance, "vkDestroyInstance");
  memcpy(&destroy, &function, sizeof(function));
  if (destroy != NULL)
    destroy(instance, NULL);
  return 1;
}

// Mesa lists a compressed type first on Intel Xe2, and Level Zero imports a
// dma_buf as uncompressed. Memory the host can map is never compressed, so
// integrated devices use it. Discrete ones may have little of it and use the
// last type that is only local.
//
// An NT handle tells the importer whether its memory is compressed. Intel's
// Level Zero could not import memory that the host can map before November
// 2026, so on Windows every device uses the first type that is only local.
static int pick_exportable(const VulkanDevice *device, uint32_t bits, int nt) {
  const VkFlags local = VK_MEMORY_PROPERTY_DEVICE_LOCAL_BIT;
  const VkFlags host = VK_MEMORY_PROPERTY_HOST_VISIBLE_BIT |
                       VK_MEMORY_PROPERTY_HOST_COHERENT_BIT;
  const VkFlags want = device->unified && !nt ? local | host : local;
  int found = -1;
  for (uint32_t i = 0; i < device->memory.memoryTypeCount; ++i) {
    const VkFlags flags = device->memory.memoryTypes[i].propertyFlags &
                          ~VK_MEMORY_PROPERTY_HOST_CACHED_BIT;
    if ((bits & (1u << i)) == 0 || flags != want)
      continue;
    found = (int)i;
    if (device->unified || nt)
      break;
  }
  return found;
}

static int pick_memory(const VulkanDevice *device, uint32_t bits, int use) {
  if (use == MEMORY_EXPORT)
    return pick_exportable(device, bits, EXPORT_NT);
  const VkFlags local = VK_MEMORY_PROPERTY_DEVICE_LOCAL_BIT;
  const VkFlags host = VK_MEMORY_PROPERTY_HOST_VISIBLE_BIT |
                       VK_MEMORY_PROPERTY_HOST_COHERENT_BIT;
  const VkFlags cached = VK_MEMORY_PROPERTY_HOST_CACHED_BIT;
  const VkFlags never = VK_MEMORY_PROPERTY_LAZILY_ALLOCATED_BIT |
                        VK_MEMORY_PROPERTY_PROTECTED_BIT |
                        VK_MEMORY_PROPERTY_DEVICE_COHERENT_BIT_AMD |
                        VK_MEMORY_PROPERTY_DEVICE_UNCACHED_BIT_AMD;
  // The host also reads staging, so prefer cached memory. On discrete devices,
  // keep staging off the limited host-visible device memory when possible.
  VkFlags want[3], avoid[3];
  if (use == MEMORY_DEVICE) {
    want[0] = local, avoid[0] = device->unified ? 0 : host;
    want[1] = local, avoid[1] = 0;
    want[2] = 0, avoid[2] = 0;
  } else if (device->unified) {
    want[0] = local | host | cached, avoid[0] = 0;
    want[1] = host | cached, avoid[1] = 0;
    want[2] = host, avoid[2] = 0;
  } else {
    want[0] = host | cached, avoid[0] = local;
    want[1] = host, avoid[1] = local;
    want[2] = host, avoid[2] = 0;
  }
  for (size_t t = 0; t < 3; ++t) {
    for (uint32_t i = 0; i < device->memory.memoryTypeCount; ++i) {
      const VkFlags flags = device->memory.memoryTypes[i].propertyFlags;
      if ((bits & (1u << i)) != 0 && (flags & want[t]) == want[t] &&
          (flags & (avoid[t] | never)) == 0)
        return (int)i;
    }
  }
  return -1;
}

static void alloc_destroy(const VulkanDevice *device, VulkanAlloc *alloc) {
  if (alloc->buffer != NULL)
    device->vk.vkDestroyBuffer(device->device, alloc->buffer, NULL);
  if (alloc->memory != NULL)
    device->vk.vkFreeMemory(device->device, alloc->memory, NULL);
  *alloc = (VulkanAlloc){0};
}

static int alloc_create(const VulkanDevice *device, size_t bytes, int use,
                        VulkanAlloc *alloc, char *error, size_t errorCapacity) {
  *alloc = (VulkanAlloc){0};
  // Sharing with the copy queue avoids ownership transfers.
  const uint32_t families[2] = {device->family, device->copyFamily};
  const int shared = device->copyFamily != UINT32_MAX;
  const VkExternalMemoryBufferCreateInfo external = {
      .sType = VK_STRUCTURE_TYPE_EXTERNAL_MEMORY_BUFFER_CREATE_INFO,
      .handleTypes = EXPORT_TYPE,
  };
  const VkBufferCreateInfo info = {
      .sType = VK_STRUCTURE_TYPE_BUFFER_CREATE_INFO,
      .pNext = use == MEMORY_EXPORT ? &external : NULL,
      .size = bytes,
      .usage = VULKAN_BUFFER_USAGE,
      .sharingMode =
          shared ? VK_SHARING_MODE_CONCURRENT : VK_SHARING_MODE_EXCLUSIVE,
      .queueFamilyIndexCount = shared ? 2u : 0u,
      .pQueueFamilyIndices = shared ? families : NULL,
  };
  if (!vk_ok(device->vk.vkCreateBuffer(device->device, &info, NULL,
                                       &alloc->buffer),
             "vkCreateBuffer", error, errorCapacity))
    return 1;
  VkMemoryRequirements requirements;
  device->vk.vkGetBufferMemoryRequirements(device->device, alloc->buffer,
                                           &requirements);
  const int type = pick_memory(device, requirements.memoryTypeBits, use);
  if (type < 0) {
    alloc_destroy(device, alloc);
    return geozl_gpu_error(error, errorCapacity,
                           use == MEMORY_EXPORT
                               ? GEOZL_GPU_NO_EXPORT
                               : "no Vulkan memory type fits a buffer");
  }
  // Some drivers export only dedicated allocations.
  const VkMemoryDedicatedAllocateInfo dedicated = {
      .sType = VK_STRUCTURE_TYPE_MEMORY_DEDICATED_ALLOCATE_INFO,
      .buffer = alloc->buffer,
  };
  const VkExportMemoryAllocateInfo export = {
      .sType = VK_STRUCTURE_TYPE_EXPORT_MEMORY_ALLOCATE_INFO,
      .pNext = &dedicated,
      .handleTypes = EXPORT_TYPE,
  };
  const VkMemoryAllocateInfo allocate = {
      .sType = VK_STRUCTURE_TYPE_MEMORY_ALLOCATE_INFO,
      .pNext = use == MEMORY_EXPORT ? &export : NULL,
      .allocationSize = requirements.size,
      .memoryTypeIndex = (uint32_t)type,
  };
  if (!vk_ok(device->vk.vkAllocateMemory(device->device, &allocate, NULL,
                                         &alloc->memory),
             "vkAllocateMemory", error, errorCapacity) ||
      !vk_ok(device->vk.vkBindBufferMemory(device->device, alloc->buffer,
                                           alloc->memory, 0),
             "vkBindBufferMemory", error, errorCapacity) ||
      (use == MEMORY_HOST &&
       !vk_ok(device->vk.vkMapMemory(device->device, alloc->memory, 0,
                                     VK_WHOLE_SIZE, 0, &alloc->mapped),
              "vkMapMemory", error, errorCapacity))) {
    alloc_destroy(device, alloc);
    return 1;
  }
  alloc->size = bytes;
  alloc->flags = device->memory.memoryTypes[type].propertyFlags;
  return 0;
}

static void free_spares_locked(VulkanDevice *device) {
  for (size_t i = 0; i < VULKAN_SPARES; ++i)
    alloc_destroy(device, &device->spares[i]);
}

// Idle spares may hold enough memory for a failed allocation. Free them and
// retry once.
static int alloc_fresh(VulkanDevice *device, size_t bytes, int use,
                       VulkanAlloc *alloc, char *error, size_t errorCapacity) {
  if (alloc_create(device, bytes, use, alloc, NULL, 0) == 0)
    return 0;
  pthread_mutex_lock(&device->lock);
  free_spares_locked(device);
  pthread_mutex_unlock(&device->lock);
  return alloc_create(device, bytes, use, alloc, error, errorCapacity);
}

// Avoid using a large spare for a much smaller request.
static int acquire_device(VulkanDevice *device, size_t bytes,
                          VulkanAlloc *alloc, char *error,
                          size_t errorCapacity) {
  pthread_mutex_lock(&device->lock);
  size_t best = VULKAN_SPARES;
  for (size_t i = 0; i < VULKAN_SPARES; ++i) {
    const VkDeviceSize spare = device->spares[i].size;
    if (device->spares[i].buffer != NULL && spare >= bytes &&
        (spare / 4 <= bytes || spare <= ((VkDeviceSize)1 << 20)) &&
        (best == VULKAN_SPARES || spare < device->spares[best].size))
      best = i;
  }
  if (best != VULKAN_SPARES) {
    *alloc = device->spares[best];
    device->spares[best] = (VulkanAlloc){0};
    pthread_mutex_unlock(&device->lock);
    return 0;
  }
  pthread_mutex_unlock(&device->lock);
  return alloc_fresh(device, bytes, MEMORY_DEVICE, alloc, error, errorCapacity);
}

static void release_device(VulkanDevice *device, VulkanAlloc *alloc) {
  if (alloc->buffer == NULL)
    return;
  pthread_mutex_lock(&device->lock);
  size_t smallest = 0;
  for (size_t i = 0; i < VULKAN_SPARES; ++i) {
    if (device->spares[i].buffer == NULL) {
      device->spares[i] = *alloc;
      *alloc = (VulkanAlloc){0};
      pthread_mutex_unlock(&device->lock);
      return;
    }
    if (device->spares[i].size < device->spares[smallest].size)
      smallest = i;
  }
  if (device->spares[smallest].size < alloc->size) {
    VulkanAlloc evicted = device->spares[smallest];
    device->spares[smallest] = *alloc;
    *alloc = evicted;
  }
  pthread_mutex_unlock(&device->lock);
  alloc_destroy(device, alloc);
}

static void device_destroy(VulkanDevice *device) {
  if (device->device != NULL) {
    device->vk.vkDeviceWaitIdle(device->device);
    free_spares_locked(device);
    device->vk.vkDestroyDevice(device->device, NULL);
  }
  pthread_mutex_destroy(&device->lock);
  free(device);
}

static int resolve_device(VulkanDevice *device, char *error,
                          size_t errorCapacity) {
#define VK_RESOLVE_DEVICE(name, result, args)                                  \
  do {                                                                         \
    PFN_vkVoidFunction resolved =                                              \
        vki.vkGetDeviceProcAddr(device->device, #name);                        \
    if (resolved == NULL)                                                      \
      return geozl_gpu_error(error, errorCapacity,                             \
                             "the Vulkan driver lacks %s", #name);             \
    memcpy(&device->vk.name, &resolved, sizeof(resolved));                     \
  } while (0);
  VK_DEVICE_API(VK_RESOLVE_DEVICE)
#undef VK_RESOLVE_DEVICE
  return 0;
}

static int pick_family(VulkanDevice *device, char *error,
                       size_t errorCapacity) {
  uint32_t count = 0;
  vki.vkGetPhysicalDeviceQueueFamilyProperties(device->physical, &count, NULL);
  VkQueueFamilyProperties *families =
      calloc(count == 0 ? 1 : count, sizeof(VkQueueFamilyProperties));
  if (families == NULL)
    return geozl_gpu_error(error, errorCapacity, "out of memory");
  vki.vkGetPhysicalDeviceQueueFamilyProperties(device->physical, &count,
                                               families);
  // Prefer a compute-only queue so graphics work does not compete with decode.
  uint32_t best = UINT32_MAX;
  for (uint32_t i = 0; i < count; ++i) {
    if ((families[i].queueFlags & VK_QUEUE_COMPUTE_BIT) == 0 ||
        families[i].queueCount == 0)
      continue;
    if (best == UINT32_MAX ||
        ((families[best].queueFlags & VK_QUEUE_GRAPHICS_BIT) != 0 &&
         (families[i].queueFlags & VK_QUEUE_GRAPHICS_BIT) == 0))
      best = i;
  }
  if (best == UINT32_MAX) {
    free(families);
    return geozl_gpu_error(error, errorCapacity, "%s has no compute queue",
                           device->name);
  }
  device->family = best;
  device->timestampBits = families[best].timestampValidBits;
  device->copyFamily = UINT32_MAX;
  for (uint32_t i = 0; i < count && !device->unified; ++i) {
    if ((families[i].queueFlags & VK_QUEUE_TRANSFER_BIT) != 0 &&
        (families[i].queueFlags &
         (VK_QUEUE_GRAPHICS_BIT | VK_QUEUE_COMPUTE_BIT)) == 0 &&
        families[i].queueCount != 0) {
      device->copyFamily = i;
      device->copyTimestampBits = families[i].timestampValidBits;
      break;
    }
  }
  free(families);
  return 0;
}

// The extensions can support import without export.
static int exports_memory(VkPhysicalDevice physical) {
  const VkPhysicalDeviceExternalBufferInfo info = {
      .sType = VK_STRUCTURE_TYPE_PHYSICAL_DEVICE_EXTERNAL_BUFFER_INFO,
      .usage = VULKAN_BUFFER_USAGE,
      .handleType = EXPORT_TYPE,
  };
  VkExternalBufferProperties properties = {
      .sType = VK_STRUCTURE_TYPE_EXTERNAL_BUFFER_PROPERTIES};
  vki.vkGetPhysicalDeviceExternalBufferProperties(physical, &info, &properties);
  return (properties.externalMemoryProperties.externalMemoryFeatures &
          VK_EXTERNAL_MEMORY_FEATURE_EXPORTABLE_BIT) != 0;
}

static int device_open(VulkanDevice *device, char *error,
                       size_t errorCapacity) {
  VkPhysicalDevice physical = device->physical;
  uint32_t extensionCount = 0;
  VkExtensionProperties *extensions = NULL;
  if (!vk_ok(vki.vkEnumerateDeviceExtensionProperties(physical, NULL,
                                                      &extensionCount, NULL),
             "vkEnumerateDeviceExtensionProperties", error, errorCapacity))
    return 1;
  if (extensionCount != 0) {
    extensions = calloc(extensionCount, sizeof(*extensions));
    if (extensions == NULL)
      return geozl_gpu_error(error, errorCapacity, "out of memory");
    if (!vk_ok(vki.vkEnumerateDeviceExtensionProperties(
                   physical, NULL, &extensionCount, extensions),
               "vkEnumerateDeviceExtensionProperties", error, errorCapacity)) {
      free(extensions);
      return 1;
    }
  }
  const int portabilitySubset =
      has_extension(extensions, extensionCount, "VK_KHR_portability_subset");
  const int sizeControlExtension =
      has_extension(extensions, extensionCount, "VK_EXT_subgroup_size_control");
  int exports = 1;
  for (size_t i = 0; i < EXPORT_EXTENSIONS; ++i)
    exports &= has_extension(extensions, extensionCount, exportExtensions[i]);
  free(extensions);

  VkPhysicalDeviceSubgroupSizeControlProperties sizeProperties = {
      .sType =
          VK_STRUCTURE_TYPE_PHYSICAL_DEVICE_SUBGROUP_SIZE_CONTROL_PROPERTIES};
  VkPhysicalDeviceIDProperties identity = {
      .sType = VK_STRUCTURE_TYPE_PHYSICAL_DEVICE_ID_PROPERTIES};
  VkPhysicalDeviceSubgroupProperties subgroup = {
      .sType = VK_STRUCTURE_TYPE_PHYSICAL_DEVICE_SUBGROUP_PROPERTIES,
      .pNext = &identity};
  VkPhysicalDeviceProperties2 properties = {
      .sType = VK_STRUCTURE_TYPE_PHYSICAL_DEVICE_PROPERTIES_2,
      .pNext = &subgroup};
  vki.vkGetPhysicalDeviceProperties2(physical, &properties);
  const VkPhysicalDeviceProperties *core = &properties.properties;
  snprintf(device->name, sizeof(device->name), "%s", core->deviceName);
  memcpy(device->uuid, identity.deviceUUID, sizeof(device->uuid));
  if (identity.deviceLUIDValid)
    memcpy(device->luid, identity.deviceLUID, sizeof(device->luid));
  if (core->apiVersion < VK_API_VERSION(1, 2))
    return geozl_gpu_error(error, errorCapacity,
                           "%s supports Vulkan %u.%u, GeoZL needs 1.2",
                           device->name, VK_VERSION_MAJOR(core->apiVersion),
                           VK_VERSION_MINOR(core->apiVersion));
  const int core13 = core->apiVersion >= VK_API_VERSION(1, 3) &&
                     vulkanVersion >= VK_API_VERSION(1, 3);
  const int sizeKnown = core13 || sizeControlExtension;
  if (sizeKnown) {
    subgroup.pNext = &sizeProperties;
    vki.vkGetPhysicalDeviceProperties2(physical, &properties);
  }

  VkPhysicalDeviceHostQueryResetFeatures hostReset = {
      .sType = VK_STRUCTURE_TYPE_PHYSICAL_DEVICE_HOST_QUERY_RESET_FEATURES};
  VkPhysicalDeviceSubgroupSizeControlFeatures sizeFeatures = {
      .sType = VK_STRUCTURE_TYPE_PHYSICAL_DEVICE_SUBGROUP_SIZE_CONTROL_FEATURES,
      .pNext = &hostReset};
  VkPhysicalDeviceShaderFloat16Int8Features int8 = {
      .sType = VK_STRUCTURE_TYPE_PHYSICAL_DEVICE_SHADER_FLOAT16_INT8_FEATURES,
      .pNext = sizeKnown ? (void *)&sizeFeatures : (void *)&hostReset};
  VkPhysicalDevice8BitStorageFeatures storage8 = {
      .sType = VK_STRUCTURE_TYPE_PHYSICAL_DEVICE_8BIT_STORAGE_FEATURES,
      .pNext = &int8};
  VkPhysicalDevice16BitStorageFeatures storage16 = {
      .sType = VK_STRUCTURE_TYPE_PHYSICAL_DEVICE_16BIT_STORAGE_FEATURES,
      .pNext = &storage8};
  VkPhysicalDeviceFeatures2 features = {
      .sType = VK_STRUCTURE_TYPE_PHYSICAL_DEVICE_FEATURES_2,
      .pNext = &storage16};
  vki.vkGetPhysicalDeviceFeatures2(physical, &features);
  const struct {
    VkBool32 present;
    const char *name;
  } required[] = {
      {features.features.shaderInt64, "shaderInt64"},
      {features.features.shaderInt16, "shaderInt16"},
      {int8.shaderInt8, "shaderInt8"},
      {storage8.storageBuffer8BitAccess, "storageBuffer8BitAccess"},
      {storage16.storageBuffer16BitAccess, "storageBuffer16BitAccess"},
      {storage8.uniformAndStorageBuffer8BitAccess,
       "uniformAndStorageBuffer8BitAccess"},
      {storage16.uniformAndStorageBuffer16BitAccess,
       "uniformAndStorageBuffer16BitAccess"},
  };
  for (size_t i = 0; i < sizeof(required) / sizeof(required[0]); ++i) {
    if (!required[i].present)
      return geozl_gpu_error(error, errorCapacity, "%s lacks %s", device->name,
                             required[i].name);
  }
  const VkFlags operations =
      VK_SUBGROUP_FEATURE_BASIC_BIT | VK_SUBGROUP_FEATURE_VOTE_BIT |
      VK_SUBGROUP_FEATURE_ARITHMETIC_BIT | VK_SUBGROUP_FEATURE_BALLOT_BIT |
      VK_SUBGROUP_FEATURE_SHUFFLE_BIT;
  if ((subgroup.supportedStages & VK_SHADER_STAGE_COMPUTE_BIT) == 0 ||
      (subgroup.supportedOperations & operations) != operations)
    return geozl_gpu_error(error, errorCapacity,
                           "%s lacks the subgroup operations of the kernels",
                           device->name);
  // Kernels map lanes with thread % 32. Require full subgroups and request
  // size 32 unless it is the only size the device supports.
  device->requireSize = sizeKnown && sizeFeatures.subgroupSizeControl &&
                        (sizeProperties.requiredSubgroupSizeStages &
                         VK_SHADER_STAGE_COMPUTE_BIT) != 0 &&
                        sizeProperties.minSubgroupSize <= VULKAN_WAVE &&
                        sizeProperties.maxSubgroupSize >= VULKAN_WAVE;
  if (!sizeKnown || !sizeFeatures.computeFullSubgroups ||
      !(device->requireSize || (sizeProperties.minSubgroupSize == VULKAN_WAVE &&
                                sizeProperties.maxSubgroupSize == VULKAN_WAVE)))
    return geozl_gpu_error(error, errorCapacity,
                           "%s cannot run full 32-lane subgroups",
                           device->name);
  device->maxSubgroups = sizeProperties.maxComputeWorkgroupSubgroups;

  device->hostReset = hostReset.hostQueryReset != 0;
  const VkPhysicalDeviceLimits *limits = &core->limits;
  device->alignment = limits->minStorageBufferOffsetAlignment == 0
                          ? 1
                          : limits->minStorageBufferOffsetAlignment;
  if (device->alignment > GEOZL_GPU_STAGING_ALIGNMENT ||
      (device->alignment & (device->alignment - 1)) != 0)
    return geozl_gpu_error(error, errorCapacity,
                           "%s reports an invalid buffer alignment",
                           device->name);
  device->maxRange = limits->maxStorageBufferRange;
  device->maxGroups[0] = limits->maxComputeWorkGroupCount[0];
  device->maxGroups[1] = limits->maxComputeWorkGroupCount[1];
  device->maxBindings = limits->maxPerStageDescriptorStorageBuffers;
  if (limits->maxPerStageResources < device->maxBindings)
    device->maxBindings = limits->maxPerStageResources;
  if (limits->maxDescriptorSetStorageBuffers < device->maxBindings)
    device->maxBindings = limits->maxDescriptorSetStorageBuffers;
  if (device->maxGroups[0] == 0 || device->maxGroups[1] == 0)
    return geozl_gpu_error(error, errorCapacity,
                           "%s reports invalid launch limits", device->name);
  device->timestampPeriod = limits->timestampPeriod;
  device->unified =
      core->deviceType == VK_PHYSICAL_DEVICE_TYPE_INTEGRATED_GPU ||
      core->deviceType == VK_PHYSICAL_DEVICE_TYPE_CPU;
  vki.vkGetPhysicalDeviceMemoryProperties(physical, &device->memory);
  if (pick_family(device, error, errorCapacity) != 0)
    return 1;

  VkPhysicalDeviceHostQueryResetFeatures enableReset = {
      .sType = VK_STRUCTURE_TYPE_PHYSICAL_DEVICE_HOST_QUERY_RESET_FEATURES,
      .hostQueryReset = VK_TRUE};
  VkPhysicalDeviceSubgroupSizeControlFeatures enableSize = {
      .sType = VK_STRUCTURE_TYPE_PHYSICAL_DEVICE_SUBGROUP_SIZE_CONTROL_FEATURES,
      .pNext = device->hostReset ? &enableReset : NULL,
      .subgroupSizeControl = device->requireSize ? VK_TRUE : 0,
      .computeFullSubgroups = VK_TRUE};
  VkPhysicalDeviceShaderFloat16Int8Features enableInt8 = {
      .sType = VK_STRUCTURE_TYPE_PHYSICAL_DEVICE_SHADER_FLOAT16_INT8_FEATURES,
      .pNext = &enableSize,
      .shaderInt8 = VK_TRUE};
  VkPhysicalDevice8BitStorageFeatures enable8 = {
      .sType = VK_STRUCTURE_TYPE_PHYSICAL_DEVICE_8BIT_STORAGE_FEATURES,
      .pNext = &enableInt8,
      .storageBuffer8BitAccess = VK_TRUE,
      .uniformAndStorageBuffer8BitAccess = VK_TRUE};
  VkPhysicalDevice16BitStorageFeatures enable16 = {
      .sType = VK_STRUCTURE_TYPE_PHYSICAL_DEVICE_16BIT_STORAGE_FEATURES,
      .pNext = &enable8,
      .storageBuffer16BitAccess = VK_TRUE,
      .uniformAndStorageBuffer16BitAccess = VK_TRUE};
  VkPhysicalDeviceFeatures2 enable = {
      .sType = VK_STRUCTURE_TYPE_PHYSICAL_DEVICE_FEATURES_2,
      .pNext = &enable16};
  enable.features.shaderInt64 = VK_TRUE;
  enable.features.shaderInt16 = VK_TRUE;
  exports = exports && exports_memory(physical);
  const char *enabled[2 + EXPORT_EXTENSIONS];
  uint32_t enabledCount = 0;
  if (!core13)
    enabled[enabledCount++] = "VK_EXT_subgroup_size_control";
  if (portabilitySubset)
    enabled[enabledCount++] = "VK_KHR_portability_subset";
  for (size_t i = 0; i < EXPORT_EXTENSIONS && exports; ++i)
    enabled[enabledCount++] = exportExtensions[i];
  const float priority = 1.0f;
  const VkDeviceQueueCreateInfo queues[2] = {
      {.sType = VK_STRUCTURE_TYPE_DEVICE_QUEUE_CREATE_INFO,
       .queueFamilyIndex = device->family,
       .queueCount = 1,
       .pQueuePriorities = &priority},
      {.sType = VK_STRUCTURE_TYPE_DEVICE_QUEUE_CREATE_INFO,
       .queueFamilyIndex = device->copyFamily,
       .queueCount = 1,
       .pQueuePriorities = &priority},
  };
  const VkDeviceCreateInfo info = {
      .sType = VK_STRUCTURE_TYPE_DEVICE_CREATE_INFO,
      .pNext = &enable,
      .queueCreateInfoCount = device->copyFamily == UINT32_MAX ? 1u : 2u,
      .pQueueCreateInfos = queues,
      .enabledExtensionCount = enabledCount,
      .ppEnabledExtensionNames = enabled,
  };
  if (!vk_ok(vki.vkCreateDevice(physical, &info, NULL, &device->device),
             "vkCreateDevice", error, errorCapacity)) {
    device->device = NULL;
    return 1;
  }
  if (resolve_device(device, error, errorCapacity) != 0) {
    void (*destroy)(VkDevice, const void *) = NULL;
    PFN_vkVoidFunction function =
        vki.vkGetDeviceProcAddr(device->device, "vkDestroyDevice");
    memcpy(&destroy, &function, sizeof(function));
    if (destroy != NULL)
      destroy(device->device, NULL);
    device->device = NULL;
    return 1;
  }
  if (exports) {
    PFN_vkVoidFunction function =
        vki.vkGetDeviceProcAddr(device->device, EXPORT_CALL);
    memcpy(&device->exportMemory, &function, sizeof(function));
  }
  device->vk.vkGetDeviceQueue(device->device, device->family, 0,
                              &device->queue);
  if (device->copyFamily != UINT32_MAX)
    device->vk.vkGetDeviceQueue(device->device, device->copyFamily, 0,
                                &device->copyQueue);
  return 0;
}

static VulkanDevice *device_acquire(int index, char *error,
                                    size_t errorCapacity) {
  if (pthread_mutex_lock(&vulkanLock) != 0) {
    geozl_gpu_error(error, errorCapacity, "cannot lock the Vulkan loader");
    return NULL;
  }
  VulkanDevice *device = NULL;
  if (create_instance_locked(error, errorCapacity) != 0) {
    pthread_mutex_unlock(&vulkanLock);
    return NULL;
  }
  if ((uint32_t)index >= physicalCount) {
    geozl_gpu_error(error, errorCapacity, "no Vulkan device %d", index);
  } else if (devices[index] != NULL) {
    device = devices[index];
    ++device->refs;
  } else {
    device = calloc(1, sizeof(*device));
    if (device == NULL) {
      geozl_gpu_error(error, errorCapacity, "out of memory");
    } else if (pthread_mutex_init(&device->lock, NULL) != 0) {
      geozl_gpu_error(error, errorCapacity, "cannot create a lock");
      free(device);
      device = NULL;
    } else {
      device->index = index;
      device->refs = 1;
      device->physical = physicals[index];
      if (device_open(device, error, errorCapacity) != 0) {
        device_destroy(device);
        device = NULL;
      } else {
        devices[index] = device;
      }
    }
  }
  pthread_mutex_unlock(&vulkanLock);
  return device;
}

// The uuid goes first, because on Windows a driver over Direct3D can have the
// LUID of the same GPU.
static int vulkan_device_find(const uint8_t uuid[16], const uint8_t luid[8],
                              char *error, size_t errorCapacity) {
  int found = -1, adapter = -1;
  pthread_mutex_lock(&vulkanLock);
  const int failed = create_instance_locked(error, errorCapacity);
  for (uint32_t i = 0; !failed && found < 0 && i < physicalCount; ++i) {
    VkPhysicalDeviceIDProperties identity = {
        .sType = VK_STRUCTURE_TYPE_PHYSICAL_DEVICE_ID_PROPERTIES};
    VkPhysicalDeviceProperties2 properties = {
        .sType = VK_STRUCTURE_TYPE_PHYSICAL_DEVICE_PROPERTIES_2,
        .pNext = &identity};
    vki.vkGetPhysicalDeviceProperties2(physicals[i], &properties);
    if (geozl_gpu_same_id(uuid, identity.deviceUUID, 16))
      found = (int)i;
    else if (adapter < 0 && identity.deviceLUIDValid &&
             geozl_gpu_same_id(luid, identity.deviceLUID, 8))
      adapter = (int)i;
  }
  pthread_mutex_unlock(&vulkanLock);
  if (found < 0)
    found = adapter;
  if (!failed && found < 0)
    geozl_gpu_error(error, errorCapacity, "no Vulkan device is this GPU");
  return found;
}

static void device_release(VulkanDevice *device) {
  if (device == NULL)
    return;
  pthread_mutex_lock(&vulkanLock);
  if (--device->refs == 0) {
    devices[device->index] = NULL;
    device_destroy(device);
  }
  pthread_mutex_unlock(&vulkanLock);
}

// Read the SPIR-V metadata needed for pipelines and descriptor sets. Slang
// assigns buffer bindings in declaration order.
static int spirv_scan(const uint32_t *words, size_t count,
                      const char *const kernels[], size_t kernelCount,
                      uint32_t localSize[], uint32_t *bindings, char *error,
                      size_t errorCapacity) {
  if (count < 5 || words[0] != SPIRV_MAGIC)
    return geozl_gpu_error(error, errorCapacity, "Vulkan module is not SPIR-V");
  uint32_t ids[GEOZL_GPU_MAX_KERNELS];
  for (size_t k = 0; k < kernelCount; ++k) {
    ids[k] = UINT32_MAX;
    localSize[k] = 0;
  }
  uint32_t used = 0;
  for (size_t i = 5; i < count;) {
    const uint32_t length = words[i] >> 16;
    const uint32_t opcode = words[i] & 0xFFFFu;
    if (length == 0 || length > count - i)
      return geozl_gpu_error(error, errorCapacity,
                             "Vulkan module is malformed");
    const uint32_t *operands = words + i + 1;
    if (opcode == 15 && length >= 4 && operands[0] == 5) {
      // OpEntryPoint gives the name used to find each kernel.
      const char *name = (const char *)(operands + 2);
      const size_t room = (length - 3) * sizeof(uint32_t);
      if (memchr(name, 0, room) == NULL)
        return geozl_gpu_error(error, errorCapacity,
                               "Vulkan module is malformed");
      for (size_t k = 0; k < kernelCount; ++k) {
        if (strcmp(name, kernels[k]) == 0)
          ids[k] = operands[1];
      }
    } else if (opcode == 16 && length >= 6 && operands[1] == 17) {
      // OpExecutionMode gives the workgroup dimensions.
      for (size_t k = 0; k < kernelCount; ++k) {
        if (ids[k] == operands[0])
          localSize[k] = operands[3] == 1 && operands[4] == 1 ? operands[2] : 0;
      }
    } else if (opcode == 71 && length >= 4) {
      // OpDecorate identifies the buffer binding and descriptor set.
      if (operands[1] == 34 && operands[2] != 0)
        return geozl_gpu_error(error, errorCapacity,
                               "Vulkan module uses a nonzero descriptor set");
      if (operands[1] == 33 && operands[2] < GEOZL_GPU_MAX_BUFFERS &&
          operands[2] + 1 > used)
        used = operands[2] + 1;
      else if (operands[1] == 33 && operands[2] >= GEOZL_GPU_MAX_BUFFERS)
        return geozl_gpu_error(error, errorCapacity,
                               "Vulkan module binds too many buffers");
    }
    i += length;
  }
  for (size_t k = 0; k < kernelCount; ++k) {
    if (ids[k] == UINT32_MAX)
      return geozl_gpu_error(error, errorCapacity, "Vulkan module lacks %s",
                             kernels[k]);
    if (localSize[k] == 0)
      return geozl_gpu_error(error, errorCapacity,
                             "%s has no supported workgroup size",
                             kernels[k]);
  }
  if (used == 0)
    return geozl_gpu_error(error, errorCapacity, "Vulkan module binds nothing");
  *bindings = used;
  return 0;
}

static void vulkan_program_destroy(GeozlGpuProgram *base) {
  VulkanProgram *program = (VulkanProgram *)base;
  VulkanDevice *device = program->device;
  if (device != NULL) {
    for (size_t i = 0; i < GEOZL_GPU_MAX_KERNELS; ++i) {
      if (program->pipelines[i] != NULL)
        device->vk.vkDestroyPipeline(device->device, program->pipelines[i],
                                     NULL);
    }
    if (program->layout != NULL)
      device->vk.vkDestroyPipelineLayout(device->device, program->layout, NULL);
    if (program->setLayout != NULL)
      device->vk.vkDestroyDescriptorSetLayout(device->device,
                                              program->setLayout, NULL);
    if (program->module != NULL)
      device->vk.vkDestroyShaderModule(device->device, program->module, NULL);
    device_release(device);
  }
  free(program);
}

static int create_pipelines(VulkanProgram *program, const char *const kernels[],
                            size_t kernelCount, char *error,
                            size_t errorCapacity) {
  const VulkanDevice *device = program->device;
  if (program->bindings > device->maxBindings)
    return geozl_gpu_error(error, errorCapacity,
                           "%s supports %u storage buffers per kernel; "
                           "%u required",
                           device->name, device->maxBindings,
                           program->bindings);
  VkDescriptorSetLayoutBinding bindings[GEOZL_GPU_MAX_BUFFERS];
  for (uint32_t i = 0; i < program->bindings; ++i)
    bindings[i] = (VkDescriptorSetLayoutBinding){
        .binding = i,
        .descriptorType = VK_DESCRIPTOR_TYPE_STORAGE_BUFFER,
        .descriptorCount = 1,
        .stageFlags = VK_SHADER_STAGE_COMPUTE_BIT,
    };
  const VkDescriptorSetLayoutCreateInfo setInfo = {
      .sType = VK_STRUCTURE_TYPE_DESCRIPTOR_SET_LAYOUT_CREATE_INFO,
      .bindingCount = program->bindings,
      .pBindings = bindings};
  if (!vk_ok(device->vk.vkCreateDescriptorSetLayout(device->device, &setInfo,
                                                    NULL, &program->setLayout),
             "vkCreateDescriptorSetLayout", error, errorCapacity))
    return 1;
  const VkPushConstantRange groupBase = {
      .stageFlags = VK_SHADER_STAGE_COMPUTE_BIT, .size = sizeof(uint32_t)};
  const VkPipelineLayoutCreateInfo layoutInfo = {
      .sType = VK_STRUCTURE_TYPE_PIPELINE_LAYOUT_CREATE_INFO,
      .setLayoutCount = 1,
      .pSetLayouts = &program->setLayout,
      .pushConstantRangeCount = 1,
      .pPushConstantRanges = &groupBase};
  if (!vk_ok(device->vk.vkCreatePipelineLayout(device->device, &layoutInfo,
                                               NULL, &program->layout),
             "vkCreatePipelineLayout", error, errorCapacity))
    return 1;
  VkPipelineShaderStageRequiredSubgroupSizeCreateInfo wave = {
      .sType =
          VK_STRUCTURE_TYPE_PIPELINE_SHADER_STAGE_REQUIRED_SUBGROUP_SIZE_CREATE_INFO,
      .requiredSubgroupSize = VULKAN_WAVE};
  for (size_t i = 0; i < kernelCount; ++i) {
    if (program->localSize[i] % VULKAN_WAVE != 0 ||
        program->localSize[i] / VULKAN_WAVE > device->maxSubgroups)
      return geozl_gpu_error(error, errorCapacity,
                             "%s has an unsupported workgroup with %u full "
                             "32-lane subgroups on %s",
                             kernels[i], program->localSize[i] / VULKAN_WAVE,
                             device->name);
    const VkComputePipelineCreateInfo info = {
        .sType = VK_STRUCTURE_TYPE_COMPUTE_PIPELINE_CREATE_INFO,
        .stage =
            {
                .sType = VK_STRUCTURE_TYPE_PIPELINE_SHADER_STAGE_CREATE_INFO,
                .pNext = device->requireSize ? &wave : NULL,
                .flags =
                    VK_PIPELINE_SHADER_STAGE_CREATE_REQUIRE_FULL_SUBGROUPS_BIT,
                .stage = VK_SHADER_STAGE_COMPUTE_BIT,
                .module = program->module,
                .pName = kernels[i],
            },
        .layout = program->layout,
        .basePipelineIndex = -1,
    };
    if (!vk_ok(device->vk.vkCreateComputePipelines(device->device, NULL, 1,
                                                   &info, NULL,
                                                   &program->pipelines[i]),
               "vkCreateComputePipelines", error, errorCapacity)) {
      program->pipelines[i] = NULL;
      return 1;
    }
  }
  return 0;
}

static GeozlGpuProgram *
vulkan_program_create(const void *module, size_t moduleSize, int deviceIndex,
                      const char *const kernels[], size_t kernelCount,
                      char *error, size_t errorCapacity) {
  if (moduleSize % sizeof(uint32_t) != 0) {
    geozl_gpu_error(error, errorCapacity, "Vulkan module is not SPIR-V");
    return NULL;
  }
  VulkanProgram *program = calloc(1, sizeof(*program));
  uint32_t *words = malloc(moduleSize);
  if (program == NULL || words == NULL) {
    free(program);
    free(words);
    geozl_gpu_error(error, errorCapacity, "out of memory");
    return NULL;
  }
  memcpy(words, module, moduleSize);
  if (spirv_scan(words, moduleSize / sizeof(uint32_t), kernels, kernelCount,
                 program->localSize, &program->bindings, error,
                 errorCapacity) != 0) {
    free(words);
    free(program);
    return NULL;
  }
  program->device = device_acquire(deviceIndex, error, errorCapacity);
  if (program->device == NULL) {
    free(words);
    free(program);
    return NULL;
  }
  const VulkanDevice *device = program->device;
  const VkShaderModuleCreateInfo info = {
      .sType = VK_STRUCTURE_TYPE_SHADER_MODULE_CREATE_INFO,
      .codeSize = moduleSize,
      .pCode = words};
  const int failed = !vk_ok(device->vk.vkCreateShaderModule(
                                device->device, &info, NULL, &program->module),
                            "vkCreateShaderModule", error, errorCapacity) ||
                     create_pipelines(program, kernels, kernelCount, error,
                                      errorCapacity) != 0;
  free(words);
  if (failed) {
    vulkan_program_destroy(&program->base);
    return NULL;
  }
  return &program->base;
}

static const char *vulkan_program_device(const GeozlGpuProgram *program) {
  return ((const VulkanProgram *)program)->device->name;
}

static size_t vulkan_binding_alignment(const GeozlGpuProgram *program) {
  return (size_t)((const VulkanProgram *)program)->device->alignment;
}

static int vulkan_integrated(const GeozlGpuProgram *program) {
  return ((const VulkanProgram *)program)->device->unified;
}

static GeozlGpuStaging *vulkan_staging_create(GeozlGpuProgram *base,
                                              size_t bytes, char *error,
                                              size_t errorCapacity) {
  VulkanDevice *device = ((VulkanProgram *)base)->device;
  VulkanStaging *staging = calloc(1, sizeof(*staging));
  if (staging == NULL) {
    geozl_gpu_error(error, errorCapacity, "out of memory");
    return NULL;
  }
  if (alloc_fresh(device, bytes, MEMORY_HOST, &staging->alloc, error,
                  errorCapacity) != 0) {
    free(staging);
    return NULL;
  }
  pthread_mutex_lock(&vulkanLock);
  ++device->refs;
  pthread_mutex_unlock(&vulkanLock);
  staging->device = device;
  staging->base.data = staging->alloc.mapped;
  return &staging->base;
}

static void vulkan_staging_destroy(GeozlGpuStaging *base) {
  VulkanStaging *staging = (VulkanStaging *)base;
  alloc_destroy(staging->device, &staging->alloc);
  device_release(staging->device);
  free(staging);
}

// Unified devices can read staging directly. Discrete devices need a copy.
static int in_place(const GeozlGpuBuffer *buffer) {
  return buffer->staging != NULL &&
         (((const VulkanStaging *)buffer->staging)->alloc.flags &
          VK_MEMORY_PROPERTY_DEVICE_LOCAL_BIT) != 0;
}

static size_t staging_offset(const GeozlGpuBuffer *buffer) {
  return (size_t)((const uint8_t *)buffer->host -
                  (const uint8_t *)buffer->staging->data);
}

// A failed wait does not prove the work finished, so the device is drained
// before anything the work uses is freed.
static VkResult wait_fence(VulkanDevice *device, VkFence fence) {
  const VkResult result = device->vk.vkWaitForFences(device->device, 1, &fence,
                                                     VK_TRUE, UINT64_MAX);
  if (result != VK_SUCCESS) {
    pthread_mutex_lock(&device->lock);
    device->vk.vkDeviceWaitIdle(device->device);
    pthread_mutex_unlock(&device->lock);
  }
  return result;
}

static void vulkan_batch_destroy(GeozlGpuBatch *base) {
  VulkanBatch *batch = (VulkanBatch *)base;
  VulkanDevice *device = ((VulkanProgram *)base->program)->device;
  if (batch->pending)
    wait_fence(device, batch->fence);
  if (batch->fence != NULL)
    device->vk.vkDestroyFence(device->device, batch->fence, NULL);
  if (batch->uploaded != NULL)
    device->vk.vkDestroySemaphore(device->device, batch->uploaded, NULL);
  if (batch->computed != NULL)
    device->vk.vkDestroySemaphore(device->device, batch->computed, NULL);
  if (batch->queries != NULL)
    device->vk.vkDestroyQueryPool(device->device, batch->queries, NULL);
  if (batch->commandPool != NULL)
    device->vk.vkDestroyCommandPool(device->device, batch->commandPool, NULL);
  if (batch->copyPool != NULL)
    device->vk.vkDestroyCommandPool(device->device, batch->copyPool, NULL);
  if (batch->pool != NULL)
    device->vk.vkDestroyDescriptorPool(device->device, batch->pool, NULL);
  for (size_t i = 0; i < base->bufferCount; ++i)
    release_device(device, &batch->owned[i]);
  alloc_destroy(device, &batch->transfer);
  free(batch);
}

static int bind_buffers(VulkanBatch *batch, char *error, size_t errorCapacity) {
  const VulkanProgram *program = (const VulkanProgram *)batch->base.program;
  VulkanDevice *device = program->device;
  const GeozlGpuBuffer *buffers = batch->base.buffers;
  size_t transferBytes = 0;
  for (size_t i = 0; i < batch->base.bufferCount; ++i) {
    const GeozlGpuBuffer *buffer = &buffers[i];
    batch->transferOffsets[i] = SIZE_MAX;
    if (buffer->bytes > device->maxRange)
      return geozl_gpu_error(error, errorCapacity,
                             "Vulkan buffer %zu exceeds the storage buffer "
                             "range of %s",
                             i, device->name);
    if (buffer->alias >= 0) {
      batch->buffers[i] = batch->buffers[buffer->alias];
      batch->offsets[i] = batch->offsets[buffer->alias];
    } else if ((buffer->flags & GEOZL_GPU_EXTERNAL) != 0) {
      batch->buffers[i] = ((const VulkanMemory *)buffer->memory)->alloc.buffer;
      batch->offsets[i] = buffer->memoryOffset;
      if (buffer->memoryOffset % device->alignment != 0)
        return geozl_gpu_error(error, errorCapacity,
                               "Vulkan buffer %zu offset is not aligned for %s",
                               i, device->name);
    } else if (in_place(buffer)) {
      batch->buffers[i] =
          ((const VulkanStaging *)buffer->staging)->alloc.buffer;
      batch->offsets[i] = staging_offset(buffer);
    } else {
      if (acquire_device(device, buffer->bytes, &batch->owned[i], error,
                         errorCapacity) != 0)
        return 1;
      batch->buffers[i] = batch->owned[i].buffer;
      batch->offsets[i] = 0;
      if (buffer->host != NULL && buffer->staging == NULL) {
        if (buffer->bytes > SIZE_MAX - GEOZL_GPU_STAGING_ALIGNMENT ||
            transferBytes >
                SIZE_MAX - buffer->bytes - GEOZL_GPU_STAGING_ALIGNMENT)
          return geozl_gpu_error(error, errorCapacity,
                                 "Vulkan inputs are too large");
        batch->transferOffsets[i] = transferBytes;
        transferBytes += (buffer->bytes + GEOZL_GPU_STAGING_ALIGNMENT - 1) &
                         ~(size_t)(GEOZL_GPU_STAGING_ALIGNMENT - 1);
      }
    }
  }
  if (transferBytes != 0 &&
      alloc_fresh(device, transferBytes, MEMORY_HOST, &batch->transfer, error,
                  errorCapacity) != 0)
    return 1;
  return 0;
}

static int create_descriptors(VulkanBatch *batch, char *error,
                              size_t errorCapacity) {
  const VulkanProgram *program = (const VulkanProgram *)batch->base.program;
  const VulkanDevice *device = program->device;
  const VkDescriptorPoolSize size = {VK_DESCRIPTOR_TYPE_STORAGE_BUFFER,
                                     program->bindings};
  const VkDescriptorPoolCreateInfo poolInfo = {
      .sType = VK_STRUCTURE_TYPE_DESCRIPTOR_POOL_CREATE_INFO,
      .maxSets = 1,
      .poolSizeCount = 1,
      .pPoolSizes = &size};
  if (!vk_ok(device->vk.vkCreateDescriptorPool(device->device, &poolInfo, NULL,
                                               &batch->pool),
             "vkCreateDescriptorPool", error, errorCapacity))
    return 1;
  const VkDescriptorSetAllocateInfo setInfo = {
      .sType = VK_STRUCTURE_TYPE_DESCRIPTOR_SET_ALLOCATE_INFO,
      .descriptorPool = batch->pool,
      .descriptorSetCount = 1,
      .pSetLayouts = &program->setLayout};
  if (!vk_ok(device->vk.vkAllocateDescriptorSets(device->device, &setInfo,
                                                 &batch->set),
             "vkAllocateDescriptorSets", error, errorCapacity))
    return 1;
  VkDescriptorBufferInfo infos[GEOZL_GPU_MAX_BUFFERS];
  VkWriteDescriptorSet writes[GEOZL_GPU_MAX_BUFFERS];
  for (uint32_t i = 0; i < program->bindings; ++i) {
    infos[i] = (VkDescriptorBufferInfo){batch->buffers[i], batch->offsets[i],
                                        batch->base.buffers[i].bytes};
    writes[i] = (VkWriteDescriptorSet){
        .sType = VK_STRUCTURE_TYPE_WRITE_DESCRIPTOR_SET,
        .dstSet = batch->set,
        .dstBinding = i,
        .descriptorCount = 1,
        .descriptorType = VK_DESCRIPTOR_TYPE_STORAGE_BUFFER,
        .pBufferInfo = &infos[i],
    };
  }
  device->vk.vkUpdateDescriptorSets(device->device, program->bindings, writes,
                                    0, NULL);
  return 0;
}

static int command_pool(const VulkanDevice *device, uint32_t family,
                        VkCommandPool *pool, char *error,
                        size_t errorCapacity) {
  const VkCommandPoolCreateInfo info = {
      .sType = VK_STRUCTURE_TYPE_COMMAND_POOL_CREATE_INFO,
      .flags = VK_COMMAND_POOL_CREATE_TRANSIENT_BIT,
      .queueFamilyIndex = family};
  return !vk_ok(
      device->vk.vkCreateCommandPool(device->device, &info, NULL, pool),
      "vkCreateCommandPool", error, errorCapacity);
}

static int command_buffer(const VulkanDevice *device, VkCommandPool pool,
                          VkCommandBuffer *command, char *error,
                          size_t errorCapacity) {
  const VkCommandBufferAllocateInfo info = {
      .sType = VK_STRUCTURE_TYPE_COMMAND_BUFFER_ALLOCATE_INFO,
      .commandPool = pool,
      .level = VK_COMMAND_BUFFER_LEVEL_PRIMARY,
      .commandBufferCount = 1};
  return !vk_ok(
      device->vk.vkAllocateCommandBuffers(device->device, &info, command),
      "vkAllocateCommandBuffers", error, errorCapacity);
}

static int semaphore(const VulkanDevice *device, VkSemaphore *created,
                     char *error, size_t errorCapacity) {
  const VkSemaphoreCreateInfo info = {
      .sType = VK_STRUCTURE_TYPE_SEMAPHORE_CREATE_INFO};
  if (vk_ok(device->vk.vkCreateSemaphore(device->device, &info, NULL, created),
            "vkCreateSemaphore", error, errorCapacity))
    return 0;
  *created = NULL;
  return 1;
}

static int create_commands(VulkanBatch *batch, char *error,
                           size_t errorCapacity) {
  const VulkanDevice *device =
      ((const VulkanProgram *)batch->base.program)->device;
  int uploads = 0, downloads = 0;
  for (size_t i = 0; i < batch->base.bufferCount; ++i) {
    if (batch->owned[i].buffer == NULL)
      continue;
    uploads |= (batch->base.buffers[i].flags & GEOZL_GPU_COPY_IN) != 0;
    downloads |= (batch->base.buffers[i].flags & GEOZL_GPU_COPY_OUT) != 0;
  }
  const VkFenceCreateInfo fenceInfo = {.sType =
                                           VK_STRUCTURE_TYPE_FENCE_CREATE_INFO};
  if (command_pool(device, device->family, &batch->commandPool, error,
                   errorCapacity) != 0 ||
      command_buffer(device, batch->commandPool, &batch->command, error,
                     errorCapacity) != 0 ||
      !vk_ok(device->vk.vkCreateFence(device->device, &fenceInfo, NULL,
                                      &batch->fence),
             "vkCreateFence", error, errorCapacity))
    return 1;
  if (device->copyFamily == UINT32_MAX || (!uploads && !downloads))
    return 0;
  return command_pool(device, device->copyFamily, &batch->copyPool, error,
                      errorCapacity) != 0 ||
         (uploads &&
          (command_buffer(device, batch->copyPool, &batch->upload, error,
                          errorCapacity) != 0 ||
           semaphore(device, &batch->uploaded, error, errorCapacity) != 0)) ||
         (downloads &&
          (command_buffer(device, batch->copyPool, &batch->download, error,
                          errorCapacity) != 0 ||
           semaphore(device, &batch->computed, error, errorCapacity) != 0));
}

static GeozlGpuBatch *vulkan_batch_create(GeozlGpuProgram *base,
                                          const GeozlGpuBuffer buffers[],
                                          size_t bufferCount, char *error,
                                          size_t errorCapacity) {
  const VulkanProgram *program = (const VulkanProgram *)base;
  if (bufferCount != program->bindings) {
    geozl_gpu_error(error, errorCapacity,
                    "Vulkan module declares %u buffers; batch has %zu",
                    program->bindings, bufferCount);
    return NULL;
  }
  VulkanBatch *batch = calloc(1, sizeof(*batch));
  if (batch == NULL) {
    geozl_gpu_error(error, errorCapacity, "out of memory");
    return NULL;
  }
  geozl_gpu_batch_init(&batch->base, base, buffers, bufferCount);
  if (bind_buffers(batch, error, errorCapacity) != 0 ||
      create_descriptors(batch, error, errorCapacity) != 0 ||
      create_commands(batch, error, errorCapacity) != 0) {
    vulkan_batch_destroy(&batch->base);
    return NULL;
  }
  return &batch->base;
}

static int vulkan_dispatches_fit(const GeozlGpuProgram *base,
                                 const GeozlGpuDispatch dispatches[],
                                 size_t dispatchCount, char *error,
                                 size_t errorCapacity) {
  const VulkanProgram *program = (const VulkanProgram *)base;
  const VulkanDevice *device = program->device;
  for (size_t i = 0; i < dispatchCount; ++i) {
    if (dispatches[i].threads != program->localSize[dispatches[i].kernel])
      return geozl_gpu_error(error, errorCapacity,
                             "Vulkan dispatch %zu must use %u threads", i,
                             program->localSize[dispatches[i].kernel]);
    if (dispatches[i].groupsY > device->maxGroups[1])
      return geozl_gpu_error(error, errorCapacity,
                             "Vulkan dispatch %zu exceeds %u group rows on %s",
                             i, device->maxGroups[1], device->name);
  }
  return 0;
}

static void barrier(const VulkanDevice *device, VkCommandBuffer command,
                    VkFlags sourceStages, VkFlags sourceAccess,
                    VkFlags targetStages, VkFlags targetAccess) {
  const VkMemoryBarrier memory = {.sType = VK_STRUCTURE_TYPE_MEMORY_BARRIER,
                                  .srcAccessMask = sourceAccess,
                                  .dstAccessMask = targetAccess};
  device->vk.vkCmdPipelineBarrier(command, sourceStages, targetStages, 0, 1,
                                  &memory, 0, NULL, 0, NULL);
}

static void copy_inputs(const VulkanBatch *batch, const VulkanDevice *device,
                        VkCommandBuffer command) {
  for (size_t i = 0; i < batch->base.bufferCount; ++i) {
    const GeozlGpuBuffer *buffer = &batch->base.buffers[i];
    if (batch->owned[i].buffer == NULL ||
        (buffer->flags & GEOZL_GPU_COPY_IN) == 0)
      continue;
    const int staged = buffer->staging != NULL;
    const VkBufferCopy region = {staged ? staging_offset(buffer)
                                        : batch->transferOffsets[i],
                                 0, buffer->bytes};
    device->vk.vkCmdCopyBuffer(
        command,
        staged ? ((const VulkanStaging *)buffer->staging)->alloc.buffer
               : batch->transfer.buffer,
        batch->owned[i].buffer, 1, &region);
  }
}

static void copy_outputs(const VulkanBatch *batch, const VulkanDevice *device,
                         VkCommandBuffer command) {
  for (size_t i = 0; i < batch->base.bufferCount; ++i) {
    const GeozlGpuBuffer *buffer = &batch->base.buffers[i];
    if (batch->owned[i].buffer == NULL ||
        (buffer->flags & GEOZL_GPU_COPY_OUT) == 0)
      continue;
    const int staged = buffer->staging != NULL;
    const VkBufferCopy region = {
        0, staged ? staging_offset(buffer) : batch->transferOffsets[i],
        buffer->bytes};
    device->vk.vkCmdCopyBuffer(
        command, batch->owned[i].buffer,
        staged ? ((const VulkanStaging *)buffer->staging)->alloc.buffer
               : batch->transfer.buffer,
        1, &region);
  }
}

// Split X at the device limit. Push each part's first group so the kernels
// recover its position in the full dispatch.
static void dispatch(const VulkanDevice *device, const VulkanProgram *program,
                     VkCommandBuffer command, const GeozlGpuDispatch *work) {
  for (uint32_t base = 0; base < work->groupsX;) {
    const uint32_t groups = work->groupsX - base < device->maxGroups[0]
                                ? work->groupsX - base
                                : device->maxGroups[0];
    device->vk.vkCmdPushConstants(command, program->layout,
                                  VK_SHADER_STAGE_COMPUTE_BIT, 0, sizeof(base),
                                  &base);
    device->vk.vkCmdDispatch(command, groups, work->groupsY, 1);
    base += groups;
  }
}

static int begin(const VulkanDevice *device, VkCommandBuffer command,
                 char *error, size_t errorCapacity) {
  const VkCommandBufferBeginInfo info = {
      .sType = VK_STRUCTURE_TYPE_COMMAND_BUFFER_BEGIN_INFO,
      .flags = VK_COMMAND_BUFFER_USAGE_ONE_TIME_SUBMIT_BIT};
  return command != NULL &&
         !vk_ok(device->vk.vkBeginCommandBuffer(command, &info),
                "vkBeginCommandBuffer", error, errorCapacity);
}

static int end(const VulkanDevice *device, VkCommandBuffer command, char *error,
               size_t errorCapacity) {
  return command != NULL && !vk_ok(device->vk.vkEndCommandBuffer(command),
                                   "vkEndCommandBuffer", error, errorCapacity);
}

// Record uploads and dispatches separately so benchmarks can time each part.
static int record(VulkanBatch *batch, const GeozlGpuDispatch dispatches[],
                  size_t dispatchCount, int timed, char *error,
                  size_t errorCapacity) {
  const VulkanProgram *program = (const VulkanProgram *)batch->base.program;
  const VulkanDevice *device = program->device;
  VkCommandBuffer command = batch->command;
  VkCommandBuffer upload = batch->upload != NULL ? batch->upload : command;
  VkCommandBuffer download =
      batch->download != NULL ? batch->download : command;
  const VkFlags work =
      VK_PIPELINE_STAGE_COMPUTE_SHADER_BIT | VK_PIPELINE_STAGE_TRANSFER_BIT;
  const VkFlags reads = VK_ACCESS_SHADER_READ_BIT | VK_ACCESS_SHADER_WRITE_BIT |
                        VK_ACCESS_TRANSFER_READ_BIT |
                        VK_ACCESS_TRANSFER_WRITE_BIT;
  const VkFlags writes =
      VK_ACCESS_SHADER_WRITE_BIT | VK_ACCESS_TRANSFER_WRITE_BIT;
  if (!vk_ok(
          device->vk.vkResetCommandPool(device->device, batch->commandPool, 0),
          "vkResetCommandPool", error, errorCapacity) ||
      (batch->copyPool != NULL &&
       !vk_ok(device->vk.vkResetCommandPool(device->device, batch->copyPool, 0),
              "vkResetCommandPool", error, errorCapacity)) ||
      begin(device, command, error, errorCapacity) != 0 ||
      begin(device, batch->upload, error, errorCapacity) != 0 ||
      begin(device, batch->download, error, errorCapacity) != 0)
    return 1;
  // A previous batch may still be writing buffers this batch will use.
  barrier(device, command, VK_PIPELINE_STAGE_ALL_COMMANDS_BIT,
          VK_ACCESS_MEMORY_WRITE_BIT, work, reads);
  const VkCommandBuffer copies[2] = {batch->upload, batch->download};
  for (size_t i = 0; i < 2; ++i) {
    if (copies[i] != NULL)
      barrier(device, copies[i], VK_PIPELINE_STAGE_ALL_COMMANDS_BIT,
              VK_ACCESS_MEMORY_WRITE_BIT, VK_PIPELINE_STAGE_TRANSFER_BIT,
              VK_ACCESS_TRANSFER_READ_BIT | VK_ACCESS_TRANSFER_WRITE_BIT);
  }
  // This timestamp follows earlier work on the upload queue.
  if (timed)
    device->vk.vkCmdWriteTimestamp(upload, VK_PIPELINE_STAGE_BOTTOM_OF_PIPE_BIT,
                                   batch->queries, 0);
  copy_inputs(batch, device, upload);
  if (timed)
    device->vk.vkCmdWriteTimestamp(upload, VK_PIPELINE_STAGE_BOTTOM_OF_PIPE_BIT,
                                   batch->queries, 1);
  if (upload == command)
    barrier(device, command, work, writes, work, reads);
  if (timed)
    device->vk.vkCmdWriteTimestamp(
        command, VK_PIPELINE_STAGE_BOTTOM_OF_PIPE_BIT, batch->queries, 2);
  device->vk.vkCmdBindDescriptorSets(command, VK_PIPELINE_BIND_POINT_COMPUTE,
                                     program->layout, 0, 1, &batch->set, 0,
                                     NULL);
  for (size_t i = 0; i < dispatchCount; ++i) {
    device->vk.vkCmdBindPipeline(command, VK_PIPELINE_BIND_POINT_COMPUTE,
                                 program->pipelines[dispatches[i].kernel]);
    dispatch(device, program, command, &dispatches[i]);
    barrier(device, command, work, writes, work, reads);
    if (timed)
      device->vk.vkCmdWriteTimestamp(command,
                                     VK_PIPELINE_STAGE_BOTTOM_OF_PIPE_BIT,
                                     batch->queries, (uint32_t)i + 3);
  }
  copy_outputs(batch, device, download);
  barrier(device, command, work, writes, VK_PIPELINE_STAGE_HOST_BIT | work,
          VK_ACCESS_HOST_READ_BIT | reads);
  if (download != command)
    barrier(device, download, VK_PIPELINE_STAGE_TRANSFER_BIT,
            VK_ACCESS_TRANSFER_WRITE_BIT, VK_PIPELINE_STAGE_HOST_BIT,
            VK_ACCESS_HOST_READ_BIT);
  return end(device, command, error, errorCapacity) != 0 ||
         end(device, batch->upload, error, errorCapacity) != 0 ||
         end(device, batch->download, error, errorCapacity) != 0;
}

// Host writes use coherent memory. Semaphores carry dependencies between
// uploads, dispatches and downloads when the queues differ.
static int submit(VulkanBatch *batch, char *error, size_t errorCapacity) {
  VulkanDevice *device = ((VulkanProgram *)batch->base.program)->device;
  for (size_t i = 0; i < batch->base.bufferCount; ++i) {
    const GeozlGpuBuffer *buffer = &batch->base.buffers[i];
    if (batch->transferOffsets[i] != SIZE_MAX &&
        (buffer->flags & GEOZL_GPU_COPY_IN) != 0)
      memcpy((uint8_t *)batch->transfer.mapped + batch->transferOffsets[i],
             buffer->host, buffer->bytes);
  }
  if ((batch->upload != NULL && batch->uploaded == NULL) ||
      (batch->download != NULL && batch->computed == NULL))
    return geozl_gpu_error(error, errorCapacity,
                           "Vulkan batch is missing a semaphore");
  if (!vk_ok(device->vk.vkResetFences(device->device, 1, &batch->fence),
             "vkResetFences", error, errorCapacity))
    return 1;
  const VkFlags stages = VK_PIPELINE_STAGE_ALL_COMMANDS_BIT;
  const VkSubmitInfo upload = {.sType = VK_STRUCTURE_TYPE_SUBMIT_INFO,
                               .commandBufferCount = 1,
                               .pCommandBuffers = &batch->upload,
                               .signalSemaphoreCount = 1,
                               .pSignalSemaphores = &batch->uploaded};
  const VkSubmitInfo compute = {
      .sType = VK_STRUCTURE_TYPE_SUBMIT_INFO,
      .waitSemaphoreCount = batch->upload != NULL ? 1u : 0u,
      .pWaitSemaphores = &batch->uploaded,
      .pWaitDstStageMask = &stages,
      .commandBufferCount = 1,
      .pCommandBuffers = &batch->command,
      .signalSemaphoreCount = batch->download != NULL ? 1u : 0u,
      .pSignalSemaphores = &batch->computed};
  const VkSubmitInfo download = {.sType = VK_STRUCTURE_TYPE_SUBMIT_INFO,
                                 .waitSemaphoreCount = 1,
                                 .pWaitSemaphores = &batch->computed,
                                 .pWaitDstStageMask = &stages,
                                 .commandBufferCount = 1,
                                 .pCommandBuffers = &batch->download};
  pthread_mutex_lock(&device->lock);
  VkResult result = VK_SUCCESS;
  int submitted = 0;
  if (batch->upload != NULL) {
    result = device->vk.vkQueueSubmit(device->copyQueue, 1, &upload, NULL);
    submitted = result == VK_SUCCESS;
  }
  if (result == VK_SUCCESS) {
    result =
        device->vk.vkQueueSubmit(device->queue, 1, &compute,
                                 batch->download != NULL ? NULL : batch->fence);
    submitted |= result == VK_SUCCESS;
  }
  if (result == VK_SUCCESS && batch->download != NULL)
    result =
        device->vk.vkQueueSubmit(device->copyQueue, 1, &download, batch->fence);
  // A partial submission may leave a semaphore signaled with no wait queued,
  // so once the device is idle both are made anew.
  if (result != VK_SUCCESS && submitted) {
    device->vk.vkDeviceWaitIdle(device->device);
    VkSemaphore *const used[2] = {&batch->uploaded, &batch->computed};
    for (size_t i = 0; i < 2; ++i) {
      if (*used[i] == NULL)
        continue;
      device->vk.vkDestroySemaphore(device->device, *used[i], NULL);
      *used[i] = NULL;
      semaphore(device, used[i], NULL, 0);
    }
  }
  pthread_mutex_unlock(&device->lock);
  if (!vk_ok(result, "vkQueueSubmit", error, errorCapacity))
    return 1;
  batch->pending = 1;
  return 0;
}

static int vulkan_batch_wait(GeozlGpuBatch *base, char *error,
                             size_t errorCapacity) {
  VulkanBatch *batch = (VulkanBatch *)base;
  const VulkanDevice *device = ((const VulkanProgram *)base->program)->device;
  if (!batch->pending)
    return 0;
  const VkResult result = device->vk.vkWaitForFences(
      device->device, 1, &batch->fence, VK_TRUE, UINT64_MAX);
  if (!vk_ok(result, "vkWaitForFences", error, errorCapacity))
    return 1;
  batch->pending = 0;
  return 0;
}

static double elapsed(uint64_t from, uint64_t to, uint32_t bits,
                      double period) {
  const uint64_t mask = bits >= 64 ? UINT64_MAX : ((uint64_t)1 << bits) - 1;
  return (double)((to - from) & mask) * period * 1e-9;
}

// Report times only when the upload and compute queues support timestamps and
// the host can reset queries.
static int vulkan_batch_run(GeozlGpuBatch *base,
                            const GeozlGpuDispatch dispatches[],
                            size_t dispatchCount, GeozlGpuRunTimes *times,
                            char *error, size_t errorCapacity) {
  VulkanBatch *batch = (VulkanBatch *)base;
  const VulkanDevice *device = ((const VulkanProgram *)base->program)->device;
  const uint32_t uploadBits =
      batch->upload != NULL ? device->copyTimestampBits : device->timestampBits;
  const int timed =
      device->hostReset && device->timestampBits != 0 && uploadBits != 0;
  const uint32_t queries = (uint32_t)dispatchCount + 3;
  if (timed && batch->queries == NULL) {
    const VkQueryPoolCreateInfo info = {
        .sType = VK_STRUCTURE_TYPE_QUERY_POOL_CREATE_INFO,
        .queryType = VK_QUERY_TYPE_TIMESTAMP,
        .queryCount = GEOZL_GPU_MAX_KERNELS + 3};
    if (!vk_ok(device->vk.vkCreateQueryPool(device->device, &info, NULL,
                                            &batch->queries),
               "vkCreateQueryPool", error, errorCapacity)) {
      batch->queries = NULL;
      return 1;
    }
  }
  if (timed)
    device->vk.vkResetQueryPool(device->device, batch->queries, 0, queries);
  if (record(batch, dispatches, dispatchCount, timed, error, errorCapacity) !=
          0 ||
      submit(batch, error, errorCapacity) != 0 ||
      vulkan_batch_wait(base, error, errorCapacity) != 0)
    return 1;
  if (!timed)
    return 0;
  uint64_t stamps[GEOZL_GPU_MAX_KERNELS + 3];
  if (!vk_ok(device->vk.vkGetQueryPoolResults(
                 device->device, batch->queries, 0, queries,
                 queries * sizeof(uint64_t), stamps, sizeof(uint64_t),
                 VK_QUERY_RESULT_64_BIT | VK_QUERY_RESULT_WAIT_BIT),
             "vkGetQueryPoolResults", error, errorCapacity))
    return 1;
  const double period = device->timestampPeriod;
  times->upload = elapsed(stamps[0], stamps[1], uploadBits, period);
  for (size_t i = 0; i < dispatchCount; ++i)
    times->dispatch[i] =
        elapsed(stamps[i + 2], stamps[i + 3], device->timestampBits, period);
  return 0;
}

// Submissions to the shared compute queue preserve batch order.
static int vulkan_batch_enqueue(GeozlGpuBatch *base,
                                const GeozlGpuDispatch dispatches[],
                                size_t dispatchCount, void *stream, char *error,
                                size_t errorCapacity) {
  (void)stream;
  VulkanBatch *batch = (VulkanBatch *)base;
  if (record(batch, dispatches, dispatchCount, 0, error, errorCapacity) != 0)
    return 1;
  return submit(batch, error, errorCapacity);
}

static int vulkan_batch_download(GeozlGpuBatch *base, char *error,
                                 size_t errorCapacity) {
  (void)error;
  (void)errorCapacity;
  const VulkanBatch *batch = (const VulkanBatch *)base;
  for (size_t i = 0; i < base->bufferCount; ++i) {
    const GeozlGpuBuffer *buffer = &base->buffers[i];
    if (batch->transferOffsets[i] != SIZE_MAX &&
        (buffer->flags & GEOZL_GPU_COPY_OUT) != 0)
      memcpy(buffer->host,
             (const uint8_t *)batch->transfer.mapped +
                 batch->transferOffsets[i],
             buffer->bytes);
  }
  return 0;
}

static void remember(VulkanMemory *memory) {
  VulkanDevice *device = memory->device;
  pthread_mutex_lock(&device->lock);
  memory->next = device->owned;
  device->owned = memory;
  pthread_mutex_unlock(&device->lock);
}

static void forget(VulkanMemory *memory) {
  VulkanDevice *device = memory->device;
  pthread_mutex_lock(&device->lock);
  for (VulkanMemory **link = &device->owned; *link != NULL;
       link = &(*link)->next) {
    if (*link == memory) {
      *link = memory->next;
      break;
    }
  }
  pthread_mutex_unlock(&device->lock);
}

static VulkanMemory *new_memory(VulkanDevice *device, char *error,
                                size_t errorCapacity) {
  VulkanMemory *memory = calloc(1, sizeof(*memory));
  if (memory == NULL) {
    geozl_gpu_error(error, errorCapacity, "out of memory");
    return NULL;
  }
  pthread_mutex_lock(&vulkanLock);
  ++device->refs;
  pthread_mutex_unlock(&vulkanLock);
  memory->device = device;
  return memory;
}

static GeozlGpuMemory *vulkan_batch_take(GeozlGpuBatch *base,
                                         size_t bufferIndex, char *error,
                                         size_t errorCapacity) {
  VulkanBatch *batch = (VulkanBatch *)base;
  VulkanMemory *memory = new_memory(((VulkanProgram *)base->program)->device,
                                    error, errorCapacity);
  if (memory == NULL)
    return NULL;
  memory->alloc = batch->owned[bufferIndex];
  memory->owned = 1;
  batch->owned[bufferIndex] = (VulkanAlloc){0};
  remember(memory);
  return &memory->base;
}

static GeozlGpuMemory *create_memory(GeozlGpuProgram *base, size_t bytes,
                                     int use, char *error,
                                     size_t errorCapacity) {
  VulkanMemory *memory =
      new_memory(((VulkanProgram *)base)->device, error, errorCapacity);
  if (memory == NULL)
    return NULL;
  if (alloc_fresh(memory->device, bytes, use, &memory->alloc, error,
                  errorCapacity) != 0) {
    device_release(memory->device);
    free(memory);
    return NULL;
  }
  memory->owned = 1;
  remember(memory);
  return &memory->base;
}

static GeozlGpuMemory *vulkan_memory_create(GeozlGpuProgram *base, size_t bytes,
                                            char *error, size_t errorCapacity) {
  return create_memory(base, bytes, MEMORY_DEVICE, error, errorCapacity);
}

// VkBuffer carries no device or size. Accept only buffers allocated by GeoZL
// on this device.
static GeozlGpuMemory *vulkan_memory_wrap(GeozlGpuProgram *base, void *data,
                                          size_t bytes, char *error,
                                          size_t errorCapacity) {
  VulkanDevice *device = ((VulkanProgram *)base)->device;
  VulkanAlloc found = {0};
  pthread_mutex_lock(&device->lock);
  for (const VulkanMemory *owned = device->owned; owned != NULL;
       owned = owned->next) {
    if ((void *)owned->alloc.buffer == data) {
      found = owned->alloc;
      break;
    }
  }
  pthread_mutex_unlock(&device->lock);
  if (found.buffer == NULL) {
    geozl_gpu_error(error, errorCapacity,
                    "Vulkan buffer was not allocated by GeoZL on this device");
    return NULL;
  }
  if (bytes > found.size) {
    geozl_gpu_error(error, errorCapacity,
                    "wrapped size exceeds Vulkan buffer size");
    return NULL;
  }
  VulkanMemory *memory = new_memory(device, error, errorCapacity);
  if (memory == NULL)
    return NULL;
  memory->alloc = found;
  return &memory->base;
}

static void vulkan_memory_destroy(GeozlGpuMemory *base) {
  VulkanMemory *memory = (VulkanMemory *)base;
  if (memory->owned) {
    forget(memory);
    alloc_destroy(memory->device, &memory->alloc);
  }
  device_release(memory->device);
  free(memory);
}

static void *vulkan_memory_data(const GeozlGpuMemory *memory) {
  return (void *)((const VulkanMemory *)memory)->alloc.buffer;
}

// Vulkan asks for an ownership release before another API uses the buffer.
// Mesa's Intel and AMD drivers ignore buffer ownership, and Intel's own test on
// Windows leaves the release out. This runtime relies on that.
static GeozlGpuMemory *vulkan_memory_create_export(GeozlGpuProgram *base,
                                                   size_t bytes,
                                                   GeozlGpuExport *out,
                                                   char *error,
                                                   size_t errorCapacity) {
  const VulkanDevice *device = ((VulkanProgram *)base)->device;
  if (device->exportMemory == NULL) {
    geozl_gpu_error(error, errorCapacity, GEOZL_GPU_NO_EXPORT);
    return NULL;
  }
  GeozlGpuMemory *memory =
      create_memory(base, bytes, MEMORY_EXPORT, error, errorCapacity);
  if (memory == NULL)
    return NULL;
  const VulkanAlloc *alloc = &((VulkanMemory *)memory)->alloc;
  const ExportInfo info = {
      .sType = EXPORT_INFO,
      .memory = alloc->memory,
      .handleType = EXPORT_TYPE,
  };
  ExportHandle handle;
  if (!vk_ok(device->exportMemory(device->device, &info, &handle), EXPORT_CALL,
             error, errorCapacity)) {
    vulkan_memory_destroy(memory);
    return NULL;
  }
  out->handle = (intptr_t)handle;
  VkMemoryRequirements requirements;
  device->vk.vkGetBufferMemoryRequirements(device->device, alloc->buffer,
                                           &requirements);
  out->bytes = (size_t)requirements.size;
  memcpy(out->uuid, device->uuid, sizeof(out->uuid));
  memcpy(out->luid, device->luid, sizeof(out->luid));
  return memory;
}

static int vulkan_memory_download(const GeozlGpuMemory *base, size_t offset,
                                  void *dst, size_t bytes, char *error,
                                  size_t errorCapacity) {
  const VulkanMemory *memory = (const VulkanMemory *)base;
  VulkanDevice *device = memory->device;
  VulkanAlloc readback = {0};
  VkCommandPool pool = NULL;
  VkCommandBuffer command = NULL;
  VkFence fence = NULL;
  const VkCommandPoolCreateInfo poolInfo = {
      .sType = VK_STRUCTURE_TYPE_COMMAND_POOL_CREATE_INFO,
      .flags = VK_COMMAND_POOL_CREATE_TRANSIENT_BIT,
      .queueFamilyIndex = device->family};
  const VkFenceCreateInfo fenceInfo = {.sType =
                                           VK_STRUCTURE_TYPE_FENCE_CREATE_INFO};
  int failed = 1;
  if (alloc_fresh(device, bytes, MEMORY_HOST, &readback, error,
                  errorCapacity) != 0 ||
      !vk_ok(device->vk.vkCreateCommandPool(device->device, &poolInfo, NULL,
                                            &pool),
             "vkCreateCommandPool", error, errorCapacity) ||
      !vk_ok(device->vk.vkCreateFence(device->device, &fenceInfo, NULL, &fence),
             "vkCreateFence", error, errorCapacity))
    goto done;
  const VkCommandBufferAllocateInfo commandInfo = {
      .sType = VK_STRUCTURE_TYPE_COMMAND_BUFFER_ALLOCATE_INFO,
      .commandPool = pool,
      .level = VK_COMMAND_BUFFER_LEVEL_PRIMARY,
      .commandBufferCount = 1};
  const VkCommandBufferBeginInfo begin = {
      .sType = VK_STRUCTURE_TYPE_COMMAND_BUFFER_BEGIN_INFO,
      .flags = VK_COMMAND_BUFFER_USAGE_ONE_TIME_SUBMIT_BIT};
  if (!vk_ok(device->vk.vkAllocateCommandBuffers(device->device, &commandInfo,
                                                 &command),
             "vkAllocateCommandBuffers", error, errorCapacity) ||
      !vk_ok(device->vk.vkBeginCommandBuffer(command, &begin),
             "vkBeginCommandBuffer", error, errorCapacity))
    goto done;
  barrier(device, command, VK_PIPELINE_STAGE_ALL_COMMANDS_BIT,
          VK_ACCESS_MEMORY_WRITE_BIT, VK_PIPELINE_STAGE_TRANSFER_BIT,
          VK_ACCESS_TRANSFER_READ_BIT);
  const VkBufferCopy region = {offset, 0, bytes};
  device->vk.vkCmdCopyBuffer(command, memory->alloc.buffer, readback.buffer, 1,
                             &region);
  barrier(device, command, VK_PIPELINE_STAGE_TRANSFER_BIT,
          VK_ACCESS_TRANSFER_WRITE_BIT, VK_PIPELINE_STAGE_HOST_BIT,
          VK_ACCESS_HOST_READ_BIT);
  if (!vk_ok(device->vk.vkEndCommandBuffer(command), "vkEndCommandBuffer",
             error, errorCapacity))
    goto done;
  const VkSubmitInfo info = {.sType = VK_STRUCTURE_TYPE_SUBMIT_INFO,
                             .commandBufferCount = 1,
                             .pCommandBuffers = &command};
  pthread_mutex_lock(&device->lock);
  const VkResult result =
      device->vk.vkQueueSubmit(device->queue, 1, &info, fence);
  pthread_mutex_unlock(&device->lock);
  if (!vk_ok(result, "vkQueueSubmit", error, errorCapacity) ||
      !vk_ok(wait_fence(device, fence), "vkWaitForFences", error,
             errorCapacity))
    goto done;
  memcpy(dst, readback.mapped, bytes);
  failed = 0;

done:
  if (fence != NULL)
    device->vk.vkDestroyFence(device->device, fence, NULL);
  if (pool != NULL)
    device->vk.vkDestroyCommandPool(device->device, pool, NULL);
  alloc_destroy(device, &readback);
  return failed;
}

const GeozlGpuBackendOps geozl_gpu_vulkan_ops = {
    .name = "vulkan",
    .program_create = vulkan_program_create,
    .program_destroy = vulkan_program_destroy,
    .program_device = vulkan_program_device,
    .device_find = vulkan_device_find,
    .binding_alignment = vulkan_binding_alignment,
    .integrated = vulkan_integrated,
    .staging_create = vulkan_staging_create,
    .staging_destroy = vulkan_staging_destroy,
    .batch_create = vulkan_batch_create,
    .batch_destroy = vulkan_batch_destroy,
    .dispatches_fit = vulkan_dispatches_fit,
    .batch_run = vulkan_batch_run,
    .batch_enqueue = vulkan_batch_enqueue,
    .batch_wait = vulkan_batch_wait,
    .batch_download = vulkan_batch_download,
    .batch_take = vulkan_batch_take,
    .memory_create = vulkan_memory_create,
    .memory_create_export = vulkan_memory_create_export,
    .memory_wrap = vulkan_memory_wrap,
    .memory_destroy = vulkan_memory_destroy,
    .memory_data = vulkan_memory_data,
    .memory_download = vulkan_memory_download,
};
