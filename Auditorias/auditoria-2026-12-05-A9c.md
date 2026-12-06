# Auditoría bloque A9c — Correcciones de AUD-A9b (2026-12-05)

Rama auditada: `physics` (`cfafc4c`, commits nuevos `14bd142..cfafc4c` sobre `f570d30`; merge-base con `main`: `3827b80`). Entrega: `entregas/entrega-2026-12-05-A9c.md`.

## Suite

- Comando: `powershell -NoProfile -ExecutionPolicy Bypass -File tests/correr_pruebas.ps1 > .scratch/aud-suite.txt 2>&1`
- Resultado: Godot `222 pruebas, 0 fallos`, Python `63 tests OK`, `RESULTADO: OK`.
- Avisos nuevos frente a `main`: ninguno (`0` `WARNING`, `0` `leaked`, `0` `still in use`, `0` `ObjectDB`; todas las líneas `ERROR:` corresponden a pruebas negativas esperadas).

## Alcance

- `git diff --stat f570d30..cfafc4c`: 15 archivos, 14 en `port/engine/` y `entregas/entrega-2026-12-05-A9c.md`.
- `git diff --stat main...HEAD`: 16 archivos (los de A9b + A9c). `git diff --stat main..HEAD` muestra además 4 archivos borrados en `Prompts/` solo porque `main` avanzó 4 commits (`8e3ca54`, `dc38ce7`, `7eb40e8`, `a2e716a`) tras `3827b80`.
- Sin cambios en `port/project.godot`, `original/`, `decompiled/`, `port/assets/`, `port/levels/`, `docs/` ni `Prompts/`. Sin duplicados (regla 12).
- Reglas duras: cero `CharacterBody2D`/`Area2D`/`PhysicsBody2D`, cero `cos(`/`sin(`/`tan(`/`atan`/`deg_to_rad`/`rad_to_deg` en código de `port/engine/`, cero aleatorio sin semilla.

## Estado de hallazgos AUD-A9b (1-9)

1. **Corregido** (`14bd142`): `BUTTERFLY_SPEED_PERIOD := 3` (`physics_constants.gd:687`, 50 ms a 60 Hz, `#1680`), comentarios actualizados y `test_butterfly_persecucion` (`test_a9_badniks.gd:852-870`) falla si se revierte a `30` (tick 6 daría `speed 1`, tick 30 `x = 596, speed 1`).
2. **Corregido** (`217c101`): `MOTOBUG_SWAY_OFFSETS` (`physics_constants.gd:555-568`, 180 enteros) reproduce exactamente `trunc(cos(D) * 30)` en los 180 ángulos pares (`0..358`), simétrico en cuadrantes y bordes (`D=60 -> 15`, `D=120 -> -15`, `D=240 -> -15`, `D=300 -> 15`; verificado con Python y en Godot headless `x60 = 585`, `x120 = 585`). Sin trigonometría flotante en `port/engine/`. Falta cobertura de los bordes `120°`/`240°` en prueba (ver hallazgo #4).
3. **Corregido** (`e033576`): `# ESTIMADO:` restaurado en `CRAB_PAUSE_TICKS`, `BUZZ_FIRE_PAUSE`, `SHOOTER_FIRE_PERIOD`, `SHOOTER_FIRE_TICK` (`physics_constants.gd:590, 615, 633-634`); `SHOOTER_FIRE_TICK := 9` comprobado en `test_shooter_bot_rafaga` (`before_shot1 == 0` en tick 8, bala 1 en tick 9); `crabmeat.gd:43` cambia `else:` por `if pause_timer == 0:` (exactamente 100 ticks parado, reanuda a `619` en tick 120; falla `test_crabmeat_movimiento_y_disparo` si se revierte).
4. **Corregido** (`cf7087b`): `physics_constants.gd:594-596` cita `Active object 5/6` (`#1311`, imágenes `1467`/`1469` y `1470`/`1471`, `6x6` y `12x12`) y documenta que la caja fija toma `6`.
5. **Corregido** (`4c8309a`): `set_objects()` reinicia `pending_scores = []` y `_rng.seed = rng_seed` (`level.gd:198-200`); `_clear_objects()` reinicia `tick_count = 0` (`level.gd:380`). `test_level_reinicia_prng_al_recargar` (`test_a9_badniks.gd:808-842`) falla si se revierte cualquiera de los tres reinicios.
6. **Corregido** (`3c6e83c`): `foot_y() = y + C.LAMP_POST_HALF_HEIGHT - 1` (`lamp_post.gd:60`) coincide al píxel con `Y('Lamp Post')` en `act1.json` id 82 (`foot_y = 1083`, `cp.y = 1067`, probado en `test_lamp_post_ff1_id_82`; falla si se quita `- 1`). `bonus_star` añade `level.tick_count > C.LAMP_POST_STAR_MIN_TICKS` (`180`), pero deja sin cubrir `rings < 25` con `tick_count > 180` (ver hallazgo #2). `cp.time` y condiciones sin sistema de `#13` quedan pendientes a propósito.
7. **Corregido** (`f57ebfd`): literales exactos (`56` en `test_a9_badniks.gd:487`, `4` en `L569`), cadena completa de 6 escalones + reinicio tras aterrizar (`L316-362`), 3 casos faltantes de Motobug (`L222-270`, todos con colisión efectiva), `test_frog_lengua_atrae_sin_dano` (`L683-697`), `test_shooter_bot_invencible_y_bala_dana` (`L619-644`), `test_lamp_post_segundo_sobrescribe_checkpoint` y `test_lamp_post_dos_jugadores_reaparecen_en_su_poste` (`test_a9_lamp_post.gd:151-193`). Queda un punto menor en `test_frog_lengua_atrae_sin_dano` (ver hallazgo #5).
8. **Corregido a medias** (`fdc1fc2`):
   - Motobug `far_count` por eje (`#2184-#2187`): corregido y probado (`test_motobug_reanuda_por_ejes_fuera`).
   - Frog (`#1625-#1628`, `#1637/#1640`): corregido. Comprobado en Godot headless (`.scratch/check_a9c.gd`) que con `WeakRef` (`frog.gd:42, 90, 114-120`) tanto si Frog muere como si `Level.free()` corre con la lengua activa, ambos `WeakRef` pasan a `null` (`fg=false tongue=false`) sin fugas, ciclos `RefCounted` ni avisos al salir.
   - Asteron tick 101 (`#2191-#2193`) y cajas de `stararrow`: corregido y verificado contra `manifest.json` (`855` `7x6 -> 3x3`, `852`/`854` `7x4 -> 3x2`, `857`/`859` `5x5 -> 2x2`, criterio `floor(dim / 2)` uniforme con el resto de `physics_constants.gd`; únicas imágenes `stararrow*` del manifest).
   - Proyectiles (`#1716`, `#1286`): `destroy_on_hit = false` en Buzzbomber corregido; `Shooterbullet` **corregido a medias** porque no se destruye ante invulnerabilidad post-golpe (`p.invulnerable_time > 0`, ver hallazgo #3) y la prueba no verifica los flags fijados por `ShooterBot`/`Buzzbomber` (ver hallazgo #1).
9. **Corregido** (`d80b404`): `>> C.SUBPIXEL_SHIFT` en `asteron.gd` y `butterfly.gd`, defaults `BADNIK_DEFAULT_TOUCH_HALF` y `PROJECTILE_DEFAULT_HALF`, eliminadas `CRAB_LIMIT_*`, verificada `r[3]` (`-0x400`) en `test_motobug_dano_de_lado:307`. Quedan comentarios desactualizados en `frog.gd:9-13` (ver hallazgo #5).

---

## Hallazgos

### 1. [importante] `port/engine/tests/test_a9_badniks.gd:939-966` — `test_proyectiles_fidelidad_shooter_y_buzzbomber` asigna los flags a mano y no falla al revertir `shooter_bot.gd:58` o `buzzbomber.gd:38`

- **Qué pasa:** La prueba instancia `BadnikProjectile.create(...)` directamente y escribe `sb_shot.destroy_on_invincible = true` (`L945`) y `bb_shot.destroy_on_hit = false` (`L956`). `test_shooter_bot_invencible_y_bala_dana` (`L633-635`) también crea `shooter_bullet` a mano. Ninguna prueba de la suite dispara proyectiles desde `ShooterBot` o `Buzzbomber` para comprobar su comportamiento al impactar; si se borran `shooter_bot.gd:58` y `buzzbomber.gd:38`, las 222 pruebas siguen en verde.
- **Cómo comprobarlo:**
  - `Get-ChildItem port/engine/tests/ -Filter *.gd | Select-String "destroy_on_invincible|destroy_on_hit"` (solo aparecen asignadas manualmente en `test_a9_badniks.gd:945, 956`).
  - Leer `port/engine/tests/test_a9_badniks.gd:633-638, 939-966`.
- **Corrección propuesta:** Hacer que `ShooterBot` y `Buzzbomber` disparen sus balas reales dentro de `test_proyectiles_fidelidad_shooter_y_buzzbomber` y comprobar el contacto sobre esos proyectiles sin tocar sus flags manualmente.

---

### 2. [importante] `port/engine/tests/test_a9_lamp_post.gd:42-93` — Regresión de cobertura: el requisito `p.rings >= 25` de `bonus_star` deja de estar probado al añadir `tick_count > 180`

- **Qué pasa:** `lamp_post.gd:97` exige `p.rings >= C.LAMP_POST_STAR_RINGS and level.tick_count > C.LAMP_POST_STAR_MIN_TICKS`. En `test_lamp_post_guarda_checkpoint` (`L42-63`), `p.rings = 10` pero `lv.tick_count = 0` (`<= 180`). En `test_lamp_post_estrella_bonus` (`L68-92`), los dos casos tienen `rings = 25` (`tick_count = 180` y `181`). Ninguna prueba evalúa `rings < 25` con `tick_count > 180`: si se eliminara `p.rings >= C.LAMP_POST_STAR_RINGS`, las 222 pruebas pasarían igual.
- **Cómo comprobarlo:** Leer `port/engine/objects/lamp_post.gd:97` y `port/engine/tests/test_a9_lamp_post.gd:42-93`.
- **Corrección propuesta:** Añadir en `test_lamp_post_estrella_bonus` un tercer caso con `lv.tick_count = 181` y `p.rings = 24` que verifique `stars.is_empty()`.

---

### 3. [menor] `port/engine/objects/badnik_projectile.gd:61-66` — `Shooterbullet` no se destruye ante jugador con invulnerabilidad post-golpe (`p.invulnerable_time > 0`, `#1716`)

- **Qué pasa:** En `Event #1716` (`docs/eventos/final-fall-a9.txt:173`), `Shooterbullet` se destruye al tocar `Player_CharacterSensor` siempre que `AltVal(17:R) == 0` (jugador no herido/muerto), sin exigir `Player_Others.AltVal(4:E) == 0` (invulnerabilidad post-golpe, ver `Event #838` en `docs/eventos/final-fall-objetos.txt:11`) ni `EvenMoreValues!.AltVal(2:C) == 0` (invencibilidad). `badnik_projectile.gd:63` solo comprueba `(hurt and destroy_on_hit) or (p.invincible and destroy_on_invincible)`: cuando `p.invulnerable_time > 0` y `p.invincible == false`, `touch_chk_hurt()` devuelve `false` y la bala queda `active = true`.
- **Cómo comprobarlo:**
  - `Select-String -Path docs/eventos/final-fall-a9.txt -Pattern "Event #1716 "` y `Select-String -Path docs/eventos/final-fall-objetos.txt -Pattern "Event #838 "`.
  - Ejecutar `shot.touch(p, lv)` con `p.invulnerable_time = 60` sobre una bala de `ShooterBot` (comprobado en `.scratch/check_a9c.gd`: `SHOOTER_VS_INVULN: active_before=true touch_ret=false active_after=true`).
- **Corrección propuesta:** Sustituir `destroy_on_invincible` por `destroy_on_touch` (o comprobar `(p.invincible or p.invulnerable_time > 0) and destroy_on_invincible`) en `badnik_projectile.gd:63` y probar `p.invulnerable_time > 0` en `test_proyectiles_fidelidad_shooter_y_buzzbomber`.

---

### 4. [menor] `port/engine/tests/test_a9_badniks.gd:57-78` — `test_motobug_movimiento` no prueba los bordes `120°`/`240°` ni la simetría de `MOTOBUG_SWAY_OFFSETS`

- **Qué pasa:** `test_motobug_movimiento` solo verifica ticks `1` (`D=2`, `629`), `45` (`D=90`, `600`), `90` (`D=180`, `570`) y `180` (`D=0`, `630`), en los que el código anterior con `int(cos(deg_to_rad(angle)) * 30)` devolvía los mismos valores. Si se revirtiera el commit `217c101` (reintroduciendo la asimetría `-14`/`-15` en `D=120°`/`240°`), toda la suite seguiría en verde.
- **Cómo comprobarlo:** Leer `port/engine/tests/test_a9_badniks.gd:57-78` y `Get-ChildItem port/engine/tests/ -Filter *.gd | Select-String "MOTOBUG_SWAY_OFFSETS"` (0 resultados).
- **Corrección propuesta:** Comprobar además tick `60` (`x == 585`, `D=120°`) y tick `120` (`x == 585`, `D=240°`) en `test_motobug_movimiento` (o verificar simetría de `C.MOTOBUG_SWAY_OFFSETS`).

---

### 5. [menor] `port/engine/objects/frog.gd:9-13` y `port/engine/tests/test_a9_badniks.gd:683-697` — Comentario obsoleto en `frog.gd` y aserción trivial de `p.ysp` en `test_frog_lengua_atrae_sin_dano`

- **Qué pasa:**
  1. El comentario de cabecera de `port/engine/objects/frog.gd:9-13` aún indica *"En el suelo (flag2): mira hacia el jugador más cercano"*, *"fuera de rango lo pone a 0"* (sin indicar `|dx| >= 100`) y *"a +-24 px"* (`FROG_TONGUE_DX` es `27`).
  2. `test_frog_lengua_atrae_sin_dano` (`test_a9_badniks.gd:683-697`) inicia al jugador con `p.ysp = 0`, por lo que afirmar `p.ysp == 0` tras `Tongue.touch()` no detecta si se borrara `p.ysp = 0` (`frog.gd:27`).
- **Cómo comprobarlo:** Leer `port/engine/objects/frog.gd:9-14, 25-31` y `port/engine/tests/test_a9_badniks.gd:683-697`.
- **Corrección propuesta:** Actualizar el encabezado de `frog.gd` (`#1625-#1628`, `+-27 px`) y probar `Tongue.touch()` también con un jugador en el aire con `p.ysp != 0` verificando que queda en `0`.


## Uso del auditor

| Bloque | Ejecutor | Modelo y esfuerzo | Cómo se lanzó | Tokens (total · caché) | Duración |
|---|---|---|---|---|---|
| AUD-A9c | Gemini 4 Neon | `gemini-4-neon-high` (high) | `flujo/ejecutor.py --cli gemini`, conversación nueva `8584475a` | 233 789 · 2 361 070 | 6 min 16 s |

- **AUD-A9c:** entrada 195 042, salida 38 747, razonamiento 27 980; estado `SUCCESS`, código 0; +66 -0 líneas en 2 archivos.
