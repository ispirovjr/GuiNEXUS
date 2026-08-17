"""
    GuiNEXUS

Source-installed desktop GUI for the NeoNEXUS and CosmoNEXUS cosmic-web
pipelines.
"""
module GuiNEXUS

using Base64
using FFTW
using HDF5
using JLD2
using JSON3
using Libdl
using NeoNEXUS
using CosmoNEXUS
using NPZ
using Random

const _WEBVIEWS_MODULE = Ref{Module}()
const _PLOTS_MODULE = Ref{Module}()
const _HTTP_MODULE = Ref{Module}()
const LINUX_WEBKITGTK_LIBRARY = "libwebkit2gtk-4.0.so.37"

function requireModule(cache::Base.RefValue{Module}, uuid::String, name::String)
    if !isassigned(cache)
        cache[] = Base.require(Base.PkgId(Base.UUID(uuid), name))
    end
    return cache[]
end

webviewsModule() = requireModule(_WEBVIEWS_MODULE, "b7e775b7-052a-4229-9250-fe08ae90f9c6", "Webviews")
httpModule() = requireModule(_HTTP_MODULE, "cd3eb016-35fb-5094-929b-558a96fad6f3", "HTTP")

function canLoadSharedLibrary(library::AbstractString)
    handle = nothing
    try
        handle = Libdl.dlopen(library)
        return true
    catch
        return false
    finally
        handle === nothing || Libdl.dlclose(handle)
    end
end

nativeWebviewAvailable() = !Sys.islinux() || canLoadSharedLibrary(LINUX_WEBKITGTK_LIBRARY)

function plotsModule()
    get!(ENV, "GKSwstype", "100")
    return requireModule(_PLOTS_MODULE, "91a5bcdd-55d7-5caf-9e0b-520d859cae80", "Plots")
end

include("FilePickers.jl")
include("FileIO.jl")
include("Pipeline.jl")
include("GUI.jl")
include("BrowserGUI.jl")

export
    startGui,
    runPipeline,
    loadScalarField,
    loadTensorField,
    saveResults

end
