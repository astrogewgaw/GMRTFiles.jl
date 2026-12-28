# GMRT raw filterbank data: sample-major (for each sample, every channel),
# little-endian, described by a header next to it.

const RAWTYPES = Dict(8 => UInt8, 16 => UInt16, 32 => Float32, 64 => Float64)

"""
    loadgmrt(f; header = :hdr)

Load GMRT raw data and its header, `f.hdr` (`header = :hdr`) or `f.ahdr`
(`header = :ahdr`): the header (see [`loadgmrthdr`](@ref) and
[`loadgmrtahdr`](@ref)), and the data, an `nchans × nsamples` matrix.
"""
function loadgmrt(f::AbstractString; header::Symbol = :hdr)
    header ∈ (:hdr, :ahdr) || throw(ArgumentError("header must be :hdr or :ahdr"))
    meta = header == :hdr ? loadgmrthdr(f * ".hdr") : loadgmrtahdr(f * ".ahdr")
    nf = get(meta, :nf, 0)
    (nf isa Integer && nf > 0) || throw(ArgumentError("nf is missing or not positive"))
    nbits = meta[:nbits]
    T = get(RAWTYPES, nbits, nothing)
    T === nothing && throw(ArgumentError("GMRT raw data with nbits = $nbits is not supported"))
    bytes = read(f)
    # Widened, as a damaged header's nf can overflow.
    length(bytes) % widemul(nf, sizeof(T)) == 0 || throw(EOFError())
    return meta, reshape(ltoh.(collect(reinterpret(T, bytes))), nf, :)
end

"""Not supported yet: always throws an `ArgumentError`."""
savegmrt(f, meta, data; header::Symbol = :hdr) = unsupported("GMRT raw data")
