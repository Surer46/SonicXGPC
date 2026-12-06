# Entrega NEGb — Frog y Motobug con condiciones negadas (#1625/#1626, #2174)

Fecha: 2026-12-06  
Rama / worktree: `nivel` (`C:\ProyectosNE\SXGPC-wt\nivel`)  
Ejecutor: B

## 1. Archivos creados y modificados (regla 12)

### Creados
- `entregas/entrega-2026-12-06-NEGb.md` — esta entrega.

### Modificados
- `port/engine/objects/frog.gd` — `_face_player()` en reposo y en suelo sin atacar; quitado el giro durante el salto (`animation(5)`); actualizada la cabecera.
- `port/engine/objects/motobug.gd` — `touch()` destruye por ataque (`Z == 1`) solo cuando `not stopped()` (`#2174` negada) y solo aplica inversión/bumper cuando `stopped()` (`#2172`/`#2173`); actualizada la cabecera.
- `port/engine/tests/test_a9_badniks.gd` — corregidas `test_motobug_destruido_al_saltar`, `test_motobug_contacto_original` y `test_frog_fidelidad_facing_y_lengua_al_morir`.
- `docs/DECISIONES.md` — añadido `Corregido en NEGb.` al final de la columna `Defecto` de las 6 filas de la sección `## Condiciones negadas mal leídas en A9–A16 (bloque NEG, 2026-12-06)` sin alterar las casillas.

## 2. Estados y animaciones del Frog (`docs/eventos/final-fall-a9.txt`, `#1624`–`#1659`)

Acciones `code=17` sobre `Mantis Badnik`:
- `#1645` / `#1646`: al iniciar el salto (flag 1 apagado, jugador delante en `+-100` x / `+-100` y) encienden flag 1 y ponen `animation(5)`.
- `#1649`: con flag 2 encendido y flag 3 apagado pone `animation(1)`.
- `#1632` / `#1648`: con flag 3 encendido ponen `animation(2)`.
- `#1635`: al terminar el ataque (`D > 120`, flag 3 encendido) apaga flag 3 y pone `animation(1)`.
- Nota: `#1639` y `#1642` aplican `code=17 [animation(1)]` sobre `frogtongueleft`/`frogtongueright`, no sobre `Mantis Badnik`.

Condiciones de giro (`#1625`/`#1626` en F9 `G182`; equivalentes `#1540`/`#1541` en F10 `G177`): flag 3 apagado (`code=-24 [3]`), `!animation(5)` (negada en `docs/eventos/negadas-f9-f10.txt`), `X > Player.X` -> izquierda (`#1625`), `X < Player.X` -> derecha (`#1626`). Si `X == Player.X`, no gira.

| Estado | Flags (1, 2, 3) | Animación (`Mantis Badnik`) | ¿Gira hacia el jugador? | Motivo en eventos |
|---|---|---|---|---|
| Reposo antes de saltar (`not jumped`) | `0, 0, 0` | `0` (inicial) | **Sí** | Flag 3 = 0 y `animation != 5` |
| Salto (`jumped and not landed`) | `1, 0, 0` | `5` (`#1645`/`#1646`) | **No** | `!animation(5)` es falsa |
| Suelo esperando ataque (`landed and not attacking`) | `1, 1, 0` | `1` (`#1649`, `#1635`) | **Sí** | Flag 3 = 0 y `animation != 5` |
| Ataque (`attacking`) | `1, 1, 1` | `2` (`#1632`, `#1648`) | **No** | Flag 3 encendido (`code=-24 [3]` falla) |

## 3. Cambios realizados (`archivo:línea`)

### Frog (`port/engine/objects/frog.gd`)
- `port/engine/objects/frog.gd:9-11`: actualizado comentario de cabecera para reflejar que gira en reposo previo y suelo sin atacar (`flag 3` apagado y `!animation(5)`), y no durante el salto ni el ataque.
- `port/engine/objects/frog.gd:55-57`: helper `_face_player(p)` que orienta `facing_left = p.pixel_x() < x` solo cuando `p != null and p.pixel_x() != x` usando `nearest_player(level)`.
- `port/engine/objects/frog.gd:62-64`: en `if not jumped:`, llama a `_face_player(p)` antes de comprobar `ahead` y el salto (`#1625`/`#1626` preceden a `#1645`/`#1646` en `G182`).
- `port/engine/objects/frog.gd:73-86`: eliminada la actualización de `facing_left` dentro de `if not landed:` (mientras salta con `animation(5)` no gira).
- `port/engine/objects/frog.gd:108-109`: en suelo sin atacar (`landed and not attacking`), llama a `_face_player(p)`. Durante `if attacking:` (`88-106`) retorna antes, sin girar.

### Motobug (`port/engine/objects/motobug.gd`)
- `port/engine/objects/motobug.gd:18-22`: actualizado comentario de cabecera con `#2172`–`#2173` (parado rebota/invierte sin morir) y `#2174` negada (en movimiento muere al atacar).
- `port/engine/objects/motobug.gd:47-65`: en `touch(p, level)`:
  - `#2171` (`48-50`): `p.invincible` sigue destruyendo al Motobug en cualquier estado (`kill_by(p, level)`).
  - `#2170` (`52-54`): `p.grounded and not attacking` daña al jugador (`touch_chk_hurt`) sin destruirlo ni activar el bumper.
  - `#2174` negada (`55-59`): `if not stopped():` si `attacking` llama a `kill_by(p, level)` y retorna `true`; si no ataca, retorna `false`.
  - `#2172`/`#2173` (`60-65`): cuando `stopped()`, `attacking and p.grounded` invierte `xsp` y `gsp`; `p.ysp >= 0` fija `p.ysp = C.MOTOBUG_BUMPER_Y`; nunca llama a `kill_by`, retornando `false`.

## 4. Pruebas y mutaciones

### Pruebas actualizadas (`port/engine/tests/test_a9_badniks.gd`)
- `port/engine/tests/test_a9_badniks.gd:150-170` (`test_motobug_destruido_al_saltar`): quitado `mb.near_count = C.MOTOBUG_STOP_COUNT` para probar Motobug en movimiento (`#2174 negada`), verificando `dead == true`, `score == 100`, `chain_bonus == 0`, `ysp == C.BADNIK_BOUNCE_MIN_Y` y señal `destroyed`.
- `port/engine/tests/test_a9_badniks.gd:173-300` (`test_motobug_contacto_original`): actualizados los subcasos citando `#2174 negada`:
  - `1`: moviendo + aire sin rodar -> ni daña ni muere.
  - `2`: moviendo + rodando cayendo -> muere con `+100` y rebote `C.BADNIK_BOUNCE_MIN_Y`.
  - `3`: parado + aire sin rodar cayendo -> bumper `C.MOTOBUG_BUMPER_Y`, no muere.
  - `4` y `4b`: invencible moviendo y parado -> muere con `+100`.
  - `5`: parado + rodando en suelo -> invierte `xsp`/`gsp`, aplica bumper `C.MOTOBUG_BUMPER_Y` y NO muere (`score == 0`).
  - `6`: parado + suelo sin rodar -> daña (`#2170`).
  - `7`: moviendo + rodando en suelo -> muere con `+100` sin invertir `xsp`/`gsp`.
  - `8`: parado + aire sin rodar subiendo -> sin bumper.
  - `9`: parado + rodando cayendo -> bumper `C.MOTOBUG_BUMPER_Y` y NO muere.
- `port/engine/tests/test_a9_badniks.gd:748-827` (`test_frog_fidelidad_facing_y_lengua_al_morir`): citando `#1625/#1626 negadas`, cubre los 4 estados: reposo previo (gira hacia jugador; si `X == x` no cambia), salto (no gira), suelo sin atacar (gira aunque esté fuera en Y y reinicia `attack_count` solo por `|dx| >= 100`) y ataque (no gira con `flag 3` encendido y borra lengua al morir).

### Mutaciones comprobadas (paso 3)
1. **Motobug (`port/engine/objects/motobug.gd:55`)**: cambiado temporalmente `if not stopped():` por `if stopped():` -> fallaron 2 pruebas en `runner.gd`:
   - `FALLA  engine/tests/test_a9_badniks.gd::test_motobug_destruido_al_saltar  -> tras el choque: [false, true, 0, 0, -1024, false]`
   - `FALLA  engine/tests/test_a9_badniks.gd::test_motobug_contacto_original  -> aire moviendo: [false, false, false]`
   - Revertido a `if not stopped():`.
2. **Frog giro en reposo y suelo (`port/engine/objects/frog.gd:64,109`)**: quitadas temporalmente ambas llamadas a `_face_player(p)` -> falló 1 prueba:
   - `FALLA  engine/tests/test_a9_badniks.gd::test_frog_fidelidad_facing_y_lengua_al_morir  -> reposo gira: [true, false]`
   - Revertido a `_face_player(p)` en ambos estados.
3. **Frog giro durante el salto (`port/engine/objects/frog.gd:73`)**: añadido temporalmente `_face_player(p)` dentro de `if not landed:` -> falló 1 prueba:
   - `FALLA  engine/tests/test_a9_badniks.gd::test_frog_fidelidad_facing_y_lengua_al_morir  -> salto no gira: [false, false]`
   - Revertido (eliminado `_face_player(p)` de `if not landed:`).

## 5. Resultado de la suite

Comando: `powershell -NoProfile -ExecutionPolicy Bypass -File tests/correr_pruebas.ps1 > .scratch/suite.txt 2>&1`
- Godot: `325 pruebas, 0 fallos` (`OK`)
- Python (`tests/fusion`): `Ran 64 tests` (`OK`)
- `RESULTADO: OK`

## 6. Dudas

Ninguna. Todos los replays existentes mantuvieron su resultado sin regenerar hashes.
