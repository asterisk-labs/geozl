from typing import Any

from numpy.typing import DTypeLike

from .._chain_codecs import Number, plain_number
from .._codec import quantizer

_Node: Any
_Node, QuantSqrtDecoder = quantizer(
    0x72D783, "geozl.lossy.quant_sqrt", "quant_sqrt", ("step", "offset"),
    "the stream holds no finite sample")


class QuantSqrt(_Node):
    """Quantize on a square root grid with an error bound in noise sigmas.

    A sample ``x`` stays within ``max_error * sqrt(a + b*x)``. ``fit_noise``
    measures ``a`` and ``b``, and ``dtype`` is the sample type.
    """

    def __init__(self, max_error: Number, a: Number, b: Number,
                 dtype: DTypeLike) -> None:
        super().__init__({"k": plain_number(max_error, "max_error"),
                          "a": plain_number(a, "a"), "b": plain_number(b, "b")},
                         dtype)


__all__ = ["QuantSqrt", "QuantSqrtDecoder"]
