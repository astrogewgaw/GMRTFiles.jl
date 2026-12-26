# GMRT headers: a "key : value" header (<file>.hdr) or a "key = value" ASCII
# header (<file>.ahdr), and SPOTLIGHT beam headers, which are like the ASCII
# header, followed by the beam's coordinates. Frequencies are returned in
# MHz, and the derived fields :fl, :fh, :bw and :istdatetime are added.

# Each field: its label in the file, its key, and how its value is read.
const HDR = [
    ("Site", :site, :str),
    ("Observer", :observer, :str),
    ("Proposal", :proposal, :str),
    ("Array Mode", :beammode, :str),
    ("Observing Mode", :obsmode, :str),
    ("Date", :istdate, :str),
    ("Num Antennas", :nant, :int),
    ("Antenna List", :antlist, :str),
    ("Num Channels", :nf, :int),
    ("Channel width", :df, :float),
    ("Frequency Ch.1", :f0, :float),
    ("Num bits/sample", :nbits, :int),
    ("MJD", :mjdi, :float),
    ("UTC", :isttime, :str),
    ("Source", :source, :str),
    ("Coordinates", :coords, :str),
    ("Obs. Length", :obslen, :int),
    ("Bad Channels", :badchans, :str),
    ("Bit shift value", :bitshift, :int),
    ("Sampling Time", :dt, :float),
    ("Polarizations", :npol, :pol),
    ("Drift Rate", :driftrates, :floats),
]

const AHDR = [
    ("Header file", :fname, :str),
    ("Beam ID", :beamid, :int),
    ("Host ID", :hostid, :int),
    ("Host name", :hostname, :str),
    ("GTAC code", :gtaccode, :str),
    ("Observer", :observer, :str),
    ("GTAC title", :gtactitle, :str),
    ("Source", :source, :str),
    ("Source RA (Rad)", :ra, :float),
    ("Source DEC (Rad)", :dec, :float),
    ("Channels", :nf, :int),
    ("Bandwidth (MHz)", :bw, :float),
    ("Frequency Ch.1  (Hz)", :f0, :float),
    ("Channel width (Hz)", :df, :float),
    ("Sampling time  (uSec)", :dt, :float),
    ("Antenna mask pol1", :maskX, :mask),
    ("Antennas pol1", :antX, :strs),
    ("Antenna mask pol2", :maskY, :mask),
    ("Antennas pol2", :antY, :strs),
    ("Beam mode", :beammode, :str),
    ("No. of stokes", :npol, :int),
    ("Num bits/sample", :nbits, :int),
    ("De-Disperion DM", :dm, :nfloat),
    ("PFB", :pfb, :bool),
    ("PFB number of taps", :pfbtaps, :nfloat),
    ("WALSH", :walsh, :bool),
    ("Broad-band RFI Filter", :rfifilter, :bool),
    ("Date", :istdate, :str),
    ("IST Time", :isttime, :str),
]

const SPOTLIGHT = [
    ("Header file", :fname, :str),
    ("Beam ID", :beamid, :int),
    ("Host ID", :hostid, :int),
    ("Host name", :hostname, :str),
    ("GTAC code", :gtaccode, :str),
    ("Observer", :observer, :str),
    ("GTAC title", :gtactitle, :str),
    ("Source", :source, :str),
    ("Source RA (Rad)", :ra, :float),
    ("Source DEC (Rad)", :dec, :float),
    ("Channels", :nf, :int),
    ("Bandwidth (MHz)", :bw, :float),
    ("Channel width (Hz)", :df, :float),
    ("Frequency Ch. 0  (Hz)", :f0, :float),
    ("Sampling time  (uSec)", :dt, :float),
    ("Antennas pol1", :antX, :strs),
    ("Antennas pol2", :antY, :strs),
    ("Antenna mask pol1", :maskX, :mask),
    ("Antenna mask pol2", :maskY, :mask),
    ("Beam mode", :beammode, :str),
    ("No. of stokes", :npol, :int),
    ("Num bits/sample", :nbits, :int),
    ("De-Disperion DM", :dm, :nfloat),
    ("Total No. of Beams", :nbeams, :nint),
    ("No. of PC Baselines", :nbaselines, :nint),
    ("Total No. of Beams/host", :nbeamsperhost, :nint),
    ("Date", :istdate, :str),
    ("IST Time", :isttime, :str),
]

lookup(table, label) = (i = findfirst(f -> f[1] == label, table); i === nothing ? nothing : table[i])

function num(T, s, label)
    x = tryparse(T, strip(s))
    x === nothing && throw(ArgumentError("$label: cannot parse `$s`"))
    return x
end

"""An antenna mask (decimal, 0x, 0o or 0b) as bits, most significant first."""
function mask(s)
    t = lowercase(strip(s))
    base, digits = if startswith(t, "0x")
        16, t[3:end]
    elseif startswith(t, "0o")
        8, t[3:end]
    elseif startswith(t, "0b")
        2, t[3:end]
    else
        10, t
    end
    v = isempty(digits) || startswith(digits, ('+', '-')) ? nothing : tryparse(UInt64, digits; base)
    v === nothing && throw(ArgumentError("antenna mask: cannot parse `$s`"))
    v == 0 && return [false]
    return [c == '1' for c in string(v; base = 2)]
end

function convert(kind, value, label)
    kind == :str && return String(value)
    kind == :int && return num(Int64, value, label)
    kind == :float && return num(Float64, value, label)
    kind == :pol && return value == "Total I" ? 1 : 4
    kind == :floats && return [num(Float64, v, label) for v in split(value, ',')]
    kind == :bool && return value == "ON"
    kind == :nfloat && return value == "NA" ? nothing : num(Float64, value, label)
    kind == :nint && return value == "NA" ? nothing : num(Int64, value, label)
    kind == :strs && return String.(split(value))
    kind == :mask && return mask(value)
    throw(ArgumentError("unknown field kind $kind"))
end

# "key = value" lines. Lines that start with '#' or a space are returned as
# extras.
function parseequals(text, table, what)
    h = OrderedDict{Symbol, Any}()
    extras = String[]
    for line in eachline(IOBuffer(text))
        if startswith(line, '#') || startswith(line, ' ')
            push!(extras, line)
            continue
        end
        isempty(strip(line)) && continue
        parts = split(line, '=')
        length(parts) == 2 || throw(ArgumentError("$what: invalid line `$line`"))
        label = strip(parts[1])
        f = lookup(table, label)
        f === nothing || (h[f[2]] = convert(f[3], strip(parts[2]), label))
    end
    return h, extras
end

function require(h, what)
    isempty(h) && throw(ArgumentError("$what: failed to read header"))
    for key in (:f0, :df, :nf, :dt, :nbits)
        haskey(h, key) || throw(ArgumentError("$what: missing `$key`"))
    end
    return h
end

requirestr(h, key, what) =
    get(h, key, nothing) isa AbstractString || throw(ArgumentError("$what: missing `$key`"))

function addband!(h)
    f0, df, nf = h[:f0], h[:df], h[:nf]
    width = abs(df)
    bw = nf * width
    if df < 0
        h[:fh], h[:df], h[:bw], h[:fl] = f0, width, bw, f0 - bw + 0.5width
    else
        h[:fl], h[:bw], h[:fh] = f0, bw, f0 + bw - 0.5width
    end
    return h
end

function adddatetime!(h)
    date, time = h[:istdate], h[:isttime]
    # Drop the last three characters of the time (sub-millisecond digits).
    clock = length(time) ≥ 3 ? time[1:(end - 3)] : ""
    h[:istdatetime] = "$date $clock"
    return h
end

function split3(s)
    p = strip.(split(s, ':'))
    length(p) == 3 || throw(ArgumentError("coords: invalid coordinates `$s`"))
    return p
end

# The one ':' with whitespace on both sides; nothing if none or several.
function colon(line)
    found = nothing
    for i in 2:(length(line) - 1)
        if line[i] == ':' && isspace(line[i - 1]) && isspace(line[i + 1])
            found === nothing || return nothing
            found = i
        end
    end
    return found
end

"""
    parsegmrthdr(text)

Parse the text of a GMRT "key : value" header; see [`loadgmrthdr`](@ref).
"""
function parsegmrthdr(text::AbstractString)
    h = OrderedDict{Symbol, Any}()
    for line in eachline(IOBuffer(text))
        (startswith(line, '#') || isempty(strip(line))) && continue
        at = colon(line)
        at === nothing && throw(ArgumentError("GMRT header: invalid line `$line`"))
        label = strip(line[1:(at - 1)])
        f = lookup(HDR, label)
        f === nothing || (h[f[2]] = convert(f[3], strip(line[(at + 1):end]), label))
    end
    require(h, "GMRT header")
    requirestr(h, :coords, "GMRT header")
    parts = split(h[:coords], ',')
    length(parts) == 2 || throw(ArgumentError("coords: invalid coordinates `$(h[:coords])`"))
    r, d = split3(strip(parts[1])), split3(strip(parts[2]))
    h[:ra] = "$(r[1])h$(r[2])m$(r[3])s"
    h[:dec] = "$(d[1])d$(d[2])m$(d[3])s"
    h[:coords] = "$(h[:ra]) $(h[:dec])"
    h[:dt] = h[:dt] * 1.0e6
    addband!(h)
    return adddatetime!(h)
end

"""
    parsegmrtahdr(text)

Parse the text of a GMRT "key = value" ASCII header; see
[`loadgmrtahdr`](@ref).
"""
function parsegmrtahdr(text::AbstractString)
    what = "GMRT ASCII header"
    h, _ = parseequals(text, AHDR, what)
    require(h, what)
    requirestr(h, :istdate, what)
    requirestr(h, :isttime, what)
    # Hz and microseconds to MHz and seconds.
    for key in (:f0, :df, :dt)
        h[key] = h[key] * 1.0e-6
    end
    addband!(h)
    return adddatetime!(h)
end

"""
    parsespotlight(text)

Parse the text of a SPOTLIGHT beam header; see [`loadspotlight`](@ref).
"""
function parsespotlight(text::AbstractString)
    what = "SPOTLIGHT header"
    h, extras = parseequals(text, SPOTLIGHT, what)
    require(h, what)
    requirestr(h, :istdate, what)
    requirestr(h, :isttime, what)
    get(h, :nbeams, nothing) isa Integer || throw(ArgumentError("$what: missing `nbeams`"))
    addband!(h)
    # The beam coordinates follow two extra lines; the last line wins.
    coords = OrderedDict{Symbol, Float64}()
    for line in extras[3:end]
        fields = split(line)
        length(fields) == 4 || throw(ArgumentError("coords: invalid beam coordinates `$line`"))
        empty!(coords)
        for (name, field) in zip((:ra, :dec, :bmidx, :bmsubidx), fields)
            coords[name] = num(Float64, field, String(name))
        end
    end
    h[:coords] = coords
    return adddatetime!(h)
end

"""
    loadgmrthdr(f)

Load a GMRT "key : value" header (`<file>.hdr`), as an `OrderedDict`.
"""
loadgmrthdr(f::AbstractString) = parsegmrthdr(read(f, String))

"""
    loadgmrtahdr(f)

Load a GMRT "key = value" ASCII header (`<file>.ahdr`), as an `OrderedDict`.
"""
loadgmrtahdr(f::AbstractString) = parsegmrtahdr(read(f, String))

"""
    loadspotlight(f)

Load a SPOTLIGHT beam header, as an `OrderedDict`, with the beam's
coordinates in `:coords`.
"""
loadspotlight(f::AbstractString) = parsespotlight(read(f, String))

unsupported(what) = throw(ArgumentError("saving $what is not supported yet"))

"""Not supported yet: always throws an `ArgumentError`."""
savegmrthdr(f, meta) = unsupported("GMRT headers")
"""Not supported yet: always throws an `ArgumentError`."""
savegmrtahdr(f, meta) = unsupported("GMRT ASCII headers")
"""Not supported yet: always throws an `ArgumentError`."""
savespotlight(f, meta) = unsupported("SPOTLIGHT headers")
