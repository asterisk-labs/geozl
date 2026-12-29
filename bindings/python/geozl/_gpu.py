import atexit
import re
import sys
import threading
import weakref
from collections.abc import Sequence
from typing import Any, NoReturn

import numpy as np
from numpy.typing import DTypeLike

from ._2d import decompress as _host_decompress
from ._2d import show_notice
from ._chain_codecs import whole_number
from ._error import GeoZLError
from ._ffi import _load_lib_full, _ptr, ffi
from ._gpu_array import SYCL, CardPixels, GpuArray, HostPixels, download, error_text

# These device types use the DLPack values from geozl/gpu.h.
_DEVICES = {"cuda": 2, "vulkan": 7, "metal": 8, "hip": 10}
# Frameworks read the memory of these through DLPack, so their pixels stay on the
# card. Those of the others come to host memory.
_ON_CARD = frozenset(("cuda", "metal", "hip"))
_ROW = 1 << 31  # Keep each copy's width below the uint32 limit.
_SAMPLES = (1 << 32) - 1  # Largest sample count one call can address.
_ALIGN = 256  # Where DLPack wants an array to start.
_BLOCKS = 32  # The most a decoder keeps, so that the search for a free one stays short.
_SIZE_MAX = 2**64 - 1


class GpuDecoder:
    """Decode frames on a GPU into arrays for PyTorch and other frameworks.

    Choose ``"vulkan"``, ``"cuda"``, ``"hip"`` or ``"metal"`` with ``device``
    and select a device with ``index``. The default is ``"metal"`` on a Mac and
    ``"vulkan"`` elsewhere, which can reach supported integrated and discrete
    GPUs. Frames without a GPU path decode on up to ``threads`` host threads
    before their samples are copied to the device.

    Reuse the decoder across calls to keep its device resources. Each GPU
    batch decodes up to ``max_batch_bytes``. Larger requests split at frame
    boundaries, while a frame over the limit raises ``ValueError``. The arrays
    of every batch stay on the card, or in host memory with Vulkan, so the whole
    request has to fit there. GPU batches are serialized when several threads
    use this decoder.

    With CUDA and HIP the decoder reuses the memory of arrays that are gone. It
    keeps up to about twice ``max_batch_bytes``, and always the memory of the
    last two batches, until it closes. In a loop, make ``max_batch_bytes`` at
    least the size of a request.

    For PyTorch on Intel, pass ``torch.xpu.current_stream().sycl_queue`` as
    ``sycl_queue``. The decoder opens that GPU with Vulkan and leaves its
    arrays on the card. Keep the queue alive until the decoder closes. GeoZL
    waits only for this queue before it frees the arrays, so keep those that
    another stream reads until that work has ended.
    """

    __slots__ = ("device", "index", "_gpu", "_memory", "_memory_bytes", "_blocks",
                 "_max", "_verify", "_lock", "_lib", "_queue", "__weakref__")

    def __init__(self, device: str | None = None, index: int | np.integer = 0, *,
                 threads: int | np.integer = 1,
                 max_batch_bytes: int | np.integer = 256 << 20,
                 verify: bool | np.bool_ = True,
                 sycl_queue: int | np.integer | None = None) -> None:
        if device is None:
            on_metal = sys.platform == "darwin" and sycl_queue is None
            device = "metal" if on_metal else "vulkan"
        if device not in _DEVICES:
            raise ValueError("device must be cuda, hip, metal or vulkan, got "
                             f"{device!r}")
        if not isinstance(verify, (bool, np.bool_)):
            raise TypeError("verify must be a boolean")
        self._verify = bool(verify)
        self.device = device
        self.index = whole_number(index, "index", 0)
        threads = whole_number(threads, "threads", 1, _SIZE_MAX)
        self._max = whole_number(max_batch_bytes, "max_batch_bytes", 1, _SIZE_MAX)
        self._queue = ffi.NULL
        if sycl_queue is not None:
            if device != "vulkan" or self.index != 0:
                raise ValueError("sycl_queue needs the vulkan device and finds its index")
            self._queue = ffi.cast(
                "void*", whole_number(sycl_queue, "sycl_queue", 1, _SIZE_MAX))
        self._lib = _load_lib_full()
        self._gpu = ffi.NULL
        self._memory = ffi.NULL
        self._memory_bytes = 0
        self._blocks: list[tuple[Any, int, weakref.ref[Any]]] = []
        self._lock = threading.Lock()
        if not self._lib.geozl_gpu_available(_DEVICES[device]):
            raise GeoZLError(f"libgeozl was built without {device} support")
        err = ffi.new("char[]", 512)
        if self._queue != ffi.NULL:
            self.index = self._lib.geozl_gpu_sycl_device(self._queue, err, len(err))
            if self.index < 0:
                raise GeoZLError("geozl.GpuDecoder could not find the GPU of "
                                 f"sycl_queue. {error_text(err)}")
        gpu = self._lib.geozl_gpu_create(_DEVICES[device], self.index, threads,
                                         self._max, int(verify), err, len(err))
        if gpu == ffi.NULL:
            raise GeoZLError(f"geozl.GpuDecoder could not open {device} device "
                             f"{self.index}. {error_text(err)}")
        self._gpu = gpu
        if device == "vulkan":
            _vulkan.add(self)

    def __repr__(self) -> str:
        state = "closed" if self._gpu == ffi.NULL else "open"
        return f"<geozl.GpuDecoder {self.device} {self.index}, {state}>"

    def __enter__(self) -> "GpuDecoder":
        return self

    def __exit__(self, *exc: object) -> None:
        self.close()

    def __reduce__(self) -> NoReturn:
        raise TypeError("geozl.GpuDecoder cannot be copied or pickled. "
                        "Open another one")

    def __del__(self) -> None:
        try:
            self.close()
        except AttributeError:  # Construction failed before the lock existed.
            pass

    def close(self) -> None:
        """Wait for queued work, then release the device.

        The arrays that ``decompress`` returned stay valid.
        """
        with self._lock:
            self._free_staging()
            self._blocks.clear()
            # After a Ctrl+C in this call, __del__ closes again.
            gpu, self._gpu = self._gpu, ffi.NULL
            if gpu != ffi.NULL:
                self._lib.geozl_gpu_destroy(gpu)

    def decompress(self, frames: Sequence[Any],
                   dtype: DTypeLike) -> list[GpuArray]:
        """Decode each frame into a flat ``GpuArray`` of ``dtype``.

        Give it to ``torch.from_dlpack`` or to another framework and restore
        the shape there. The decode has finished when this returns.

        Use the dtype saved with the frame. If a nonempty frame's byte count
        fits ``dtype`` but its samples have another width, decoding raises
        ``GeoZLError``. The size check cannot detect that mismatch in advance.
        """
        dt = np.dtype(dtype)
        if dt.kind not in "biuf" or dt.itemsize not in (1, 2, 4, 8):
            raise ValueError(f"dtype must be a boolean, integer or floating "
                             f"point with 1, 2, 4 or 8 "
                             f"bytes per sample, got {dt}")
        if not dt.isnative:
            raise ValueError(f"dtype {dt} must use native byte order")
        if isinstance(frames, (bytes, bytearray, memoryview, np.ndarray)):
            raise TypeError("frames must be a sequence, not a single frame")
        size = ffi.new("size_t*")
        buffers, sizes = [], []
        for i, frame in enumerate(frames):
            buf = np.frombuffer(frame, np.uint8)
            rc = self._lib.geozl_2d_frame_dsize_c(_ptr(buf), buf.size, size)
            if rc != 0:
                raise GeoZLError(f"frame {i} is unreadable "
                                 f"(ZL error code {rc})", rc)
            if size[0] % dt.itemsize != 0:
                raise ValueError(f"frame {i} has {size[0]} bytes, which is "
                                 f"not a whole number of {dt} samples")
            if size[0] > self._max:
                raise ValueError(f"frame {i} expands to {size[0]} bytes, "
                                 f"above max_batch_bytes {self._max}")
            if size[0] // dt.itemsize > _SAMPLES:
                raise ValueError(f"frame {i} exceeds the GPU address limit "
                                 f"of {_SAMPLES} samples")
            buffers.append(buf)
            sizes.append(int(size[0]))
        # OpenZL handles empty output and checks checksums when requested.
        for buf, n in zip(buffers, sizes, strict=True):
            if n == 0:
                _host_decompress(buf, verify=self._verify)
        out: list[GpuArray] = []
        with self._lock:
            if self._gpu == ffi.NULL:
                raise ValueError("geozl.GpuDecoder is closed")
            while len(out) < len(buffers):
                first = len(out)
                offsets = self._layout(sizes, first, dt.itemsize)
                last = first + len(offsets)
                out += self._batch(first, buffers[first:last], sizes[first:last],
                                   offsets, dt)
        return out

    def _layout(self, sizes: list[int], first: int, item: int) -> list[int]:
        """Place the frames from ``first`` on in a batch, as many as fit."""
        offsets: list[int] = []
        end = decoded = 0
        for i in range(first, len(sizes)):
            offset = -(-end // _ALIGN) * _ALIGN
            end = offset + sizes[i]
            decoded += sizes[i]
            if offsets and (decoded > self._max or end // item > _SAMPLES):
                break
            offsets.append(offset)
        return offsets

    def _batch(self, first: int, buffers: list[np.ndarray], sizes: list[int],
               offsets: list[int], dt: np.dtype) -> list[GpuArray]:
        total = offsets[-1] + sizes[-1]
        todo = [(i, *frame) for i, frame in
                enumerate(zip(buffers, sizes, offsets, strict=True), first)
                if frame[1] > 0]
        pixels: CardPixels | HostPixels
        if self._queue != ffi.NULL or self.device in _ON_CARD:
            memory, pixels = self._take(total)
            notice = self._decode(memory, total, todo, dt.itemsize)
        else:
            if self._memory_bytes < total:
                self._free_staging()
                self._memory, self._memory_bytes = self._alloc(total), total
            notice = self._decode(self._memory, total, todo, dt.itemsize)
            host = np.empty(total + _ALIGN, np.uint8)
            host = host[-host.ctypes.data % _ALIGN:][:total]
            download(self._memory, 0, host)
            pixels = HostPixels(host)
        show_notice(notice, stacklevel=4)
        return [GpuArray(dt, n // dt.itemsize, pixels, offset)
                for n, offset in zip(sizes, offsets, strict=True)]

    def _take(self, size: int) -> tuple[Any, CardPixels]:
        """Return memory for a batch, and the pixels that say whether it is in use.

        PyTorch keeps what GeoZL gives back to the driver, so a loop that takes new
        memory for each batch can run out of it.
        """
        idle = self._lib.geozl_gpu_idle
        # In a block much larger than the batch, a small array would hold all of it.
        block = min((block for block in self._blocks if size <= block[1] <= 4 * size
                     and block[2]() is None and idle(block[0])),
                    key=lambda block: block[1], default=None)
        if block is None:
            memory = self._alloc(size)
            # cffi unloads a library with its last reference, so this one holds it.
            # In a cycle, ffi.gc could free it before a __del__ that still reads the array.
            lib = self._lib
            free = weakref.finalize(memory, lambda address: lib.geozl_gpu_free(address),
                                    ffi.cast("GeozlGpuMemory*", memory))
            free.atexit = False  # type: ignore[misc]  # A daemon thread may still use it.
        else:
            self._blocks.remove(block)
            memory, size, _ = block
        place = SYCL if self._queue != ffi.NULL else (_DEVICES[self.device], self.index)
        pixels = CardPixels(memory, place, f"{self.device}:{self.index}")
        # Metal and SYCL cannot tell when a framework has finished with a block, so
        # each batch gets new memory there.
        if idle(memory):
            self._blocks.append((memory, size, weakref.ref(pixels.life)))
        # Two blocks take turns in a loop that still holds the last batch.
        while len(self._blocks) > 2 and (
                len(self._blocks) > _BLOCKS
                or sum(size for _, size, _ in self._blocks) > 2 * self._max):
            del self._blocks[0]
        return memory, pixels

    def _free_staging(self) -> None:
        # weakref.finalize does nothing once Python starts to exit, and this memory
        # keeps the Vulkan device open.
        memory, self._memory, self._memory_bytes = self._memory, ffi.NULL, 0
        self._lib.geozl_gpu_free(memory)

    def _alloc(self, size: int) -> Any:
        lib, err = self._lib, ffi.new("char[]", 512)
        size = max(size, 1)
        if self._queue == ffi.NULL:
            memory = lib.geozl_gpu_alloc(self._gpu, size, err, len(err))
            if memory == ffi.NULL and self._blocks:
                # What the card lacks may be in the blocks that wait for a batch.
                self._blocks.clear()
                memory = lib.geozl_gpu_alloc(self._gpu, size, err, len(err))
        else:
            memory = lib.geozl_gpu_alloc_sycl(self._gpu, size, self._queue,
                                              ffi.new("void**"), err, len(err))
        if memory == ffi.NULL:
            raise GeoZLError(f"geozl.GpuDecoder could not allocate device "
                             f"memory. {error_text(err)}")
        return memory

    def _decode(self, memory: Any, total: int,
                todo: list[tuple[int, np.ndarray, int, int]], item: int) -> Any:
        """Decode frames and wait for the device. Each one comes with its number in
        the request, its size and its offset.

        Returns what geozl_legacy_notice says.
        """
        if not todo:
            return ffi.NULL
        frames = ffi.new("GeozlGpuFrame[]", len(todo))
        pins = [_ptr(buf) for _, buf, _, _ in todo]
        copies = []
        for i, (_, buf, n, offset) in enumerate(todo):
            frames[i].data = pins[i]
            frames[i].size = buf.size
            frames[i].decodedBytes = n
            for first in range(0, n // item, _ROW):
                width = min(_ROW, n // item - first)
                copies.append((i, first * item, offset + first * item, width))
        cdata = ffi.new("GeozlGpuCopy[]", len(copies))
        for c, (frame, source, destination, width) in zip(cdata, copies, strict=True):
            c.frame, c.source, c.destination = frame, source, destination
            c.sourceRow = c.destinationRow = width * item
            c.sourceStep = c.destinationStep = item
            c.width, c.rows = width, 1
        target = ffi.new("GeozlGpuTarget*")
        target.memory = self._lib.geozl_gpu_pointer(memory)
        target.bytes = total
        err = ffi.new("char[]", 512)
        failed = (
            self._lib.geozl_gpu_decode(self._gpu, frames, len(todo), cdata,
                                       len(copies), item, item, target,
                                       ffi.NULL, ffi.NULL, err, len(err)) != 0
            or self._lib.geozl_gpu_synchronize(self._gpu, err, len(err)) != 0)
        notice = self._lib.geozl_legacy_notice()
        if failed:
            # What was queued before the failure may still write to the memory.
            self._lib.geozl_gpu_synchronize(self._gpu, ffi.NULL, 0)
            # C numbers the frames of this batch.
            text = re.sub(r"\bframe (\d+)", lambda n: f"frame {todo[int(n[1])][0]}",
                          error_text(err), count=1)
            raise GeoZLError(f"geozl.GpuDecoder could not finish the batch. {text}")
        return notice


_vulkan: weakref.WeakSet[GpuDecoder] = weakref.WeakSet()


@atexit.register
def _close_vulkan() -> None:
    # An open Vulkan device can crash the NVIDIA driver at exit, and Python does not
    # collect a decoder that a daemon thread holds.
    for gpu in list(_vulkan):
        gpu.close()
