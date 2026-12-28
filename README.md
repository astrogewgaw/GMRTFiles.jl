<div align="center">
<h1><code>GMRTFiles.jl</code></h1>
<h4><i>I/O for GMRT raw data and headers, and SPOTLIGHT beam headers, in Julia.</i></h4>
<br/>

![License][license]
![GitHub Stars][stars]
[![Gitmoji Badge][gitmoji_badge]][gitmoji]
[![CI][ci_badge]][ci]
[![Coverage][coverage_badge]][coverage]
[![Code Style: Blue][blue_badge]][blue]
[![Code Style: Runic][runic_badge]][runic]

<br/>
</div>

<div align="justify">

This package reads the raw filterbank data of the [**GMRT**][gmrt], with their headers, and the beam headers of **`SPOTLIGHT`**, in pure Julia. It also writes GMRT ASCII headers and `SPOTLIGHT` beam headers:

| File              | Contents                                        | Functions                       |
|:----------------- |:----------------------------------------------- |:------------------------------- |
| `<file>.hdr`      | a GMRT `key : value` header                     | `loadgmrthdr`                   |
| `<file>.ahdr`     | a GMRT `key = value` ASCII header               | `loadgmrtahdr`, `savegmrtahdr`  |
| `<file>`          | GMRT raw data, with either header beside it     | `loadgmrt`                      |
| beam headers      | `SPOTLIGHT` beam headers, with the beams' coordinates | `loadspotlight`, `savespotlight` |

Loading a header and saving it gives a byte-identical file, except that lines that are not known are not kept. Saving the other two is not supported yet: `savegmrthdr` and `savegmrt` throw an `ArgumentError`.

Install it by typing and running:

```bash
] add GMRTFiles
```

in the Julia REPL.

## Usage

```julia
using GMRTFiles

meta = loadgmrthdr("obs.raw.hdr")                 # an OrderedDict of the header's fields
meta, data = loadgmrt("obs.raw"; header = :hdr)   # data: an nchans × nsamples matrix
beam = loadspotlight("BM0.raw.hdr")               # beam[:beams] holds every beam's coordinates
savespotlight("copy.raw.hdr", beam)
```

Frequencies, channel widths and bandwidths are in MHz, and the derived fields `:fl`, `:fh` (the lowest and highest frequencies), `:bw` (the bandwidth) and `:istdatetime` are added. Raw data are read as 8, 16, 32 or 64-bit samples, as the header says.

The sampling time `:dt` is in microseconds from a `.hdr` file or a `SPOTLIGHT` header, but in **seconds** from an `.ahdr` file. The `:isttime` and `:istdatetime` of a `.hdr` file come from its `UTC` line, despite their names.

## TimeDomainRadioData

Raw data also load into a `DynamicSpectrum` of [**`TimeDomainRadioData.jl`**][tdd]:

```julia
using GMRTFiles, TimeDomainRadioData

ds = loadgmrt(DynamicSpectrum, "obs.raw"; header = :hdr)
```

</div>

[gmrt]: http://www.gmrt.ncra.tifr.res.in
[tdd]: https://github.com/astrogewgaw/TimeDomainRadioData.jl
[gitmoji]: https://gitmoji.dev
[gitmoji_badge]: https://img.shields.io/badge/gitmoji-%20😜%20😍-FFDD67.svg?style=for-the-badge
[stars]: https://img.shields.io/github/stars/astrogewgaw/GMRTFiles.jl?style=for-the-badge
[license]: https://img.shields.io/github/license/astrogewgaw/GMRTFiles.jl?style=for-the-badge
[ci]: https://github.com/astrogewgaw/GMRTFiles.jl/actions/workflows/CI.yml
[ci_badge]: https://img.shields.io/github/actions/workflow/status/astrogewgaw/GMRTFiles.jl/CI.yml?branch=main&label=CI&style=for-the-badge
[coverage]: https://codecov.io/gh/astrogewgaw/GMRTFiles.jl
[coverage_badge]: https://img.shields.io/codecov/c/github/astrogewgaw/GMRTFiles.jl?style=for-the-badge
[blue]: https://github.com/JuliaDiff/BlueStyle
[blue_badge]: https://img.shields.io/badge/code%20style-blue-4495d1.svg?style=for-the-badge
[runic]: https://github.com/fredrikekre/Runic.jl
[runic_badge]: https://img.shields.io/badge/code_style-%E1%9A%B1%E1%9A%A2%E1%9A%BE%E1%9B%81%E1%9A%B2-black?style=for-the-badge
