# Cruce de condiciones negadas de Final Fall (F9 y F10) con el port (bloques A9–A16)

Fecha: 2026-12-06. Fuente: `docs/eventos/negadas-f9-f10.txt` (152 condiciones negadas: 72 en `F9` Final Fall Act 1 y 80 en `F10` Final Fall Act 2), cruzada contra `port/engine/`, `docs/eventos/*.txt`, `docs/DECISIONES.md` y `entregas/entrega-*.md`.

> Nota: `F10 #2204` y `#2205` (`pushspring` contra `LBlock`/`RBlock`) se portaron en el bloque **A8** (`port/engine/objects/push_spring.gd`), pero aparecen en `docs/eventos/final-fall-a16.txt` y `final-fall-objetos.txt` y en `docs/DECISIONES.md` (con el signo marcado como sin confirmar), por lo que se incluyen en la clasificación.

## a) Resumen por clase y por frame

| Clase | F9 (Acto 1) | F10 (Acto 2) | Total |
|---|---:|---:|---:|
| `OK` | 12 | 14 | 26 |
| `ERROR` | 3 | 3 | 6 |
| `DUDA` | 0 | 0 | 0 |
| `NO PORTADO` | 57 | 63 | 120 |
| **Total** | **72** | **80** | **152** |

## b) Condiciones con `ERROR` y `DUDA`

No hay casos `DUDA` (0). Los 6 casos `ERROR` corresponden a dos reglas de badniks portadas en el bloque A9 (en ambos actos):

| Frame | Evento | Grupo | Condición real (`.mfa`) | Archivo y línea del port | Original frente a port | Bloque | Corrección propuesta |
|---|---|---|---|---|---|---|---|
| F9 | `#1625` | `G182(Group 182)` | `!Mantis Badnik (ot=2, code=-3) [animation(5)]` | `port/engine/objects/frog.gd:65-66` (también `:9`, `:101` y prueba `port/engine/tests/test_a9_badniks.gd:726-745`) | Original: con `Flag 3 OFF` (sin atacar) y **sin** `animation(5)` (en el suelo, antes de saltar y tras aterrizar), gira hacia la izquierda cuando `X > Player.X`; Port: gira solo mientras salta (`if not landed:`) y nunca en el suelo. | A9 (A9c) | Girar `facing_left` hacia el jugador más cercano en suelo (`not jumped` y `landed and not attacking`), manteniendo fija la orientación durante el salto (`not landed`). |
| F9 | `#1626` | `G182(Group 182)` | `!Mantis Badnik (ot=2, code=-3) [animation(5)]` | `port/engine/objects/frog.gd:65-66` (también `:9`, `:101` y prueba `port/engine/tests/test_a9_badniks.gd:726-745`) | Original: con `Flag 3 OFF` y **sin** `animation(5)` (en el suelo), gira hacia la derecha cuando `X < Player.X`; Port: gira solo durante el salto (`if not landed:`) y no en el suelo. | A9 (A9c) | Misma corrección que F9 `#1625`: orientar al jugador en suelo sin ataque y congelar la orientación en el aire. |
| F9 | `#2174` | `G223(Group 223)` | `!HazardEnemy_Test 2 (ot=2, code=-3) [animation(1)]` | `port/engine/objects/motobug.gd:53-62` (también `:18` y pruebas `port/engine/tests/test_a9_badniks.gd:153-278`) | Original: al atacar (`Z == 1`) el Motobug muere SOLO cuando **no** está en `animation(1)` (en movimiento); parado (`animation(1)`) actúa de bumper (`#2172`/`#2173`) y solo muere por invencibilidad (`#2171`); Port: exige `stopped()` (`if not stopped(): return false`) y lo destruye cuando está parado. | A9 (A9b) | En `Motobug.touch()`: con `attacking` y `not stopped()`, llamar `kill_by(p, level)`; cuando `stopped()`, aplicar solo el rebote/inversión de `#2172`/`#2173` sin destruirlo salvo por `p.invincible`. |
| F10 | `#1540` | `G177(Group 177)` | `!Mantis Badnik (ot=2, code=-3) [animation(5)]` | `port/engine/objects/frog.gd:65-66` | Equivalente en Acto 2 de F9 `#1625`: gira en el salto (`not landed`) en lugar de en el suelo (`!animation(5)`). | A9 (A9c) | Misma corrección que F9 `#1625`. |
| F10 | `#1541` | `G177(Group 177)` | `!Mantis Badnik (ot=2, code=-3) [animation(5)]` | `port/engine/objects/frog.gd:65-66` | Equivalente en Acto 2 de F9 `#1626`: gira en el salto (`not landed`) en lugar de en el suelo (`!animation(5)`). | A9 (A9c) | Misma corrección que F9 `#1626`. |
| F10 | `#2101` | `G219(Group 219)` | `!HazardEnemy_Test 2 (ot=2, code=-3) [animation(1)]` | `port/engine/objects/motobug.gd:53-62` | Equivalente en Acto 2 de F9 `#2174`: destruye al Motobug parado en vez de cuando está en movimiento (`!animation(1)`). | A9 (A9b) | Misma corrección que F9 `#2174`. |

## c) Condiciones `OK`

| Frame | Evento | Archivo y línea |
|---|---|---|
| F9 | `#1637` | `port/engine/objects/frog.gd:115-121` |
| F9 | `#1640` | `port/engine/objects/frog.gd:115-121` |
| F9 | `#1652` | `port/engine/objects/frog.gd:73-78` |
| F9 | `#1654` | `port/engine/objects/frog.gd:73-78` |
| F9 | `#1656` | `port/engine/objects/frog.gd:73-78` |
| F9 | `#1899` | `port/engine/objects/platform_fall.gd:76-87` |
| F9 | `#1900` | `port/engine/objects/platform_fall.gd:106-107` |
| F9 | `#1901` | `port/engine/objects/platform_fall.gd:96-109` |
| F9 | `#1926` | `port/engine/objects/lamp_post.gd:77` |
| F9 | `#1927` | `port/engine/objects/lamp_post.gd:77` |
| F9 | `#2179` | `port/engine/objects/motobug.gd:67-71` |
| F9 | `#2180` | `port/engine/objects/motobug.gd:67-71` |
| F10 | `#1552` | `port/engine/objects/frog.gd:115-121` |
| F10 | `#1555` | `port/engine/objects/frog.gd:115-121` |
| F10 | `#1567` | `port/engine/objects/frog.gd:73-78` |
| F10 | `#1569` | `port/engine/objects/frog.gd:73-78` |
| F10 | `#1571` | `port/engine/objects/frog.gd:73-78` |
| F10 | `#1814` | `port/engine/objects/platform_fall.gd:76-87` |
| F10 | `#1815` | `port/engine/objects/platform_fall.gd:106-107` |
| F10 | `#1816` | `port/engine/objects/platform_fall.gd:96-109` |
| F10 | `#1841` | `port/engine/objects/lamp_post.gd:77` |
| F10 | `#1842` | `port/engine/objects/lamp_post.gd:77` |
| F10 | `#2106` | `port/engine/objects/motobug.gd:67-71` |
| F10 | `#2107` | `port/engine/objects/motobug.gd:67-71` |
| F10 | `#2204` | `port/engine/objects/push_spring.gd:85-88` *(bloque A8; confirma la lectura negada pendiente en `docs/DECISIONES.md`)* |
| F10 | `#2205` | `port/engine/objects/push_spring.gd:81-84` *(bloque A8; confirma la lectura negada pendiente en `docs/DECISIONES.md`)* |

## d) Condiciones `NO PORTADO` por grupo

*(Cuando un evento tiene más de una condición negada en `negadas-f9-f10.txt`, su número se repite una vez por cada condición.)*

### F9 (`Final Fall Act 1` — 57 condiciones)
- **G3**: `#39`, `#40`, `#50`, `#50`, `#54`, `#55`
- **G29**: `#278`, `#279`, `#280`, `#281`
- **G47**: `#399`, `#403`
- **G74**: `#584`
- **G75**: `#595`, `#596`
- **G90**: `#757`, `#758`, `#759`, `#760`, `#761`
- **G91**: `#770`, `#771`, `#773`, `#773`
- **G97**: `#812`, `#812`, `#812`
- **G107**: `#877`, `#878`, `#879`, `#880`
- **G117**: `#998`, `#1000`, `#1002`, `#1010`
- **G118**: `#1015`
- **G119**: `#1030`
- **G124**: `#1070`
- **G153**: `#1223`
- **G174**: `#1490`, `#1491`
- **G175**: `#1503`
- **G177**: `#1547`
- **G218**: `#2122`, `#2125`
- **G226**: `#2218`
- **G227**: `#2227`, `#2227`, `#2227`, `#2227`, `#2227`, `#2227`, `#2227`, `#2227`, `#2227`, `#2227`, `#2227`

### F10 (`Final Fall Act 2` — 63 condiciones)
- **G2**: `#41`, `#42`, `#52`, `#52`, `#56`, `#57`
- **G26**: `#204`, `#205`, `#206`, `#207`
- **G44**: `#325`, `#329`
- **G71**: `#510`, `#510`, `#510`
- **G72**: `#521`, `#522`
- **G77**: `#565`, `#565`, `#565`
- **G87**: `#683`, `#684`, `#685`, `#686`, `#687`
- **G88**: `#696`, `#697`, `#699`, `#699`
- **G94**: `#738`, `#738`, `#738`
- **G104**: `#803`, `#804`, `#805`, `#806`
- **G114**: `#924`, `#926`, `#928`, `#936`
- **G115**: `#941`
- **G116**: `#956`
- **G121**: `#993`
- **G148**: `#1137`
- **G169**: `#1405`, `#1406`
- **G170**: `#1418`
- **G172**: `#1462`
- **G214**: `#2040`, `#2042`, `#2049`
- **G232**: `#2245`, `#2245`, `#2245`, `#2245`, `#2245`, `#2245`, `#2245`, `#2245`, `#2245`, `#2245`, `#2245`
- **G-**: `#2285`

## e) Volcados de `docs/eventos/` que muestran condiciones negadas como positivas

Ninguno de los 6 volcados de `docs/eventos/final-fall-*.txt` imprime `!` actualmente. A continuación se listan todos los eventos presentes en cada archivo cuya condición negada aparece sin `!` (distinguidos por frame; `final-fall-a15.txt` no contiene ninguno):

- **`docs/eventos/final-fall-a16.txt`**:
  - F9 `#2122` (L219)
  - F9 `#2125` (L229)
  - F10 `#2040` (L423)
  - F10 `#2049` (L438)
  - F10 `#2204` (L1288)
  - F10 `#2205` (L1306)
- **`docs/eventos/final-fall-a9.txt`**:
  - F9 `#1625` (L93), `#1626` (L94), `#1637` (L105), `#1640` (L108), `#1652` (L120), `#1654` (L122), `#1656` (L124)
  - F9 `#1926` (L182), `#1927` (L183)
  - F9 `#2174` (L194), `#2179` (L199), `#2180` (L200)
  - *(Nota: la sección de F10 en este archivo omite los eventos idénticos al F9.)*
- **`docs/eventos/final-fall-fin-de-acto.txt`**:
  - F9 `#2218` (L135)
- **`docs/eventos/final-fall-lmnq.txt`**:
  - F9 `#39` (L10), `#40` (L11), `#54` (L13), `#55` (L14)
  - F9 `#584` (L42)
  - F9 `#595` (L49), `#596` (L50)
  - F9 `#757` (L76), `#758` (L77), `#759` (L78), `#760` (L79), `#761` (L80)
  - F9 `#812` (L95 — 3 condiciones negadas mostradas como positivas)
  - F9 `#1503` (L142)
  - F10 `#510` (L163 — 3 condiciones negadas mostradas como positivas)
  - F10 `#565` (L164 — 3 condiciones negadas mostradas como positivas)
  - *(Nota: la sección de F10 en este archivo omite los eventos idénticos al F9.)*
- **`docs/eventos/final-fall-objetos.txt`**:
  - F9 `#998` (L16), `#1000` (L18), `#1002` (L20), `#1010` (L28), `#1015` (L31), `#1030` (L42)
  - F10 `#2204` (L197), `#2205` (L198)
  - *(Nota: la sección de F10 en este archivo omite los eventos idénticos al F9.)*
