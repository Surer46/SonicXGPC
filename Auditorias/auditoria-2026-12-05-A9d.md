# Auditoría bloque A9d — Correcciones de AUD-A9c (2026-12-05)

Rama: `physics` (`9ceee81`, commits `bbf8ea8..9ceee81` sobre `8456a68`; merge-base con `main`: `8456a68`). Entrega: `entregas/entrega-2026-12-05-A9d.md`.

## Suite

- Comando: `powershell -NoProfile -ExecutionPolicy Bypass -File tests/correr_pruebas.ps1 > .scratch/aud-suite.txt 2>&1`
- Resultado: Godot `222 pruebas, 0 fallos`, Python `63 tests OK`, `RESULTADO: OK`.
- Avisos nuevos frente a `main`: ninguno (`0` `WARNING`, `0` `leaked`, `0` `still in use`, `0` `ObjectDB`; las 18 líneas `ERROR:` son pruebas negativas esperadas).

## Alcance y reglas duras

- `git diff --stat 8456a68..9ceee81` (igual a `git diff --stat main...HEAD`): 5 archivos, 4 en `port/engine/` (`badnik_projectile.gd`, `frog.gd`, `test_a9_badniks.gd`, `test_a9_lamp_post.gd`) y `entregas/entrega-2026-12-05-A9d.md`. `git diff --stat main..HEAD` solo añade 2 archivos en `Prompts/` que avanzaron en `main` tras `8456a68`.
- Sin cambios en `port/project.godot`, `original/`, `decompiled/`, `port/assets/`, `port/levels/`, `docs/` ni duplicados (regla 12).
- Reglas duras: cero `CharacterBody2D`/`Area2D`/`PhysicsBody2D`, cero trigonometría flotante en código de `port/engine/`, cero aleatorio sin semilla, cero constantes mágicas nuevas.

## Estado de hallazgos AUD-A9c (1-5)

1. **Corregido** (`bbf8ea8`): `test_proyectiles_fidelidad_shooter_y_buzzbomber` (`port/engine/tests/test_a9_badniks.gd:967-1015`) dispara balas desde `ShooterBot` y `Buzzbomber` reales sin fijar `destroy_on_invincible` ni `destroy_on_hit` a mano. Comprobado por mutación en `.scratch/mut_port` (sin tocar el árbol):
   - Borrar `shooter_bot.gd:58` (`shot.destroy_on_invincible = true`) -> falla (`exit=1 RESULT=shooter invencible: [false, true]`).
   - Borrar `buzzbomber.gd:38` (`shot.destroy_on_hit = false`) -> falla (`exit=1 RESULT=buzzbomber al herir: [true, false]`).
2. **Corregido** (`25b4b98`): `test_lamp_post_estrella_bonus` (`port/engine/tests/test_a9_lamp_post.gd:79-87, 100-101`) añade caso `tick_count = 181`, `rings = 24` comprobando `low_stars.is_empty()`. Mutación quitando `p.rings >= C.LAMP_POST_STAR_RINGS and` en `lamp_post.gd:97` -> falla (`exit=1 RESULT=no debía emitir con 24 anillos: [(400, 723)]`).
3. **Corregido** (`0b3db74`): `badnik_projectile.gd:64-65` destruye el proyectil con `destroy_on_invincible` cuando `not p.hurt and not p.dead and (p.invincible or p.invulnerable_time > 0)` (fiel a `Event #1716`). Comprobado:
   - Mutación quitando `or p.invulnerable_time > 0` en `badnik_projectile.gd:64` -> falla `test_proyectiles_fidelidad_shooter_y_buzzbomber` (`exit=1 RESULT=shooter invulnerable: [false, true, true]`).
   - Matriz completa en `.scratch/check_a9d.gd` sobre proyectiles reales de `ShooterBot`, `Buzzbomber`, `Crabmeat` y `Asteron`:
     - `shooter/invuln_post_hit`: `ret=true active=false hurt=false dead=false rings=5 shield=1 xsp=0 ysp=0 invuln=60`; en simulación de nivel (`SIM_SHOOTER_INVULN`): impacta en tick 37, `active=false hurt=false dead=false rings=5 xsp=0 ysp=0 invuln=20 pos=(559,780)`.
     - `shooter/already_hurt` y `shooter/already_dead`: `ret=false active=true`.
     - `buzzbomber`, `crabmeat`, `asteron`: sin cambios en los 6 modos (`normal_rings`, `normal_dead`, `invincible`, `invuln_post_hit`, `already_hurt`, `already_dead`).
4. **Corregido** (`912ae48`): `test_motobug_movimiento` (`port/engine/tests/test_a9_badniks.gd:65-83`) comprueba tick 60 (`[585, 120]`) y tick 120 (`[585, 240]`). Mutación revirtiendo `C.MOTOBUG_SWAY_OFFSETS[phase]` en `motobug.gd` a `int(cos(deg_to_rad(phase * 2)) * 30)` -> falla (`exit=1 RESULT=tick 60: [586, 120]`).
5. **Corregido** (`ff3fa46`): cabecera de `port/engine/objects/frog.gd:9-15` actualizada (`#1625-#1628`, `+-27 px`, reinicio solo por `|dx| >= 100`). `test_frog_lengua_atrae_sin_dano` (`port/engine/tests/test_a9_badniks.gd:705-722`) prueba jugador en el aire con `ysp = -0x300` verificando `ysp == 0`. Mutación borrando `p.ysp = 0` en `frog.gd:28` -> falla (`exit=1 RESULT=lengua touch aire: [false, 5, false, 512, -712, false]`).

## Hallazgos

Sin hallazgos ni regresiones nuevas en A9d.


## Uso del auditor

| Bloque | Ejecutor | Modelo y esfuerzo | Cómo se lanzó | Tokens (total · caché) | Duración |
|---|---|---|---|---|---|
| AUD-A9d | Gemini 4 Neon | `gemini-4-neon-high` (high) | `flujo/ejecutor.py --cli gemini`, conversación nueva `b1c36e7e` | 137 439 · 1 066 091 | 3 min 0 s |

- **AUD-A9d:** entrada 122 312, salida 15 127, razonamiento 7 754; estado `SUCCESS`, código 0; +34 -0 líneas en 3 archivos.
