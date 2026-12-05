# Corre la suite completa de pruebas headless del proyecto.
#
# Uso, desde la raíz del repo:
#   powershell -NoProfile -ExecutionPolicy Bypass -File tests\correr_pruebas.ps1
#
# 1. Busca Godot_v4.7.2-stable_win64_console.exe en el PATH o en C:\Godot\4.7.2.
# 2. Importa el proyecto en headless (.godot/ no está en git).
# 3. Corre port/tests/runner.gd.
# Sale con 0 solo si todo pasa.

$ErrorActionPreference = 'Stop'
$exeName = 'Godot_v4.7.2-stable_win64_console.exe'

$godot = $null
$cmd = Get-Command $exeName -ErrorAction SilentlyContinue
if ($cmd) {
    $godot = $cmd.Source
} elseif (Test-Path "C:\Godot\4.7.2\$exeName") {
    $godot = "C:\Godot\4.7.2\$exeName"
}
if (-not $godot) {
    Write-Host "ERROR: no se encontro $exeName en el PATH ni en C:\Godot\4.7.2"
    exit 2
}

$repoRoot = Split-Path -Parent $PSScriptRoot
$portDir = Join-Path $repoRoot 'port'
Write-Host "Godot: $godot"
Write-Host "Proyecto: $portDir"

# Godot escribe errores en stderr; no deben detener el script.
$ErrorActionPreference = 'Continue'

Write-Host "== Importacion headless =="
& $godot --headless --path $portDir --import
$importCode = $LASTEXITCODE
if ($importCode -ne 0) {
    Write-Host "ERROR: la importacion fallo (codigo $importCode)"
    exit 3
}

Write-Host "== Pruebas =="
& $godot --headless --path $portDir --script res://tests/runner.gd
$testCode = $LASTEXITCODE
if ($testCode -ne 0) {
    Write-Host "RESULTADO: FALLA (codigo $testCode)"
    exit 1
}
Write-Host "RESULTADO: OK"
exit 0
