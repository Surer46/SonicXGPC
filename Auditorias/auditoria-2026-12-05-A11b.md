# Auditoría AUD-A11b

- Rama: `physics` (`8755a55..HEAD`, 12 commits, 9 archivos cambiados, `+490/-111`; merge-base con `main` en `64c5dbb`, 15 archivos, `+1207/-7`). Todos los archivos están dentro del alcance permitido del prompt; sin duplicados (regla 12), sin tocar `port/engine/player/`, `port/project.godot`, `original/` ni `decompiled/`.
- Reglas duras: 0 nodos de física de Godot, 0 lecturas directas de entrada, 0 aleatorios sin semilla, 0 literales numéricos fuera de `physics_constants.gd` en `moving_block.gd`, `platform_fall.gd` y `crumbling_block.gd`.
- Suite completa (`powershell -NoProfile -ExecutionPolicy Bypass -File tests/correr_pruebas.ps1 > .scratch/aud-suite.txt 2>&1`): Godot **260 pruebas, 0 fallos** (`OK`), Python **63 pruebas** (`OK`), `test_replay_a2.gd` y `test_a3_modos.gd` sin cambios frente a `64c5dbb` y sin avisos nuevos frente a `main`.
- Verificaciones ejecutadas (`.scratch/aud_verify_b.gd`, `.scratch/aud_verify_b2.gd`, `.scratch/aud_mutations.py`):
  - Hallazgo 1 (`#1732/#1734`): `MovingBlock1` id=329 mata en tick 123 con `head_at_death=2324` (`d=-1`, `min_alive_head=2325` `d=0`, `on_obj=false`); `MovingBlock 2` id=330 mata en tick 122 con `head=2324`; `CHECK2_FLOOR_CRUSH` (id=330) mata en tick 130; jugador empujando contra techo (`CHECK1B_PUSH_CEIL`) y jugador sobre otra plataforma (`CHECK1B_OTHER_BLOCK`) no mueren.
  - Hallazgo 2 (`#1728-#1731`): `CHECK3_DESYNC` da idéntico `angle_deg=122` y fase opuesta (`2370 / 2398 / 2370`) en ids 329, 330 y 331.
  - Hallazgo 3: `CHECK4_CRUMBLE_PUSH` y `CHECK4B_RESPAWN_PUSH` mantienen `grounded=true` y limpian `pushing=false`.
  - Hallazgo 4: 0 referencias restantes a `stop_y` / `NO_LIMIT` en `port/engine/`; `Platform End` sigue inerte (`test_a6_nivel.gd` pasa); `id=157` para en suelo real (`y=1489`, `bot=1495`, `d=-1`, último píxel libre `1494`).
  - Hallazgo 7 (16.16): `ysp_sub >= 0` siempre (`ysp_sub >> 8` trunca hacia cero); aceleración 75 vs 75 ticks de Fusion; frenado desde tope `98304` dura 151 ticks (`150 ± 1`), distancia `113.02 px` vs `113.25 px` (`-0.20 %`).
  - Hallazgo 8: confirmado contra `port/assets/final_fall/images/manifest.json` (imagen `8239`: `75x13`, hotspot `[-9, -6]` -> `cy = hotspot_y + 13`) y `port/assets/water/water.json` (`General_Water_Horizon` centrada en `level_y`).
  - Hallazgo 9: `CrumblingBlock` sólido 60 ticks (`timer == 1` en tick 1, suelta en tick 61) y `cb.y == 408` exacto tras 8 ticks (`A = 61..69`).
  - Hallazgo 6 técnico y Hallazgo 10: `pf.loaded` recalculado tras `camera.reset_to_target()` (`mb_pause=0`, `pf_far_loaded=false`); `C.MOVING_BLOCK_COS_27.size()` en lugar de `360`.
  - Pruebas existentes modificadas (5 en `test_a11_plataformas.gd`): todas justificadas por eventos de Fusion o corrección técnica del prompt; sin valores copiados del código nuevo.
  - `docs/DECISIONES.md`: `Platform End` marcado resuelto (`- [x] Orquestador`), `Knux Rocks` (`#2160`, `[14, 33]`) pendiente del bloque de objetos de ruta, y pregunta multijugador para Zuy registrada.
  - Mutaciones en copia aislada `.scratch/mut_port/`: las 8 mutaciones del punto 10 (M1–M8) y 6 mutaciones adicionales de A11b (M9–M14) fallan la suite; M2 expone el hallazgo 1 y M15 expone el hallazgo 2.

## Hallazgos

### 1. [menor] Uso tras liberación (`lv.free()`) en la rama de fallo de `test_platform_fall_frenado_desde_tope`
- **Ubicación:** `port/engine/tests/test_a11_plataformas.gd:467-469`
- **Qué pasa:** Cuando falla la aserción de `#1901` con jugador en suelo (`if not p.grounded or sp_after_ground != sp_before_ground:`), el bloque llama a `lv.free()` (que libera `p`, hijo de `lv`) y en la línea siguiente lee `p.grounded` para armar el texto de error. Ante cualquier regresión en `and any_air` de `platform_fall.gd:108`, Godot lanza `SCRIPT ERROR: Invalid access to property or key 'grounded' on a base object of type 'previously freed'.` y la prueba devuelve `<null>` en vez del mensaje de diagnóstico.
- **Cómo comprobarlo:** Ejecutar `.scratch/aud_mutations.py` (mutación `M2_quitar_any_air_1901` sobre copia en `.scratch/mut_port/`): reporta `FAIL test_platform_fall_frenado_desde_tope: <null>` y `SCRIPT ERROR: Invalid access to property or key 'grounded' on a base object of type 'previously freed'.`.
- **Corrección propuesta:** Capturar `var p_grounded := p.grounded` antes de `lv.free()` y usar `str(p_grounded)` en el `return`.

### 2. [menor] Sin prueba de regresión para la separación `standing`/`pushing` en `Level._respawn`
- **Ubicación:** `port/engine/level/level.gd:394-399`, `port/engine/tests/test_a11_plataformas.gd:272-318`
- **Qué pasa:** El arreglo de Hallazgo 3 en `crumbling_block.gd:86-91` está cubierto por `test_crumbling_block_empujando_mantiene_grounded` (mutación M11 falla), pero el arreglo equivalente en `level.gd:394-399` (`_respawn`) no tiene ninguna prueba con un segundo jugador empujando una plataforma al reaparecer otro. El comportamiento en `level.gd` es correcto (verificado con `CHECK4B_RESPAWN_PUSH` en `.scratch/aud_verify_b2.gd`: `p2_was_push=true, p2_grounded=true, p2_pushing=false`), pero revertir `level.gd:394-399` a `if pf.is_standing(q) or pf.is_pushing(q):` deja la suite completa en verde (`12/12`).
- **Cómo comprobarlo:** Ejecutar `.scratch/aud_mutations.py` (mutación `M15_fusionar_standing_pushing_respawn` sobre copia en `.scratch/mut_port/`): `SURVIVED (!) -> ['SUMMARY total=12 failed=0']`.
- **Corrección propuesta:** Añadir un caso de dos jugadores en `test_a11_plataformas.gd` donde P2 empuja el costado de una plataforma desde el suelo mientras P1 muere y reaparece, verificando `p2.grounded == true` y `p2.pushing == false`.

## Uso del auditor

| Bloque | Ejecutor | Modelo y esfuerzo | Cómo se lanzó | Tokens (total · caché) | Duración |
|---|---|---|---|---|---|
| AUD-A11b | Gemini 4 Neon | `gemini-4-neon-high` (high) | `flujo/ejecutor.py --cli gemini`, conversación nueva `9a39c236` | 216 605 · 3 097 073 | 7 min 52 s |

- **AUD-A11b:** entrada 177 359, salida 39 246, razonamiento 18 302; estado `SUCCESS`, código 0; +11 -7 líneas en 4 archivos.
