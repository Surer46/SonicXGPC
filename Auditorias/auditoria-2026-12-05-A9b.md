# Auditoría bloque A9 / A9b — Badniks y Lamp Post (2026-12-05)

Rama auditada: `physics` (`f570d30`) frente a `main` (`dc38ce7`, merge-base `3827b80`), más código de A9 no tocado en A9b (`port/engine/objects/badnik.gd`, `lamp_post.gd`, los 7 badniks y sus pruebas).

## Suite

- Comando: `powershell -NoProfile -ExecutionPolicy Bypass -File tests/correr_pruebas.ps1 > .scratch/aud-suite.txt 2>&1`
- Resultado: Godot `213 pruebas, 0 fallos`, Python `63 tests OK`, `RESULTADO: OK`.
- Avisos nuevos frente a `main`: ninguno (`0` líneas `WARNING`, `0` `resources still in use`, `0` `leaked`; las líneas `ERROR:` del log corresponden únicamente a pruebas negativas esperadas).

## Alcance (`git diff --stat main..HEAD` / `main...HEAD`)

- `git diff --stat main..HEAD` lista 13 archivos, incluyendo 2 borrados en `Prompts/` (`prompts-2026-12-05-AUD-A9b.md`, `reglamento-auditor.md`) solo porque `main` avanzó 2 commits (`8e3ca54`, `dc38ce7`) tras crear la rama.
- `git diff --stat main...HEAD` lista 11 archivos, todos dentro de `port/engine/` y `entregas/entrega-2026-12-05-A9b.md`. Sin duplicados (regla 12) ni cambios en `port/project.godot`, `original/`, `decompiled/`, `port/assets/`, `docs/` o `Prompts/`.

---

## Hallazgos

### 1. [bloquea] `port/engine/physics_constants.gd:672` — `BUTTERFLY_SPEED_PERIOD := 30` es 10× más lento que el original (`Event #1680`)

- **Qué pasa:** En `Event #1680` (`docs/eventos/final-fall-a9.txt:144`), la Butterfly sube velocidad cada `Timer every({'delay': 50, 'compt': 1000})`. En Clickteam Fusion (`PARAM_EVERY`, `tools/fusion/mfa_reader.py:857-859`), `delay` está en **milisegundos**: en el mismo archivo, `#139` y `#2022` usan `delay: 200` (200 ms = 12 ticks) para generar explosiones mientras el contador del jefe recorre `1..79` ticks (1,33 s); si fueran centésimas (2 s), nunca se dispararían. Por tanto `delay: 50` son **50 ms = 0,05 s = 3 ticks a 60 Hz**, no 0,5 s (30 ticks). Con `30`, la Butterfly tarda 270 ticks (4,5 s) en llegar a velocidad 10 en vez de 27 ticks (0,45 s).
- **Cómo comprobarlo:**
  - `Select-String -Path docs/eventos/final-fall-a9.txt -Pattern "every\("`
  - Comparar `Event #139`, `#2022` (`delay: 200`) y `#1680` (`delay: 50`) con `port/engine/physics_constants.gd:668-672`.
- **Corrección propuesta:** Cambiar `BUTTERFLY_SPEED_PERIOD` a `3` (50 ms a 60 Hz), corregir el comentario en `physics_constants.gd:668` y `butterfly.gd:8`, y actualizar `test_butterfly_persecucion`.

---

### 2. [bloquea] `port/engine/objects/motobug.gd:69` — Movimiento en punto flotante (`cos(deg_to_rad(angle))`) con asimetría de truncado (riesgo de desincronización de replays, regla 8)

- **Qué pasa:** `var nx := center_x + int(cos(deg_to_rad(angle)) * C.MOTOBUG_AMPLITUDE)` es el único cálculo de física/movimiento en `port/engine/` que usa trigonometría en punto flotante (`cos`/`deg_to_rad`) en lugar de enteros o tablas fijas. Comprobado en Godot 4.7.2: `int(cos(deg_to_rad(120)) * 30)` devuelve **`-14`** (`-14.999999999999993`), mientras `int(cos(deg_to_rad(240)) * 30)` devuelve **`-15`** (`-15.000000000000014`). En valores al borde de un entero exacto, una diferencia de 1 ULP entre `libm` de Windows x64 y Android ARM64 cambia la posición en píxeles y rompe el determinismo de replays.
- **Cómo comprobarlo:**
  - Ejecutar en Godot 4.7.2 headless `print(int(cos(deg_to_rad(120)) * 30), " ", int(cos(deg_to_rad(240)) * 30))` (imprime `-14 -15`).
  - `Get-ChildItem port/engine/ -Recurse -Filter *.gd | Select-String "deg_to_rad"` (único uso en todo el motor).
- **Corrección propuesta:** Sustituir `cos(deg_to_rad(angle)) * C.MOTOBUG_AMPLITUDE` por una tabla entera fija en `physics_constants.gd` (los 180 offsets para ángulos pares `0..358`, o tabla de cosenos fija en subpíxeles) y eliminar el `cos()` flotante.

---

### 3. [importante] `port/engine/physics_constants.gd:577, 600, 618-619` y `shooter_bot.gd:52-53` — Duraciones de animación dadas por confirmadas con fórmula sin confirmar (`docs/DECISIONES.md:234`) y disparo del ShooterBot 1 tick antes del frame 2

- **Qué pasa:**
  1. En `741c56e` se quitó el carácter estimado de `CRAB_PAUSE_TICKS = 100`, `BUZZ_FIRE_PAUSE = 57`, `SHOOTER_FIRE_PERIOD = 16` y `SHOOTER_FIRE_TICK = 8` aplicando `ticks = frames * 100 / speed` sobre `port/assets/final_fall/animations.json`. Sin embargo, `docs/DECISIONES.md:234` establece explícitamente que la fórmula de Fusion que convierte velocidad de animación a ticks por imagen está **sin confirmar** ("B7 la dejó 'sin confirmar'").
  2. Incluso bajo `100 / 25 = 4` ticks/frame en `Shooter bot` anim 6 (4 frames `[6339, 6337, 6339, 6337]`), `shooter_bot.gd:52-53` hace `fire_timer += 1` antes de comparar con `SHOOTER_FIRE_TICK = 8`: ticks `1..4` = frame 0, ticks `5..8` = frame 1, ticks `9..12` = frame 2. Disparar en `fire_timer == 8` dispara al final del frame 1, no al entrar en el frame 2 (`#1707-#1711`: `frame == 2`).
  3. En `crabmeat.gd:38-41, 59`, al fijar `pause_timer = 1` en el tick de giro y salir cuando `pause_timer > 100` sin volver a moverse ese tick, el Crabmeat permanece parado **101 ticks** (ticks 20..120 en `test_crabmeat_movimiento_y_disparo`), no 100.
- **Cómo comprobarlo:** Leer `docs/DECISIONES.md:234`, `port/engine/physics_constants.gd:573-619`, `port/engine/objects/shooter_bot.gd:52-60` y `port/engine/objects/crabmeat.gd:38-61`.
- **Corrección propuesta:** Volver a marcar `# ESTIMADO:` en `CRAB_PAUSE_TICKS`, `BUZZ_FIRE_PAUSE`, `SHOOTER_FIRE_PERIOD` y `SHOOTER_FIRE_TICK` hasta confirmar la fórmula de animación de Fusion; ajustar `SHOOTER_FIRE_TICK` a `9` (o comparar antes de incrementar) y revisar el off-by-one de `pause_timer` en `Crabmeat`.

---

### 4. [importante] `port/engine/physics_constants.gd:581, 587` — `CRAB_SHOT_HALF = 6` cita la imagen de un objeto sin usar (`Badnik_Crabmeat_Bullet`, img 697) en vez de `Active object 5/6`

- **Qué pasa:** El comentario en `physics_constants.gd:581` y `entregas/entrega-2026-12-05-A9b.md:37` justifican `CRAB_SHOT_HALF = 6` con la imagen `697` (`12x12`), que corresponde a `Badnik_Crabmeat_Bullet` (handle 352), un objeto muerto que se destruye al inicio del frame (`Event #1291`) y nunca se crea. El evento `#1311` crea `Active object 5` (handle 314) y `Active object 6` (handle 321), cuyas animaciones en `port/assets/final_fall/animations.json` alternan a `speed 57` entre las imágenes `1467`/`1470` (**`6x6`**, hotspot `[3, 3]`) y `1469`/`1471` (**`12x12`**, hotspot `[6, 6]`) en `port/assets/final_fall/images/manifest.json`.
- **Cómo comprobarlo:**
  - `Select-String -Path docs/eventos/final-fall-a9.txt -Pattern "Event #(1291|1311) "`
  - Consultar `Active object 5` / `Active object 6` en `port/assets/final_fall/animations.json` y las claves `"1467"`, `"1469"`, `"1470"`, `"1471"`, `"697"` en `port/assets/final_fall/images/manifest.json`.
- **Corrección propuesta:** Corregir la referencia a `Active object 5/6` (`1467`/`1469` y `1470`/`1471`, `6x6` y `12x12`) y documentar explícitamente si la caja fija toma el frame grande (`6`) como aproximación.

---

### 5. [importante] `port/engine/level/level.gd:187-200, 366-383` — `set_objects()` no reinicia `_rng` ni `pending_scores`, `_clear_objects()` no reinicia `tick_count`, y no hay prueba de reinicio del PRNG al recargar el nivel

- **Qué pasa:**
  1. `Level._clear_objects()` reinicia `_rng.seed = rng_seed` y `pending_scores = []`, pero **no reinicia `tick_count = 0`** (valor que guarda `LampPost` en `cp.time`).
  2. `Level.set_objects()` limpia `projectiles` y `checkpoints`, pero **no reinicia `pending_scores = []` ni `_rng.seed = rng_seed`**. Comprobado en Godot 4.7.2 headless: con `rng_seed = 42`, tras `load_map()` la secuencia es `[17, 28, 0, 35, 32, 36]`, tras un segundo `load_map()` repite `[17, 28, 0, 35, 32, 36]`, pero tras `set_objects()` continúa en `[18, 23, 9, 31, 27, 7]`.
  3. `test_a9_badniks.gd::test_frog_random_determinista_por_semilla` (L591-623) crea instancias nuevas de `Level` para cada corrida y nunca comprueba que recargar/reiniciar un mismo `Level` reinicie la secuencia del PRNG.
- **Cómo comprobarlo:** Leer `port/engine/level/level.gd:187-200, 366-383` y `port/engine/tests/test_a9_badniks.gd:591-623`; ejecutar `load_map()` / `set_objects()` dos veces sobre el mismo `Level` comparando `next_random(40)`.
- **Corrección propuesta:** Reiniciar `pending_scores = []` y `_rng.seed = rng_seed` en `set_objects()`, reiniciar `tick_count = 0` en `_clear_objects()` (verificando que no rompa tests previos), y añadir una prueba que verifique el reinicio de `next_random()` tras recargar el mismo `Level`.

---

### 6. [importante] `port/engine/objects/lamp_post.gd:59-60, 89` y `port/engine/level/level.gd:345-355` — `foot_y()` queda 1 px debajo del hotspot del layout y `cp.time` se guarda sin usarse en `_respawn`

- **Qué pasa:**
  1. `ObjectLoader.load_layout()` (`object_loader.gd:159-160`) ubica el centro en `cy = y_layout - hy + (h + 1) / 2`. Para `Lamp Post` (`manifest.json` img `867`: `30x64`, `hotspot = [15, 63]`), `cy = y_layout - 31`. Luego `LampPost.foot_y()` (`lamp_post.gd:60`) suma `LAMP_POST_HALF_HEIGHT = 32`, dando `y_layout + 1` (1 px debajo de `Y('Lamp Post')` de Fusion). En FF1 id 82 (`y_layout = 1083`), `cp.y` queda en `1068` en lugar de `1067` (`Y - 16` de `#1926`/`#1927`).
  2. `LampPost.activate()` guarda `cp.time = level.tick_count` (análogo a `GlobalVal(9:J) = CounterValue('General Time 2')` en `#1926`/`#1927`), pero `Level._respawn()` nunca lo restaura ni existe temporizador de acto por jugador.
  3. En `#13`, la estrella bonus requiere además `GlobalVal(7:H) > 0`, `Timer > 3000` (3 s) y frame `13` de `anim(12)`; `lamp_post.gd:93-94` emite `bonus_star` en el mismo tick de activación verificando solo `p.rings >= 25` (provisional sin esmeraldas/animaciones).
- **Cómo comprobarlo:** Revisar `port/engine/objects/lamp_post.gd:59-60, 83-94`, `port/engine/objects/object_loader.gd:155-160`, `port/engine/level/level.gd:345-355`, `port/assets/final_fall/images/manifest.json` (`"867"`) y `Event #13`, `#1926`, `#1927` en `docs/eventos/final-fall-a9.txt`.
- **Corrección propuesta:** Calcular `foot_y()` como `y + C.LAMP_POST_HALF_HEIGHT - 1` (o pasar el `foot_y` real desde `ObjectLoader`) para coincidir al píxel con `Y('Lamp Post') - 16`. La restauración de `cp.time` en modo multijugador queda como pregunta para Zuy (ver sección final).

---

### 7. [importante] `port/engine/tests/test_a9_badniks.gd` y `port/engine/tests/test_a9_lamp_post.gd` — Aserción circular y reglas nuevas sin prueba

- **Qué pasa:**
  - `test_a9_badniks.gd:396` (`test_buzzbomber_movimiento_y_disparo`): usa `_ticks(lv, C.BUZZ_FIRE_PAUSE - 1)` en lugar del literal esperado (`56`); si `BUZZ_FIRE_PAUSE` cambia por error, la prueba sigue en verde.
  - `test_a9_badniks.gd:244-275` (`test_cadena_de_puntos`): solo mata 3 badniks de cadena (`100`, `200`, `500`); no prueba los escalones 4º (`1000`), 5º (`10000`) ni el tope 6º+ (`10000`) de `BADNIK_CHAIN_POINTS`, ni que matar otro badnik tras aterrizar vuelva a dar `100`. Si los dos últimos valores de la tabla fueran `0`, la suite pasaría igual.
  - `test_a9_badniks.gd:138-199` (`test_motobug_contacto_original`): no cubre Motobug **parado** con jugador en suelo sin rodar (daña por `#2170`, no bumper `#2173`), Motobug **en movimiento** con jugador rodando en suelo (no muere ni invierte `gsp`), ni Motobug **parado** con jugador en el aire sin rodar y subiendo (`ysp < 0`, sin bumper `#2173`).
  - `test_a9_badniks.gd:530-556` (`test_frog_salto_y_lengua`): nunca ejecuta `Frog.Tongue.touch()` (atracción sin daño, `#1638`/`#1641`).
  - `test_a9_badniks.gd:455-521` (ShooterBot): no prueba muerte por invencibilidad (`#1715`) ni daño por `Shooterbullet` (`#1716`); en la línea 475 la aserción `after_burst[4] < 4` es demasiado laxa (debe comprobar el número exacto).
  - `test_a9_lamp_post.gd:41-107`: no prueba que tocar un segundo Lamp Post sobrescriba el checkpoint del jugador, ni que **dos jugadores** activen postes distintos y cada uno reaparezca en su propio checkpoint.
- **Cómo comprobarlo:** Leer las funciones y líneas indicadas en `port/engine/tests/test_a9_badniks.gd` y `port/engine/tests/test_a9_lamp_post.gd`.
- **Corrección propuesta:** Reemplazar `C.BUZZ_FIRE_PAUSE - 1` y `after_burst[4] < 4` por valores exactos y añadir pruebas para los escalones 4º/5º/6º de cadena + reinicio tras aterrizar, matriz completa de Motobug, `Frog.Tongue.touch()`, ShooterBot invencible + bala, segundo Lamp Post y respawn independiente de 2 jugadores.

---

### 8. [menor] Diferencias menores de fidelidad frente a eventos del original (Motobug, Frog, Asteron, proyectiles)

- **Qué pasa:**
  - `port/engine/objects/motobug.gd:78-79`: en `#2184-#2187` hay 4 eventos separados (`dy <= -60`, `dy >= 60`, `dx >= 100`, `dx <= -100`), cada uno suma `+1` a `F`; si el jugador está fuera en ambos ejes a la vez, Fusion suma `+2`/tick (reanuda en 30 ticks) mientras el port siempre suma `+1`.
  - `port/engine/objects/frog.gd:96-106`: (a) cambia `facing_left` en suelo (`#1625-#1626` solo corren con `animation(5)`, durante el salto); (b) reinicia `attack_count = 0` si el jugador sale en Y (`#1627-#1628` solo reinician por `|dx| >= 100`); (c) no borra la lengua si el Frog muere (`#1637`/`#1640`).
  - `port/engine/objects/asteron.gd:36-60` y `physics_constants.gd:685-687`: al armarse en el tick 1 hace `return` con `fuse = 0` y explota en el tick 102 (`#2191` y `#2192` corren en el mismo tick 1 -> tick 101 en Fusion). Además `ASTERON_SHOT_HALF = 3` toma solo `stararrowup` (`img 855`, `7x6`); en `manifest.json` `stararrowl`/`r` (`852`/`854`) miden `7x4` y `stararrowdl`/`dr` (`857`/`859`) miden `5x5`.
  - `port/engine/objects/badnik_projectile.gd:57-61`: si el jugador es invulnerable o invencible, `Shooterbullet` no se destruye (`#1716` la destruye siempre que `R == 0`), y `Badnik_Buzzbomber_Bullet` sí se destruye al herir (`#1286` no la destruye).
- **Cómo comprobarlo:** Comparar `Event #2184-#2187`, `#1625-#1628`, `#1637/#1640`, `#2191-#2193`, `#1286` y `#1716` en `docs/eventos/final-fall-a9.txt` y `port/assets/final_fall/images/manifest.json` contra los scripts citados.
- **Corrección propuesta:** Documentar estas microdiferencias o alinearlas si se busca paridad exacta de tick y caja por sprite.

---

### 9. [menor] Números mágicos, constantes sin uso y comentarios obsoletos en `port/engine/objects/` y `physics_constants.gd`

- **Qué pasa:**
  - `port/engine/objects/asteron.gd:47-48` y `port/engine/objects/butterfly.gd:54-55`: usan `>> 8` literal en vez de `>> C.SUBPIXEL_SHIFT` (convención usada en todo `player.gd`).
  - `port/engine/objects/motobug.gd:68`: usa `% 360` literal.
  - `port/engine/objects/badnik.gd:36-37` (`touch_hw := 8`, `touch_hh := 8`) y `port/engine/objects/badnik_projectile.gd:20-21` (`half_w := 4`, `half_h := 4`): valores por defecto literales fuera de `physics_constants.gd`.
  - `port/engine/physics_constants.gd:570-572`: `CRAB_LIMIT_LEFT_DX`, `CRAB_LIMIT_RIGHT_DX` y `CRAB_LIMIT_Y_RANGE` no se referencian en ningún archivo del repositorio (constantes muertas).
  - Comentarios obsoletos: `physics_constants.gd:529-530` ("las de los proyectiles (sin imagen en el layout) son estimadas"), `badnik.gd:26-28` ("Diferencias con el original..."), `test_a9_badniks.gd:377` ("tras 30 ticks") y `529` ("x = 576"); además `test_a9_badniks.gd:236` recoge `r[3]` (`p.ysp`) sin verificarlo.
- **Cómo comprobarlo:**
  - `Get-ChildItem port/engine/ -Recurse -Filter *.gd | Select-String "CRAB_LIMIT_|>> 8"`
  - Leer las líneas indicadas.
- **Corrección propuesta:** Usar `C.SUBPIXEL_SHIFT`, retirar o documentar las constantes muertas `CRAB_LIMIT_*`, y limpiar los comentarios obsoletos y la aserción faltante en `r[3]`.

---

## Dudas y verificación de constantes ESTIMADO

1. **Conversión `speed n` de Fusion (`n/8` px/frame) y física de `Active object 5/6`:** Verificado en `port/assets/final_fall/` (`animations.json`, `images/manifest.json`, `layout/act1.json`, `layout/act2.json`) y `tools/fusion/mfa_reader.py`: ningún JSON extraído exporta parámetros de movimientos integrados de Fusion (ni velocidad/gravedad/dirección de `Active object 5/6`, ni `framerate` / movimiento basado en timer). Las 7 constantes actualmente marcadas `# ESTIMADO:` (`CRAB_SHOT_XSP/YSP/GRAVITY`, `SHOOTER_SHOT_XSP`, `BUTTERFLY_SPEED_UNIT`, `ASTERON_SPEED`, `ASTERON_SHOT_SPEED/DIAG`) no tienen dato extraído aún. Queda por confirmar si el `.mfa` corre a 60 Hz con *timer-based movements* (`n * 5 / 48` px/frame) o por frame (`n / 8` px/frame).
2. **Fórmula de velocidad de animación de Fusion:** Sigue sin confirmar (`docs/DECISIONES.md:234`); ver hallazgo #3.
3. **Interacción `#2173` -> `#2174` en Motobug:** En `motobug.gd:58-61`, `#2173` (`p.ysp = -0x400`) corre antes de `#2174` (`kill_by`), lo que fija el rebote al caer rápido (`ysp > 0x500`) sobre un Motobug parado en `-0x500` en vez de `-p.ysp`. Verificado que reproduce el orden literal de los eventos `#2173` y `#2174` en Fusion.

## Preguntas para Zuy

1. **Reloj del acto al reaparecer en Lamp Post con varios jugadores:** En el original `#1926`/`#1927` guardan `General Time 2` en `GlobalVal(9:J)` para restaurar el tiempo al reaparecer. En el port multijugador, `LampPost` guarda `cp.time = level.tick_count`, pero `Level._respawn()` no lo usa. ¿Al reaparecer un jugador se restaura el reloj del acto (o se lleva un reloj por jugador), o el tiempo del nivel sigue corriendo sin retroceder?


## Uso del auditor

| Bloque | Ejecutor | Modelo y esfuerzo | Cómo se lanzó | Tokens (total · caché) | Duración |
|---|---|---|---|---|---|
| AUD-A9b | Gemini 4 Neon | `gemini-4-neon-high` (high) | `flujo/ejecutor.py --cli gemini`, conversación nueva `92f7b5fa` | 427 191 · 4 125 439 | 10 min 30 s |

- **AUD-A9b:** entrada 365 870, salida 61 321, razonamiento 45 212; estado `SUCCESS`, código 0; +132 -0 líneas en 1 archivo.
