# GMRT headers: a "key : value" header (<file>.hdr) or a "key = value" ASCII
# header (<file>.ahdr), and SPOTLIGHT beam headers, which are like the ASCII
# header, with a table of the beams' coordinates. Frequencies are in MHz, and
# the derived fields :fl, :fh, :bw and :istdatetime are added. The fields of the
# last two are listed in the order in which they are saved.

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
    ("Frequency Ch. 0  (Hz)", :f0, :float),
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
    ("No. of PC Baselines", :nbaselines, :nint),
    ("Total No. of Beams", :nbeams, :nint),
    ("Total No. of Beams/host", :nbeamsperhost, :nint),
    ("Date", :istdate, :str),
    ("IST Time", :isttime, :str),
]

# The columns of the table of beams.
const BEAM = (:ra, :dec, :bmidx, :bmsubidx)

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
# extras. Text keeps its trailing spaces, so that it can be saved as it was, but
# for the date and time, as :istdatetime is built from them.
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
        f === nothing && continue
        _, key, kind = f
        freetext = kind == :str && key ∉ (:istdate, :isttime)
        h[key] = convert(kind, freetext ? lstrip(parts[2]) : strip(parts[2]), label)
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

# A bandwidth that the header gives need not be nf × |df|, and is kept.
function addband!(h)
    f0, df, nf = h[:f0], h[:df], h[:nf]
    width = abs(df)
    bw = nf * width
    get!(h, :bw, bw)
    if df < 0
        h[:fh], h[:df], h[:fl] = f0, width, f0 - bw + 0.5width
    else
        h[:fl], h[:fh] = f0, f0 + bw - 0.5width
    end
    return h
end

function adddatetime!(h)
    date, time = h[:istdate], h[:isttime]
    # Drop the last three digits of the seconds, if they have more than three.
    dot = findfirst('.', time)
    clock = dot !== nothing && length(time) - dot > 3 ? time[1:(end - 3)] : time
    h[:istdatetime] = "$date $clock"
    return h
end

function split3(s)
    p = strip.(split(s, ':'))
    length(p) == 3 || throw(ArgumentError("coords: invalid coordinates `$s`"))
    return p
end

# The one ':' with whitespace on both sides, or a last one with it before, as in
# "key :"; nothing if none or several.
function colon(line)
    found = findall(r"(?<=\s):(?=\s)", line)
    isempty(found) && return endswith(line, r"\s:") ? lastindex(line) : nothing
    return length(found) == 1 ? first(only(found)) : nothing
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
    # Hz to MHz.
    for key in (:f0, :df)
        h[key] = h[key] / 1.0e6
    end
    addband!(h)
    # The beam coordinates follow two extra lines.
    beams = OrderedDict{Symbol, Float64}[]
    for line in extras[3:end]
        fields = split(line)
        length(fields) == 4 || throw(ArgumentError("coords: invalid beam coordinates `$line`"))
        push!(
            beams, OrderedDict(
                name => num(Float64, field, String(name)) for (name, field) in zip(BEAM, fields)
            )
        )
    end
    h[:coords] = isempty(beams) ? OrderedDict{Symbol, Float64}() : copy(beams[end])
    h[:beams] = beams
    return adddatetime!(h)
end

"""
    loadgmrthdr(f)

Load a GMRT "key : value" header (`<file>.hdr`), as an `OrderedDict`. The
sampling time `:dt` is in microseconds, unlike in [`loadgmrtahdr`](@ref).
`:isttime` holds the header's "UTC" field as it is, so `:istdatetime` is in the
time zone of that field.
"""
loadgmrthdr(f::AbstractString) = parsegmrthdr(read(f, String))

"""
    loadgmrtahdr(f)

Load a GMRT "key = value" ASCII header (`<file>.ahdr`), as an `OrderedDict`.
The sampling time `:dt` is in seconds. Lines that are not known are skipped, and
so are not saved.
"""
loadgmrtahdr(f::AbstractString) = parsegmrtahdr(read(f, String))

"""
    loadspotlight(f)

Load a SPOTLIGHT beam header, as an `OrderedDict`. `:beams` holds the `:ra`,
`:dec`, `:bmidx` and `:bmsubidx` of every beam, and `:coords` those of the last
one. The sampling time `:dt` is in microseconds.
"""
loadspotlight(f::AbstractString) = parsespotlight(read(f, String))

unsupported(what) = throw(ArgumentError("saving $what is not supported yet"))

"""Not supported yet: always throws an `ArgumentError`."""
savegmrthdr(f, meta) = unsupported("GMRT headers")

# Saving "key = value" headers.

# Write the file at `path` with `f(io)`, atomically: to a temporary file next
# to it, renamed over `path` once complete. On any error, nothing is left. A
# link is followed, and an existing file must be writable, and keeps its mode.
function atomically(f, path::AbstractString)
    if ispath(path) && !isfile(path)
        # A device or a pipe cannot be replaced. A directory is an error.
        open(f, path, "w")
        return nothing
    end
    exists = isfile(path)
    # A rename would replace even a file that may not be written.
    exists && close(open(path, "r+"))
    target = path
    for _ in 1:40  # As in Linux; ends a loop of links.
        islink(target) || break
        target = joinpath(dirname(target), readlink(target))
    end
    tmp = tempname(dirname(abspath(target)); cleanup = false)
    try
        open(tmp, "w") do io
            exists && chmod(tmp, filemode(path) & 0o7777)
            f(io)
        end
        # Not `mv`, which first deletes what is there, even a directory.
        Base.Filesystem.rename(tmp, target)
    catch
        rm(tmp; force = true)
        rethrow()
    end
    return nothing
end

wrongtype(key) = throw(ArgumentError("$key: wrong type"))

# A finite real number.
function finite(h, key)
    v = h[key]
    (v isa Real && !(v isa Bool)) || wrongtype(key)
    isfinite(v) || throw(ArgumentError("$key: not finite"))
    return Float64(v)
end

# The channel width with its sign, which is negative if channel 0 is the top of
# the band.
function signedwidth(h)
    df, f0 = finite(h, :df), finite(h, :f0)
    df < 0 && return df
    haskey(h, :fl) && finite(h, :fl) == f0 && return df
    haskey(h, :fh) && finite(h, :fh) == f0 && return -df
    haskey(h, :fl) && haskey(h, :fh) && throw(ArgumentError("f0: is neither fl nor fh"))
    return df
end

# The text of one field. `dtscale` converts :dt to microseconds.
function fieldtext(h, key, kind, dtscale)
    v = h[key]
    kind in (:nint, :nfloat) && v === nothing && return "NA"
    if kind == :str
        v isa AbstractString || wrongtype(key)
        return String(v)
    elseif kind in (:int, :nint)
        (v isa Integer && !(v isa Bool)) || wrongtype(key)
        # SPOTLIGHT's tools write a space after this number only.
        return key == :nbeams ? "$v " : string(v)
    elseif kind in (:float, :nfloat)
        x = finite(h, key)
        key == :pfbtaps && return isinteger(x) ? string(Int(x)) : string(x)
        key == :dt && return @sprintf("%.2f", x * dtscale)
        key == :f0 && return @sprintf("%f", x * 1.0e6)
        key == :df && return @sprintf("%f", signedwidth(h) * 1.0e6)
        return @sprintf("%f", x)
    elseif kind == :bool
        v isa Bool || wrongtype(key)
        return v ? "ON " : "OFF "
    elseif kind == :strs
        (v isa AbstractVector && all(x -> x isa AbstractString, v)) || wrongtype(key)
        for x in v
            split(x) == [x] || throw(ArgumentError("$key: invalid antenna `$x`"))
        end
        return join(x * " " for x in v)
    elseif kind == :mask
        (v isa AbstractVector && all(x -> x isa Bool, v)) || wrongtype(key)
        1 ≤ length(v) ≤ 64 || throw(ArgumentError("$key: invalid antenna mask"))
        return "0x" * string(foldl((m, b) -> m << 1 | b, v; init = UInt64(0)); base = 16)
    end
    throw(ArgumentError("unknown field kind $kind"))
end

function putfield!(io, h, (label, key, kind), dtscale)
    haskey(h, key) || return
    text = fieldtext(h, key, kind, dtscale)
    # Such a line could not be loaded.
    any(in("=\r\n"), text) && throw(ArgumentError("$key: has a `=` or a line break"))
    println(io, rpad(label, 27), "= ", text)
    return
end

function beamtext(beam)
    for key in BEAM
        haskey(beam, key) || throw(ArgumentError("beams: missing `$key`"))
        x = finite(beam, key)
        key in (:bmidx, :bmsubidx) && !(isinteger(x) && abs(x) ≤ 1.0e9) &&
            throw(ArgumentError("beams: `$key` is not an index"))
    end
    ra, dec = finite(beam, :ra), finite(beam, :dec)
    bmidx, bmsubidx = Int(beam[:bmidx]), Int(beam[:bmsubidx])
    line = @sprintf("%15.10f %15.10f      %3d         %3d", ra, dec, bmidx, bmsubidx)
    # Only the leading space tells a beam from a "key = value" line.
    startswith(line, ' ') || throw(ArgumentError("beams: `ra` is out of range"))
    return line
end

"""
    formatgmrtahdr(meta)

The text of a GMRT "key = value" ASCII header; see [`savegmrtahdr`](@ref).
"""
function formatgmrtahdr(meta)
    what = "GMRT ASCII header"
    require(meta, what)
    requirestr(meta, :istdate, what)
    requirestr(meta, :isttime, what)
    return sprint() do io
        foreach(field -> putfield!(io, meta, field, 1.0e6), AHDR)
    end
end

"""
    formatspotlight(meta)

The text of a SPOTLIGHT beam header; see [`savespotlight`](@ref).
"""
function formatspotlight(meta)
    what = "SPOTLIGHT header"
    require(meta, what)
    requirestr(meta, :istdate, what)
    requirestr(meta, :isttime, what)
    get(meta, :nbeams, nothing) isa Integer || throw(ArgumentError("$what: missing `nbeams`"))
    beams = get(meta, :beams) do
        coords = get(meta, :coords, ())
        isempty(coords) ? [] : [coords]
    end
    return sprint() do io
        for field in SPOTLIGHT
            if field[2] == :nbaselines
                println(io, "## -------------------------------------------------------")
            elseif field[2] == :istdate
                println(io, "## -         RA             DEC   BM-Idx   BM-SubIdx")
                foreach(beam -> println(io, beamtext(beam)), beams)
            end
            putfield!(io, meta, field, 1)
        end
    end
end

"""
    savegmrtahdr(f, meta)

Save a GMRT "key = value" ASCII header, with the keys and units of
[`loadgmrtahdr`](@ref). `:f0`, `:df`, `:nf`, `:dt`, `:nbits`, `:istdate` and
`:isttime` are required, and other fields are left out if they are missing.
Channel 0 is the highest if `:f0` equals `:fh` or `:df` is negative, else the
lowest. Throws an `ArgumentError`, before touching `f`, if a value cannot be
saved, such as text with a `=` or a line break.
"""
savegmrtahdr(f::AbstractString, meta) = (s = formatgmrtahdr(meta); atomically(io -> write(io, s), f))

"""
    savespotlight(f, meta)

Save a SPOTLIGHT beam header, with the keys and units of
[`loadspotlight`](@ref). `:nbeams` is required, besides the fields that
[`savegmrtahdr`](@ref) requires, and the same rules apply. Without `:beams`, the
single beam in `:coords` is saved.
"""
savespotlight(f::AbstractString, meta) = (s = formatspotlight(meta); atomically(io -> write(io, s), f))
