using GeoZL
using GeoZL: Average, Categorical, Delta, EcL1C, EcL2A, EcLandsatL1, EcLandsatL2, Group, Lanes,
             Med, Nodata, OpenZL, Pfor, Planar, QuantLinear, QuantLog, QuantSqrt, Sparse, Wavelet,
             WpStatic
using SHA
using Test

@test GeoZL._artifact_metadata_url(v"1.2.3") ==
      "https://github.com/asterisk-labs/geozl/releases/download/v1.2.3/Artifacts.toml"

# A smooth gradient of sines spanning [lo, hi], shaped (x, y).
function smooth(nx, ny, lo, hi)
    v = [sin(i / 9) + cos(j / 7) for i in 1:nx, j in 1:ny]
    lo .+ (v .- minimum(v)) ./ (maximum(v) - minimum(v)) .* (hi - lo)
end

base = smooth(40, 24, 0.0, 1.0)

# Each type with values that fit it exactly, extremes included.
cases = Dict(
    UInt8 => x -> round.(UInt8, x .* 255),
    UInt16 => x -> round.(UInt16, x .* 65535),
    UInt32 => x -> round.(UInt32, x .* 4294967295),
    UInt64 => x -> round.(UInt64, x .* 2.0^60),
    Int8 => x -> round.(Int8, x .* 255 .- 128),
    Int16 => x -> round.(Int16, x .* 65535 .- 32768),
    Int32 => x -> round.(Int32, x .* 4294967295 .- 2147483648),
    Int64 => x -> round.(Int64, x .* 2.0^62 .- 2.0^61),
    Float16 => x -> Float16.(round.(x .* 4096) .- 2048),
    Float32 => x -> Float32.(x .* 1000),
    Float64 => x -> x .* 1e300 .- 5e299,
)

# A primitive type GeoZL knows nothing of, and a struct with a padding byte.
primitive type Word32 32 end
struct Padded
    a::UInt8
    b::UInt16
end

# An array that starts at index 0, as OffsetArrays.jl can make them.
struct FromZero{T,N} <: AbstractArray{T,N}
    parent::Array{T,N}
end
Base.size(a::FromZero) = size(a.parent)
Base.axes(a::FromZero) = map(n -> Base.IdentityUnitRange(0:n-1), size(a))
Base.getindex(a::FromZero{T,N}, i::Vararg{Int,N}) where {T,N} = a.parent[(i .+ 1)...]

roundtrip(x, codecs...) =
    GeoZL.decompress(eltype(x), GeoZL.compress(x, GeoZL.chain(codecs...)), size(x)...)

# The message of the ArgumentError that f throws.
message(f) = try f(); "" catch e; e isa ArgumentError ? e.msg : rethrow() end

@testset "round trips" begin
    for (T, make) in cases
        x = make(base)
        @test roundtrip(x, OpenZL.Zstd()) == x
        @test roundtrip(x, Planar(), OpenZL.Zigzag(), Pfor()) == x
        @test roundtrip(x, Med(), OpenZL.Zigzag(), OpenZL.TransposeSplit(), OpenZL.Entropy()) == x
    end
    # Float bits, not values: -0.0 and every NaN payload are samples too.
    x = cases[Float32](base)
    x[1] = -0.0f0
    back = roundtrip(x, Planar(), OpenZL.Zigzag(), OpenZL.TransposeSplit(), OpenZL.Entropy())
    @test reinterpret(UInt32, back) == reinterpret(UInt32, x)
end

@testset "raw bytes" begin
    x = cases[Int16](base)
    frame = GeoZL.compress(x, GeoZL.chain(Planar(), OpenZL.Zigzag(), Pfor()))
    bytes = GeoZL.decompress(frame)
    @test bytes isa Vector{UInt8}
    @test bytes == reinterpret(UInt8, vec(x))
    @test GeoZL.decompress(Int16, frame, (40, 24)) == x
    @test GeoZL.decompress(Int16, frame) == vec(x)
end

@testset "frames own only their bytes" begin
    x = cases[UInt16](smooth(256, 256, 0.0, 0.01))
    frame = GeoZL.compress(x, GeoZL.chain(Planar(), OpenZL.Zigzag(), Pfor()))
    @test length(frame) < sizeof(x) ÷ 4
    # Not the compress bound the frame was written into.
    @test Base.summarysize(frame) == Base.summarysize(Vector{UInt8}(undef, length(frame)))
end

@testset "empty frames" begin
    for x in (Array{Int16}(undef, 8, 0), Array{Int16}(undef, 0, 8))
        frame = GeoZL.compress(x, GeoZL.chain(Planar(), OpenZL.Zigzag(), OpenZL.Zstd()))
        @test isempty(GeoZL.decompress(frame; max_output_size = 0))
        @test isempty(GeoZL.decompress(frame; verify = false))
        @test GeoZL.decompress(Int16, frame, size(x)...) == x
    end
end

@testset "layout" begin
    x = cases[UInt16](smooth(48, 32, 0.0, 1.0))
    cube = reshape(cases[UInt16](smooth(16, 36, 0.0, 1.0)), 16, 12, 3)
    frame(x, first) = GeoZL.compress(x, GeoZL.chain(first, OpenZL.Zigzag(), OpenZL.Zstd()))
    # A row that holds a whole band has the previous band above it.
    bands = reshape(cube, 16 * 12, 3)
    @test frame(cube, Planar(axis = 3)) == frame(bands, Planar())
    @test frame(cube, Delta()) == frame(reshape(cube, 16, 36), Delta(axis = 1))
    @test frame(cube, Planar()) != frame(cube, Planar(axis = 3))
    @test_throws ArgumentError frame(bands, Planar(axis = 3))
    @test_throws ArgumentError frame(vec(cube), Planar())

    # One chain serves tiles of different shapes and types.
    chain = GeoZL.chain(Planar(), OpenZL.Zigzag(), OpenZL.TransposeSplit(), OpenZL.Zstd())
    for tile in (x, cube, Float32.(x))
        @test GeoZL.decompress(eltype(tile), GeoZL.compress(tile, chain), size(tile)...) == tile
    end

    # A view or a transpose is copied to dense samples first.
    @test roundtrip(view(x, 1:16, :), Planar(), OpenZL.Zigzag(), Pfor()) == x[1:16, :]
    @test roundtrip(permutedims(x), Planar(), OpenZL.Zigzag(), Pfor()) == permutedims(x)
    @test roundtrip(FromZero(x), Planar(), OpenZL.Zigzag(), Pfor()) == x
    stored = GeoZL.compress(x, chain; coeffs = ([1, 2],))
    @test GeoZL.decompress(FromZero(stored)) == GeoZL.decompress(stored)
    @test GeoZL.decompress(UInt16, FromZero(stored), size(x)) == x
    @test GeoZL.coeffs(FromZero(stored)) == [[1, 2]]
end

@testset "golden frames" begin
    dir = get(ENV, "GEOZL_GOLDEN_DIR",
              joinpath(@__DIR__, "..", "..", "python", "test", "golden"))
    manifest = joinpath(dir, "manifest.json")
    if isfile(manifest)
        # No JSON parser is a test dependency, so a pattern reads each field in the
        # order of the entries. The counts below fail if it skips a frame.
        text = read(manifest, String)
        field(name) = [m[1] for m in eachmatch(Regex("\"$name\":\\s*\"([^\"]+)\""), text)]
        files, decoded, stored = field.(("file", "sha256_decoded", "sha256_frame"))
        @test length(files) == count(endswith(".zl"), readdir(joinpath(dir, "frames")))
        @test length(files) == length(decoded) == length(stored)
        # Some of them use retired codecs, and a session warns once.
        @test_logs (:warn, r"GeoZL 1\.0") match_mode = :any for (i, file) in enumerate(files)
            frame = read(joinpath(dir, "frames", file))
            @test bytes2hex(sha256(frame)) == stored[i]
            @test bytes2hex(sha256(GeoZL.decompress(frame))) == decoded[i]
        end
    else
        @info "golden frames not found; set GEOZL_GOLDEN_DIR"
    end
end

@testset "chains" begin
    openzl = [name for name in names(OpenZL; all = true)
              if getfield(OpenZL, name) isa DataType && getfield(OpenZL, name) <: GeoZL.Codec]
    @test length(openzl) == 19
    for code in ("Nodata()", "Nodata(-9999)", "QuantLinear(2)", "QuantLinear(0.1)", "QuantLog(\"1%\")",
                 "QuantSqrt(1)", "QuantSqrt(1; a = 4, b = 1)", "Delta()", "Delta(axis = 2)", "Planar()",
                 "Planar(axis = 3)", "Med()", "Average()", "WpStatic()", "Categorical()", "Sparse()",
                 "Pfor()", "Lanes()", "Wavelet([Group([1]; rmse = 0.1)])",
                 "Wavelet([Group([1, 3]; rmse = 20), Group([2]; rmse = 5, predicted_by = [1])])",
                 ("OpenZL.$name()" for name in openzl)...,
                 "OpenZL.DivideBy(divisor = 10)", "OpenZL.TokenizeNumeric(sort = true)",
                 "OpenZL.Zstd(compression_level = 19)", "OpenZL.FieldLz(compression_level = -1)")
        @test repr(eval(Meta.parse(code))) == code
    end
    chain = GeoZL.chain(Nodata(NaN32), Planar(axis = 2), OpenZL.Zigzag(), Pfor())
    @test chain == GeoZL.chain(Nodata(), Planar(), OpenZL.Zigzag(), Pfor())
    @test repr(chain) == "GeoZL.chain(Nodata(), Planar(), OpenZL.Zigzag(), Pfor())"
    # The same numbers in another type make the same codec, and so the same chain.
    for (a, b) in ((Nodata(0), Nodata(0x0000)), (QuantLinear(2), QuantLinear(2.0f0)),
                   (QuantSqrt(1; a = 4, b = 1), QuantSqrt(1.0; a = 4.0, b = big(1))),
                   (EcL2A(rmse = 20), EcL2A(rmse = 20.0)))
        @test a == b && isequal(a, b) && hash(a) == hash(b)
        ended = (a isa Wavelet ? () : (Pfor(),))
        @test length(Set([GeoZL.chain(a, ended...), GeoZL.chain(b, ended...)])) == 1
    end
    @test Planar() != Med() && Planar() != Planar(axis = 3) && QuantSqrt(1) != QuantSqrt(1; a = 4, b = 1)
    @test hash(Planar()) != hash(Med()) && GeoZL.chain(Pfor()) != GeoZL.chain(Lanes())
    # A name that the session did not bring in prints with its module.
    @test sprint(show, Planar(); context = :module => Base) == "GeoZL.Planar()"
    @test sprint(show, OpenZL.Zigzag(); context = :module => Base) == "GeoZL.OpenZL.Zigzag()"
    @test sprint(show, Wavelet([Group(1; rmse = 2)]); context = :module => Base) ==
          "GeoZL.Wavelet([GeoZL.Group([1]; rmse = 2)])"

    @test occursin("no codecs", message(() -> GeoZL.chain()))
    @test occursin("cannot end with Zigzag", message(() -> GeoZL.chain(Planar(), OpenZL.Zigzag())))
    @test occursin("Zstd ends a chain", message(() -> GeoZL.chain(OpenZL.Zstd(), Pfor())))
    @test occursin("goes first", message(() -> GeoZL.chain(Planar(), QuantLinear(2), OpenZL.Zstd())))
    @test occursin("positive number", message(() -> GeoZL.chain(QuantLinear(-1), OpenZL.Zstd())))
    @test occursin("such as Planar()", message(() -> GeoZL.chain(Planar, OpenZL.Zigzag(), Pfor())))
end

@testset "groups of bands" begin
    m10 = Group([2, 3, 4, 8]; rmse = 20)
    m20 = Group([5, 6, 7, 9, 11, 12]; rmse = 20, predicted_by = [m10])
    m60 = Group([1, 10]; rmse = 20, predicted_by = [m20, m10])
    @test EcL2A(rmse = 20) == Wavelet([m10, m20, m60])
    @test Wavelet([m10, m20, m60]) ==
          Wavelet([m10, m20, Group([1, 10]; rmse = 20, predicted_by = 1:2)])
    @test Wavelet(m10) == Wavelet([m10])
    @test Wavelet([m10, Group(1; rmse = 20, predicted_by = m10)]) ==
          Wavelet([m10, Group(1; rmse = 20, predicted_by = [m10])])
    for (codec, bands) in ((EcL1C, 13), (EcL2A, 12), (EcLandsatL1, 11), (EcLandsatL2, 8))
        @test sort([band for g in codec(rmse = 20).groups for band in g.bands]) == 1:bands
    end

    x = cases[UInt16](smooth(48, 32, 0.0, 1.0))
    tile = cat(x, x .÷ 0x0002, x .+ 0x0005; dims = 3)
    chain = GeoZL.chain(Wavelet([Group([1, 3]; rmse = 3), Group(2; rmse = 9, predicted_by = 1)]))
    back = GeoZL.decompress(UInt16, GeoZL.compress(tile, chain), size(tile)...)
    for (bands, rmse) in (([1, 3], 3), ([2], 9))
        a, b = Float64.(tile[:, :, bands]), Float64.(back[:, :, bands])
        @test 0 < sqrt(sum((a .- b) .^ 2) / count(!=(0), a)) <= rmse
    end

    @test occursin("not in the list", message(() -> Wavelet([m20])))
    @test occursin("a list of Group", message(() -> Wavelet([1])))
    @test occursin("1 to 8 bands, got 9", message(() -> Group(1:9; rmse = 1)))
    @test_throws ArgumentError Group([0]; rmse = 1)
    @test_throws ArgumentError Group([1]; rmse = "1")
    @test_throws ArgumentError Group([1]; rmse = 1, predicted_by = [9])
    @test occursin("rmse of 0", message(() -> GeoZL.chain(EcL2A(rmse = 0))))
    @test occursin("0 groups", message(() -> GeoZL.chain(Wavelet([]))))
    @test occursin("9 groups", message(() -> GeoZL.chain(Wavelet([Group(1; rmse = 1) for _ in 1:9]))))
    @test occursin("the 2nd band is in no group",
                   message(() -> GeoZL.chain(Wavelet([Group([1, 3]; rmse = 1)]))))
end

@testset "element types" begin
    # The codecs that only move bits take any primitive element of 1, 2, 4 or 8
    # bytes but a pointer, and complex numbers of them, as Python takes any native
    # dtype.
    store = GeoZL.chain(OpenZL.Zstd())
    flags = [isodd(i + j) for i in 1:16, j in 1:8]
    @test roundtrip(flags, OpenZL.Zstd()) == flags
    z = ComplexF32[complex(i, -j) for i in 1:16, j in 1:8]
    @test roundtrip(z, Planar(), OpenZL.Zigzag(), OpenZL.TransposeSplit(), OpenZL.Entropy()) == z
    c = Char['a' + (i + j) % 26 for i in 1:16, j in 1:8]
    @test roundtrip(c, OpenZL.Zstd()) == c
    w = [reinterpret(Word32, UInt32(i * j)) for i in 1:16, j in 1:8]
    @test roundtrip(w, Planar(), OpenZL.Zigzag(), OpenZL.TransposeSplit(), OpenZL.Entropy()) == w
    h = ComplexF16[complex(i, j) for i in 1:16, j in 1:8]
    @test roundtrip(h, OpenZL.Zstd()) == h
    @test GeoZL.profile(flags; reps = 1).dtype == "bool"
    @test GeoZL.profile(z; reps = 1).dtype == "ComplexF32"
    @test_throws ArgumentError GeoZL.compress(fill(1 + 2im, 8, 8), store)
    @test_throws ArgumentError GeoZL.compress(fill((1, 2, 3), 8, 8), store)
    @test_throws ArgumentError GeoZL.compress(Any[1 2; 3 4], store)
    @test_throws ArgumentError GeoZL.compress(fill(Ptr{Cvoid}(1), 8, 8), store)
    @test_throws ArgumentError GeoZL.compress(fill(Padded(1, 2), 8, 8), store)
    @test_throws ArgumentError GeoZL.decompress(Ptr{Cvoid}, UInt8[])
    @test_throws ArgumentError GeoZL.decompress(Padded, UInt8[])
    @test_throws ArgumentError GeoZL.compress(fill(Complex(true, false), 8, 8), store)
    read_bool = GeoZL.decompress(Bool, GeoZL.compress(UInt8[0, 1, 2, 255], store), 2, 2)
    @test read_bool == [false true; true true] && read_bool isa Matrix{Bool}
    @test_throws ArgumentError GeoZL.profile(fill(Padded(1, 2), 8, 8))
    # Those that read the values take the eleven sample types.
    @test message(() -> GeoZL.compress(z, GeoZL.chain(QuantLinear(1), OpenZL.Zstd()))) ==
          "QuantLinear does not take ComplexF32 samples"
    @test_throws ArgumentError GeoZL.compress(flags, GeoZL.chain(Nodata(0), OpenZL.Zstd()))
    @test_throws ArgumentError GeoZL.decompress(ComplexF32, GeoZL.compress(z, store); nodata = 0)
    @test_throws ArgumentError GeoZL.decompress(Union{Missing,Int16}, UInt8[])
    @test_throws ArgumentError GeoZL.decompress(NTuple{3,UInt8}, UInt8[])
end

@testset "arguments" begin
    t = cases[UInt16](smooth(48, 32, 0.0, 1.0))
    for bad in (0, -1, 1.5, 2.0, true, "5", 2^31)
        @test_throws ArgumentError Planar(axis = bad)
        @test_throws ArgumentError GeoZL.profile(t; reps = bad)
    end
    @test message(() -> Planar(axis = 3.7)) == "`axis` must be an integer from 1 to 2147483647, got 3.7"
    @test Planar(axis = Int8(3)) == Planar(axis = big(3)) == Planar(axis = 3)
    for bad in (true, "5", missing, [1], 1 + 2im)
        @test_throws ArgumentError Nodata(bad)
        @test_throws ArgumentError QuantLinear(bad)
        @test_throws ArgumentError EcL1C(rmse = bad)
    end
    for bad in (1, "1", "x%")
        @test occursin("such as \"1%\"", message(() -> QuantLog(bad)))
    end
    @test_throws ArgumentError QuantSqrt(1; a = 4)
    @test_throws ArgumentError QuantSqrt(1; b = 1)
    @test_throws ArgumentError QuantSqrt(1; a = 4, b = 0)
    @test_throws ArgumentError QuantSqrt(1; a = 0, b = 0)
    for bad in (0, -1, 1.5, true, big(2)^64)
        @test_throws ArgumentError OpenZL.DivideBy(divisor = bad)
    end
    for bad in (1.5, "9", true, 2^31)
        @test_throws ArgumentError OpenZL.Zstd(compression_level = bad)
    end
    @test_throws ArgumentError OpenZL.TokenizeNumeric(sort = 1)
    @test OpenZL.Zstd(compression_level = 0) == OpenZL.Zstd()
    marked(x, value) = GeoZL.compress(x, GeoZL.chain(Nodata(value), OpenZL.Zstd()))
    for bad in (π, Inf, 1.5, -1)
        @test_throws ArgumentError marked(t, bad)
    end
    @test message(() -> marked(t, NaN)) == "a uint16 tile has no NaN, so nodata needs a value"
    @test message(() -> marked(t, 70000)) == "nodata 70000 does not fit uint16"
    @test message(() -> marked(Float16.(t .÷ 2), -1)) ==
          "a half float carries no sentinel, NaN still works on one"
    frame = GeoZL.compress(t, GeoZL.chain(OpenZL.Zstd()))
    for bad in (1, 0, "no", nothing)
        @test_throws ArgumentError GeoZL.decompress(frame; verify = bad)
        @test_throws ArgumentError GeoZL.profile(t; verify = bad, reps = 1)
        @test_throws ArgumentError GeoZL.profile(t; full = bad, reps = 1)
    end
end

@testset "errors" begin
    tile = cases[UInt16](smooth(32, 32, 0.0, 1.0))
    # ZL's parameter_invalid and graph_invalid are invalid requests.
    @test occursin(r"^GeoZL\.compress failed: Entropy takes .* \(ZL error code 30\)$",
                   message(() -> GeoZL.compress(Float32.(tile), GeoZL.chain(OpenZL.Entropy()))))
    @test_throws ArgumentError GeoZL.compress(fill(missing, 8, 8), GeoZL.chain(Nodata(0), OpenZL.Zstd()))
    with_missing = Union{Missing,UInt8}[missing, 1]
    @test_throws ArgumentError GeoZL.compress(with_missing, GeoZL.chain(Nodata(-1), OpenZL.Zstd()))
    frame = GeoZL.compress(tile, GeoZL.chain(Planar(), OpenZL.Zigzag(), Pfor()))
    @test_throws GeoZLError GeoZL.decompress(frame[1:end÷2])
    junk = try GeoZL.decompress(collect(UInt8, 0:63)) catch e; e end
    @test junk isa GeoZLError && junk.code == 10
    @test junk.message == "GeoZL.decompress: unreadable frame (ZL error code 10)"
    @test sprint(showerror, junk) == "GeoZLError: " * junk.message
    @test GeoZLError(nothing, "x").code === nothing
    over = try GeoZL.decompress(frame; max_output_size = 100) catch e; e end
    @test over isa ArgumentError
    @test over.msg == "GeoZL.decompress: the frame declares 2048 bytes of output, above the 100 allowed"
    @test length(GeoZL.decompress(frame; max_output_size = 2048)) == 2048
    for limit in (NaN, Inf, -1, "100", true)
        @test_throws ArgumentError GeoZL.decompress(frame; max_output_size = limit)
    end
    @test_throws ArgumentError GeoZL.decompress(UInt16, frame; nodata = NaN)
    @test_throws ArgumentError GeoZL.decompress(UInt16, frame; nodata = -1)
    @test_throws ArgumentError GeoZL.decompress(UInt16, frame; nodata = "none")
    @test_throws ArgumentError GeoZL.decompress(UInt16, frame; nodata = true)
    flipped = copy(frame)
    flipped[end-4] ⊻= 0x01
    corrupt = try GeoZL.decompress(flipped) catch e; e end
    @test corrupt isa GeoZLError && corrupt.code == 13
    @test startswith(corrupt.message, "GeoZL.decompress failed: ")
    # A corrupt frame can read back with graph_invalid, and is still a refused frame.
    invalid = nothing
    for i in eachindex(frame), bit in (0x01, 0x10, 0x80)
        bad = copy(frame)
        bad[i] ⊻= bit
        e = try GeoZL.decompress(bad); nothing catch e; e end
        if e !== nothing && endswith(sprint(showerror, e), "(ZL error code 30)")
            invalid = (bad, e)
            break
        end
    end
    @test invalid !== nothing
    @test invalid[2] isa GeoZLError && invalid[2].code == 30
    @test_throws GeoZLError GeoZL.decompress(UInt16, invalid[1], 32, 32)
    three = GeoZL.compress(tile[1:3], GeoZL.chain(Pfor()))
    @test_throws ArgumentError GeoZL.decompress(Float32, three)
    @test_throws ArgumentError GeoZL.decompress(UInt16, frame, 5, 5)
    @test_throws ArgumentError GeoZL.decompress(UInt16, frame, -32, -32)
    coeffs_junk = try GeoZL.coeffs(collect(UInt8, 0:63)) catch e; e end
    @test coeffs_junk isa GeoZLError && startswith(coeffs_junk.message, "GeoZL.coeffs: ")
end

varint(v::UInt64) = v < 0x80 ? UInt8[v] : vcat(UInt8(v & 0x7f | 0x80), varint(v >> 7))

# A frame of 300 UInt8 samples whose header declares `size` bytes in place of
# 300. The header checksum after the size is found by trying every byte until
# the size reads back.
function declaring(size::UInt64)
    frame = GeoZL.compress(ones(UInt8, 300), GeoZL.chain(OpenZL.Zstd()))
    # Bytes 7 and 8 are the varint of 301, the size plus one, and byte 9 the checksum.
    @assert frame[7:8] == varint(UInt64(301))
    for check in 0x00:0xff
        f = vcat(frame[1:6], varint(size + 1), check, frame[10:end])
        e = try GeoZL.decompress(f; max_output_size = 0) catch e; e end
        e isa ArgumentError && occursin("declares", e.msg) && return f
    end
    error("no header checksum fits")
end

@testset "frames declaring more than Julia can allocate" begin
    # Past any address space, an Array Julia refuses, and past Int.
    for size in (UInt64(2)^62, UInt64(typemax(Int)), UInt64(2)^63 + 5)
        f = declaring(size)
        message = "GeoZL.decompress: the frame declares $size bytes of output, " *
                  "more than Julia can allocate"
        for read in (() -> GeoZL.decompress(f), () -> GeoZL.decompress(f; verify = false),
                     () -> GeoZL.decompress(UInt8, f))
            e = try read() catch e; e end
            @test e isa GeoZLError && e.code === nothing && e.message == message
        end
        @test_throws ArgumentError GeoZL.decompress(f; max_output_size = 1000)
    end
    e = try GeoZL.decompress(UInt16, declaring(UInt64(2)^62)) catch e; e end
    @test e isa GeoZLError && e.code === nothing
    # dims whose product wraps are the caller's mistake, not the frame's.
    f = GeoZL.compress(UInt8[1, 2, 3, 4], GeoZL.chain(OpenZL.Zstd()))
    @test_throws ArgumentError GeoZL.decompress(UInt8, f, 2^62 + 1, 4)
    empty = GeoZL.compress(UInt8[], GeoZL.chain(OpenZL.Zstd()))
    @test_throws ArgumentError GeoZL.decompress(UInt8, empty, 2^32, 2^32)
end

@testset "bounded error" begin
    rest = (Planar(), OpenZL.Zigzag(), OpenZL.TransposeSplit(), OpenZL.Entropy())
    x = Float32.(smooth(64, 48, 200.0, 3000.0) .+ 3 .* sin.(reshape(1:64*48, 64, 48)))
    back = roundtrip(x, QuantLinear(0.5), rest...)
    @test maximum(abs.(back .- x)) <= 0.5
    y = Float64.(x)
    back = roundtrip(y, QuantLog("1%"), rest...)
    @test all(abs.(back .- y) .<= 0.01 .* abs.(y))
    # A quantizer refuses an infinity that Nodata does not mark.
    y[7] = Inf
    @test occursin("infinity", message(() -> GeoZL.compress(y, GeoZL.chain(QuantLinear(0.5), rest...))))
    back = roundtrip(y, Nodata(Inf), QuantLinear(0.5), rest...)
    @test all((back .== y) .| (abs.(back .- y) .<= 0.5))
end

@testset "nodata" begin
    x = Union{Missing,Int16}[round(Int16, v) for v in smooth(40, 30, -2000.0, 2000.0)]
    x[[5, 77, 1200]] .= missing
    frame = GeoZL.compress(x, GeoZL.chain(Nodata(-9999), Planar(), OpenZL.Zigzag(), Pfor()))
    back = GeoZL.decompress(Int16, frame, size(x)...; nodata = -9999)
    @test isequal(back, x)
    @test GeoZL.decompress(Int16, frame, size(x)...)[[5, 77, 1200]] == fill(Int16(-9999), 3)
    shifted = FromZero(x)
    @test GeoZL.compress(shifted, GeoZL.chain(Nodata(-9999), Planar(), OpenZL.Zigzag(), Pfor())) == frame
    @test GeoZL.profile(shifted; nodata = -9999, reps = 1).dims == size(x)
    @test occursin("Put Nodata(value) in the chain",
                   message(() -> GeoZL.compress(x, GeoZL.chain(Pfor()))))

    # The eltype allows missing but no sample is, so no sentinel is needed.
    full = Union{Missing,Int16}[1 2; 3 4]
    back = GeoZL.decompress(Int16, GeoZL.compress(full, GeoZL.chain(OpenZL.Zstd())), 2, 2)
    @test back == full

    # Lossless keeps every NaN payload; a lossy frame writes them all back as
    # the first.
    f = smooth(40, 30, 0.0, 1.0)
    f[2] = NaN
    f[300] = reinterpret(Float64, 0x7FF00000000007A2)
    back = roundtrip(f, Planar(), OpenZL.Zigzag(), OpenZL.TransposeSplit(), OpenZL.Entropy())
    @test reinterpret(UInt64, back) == reinterpret(UInt64, f)
    chain = GeoZL.chain(QuantLinear(0.01), Planar(), OpenZL.Zigzag(), Pfor())
    # A chain keeps the NaN of every tile, also after a clean one.
    for tile in (smooth(40, 30, 0.0, 1.0), f)
        lossy = GeoZL.decompress(Float64, GeoZL.compress(tile, chain), size(tile)...)
        @test findall(isnan, lossy) == findall(isnan, tile)
    end

    m = Union{Missing,Float32}[v for v in Float32.(smooth(20, 20, 0.0, 100.0))]
    m[[3, 50]] .= missing
    back = GeoZL.decompress(Float32, GeoZL.compress(m, GeoZL.chain(OpenZL.Zstd())), 20, 20; nodata = NaN)
    @test findall(ismissing, back) == findall(ismissing, m)

    half = GeoZL.compress(fill(Float16(1), 8, 8), GeoZL.chain(OpenZL.Zstd()))
    @test_throws ArgumentError GeoZL.decompress(Float16, half, 8, 8; nodata = -1)
    @test count(ismissing, GeoZL.decompress(Float16, half, 8, 8; nodata = NaN)) == 0
end

@testset "profile" begin
    x = cases[UInt16](smooth(64, 48, 0.0, 0.06))
    p = GeoZL.profile(x; reps = 1)
    @test p isa GeoZL.Profile{UInt16}
    @test issorted([r.ratio for r in p]; rev = true)
    @test Set(repr(r.chain) for r in p if r.gpu) ==
          Set(["GeoZL.chain(Pfor())", "GeoZL.chain(Lanes())",
               "GeoZL.chain(Planar(), OpenZL.Zigzag(), Pfor())",
               "GeoZL.chain(Planar(), OpenZL.Zigzag(), Lanes())"])
    @test length(GeoZL.compress(x, p[1].chain)) == p[1].bytes
    @test (p.dims, p.dtype, p.raw_bytes, p.reps) == ((64, 48), "uint16", 6144, 1)
    @test length(GeoZL.profile(x; full = true, reps = 1)) > length(p)

    lines = split(sprint(show, MIME"text/plain"(), p), '\n')
    @test lines[1:6] == ["input", "  dims     (64, 48)  [columns, rows]",
                         "  dtype    uint16  [2 bytes/sample]", "  raw      0.01 MB",
                         "  profile  1 rep", ""]
    @test occursin(r"^chain +ratio  enc MB/s  dec MB/s  shan%  gpu$", lines[7])
    label(dims...) = split(sprint(show, MIME"text/plain"(), GeoZL.profile(reshape(x, dims); reps = 1)), '\n')[2]
    @test label(3072) == "  dims     (3072,)  [samples]"
    @test label(32, 32, 3) == "  dims     (32, 32, 3)  [columns, rows, bands]"
    @test label(32, 16, 3, 2) == "  dims     (32, 16, 3, 2)  [columns, rows, bands, ...]"
    @test any(contains(r"^Planar\(\), OpenZL\.Zigzag\(\), Pfor\(\) .* yes$"), lines)
    # Every chain starts with nodata and error, so only the title has them.
    lossy = GeoZL.profile(x; error = 2, nodata = 0, reps = 1)
    @test all(r -> r.chain.codecs[1:2] == (Nodata(0), QuantLinear(2)), lossy)
    lines = split(sprint(show, MIME"text/plain"(), lossy), '\n')
    @test startswith(lines[7], "chain  Nodata(0), QuantLinear(2), ... ")
    @test any(startswith("Planar(), OpenZL.Zigzag(), OpenZL.Zstd() "), lines)
    # The rows of another profile can start with other codecs.
    append!(lossy.rows, p)
    lines = split(sprint(show, MIME"text/plain"(), lossy), '\n')
    @test occursin(r"^chain +ratio ", lines[7])
    @test all(startswith("GeoZL.chain($line", chop(repr(r.chain)) * " ")
              for (line, r) in zip(lines[8:end], lossy))
    empty!(lossy.rows)
    @test endswith(sprint(show, MIME"text/plain"(), lossy), "\n\nno rows")
    @test GeoZL.profile(x; error = "1%", reps = 1)[1].chain.codecs[1] == QuantLog("1%")
    noise = QuantSqrt(1; a = 4, b = 1)
    @test GeoZL.profile(x; error = noise, reps = 1)[1].chain.codecs[1] == noise
    @test_throws ArgumentError GeoZL.profile(x; error = Planar())
    # When every chain fails, the first reason is thrown.
    @test startswith(message(() -> GeoZL.profile(fill(Inf, 8, 8); error = 1, reps = 1)),
                     "GeoZL.profile failed: ")
end

@testset "coefficients" begin
    x = cases[UInt16](smooth(32, 32, 0.0, 1.0))
    chain = GeoZL.chain(Planar(), OpenZL.Zigzag(), Pfor())
    vectors = [[1, 2, 3], [-5, 7], [typemax(Int32)]]
    frame = GeoZL.compress(x, chain; coeffs = vectors)
    @test GeoZL.coeffs(frame) == vectors
    @test GeoZL.coeffs(frame) isa Vector{Vector{Int32}}
    @test GeoZL.decompress(UInt16, frame, size(x)...) == x
    @test GeoZL.coeffs(GeoZL.compress(x, chain)) === nothing
    @test GeoZL.compress(x, chain; coeffs = ([1, 2, 3], [-5, 7], [typemax(Int32)])) == frame
    @test GeoZL.compress(x, chain; coeffs = FromZero.(vectors)) == frame
    @test_throws ArgumentError GeoZL.compress(x, chain; coeffs = ())
    @test_throws ArgumentError GeoZL.compress(x, chain; coeffs = Int[])
    @test_throws ArgumentError GeoZL.compress(x, chain; coeffs = [Int[]])
    @test_throws ArgumentError GeoZL.compress(x, chain; coeffs = [[1.5]])
    @test_throws ArgumentError GeoZL.compress(x, chain; coeffs = [[2^31]])
    @test_throws ArgumentError GeoZL.compress(x, chain; coeffs = fill([1], 256))
    @test_throws ArgumentError GeoZL.compress(x, chain; coeffs = [collect(1:3000)])
end

const PYTHON = get(ENV, "GEOZL_PYTHON", "")

# What a script prints in a Python with geozl, which GEOZL_PYTHON names.
# outcome(f) prints how f ends, as "ok" or the error's kind, code and message.
function python(script)
    prelude = """
    import numpy as np, geozl
    from geozl import *
    def outcome(f):
        try:
            f()
        except Exception as e:
            kind = 'argument' if isinstance(e, (ValueError, TypeError)) else 'library'
            print(kind, getattr(e, 'code', None))
            print(e, end='\\x1e')
        else:
            print('ok None', end='\\n\\x1e')
    """
    return read(`$PYTHON -c $(prelude * script)`, String)
end

# How each outcome(...) in a Python script ended, in Julia's words.
function python_outcomes(script)
    map(split(python(script), '\x1e')[1:end-1]) do record
        head, message = split(record, '\n'; limit = 2)
        kind, code = split(head)
        message = replace(message, r"^geozl\." => "GeoZL.")
        (kind, kind == "library" && code != "None" ? parse(Int, code) : nothing, message)
    end
end

function outcome(f)
    try
        f()
        return ("ok", nothing, "")
    catch e
        e isa ArgumentError && return ("argument", nothing, e.msg)
        e isa GeoZLError && return ("library", e.code, e.message)
        rethrow()
    end
end

numpy_name(T) = get(Dict(Bool => "bool", ComplexF32 => "complex64"), T, lowercase(string(T)))

pyfile(bytes) = (path = tempname(); write(path, bytes); repr(path))

# The samples of x as Python holds them, missing values marked as GeoZL does.
python_array(x, codecs = ()) = (a = GeoZL._samples(x, codecs);
    "np.fromfile($(pyfile(a)), '$(numpy_name(eltype(a)))').reshape($(Tuple(reverse(size(a)))))")

# The chain as Python writes it, where an axis counts back from the last one and
# bands and groups count from 0.
python_chain(chain) = replace(repr(chain), "GeoZL." => "", "OpenZL." => "openzl.",
                              "axis = " => "axis=-", ";" => ",", "true" => "True",
                              r"\[[\d, ]+\]" => list -> string([n - 1 for n in eval(Meta.parse(list))]))

if isempty(PYTHON)
    @info "GEOZL_PYTHON not set; skipping the comparison with Python"
else
    @testset "frames match Python" begin
        holes = smooth(40, 30, 0.0, 1.0)
        holes[[2, 300, 400]] .= (NaN, reinterpret(Float64, 0x7FF00000000007A2), NaN)
        withmissing = Union{Missing,Int16}[round(Int16, v) for v in smooth(30, 30, -100.0, 100.0)]
        withmissing[[4, 9]] .= missing
        cube = reshape(cases[UInt16](smooth(32, 72, 0.0, 0.01)), 32, 24, 3)
        float = Float32.(smooth(48, 40, 1.0, 500.0))
        for (x, chain) in [
            (cases[UInt16](smooth(64, 48, 0.0, 0.06)), GeoZL.chain(Planar(), OpenZL.Zigzag(), Pfor())),
            (cube, GeoZL.chain(Planar(), OpenZL.Zigzag(), Lanes())),
            (cube, GeoZL.chain(Planar(axis = 3), OpenZL.Zigzag(), Pfor())),
            (cube, GeoZL.chain(Delta(), OpenZL.Zigzag(), OpenZL.Entropy())),
            (cube, GeoZL.chain(Delta(axis = 3), Med(), OpenZL.Zigzag(), OpenZL.Zstd())),
            (vec(cube), GeoZL.chain(Delta(), OpenZL.Zigzag(), OpenZL.FieldLz())),
            (cases[UInt8](smooth(40, 40, 0.0, 1.0)),
             GeoZL.chain(OpenZL.TokenizeNumeric(sort = true), Categorical())),
            (float, GeoZL.chain(QuantLinear(0.1), Average(), OpenZL.Zigzag(), OpenZL.TransposeSplit(),
                                OpenZL.Entropy())),
            (Float64.(float), GeoZL.chain(QuantLog("1%"), WpStatic(), OpenZL.Zigzag(),
                                          OpenZL.TransposeSplit(), OpenZL.Zstd())),
            (float, GeoZL.chain(QuantSqrt(1; a = 4, b = 1), Planar(), OpenZL.Zigzag(), Sparse())),
            (withmissing, GeoZL.chain(Nodata(-9999), Planar(), OpenZL.Zigzag(), Pfor())),
            (holes, GeoZL.chain(Planar(), OpenZL.Zigzag(), OpenZL.TransposeSplit(), OpenZL.Entropy())),
            (holes,
             GeoZL.chain(Nodata(), QuantLinear(0.01), Planar(), OpenZL.Zigzag(), OpenZL.Zstd())),
            (Float16.(smooth(16, 16, -3.0, 3.0)), GeoZL.chain(OpenZL.Zstd())),
            ([isodd(i + j) for i in 1:16, j in 1:8], GeoZL.chain(OpenZL.Zstd())),
            (ComplexF32[complex(i, -j) for i in 1:16, j in 1:8],
             GeoZL.chain(Planar(), OpenZL.Zigzag(), OpenZL.TransposeSplit(), OpenZL.Entropy())),
            (Array{UInt16}(undef, 0, 8), GeoZL.chain(OpenZL.Zstd())),
            (cube, GeoZL.chain(OpenZL.DeltaInt(), OpenZL.Zigzag(), OpenZL.Huffman())),
            (cube .* 0x000a,
             GeoZL.chain(OpenZL.DivideBy(), Planar(), OpenZL.Zigzag(), OpenZL.Bitpack())),
            (cube .* 0x000a,
             GeoZL.chain(OpenZL.DivideBy(divisor = 5), OpenZL.RangePack(), OpenZL.Compress())),
            (cube, GeoZL.chain(OpenZL.TokenizeNumeric(), OpenZL.FieldLz(compression_level = -1))),
            (cube, GeoZL.chain(OpenZL.TransposeSplit(), OpenZL.Zstd(compression_level = 19))),
            (Float16.(float), GeoZL.chain(OpenZL.Float16Deconstruct(), OpenZL.Fse())),
            (cube, GeoZL.chain(OpenZL.BFloat16Deconstruct(), OpenZL.Flatpack())),
            (float, GeoZL.chain(OpenZL.Float32Deconstruct(), OpenZL.Store())),
            (fill(0x07, 16, 16), GeoZL.chain(OpenZL.Constant())),
            (cube, GeoZL.chain(Wavelet([Group([1, 3]; rmse = 3),
                                        Group([2]; rmse = 5, predicted_by = [1])]))),
            (reshape(cube, 24, 8, 12), GeoZL.chain(EcL2A(rmse = 5))),
            (withmissing, GeoZL.chain(Nodata(-9999), Wavelet([Group([1]; rmse = 3)]))),
        ]
            path = tempname()
            python("""
            a = $(python_array(x, chain.codecs))
            open($(repr(path)), 'wb').write(geozl.compress(a, $(python_chain(chain))))
            """)
            @test GeoZL.compress(x, chain) == read(path)
        end
    end

    @testset "errors match Python" begin
        tile = cases[UInt16](smooth(32, 32, 0.0, 1.0))
        frame = GeoZL.compress(tile, GeoZL.chain(Planar(), OpenZL.Zigzag(), Pfor()))
        flipped = copy(frame)
        flipped[end-4] ⊻= 0x01
        julia = [
            outcome(() -> GeoZL.chain(Planar(), OpenZL.Zigzag())),
            outcome(() -> GeoZL.compress(Float32.(tile), GeoZL.chain(OpenZL.Entropy()))),
            outcome(() -> GeoZL.decompress(frame; max_output_size = 100)),
            outcome(() -> GeoZL.decompress(flipped)),
            outcome(() -> GeoZL.decompress(frame[1:end÷2])),
            outcome(() -> GeoZL.decompress(collect(UInt8, 0:63))),
            outcome(() -> GeoZL.profile(fill(Inf, 8, 8); error = 1, reps = 1)),
        ]
        py = python_outcomes("""
        t = $(python_array(tile))
        f = open($(pyfile(frame)), 'rb').read()
        flipped = open($(pyfile(flipped)), 'rb').read()
        junk = bytes(range(64))
        outcome(lambda: geozl.chain(Planar(), openzl.Zigzag()))
        outcome(lambda: geozl.compress(np.float32(t), geozl.chain(openzl.Entropy())))
        outcome(lambda: geozl.decompress(f, max_output_size=100))
        outcome(lambda: geozl.decompress(flipped))
        outcome(lambda: geozl.decompress(f[:len(f) // 2]))
        outcome(lambda: geozl.decompress(junk))
        outcome(lambda: geozl.profile(np.full((8, 8), np.inf), error=1, reps=1))
        """)
        @test length(py) == length(julia)
        for (j, p) in zip(julia, py)
            @test j == p
        end
    end

    @testset "profiles match Python" begin
        tile = cases[UInt16](smooth(48, 32, 0.0, 0.06))
        float = Float32.(smooth(48, 40, 0.0, 500.0))
        for (x, options, python_options) in ((tile, (;), ""), (tile, (full = true,), "full=True"),
                                             (float, (error = 0.5,), "error=0.5"))
            p = GeoZL.profile(x; reps = 1, options...)
            out = python("""
            for r in geozl.profile($(python_array(x)), reps=1, $python_options):
                print(r['bytes'], int(r['gpu']), str(r['chain']).replace('geozl.', ''))
            """)
            @test ["$(r.bytes) $(Int(r.gpu)) $(python_chain(r.chain))" for r in p] ==
                  split(chomp(out), '\n')
        end
    end

    @testset "typed reads match Python" begin
        for x in (Int64[typemin(Int64), typemax(Int64), 0, -1, 2^53 + 1, -(2^53 + 1), 2^62],
                  UInt64[0, typemax(UInt64), UInt64(2)^63, UInt64(2)^53 + 1, typemax(UInt64) - 1])
            for chain in (GeoZL.chain(OpenZL.Zstd()), GeoZL.chain(Delta(), OpenZL.Zigzag(), Lanes()))
                frame = GeoZL.compress(x, chain)
                out = python("""
                f = open($(pyfile(frame)), 'rb').read()
                print(*geozl.decompress(f).view('$(numpy_name(eltype(x)))').tolist())
                """)
                @test GeoZL.decompress(eltype(x), frame) == parse.(eltype(x), split(out)) == x
            end
        end
        frame = GeoZL.compress(collect(UInt8, 0:255), GeoZL.chain(OpenZL.Zstd()))
        out = python("""
        f = open($(pyfile(frame)), 'rb').read()
        print(*geozl.decompress(f).view(np.bool_).tolist())
        """)
        @test GeoZL.decompress(Bool, frame) == (split(out) .== "True")
    end
end
