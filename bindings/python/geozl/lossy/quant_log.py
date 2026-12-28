from typing import Any

from numpy.typing import DTypeLike

from .._chain_codecs import percent
from .._codec import quantizer

_Node: Any
_Node, QuantLogDecoder = quantizer(
    0x72D782, "geozl.lossy.quant_log", "quant_log", ("step",),
    "QuantLog does not support dtype {dtype}")


class QuantLog(_Node):
    """Quantize on a logarithmic grid with a relative error bound.

    ``max_error`` is a percentage such as ``"1%"`` and ``dtype`` the sample type.
    The grid is resolved from each stream the node encodes.
    """

    def __init__(self, max_error: str, dtype: DTypeLike) -> None:
        super().__init__({"rel_err": percent(max_error)}, dtype)


__all__ = ["QuantLog", "QuantLogDecoder"]
