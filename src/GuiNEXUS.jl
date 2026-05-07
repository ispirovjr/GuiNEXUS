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
using NeoNEXUS
using CosmoNEXUS
using NPZ

const _WEBVIEWS_MODULE = Ref{Module}()
const _PLOTS_MODULE = Ref{Module}()

function requireModule(cache::Base.RefValue{Module}, uuid::String, name::String)
    if !isassigned(cache)
        cache[] = Base.require(Base.PkgId(Base.UUID(uuid), name))
    end
    return cache[]
end

webviewsModule() = requireModule(_WEBVIEWS_MODULE, "b7e775b7-052a-4229-9250-fe08ae90f9c6", "Webviews")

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
