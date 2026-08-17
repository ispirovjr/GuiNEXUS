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

Closing the browser tab stops the local GuiNEXUS server. If no browser can be
opened automatically, copy the printed localhost URL into a browser.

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
    BrowserGUI.jl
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
