# A290: genera los archivos de la demo (PC y/o Android). No publica nada.
#
#   powershell -NoProfile -ExecutionPolicy Bypass -File tools/exportar_demo.ps1 [-Plataforma PC|Android|Android32|Todo] [-Godot ruta] [-Salida carpeta]
#
# Firma de Android: Godot la lee de GODOT_ANDROID_KEYSTORE_RELEASE_PATH, _USER y
# _PASSWORD. Las pone quien exporta; aqui no se guardan ni se imprimen.
# Texto en ASCII: PowerShell 5.1 lee mal los .ps1 UTF-8 sin BOM.
param(
    [ValidateSet("PC", "Android", "Android32", "Todo")]
    [string]$Plataforma = "Todo",
    [string]$Godot = "C:\Godot\4.7.2\Godot_v4.7.2-stable_win64_console.exe",
    [string]$Salida = ""
)

$ErrorActionPreference = "Stop"

$Repo = Split-Path -Parent $PSScriptRoot
$Proyecto = Join-Path $Repo "port"
if ($Salida -eq "") { $Salida = Join-Path $Repo ".scratch\demo" }
$Salida = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($Salida)

$VariablesFirma = @(
    "GODOT_ANDROID_KEYSTORE_RELEASE_PATH",
    "GODOT_ANDROID_KEYSTORE_RELEASE_USER",
    "GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD"
)

$Destinos = @{
    "PC"      = @{ Preset = "Demo PC"; Archivo = "pc\SonicXGPlusClassic-demo.exe"; Plantilla = "windows_release_x86_64.exe" }
    "Android"   = @{ Preset = "Demo Android"; Archivo = "android\SonicXGPlusClassic-demo.apk"; Plantilla = "android_release.apk" }
    "Android32" = @{ Preset = "Demo Android 32"; Archivo = "android32\SonicXGPlusClassic-demo-32bits.apk"; Plantilla = "android_release.apk" }
}

function Stop-Exportacion([string]$Mensaje) {
    Write-Host "ERROR: $Mensaje"
    exit 1
}

# Los valores de firma nunca salen por pantalla, ni dentro de la salida de Godot.
function Hide-Secretos([string]$Texto) {
    foreach ($nombre in $VariablesFirma) {
        $valor = [Environment]::GetEnvironmentVariable($nombre)
        if ($valor) { $Texto = $Texto.Replace($valor, "***") }
    }
    return $Texto
}

if (-not (Test-Path -LiteralPath $Godot -PathType Leaf)) {
    Stop-Exportacion "no existe Godot en '$Godot' (usa -Godot)."
}
if ($Plataforma -eq "Todo") { $Elegidas = @("PC", "Android", "Android32") } else { $Elegidas = @($Plataforma) }

# Plantillas y firma se comprueban antes de exportar nada.
$version = (& $Godot --version | Select-Object -Last 1)
if ($version -notmatch '^(\d+(\.\d+)+\.[a-z0-9]+)') {
    Stop-Exportacion "no se pudo leer la version de Godot ('$version')."
}
$Plantillas = Join-Path $env:APPDATA "Godot\export_templates\$($Matches[1])"
foreach ($p in $Elegidas) {
    $plantilla = Join-Path $Plantillas $Destinos[$p].Plantilla
    if (-not (Test-Path -LiteralPath $plantilla -PathType Leaf)) {
        Stop-Exportacion "falta la plantilla de exportacion de ${p}: $plantilla (Godot > Editor > Manage Export Templates)."
    }
}
if (($Elegidas -contains "Android") -or ($Elegidas -contains "Android32")) {
    $faltan = @($VariablesFirma | Where-Object { -not [Environment]::GetEnvironmentVariable($_) })
    if ($faltan.Count -gt 0) {
        Stop-Exportacion "faltan variables de firma de Android: $($faltan -join ', ')."
    }
    if (-not (Test-Path -LiteralPath $env:GODOT_ANDROID_KEYSTORE_RELEASE_PATH -PathType Leaf)) {
        Stop-Exportacion "GODOT_ANDROID_KEYSTORE_RELEASE_PATH no apunta a un archivo."
    }
}

$Generados = @()
foreach ($p in $Elegidas) {
    $destino = Join-Path $Salida $Destinos[$p].Archivo
    $carpeta = Split-Path -Parent $destino
    New-Item -ItemType Directory -Force -Path $carpeta | Out-Null
    # Un archivo de una corrida anterior no puede pasar por el de esta.
    if (Test-Path -LiteralPath $destino) { Remove-Item -LiteralPath $destino -Force }

    Write-Host "Exportando $p ($($Destinos[$p].Preset))..."
    $logSalida = Join-Path $Salida "exportar_$p.out.log"
    $logError = Join-Path $Salida "exportar_$p.err.log"
    $argumentos = "--headless --path `"$Proyecto`" --export-release `"$($Destinos[$p].Preset)`" `"$destino`""
    $inicio = Get-Date
    $proceso = Start-Process -FilePath $Godot -ArgumentList $argumentos -NoNewWindow -Wait -PassThru `
        -RedirectStandardOutput $logSalida -RedirectStandardError $logError

    $registro = @()
    foreach ($log in @($logSalida, $logError)) {
        $texto = Get-Content -LiteralPath $log -Raw -Encoding UTF8
        if ($texto) {
            $limpio = Hide-Secretos $texto
            Set-Content -LiteralPath $log -Value $limpio -Encoding UTF8
            $registro += $limpio -split "`r?`n"
        }
    }
    $errores = @($registro | Where-Object { $_ -cmatch '^\s*((SCRIPT|USER|SHADER) )?ERROR:' })

    $fallo = ""
    if ($proceso.ExitCode -ne 0) { $fallo = "Godot salio con codigo $($proceso.ExitCode)" }
    elseif ($errores.Count -gt 0) { $fallo = "Godot imprimio $($errores.Count) errores" }
    elseif (-not (Test-Path -LiteralPath $destino -PathType Leaf)) { $fallo = "no se genero $destino" }
    if ($fallo -ne "") {
        $registro | Select-Object -Last 40 | ForEach-Object { Write-Host $_ }
        # Un archivo de una exportacion fallida no debe quedar listo para subir.
        if (Test-Path -LiteralPath $destino) { Remove-Item -LiteralPath $destino -Force }
        Stop-Exportacion "${p}: $fallo. Registros: $logSalida y $logError"
    }
    $Generados += Get-ChildItem -LiteralPath $carpeta -File | Where-Object { $_.LastWriteTime -ge $inicio }
}

Write-Host ""
Write-Host "Archivos generados:"
foreach ($archivo in $Generados) {
    $hash = (Get-FileHash -LiteralPath $archivo.FullName -Algorithm SHA256).Hash
    Write-Host "$($archivo.FullName)  $($archivo.Length) bytes  SHA256 $hash"
}
