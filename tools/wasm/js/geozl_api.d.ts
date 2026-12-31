/** The type of a sample, as NumPy names it. */
export type DType =
  | 'uint8'
  | 'uint16'
  | 'uint32'
  | 'uint64'
  | 'int8'
  | 'int16'
  | 'int32'
  | 'int64'
  | 'float16'
  | 'float32'
  | 'float64';

/** A codec with its fields, as Python's `Chain.to_list()` writes it. */
export type Codec =
  | {
      name: 'Nodata';
      /**
       * The sample that comes back exactly, NaN when it is left out. On 64-bit
       * integers write a value past 2^53 as a BigInt. JSON has no infinity, so
       * a chain from Python holds it as a text.
       */
      value?: number | bigint | 'Infinity' | '-Infinity';
    }
  | {
      name: 'QuantLinear';
      /** The largest error of a sample, in its own units. */
      max_error: number;
    }
  | {
      name: 'QuantLog';
      /** The largest error as a percentage of each sample, such as `'1%'`. */
      max_error: `${number}%`;
    }
  | {
      name: 'QuantSqrt';
      /** The largest error of a sample `x` is `max_error * sqrt(a + b*x)`. */
      max_error: number;
      /** Give both `a` and `b`, or neither to fit them to each tile. */
      a?: number;
      b?: number;
    }
  | {
      name: 'Delta' | 'Planar' | 'Med' | 'Average' | 'WpStatic';
      /**
       * Where the previous sample is, counted as in NumPy. `Delta` has -1, the
       * pixel on the left, and the others -2, the row above.
       */
      axis?: number;
    }
  | {name: 'Categorical' | 'Sparse' | 'Pfor' | 'Lanes'}
  | {
      /**
       * A satellite image of uint16 or int16 samples with all its bands. A sample of 0 has no
       * data in uint16, and one of -32768 in int16. `Nodata` in front names another value.
       */
      name: 'Wavelet';
      /** Every band goes in one of these, at most 8. */
      groups: readonly Group[];
    }
  | {
      /**
       * The `Wavelet` with the bands of this satellite. A sample of 0 has no data
       * in uint16. In int16 it is a number like the others, unless `Nodata` with a
       * `value` of 0 goes in front.
       */
      name: 'EcL1C' | 'EcL2A' | 'EcLandsatL1' | 'EcLandsatL2';
      /** The largest root mean square error, in units of the samples. */
      rmse: number;
    }
  | OpenZLCodec;

/** Bands that look alike, which `Wavelet` codes together. */
export interface Group {
  /** The places of 1 to 8 bands with pixels of the same size, counted from 0. */
  bands: readonly number[];
  /** The largest root mean square error, in units of the samples. */
  rmse: number;
  /**
   * Places in the list, counted from 0, of the groups that predict this one. They
   * go before it and have at most 16 bands in all.
   */
  predicted_by?: readonly number[];
}

/** A codec of OpenZL, with the name and the options that OpenZL gives it. */
export type OpenZLCodec =
  | {
      name:
        | 'openzl.Zigzag'
        | 'openzl.DeltaInt'
        | 'openzl.RangePack'
        | 'openzl.TransposeSplit'
        | 'openzl.Float16Deconstruct'
        | 'openzl.BFloat16Deconstruct'
        | 'openzl.Float32Deconstruct';
    }
  | {
      name: 'openzl.DivideBy';
      /**
       * It has to divide every sample. Without one it is the greatest that
       * divides them all. It reads signed samples as unsigned numbers, so it
       * refuses negative multiples of the divisor unless that is a power of
       * two. Write a value past 2^53 as a BigInt.
       */
      divisor?: number | bigint;
    }
  | {
      name: 'openzl.TokenizeNumeric';
      /** Sort the table, so close values have nearby positions for a predictor after it. */
      sort?: boolean;
    }
  | {
      name:
        | 'openzl.Entropy'
        | 'openzl.Huffman'
        | 'openzl.Fse'
        | 'openzl.Bitpack'
        | 'openzl.Flatpack'
        | 'openzl.Constant'
        | 'openzl.Compress'
        | 'openzl.Store';
    }
  | {
      name: 'openzl.Zstd' | 'openzl.FieldLz';
      /** A higher one takes longer to write a smaller frame. */
      compression_level?: number;
    };

/** The codecs that a tile goes through, in order. The last one stores it. */
export type Chain = readonly Codec[];

export interface CompressOptions {
  chain: Chain;
  /** The length of each axis, such as `[bands, rows, columns]`. The last axis is contiguous. */
  shape: readonly number[];
  dtype: DType;
}

export interface DecompressOptions {
  verify?: boolean;
  maxOutputSize?: number | null;
}

/** A WebGPU class, or `any` when the project has no WebGPU types. */
type WebGPU<Name extends string> = typeof globalThis extends Record<Name, {prototype: infer Type}> ? Type : any;

export interface GpuDecoderOptions {
  /**
   * Device for the pixels. It needs `subgroups` and a 32-lane subgroup, and also
   * `subgroup-size-control` when its subgroups have more than one size.
   * If omitted, GeoZL requests a high-performance adapter.
   */
  device?: WebGPU<'GPUDevice'>;
  /**
   * Maximum decoded bytes per batch. A larger single frame fails. It can be at
   * most the largest storage buffer of the device less 1536 bytes.
   */
  maxBatchBytes?: number;
  verify?: boolean;
}

/** A frame's pixels in GPU memory. */
export interface GpuPixels {
  /** Shared by a batch. Destroy after using all its frames. */
  buffer: WebGPU<'GPUBuffer'>;
  /** Aligned for a WebGPU storage binding. */
  byteOffset: number;
  /** The decoded size. Round it up to a multiple of 4 for a storage binding. */
  byteLength: number;
  dtype: DType;
}

export interface GpuDecoder {
  readonly device: WebGPU<'GPUDevice'>;
  /**
   * All frames must have samples of this type. The frames may change once the
   * call returns its promise.
   */
  decompress(frames: readonly Uint8Array[], dtype: DType): Promise<GpuPixels[]>;
  /** Frees decoder memory. Destroys the device if GeoZL made it. */
  close(): Promise<void>;
}

export interface GeoZL {
  compress(data: Uint8Array, options: CompressOptions): Uint8Array;
  decompress(frame: Uint8Array, options?: DecompressOptions): Uint8Array;
  /** Only in a browser with WebGPU. */
  createGpuDecoder(options?: GpuDecoderOptions): Promise<GpuDecoder>;
}

export interface GeoZLOptions {
  /**
   * Whether to load `geozl.wasm`, which needs WebAssembly Memory64, or
   * `geozl32.wasm`. By default it depends on the runtime. Both write the same
   * frames, and the second one takes tiles under 512 MiB.
   */
  memory64?: boolean;
  /** Where `geozl.wasm` is. */
  wasmUrl?: string | URL;
  /** Where `geozl32.wasm` is. */
  wasm32Url?: string | URL;
  locateFile?: (path: string, prefix?: string) => string | URL;
  [option: string]: unknown;
}

export declare function createGeoZL(options?: GeoZLOptions): Promise<GeoZL>;
