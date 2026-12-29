from importlib.metadata import PackageNotFoundError, version
from typing import Any

from . import lossy, openzl
from ._2d import ProfileResults, compress, decompress, profile
from ._chain import Chain, chain
from ._chain_codecs import (
    Average,
    Categorical,
    Delta,
    EcL1C,
    EcL2A,
    EcLandsatL1,
    EcLandsatL2,
    Group,
    Lanes,
    Med,
    Nodata,
    Pfor,
    Planar,
    QuantLinear,
    QuantLog,
    QuantSqrt,
    Sparse,
    Wavelet,
    WpStatic,
)
from ._coeffs import coeffs
from ._error import GeoZLError
from ._gpu import GpuDecoder
from ._gpu_array import GpuArray
from ._simd import simd_info

# OpenZL publishes wheels for a few platforms only. Where it has none the
# high-level API still runs on the OpenZL inside libgeozl, and the codec classes,
# which subclass openzl.ext types, are the part that is missing. geozl.lossy
# then holds only the noise fit, which runs on the kernels.
try:
    from . import lossless
except ModuleNotFoundError as exc:
    if exc.name != "openzl":
        raise
    _LOW_LEVEL: list[str] = []
    _decoders: list[Any] = []
else:
    _LOW_LEVEL = ["lossless"]
    # A context that already has a CTid drops the new decoder and still points at
    # it, so these live as long as geozl.
    _decoders = [make() for make in lossless._DECODERS + lossy._DECODERS]

try:
    __version__ = version("geozl")
except PackageNotFoundError:
    __version__ = "0+unknown"


def register_decoders(dctx: Any) -> None:
    """Register all geozl decoders in an ``openzl.ext.DCtx``."""
    if not _LOW_LEVEL:
        raise ModuleNotFoundError(
            "geozl.register_decoders needs the openzl package", name="openzl")
    for decoder in _decoders:
        dctx.register_custom_decoder(decoder)


__all__ = [
    # the four functions, and what they return
    "profile", "chain", "compress", "decompress", "Chain", "ProfileResults",
    # the codecs of a chain, with those of OpenZL in their own module
    "Nodata", "QuantLinear", "QuantLog", "QuantSqrt", "Delta", "Planar", "Med",
    "Average", "WpStatic", "Categorical", "Sparse", "Pfor", "Lanes", "Wavelet",
    "Group", "EcL1C", "EcL2A", "EcLandsatL1", "EcLandsatL2", "openzl",
    # everything else
    "GeoZLError", "GpuDecoder", "GpuArray", *_LOW_LEVEL, "lossy", "coeffs",
    "register_decoders", "simd_info", "__version__",
]


def __dir__() -> list[str]:
    return __all__
