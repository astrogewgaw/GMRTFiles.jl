module GMRTFiles

using OrderedCollections: OrderedDict
using Printf: @sprintf
using TimeDomainRadioData: DynamicSpectrum, ObservationInfo

export loadgmrthdr
export loadgmrtahdr
export loadgmrt
export loadspotlight
export savegmrthdr
export savegmrtahdr
export savegmrt
export savespotlight

include("headers.jl")
include("raw.jl")
include("timedomain.jl")

end
