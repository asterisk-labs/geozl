#ifndef GEOZL_TEST_FAKE_SYCL_H
#define GEOZL_TEST_FAKE_SYCL_H

// What test_gpu_sycl.c shares with its stand-ins for SYCL and Level Zero. The
// test says how they behave, and they write down what GeoZL asked for.

#include <stddef.h>
#include <stdint.h>
#include <stdio.h>
#include <string.h>

#ifdef _WIN32
#define FAKE_EXPORT __declspec(dllexport)
#else
#define FAKE_EXPORT __attribute__((visibility("default")))
#endif

#define FAKE_CONTEXT 0x1000
#define FAKE_DEVICE 0x2000

typedef struct {
  // The queue.
  int opencl;
  int recording;
  // The driver.
  int start; // What zeInit gives.
  uint8_t uuid[16];
  uint8_t luid[8];
  int refusesLuid;
  int lost;
  int closes; // It takes the descriptor over,
  int reuses; // and another file gets the number.
  int refusal;
  // What happened.
  char calls[128];
  size_t imported;
  int live; // SYCL objects that exist
  int wrong;
} Fake;

static inline void fake_call(Fake *fake, const char *call) {
  const size_t used = strlen(fake->calls);
  snprintf(fake->calls + used, sizeof(fake->calls) - used, "%s ", call);
}

#endif // GEOZL_TEST_FAKE_SYCL_H
