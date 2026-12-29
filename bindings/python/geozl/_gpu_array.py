import ctypes
from collections.abc import Callable
from functools import cache
from typing import Any, NoReturn

import numpy as np

from ._error import GeoZLError
from ._ffi import _load_lib_full, _ptr, ffi

_CPU = (1, 0)  # DLPack's device type and index of host memory.
SYCL = (14, 0)  # The same of memory that a SYCL queue reads.
_CODES = {"i": 0, "u": 1, "f": 2, "b": 6}  # DLPack's type code of a dtype.kind.


def error_text(err: Any) -> str:
    return ffi.string(err).decode("utf-8", "replace")


@cache
def _capsule() -> Callable[[Any, bool], Any]:
    """Return the function that puts a result of geozl_gpu_dlpack in a PyCapsule.

    The destructor is in C. One in Python would lose the error of a consumer
    that refuses the tensor and would not run once the interpreter ends.
    """
    lib, api = _load_lib_full(), ctypes.pythonapi
    is_valid, get_pointer = (
        ffi.cast("void*", ctypes.cast(function, ctypes.c_void_p).value)
        for function in (api.PyCapsule_IsValid, api.PyCapsule_GetPointer))
    destructor = int(ffi.cast("uintptr_t", lib.geozl_gpu_capsule_destructor(
        is_valid, get_pointer)))
    new = ctypes.PYFUNCTYPE(ctypes.py_object, ctypes.c_void_p, ctypes.c_char_p,
                            ctypes.c_void_p)(("PyCapsule_New", api))
    names = b"dltensor", b"dltensor_versioned"
    # A tensor can outlive this module, up to the end of the process.
    api.Py_IncRef(ctypes.py_object((lib, names)))

    def wrap(tensor: Any, versioned: bool) -> Any:
        return new(int(ffi.cast("uintptr_t", tensor)), names[versioned], destructor)

    return wrap


def download(memory: Any, offset: int, out: np.ndarray) -> None:
    """Copy device memory to the host, once the decode that wrote it has finished."""
    err = ffi.new("char[]", 256)
    if out.nbytes and _load_lib_full().geozl_gpu_download(
            ffi.NULL, memory, offset, _ptr(out), out.nbytes, err, len(err)):
        raise GeoZLError(f"geozl could not copy the samples to the host. {error_text(err)}")


class CardPixels:
    """The pixels of a batch in the memory of a card."""

    __slots__ = ("device", "name", "life", "_memory", "_first")

    def __init__(self, memory: Any, device: tuple[int, int], name: str) -> None:
        self.device = device
        self.name = name
        # The decoder has a weak reference to it. One to the pixels would die too soon
        # in a cycle, before a __del__ that still reads them.
        self.life = ffi.new("char*")
        self._memory = memory
        self._first: Any = None

    def is_on(self, device: tuple[int, ...]) -> bool:
        """SYCL libraries number the devices in ways of their own, so any number
        means the GPU of the queue."""
        return device == self.device or device[0] == self.device[0] == SYCL[0]

    def copy(self, offset: int, dtype: np.dtype, size: int) -> np.ndarray:
        out = np.empty(size, dtype)
        download(self._memory, offset, out)
        return out

    def share(self, offset: int, dtype: np.dtype, size: int, versioned: bool,
              copy: bool | None) -> Any:
        if copy:
            raise BufferError(f"geozl.GpuArray on {self.name} can only be copied "
                              "to the CPU")
        wrap = _capsule()
        if self._first is None:
            # The last tensor waits for the card when it goes. This one stays with
            # the arrays, so dropping each tensor in a loop does not wait.
            first = ffi.cast("DLManagedTensor*", self._export(offset, dtype, size, False))
            self._first = ffi.gc(first, lambda first: first.deleter(first))
        return wrap(self._export(offset, dtype, size, versioned), versioned)

    def _export(self, offset: int, dtype: np.dtype, size: int, versioned: bool) -> Any:
        err = ffi.new("char[]", 256)
        tensor = _load_lib_full().geozl_gpu_dlpack(
            self._memory, offset, size, _CODES[dtype.kind], 8 * dtype.itemsize,
            versioned, err, len(err))
        if tensor == ffi.NULL:
            raise BufferError(error_text(err))
        return tensor


class HostPixels:
    """The pixels of a batch in host memory, which NumPy shares."""

    __slots__ = ("_bytes",)

    device = _CPU
    name = "cpu"

    def __init__(self, pixels: np.ndarray) -> None:
        self._bytes = pixels.view(np.uint8)

    def is_on(self, device: tuple[int, ...]) -> bool:
        return device == _CPU

    def _view(self, offset: int, dtype: np.dtype, size: int) -> np.ndarray:
        return self._bytes[offset:offset + size * dtype.itemsize].view(dtype)

    def copy(self, offset: int, dtype: np.dtype, size: int) -> np.ndarray:
        return self._view(offset, dtype, size).copy()

    def share(self, offset: int, dtype: np.dtype, size: int, versioned: bool,
              copy: bool | None) -> Any:
        pixels = self._view(offset, dtype, size)
        if versioned:
            try:
                return pixels.__dlpack__(max_version=(1, 0), copy=copy)
            except TypeError:  # NumPy before 2.1 does not know them.
                pass
        return (pixels.copy() if copy else pixels).__dlpack__()


class GpuArray:
    """Flat samples of one frame from ``GpuDecoder``.

    ``torch.from_dlpack(x)`` shares the samples without a copy. They stay on the
    card with CUDA, HIP and Metal, and with ``sycl_queue`` on Intel. Without it,
    Vulkan samples come to the host, because PyTorch cannot read its buffers.
    There, ``np.from_dlpack(x)`` shares them too. ``numpy()`` copies samples to
    the host from any card.

    The arrays of a batch share one allocation. It lives until the last array or
    tensor over it is gone, also after the decoder closes.
    """

    __slots__ = ("_dtype", "_size", "_pixels", "_offset")

    def __init__(self, dtype: np.dtype, size: int, pixels: CardPixels | HostPixels,
                 offset: int) -> None:
        self._dtype = dtype
        self._size = size
        self._pixels = pixels
        self._offset = offset

    @property
    def dtype(self) -> np.dtype:
        """NumPy dtype of the samples."""
        return self._dtype

    @property
    def shape(self) -> tuple[int]:
        """The number of samples, in a tuple."""
        return (self._size,)

    @property
    def size(self) -> int:
        """Number of samples."""
        return self._size

    @property
    def nbytes(self) -> int:
        """Number of bytes that the samples take."""
        return self._size * self._dtype.itemsize

    @property
    def device(self) -> str:
        """Where the samples are, such as ``"cuda:0"`` or ``"cpu"``."""
        return self._pixels.name

    def __repr__(self) -> str:
        return f"<geozl.GpuArray {self.dtype} {self.shape} on {self.device}>"

    def __reduce__(self) -> NoReturn:
        raise TypeError("geozl.GpuArray cannot be copied or pickled. "
                        "Use the array that numpy() returns")

    def __array__(self, dtype: Any = None, copy: bool | None = None) -> NoReturn:
        raise TypeError("geozl.GpuArray does not turn into a NumPy array by "
                        "itself. Copy it to the host with numpy()")

    def numpy(self) -> np.ndarray:
        """Copy the samples to a new NumPy array.

        It does not wait for other libraries. If PyTorch wrote to the samples, call
        ``torch.mps.synchronize()`` or the ``synchronize`` of its stream before.
        """
        return self._pixels.copy(self._offset, self._dtype, self._size)

    def __dlpack_device__(self) -> tuple[int, int]:
        """Return where the samples are, as DLPack's device type and index."""
        return self._pixels.device

    def __dlpack__(self, *, stream: Any = None,
                   max_version: tuple[int, int] | None = None,
                   dl_device: tuple[int, int] | None = None,
                   copy: bool | None = None) -> Any:
        """Return a DLPack capsule, for the ``from_dlpack`` of a framework.

        Any ``stream`` can read the samples, because their decode has finished.
        ``dl_device=(1, 0)`` asks for host memory, with a copy when the samples
        are on a card.
        """
        versioned = max_version is not None and max_version[0] >= 1
        pixels, offset = self._pixels, self._offset
        if dl_device is not None and not pixels.is_on(tuple(dl_device)):
            if tuple(dl_device) != _CPU:
                raise BufferError(f"geozl.GpuArray on {self.device} can only be "
                                  "copied to the CPU")
            if copy is False:
                raise BufferError(f"geozl.GpuArray on {self.device} needs a copy "
                                  "to reach the CPU")
            # DLPack marks a copy, and NumPy does it only when the copy is its own.
            pixels, offset, copy = HostPixels(self.numpy()), 0, True
        return pixels.share(offset, self._dtype, self._size, versioned, copy)
