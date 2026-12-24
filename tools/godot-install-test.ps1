# Use a disposable installation and a test-only profile shared between consecutive boots.
param([switch]$Headless, [string]$PreviousBuild)
$ErrorActionPreference = 'Stop'
$root = Join-Path ([System.IO.Path]::GetTempPath()) ("Ash-Altar-" + [guid]::NewGuid().ToString('N'))
$install = Join-Path $root 'install'
$package = Join-Path $PSScriptRoot '../output/godot'
$driver = (Join-Path $root 'route.gd').Replace('\', '/')
New-Item -ItemType Directory -Path $install | Out-Null
Copy-Item -LiteralPath (Join-Path $PSScriptRoot '../godot/tests/route.gd') -Destination $driver
$profileId = Split-Path -Leaf $root
Write-Output "Temporary installation $root"

function Test-JourneyBoot($phase, $build, $marker) {
    foreach ($file in 'Ash-and-Altar.exe','Ash-and-Altar.pck','Godot.txt','cinzel.txt','jersey10.txt') {
        Copy-Item -LiteralPath (Join-Path $build $file) -Destination $install -Force
    }
    if (Test-Path -LiteralPath (Join-Path $build 'ash_kernels.dll')) {
        foreach ($file in 'ash_kernels.dll','godot-cpp.txt') {
            Copy-Item -LiteralPath (Join-Path $build $file) -Destination $install -Force
        }
    }
    $log = Join-Path $root "$phase.log"
    $arguments = @('--log-file',('"' + $log + '"'),'--',$phase,$profileId)
    if ($Headless) { $arguments = @('--headless') + $arguments }
    $game = Start-Process -FilePath (Join-Path $install 'Ash-and-Altar.exe') -ArgumentList $arguments -WindowStyle Hidden -WorkingDirectory $install -PassThru
    # Allow the 15-night driver its full five minutes plus startup and shutdown.
    if (!$game.WaitForExit(325000)) {
        $game.Kill()
        throw "$phase timed out, see $log"
    }
    $messages = Get-Content -LiteralPath $log -Raw
    Write-Output $messages
    if ($game.ExitCode -or !$messages.Contains($marker) -or $messages.Contains('ERROR:')) {
        throw "$phase failed, see $log"
    }
}

# The production PCK is unmodified. Only this test copy knows about the driver.
$override = Join-Path $install 'override.cfg'
Set-Content -LiteralPath $override -Value @"
[application]
config/name="Ash and Altar install tests"

[autoload]
Verify="$driver"
"@
if (!$PreviousBuild) { $PreviousBuild = $package }
Test-JourneyBoot 'install' $PreviousBuild 'Installation checkpoint passed.'
Test-JourneyBoot 'continue' $package 'Native journey passed'

# Keep the logs and captures without retaining another copy of the game.
Remove-Item -LiteralPath (Join-Path $install 'Ash-and-Altar.exe'), (Join-Path $install 'Ash-and-Altar.pck')
