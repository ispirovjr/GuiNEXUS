using Test
using GuiNEXUS
using HTTP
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

@testset "browser fallback transport" begin
    template = read(GuiNEXUS.resourcePath(joinpath("gui", "index.html")), String)
    runtime = GuiNEXUS.startBrowserServer(HTTP, template; token="test-token")
    base = "http://127.0.0.1:$(HTTP.Servers.port(runtime.server))"

    try
        forbidden = HTTP.get("$base/?token=wrong"; status_exception=false)
        @test forbidden.status == 403

        page = HTTP.get("$base/?token=test-token")
        @test page.status == 200
        @test occursin("GuiNEXUS", String(page.body))
        @test !occursin(GuiNEXUS.BROWSER_TOKEN_PLACEHOLDER, String(page.body))

        rpc = HTTP.post(
            "$base/rpc?token=test-token";
            body=JSON3.write((method="getThreadCount", args=[])),
        )
        rpcPayload = JSON3.read(String(rpc.body))
        @test rpcPayload["ok"]
        @test rpcPayload["result"] == Threads.nthreads()

        GuiNEXUS.dispatchEval!(runtime.window, "window.transportTest = true")
        events = HTTP.get("$base/events?token=test-token&after=0")
        eventPayload = JSON3.read(String(events.body))
        @test length(eventPayload["commands"]) == 1
        @test eventPayload["commands"][1]["code"] == "window.transportTest = true"

        invalid = HTTP.post(
            "$base/rpc?token=test-token";
            body=JSON3.write((method="doesNotExist", args=[])),
            status_exception=false,
        )
        @test invalid.status == 400

        closed = HTTP.post("$base/close?token=test-token"; body="")
        @test closed.status == 204
    finally
        isopen(runtime.server) && HTTP.Servers.forceclose(runtime.server)
    end
end
