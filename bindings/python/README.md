# geozl

Python bindings to [libgeozl](https://github.com/asterisk-labs/geozl), the
geospatial codec extensions for [OpenZL](https://github.com/facebook/openzl).

A chain is a list of codecs that a tile goes through in order. `compress` runs a
tile through one, and `decompress` needs nothing but the frame.

```python
import numpy as np
import geozl

tile = np.fromfile("b04.raw", dtype=np.uint16).reshape(1024, 1024)

chain = geozl.chain(
    geozl.Planar(),
    geozl.openzl.Zigzag(),
    geozl.openzl.Entropy(),
)
frame = geozl.compress(tile, chain)
back = geozl.decompress(frame).view(np.uint16).reshape(1024, 1024)
```

`Planar()` keeps how far each pixel is from a guess made with its neighbours.
`Zigzag()` writes those signed differences as small unsigned numbers, and
`Entropy()` gives the shortest codes to the most common ones. Those two come from
OpenZL, the library GeoZL is built on, so they are in `geozl.openzl`.

The same chain serves tiles of other shapes. On a `(bands, rows, columns)` tile,
`Planar(axis=0)` compares each band with the one before it.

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
chain = geozl.chain(
    geozl.Nodata(0),
    geozl.QuantLinear(2),
    geozl.Planar(),
    geozl.openzl.Zigzag(),
    geozl.openzl.Entropy(),
)
rows = geozl.profile(tile, error=2, nodata=0)
```

`Wavelet` codes all the bands of a satellite image together and holds a root mean
square error in each group of bands. `EcL1C`, `EcL2A`, `EcLandsatL1` and
`EcLandsatL2` have the groups of Sentinel-2 and Landsat, and `geozl.Group` writes
those of another satellite. The tile is `uint16` or `int16` with one plane for each
band, and the bands of coarser pixels are repeated to the finest grid.

```python
bands = np.fromfile("l2a.raw", dtype=np.uint16).reshape(12, 1024, 1024)
frame = geozl.compress(bands, geozl.chain(geozl.EcL2A(rmse=20)))
```

A chain is one codec after another. For a graph with branches, `geozl.lossless`
and `geozl.lossy` have the codecs as nodes, apart from `lanes` and
`planar_zigzag_lanes`, to place in an OpenZL graph yourself.
`geozl.register_decoders` teaches a `DCtx` to read what they wrote.

`geozl.GpuDecoder` decodes frames on a GPU. `geozl.profile` marks
[chains a GPU can decode](https://asterisk.coop/geozl/guide.html#gpu). Other frames
decode on the CPU before their samples move to the GPU. With CUDA, HIP and Metal the
samples stay on the card, and PyTorch takes them there without a copy. On Metal that
needs PyTorch 2.10 or later. `x.numpy()` copies them to the host.

```python
import torch

with geozl.GpuDecoder("cuda") as gpu:
    pixels, = gpu.decompress([frame], np.uint16)
bands = torch.from_dlpack(pixels).reshape(12, 1024, 1024)
```

On an Intel card open `geozl.GpuDecoder(sycl_queue=queue)`, where `queue` is
`torch.xpu.current_stream().sycl_queue`.

Prebuilt wheels are published for Linux x86-64 with CUDA, HIP and Vulkan,
Linux arm64 and Windows x86-64 with CUDA and Vulkan, and macOS arm64 with Metal.
Use `geozl.GpuDecoder("hip")` on an AMD GPU with ROCm 7 or later. Device decode
needs a compatible GPU. A source install on
another platform has to build the native library first; see the build
instructions in the repository.

The full documentation, the codec catalogue and the wire format live in the
[repository](https://github.com/asterisk-labs/geozl).
