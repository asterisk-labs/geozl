"""
    Codec

A step of a [`chain`](@ref). A codec is a plain value and prints as the code
that builds it.
"""
abstract type Codec end

abstract type _Quantizer <: Codec end
abstract type _Predictor <: Codec end
abstract type _EarthCompress <: Codec end

function _number(value, name)
    value isa Real && !(value isa Bool) ||
        throw(ArgumentError("`$name` must be a number, got $(repr(value))"))
    return value
end

function _whole(value, name)
    value isa Integer && !(value isa Bool) && 1 <= value <= typemax(Int32) ||
        throw(ArgumentError("`$name` must be an integer from 1 to 2147483647, got $(repr(value))"))
    return Int(value)
end

# The fraction that a text such as "1%" stands for.
function _percent(text)
    number = text isa AbstractString && endswith(text, '%') ? tryparse(Float64, chop(text)) : nothing
    number === nothing &&
        throw(ArgumentError("`max_error` is a percentage of each sample, such as \"1%\", " *
                            "got $(repr(text))"))
    return number / 100
end

"""
    Nodata(value = NaN)

Keep the samples equal to `value` apart from the others. They come back exactly,
also after a quantizer. Without a `value` it keeps the NaN of a float tile.
"""
struct Nodata <: Codec
    value::Real
    Nodata(value = NaN) = new(isnan(_number(value, "nodata")) ? NaN : value)
end

"""
    QuantLinear(max_error)

Round each sample to within `max_error` of its value.
"""
struct QuantLinear <: _Quantizer
    max_error::Real
    QuantLinear(max_error) = new(_number(max_error, "max_error"))
end

"""
    QuantLog(max_error)

Round each sample to within a percentage of its value, such as `"1%"`.
"""
struct QuantLog <: _Quantizer
    max_error::String
    QuantLog(max_error) = (_percent(max_error); new(max_error))
end

"""
    QuantSqrt(max_error; a = nothing, b = nothing)

Round each sample `x` to within `max_error * sqrt(a + b * x)`. That is
`max_error` standard deviations of the noise of a sensor that counts photons.
Without `a` and `b` every tile gets its own.
"""
struct QuantSqrt <: _Quantizer
    max_error::Real
    a::Union{Nothing,Real}
    b::Union{Nothing,Real}

    function QuantSqrt(max_error; a = nothing, b = nothing)
        _number(max_error, "max_error")
        a === nothing && b === nothing && return new(max_error, a, b)
        (a === nothing || b === nothing) &&
            throw(ArgumentError("QuantSqrt takes both `a` and `b`, or neither"))
        _number(a, "a")
        # C fits the noise when both are 0.
        iszero(_number(b, "b")) && throw(ArgumentError("`b` must be a positive number"))
        return new(max_error, a, b)
    end
end

"""
    Tokenize()

Replace each value by its position in a sorted table of the tile's values.
"""
struct Tokenize <: Codec end

"""
    Delta(; axis = 1)

Subtract the previous sample along `axis`, which counts the dimensions of the
tile. In an array shaped `(columns, rows, bands)` 1 is the pixel before in the
row, 2 is the row above and 3 is the previous band.
"""
struct Delta <: _Predictor
    axis::Int
    Delta(; axis = 1) = new(_whole(axis, "axis"))
end

"""
    Planar(; axis = 2)

Subtract `left + above - above left`. Above is the previous row, or the previous
band with `axis = 3`.
"""
struct Planar <: _Predictor
    axis::Int
    Planar(; axis = 2) = new(_whole(axis, "axis"))
end

"""
    Med(; axis = 2)

Subtract the median of left, above and `left + above - above left`, as JPEG-LS
does. `axis` is as in [`Planar`](@ref).
"""
struct Med <: _Predictor
    axis::Int
    Med(; axis = 2) = new(_whole(axis, "axis"))
end

"""
    Average(; axis = 2)

Subtract the mean of left and above. `axis` is as in [`Planar`](@ref).
"""
struct Average <: _Predictor
    axis::Int
    Average(; axis = 2) = new(_whole(axis, "axis"))
end

"""
    WpStatic(; axis = 2)

Subtract left plus a weighted sum of four samples above, with weights fitted to
each tile. `axis` is as in [`Planar`](@ref).
"""
struct WpStatic <: _Predictor
    axis::Int
    WpStatic(; axis = 2) = new(_whole(axis, "axis"))
end

"""
    Zigzag()

Store the signed differences of a predictor as small unsigned numbers. 0, -1, 1,
-2 and 2 become 0, 1, 2, 3 and 4. A chain without it works too, but small
negative differences look like large numbers there, and the frame is usually larger.
"""
struct Zigzag <: Codec end

"""
    Transpose()

Put the first byte of every sample together, then the second, and so on. It does
not swap the dimensions of the tile.
"""
struct Transpose <: Codec end

"""
    Entropy()

End a chain with short codes for the frequent samples, of 1 or 2 bytes. Wider ones
need [`Transpose`](@ref) before it.
"""
struct Entropy <: Codec end

"""
    Zstd()

End a chain with Zstandard. Samples of 2 bytes or more usually do better with
[`Transpose`](@ref) before it.
"""
struct Zstd <: Codec end

"""
    FieldLz()

End a chain with an LZ that looks for repeated samples, not bytes.
"""
struct FieldLz <: Codec end

"""
    Categorical()

End a chain of classes or masks of 1 or 2 bytes. It works as [`FieldLz`](@ref)
when one value fills almost all of the tile and as [`Entropy`](@ref) otherwise.
"""
struct Categorical <: Codec end

"""
    Sparse()

End a chain where one value fills most of the tile. It stores the other values and
the distances between them.
"""
struct Sparse <: Codec end

"""
    Pfor()

End a chain with bit packing, which decodes fast. The name is short for patched
frame of reference.
"""
struct Pfor <: Codec end

"""
    Lanes()

End a chain with entropy coding that a GPU can decode. Each byte of the sample is a
lane with its own codes. It also decodes faster than [`Entropy`](@ref) on a CPU,
for a slightly larger frame.
"""
struct Lanes <: Codec end

"""
    EcL1C(; rmse)

Store the 13 bands of Sentinel-2 L1C as one `UInt16` tile, and end a chain. The
root mean square error is `rmse` at most, in units of the samples. It is measured
over many samples of bands that look alike, so a single one can be further off.
A sample of 0 has no data.
"""
struct EcL1C <: _EarthCompress
    rmse::Real
    EcL1C(; rmse) = new(_number(rmse, "rmse"))
end

"""
    EcL2A(; rmse)

Store the 12 bands of Sentinel-2 L2A, as [`EcL1C`](@ref) does.
"""
struct EcL2A <: _EarthCompress
    rmse::Real
    EcL2A(; rmse) = new(_number(rmse, "rmse"))
end

"""
    EcLandsatL1(; rmse)

Store the 11 bands of Landsat 8 and 9 Level 1, as [`EcL1C`](@ref) does.
"""
struct EcLandsatL1 <: _EarthCompress
    rmse::Real
    EcLandsatL1(; rmse) = new(_number(rmse, "rmse"))
end

"""
    EcLandsatL2(; rmse)

Store the 8 bands of Landsat 8 and 9 Level 2, as [`EcL1C`](@ref) does.
"""
struct EcLandsatL2 <: _EarthCompress
    rmse::Real
    EcLandsatL2(; rmse) = new(_number(rmse, "rmse"))
end

# In the order of geozl_codec_kind in geozl/chain.h.
const _CODECS = (Nodata, QuantLinear, QuantLog, QuantSqrt, Tokenize, Delta, Planar, Med,
                 Average, WpStatic, Zigzag, Transpose, Entropy, Zstd, FieldLz, Categorical,
                 Sparse, Pfor, Lanes, EcL1C, EcL2A, EcLandsatL1, EcLandsatL2)

_arguments(::Codec) = ""
_arguments(c::Nodata) = isnan(c.value) ? "" : repr(c.value)
_arguments(c::Union{QuantLinear,QuantLog}) = repr(c.max_error)
_arguments(c::QuantSqrt) =
    repr(c.max_error) * (c.a === nothing ? "" : "; a = $(repr(c.a)), b = $(repr(c.b))")
_arguments(c::_Predictor) = c == typeof(c)() ? "" : "axis = $(c.axis)"
_arguments(c::_EarthCompress) = "rmse = $(repr(c.rmse))"

# The type prints with its module when the session did not import the name.
Base.show(io::IO, c::Codec) = print(io, typeof(c), "(", _arguments(c), ")")

# geozl_codec in geozl/chain.h.
struct _CCodec
    kind::Cint
    axis::Cint
    error::Cdouble
    a::Cdouble
    b::Cdouble
    nodata::UInt64
end

_c_codec(c::Codec; axis = 0, error = 0, a = 0, b = 0, nodata = 0) =
    _CCodec(findfirst(==(typeof(c)), _CODECS) - 1, axis, error, a, b, nodata)

_to_c(T, c::Codec) = _c_codec(c)
_to_c(T, c::Nodata) = _c_codec(c; nodata = _nodata_bits(T, c.value))
_to_c(T, c::QuantLinear) = _c_codec(c; error = c.max_error)
_to_c(T, c::QuantLog) = _c_codec(c; error = _percent(c.max_error))
_to_c(T, c::QuantSqrt) =
    _c_codec(c; error = c.max_error, a = something(c.a, 0), b = something(c.b, 0))
_to_c(T, c::_Predictor) = _c_codec(c; axis = -c.axis)
_to_c(T, c::_EarthCompress) = _c_codec(c; error = c.rmse)

# A list of codecs as C reads it for samples of type T.
function _c_chain(::Type{T}, codecs) where {T}
    for c in codecs
        T <: Sample || !(c isa Union{Nodata,_Quantizer,_EarthCompress}) ||
            throw(ArgumentError("$(nameof(typeof(c))) does not take $T samples"))
    end
    return _CCodec[_to_c(T, c) for c in codecs]
end

"""
    Chain

A checked list of codecs from [`chain`](@ref), which `codecs` holds as a tuple.
It keeps no state, so one chain serves tiles of different shapes and types, also
from several tasks at once.
"""
struct Chain
    codecs::Tuple{Vararg{Codec}}

    function Chain(codecs)
        for c in codecs
            c isa Codec ||
                throw(ArgumentError("a chain takes codecs, such as Planar(), not $(repr(c))"))
        end
        # The check does not look at the nodata, and a Float64 holds any.
        list = _c_chain(Float64, codecs)
        buf = zeros(UInt8, _ERR_SIZE)
        rc = ccall(_sym(:geozl_2d_chain_check_c), Cint,
                   (Ptr{_CCodec}, Csize_t, Ptr{UInt8}, Csize_t), list, length(list), buf, length(buf))
        rc == 0 || throw(ArgumentError(_errmsg(buf)))
        return new(codecs)
    end
end

function Base.show(io::IO, c::Chain)
    print(io, "GeoZL.chain(")
    join(io, c.codecs, ", ")
    print(io, ")")
end

"""
    chain(codecs...) -> Chain

List the codecs that a tile goes through, in order. The last one stores it.

```julia
GeoZL.chain(Planar(), Zigzag(), Pfor())
```

[`Nodata`](@ref) keeps the samples without data apart, and goes first. The
quantizers [`QuantLinear`](@ref), [`QuantLog`](@ref) and [`QuantSqrt`](@ref) round
the samples, and go first or right after it.

[`Delta`](@ref), [`Planar`](@ref), [`Med`](@ref), [`Average`](@ref) and
[`WpStatic`](@ref) subtract from each sample a guess made with its neighbours,
and [`Zigzag`](@ref) writes what is left without a sign. [`Tokenize`](@ref) and
[`Transpose`](@ref) make the samples more alike. All these take any order.

[`Entropy`](@ref), [`Zstd`](@ref), [`FieldLz`](@ref), [`Categorical`](@ref),
[`Sparse`](@ref), [`Pfor`](@ref) and [`Lanes`](@ref) end a chain. So do
[`EcL1C`](@ref), [`EcL2A`](@ref), [`EcLandsatL1`](@ref) and
[`EcLandsatL2`](@ref), which store a satellite image with all its bands.

A chain that no tile can use throws `ArgumentError`.
"""
chain(codecs...) = Chain(codecs)
