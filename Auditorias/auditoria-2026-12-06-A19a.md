# Auditoría A19a — Minijefe Fang the Sniper

Rama: `anim` (`702cb6d..d33b817` frente a `main`).
Suite: `powershell -NoProfile -ExecutionPolicy Bypass -File tests/correr_pruebas.ps1` → **419 pruebas Godot, 68 Python, 0 fallos**. Corrida `--verbose`: 0 líneas `ObjectDB instances were leaked` y 0 `resources still in use`; sin avisos nuevos frente a `main`.

## Hallazgos

### 1. [importante] Falta el sexto resto de Fang en `FANG_DEBRIS` (`#167`)
- **Ubicación:** `port/engine/physics_constants.gd:1347` y `port/engine/tests/test_a19a_fang.gd:550`
- **Qué pasa:** El evento `#167` crea 6 restos cuando `Active 8 E == 120`: `Active 76` en `(19, 11)`, `Active 80` en `(-14, 5)` y cuatro `Active 77` en `(-21, 24)`, `(41, 22)`, `(18, 25)` y `(-11, 23)`. `FANG_DEBRIS` solo incluye 5 y omite `[77, -11, 23]`. La prueba `test_f_derrota_huida_y_camara` espera `f.debris.size() == 5`, repitiendo la omisión.
- **Cómo comprobarlo:** `Select-String -Path .scratch/ev9.txt -Pattern "^Event #167 " -Context 0,8` (línea 932: `A: Create (ot=-5, code=0) [Create('Active 77' at -11,23)]`).
- **Corrección:** Añadir `[77, -11, 23]` al final de `FANG_DEBRIS` en `port/engine/physics_constants.gd:1347` y cambiar `5` por `6` en `port/engine/tests/test_a19a_fang.gd:550`.

### 2. [menor] Literales de disparadores y objeto fuera de `physics_constants.gd`
- **Ubicación:** `port/engine/objects/fang_boss.gd:427-428` y `port/engine/objects/fang_boss.gd:678`
- **Qué pasa:** `_step_patrol` usa los literales `"fang_limit_left"` y `"fang_limit_right"` en lugar de constantes en `physics_constants.gd` (a diferencia de `FANG_TRIGGER_START`, `FANG_TRIGGER_STOP` y `FANG_TRIGGER_FLOOR`), y `_step_debris` usa el literal `76` (`d["object"] == 76`) para identificar el resto que se parte en `#185`.
- **Cómo comprobarlo:** Inspeccionar `port/engine/objects/fang_boss.gd:427-428` y `678`.
- **Corrección:** Definir `FANG_TRIGGER_LIMIT_LEFT`, `FANG_TRIGGER_LIMIT_RIGHT` y `FANG_DEBRIS_BIG_OBJECT := 76` en la sección `Fang (A19a)` de `port/engine/physics_constants.gd` y usarlos en `fang_boss.gd`.

### 3. [menor] `#131` (golpe con invencibilidad) no se prueba sin atacar
- **Ubicación:** `port/engine/tests/test_a19a_fang.gd:380,386`
- **Qué pasa:** `test_d_ocho_golpes` ejecuta el caso de invencibilidad (`#131`) llamando `_place(p, w[0], w[1], true, false, ...)`, con `attack = true`. Ninguna prueba verifica que un jugador invencible y **sin atacar** (`is_attacking(p) == false`) golpea a Fang con rebote `-0x600` y sin recibir daño; si se moviera el `if p.invincible` detrás de `if not is_attacking(p)`, la suite seguiría en verde.
- **Cómo comprobarlo:** Inspeccionar `port/engine/tests/test_a19a_fang.gd:380-388` y `432-443`.
- **Corrección:** Probar `#131` con `attack = false` y `p.invincible = true` en `test_d_ocho_golpes` (o añadir el caso en `test_e_dano_del_cuerpo_y_la_hitbox`).

### 4. [menor] Orden invertido de `#92` y `#93` al terminar el paneo de cámara
- **Ubicación:** `port/engine/objects/fang_boss.gd:112-113,292-293,317-321`
- **Qué pasa:** En `.scratch/ev9.txt:521-533`, `#92` (comprueba `fangstart B == 0` para apagar bandera 3 y devolver control) corre antes que `#93` (`fangstart B -= 1`). En `fang_boss.gd`, `_step_entry` (`#93`) corre antes que `_step_camera` (`#92`), adelantando 1 tick el fin del paneo y la devolución de control cuando `camera_rise` pasa de 1 a 0 con la cámara ya en rango.
- **Cómo comprobarlo:** Comparar el orden de eventos en `.scratch/ev9.txt:521-533` con `FangBoss.step()` (`fang_boss.gd:112-113`).
- **Corrección:** Mover el decremento de `camera_rise` (`#93`) después de la comprobación de `#92` en `_step_camera`.

## Uso del auditor

`tablero fila gemini-AUD-A19a`: gemini-4-neon-medium, 231 s, 160 472 tokens, SUCCESS.

## Decisión del orquestador

Los 4 hallazgos se corrigen en A19a-bis (`Prompts/prompts-2026-12-06-A19a-bis.md`), junto con las respuestas de Zuy a las preguntas de A19a.
