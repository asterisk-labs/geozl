import math
import warnings
from typing import TYPE_CHECKING, Any, SupportsIndex

import numpy as np
from numpy.typing import ArrayLike

from ._chain import Chain, candidates
from ._chain_codecs import (
    Codec,
    Nodata,
    Number,
    QuantLinear,
    QuantLog,
    QuantSqrt,
    plain_number,
    whole_number,
)
from ._coeffs import CoeffVectors, _pack_coeffs
from ._dtype import contiguous, dtype_code, refuse_object, refuse_padding, unmasked_array
from ._error import GeoZLError, refusal
from ._ffi import _load_lib_full, _ptr, ffi

if TYPE_CHECKING:
    # Only the type checker reads it, so typing_extensions is no dependency.
    from typing_extensions import Buffer
else:
    # typing.get_type_hints resolves it at run time; Python 3.11 has none.
    try:
        from collections.abc import Buffer
    except ImportError:
        Buffer = Any

# An OpenZL numeric stream is 1, 2, 4 or 8 bytes per element.
_ELT_WIDTHS = frozenset((1, 2, 4, 8))

Error = Number | str | QuantLinear | QuantLog | QuantSqrt | None


def _is_native(dt: np.dtype) -> bool:
    return dt.byteorder in ("=", "|") or dt.newbyteorder("=") == dt


def _as_tile(tile: ArrayLike, codecs: tuple[Codec, ...]) -> tuple[np.ndarray, int]:
    """Return a tile as C reads it, with its dtype code.

    A dtype that C does not know, such as bool or complex64, goes as the unsigned
    integer of its size. That is right for the codecs that only move bits.
    """
    arr = contiguous(unmasked_array(
        tile, "Fill them with tile.filled(value) and put Nodata(value) in the chain, "
              "or give nodata to geozl.profile"))
    refuse_object(arr.dtype)
    if not _is_native(arr.dtype):
        raise ValueError(f"dtype {arr.dtype} is not native byte order; the "
                         f"kernels read native, byte-swap it first")
    elt = arr.dtype.itemsize
    if elt not in _ELT_WIDTHS:
        raise ValueError(f"dtype {arr.dtype} is {elt} bytes per element, an "
                         f"OpenZL numeric stream is 1, 2, 4 or 8")
    refuse_padding(arr.dtype)
    code = dtype_code(arr.dtype)
    if code is None:
        for codec in codecs:
            if codec._reads_values:
                raise ValueError(f"{type(codec).__name__} does not take samples of "
                                 f"dtype {arr.dtype}")
        arr = arr.view(f"u{elt}")
        code = dtype_code(arr.dtype)
        assert code is not None
    return arr, code


def _flag(value: Any, name: str) -> bool:
    if not isinstance(value, (bool, np.bool_)):
        raise TypeError(f"{name} must be a boolean")
    return bool(value)


def _short(codecs: tuple[Codec, ...]) -> str:
    """Return the codecs as the table shows them, without ``geozl.``."""
    return ", ".join(codec._short() for codec in codecs)


class ProfileResults(list[dict[str, Any]]):
    """Profile rows with the input and benchmark settings used to make them.

    ``geozl.profile`` returns one. The type is exported for ``isinstance`` and
    annotations, and calling it raises ``TypeError``.
    """

    shape: tuple[int, ...]
    dtype: np.dtype
    raw_bytes: int
    reps: int
    _front: tuple[Codec, ...]

    def __init__(self, *args: Any, **kwargs: Any) -> None:
        raise TypeError("geozl.ProfileResults is returned by geozl.profile and "
                        "cannot be created directly")

    @classmethod
    def _new(cls, *, shape: tuple[int, ...], dtype: np.dtype, raw_bytes: int,
             reps: int, front: tuple[Codec, ...]) -> "ProfileResults":
        rows = list.__new__(cls)
        rows.shape = shape
        rows.dtype = dtype
        rows.raw_bytes = raw_bytes
        rows.reps = reps
        rows._front = front
        return rows

    def __str__(self) -> str:
        axes = {
            1: "samples",
            2: "rows, columns",
            3: "bands, rows, columns",
        }.get(len(self.shape), "..., bands, rows, columns")
        lines = [
            "input",
            f"  shape    {self.shape}  [{axes}]",
            f"  dtype    {self.dtype}  [{self.dtype.itemsize} bytes/sample]",
            f"  raw      {self.raw_bytes / 1e6:.2f} MB",
            f"  profile  {self.reps} {'rep' if self.reps == 1 else 'reps'}",
            "",
        ]
        if not self:
            lines.append("no rows")
            return "\n".join(lines)

        # Rows added from another profile can start with other codecs.
        front = self._front
        if any(row["chain"][:len(front)] != front for row in self):
            front = ()
        title = f"chain  {_short(front)}, ..." if front else "chain"
        names = [_short(row["chain"][len(front):]) for row in self]
        width = max(map(len, [title, *names]))
        lines.append(f"{title:{width}} {'ratio':>6} {'enc MB/s':>9} {'dec MB/s':>9} "
                     f"{'shan%':>6} {'gpu':>4}")
        for name, row in zip(names, self, strict=True):
            lines.append(
                f"{name:{width}} {row['ratio']:6.2f} {row['encode_mbps']:9.1f} "
                f"{row['decode_mbps']:9.1f} {row['shannon_pct']:6.0f} "
                f"{'yes' if row['gpu'] else '':>4}".rstrip())
        return "\n".join(lines)


def compress(tile: ArrayLike, chain: Chain, *,
             coeffs: CoeffVectors | None = None) -> bytes:
    """Compress ``tile`` with a chain and return the frame bytes.

    One chain serves tiles of different shapes. The rows, the columns and the bands come
    from the shape of ``tile``, so a flat one has no row above for ``Planar()``. A
    quantizer reads each tile to choose its steps. It gives NaN back as NaN and refuses
    an infinity that ``Nodata()`` does not mark.

    ``coeffs`` attaches numeric vectors to this frame. Read them back with
    ``geozl.coeffs``; geozl does not assign meaning to them.
    """
    if not isinstance(chain, Chain):
        raise TypeError(f"chain must come from geozl.chain, got {chain!r}")
    blob = b"" if coeffs is None else _pack_coeffs(coeffs)
    lib = _load_lib_full()
    arr, code = _as_tile(tile, chain)
    codecs = chain._to_c(arr.dtype)

    cap = int(lib.geozl_2d_compress_bound_c(arr.nbytes, len(blob)))
    if cap == 0:
        raise ValueError(f"a tile of {arr.nbytes} bytes has no frame size "
                         f"bound")
    dst = np.empty(cap, np.uint8)
    out_size = ffi.new("size_t*")
    err = ffi.new("char[]", 256)
    rc = lib.geozl_2d_compress_c(
        codecs, len(chain), code, ffi.new("size_t[]", arr.shape), arr.ndim, _ptr(arr),
        blob or ffi.NULL, len(blob), _ptr(dst), cap, out_size, err, len(err))
    if rc != 0:
        reason = ffi.string(err).decode("utf-8", "replace")
        raise refusal(f"geozl.compress failed: {reason} (ZL error code {rc})", rc)
    return dst[:out_size[0]].tobytes()


def show_notice(notice: Any, stacklevel: int = 3) -> None:
    """Show what geozl_legacy_notice returned as a warning at the caller's line."""
    if notice != ffi.NULL:
        warnings.warn(ffi.string(notice).decode("ascii"), FutureWarning,
                      stacklevel)


def decompress(frame: "Buffer", *, verify: bool | np.bool_ = True,
               max_output_size: Number | None = None,
               ) -> np.ndarray:
    """Decompress a frame into a flat ``uint8`` array.

    Restore the dtype and shape with ``.view(dtype).reshape(shape)``. Set
    ``verify=False`` to skip checksum verification.

    ``max_output_size`` limits the frame's declared final output. OpenZL may
    allocate additional memory for intermediate streams while decoding.

    A frame of a retired codec decodes with a ``FutureWarning``. GeoZL 1.0 will
    not read it, so compress its tile again.
    """
    verify = _flag(verify, "verify")
    lib = _load_lib_full()
    buf = np.frombuffer(frame, np.uint8)
    size = ffi.new("size_t*")
    rc = lib.geozl_2d_frame_dsize_c(_ptr(buf), buf.size, size)
    if rc != 0:
        raise GeoZLError(f"geozl.decompress: unreadable frame (ZL error code "
                         f"{rc})", rc)
    dsize = int(size[0])
    if max_output_size is not None:
        try:
            valid_limit = (not isinstance(max_output_size, (bool, np.bool_)) and
                           math.isfinite(max_output_size) and
                           max_output_size >= 0)
        except (TypeError, OverflowError):
            valid_limit = False
        if not valid_limit:
            raise ValueError("max_output_size must be a finite, non-negative number")
        if dsize > max_output_size:
            raise ValueError(
                f"geozl.decompress: the frame declares {dsize} bytes of output, "
                f"above the {max_output_size} allowed"
            )
    # Numeric output must be 8-byte aligned; a uint64 backing store guarantees
    # it. An empty frame still gets one byte, so the pointer is never NULL.
    capacity = dsize or 1
    out = np.empty((capacity + 7) // 8, np.uint64).view(np.uint8)[:capacity]
    out_size = ffi.new("size_t*")
    err_ctx = ffi.new("char[]", 256)
    rc = lib.geozl_2d_decompress_c(_ptr(buf), buf.size, _ptr(out), out.size,
                                   out_size, int(verify), err_ctx,
                                   len(err_ctx))
    notice = lib.geozl_legacy_notice()
    if rc != 0:
        reason = ffi.string(err_ctx).decode("utf-8", "replace")
        raise GeoZLError(f"geozl.decompress failed: {reason} (ZL error code "
                         f"{rc})", rc)
    if out_size[0] != dsize:
        raise GeoZLError(f"geozl.decompress: the frame held {out_size[0]} bytes, "
                         f"not {dsize}")
    show_notice(notice)
    return out[:dsize]


def _mbps(nbytes: int, seconds: float) -> float:
    """Return MB/s, or infinity when the timer reports no elapsed time."""
    return math.inf if seconds <= 0.0 else nbytes / seconds / 1e6


def _order0_bits(arr: np.ndarray) -> float:
    b = np.frombuffer(arr.tobytes(), np.uint8)
    counts = np.bincount(b, minlength=256).astype(np.float64)
    p = counts[counts > 0] / b.size
    return float(-(p * np.log2(p)).sum())


def _quantizer(error: Error) -> tuple[Codec, ...]:
    """Return the quantizer that an error asks for, or nothing for a lossless one."""
    if error is None:
        return ()
    if isinstance(error, (QuantLinear, QuantLog, QuantSqrt)):
        return (error,)
    if isinstance(error, str):
        return (QuantLog(error),)
    bound = plain_number(error, "error")
    return () if bound == 0 else (QuantLinear(bound),)


def profile(tile: ArrayLike, *, full: bool | np.bool_ = False, error: Error = None,
            nodata: Any = None, reps: SupportsIndex = 5,
            verify: bool | np.bool_ = False) -> ProfileResults:
    """Try the chains that suit ``tile`` and sort them by compression ratio.

    By default it tries the usual endings, alone and after ``Planar()``, from the row
    above and from the previous band. A tile of one axis gets ``Delta()`` in its place.
    ``full=True`` tries the other predictors too.

    ``error`` puts a quantizer in front of every chain. ``2`` is ``QuantLinear(2)``,
    ``"1%"`` is ``QuantLog("1%")``, and any of the three can be given as it is.
    ``nodata`` puts a ``Nodata`` before that.

    Each row has a ``chain`` that is ready for ``geozl.compress``, with ``bytes``,
    ``ratio``, ``encode_mbps``, ``decode_mbps``, ``shannon_pct`` and ``gpu``, which
    is true when ``GpuDecoder`` opens its frames on the GPU. ``verify`` controls
    checksum checks during decode timing; the frames always include checksums.
    """
    full = _flag(full, "full")
    verify = _flag(verify, "verify")
    reps = whole_number(reps, "reps", 1)
    front = (() if nodata is None else (Nodata(nodata),)) + _quantizer(error)
    lib = _load_lib_full()
    arr, code = _as_tile(tile, front)
    raw = arr.nbytes
    ideal = raw * _order0_bits(arr) / 8.0

    rows = ProfileResults._new(shape=arr.shape, dtype=np.asarray(tile).dtype,
                               raw_bytes=raw, reps=reps, front=front)
    shape = ffi.new("size_t[]", arr.shape)
    failure = None
    for candidate in candidates(full, code, arr.shape):
        chain = Chain(front + candidate)
        codecs = chain._to_c(arr.dtype)
        comp = ffi.new("size_t*")
        enc = ffi.new("double*")
        dec = ffi.new("double*")
        err = ffi.new("char[]", 256)
        # With checksums, so "bytes" is the size of the frame that compress writes.
        rc = lib.geozl_2d_bench_c(
            codecs, len(chain), code, shape, arr.ndim, _ptr(arr), reps, 1, int(verify),
            comp, enc, dec, err, len(err))
        if rc != 0:
            if failure is None:
                reason = ffi.string(err).decode("utf-8", "replace")
                failure = (f"{reason} (ZL error code {rc})", rc)
            continue
        size = int(comp[0])
        rows.append({
            "chain": chain,
            "bytes": size,
            "ratio": raw / size,
            "encode_mbps": _mbps(raw, enc[0]),
            "decode_mbps": _mbps(raw, dec[0]),
            "shannon_pct": 100.0 * ideal / size,
            "gpu": bool(lib.geozl_2d_chain_on_gpu_c(codecs, len(chain), code)),
        })
    if failure is not None and not rows:
        raise refusal(f"geozl.profile failed: {failure[0]}", failure[1])
    rows.sort(key=lambda r: r["ratio"], reverse=True)
    return rows
