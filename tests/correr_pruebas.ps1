# Corre la suite completa de pruebas headless del proyecto.
#
# Uso, desde la raíz del repo:
#   powershell -NoProfile -ExecutionPolicy Bypass -File tests\correr_pruebas.ps1
#
# Con -SoloCosmic termina tras el paso 3.
# Con -Completa no se salta ninguna prueba de Python aunque su huella no haya
# cambiado (y sella las que pasen). Sin -Completa, antes de encolar cada prueba
# listada en tests\huellas.json se consulta su huella con tests\huellas.py: si
# hay sello con la misma huella no se corre y se imprime
# "SALTADA <prueba>: nada suyo cambió desde que pasó". Al terminar, cada prueba
# que pasó se sella con la huella que tenía antes de correr.
#
# 1. Busca Godot_v4.7.2-stable_win64_console.exe en el PATH o en C:\Godot\4.7.2.
# 2. Compila Cosmic Engine (cosmic/compilar.ps1) e importa el proyecto en headless (.godot/ no está en git).
# 3. Pasa CTest: nucleo en C++ contra las referencias guardadas en cosmic/referencias/.
# 4. Reparte la suite en trabajos, con un tope de trabajos a la vez:
#      - port/tests/runner.gd (pruebas del motor en Godot), dividido en partes
#        (ver port/tests/reparto.gd), cada una con su propio user://.
#      - un proceso por cada tests/fusion/test_*.py y tests/hud_art/test_*.py:
#        python -I -B -m unittest discover -s <carpeta> -t . -p <archivo>
#        Si python no está en el PATH es una FALLA, no se salta.
#    La salida de cada trabajo se guarda en .scratch\suite_partes y, al terminar
#    todos, se imprime con un solo total de Godot ("N pruebas, M fallos") y un
#    "Ran N tests in" por carpeta de Python, seguidos de los tiempos.
# Corre todos los trabajos siempre y sale con 0 solo si todos pasan (1 si alguno
# falla).

param([switch]$SoloCosmic, [switch]$Completa)

$ErrorActionPreference = 'Stop'
$exeName = 'Godot_v4.7.2-stable_win64_console.exe'
$progressSeconds = 20
$memorySampleSeconds = 3
$slowestShown = 15
# El reparto de Godot es fijo (un fallo se repite igual); lo que cambia con la
# carga es cuantos trabajos corren a la vez.
$godotPartCount = 4
$maxJobs = 6
# La suite convive con otras: un trabajo solo arranca si la memoria que queda por
# comprometer cubre lo que va a pedir (MB, medido) mas un margen. Sin ningun
# trabajo propio en marcha arranca siempre.
$memoryMarginMB = 300
$godotMemoryMB = 350
$pyMemoryMB = 200
$heavyPyMemoryMB = @{ 'test_zone_thumbnails.py' = 1100; 'test_collision.py' = 1000 }
# Un trabajo recien arrancado todavia no ha pedido toda su memoria.
$memoryRampSeconds = 15
# Por debajo de esto, las pruebas que generan dos veces lo hacen en serie (dos
# generaciones de miniaturas a la vez piden unos 1100 MB).
$lowMemoryMB = 1500
# Carpetas de Python y los archivos que conviene arrancar primero por lentos.
$pyDirs = @('fusion', 'hud_art')
$pySlowFirst = @('test_zone_thumbnails.py', 'test_collision.py', 'test_water.py')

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
$appData = Join-Path $repoRoot '.scratch\appdata'
$env:APPDATA = $appData
New-Item -ItemType Directory -Force $appData | Out-Null

# La libreria tiene que estar antes de que Godot abra el proyecto.
$cosmicScript = Join-Path $repoRoot 'cosmic\compilar.ps1'
Write-Host "== Cosmic Engine: compilacion =="
& powershell -NoProfile -ExecutionPolicy Bypass -File $cosmicScript
if ($LASTEXITCODE -ne 0) {
    Write-Host "ERROR: Cosmic Engine no compila (codigo $LASTEXITCODE)"
    Write-Host "RESULTADO: FALLA"
    exit 4
}

Write-Host "== Importacion headless =="
$clock = [Diagnostics.Stopwatch]::StartNew()
& $godot --headless --path $portDir --import
$importCode = $LASTEXITCODE
if ($importCode -ne 0) {
    Write-Host "ERROR: la importacion fallo (codigo $importCode)"
    exit 3
}
$importSeconds = $clock.Elapsed.TotalSeconds

Write-Host "== Cosmic Engine: CTest =="
$cosmicClock = [Diagnostics.Stopwatch]::StartNew()
& powershell -NoProfile -ExecutionPolicy Bypass -File $cosmicScript -Pruebas
$cosmicOk = $LASTEXITCODE -eq 0
Write-Host "CTest: $([int]$cosmicClock.Elapsed.TotalSeconds) s"
if ($SoloCosmic) {
    if ($cosmicOk) { Write-Host "RESULTADO: OK (solo Cosmic Engine)"; exit 0 }
    Write-Host "RESULTADO: FALLA"
    exit 1
}

# Dentro del worktree, nunca en %TEMP%: otra suite puede estar corriendo.
$outDir = Join-Path $repoRoot '.scratch\suite_partes'
New-Item -ItemType Directory -Force $outDir | Out-Null

# Memoria (MB) que Windows aun puede comprometer.
function Get-FreeCommitMB {
    $os = Get-CimInstance Win32_OperatingSystem -ErrorAction SilentlyContinue
    if (-not $os) { return 0 }
    return [int]($os.FreeVirtualMemory / 1KB)
}

$env:SXG_SUITE_LOW_MEMORY = if ((Get-FreeCommitMB) -lt $lowMemoryMB) { '1' } else { '' }

# Un trabajo pendiente. Code queda en $null hasta conocer el codigo de salida
# real; Failure explica por que no llego a arrancar.
function New-Job2([string]$name, [string]$group, [string]$exe, [string]$arguments) {
    [pscustomobject]@{
        Name = $name
        Group = $group
        Exe = $exe
        Arguments = $arguments
        GodotPart = ''
        MemoryMB = $pyMemoryMB
        OutFile = Join-Path $outDir "$name.out.txt"
        ErrFile = Join-Path $outDir "$name.err.txt"
        Process = $null
        Code = $null
        Failure = $null
        Started = 0.0
        Seconds = $null
        Huella = $null
        Skipped = $false
    }
}

# Arranca un trabajo sin esperarlo.
function Start-Part($part) {
    try {
        foreach ($file in @($part.OutFile, $part.ErrFile)) {
            if (Test-Path -LiteralPath $file) { Remove-Item -LiteralPath $file -Force -ErrorAction Stop }
        }
        # El proceso hijo copia el entorno al arrancar.
        $env:SXG_SUITE_PARTE = $part.GodotPart
        $env:APPDATA = $appData
        if ($part.GodotPart) {
            $env:APPDATA = Join-Path $appData $part.Name
            New-Item -ItemType Directory -Force $env:APPDATA | Out-Null
        }
        $part.Started = $clock.Elapsed.TotalSeconds
        $part.Process = Start-Process -FilePath $part.Exe -ArgumentList $part.Arguments `
            -WorkingDirectory $repoRoot -NoNewWindow -PassThru `
            -RedirectStandardOutput $part.OutFile -RedirectStandardError $part.ErrFile `
            -ErrorAction Stop
        # Sin pedir el Handle ahora, PS 5.1 deja ExitCode vacio al terminar.
        $null = $part.Process.Handle
    } catch {
        $part.Failure = "no arranco: $($_.Exception.Message)"
    } finally {
        $env:SXG_SUITE_PARTE = ''
        $env:APPDATA = $appData
    }
}

# Cierra un proceso y todos sus descendientes.
function Stop-Tree([int]$id) {
    $children = @(Get-CimInstance Win32_Process -Filter "ParentProcessId=$id" -ErrorAction SilentlyContinue)
    Stop-Process -Id $id -Force -ErrorAction SilentlyContinue
    foreach ($child in $children) { Stop-Tree $child.ProcessId }
}

# Memoria (MB) que ocupan ahora todos los descendientes de este script.
function Get-SuiteMemoryMB {
    $all = @(Get-CimInstance Win32_Process -Property ProcessId, ParentProcessId, WorkingSetSize -ErrorAction SilentlyContinue)
    $pending = @($PID)
    $seen = @{ $PID = $true }
    $bytes = 0
    while ($pending.Count -gt 0) {
        $next = @()
        foreach ($p in $all) {
            if ($pending -contains $p.ParentProcessId -and -not $seen.ContainsKey([int]$p.ProcessId)) {
                $seen[[int]$p.ProcessId] = $true
                $next += [int]$p.ProcessId
                $bytes += $p.WorkingSetSize
            }
        }
        $pending = $next
    }
    return [int]($bytes / 1MB)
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

function Format-Seconds([double]$seconds) {
    return $seconds.ToString('0.0', [Globalization.CultureInfo]::InvariantCulture)
}

# Motivo por el que un trabajo no termino bien, o $null.
function Get-ExitProblem($part) {
    if ($part.Failure) { return "$($part.Name): $($part.Failure)" }
    if ($null -eq $part.Code) { return "$($part.Name): sin codigo de salida" }
    if ($part.Code -ne 0) { return "$($part.Name): codigo $($part.Code)" }
    return $null
}

$python = Get-Command python -ErrorAction SilentlyContinue
$godotJobs = @()
for ($i = 1; $i -le $godotPartCount; $i++) {
    $job = New-Job2 "godot$i" 'godot' $godot "--headless --path `"$portDir`" --script res://tests/runner.gd"
    $job.GodotPart = "$i/$godotPartCount"
    $job.MemoryMB = $godotMemoryMB
    $godotJobs += $job
}
$pyJobs = @()
if ($python) {
    foreach ($dir in $pyDirs) {
        foreach ($test in (Get-ChildItem -LiteralPath (Join-Path $repoRoot "tests\$dir") -Filter 'test_*.py' | Sort-Object Name)) {
            $job = New-Job2 "$dir-$($test.BaseName)" $dir $python.Source "-I -B -m unittest discover --durations $slowestShown -s tests\$dir -t . -p $($test.Name)"
            $job | Add-Member File $test.Name
            if ($heavyPyMemoryMB[$test.Name]) { $job.MemoryMB = $heavyPyMemoryMB[$test.Name] }
            $pyJobs += $job
        }
    }
}
# Huellas de las pruebas lentas de Python: se consultan antes de encolar y se
# sellan al terminar si pasaron. Ante cualquier duda (codigo distinto de 0 o 3)
# la prueba corre como siempre.
$huellaPy = Join-Path $repoRoot 'tests\huellas.py'
# Sin literal con tilde: PowerShell 5.1 lee el .ps1 sin BOM como ANSI.
$msjSalto = "nada suyo cambi$([char]0xF3) desde que pas$([char]0xF3)"
$huellaTests = @()
if ($python -and (Test-Path -LiteralPath $huellaPy)) {
    try {
        $huellaCfg = Get-Content -LiteralPath (Join-Path $repoRoot 'tests\huellas.json') -Raw -Encoding UTF8 | ConvertFrom-Json
        $huellaTests = @($huellaCfg.PSObject.Properties.Name)
    } catch {
        $huellaTests = @()
    }
}
foreach ($job in $pyJobs) {
    if (-not $python -or $huellaTests -notcontains $job.File) { continue }
    $out = & $python.Source -I -B $huellaPy consulta $job.File 2>$null
    $code = $LASTEXITCODE
    if ($code -eq 0 -or $code -eq 3) {
        $job.Huella = ([string](@($out) | Select-Object -Last 1)).Trim()
    }
    if (-not $Completa -and $code -eq 0) {
        $job.Skipped = $true
        Write-Host "SALTADA $($job.File): $msjSalto"
    }
}
$activePyJobs = @($pyJobs | Where-Object { -not $_.Skipped })
$queue = @()
foreach ($name in $pySlowFirst) { $queue += @($activePyJobs | Where-Object { $_.File -eq $name }) }
# Los lentos de Python y las partes de Godot arrancan juntos.
$head = @($queue | Select-Object -First ($maxJobs - $godotPartCount))
$queue = $head + $godotJobs + @($queue | Where-Object { $head -notcontains $_ }) +
    @($activePyJobs | Where-Object { $pySlowFirst -notcontains $_.File })

$peakMB = 0
try {
    $testClock = [Diagnostics.Stopwatch]::StartNew()
    $nextReport = $progressSeconds
    $nextSample = 0
    $next = 0
    $active = @()
    while ($next -lt $queue.Count -or $active.Count -gt 0) {
        while ($next -lt $queue.Count -and $active.Count -lt $maxJobs) {
            if ($active.Count -gt 0) {
                $pendingMB = 0
                foreach ($part in $active) {
                    if ($clock.Elapsed.TotalSeconds - $part.Started -lt $memoryRampSeconds) { $pendingMB += $part.MemoryMB }
                }
                if ((Get-FreeCommitMB) - $pendingMB -lt $queue[$next].MemoryMB + $memoryMarginMB) { break }
            }
            Start-Part $queue[$next]
            if ($queue[$next].Process) { $active += $queue[$next] }
            $next++
        }
        Start-Sleep -Milliseconds 200
        $still = @()
        foreach ($part in $active) {
            if ($part.Process.HasExited) {
                $part.Process.WaitForExit()
                $part.Code = $part.Process.ExitCode
                $part.Seconds = $clock.Elapsed.TotalSeconds - $part.Started
            } else {
                $still += $part
            }
        }
        $active = $still
        if ($testClock.Elapsed.TotalSeconds -ge $nextSample) {
            $peakMB = [Math]::Max($peakMB, (Get-SuiteMemoryMB))
            $nextSample = $testClock.Elapsed.TotalSeconds + $memorySampleSeconds
        }
        if ($testClock.Elapsed.TotalSeconds -ge $nextReport) {
            $names = ($active | ForEach-Object { $_.Name }) -join ', '
            Write-Host "... $([int]$testClock.Elapsed.TotalSeconds) s, en marcha: $names"
            $nextReport += $progressSeconds
        }
    }
} finally {
    foreach ($part in $queue) {
        if ($part.Process -and -not $part.Process.HasExited) { Stop-Tree $part.Process.Id }
    }
}

$slowest = New-Object Collections.Generic.List[object]
$godotErrors = @()
$pyErrors = @()
$total = 0
$failed = 0

$previousEncoding = [Console]::OutputEncoding
try {
    [Console]::OutputEncoding = New-Object Text.UTF8Encoding($false)

    Write-Host "== Pruebas Godot =="
    foreach ($part in $godotJobs) {
        $counted = $false
        foreach ($file in @($part.OutFile, $part.ErrFile)) {
            foreach ($line in (Read-Lines $file)) {
                if ($line -match '^TIEMPO (\d+) (.+)$') {
                    $slowest.Add([pscustomobject]@{ Seconds = [int]$Matches[1] / 1000.0; Name = $Matches[2] })
                } elseif ($line -match '^(\d+) pruebas, (\d+) fallos$') {
                    $total += [int]$Matches[1]
                    $failed += [int]$Matches[2]
                    $counted = $true
                } else {
                    [Console]::Out.WriteLine($line)
                }
            }
        }
        $problem = Get-ExitProblem $part
        if (-not $problem -and -not $counted) { $problem = "$($part.Name): sin total de pruebas" }
        if ($problem) {
            $godotErrors += $problem
            [Console]::Out.WriteLine("ERROR: $problem")
        }
    }
    [Console]::Out.WriteLine("$total pruebas, $failed fallos")
    if ($total -eq 0) { $godotErrors += '0 pruebas' }

    Write-Host "== Pruebas Python (tests/fusion y tests/hud_art) =="
    if (-not $python) {
        Write-Host "ERROR: no se encontro python en el PATH"
        $pyErrors += 'sin python'
    }
    foreach ($dir in $pyDirs) {
        if (-not $python) { break }
        $ran = 0
        $skippedInDir = 0
        $seconds = 0.0
        $counts = [ordered]@{}
        $ok = $true
        foreach ($part in @($pyJobs | Where-Object { $_.Group -eq $dir })) {
            if ($part.Skipped) {
                $skippedInDir++
                continue
            }
            $partRan = 0
            $inDurations = $false
            foreach ($file in @($part.OutFile, $part.ErrFile)) {
                foreach ($line in (Read-Lines $file)) {
                    if ($line -match '^Slowest test durations') {
                        $inDurations = $true
                    } elseif ($line -match '^Ran (\d+) tests? in ([\d.]+)s') {
                        $partRan = [int]$Matches[1]
                        $inDurations = $false
                    } elseif ($inDurations) {
                        if ($line -match '^([\d.]+)s\s+(\S+) \((.+)\)$') {
                            $slowest.Add([pscustomobject]@{
                                Seconds = [double]::Parse($Matches[1], [Globalization.CultureInfo]::InvariantCulture)
                                Name = $Matches[3]
                            })
                        }
                    } elseif ($line -match '^(OK|FAILED)( \((.*)\))?$') {
                        foreach ($pair in ([string]$Matches[3] -split ', ')) {
                            $key, $value = $pair -split '='
                            if ($value) { $counts[$key] = [int]$counts[$key] + [int]$value }
                        }
                    } else {
                        [Console]::Out.WriteLine($line)
                    }
                }
            }
            $ran += $partRan
            $seconds += [double]$part.Seconds
            $problem = Get-ExitProblem $part
            if (-not $problem -and $partRan -eq 0) { $problem = "$($part.Name): 0 pruebas" }
            if ($problem) {
                $ok = $false
                $pyErrors += $problem
                [Console]::Out.WriteLine("ERROR: $problem")
            } elseif ($part.Huella) {
                & $python.Source -I -B $huellaPy sella $part.File $part.Huella
                if ($LASTEXITCODE -ne 0) {
                    [Console]::Out.WriteLine("AVISO: no se pudo sellar la huella de $($part.File)")
                }
            }
        }
        if ($ran -eq 0 -and $skippedInDir -eq 0) { $pyErrors += "${dir}: 0 pruebas" }
        $detail = @($counts.Keys | ForEach-Object { "$_=$($counts[$_])" }) -join ', '
        $verdict = if ($ok) { 'OK' } else { 'FAILED' }
        if ($detail) { $verdict += " ($detail)" }
        [Console]::Out.WriteLine("Ran $ran tests in $(Format-Seconds $seconds)s")
        [Console]::Out.WriteLine($verdict)
    }

    Write-Host "== Tiempos =="
    Write-Host "Importacion: $(Format-Seconds $importSeconds) s"
    foreach ($part in ($queue | Sort-Object Seconds -Descending)) {
        Write-Host "Proceso $($part.Name): $(Format-Seconds ([double]$part.Seconds)) s"
    }
    Write-Host "Las $slowestShown pruebas mas lentas (sin contar setUpClass):"
    foreach ($item in ($slowest | Sort-Object Seconds -Descending | Select-Object -First $slowestShown)) {
        Write-Host "  $(Format-Seconds $item.Seconds) s  $($item.Name)"
    }
    Write-Host "Memoria pico de la suite: $peakMB MB"
    Write-Host "Tiempo total: $(Format-Seconds $clock.Elapsed.TotalSeconds) s"
} finally {
    [Console]::OutputEncoding = $previousEncoding
}

Write-Host "== Resumen =="
foreach ($part in @($pyJobs | Where-Object { $_.Skipped })) {
    Write-Host "SALTADA $($part.File): $msjSalto"
}
if ($cosmicOk) { Write-Host "Cosmic: OK" } else { Write-Host "Cosmic: FALLA (CTest)" }
if ($godotErrors.Count -eq 0) { Write-Host "Godot:  OK" } else { Write-Host "Godot:  FALLA ($($godotErrors -join '; '))" }
if ($pyErrors.Count -eq 0) { Write-Host "Python: OK" } else { Write-Host "Python: FALLA ($($pyErrors -join '; '))" }
if (-not $cosmicOk -or $godotErrors.Count -ne 0 -or $pyErrors.Count -ne 0) {
    Write-Host "RESULTADO: FALLA"
    exit 1
}
Write-Host "RESULTADO: OK"
exit 0
