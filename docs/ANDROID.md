# Android: APK de prueba (A140)

APK de depuración para un solo teléfono, el del propietario. **No se publica ni se sube a git** (AGENTS.md, «Distribución»): el paquete se escribe en `.scratch/`, que está ignorado por git. La configuración vive en `port/export_presets.cfg` (preset «Android prueba»: arm64-v8a, APK sin compilación Gradle, identificador `org.sonicxgclassic.prueba`, nombre visible «Sonic XG+ Classic», versión 0.1, pantalla inmersiva, sin permisos ni internet, sin pruebas ni herramientas dentro).

## Requisitos (una sola vez)

1. Godot 4.7.2 estándar con las **plantillas de exportación** de esa versión exacta (editor: *Editor → Manage Export Templates → Download and Install*).
2. Un **JDK 17** y el **Android SDK** con platform-tools, build-tools y el nivel de API que pida Godot 4.7.2 (la documentación oficial de exportación a Android lo detalla).
3. El **keystore de depuración de Android** (Godot usa el de por omisión de Android, `debug.keystore` en la carpeta `.android/` del usuario; si no existe, lo crea cualquier guía estándar de Android con `keytool`).
4. Las rutas del SDK y del JDK se configuran en el **editor** (*Editor Settings → Export → Android*) o con las variables de entorno `ANDROID_HOME` y `JAVA_HOME`. Nunca en archivos del repo.

## Exportar en headless

Desde la raíz del repo (cmd o PowerShell):

```text
C:/Godot/4.7.2/Godot_v4.7.2-stable_win64_console.exe --headless --path port --import
C:/Godot/4.7.2/Godot_v4.7.2-stable_win64_console.exe --headless --path port --export-debug "Android prueba" .scratch/apk/SonicXGClassic-prueba.apk
```

La primera orden importa recursos si `.godot/` falta (tras un clon o un worktree nuevo). La ruta de salida es relativa a la carpeta desde la que se corre; si se corre desde otra carpeta, ajustarla. Godot firma en modo depuración con el keystore de por omisión.

## Instalar en el teléfono

Con la depuración USB activada en el teléfono:

```text
adb devices
adb install -r .scratch/apk/SonicXGClassic-prueba.apk
```

`-r` reinstala conservando los datos. Para desinstalar: `adb uninstall org.sonicxgclassic.prueba`.

## Qué lleva dentro el APK

Todo el proyecto (recursos e imágenes importadas) más los archivos que el juego abre con `FileAccess` en marcha, añadidos por el filtro `include_filter`: `*.json` (niveles: colisión, agua y layout; manifiestos de imágenes; animaciones; fuente y cintas de menú; GUI del HUD; catálogo de audio; escenas de vuelo) y `*.sxr` (replays). El `exclude_filter` saca pruebas y herramientas: `engine/tests`, `engine/debug`, `port/tests` y `.scratch`. Sin Gradle: Godot empaqueta con sus plantillas estándar.

## Iconos

Los iconos aprobados viven en `port/assets/ui/icon/`: `icon.png` (256 px, `application/config/icon`), `icon.ico` (`application/config/windows_native_icon`), `icon_192.png` (192 px, `launcher_icons/main_192x192`), `icon_foreground.png` (432 px, `launcher_icons/adaptive_foreground_432x432`), `icon_background.png` (432 px, `launcher_icons/adaptive_background_432x432`) e `icon_monochrome.png` (432 px, `launcher_icons/adaptive_monochrome_432x432`).
