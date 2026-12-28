import math
import operator
import sys
from dataclasses import dataclass, field, fields
from decimal import Decimal, InvalidOperation
from typing import Any, ClassVar

import numpy as np

from ._dtype import is_nan, nodata_bits, refuse_non_number

Number = int | float | np.integer | np.floating


def plain_number(value: Any, name: str) -> int | float:
    """Return a number of NumPy or of the standard library as an int or a float."""
    refuse_non_number(value, name)
    if isinstance(value, (np.generic, np.ndarray)):
        value = value.item()
    if is_nan(value):
        return math.nan
    if math.inf > abs(value) > sys.float_info.max:
        raise ValueError(f"{name} does not fit a float64")
    if isinstance(value, float) or abs(value) == math.inf or value != int(value):
        return float(value)
    return int(value)


def whole_number(value: Any, name: str, lowest: int = -(2**31),
                 highest: int = 2**31 - 1) -> int:
    """Return a whole number that C can hold, in an int unless told otherwise.

    ``int()`` would truncate 3.7 and parse a text.
    """
    try:
        if isinstance(value, (bool, np.bool_)):
            raise TypeError
        number = operator.index(value)
    except TypeError:
        raise TypeError(f"{name} must be a whole number") from None
    if not lowest <= number <= highest:
        raise ValueError(f"{name} must be from {lowest} to {highest}, got {number}")
    return number


def percent(value: Any) -> float:
    """Return the fraction that a text such as "1%" stands for."""
    if isinstance(value, str) and value.endswith("%"):
        try:
            return float(Decimal(value[:-1])) / 100
        except InvalidOperation:
            pass
    raise ValueError(f'max_error is a percentage of each sample, such as "1%", '
                     f"got {value!r}")


def _code(value: Any) -> str:
    """Return the code of an argument. Python has no name ``inf``."""
    return f"float('{value}')" if value in (math.inf, -math.inf) else repr(value)


@dataclass(frozen=True, repr=False)
class Codec:
    """One codec in a chain."""

    _kind: ClassVar[int]  # geozl_codec_kind
    _module: ClassVar[str] = ""  # what goes before its name
    _reads_values: ClassVar[bool] = False

    @classmethod
    def _name(cls) -> str:
        return cls._module + cls.__name__

    def __repr__(self) -> str:
        return f"geozl.{self._short()}"

    def _short(self) -> str:
        """Return the code that builds it, without ``geozl.`` in front."""
        args = [f"{f.name}={_code(getattr(self, f.name))}" if f.kw_only
                else _code(getattr(self, f.name))
                for f in fields(self) if getattr(self, f.name) != f.default]
        return f"{self._name()}({', '.join(args)})"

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
    value: Number | None = None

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
    max_error: Number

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
    max_error: Number
    a: Number | None = field(default=None, kw_only=True)
    b: Number | None = field(default=None, kw_only=True)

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
class _Predictor(Codec):
    axis: int | np.integer = field(default=-2, kw_only=True)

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

    _kind = 4
    axis: int | np.integer = field(default=-1, kw_only=True)


@dataclass(frozen=True, repr=False)
class Planar(_Predictor):
    """Subtract ``left + above - above left``.

    Above is the previous row by default. On a ``(bands, rows, columns)`` tile
    ``axis=0`` takes the previous band in its place.
    """

    _kind = 5


@dataclass(frozen=True, repr=False)
class Med(_Predictor):
    """Subtract the median of left, above and ``left + above - above left``.

    This is the predictor of JPEG-LS. ``axis`` is as in ``Planar``.
    """

    _kind = 6


@dataclass(frozen=True, repr=False)
class Average(_Predictor):
    """Subtract the mean of left and above. ``axis`` is as in ``Planar``."""

    _kind = 7


@dataclass(frozen=True, repr=False)
class WpStatic(_Predictor):
    """Subtract left plus a weighted sum of four samples above.

    The weights are fitted to each tile. ``axis`` is as in ``Planar``.
    """

    _kind = 8


@dataclass(frozen=True, repr=False)
class Categorical(Codec):
    """End a chain of classes or masks of 1 or 2 bytes.

    It works as ``openzl.FieldLz()`` when one value fills almost all of the tile and
    as ``openzl.Entropy()`` otherwise.
    """

    _kind = 9


@dataclass(frozen=True, repr=False)
class Sparse(Codec):
    """End a chain where one value fills most of the tile.

    It stores the other values and the distances between them.
    """

    _kind = 10


@dataclass(frozen=True, repr=False)
class Pfor(Codec):
    """End a chain with bit packing, which decodes fast.

    The name is short for patched frame of reference.
    """

    _kind = 11


@dataclass(frozen=True, repr=False)
class Lanes(Codec):
    """End a chain with entropy coding that a GPU can decode.

    Each byte of the sample is a lane with its own codes. It also decodes faster
    than ``openzl.Entropy()`` on a CPU, for a slightly larger frame.
    """

    _kind = 12


@dataclass(frozen=True, repr=False)
class _EarthCompress(Codec):
    _reads_values = True
    rmse: Number = field(kw_only=True)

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

    _kind = 13


@dataclass(frozen=True, repr=False)
class EcL2A(_EarthCompress):
    """The same as ``EcL1C`` for the 12 bands of Sentinel-2 L2A."""

    _kind = 14


@dataclass(frozen=True, repr=False)
class EcLandsatL1(_EarthCompress):
    """The same as ``EcL1C`` for the 11 bands of Landsat 8 and 9 Level 1."""

    _kind = 15


@dataclass(frozen=True, repr=False)
class EcLandsatL2(_EarthCompress):
    """The same as ``EcL1C`` for the 8 bands of Landsat 8 and 9 Level 2."""

    _kind = 16


CODECS: tuple[type[Codec], ...] = (
    Nodata, QuantLinear, QuantLog, QuantSqrt, Delta, Planar, Med, Average,
    WpStatic, Categorical, Sparse, Pfor, Lanes, EcL1C, EcL2A, EcLandsatL1,
    EcLandsatL2,
)
