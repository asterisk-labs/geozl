#ifndef GEOZL_GPU_PLATFORM_H
#define GEOZL_GPU_PLATFORM_H

#ifndef _WIN32

#include <dlfcn.h>
#include <pthread.h>

#define CUDA_LIBRARY "libcuda.so.1"

#else

#define WIN32_LEAN_AND_MEAN
#include <windows.h>

#include <process.h>
#include <stdio.h>
#include <stdlib.h>

#define CUDA_LIBRARY "nvcuda.dll"

typedef SRWLOCK pthread_mutex_t;
#define PTHREAD_MUTEX_INITIALIZER SRWLOCK_INIT
#define pthread_mutex_init(mutex, attr) (InitializeSRWLock(mutex), 0)
#define pthread_mutex_lock(mutex) (AcquireSRWLockExclusive(mutex), 0)
#define pthread_mutex_unlock ReleaseSRWLockExclusive
#define pthread_mutex_destroy(mutex) ((void)(mutex))

typedef HANDLE pthread_t;

typedef struct {
  void *(*run)(void *);
  void *arg;
} ThreadStart;

static unsigned __stdcall thread_main(void *opaque) {
  const ThreadStart start = *(ThreadStart *)opaque;
  free(opaque);
  start.run(start.arg);
  return 0;
}

static inline int thread_create(pthread_t *thread, void *(*run)(void *),
                                void *arg) {
  ThreadStart *start = malloc(sizeof(*start));
  if (start == NULL)
    return 1;
  *start = (ThreadStart){run, arg};
  *thread = (HANDLE)_beginthreadex(NULL, 0, thread_main, start, 0, NULL);
  if (*thread != NULL)
    return 0;
  free(start);
  return 1;
}

static inline void thread_join(pthread_t thread) {
  WaitForSingleObject(thread, INFINITE);
  CloseHandle(thread);
}

#define pthread_create(thread, attr, run, arg) thread_create(thread, run, arg)
#define pthread_join(thread, result) thread_join(thread)

// System32 only, so a DLL beside the program cannot pose as the driver.
#define dlopen(name, flags)                                                    \
  ((void *)LoadLibraryExA(name, NULL, LOAD_LIBRARY_SEARCH_SYSTEM32))
#define dlsym(library, name) ((void *)GetProcAddress(library, name))
#define dlclose FreeLibrary

static inline const char *dlerror(void) {
  static _Thread_local char text[32];
  snprintf(text, sizeof(text), "Windows error %lu", GetLastError());
  return text;
}

#endif

#endif // GEOZL_GPU_PLATFORM_H
