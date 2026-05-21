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

const _WEBVIEWS_MODULE = Ref{Module}()
const _PLOTS_MODULE = Ref{Module}()
const LINUX_WEBKITGTK_LIBRARY = "libwebkit2gtk-4.0.so.37"

function requireModule(cache::Base.RefValue{Module}, uuid::String, name::String)
    if !isassigned(cache)
        cache[] = Base.require(Base.PkgId(Base.UUID(uuid), name))
    end
    return cache[]
end

webviewsModule() = requireModule(_WEBVIEWS_MODULE, "b7e775b7-052a-4229-9250-fe08ae90f9c6", "Webviews")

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

function linuxWebKitGtkMessage()
    return """
    GuiNEXUS could not load $LINUX_WEBKITGTK_LIBRARY.

    The Webviews.jl backend used by GuiNEXUS currently requires WebKitGTK 4.0.
    WebKitGTK 4.1 or 6.0 packages do not provide this library.

    Install the matching package and try again:
      Ubuntu/Debian: sudo apt install libwebkit2gtk-4.0-37
      Fedora:        sudo dnf install webkit2gtk4.0
      Arch:          sudo pacman -S webkit2gtk
    """
end

function checkLinuxGuiDependency!()
    Sys.islinux() || return nothing
    canLoadSharedLibrary(LINUX_WEBKITGTK_LIBRARY) && return nothing
    error(chomp(linuxWebKitGtkMessage()))
end

function plotsModule()
    get!(ENV, "GKSwstype", "100")
    return requireModule(_PLOTS_MODULE, "91a5bcdd-55d7-5caf-9e0b-520d859cae80", "Plots")
end

include("FilePickers.jl")
include("FileIO.jl")
include("Pipeline.jl")
include("GUI.jl")

export
    startGui,
    runPipeline,
    loadScalarField,
    loadTensorField,
    saveResults

end
