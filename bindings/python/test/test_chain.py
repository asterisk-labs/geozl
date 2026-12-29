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
    Wavelet,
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
    geozl.chain(Wavelet([Group([0, 2], rmse=0.5), Group([1], rmse=3, predicted_by=[0])])),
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


def test_to_list_writes_the_groups_that_every_binding_reads():
    chain = geozl.chain(Wavelet([Group([0, 2], rmse=4), Group([1], rmse=3, predicted_by=[0])]))
    assert chain.to_list() == [{"name": "Wavelet", "groups": [
        {"bands": [0, 2], "rmse": 4, "predicted_by": []},
        {"bands": [1], "rmse": 3, "predicted_by": [0]}]}]


@pytest.mark.parametrize("product", [EcL1C, EcL2A, EcLandsatL1, EcLandsatL2])
def test_from_list_reads_the_satellites_that_0_39_0_wrote(product):
    old = json.loads(f'[{{"name": "Nodata"}}, {{"name": "{product.__name__}", "rmse": 2.5}}]')
    assert Chain.from_list(old) == geozl.chain(Nodata(), product(rmse=2.5))


def test_a_satellite_is_the_list_of_its_groups():
    m10 = Group([1, 2, 3, 7], rmse=20)
    m20 = Group([4, 5, 6, 8, 10, 11], rmse=20, predicted_by=[m10])
    m60 = Group([0, 9], rmse=20, predicted_by=[m10, m20])
    assert EcL2A(rmse=20) == Wavelet([m10, m20, m60])
    assert hash(EcL2A(rmse=20)) == hash(Wavelet([m10, m20, m60]))
    assert EcL1C(rmse=20) == Wavelet([
        Group([1, 2, 3, 7], rmse=20),
        Group([4, 5, 6, 8, 11, 12], rmse=20, predicted_by=[0]),
        Group([0, 9], rmse=20, predicted_by=[0, 1]),
        Group([10], rmse=4)])
    assert EcLandsatL1(rmse=1) == Wavelet([
        Group([7], rmse=1),
        Group([0, 1, 2, 3, 4, 5, 6], rmse=1, predicted_by=[0]),
        Group([8], rmse=0.2),
        Group([9, 10], rmse=0.78)])
    assert EcLandsatL2(rmse=1) == Wavelet([
        Group([0, 1, 2, 3, 4, 5, 6], rmse=1), Group([7], rmse=0.806)])


def test_a_group_is_predicted_by_a_group_or_by_its_place():
    first, second = Group([0], rmse=1), Group([1], rmse=1)
    by_group = Wavelet([first, second, Group([2], rmse=1, predicted_by=[second, first])])
    by_place = Wavelet([first, second, Group([2], rmse=1, predicted_by=[0, 1])])
    assert by_group == by_place
    assert by_group.groups[2].predicted_by == (0, 1)
    with pytest.raises(ValueError, match="not in the list"):
        Wavelet([first, Group([2], rmse=1, predicted_by=[second])])


def test_one_band_and_one_group_need_no_list():
    first = Group(0, rmse=1)
    assert first == Group([0], rmse=1)
    assert Wavelet(first) == Wavelet([first])
    listed = Wavelet([first, Group([1, 2], rmse=1, predicted_by=[first])])
    for alone in first, 0:
        assert Wavelet([first, Group([1, 2], rmse=1, predicted_by=alone)]) == listed


@pytest.mark.parametrize("group, error, reason", [
    (lambda: Group([1.0], rmse=1), TypeError, "bands must be a whole number"),
    (lambda: Group("B8", rmse=1), TypeError, "bands must be a whole number"),
    (lambda: Group([64], rmse=1), ValueError, "bands must be from 0 to 63"),
    (lambda: Group([-1], rmse=1), ValueError, "bands must be from 0 to 63"),
    (lambda: Group(range(9), rmse=1), ValueError, "1 to 8 bands, got 9"),
    (lambda: Group([0], rmse="1"), TypeError, "rmse must be a number"),
    (lambda: Group([0], rmse=1, predicted_by=[8]), ValueError, "predicted_by must be"),
    (lambda: Wavelet([[0, 1]]), TypeError, r"a list of geozl\.Group"),
])
def test_a_group_that_c_cannot_hold_is_refused(group, error, reason):
    with pytest.raises(error, match=reason):
        group()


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
    ([Zigzag(), EcL2A(rmse=20)], "Wavelet"),
    ([Wavelet([])], "0 groups"),
    ([Wavelet([Group([k], rmse=1) for k in range(9)])], "9 groups"),
    ([Wavelet([Group([0, 2], rmse=1)])], "the 2nd band is in no group"),
    ([Wavelet([Group([0], rmse=1), Group([0], rmse=1)])], "the 1st band is named twice"),
    ([Wavelet([Group([0], rmse=1), Group([1], rmse=0)])], "the 2nd group has an rmse of 0"),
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
