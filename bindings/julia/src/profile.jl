const PRIORS = ("planar", "med", "delta_w", "delta_n", "average", "wp_static", "delta_1d", "none")

const ProfileRow = NamedTuple{(:graph, :bytes, :ratio, :encode_mbps, :decode_mbps, :shannon_pct),
                              Tuple{String,Int,Float64,Float64,Float64,Float64}}

"""
    Profile{T}

The rows [`profile`](@ref) returns, best ratio first, with the input and the
settings that made them. It is a vector of named tuples with fields `graph`,
`bytes`, `ratio`, `encode_mbps`, `decode_mbps` and `shannon_pct`. `T` is the
element type of the input, and `dtype` its name.
"""
struct Profile{T} <: AbstractVector{ProfileRow}
    rows::Vector{ProfileRow}
    dims::Tuple
    dtype::String
    raw_bytes::Int
    width::Int
    planes::Int
    prior::Union{Nothing,String}
    reps::Int
    error::Union{Nothing,String}
    _added::String
end

Base.size(p::Profile) = size(p.rows)
Base.getindex(p::Profile, i::Int) = p.rows[i]

function Base.show(io::IO, ::MIME"text/plain", p::Profile{T}) where {T}
    axes = get(Dict(1 => "samples", 2 => "columns, rows", 3 => "columns, rows, planes"),
               length(p.dims), "columns, rows, ..., planes")
    predictors = p.prior === nothing ? "all predictors" :
                 p.prior == "none" ? "no predictor" : "$(p.prior) + id"
    println(io, "input")
    println(io, "  dims     ", p.dims, "  [", axes, "]")
    println(io, "  dtype    ", p.dtype, "  [", sizeof(T), " bytes/sample]")
    @printf(io, "  raw      %.2f MB\n", p.raw_bytes / 1e6)
    println(io, "  profile  ", p.planes, p.planes == 1 ? " plane" : " planes", " · row width ",
            p.width, " · ", predictors, " · ", p.reps, p.reps == 1 ? " rep" : " reps", " · ",
            something(p.error, "lossless"))
    println(io)
    if isempty(p.rows)
        print(io, "no compatible graphs")
        return
    end
    title = isempty(p._added) ? "graph" : "graph  $(p._added)..."
    @printf(io, "%-32s %6s %9s %9s %6s", title, "ratio", "enc MB/s", "dec MB/s", "shan%")
    for r in p.rows
        @printf(io, "\n%-32s %6.2f %9.1f %9.1f %6.0f", r.graph, r.ratio, r.encode_mbps,
                r.decode_mbps, r.shannon_pct)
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

# GEOZL_2D_NAME_MAX in geozl.h, the slot that holds any recipe name.
const _NAME_MAX = 48

function _grid(prior, itemsize)
    p = something(prior, "")
    grid(names, cap, count) = ccall(_sym(:geozl_2d_grid_c), Cint,
        (Cstring, Csize_t, Ptr{UInt8}, Csize_t, Csize_t, Ref{Csize_t}),
        p, itemsize, names, _NAME_MAX, cap, count)
    unknown() = ArgumentError("prior $(repr(prior)) is not one of $PRIORS or nothing")
    # Count first, so no grid is cut to a fixed number of slots.
    count = Ref{Csize_t}(0)
    grid(C_NULL, 0, count) == 0 || throw(unknown())
    n = Int(count[])
    names = zeros(UInt8, _NAME_MAX * max(n, 1))
    n == 0 || grid(names, n, Ref{Csize_t}(0)) == 0 || throw(unknown())
    return [_errmsg(names[(i-1)*_NAME_MAX+1:i*_NAME_MAX]) for i in 1:n]
end

"""
    profile(x; prior="planar", width=nothing, planes=nothing, error=nothing,
            reps=5, nodata=nothing, verify=false) -> Profile

Compress and decompress `x` with every recipe `prior` allows and rank them by
ratio. `prior` is one predictor plus the identity path: `"planar"`, `"med"`,
`"delta_w"`, `"delta_n"`, `"average"`, `"wp_static"` or `"delta_1d"`;
`nothing` tries every predictor and `"none"` only the no-predictor path.
Recipes that do not apply to the input are left out. When every recipe fails,
the first failure is thrown as [`graph`](@ref) would throw it. `reps` is an
integer from 1 to 2147483647. Other arguments match [`graph`](@ref); `verify`,
true or false, checks checksums while timing decode.
"""
function profile(x::AbstractArray; prior="planar", width=nothing, planes=nothing,
                 error=nothing, reps=5, nodata=nothing, verify=false)
    prior === nothing || prior isa AbstractString && !isempty(prior) ||
        throw(ArgumentError("`prior` must be a non-empty string or nothing"))
    _isint(reps) && 1 <= reps <= typemax(Int32) ||
        throw(ArgumentError("`reps` must be an integer from 1 to 2147483647, got $(repr(reps))"))
    verify = _flag(verify, "verify")
    recipe = _normalize_error(error)
    a = _samples(x, nodata)
    T = eltype(a)
    code = _dtype_code(T, recipe)
    mode, bits = _nodata(T, a, nodata)
    w, p = _geometry(x, width, planes)
    raw = sizeof(a)
    ideal = raw * _order0_bits(a) / 8
    rows = ProfileRow[]
    failure = nothing
    for name in _grid(prior, sizeof(T))
        comp = Ref{Csize_t}(0)
        enc = Ref{Cdouble}(0)
        dec = Ref{Cdouble}(0)
        buf = zeros(UInt8, _ERR_SIZE)
        # Checksums on, so the size is the frame compress writes.
        GC.safepoint()
        rc = GC.@preserve a @_long_ccall $(_sym(:geozl_2d_bench_c))(
            name::Cstring, w::UInt32, p::UInt32,
            (recipe === nothing ? C_NULL : recipe)::Ptr{UInt8}, code::Cint, mode::Cint,
            bits::UInt64, a::Ptr{Cvoid}, length(a)::Csize_t, sizeof(T)::Csize_t,
            reps::Csize_t, 1::Cint, verify::Cint, comp::Ref{Csize_t}, enc::Ref{Cdouble},
            dec::Ref{Cdouble}, buf::Ptr{UInt8}, length(buf)::Csize_t)::Cint
        GC.safepoint()
        if rc != 0
            failure === nothing && (failure = (rc, "$(_errmsg(buf)) (ZL error code $rc)"))
            continue
        end
        nbytes = Int(comp[])
        push!(rows, (graph = name, bytes = nbytes, ratio = raw / nbytes,
                     encode_mbps = _mbps(raw, enc[]), decode_mbps = _mbps(raw, dec[]),
                     shannon_pct = 100 * ideal / nbytes))
    end
    if failure !== nothing && isempty(rows)
        throw(_refusal(failure[1], "GeoZL.profile failed: " * failure[2]))
    end
    sort!(rows; by = r -> r.ratio, rev = true)
    return Profile{T}(rows, size(x), _dtype_name(T), raw, Int(w), Int(p),
                      # "id" names the no-predictor path, which Python reports as "none".
                      prior === nothing ? nothing : prior == "id" ? "none" : String(prior),
                      Int(reps), recipe, _added_codecs(mode, recipe))
end
