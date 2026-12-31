# Compila Cosmic Engine (cosmic/README.md) y copia la libreria a port/cosmic/bin.
#
#   powershell -NoProfile -ExecutionPolicy Bypass -File cosmic\compilar.ps1 [-Pruebas] [-Exportar]
#
# Sin opciones: solo la libreria de PC de depuracion, la que usan las pruebas.
# -Pruebas:  ademas vuelca los datos del juego y pasa CTest (necesita port/.godot).
# -Exportar: ademas la de PC final y las de Android de 64 y 32 bits.
# Salida: 0 bien, 1 fallo, 2 falta una herramienta.
param([switch]$Pruebas, [switch]$Exportar)

$ErrorActionPreference = 'Stop'
$cosmic = $PSScriptRoot
$repo = Split-Path -Parent $cosmic
$port = Join-Path $repo 'port'
$build = Join-Path $cosmic 'construido'
$generated = Join-Path $build 'generado'
$bin = Join-Path $port 'cosmic\bin'

# Fuera de git: compilador y godot-cpp. Version exacta de cada uno en README.md.
$third = if ($env:COSMIC_TERCEROS) { $env:COSMIC_TERCEROS } else { 'C:\ProyectosNE\CosmicEngine\terceros' }
$sdk = if ($env:ANDROID_HOME) { $env:ANDROID_HOME } else { Join-Path $env:USERPROFILE 'AppData\Local\Android\Sdk' }
$tools = Join-Path $sdk 'cmake\3.22.1\bin'
$cmake = Join-Path $tools 'cmake.exe'
$ctest = Join-Path $tools 'ctest.exe'
$ninja = Join-Path $tools 'ninja.exe'
$clang = Join-Path $third 'llvm-mingw\bin\clang++.exe'
$ndk = Join-Path $sdk 'ndk\28.2.13676358\build\cmake\android.toolchain.cmake'
$godot = 'C:\Godot\4.7.2\Godot_v4.7.2-stable_win64_console.exe'
$needed = @($cmake, $ctest, $ninja, $clang, $godot, (Join-Path $third 'godot-cpp\CMakeLists.txt'))
if ($Exportar) { $needed += $ndk }
foreach ($file in $needed) {
    if (-not (Test-Path -LiteralPath $file)) {
        Write-Host "ERROR: falta $file (ver cosmic\README.md)"
        exit 2
    }
}
$ErrorActionPreference = 'Continue'
New-Item -ItemType Directory -Force $bin, (Join-Path $generated 'datos') | Out-Null

function Invoke-Step([string]$what, [string]$exe, [string[]]$arguments) {
    $clock = [Diagnostics.Stopwatch]::StartNew()
    $output = & $exe @arguments
    if ($LASTEXITCODE -ne 0) {
        $output | Select-Object -Last 60 | ForEach-Object { Write-Host $_ }
        Write-Host "ERROR: $what (codigo $LASTEXITCODE)"
        exit 1
    }
    Write-Host "$what : OK ($([int]$clock.Elapsed.TotalSeconds) s)"
}

function Convert-Slashes([string]$path) { return $path.Replace('\', '/') }

# Compila una variante y copia su libreria, solo si cambio.
function Build-Variant([string]$name, [string]$target, [string]$library, [string]$copyAs, [string[]]$options, [string[]]$targets) {
    $dir = Join-Path $build $name
    if (-not (Test-Path (Join-Path $dir 'build.ninja'))) {
        Invoke-Step "Configurar $name" $cmake (@('-S', $cosmic, '-B', $dir, '-G', 'Ninja', "-DCMAKE_MAKE_PROGRAM=$(Convert-Slashes $ninja)",
            '-DCMAKE_BUILD_TYPE=Release', "-DGODOTCPP_TARGET=$target",
            "-DCOSMIC_TERCEROS=$(Convert-Slashes $third)", "-DCOSMIC_GENERADO=$(Convert-Slashes $generated)") + $options)
    }
    Invoke-Step "Compilar $name" $cmake (@('--build', $dir, '-j', '4', '--target') + $targets)
    $from = Join-Path $dir $library
    $to = Join-Path $bin $copyAs
    if (-not (Test-Path $to) -or (Get-FileHash $from).Hash -ne (Get-FileHash $to).Hash) {
        Copy-Item -LiteralPath $from -Destination $to -Force -ErrorAction Stop
    }
}

# Las constantes salen siempre de physics_constants.gd (regla 7 de AGENTS.md).
# Se comparan antes de copiar para no recompilar sin motivo.
$new = Join-Path $generated 'constantes.nuevo'
Invoke-Step 'Constantes' $godot @('--headless', '--path', (Join-Path $cosmic 'herramientas'), '--script', 'res://genera_constantes.gd',
    '--', (Join-Path $port 'engine\physics_constants.gd'), $new)
$header = Join-Path $generated 'constantes.h'
if (-not (Test-Path $header) -or (Get-FileHash $new).Hash -ne (Get-FileHash $header).Hash) {
    Copy-Item -LiteralPath $new -Destination $header -Force
}

$pc = @("-DCMAKE_CXX_COMPILER=$(Convert-Slashes $clang)")
Build-Variant 'pc' 'template_debug' 'libcosmic_engine.dll' 'libcosmic_engine.debug.dll' $pc @('cosmic_engine', 'prueba_md_trig', 'prueba_terreno', 'prueba_jugador_terreno', 'prueba_movimiento')

if ($Exportar) {
    Build-Variant 'pc-final' 'template_release' 'libcosmic_engine.dll' 'libcosmic_engine.dll' $pc @('cosmic_engine')
    foreach ($abi in @(@('arm64', 'arm64-v8a'), @('arm32', 'armeabi-v7a'))) {
        $android = @("-DCMAKE_TOOLCHAIN_FILE=$(Convert-Slashes $ndk)", "-DANDROID_ABI=$($abi[1])", '-DANDROID_PLATFORM=android-24', '-DANDROID_STL=c++_static')
        Build-Variant $abi[0] 'template_debug' 'libcosmic_engine.so' "libcosmic_engine.debug.$($abi[0]).so" $android @('cosmic_engine')
        Build-Variant "$($abi[0])-final" 'template_release' 'libcosmic_engine.so' "libcosmic_engine.$($abi[0]).so" $android @('cosmic_engine')
    }
}

if ($Pruebas) {
    $data = Join-Path $generated 'datos'
    Get-ChildItem -LiteralPath $data -File | Remove-Item -Force
    foreach ($dump in @('vuelca_md_trig', 'vuelca_terreno', 'vuelca_jugador_terreno', 'vuelca_movimiento')) {
        Invoke-Step $dump $godot @('--headless', '--path', $port, '--script', (Join-Path $cosmic "herramientas\$dump.gd"), '--', $data)
    }
    Push-Location (Join-Path $build 'pc')
    & $ctest '--output-on-failure' '-j' '4'
    $code = $LASTEXITCODE
    Pop-Location
    if ($code -ne 0) { Write-Host "ERROR: CTest (codigo $code)"; exit 1 }
}
exit 0
