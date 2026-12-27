"""
    GeoZLError(code, message)

Raised when the GeoZL library refuses a tile or a frame. `code` is the ZL error
code as an `Int`, or `nothing` when the refusal has none.
"""
struct GeoZLError <: Exception
    code::Union{Nothing,Int}
    message::String
end

Base.showerror(io::IO, e::GeoZLError) = print(io, "GeoZLError: ", e.message)

# Codes 21 and 30 mean an invalid request here, not a corrupt frame.
const _INVALID_CODES = (21, 30)

_refusal(code::Integer, message::AbstractString) =
    code in _INVALID_CODES ? ArgumentError(message) : GeoZLError(code, message)
