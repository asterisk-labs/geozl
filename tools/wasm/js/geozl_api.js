// The names of NumPy in the order of geozl_dtype, with the bytes of a sample.
const DTYPES = {
  uint8: 1,
  uint16: 2,
  uint32: 4,
  uint64: 8,
  int8: 1,
  int16: 2,
  int32: 4,
  int64: 8,
  float16: 2,
  float32: 4,
  float64: 8,
};

// The codecs with their geozl_codec_kind and the default of each field. The
// caller has to give the ones that are null.
const CODECS = {
  Nodata: [0, {value: NaN}],
  QuantLinear: [1, {max_error: null}],
  QuantLog: [2, {max_error: null}],
  QuantSqrt: [3, {max_error: null, a: 0, b: 0}],
  Delta: [4, {axis: -1}],
  Planar: [5, {axis: -2}],
  Med: [6, {axis: -2}],
  Average: [7, {axis: -2}],
  WpStatic: [8, {axis: -2}],
  Categorical: [9, {}],
  Sparse: [10, {}],
  Pfor: [11, {}],
  Lanes: [12, {}],
  EcL1C: [13, {rmse: null}],
  EcL2A: [14, {rmse: null}],
  EcLandsatL1: [15, {rmse: null}],
  EcLandsatL2: [16, {rmse: null}],
  'openzl.Zigzag': [100, {}],
  'openzl.DeltaInt': [101, {}],
  'openzl.DivideBy': [102, {divisor: 0}],
  'openzl.RangePack': [103, {}],
  'openzl.TransposeSplit': [104, {}],
  'openzl.TokenizeNumeric': [105, {sort: false}],
  'openzl.Float16Deconstruct': [106, {}],
  'openzl.BFloat16Deconstruct': [107, {}],
  'openzl.Float32Deconstruct': [108, {}],
  'openzl.Entropy': [109, {}],
  'openzl.Huffman': [110, {}],
  'openzl.Fse': [111, {}],
  'openzl.Zstd': [112, {compression_level: 0}],
  'openzl.FieldLz': [113, {compression_level: 0}],
  'openzl.Bitpack': [114, {}],
  'openzl.Flatpack': [115, {}],
  'openzl.Constant': [116, {}],
  'openzl.Compress': [117, {}],
  'openzl.Store': [118, {}],
};

// The layout of geozl_codec, which geozl_wasm.c checks.
const CODEC_BYTES = 56;
const OFFSETS = {
  axis: 4,
  max_error: 8,
  rmse: 8,
  a: 16,
  b: 24,
  value: 32,
  divisor: 40,
  compression_level: 48,
  sort: 52,
};

const ERROR_BYTES = 256;

let noticeShown = false;

// Return the bits of a nodata value as a sample of dtype.
function nodataBits(value, dtype) {
  if (typeof value !== 'number' && typeof value !== 'bigint') {
    throw new TypeError('Nodata needs value as a number or a BigInt');
  }
  if (dtype === 'float16') {
    if (!Number.isNaN(value)) {
      throw new RangeError('Nodata keeps only NaN on float16, so leave its value out');
    }
    return 0x7e00n;
  }
  if (dtype === 'float32') {
    if (Number.isFinite(value) && !Number.isFinite(Math.fround(value))) {
      throw new RangeError(`the value ${value} of Nodata does not fit float32`);
    }
    return BigInt(new Uint32Array(Float32Array.of(value).buffer)[0]);
  }
  if (dtype === 'float64') return new BigUint64Array(Float64Array.of(value).buffer)[0];

  if (typeof value === 'number' && !Number.isInteger(value)) {
    throw new RangeError(`Nodata needs value as a whole number on ${dtype}, got ${value}`);
  }
  const bytes = DTYPES[dtype];
  // Past 2**53 it may already be another number that was rounded.
  if (bytes === 8 && typeof value === 'number' && !Number.isSafeInteger(value)) {
    throw new RangeError(`write the value ${value} of Nodata as a BigInt, such as 9223372036854775807n`);
  }
  const sample = BigInt(value);
  const wrap = dtype.startsWith('u') ? BigInt.asUintN : BigInt.asIntN;
  if (wrap(8 * bytes, sample) !== sample) {
    throw new RangeError(`the value ${value} of Nodata does not fit ${dtype}`);
  }
  return BigInt.asUintN(8 * bytes, sample);
}

// Return a divisor as a uint64.
function divisorBits(value) {
  const whole = typeof value === 'bigint' || Number.isSafeInteger(value);
  if (!whole || value < 1 || value >= 2n ** 64n) {
    throw new RangeError('openzl.DivideBy needs divisor as a whole number from 1 to 2**64 - 1, a BigInt past 2**53');
  }
  return BigInt(value);
}

// Return a chain as an array of geozl_codec.
function packChain(chain, dtype) {
  if (!Array.isArray(chain)) {
    throw new TypeError(
      "chain must be an array of codecs, such as [{name: 'Planar'}, {name: 'openzl.Zigzag'}, {name: 'Pfor'}]",
    );
  }
  const out = new DataView(new ArrayBuffer(chain.length * CODEC_BYTES));
  for (const [i, codec] of chain.entries()) {
    if (typeof codec?.name !== 'string') {
      throw new TypeError("a codec must be an object with a name, such as {name: 'Planar'}");
    }
    const {name, ...given} = codec;
    if (!Object.hasOwn(CODECS, name)) {
      throw new RangeError(`there is no codec ${name}. The codecs are ${Object.keys(CODECS).join(', ')}`);
    }
    const [kind, fields] = CODECS[name];
    for (const field of Object.keys(given)) {
      if (!Object.hasOwn(fields, field)) {
        throw new TypeError(`${name} has no field ${field}, only ${Object.keys(fields).join(', ') || 'a name'}`);
      }
    }
    // With both at 0 the C library fits them to the tile.
    if (name === 'QuantSqrt' && ((given.a == null) !== (given.b == null) || given.b === 0)) {
      throw new RangeError('QuantSqrt takes both a and a positive b, or neither');
    }

    out.setInt32(i * CODEC_BYTES, kind, true);
    for (const [field, byDefault] of Object.entries(fields)) {
      const at = i * CODEC_BYTES + OFFSETS[field];
      const value = given[field] ?? byDefault;
      if (field === 'value') {
        out.setBigUint64(at, nodataBits(value, dtype), true);
      } else if (field === 'axis' || field === 'compression_level') {
        // An int32 in C, and what does not fit would become another number.
        if (value !== (value | 0)) throw new TypeError(`${name} needs ${field} as a whole number`);
        out.setInt32(at, value, true);
      } else if (field === 'sort') {
        if (typeof value !== 'boolean') throw new TypeError(`${name} needs sort as a boolean`);
        out.setInt32(at, Number(value), true);
      } else if (field === 'divisor') {
        out.setBigUint64(at, given.divisor == null ? 0n : divisorBits(value), true);
      } else if (name === 'QuantLog') {
        const percent = Number(/^(.+)%$/.exec(value)?.[1]);
        if (Number.isNaN(percent)) throw new TypeError("QuantLog needs max_error as a text such as '1%'");
        out.setFloat64(at, percent / 100, true);
      } else {
        if (typeof value !== 'number') throw new TypeError(`${name} needs ${field} as a number`);
        out.setFloat64(at, value, true);
      }
    }
  }
  return new Uint8Array(out.buffer);
}

function loadSize(mod, ptr) {
  const value = mod.HEAPU64[Math.floor(ptr / 8)];
  if (value > BigInt(Number.MAX_SAFE_INTEGER)) {
    throw new Error('wasm result is too large for JavaScript');
  }
  return Number(value);
}

function createMemory(mod) {
  const wasm64 = (value) => BigInt(value);
  const malloc = (size) => {
    const ptr = Number(mod._geozl_wasm_malloc(wasm64(size)));
    if (!ptr) throw new Error('wasm malloc failed');
    return ptr;
  };
  const free = (ptr) => {
    if (ptr) mod._geozl_wasm_free(wasm64(ptr));
  };
  const writeBytes = (bytes) => {
    const ptr = malloc(bytes.length);
    mod.HEAPU8.set(bytes, ptr);
    return ptr;
  };
  return {wasm64, malloc, free, writeBytes};
}

function nativeError(mod, ptr, operation, code) {
  const detail = mod.UTF8ToString(ptr);
  const error = new Error(`${operation} failed${detail ? `: ${detail}` : ''} (ZL error ${code})`);
  error.code = code;
  return error;
}

async function loadModule(options) {
  let factory;
  try {
    ({default: factory} = await import('./geozl.js'));
  } catch (cause) {
    throw new Error('geozl.js is missing; run `make wasm` first', {cause});
  }
  const {wasmUrl = new URL('./geozl.wasm', import.meta.url).href, locateFile, ...moduleOptions} = options;
  const locate = locateFile ?? ((path, prefix = '') => (path.endsWith('.wasm') ? wasmUrl : `${prefix}${path}`));
  return factory({
    ...moduleOptions,
    locateFile: (path, prefix) => String(locate(path, prefix)),
  });
}

export async function createGeoZL(options = {}) {
  const mod = await loadModule(options);
  const mem = createMemory(mod);

  return Object.freeze({
    compress(data, options = {}) {
      if (!(data instanceof Uint8Array)) throw new Error('compress expects Uint8Array');
      const {chain, shape, dtype, ...others} = options;
      const [other] = Object.keys(others);
      if (other !== undefined) {
        throw new TypeError(`compress has no option ${other}, only chain, shape and dtype`);
      }
      if (!Object.hasOwn(DTYPES, dtype)) {
        throw new RangeError(`dtype must be one of ${Object.keys(DTYPES).join(', ')}`);
      }
      if (!Array.isArray(shape) || !shape.every((n) => Number.isSafeInteger(n) && n >= 0)) {
        throw new TypeError('shape must be an array of whole numbers, such as [rows, columns]');
      }
      const size = shape.reduce((bytes, n) => bytes * n, DTYPES[dtype]);
      if (data.length !== size) {
        throw new RangeError(
          `a ${dtype} tile of shape [${shape.join(', ')}] has ${size} bytes, not ${data.length}`,
        );
      }

      const bound = mod._geozl_wasm_compress_bound(mem.wasm64(data.length));
      if (bound === 0n || bound > BigInt(Number.MAX_SAFE_INTEGER)) {
        throw new Error('data is too large to compress');
      }
      const capacity = Number(bound);
      let chainPtr = 0;
      let shapePtr = 0;
      let srcPtr = 0;
      let dstPtr = 0;
      let outSizePtr = 0;
      let errorCtxPtr = 0;
      try {
        chainPtr = mem.writeBytes(packChain(chain, dtype));
        shapePtr = mem.writeBytes(new Uint8Array(BigUint64Array.from(shape, BigInt).buffer));
        srcPtr = mem.writeBytes(data);
        dstPtr = mem.malloc(capacity);
        outSizePtr = mem.malloc(8);
        errorCtxPtr = mem.malloc(ERROR_BYTES);
        const code = mod._geozl_wasm_compress(
          mem.wasm64(chainPtr),
          mem.wasm64(chain.length),
          Object.keys(DTYPES).indexOf(dtype),
          mem.wasm64(shapePtr),
          mem.wasm64(shape.length),
          mem.wasm64(srcPtr),
          mem.wasm64(dstPtr),
          mem.wasm64(capacity),
          mem.wasm64(outSizePtr),
          mem.wasm64(errorCtxPtr),
          mem.wasm64(ERROR_BYTES),
        );
        if (code !== 0) throw nativeError(mod, errorCtxPtr, 'compress', code);
        const outSize = loadSize(mod, outSizePtr);
        if (outSize > capacity) throw new Error('compress returned an invalid size');
        return mod.HEAPU8.slice(dstPtr, dstPtr + outSize);
      } finally {
        for (const ptr of [chainPtr, shapePtr, srcPtr, dstPtr, outSizePtr, errorCtxPtr]) mem.free(ptr);
      }
    },

    decompress(frame, options = {}) {
      if (!(frame instanceof Uint8Array) || frame.length === 0) {
        throw new Error('decompress expects a non-empty Uint8Array');
      }
      const {verify = true, maxOutputSize = null, ...others} = options;
      const [other] = Object.keys(others);
      if (other !== undefined) {
        throw new TypeError(`decompress has no option ${other}, only verify and maxOutputSize`);
      }
      if (typeof verify !== 'boolean') throw new Error('verify must be boolean');
      if (
        maxOutputSize !== null &&
        (!Number.isSafeInteger(maxOutputSize) || maxOutputSize < 0)
      ) {
        throw new Error('maxOutputSize must be a non-negative safe integer or null');
      }

      let framePtr = 0;
      let dstPtr = 0;
      let outSizePtr = 0;
      let errorCtxPtr = 0;
      try {
        framePtr = mem.writeBytes(frame);
        outSizePtr = mem.malloc(8);
        const sizeCode = mod._geozl_wasm_frame_dsize(
          mem.wasm64(framePtr),
          mem.wasm64(frame.length),
          mem.wasm64(outSizePtr),
        );
        if (sizeCode !== 0) {
          const error = new Error(`decompress failed: unreadable frame (ZL error ${sizeCode})`);
          error.code = sizeCode;
          throw error;
        }
        const size = loadSize(mod, outSizePtr);
        if (maxOutputSize !== null && size > maxOutputSize) {
          throw new Error(`frame declares ${size} bytes, above maxOutputSize ${maxOutputSize}`);
        }
        dstPtr = mem.malloc(size);
        errorCtxPtr = mem.malloc(ERROR_BYTES);
        const code = mod._geozl_wasm_decompress(
          mem.wasm64(framePtr),
          mem.wasm64(frame.length),
          mem.wasm64(dstPtr),
          mem.wasm64(size),
          mem.wasm64(outSizePtr),
          verify ? 1 : 0,
          mem.wasm64(errorCtxPtr),
          mem.wasm64(ERROR_BYTES),
        );
        const notice = Number(mod._geozl_wasm_legacy_notice());
        if (code !== 0) throw nativeError(mod, errorCtxPtr, 'decompress', code);
        const outSize = loadSize(mod, outSizePtr);
        if (outSize > size) throw new Error('decompress returned an invalid size');
        if (notice && !noticeShown) {
          noticeShown = true;
          console.warn(mod.UTF8ToString(notice));
        }
        return mod.HEAPU8.slice(dstPtr, dstPtr + outSize);
      } finally {
        for (const ptr of [framePtr, dstPtr, outSizePtr, errorCtxPtr]) mem.free(ptr);
      }
    },
  });
}
