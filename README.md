<div align="center">
  <img src="docs/assets/svg/banner.svg" alt="GeoZL" width="750"/>
  <p>
    <a href="LICENSE"><img src="https://img.shields.io/badge/license-BSD--3--Clause-2b8a3e?style=flat-square" alt="License BSD-3-Clause"/></a>
    <a href="https://github.com/asterisk-labs/geozl/actions/workflows/ci.yml"><img src="https://github.com/asterisk-labs/geozl/actions/workflows/ci.yml/badge.svg?event=push" alt="CI"/></a>
    <a href="https://github.com/asterisk-labs/geozl/actions/workflows/gpu.yml"><img src="https://github.com/asterisk-labs/geozl/actions/workflows/gpu.yml/badge.svg?event=push" alt="GPU tests"/></a>
    <img src="coverage.svg" alt="Coverage"/>
    <a href="https://pypi.org/project/geozl"><img src="https://img.shields.io/pypi/v/geozl?label=python&logo=python&logoColor=white&color=3776AB&style=flat-square" alt="Python"/></a>
    <a href="https://asterisk-labs.r-universe.dev/geozl"><img src="https://asterisk-labs.r-universe.dev/badges/geozl" alt="R-universe"/></a>
    <a href="bindings/julia/README.md"><img src="https://img.shields.io/badge/julia-GeoZL.jl-9558B2?logo=julia&logoColor=white&style=flat-square" alt="Julia"/></a>
    <a href="https://www.npmjs.com/package/@asterisk-labs/geozl"><img src="https://img.shields.io/npm/v/%40asterisk-labs%2Fgeozl?label=npm&logo=npm&style=flat-square" alt="npm"/></a>
    <a href="https://github.com/asterisk-labs/geozl/actions/workflows/platforms.yml"><img src="https://img.shields.io/badge/platform-Linux%20%7C%20macOS%20%7C%20Windows-0078D6?style=flat-square" alt="Linux, macOS and Windows"/></a>
    <a href="https://github.com/facebook/openzl"><img src="https://img.shields.io/badge/built%20on-OpenZL-6f42c1?style=flat-square" alt="Built on OpenZL"/></a>
  </p>
</div>

---

GeoZL extends [OpenZL](https://github.com/facebook/openzl) with codecs designed
for Earth observation data. It adds spatial prediction, NoData
handling, efficient integer packing and bounded-error quantization for
multidimensional numeric arrays. The same core is available from C, Python, R,
Julia and JavaScript.

## Bindings

| Language | Install | Role | Docs |
|----------|---------|------|------|
| Python | `pip install geozl` | full API and OpenZL nodes | [README](bindings/python/README.md) |
| R | `install.packages("geozl", repos = "https://asterisk-labs.r-universe.dev")` | chain, compress, decompress, profile | [README](bindings/r/README.md) |
| Julia | `Pkg.Registry.add(url="https://github.com/asterisk-labs/AsteriskRegistry"); Pkg.add("GeoZL")` | chain, compress, decompress, profile | [README](bindings/julia/README.md) |
| JavaScript | `npm install @asterisk-labs/geozl` | compress, decompress | [README](tools/wasm/README.md) |

GeoZL can also decode on NVIDIA GPUs through CUDA, AMD GPUs through HIP, Apple
GPUs through Metal and supported GPUs through Vulkan. In Python,
`geozl.GpuDecoder` returns NumPy arrays. The C API in
[`geozl/gpu.h`](core/include/geozl/gpu.h) can also leave the samples in GPU
memory, as the [GPU decoding guide](https://asterisk.coop/geozl/api-gpu.html)
describes.
The library embeds PTX for CUDA, HIP source for AMD, Metal source for Apple and
SPIR-V for Vulkan, so building needs no CUDA toolkit or ROCm. HIP needs ROCm 7
or later at run time. CUDA needs a Volta or newer NVIDIA GPU and a driver
for CUDA 12.2 or newer, since the PTX is built with CUDA 12.2 and a driver only
loads PTX up to its own version.
[Loading the embedded modules](https://asterisk.coop/geozl/slang.html#loading)
explains how the library loads them, and the
[platform matrix](https://github.com/asterisk-labs/geozl/actions/workflows/platforms.yml)
builds and tests the source builds.

| Platform | Python package | GPU decode |
|----------|----------------|------------|
| Linux x86-64 | wheel on PyPI | CUDA, HIP and Vulkan |
| macOS arm64 | wheel on PyPI | Apple GPUs, through Metal |
| Linux arm64 | wheel on PyPI | CUDA (untested) and Vulkan |
| Windows x86-64 | wheel on PyPI | no |
| macOS x86-64, Windows arm64 | build from this repository | no |

## Quick start

A tile goes through a chain of codecs, in the order you write them. Here `Planar()`
predicts each pixel from the ones on its left and above and keeps the difference,
and `Zigzag()` writes the signed differences as small unsigned numbers.
`Transpose()` puts the first byte of every number together and then the second, and
does not swap the axes of the tile. `Entropy()` gives the most frequent bytes the
shortest codes.

```python
import numpy as np
import geozl
from geozl import Entropy, Planar, Transpose, Zigzag

y, x = np.mgrid[0:1024, 0:1024]
tile = (2000 + 8 * y + 5 * x).astype(np.uint16)

chain = geozl.chain(Planar(), Zigzag(), Transpose(), Entropy())
frame = geozl.compress(tile, chain)
back = geozl.decompress(frame).view(tile.dtype).reshape(tile.shape)
```

If you do not know which codecs suit your data, `geozl.profile` tries the usual chains
on a tile and sorts them by compression ratio.

```python
rows = geozl.profile(tile)
print(rows)                                   # one line per chain
frame = geozl.compress(tile, rows[0]["chain"])
```

## AI agent skill

Install the [GeoZL skill](https://github.com/asterisk-labs/geozl/blob/main/.claude/skills/geozl/SKILL.md) so coding agents know its codecs, its chains and its bounded-error rules.

```bash
npx skills add asterisk-labs/geozl
```

## Development

```bash
make submodules
make test       # C tests and pytest
make help       # R, Julia, wasm, sanitizers and fuzzing
```

## Acknowledgements

<p align="center">
  Part of <a href="https://www.earthcompress.org">Earth Compress</a>, funded by
  <a href="https://www.aria.org.uk/">ARIA</a> and co-led by
  <a href="https://asterisk.coop">Asterisk Labs</a> and <a href="https://noc.ac.uk/">NOC</a>.
</p>

<p align="center">
  <a href="https://asterisk.coop"><img src="docs/assets/svg/partners/asterisk.svg" alt="Asterisk Labs" height="26"></a>
  &nbsp;&nbsp;&nbsp;&nbsp;
  <a href="https://asterisk.coop/project-pages/earth-compress.html"><img src="docs/assets/svg/partners/earth-compress.svg" alt="Earth Compress" height="28"></a>
  &nbsp;&nbsp;&nbsp;&nbsp;
  <a href="https://noc.ac.uk/"><img src="docs/assets/svg/partners/noc.svg" alt="National Oceanography Centre" height="40"></a>
  &nbsp;&nbsp;&nbsp;&nbsp;
  <a href="https://www.aria.org.uk/"><img src="docs/assets/svg/partners/aria.svg" alt="ARIA" height="38"></a>
</p>

## License

BSD-3-Clause.
