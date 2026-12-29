import math
from collections.abc import Callable, Iterable, Iterator, Mapping
from dataclasses import fields
from typing import Any

import numpy as np

from . import _chain_codecs, openzl
from ._chain_codecs import PRODUCTS, Codec, Group, _Predictor
from ._ffi import ffi, lib

CODECS = _chain_codecs.CODECS + openzl.CODECS

# JSON has no infinity, so a list holds the text that Zarr writes for one.
_INFINITIES = {math.inf: "Infinity", -math.inf: "-Infinity"}


def _plain(value: Any) -> Any:
    """Return an argument of a codec as JSON holds it."""
    if isinstance(value, Group):
        return {f.name: _plain(getattr(value, f.name)) for f in fields(value)}
    if isinstance(value, tuple):
        return [_plain(item) for item in value]
    return _INFINITIES.get(value, value)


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
                raise TypeError("a chain takes the codecs of geozl and of "
                                "geozl.openzl, such as geozl.Planar(), got "
                                f"{codec!r}")
        err = ffi.new("char[]", 256)
        if lib.geozl_2d_chain_check_c(chain._to_c(), len(chain), err, len(err)):
            raise ValueError(ffi.string(err).decode())
        return chain

    def __repr__(self) -> str:
        return f"geozl.chain({', '.join(map(repr, self))})"

    def to_list(self) -> list[dict[str, Any]]:
        """Return the chain as a list that JSON can hold."""
        return [{"name": codec._name()}
                | {f.name: _plain(value) for f in fields(codec)
                   if (value := getattr(codec, f.name)) is not None}
                for codec in self]

    @classmethod
    def from_list(cls, items: Iterable[Mapping[str, Any]]) -> "Chain":
        """Return the chain that ``to_list`` wrote."""
        types: dict[str, Callable[..., Codec]] = {codec._name(): codec for codec in CODECS}
        types |= {product.__name__: product for product in PRODUCTS}
        chain = []
        for item in items:
            args = dict(item)
            name = args.pop("name", None)
            if name not in types:
                raise ValueError(f"there is no codec {name!r}")
            if args.get("value") in _INFINITIES.values():
                args["value"] = float(args["value"])
            if "groups" in args:
                args["groups"] = [Group(**group) for group in args["groups"]]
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

    >>> geozl.chain(geozl.Planar(), geozl.openzl.Zigzag(), geozl.Pfor())
    geozl.chain(geozl.Planar(), geozl.openzl.Zigzag(), geozl.Pfor())
    """
    return Chain(codecs)


def candidates(full: bool, dtype: int, shape: tuple[int, ...]) -> Iterator[tuple[Codec, ...]]:
    """Yield the lossless chains that are worth a try on a tile."""
    types = {codec._kind: codec for codec in CODECS}
    out = ffi.new("geozl_codec[]", lib.GEOZL_CHAIN_MAX)
    dims = ffi.new("size_t[]", shape)
    index = 0
    while n := lib.geozl_2d_candidate_c(index, full, dtype, dims, len(shape), out, len(out)):
        found = (types[c.kind] for c in out[0:n])
        yield tuple(codec(axis=c.axis) if issubclass(codec, _Predictor) else codec()
                    for codec, c in zip(found, out[0:n], strict=True))
        index += 1
