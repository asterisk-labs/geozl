"""
    GeoZL

Julia bindings to libgeozl, the geospatial codec extensions for OpenZL.
[`GeoZL.chain`](@ref) lists the codecs that a tile goes through,
[`GeoZL.compress`](@ref) runs them and [`GeoZL.decompress`](@ref) reads the tile
back. [`GeoZL.profile`](@ref) tries the usual chains on a tile.
"""
module GeoZL

using Artifacts
using Downloads
using LazyArtifacts
using Libdl
using Printf

export GeoZLError

include("lib.jl")
include("error.jl")
include("codecs.jl")
include("openzl.jl")
include("chain.jl")
include("api.jl")
include("profile.jl")

end
