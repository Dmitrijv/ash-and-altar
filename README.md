# Ash & Altar

Ash & Altar is a 2D colony defense game built with Godot 4.8 Standard, typed GDScript and the Compatibility renderer.

**Windows (x86-64)** is the only supported platform. Linux and macOS have no export presets or CI coverage.

## Run on Windows

**From source** — Clone the repository and double-click [Play.cmd](Play.cmd) in the repository root. First-time setup requires internet access, Windows PowerShell and `curl.exe`. It downloads Godot into `output/godot-tools/` and imports the game assets. Later runs work offline. Use [Install.cmd](Install.cmd) for setup only.

**From a Windows package** — Keep all files together and run `Ash-and-Altar.exe`. The package runs offline without a separate Godot installation.

The [optional C++ build](docs/godot.md#c-acceleration) speeds up terrain painting, hearth routes and combat searches. The [240 × 160 prototype](docs/godot.md#performance-checks) uses a separate profile. Regular journeys stay at 120 × 80.

**From the editor** — Import [godot/project.godot](godot/project.godot) in Godot 4.8 Standard and press **F5**.

## Development

Start with the [main roadmap](docs/roadmap.md) for the larger world, settlement life and performance targets. The [world benchmarks](docs/world-benchmarks.md) cover map sizes, battles, saves and pathfinding.

See the [Windows build guide](docs/godot.md) for command-line setup, tests, exports and save locations. See also the [codebase map](AGENTS.md) and [asset credits and licenses](docs/art-sources.md).
