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
  Wavelet: [13, {groups: null}],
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
// Wavelet with the groups that the C library has for a satellite.
for (const name of ['EcL1C', 'EcL2A', 'EcLandsatL1', 'EcLandsatL2']) CODECS[name] = [13, {rmse: null}];

// The layout of geozl_codec, which geozl_wasm.c checks.
const CODEC_BYTES = 256;
const OFFSETS = {
  axis: 4,
  max_error: 8,
  a: 16,
  b: 24,
  value: 32,
  divisor: 40,
  compression_level: 48,
  sort: 52,
  groups: 56,
};
// Up to 8 groups go after their number, each with its bands at 1, the bits of
// those that predict it at 9 and its error at 16.
const GROUP_BYTES = 24;

const ERROR_BYTES = 512;

// Align frames so each can begin a WebGPU storage binding.
const GPU_ALIGNMENT = 256;
// Lanes decodes a batch into a buffer of its own, which is larger. It fills up
// the last frame with less than 1024 bytes, and its two codecs add 256 each.
const LANES_PADDING = 1536;

let noticeShown = false;

function showNotice(mod) {
  const notice = Number(mod._geozl_wasm_legacy_notice());
  if (notice && !noticeShown) {
    noticeShown = true;
    console.warn(mod.UTF8ToString(notice));
  }
}

function refuseOthers(name, others, known) {
  const [other] = Object.keys(others);
  if (other !== undefined) throw new TypeError(`${name} has no option ${other}, only ${known}`);
}

// Return the bits of a nodata value as a sample of dtype.
function nodataBits(value, dtype) {
  // JSON has no infinity, so a chain saved from Python holds it as a text.
  if (value === 'Infinity' || value === '-Infinity') return nodataBits(Number(value), dtype);
  if (typeof value !== 'number' && typeof value !== 'bigint') {
    throw new TypeError('Nodata needs value as a number or a BigInt');
  }
  if (dtype === 'float16') {
    if (!Number.isNaN(value)) {
      throw new RangeError('Nodata keeps only NaN on float16, so leave its value out');
    }
    return 0x7e00n;
  }
  if (dtype === 'float32' || dtype === 'float64') {
    const wide = dtype === 'float64';
    const sample = (wide ? Float64Array : Float32Array).of(Number(value));
    if (!Number.isFinite(sample[0]) && (typeof value === 'bigint' || Number.isFinite(value))) {
      throw new RangeError(`the value ${value} of Nodata does not fit ${dtype}`);
    }
    return wide ? new BigUint64Array(sample.buffer)[0] : BigInt(new Uint32Array(sample.buffer)[0]);
  }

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

function wholeNumbers(values, most) {
  return Array.isArray(values) && values.every((n) => Number.isInteger(n) && n >= 0 && n < most);
}

// Write the groups of Wavelet, whose number goes at a byte of out.
function packGroups(out, at, groups) {
  if (!Array.isArray(groups)) {
    throw new TypeError('Wavelet needs groups as an array, such as [{bands: [0, 1], rmse: 20}]');
  }
  out.setBigUint64(at, BigInt(groups.length), true);
  // The C library refuses more than 8.
  for (const [i, group] of groups.slice(0, 8).entries()) {
    const {bands, rmse, predicted_by = [], ...others} = group ?? {};
    refuseOthers('a group', others, 'bands, rmse and predicted_by');
    if (!wholeNumbers(bands, 64) || bands.length > 8) {
      throw new TypeError('a group needs bands as an array of at most 8 whole numbers from 0 to 63');
    }
    if (typeof rmse !== 'number') throw new TypeError('a group needs rmse as a number');
    if (!wholeNumbers(predicted_by, 8)) {
      throw new TypeError('a group needs predicted_by as an array of places in groups, from 0 to 7');
    }
    const start = at + 8 + i * GROUP_BYTES;
    out.setUint8(start, bands.length);
    for (const [k, band] of bands.entries()) out.setUint8(start + 1 + k, band);
    out.setUint8(start + 9, predicted_by.reduce((bits, place) => bits | (1 << place), 0));
    out.setFloat64(start + 16, rmse, true);
  }
}

// Return a chain as an array of geozl_codec. product gives the bytes of a
// satellite.
function packChain(chain, dtype, product) {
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
        if (!Number.isInteger(value) || value !== (value | 0)) {
          throw new TypeError(`${name} needs ${field} as a whole number`);
        }
        out.setInt32(at, value, true);
      } else if (field === 'sort') {
        if (typeof value !== 'boolean') throw new TypeError(`${name} needs sort as a boolean`);
        out.setInt32(at, Number(value), true);
      } else if (field === 'divisor') {
        out.setBigUint64(at, given.divisor == null ? 0n : divisorBits(value), true);
      } else if (field === 'groups') {
        packGroups(out, at, value);
      } else if (name === 'QuantLog') {
        const percent = Number(/^(.+)%$/.exec(value)?.[1]);
        if (Number.isNaN(percent)) throw new TypeError("QuantLog needs max_error as a text such as '1%'");
        out.setFloat64(at, percent / 100, true);
      } else {
        if (typeof value !== 'number') throw new TypeError(`${name} needs ${field} as a number`);
        if (field === 'rmse') new Uint8Array(out.buffer).set(product(name, value), i * CODEC_BYTES);
        else out.setFloat64(at, value, true);
      }
    }
  }
  return new Uint8Array(out.buffer);
}

function loadSize(mod, ptr) {
  if (mod._geozl_wasm_word_bytes() === 4) return mod.HEAPU32[ptr / 4];
  const value = mod.HEAPU64[Math.floor(ptr / 8)];
  if (value > BigInt(Number.MAX_SAFE_INTEGER)) {
    throw new Error('wasm result is too large for JavaScript');
  }
  return Number(value);
}

function createMemory(mod) {
  // wasm64 takes pointers and sizes as BigInt, wasm32 as numbers.
  const wide = mod._geozl_wasm_word_bytes() === 8;
  const word = wide ? BigInt : Number;
  const words = (values) => new Uint8Array((wide ? BigUint64Array : Uint32Array).from(values, word).buffer);
  // wasm32 returns what is past 2 GiB as a negative number.
  const toNumber = (value) => (wide ? Number(value) : value >>> 0);
  const malloc = (size) => {
    const ptr = toNumber(mod._geozl_wasm_malloc(word(size)));
    if (!ptr) throw new Error('wasm malloc failed');
    return ptr;
  };
  const free = (ptr) => {
    if (ptr) mod._geozl_wasm_free(word(ptr));
  };
  const writeBytes = (bytes) => {
    const ptr = malloc(bytes.length);
    mod.HEAPU8.set(bytes, ptr);
    return ptr;
  };
  return {wide, word, words, toNumber, malloc, free, writeBytes};
}

// OpenZL patched for 32 bits refuses a larger stream.
function checkTile(mem, bytes) {
  if (!mem.wide && bytes >= 2 ** 29) {
    throw new RangeError(`wasm32 takes tiles under 512 MiB, and this one has ${bytes} bytes`);
  }
}

function nativeError(mod, ptr, operation, code) {
  const detail = mod.UTF8ToString(ptr);
  const error = new Error(`${operation} failed${detail ? `: ${detail}` : ''} (ZL error ${code})`);
  error.code = code;
  return error;
}

function decodedSize(mod, mem, ptr, length) {
  const outSizePtr = mem.malloc(8);
  try {
    const code = mod._geozl_wasm_frame_dsize(mem.word(ptr), mem.word(length), mem.word(outSizePtr));
    if (code !== 0) {
      const error = new Error(`decompress failed: unreadable frame (ZL error ${code})`);
      error.code = code;
      throw error;
    }
    return loadSize(mod, outSizePtr);
  } finally {
    mem.free(outSizePtr);
  }
}

// Decode on the CPU a frame that is already in the memory of the module.
function decodeFrame(mod, mem, framePtr, length, size, verify) {
  let dstPtr = 0;
  let outSizePtr = 0;
  let errorCtxPtr = 0;
  try {
    dstPtr = mem.malloc(size);
    outSizePtr = mem.malloc(8);
    errorCtxPtr = mem.malloc(ERROR_BYTES);
    const code = mod._geozl_wasm_decompress(
      mem.word(framePtr),
      mem.word(length),
      mem.word(dstPtr),
      mem.word(size),
      mem.word(outSizePtr),
      verify ? 1 : 0,
      mem.word(errorCtxPtr),
      mem.word(ERROR_BYTES),
    );
    if (code !== 0) throw nativeError(mod, errorCtxPtr, 'decompress', code);
    const outSize = loadSize(mod, outSizePtr);
    if (outSize > size) throw new Error('decompress returned an invalid size');
    showNotice(mod);
    return mod.HEAPU8.slice(dstPtr, dstPtr + outSize);
  } finally {
    for (const ptr of [dstPtr, outSizePtr, errorCtxPtr]) mem.free(ptr);
  }
}

// Request full buffer limits so larger batches can fit.
async function requestDevice() {
  const adapter = await globalThis.navigator?.gpu?.requestAdapter({powerPreference: 'high-performance'});
  if (!adapter) throw new Error('there is no WebGPU here. It needs a secure page, such as HTTPS or localhost, and a browser and a GPU that support it');
  const {maxBufferSize, maxStorageBufferBindingSize} = adapter.limits;
  return adapter.requestDevice({
    requiredFeatures: ['subgroups', 'subgroup-size-control'].filter((name) => adapter.features.has(name)),
    requiredLimits: {maxBufferSize, maxStorageBufferBindingSize},
  });
}

async function createGpuDecoder(mod, mem, options) {
  const {device: given, maxBatchBytes, verify = true, ...others} = options;
  refuseOthers('createGpuDecoder', others, 'device, maxBatchBytes and verify');
  if (typeof verify !== 'boolean') throw new TypeError('verify must be boolean');
  const device = given ?? (await requestDevice());
  const leave = () => {
    if (device !== given) device.destroy();
  };
  try {
    return await openGpuDecoder(mod, mem, device, maxBatchBytes, verify, leave);
  } catch (error) {
    leave();
    throw error;
  }
}

async function openGpuDecoder(mod, mem, device, most, verify, leave) {
  const room = Math.min(device.limits.maxBufferSize, device.limits.maxStorageBufferBindingSize);
  const largest = room - LANES_PADDING;
  // Some codecs need a buffer larger than what they decode.
  const maxBatchBytes = most ?? Math.min(2 ** 28, Math.floor(room / 2));
  if (!Number.isSafeInteger(maxBatchBytes) || maxBatchBytes < 1 || maxBatchBytes > largest) {
    throw new RangeError(
      `maxBatchBytes must be a whole number from 1 to ${largest}, the largest buffer of this GPU less ${LANES_PADDING} bytes that Lanes needs`,
    );
  }
  const {default: programs} = await import('./geozl_wgsl.js');
  const gpu = mod.geozlWebgpu;
  const errorPtr = mem.malloc(ERROR_BYTES);
  let index = -1;
  let decoder = 0;
  // C counts the frames of one batch, so give their place in the caller's list.
  const fail = (full = []) => {
    const text = mod.UTF8ToString(errorPtr).replace(/\bframe (\d+)/, (_, i) => `frame ${full[i]?.frame ?? i}`);
    throw new Error(`the GPU decoder failed: ${text}`);
  };
  const release = () => {
    if (decoder) mod._geozl_wasm_gpu_destroy(decoder);
    if (index >= 0) gpu.removeDevice(index);
    mem.free(errorPtr);
  };

  async function decodeBatch(batch, bytes, width, dtype) {
    const {STORAGE, COPY_SRC, COPY_DST} = GPUBufferUsage;
    const {buffer, said} = gpu.createBuffer(device, Math.max(bytes, GPU_ALIGNMENT), STORAGE | COPY_SRC | COPY_DST);
    const full = batch.filter(({size}) => size !== 0);
    const target = gpu.addBuffer(index, buffer, said);
    let framesPtr = 0;
    let offsetsPtr = 0;
    try {
      framesPtr = mem.writeBytes(mem.words(full.flatMap(({ptr, length, size}) => [ptr, length, size])));
      offsetsPtr = mem.writeBytes(mem.words(full.map(({offset}) => offset)));
      const queued =
        full.length === 0 ||
        mod._geozl_wasm_gpu_decode(
          decoder,
          mem.word(framesPtr),
          mem.word(offsetsPtr),
          mem.word(full.length),
          mem.word(width),
          mem.word(target),
          mem.word(buffer.size),
          mem.word(errorPtr),
          mem.word(ERROR_BYTES),
        ) === 0;
      if (!queued) fail(full);
      showNotice(mod);
      await gpu.settled(index);
      if (mod._geozl_wasm_gpu_synchronize(decoder, mem.word(errorPtr), mem.word(ERROR_BYTES)) !== 0) fail(full);
      return batch.map(({offset, size}) => ({buffer, byteOffset: offset, byteLength: size, dtype}));
    } catch (error) {
      buffer.destroy();
      throw error;
    } finally {
      gpu.free(target);
      mem.free(framesPtr);
      mem.free(offsetsPtr);
    }
  }

  // The caller may write over its frames as soon as decompress returns.
  function take(frames) {
    const taken = [];
    try {
      for (const frame of frames) taken.push({ptr: mem.writeBytes(frame), length: frame.length});
    } catch (error) {
      for (const {ptr} of taken) mem.free(ptr);
      throw error;
    }
    return taken;
  }

  async function decompress(taken, dtype) {
    const width = DTYPES[dtype];
    // Lanes fills up each frame to 256 samples, so leave room for them.
    const step = GPU_ALIGNMENT * width;
    try {
      const batches = [];
      let bytes = 0;
      for (const [i, {ptr, length}] of taken.entries()) {
        let size;
        try {
          size = decodedSize(mod, mem, ptr, length);
          // Nothing of an empty frame reaches the GPU, so check it here.
          if (size === 0) decodeFrame(mod, mem, ptr, length, size, verify);
        } catch (error) {
          error.message = `frame ${i}: ${error.message}`;
          throw error;
        }
        if (size % width !== 0) {
          throw new RangeError(`frame ${i} has ${size} bytes, which is not a whole number of ${dtype} samples`);
        }
        if (size > maxBatchBytes) {
          throw new RangeError(`frame ${i} expands to ${size} bytes, above maxBatchBytes ${maxBatchBytes}`);
        }
        const offset = Math.ceil(bytes / step) * step;
        const fits = batches.length !== 0 && offset + size <= maxBatchBytes;
        if (!fits) batches.push([]);
        batches.at(-1).push({frame: i, ptr, length, offset: fits ? offset : 0, size});
        bytes = fits ? offset + size : size;
      }
      const out = [];
      try {
        for (const batch of batches) {
          const {offset, size} = batch.at(-1);
          const total = Math.ceil((offset + size) / GPU_ALIGNMENT) * GPU_ALIGNMENT;
          for (const pixels of await decodeBatch(batch, total, width, dtype)) out.push(pixels);
        }
      } catch (error) {
        // The caller never gets the buffers of the earlier batches.
        for (const {buffer} of out) buffer.destroy();
        throw error;
      }
      return out;
    } finally {
      for (const {ptr} of taken) mem.free(ptr);
    }
  }

  // Serialize calls because they share decoder scratch memory.
  let last = Promise.resolve();
  let closing;
  const inTurn = (work) => {
    const turn = last.then(work);
    last = turn.catch(() => {});
    return turn;
  };

  try {
    index = gpu.addDevice(device, programs);
    decoder = mod._geozl_wasm_gpu_create(
      index,
      mem.word(maxBatchBytes),
      verify ? 1 : 0,
      mem.word(errorPtr),
      mem.word(ERROR_BYTES),
    );
    if (!decoder) fail();
    await gpu.built(index);
  } catch (error) {
    release();
    throw error;
  }
  return Object.freeze({
    device,
    async decompress(frames, dtype) {
      if (closing) throw new Error('the GPU decoder is closed');
      if (!Array.isArray(frames) || !frames.every((frame) => frame instanceof Uint8Array && frame.length !== 0)) {
        throw new TypeError('decompress expects an array of non-empty Uint8Array');
      }
      if (!Object.hasOwn(DTYPES, dtype)) {
        throw new RangeError(`dtype must be one of ${Object.keys(DTYPES).join(', ')}`);
      }
      const taken = take(frames);
      return inTurn(() => decompress(taken, dtype));
    },
    close() {
      closing ??= inTurn(() => {
        release();
        leave();
      });
      return closing;
    },
  });
}

// Whether this runtime has Memory64, asked with a module that is only a table and a
// memory of 64 bits. Node.js 22 takes the memory alone.
const hasMemory64 = () =>
  WebAssembly.validate(new Uint8Array([0, 0x61, 0x73, 0x6d, 1, 0, 0, 0, 4, 4, 1, 0x70, 4, 1, 5, 3, 1, 4, 1]));

async function loadModule(options) {
  const {
    memory64 = hasMemory64(),
    wasmUrl = new URL('./geozl.wasm', import.meta.url).href,
    wasm32Url = new URL('./geozl32.wasm', import.meta.url).href,
    locateFile,
    ...moduleOptions
  } = options;
  let factory;
  try {
    // A bundler finds the files by these literals.
    ({default: factory} = await (memory64 ? import('./geozl.js') : import('./geozl32.js')));
  } catch (cause) {
    throw new Error(`${memory64 ? 'geozl' : 'geozl32'}.js is missing; run \`make wasm\` first`, {cause});
  }
  const url = memory64 ? wasmUrl : wasm32Url;
  const locate = locateFile ?? ((path, prefix = '') => (path.endsWith('.wasm') ? url : `${prefix}${path}`));
  return factory({
    ...moduleOptions,
    locateFile: (path, prefix) => String(locate(path, prefix)),
  });
}

export async function createGeoZL(options = {}) {
  const mod = await loadModule(options);
  const mem = createMemory(mod);

  // Return the geozl_codec with the groups of a satellite.
  const product = (name, rmse) => {
    const namePtr = mem.writeBytes(new TextEncoder().encode(`${name}\0`));
    const codecPtr = mem.malloc(CODEC_BYTES);
    mod._geozl_wasm_product(mem.word(namePtr), rmse, mem.word(codecPtr));
    const codec = mod.HEAPU8.slice(codecPtr, codecPtr + CODEC_BYTES);
    mem.free(namePtr);
    mem.free(codecPtr);
    return codec;
  };

  return Object.freeze({
    compress(data, options = {}) {
      if (!(data instanceof Uint8Array)) throw new Error('compress expects Uint8Array');
      const {chain, shape, dtype, ...others} = options;
      refuseOthers('compress', others, 'chain, shape and dtype');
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

      checkTile(mem, data.length);
      const bound = mod._geozl_wasm_compress_bound(mem.word(data.length));
      const capacity = mem.toNumber(bound);
      if (capacity === 0 || capacity > Number.MAX_SAFE_INTEGER) {
        throw new Error('data is too large to compress');
      }
      let chainPtr = 0;
      let shapePtr = 0;
      let srcPtr = 0;
      let dstPtr = 0;
      let outSizePtr = 0;
      let errorCtxPtr = 0;
      try {
        chainPtr = mem.writeBytes(packChain(chain, dtype, product));
        shapePtr = mem.writeBytes(mem.words(shape));
        srcPtr = mem.writeBytes(data);
        dstPtr = mem.malloc(capacity);
        outSizePtr = mem.malloc(8);
        errorCtxPtr = mem.malloc(ERROR_BYTES);
        const code = mod._geozl_wasm_compress(
          mem.word(chainPtr),
          mem.word(chain.length),
          Object.keys(DTYPES).indexOf(dtype),
          mem.word(shapePtr),
          mem.word(shape.length),
          mem.word(srcPtr),
          mem.word(dstPtr),
          mem.word(capacity),
          mem.word(outSizePtr),
          mem.word(errorCtxPtr),
          mem.word(ERROR_BYTES),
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
      refuseOthers('decompress', others, 'verify and maxOutputSize');
      if (typeof verify !== 'boolean') throw new Error('verify must be boolean');
      if (
        maxOutputSize !== null &&
        (!Number.isSafeInteger(maxOutputSize) || maxOutputSize < 0)
      ) {
        throw new Error('maxOutputSize must be a non-negative safe integer or null');
      }

      const framePtr = mem.writeBytes(frame);
      try {
        const size = decodedSize(mod, mem, framePtr, frame.length);
        if (maxOutputSize !== null && size > maxOutputSize) {
          throw new Error(`frame declares ${size} bytes, above maxOutputSize ${maxOutputSize}`);
        }
        checkTile(mem, size);
        return decodeFrame(mod, mem, framePtr, frame.length, size, verify);
      } finally {
        mem.free(framePtr);
      }
    },

    createGpuDecoder: (options = {}) => createGpuDecoder(mod, mem, options),
  });
}
