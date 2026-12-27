# geozl

Python bindings to [libgeozl](https://github.com/asterisk-labs/geozl), the
geospatial codec extensions for [OpenZL](https://github.com/facebook/openzl).

A chain is a list of codecs that a tile goes through in order. `compress` runs a
tile through one, and `decompress` needs nothing but the frame.

```python
import numpy as np
import geozl
from geozl import Entropy, Planar, Transpose, Zigzag

tile = np.fromfile("b04.raw", dtype=np.uint16).reshape(1024, 1024)

chain = geozl.chain(Planar(), Zigzag(), Transpose(), Entropy())
frame = geozl.compress(tile, chain)
back = geozl.decompress(frame).view(np.uint16).reshape(1024, 1024)
```

`Planar` keeps how far each pixel is from a guess made with its neighbours.
`Zigzag` writes those signed differences as small unsigned numbers, `Transpose`
groups the bytes of the samples by position, and `Entropy` gives the shortest
codes to the most common bytes. The same chain serves tiles of other shapes. On a
`(bands, rows, columns)` tile, `Planar(axis=0)` compares each band with the one
before it.

`profile` tries several chains on a tile and sorts them by ratio. Print the
result to see the table, and take the chain of the first row. With `full=True` it
tries every codec that compares neighbours.

```python
rows = geozl.profile(tile)
print(rows)
best = rows[0]["chain"]
```

These chains are lossless. A quantizer in front of the other codecs makes smaller
frames with an error that you choose. `QuantLinear(2)` keeps each sample within 2
of its value, and `QuantLog("1%")` within 1 % of it. `QuantSqrt(1, a=4, b=1)`
allows an error of `sqrt(4 + x)`, which grows with the sample as the noise of a
sensor does, and `geozl.lossy.fit_noise` measures `a` and `b` on a tile.
`Nodata(0)` goes before the quantizer and brings the pixels of value 0 back as
they were.

```python
from geozl import Nodata, QuantLinear

chain = geozl.chain(Nodata(0), QuantLinear(2), Planar(), Zigzag(), Transpose(),
                    Entropy())
rows = geozl.profile(tile, error=2, nodata=0)
```

`EcL1C`, `EcL2A`, `EcLandsatL1` and `EcLandsatL2` code all the bands of a
Sentinel-2 or Landsat image together and hold a root mean square error. The tile
is `uint16` with one plane for each band, and the bands of coarser pixels are
repeated to the finest grid.

```python
from geozl import EcL2A

bands = np.fromfile("l2a.raw", dtype=np.uint16).reshape(12, 1024, 1024)
frame = geozl.compress(bands, geozl.chain(EcL2A(rmse=20)))
```

A chain is one codec after another. For a graph with branches, `geozl.lossless`
and `geozl.lossy` have the codecs as nodes, apart from `lanes` and
`planar_zigzag_lanes`, to place in an OpenZL graph yourself.
`geozl.register_decoders` teaches a `DCtx` to read what they wrote.

Prebuilt wheels are published for Linux x86-64 with CUDA, HIP and Vulkan,
Linux arm64 with CUDA and Vulkan, macOS arm64 with Metal and Windows x86-64.
Use `geozl.GpuDecoder("hip")` on an AMD GPU with ROCm 7 or later. Device decode
needs a compatible GPU. A source install on
another platform has to build the native library first; see the build
instructions in the repository.

The full documentation, the codec catalogue and the wire format live in the
[repository](https://github.com/asterisk-labs/geozl).
