using Aqua
using GMRTFiles
using Test

const GMRT = joinpath(@__DIR__, "data", "test_gmrt.ahdr")
const SPOTLIGHT = joinpath(@__DIR__, "data", "test_spotlight.ahdr")

gmrt(text) = GMRTFiles.formatgmrtahdr(GMRTFiles.parsegmrtahdr(text))
spotlight(text) = GMRTFiles.formatspotlight(GMRTFiles.parsespotlight(text))

# `text` with `change` made, which must have an effect.
function changed(text, change)
    new = replace(text, change)
    @test new != text
    return new
end

@testset "GMRTFiles.jl" begin
    @testset "Real GMRT ASCII header" begin
        h = loadgmrtahdr(GMRT)
        @test h[:source] == "B1929+10"
        @test h[:f0] == h[:fl] == 550.0
        @test h[:fh] == 749.9755859375
        @test h[:df] == 0.048828125
        @test h[:bw] == 200.0
        @test h[:dt] ≈ 655.36e-6
        @test h[:nbits] == 16
        @test h[:pfb] === false
        @test h[:pfbtaps] === nothing
        @test count(h[:maskX]) == length(h[:antX]) == 20
        @test h[:istdatetime] == "01/06/2026 08:18:31.248391"
    end

    @testset "Real SPOTLIGHT header" begin
        h = loadspotlight(SPOTLIGHT)
        @test h[:gtactitle] == "LPT "  # Text keeps its trailing spaces.
        @test h[:f0] == h[:fh] == 500.0
        @test h[:fl] == 300.0244140625
        @test h[:df] == 0.048828125
        @test h[:bw] == 200.0
        @test h[:dt] == 1310.72
        @test h[:nbeams] == 640
        @test [b[:bmidx] for b in h[:beams]] == 0:9
        @test h[:beams][2][:ra] == 2.8934020996
        @test h[:coords] == h[:beams][end]
    end

    @testset "Round trips" begin
        mktempdir() do dir
            out = joinpath(dir, "out.ahdr")
            savegmrtahdr(out, loadgmrtahdr(GMRT))
            @test read(out) == read(GMRT)
            savespotlight(out, loadspotlight(SPOTLIGHT))
            @test read(out) == read(SPOTLIGHT)
        end
        g, s = read(GMRT, String), read(SPOTLIGHT, String)
        for change in [
                "= 48828.125" => "= -48828.125",
                "= 200.000000" => "= 199.500000",  # Not channels × channel width.
                "Host ID  " => "Beam ID                    = 2\nHost ID  ",
                "PFB                        = OFF " => "PFB                        = ON ",
                "taps         = NA" => "taps         = 4",
                "= 0x708ffff\n" => "= 0x0\n",
                "= 550000000.000000" => "= 1420405751.768123",
            ]
            @test gmrt(changed(g, change)) == changed(g, change)
        end
        for change in [
                "= -48828.125" => "= 48828.125",
                "= 200.000000" => "= 199.500000",
                "DM            = 0.000000" => "DM            = NA",
                r"(?m)^ .*\n" => "",  # No beams.
                r"(?m)^Observer .*\n" => "",
            ]
            @test spotlight(changed(s, change)) == changed(s, change)
        end
    end

    @testset "Without :beams, the beam in :coords is saved" begin
        h = loadspotlight(SPOTLIGHT)
        delete!(h, :beams)
        again = GMRTFiles.parsespotlight(GMRTFiles.formatspotlight(h))
        @test again[:beams] == [h[:coords]]
    end

    @testset "Values that cannot be saved" begin
        g, s = loadgmrtahdr(GMRT), loadspotlight(SPOTLIGHT)
        beam = s[:beams][1]
        bad = [
            :gtactitle => "a = b", :gtactitle => "a\nb", :source => 1, :dt => NaN, :f0 => 600.0,
            :nf => 4096.0, :nf => true, :antX => ["C00 C01"], :maskX => trues(65), :maskX => Bool[],
        ]
        mktempdir() do dir
            out = joinpath(dir, "out.ahdr")
            write(out, "untouched")
            for change in [bad; :pfb => "OFF"; :beamid => nothing]
                @test_throws ArgumentError savegmrtahdr(out, merge(g, Dict{Symbol, Any}(change)))
            end
            for change in [
                    bad; :nbeams => nothing; :beams => [Dict(:ra => 0.1)];
                    :beams => [merge(beam, Dict(:bmidx => 1.5))];
                    :beams => [merge(beam, Dict(:ra => 1.0e4))]
                ]
                @test_throws ArgumentError savespotlight(out, merge(s, Dict{Symbol, Any}(change)))
            end
            for key in (:f0, :df, :nf, :dt, :nbits, :istdate, :isttime)
                @test_throws ArgumentError savegmrtahdr(out, delete!(copy(g), key))
                @test_throws ArgumentError savespotlight(out, delete!(copy(s), key))
            end
            @test read(out, String) == "untouched"
        end
    end

    @testset "Raw data" begin
        # Made up, as no real .hdr file is at hand.
        hdr = """
        # A made-up header.
        Site : GMRT
        Observer : José
        Proposal :
        Date : 27/12/2026
        Num Channels : 4
        Channel width : -0.5
        Frequency Ch.1 : 500.0
        Num bits/sample : 16
        UTC : 12:34:56
        Coordinates : 05:34:31.9, 22:00:52
        Sampling Time : 0.001
        """
        mktempdir() do dir
            raw = joinpath(dir, "x.raw")
            data = reshape(collect(UInt16, 0:11), 4, 3)
            write(raw, htol.(data))
            write(raw * ".hdr", hdr)
            meta, back = loadgmrt(raw)
            @test back == data
            @test meta == loadgmrthdr(raw * ".hdr")
            @test meta[:dt] == 1000.0
            @test (meta[:fl], meta[:fh], meta[:bw]) == (498.25, 500.0, 2.0)
            @test (meta[:ra], meta[:dec]) == ("05h34m31.9s", "22d00m52s")
            @test meta[:istdatetime] == "27/12/2026 12:34:56"
            @test meta[:proposal] == "" && meta[:observer] == "José"

            # A number of channels whose size in bytes overflows.
            write(raw * ".hdr", replace(hdr, ": 4\n" => ": $(Int64(2)^61)\n", ": 16" => ": 64"))
            @test_throws EOFError loadgmrt(raw)

            data = reshape(collect(UInt16, 0:(3 * 4096 - 1)), 4096, 3)
            write(raw, htol.(data))
            cp(GMRT, raw * ".ahdr")
            @test last(loadgmrt(raw; header = :ahdr)) == data
            open(io -> write(io, 0x00), raw, "a")
            @test_throws EOFError loadgmrt(raw; header = :ahdr)
        end
    end

    @testset "Saving is not supported yet" begin
        @test_throws ArgumentError savegmrthdr("out.hdr", Dict())
        @test_throws ArgumentError savegmrt("out.raw", Dict(), UInt8[])
        @test !isfile("out.hdr")
    end

    @testset "Saving over files, links, directories and pipes" begin
        mktempdir() do dir
            save(f) = savegmrtahdr(f, loadgmrtahdr(GMRT))
            out = joinpath(dir, "out.ahdr")
            save(out)
            write(joinpath(dir, "plain"), "")
            @test filemode(out) == filemode(joinpath(dir, "plain"))
            @test_throws Exception save(mkdir(joinpath(dir, "sub")))
            @test isdir(joinpath(dir, "sub"))
            if !Sys.iswindows()
                chmod(out, 0o640)
                save(out)
                @test filemode(out) & 0o777 == 0o640
                link = joinpath(dir, "link.ahdr")
                symlink(basename(out), link)
                save(link)
                @test islink(link) && read(link) == read(out)
                locked = joinpath(dir, "locked.ahdr")
                write(locked, "keep")
                chmod(locked, 0o444)
                # Root may write to read-only files.
                if !success(`test -w $locked`)
                    @test_throws SystemError save(locked)
                    @test read(locked, String) == "keep"
                end
                save("/dev/null")
                @test !isfile("/dev/null")
            end
        end
    end

    @testset "Aqua" begin
        Aqua.test_all(GMRTFiles)
    end
end
