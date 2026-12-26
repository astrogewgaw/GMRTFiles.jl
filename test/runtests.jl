using Aqua
using GMRTFiles
using Test

# Tests on real GMRT and SPOTLIGHT files will be added once real data are
# available.
@testset "GMRTFiles.jl" begin
    @testset "Saving is not supported yet" begin
        @test_throws ArgumentError savegmrthdr("out.hdr", Dict())
        @test_throws ArgumentError savegmrtahdr("out.ahdr", Dict())
        @test_throws ArgumentError savegmrt("out.raw", Dict(), UInt8[])
        @test_throws ArgumentError savespotlight("out.hdr", Dict())
        @test !isfile("out.hdr")
    end

    @testset "Aqua" begin
        Aqua.test_all(GMRTFiles)
    end
end
