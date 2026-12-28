import threading
from collections.abc import Sequence
from typing import Any, NoReturn

import numpy as np
from numpy.typing import DTypeLike

from ._2d import decompress as _host_decompress
from ._2d import show_notice
from ._error import GeoZLError
from ._ffi import _load_lib_full, _ptr, ffi

# These device types use the DLPack values from geozl/gpu.h.
_DEVICES = {"cuda": 2, "vulkan": 7, "metal": 8, "hip": 10}
_ROW = 1 << 31  # Keep each copy's width below the uint32 limit.
_SAMPLES = (1 << 32) - 1  # Largest sample count one call can address.


def _whole(value: Any, name: str, low: int) -> int:
    if isinstance(value, (bool, np.bool_)) or not isinstance(value, (int, np.integer)):
        raise TypeError(f"{name} must be a whole number")
    if value < low:
        raise ValueError(f"{name} must be at least {low}")
    return int(value)


def _error(err: Any) -> str:
    return ffi.string(err).decode("utf-8", "replace")


class GpuDecoder:
    """Decode frames on a GPU and return flat NumPy arrays.

    Choose ``"vulkan"``, ``"cuda"``, ``"hip"`` or ``"metal"`` with ``device``
    and select a device with ``index``. Vulkan can reach supported integrated and
    discrete GPUs. Frames without a GPU path decode on up to ``threads`` host
    threads before their samples are copied to the device.

    Reuse the decoder across calls to keep its device resources. Each GPU
    batch is limited by ``max_batch_bytes``. Larger requests split at frame
    boundaries, while a frame over the limit raises ``ValueError``. GPU
    batches are serialized when several threads use this decoder.
    """

    __slots__ = ("device", "index", "_gpu", "_memory", "_memory_bytes",
                 "_max", "_verify", "_lock", "_lib")

    def __init__(self, device: str = "vulkan", index: int = 0, *,
                 threads: int = 1, max_batch_bytes: int = 256 << 20,
                 verify: bool = True) -> None:
        if device not in _DEVICES:
            raise ValueError("device must be cuda, hip, metal or vulkan, got "
                             f"{device!r}")
        if not isinstance(verify, (bool, np.bool_)):
            raise TypeError("verify must be a boolean")
        self._verify = bool(verify)
        self.device = device
        self.index = _whole(index, "index", 0)
        threads = _whole(threads, "threads", 1)
        self._max = _whole(max_batch_bytes, "max_batch_bytes", 1)
        self._lib = _load_lib_full()
        self._gpu = ffi.NULL
        self._memory = ffi.NULL
        self._memory_bytes = 0
        self._lock = threading.Lock()
        if not self._lib.geozl_gpu_available(_DEVICES[device]):
            raise GeoZLError(f"libgeozl was built without {device} support")
        err = ffi.new("char[]", 512)
        gpu = self._lib.geozl_gpu_create(_DEVICES[device], self.index, threads,
                                         self._max, int(verify), err, len(err))
        if gpu == ffi.NULL:
            raise GeoZLError(f"geozl.GpuDecoder could not open {device} device "
                             f"{self.index}. {_error(err)}")
        self._gpu = gpu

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
        """Wait for queued work, then release the device and its memory."""
        with self._lock:
            # Finish any queued CUDA writes before freeing their target.
            if self._gpu != ffi.NULL:
                self._lib.geozl_gpu_synchronize(self._gpu, ffi.NULL, 0)
            if self._memory != ffi.NULL:
                self._lib.geozl_gpu_free(self._memory)
                self._memory = ffi.NULL
                self._memory_bytes = 0
            if self._gpu != ffi.NULL:
                self._lib.geozl_gpu_destroy(self._gpu)
                self._gpu = ffi.NULL

    def decompress(self, frames: Sequence[Any],
                   dtype: DTypeLike) -> list[np.ndarray]:
        """Decode each frame into a flat array of ``dtype``.

        Use the dtype saved with the frame and restore its shape with
        ``reshape``. If a nonempty frame's byte count fits ``dtype`` but its
        samples have another width, decoding raises ``GeoZLError``. The size
        check cannot detect that mismatch in advance. Arrays in one batch
        share a host buffer.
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
        out: list[np.ndarray] = [np.empty(0, dt)] * len(buffers)
        # OpenZL handles empty output and checks checksums when requested.
        for i in (i for i, n in enumerate(sizes) if n == 0):
            out[i] = _host_decompress(buffers[i], verify=self._verify).view(dt)
        todo = [i for i, n in enumerate(sizes) if n > 0]
        with self._lock:
            if self._gpu == ffi.NULL:
                raise ValueError("geozl.GpuDecoder is closed")
            start = 0
            while start < len(todo):
                end, total = start, 0
                while (end < len(todo) and total + sizes[todo[end]] <= self._max
                       and (total + sizes[todo[end]]) // dt.itemsize <= _SAMPLES):
                    total += sizes[todo[end]]
                    end += 1
                batch = todo[start:end]
                views = self._batch([buffers[i] for i in batch],
                                    [sizes[i] for i in batch], total, dt)
                for i, view in zip(batch, views, strict=True):
                    out[i] = view
                start = end
        return out

    def _batch(self, buffers: list[np.ndarray], sizes: list[int], total: int,
               dt: np.dtype) -> list[np.ndarray]:
        # A uint64 backing array aligns every typed view in this batch.
        host = np.empty((total + 7) // 8, np.uint64).view(np.uint8)[:total]
        views, offsets = [], []
        offset = 0
        for n in sizes:
            offsets.append(offset)
            views.append(host[offset:offset + n].view(dt))
            offset += n
        err = ffi.new("char[]", 512)
        if self._memory_bytes < total:
            if self._memory != ffi.NULL:
                self._lib.geozl_gpu_free(self._memory)
                self._memory, self._memory_bytes = ffi.NULL, 0
            memory = self._lib.geozl_gpu_alloc(self._gpu, total, err, len(err))
            if memory == ffi.NULL:
                raise GeoZLError(f"geozl.GpuDecoder could not allocate device "
                                 f"memory. {_error(err)}")
            self._memory, self._memory_bytes = memory, total
        item = dt.itemsize
        frames = ffi.new("GeozlGpuFrame[]", len(buffers))
        pins = [_ptr(buf) for buf in buffers]
        copies = []
        for i, (buf, n) in enumerate(zip(buffers, sizes, strict=True)):
            frames[i].data = pins[i]
            frames[i].size = buf.size
            frames[i].decodedBytes = n
            for first in range(0, n // item, _ROW):
                width = min(_ROW, n // item - first)
                copies.append((i, first * item, offsets[i] + first * item, width))
        cdata = ffi.new("GeozlGpuCopy[]", max(len(copies), 1))
        for c, (frame, source, destination, width) in zip(
                cdata[0:len(copies)], copies, strict=True):
            c.frame, c.source, c.destination = frame, source, destination
            c.sourceRow = c.destinationRow = width * item
            c.sourceStep = c.destinationStep = item
            c.width, c.rows = width, 1
        target = ffi.new("GeozlGpuTarget*")
        target.memory = self._lib.geozl_gpu_pointer(self._memory)
        target.bytes = total
        failed = (
            self._lib.geozl_gpu_decode(self._gpu, frames, len(buffers), cdata,
                                       len(copies), item, item, target,
                                       ffi.NULL, ffi.NULL, err, len(err)) != 0
            or self._lib.geozl_gpu_download(self._gpu, self._memory, 0,
                                            _ptr(host), total, err, len(err)) != 0)
        notice = self._lib.geozl_legacy_notice()
        if failed:
            raise GeoZLError(f"geozl.GpuDecoder could not finish the batch. "
                             f"{_error(err)}")
        show_notice(notice, stacklevel=4)
        return views
