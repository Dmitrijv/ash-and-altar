param(
    [string]$Release = "$PSScriptRoot/../output/godot/Ash-and-Altar.exe",
    [switch]$Small,
    [switch]$Realtime,
    [switch]$Rally,
    [switch]$Stress
)
$ErrorActionPreference = 'Stop'
$folder = Join-Path $PSScriptRoot '../output/battle-profile'
New-Item -ItemType Directory -Force -Path $folder | Out-Null
$folder = (Resolve-Path -LiteralPath $folder).Path
$driver = (Resolve-Path -LiteralPath "$PSScriptRoot/../godot/tests/world/battle.gd").Path.Replace('\', '/')
Copy-Item -LiteralPath $Release -Destination "$folder/Battle.exe" -Force
Copy-Item -LiteralPath ([IO.Path]::ChangeExtension($Release, 'pck')) -Destination "$folder/Battle.pck" -Force
$kernels = Join-Path (Split-Path -Parent $Release) 'ash_kernels.dll'
Copy-Item -LiteralPath $kernels -Destination $folder -Force
Set-Content -LiteralPath "$folder/override.cfg" -Value @"
[application]
config/name="Ash and Altar battle profile"
run/flush_stdout_on_print=true
[display]
window/size/mode=0
[autoload]
Profile="$driver"
"@
$arguments = '--windowed --resolution 1280x720 --position -4000,-4000 --disable-vsync --audio-driver Dummy --log-file battle.log'
if ($Small -or $Realtime -or $Rally -or $Stress) { $arguments += ' --' }
if ($Small) { $arguments += ' --small' }
if ($Realtime) { $arguments += ' --realtime' }
if ($Rally) { $arguments += ' --rally' }
if ($Stress) { $arguments += ' --stress' }
$game = Start-Process -FilePath "$folder/Battle.exe" -WorkingDirectory $folder -WindowStyle Hidden -ArgumentList $arguments -PassThru
if (!$game.WaitForExit(240000)) {
    $game.Kill()
    throw "Battle profile timed out, see $folder/battle.log"
}
$messages = Get-Content -LiteralPath "$folder/battle.log" -Raw
Write-Output $messages
if ($game.ExitCode -or !$messages.Contains('Battle profile complete.') -or $messages.Contains('ERROR:')) {
    throw 'Battle profile failed'
}
