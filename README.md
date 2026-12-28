<div align="center">
  <img src="docs/assets/svg/banner.svg" alt="GeoZL" width="750"/>
  <p>
    <a href="LICENSE"><img src="https://img.shields.io/badge/license-BSD--3--Clause-2b8a3e?style=flat-square" alt="License BSD-3-Clause"/></a>
    <a href="https://github.com/asterisk-labs/geozl/actions/workflows/ci.yml"><img src="https://github.com/asterisk-labs/geozl/actions/workflows/ci.yml/badge.svg?event=push" alt="CI"/></a>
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

| Language | Install | Docs |
|----------|---------|------|
| Python | `pip install geozl` | [README](bindings/python/README.md) |
| R | `install.packages("geozl", repos = "https://asterisk-labs.r-universe.dev")` | [README](bindings/r/README.md) |
| Julia | `Pkg.Registry.add(url="https://github.com/asterisk-labs/AsteriskRegistry"); Pkg.add("GeoZL")` | [README](bindings/julia/README.md) |
| JavaScript | `npm install @asterisk-labs/geozl` | [README](tools/wasm/README.md) |

PyPI has wheels for Linux, macOS on Apple silicon and Windows on x86-64.

## Quick start

A tile goes through a chain of codecs, in the order you write them. Each one works
on the numbers that the one before it left, and the last one stores them.

```python
import numpy as np
import geozl

y, x = np.mgrid[0:1024, 0:1024]
tile = (2000 + 8 * y + 5 * x).astype(np.uint16)

chain = geozl.chain(
    geozl.Planar(),
    geozl.openzl.Zigzag(),
    geozl.openzl.Entropy(),
)
frame = geozl.compress(tile, chain)
back = geozl.decompress(frame).view(tile.dtype).reshape(tile.shape)
```

`Planar()` keeps the difference between each pixel and a guess made from the pixels
on its left and above. `Zigzag()` turns those signed differences into small unsigned
numbers, and `Entropy()` stores the common ones with shorter codes. Those two come
from OpenZL, the library GeoZL is built on, so they are in `geozl.openzl`.

If you do not know which chain to use, `geozl.profile` tries the usual ones on a
tile and puts the smallest frame first.

```python
chain = geozl.profile(tile)[0]["chain"]
```

The [guide](https://asterisk.coop/geozl/guide.html) explains the other codecs,
NoData and compression with a bounded error.

## AI agent skill

Install the [GeoZL skill](https://github.com/asterisk-labs/geozl/blob/main/.claude/skills/geozl/SKILL.md) so coding agents know how to use the library.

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
