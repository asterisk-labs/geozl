from typing import Any

from numpy.typing import DTypeLike

from .._chain_codecs import Number, plain_number
from .._codec import quantizer

_Node: Any
_Node, QuantLinearDecoder = quantizer(
    0x72D781, "geozl.lossy.quant_linear", "quant_linear", ("step",),
    "the stream holds no finite non-zero sample to cut a grid against")


class QuantLinear(_Node):
    """Quantize to a uniform grid with an absolute error bound.

    ``max_error`` is in units of the samples and ``dtype`` is their type. The
    grid is resolved from each stream the node encodes.
    """

    def __init__(self, max_error: Number, dtype: DTypeLike) -> None:
        super().__init__({"max_error": plain_number(max_error, "max_error")}, dtype)


__all__ = ["QuantLinear", "QuantLinearDecoder"]
