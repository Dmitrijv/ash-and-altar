# Ash & Altar

Ash & Altar is a 2D colony defense game built with Godot 4.8 Standard, typed GDScript and the Compatibility renderer.

**Windows (x86-64)** is the only supported platform. Linux and macOS have no export presets or CI coverage.

## Run on Windows

**From source** — Install Visual Studio Build Tools with Desktop development with C++, the Windows SDK, CMake 3.25+ and Python 3. Clone the repository and double-click [Play.cmd](Play.cmd) in the repository root. First-time setup uses Windows PowerShell, `curl.exe` and internet access to download Godot and godot-cpp, build the [native extension](docs/godot.md#c-acceleration) and import the game assets. Later runs work offline. Use [Install.cmd](Install.cmd) for setup only.

**From a Windows package** — Keep all files together and run `Ash-and-Altar.exe`. The package runs offline without a separate Godot installation.

On **New Journey**, press **C / LB / L1** or click **Change size** to switch between **Large** (240 × 160 tiles, the default) and **Small** (120 × 80). The size stays with the journey through retries and altar crossings. [Pre-update journeys](docs/release.md#journey-compatibility) require a fresh start. Settings carry over.

**From the editor** — Run [Install.cmd](Install.cmd), then import [godot/project.godot](godot/project.godot) in Godot 4.8 Standard and press **F5**.

## Development

Start with the [main roadmap](docs/roadmap.md) for the larger world, settlement life and performance targets. The [world benchmarks](docs/world-benchmarks.md) cover map sizes, battles, saves and pathfinding.

See the [Windows build guide](docs/godot.md) for command-line setup, tests, exports and save locations. See also the [codebase map](AGENTS.md) and [asset credits and licenses](docs/art-sources.md).
