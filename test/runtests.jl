using Test
using GuiNEXUS
using JLD2
using JSON3

@testset "request parsing" begin
    data = Dict(
        "method" => "NEXUSPlus",
        "inputFile" => "input.jld2",
        "outputFolder" => "out",
        "lowScale" => "0",
        "highScale" => "4",
        "rZero" => "0.5",
        "boxSize" => "75.0",
        "cbNodes" => true,
        "cbFilaments" => true,
        "cbWalls" => false,
        "cbVoids" => true,
        "multithread" => false,
    )

    request = GuiNEXUS.PipelineRequest(data)
    @test request.method == "NEXUSPlus"
    @test request.scaleLow == 0
    @test request.scaleHigh == 4
    @test request.saveWalls == false

    jsonRequest = GuiNEXUS.PipelineRequest(JSON3.read(JSON3.write(data)))
    @test jsonRequest.method == request.method
    @test jsonRequest.scaleHigh == request.scaleHigh

    bad = copy(data)
    bad["method"] = "NEXUSUnknown"
    @test_throws ArgumentError GuiNEXUS.PipelineRequest(bad)
end

@testset "file io" begin
    mktempdir() do dir
        scalar = rand(Float32, 4, 4, 4)
        scalarPath = joinpath(dir, "scalar.jld2")
        JLD2.jldsave(scalarPath; field=scalar)
        @test loadScalarField(scalarPath) == scalar

        tensor = rand(Float32, 3, 3, 3, 3, 3)
        tensorPath = joinpath(dir, "tensor.jld2")
        JLD2.jldsave(tensorPath; field=tensor)
        @test loadTensorField(tensorPath) == tensor

        @test_throws ArgumentError loadTensorField(scalarPath)
    end
end
