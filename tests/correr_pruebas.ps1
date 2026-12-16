# Corre la suite completa de pruebas headless del proyecto.
#
# Uso, desde la raíz del repo:
#   powershell -NoProfile -ExecutionPolicy Bypass -File tests\correr_pruebas.ps1
#
# 1. Busca Godot_v4.7.2-stable_win64_console.exe en el PATH o en C:\Godot\4.7.2.
# 2. Importa el proyecto en headless (.godot/ no está en git).
# 3. Corre port/tests/runner.gd (pruebas del motor en Godot).
# 4. Corre las pruebas de Python de tests/fusion desde la raíz del repo:
#      python -I -B -m unittest discover -s tests\fusion -t . -p "test_*.py"
#    Si python no está en el PATH es una FALLA, no se salta.
# Corre las dos partes siempre, imprime un resumen de cada una y sale con 0
# solo si las dos pasan (1 si alguna falla).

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

# user:// propio de este worktree: dos suites a la vez (ejecutor, verificacion,
# publicacion) no se pisan los archivos temporales de las pruebas. Godot lo
# busca dentro de APPDATA; Python no lo usa aqui (corre con -I).
$env:APPDATA = Join-Path $repoRoot '.scratch\appdata'
New-Item -ItemType Directory -Force $env:APPDATA | Out-Null

Write-Host "== Importacion headless =="
& $godot --headless --path $portDir --import
$importCode = $LASTEXITCODE
if ($importCode -ne 0) {
    Write-Host "ERROR: la importacion fallo (codigo $importCode)"
    exit 3
}

Write-Host "== Pruebas Godot =="
& $godot --headless --path $portDir --script res://tests/runner.gd
$godotCode = $LASTEXITCODE

Write-Host "== Pruebas Python (tests/fusion y tests/hud_art) =="
$pyCode = $null
$python = Get-Command python -ErrorAction SilentlyContinue
if (-not $python) {
    Write-Host "ERROR: no se encontro python en el PATH"
    $pyCode = 'sin python'
} else {
    Push-Location $repoRoot
    try {
        $pyCode = 0
        foreach ($dir in @("tests\fusion", "tests\hud_art")) {
            & $python.Source -I -B -m unittest discover -s $dir -t . -p "test_*.py"
            if ($LASTEXITCODE -ne 0) { $pyCode = $LASTEXITCODE }
        }
    } finally {
        Pop-Location
    }
}

Write-Host "== Resumen =="
if ($godotCode -eq 0) { Write-Host "Godot:  OK" } else { Write-Host "Godot:  FALLA (codigo $godotCode)" }
if ($pyCode -eq 0) { Write-Host "Python: OK" } else { Write-Host "Python: FALLA ($pyCode)" }
if ($godotCode -ne 0 -or $pyCode -ne 0) {
    Write-Host "RESULTADO: FALLA"
    exit 1
}
Write-Host "RESULTADO: OK"
exit 0
