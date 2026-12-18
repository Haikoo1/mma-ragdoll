# Roda os testes headless. Uso: powershell -File tools\test.ps1 [pose fighter ...]
$ErrorActionPreference = 'Continue'
$godot = $env:GODOT
if (-not $godot) {
    $godot = Get-ChildItem "$env:LOCALAPPDATA\Microsoft\WinGet\Packages\GodotEngine.GodotEngine_*" -Filter '*_console.exe' -Recurse -ErrorAction SilentlyContinue |
        Select-Object -First 1 -ExpandProperty FullName
}
if (-not $godot) { Write-Error 'Godot nao encontrado. Defina a variavel GODOT.'; exit 2 }
$game = Join-Path $PSScriptRoot '..\game'

& $godot --headless --path $game --import | Out-Null
$log = & $godot --headless --fixed-fps 120 --path $game -s res://tests/runner.gd -- @args 2>&1 | ForEach-Object { "$_" }
$code = $LASTEXITCODE
$log | ForEach-Object { $_ }
# erro de script nao derruba o processo sozinho
if ($code -eq 0 -and ($log -match 'SCRIPT ERROR|Parse Error')) { $code = 1 }
exit $code
