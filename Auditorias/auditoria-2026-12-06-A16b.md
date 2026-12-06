# Auditoría A16b — Correcciones de AUD-A16

Rama: `nivel` (`98482d3..82becc1`), worktree `C:\ProyectosNE\SXGPC-wt\nivel`.
Suite completa (`powershell -NoProfile -ExecutionPolicy Bypass -File tests/correr_pruebas.ps1 > .scratch/aud-suite.txt 2>&1`): Godot 325 pruebas, 0 fallos; Python 63 pruebas, 0 fallos; `RESULTADO: OK`; 0 avisos nuevos frente a `main` y A16.

Verificación adicional (ORDEN):
- Hallazgos 1, 3 (salvo `#2190`), 4 (salvo `#2190`), 5, 6, 7 y 8 de `AUD-A16` corregidos dentro de alcance (`98482d3..HEAD`) y con pruebas que cubren cada caso.
- Condiciones negadas (`.scratch/negadas-f9-f10.txt`): 0 condiciones `C: !` en los 18 eventos portados por A16/A16b (`F9 #2131, #2203, #2206, #2211-#2214, #2331, #2390, #2391`; `F10 #2058, #2160, #2173, #2186-#2190`).
- `Timer (ot=-4)` en `.scratch/ev9.txt` y `.scratch/ev10.txt` (39 apariciones de `code=-1` y `code=-2`): confirma que el parámetro `timer` está en milisegundos, `code=-1` es `Timer > T` y `code=-2` es `Timer < T`. `comparison` (`14`, `26`, `28`, `34`, `40`, `48`, `56`, `122`) no es un operador de `COMPARISON_NAMES` (`0..5`).

---

## Hallazgos (1 total: 1 bloquea)

### 1. [BLOQUEA] `#2190` (Frame 10 G222) invierte el operador (`>` en vez de `<`) y usa `300` ticks (5,00 s) en vez de `30` ticks (0,50 s)
- **Ubicación:** `port/engine/level/level_triggers.gd:276-277`, `port/engine/physics_constants.gd:940-943`, `port/engine/tests/test_a16_disparadores.gd:404-439, 568-595`.
- **Qué pasa:**
  1. `Event #2190` en `docs/eventos/final-fall-a16.txt:2361-2364` (`.scratch/ev10.txt:12195-12198`) tiene `C: Player_MovementValues [AltVal(23:X), > 1500]` y `C: Timer (ot=-4, code=-2) [time({'timer': 500, 'loops': 0, 'comparison': 34})]`.
  2. Todos los `Timer` de F9 y F10 confirman que `timer` va en milisegundos (`500` ms = 30 ticks a 60 Hz), `code=-1` es `Timer > T` y `code=-2` es `Timer < T`:
     - Ventanas combinadas: F9 `#10`/`#11` y F10 `#15`/`#16` (`code=-1 [250]` + `code=-2 [500]`); F9 `#1932`-`#1935` y F10 `#1847`-`#1850` (`code=-1 [500]` + `code=-2 [1000]`).
     - Inicio de frame/respawn (`< 500 ms`): F9 `#1926` y F10 `#1841` (restaurar Lamp Post sin sonido); F9 `#2329` y F10 `#2284` (`Start the level facing left`).
     - Esperas (`> 1000 ms` / `> 3000 ms`): F9 `#1927` (`code=-1 [1000]`), `#1937`-`#1938` (`code=-1 [1000]`), `#13` (`code=-1 [3000]`).
     - `comparison` varía entre eventos con la misma condición (`28`, `40`, `122` en `#1932`-`#1934`), así que no indica `>`.
  3. Siguiendo el prompt A16b, el código usa `BG_FF2_CHECKPOINT_TICKS := 300` y `_bg_timer_ticks > C.BG_FF2_CHECKPOINT_TICKS`. En `act2.json`:
     - Al reaparecer en cualquier checkpoint (`id 155` en `x=1698`, `209` en `5922`, `134` en `6272`, `94` en `6329`, `314` en `13275`, todos `> 1500`), `#2190` no fija `background = 1` durante los primeros 30 ticks.
     - Pasados 300 ticks (5 s), como `#2190` corre después de `_bg_order` dentro de `_step_bg`, sobrescribe `background_state` a `1` en cada tick para todo `X > 1500`, anulando `bg_inside` (`2`, ids `356` en `x=5420` y `347` en `x=7435`) durante el resto del acto.
- **Cómo comprobarlo:**
  - Confirmar `Timer` en `.scratch/ev9.txt` y `.scratch/ev10.txt`:
    `python -c "for fn in ['.scratch/ev9.txt','.scratch/ev10.txt']: [print(fn, l.strip()) for l in open(fn,encoding='utf-8',errors='replace') if 'Timer (ot=-4, code=-1)' in l or 'Timer (ot=-4, code=-2)' in l]"`
  - Confirmar triggers de `act2.json`:
    `python -c "import json; d=json.load(open('port/assets/final_fall/layout/act2.json',encoding='utf-8')); print([(o['id'],o.get('object'),o['x']) for o in d['objects'] if o['kind']=='checkpoint' or o.get('params',{}).get('trigger_type','').startswith('bg_')])"`
- **Corrección propuesta:**
  1. En `port/engine/physics_constants.gd:940-943`, fijar `BG_FF2_CHECKPOINT_TICKS := 30` (`500 ms` a `60 Hz`, `< 30` ticks).
  2. En `port/engine/level/level_triggers.gd:249, 276-278`, cambiar la condición a `< C.BG_FF2_CHECKPOINT_TICKS` e incrementar `_bg_timer_ticks += 1` al final de `step()` (tras `_step_bg`) para que los primeros `30` ticks (`0..29`) cumplan `< 30` y el tick `31` (`_bg_timer_ticks == 30`) deje de disparar.
  3. Actualizar `test_respawn_act2_reinicia_contador_2190` y `test_evento_2190_bordes_x_1500_y_ticks_300` para comprobar:
     - `X = 1500` no dispara en los ticks `1..30` ni en `31`;
     - `X = 1501` dispara en los ticks `1..30` (`background_state == 1`);
     - en el tick `31` (con `background_state` en `0` o `2` por `bg_inside`) `#2190` ya no sobrescribe a `1`;
     - tras `on_player_respawn(p)` en `X > 1500`, vuelve a disparar durante `30` ticks y deja de hacerlo en el tick `31`.

---

## Uso del auditor

| Bloque | Ejecutor | Modelo y esfuerzo | Cómo se lanzó | Tokens (total · caché) | Duración |
|---|---|---|---|---|---|
| AUD-A16b | Gemini 4 Hydrogen | `gemini-4-hydrogen-high` (high) | `flujo/ejecutor.py --cli gemini`, conversación nueva `69d9b89a` | 192 185 · 1 725 928 | 2 min 34 s |

## Nota del orquestador

El hallazgo viene de un error del prompt de A16b (el orquestador escribió "Timer > 5 s"). El ejecutor lo dejó como duda y el auditor lo confirmó con los 39 `Timer` de F9 y F10: `timer` va en milisegundos, `code=-1` es "mayor que" y `code=-2` "menor que". Se corrige en A16c.
