# Build the larger map in a separate project, package and user profile.
param([string]$Godot = "$PSScriptRoot/../output/godot-tools/Godot_v4.8-stable_win64_console.exe")
$ErrorActionPreference = 'Stop'
$root = (Resolve-Path "$PSScriptRoot/..").Path
$folder = Join-Path $root 'output/world-240'
$project = Join-Path $folder 'godot'
$release = Join-Path $folder 'output/godot'
New-Item -Path $project,$release -ItemType Directory -Force | Out-Null
Get-ChildItem -LiteralPath "$root/godot" -Force -Exclude '.godot','export_credentials.cfg' |
    Copy-Item -Destination $project -Recurse -Force

function Set-PrototypeValue($file, $original, $replacement) {
    $path = Join-Path $project $file
    $source = [IO.File]::ReadAllText($path)
    if (!$source.Contains($original)) { throw "Missing $original in $file" }
    [IO.File]::WriteAllText($path, $source.Replace($original, $replacement))
}

Set-PrototypeValue 'project.godot' 'config/name="Ash and Altar"' 'config/name="Ash and Altar 240 prototype"'
Set-PrototypeValue 'sim/data.gd' 'const WORLD_SCALE := 1' 'const WORLD_SCALE := 2'

& $Godot --headless --path $project --import
if ($LASTEXITCODE) { throw 'Prototype import failed' }
& $Godot --headless --path $project --export-release "Windows Desktop" "$release/Ash-and-Altar.exe"
if ($LASTEXITCODE) { throw 'Prototype export failed' }
& $Godot --headless --path $project --script res://tests/licenses.gd
if ($LASTEXITCODE) { throw 'Prototype notices failed' }
Write-Output "Prototype ready at $release/Ash-and-Altar.exe"
