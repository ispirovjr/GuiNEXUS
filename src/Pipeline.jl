const DENSITY_METHODS = ("MMFClassic", "NEXUSPlus", "NEXUSTidal")
const SUPPORTED_METHODS = ("MMFClassic", "NEXUSPlus", "NEXUSTidal", "NEXUSDiv", "NEXUSShear")

struct PipelineRequest
    method::String
    inputFile::String
    outputFolder::String
    divFile::Union{Nothing,String}
    shearInputMode::String
    scaleLow::Int
    scaleHigh::Int
    rZero::Float64
    boxSize::Float64
    saveNodes::Bool
    saveFilaments::Bool
    saveWalls::Bool
    saveVoids::Bool
    multithread::Bool
end

struct PipelineFields
    densityField::Union{Nothing,Array{Float32,3}}
    thetaField::Union{Nothing,Array{Float32,3}}
    shearField::Union{Nothing,Array{Float32,5}}
    divField::Union{Nothing,Array{Float32,3}}
    gridSize::Int
end

struct PipelineResult
    thresholds
    scales::Vector{Float64}
    nodeFeature
    filamentFeature
    wallFeature
end

"""
    PipelineRequest(data)

Parse and validate a GUI request object.
"""
function PipelineRequest(data)
    method = stringSetting(data, "method")
    method in SUPPORTED_METHODS || throw(ArgumentError("Unknown NEXUS method: $method"))

    scaleLow = numericSetting(Int, data, "lowScale")
    scaleHigh = numericSetting(Int, data, "highScale")
    scaleLow <= scaleHigh || throw(ArgumentError("lowScale must be less than or equal to highScale."))

    rZero = numericSetting(Float64, data, "rZero")
    boxSize = numericSetting(Float64, data, "boxSize")
    rZero > 0 || throw(ArgumentError("rZero must be positive."))
    boxSize > 0 || throw(ArgumentError("boxSize must be positive."))

    inputFile = stringSetting(data, "inputFile")
    outputFolder = stringSetting(data, "outputFolder")
    isempty(inputFile) && throw(ArgumentError("inputFile cannot be empty."))
    isempty(outputFolder) && throw(ArgumentError("outputFolder cannot be empty."))

    shearInputMode = stringSetting(data, "shearInputMode", "tracelessDiv")
    shearInputMode in ("tracelessDiv", "fullTensor") || throw(ArgumentError(
        "shearInputMode must be 'tracelessDiv' or 'fullTensor'."
    ))

    divFile = nothing
    if method == "NEXUSShear" && shearInputMode == "tracelessDiv"
        divFile = stringSetting(data, "divFile")
        isempty(divFile) && throw(ArgumentError("divFile is required for traceless shear input."))
    end

    return PipelineRequest(
        method,
        inputFile,
        outputFolder,
        divFile,
        shearInputMode,
        scaleLow,
        scaleHigh,
        rZero,
        boxSize,
        boolSetting(data, "cbNodes", true),
        boolSetting(data, "cbFilaments", true),
        boolSetting(data, "cbWalls", true),
        boolSetting(data, "cbVoids", true),
        boolSetting(data, "multithread", false),
    )
end

"""
    runPipeline(data; progress, showPlot, plots) -> String

Run a NEXUS pipeline from a request object and save `NEXUS_RESULT.jld2`.
Returns the output path.
"""
function runPipeline(data; kwargs...)
    return runPipeline(PipelineRequest(data); kwargs...)
end

function runPipeline(
    request::PipelineRequest;
    progress::Function = noProgress,
    showPlot::Function = noPlot,
    plots::Union{Nothing,Module} = nothing,
)
    mkpath(request.outputFolder)

    progress("Loading", "Loading input data")
    fields = loadPipelineFields(request)
    showInputPlot(showPlot, plots, request, fields)

    scales = gridScales(request, fields.gridSize)
    reportScales(request, fields.gridSize, scales)

    progress("Running", "Running $(methodLabel(request.method))")
    result = runPipelineMethod(request, fields, scales)

    progress("Visualising", "Generating output visualisation")
    showResultPlot(showPlot, plots, request, fields, result)

    progress("Saving", "Saving results")
    outfile = joinpath(request.outputFolder, "NEXUS_RESULT.jld2")
    saveResults(outfile, resultDictionary(request, result))

    progress("Finished", "Analysis complete")
    return outfile
end

noProgress(::String, ::String) = nothing
noPlot(_) = nothing

function stringSetting(data, key::String)
    haskey(data, key) || throw(ArgumentError("Missing setting: $key"))
    return string(data[key])
end

function stringSetting(data, key::String, default::String)
    return haskey(data, key) ? string(data[key]) : default
end

function numericSetting(::Type{T}, data, key::String) where {T<:Real}
    value = stringSetting(data, key)
    return parse(T, strip(value))
end

function boolSetting(data, key::String, default::Bool)
    haskey(data, key) || return default
    value = data[key]
    value isa Bool && return value
    return lowercase(strip(string(value))) in ("1", "true", "yes", "on")
end

function loadPipelineFields(request::PipelineRequest)
    if request.method in DENSITY_METHODS
        densityField = loadScalarField(request.inputFile)
        gridSize = requireCubicGrid(densityField, request.inputFile)
        return PipelineFields(densityField, nothing, nothing, nothing, gridSize)
    elseif request.method == "NEXUSDiv"
        thetaField = loadScalarField(request.inputFile)
        gridSize = requireCubicGrid(thetaField, request.inputFile)
        return PipelineFields(nothing, thetaField, nothing, nothing, gridSize)
    elseif request.method == "NEXUSShear"
        shearField = loadTensorField(request.inputFile)
        gridSize = requireCubicTensorGrid(shearField, request.inputFile)
        if request.shearInputMode == "fullTensor"
            divField = traceField(shearField)
        else
            divPath = something(request.divFile)
            divField = loadScalarField(divPath)
            requireCubicGrid(divField, divPath) == gridSize || throw(ArgumentError(
                "Divergence field size must match shear field size."
            ))
        end
        return PipelineFields(nothing, nothing, shearField, divField, gridSize)
    else
        error("Unhandled method: $(request.method)")
    end
end

function requireCubicGrid(field::AbstractArray{<:Real,3}, label::String)
    size(field, 1) == size(field, 2) && size(field, 1) == size(field, 3) || throw(ArgumentError(
        "Input field must be cubic. '$label' has size $(size(field))."
    ))
    return size(field, 1)
end

function requireCubicTensorGrid(field::AbstractArray{<:Real,5}, label::String)
    size(field, 1) == size(field, 2) && size(field, 1) == size(field, 3) || throw(ArgumentError(
        "Tensor field must have a cubic spatial grid. '$label' has size $(size(field))."
    ))
    return size(field, 1)
end

function traceField(shearField::AbstractArray{<:Real,5})
    gridSize = size(shearField, 1)
    out = Array{Float32,3}(undef, gridSize, gridSize, gridSize)
    @inbounds for k in 1:gridSize, j in 1:gridSize, i in 1:gridSize
        out[i, j, k] = shearField[i, j, k, 1, 1] +
            shearField[i, j, k, 2, 2] +
            shearField[i, j, k, 3, 3]
    end
    return out
end

function gridScales(request::PipelineRequest, gridSize::Int)
    physicalScales = [request.rZero * sqrt(2.0)^n for n in request.scaleLow:request.scaleHigh]
    cellSize = request.boxSize / gridSize
    return physicalScales ./ cellSize
end

function reportScales(request::PipelineRequest, gridSize::Int, scales::Vector{Float64})
    cellSize = request.boxSize / gridSize
    physicalScales = scales .* cellSize
    println("  Box: $(request.boxSize) Mpc/h")
    println("  Grid: $gridSize x $gridSize x $gridSize")
    println("  Cell size: $(round(cellSize, digits=4)) Mpc/h")
    println("  Physical scales: $(round.(physicalScales, digits=3)) Mpc/h")
    println("  Grid scales: $(round.(scales, digits=3)) cells")
    return nothing
end

function runPipelineMethod(request::PipelineRequest, fields::PipelineFields, scales::Vector{Float64})
    if request.method == "MMFClassic"
        return runMMFClassic(fields.densityField, scales)
    elseif request.method == "NEXUSPlus"
        runner = NEXUSPlus(fields.gridSize, scales)
        thresholds = runner(fields.densityField; multithread=request.multithread)
        return PipelineResult(thresholds, scales, runner.node, runner.filament, runner.wall)
    elseif request.method == "NEXUSTidal"
        runner = NEXUSTidal(fields.gridSize, scales)
        thresholds = runner(fields.densityField; multithread=request.multithread)
        return PipelineResult(thresholds, scales, runner.node, runner.filament, runner.wall)
    elseif request.method == "NEXUSDiv"
        runner = NEXUSDiv(fields.gridSize, scales)
        thresholds = runner(fields.thetaField; multithread=request.multithread)
        return PipelineResult(thresholds, scales, runner.node, runner.filament, runner.wall)
    elseif request.method == "NEXUSShear"
        runner = NEXUSShear(fields.gridSize, scales)
        thresholds = if request.shearInputMode == "fullTensor"
            runner(fields.shearField; multithread=request.multithread)
        else
            runner(fields.shearField, fields.divField; multithread=request.multithread)
        end
        return PipelineResult(thresholds, scales, runner.node, runner.filament, runner.wall)
    else
        error("Unhandled method: $(request.method)")
    end
end

function runMMFClassic(densityField::AbstractArray{<:Real,3}, scales::Vector{Float64})
    gridSize = size(densityField, 1)
    kx = FFTW.rfftfreq(gridSize) .* gridSize .* (2 * pi)
    ky = FFTW.fftfreq(gridSize) .* gridSize .* (2 * pi)
    kz = FFTW.fftfreq(gridSize) .* gridSize .* (2 * pi)
    grid = (gridSize, gridSize, gridSize)

    features = AbstractFeature[
        SheetFeature(grid, kx, ky, kz),
        LineFeature(grid, kx, ky, kz),
        NodeFeature(grid, kx, ky, kz),
    ]
    runner = MMFClassic(GaussianFourierFilter(grid), features, scales)
    values = NeoNEXUS.run(runner, densityField)
    thresholds = (
        wallThres=values[1],
        filamentThres=values[2],
        nodeThres=values[3],
    )

    return PipelineResult(thresholds, scales, features[3], features[2], features[1])
end

function resultDictionary(request::PipelineRequest, result::PipelineResult)
    out = Dict{Symbol,Any}(
        :method => request.method,
        :thresholds => result.thresholds,
        :scales => result.scales,
    )

    if request.saveNodes
        out[:nodeThresholdMap] = result.nodeFeature.thresholdMap
        out[:nodeSignificanceMap] = result.nodeFeature.significanceMap
    end
    if request.saveFilaments
        out[:filamentThresholdMap] = result.filamentFeature.thresholdMap
        out[:filamentSignificanceMap] = result.filamentFeature.significanceMap
    end
    if request.saveWalls
        out[:wallThresholdMap] = result.wallFeature.thresholdMap
        out[:wallSignificanceMap] = result.wallFeature.significanceMap
    end
    if request.saveVoids
        out[:voidMask] = .!(
            (result.nodeFeature.thresholdMap .> 0) .|
            (result.filamentFeature.thresholdMap .> 0) .|
            (result.wallFeature.thresholdMap .> 0)
        )
    end

    return out
end

function showInputPlot(showPlot::Function, plots, request::PipelineRequest, fields::PipelineFields)
    plots === nothing && return nothing

    midpoint = div(fields.gridSize, 2)
    if request.method in DENSITY_METHODS
        plot = densitySlicePlot(plots, fields.densityField, midpoint, "Density Slice")
    elseif request.method == "NEXUSDiv"
        plot = scalarSlicePlot(plots, fields.thetaField, midpoint, "Divergence Slice", :RdBu)
    elseif request.method == "NEXUSShear"
        plot = scalarSlicePlot(plots, fields.divField, midpoint, "Divergence Slice", :RdBu)
    else
        return nothing
    end

    showPlot(plot)
    return nothing
end

function showResultPlot(
    showPlot::Function,
    plots,
    request::PipelineRequest,
    fields::PipelineFields,
    result::PipelineResult,
)
    plots === nothing && return nothing

    midpoint = div(fields.gridSize, 2)
    plot = if request.method in DENSITY_METHODS
        densitySlicePlot(plots, fields.densityField, midpoint, "$(methodLabel(request.method)) Result")
    elseif request.method == "NEXUSDiv"
        scalarSlicePlot(plots, fields.thetaField, midpoint, "$(methodLabel(request.method)) Result", :RdBu)
    elseif request.method == "NEXUSShear"
        scalarSlicePlot(plots, fields.divField, midpoint, "$(methodLabel(request.method)) Result", :RdBu)
    else
        scalarSlicePlot(plots, zeros(Float32, fields.gridSize, fields.gridSize, fields.gridSize), midpoint, "Result", :grays)
    end

    addFeatureContours!(plots, plot, result, midpoint)
    showPlot(plot)
    return nothing
end

function densitySlicePlot(plots::Module, densityField::AbstractArray{<:Real,3}, midpoint::Int, title::String)
    slice = log10.(max.(densityField[:, :, midpoint], eps(Float32)))
    return scalarSlicePlot(plots, normaliseSlice(slice), midpoint, title, :viridis; alreadySliced=true)
end

function scalarSlicePlot(
    plots::Module,
    field::AbstractArray{<:Real,3},
    midpoint::Int,
    title::String,
    color;
    alreadySliced::Bool = false,
)
    slice = alreadySliced ? field : field[:, :, midpoint]
    return plots.heatmap(
        slice;
        size=(800, 800),
        aspect_ratio=:equal,
        color=color,
        title="$title (z=$midpoint)",
        colorbar=false,
        axis=false,
        grid=false,
        framestyle=:none,
        background_color=:transparent,
        titlefontcolor=:white,
    )
end

function scalarSlicePlot(
    plots::Module,
    slice::AbstractArray{<:Real,2},
    midpoint::Int,
    title::String,
    color;
    alreadySliced::Bool = true,
)
    return plots.heatmap(
        slice;
        size=(800, 800),
        aspect_ratio=:equal,
        color=color,
        title="$title (z=$midpoint)",
        colorbar=false,
        axis=false,
        grid=false,
        framestyle=:none,
        background_color=:transparent,
        titlefontcolor=:white,
    )
end

function normaliseSlice(slice)
    lo = minimum(slice)
    hi = maximum(slice)
    width = max(hi - lo, eps(Float32))
    return (slice .- lo) ./ width
end

function addFeatureContours!(plots::Module, plot, result::PipelineResult, midpoint::Int)
    hasLegend = false

    wallSlice = result.wallFeature.thresholdMap[:, :, midpoint]
    filamentSlice = result.filamentFeature.thresholdMap[:, :, midpoint]
    nodeSlice = result.nodeFeature.thresholdMap[:, :, midpoint]

    if maximum(wallSlice) > 0
        plots.contour!(plot, wallSlice; levels=1, color=:blue, linewidth=2, fill=false, colorbar=false)
        plots.plot!(plot, [NaN], [NaN]; color=:blue, linewidth=2, label="Walls")
        hasLegend = true
    end
    if maximum(filamentSlice) > 0
        plots.contour!(plot, filamentSlice; levels=1, color=:green, linewidth=2, fill=false, colorbar=false)
        plots.plot!(plot, [NaN], [NaN]; color=:green, linewidth=2, label="Filaments")
        hasLegend = true
    end
    if maximum(nodeSlice) > 0
        plots.contour!(plot, nodeSlice; levels=5, color=:red, linewidth=2, fill=false, colorbar=false)
        plots.plot!(plot, [NaN], [NaN]; color=:red, linewidth=2, label="Nodes")
        hasLegend = true
    end

    if hasLegend
        plots.plot!(
            plot;
            legend=:outertopright,
            legendfontcolor=:white,
            legend_background_color=:transparent,
            foreground_color_legend=:transparent,
        )
    end

    return plot
end

function methodLabel(method::String)
    method == "NEXUSPlus" && return "NEXUS+"
    method == "NEXUSTidal" && return "NEXUS Tidal"
    method == "NEXUSDiv" && return "NEXUS Div"
    method == "NEXUSShear" && return "NEXUS Shear"
    return method
end
