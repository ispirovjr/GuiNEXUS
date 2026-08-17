const BROWSER_TOKEN_PLACEHOLDER = "__GUINEXUS_BROWSER_TOKEN__"
const BROWSER_CLOSE_GRACE_SECONDS = 2.0

mutable struct BrowserWindow
    lock::ReentrantLock
    commands::Vector{Tuple{Int,String}}
    nextCommand::Int
    closeRequestedAt::Union{Nothing,Float64}
    activeAnalyses::Int
end

BrowserWindow() = BrowserWindow(ReentrantLock(), Tuple{Int,String}[], 1, nothing, 0)

function dispatchEval!(w::BrowserWindow, jsCode::String)
    lock(w.lock) do
        push!(w.commands, (w.nextCommand, jsCode))
        w.nextCommand += 1
        length(w.commands) > 256 && deleteat!(w.commands, 1)
    end
    return nothing
end

function analysisStarted!(w::BrowserWindow)
    lock(w.lock) do
        w.activeAnalyses += 1
    end
    return nothing
end

function analysisStopped!(w::BrowserWindow)
    lock(w.lock) do
        w.activeAnalyses = max(0, w.activeAnalyses - 1)
    end
    return nothing
end

browserToken() = bytes2hex(rand(RandomDevice(), UInt8, 24))

function splitTarget(target::AbstractString)
    parts = split(target, '?'; limit=2)
    return first(parts), length(parts) == 2 ? last(parts) : ""
end

function queryParameter(query::AbstractString, name::AbstractString)
    for item in split(query, '&')
        pair = split(item, '='; limit=2)
        length(pair) == 2 && first(pair) == name && return last(pair)
    end
    return nothing
end

function browserCommandsAfter!(w::BrowserWindow, after::Int)
    return lock(w.lock) do
        after > 0 && filter!(command -> first(command) > after, w.commands)
        [(id=id, code=code) for (id, code) in w.commands if id > after]
    end
end

function markBrowserOpened!(w::BrowserWindow)
    lock(w.lock) do
        w.closeRequestedAt = nothing
    end
    return nothing
end

function markBrowserClosed!(w::BrowserWindow)
    lock(w.lock) do
        w.closeRequestedAt = time()
    end
    return nothing
end

function browserShouldClose(w::BrowserWindow)
    return lock(w.lock) do
        requested = w.closeRequestedAt
        requested !== nothing &&
            w.activeAnalyses == 0 &&
            time() - requested >= BROWSER_CLOSE_GRACE_SECONDS
    end
end

function browserRpc!(w::BrowserWindow, method::AbstractString, args)
    if method == "pickFile"
        return getNativeFile()
    elseif method == "pickFolder"
        return getNativeFolder()
    elseif method == "getThreadCount"
        return Threads.nthreads()
    elseif method == "runAnalysis"
        length(args) == 1 || throw(ArgumentError("runAnalysis expects one request."))
        runAnalysisAsync!(w, string(first(args)))
        return nothing
    end
    throw(ArgumentError("Unknown browser method: $method"))
end

function browserResponse(HTTP::Module, status::Int, body, contentType::String)
    headers = [
        "Content-Type" => contentType,
        "Cache-Control" => "no-store",
        "X-Content-Type-Options" => "nosniff",
    ]
    return HTTP.Response(status, headers, body)
end

function browserJsonResponse(HTTP::Module, status::Int, body)
    return browserResponse(
        HTTP,
        status,
        JSON3.write(body),
        "application/json; charset=utf-8",
    )
end

function browserHandler(HTTP::Module, w::BrowserWindow, token::String, html::String)
    return function (request)
        path, query = splitTarget(String(request.target))
        suppliedToken = queryParameter(query, "token")
        suppliedToken == token ||
            return browserResponse(HTTP, 403, "Forbidden", "text/plain")

        method = String(request.method)
        if method == "GET" && path == "/"
            markBrowserOpened!(w)
            headers = [
                "Content-Type" => "text/html; charset=utf-8",
                "Cache-Control" => "no-store",
                "Content-Security-Policy" => "default-src 'none'; style-src 'unsafe-inline'; script-src 'unsafe-inline' 'unsafe-eval'; img-src data:; connect-src 'self'",
                "X-Content-Type-Options" => "nosniff",
                "Referrer-Policy" => "no-referrer",
            ]
            return HTTP.Response(200, headers, html)
        elseif method == "GET" && path == "/events"
            afterText = something(queryParameter(query, "after"), "0")
            after = tryparse(Int, afterText)
            after === nothing &&
                return browserJsonResponse(HTTP, 400, (ok=false, error="Invalid event cursor."))
            return browserJsonResponse(
                HTTP,
                200,
                (ok=true, commands=browserCommandsAfter!(w, after)),
            )
        elseif method == "POST" && path == "/rpc"
            try
                payload = JSON3.read(String(request.body))
                rpcMethod = string(payload["method"])
                args = haskey(payload, "args") ? payload["args"] : ()
                result = browserRpc!(w, rpcMethod, args)
                return browserJsonResponse(HTTP, 200, (ok=true, result=result))
            catch e
                return browserJsonResponse(
                    HTTP,
                    400,
                    (ok=false, error=sprint(showerror, e)),
                )
            end
        elseif method == "POST" && path == "/close"
            markBrowserClosed!(w)
            return browserResponse(HTTP, 204, "", "text/plain")
        end

        return browserResponse(HTTP, 404, "Not found", "text/plain")
    end
end

function startBrowserServer(
    HTTP::Module,
    template::String;
    token::String=browserToken(),
    verbose::Bool=false,
)
    occursin(BROWSER_TOKEN_PLACEHOLDER, template) ||
        error("Browser token placeholder is missing from the GUI template.")
    html = replace(template, BROWSER_TOKEN_PLACEHOLDER => token)
    window = BrowserWindow()
    handler = browserHandler(HTTP, window, token, html)
    server = HTTP.serve!(handler, "127.0.0.1", 0; listenany=true, verbose=verbose)
    port = HTTP.Servers.port(server)
    url = "http://127.0.0.1:$port/?token=$token"
    return (server=server, window=window, url=url)
end

function openBrowser(url::String)
    candidates = if Sys.iswindows()
        [(something(Sys.which("cmd.exe"), Sys.which("cmd"), nothing), ["/c", "start", "", url])]
    elseif Sys.isapple()
        [(Sys.which("open"), [url])]
    else
        [
            (Sys.which("xdg-open"), [url]),
            (Sys.which("gio"), ["open", url]),
            (Sys.which("sensible-browser"), [url]),
        ]
    end

    for (executable, args) in candidates
        executable === nothing && continue
        try
            run(Cmd([executable; args]); wait=false)
            return true
        catch
        end
    end
    return false
end

function environmentTruthy(name::AbstractString)
    return lowercase(strip(get(ENV, name, ""))) in ("1", "true", "yes", "on")
end

shouldUseBrowserGui() = environmentTruthy("GUINEXUS_BROWSER") || !nativeWebviewAvailable()

function startBrowserGui(; debug::Bool=false)
    templatePath = resourcePath(joinpath("gui", "index.html"))
    isfile(templatePath) || error("GUI template not found: $templatePath")
    template = read(templatePath, String)
    HTTP = httpModule()
    runtime = startBrowserServer(HTTP, template; verbose=debug)

    println("GuiNEXUS browser interface: $(runtime.url)")
    opened = environmentTruthy("GUINEXUS_NO_BROWSER") ? false : openBrowser(runtime.url)
    opened || println("Open the URL above in a browser. Press Ctrl+C here to stop GuiNEXUS.")

    try
        while isopen(runtime.server) && !browserShouldClose(runtime.window)
            sleep(0.25)
        end
    catch e
        e isa InterruptException || rethrow()
    finally
        isopen(runtime.server) && HTTP.Servers.forceclose(runtime.server)
    end
    return nothing
end
