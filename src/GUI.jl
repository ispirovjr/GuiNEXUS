function jsString(value)
    return JSON3.write(string(value))
end

"""
    dispatchEval!(w, jsCode)

Evaluate JavaScript on the Webview UI thread.
"""
function dispatchEval!(w, jsCode::String)
    Webviews = webviewsModule()
    return Base.invokelatest(dispatchEval!, w, jsCode, Webviews)
end

function dispatchEval!(w, jsCode::String, Webviews::Module)
    Webviews.dispatch(w) do
        Webviews.eval!(w, jsCode)
    end
    return nothing
end

function sendProgress!(w, stage::String, message::String)
    dispatchEval!(w, "window.updateProgress($(jsString(stage)), $(jsString(message)))")
    return nothing
end

function sendPlot!(w, plot, plots::Module)
    tmp = tempname() * ".png"
    try
        plots.savefig(plot, tmp)
        encoded = open(tmp, "r") do io
            base64encode(read(io))
        end
        dispatchEval!(w, "window.updatePlot($(jsString(encoded)))")
    finally
        rm(tmp; force=true)
    end
    return nothing
end

function reportError!(w, err)
    message = sprint(showerror, err)
    dispatchEval!(w, "window.reportError($(jsString(message)))")
    return nothing
end

analysisStarted!(w) = nothing
analysisStopped!(w) = nothing

function runAnalysisAsync!(w, json::AbstractString)
    analysisStarted!(w)
    Threads.@spawn begin
        try
            request = PipelineRequest(JSON3.read(json))
            plots = plotsModule()
            Base.invokelatest(
                runPipeline,
                request;
                progress=(stage, message) -> sendProgress!(w, stage, message),
                showPlot=plot -> sendPlot!(w, plot, plots),
                plots=plots,
            )
            dispatchEval!(w, "window.showFinished()")
        catch e
            println("Analysis failed: ", e)
            for (exc, bt) in Base.catch_stack()
                showerror(stdout, exc, bt)
                println()
            end
            flush(stdout)
            reportError!(w, e)
        finally
            analysisStopped!(w)
        end
    end
    return nothing
end

"""
    startGui(; debug = false)

Launch the GuiNEXUS desktop interface.
"""
function startGui(; debug::Bool=false)
    println("Starting GuiNEXUS...")
    if shouldUseBrowserGui()
        println("Native WebKitGTK 4.0 backend unavailable; opening the browser interface.")
        return startBrowserGui(debug=debug)
    end
    Webviews = webviewsModule()
    return Base.invokelatest(startGui, Webviews, debug)
end

function startGui(Webviews::Module, debug::Bool)
    templatePath = resourcePath(joinpath("gui", "index.html"))
    isfile(templatePath) || error("GUI template not found: $templatePath")
    html = read(templatePath, String)

    w = Webviews.Webview(debug=debug, enable_webio=false)
    Webviews.title!(w, "GuiNEXUS")
    Webviews.resize!(w, (1300, 850))

    Webviews.bind(w, "pickFile") do _
        return getNativeFile()
    end

    Webviews.bind(w, "pickFolder") do _
        return getNativeFolder()
    end

    Webviews.bind(w, "getThreadCount") do _
        return Threads.nthreads()
    end

    Webviews.bind(w, "runAnalysis") do args
        return runAnalysisAsync!(w, string(args[1]))
    end

    Webviews.html!(w, html)
    return Webviews.run(w)
end
