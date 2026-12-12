$ErrorActionPreference = 'Stop'
$directory = Join-Path $PSScriptRoot '../output/godot-tools'
New-Item -ItemType Directory -Force -Path $directory | Out-Null

function Get-GodotArchive($name, $sha256) {
    $file = Join-Path $directory $name
    if (!(Test-Path -LiteralPath $file)) {
        curl.exe -fLsS --retry 3 "https://github.com/godotengine/godot-builds/releases/download/4.8-stable/$name" -o "$file.part"
        if ($LASTEXITCODE) { throw "Download failed for $name" }
        Move-Item -LiteralPath "$file.part" -Destination $file
    }
    if ((Get-FileHash -LiteralPath $file).Hash -ne $sha256) { throw "Invalid digest for $name" }
    return $file
}

$editor = Get-GodotArchive 'Godot_v4.8-stable_win64.exe.zip' 'a7e86c1dcbf8a1846f5f26c3d35a2bdd222459b5fc74c52f13f4422941e38001'
Expand-Archive -LiteralPath $editor -DestinationPath $directory -Force
# Keep editor settings and templates inside ignored output.
New-Item -ItemType File -Path (Join-Path $directory '_sc_') -Force | Out-Null
$templates = Get-GodotArchive 'Godot_v4.8-stable_export_templates.tpz' 'b8469c093e25fab3b78c8e3e12474cd962550116ba363eac7bb83adc9c730c78'
$target = Join-Path $directory 'editor_data/export_templates/4.8.stable'
New-Item -ItemType Directory -Force -Path $target | Out-Null
tar.exe -xf $templates -C $target --strip-components=1 templates/windows_release_x86_64.exe templates/version.txt
if ($LASTEXITCODE) { throw 'Template extraction failed' }
