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
       * integers write a value past 2^53 as a BigInt.
       */
      value?: number | bigint;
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
  | {name: 'Tokenize' | 'Zigzag' | 'Transpose'}
  | {name: 'Entropy' | 'Zstd' | 'FieldLz' | 'Categorical' | 'Sparse' | 'Pfor' | 'Lanes'}
  | {
      name: 'EcL1C' | 'EcL2A' | 'EcLandsatL1' | 'EcLandsatL2';
      /** The largest root mean square error, in units of the samples. */
      rmse: number;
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

export interface GeoZL {
  compress(data: Uint8Array, options: CompressOptions): Uint8Array;
  decompress(frame: Uint8Array, options?: DecompressOptions): Uint8Array;
}

export interface GeoZLOptions {
  wasmUrl?: string | URL;
  locateFile?: (path: string, prefix?: string) => string | URL;
  [option: string]: unknown;
}

export declare function createGeoZL(options?: GeoZLOptions): Promise<GeoZL>;
