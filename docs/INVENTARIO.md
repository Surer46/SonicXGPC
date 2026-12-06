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

## Objetos de Final Fall

Layouts extraídos con `tools/fusion/export_layout.py` usando la clasificación manual `tools/fusion/final_fall_object_kinds.json` (731 nombres de objeto cubiertos, `0` objetos `unknown`) y guardados en `port/assets/final_fall/layout/act1.json` y `act2.json` (`schema_version = 1`).

- **Acto 1 (`[09] Final Fall Act 1`, `12000 × 4000`):** `2,241` instancias totales = `1,312` `decor` (`965` con `in_collision = true`) + `432` `objects` + `12` `parallax` + `485` `skipped` (`369` nombres). Capas exportadas: `0..4` (`Level (Low)` .. `Object Composition Layer`); no exportadas: `5` (`GUI`) y `6` (`Level Card`).
- **Acto 2 (`[10] Final Fall Act 2`, `15000 × 2000`):** `1,954` instancias totales = `1,090` `decor` (`693` con `in_collision = true`) + `407` `objects` + `19` `parallax` + `438` `skipped` (`353` nombres). **Orden de capas invertido respecto al Acto 1:** `4` es `GUI` (`exported = false`), `5` es `Object Composition Layer` (`exported = true`) y `6` es `Level Card` (`exported = false`).
- **Parallax de fondo:** implementado en la capa `0` mediante objetos `Extension:KcBoxB` (`Level_Parallax_Piece*`, `hp1.*`, `ff2. 6`), movidos por eventos y exportados en la clave `parallax` de cada layout (12 piezas en el Acto 1 y 19 en el Acto 2), no en `skipped`; por eso `skipped` queda en `485` (`369` nombres) y `438` (`353` nombres), en lugar de las cifras de los dos puntos anteriores. Cada entrada lleva `object`, `handle`, `x`, `y`, `layer`, `width`, `height` (caja de KcBoxB), `image`, `flags_raw` y `colors_raw` (sin confirmar), `alterable_values` y `D`, `E`, `F`, `G` (evento `#236` del Acto 1 y `#162` del Acto 2; `null` si no se asigna). Las imágenes están en `port/assets/final_fall/images/`. Hipótesis sin confirmar: `expr_111`, `expr_112` y `expr_115` son el ancho de la imagen, el alto de la imagen y el desplazamiento Y.

### Conteo por `kind` y acto (`objects`)

*(Entre paréntesis, el conteo dentro de los límites `[0..width_px, 0..height_px]` del frame; la diferencia corresponde a instancias de plantilla en `Object Composition Layer` o fuera del mapa en capas de nivel.)*

| `kind` | Acto 1 (total / en mapa) | Acto 2 (total / en mapa) |
|---|---:|---:|
| `ring` | 150 (149) | 119 (118) |
| `monitor` | 41 (23) | 32 (15) |
| `spring` | 26 (11) | 23 (9) |
| `spikes` | 20 (12) | 16 (8) |
| `enemy` | 41 (34) | 37 (30) |
| `checkpoint` | 5 (3) | 6 (5) |
| `goal` | 16 (15) | 16 (15) |
| `platform` | 37 (36) | 44 (43) |
| `layer_switcher` | 36 (33) | 24 (18) |
| `hazard` | 16 (13) | 24 (24) |
| `start_marker` | 3 (2) | 3 (3) |
| `water` | 2 (0) | 2 (0) |
| `scenery` | 5 (5) | 23 (15) |
| `trigger` | 34 (31) | 38 (30) |
| `unknown` | 0 (0) | 0 (0) |
| **Total `objects`** | **432 (367)** | **407 (330)** |

### Objetos `skipped` por motivo (Acto 1 / Acto 2)

*(Cuando el conteo difiere de 1 en ambos actos, se indica `(Acto 1 / Acto 2)`.)*

- **`editor_separator`** (9 objetos; Acto 1: 9 inst., Acto 2: 9 inst.): `Separator_Effects`, `Separator_LayerChange`, `Separator_MasterObjects`, `Separator_Monitors`, `Separator_PlayerObjects`, `Separator_Rings`, `Separator_Spikes`, `Separator_Springs`, `Separator_Water`.
- **`event_create_ref`** (referencias internas de acción `Create Object` con `flags & 8`, 15 objetos; Acto 1: 9 inst., Acto 2: 10 inst.): `Active 41`, `Active 45`, `Active 46`, `Active 65` (1/0), `Active 73` (0/1), `Active 81` (1/0), `Active 82` (1/0), `Active object 10` (0/1), `Active object 11` (0/1), `Active object 12`, `Active object 3` (1/0), `Fire Ball` (1/0), `Meteor Debri 3` (0/1), `Meteor Debri 4` (0/1), `fangbomb` (0/1).
- **`hud`** (44 objetos; Acto 1: 46 inst., Acto 2: 38 inst.): `Active 22` (1/0), `Active 34`, `Active 35`, `Active 6` (2/2), `Active 7` (2/2), `GUI_FPS_Rate`, `GUI_Icon`, `GUI_Lives`, `GUI_Pause`, `GUI_Rings`, `GUI_Score`, `GUI_ScoreTimeRings`, `GUI_ScoreTimeRings 2`, `GUI_Timer_Minutes`, `GUI_Timer_Seconds`, `GUI_Timer_SecondsDecades`, `General Time 2`, `Score_Lives`, `Score_Rings`, `Score_Score`, `Score_Seconds`, `Score_TEnSeconds`, `Score_minutes`, `bossthing` (1/0), `bossthing 2` (1/0), `finalmaskmilli`, `finalmaskmillishadow`, `finalmaskminutes`, `finalmaskrings`, `finalmaskrings 3` (1/0), `finalmaskrings 4` (1/0), `finalmaskrings 5` (1/0), `finalmaskrings 6` (1/0), `finalmaskrings 7` (1/0), `finalmaskscore`, `finalmaskscoreshadow`, `finalmaskseconds`, `finalmasksecondsshadow`, `livesmaskfinal`, `livesmaskfinalshadow`, `minuteshadow`, `ringsshadow`, `timerdivider`, `timerdividershadow`.
- **`level_card`** (32 objetos; Acto 1: 35 inst., Acto 2: 32 inst.): `Act`, `Active`, `Active 36`, `Active 37`, `Active 38`, `Active 39`, `Active 40`, `Active 49`, `Active 50`, `Active 51`, `Active 56`, `Active 57`, `Card`, `Discord Rich Presence`, `Drown Timer 2`, `Knuckles Climb` (2/2), `Knuckles Climb 2` (2/2), `LevelCard_Base`, `LevelCard_Fade`, `LevelCard_Fade 2`, `LevelCard_Title`, `LevelCard_Zone`, `Ring Flash 2` (2/2), `RingBonus`, `String` (1/0), `String 2` (1/0), `Text Blitter` (1/0), `TimeBonus`, `TotalBonus`, `finalmaskbonusrings`, `finalmaskbonustime`, `finalmaskbonustotal`.
- **`parallax`** (ya no está en `skipped`, sino en la clave `parallax`; 19 objetos; Acto 1: 12 inst., Acto 2: 19 inst.): `Level_Parallax_Piece 1`, `Level_Parallax_Piece 15`, `Level_Parallax_Piece 16`, `Level_Parallax_Piece 2`, `Level_Parallax_Piece 3`, `Level_Parallax_Piece 4`, `Level_Parallax_Piece 5`, `Level_Parallax_Piece0`, `ff2. 6` (0/1), `hp1. 2` (0/1), `hp1. 3` (0/1), `hp1. 4` (0/1), `hp1. 5` (0/1), `hp1. 6` (0/1), `hp1. 7` (0/1), `hp1.1`, `hp1.2`, `hp1.3`, `hp1.4`.
- **`player_system`** (41 objetos; Acto 1: 47 inst., Acto 2: 47 inst.): `Active 48`, `Active 66`, `Active 70` (0/1), `InvincibleMask` (4/4), `Knuckles`, `Player`, `PlayerSkin_Sonic` (2/2), `PlayerSkin_Sonic 2`, `PlayerSkin_Sonic 3`, `PlayerSkin_SuperTails`, `PlayerSkin_Tails`, `PlayerSkin_Tails'Tails`, `PlayerSkin_TailsSuperTails`, `Player_ActionValuesA`, `Player_ActionValuesB`, `Player_CharacterSensor`, `Player_GimmickActions`, `Player_Input`, `Player_MovementValues`, `Player_Others`, `Player_SensorBottom`, `Player_SensorBottomBig`, `Player_SensorLeft`, `Player_SensorLeftAngle`, `Player_SensorLeftBig`, `Player_SensorLeftEdge`, `Player_SensorPlatform`, `Player_SensorRight`, `Player_SensorRightAngle`, `Player_SensorRightBig`, `Player_SensorRightEdge`, `Player_SensorSlopes`, `Player_SensorTop`, `Player_SensorTopBig`, `Shield_Aquatic`, `Shield_Flame_Back`, `Shield_Flame_Front`, `Shield_Magnetic`, `Shield_Normal`, `Super Knuckles`, `tailsbird` (4/3).
- **`runtime_effect`** (83 objetos; Acto 1: 145 inst., Acto 2: 127 inst.): `Active 24` (2/2), `Active 30` (2/2), `Active 42` (2/2), `Active 76` (2/0), `Active 77` (2/0), `Active 78` (2/0), `Active 79` (2/0), `Active 8` (0/2), `Active 80` (2/0), `Active object 5` (2/2), `Active object 6` (2/2), `Badnik_Buzzbomber_Bullet` (2/1), `Badnik_Crabmeat_Bullet`, `Boss Destroy` (2/2), `Boss Explosion` (2/2), `Bubble Small` (2/2), `Bubble Small 2` (2/2), `Effects_Dust01` (2/2), `Effects_Explosion01` (2/2), `Effects_Explosion02` (2/2), `Effects_Explosion03`, `Effects_Explosion04`, `Effects_Explosion05`, `Effects_Explosion06`, `Effects_Explosion07`, `Effects_Explosion08`, `Effects_Explosion09`, `Effects_Explosion10`, `Effects_Explosion11`, `Effects_Explosion12`, `Effects_Explosion13`, `Effects_Explosion14`, `Effects_WaterSplash` (2/2), `Explosion` (2/2), `Explosion 2` (2/2), `Knux Rocks 2` (2/2), `LampPostStar` (2/2), `Lightning Star 1` (2/2), `Lightning Star 2` (2/2), `Lightning Star 3` (2/2), `Lightning Star 4` (2/2), `MonitorIcon_10Rings` (2/2), `MonitorIcon_1up` (2/2), `MonitorIcon_AquaShield` (2/2), `MonitorIcon_Eggman` (2/2), `MonitorIcon_Feather` (2/0), `MonitorIcon_FlameShield` (2/2), `MonitorIcon_Invincibility` (2/2), `MonitorIcon_LightingShield` (2/2), `MonitorIcon_Shield` (1/2), `MonitorIcon_SpeedSneakers` (2/2), `MonitorIcon_Spring [Red]` (2/2), `MonitorIcon_Spring [Yellow]` (2/0), `MonitorIcon_SuperForm` (2/2), `Monitor_Broken` (2/2), `Object_LightningRIng` (2/2), `Object_MovingRing` (2/1), `Object_MovingRing 2` (2/2), `Peel Out Boom` (2/2), `Platform Fragment 1` (0/2), `Platform Fragment 2` (0/2), `Ring Flash` (2/2), `Shield Flash`, `Shooterbullet` (2/2), `Shooterbullet 2` (2/2), `Super Sonic 2` (2/2), `badnikkillpoints` (2/2), `bossexplod1` (3/2), `bossexplod2` (1/2), `bossexplod3` (3/2), `bossexplod4` (1/2), `crabexplode1` (2/0), `frogtongueleft` (2/2), `frogtongueright` (2/2), `secretsparkle` (2/2), `sparklegold` (2/2), `stararrowdl` (2/0), `stararrowdr` (2/1), `stararrowl` (2/1), `stararrowr` (2/0), `stararrowup` (2/1), `starl 3` (2/2), `starl 4` (2/2).
- **`system`** (21 objetos; Acto 1: 20 inst., Acto 2: 17 inst.): `Blue Spring values` (1/0), `Dash Values` (1/0), `EvenMoreValues!`, `Ini`, `Master_Camera`, `Master_Groups_A`, `Master_Groups_B`, `Master_Input`, `Master_Level`, `Master_RingLoss`, `NewVolumeController`, `Text Blitter` (0/1), `Window Control`, `background`, `chaos dash`, `explosion count`, `explosion count 2`, `extrabossvalues` (1/0), `feathervalues` (1/0), `walljump`, `zonesecret`.
- **`unused_template`** (140 objetos; Acto 1: 174 inst., Acto 2: 158 inst.): `Active 2` (1/0), `Active 27`, `Active 29`, `Active 3` (2/2), `Active 4` (2/2), `Active 52` (2/2), `Active 83` (1/0), `Active object 9` (0/1), `Badnik_Crabmeat_Limiter`, `Chain Link 1` (0/1), `Chain Link 2` (0/1), `Chain Link 3` (0/1), `EnemyHang` (2/2), `General_AngleChanger_165`, `General_AngleChanger_255`, `General_AngleChanger_285`, `General_AngleChanger_75`, `General_Edge01`..`General_Edge05`, `Gimmick_Accelerator`, `Gimmick_Bridge_12Logs`, `Gimmick_Bridge_Log` (2/1), `Gimmick_CollapsingPlatform_Left`, `Gimmick_CollapsingPlatform_Left_Brick01`..`05` (2/1 salvo `02` 2/2), `Gimmick_CollapsingPlatform_Right`, `Gimmick_CollapsingPlatform_Right_Brick01`..`05` (2/1 salvo `01` 2/2), `Gimmick_ConveyorBelt_Right`, `Gimmick_Cork`, `Gimmick_Cork_CeilingSensor`, `Gimmick_FireThrower`, `Gimmick_FireThrower_Fire` (2/2), `Gimmick_Flipper_Left`, `Gimmick_Flipper_Leftb`, `Gimmick_Flipper_Right`, `Gimmick_HangingIdle_Bar`, `Gimmick_HangingIdle_Sensor`, `Gimmick_HangingMoving_Bar`, `Gimmick_HangingMoving_Chasis`, `Gimmick_HangingMoving_Sensor`, `Gimmick_PodPole_Bend`, `Gimmick_PodPole_Straight`, `Gimmick_PolePod_Case_Inner` (2/2), `Gimmick_PolePod_Case_Outer` (2/2), `Gimmick_PolePod_Creator`, `Gimmick_PolePod_Door` (2/2), `Gimmick_Screw` (2/2), `Gimmick_Screw_BottomSensor` (2/2), `Gimmick_Screw_Pillar` (3/3), `Gimmick_Screw_TopSensor` (2/2), `Gimmick_SkySanTeleport_BeamOfLight` (2/2), `Gimmick_SkySanTeleport_End`, `Gimmick_SkySanTeleport_Holder`, `Gimmick_SkySanTeleport_OrbUp`, `Gimmick_SwingingPlatform_Base` (2/1), `Gimmick_SwingingPlatform_Chain01`..`08` (2/1 salvo `08` 2/2), `Gimmick_SwingingPlatform_Master_LeftToRight`, `Gimmick_SwingingPlatform_Master_RightToLeft` (2/2), `Gimmick_SwingingPlatform_Platform` (2/1), `Gimmick_Teleporter_BeamOfLight` (2/1), `Gimmick_Teleporter_Orb01` (3/3), `Gimmick_Teleporter_Orb02`, `Gimmick_Teleporter_Orb03`, `Gimmick_Teleporter_Orb05`, `HandleEnemyDestination`, `Level_Layer0_01`..`16`, `Level_Layer0_Loop01`..`04`, `Level_Layer1_01`..`16`, `Level_Layer1_Loop01`..`04`, `Level_MovingPlatform01`, `Level_MovingPlatform02`, `Level_Platform_01`..`14`, `PoleUpLarge`, `Wrecking Ball` (0/1).

## Animaciones del jugador

Animaciones extraídas de Final Fall Acto 1 (`[09]`) y Acto 2 (`[10]`) a `port/assets/final_fall/animations.json` (`schema_version = 1`, `505` objetos `Active` únicos, `911` animaciones, `1,244` direcciones, `2,690` handles de imagen). En el `.mfa` reconstruido desde el `.exe` por NebulaFD **todos los nombres de animación del editor están vacíos (`""`)**, ya que Fusion los descarta al compilar.

Referencias de eventos leídas con `tools/fusion/mfa_reader.py eventos` en frames `9` y `10`:
- La dirección horizontal se fija en `F9 E#852..E#853 [G104]` / `F10 E#778..E#779 [G101]` (`Player_MovementValues.AltVal(16:Q) == 1` → dir `0`, `== -1` → dir `16`).
- La velocidad se sobreescribe dinámicamente con la acción `a=19` en `F9 E#938..E#942 [G109]` / `F10 E#864..E#868 [G106]` para los estados `Y==1` (`7 + Int(B)*5`), `Y==2` (`17 + Int(B)*2`), `Y==3` (`20 + Int(B)*3`), `Y==8` (`7 + Int(B)*5`) y `Y==7` (`Int(J)*4`), y en `F9 E#42..E#43 [G3]` / `F10 E#44..E#45 [G2]` para peel-out (`Y==199`). Se restaura (`a=22`) en `F9 E#937` / `F10 E#863`.
- Abreviaturas en las tablas: `Y` = `Player_Others.AltVal(24:Y)`, `R` = `Player_Others.AltVal(17:R)`, `T` = `Player_Others.AltVal(19:T)`, `B` = `Player_MovementValues.AltVal(1:B)`, `G` = `Player_MovementValues.AltVal(6:G)`, `N` = `EvenMoreValues!.AltVal(13:N)`, `O` = `EvenMoreValues!.AltVal(14:O)`, `CS.G` = `Player_CharacterSensor.AltVal(6:G)`. La columna «Nombre (.mfa)» refleja el campo literal del `.mfa` (`""`), acompañado entre paréntesis de la referencia visual observada en las hojas de revisión.

### `PlayerSkin_Sonic` (`object_handle = 372`, frames `[9, 10]`, 39 animaciones)

| Índice | Nombre (.mfa) | Imágenes (por dir) | Velocidad (`min..max`) | `repeat` (`@repeat_frame`) | Eventos `a=17` en F9 y F10 (condición resumida) |
|---:|---|---|---|---|---|
| 0 | `""` *(espera / idle)* | d0: 31, d16: 31 | 10..10 | `0` (`@22`) | F9 `E#861 [G105]`, F10 `E#787 [G102]`: `Y==0 & R==0 & T==0` |
| 1 | `""` *(caminar)* | d0: 9, d16: 9 | 10..10 *(din. `a=19`)* | `0` | F9 `E#42 [G3]` / F10 `E#44 [G2]`: `0<CS.G<40 & Y==199`; F9 `E#865` / F10 `E#791`: `Y==1 & N==0`; F9 `E#885` / F10 `E#811`: `O==25`; F9 `E#904` / F10 `E#830`: `Knuckles anim 30 terminada`; F9 `E#907` / F10 `E#833`: `Sonic anim 20 terminada` |
| 2 | `""` *(correr)* | d0: 8, d16: 8 | 10..10 *(din. `a=19`)* | `0` | F9 `E#43 [G3]` / F10 `E#45 [G2]`: `40<CS.G<80 & Y==199`; F9 `E#867 [G105]` / F10 `E#793 [G102]`: `N==0 & Int(B)<=7 & Y==2` |
| 4 | `""` *(muerte)* | d0: 1 | 50..50 | `0` | F9 `E#893 [G105]`, F10 `E#819 [G102]`: `N==0 & Y==10` |
| 5 | `""` *(ahogo)* | d0: 1 | 50..50 | `0` | F9 `E#1814 [G195]`, F10 `E#1729 [G190]`: `N>0 & Y==10` |
| 7 | `""` *(salto / rodar)* | d0: 8, d16: 8 | 17..17 *(din. `a=19`)* | `0` | F9 `E#864,E#886,E#891,E#894..E#897 [G105]`, F10 `E#790,E#812,E#817,E#820..E#823 [G102]`: `N==1`; `O==0 & Y==3`; `Y∈{8,20,21,22,23}` |
| 8 | `""` *(daño)* | d0: 1, d16: 1 | 9..9 | `0` | F9 `E#892 [G105]`, F10 `E#818 [G102]`: `Y==9` |
| 10 | `""` *(agacharse)* | d0: 1, d16: 1 | 14..14 | `0` | F9 `E#888 [G105]`, F10 `E#814 [G102]`: `Y==5` |
| 11 | `""` *(mirar arriba)* | d0: 1, d16: 1 | 13..13 | `0` | F9 `E#887 [G105]`, F10 `E#813 [G102]`: `Y==4` |
| 12 | `""` *(pose de espera/sin uso)* | d0: 2, d16: 2 | 13..13 | `0` | Ningún evento |
| 13 | `""` *(spindash)* | d0: 10, d16: 10 | 20..20 *(din. `a=19`)* | `0` | F9 `E#890 [G105]`, F10 `E#816 [G102]`: `Y==7` |
| 14 | `""` *(resorte / giro vertical)* | d0: 5, d16: 5 | 24..24 | `0` | F9 `E#905,E#908 [G105]`, F10 `E#831,E#834 [G102]`: `Y∈{39,40} & G<0.0` |
| 15 | `""` *(tomar aire / burbuja)* | d0: 1, d16: 1 | 12..12 | `0` | F9 `E#910 [G105]`, F10 `E#836 [G102]`: `Y==41` |
| 16 | `""` *(frenar / derrape)* | d0: 2, d16: 2 | 16..16 | `0` | F9 `E#889 [G105]`, F10 `E#815 [G102]`: `Y==6` |
| 17 | `""` *(espera alterna / sin uso)* | d0: 4, d16: 4 | 10..10 | `0` | Ningún evento |
| 18 | `""` *(giro horizontal / sin uso)* | d0: 5 | 16..16 | `0` | Ningún evento |
| 19 | `""` *(giro 360° en poste)* | d0: 12 | 20..20 | `0` | F9 `E#911 [G105]`, F10 `E#837 [G102]`: `Y==43` *(frame forzado con `a=40` en `G177`/`G172`)* |
| 20 | `""` *(caída tras resorte)* | d0: 2, d16: 2 | 50..50 | `0` | F9 `E#906,E#909 [G105]`, F10 `E#832,E#835 [G102]`: `Y∈{39,40} & G>=0.0` |
| 21 | `""` *(equilibrio en borde der.)* | d0: 4 | 12..12 | `0` | F9 `E#862 [G105]`, F10 `E#788 [G102]`: `Y==0 & T==1` |
| 22 | `""` *(equilibrio en borde izq.)* | d16: 4 | 12..12 | `0` | F9 `E#863 [G105]`, F10 `E#789 [G102]`: `Y==0 & T==-1` |
| 23 | `""` *(empujar der.)* | d0: 4 | 8..8 | `0` | F9 `E#859 [G105]`, F10 `E#785 [G102]`: `Y==0 & R==1 & T==0` |
| 24 | `""` *(empujar izq., en d0)* | d0: 4 | 8..8 | `0` | F9 `E#860 [G105]`, F10 `E#786 [G102]`: `Y==0 & R==-1 & T==0` |
| 25 | `""` *(transformación Super)* | d0: 6, d16: 6 | 24..24 | `2` (`@4`) | F9 `E#912 [G105]`, F10 `E#838 [G102]`: `Y==45` |
| 26 | `""` *(victoria)* | d0: 2, d16: 2 | 12..12 | `0` | F9 `E#914 [G105]`, F10 `E#840 [G102]`: `Y==90` |
| 27 | `""` *(impulso / acción `O`)* | d0: 1, d16: 1 | 5..5 | `4` | F9 `E#884 [G105]`, F10 `E#810 [G102]`: `0<O<25` |
| 28 | `""` *(colgado / pared)* | d0: 2, d16: 2 | 15..15 | `0` | F9 `E#915 [G105]`, F10 `E#841 [G102]`: `Y==49` |
| 29 | `""` *(peel-out / carrera rápida)* | d0: 4, d16: 4 | 40..40 | `0` | F9 `E#44 [G3]` / F10 `E#46 [G2]`: `CS.G>80 & Y==199`; F9 `E#866 [G105]` / F10 `E#792 [G102]`: `N==0 & Int(B)>7 & Y==2` |
| 30 | `""` *(giro en barra)* | d0: 7 | 30..30 | `0` (`@1`) | Ningún evento |
| 31 | `""` *(tornillo / giro horiz.)* | d0: 5 | 22..22 | `0` | Ningún evento |
| 32 | `""` *(caída alterna)* | d0: 2, d16: 2 | 20..20 | `0` | Ningún evento |
| 33 | `""` *(snowboard plano)* | d0: 2 | 5..5 | `0` | Ningún evento |
| 34 | `""` *(snowboard bajada)* | d0: 2 | 15..15 | `0` | Ningún evento |
| 35 | `""` *(snowboard bajada pron.)* | d0: 2 | 15..15 | `0` | Ningún evento |
| 36 | `""` *(snowboard subida)* | d0: 2 | 15..15 | `0` | Ningún evento |
| 37 | `""` *(snowboard salto/truco)* | d0: 7 | 25..25 | `2` (`@1`) | Ningún evento |
| 38 | `""` *(túnel de viento)* | d0: 2 | 15..15 | `0` | Ningún evento |
| 40 | `""` *(pose extra / escena)* | d0: 12, d16: 12 | 12..12 | d0: `0`, d16: `1` | Ningún evento |
| 41 | `""` *(ojos rojos / easter egg)* | d0: 3 | 10..10 | `1` | Ningún evento |
| 42 | `""` *(bola girando extra)* | d0: 4, d16: 4 | d0: 20, d16: 50 | d0: `0`, d16: `1` | Ningún evento |

### `PlayerSkin_Tails` (`object_handle = 1039` en F9 y `385` en F10; animaciones idénticas, 32 animaciones)

| Índice | Nombre (.mfa) | Imágenes (por dir) | Velocidad (`min..max`) | `repeat` (`@repeat_frame`) | Eventos `a=17` en F9 y F10 (condición resumida) |
|---:|---|---|---|---|---|
| 0 | `""` *(espera / idle)* | d0: 20, d16: 20 | 10..10 | `0` (`@16`) | F9 `E#861,E#911 [G105]`, F10 `E#787,E#837 [G102]`: `Y==0 & R==0 & T==0`; `Y==43`. **Solo F10** `E#788,E#789 [G102]`: `Y==0 & T==±1` *(defecto: en F9 elige anim 28/29)* |
| 1 | `""` *(caminar)* | d0: 8, d16: 8 | 10..10 *(din. `a=19`)* | `0` | F9 `E#865,E#904,E#907 [G105]`, F10 `E#791,E#830,E#833 [G102]`: `Y==1 & N==0`; `Knuckles anim 30 terminada`; `Sonic anim 20 terminada` |
| 2 | `""` *(correr)* | d0: 4, d16: 4 | 10..10 *(din. `a=19`)* | `0` | F9 `E#866,E#867 [G105]`, F10 `E#792,E#793 [G102]`: `N==0 & Y==2` (`Int(B)>7` y `<=7`) |
| 4 | `""` *(muerte / ahogo)* | d0: 1 | 50..50 | `0` | F9 `E#893 [G105], E#1814 [G195]`, F10 `E#819 [G102], E#1729 [G190]`: `Y==10` (`N==0` y `N>0`) |
| 7 | `""` *(salto / rodar)* | d0: 6, d16: 6 | 17..17 *(din. `a=19`)* | `0` | F9 `E#864,E#884..E#886,E#891 [G105]`, F10 `E#790,E#810..E#812,E#817 [G102]`: `N==1`; `0<O<=25`; `O==0 & Y==3`; `Y==8` |
| 8 | `""` *(daño)* | d0: 1, d16: 1 | 9..9 | `0` | F9 `E#892 [G105]`, F10 `E#818 [G102]`: `Y==9` |
| 10 | `""` *(agacharse)* | d0: 4, d16: 4 | 8..8 | `0` (`@1`) | F9 `E#888 [G105]`, F10 `E#814 [G102]`: `Y==5` |
| 11 | `""` *(mirar arriba)* | d0: 4, d16: 4 | 10..10 | `0` | F9 `E#887 [G105]`, F10 `E#813 [G102]`: `Y==4` |
| 12 | `""` *(espera / sin uso)* | d0: 4, d16: 4 | 13..13 | `0` | Ningún evento |
| 13 | `""` *(spindash)* | d0: 3, d16: 3 | 16..16 *(din. `a=19`)* | `0` | F9 `E#890 [G105]`, F10 `E#816 [G102]`: `Y==7` |
| 14 | `""` *(resorte subida)* | d0: 2, d16: 2 | 24..24 | `0` | F9 `E#905,E#908 [G105]`, F10 `E#831,E#834 [G102]`: `Y∈{39,40} & G<0.0` |
| 15 | `""` *(tomar aire / burbuja)* | d0: 4, d16: 4 | 12..12 | `0` | F9 `E#910 [G105]`, F10 `E#836 [G102]`: `Y==41` |
| 16 | `""` *(frenar / derrape)* | d0: 2, d16: 2 | 10..10 | `0` | F9 `E#889 [G105]`, F10 `E#815 [G102]`: `Y==6` |
| 17 | `""` *(colgar / sin uso)* | d0: 2, d16: 2 | 12..12 | `0` | Ningún evento |
| 18 | `""` *(giro horizontal / sin uso)* | d0: 5, d16: 5 | 16..16 | `0` | Ningún evento |
| 19 | `""` *(volar)* | d0: 7, d16: 7 | 40..40 | `0` | F9 `E#894 [G105]`, F10 `E#820 [G102]`: `Y==20` |
| 20 | `""` *(volar cansado)* | d0: 2, d16: 2 | 10..10 | `0` | F9 `E#895 [G105]`, F10 `E#821 [G102]`: `Y==21` |
| 22 | `""` *(nadar)* | d0: 5, d16: 5 | 16..16 | `0` | F9 `E#896 [G105]`, F10 `E#822 [G102]`: `Y==22` |
| 23 | `""` *(nadar cansado)* | d0: 4, d16: 4 | d0: 10, d16: 12 | `0` | F9 `E#897 [G105]`, F10 `E#823 [G102]`: `Y==23` |
| 24 | `""` *(caída tras resorte)* | d0: 2, d16: 2 | 10..10 | `0` | F9 `E#906,E#909 [G105]`, F10 `E#832,E#835 [G102]`: `Y∈{39,40} & G>=0.0` |
| 25 | `""` *(victoria)* | d0: 2, d16: 2 | 14..14 | `0` (`@1`) | F9 `E#914 [G105]`, F10 `E#840 [G102]`: `Y==90` |
| 26 | `""` *(empujar der.)* | d0: 4 | 8..8 | `0` | F9 `E#859 [G105]`, F10 `E#785 [G102]`: `Y==0 & R==1 & T==0` |
| 27 | `""` *(empujar izq.)* | d16: 4 | 8..8 | `0` | F9 `E#860 [G105]`, F10 `E#786 [G102]`: `Y==0 & R==-1 & T==0` |
| 28 | `""` *(equilibrio en borde der.)* | d0: 2 | 8..8 | `0` | **Solo F9** `E#862 [G105]`: `Y==0 & T==1` *(en F10 ningún evento la elige)* |
| 29 | `""` *(equilibrio en borde izq.)* | d16: 2 | 8..8 | `0` | **Solo F9** `E#863 [G105]`: `Y==0 & T==-1` *(en F10 ningún evento la elige)* |
| 30 | `""` *(transformación Super)* | d0: 4, d16: 4 | 24..24 | `0` (`@2`) | F9 `E#912 [G105]`, F10 `E#838 [G102]`: `Y==45` |
| 31 | `""` *(giro en barra)* | d0: 6 | 30..30 | `0` | Ningún evento |
| 32 | `""` *(tornillo / giro horiz.)* | d0: 5 | 30..30 | `0` | Ningún evento |
| 33 | `""` *(túnel de viento)* | d0: 2 | 15..15 | `0` | Ningún evento |
| 34 | `""` *(caída alterna)* | d0: 2, d16: 2 | 20..20 | `0` | Ningún evento |
| 35 | `""` *(pose frontal)* | d0: 1 | 50..50 | `1` | Ningún evento |
| 36 | `""` *(pose de caída/salto)* | d0: 1, d16: 1 | 50..50 | `1` | Ningún evento |

### `Knuckles` (`object_handle = 227`, frames `[9, 10]`, 34 animaciones)

| Índice | Nombre (.mfa) | Imágenes (por dir) | Velocidad (`min..max`) | `repeat` (`@repeat_frame`) | Eventos `a=17` en F9 y F10 (condición resumida) |
|---:|---|---|---|---|---|
| 0 | `""` *(espera / idle)* | d0: 20, d16: 20 | 10..10 | `0` (`@17`) | F9 `E#861 [G105]`, F10 `E#787 [G102]`: `Y==0 & R==0 & T==0` |
| 1 | `""` *(caminar)* | d0: 7, d16: 7 | 10..10 *(din. `a=19`)* | `0` | F9 `E#865,E#885,E#904,E#907 [G105]`, F10 `E#791,E#811,E#830,E#833 [G102]`: `Y==1 & N==0`; `O==25`; `Knuckles anim 30 terminada`; `Sonic anim 20 terminada` |
| 2 | `""` *(correr)* | d0: 8, d16: 8 | 10..10 *(din. `a=19`)* | `0` | F9 `E#866,E#867 [G105]`, F10 `E#792,E#793 [G102]`: `N==0 & Y==2` (`Int(B)>7` y `<=7`) |
| 4 | `""` *(muerte)* | d0: 1 | 50..50 | `0` | F9 `E#893 [G105]`, F10 `E#819 [G102]`: `N==0 & Y==10` |
| 5 | `""` *(ahogo — misma imagen que 4)* | d0: 1 | 50..50 | `0` | F9 `E#1814 [G195]`, F10 `E#1729 [G190]`: `N>0 & Y==10` |
| 7 | `""` *(salto / rodar)* | d0: 8, d16: 8 | 17..17 *(din. `a=19`)* | `0` | F9 `E#864,E#886,E#891,E#894..E#897 [G105]`, F10 `E#790,E#812,E#817,E#820..E#823 [G102]`: `N==1`; `O==0 & Y==3`; `Y∈{8,20,21,22,23}` |
| 8 | `""` *(daño)* | d0: 1, d16: 1 | 9..9 | `0` | F9 `E#892 [G105]`, F10 `E#818 [G102]`: `Y==9` |
| 10 | `""` *(agacharse)* | d0: 1, d16: 1 | 14..14 | `0` | F9 `E#888 [G105]`, F10 `E#814 [G102]`: `Y==5` |
| 11 | `""` *(mirar arriba)* | d0: 1, d16: 1 | 13..13 | `0` | F9 `E#887 [G105]`, F10 `E#813 [G102]`: `Y==4` |
| 13 | `""` *(spindash)* | d0: 10, d16: 10 | 16..16 *(din. `a=19`)* | `0` | F9 `E#890 [G105]`, F10 `E#816 [G102]`: `Y==7` |
| 14 | `""` *(resorte subida)* | d0: 2, d16: 2 | 24..24 | `0` | F9 `E#905,E#908 [G105]`, F10 `E#831,E#834 [G102]`: `Y∈{39,40} & G<0.0` |
| 15 | `""` *(tomar aire / burbuja)* | d0: 1, d16: 1 | 12..12 | `0` | F9 `E#910 [G105]`, F10 `E#836 [G102]`: `Y==41` |
| 16 | `""` *(frenar / derrape)* | d0: 3, d16: 3 | 20..20 | `0` (`@2`) | F9 `E#889 [G105]`, F10 `E#815 [G102]`: `Y==6` |
| 17 | `""` *(sprites residuales de Sonic)* | d0: 2, d16: 2 | d0: 12, d16: 17 | `0` | Ningún evento |
| 18 | `""` *(sprites residuales de Sonic)* | d0: 5 | 16..16 | `0` | Ningún evento |
| 19 | `""` *(giro 360° — 11/12 frames Sonic)* | d0: 12 | 20..20 | `0` | F9 `E#911 [G105]`, F10 `E#837 [G102]`: `Y==43` |
| 20 | `""` *(caída tras resorte)* | d0: 2, d16: 2 | 20..20 | `0` | F9 `E#906,E#909 [G105]`, F10 `E#832,E#835 [G102]`: `Y∈{39,40} & G>=0.0` |
| 21 | `""` *(equilibrio en borde der.)* | d0: 7 | 12..12 | `0` (`@4`) | F9 `E#862 [G105]`, F10 `E#788 [G102]`: `Y==0 & T==1` |
| 22 | `""` *(equilibrio en borde izq.)* | d16: 7 | 12..12 | `0` (`@4`) | F9 `E#863 [G105]`, F10 `E#789 [G102]`: `Y==0 & T==-1` |
| 23 | `""` *(empujar der.)* | d0: 4 | 8..8 | `0` | F9 `E#859 [G105]`, F10 `E#785 [G102]`: `Y==0 & R==1 & T==0` |
| 24 | `""` *(empujar izq., en d0)* | d0: 4 | 8..8 | `0` | F9 `E#860 [G105]`, F10 `E#786 [G102]`: `Y==0 & R==-1 & T==0` |
| 25 | `""` *(planear / glide)* | d0: 2, d16: 2 | 50..50 | `0` | F9 `E#898 [G105]`, F10 `E#824 [G102]`: `Y==24` |
| 26 | `""` *(caída tras planear)* | d0: 2, d16: 2 | 20..20 | `0` (`@1`) | F9 `E#899 [G105]`, F10 `E#825 [G102]`: `Y==25` |
| 27 | `""` *(deslizar al aterrizar)* | d0: 1, d16: 1 | 50..50 | `0` | F9 `E#900 [G105]`, F10 `E#826 [G102]`: `Y==26` |
| 28 | `""` *(trepar pared)* | d0: 8, d16: 8 | 15..15 | `0` | F9 `E#766 [G91]` / F10 `E#692 [G88]`: `Inicio de frame / trigger [G91/G88]`; F9 `E#901 [G105]` / F10 `E#827 [G102]`: `Y==27` |
| 29 | `""` *(trepar pared bajando)* | d0: 8, d16: 8 | 15..15 | `0` | F9 `E#902 [G105]`, F10 `E#828 [G102]`: `Y==28` |
| 30 | `""` *(subir cornisa)* | d0: 2, d16: 2 | 8..8 | `1` | F9 `E#903 [G105]`, F10 `E#829 [G102]`: `Y==29` |
| 31 | `""` *(transformación Super)* | d0: 8, d16: 8 | 20..20 | `0` (`@2`) | F9 `E#912 [G105]`, F10 `E#838 [G102]`: `Y==45` |
| 32 | `""` *(victoria)* | d0: 1, d16: 1 | 10..10 | `1` | F9 `E#914 [G105]`, F10 `E#840 [G102]`: `Y==90` |
| 33 | `""` *(impulso / acción `O`)* | d0: 1, d16: 1 | 5..5 | `2` | F9 `E#884 [G105]`, F10 `E#810 [G102]`: `0<O<25` |
| 34 | `""` *(giro en barra)* | d0: 6 | 30..30 | `0` | Ningún evento |
| 35 | `""` *(tornillo / giro horiz.)* | d0: 5 | 30..30 | `0` | Ningún evento |
| 36 | `""` *(caída alterna)* | d0: 2, d16: 2 | 30..30 | `0` | Ningún evento |
| 37 | `""` *(túnel de viento)* | d0: 2 | 15..15 | `0` | Ningún evento |

## Estado de la Fase 1

- [x] Versión de Fusion (`2.5+ Build 292.22`) y descompilador usado (`NebulaFD`, build `a24d4d1`)
- [x] Extensiones usadas (15 `.mfx` + 1 `.mvx` cruzadas con `Packed Data`)
- [x] Frames y zonas (56 frames verificados 1:1 contra `latest.log`)
- [x] Framerate del juego (`60` fps, ventana `427 × 224`)
- [ ] Constantes de física originales encontradas en los eventos (bloques `Evts` localizados en el `.mfa`; pendiente decodificar acciones)
- [ ] Assets de Final Fall extraídos y verificados visualmente (extraídos en `port/assets/final_fall/images/` y vistas previas generadas en `decompiled/previews/`; pendiente revisión visual de Zuy)
