import assert from 'node:assert/strict';
import {createHash} from 'node:crypto';
import {readFileSync} from 'node:fs';
import {describe, it} from 'node:test';

import {createGeoZL as create} from '../geozl_api.js';

const golden = process.env.GEOZL_GOLDEN_DIR;
assert.ok(golden, 'GEOZL_GOLDEN_DIR is required');

// The module to test, 64 or 32.
const bits = process.env.GEOZL_WASM_BITS ?? '64';
const wide = bits === '64';
const word = wide ? BigInt : Number;
const {default: createModule} = await import(wide ? '../geozl.js' : '../geozl32.js');
const createGeoZL = (options) => create({memory64: wide, ...options});

describe(`GeoZL wasm${bits}`, () => {
  it('roundtrips a uint16 raster', async () => {
    const geozl = await createGeoZL();
    const data = new Uint8Array(64 * 64 * 2);
    const view = new DataView(data.buffer);
    for (let y = 0; y < 64; y++) {
      for (let x = 0; x < 64; x++) view.setUint16((y * 64 + x) * 2, 2000 + 8 * y + 5 * x, true);
    }
    const frame = geozl.compress(data, {
      chain: [{name: 'Planar'}, {name: 'openzl.Zigzag'}, {name: 'Pfor'}],
      shape: [64, 64],
      dtype: 'uint16',
    });
    assert.ok(frame.length < data.length);
    assert.deepEqual(geozl.decompress(frame), data);
  });

  it('takes the wasm location as a URL object', async () => {
    const url = new URL(wide ? '../geozl.wasm' : '../geozl32.wasm', import.meta.url);
    for (const options of [wide ? {wasmUrl: url} : {wasm32Url: url}, {locateFile: () => url}]) {
      const geozl = await createGeoZL(options);
      const data = new Uint8Array(64);
      const frame = geozl.compress(data, {chain: [{name: 'openzl.Zstd'}], shape: [8, 8], dtype: 'uint8'});
      assert.deepEqual(geozl.decompress(frame), data);
    }
  });

  it('checks the options and output limits', async () => {
    const geozl = await createGeoZL();
    const chain = [{name: 'openzl.Zstd'}];
    assert.throws(
      () => geozl.compress(new Uint8Array(10), {chain, shape: [2, 4], dtype: 'uint16'}),
      /shape \[2, 4\] has 16 bytes/,
    );
    const data = new Uint8Array(64);
    const options = {chain, shape: [8, 8], dtype: 'uint8'};
    assert.throws(() => geozl.compress(data, {...options, coeffs: [[1]]}), /coeffs/);
    const frame = geozl.compress(data, options);
    assert.throws(() => geozl.decompress(frame, {maxOutputSize: 63}), /maxOutputSize/);
    assert.throws(() => geozl.decompress(frame, {max_output_size: 63}), {name: 'TypeError', message: /max_output_size/});
  });

  it('compresses noise into the bound and refuses an unreadable frame', async () => {
    const geozl = await createGeoZL();
    const data = new Uint8Array(4096 * 8);
    let s = 7;
    for (let i = 0; i < data.length; i++) {
      s = (Math.imul(s, 1664525) + 1013904223) >>> 0;
      data[i] = s >>> 24;
    }
    const predicted = [{name: 'Planar'}, {name: 'openzl.Zigzag'}];
    for (const chain of [
      [{name: 'openzl.Zstd'}],
      [...predicted, {name: 'Pfor'}],
      [...predicted, {name: 'Lanes'}],
    ]) {
      const frame = geozl.compress(data, {chain, shape: [64, 64], dtype: 'uint64'});
      assert.ok(frame.length <= data.length + 64 + 2 * 16, JSON.stringify(chain));
      assert.deepEqual(geozl.decompress(frame), data);
    }
    assert.throws(() => geozl.decompress(new Uint8Array(16).fill(3)), /unreadable frame/);
  });

  it('keeps NaN and applies a bounded error', async () => {
    const geozl = await createGeoZL();
    const data = new Uint8Array(32 * 32 * 4);
    const src = new DataView(data.buffer);
    for (let i = 0; i < 32 * 32; i++) src.setFloat32(i * 4, i % 97 === 0 ? NaN : i / 7, true);
    for (const [quantizer, bound] of [
      [{name: 'QuantLinear', max_error: 0.5}, () => 0.5],
      [{name: 'QuantLog', max_error: '1%'}, (x) => 0.01 * x],
      [{name: 'QuantSqrt', max_error: 0.5, a: 4, b: 1}, (x) => 0.5 * Math.sqrt(4 + x)],
    ]) {
      const frame = geozl.compress(data, {
        chain: [quantizer, {name: 'Planar'}, {name: 'openzl.Zigzag'}, {name: 'openzl.Zstd'}],
        shape: [32, 32],
        dtype: 'float32',
      });
      const back = new DataView(geozl.decompress(frame).buffer);
      for (let i = 0; i < 32 * 32; i++) {
        const expected = src.getFloat32(i * 4, true);
        const actual = back.getFloat32(i * 4, true);
        if (Number.isNaN(expected)) assert.ok(Number.isNaN(actual));
        else assert.ok(Math.abs(expected - actual) <= bound(expected), `${quantizer.name} sample ${i}`);
      }
    }
  });

  it('keeps the value of Nodata exact beside a quantizer', async () => {
    const geozl = await createGeoZL();
    for (const [dtype, tile, value] of [
      ['int16', Int16Array.from({length: 1024}, (_, i) => 40 * (i - 512)), -9999],
      ['float32', Float32Array.from({length: 1024}, (_, i) => 40 * (i - 512)), -9999],
      ['int64', BigInt64Array.from({length: 1024}, (_, i) => 2n ** 60n + BigInt(i)), 2n ** 60n + 501n],
    ]) {
      tile[7] = value;
      const decoded = (...first) => {
        const chain = [...first, {name: 'QuantLinear', max_error: 3}, {name: 'openzl.Zstd'}];
        const frame = geozl.compress(new Uint8Array(tile.buffer), {chain, shape: [1024], dtype});
        return new tile.constructor(geozl.decompress(frame).buffer)[7];
      };
      assert.notEqual(decoded(), value, dtype);
      assert.equal(decoded({name: 'Nodata', value}), value, dtype);
    }
    // JSON.parse rounds this one to 2**63.
    const chain = JSON.parse('[{"name": "Nodata", "value": 9223372036854775807}, {"name": "Pfor"}]');
    assert.throws(() => geozl.compress(new Uint8Array(8), {chain, shape: [1], dtype: 'int64'}), /BigInt/);
  });

  it('takes a BigInt and the infinities of Python in Nodata', async () => {
    const geozl = await createGeoZL();
    for (const [dtype, type] of [['float32', Float32Array], ['float64', Float64Array]]) {
      const frame = (sample, value) => {
        const tile = type.from({length: 64}, (_, i) => (i % 5 ? i : sample));
        const chain = [{name: 'Nodata', value}, {name: 'QuantLinear', max_error: 2}, {name: 'openzl.Zstd'}];
        return geozl.compress(new Uint8Array(tile.buffer), {chain, shape: [64], dtype});
      };
      assert.deepEqual(frame(-9999, -9999n), frame(-9999, -9999), dtype);
      for (const value of [Infinity, -Infinity]) {
        assert.deepEqual(frame(value, String(value)), frame(value, value), dtype);
      }
      assert.throws(() => frame(0, 10n ** 400n), {name: 'RangeError', message: new RegExp(`does not fit ${dtype}`)});
      assert.throws(() => frame(0, '5'), {name: 'TypeError', message: /a number or a BigInt/});
    }
  });

  it('predicts along the axis of a codec', async () => {
    const geozl = await createGeoZL();
    // A row repeats one random value, and the bands are equal.
    const rows = createHash('sha512').digest();
    const data = Uint8Array.from({length: 4 * 64 * 64}, (_, i) => rows[(i >> 6) % 64]);
    const size = (delta) =>
      geozl.compress(data, {chain: [delta, {name: 'Pfor'}], shape: [4, 64, 64], dtype: 'uint8'}).length;
    const left = size({name: 'Delta'});
    const band = size({name: 'Delta', axis: 0});
    const above = size({name: 'Delta', axis: -2});
    assert.ok(left < band && band < above, `${left}, ${band} and ${above} bytes`);
  });

  it('says what is wrong with a chain', async () => {
    const geozl = await createGeoZL();
    const compress = (...chain) => () =>
      geozl.compress(new Uint8Array(64), {chain, shape: [8, 8], dtype: 'uint8'});
    const pfor = {name: 'Pfor'};
    assert.throws(compress({name: 'planar'}, pfor), {name: 'RangeError', message: /Planar/});
    assert.throws(compress({name: 'Zigzag'}, pfor), {name: 'RangeError', message: /openzl\.Zigzag/});
    assert.throws(compress({name: 'Planar', axes: 0}, pfor), {name: 'TypeError', message: /axis/});
    // The int32 of this one would be -2, another axis.
    assert.throws(compress({name: 'Planar', axis: 2 ** 32 - 2}, pfor), {name: 'TypeError', message: /axis/});
    assert.throws(compress({name: 'Planar', axis: 0n}, pfor), {name: 'TypeError', message: /axis/});
    assert.throws(compress({name: 'QuantLinear'}, pfor), {name: 'TypeError', message: /max_error/});
    assert.throws(compress({name: 'QuantSqrt', max_error: 1, a: 4}, pfor), /both a and/);
    assert.throws(compress({name: 'QuantSqrt', max_error: 1, a: 0, b: 0}, pfor), /positive b/);
    assert.throws(compress({name: 'Nodata', value: 256}, pfor), /does not fit uint8/);
    assert.throws(compress({name: 'Nodata', value: 'Infinity'}, pfor), /whole number on uint8/);
    assert.throws(compress(pfor, {name: 'openzl.Zigzag'}), {code: 21, message: /Pfor/});
    for (const divisor of [0, 1.5, -2, 2 ** 53, 2n ** 64n, '10']) {
      assert.throws(compress({name: 'openzl.DivideBy', divisor}, pfor), {name: 'RangeError', message: /divisor/});
    }
    assert.throws(compress({name: 'openzl.TokenizeNumeric', sort: 1}, pfor), {name: 'TypeError', message: /sort/});
    assert.throws(compress({name: 'openzl.Zstd', compression_level: '9'}), /compression_level/);
    const group = {bands: [0], rmse: 1};
    assert.throws(compress({name: 'EcL2A'}), {name: 'TypeError', message: /rmse/});
    assert.throws(compress({name: 'EcL2A', rmse: 0}), {code: 21, message: /rmse of 0/});
    assert.throws(compress({name: 'Wavelet'}), {name: 'TypeError', message: /groups/});
    assert.throws(compress({name: 'Wavelet', groups: []}), {code: 21, message: /0 groups/});
    assert.throws(compress({name: 'Wavelet', groups: Array(9).fill(group)}), {code: 21, message: /9 groups/});
    for (const [wrong, message] of [
      [{bands: 0}, /bands/],
      [{bands: [64]}, /bands/],
      [{bands: [0, 1, 2, 3, 4, 5, 6, 7, 8]}, /bands/],
      [{rmse: '1'}, /rmse/],
      [{predicted_by: [8]}, /predicted_by/],
      [{predictedBy: [0]}, /predictedBy/],
    ]) {
      assert.throws(compress({name: 'Wavelet', groups: [{...group, ...wrong}]}), {name: 'TypeError', message});
    }
  });

  it('gives the tile back from every codec of OpenZL', async () => {
    const geozl = await createGeoZL();
    const [zigzag, store] = [{name: 'openzl.Zigzag'}, {name: 'openzl.Store'}];
    const tile = (type, value) => new Uint8Array(type.from({length: 4096}, (_, i) => value(i)).buffer);
    const ramp = tile(Uint16Array, (i) => 40 * (i % 64) + 100 * (i >> 6));
    const reals = tile(Float32Array, (i) => i / 7);
    for (const [dtype, data, ...chain] of [
      ['uint16', ramp, {name: 'Delta'}, zigzag, {name: 'openzl.Entropy'}],
      ['uint16', ramp, {name: 'openzl.DeltaInt'}, zigzag, {name: 'openzl.Huffman'}],
      ['uint16', ramp, {name: 'openzl.DivideBy'}, {name: 'openzl.Bitpack'}],
      ['uint16', ramp, {name: 'openzl.DivideBy', divisor: 20n}, {name: 'openzl.RangePack'}, {name: 'openzl.Compress'}],
      ['uint16', ramp, {name: 'openzl.TransposeSplit'}, {name: 'openzl.Fse'}],
      ['uint16', ramp, {name: 'openzl.TokenizeNumeric'}, {name: 'openzl.FieldLz', compression_level: -1}],
      ['uint16', ramp, {name: 'openzl.TokenizeNumeric', sort: true}, {name: 'Delta'}, store],
      ['uint16', ramp, {name: 'openzl.TransposeSplit'}, {name: 'openzl.Zstd', compression_level: 19}],
      ['float16', ramp, {name: 'openzl.Float16Deconstruct'}, store],
      ['uint16', ramp, {name: 'openzl.BFloat16Deconstruct'}, {name: 'openzl.Flatpack'}],
      ['float32', reals, {name: 'openzl.Float32Deconstruct'}, store],
      ['uint8', new Uint8Array(4096).fill(7), {name: 'openzl.Constant'}],
    ]) {
      const frame = geozl.compress(data, {chain, shape: [64, 64], dtype});
      assert.deepEqual(geozl.decompress(frame), data, chain.map(({name}) => name).join(', '));
    }
  });

  // Node has no WebGPU. tests/webgpu.js decodes in a browser.
  it('says why there is no GPU decoder', async () => {
    const geozl = await createGeoZL();
    await assert.rejects(geozl.createGpuDecoder({batch: 1}), {name: 'TypeError', message: /batch/});
    await assert.rejects(geozl.createGpuDecoder({verify: 1}), {name: 'TypeError', message: /verify/});
    await assert.rejects(geozl.createGpuDecoder(), /no WebGPU/);
  });

  it('says that there is no memory for the frames of the GPU decoder', async () => {
    const mod = await createModule();
    const [none, one, room, frames] = [0, 1, 256, wide ? 2 ** 60 : 2 ** 30].map(word);
    const error = mod._geozl_wasm_malloc(room);
    assert.equal(mod._geozl_wasm_gpu_decode(none, none, none, frames, one, none, none, error, room), 1);
    assert.equal(mod.UTF8ToString(Number(error)), 'out of memory');
  });

  it('writes the frame of Python from the chain of Python', async () => {
    const geozl = await createGeoZL();
    const frame = new Uint8Array(readFileSync(`${golden}/frames/nodata-sentinel-int32.zl`));
    const chain = JSON.parse(`[{"name": "Nodata", "value": -9999}, {"name": "Planar", "axis": -2},
      {"name": "openzl.Zigzag"}, {"name": "openzl.TransposeSplit"}, {"name": "openzl.Entropy"}]`);
    const tile = geozl.decompress(frame);
    assert.deepEqual(geozl.compress(tile, {chain, shape: [64, 64], dtype: 'int32'}), frame);
  });

  it('writes the same frame from a satellite and from its groups', async () => {
    const geozl = await createGeoZL();
    const shape = [12, 40, 48];
    const tile = Uint16Array.from({length: 12 * 40 * 48}, (_, i) => 900 + 300 * Math.sin(i / 40) + (i % 7));
    const compress = (codec) =>
      geozl.compress(new Uint8Array(tile.buffer), {chain: [codec], shape, dtype: 'uint16'});
    const frame = compress({name: 'EcL2A', rmse: 20});
    const groups = [
      {bands: [1, 2, 3, 7], rmse: 20},
      {bands: [4, 5, 6, 8, 10, 11], rmse: 20, predicted_by: [0]},
      {bands: [0, 9], rmse: 20, predicted_by: [0, 1]},
    ];
    assert.deepEqual(compress({name: 'Wavelet', groups}), frame);
    const back = new Uint16Array(geozl.decompress(frame).buffer);
    const squares = tile.reduce((sum, value, i) => sum + (value - back[i]) ** 2, 0);
    assert.ok(Math.sqrt(squares / tile.length) <= 20);
  });

  it('takes samples under 0 in the groups of a satellite', async () => {
    const geozl = await createGeoZL();
    const tile = Int16Array.from({length: 40 * 48}, (_, i) =>
      i % 48 > 40 ? -28672 : 200 + 300 * Math.sin(i / 40) + (i % 7));
    const frame = geozl.compress(new Uint8Array(tile.buffer), {
      chain: [{name: 'Nodata', value: -28672}, {name: 'Wavelet', groups: [{bands: [0], rmse: 20}]}],
      shape: [40, 48], dtype: 'int16'});
    const back = new Int16Array(geozl.decompress(frame).buffer);
    let squares = 0;
    tile.forEach((value, i) => {
      assert.equal(back[i] === -28672, value === -28672);
      squares += (value - back[i]) ** 2;
    });
    assert.ok(Math.min(...tile.filter((value) => value !== -28672)) < 0);
    assert.ok(squares > 0 && squares <= 20 ** 2 * tile.filter((value) => value !== -28672).length);
  });

  it('decodes the golden frames', async (t) => {
    const warn = t.mock.method(console, 'warn', () => {});
    const geozl = await createGeoZL();
    const manifest = JSON.parse(readFileSync(`${golden}/manifest.json`, 'utf8'));
    for (const entry of manifest.frames) {
      const frame = readFileSync(`${golden}/frames/${entry.file}`);
      const decoded = geozl.decompress(frame);
      const digest = createHash('sha256').update(decoded).digest('hex');
      assert.equal(digest, entry.sha256_decoded, entry.file);
    }
    assert.equal(warn.mock.callCount(), 1);
    assert.match(warn.mock.calls[0].arguments[0], /GeoZL 1\.0/);
  });
});
