import math
import operator
import re
import threading
import warnings
from decimal import Decimal
from typing import TYPE_CHECKING, Any, NoReturn, SupportsIndex

import numpy as np
from numpy.typing import ArrayLike

from ._coeffs import CoeffVectors, _pack_coeffs
from ._dtype import (
    dtype_code,
    is_nan,
    nodata_bits,
    refuse_non_number,
    refuse_object,
    refuse_padding,
)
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

# Predictor priors. A name expands to {that predictor, id}; None is unbiased
# over all; "none" is the no-predictor branch alone.
PRIORS = ("planar", "med", "delta_w", "delta_n", "average", "wp_static",
          "delta_1d", "none")

# An OpenZL numeric stream is 1, 2, 4 or 8 bytes per element.
_ELT_WIDTHS = frozenset((1, 2, 4, 8))

# geozl_nodata_mode
_NODATA_NONE, _NODATA_NAN, _NODATA_VALUE = 0, 1, 2

_UINT32_MAX = 2**32 - 1
_REPS_MAX = 2**31 - 1

# Recipe names the first grid call has room for. C counts past it.
_GRID_SLOTS = 128

Error = int | float | np.integer | np.floating | str | None

_NUMBER = re.compile(r"[+-]?(?:\d+(?:\.\d*)?|\.\d+)(?:[eE][+-]?\d+)?")


def _nodata_args(arr: np.ndarray, nodata: Any) -> tuple[int, int]:
    """Return the C nodata mode and sentinel bits."""
    if nodata is None:
        if arr.dtype.kind == "f" and np.isnan(arr).any():
            return _NODATA_NAN, 0
        return _NODATA_NONE, 0
    refuse_non_number(nodata)
    if dtype_code(arr.dtype) is None:
        raise ValueError(f"nodata needs a dtype geozl knows, got {arr.dtype}")
    # as bits a NaN matches one payload, not every NaN in the raster
    if arr.dtype.kind == "f" and is_nan(nodata):
        return _NODATA_NAN, 0
    return _NODATA_VALUE, nodata_bits(nodata, arr.dtype)


def _added_codecs(nd_mode: int, error: str | None) -> str:
    """Spell the codecs that nodata and error put in front of a recipe."""
    added = "" if nd_mode == _NODATA_NONE else "nodata>"
    if error is not None and not error.startswith("WAVELET:"):
        added += f"quant_{error.partition(':')[0].lower()}>"
    return added


def _zero_recipe(error: str) -> bool:
    """Return whether a simple or canonical recipe declares zero error."""
    forms = (
        ("LINEAR:MAX_ERROR=", ""),
        ("LOG:MAX_ERROR=", "%"),
        ("SQRT:MAX_ERROR=", "N"),
    )
    for prefix, suffix in forms:
        if not error.startswith(prefix) or not error.endswith(suffix):
            continue
        end = len(error) - len(suffix)
        value = error[len(prefix):end]
        if _NUMBER.fullmatch(value):
            return Decimal(value).is_zero()
    return False


def _normalize_error(error: Error) -> str | None:
    """Expand the short Python error syntax to a codec recipe."""
    if error is None:
        return None

    if isinstance(error, (bool, np.bool_)):
        raise ValueError("error must not be a boolean")

    if isinstance(error, (int, np.integer)):
        if error < 0:
            raise ValueError(f"error must not be negative, got {error!r}")
        if error == 0:
            return None
        return f"LINEAR:MAX_ERROR={int(error)}"

    if isinstance(error, (float, np.floating)):
        if not math.isfinite(error):
            raise ValueError(f"error must be finite, got {error!r}")
        if error < 0:
            raise ValueError(f"error must not be negative, got {error!r}")
        if error == 0:
            return None
        return "LINEAR:MAX_ERROR=" + str(error)

    if not isinstance(error, str):
        raise ValueError(f"error must be a number, percentage or recipe, got "
                         f"{error!r}")
    if "\x00" in error:
        raise ValueError("error must not contain a NUL character")
    if _zero_recipe(error):
        return None
    if ":" in error:
        return error

    if error.endswith("%"):
        value = error[:-1]
        if not _NUMBER.fullmatch(value):
            raise ValueError(f"relative error must look like \"10%\", got "
                             f"{error!r}")
        amount = Decimal(value)
        if amount.is_zero():
            return None
        if amount < 0 or amount >= 100:
            raise ValueError(f"relative error must be between 0% and 100%, "
                             f"got {error!r}")
        return f"LOG:MAX_ERROR={value}%"

    raise ValueError(f"error must be a number, a percentage such as \"10%\", "
                     f"or a LINEAR, LOG, SQRT or WAVELET recipe, got "
                     f"{error!r}")


def _error_arg(error: str | None) -> Any:
    """Convert a normalized error recipe to the C argument."""
    return ffi.NULL if error is None else error.encode("utf-8")


def _is_native(dt: np.dtype) -> bool:
    return dt.byteorder in ("=", "|") or dt.newbyteorder("=") == dt


def _as_raster(tile: ArrayLike) -> tuple[np.ndarray, int]:
    arr = np.ascontiguousarray(tile)
    refuse_object(arr.dtype)
    if not _is_native(arr.dtype):
        raise ValueError(f"dtype {arr.dtype} is not native byte order; the "
                         f"kernels read native, byte-swap it first")
    elt = arr.dtype.itemsize
    if elt not in _ELT_WIDTHS:
        raise ValueError(f"dtype {arr.dtype} is {elt} bytes per element, an "
                         f"OpenZL numeric stream is 1, 2, 4 or 8")
    refuse_padding(arr.dtype)
    return arr, elt


def _integer(value: Any, name: str) -> int:
    # index() rejects values that int() would silently truncate or parse.
    if not isinstance(value, (bool, np.bool_)):
        try:
            return operator.index(value)
        except TypeError:
            pass
    raise TypeError(f"{name} must be a whole number")


def _count(value: Any, name: str) -> int:
    number = _integer(value, name)
    if not 1 <= number <= _UINT32_MAX:
        raise ValueError(f"{name} must be from 1 to {_UINT32_MAX}")
    return number


def _flag(value: Any, name: str) -> bool:
    if not isinstance(value, (bool, np.bool_)):
        raise TypeError(f"{name} must be a boolean")
    return bool(value)


def _prepare(tile: ArrayLike, width: SupportsIndex | None,
             planes: SupportsIndex | None = None) -> tuple[np.ndarray, int, int, int]:
    arr, elt = _as_raster(tile)
    if width is None:
        if arr.ndim < 2:
            raise ValueError("give width for a 1d raster")
        # an empty last axis gives 0, which C reads as one row of nothing
        cols: int = arr.shape[-1]
    else:
        cols = _count(width, "width")
    if planes is None:
        # a (B, Y, X) cube is B stacked images, anything else is one
        planes = arr.shape[0] if arr.ndim >= 3 else 1
    planes = _count(planes, "planes")
    if planes > 1:
        n = arr.size
        if not cols or n % planes or (n // planes) % cols:
            raise ValueError(
                f"{planes} planes do not split {n} elements into whole rows "
                f"of {cols}")
    return arr, cols, planes, elt


def _dtype_arg(arr: np.ndarray, error: str | None) -> int:
    """Return the dtype code required by the C API."""
    code = dtype_code(arr.dtype)
    if error is None:
        return 0 if code is None else code
    if code is None:
        raise ValueError(f"the quantizers do not support dtype {arr.dtype}")
    return code


class ProfileResults(list[dict[str, Any]]):
    """Profile rows with the input and benchmark settings used to make them.

    ``geozl.profile`` returns one. The type is exported for ``isinstance`` and
    annotations, and calling it raises ``TypeError``.
    """

    shape: tuple[int, ...]
    dtype: np.dtype
    raw_bytes: int
    width: int
    planes: int
    prior: str | None
    reps: int
    error: str | None
    _added: str

    def __init__(self, *args: Any, **kwargs: Any) -> None:
        raise TypeError("geozl.ProfileResults is returned by geozl.profile and "
                        "cannot be created directly")

    @classmethod
    def _new(cls, *, shape: tuple[int, ...], dtype: np.dtype, raw_bytes: int,
             width: int, planes: int, prior: str | None, reps: int,
             error: str | None, added: str) -> "ProfileResults":
        rows = list.__new__(cls)
        rows.shape = shape
        rows.dtype = dtype
        rows.raw_bytes = raw_bytes
        rows.width = width
        rows.planes = planes
        rows.prior = prior
        rows.reps = reps
        rows.error = error
        rows._added = added
        return rows

    def __str__(self) -> str:
        axes = {
            1: "samples",
            2: "rows, columns",
            3: "planes, rows, columns",
        }.get(len(self.shape), "planes, ..., rows, columns")
        plane_word = "plane" if self.planes == 1 else "planes"
        rep_word = "rep" if self.reps == 1 else "reps"
        if self.prior is None:
            predictors = "all predictors"
        elif self.prior == "none":
            predictors = "no predictor"
        else:
            predictors = f"{self.prior} + id"
        mode = self.error or "lossless"

        lines = [
            "input",
            f"  shape    {self.shape}  [{axes}]",
            f"  dtype    {self.dtype}  [{self.dtype.itemsize} bytes/sample]",
            f"  raw      {self.raw_bytes / 1e6:.2f} MB",
            f"  profile  {self.planes} {plane_word} · row width {self.width} · "
            f"{predictors} · {self.reps} {rep_word} · {mode}",
            "",
        ]
        if not self:
            lines.append("no compatible graphs")
            return "\n".join(lines)

        graph_width = 32
        title = f"graph  {self._added}..." if self._added else "graph"
        lines.append(
            f"{title:{graph_width}} {'ratio':>6} {'enc MB/s':>9} "
            f"{'dec MB/s':>9} {'shan%':>6}")
        for row in self:
            lines.append(
                f"{row['graph']:{graph_width}} {row['ratio']:6.2f} "
                f"{row['encode_mbps']:9.1f} {row['decode_mbps']:9.1f} "
                f"{row['shannon_pct']:6.0f}")
        return "\n".join(lines)


class Graph:
    """A reusable compression graph.

    ``geozl.graph`` returns one. The type is exported for ``isinstance`` and
    annotations, and calling it raises ``TypeError``.

    A graph owns one compression context. Threads may share it and take turns;
    build one per thread to compress in parallel. It cannot be pickled or copied.
    """

    __slots__ = ("_h", "_lock", "_dtype", "_added", "method", "width", "planes",
                 "itemsize", "error", "nodata")

    _h: Any
    _lock: threading.Lock
    _dtype: np.dtype
    _added: str
    method: str
    width: int
    planes: int
    itemsize: int
    error: str | None
    nodata: Any

    def __init__(self, *args: Any, **kwargs: Any) -> None:
        raise TypeError("geozl.Graph is returned by geozl.graph and cannot be "
                        "created directly")

    @classmethod
    def _new(cls, handle: Any, *, method: str, width: int, planes: int,
             dtype: np.dtype, itemsize: int, error: str | None,
             nodata: Any, added: str) -> "Graph":
        g = object.__new__(cls)
        g._h = handle
        g._lock = threading.Lock()
        g.method = method
        g.width = width
        g.planes = planes
        g._dtype = dtype
        g.itemsize = itemsize
        g.error = error
        g.nodata = nodata
        g._added = added
        return g

    @property
    def dtype(self) -> np.dtype:
        return self._dtype

    def __repr__(self) -> str:
        plane_word = "plane" if self.planes == 1 else "planes"
        return (f"<geozl.Graph {self._added}{self.method}, {self.dtype}, row width "
                f"{self.width}, {self.planes} {plane_word}, "
                f"{self.error or 'lossless'}>")

    # A copy would share the handle, and the state cannot leave the process.
    # This covers pickle, copy and deepcopy alike.
    def __reduce__(self) -> NoReturn:
        raise TypeError("a geozl.Graph holds a native compression context and "
                        "cannot be pickled or copied; build one graph per "
                        "worker from the same raster and recipe")


def graph(raster: ArrayLike, method: str, *, width: SupportsIndex | None = None,
          planes: SupportsIndex | None = None, error: Error = None,
          nodata: Any = None) -> Graph:
    """Build a reusable graph for ``method``.

    ``width`` defaults to the last axis. ``planes`` defaults to the first axis
    for an array of three or more dimensions, such as ``(B, Y, X)``, and to 1
    otherwise. Row-based predictors reset at each plane; use
    ``width=Y*X, planes=1`` to predict between bands.

    ``error=None`` or zero is lossless. A positive number selects ``LINEAR``;
    a percentage string such as ``"1%"`` selects ``LOG``. Full ``LINEAR``,
    ``LOG`` and ``SQRT`` recipes are also accepted. The raster fixes the lossy
    domain checked by ``compress``; use data spanning the product. ``nodata``
    sets a sentinel; NaNs are detected when it is omitted for floating-point
    rasters.

    The methods ``ec-l1c``, ``ec-l2a``, ``ec-landsat-l1`` and
    ``ec-landsat-l2`` take a ``uint16`` raster with one plane for each band of
    the product and need ``error="WAVELET:RMSE=V"``, a root mean square error
    in units of the samples. A sample of 0 has no data and comes back as 0.
    Such a graph takes only the dtype and the geometry from the raster.
    """
    if not isinstance(method, str) or not method:
        raise ValueError(f"method must be a recipe name, got {method!r}")
    if "\x00" in method:
        raise ValueError("method must not contain a NUL character")
    error_recipe = _normalize_error(error)
    err = _error_arg(error_recipe)

    lib = _load_lib_full()
    arr, width, planes, elt = _prepare(raster, width, planes)
    code = _dtype_arg(arr, error_recipe)
    nd_mode, nd_bits = _nodata_args(arr, nodata)

    out = ffi.new("geozl_2d_graph**")
    err_ctx = ffi.new("char[]", 256)
    rc = lib.geozl_2d_graph_open_c(
        out, method.encode("utf-8"), width, planes, err, int(code), nd_mode, nd_bits,
        _ptr(arr), arr.size, elt, err_ctx, len(err_ctx))
    if rc != 0:
        reason = ffi.string(err_ctx).decode("utf-8", "replace")
        raise refusal(f"geozl.graph failed (method={method!r}): "
                      f"{reason} (ZL error code {rc})", rc)

    return Graph._new(ffi.gc(out[0], lib.geozl_2d_graph_close_c),
                 method=method, width=width, planes=planes,
                 dtype=arr.dtype, itemsize=elt,
                 error=error_recipe, nodata=nodata,
                 added=_added_codecs(nd_mode, error_recipe))


def compress(tile: ArrayLike, graph: Graph, *,
             coeffs: CoeffVectors | None = None) -> bytes:
    """Compress ``tile`` with a prepared graph and return the frame bytes.

    The dtype must match exactly. The shape is not checked against the graph,
    but a row predictor refuses a tile longer than one row that is not whole
    rows of its width.

    A lossy tile the graph's grid cannot hold to its bound is refused. That is
    a negative sample when the raster had none, a floating-point sample whose
    magnitude exceeds the raster's largest magnitude under ``LINEAR``, or a
    finite value outside the raster's range under ``SQRT``. Integer ``LINEAR``
    and every ``LOG`` grid span the whole dtype, so only the sign is checked
    there. NaN and infinity are not checked, apart from ``LOG`` refusing
    ``-inf`` on a graph built without negatives.

    ``coeffs`` attaches numeric vectors to this frame. Read them back with
    ``geozl.coeffs``; geozl does not assign meaning to them.
    """
    if not isinstance(graph, Graph):
        raise TypeError(f"graph must be a geozl.Graph, got "
                        f"{type(graph).__name__}")
    blob = None if coeffs is None else _pack_coeffs(coeffs)
    full = _load_lib_full()
    arr, _ = _as_raster(tile)
    if arr.dtype != graph.dtype:
        raise ValueError(f"this graph was built for dtype {graph.dtype}, "
                         f"got {arr.dtype}")
    n = arr.size

    cap = int(full.geozl_2d_compress_bound_c(
        arr.nbytes, 0 if blob is None else len(blob)))
    if cap == 0:
        raise ValueError(f"a tile of {arr.nbytes} bytes has no frame size "
                         f"bound")
    dst = np.empty(cap, np.uint8)
    out_size = ffi.new("size_t*")
    err_ctx = ffi.new("char[]", 256)
    # cffi drops the GIL for the call, and the handle's one ZL_CCtx would be
    # corrupted by a second thread inside it.
    with graph._lock:
        if blob is None:
            rc = full.geozl_2d_compress_graph_c(
                graph._h, _ptr(arr), n, _ptr(dst), cap, out_size, err_ctx,
                len(err_ctx))
        else:
            rc = full.geozl_2d_compress_coeffs_c(
                graph._h, _ptr(arr), n, blob, len(blob), _ptr(dst), cap,
                out_size, err_ctx, len(err_ctx))
    if rc != 0:
        reason = ffi.string(err_ctx).decode("utf-8", "replace")
        raise refusal(f"geozl.compress failed (method={graph.method!r}): "
                      f"{reason} (ZL error code {rc})", rc)
    return dst[:out_size[0]].tobytes()


def show_notice(notice: Any, stacklevel: int = 3) -> None:
    """Show what geozl_legacy_notice returned as a warning at the caller's line."""
    if notice != ffi.NULL:
        warnings.warn(ffi.string(notice).decode("ascii"), FutureWarning,
                      stacklevel)


def decompress(frame: "Buffer", *, verify: bool | np.bool_ = True,
               max_output_size: int | float | np.integer | np.floating | None = None,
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
        except TypeError:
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


def _grid_names(prior: str | None, elt: int) -> list[str]:
    if prior is not None and (not isinstance(prior, str) or not prior or
                              "\x00" in prior):
        raise ValueError(f"prior {prior!r} is not one of {PRIORS} or None")
    lib = _load_lib_full()
    arg = ("" if prior is None else prior).encode("utf-8")
    stride, cap = 48, _GRID_SLOTS
    count = ffi.new("size_t*")
    # A grid longer than the buffer comes back whole from a second call sized
    # to the count the first one reported.
    for _ in range(2):
        names = ffi.new("char[]", stride * cap)
        rc = lib.geozl_2d_grid_c(arg, elt, names, stride, cap, count)
        if rc != 0:
            raise ValueError(f"prior {prior!r} is not one of {PRIORS} or None")
        if count[0] <= cap:
            break
        cap = int(count[0])
    n = min(int(count[0]), cap)
    return [ffi.string(names + i * stride).decode("utf-8") for i in range(n)]


def _mbps(nbytes: int, seconds: float) -> float:
    """Return MB/s, or infinity when the timer reports no elapsed time."""
    return math.inf if seconds <= 0.0 else nbytes / seconds / 1e6


def _order0_bits(arr: np.ndarray) -> float:
    b = np.frombuffer(arr.tobytes(), np.uint8)
    counts = np.bincount(b, minlength=256).astype(np.float64)
    p = counts[counts > 0] / b.size
    return float(-(p * np.log2(p)).sum())


def profile(tile: ArrayLike, *, prior: str | None = "planar",
            width: SupportsIndex | None = None,
            planes: SupportsIndex | None = None, error: Error = None,
            reps: SupportsIndex = 5, nodata: Any = None,
            verify: bool | np.bool_ = False) -> ProfileResults:
    """Benchmark candidate graphs on ``tile``, sorted by compression ratio.

    ``prior`` selects one predictor plus the identity path. Use ``None`` for all
    predictors or ``"none"`` for the no-predictor path. Other configuration
    arguments match ``graph``.

    Each row contains ``graph``, ``bytes``, ``ratio``, ``encode_mbps``,
    ``decode_mbps`` and ``shannon_pct``. ``verify`` controls checksum checks
    during decode timing; generated frames still include checksums.
    """
    reps = _integer(reps, "reps")
    if reps < 1:
        raise ValueError(f"reps must be at least 1, got {reps}")
    if reps > _REPS_MAX:
        raise ValueError(f"reps must be at most {_REPS_MAX}, got {reps}")
    verify = _flag(verify, "verify")
    error_recipe = _normalize_error(error)
    err = _error_arg(error_recipe)
    lib = _load_lib_full()
    arr, width, planes, elt = _prepare(tile, width, planes)
    raw = arr.nbytes
    ideal = raw * _order0_bits(arr) / 8.0
    code = _dtype_arg(arr, error_recipe)
    nd_mode, nd_bits = _nodata_args(arr, nodata)

    # "id" is C's other name for the "none" path, and prints as it does.
    rows = ProfileResults._new(
        shape=arr.shape, dtype=arr.dtype, raw_bytes=raw, width=width,
        planes=planes, prior="none" if prior == "id" else prior, reps=reps,
        error=error_recipe, added=_added_codecs(nd_mode, error_recipe))
    failure = None
    for name in _grid_names(prior, elt):
        comp = ffi.new("size_t*")
        enc = ffi.new("double*")
        dec = ffi.new("double*")
        err_ctx = ffi.new("char[]", 256)
        # checksum on, so "bytes" is the frame compress writes and not an
        # estimate of it
        rc = lib.geozl_2d_bench_c(
            name.encode("utf-8"), width, planes, err, int(code), nd_mode, nd_bits,
            _ptr(arr), arr.size, elt, reps, 1, int(verify), comp, enc, dec,
            err_ctx, len(err_ctx))
        if rc != 0:
            if failure is None:
                reason = ffi.string(err_ctx).decode("utf-8", "replace")
                failure = (f"{reason} (ZL error code {rc})", rc)
            continue
        size = int(comp[0])
        rows.append({
            "graph": name,
            "bytes": size,
            "ratio": raw / size,
            "encode_mbps": _mbps(raw, enc[0]),
            "decode_mbps": _mbps(raw, dec[0]),
            "shannon_pct": 100.0 * ideal / size,
        })
    if failure is not None and not rows:
        raise refusal(f"geozl.profile failed: {failure[0]}", failure[1])
    rows.sort(key=lambda r: r["ratio"], reverse=True)
    return rows
