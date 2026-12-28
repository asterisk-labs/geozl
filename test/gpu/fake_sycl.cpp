// A stand-in for Intel's SYCL library. Its classes have the names and the
// members of SYCL 8 or 9, so the compiler gives them the same ABI.

#include "fake_sycl.h"

#include <memory>
#include <stdexcept>

static Fake *fake;

namespace sycl {
inline namespace _V1 {

enum class backend : char { opencl = 1, ext_oneapi_level_zero = 2 };

namespace ext {
namespace oneapi {
namespace experimental {
enum class queue_state { executing, recording };
}
} // namespace oneapi
} // namespace ext

namespace detail {
struct code_location {
  const char *file;
  const char *function;
  unsigned long line;
  unsigned long column;
};

struct context_impl {
  context_impl() { ++fake->live; }
  ~context_impl() { --fake->live; }
};
struct device_impl {
  device_impl() { ++fake->live; }
  ~device_impl() { --fake->live; }
};
struct queue_impl;
} // namespace detail

class FAKE_EXPORT context {
public:
  explicit context(std::shared_ptr<detail::context_impl> given)
      : impl(std::move(given)) {}

private:
  uintptr_t getNative() const;
  std::shared_ptr<detail::context_impl> impl;
};

// SYCL 9 gives a pointer that nobody owns, in a class with its own copy.
class FAKE_EXPORT device {
public:
#if FAKE_SYCL == 8
  explicit device(std::shared_ptr<detail::device_impl> given)
      : impl(std::move(given)) {}
#else
  explicit device(const std::shared_ptr<detail::device_impl> &given)
      : impl(given.get()) {}
  device(const device &other);
#endif

private:
  uintptr_t getNative() const;
#if FAKE_SYCL == 8
  std::shared_ptr<detail::device_impl> impl;
#else
  detail::device_impl *impl;
#endif
};

class FAKE_EXPORT queue {
public:
  explicit queue(std::shared_ptr<detail::queue_impl> given)
      : impl(std::move(given)) {}
  queue(const queue &other) = default;
  backend get_backend() const noexcept;
  context get_context() const;
  device get_device() const;
  ext::oneapi::experimental::queue_state ext_oneapi_get_state() const;
  void wait_proxy(const detail::code_location &where);
  long uses(int member) const;

private:
  std::shared_ptr<detail::queue_impl> impl;
};

struct detail::queue_impl {
  std::shared_ptr<context_impl> context{new context_impl};
  std::shared_ptr<device_impl> device = std::make_shared<device_impl>();
  queue_impl() { ++fake->live; }
  ~queue_impl() {
    --fake->live;
    fake_call(fake, "~queue");
  }
};

uintptr_t context::getNative() const { return impl ? FAKE_CONTEXT : 0; }
uintptr_t device::getNative() const { return impl ? FAKE_DEVICE : 0; }
#if FAKE_SYCL != 8
device::device(const device &other) : impl(other.impl) {}
#endif

backend queue::get_backend() const noexcept {
  return fake->opencl ? backend::opencl : backend::ext_oneapi_level_zero;
}
context queue::get_context() const { return context(impl->context); }
device queue::get_device() const { return device(impl->device); }

ext::oneapi::experimental::queue_state queue::ext_oneapi_get_state() const {
  using ext::oneapi::experimental::queue_state;
  return fake->recording ? queue_state::recording : queue_state::executing;
}

void queue::wait_proxy(const detail::code_location &where) {
  if (fake->recording || fake->lost)
    throw std::runtime_error("the queue cannot wait");
  if (where.file != nullptr || where.line != 0)
    ++fake->wrong;
  fake_call(fake, "wait");
}

long queue::uses(int member) const {
  return member == 0   ? impl.use_count()
         : member == 1 ? impl->context.use_count()
                       : impl->device.use_count();
}

} // namespace _V1
} // namespace sycl

extern "C" {
FAKE_EXPORT void fake_start(Fake *state) { fake = state; }

FAKE_EXPORT void *fake_queue_create(void) {
  return new sycl::queue(std::make_shared<sycl::detail::queue_impl>());
}

FAKE_EXPORT void fake_queue_destroy(void *queue) {
  delete static_cast<sycl::queue *>(queue);
}

// References to the queue, its context or its device.
FAKE_EXPORT long fake_queue_uses(const void *queue, int member) {
  return static_cast<const sycl::queue *>(queue)->uses(member);
}
}
