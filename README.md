# GuiNEXUS

GuiNEXUS is a source-installed desktop GUI for the `NeoNEXUS` and
`CosmoNEXUS` cosmic-web pipelines. 

`NeoNEXUS` and `CosmoNEXUS` are pulled from the Julia registries through
`Project.toml`.

## Install

Install Julia 1.10 or newer, then run:

```bash
git clone https://github.com/ispirovjr/GuiNEXUS.git
cd GuiNEXUS
julia install.jl
```

The installer activates the project, installs registry dependencies,
precompiles packages where possible, and writes launch scripts.

## Launch

```bash
# Windows
.\launch.bat

# Linux / macOS
./launch.sh
```

Manual launch:

```bash
julia --threads=auto --project=. -e "using GuiNEXUS; startGui()"
```

## Pipelines

| Pipeline | Input | Package |
|---|---|---|
| MMF Classic | Density field | NeoNEXUS |
| NEXUS+ | Density field | NeoNEXUS |
| NEXUS Tidal | Density field | CosmoNEXUS |
| NEXUS Div | Velocity divergence field | CosmoNEXUS |
| NEXUS Shear | Shear tensor, optionally with divergence | CosmoNEXUS |

## Input Data

Supported formats are `.h5`, `.hdf5`, `.jld2`, and `.npy`.

Scalar inputs must be 3D cubic arrays. Shear inputs must be 5D arrays with
shape `(Nx, Ny, Nz, 3, 3)`. For traceless shear input, provide the matching
3D divergence field in the GUI.

Results are written to `NEXUS_RESULT.jld2` in the selected output directory.

## Linux Notes

GuiNEXUS uses WebKitGTK through `Webviews.jl`. The current Linux backend loads
`libwebkit2gtk-4.0.so.37`, so installing only WebKitGTK 4.1 or 6.0 is not
enough. On Linux, install the WebKitGTK 4.0 runtime package before launching:

```bash
# Ubuntu / Debian
sudo apt install libwebkit2gtk-4.0-37

# Fedora
sudo dnf install webkit2gtk4.0

# Arch
sudo pacman -S webkit2gtk
```

If you are building other software against WebKitGTK, install the matching
`-dev` or `-devel` package too. GuiNEXUS itself only needs the runtime library.

## Development

```bash
julia --project=. -e "using Pkg; Pkg.test()"
```

Project layout:

```text
GuiNEXUS/
  Project.toml
  install.jl
  launch.bat
  launch.sh
  src/
    GuiNEXUS.jl
    FileIO.jl
    FilePickers.jl
    Pipeline.jl
    GUI.jl
  gui/
    index.html
  test/
    runtests.jl
```

## NeoNEXUS

For more information on NeoNEXUS, CosmoNEXUS or the overall project, see respectively:

https://github.com/ispirovjr/NeoNEXUS.jl
https://github.com/ispirovjr/CosmoNEXUS.jl
https://www.astro.rug.nl/mmf-nexus
