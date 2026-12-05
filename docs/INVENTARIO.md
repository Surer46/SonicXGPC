# Inventario — Sonic XG Classic: Community's Cut

Lo empieza el orquestador en la Fase 0; el Ejecutor B lo completa en la Fase 1 (versión de Fusion, extensiones, frames/zonas, framerate y constantes de física originales).

## Regla para las herramientas de la Fase 1

> **Toda salida de descompiladores, extractores e importadores se guarda en `decompiled/`, nunca en `original/`.**
> `original/` es solo lectura (regla 1 de `AGENTS.md`). Si una herramienta escribe por defecto junto al archivo de entrada
> (por ejemplo, una carpeta `Dump/` al lado del `.exe`), se le indica la ruta de salida o se trabaja sobre una copia
> del `.exe` dentro de `decompiled/`.

## Archivo descargado

| Campo | Valor |
|---|---|
| Archivo | `original/sonic-xg-classic-community-s-cut.rar` |
| Origen | Descarga de Game Jolt (página de Sonic XG Classic: Community's Cut) |
| Tamaño | 124,360,531 bytes |
| SHA-256 | `a1ff38f9bfc1be97ac448eab43003f129440a696652810bc7db748258ed46312` |
| Fecha de descarga | 2026-12-04 |
| Copiado a `original/` | 2026-12-04 (hash verificado después de copiar: coincide) |

## Contenido extraído (`original/juego/`)

El `.rar` contiene un solo archivo: el ejecutable independiente de Fusion, con los datos del juego incrustados.

| Archivo | Tamaño | SHA-256 |
|---|---|---|
| `original/juego/Sonic XG Classic Community's Cut/Sonic XG Classic Community's Cut.exe` | 134,676,594 bytes | `20ca977231a1a5ed7dd975c33372ed2be0a56ff5c70654ed8d7f05f0f929a74a` |

Fecha de modificación dentro del `.rar`: 2023-07-03.

## Protección de `original/`

Dos capas, aplicadas el 2026-12-04:

1. **Atributo de solo lectura** en todos los archivos y carpetas (`attrib +R /S /D`). Protege los archivos, pero por sí
   solo no impide crear archivos nuevos dentro de las carpetas.
2. **Regla de denegación (ACL)** en `original/` para el usuario `SHIVER\hiver`, heredada a subcarpetas y archivos
   (`ContainerInherit, ObjectInherit`). Niega: escribir datos, crear archivos y carpetas, escribir atributos y
   atributos extendidos, borrar y borrar contenido. La lectura sigue permitida.

Comprobado el 2026-12-04: crear un archivo (en `original/` y en una subcarpeta), crear una carpeta, escribir, renombrar,
quitar el atributo de solo lectura y borrar fallan con acceso denegado. Leer funciona y los SHA-256 siguen coincidiendo.

> **Por qué no `icacls /deny ...:(W,D,DC)`:** `icacls` agrega `Synchronize` a toda regla de denegación, y negar
> `Synchronize` bloquea también la **lectura** (abrir un archivo lo pide). Por eso la regla se aplicó con `Set-Acl`:
>
> ```powershell
> $o = "C:\ProyectosNE\SXGPC\original"; $u = "$env:USERDOMAIN\$env:USERNAME"
> $acl = Get-Acl $o
> $rights = [Security.AccessControl.FileSystemRights]'WriteData,AppendData,WriteExtendedAttributes,WriteAttributes,Delete,DeleteSubdirectoriesAndFiles'
> $acl.AddAccessRule((New-Object Security.AccessControl.FileSystemAccessRule($u, $rights, 'ContainerInherit,ObjectInherit', 'None', 'Deny')))
> Set-Acl -Path $o -AclObject $acl
> ```

**Para revertir** (por ejemplo, si hay que reemplazar la descarga), en PowerShell:

```powershell
icacls "C:\ProyectosNE\SXGPC\original" /remove:d "$env:USERDOMAIN\$env:USERNAME"
```

Eso quita solo la regla de denegación. Para quitar también el atributo de solo lectura:
`attrib -R "C:\ProyectosNE\SXGPC\original\*" /S /D`. Al terminar, volver a aplicar ambas capas.

## Versión del juego

| Fuente | Resultado |
|---|---|
| Nombre del `.rar` y del `.exe` | Sin número de versión |
| Recurso de versión del `.exe` | `FileVersion` y `ProductVersion` vacíos. `FileDescription`: "Sonic XG, but complete". `CompanyName`: "Joseph Waters & Euan Gallacher" |
| Texto plano del `.exe` | No aparece "1.2.0" ni otra versión del juego (los datos de Fusion van comprimidos) |
| Cabecera del `.mfa` (`Version`) | Vacía (`""`). `AppName`: `"Sonic XG Classic: Community's Cut"`. `Author` y `Copyright`: `"Joseph Waters & Euan Gallacher"` |
| Frame `[01]` (1-based `[02]`, handle `18`) `Title Screen` | Sin objetos `String` ni cadenas de versión en objetos ni eventos (24 objetos: 1 `Backdrop`, 19 `Active`, 4 extensiones). Si aparece en pantalla, sería dentro de un sprite gráfico |
| Frame `[41]` (1-based `[42]`, handle `1`) `Credits` | Objeto `String` (handle `5211`, nombre `"String"`): texto literal incluye `"XG Classic: Community's Cut brought to you by: Darlex"` (confirma edición *Community's Cut*), pero **no** contiene `"1.2.0"` ni ningún número de versión |
| Escaneo de los 56 frames del `.mfa` | Ningún objeto `String`, `Formatted Text`, `Alterable String` ni datos de extensión contiene `"1.2.0"` |
| Pantalla del juego | **Pendiente:** confirmar a mano en pantalla (título u opciones) |

**Versión esperada: 1.2.0 (según `docs/PLAN.md`). Sin confirmar en los archivos.** El texto de `[41] Credits` (objeto `String`, handle `5211`) confirma que se trata de *Sonic XG Classic: Community's Cut* (Darlex), pero no aparece el número literal `1.2.0`.

## Pistas para la Fase 1 (confirmadas en B1/B2)

- Confirmado en B1 y B2: **Clickteam Fusion 2.5+ — Build 292.22** (runtime Unicode `PAMU`, `.mfa` reconstruido `MFU2`, `ProductVersion = 3`, `ProductBuild = 292`).
- Descompilador usado: **NebulaFD** (build `a24d4d1`, registro en `decompiled/_nebula/Logs/latest.log`, 0 errores). Salida en `decompiled/_nebula/Dumps/Sonic XG Classic Community's Cut/` (`SonicXGClassic-compressed 16by9ONLY.mfa`, 10,106 imágenes en `Images/`, 175 sonidos en `Sounds/`, 30 archivos en `Packed Data/`).

## Propiedades de la aplicación (desde el `.mfa`)

| Campo | Valor |
|---|---|
| Archivo `.mfa` | `SonicXGClassic-compressed 16by9ONLY.mfa` (162,729,030 bytes, magia `MFU2`) |
| Nombre de aplicación | `Sonic XG Classic: Community's Cut` |
| Autor / Copyright | `Joseph Waters & Euan Gallacher` |
| Tamaño de ventana | `427 × 224` píxeles (16:9) |
| Framerate | `60` fps |
| Frames | `56` |
| Bancos en `.mfa` | `10,106` imágenes (handles `0..15505`), `6` fuentes, `175` sonidos, `0` pistas MIDI |
| Frames de Final Fall (comprobado por nombre) | Índice 0-based `[09]` (1-based `[10]`, handle Fusion `3`): **`Final Fall Act 1`** (`12000 × 4000`); índice 0-based `[10]` (1-based `[11]`, handle Fusion `6`): **`Final Fall Act 2`** (`15000 × 2000`). Coincide con la estimación 1-based `[10]` y `[11]` de B1. |

## Extensiones usadas (cruzadas con `DUMP\Packed Data`)

El `.mfa` declara **15 extensiones** en su tabla de extensiones; las 15 coinciden uno a uno con los `.mfx` de `DUMP\Packed Data\`. El paquete añade además 1 extensión de movimiento (`pinball.mvx`), 2 DLLs del runtime (`mmfs2.dll`, `cctrans.dll`), 8 filtros de imagen (`.ift`) y 4 filtros de audio (`.sft`), totalizando los 30 archivos de `Packed Data\`.

| Handle | Archivo `.mfx` | Nombre en `.mfa` | En `DUMP\Packed Data` | Uso observado |
|---:|---|---|---|---|
| 0 | `kcini.mfx` | `kcini` | Sí | INI (guardado/configuración) |
| 1 | `AppPriority.mfx` | `AppPriority` | Sí | Prioridad de proceso |
| 2 | `kcwctrl.mfx` | `kcwctrl` | Sí | Window Control (ventana/pantalla completa) |
| 3 | `Blowfish.mfx` | `Blowfish` | Sí | Cifrado de partidas |
| 4 | `KcBoxB.mfx` | `KcBoxB` | Sí | Background System Box (paneles/rellenos) |
| 5 | `Parallaxer.mfx` | `Parallaxer` | Sí | Fondos con paralaje |
| 6 | `mode7ex.mfx` | `mode7ex` | Sí | Modo 7 (Special Stages) |
| 7 | `Layer.mfx` | `Layer` | Sí | Control de capas en tiempo de ejecución |
| 8 | `DirectShow.mfx` | `DirectShow` | Sí | Reproducción multimedia |
| 9 | `kcpica.mfx` | `kcpica` | Sí | Active Picture |
| 10 | `AssArray.mfx` | `AssArray` | Sí | Associative Array |
| 11 | `Perspective.mfx` | `Perspective` | Sí | Efecto de perspectiva |
| 12 | `txtblt.mfx` | `txtblt` | Sí | Text Blitter (fuentes bitmap/HUD) |
| 13 | `DRPC.mfx` | `DRPC` | Sí | Discord Rich Presence |
| 14 | `kcfile.mfx` | `kcfile` | Sí | File Object |

Otros archivos en `DUMP\Packed Data\` (15): `pinball.mvx` (movimiento), `mmfs2.dll` (runtime Build 292.22), `cctrans.dll` (transiciones), `aviflt.ift`, `bmpflt.ift`, `fliflt.ift`, `gifflt.ift`, `jpgflt.ift`, `pcxflt.ift`, `pngflt.ift`, `tgaflt.ift`, `modflt.sft`, `mp3flt.sft`, `oggflt.sft`, `waveflt.sft`.

## Tabla completa de frames (56 frames, coincide 1:1 con `latest.log`)

> Nota sobre numeración: **Índice (0-based)** es el orden secuencial en el `.mfa` (`0..55`, usado por `mfa_reader.py frame`); **N.º (1-based)** es el orden usado en B1 (`1..56`); **Handle (`latest.log`)** es el identificador interno de Fusion impreso por NebulaFD como `Frame [<handle>] '<nombre>' found.`.

| Índice (0-based) | N.º (1-based) | Handle (`latest.log`) | Nombre | Tamaño (px) | Capas |
|---:|---:|---:|---|---|---:|
| 0 | 1 | 41 | `Introduction` | 427 × 240 | 2 |
| 1 | 2 | 18 | `Title Screen` | 427 × 224 | 3 |
| 2 | 3 | 0 | `Menu` | 427 × 224 | 4 |
| 3 | 4 | 22 | `Data Select` | 760 × 224 | 4 |
| 4 | 5 | 2 | `Hidden Palace` | 1000 × 1280 | 7 |
| 5 | 6 | 32 | `Bonus Stage Controller` | 427 × 224 | 3 |
| 6 | 7 | 31 | `Special Stages` | 320 × 1000 | 6 |
| 7 | 8 | 49 | `The Doomsday` | 427 × 224 | 4 |
| 8 | 9 | 9 | `Death Egg Fall` | 320 × 480 | 1 |
| 9 | 10 | 3 | **`Final Fall Act 1`** | 12000 × 4000 | 7 |
| 10 | 11 | 6 | **`Final Fall Act 2`** | 15000 × 2000 | 7 |
| 11 | 12 | 4 | `Peak Panic Act 1` | 15000 × 2000 | 7 |
| 12 | 13 | 8 | `Peak Panic Act 2` | 30000 × 6000 | 7 |
| 13 | 14 | 10 | `Wood Works Act 1` | 15000 × 2500 | 7 |
| 14 | 15 | 15 | `Wood Works Act 2` | 15000 × 2500 | 7 |
| 15 | 16 | 7 | `Desert Dash Act 1` | 15000 × 4000 | 7 |
| 16 | 17 | 16 | `Desert Dash Act 2` | 15000 × 4000 | 7 |
| 17 | 18 | 13 | `Palm Paradiso Act 1` | 20000 × 2000 | 7 |
| 18 | 19 | 28 | `Palm Paradiso Act 2` | 16500 × 2000 | 7 |
| 19 | 20 | 19 | `Cosmic Chasm Act 1` | 15000 × 2000 | 7 |
| 20 | 21 | 20 | `Cosmic Chasm Act 2` | 15000 × 2000 | 7 |
| 21 | 22 | 52 | `Golden Gate Act 1` | 27000 × 5000 | 7 |
| 22 | 23 | 53 | `Golden Gate Act 2` | 35000 × 11000 | 7 |
| 23 | 24 | 27 | `Hydro Haven Act 1` | 15000 × 2700 | 7 |
| 24 | 25 | 17 | `Hydro Haven Act 2` | 15000 × 4000 | 7 |
| 25 | 26 | 38 | `Cyber City Zone` | 40000 × 3000 | 7 |
| 26 | 27 | 33 | `(Cyber City Act 2 would've gone here)` | 640 × 480 | 1 |
| 27 | 28 | 25 | `Robotic Resort Act 1` | 20000 × 2000 | 7 |
| 28 | 29 | 21 | `Robotic Resort Act 2` | 20000 × 2000 | 7 |
| 29 | 30 | 12 | `Chaos Central Act 1` | 20000 × 3000 | 7 |
| 30 | 31 | 24 | `Chaos Central Act 2` | 20000 × 5000 | 7 |
| 31 | 32 | 46 | `Sunken Star Act 1` | 15000 × 4000 | 7 |
| 32 | 33 | 54 | `Sunken Star Act 2` | 15000 × 5000 | 7 |
| 33 | 34 | 23 | `Furious Finale Act 1` | 15000 × 2000 | 7 |
| 34 | 35 | 42 | `Furious Finale Act 2` | 427 × 224 | 5 |
| 35 | 36 | 55 | `Furious Finale Act 2 cutscene` | 427 × 840 | 3 |
| 36 | 37 | 50 | `**Dummy Frame**` | 427 × 224 | 1 |
| 37 | 38 | 39 | `Furious Finale Act 3` | 427 × 224 | 5 |
| 38 | 39 | 11 | `Furious Finale Act 3 cutscene` | 427 × 224 | 3 |
| 39 | 40 | 40 | `Continue screen` | 640 × 480 | 2 |
| 40 | 41 | 29 | `Try Again...` | 640 × 480 | 2 |
| 41 | 42 | 1 | `Credits` | 427 × 224 | 3 |
| 42 | 43 | 14 | `Good Ending Confirmation` | 427 × 224 | 2 |
| 43 | 44 | 43 | `Good Ending Logo` | 640 × 480 | 2 |
| 44 | 45 | 5 | `Bonus Stage 1 Green` | 30000 × 2600 | 7 |
| 45 | 46 | 30 | `Bonus Stage 2 Light Blue` | 30000 × 2600 | 7 |
| 46 | 47 | 34 | `Bonus Stage 3 Purple` | 30000 × 2600 | 7 |
| 47 | 48 | 35 | `Bonus Stage 4 Orange` | 30000 × 3500 | 7 |
| 48 | 49 | 36 | `Bonus Stage 5 Blue` | 30000 × 2600 | 7 |
| 49 | 50 | 37 | `Bonus Stage 6 Grey` | 30000 × 2600 | 7 |
| 50 | 51 | 26 | `Bonus Stage 7 Red` | 30000 × 2600 | 7 |
| 51 | 52 | 44 | `Did you collect all those Chaos Emeralds?` | 320 × 480 | 2 |
| 52 | 53 | 47 | `Knuckles' Final Fall Cutscene` | 640 × 480 | 4 |
| 53 | 54 | 51 | `The Destruction of Angel Island` | 640 × 480 | 7 |
| 54 | 55 | 48 | `Level Select` | 427 × 480 | 3 |
| 55 | 56 | 45 | `**Deleted Frame**` | 427 × 224 | 1 |

## Eventos y constantes de física en el `.mfa`

- **Eventos presentes:** Sí. En el `.mfa`, los eventos por frame viven inmediatamente después de `FrameInstances` en la sección **`FrameEvents`** (cabecera `uint16 version=1030, uint16 frameType=0`), dentro de los sub-bloques etiquetados **`Evts`** (lista de eventos, condiciones y acciones) y **`EvOb`** (objetos y qualifiers referenciados por eventos), cerrados por **`!DNE`** (equivalente al chunk `0x333D` en el `.exe` original). Los `GlobalEvents` de aplicación tienen tamaño `0` bytes en el `.mfa`.
- **Cobertura:** 54 de los 56 frames tienen bloque `Evts` no vacío (solo `**Dummy Frame**` y `**Deleted Frame**` están vacíos).
- **Final Fall:**
  - `[09] Final Fall Act 1`: bloque `Evts` de **497,106 bytes** y **504** entradas en `EvOb`.
  - `[10] Final Fall Act 2`: bloque `Evts` de **484,920 bytes** y **534** entradas en `EvOb`.
- **Constantes de física originales:** `Player_MovementValues` (handle `56`, `Active`) tiene sus `Alterable Values` inicializados casi todos en `0` en la definición del objeto (solo índices 18..21 = `1`); por tanto, Sonic Worlds asigna las constantes reales (aceleración, gravedad, salto, tope de velocidad) mediante **acciones en `Evts`** al iniciar el frame o al cambiar de personaje/estado. La decodificación de `Evts` queda planificada para un bloque posterior.

## Agua por acto

Datos extraídos de `FrameEvents` (`Evts` + `EvOb`) mediante `tools/fusion/export_water.py` y guardados en `port/assets/water/water.json` (`schema_version = 1`). Los 34 frames de nivel jugable del contrato (`9..33`, `34`, `37`, `44..50`) usan el sistema de agua de Sonic Worlds (`Master_Level.AltVal(0:A)` = habilitada, `AltVal(1:B)` = nivel Y objetivo/inicial, `AltVal(2:C)` = nivel Y actual; `General_Water_Horizon` + `General_Water` con tintado sustractivo). Hay **13 actos con agua** y **21 actos sin agua** (`0` eventos sin parsear).

| Frame | Nombre | `has_water` | `initial_level_y` | N.º `changes` | N.º `unparsed_events` |
|---:|---|---:|---:|---:|---:|
| 9 | `Final Fall Act 1` | `true` | `3138` | 0 | 0 |
| 10 | `Final Fall Act 2` | `true` | `1960` | 0 | 0 |
| 11 | `Peak Panic Act 1` | `true` | `1648` | 0 | 0 |
| 12 | `Peak Panic Act 2` | `true` | `5797` | 2 | 0 |
| 13 | `Wood Works Act 1` | `true` | `1907` | 2 | 0 |
| 14 | `Wood Works Act 2` | `true` | `2455` | 8 | 0 |
| 15 | `Desert Dash Act 1` | `false` | `null` | 0 | 0 |
| 16 | `Desert Dash Act 2` | `false` | `null` | 0 | 0 |
| 17 | `Palm Paradiso Act 1` | `false` | `null` | 0 | 0 |
| 18 | `Palm Paradiso Act 2` | `false` | `null` | 0 | 0 |
| 19 | `Cosmic Chasm Act 1` | `false` | `null` | 0 | 0 |
| 20 | `Cosmic Chasm Act 2` | `false` | `null` | 0 | 0 |
| 21 | `Golden Gate Act 1` | `false` | `null` | 0 | 0 |
| 22 | `Golden Gate Act 2` | `false` | `null` | 0 | 0 |
| 23 | `Hydro Haven Act 1` | `true` | `1100` | 0 | 0 |
| 24 | `Hydro Haven Act 2` | `true` | `2000` | 3 | 0 |
| 25 | `Cyber City Zone` | `false` | `null` | 0 | 0 |
| 26 | `(Cyber City Act 2 would've gone here)` | `false` | `null` | 0 | 0 |
| 27 | `Robotic Resort Act 1` | `false` | `null` | 0 | 0 |
| 28 | `Robotic Resort Act 2` | `false` | `null` | 0 | 0 |
| 29 | `Chaos Central Act 1` | `true` | `2891` | 0 | 0 |
| 30 | `Chaos Central Act 2` | `true` | `4640` | 0 | 0 |
| 31 | `Sunken Star Act 1` | `true` | `2640` | 0 | 0 |
| 32 | `Sunken Star Act 2` | `true` | `-20` | 0 | 0 |
| 33 | `Furious Finale Act 1` | `true` | `-20` | 0 | 0 |
| 34 | `Furious Finale Act 2` | `false` | `null` | 0 | 0 |
| 37 | `Furious Finale Act 3` | `false` | `null` | 0 | 0 |
| 44 | `Bonus Stage 1 Green` | `false` | `null` | 0 | 0 |
| 45 | `Bonus Stage 2 Light Blue` | `false` | `null` | 0 | 0 |
| 46 | `Bonus Stage 3 Purple` | `false` | `null` | 0 | 0 |
| 47 | `Bonus Stage 4 Orange` | `false` | `null` | 0 | 0 |
| 48 | `Bonus Stage 5 Blue` | `false` | `null` | 0 | 0 |
| 49 | `Bonus Stage 6 Grey` | `false` | `null` | 0 | 0 |
| 50 | `Bonus Stage 7 Red` | `false` | `null` | 0 | 0 |

## Estado de la Fase 1

- [x] Versión de Fusion (`2.5+ Build 292.22`) y descompilador usado (`NebulaFD`, build `a24d4d1`)
- [x] Extensiones usadas (15 `.mfx` + 1 `.mvx` cruzadas con `Packed Data`)
- [x] Frames y zonas (56 frames verificados 1:1 contra `latest.log`)
- [x] Framerate del juego (`60` fps, ventana `427 × 224`)
- [ ] Constantes de física originales encontradas en los eventos (bloques `Evts` localizados en el `.mfa`; pendiente decodificar acciones)
- [ ] Assets de Final Fall extraídos y verificados visualmente (extraídos en `port/assets/final_fall/images/` y vistas previas generadas en `decompiled/previews/`; pendiente revisión visual de Zuy)
