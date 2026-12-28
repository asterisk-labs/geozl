#include "geozl/gpu.h"

#include "runtime/dlpack_api.h"
#include "runtime/platform.h"
#include "runtime/runtime_internal.h"

#include <stdint.h>
#include <stdio.h>

static atomic_int failures;

#define CHECK(c)                                                               \
  do {                                                                         \
    if (!(c)) {                                                                \
      fprintf(stderr, "test_runtime_validation:%d: %s\n", __LINE__, #c);       \
      ++failures;                                                              \
    }                                                                          \
  } while (0)

// Memory of a card whose work is a number. A tensor queues work, and a wait
// finishes what was queued before it.
typedef struct {
  GeozlGpuMemory base;
  atomic_int queued;
  atomic_int finished;
  atomic_int waits;
  atomic_int running; // threads
  int freed;
  int broken;   // The wait fails.
  int busyWait; // Another tensor comes and goes during the next wait.
} Card;

static DLManagedTensor *share(Card *card) {
  return geozl_gpu_dlpack(&card->base, 0, 4, 1, 8, 0, NULL, 0);
}

static void drop(DLManagedTensor *tensor) { tensor->deleter(tensor); }

static void use(Card *card) {
  DLManagedTensor *tensor = share(card);
  atomic_fetch_add(&card->queued, 1);
  drop(tensor);
}

static void *card_data(const GeozlGpuMemory *memory) { return (void *)memory; }

static void card_destroy(GeozlGpuMemory *memory) { ++((Card *)memory)->freed; }

static int card_wait(const GeozlGpuMemory *memory) {
  Card *card = (Card *)memory;
  const int queued = atomic_load(&card->queued);
  atomic_fetch_add(&card->waits, 1);
  if (card->busyWait) {
    card->busyWait = 0;
    use(card);
  }
  CHECK(!geozl_gpu_idle(memory));
  int finished = atomic_load(&card->finished);
  while (finished < queued &&
         !atomic_compare_exchange_weak(&card->finished, &finished, queued)) {
  }
  return card->broken;
}

static const GeozlGpuBackendOps cardOps = {
    .dlpackDevice = kDLCUDA,
    .memory_destroy = card_destroy,
    .memory_wait = card_wait,
    .memory_data = card_data,
};

static const GeozlGpuBackendOps noWaitOps = {
    .dlpackDevice = kDLMetal,
    .memory_destroy = card_destroy,
    .memory_data = card_data,
};

static void *use_often(void *opaque) {
  Card *card = opaque;
  for (int i = 0; i < 20000; ++i)
    use(card);
  atomic_fetch_sub(&card->running, 1);
  return NULL;
}

// A decode may write to memory again once every tensor over it is gone and the
// card has finished what they queued.
static void test_idle(void) {
  Card card = {.base = {.ops = &cardOps, .references = 1, .bytes = 4}};
  GeozlGpuMemory *memory = &card.base;
  CHECK(!geozl_gpu_idle(NULL));
  CHECK(geozl_gpu_idle(memory));

  // Only the last tensor waits.
  DLManagedTensor *first = share(&card);
  DLManagedTensor *second = share(&card);
  drop(first);
  CHECK(!geozl_gpu_idle(memory) && card.waits == 0);
  drop(second);
  CHECK(geozl_gpu_idle(memory) && card.waits == 1);

  // What the other tensor queued during the wait needs a wait of its own.
  card.busyWait = 1;
  use(&card);
  CHECK(geozl_gpu_idle(memory) && card.queued == 2 && card.finished == 2);

  pthread_t threads[4];
  atomic_store(&card.running, 4);
  for (int i = 0; i < 4; ++i)
    CHECK(pthread_create(&threads[i], NULL, use_often, &card) == 0);
  while (atomic_load(&card.running) != 0) {
    const int queued = atomic_load(&card.queued);
    CHECK(!geozl_gpu_idle(memory) || atomic_load(&card.finished) >= queued);
  }
  for (int i = 0; i < 4; ++i)
    pthread_join(threads[i], NULL);
  CHECK(geozl_gpu_idle(memory) && card.finished == card.queued);

  // The free waits by itself, so a tensor that outlives the owner does not.
  first = share(&card);
  geozl_gpu_memory_destroy(memory);
  const int waits = card.waits;
  CHECK(card.freed == 0);
  drop(first);
  CHECK(card.freed == 1 && card.waits == waits);

  // After a wait that failed nobody knows what the card still does.
  Card broken = {.base = {.ops = &cardOps, .references = 1, .bytes = 4},
                 .broken = 1};
  use(&broken);
  CHECK(broken.waits == 1 && !geozl_gpu_idle(&broken.base));
  broken.broken = 0;
  use(&broken);
  CHECK(!geozl_gpu_idle(&broken.base));
  geozl_gpu_memory_destroy(&broken.base);
  CHECK(broken.freed == 1);

  Card metal = {.base = {.ops = &noWaitOps, .references = 1, .bytes = 4}};
  CHECK(!geozl_gpu_idle(&metal.base));
  use(&metal);
  CHECK(!geozl_gpu_idle(&metal.base));
}

int main(void) {
  test_idle();

  uint32_t input[4] = {0};
  GeozlGpuBuffer buffers[] = {
      {input, sizeof(input), sizeof(input[0]), GEOZL_GPU_COPY_IN, -1},
      {NULL, sizeof(input), 1, 0, 0},
  };
  CHECK(geozl_gpu_buffers_valid(buffers, 2));

  buffers[1].bytes = sizeof(input) + 1;
  CHECK(!geozl_gpu_buffers_valid(buffers, 2));
  buffers[1].bytes = sizeof(input);
  buffers[1].flags = GEOZL_GPU_COPY_OUT;
  CHECK(!geozl_gpu_buffers_valid(buffers, 2));

  const GeozlGpuMemory memory = {.bytes = sizeof(input),
                                 .elementBytes = sizeof(input[0])};
  GeozlGpuBuffer external = {.bytes = 8,
                             .elementBytes = sizeof(input[0]),
                             .flags = GEOZL_GPU_EXTERNAL,
                             .alias = -1,
                             .memory = &memory,
                             .memoryOffset = 8};
  CHECK(geozl_gpu_external_valid(&external));
  external.memoryOffset = sizeof(input) + 4;
  CHECK(!geozl_gpu_external_valid(&external));
  external.memoryOffset = 2;
  CHECK(!geozl_gpu_external_valid(&external));
  external.memoryOffset = 12;
  CHECK(!geozl_gpu_external_valid(&external));
  external.memoryOffset = 8;
  external.alias = 0;
  CHECK(!geozl_gpu_external_valid(&external));
  external.alias = -1;
  external.host = input;
  CHECK(!geozl_gpu_external_valid(&external));

  const GeozlGpuDispatch dispatch = {0, 1, 1, 128};
  CHECK(geozl_gpu_dispatches_valid(&dispatch, 1, 1));
  const GeozlGpuDispatch badKernel = {1, 1, 1, 128};
  CHECK(!geozl_gpu_dispatches_valid(&badKernel, 1, 1));
  const GeozlGpuDispatch noGroups = {0, 0, 1, 128};
  CHECK(!geozl_gpu_dispatches_valid(&noGroups, 1, 1));

  if (failures != 0)
    return 1;
  puts("test_runtime_validation: ok");
  return 0;
}
