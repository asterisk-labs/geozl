"""Categorical. One pass over the stream picks constant, field_lz or entropy
from the share the dominant symbol holds, and OpenZL records which one it took,
so there is no header here and no decoder to register.
"""
import numpy as np
import pytest

geozl = pytest.importorskip("geozl")

from geozl import Categorical, Delta, _2d  # noqa: E402  after importorskip, on purpose
from geozl.openzl import (  # noqa: E402  after importorskip, on purpose
    Entropy,
    FieldLz,
    TransposeSplit,
    Zigzag,
)

try:
    _2d._load_lib_full()
except OSError:  # pragma: no cover - depends on how the build was configured
    pytest.skip("libgeozl not built, rebuild with FULL=ON",
                allow_module_level=True)

W = 256


def _classes(dominance, classes=8, dtype=np.uint8, edge=W):
    """A field where one class takes `dominance` of it and the rest split the
    remainder. Not blobs, so there is little run structure to find."""
    rng = np.random.default_rng(0)
    out = rng.integers(1, classes, (edge, edge))
    out[rng.random((edge, edge)) < dominance] = 0
    return out.astype(dtype)


def _size(arr, *codecs):
    return len(geozl.compress(arr, geozl.chain(*codecs)))


def _roundtrip(arr, *codecs):
    frame = geozl.compress(arr, geozl.chain(*codecs))
    return geozl.decompress(frame).view(arr.dtype).reshape(arr.shape)


@pytest.mark.parametrize("dominance", [1.0, 0.99, 0.5, 0.0])
@pytest.mark.parametrize("dtype", [np.uint8, np.uint16, np.int8, np.int16],
                         ids=lambda d: np.dtype(d).name)
def test_every_branch_round_trips(dominance, dtype):
    arr = _classes(dominance, dtype=dtype)
    assert np.array_equal(_roundtrip(arr, Categorical()), arr)


def test_a_single_class_takes_the_constant_arm():
    """84 per cent of the patches this exists for hold one value, and that arm
    carries most of the saving. It has to stay flat as the raster grows, which
    is what tells it apart from an entropy backend that merely does well."""
    small = np.full((64, 64), 3, np.uint8)
    large = np.full((1024, 1024), 3, np.uint8)
    size = _size(large, Categorical())
    assert size < 64
    assert size - _size(small, Categorical()) < 8
    assert size < _size(large, Entropy()) / 4


def test_the_constant_arm_survives_a_predictor_in_front_of_it():
    """With a predictor the branch sees the residual, not the classes, and a
    constant raster has a constant residual too."""
    arr = np.full((256, 256), 7, np.uint8)
    codecs = Delta(axis=-2), Zigzag(), Categorical()
    assert _size(arr, *codecs) < 64
    assert np.array_equal(_roundtrip(arr, *codecs), arr)


def test_a_skewed_field_does_not_lose_to_either_fixed_ending_by_much():
    """The dispatch cannot beat whichever fixed ending happens to win, it can
    only avoid being far from it without being told which raster it has."""
    for dominance in (1.0, 0.99, 0.5):
        arr = _classes(dominance)
        best = min(_size(arr, Entropy()), _size(arr, FieldLz()))
        assert _size(arr, Categorical()) <= best * 1.8, dominance


def test_the_smallest_raster_still_takes_a_branch():
    """Below 16 samples OpenZL stores the stream whatever the ending, so the
    branch starts at 16."""
    for n in (16, 17, 64):
        arr = np.full((1, n), 5, np.uint8)
        assert np.array_equal(_roundtrip(arr, Categorical()), arr)
        assert _size(arr, Categorical()) < _size(arr, FieldLz())


def test_profile_tries_it_on_a_class_raster():
    rows = geozl.profile(_classes(0.9, edge=64), reps=1)
    assert any(r["chain"] == geozl.chain(Categorical()) for r in rows)


@pytest.mark.parametrize("dtype", [np.uint32, np.uint64])
def test_it_needs_transpose_past_two_bytes(dtype):
    """Its entropy arm tops out at 2 bytes, and the other two take any width, so
    without a cap the same chain would compress a raster whose dominant share
    is high and refuse the same raster once it is not."""
    arr = _classes(0.5, dtype=dtype, edge=32)
    with pytest.raises(ValueError, match="Transpose"):
        _roundtrip(arr, Categorical())
    assert np.array_equal(_roundtrip(arr, TransposeSplit(), Categorical()), arr)
