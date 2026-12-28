"""The codecs of OpenZL in a chain, which geozl.openzl names and builds."""

import re
from dataclasses import fields

import numpy as np
import pytest

geozl = pytest.importorskip("geozl")
zl = pytest.importorskip("openzl.ext")

from geozl import Delta, Pfor, Planar, _2d, openzl  # noqa: E402  after importorskip, on purpose
from geozl.openzl import (  # noqa: E402  after importorskip, on purpose
    Bitpack,
    Compress,
    Constant,
    DeltaInt,
    DivideBy,
    Entropy,
    FieldLz,
    Float16Deconstruct,
    Float32Deconstruct,
    Huffman,
    RangePack,
    Store,
    TokenizeNumeric,
    TransposeSplit,
    Zigzag,
    Zstd,
)

try:
    _2d._load_lib_full()
except OSError:  # pragma: no cover - depends on how the build was configured
    pytest.skip("libgeozl not built, rebuild with FULL=ON",
                allow_module_level=True)

Y, X = np.mgrid[:48, :64]
WIDTH = {"Float16Deconstruct": 2, "BFloat16Deconstruct": 2, "Float32Deconstruct": 4}
ENDINGS = ("Entropy", "Huffman", "Fse", "Zstd", "FieldLz", "Bitpack", "Flatpack",
           "Constant", "Compress", "Store")


def _tile(dtype):
    values = 1000 + 9 * X + 5 * Y + (X * Y) % 7
    return (values / 8 if np.dtype(dtype).kind == "f" else values * 6).astype(dtype)


def _theirs(name):
    """Return the class with this name in the Python package of OpenZL."""
    return getattr(zl.graphs if name in ENDINGS else zl.nodes, name)


def _roundtrip(tile, *codecs):
    frame = geozl.compress(tile, geozl.chain(*codecs))
    assert geozl.decompress(frame).tobytes() == tile.tobytes()
    return frame


@pytest.mark.parametrize("name", openzl.__all__)
def test_the_names_and_the_options_are_the_ones_of_openzl(name):
    options = re.findall(r"(\w+): [^,]*? = (\w+)", _theirs(name).__init__.__doc__)
    ours = [(f.name, repr(f.default)) for f in fields(getattr(openzl, name))]
    assert set(ours) <= set(options)


@pytest.mark.parametrize("dtype", ["uint8", "int16", "float16", "float32", "uint64"])
@pytest.mark.parametrize("name", openzl.__all__)
def test_openzl_reads_the_frame_without_geozl(name, dtype):
    tile = np.full((9, 9), 3, dtype) if name == "Constant" else _tile(dtype)
    codec = getattr(openzl, name)()
    codecs = (codec,) if name in ENDINGS else (codec, Zstd())
    if WIDTH.get(name, tile.itemsize) != tile.itemsize:
        with pytest.raises(ValueError, match=f"{name} takes samples of"):
            _roundtrip(tile, *codecs)
        return
    if name in ("Entropy", "Huffman"):
        codecs = TransposeSplit(), codec
    out = zl.DCtx().decompress(_roundtrip(tile, *codecs))[0]
    assert out.content.as_nparray().tobytes() == tile.tobytes()


@pytest.mark.parametrize("codec", [
    Huffman(), Compress(), Bitpack(), Zstd(compression_level=19),
    FieldLz(compression_level=1)], ids=repr)
def test_a_frame_is_the_one_that_openzl_writes(codec):
    tile = _tile("uint16")
    options = {f.name: getattr(codec, f.name) for f in fields(codec)}
    c = zl.Compressor()
    ending = _theirs(type(codec).__name__)(**options)(c)
    c.select_starting_graph(zl.nodes.DeltaInt()(c, zl.nodes.Zigzag()(c, ending)))
    cc = zl.CCtx()
    cc.ref_compressor(c)
    cc.set_parameter(zl.CParam.FormatVersion, zl.MAX_FORMAT_VERSION)
    theirs = cc.compress([zl.Input(zl.Type.Numeric, tile.ravel())])
    assert _roundtrip(tile, DeltaInt(), Zigzag(), codec) == bytes(theirs)


def test_the_options_change_the_frame():
    noisy = _tile("uint16") ^ (X * X * Y % 31).astype("uint16")
    fast, slow = (_roundtrip(noisy, Zstd(compression_level=level)) for level in (1, 19))
    assert len(slow) < len(fast)
    # A sorted table keeps close values close, and a predictor takes them.
    few = (np.round(30 * np.sin(X / 9) * np.cos(Y / 7)) * 1.7).astype("float32")
    chains = [(TokenizeNumeric(sort=sort), Planar(), Zigzag(), Entropy())
              for sort in (False, True)]
    assert len(_roundtrip(few, *chains[1])) < len(_roundtrip(few, *chains[0]))
    # Every sample is a multiple of 6.
    tile = _tile("uint16")
    divided = _roundtrip(tile, DivideBy(), Bitpack())
    assert len(divided) < len(_roundtrip(tile, Bitpack()))
    assert len(_roundtrip(tile, DivideBy(divisor=3), Bitpack())) >= len(divided)


def test_the_chain_goes_on_with_the_exponents():
    tile = _tile("float32")
    bands = np.stack([tile, tile * 2])
    _roundtrip(bands, Float32Deconstruct(), Planar(axis=0), Zigzag(), Entropy())
    _roundtrip(bands, Float32Deconstruct(), Delta(), Zigzag(), Pfor())


@pytest.mark.parametrize("tile, codecs, says", [
    (_tile("uint16"), (Constant(),), "Constant takes samples that are all the same"),
    (_tile("uint16"), (DivideBy(divisor=7), Pfor()), "does not divide every sample"),
    (_tile("uint32"), (Huffman(),), "samples of 1 or 2 bytes, and these have 4"),
    (np.arange(70000, dtype="uint32"), (TokenizeNumeric(), Entropy()),
     "Put TransposeSplit before it"),
    (_tile("float16"), (RangePack(), Float16Deconstruct(), Store()), "up to 2"),
    (_tile("uint16"), (DeltaInt(), Planar(), Pfor()), "Use Delta in place of DeltaInt"),
], ids=lambda value: repr(value) if isinstance(value, tuple) else "")
def test_a_tile_that_a_codec_cannot_take_says_why(tile, codecs, says):
    with pytest.raises(ValueError, match=says):
        geozl.compress(tile, geozl.chain(*codecs))


def test_the_options_are_checked():
    for bad in ({"divisor": 0}, {"divisor": -3}, {"divisor": 2**64}):
        with pytest.raises(ValueError, match="divisor"):
            DivideBy(**bad)
    for codec, bad in ((DivideBy, {"divisor": 2.5}), (TokenizeNumeric, {"sort": 1}),
                       (Zstd, {"compression_level": "9"})):
        with pytest.raises(TypeError, match=next(iter(bad))):
            codec(**bad)
    assert Zstd(compression_level=0) == Zstd()
    assert DivideBy(divisor=np.uint8(6)) == DivideBy(divisor=6)
