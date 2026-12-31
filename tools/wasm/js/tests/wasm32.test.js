// What wasm32 has to do like wasm64. geozl_api.test.js runs on each of them.

import assert from 'node:assert/strict';
import {describe, it} from 'node:test';

import {createGeoZL} from '../geozl_api.js';

const quiet = {print() {}, printErr() {}};
const [wasm32, wasm64] = await Promise.all([false, true].map((memory64) => createGeoZL({memory64, ...quiet})));

let state = 1;
const random = (limit) => {
  state = (Math.imul(state, 1664525) + 1013904223) >>> 0;
  return (state >>> 5) % limit;
};
const pick = (list) => list[random(list.length)];

const TYPES = {
  uint8: Uint8Array,
  int16: Int16Array,
  uint16: Uint16Array,
  uint32: Uint32Array,
  uint64: BigUint64Array,
  float32: Float32Array,
  float64: Float64Array,
};
const named = (...names) => names.map((name) => ({name}));
const FILTERS = [
  [],
  named('Planar', 'openzl.Zigzag'),
  named('Med', 'openzl.Zigzag'),
  named('Delta', 'openzl.Zigzag'),
  named('openzl.TransposeSplit'),
  named('openzl.RangePack'),
  named('openzl.TokenizeNumeric'),
  named('openzl.Float32Deconstruct'),
];
const ENDS = named('Pfor', 'Lanes', 'Categorical', 'Sparse', 'openzl.Entropy', 'openzl.Huffman', 'openzl.Fse',
  'openzl.Bitpack', 'openzl.Flatpack', 'openzl.FieldLz', 'openzl.Compress', 'openzl.Zstd', 'openzl.Store');

const tile = (dtype, count, value) => {
  const cast = dtype === 'uint64' ? (i) => BigInt(value(i)) * 0x10001n : value;
  return new Uint8Array(TYPES[dtype].from({length: count}, (_, i) => cast(i)).buffer);
};
const attempt = (work) => {
  try {
    return work();
  } catch (error) {
    if (!/ZL error/.test(error.message)) throw error;
    return error.message;
  }
};

describe('GeoZL wasm32', () => {
  it('is the module of a runtime without Memory64', async (t) => {
    const asked = async (options) => {
      const paths = [];
      const locateFile = (path) => {
        paths.push(path);
        return new URL(`../${path}`, import.meta.url);
      };
      await createGeoZL({...options, locateFile});
      return paths.join();
    };
    assert.equal(await asked(), 'geozl.wasm');
    assert.equal(await asked({memory64: false}), 'geozl32.wasm');
    t.mock.method(WebAssembly, 'validate', () => false);
    assert.equal(await asked(), 'geozl32.wasm');
    assert.equal(await asked({memory64: true}), 'geozl.wasm');
  });

  it('writes the bytes of wasm64', () => {
    let written = 0;
    for (let n = 0; n < 1500; n++) {
      const dtype = pick(Object.keys(TYPES));
      // OpenZL takes other paths over 2^16 samples and over 100000.
      const shape = [1 + random(pick([8, 60, 400])), 1 + random(pick([8, 60, 400]))];
      const noise = pick([2, 40, 300, 3000, 2 ** 26]);
      const slope = random(4);
      const data = tile(dtype, shape[0] * shape[1], (i) => 900 + slope * (i % shape[1]) + random(noise));
      const options = {chain: [...pick(FILTERS), pick(ENDS)], shape, dtype};
      const [narrow, wide] = [wasm32, wasm64].map((geozl) => attempt(() => geozl.compress(data, options)));
      const what = `${JSON.stringify(options)} of tile ${n}`;
      assert.deepEqual(narrow, wide, what);
      if (typeof wide === 'string') continue;
      written++;
      assert.deepEqual(wasm32.decompress(wide), data, what);
    }
    assert.ok(written > 1000);
  });

  // Two of these codes and the bits before them take more than 32 bits.
  it('writes Huffman codes of 14 bits', () => {
    for (let n = 0; n < 100; n++) {
      const count = 1200 + random(6000);
      const symbols = 400 + random(1600);
      const data = tile('uint16', count, () => random(symbols) * pick([1, 1, 1, 7]));
      const options = {chain: named('openzl.Huffman'), shape: [1, count], dtype: 'uint16'};
      const frame = wasm32.compress(data, options);
      assert.deepEqual(frame, wasm64.compress(data, options));
      assert.deepEqual(wasm32.decompress(frame), data);
    }
  });

  it('refuses the damaged sizes that wasm64 refuses', () => {
    const frames = [];
    for (const [dtype, end] of [['uint32', 'openzl.FieldLz'], ['uint64', 'openzl.FieldLz'], ['uint16', 'openzl.Huffman'],
      ['uint16', 'openzl.Fse'], ['uint8', 'openzl.Entropy'], ['uint32', 'Pfor'], ['uint16', 'Lanes']]) {
      const data = tile(dtype, 1536, (i) => (i % 5 ? 70 * (i % 48) : random(200)));
      frames.push(wasm64.compress(data, {chain: named(end), shape: [32, 48], dtype}));
    }
    const options = {verify: false, maxOutputSize: 2 ** 24};
    let refused = 0;
    for (let n = 0; n < 20000; n++) {
      const frame = pick(frames).slice();
      const at = 16 + random(frame.length - 20);
      new DataView(frame.buffer).setUint32(at, (2 ** 32 - pick([1, 2, 16, 64, 300, 70000])) / 2 ** random(4), true);
      const narrow = attempt(() => wasm32.decompress(frame, options));
      // The pixels may differ, since a damaged match can copy memory that nobody wrote.
      if (typeof narrow === 'string') refused++;
      else assert.equal(narrow.length, attempt(() => wasm64.decompress(frame, options)).length, `byte ${at} of frame ${n}`);
    }
    assert.ok(refused > 1000);
  });

  it('works past 2 GiB', async () => {
    let module;
    const geozl = await createGeoZL({memory64: false, preRun: (own) => (module = own)});
    const blocks = [0, 1, 2].map(() => module._geozl_wasm_malloc(2 ** 30 - 2 ** 20));
    assert.ok(blocks.every(Boolean) && module._geozl_wasm_malloc(2 ** 20) < 0);
    const data = tile('uint16', 4096, (i) => 3 * i);
    const frame = geozl.compress(data, {chain: named('Planar', 'openzl.Zigzag', 'Pfor'), shape: [64, 64], dtype: 'uint16'});
    assert.deepEqual(geozl.decompress(frame), data);
    assert.throws(() => geozl.decompress(frame.fill(3)), /unreadable frame/);
  });

  it('decodes a PFOR payload over 32 MiB', () => {
    const count = 2 ** 25;
    const data = new Uint8Array(4 * count);
    const samples = new Uint32Array(data.buffer);
    for (let i = 0; i < count; i++) samples[i] = random(2 ** 14);
    const frame = wasm64.compress(data, {chain: named('Pfor'), shape: [2 ** 12, 2 ** 13], dtype: 'uint32'});
    assert.ok(frame.length > 2 ** 25);
    assert.equal(Buffer.compare(wasm32.decompress(frame), data), 0);
  });

  it('refuses a tile of 512 MiB', () => {
    const options = {chain: named('openzl.Constant'), shape: [2 ** 14, 2 ** 15], dtype: 'uint8'};
    const data = new Uint8Array(2 ** 29);
    assert.throws(() => wasm32.compress(data, options), {name: 'RangeError', message: /under 512 MiB/});
    assert.throws(() => wasm32.decompress(wasm64.compress(data, options)), /under 512 MiB/);
  });
});
