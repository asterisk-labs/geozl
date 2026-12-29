from collections.abc import Iterable, Sequence
from dataclasses import dataclass

import numpy as np
from numpy.typing import DTypeLike
from openzl import ext as _ext

from .._chain_codecs import Number, plain_number, whole_number
from .._codec import _CHECKSUM_DISABLE
from .._dtype import dtype_code, nodata_bits
from .._ffi import _ptr, ffi, lib

_CTID = 0x72D784
_NAME = "geozl.lossy.wavelet"
_MAX_GROUPS = 8
_HEADER_MAX = 14 + _MAX_GROUPS * (5 + 8)
_MEMORY = 2  # WV_MEMORY

_DESC = _ext.MultiInputCodecDescription(
    id=_CTID,
    name=_NAME,
    input_types=[_ext.Type.Numeric],
    singleton_output_types=[_ext.Type.Serial],
)


@dataclass(frozen=True, eq=False)
class Group:
    """Planes that ``Wavelet`` codes together.

    ``planes`` are 1 to 8 places in the raster, counted from 0. ``rmse`` is the
    largest root mean square error of the group in units of the samples, up to
    65535. Every tile holds it over the pixels that have data, on the grid of
    the group, where a repeated pixel counts once. ``predicted_by`` lists the
    groups that predict this one, the same objects that ``Wavelet`` gets before
    it, with at most 16 planes in all. One whose pixels do not fit a whole number
    of times in those of this group is left out.
    """

    planes: Sequence[int | np.integer]
    rmse: Number
    predicted_by: Sequence["Group"] = ()


def _pack(groups: Sequence[Group], planes: int):
    """The groups as the kernels take them, or a ValueError with the reason."""
    out = ffi.new("wavelet_group[]", max(len(groups), 1))
    for i, group in enumerate(groups):
        if not 1 <= len(group.planes) <= 8:
            raise ValueError(f"{_NAME}: group {i} has {len(group.planes)} "
                             "planes, a group takes 1 to 8")
        for k, plane in enumerate(group.planes):
            if not 0 <= plane < planes:
                raise ValueError(f"{_NAME}: group {i} names plane {plane} and "
                                 f"there are {planes}")
            out[i].planes[k] = plane
        out[i].numPlanes = len(group.planes)
        out[i].rmse = plain_number(group.rmse, "rmse")
        for other in group.predicted_by:
            at = next((k for k in range(min(i, _MAX_GROUPS))
                       if groups[k] is other), None)
            if at is None:
                raise ValueError(f"{_NAME}: group {i} is predicted by one that "
                                 "does not come before")
            out[i].predictedBy |= 1 << at
    err = ffi.new("char[]", 128)
    if lib.wavelet_groups_refused(out, len(groups), planes, err, len(err)):
        raise ValueError(f"{_NAME}: {ffi.string(err).decode()}")
    return out


class _Encoder(_ext.CustomEncoder):
    def __init__(self, width, planes, groups, dtype, nodata):
        super().__init__()
        self._width = width
        self._planes = planes
        self._groups = groups
        self._dtype = dtype
        self._nodata = nodata

    def multi_input_description(self):
        return _DESC

    def encode(self, state):
        # Lossy, so the content hash OpenZL keeps by default would fail.
        if state.get_cparam(_ext.CParam.ContentChecksum) != _CHECKSUM_DISABLE:
            raise ValueError(
                f"{_NAME} is lossy, disable ContentChecksum on the CCtx")
        inp = state.inputs[0]
        n = inp.num_elts
        if inp.elt_width != 2:
            raise ValueError(
                f"{_NAME} takes samples of 2 bytes, not {inp.elt_width}")
        if n == 0:  # no codec header either
            state.create_output(0, 0, 1).commit(0)
            return
        rows, rest = divmod(n, self._width * self._planes)
        if rest:
            raise ValueError(f"{_NAME}: {n} samples are not {self._planes} "
                             f"planes of rows of {self._width}")
        room = lib.wavelet_encode_bound(self._planes, rows, self._width)
        if room == 0:
            raise ValueError(f"{_NAME}: a plane has at most {1 << 20} rows and "
                             "columns")
        out = state.create_output(0, room, 1)
        header = ffi.new("uint8_t[]", _HEADER_MAX)
        size, header_size = ffi.new("size_t*"), ffi.new("size_t*")
        failed = lib.wavelet_encode(
            _bytes(out.mut_content), size, header, header_size,
            ffi.cast("const uint16_t*", _ptr(inp.content.as_nparray())),
            self._planes, rows, self._width, self._dtype, self._nodata,
            self._groups, len(self._groups))
        if failed == _MEMORY:
            raise MemoryError(f"{_NAME} ran out of memory")
        if failed:
            raise ValueError(f"{_NAME}: a sample is under the one without data")
        state.send_codec_header(ffi.buffer(header, header_size[0])[:])
        out.commit(size[0])


class WaveletDecoder(_ext.CustomDecoder):
    """Decoder for ``geozl.lossy.wavelet`` frames.

    ``groups`` names the groups to read by their place in the list that wrote
    the frame. The planes of the others are filled with the sample that has no
    data in the frame, also those of a group that had to be read because it
    predicts one of these. ``None`` reads every group and an empty list reads none.
    """

    def __init__(self, groups: Iterable[int | np.integer] | None = None):
        super().__init__()
        self._want = 0xFFFFFFFF
        if groups is not None:
            self._want = 0
            for group in groups:
                if not 0 <= group < _MAX_GROUPS:
                    raise ValueError(f"{_NAME}: there is no group {group}")
                self._want |= 1 << whole_number(group, "group")

    def multi_input_description(self):
        return _DESC

    def decode(self, state):
        inp = state.singleton_inputs[0]
        size = inp.num_elts
        header = bytes(state.codec_header)
        if not header:
            if size:
                raise ValueError(f"{_NAME}: {size} bytes without a header")
            state.create_output(0, 0, 2).commit(0)
            return
        src = _bytes(inp.content)
        shape, room = ffi.new("size_t[3]"), ffi.new("size_t*")
        if lib.wavelet_open(shape, room, header, len(header), src, size):
            raise ValueError(
                f"{_NAME}: the header and the tiles do not agree")
        n = shape[0] * shape[1] * shape[2]
        out = state.create_output(0, n, 2)
        dst = ffi.cast("uint16_t*", _ptr(out.mut_content.as_nparray()))
        scratch = np.empty(room[0], np.uint8)
        if lib.wavelet_decode(dst, header, len(header), src, size, self._want,
                              _ptr(scratch)):
            raise ValueError(f"{_NAME}: a tile is damaged")
        out.commit(n)


def _bytes(content):
    return ffi.cast("uint8_t*", _ptr(content.as_nparray()))


class Wavelet:
    """Code the bands of satellite images with a root mean square error.

    The stream holds ``planes`` rasters of ``dtype``, uint16 or int16, in rows of
    ``width``, and every plane goes in one of ``groups``. A sample equal to ``nodata``
    has no data and comes back as it was, and none can be under it. It is the lowest
    value of ``dtype`` by default, 0 or -32768. The successor gets compressed bytes,
    so give it ``Store``.
    """

    def __init__(self, width: int | np.integer, planes: int | np.integer,
                 groups: Sequence[Group], dtype: DTypeLike,
                 nodata: int | np.integer | None = None):
        self._width = whole_number(width, "width")
        self._planes = whole_number(planes, "planes", 0)
        if not 1 <= self._width <= 1 << 20:
            raise ValueError(f"{_NAME}: a row has 1 to {1 << 20} samples, not "
                             f"{width}")
        self._groups = _pack(list(groups), self._planes)
        if np.dtype(dtype) not in (np.dtype("uint16"), np.dtype("int16")):
            raise ValueError(f"{_NAME} takes uint16 or int16 samples, not {dtype}")
        self._dtype = dtype_code(dtype)
        lowest = int(np.iinfo(np.dtype(dtype)).min)
        self._nodata = nodata_bits(lowest if nodata is None else nodata, dtype)

    def __call__(self, compressor, successor):
        if not isinstance(successor, _ext.GraphID):
            successor = successor.parameterize(compressor)
        node = compressor.register_custom_encoder(
            _Encoder(self._width, self._planes, self._groups, self._dtype,
                     self._nodata))
        return compressor.build_static_graph(node, [successor], name=_NAME)


__all__ = ["Group", "Wavelet", "WaveletDecoder"]
