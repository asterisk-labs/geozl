"""The chain as an object. Building one takes the kernels alone, so this file
runs without libgeozl."""

import copy
import json
import pickle

import pytest

geozl = pytest.importorskip("geozl")

from geozl import (  # noqa: E402  after importorskip, on purpose
    Average,
    Chain,
    Delta,
    EcL2A,
    Lanes,
    Med,
    Nodata,
    Pfor,
    Planar,
    QuantLinear,
    QuantLog,
    QuantSqrt,
    WpStatic,
)
from geozl.openzl import (  # noqa: E402  after importorskip, on purpose
    DivideBy,
    Entropy,
    TokenizeNumeric,
    TransposeSplit,
    Zigzag,
    Zstd,
)

CHAINS = [
    geozl.chain(Pfor()),
    geozl.chain(Delta(axis=0), Med(axis=-1), Zigzag(), TransposeSplit(), Entropy()),
    geozl.chain(Nodata(), QuantLog("1%"), TokenizeNumeric(sort=True), Planar(), Zstd()),
    geozl.chain(Nodata(-9999), QuantLinear(0.5), WpStatic(), Zigzag(), Lanes()),
    geozl.chain(QuantSqrt(1, a=4, b=0.5), Average(), Zigzag(), Pfor()),
    geozl.chain(Nodata(0), EcL2A(rmse=20)),
    geozl.chain(DivideBy(divisor=6), Zstd(compression_level=19)),
    geozl.chain(Nodata(float("inf")), QuantLinear(2), Planar(), Zigzag(), Pfor()),
    geozl.chain(Nodata(float("-inf")), Zstd()),
]


@pytest.mark.parametrize("chain", CHAINS, ids=repr)
def test_a_chain_prints_the_code_that_builds_it(chain):
    only_geozl = {"geozl": geozl}
    assert eval(repr(chain), only_geozl) == chain
    assert [eval(repr(codec), only_geozl) for codec in chain] == list(chain)


def test_a_chain_does_not_print_the_defaults():
    chain = geozl.chain(Nodata(None), Delta(axis=-1), Planar(axis=-2), Zigzag(),
                        TokenizeNumeric(sort=False), Zstd(compression_level=None))
    assert repr(chain) == (
        "geozl.chain(geozl.Nodata(), geozl.Delta(), geozl.Planar(), "
        "geozl.openzl.Zigzag(), geozl.openzl.TokenizeNumeric(), geozl.openzl.Zstd())")


@pytest.mark.parametrize("chain", CHAINS, ids=repr)
def test_a_chain_comes_back_from_a_pickle_a_copy_and_json(chain):
    for back in (pickle.loads(pickle.dumps(chain)), copy.deepcopy(chain),
                 Chain.from_list(json.loads(json.dumps(chain.to_list(), allow_nan=False)))):
        assert type(back) is Chain
        assert back == chain


def test_to_list_writes_the_fields_that_every_binding_reads():
    chain = geozl.chain(Nodata(), QuantSqrt(1, a=4, b=2), Planar(), Zigzag(),
                        TokenizeNumeric(), Zstd(compression_level=9))
    assert chain.to_list() == [
        {"name": "Nodata"}, {"name": "QuantSqrt", "max_error": 1, "a": 4, "b": 2},
        {"name": "Planar", "axis": -2}, {"name": "openzl.Zigzag"},
        {"name": "openzl.TokenizeNumeric", "sort": False},
        {"name": "openzl.Zstd", "compression_level": 9},
    ]


@pytest.mark.parametrize("text", ["Infinity", "-Infinity"])
def test_a_list_holds_an_infinity_as_a_text(text):
    chain = geozl.chain(Nodata(float(text)), Zstd())
    assert chain.to_list()[0] == {"name": "Nodata", "value": text}
    assert Chain.from_list(chain.to_list()) == chain
    with pytest.raises(TypeError, match="must be a number"):
        Nodata(text)


def test_from_list_names_a_codec_it_does_not_know():
    with pytest.raises(ValueError, match="'Zigzag'"):
        Chain.from_list([{"name": "Zigzag"}, {"name": "openzl.Huffman"}])


def test_chains_are_equal_when_their_codecs_are():
    chain = geozl.chain(QuantLinear(1), Planar(), Pfor())
    same = geozl.chain(QuantLinear(1.0), Planar(axis=-2), Pfor())
    assert chain == same and hash(chain) == hash(same)
    assert chain != geozl.chain(QuantLinear(2), Planar(), Pfor())
    assert chain != geozl.chain(QuantLinear(1), Planar(axis=0), Pfor())
    assert chain != geozl.chain(QuantLinear(1), Med(), Pfor())


@pytest.mark.parametrize("codecs, name", [
    ([], "codecs"),
    ([Zigzag()] * 64 + [Zstd()], "codecs"),
    ([Planar()], "Planar"),
    ([Pfor(), Zstd()], "Pfor"),
    ([Zigzag(), Nodata(0), Zstd()], "Nodata"),
    ([Zigzag(), QuantLinear(2), Zstd()], "QuantLinear"),
    ([QuantLinear(2), QuantLog("1%"), Zstd()], "QuantLog"),
    ([Zigzag(), EcL2A(rmse=20)], "EcL2A"),
])
def test_a_chain_that_no_tile_can_use_is_refused(codecs, name):
    with pytest.raises(ValueError, match=name):
        geozl.chain(*codecs)


@pytest.mark.parametrize("items", [("planar", "pfor"), (Planar, Pfor),
                                   ([Planar(), Pfor()],)])
def test_a_chain_takes_codecs_and_nothing_else(items):
    with pytest.raises(TypeError, match=r"geozl\.Planar\(\)"):
        geozl.chain(*items)


@pytest.mark.parametrize("axis", [1.0, "0", None, True])
def test_an_axis_is_a_whole_number(axis):
    with pytest.raises(TypeError):
        Planar(axis=axis)
