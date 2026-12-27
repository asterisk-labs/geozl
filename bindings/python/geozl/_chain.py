import math
import operator
from collections.abc import Iterable, Iterator, Mapping
from dataclasses import dataclass, field, fields
from decimal import Decimal, InvalidOperation
from typing import Any, ClassVar

import numpy as np

from ._dtype import is_nan, nodata_bits, refuse_non_number
from ._ffi import ffi, lib


def plain_number(value: Any, name: str) -> int | float:
    """Return a number of NumPy or of the standard library as an int or a float."""
    refuse_non_number(value, name)
    if isinstance(value, (np.generic, np.ndarray)):
        value = value.item()
    if is_nan(value):
        return math.nan
    if isinstance(value, float) or abs(value) == math.inf or value != int(value):
        return float(value)
    return int(value)


def whole_number(value: Any, name: str) -> int:
    """Return a whole number. ``int()`` would truncate 3.7 and parse a text."""
    if not isinstance(value, (bool, np.bool_)):
        try:
            return operator.index(value)
        except TypeError:
            pass
    raise TypeError(f"{name} must be a whole number")


def percent(value: Any) -> float:
    """Return the fraction that a text such as "1%" stands for."""
    if isinstance(value, str) and value.endswith("%"):
        try:
            return float(Decimal(value[:-1])) / 100
        except InvalidOperation:
            pass
    raise ValueError(f'max_error is a percentage of each sample, such as "1%", '
                     f"got {value!r}")


@dataclass(frozen=True, repr=False)
class Codec:
    """One codec in a chain."""

    _kind: ClassVar[int]  # geozl_codec_kind
    _reads_values: ClassVar[bool] = False

    def __repr__(self) -> str:
        args = [f"{f.name}={getattr(self, f.name)!r}" if f.kw_only
                else repr(getattr(self, f.name))
                for f in fields(self) if getattr(self, f.name) != f.default]
        return f"{type(self).__name__}({', '.join(args)})"

    def _fill(self, c: Any, dtype: np.dtype | None) -> None:
        """Write the fields of a geozl_codec that this codec reads."""


@dataclass(frozen=True, repr=False)
class Nodata(Codec):
    """Keep the samples equal to ``value`` apart from the others.

    They come back exactly, also after a quantizer. Without a ``value`` it keeps
    the NaN of a float tile.
    """

    _kind = 0
    _reads_values = True
    value: int | float | None = None

    def __post_init__(self) -> None:
        if self.value is not None:
            value = plain_number(self.value, "nodata")
            object.__setattr__(self, "value", None if is_nan(value) else value)

    def _fill(self, c: Any, dtype: np.dtype | None) -> None:
        if dtype is not None:
            c.nodata = nodata_bits(math.nan if self.value is None else self.value, dtype)


@dataclass(frozen=True, repr=False)
class QuantLinear(Codec):
    """Round each sample to within ``max_error`` of its value."""

    _kind = 1
    _reads_values = True
    max_error: int | float

    def __post_init__(self) -> None:
        object.__setattr__(self, "max_error", plain_number(self.max_error, "max_error"))

    def _fill(self, c: Any, dtype: np.dtype | None) -> None:
        c.error = self.max_error


@dataclass(frozen=True, repr=False)
class QuantLog(Codec):
    """Round each sample to within a percentage of its value, such as ``"1%"``."""

    _kind = 2
    _reads_values = True
    max_error: str

    def __post_init__(self) -> None:
        percent(self.max_error)

    def _fill(self, c: Any, dtype: np.dtype | None) -> None:
        c.error = percent(self.max_error)


@dataclass(frozen=True, repr=False)
class QuantSqrt(Codec):
    """Round each sample ``x`` to within ``max_error * sqrt(a + b*x)``.

    That is ``max_error`` standard deviations of the noise of a sensor that counts
    photons. ``geozl.lossy.fit_noise`` measures ``a`` and ``b`` on a sample of the
    product. Without them every tile gets its own.
    """

    _kind = 3
    _reads_values = True
    max_error: int | float
    a: int | float | None = field(default=None, kw_only=True)
    b: int | float | None = field(default=None, kw_only=True)

    def __post_init__(self) -> None:
        object.__setattr__(self, "max_error", plain_number(self.max_error, "max_error"))
        if self.a is None and self.b is None:
            return
        if self.a is None or self.b is None:
            raise ValueError("QuantSqrt takes both a and b, or neither")
        object.__setattr__(self, "a", plain_number(self.a, "a"))
        object.__setattr__(self, "b", plain_number(self.b, "b"))
        if self.b == 0:
            raise ValueError("b must be a positive number")

    def _fill(self, c: Any, dtype: np.dtype | None) -> None:
        c.error = self.max_error
        if self.b is not None:
            c.a, c.b = self.a, self.b


@dataclass(frozen=True, repr=False)
class Tokenize(Codec):
    """Replace each value by its position in a sorted table of the tile's values."""

    _kind = 4


@dataclass(frozen=True, repr=False)
class _Predictor(Codec):
    axis: int = field(default=-2, kw_only=True)

    def __post_init__(self) -> None:
        object.__setattr__(self, "axis", whole_number(self.axis, "axis"))

    def _fill(self, c: Any, dtype: np.dtype | None) -> None:
        c.axis = self.axis


@dataclass(frozen=True, repr=False)
class Delta(_Predictor):
    """Subtract the previous sample along ``axis``.

    It is the pixel on the left by default. ``axis=-2`` is the pixel above and, on
    a ``(bands, rows, columns)`` tile, ``axis=0`` is the previous band.
    """

    _kind = 5
    axis: int = field(default=-1, kw_only=True)


@dataclass(frozen=True, repr=False)
class Planar(_Predictor):
    """Subtract ``left + above - above left``.

    Above is the previous row by default. On a ``(bands, rows, columns)`` tile
    ``axis=0`` takes the previous band in its place.
    """

    _kind = 6


@dataclass(frozen=True, repr=False)
class Med(_Predictor):
    """Subtract the median of left, above and ``left + above - above left``.

    This is the predictor of JPEG-LS. ``axis`` is as in ``Planar``.
    """

    _kind = 7


@dataclass(frozen=True, repr=False)
class Average(_Predictor):
    """Subtract the mean of left and above. ``axis`` is as in ``Planar``."""

    _kind = 8


@dataclass(frozen=True, repr=False)
class WpStatic(_Predictor):
    """Subtract left plus a weighted sum of four samples above.

    The weights are fitted to each tile. ``axis`` is as in ``Planar``.
    """

    _kind = 9


@dataclass(frozen=True, repr=False)
class Zigzag(Codec):
    """Store the signed differences of a predictor as small unsigned numbers.

    0, -1, 1, -2 and 2 become 0, 1, 2, 3 and 4. A chain without it works too, but
    small negative differences look like large numbers there, and the frame is
    usually larger.
    """

    _kind = 10


@dataclass(frozen=True, repr=False)
class Transpose(Codec):
    """Put the first byte of every sample together, then the second, and so on.

    It does not swap the axes of the tile.
    """

    _kind = 11


@dataclass(frozen=True, repr=False)
class Entropy(Codec):
    """End a chain with short codes for the frequent samples, of 1 or 2 bytes.

    Wider ones need ``Transpose()`` before it.
    """

    _kind = 12


@dataclass(frozen=True, repr=False)
class Zstd(Codec):
    """End a chain with Zstandard.

    Samples of 2 bytes or more usually do better with ``Transpose()`` before it.
    """

    _kind = 13


@dataclass(frozen=True, repr=False)
class FieldLz(Codec):
    """End a chain with an LZ that looks for repeated samples, not bytes."""

    _kind = 14


@dataclass(frozen=True, repr=False)
class Categorical(Codec):
    """End a chain of classes or masks of 1 or 2 bytes.

    It works as ``FieldLz()`` when one value fills almost all of the tile and as
    ``Entropy()`` otherwise.
    """

    _kind = 15


@dataclass(frozen=True, repr=False)
class Sparse(Codec):
    """End a chain where one value fills most of the tile.

    It stores the other values and the distances between them.
    """

    _kind = 16


@dataclass(frozen=True, repr=False)
class Pfor(Codec):
    """End a chain with bit packing, which decodes fast.

    The name is short for patched frame of reference.
    """

    _kind = 17


@dataclass(frozen=True, repr=False)
class Lanes(Codec):
    """End a chain with entropy coding that a GPU can decode.

    Each byte of the sample is a lane with its own codes. It also decodes faster
    than ``Entropy()`` on a CPU, for a slightly larger frame.
    """

    _kind = 18


@dataclass(frozen=True, repr=False)
class _EarthCompress(Codec):
    _reads_values = True
    rmse: int | float = field(kw_only=True)

    def __post_init__(self) -> None:
        object.__setattr__(self, "rmse", plain_number(self.rmse, "rmse"))

    def _fill(self, c: Any, dtype: np.dtype | None) -> None:
        c.error = self.rmse


@dataclass(frozen=True, repr=False)
class EcL1C(_EarthCompress):
    """End a chain with the 13 bands of Sentinel-2 L1C, from one ``uint16`` tile.

    ``rmse`` is the largest root mean square error, in units of the samples. It is
    measured over many samples of bands that look alike, so a single one can be
    further off. A sample of 0 has no data.
    """

    _kind = 19


@dataclass(frozen=True, repr=False)
class EcL2A(_EarthCompress):
    """The same as ``EcL1C`` for the 12 bands of Sentinel-2 L2A."""

    _kind = 20


@dataclass(frozen=True, repr=False)
class EcLandsatL1(_EarthCompress):
    """The same as ``EcL1C`` for the 11 bands of Landsat 8 and 9 Level 1."""

    _kind = 21


@dataclass(frozen=True, repr=False)
class EcLandsatL2(_EarthCompress):
    """The same as ``EcL1C`` for the 8 bands of Landsat 8 and 9 Level 2."""

    _kind = 22


CODECS: tuple[type[Codec], ...] = (
    Nodata, QuantLinear, QuantLog, QuantSqrt, Tokenize, Delta, Planar, Med,
    Average, WpStatic, Zigzag, Transpose, Entropy, Zstd, FieldLz, Categorical,
    Sparse, Pfor, Lanes, EcL1C, EcL2A, EcLandsatL1, EcLandsatL2,
)


class Chain(tuple[Codec, ...]):
    """The codecs that a tile goes through, in order.

    ``geozl.chain`` returns one. It holds no state, so it can be compared,
    pickled and shared by threads.
    """

    __slots__ = ()

    def __new__(cls, codecs: Iterable[Codec]) -> "Chain":
        chain = super().__new__(cls, codecs)
        for codec in chain:
            if not isinstance(codec, Codec):
                raise TypeError("a chain takes the codecs of geozl, such as "
                                f"geozl.Planar(), got {codec!r}")
        err = ffi.new("char[]", 256)
        if lib.geozl_2d_chain_check_c(chain._to_c(), len(chain), err, len(err)):
            raise ValueError(ffi.string(err).decode())
        return chain

    def __repr__(self) -> str:
        return f"chain({', '.join(map(repr, self))})"

    def to_list(self) -> list[dict[str, Any]]:
        """Return the chain as a list that JSON can hold."""
        return [{"name": type(codec).__name__}
                | {f.name: value for f in fields(codec)
                   if (value := getattr(codec, f.name)) is not None}
                for codec in self]

    @classmethod
    def from_list(cls, items: Iterable[Mapping[str, Any]]) -> "Chain":
        """Return the chain that ``to_list`` wrote."""
        types = {codec.__name__: codec for codec in CODECS}
        chain = []
        for item in items:
            args = dict(item)
            name = args.pop("name", None)
            if name not in types:
                raise ValueError(f"there is no codec {name!r}")
            chain.append(types[name](**args))
        return cls(chain)

    def _to_c(self, dtype: np.dtype | None = None) -> Any:
        """Return an array of geozl_codec, with nodata as a sample of dtype."""
        out = ffi.new("geozl_codec[]", len(self))
        for codec, c in zip(self, out, strict=True):
            c.kind = codec._kind
            codec._fill(c, dtype)
        return out


def chain(*codecs: Codec) -> Chain:
    """Join codecs into a chain for ``geozl.compress``.

    A tile goes through them in the order they are written, and the last one
    stores it. One chain serves tiles of different shapes.

    >>> geozl.chain(geozl.Planar(), geozl.Zigzag(), geozl.Pfor())
    chain(Planar(), Zigzag(), Pfor())
    """
    return Chain(codecs)


def candidates(full: bool, dtype: int, shape: tuple[int, ...]) -> Iterator[tuple[Codec, ...]]:
    """Yield the lossless chains that are worth a try on a tile."""
    out = ffi.new("geozl_codec[]", lib.GEOZL_CHAIN_MAX)
    dims = ffi.new("size_t[]", shape)
    index = 0
    while n := lib.geozl_2d_candidate_c(index, full, dtype, dims, len(shape), out, len(out)):
        found = (CODECS[c.kind] for c in out[0:n])
        yield tuple(codec(axis=c.axis) if issubclass(codec, _Predictor) else codec()
                    for codec, c in zip(found, out[0:n], strict=True))
        index += 1
