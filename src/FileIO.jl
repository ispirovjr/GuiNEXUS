"""
    loadScalarField(path) -> Array{Float32, 3}

Load a scalar field from `.h5`, `.hdf5`, `.jld2`, or `.npy`.
"""
function loadScalarField(path::String)
    data = loadRawData(path)
    ndims(data) == 3 || throw(ArgumentError(
        "Expected a 3D scalar field from '$path', got size $(size(data))."
    ))
    return Float32.(data)
end

"""
    loadTensorField(path) -> Array{Float32, 5}

Load a tensor field of size `(Nx, Ny, Nz, 3, 3)` from a supported file.
"""
function loadTensorField(path::String)
    data = loadRawData(path)

    if ndims(data) == 5
        size(data, 4) == 3 && size(data, 5) == 3 || throw(ArgumentError(
            "Tensor field must have size (Nx, Ny, Nz, 3, 3), got $(size(data))."
        ))
        return Float32.(data)
    elseif ndims(data) == 3
        isempty(data) && throw(ArgumentError("Tensor field array is empty."))
        return matrixArrayToTensorField(data, first(data), path)
    else
        throw(ArgumentError(
            "Expected a 5D tensor field or a 3D array of 3x3 matrices from '$path', got size $(size(data))."
        ))
    end
end

"""
    saveResults(outpath, results)

Save a result dictionary to a JLD2 file.
"""
function saveResults(outpath::String, results::Dict{Symbol,Any})
    mkpath(dirname(outpath))
    JLD2.jldsave(outpath; results...)
    println("Results saved to $outpath")
    return outpath
end

function loadRawData(path::String)
    isfile(path) || throw(ArgumentError("File does not exist: $path"))

    ext = lowercase(splitext(path)[2])
    if ext == ".jld2"
        data = JLD2.load(path)
        return firstMappingValue(data, "JLD2", path)
    elseif ext in (".h5", ".hdf5")
        return HDF5.h5open(path, "r") do file
            key = firstDatasetKey(file, path)
            println("  HDF5: reading dataset '$key' from $path")
            read(file[key])
        end
    elseif ext == ".npy"
        println("  NPY: reading $path")
        return NPZ.npzread(path)
    else
        throw(ArgumentError(
            "Unsupported file format '$ext'. Supported formats are .h5, .hdf5, .jld2, and .npy."
        ))
    end
end

function firstMappingValue(data, label::String, path::String)
    isempty(keys(data)) && throw(ArgumentError("$label file has no variables: $path"))
    key = first(keys(data))
    println("  $label: reading key '$key' from $path")
    return data[key]
end

function firstDatasetKey(file, path::String)
    isempty(keys(file)) && throw(ArgumentError("HDF5 file has no datasets: $path"))
    return first(keys(file))
end

function matrixArrayToTensorField(data, element, path::String)
    out = Array{Float32,5}(undef, size(data, 1), size(data, 2), size(data, 3), 3, 3)

    if element isa AbstractMatrix && size(element) == (3, 3)
        for index in CartesianIndices(data)
            i, j, k = Tuple(index)
            matrix = data[index]
            for row in 1:3, col in 1:3
                out[i, j, k, row, col] = Float32(matrix[row, col])
            end
        end
        return out
    elseif hasproperty(element, :data) && length(getproperty(element, :data)) == 9
        for index in CartesianIndices(data)
            i, j, k = Tuple(index)
            values = getproperty(data[index], :data)
            out[i, j, k, 1, 1] = Float32(values[1])
            out[i, j, k, 2, 1] = Float32(values[2])
            out[i, j, k, 3, 1] = Float32(values[3])
            out[i, j, k, 1, 2] = Float32(values[4])
            out[i, j, k, 2, 2] = Float32(values[5])
            out[i, j, k, 3, 2] = Float32(values[6])
            out[i, j, k, 1, 3] = Float32(values[7])
            out[i, j, k, 2, 3] = Float32(values[8])
            out[i, j, k, 3, 3] = Float32(values[9])
        end
        return out
    else
        throw(ArgumentError(
            "Expected a 3D array of 3x3 matrices from '$path', got elements of type $(typeof(element))."
        ))
    end
end
