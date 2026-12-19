# Gera build\MMA-Ragdoll.exe. Precisa dos export templates do Godot 4.8 instalados.
$ErrorActionPreference = "Stop"
$root = Split-Path $PSScriptRoot -Parent
$godot = (Get-ChildItem "$env:LOCALAPPDATA\Microsoft\WinGet\Packages\GodotEngine.GodotEngine_*\Godot_v4.8*_console.exe" | Select-Object -First 1).FullName
New-Item -ItemType Directory -Force "$root\build" | Out-Null
& $godot --headless --path "$root\game" --export-release Windows
if (Test-Path "$root\build\MMA-Ragdoll.exe") { "pronto: $root\build\MMA-Ragdoll.exe" } else { throw "build falhou" }
