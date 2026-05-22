# GuiNEXUS

GuiNEXUS is a source-installed desktop GUI for the `NeoNEXUS` and
`CosmoNEXUS` cosmic-web pipelines. It is the lightweight installation path:
no portable build scripts, no bundled distribution artifacts, and no local
path dependencies.

`NeoNEXUS` and `CosmoNEXUS` are pulled from the Julia registries through
`Project.toml`.

NB: For linux builds, you need to use the experimental linux branch. 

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

GuiNEXUS uses WebKitGTK through `Webviews.jl`. On Linux, install the WebKitGTK
development package before launching:

```bash
# Ubuntu / Debian
sudo apt install libwebkit2gtk-4.1-dev

# Fedora
sudo dnf install webkit2gtk4.1-devel

# Arch
sudo pacman -S webkit2gtk
```

If your distribution ships only WebKitGTK 4.0, install the matching package
instead.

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

# NeoNEXUS

For further information on the core NeoNEXUS package, the extension of CosmoNEXUS or the overall project, see respectively:

[github.com/ispirovjr/NeoNEXUS.jl](https://github.com/ispirovjr/NeoNEXUS.jl)

[github.com/ispirovjr/CosmoNEXUS.jl](https://github.com/ispirovjr/CosmoNEXUS.jl)

[www.astro.rug.nl/mmf-nexus/](https://www.astro.rug.nl/mmf-nexus/)
