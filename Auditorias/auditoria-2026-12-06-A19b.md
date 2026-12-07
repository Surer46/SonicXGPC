# Auditoría A19b — Anillo gigante de Final Fall

Rama: `anim` (`3e6ed3e..0816e87`, `git diff main..HEAD`).
Suite: `powershell -NoProfile -ExecutionPolicy Bypass -File tests/correr_pruebas.ps1 > .scratch/aud-suite.txt 2>&1` -> Godot **443 pruebas, 0 fallos**; Python **68 pruebas, 0 fallos**; `RESULTADO: OK`; sin avisos nuevos frente a `main` ni en `test_a19b_anillo_gigante.gd`.

## Hallazgos

### 1. [menor] Tope `GIANT_RING_SPARKLE_MAX` (20) sin prueba que lo ejerza

- **Dónde:** `port/engine/objects/giant_ring.gd:93`, `port/engine/tests/test_a19b_anillo_gigante.gd:342-365`.
- **Qué pasa:** Ninguna prueba llega a 20 destellos vivos. Con un solo anillo (1 destello cada 2 ticks y 35 ticks de vida), el máximo natural es 18 (`test_f_un_destello_cada_dos_ticks_dentro_de_25_px:365`). Si se cambia `GIANT_RING_SPARKLE_MAX` a `999` o se borra `total < C.GIANT_RING_SPARKLE_MAX`, la suite sigue en verde.
- **Cómo comprobarlo:** Cambiar `GIANT_RING_SPARKLE_MAX := 20` a `999` en `port/engine/physics_constants.gd:1405` y correr `test_a19b_anillo_gigante.gd`; pasan las 19 pruebas.
- **Corrección:** Añadir una prueba en `port/engine/tests/test_a19b_anillo_gigante.gd` con dos anillos activos a menos de 230 px del jugador (sin tope llegarían a 36 destellos tras 40 ticks) y comprobar que la suma de `sparkles.size()` no supera 20.

### 2. [menor] Cabecera duplicada en las pruebas

- **Dónde:** `port/engine/tests/test_a19b_anillo_gigante.gd:415-418`.
- **Qué pasa:** La línea `# --- SaveState ---` aparece duplicada dos veces seguidas.
- **Cómo comprobarlo:** Leer `port/engine/tests/test_a19b_anillo_gigante.gd` líneas 415–418.
- **Corrección:** Borrar la cabecera repetida.

## Comprobación de puntos de la orden

- **Temporizadores (`#1932`–`#1938` / `#1847`–`#1853`):** `code=-1` (`>`) y `code=-2` (`<`) coinciden con el resto del volcado (`#10`/`#11`, `#1926`/`#1927` de Lamp Post) y con `mfa_reader.py`; la traducción a `tick_count` (`30 < t < 60` -> 31..59; `t > 60` -> 61+) coincide con `LampPost` (`t > 180` para 3000 ms).
- **Jugador capturado (`level.gd`):** `capture_for_special_stage` / `release_captured_player(s)` restauran `control_locked`, `visible` e `invulnerable_time` y se limpian en `remove_player`, `set_objects` y `_clear_objects`. El límite conocido (objetos que recorren `level.players` y `PlayerHealth.kill`) está documentado en la entrega.
- **Asociación `±200 px` y descarte en Acto 2:** Coincide con `act1.json` y `act2.json`. El anillo id 4 `(7430, -111)` se descarta con el mismo filtro `x < 0 or x >= res.width_px or y < 0 or y >= res.height_px` de `object_loader.gd:187`.
- **SaveState:** `RefCounted`, sin singleton/autoload ni E/S de disco; `Level` inicializa `SaveState.new()` vacío.
- **Conteos de `test_a6_nivel.gd`:** `39 -> 36` inertes y `trigger 13 -> 10` coinciden con los 3 `giant_ring` dentro del mapa en `act1.json`.
- **Mutaciones:** Todas las constantes de la sección "Anillo gigante (A19b)" en `port/engine/physics_constants.gd:1384-1422` coinciden con sus eventos y con la imagen `2525` (`52x62`, hotspot `[26, 31]`) de `port/assets/final_fall/images/manifest.json`.
- **Azar (`Level.next_random`):** Los anillos del Acto 1 (`x = 3352, 3908, 7438`) quedan a más de 800 px de la arena de Fang (`5856..6623`) y `GiantRing.step_all` corre después de `fang.step(self)`; los hashes de replay no cambian.

## Uso del auditor

`tablero fila gemini-AUD-A19b`: gemini-4-neon-medium, 296 s, 133 736 tokens, SUCCESS.

## Decisión del orquestador

Los 2 hallazgos son menores y los corregí yo en `anim`:

- Hallazgo 1: prueba nueva `test_f_tope_de_20_destellos`, con dos anillos en el frame 10. Con el tope a 999 falla (36 destellos vivos).
- Hallazgo 2: borrada la cabecera duplicada.

Suite en `anim`: 444 pruebas Godot y 68 Python, en verde. Se fusiona a `main`.

Nota: el tope se aplica también en el frame 9, que en el original no lo tiene. Ahí no tiene efecto, porque los anillos del Acto 1 están a más de 460 px entre sí y un jugador no puede tener dos a menos de 230 px.

Las preguntas de la entrega (anillo fuera del mapa en el Acto 2, escudo, varios jugadores y +50 repetible) quedan para Zuy en `DECISIONES.md`.
