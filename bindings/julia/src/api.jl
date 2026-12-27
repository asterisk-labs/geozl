# GeoZL's dtype codes, in the order of geozl/dtype.h.
const _CODES = Dict{DataType,Cint}(
    UInt8 => 0, UInt16 => 1, UInt32 => 2, UInt64 => 3,
    Int8 => 4, Int16 => 5, Int32 => 6, Int64 => 7,
    Float16 => 8, Float32 => 9, Float64 => 10)

"""
The eleven element types whose values GeoZL reads, 8 to 64 bit integers and 16
to 64 bit floats. [`Nodata`](@ref), the quantizers and the `Ec` codecs need one of
them. The others also take any primitive element of 1, 2, 4 or 8 bytes other than
a pointer, or a `Complex` of one.
"""
const Sample = Union{UInt8,UInt16,UInt32,UInt64,Int8,Int16,Int32,Int64,
                     Float16,Float32,Float64}

const _FLOAT = Union{Float16,Float32,Float64}

const _ERR_SIZE = 256

_errmsg(buf::Vector{UInt8}) =
    String(buf[1:something(findfirst(iszero, buf), length(buf) + 1)-1])

_bits_type(::Type{T}) where {T} =
    sizeof(T) == 1 ? UInt8 : sizeof(T) == 2 ? UInt16 : sizeof(T) == 4 ? UInt32 : UInt64

# NumPy's name of a sample type, such as "uint16", and Julia's of any other.
_dtype_name(::Type{T}) where {T} = T <: Sample || T === Bool ? lowercase(string(T)) : string(T)

# Pointers and structs cannot be treated as raw sample bits.
_primitive(T) = T isa DataType && isprimitivetype(T) && !(T <: Ptr)
_storable(T) = (_primitive(T) || T isa DataType && T <: Complex &&
                T.parameters[1] !== Bool && _primitive(T.parameters[1])) &&
               sizeof(T) in (1, 2, 4, 8)

const _NOT_STORABLE = "GeoZL stores primitive elements of 1, 2, 4 or 8 bytes other than " *
                      "pointers, or complex numbers of them, not"

function _flag(value, name)
    value isa Bool || throw(ArgumentError("`$name` must be true or false, got $(repr(value))"))
    return value
end

function _convert_nodata(::Type{T}, nodata) where {T}
    _number(nodata, "nodata")
    name = _dtype_name(T)
    T <: Sample || throw(ArgumentError("nodata needs an element type GeoZL knows, got $name"))
    if nodata isa AbstractFloat && isnan(nodata) && !(T <: AbstractFloat)
        throw(ArgumentError("a $name tile has no NaN, so nodata needs a value"))
    end
    value = try
        convert(T, nodata)
    catch err
        err isa Union{InexactError,DivideError,MethodError} || rethrow()
        throw(ArgumentError("nodata $nodata does not fit $name"))
    end
    isinf(value) && !isinf(nodata) && throw(ArgumentError("nodata $nodata does not fit $name"))
    return value
end

function _sentinel(::Type{T}, nodata) where {T}
    value = _convert_nodata(T, nodata)
    value isa AbstractFloat && isnan(value) && return value
    T === Float16 &&
        throw(ArgumentError("a half float carries no sentinel, NaN still works on one"))
    return value
end

_nodata_bits(::Type{T}, nodata) where {T} =
    UInt64(reinterpret(_bits_type(T), _sentinel(T, nodata)))

# Dense samples of x. Missing values take the value of Nodata, or NaN in a float
# tile, so an array with missing values reads like a Rasters.jl one.
function _samples(x::AbstractArray, codecs)
    T = nonmissingtype(eltype(x))
    _storable(T) ||
        throw(ArgumentError("$_NOT_STORABLE $(eltype(x))"))
    eltype(x) === T && return x isa Array ? x : Array{T}(x)
    any(ismissing, x) || return Array{T}(x)
    marked = !isempty(codecs) && codecs[1] isa Nodata
    marked || T <: _FLOAT ||
        throw(ArgumentError("`x` has missing values, which $(_dtype_name(T)) cannot hold. Put " *
                            "Nodata(value) in the chain, or give `nodata` to GeoZL.profile"))
    fill = marked ? _convert_nodata(T, codecs[1].value) : T(NaN)
    return T[ismissing(v) ? fill : v for v in x]
end

# A type outside Sample goes as the unsigned integer of its size, which is right
# for the codecs that only move bits.
_dtype_code(::Type{T}) where {T} = _CODES[T <: Sample ? T : _bits_type(T)]

# The dimensions of a tile in C order.
_c_shape(dims) = Csize_t[reverse(dims)...]

"""
    compress(x, chain; coeffs=nothing) -> Vector{UInt8}

Compress the tile `x` with a [`chain`](@ref) and return the frame.

The first dimension of `x` runs along a row. An array shaped `(columns, rows)` or
`(columns, rows, bands)`, as Rasters.jl holds a raster, gives the same frame as
Python does for `(rows, columns)` or `(bands, rows, columns)`. A vector is a
single row, so it has no row above for [`Planar`](@ref).

`missing` is stored as the value of the [`Nodata`](@ref) in the chain. Without
one a float tile stores it as NaN, and an integer tile is refused. A quantizer
cuts its grid for each tile. It keeps NaN as NaN, and refuses an infinity that
`Nodata` does not mark.

`coeffs`, a vector or tuple of integer vectors, is attached to this frame. Read
it back with [`coeffs`](@ref); GeoZL assigns it no meaning.

A tile that the chain cannot take throws `ArgumentError`, and any other refusal
[`GeoZLError`](@ref).
"""
function compress(x::AbstractArray, chain::Chain; coeffs=nothing)
    a = _samples(x, chain.codecs)
    codecs = _c_chain(eltype(a), chain.codecs)
    shape = _c_shape(size(a))
    bytes = sizeof(a)
    blob = coeffs === nothing ? UInt8[] : _pack_coeffs(coeffs)
    cap = ccall(_sym(:geozl_2d_compress_bound_c), Csize_t, (Csize_t, Csize_t),
                bytes, length(blob))
    cap == 0 && throw(ArgumentError("GeoZL.compress: a tile of $bytes bytes has no frame size bound"))
    dst = Vector{UInt8}(undef, cap)
    outsize = Ref{Csize_t}(0)
    buf = zeros(UInt8, _ERR_SIZE)
    rc = GC.@preserve a dst blob @_long_ccall $(_sym(:geozl_2d_compress_c))(
        codecs::Ptr{_CCodec}, length(codecs)::Csize_t, _dtype_code(eltype(a))::Cint,
        shape::Ptr{Csize_t}, length(shape)::Csize_t, a::Ptr{Cvoid},
        (isempty(blob) ? C_NULL : blob)::Ptr{UInt8}, length(blob)::Csize_t, dst::Ptr{UInt8},
        cap::Csize_t, outsize::Ref{Csize_t}, buf::Ptr{UInt8}, length(buf)::Csize_t)::Cint
    rc == 0 || throw(_refusal(rc, "GeoZL.compress failed: $(_errmsg(buf)) (ZL error code $rc)"))
    # A copy, so the frame does not keep the whole bound alive.
    return dst[1:outsize[]]
end

function _frame_size(frame::Vector{UInt8}, max_output_size)
    if max_output_size !== nothing
        valid = max_output_size isa Real && !(max_output_size isa Bool) &&
                isfinite(max_output_size) && max_output_size >= 0
        valid || throw(ArgumentError("`max_output_size` must be a finite, non-negative number"))
    end
    size = Ref{Csize_t}(0)
    rc = GC.@preserve frame ccall(_sym(:geozl_2d_frame_dsize_c), Cint,
                                  (Ptr{UInt8}, Csize_t, Ref{Csize_t}), frame, length(frame), size)
    rc == 0 || throw(GeoZLError(rc, "GeoZL.decompress: unreadable frame (ZL error code $rc)"))
    dsize = size[]
    if max_output_size !== nothing && dsize > max_output_size
        throw(ArgumentError("GeoZL.decompress: the frame declares $dsize bytes of output, " *
                            "above the $max_output_size allowed"))
    end
    dsize <= typemax(Int) || throw(_too_large(dsize))
    return Int(dsize)
end

function _checked_prod(shape)
    total = 1
    for d in shape
        total, overflow = Base.Checked.mul_with_overflow(total, d)
        overflow && return nothing
    end
    return total
end

_too_large(dsize) = GeoZLError(nothing, "GeoZL.decompress: the frame declares $dsize bytes " *
                                        "of output, more than Julia can allocate")

# A frame may declare any size. Julia refuses an Array too large for the
# address space with ArgumentError, and one the system cannot back with a bare
# OutOfMemoryError, so both read as the frame's refusal.
function _output(::Type{T}, shape, dsize) where {T}
    try
        return Array{T}(undef, shape)
    catch err
        err isa Union{ArgumentError,OutOfMemoryError} || rethrow()
        throw(_too_large(dsize))
    end
end

# `out` is a fresh Array; Julia aligns those past the 8 bytes numeric output needs.
function _decompress!(out::Array, frame::Vector{UInt8}, verify::Bool)
    # An empty frame still gets aligned scratch storage, so the pointer is
    # never NULL.
    empty = sizeof(out) == 0
    dst = empty ? Vector{UInt64}(undef, 1) : out
    capacity = empty ? 1 : sizeof(out)
    outsize = Ref{Csize_t}(0)
    buf = zeros(UInt8, _ERR_SIZE)
    rc = GC.@preserve dst frame @_long_ccall $(_sym(:geozl_2d_decompress_c))(
        frame::Ptr{UInt8}, length(frame)::Csize_t, dst::Ptr{Cvoid}, capacity::Csize_t,
        outsize::Ref{Csize_t}, verify::Cint, buf::Ptr{UInt8}, length(buf)::Csize_t)::Cint
    notice = ccall(_sym(:geozl_legacy_notice), Cstring, ())
    rc == 0 || throw(GeoZLError(rc, "GeoZL.decompress failed: $(_errmsg(buf)) (ZL error code $rc)"))
    outsize[] == sizeof(out) ||
        throw(GeoZLError(nothing, "GeoZL.decompress: the frame held $(outsize[]) bytes, " *
                                  "not $(sizeof(out))"))
    notice == C_NULL || @warn unsafe_string(notice) maxlog = 1
    return out
end

"""
    decompress(frame; verify=true, max_output_size=nothing) -> Vector{UInt8}
    decompress(T, frame, dims...; nodata=nothing, verify=true, max_output_size=nothing)

Decompress a frame. A frame does not record its element type or shape, so keep
them beside it. Without `T` the result is the raw native bytes; with it, an
`Array{T}` shaped `dims`, decoded in place. `T` is any type [`compress`](@ref)
takes. Samples equal to `nodata` become `missing`.

A frame of a retired codec decodes with one warning per session. GeoZL 1.0
will not read it, so compress its tile again.

Set `verify = false` to skip checksum verification, and `max_output_size` when
reading untrusted frames. A frame declaring more output, or one that `T` does
not divide, throws `ArgumentError`. One declaring more than Julia can allocate
throws [`GeoZLError`](@ref).
"""
function decompress(frame::AbstractVector{UInt8}; verify=true, max_output_size=nothing)
    verify = _flag(verify, "verify")
    f = frame isa Vector{UInt8} ? frame : Vector{UInt8}(frame)
    dsize = _frame_size(f, max_output_size)
    return _decompress!(_output(UInt8, (dsize,), dsize), f, verify)
end

function decompress(::Type{T}, frame::AbstractVector{UInt8}, dims::Integer...;
                    nodata=nothing, verify=true, max_output_size=nothing) where {T}
    _storable(T) ||
        throw(ArgumentError("$_NOT_STORABLE $T"))
    verify = _flag(verify, "verify")
    sentinel = nodata === nothing ? nothing : _sentinel(T, nodata)
    f = frame isa Vector{UInt8} ? frame : Vector{UInt8}(frame)
    dsize = _frame_size(f, max_output_size)
    dsize % sizeof(T) == 0 ||
        throw(ArgumentError("GeoZL.decompress: $dsize bytes do not hold whole $T samples"))
    n = dsize ÷ sizeof(T)
    shape = isempty(dims) ? (n,) : Int.(dims)
    # Checked, so dims whose product wraps are not taken for the frame's count.
    held = all(>=(0), shape) ? _checked_prod(shape) : nothing
    held == n ||
        throw(ArgumentError("`dims` hold $(something(held, prod(big.(shape)))) samples, " *
                            "the frame $n"))
    # NumPy treats any nonzero byte as true.
    T === Bool && return map(!iszero, _decompress!(_output(UInt8, shape, dsize), f, verify))
    out = _decompress!(_output(T, shape, dsize), f, verify)
    sentinel === nothing && return out
    if sentinel isa AbstractFloat && isnan(sentinel)
        return Union{Missing,T}[isnan(v) ? missing : v for v in out]
    end
    return Union{Missing,T}[v === sentinel ? missing : v for v in out]
end

decompress(::Type{T}, frame::AbstractVector{UInt8}, dims::Tuple{Vararg{Integer}}; kw...) where {T} =
    decompress(T, frame, dims...; kw...)

const _MAX_VECS = 255
const _MAX_COEFF_BYTES = 10_000

function _pack_coeffs(vectors)
    vectors isa Union{AbstractVector,Tuple} ||
        throw(ArgumentError("`coeffs` must be a vector or tuple of integer vectors"))
    isempty(vectors) && throw(ArgumentError("`coeffs` must contain at least one vector"))
    length(vectors) > _MAX_VECS && throw(ArgumentError("`coeffs` supports at most $_MAX_VECS vectors"))
    used = 6
    rows = Vector{Vector{Int32}}(undef, length(vectors))
    for (j, v) in enumerate(vectors)
        v isa AbstractVector ||
            throw(ArgumentError("coeffs vector $j must be a vector of integers"))
        isempty(v) && throw(ArgumentError("coeffs vector $j is empty"))
        used += 4 + 4 * length(v)
        used > _MAX_COEFF_BYTES && throw(ArgumentError("coeffs exceeds the $_MAX_COEFF_BYTES-byte limit"))
        rows[j] = map(v) do c
            c isa Integer && !(c isa Bool) ||
                throw(ArgumentError("coefficient $(repr(c)) in vector $j is not an integer"))
            typemin(Int32) <= c <= typemax(Int32) ||
                throw(ArgumentError("coefficient $c in vector $j does not fit an Int32"))
            Int32(c)
        end
    end
    counts = UInt32[length(r) for r in rows]
    GC.@preserve rows counts begin
        pointers = Ptr{Int32}[pointer(r) for r in rows]
        need = ccall(_sym(:geozl_coeffs_size), Csize_t, (Ptr{UInt32}, Csize_t),
                     counts, length(counts))
        need == 0 && throw(ArgumentError("coeffs has an invalid shape"))
        blob = Vector{UInt8}(undef, need)
        buf = zeros(UInt8, _ERR_SIZE)
        written = ccall(_sym(:geozl_coeffs_pack), Csize_t,
                        (Ptr{UInt8}, Csize_t, Ptr{Ptr{Int32}}, Ptr{UInt32}, Csize_t,
                         Ptr{UInt8}, Csize_t),
                        blob, need, pointers, counts, length(counts), buf, length(buf))
    end
    written == 0 && throw(ArgumentError(something(_nonempty(_errmsg(buf)), "coeffs could not be packed")))
    return resize!(blob, written)
end

_nonempty(s::String) = isempty(s) ? nothing : s

"""
    coeffs(frame) -> Union{Nothing,Vector{Vector{Int32}}}

The coefficient vectors attached to `frame`, or `nothing` when it carries
none. Only the frame header is read.
"""
function coeffs(frame::AbstractVector{UInt8})
    f = frame isa Vector{UInt8} ? frame : Vector{UInt8}(frame)
    blobsize = Ref{Csize_t}(0)
    rc = GC.@preserve f ccall(_sym(:geozl_2d_frame_coeffs_c), Cint,
        (Ptr{UInt8}, Csize_t, Ptr{UInt8}, Csize_t, Ref{Csize_t}), f, length(f), C_NULL, 0, blobsize)
    rc < 0 && return nothing
    # ZL_ErrorCode_formatVersion_unsupported, for a frame older than the header comment.
    rc == 60 && throw(GeoZLError(rc, "GeoZL.coeffs: the frame predates OpenZL format 22, " *
                                     "which GeoZL does not read"))
    rc == 0 || throw(GeoZLError(rc, "GeoZL.coeffs: unreadable frame (ZL error code $rc)"))
    blob = Vector{UInt8}(undef, blobsize[])
    rc = GC.@preserve f blob ccall(_sym(:geozl_2d_frame_coeffs_c), Cint,
        (Ptr{UInt8}, Csize_t, Ptr{UInt8}, Csize_t, Ref{Csize_t}), f, length(f), blob, length(blob), blobsize)
    rc == 0 || throw(GeoZLError(rc, "GeoZL.coeffs: unreadable frame (ZL error code $rc)"))
    nvecs = Ref{Csize_t}(0)
    nvals = Ref{Csize_t}(0)
    parse_blob = (dst, ndst, counts, ncounts, outv, outn) -> GC.@preserve blob ccall(
        _sym(:geozl_coeffs_parse), Cint,
        (Ptr{UInt8}, Csize_t, Ptr{Int32}, Csize_t, Ptr{UInt32}, Csize_t, Ptr{Csize_t}, Ptr{Csize_t}),
        blob, length(blob), dst, ndst, counts, ncounts, outv, outn)
    rc = parse_blob(C_NULL, 0, C_NULL, 0, nvecs, nvals)
    rc == 1 && return nothing
    rc == 0 || throw(GeoZLError(nothing, "GeoZL.coeffs: invalid GeoZL coefficient blob (code $rc)"))
    values = Vector{Int32}(undef, max(nvals[], 1))
    counts = Vector{UInt32}(undef, max(nvecs[], 1))
    rc = GC.@preserve values counts parse_blob(values, nvals[], counts, nvecs[], C_NULL, C_NULL)
    rc == 0 || throw(GeoZLError(nothing, "GeoZL.coeffs: invalid GeoZL coefficient blob (code $rc)"))
    out = Vector{Vector{Int32}}(undef, nvecs[])
    offset = 0
    for j in 1:nvecs[]
        out[j] = values[offset+1:offset+counts[j]]
        offset += counts[j]
    end
    return out
end
