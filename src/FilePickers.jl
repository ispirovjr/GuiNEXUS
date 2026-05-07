"""
    packageRoot() -> String

Return the root directory of the source-installed package.
"""
packageRoot() = normpath(joinpath(@__DIR__, ".."))

"""
    resourcePath(path) -> String

Resolve a file shipped with the package.
"""
resourcePath(path::AbstractString) = normpath(joinpath(packageRoot(), path))

function _powershell()
    return something(Sys.which("powershell"), Sys.which("powershell.exe"), "powershell")
end

function _firstExecutable(names)
    for name in names
        path = Sys.which(name)
        path === nothing || return path
    end
    return nothing
end

_osaString(path::AbstractString) = replace(path, "\\" => "\\\\", "\"" => "\\\"")

function _windowsDialog(scriptName::String)
    scriptPath = resourcePath(scriptName)
    cmd = Cmd([
        _powershell(),
        "-NoProfile",
        "-STA",
        "-ExecutionPolicy",
        "Bypass",
        "-File",
        scriptPath,
        packageRoot(),
    ])
    return strip(read(cmd, String))
end

"""
    getNativeFile() -> String

Open a native file picker and return the selected path, or `""` on cancel.
"""
function getNativeFile()
    try
        if Sys.iswindows()
            return _windowsDialog("pick_file.ps1")
        elseif Sys.isapple()
            startDir = _osaString(packageRoot())
            script = """
            set theFile to choose file with prompt "Select Input File" default location POSIX file "$startDir"
            return POSIX path of theFile
            """
            return strip(read(Cmd(["osascript", "-e", script]), String))
        else
            startDir = packageRoot()
            zenity = _firstExecutable(("zenity",))
            kdialog = _firstExecutable(("kdialog",))

            if zenity !== nothing
                cmd = Cmd([
                    zenity,
                    "--file-selection",
                    "--title=Select Input File",
                    "--filename=$startDir/",
                    "--file-filter=Data files | *.h5 *.hdf5 *.jld2 *.npy",
                ])
                return strip(read(cmd, String))
            elseif kdialog !== nothing
                cmd = Cmd([
                    kdialog,
                    "--getopenfilename",
                    startDir,
                    "*.h5 *.hdf5 *.jld2 *.npy | Data Files",
                ])
                return strip(read(cmd, String))
            else
                println("No file dialog found. Install zenity or kdialog, or enter paths manually.")
                return ""
            end
        end
    catch e
        println("File picker failed: ", e)
        return ""
    end
end

"""
    getNativeFolder() -> String

Open a native folder picker and return the selected path, or `""` on cancel.
"""
function getNativeFolder()
    try
        if Sys.iswindows()
            return _windowsDialog("pick_folder.ps1")
        elseif Sys.isapple()
            startDir = _osaString(packageRoot())
            script = """
            set theFolder to choose folder with prompt "Select Output Folder" default location POSIX file "$startDir"
            return POSIX path of theFolder
            """
            return strip(read(Cmd(["osascript", "-e", script]), String))
        else
            startDir = packageRoot()
            zenity = _firstExecutable(("zenity",))
            kdialog = _firstExecutable(("kdialog",))

            if zenity !== nothing
                cmd = Cmd([
                    zenity,
                    "--file-selection",
                    "--directory",
                    "--title=Select Output Folder",
                    "--filename=$startDir/",
                ])
                return strip(read(cmd, String))
            elseif kdialog !== nothing
                cmd = Cmd([kdialog, "--getexistingdirectory", startDir])
                return strip(read(cmd, String))
            else
                println("No folder dialog found. Install zenity or kdialog, or enter paths manually.")
                return ""
            end
        end
    catch e
        println("Folder picker failed: ", e)
        return ""
    end
end
