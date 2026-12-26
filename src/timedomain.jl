# Methods on TimeDomainRadioData's containers.

"""
    loadgmrt(DynamicSpectrum, f; header = :hdr)

Load GMRT raw data as a `DynamicSpectrum`. Its start time is the header's MJD
(`:mjdi`), which only `.hdr` headers have: from an `.ahdr` header, it is
`NaN`.
"""
function loadgmrt(::Type{DynamicSpectrum}, f::AbstractString; header::Symbol = :hdr)
    meta, data = loadgmrt(f; header)
    # The header gives the channel width as positive, and the first channel
    # as its highest frequency when the band is inverted.
    descending = meta[:fh] == meta[:f0] && meta[:fl] != meta[:f0]
    foff = descending ? -meta[:df] : meta[:df]
    # .hdr headers give the sampling time in μs, .ahdr headers in seconds.
    tsamp = header == :hdr ? meta[:dt] * 1.0e-6 : meta[:dt]
    info = ObservationInfo(;
        source = String(get(meta, :source, "")),
        telescope = "GMRT",
        nbits = Int(meta[:nbits]),
        extras = Dict{Symbol, Any}(meta),
    )
    return DynamicSpectrum(
        data, meta[:f0], foff, tsamp, Float64(get(meta, :mjdi, NaN)),
        Float64(something(get(meta, :dm, 0.0), 0.0)), info,
    )
end
