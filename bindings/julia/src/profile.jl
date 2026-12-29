const ProfileRow = NamedTuple{(:chain, :bytes, :ratio, :encode_mbps, :decode_mbps, :shannon_pct, :gpu),
                              Tuple{Chain,Int,Float64,Float64,Float64,Float64,Bool}}

"""
    Profile{T}

The rows [`profile`](@ref) returns, best ratio first, with the input and the
settings that made them. It is a vector of named tuples with fields `chain`,
`bytes`, `ratio`, `encode_mbps`, `decode_mbps`, `shannon_pct` and `gpu`. `T` is
the type of the samples, and `dtype` its name.
"""
struct Profile{T} <: AbstractVector{ProfileRow}
    rows::Vector{ProfileRow}
    dims::Tuple
    dtype::String
    raw_bytes::Int
    reps::Int
    _front::Tuple{Vararg{Codec}}
end

Base.size(p::Profile) = size(p.rows)
Base.getindex(p::Profile, i::Int) = p.rows[i]

function Base.show(io::IO, ::MIME"text/plain", p::Profile{T}) where {T}
    axes = get(Dict(1 => "samples", 2 => "columns, rows", 3 => "columns, rows, bands"),
               length(p.dims), "columns, rows, bands, ...")
    println(io, "input")
    println(io, "  dims     ", p.dims, "  [", axes, "]")
    println(io, "  dtype    ", p.dtype, "  [", sizeof(T), " bytes/sample]")
    @printf(io, "  raw      %.2f MB\n", p.raw_bytes / 1e6)
    println(io, "  profile  ", p.reps, p.reps == 1 ? " rep" : " reps")
    println(io)
    if isempty(p.rows)
        print(io, "no rows")
        return
    end
    # Without the module, which would double the width of the table.
    names(codecs) = join((sprint(show, c; context = :module => @__MODULE__) for c in codecs), ", ")
    # Rows added from another profile can start with other codecs.
    common = all(r -> r.chain.codecs[1:min(length(p._front), end)] == p._front, p.rows)
    front = common ? p._front : ()
    title = isempty(front) ? "chain" : "chain  $(names(front)), ..."
    chains = [names(r.chain.codecs[length(front)+1:end]) for r in p.rows]
    width = maximum(length, [title; chains])
    @printf(io, "%s %6s %9s %9s %6s %4s", rpad(title, width), "ratio", "enc MB/s", "dec MB/s",
            "shan%", "gpu")
    for (name, r) in zip(chains, p.rows)
        @printf(io, "\n%s %6.2f %9.1f %9.1f %6.0f%s", rpad(name, width), r.ratio, r.encode_mbps,
                r.decode_mbps, r.shannon_pct, r.gpu ? "  yes" : "")
    end
end

_mbps(bytes, seconds) = seconds <= 0 ? Inf : bytes / seconds / 1e6

# Order-0 entropy of the bytes, in bits per byte.
function _order0_bits(a::Array)
    bytes = reinterpret(UInt8, vec(a))
    isempty(bytes) && return 0.0
    counts = zeros(Int, 256)
    for b in bytes
        counts[b+1] += 1
    end
    p = counts[counts .> 0] ./ length(bytes)
    return -sum(p .* log2.(p))
end

# The quantizer that `error` asks for, or nothing for a lossless profile.
_quantizer(::Nothing) = ()
_quantizer(error::_Quantizer) = (error,)
_quantizer(error::AbstractString) = (QuantLog(error),)
_quantizer(error) = iszero(_number(error, "error")) ? () : (QuantLinear(error),)

# GEOZL_CHAIN_MAX in geozl/chain.h.
const _CHAIN_MAX = 64

# The lossless chains that are worth a try on a tile, each a tuple of codecs.
function _candidates(full, code, dims)
    found = Vector{_CCodec}(undef, _CHAIN_MAX)
    shape = _c_shape(dims)
    out = Tuple[]
    while true
        n = ccall(_sym(:geozl_2d_candidate_c), Csize_t,
                  (Csize_t, Cint, Cint, Ptr{Csize_t}, Csize_t, Ptr{_CCodec}, Csize_t),
                  length(out), full, code, shape, length(shape), found, length(found))
        n == 0 && return out
        push!(out, Tuple(map(found[1:n]) do c
            T = findfirst(==(c.kind), _KINDS)
            # C counts an axis from the last one when negative, or from 0.
            T <: _Predictor ? T(axis = c.axis < 0 ? -c.axis : length(dims) - c.axis) : T()
        end))
    end
end

"""
    profile(x; full=false, error=nothing, nodata=nothing, reps=5, verify=false) -> Profile

Compress and decompress `x` with the chains that suit it and rank them by ratio.
By default it tries the usual endings, alone and after [`Planar`](@ref), from the
row above and from the previous band. A vector gets [`Delta`](@ref) in its place.
`full = true` tries the other predictors too. A chain that cannot take the tile is
left out, and when none can, the first failure is thrown as [`compress`](@ref)
would throw it.

`error` puts a quantizer in front of every chain. A number is
[`QuantLinear`](@ref), a text such as `"1%"` is [`QuantLog`](@ref), and any of the
three quantizers can be given as it is. `nodata` puts [`Nodata`](@ref) with that
value before it.

The best chain is `rows[1].chain`, ready for [`compress`](@ref). `shannon_pct` is
the order-0 entropy bound as a percentage of the frame size, and `gpu` says
whether GeoZL can decode the frame on a GPU. `reps` is the number of round trips,
an integer from 1 to 2147483647, and the best time is kept. `verify`, true or
false, checks checksums while timing decode.
"""
function profile(x::AbstractArray; full=false, error=nothing, nodata=nothing, reps=5,
                 verify=false)
    full = _flag(full, "full")
    verify = _flag(verify, "verify")
    reps = _whole(reps, "reps")
    front = ((nodata === nothing ? () : (Nodata(nodata),))..., _quantizer(error)...)
    a = _samples(x, front)
    T = eltype(a)
    code = _dtype_code(T)
    shape = _c_shape(size(a))
    raw = sizeof(a)
    ideal = raw * _order0_bits(a) / 8
    rows = ProfileRow[]
    failure = nothing
    for candidate in _candidates(full, code, size(a))
        chain = Chain((front..., candidate...))
        codecs = _c_chain(T, chain.codecs)
        comp = Ref{Csize_t}(0)
        enc = Ref{Cdouble}(0)
        dec = Ref{Cdouble}(0)
        buf = zeros(UInt8, _ERR_SIZE)
        # Checksums on, so the size is the frame compress writes.
        GC.safepoint()
        rc = GC.@preserve a @_long_ccall $(_sym(:geozl_2d_bench_c))(
            codecs::Ptr{_CCodec}, length(codecs)::Csize_t, code::Cint, shape::Ptr{Csize_t},
            length(shape)::Csize_t, a::Ptr{Cvoid}, reps::Csize_t, 1::Cint, verify::Cint,
            comp::Ref{Csize_t}, enc::Ref{Cdouble}, dec::Ref{Cdouble}, buf::Ptr{UInt8},
            length(buf)::Csize_t)::Cint
        GC.safepoint()
        if rc != 0
            failure === nothing && (failure = (rc, "$(_errmsg(buf)) (ZL error code $rc)"))
            continue
        end
        gpu = ccall(_sym(:geozl_2d_chain_on_gpu_c), Cint, (Ptr{_CCodec}, Csize_t, Cint),
                    codecs, length(codecs), code)
        nbytes = Int(comp[])
        push!(rows, (chain = chain, bytes = nbytes, ratio = raw / nbytes,
                     encode_mbps = _mbps(raw, enc[]), decode_mbps = _mbps(raw, dec[]),
                     shannon_pct = 100 * ideal / nbytes, gpu = gpu != 0))
    end
    if failure !== nothing && isempty(rows)
        throw(_refusal(failure[1], "GeoZL.profile failed: " * failure[2]))
    end
    sort!(rows; by = r -> r.ratio, rev = true)
    return Profile{T}(rows, size(x), _dtype_name(T), raw, reps, front)
end
