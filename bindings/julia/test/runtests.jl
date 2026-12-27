using GeoZL
using GeoZL: Average, Categorical, Delta, EcL1C, EcL2A, EcLandsatL1, EcLandsatL2, Entropy, FieldLz,
             Lanes, Med, Nodata, Pfor, Planar, QuantLinear, QuantLog, QuantSqrt, Sparse, Tokenize,
             Transpose, WpStatic, Zigzag, Zstd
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

roundtrip(x, codecs...) =
    GeoZL.decompress(eltype(x), GeoZL.compress(x, GeoZL.chain(codecs...)), size(x)...)

# The message of the ArgumentError that f throws.
message(f) = try f(); "" catch e; e isa ArgumentError ? e.msg : rethrow() end

@testset "round trips" begin
    for (T, make) in cases
        x = make(base)
        @test roundtrip(x, Zstd()) == x
        @test roundtrip(x, Planar(), Zigzag(), Pfor()) == x
        @test roundtrip(x, Med(), Zigzag(), Transpose(), Entropy()) == x
    end
    # Float bits, not values: -0.0 and every NaN payload are samples too.
    x = cases[Float32](base)
    x[1] = -0.0f0
    back = roundtrip(x, Planar(), Zigzag(), Transpose(), Entropy())
    @test reinterpret(UInt32, back) == reinterpret(UInt32, x)
end

@testset "raw bytes" begin
    x = cases[Int16](base)
    frame = GeoZL.compress(x, GeoZL.chain(Planar(), Zigzag(), Pfor()))
    bytes = GeoZL.decompress(frame)
    @test bytes isa Vector{UInt8}
    @test bytes == reinterpret(UInt8, vec(x))
    @test GeoZL.decompress(Int16, frame, (40, 24)) == x
    @test GeoZL.decompress(Int16, frame) == vec(x)
end

@testset "frames own only their bytes" begin
    x = cases[UInt16](smooth(256, 256, 0.0, 0.01))
    frame = GeoZL.compress(x, GeoZL.chain(Planar(), Zigzag(), Pfor()))
    @test length(frame) < sizeof(x) ÷ 4
    # Not the compress bound the frame was written into.
    @test Base.summarysize(frame) == Base.summarysize(Vector{UInt8}(undef, length(frame)))
end

@testset "empty frames" begin
    for x in (Array{Int16}(undef, 8, 0), Array{Int16}(undef, 0, 8))
        frame = GeoZL.compress(x, GeoZL.chain(Planar(), Zigzag(), Zstd()))
        @test isempty(GeoZL.decompress(frame; max_output_size = 0))
        @test isempty(GeoZL.decompress(frame; verify = false))
        @test GeoZL.decompress(Int16, frame, size(x)...) == x
    end
end

@testset "layout" begin
    x = cases[UInt16](smooth(48, 32, 0.0, 1.0))
    cube = reshape(cases[UInt16](smooth(16, 36, 0.0, 1.0)), 16, 12, 3)
    frame(x, first) = GeoZL.compress(x, GeoZL.chain(first, Zigzag(), Zstd()))
    # A row that holds a whole band has the previous band above it.
    bands = reshape(cube, 16 * 12, 3)
    @test frame(cube, Planar(axis = 3)) == frame(bands, Planar())
    @test frame(cube, Delta()) == frame(reshape(cube, 16, 36), Delta(axis = 1))
    @test frame(cube, Planar()) != frame(cube, Planar(axis = 3))
    @test_throws ArgumentError frame(bands, Planar(axis = 3))
    @test_throws ArgumentError frame(vec(cube), Planar())

    # One chain serves tiles of different shapes and types.
    chain = GeoZL.chain(Planar(), Zigzag(), Transpose(), Zstd())
    for tile in (x, cube, Float32.(x))
        @test GeoZL.decompress(eltype(tile), GeoZL.compress(tile, chain), size(tile)...) == tile
    end

    # A view or a transpose is copied to dense samples first.
    @test roundtrip(view(x, 1:16, :), Planar(), Zigzag(), Pfor()) == x[1:16, :]
    @test roundtrip(permutedims(x), Planar(), Zigzag(), Pfor()) == permutedims(x)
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
    for code in ("Nodata()", "Nodata(-9999)", "QuantLinear(2)", "QuantLinear(0.1)", "QuantLog(\"1%\")",
                 "QuantSqrt(1)", "QuantSqrt(1; a = 4, b = 1)", "Tokenize()", "Delta()",
                 "Delta(axis = 2)", "Planar()", "Planar(axis = 3)", "Med()", "Average()",
                 "WpStatic()", "Zigzag()", "Transpose()", "Entropy()", "Zstd()", "FieldLz()",
                 "Categorical()", "Sparse()", "Pfor()", "Lanes()", "EcL1C(rmse = 20)",
                 "EcL2A(rmse = 20)", "EcLandsatL1(rmse = 20)", "EcLandsatL2(rmse = 20)")
        @test repr(eval(Meta.parse(code))) == code
    end
    chain = GeoZL.chain(Nodata(NaN32), Planar(axis = 2), Zigzag(), Pfor())
    @test chain == GeoZL.chain(Nodata(), Planar(), Zigzag(), Pfor())
    @test repr(chain) == "GeoZL.chain(Nodata(), Planar(), Zigzag(), Pfor())"
    # A name that the session did not bring in prints with its module.
    @test sprint(show, Planar(); context = :module => Base) == "GeoZL.Planar()"

    @test occursin("no codecs", message(() -> GeoZL.chain()))
    @test occursin("cannot end with Zigzag", message(() -> GeoZL.chain(Planar(), Zigzag())))
    @test occursin("Zstd ends a chain", message(() -> GeoZL.chain(Zstd(), Pfor())))
    @test occursin("goes first", message(() -> GeoZL.chain(Planar(), QuantLinear(2), Zstd())))
    @test occursin("positive number", message(() -> GeoZL.chain(QuantLinear(-1), Zstd())))
    @test occursin("such as Planar()", message(() -> GeoZL.chain(Planar, Zigzag(), Pfor())))
end

@testset "element types" begin
    # The codecs that only move bits take any primitive element of 1, 2, 4 or 8
    # bytes but a pointer, and complex numbers of them, as Python takes any native
    # dtype.
    store = GeoZL.chain(Zstd())
    flags = [isodd(i + j) for i in 1:16, j in 1:8]
    @test roundtrip(flags, Zstd()) == flags
    z = ComplexF32[complex(i, -j) for i in 1:16, j in 1:8]
    @test roundtrip(z, Planar(), Zigzag(), Transpose(), Entropy()) == z
    c = Char['a' + (i + j) % 26 for i in 1:16, j in 1:8]
    @test roundtrip(c, Zstd()) == c
    w = [reinterpret(Word32, UInt32(i * j)) for i in 1:16, j in 1:8]
    @test roundtrip(w, Planar(), Zigzag(), Transpose(), Entropy()) == w
    h = ComplexF16[complex(i, j) for i in 1:16, j in 1:8]
    @test roundtrip(h, Zstd()) == h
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
    @test message(() -> GeoZL.compress(z, GeoZL.chain(QuantLinear(1), Zstd()))) ==
          "QuantLinear does not take ComplexF32 samples"
    @test_throws ArgumentError GeoZL.compress(flags, GeoZL.chain(Nodata(0), Zstd()))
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
    marked(x, value) = GeoZL.compress(x, GeoZL.chain(Nodata(value), Zstd()))
    for bad in (π, Inf, 1.5, -1)
        @test_throws ArgumentError marked(t, bad)
    end
    @test message(() -> marked(t, NaN)) == "a uint16 tile has no NaN, so nodata needs a value"
    @test message(() -> marked(t, 70000)) == "nodata 70000 does not fit uint16"
    @test message(() -> marked(Float16.(t .÷ 2), -1)) ==
          "a half float carries no sentinel, NaN still works on one"
    frame = GeoZL.compress(t, GeoZL.chain(Zstd()))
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
                   message(() -> GeoZL.compress(Float32.(tile), GeoZL.chain(Entropy()))))
    @test_throws ArgumentError GeoZL.compress(fill(missing, 8, 8), GeoZL.chain(Nodata(0), Zstd()))
    with_missing = Union{Missing,UInt8}[missing, 1]
    @test_throws ArgumentError GeoZL.compress(with_missing, GeoZL.chain(Nodata(-1), Zstd()))
    frame = GeoZL.compress(tile, GeoZL.chain(Planar(), Zigzag(), Pfor()))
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
    @test_throws ArgumentError GeoZL.decompress(Float32, GeoZL.compress(tile[1:3], GeoZL.chain(Zstd())))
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
    frame = GeoZL.compress(ones(UInt8, 300), GeoZL.chain(Zstd()))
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
    f = GeoZL.compress(UInt8[1, 2, 3, 4], GeoZL.chain(Zstd()))
    @test_throws ArgumentError GeoZL.decompress(UInt8, f, 2^62 + 1, 4)
    empty = GeoZL.compress(UInt8[], GeoZL.chain(Zstd()))
    @test_throws ArgumentError GeoZL.decompress(UInt8, empty, 2^32, 2^32)
end

@testset "bounded error" begin
    rest = (Planar(), Zigzag(), Transpose(), Entropy())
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
    frame = GeoZL.compress(x, GeoZL.chain(Nodata(-9999), Planar(), Zigzag(), Pfor()))
    back = GeoZL.decompress(Int16, frame, size(x)...; nodata = -9999)
    @test isequal(back, x)
    @test GeoZL.decompress(Int16, frame, size(x)...)[[5, 77, 1200]] == fill(Int16(-9999), 3)
    @test occursin("Put Nodata(value) in the chain", message(() -> GeoZL.compress(x, GeoZL.chain(Zstd()))))

    # The eltype allows missing but no sample is, so no sentinel is needed.
    full = Union{Missing,Int16}[1 2; 3 4]
    back = GeoZL.decompress(Int16, GeoZL.compress(full, GeoZL.chain(Zstd())), 2, 2)
    @test back == full

    # Lossless keeps every NaN payload; a lossy frame writes them all back as
    # the first.
    f = smooth(40, 30, 0.0, 1.0)
    f[2] = NaN
    f[300] = reinterpret(Float64, 0x7FF00000000007A2)
    back = roundtrip(f, Planar(), Zigzag(), Transpose(), Entropy())
    @test reinterpret(UInt64, back) == reinterpret(UInt64, f)
    chain = GeoZL.chain(QuantLinear(0.01), Planar(), Zigzag(), Transpose(), Entropy())
    # A chain keeps the NaN of every tile, also after a clean one.
    for tile in (smooth(40, 30, 0.0, 1.0), f)
        lossy = GeoZL.decompress(Float64, GeoZL.compress(tile, chain), size(tile)...)
        @test findall(isnan, lossy) == findall(isnan, tile)
    end

    m = Union{Missing,Float32}[v for v in Float32.(smooth(20, 20, 0.0, 100.0))]
    m[[3, 50]] .= missing
    back = GeoZL.decompress(Float32, GeoZL.compress(m, GeoZL.chain(Zstd())), 20, 20; nodata = NaN)
    @test findall(ismissing, back) == findall(ismissing, m)

    half = GeoZL.compress(fill(Float16(1), 8, 8), GeoZL.chain(Zstd()))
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
               "GeoZL.chain(Planar(), Zigzag(), Pfor())", "GeoZL.chain(Planar(), Zigzag(), Lanes())"])
    @test length(GeoZL.compress(x, p[1].chain)) == p[1].bytes
    @test (p.dims, p.dtype, p.raw_bytes, p.reps) == ((64, 48), "uint16", 6144, 1)
    @test length(GeoZL.profile(x; full = true, reps = 1)) > length(p)

    lines = split(sprint(show, MIME"text/plain"(), p), '\n')
    @test lines[1:6] == ["input", "  dims     (64, 48)  [columns, rows]",
                         "  dtype    uint16  [2 bytes/sample]", "  raw      0.01 MB",
                         "  profile  1 rep", ""]
    @test occursin(r"^chain +ratio  enc MB/s  dec MB/s  shan%  gpu$", lines[7])
    @test any(contains(r"^Planar\(\), Zigzag\(\), Pfor\(\) .* yes$"), lines)
    # Every chain starts with nodata and error, so only the title has them.
    lossy = GeoZL.profile(x; error = 2, nodata = 0, reps = 1)
    @test all(r -> r.chain.codecs[1:2] == (Nodata(0), QuantLinear(2)), lossy)
    lines = split(sprint(show, MIME"text/plain"(), lossy), '\n')
    @test startswith(lines[7], "chain  Nodata(0), QuantLinear(2), ... ")
    @test any(startswith("Planar(), Zigzag(), Zstd() "), lines)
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
    chain = GeoZL.chain(Planar(), Zigzag(), Pfor())
    vectors = [[1, 2, 3], [-5, 7], [typemax(Int32)]]
    frame = GeoZL.compress(x, chain; coeffs = vectors)
    @test GeoZL.coeffs(frame) == vectors
    @test GeoZL.coeffs(frame) isa Vector{Vector{Int32}}
    @test GeoZL.decompress(UInt16, frame, size(x)...) == x
    @test GeoZL.coeffs(GeoZL.compress(x, chain)) === nothing
    @test GeoZL.compress(x, chain; coeffs = ([1, 2, 3], [-5, 7], [typemax(Int32)])) == frame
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

# The chain as Python writes it, where an axis counts back from the last one.
python_chain(chain) = replace(repr(chain), "GeoZL." => "", "axis = " => "axis=-", ";" => ",")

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
            (cases[UInt16](smooth(64, 48, 0.0, 0.06)), GeoZL.chain(Planar(), Zigzag(), Pfor())),
            (cube, GeoZL.chain(Planar(), Zigzag(), Lanes())),
            (cube, GeoZL.chain(Planar(axis = 3), Zigzag(), Pfor())),
            (cube, GeoZL.chain(Delta(), Zigzag(), Entropy())),
            (cube, GeoZL.chain(Delta(axis = 3), Med(), Zigzag(), Zstd())),
            (vec(cube), GeoZL.chain(Delta(), Zigzag(), FieldLz())),
            (cases[UInt8](smooth(40, 40, 0.0, 1.0)), GeoZL.chain(Tokenize(), Categorical())),
            (float, GeoZL.chain(QuantLinear(0.1), Average(), Zigzag(), Transpose(), Entropy())),
            (Float64.(float), GeoZL.chain(QuantLog("1%"), WpStatic(), Zigzag(), Transpose(), Zstd())),
            (float, GeoZL.chain(QuantSqrt(1; a = 4, b = 1), Planar(), Zigzag(), Sparse())),
            (withmissing, GeoZL.chain(Nodata(-9999), Planar(), Zigzag(), Pfor())),
            (holes, GeoZL.chain(Planar(), Zigzag(), Transpose(), Entropy())),
            (holes, GeoZL.chain(Nodata(), QuantLinear(0.01), Planar(), Zigzag(), Zstd())),
            (Float16.(smooth(16, 16, -3.0, 3.0)), GeoZL.chain(Zstd())),
            ([isodd(i + j) for i in 1:16, j in 1:8], GeoZL.chain(Zstd())),
            (ComplexF32[complex(i, -j) for i in 1:16, j in 1:8],
             GeoZL.chain(Planar(), Zigzag(), Transpose(), Entropy())),
            (Array{UInt16}(undef, 0, 8), GeoZL.chain(Zstd())),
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
        frame = GeoZL.compress(tile, GeoZL.chain(Planar(), Zigzag(), Pfor()))
        flipped = copy(frame)
        flipped[end-4] ⊻= 0x01
        julia = [
            outcome(() -> GeoZL.chain(Planar(), Zigzag())),
            outcome(() -> GeoZL.compress(Float32.(tile), GeoZL.chain(Entropy()))),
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
        outcome(lambda: geozl.chain(Planar(), Zigzag()))
        outcome(lambda: geozl.compress(np.float32(t), geozl.chain(Entropy())))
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
                print(r['bytes'], int(r['gpu']), r['chain'])
            """)
            @test ["$(r.bytes) $(Int(r.gpu)) $(python_chain(r.chain))" for r in p] ==
                  split(chomp(out), '\n')
        end
    end

    @testset "typed reads match Python" begin
        for x in (Int64[typemin(Int64), typemax(Int64), 0, -1, 2^53 + 1, -(2^53 + 1), 2^62],
                  UInt64[0, typemax(UInt64), UInt64(2)^63, UInt64(2)^53 + 1, typemax(UInt64) - 1])
            for chain in (GeoZL.chain(Zstd()), GeoZL.chain(Delta(), Zigzag(), Transpose(), Entropy()))
                frame = GeoZL.compress(x, chain)
                out = python("""
                f = open($(pyfile(frame)), 'rb').read()
                print(*geozl.decompress(f).view('$(numpy_name(eltype(x)))').tolist())
                """)
                @test GeoZL.decompress(eltype(x), frame) == parse.(eltype(x), split(out)) == x
            end
        end
        frame = GeoZL.compress(collect(UInt8, 0:255), GeoZL.chain(Zstd()))
        out = python("""
        f = open($(pyfile(frame)), 'rb').read()
        print(*geozl.decompress(f).view(np.bool_).tolist())
        """)
        @test GeoZL.decompress(Bool, frame) == (split(out) .== "True")
    end
end
