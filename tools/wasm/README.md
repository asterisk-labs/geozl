# GeoZL for JavaScript

GeoZL compresses the tiles of satellite images, elevation models and other
rasters. This package is its C library built as a WebAssembly ES module. It opens the
frames that Python, R and Julia write, and they open the ones written here.

```sh
npm install @asterisk-labs/geozl
```

```js
import {createGeoZL} from '@asterisk-labs/geozl';

const tile = new Uint16Array(256 * 256);
for (let i = 0; i < tile.length; i++) {
  const x = i % 256, y = i >> 8;
  tile[i] = 1000 + 3 * x + 2 * y + (x * y) % 17;
}

const geozl = await createGeoZL();
const frame = geozl.compress(new Uint8Array(tile.buffer), {
  chain: [{name: 'Planar'}, {name: 'openzl.Zigzag'}, {name: 'Pfor'}],
  shape: [256, 256],
  dtype: 'uint16',
});
const back = new Uint16Array(geozl.decompress(frame).buffer);
```

A tile goes through a chain of codecs, one after another. Here `Planar` subtracts
from each sample a guess made with its neighbours, `openzl.Zigzag` turns the signed
differences into small unsigned numbers, and `Pfor` packs them in few bits. The
`openzl.` prefix marks a codec of OpenZL, the library GeoZL is built on. The
[JavaScript page](https://asterisk.coop/geozl/api-js.html) has every codec with its
fields.

This chain is lossless. To trade an error for a smaller frame, put
`{name: 'QuantLinear', max_error: 2}` in front, and each sample comes back within 2 of
its value. If 0 marks the missing samples, `{name: 'Nodata', value: 0}` goes first and
brings them back exactly.

The objects are the ones that `chain.to_list()` gives in Python. Let `geozl.profile`
find a chain there, save it as JSON and pass it here.

Samples go in and out as little-endian bytes. `shape` has the length of each axis, such
as `[bands, rows, columns]`, and the last axis is contiguous. The frame stores neither
`shape` nor `dtype`, so keep both beside it. Pass `maxOutputSize` to `decompress` when
a frame comes from somebody else.

The package runs in browsers and in Node.js 22 or newer. It has a module for runtimes
with WebAssembly Memory64, `geozl.wasm`, and one for the rest, such as Safari and
Node.js 22, `geozl32.wasm`. `createGeoZL` loads the one that runs. Both write the same
frames, and `geozl32.wasm` takes tiles under 512 MiB.

In a browser, serve the files of the package together, or pass `wasmUrl` and
`wasm32Url` to `createGeoZL` when the modules live elsewhere. A page without a bundler
imports `geozl_api.js` by its path.

## WebGPU decoding

In a browser, `createGpuDecoder` decodes with WebGPU and leaves the pixels in a
`GPUBuffer`.

```js
const decoder = await geozl.createGpuDecoder();
const [pixels] = await decoder.decompress([frame], 'uint16');
// pixels.buffer belongs to decoder.device
```

The
[JavaScript API](https://asterisk.coop/geozl/api-js.html#createGpuDecoder)
lists device requirements.

## Build

Building it needs Emscripten 4.0.19 or newer. The build writes the package, the two
modules with their `.js`, `geozl_api.js`, its TypeScript declarations and the GPU
programs in `geozl_wgsl.js`, to `core/build-wasm/wasm/`. OpenZL needs 64-bit pointers,
so `make wasm` builds `geozl32.wasm` from a copy of it with `openzl-32bit.patch`. A new
version of OpenZL needs that patch reviewed. `make webgpu-test` opens
Chrome without a window and compares the pixels of the GPU and the CPU. On a
machine whose GPU cannot decode, it checks that Chrome compiles the programs.

```sh
make wasm
make wasm-test
make webgpu-test
```
