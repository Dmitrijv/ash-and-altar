param(
    [ValidateSet('Export', 'Install', 'Play')][string]$Mode = 'Export',
    [ValidatePattern('^[0-9]{1,9}$')][string]$Seed
)

$ErrorActionPreference = 'Stop'
$directory = Join-Path $PSScriptRoot '../output/godot-tools'
New-Item -ItemType Directory -Force -Path $directory | Out-Null

function Get-GodotArchive($name, $sha256) {
    $file = Join-Path $directory $name
    if (!(Test-Path -LiteralPath $file)) {
        Write-Host "Downloading $name..."
        curl.exe -fLsS --retry 3 "https://github.com/godotengine/godot-builds/releases/download/4.8-stable/$name" -o "$file.part"
        if ($LASTEXITCODE) { throw "Download failed for $name" }
        Move-Item -LiteralPath "$file.part" -Destination $file
    }
    if ((Get-FileHash -LiteralPath $file).Hash -ne $sha256) { throw "Invalid digest for $name" }
    return $file
}

function Install-AshKernels {
    $cmake = Get-Command cmake.exe -ErrorAction SilentlyContinue | Select-Object -ExpandProperty Source
    if (!$cmake) {
        $finder = "${env:ProgramFiles(x86)}\Microsoft Visual Studio\Installer\vswhere.exe"
        if (Test-Path -LiteralPath $finder) {
            $cmake = & $finder -latest -products '*' -find 'Common7\IDE\CommonExtensions\Microsoft\CMake\CMake\bin\cmake.exe'
        }
    }
    if (!$cmake) { throw 'Install Visual Studio Build Tools with Desktop development with C++, CMake and Python 3. See docs/godot.md.' }

    $source = Join-Path $PSScriptRoot '../native'
    $build = Join-Path $PSScriptRoot '../output/native'
    $target = Join-Path $PSScriptRoot '../godot/native'
    if ($Mode -ne 'Play' -or !(Test-Path -LiteralPath "$build/CMakeCache.txt")) {
        & $cmake -S $source -B $build -A x64
        if ($LASTEXITCODE) { throw 'Native setup failed. Check the C++ toolchain and Python 3 in docs/godot.md.' }
    }
    & $cmake --build $build --config Release --parallel
    if ($LASTEXITCODE) { throw 'Native build failed' }
    & $cmake --install $build --config Release --prefix $target
    if ($LASTEXITCODE) { throw 'Native install failed. Close the game and editor before rebuilding.' }
}

Install-AshKernels

$name = 'Godot_v4.8-stable_win64'
$editor = Join-Path $directory "$name.exe"
$console = Join-Path $directory "${name}_console.exe"
if ($Mode -ne 'Play' -or !(Test-Path -LiteralPath $editor) -or !(Test-Path -LiteralPath $console)) {
    $archive = Get-GodotArchive "$name.exe.zip" 'a7e86c1dcbf8a1846f5f26c3d35a2bdd222459b5fc74c52f13f4422941e38001'
    Expand-Archive -LiteralPath $archive -DestinationPath $directory -Force
    # Keep editor settings and templates inside ignored output.
    New-Item -ItemType File -Path (Join-Path $directory '_sc_') -Force | Out-Null
}

if ($Mode -ne 'Export') {
    $project = Join-Path $PSScriptRoot '../godot'
    Write-Host 'Preparing game assets...'
    & $console --headless --quiet --path $project --import
    if ($LASTEXITCODE) { throw 'Godot asset import failed' }

    if ($Mode -eq 'Play') {
        $arguments = @('--path', '.')
        if ($Seed) { $arguments += @('--', "--seed=$Seed") }
        Start-Process -FilePath $editor -WorkingDirectory $project -ArgumentList $arguments
    }
    return
}

$templates = Get-GodotArchive 'Godot_v4.8-stable_export_templates.tpz' 'b8469c093e25fab3b78c8e3e12474cd962550116ba363eac7bb83adc9c730c78'
$target = Join-Path $directory 'editor_data/export_templates/4.8.stable'
New-Item -ItemType Directory -Force -Path $target | Out-Null
tar.exe -xf $templates -C $target --strip-components=1 templates/windows_release_x86_64.exe templates/version.txt
if ($LASTEXITCODE) { throw 'Template extraction failed' }
