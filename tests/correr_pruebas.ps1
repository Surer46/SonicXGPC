# Corre la suite completa de pruebas headless del proyecto.
#
# Uso, desde la raíz del repo:
#   powershell -NoProfile -ExecutionPolicy Bypass -File tests\correr_pruebas.ps1
#
# 1. Busca Godot_v4.7.2-stable_win64_console.exe en el PATH o en C:\Godot\4.7.2.
# 2. Importa el proyecto en headless (.godot/ no está en git).
# 3. Corre a la vez, como tres procesos:
#      - port/tests/runner.gd (pruebas del motor en Godot).
#      - las pruebas de Python de tests/fusion y las de tests/hud_art, cada
#        carpeta desde la raíz del repo:
#        python -I -B -m unittest discover -s <carpeta> -t . -p "test_*.py"
#        Si python no está en el PATH es una FALLA, no se salta.
#    La salida de cada proceso se guarda en .scratch\suite_partes y se imprime
#    entera cuando terminan los tres.
# Corre las dos partes siempre, imprime un resumen de cada una y sale con 0
# solo si las dos pasan (1 si alguna falla).

$ErrorActionPreference = 'Stop'
$exeName = 'Godot_v4.7.2-stable_win64_console.exe'
$progressSeconds = 20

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

# Dentro del worktree, nunca en %TEMP%: otra suite puede estar corriendo.
$outDir = Join-Path $repoRoot '.scratch\suite_partes'
New-Item -ItemType Directory -Force $outDir | Out-Null

# Arranca una parte sin esperarla. Code queda en $null hasta conocer el codigo
# de salida real; Failure explica por que no llego a arrancar.
function Start-Part([string]$name, [string]$exe, [string]$arguments) {
    $part = [pscustomobject]@{
        Name = $name
        OutFile = Join-Path $outDir "$name.out.txt"
        ErrFile = Join-Path $outDir "$name.err.txt"
        Process = $null
        Code = $null
        Failure = $null
    }
    try {
        foreach ($file in @($part.OutFile, $part.ErrFile)) {
            if (Test-Path -LiteralPath $file) { Remove-Item -LiteralPath $file -Force -ErrorAction Stop }
        }
        $part.Process = Start-Process -FilePath $exe -ArgumentList $arguments `
            -WorkingDirectory $repoRoot -NoNewWindow -PassThru `
            -RedirectStandardOutput $part.OutFile -RedirectStandardError $part.ErrFile `
            -ErrorAction Stop
        # Sin pedir el Handle ahora, PS 5.1 deja ExitCode vacio al terminar.
        $null = $part.Process.Handle
    } catch {
        $part.Failure = "no arranco: $($_.Exception.Message)"
    }
    return $part
}

# Cierra un proceso y todos sus descendientes.
function Stop-Tree([int]$id) {
    $children = @(Get-CimInstance Win32_Process -Filter "ParentProcessId=$id" -ErrorAction SilentlyContinue)
    Stop-Process -Id $id -Force -ErrorAction SilentlyContinue
    foreach ($child in $children) { Stop-Tree $child.ProcessId }
}

# Python escribe en la pagina ANSI y Godot en UTF-8: cada linea que no sea
# UTF-8 valido se lee como ANSI, para que las tildes salgan bien.
function Read-Lines([string]$file) {
    if (-not (Test-Path -LiteralPath $file)) { return }
    $strict = New-Object Text.UTF8Encoding($false, $true)
    $latin = [Text.Encoding]::GetEncoding(28591)
    # Latin-1 conserva cada byte como un caracter: permite partir por lineas.
    $raw = $latin.GetString([IO.File]::ReadAllBytes($file))
    if ($raw.Length -eq 0) { return }
    if ($raw.EndsWith("`n")) { $raw = $raw.Substring(0, $raw.Length - 1) }
    foreach ($line in $raw.Split("`n")) {
        $bytes = $latin.GetBytes($line.TrimEnd("`r"))
        try { $strict.GetString($bytes) } catch { [Text.Encoding]::Default.GetString($bytes) }
    }
}

function Write-Part($part) {
    foreach ($file in @($part.OutFile, $part.ErrFile)) {
        foreach ($line in (Read-Lines $file)) { [Console]::Out.WriteLine($line) }
    }
    if ($part.Failure) { [Console]::Out.WriteLine("ERROR: $($part.Name) $($part.Failure)") }
}

# Codigo de una parte de unittest: 0 solo si salio con 0 y ejecuto alguna prueba.
function Get-UnittestResult($part) {
    if ($part.Failure) { return "$($part.Name): $($part.Failure)" }
    if ($null -eq $part.Code) { return "$($part.Name): sin codigo de salida" }
    if ($part.Code -ne 0) { return "$($part.Name): codigo $($part.Code)" }
    $ran = Read-Lines $part.ErrFile | Select-String -Pattern '^Ran (\d+) tests? in' | Select-Object -Last 1
    if (-not $ran -or [int]$ran.Matches[0].Groups[1].Value -eq 0) { return "$($part.Name): 0 pruebas" }
    return $null
}

$parts = @()
$godotPart = $null
$pyParts = @()
$python = Get-Command python -ErrorAction SilentlyContinue
try {
    $godotPart = Start-Part 'godot' $godot "--headless --path `"$portDir`" --script res://tests/runner.gd"
    $parts += $godotPart
    if ($python) {
        foreach ($dir in @('fusion', 'hud_art')) {
            $part = Start-Part $dir $python.Source "-I -B -m unittest discover -s tests\$dir -t . -p `"test_*.py`""
            $parts += $part
            $pyParts += $part
        }
    }

    $clock = [Diagnostics.Stopwatch]::StartNew()
    $nextReport = $progressSeconds
    while ($true) {
        $running = @($parts | Where-Object { $_.Process -and -not $_.Process.HasExited })
        if ($running.Count -eq 0) { break }
        if ($clock.Elapsed.TotalSeconds -ge $nextReport) {
            $names = ($running | ForEach-Object { $_.Name }) -join ', '
            Write-Host "... $([int]$clock.Elapsed.TotalSeconds) s, en marcha: $names"
            $nextReport += $progressSeconds
        }
        Start-Sleep -Milliseconds 500
    }
    foreach ($part in $parts) {
        if ($part.Process) {
            $part.Process.WaitForExit()
            $part.Code = $part.Process.ExitCode
        }
    }
} finally {
    foreach ($part in $parts) {
        if ($part.Process -and -not $part.Process.HasExited) { Stop-Tree $part.Process.Id }
    }
}

$previousEncoding = [Console]::OutputEncoding
try {
    [Console]::OutputEncoding = New-Object Text.UTF8Encoding($false)
    Write-Host "== Pruebas Godot =="
    Write-Part $godotPart
    Write-Host "== Pruebas Python (tests/fusion y tests/hud_art) =="
    if (-not $python) { Write-Host "ERROR: no se encontro python en el PATH" }
    foreach ($part in $pyParts) { Write-Part $part }
} finally {
    [Console]::OutputEncoding = $previousEncoding
}

$godotOk = (-not $godotPart.Failure) -and ($null -ne $godotPart.Code) -and ($godotPart.Code -eq 0)
$pyErrors = @()
if (-not $python) { $pyErrors += 'sin python' }
foreach ($part in $pyParts) {
    $problem = Get-UnittestResult $part
    if ($problem) { $pyErrors += $problem }
}

Write-Host "== Resumen =="
if ($godotOk) {
    Write-Host "Godot:  OK"
} elseif ($godotPart.Failure) {
    Write-Host "Godot:  FALLA ($($godotPart.Failure))"
} else {
    Write-Host "Godot:  FALLA (codigo $($godotPart.Code))"
}
if ($pyErrors.Count -eq 0) { Write-Host "Python: OK" } else { Write-Host "Python: FALLA ($($pyErrors -join '; '))" }
if (-not $godotOk -or $pyErrors.Count -ne 0) {
    Write-Host "RESULTADO: FALLA"
    exit 1
}
Write-Host "RESULTADO: OK"
exit 0
