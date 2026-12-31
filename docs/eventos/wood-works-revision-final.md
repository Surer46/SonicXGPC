# Revisión del tramo final de Wood Works Acto 2 (`x >= 9000`)

Informe de comparación entre el original (`.scratch/ww/ev14.txt`, frame 14 del `.mfa`), el layout (`port/assets/wood_works/layout/act2.json`) y el port (`port/levels/wood_works/`). La comparación es la de T565; los puntos marcados **CORREGIDO (A573)** se arreglaron después (`test_a573_ww2_final.gd`). Las citas `archivo:línea` y las tablas describen el código anterior a esas correcciones.

Las guías de referencia son `docs/eventos/wood-works-objetos.md` y `docs/eventos/wood-works-jefes.md`. Las diferencias marcadas aquí como **DISTINTO** corresponden a comportamientos observables que difieren del original sin estar ya documentados como decisión de Zuy ni como corrección de un bug o contenido muerto en las guías.

---

## Resumen de `DISTINTO` (ordenados por cuánto los notaría quien juega)

1. **CORREGIDO (A573). `liftchamber` — Polvo `Effects_Dust01` dirigido hacia abajo en vez de hacia arriba**
   - Original: `A2 #190` (`direction(4064)` = abanico 5..11 en rueda de 32 direcciones de Fusion, hacia arriba).
   - Port: `port/levels/wood_works/act_2/objects/lift_chamber.gd:111` usa `sin(angle) * C.LIFT_DUST_SPEED` con ángulos `56,25°..123,75°` en coordenadas de pantalla (`+Y` hacia abajo), por lo que el polvo sale hacia abajo hacia el agua y en `lift_chamber.gd:86` (`d["y"] > water.level_y`) se destruye en pocos ticks en lugar de subir.
2. **CORREGIDO (A573). `liftchamber` / `waterrise` — Falta el desplazamiento vertical de cámara durante el ascenso**
   - Original: `A2 #6`, `A2 #8`, `A2 #291` y `A2 #2119` (`waterrise.A` sube de `0` a `60` de `2` en `2` mientras `liftchamber.y > 780`, baja a `0` al llegar y desplaza la cámara `-waterrise.A` px).
   - Port: `port/levels/wood_works/act_2/objects/lift_chamber.gd:122-128` solo mueve `liftchamber.y`; no hay desplazamiento vertical de cámara ligado al ascensor.
3. **`Active 64` (Eggman A2) — Golpe desde abajo con Tails y Knuckles**
   - Original: `A2 #2392-#2396` exigen `vy > 0` (`AltVal(6:G) > 0`) para todos los golpes salvo Super (`#2391`).
   - Port: `eggman_conveyor.gd` llama a `BossCombat.strike_from_below(p, body)`, que solo vale para Tails volando y Knuckles planeando (regla de Sonic 3). Sonic no golpea desde abajo.
4. **CORREGIDO (A573). `Active 64` (Eggman A2) — `Active object 6` visible durante la entrada antes de empezar el combate**
   - Original: `A2 #2323` lo oculta y solo `A2 #2333` (con bandera `0` activa, `D >= 190`) lo muestra (`code=27`).
   - Port: `port/levels/wood_works/act_2/boss/eggman_conveyor.gd:171` calcula `shown := started and defeat_ticks < C.BELT_EGG_DEFEAT_ESCAPE`, por lo que aparece también durante los 190 ticks de descenso inicial (`descent < 190`).
5. **CORREGIDO (A573). `Active 64` (Eggman A2) — Rebote de envoltura (`wrap`) de `Active object 6` en `±80` en vez de `±120` y sin filtrar por signo de cinta**
   - Original: `A2 #2376-#2377` solo envuelven cuando `C > 0` (si `x > right + 80`, salta a `left - 120`) o `C < 0` (si `x < left - 80`, salta a `right + 120`).
   - Port: `port/levels/wood_works/act_2/boss/eggman_conveyor.gd:400-405` envuelve a `left - 80` / `right + 80` sin comprobar el signo de `belt_speed`.
6. **CORREGIDO (A573). `Active 64` (Eggman A2) — Frenado de `ConveyerRight 2` sin Eggman encima**
   - Original: `A2 #2344-#2345` solo frenan `C` de `0,05` en `0,05` cuando `S > 1000 && float.A < right - 180` (`C < 0`) o `S < 900 && float.A > left + 120` (`C > 0`).
   - Port: `port/levels/wood_works/act_2/boss/eggman_conveyor.gd:360-361` frena `belt_speed` siempre que Eggman no toque la cinta.
7. **CORREGIDO (A573). `Active 64` (Eggman A2) — Polvo de la cinta omitido en `900 <= S <= 1000` y dirección estrictamente horizontal**
   - Original: `A2 #2378-#2379` generan `Effects_Dust01` en `S < 1000` (dirección `31`) y `S > 1000` (dirección `126976`).
   - Port: `port/levels/wood_works/act_2/boss/eggman_conveyor.gd:353-358` solo genera polvo en `cycle < 900` y `cycle > 1000`, y con movimiento horizontal puro (`step = dir * speed`).
8. **CORREGIDO (A573). `Active 64` (Eggman A2) — Caja de daño inferior `Activate boss camera min 2` no exige tocar también `Active 64`**
   - Original: `A2 #2388` exige que `Player_SensorTopBig` solape **ambos** (`Active 64` y `Activate boss camera min 2`).
   - Port: `port/levels/wood_works/act_2/boss/eggman_conveyor.gd:546` comprueba solo `underside_rect(p)`.
   - Corrección aplicada: exigir las dos cajas en un mismo tick deja una franja de 1 px que un salto puede saltarse (defecto del original que no se copia). El port cuenta el recorrido del sensor respecto a la nave desde el tick anterior: subir en bola contra la panza hiere a cualquier velocidad; pasar por debajo sin tocar la nave, no.
9. **CORREGIDO (A573). `Active 64` (Eggman A2) — `bossbubble` nace siempre con ángulo inicial `0` en vez de `Random(360)`**
   - Original: `A2 #2350` asigna `AltVal(1:B) = Random(360)`.
   - Port: `port/levels/wood_works/act_2/boss/eggman_conveyor.gd:460` fija `"angle": 0`.
10. **`Active 64` (Eggman A2) — Arrastre de `ConveyerRight 2` solo comprueba el sensor del lado de empuje**
    - Original: `A2 #2375` exige ambos sensores laterales libres (`LeftBig.Z == 0` y `RightBig.Z == 0`).
    - Port: `port/levels/wood_works/act_2/boss/eggman_conveyor.gd:344-345` solo consulta `p.wall_room(dir)` en el sentido de empuje (igual que las cintas normales de A2 `#1603-#1606`).
11. **`Active 64` (Eggman A2) — Atracción de la corriente se detiene con paredes y con el jugador ahogándose/muerto**
    - Original: `A2 #2363-#2364` suman/restan `1 px/tick` a `Player_MovementValues.X` sin comprobar `wall_room` ni estado de ahogamiento.
    - Port: `port/levels/wood_works/act_2/boss/eggman_conveyor.gd:426-429` filtra por `_alive(p)` y usa `_push(..., wall_room)`.
12. **`cutscebe` / `eggman chase big` — Freno de la escena del puente actúa también si el jugador va hacia la izquierda**
    - Original: `A2 #305-#306` solo frenan cuando `Player_MovementValues.B > 0` (`> 5` o `<= 5`).
    - Port: `port/levels/wood_works/act_2/objects/eggman_bridge_scene.gd:180-182` usa `absi(speed)`, frenando en ambos sentidos.
13. **`cutscebe` / `eggman chase big` — Protección de invulnerabilidad temporal durante la escena**
    - Original: `A2 #304-#319` no modifican `invulnerable_time`.
    - Port: `port/levels/wood_works/act_2/objects/eggman_bridge_scene.gd:147,164` fijan `p.invulnerable_time = C.EGG_BRIDGE_SHIELD_TICKS` (`5`) cada tick durante la escena y lo ponen a `0` al salir.
14. **`cutscebe` / `Active 18` — Reaparición tras el disparador omite el salto de los trozos**
    - Original: el original reinicia el acto al morir (no tiene punto de control que recuerde el puente roto).
    - Port: `port/levels/wood_works/act_2/objects/eggman_bridge_scene.gd:104-109,289-294` marcan `done = true`, `broken = true` con `ticks == 0` y ocultan directamente los `Active 18`.
15. **`Active 64` (Eggman A2) y `Active 98` (Fang A2) — Daño y rebotes con Tails y Knuckles**
    - Original: `A2 #2388-#2396` y `A2 #232-#242` no tienen reglas específicas para las hélices de Tails ni el planeo de Knuckles (solo distinguen Super mediante `Player_Others.A == 1`).
    - Port: `eggman_conveyor.gd:500-502` y `fang_turret.gd:268-274` delegan en `BossCombat`, que habilita ataques de Tails/Knuckles comunes del motor.

---

## Decisiones de Zuy y contenido muerto (NO cuentan como `DISTINTO`)

Documentados en `docs/eventos/wood-works-objetos.md` y `docs/eventos/wood-works-jefes.md`:
- **`Rushing water`, `Rushing water 2`, `WaterSlideRightEnd`, `WaterslideLeftEnd`:** decisión de Zuy (2026-12-27) en `water_slide.gd:5-8` (estilo *Oil Ocean* / *Sandopolis*: 8 px/tick solo en el suelo, sin rodar ni lanzar al final).
- **`Active 102` con Sonic y Tails:** corrección documentada en `wood-works-jefes.md` §9 defecto 2 (`eggman_conveyor.gd:8-9`, `fang_turret.gd:17`).
- **`sawfly`:** correcciones documentadas en `wood-works-jefes.md` §1 (`sawfly.gd:5-8`): no despierta a los `flybot` (A2 `#1808`) y cada `sawfly` tiene su propia `tinysaw`.
- **`flybot`:** plantilla fuera de mapa `id 25` y duplicado de sacudida `A2 #1994` descartados (`flybot.gd:5-6`).
- **`FishSpawn` / `Active object 28`:** corrección documentada en `wood-works-jefes.md` §5A (`jumping_fish.gd:5-8`): hélices de Tails matan al pez y apagan su generador también en Acto 2.
- **`worm`:** residuo `Active object 5` siempre oculto por `A2 #1861` (`worm.gd:6`).
- **`Active 90` en A2:** conserva `Active 64.O > 0` (`A2 #2073`), señalado en `wood-works-jefes.md` §9 defecto 3 (`bobbing_pieces.gd:103`).
- **`door`:** `door 2` está fuera del mapa (`y = -108`).
- **`Active 64` (Eggman A2) música:** `A2 #2322` no exige `L == 1` para iniciar `boss`, coincidiendo con el port.
- **Contenido muerto / plantillas fuera del mapa en `x >= 9000`:** `bossdisk`, `Fire Ball`, `Active 65`, `Boss Cannon L`, `Boss Cannon R`, `switch 2`, `Active 93`, `Active 94`, `Active 88`, `Active 89`, `Active object 13`, `Active 96`, `Active 97`, `Active 28`, `Active 31`, `Active 33`, `Boss_MechaSonic`, `Mantis Badnik`, `spinwheelrleft 2`, `waterlower`.

---

## Comparación detallada por objeto (`x >= 9000` en `act2.json`)

### 1. Eggman Acto 2 (`Active 64`, `Active object 6`, `ConveyerRight 2`, `Activate boss camera min 2`, `Active 102`)
Archivo: `port/levels/wood_works/act_2/boss/eggman_conveyor.gd` y `port/engine/physics_constants.gd:3468-3565`.

| Aspecto | Original (`ev14.txt`) | Port (archivo:línea) | Resultado |
|---|---|---|---|
| 1. Posición y tamaño | `Active 64` 67×60; `ConveyerRight 2` 384×32; `Active object 6` 58×32; `min 2` 85×15 en `(±7, 38)` (`#2327-#2328`); daño superior exige `Active 64` + `min 2` (`#2388`) | `eggman_conveyor.gd:483-490`, `:540-547`; `physics_constants.gd:3480-3482`, `:3512`, `:3522`, `:3547-3549`. No exige `Active 64` en daño superior (**CORREGIDO (A573)**) | **CORREGIDO (A573)** |
| 2. Movimiento | Entrada `D < 190` (`+1 px/tick`); ciclo `S`: caída `T += 0.3` hasta `3`, agua `1920→1876→1700→1876`, cinta `±0.2` hasta `±2`, freno sin contacto solo con `S` y `float.A` en rango (`#2344-#2345`), wrap `±80 → ∓120` (`#2376-#2377`), burbujas `>10` activan succión `±1 px/tick` (`#2353-#2364`), retorno `S > 2430` | `eggman_conveyor.gd:287-463`. Wrap, freno sin contacto y ángulo de `bossbubble` **CORREGIDOS (A573)**. Sigue difiriendo en el arrastre limitado por `wall_room` y en el golpe desde abajo de Tails volando y Knuckles planeando (`strike_from_below`; Sonic no) | **DISTINTO** (`#2363-#2364`, `#2392-#2396`) |
| 3. Animación | `Active 64` anim `1` si `N > 0`, `0` si `N == 0` (`#2400-#2401`); cinta velocidad `int(C * 10)` y parada al morir (`#2346-#2347`, `#2403`); polvo `Effects_Dust01` en `S < 1000` / `S > 1000` (`#2378-#2379`) | `eggman_conveyor.gd:165-170`, `:353-358`, `:560-564`. Polvo omite `900..1000` y va solo en horizontal; `Active object 6` visible antes de `descent >= 190` | **CORREGIDO (A573)** |
| 4. Sonido | `boss` vol `70` sin exigir `L == 1` (`#2322`), `Impact1` (`#2340`), `2c` (`#2391-#2396`, `#2404`), `39lo` (`#2407`, `#354`) | `eggman_conveyor.gd:257-260`, `:317`, `:480`, `:575`, `:587`, `:636` | **IGUAL** |
| 5. Orden de dibujo | `Active 64` y `Active object 6` delante; cinta detrás; `bossbubble`, `dust`, `debris` y `escape` vía espejos | `eggman_conveyor.gd:165-190` (`front: visible` / `shown`) | **IGUAL** |
| 6. Reaparición / descarga | Reinicia acto al morir | `eggman_conveyor.gd:214-243` (`reset_fight`, `on_player_respawn`, `_release_water`) | **IGUAL** (adaptado al sistema de checkpoint del port) |
| 7. Tails y Knuckles | Sin reglas propias (solo `Player_Others.A == 1` Super) | `eggman_conveyor.gd:500-502` usa `BossCombat` | **DISTINTO** (`#2391-#2396` vs `:500-502`) |

### 2. Fang Acto 2 (`Active 98`, `Active 99`, `Active 61`, `Active 100/101/103`, `Active object 30/32/33/34/35`, `fangstart`, `fangboss`, `fangboss 2`, `fangescape`)
Archivo: `port/levels/wood_works/act_2/boss/fang_turret.gd` y `port/engine/physics_constants.gd:3972-4030`.

| Aspecto | Original (`ev14.txt`) | Port (archivo:línea) | Resultado |
|---|---|---|---|
| 1. Posición y tamaño | `Active 98` 60×91, `Active 61` 23×72, rayos `30/32/33/34/35` con offsets `(1,19)`, `(-25,3)`, `(28,3)` (`#220`); solo con Knuckles (`#197`) | `fang_turret.gd:65-67`, `:230-250`; `physics_constants.gd:3982-4006` | **IGUAL** |
| 2. Movimiento | Entrada `fangstart`/`fangboss` con `+0.08` (`#200-#206`); `Active 99` sigue `±1 px/tick` (banda `±16`) en `0 < B < 120+C`; acelera `D` de `4` a `15` °/tick (`+0.5`) en `180+C..250+C`; frena desde `250+C`; reinicia en `370+C` (`#219-#226`); restos `bossmash` y rotura en `fangboss 2` (`#258`, `#352-#355`) | `fang_turret.gd:167-227`, `:330-377`; `physics_constants.gd:3986-4029` | **IGUAL** |
| 3. Animación | `Active 98` y `99` anim `1` si `I > 0`, `0` si `I == 0` (`#244-#245`); rayos ocultos salvo `D == 15` (`#227`, `#229`) | `fang_turret.gd:278-283`, `:225-228`, `:412` | **IGUAL** |
| 4. Sonido | Baja música de acto, `Fang Boss 1` vol `64` (`#262-#264`), `20lightning` al encender rayos (`#228`), `2c` (`#239-#242`, `#252`), `39lo` (`#257`, `#352-#353`) | `fang_turret.gd:181-190`, `:226`, `:298-307`, `:372` | **IGUAL** |
| 5. Orden de dibujo | Satélites `100/101/103` alternan detrás/delante según arcos de `E` (`#230-#231`, `#246-#251`); rayos y `fangescape` | `fang_turret.gd:389-415` (`_orbiter_parts(true)` detrás, cuerpo/core/spike, `_orbiter_parts(false)` delante) | **IGUAL** |
| 6. Reaparición / descarga | Reinicia acto al morir | `fang_turret.gd:142-144` (`reset_fight`) y `:137-138` (`_near_view`) | **IGUAL** |
| 7. Tails y Knuckles | Solo existe con Knuckles (`#197`); daño de rayos anulado con escudo eléctrico (`#232-#236`) | `fang_turret.gd:65`, `:268-271` | **IGUAL** (ataques de `BossCombat` compartidos con `FangBoss`) |

### 3. Escena del puente roto (`cutscebe`, `eggman chase big`, `Active 8`, `Active 18`)
Archivo: `port/levels/wood_works/act_2/objects/eggman_bridge_scene.gd` y `port/engine/physics_constants.gd:4035-4071`.

| Aspecto | Original (`ev14.txt`) | Port (archivo:línea) | Resultado |
|---|---|---|---|
| 1. Posición y tamaño | `cutscebe` 32×450; 6 `Active 18` de 57×23; nave en `player.x + 120` en `A == 1` (`#308`) | `eggman_bridge_scene.gd:127`, `:152-153`, `:235-248`; `physics_constants.gd:4042`, `:4068-4069` | **IGUAL** |
| 2. Movimiento | Freno `0.5`/`1` si `B > 0` (`#305-#306`); nave `-4` en `61..105`, gravedad `+0.2` si `< 0`, `1` en `171..179`, `0` en `206`; jugador `vx = 4` en `206..239`; trozos saltan en `201` con `-(Random(6)+2)` y gravedad `+0.3`; fin en `A > 240` (`#309-#321`) | `eggman_bridge_scene.gd:149-227`. Frena con `absi(speed)` (también hacia la izquierda) y añade `invulnerable_time = 5` | **DISTINTO** (`#305-#306` vs `:180-182`; escudo en `:147`) |
| 3. Animación | `Active 8` oculto y nave visible al empezar (`#307`); pose `Y = 9` en `206..239` (`#319`); ángulo aleatorio `Random(10) - 5` en trozos (`#320`) | `eggman_bridge_scene.gd:195`, `:210-211`, `:279-294` | **IGUAL** |
| 4. Sonido | `39lo` al romper (`#320`), `Something is falling` en `206` (`#316`) | `eggman_bridge_scene.gd:157-158`, `:212` | **IGUAL** |
| 5. Orden de dibujo | Nave pasa al frente en `A > 130` (`#312`) | `eggman_bridge_scene.gd:286` (`front: ticks > 130`) | **IGUAL** |
| 6. Reaparición / descarga | Sin checkpoint de escena rota | `eggman_bridge_scene.gd:104-109`, `:289-294` (si reaparece pasado el disparador, puente roto sin salto) | **DISTINTO** (comportamiento de checkpoint) |
| 7. Tails y Knuckles | Sin diferencias | Sin diferencias | **IGUAL** |

### 4. Ascensor y disparador de agua (`liftchamber`, `waterrise`)
Archivo: `port/levels/wood_works/act_2/objects/lift_chamber.gd`, `port/levels/wood_works/common/objects/water_triggers.gd`, `port/engine/physics_constants.gd:3273-3284`.

| Aspecto | Original (`ev14.txt`) | Port (archivo:línea) | Resultado |
|---|---|---|---|
| 1. Posición y tamaño | `liftchamber` 117×23 sólida (`q[14]`); aplastamiento si `BottomBig` toca `liftchamber` y `TopBig` toca terreno (`#189`) | `lift_chamber.gd:34-38`, `:64-73`, `:132-138` (`ESTIMADO`: 3 puntos arriba en vez de `TopBig`) | **IGUAL** |
| 2. Movimiento | Sube `1 px/tick` con el agua hasta `739` si `x < 10800` (`#7`); `waterrise.A` desplaza cámara hasta `-60 px` (`#6`, `#8`, `#291`, `#2119`) | `lift_chamber.gd:122-128`; **no aplica desplazamiento de cámara** | **CORREGIDO (A573)** |
| 3. Animación / partículas | Polvo `Effects_Dust01` en `Q98` sobre el agua con `direction(4064)` (`#190`) | `lift_chamber.gd:86`, `:103-114` usa `+sin(angle)` (`+Y` abajo en Godot) hacia el agua y se borra al pasar `water.level_y` | **CORREGIDO (A573)** |
| 4. Sonido | Ninguno | Ninguno | **IGUAL** |
| 5. Orden de dibujo | Capa 1 | `DUST_LAYER := 1` (`:16`) | **IGUAL** |
| 6. Reaparición / descarga | Reinicia acto y agua | `lift_chamber.gd:55-58` y `water_triggers.gd:36-47` restauran agua inicial | **IGUAL** |
| 7. Tails y Knuckles | Sin diferencias | Sin diferencias | **IGUAL** |

### 5. Cintas (`ConveyerRight`, `ConveyerLeft 2`, `Conveyerrightsmall`, `ConveyerRight 3`)
Archivo: `port/levels/wood_works/common/objects/conveyor.gd`, `port/engine/physics_constants.gd:3190-3197`.

| Aspecto | Original (`ev14.txt`) | Port (archivo:línea) | Resultado |
|---|---|---|---|
| 1. Posición y tamaño | 128×32, 196×32 (`±2 px/tick`), `ConveyerRight 3` 539×12 (`q[15]`, sin empuje) | `conveyor.gd:26-36`, `:104-112`; `physics_constants.gd:3190-3197` | **IGUAL** |
| 2. Movimiento | Empuje `±2 px/tick` comprobando sensor del lado de avance (`#1603-#1606`) | `conveyor.gd:116-119` | **IGUAL** |
| 3. Animación | Ciclo visual `B` (`#1602`, velocidad inicial `SIN CONFIRMAR` en guía) | No leída en `conveyor.gd` | **SIN CONFIRMAR** |
| 4. Sonido | Ninguno | Ninguno | **IGUAL** |
| 5. Orden de dibujo | Capa 1 | `conveyor.gd:95-99` | **IGUAL** |
| 6. Reaparición / descarga | Fijas | `conveyor.gd:79-86` (`span_out_of_range`) | **IGUAL** |
| 7. Tails y Knuckles | Sin diferencias | Sin diferencias | **IGUAL** |

### 6. Sierras y cuchillas (`razorleft`, `razorright`, `Active 106`, `Active 108`)
Archivo: `port/levels/wood_works/common/objects/blades.gd`, `port/engine/physics_constants.gd:3640-3655`.

| Aspecto | Original (`ev14.txt`) | Port (archivo:línea) | Resultado |
|---|---|---|---|
| 1. Posición y tamaño | `razorleft/right` 32×64; `Active 106/108` 64×64 (`#185-#188`) | `blades.gd:93-95`; `physics_constants.gd:3648-3655` | **IGUAL** |
| 2. Movimiento | `B = (B + 1) mod 360`; `±cos(B) * 64` vertical (`razorleft/right`) u horizontal (`Active 106/108`) (`#180-#181`) | `blades.gd:98-115` | **IGUAL** |
| 3. Animación | Sin eventos de cambio de animación | Sin cambios | **IGUAL** |
| 4. Sonido | Ninguno | Ninguno | **IGUAL** |
| 5. Orden de dibujo | Capa 1; barras detrás | `blades.gd:57-61` | **IGUAL** |
| 6. Reaparición / descarga | Fase corre siempre | `blades.gd:74-83` (no reinicia ángulo al alejarse) | **IGUAL** |
| 7. Tails y Knuckles | Sin diferencias | Sin diferencias | **IGUAL** |

### 7. Piezas oscilantes (`Active 14`, `Active 90`, `Active 91`)
Archivo: `port/levels/wood_works/common/objects/bobbing_pieces.gd`, `port/engine/physics_constants.gd:3819-3837`.

| Aspecto | Original (`ev14.txt`) | Port (archivo:línea) | Resultado |
|---|---|---|---|
| 1. Posición y tamaño | `Active 14` 49×96 sólida; `Active 90` 64×64 daña si `Active 64.O > 0` (`#2073`); `Active 91` decorativa | `bobbing_pieces.gd:41-44`, `:102-104`; `physics_constants.gd:3828-3836` | **IGUAL** |
| 2. Movimiento | `B = (B + 1) mod 360`; `Active 14` `y0 + cos(B) * 30`, `Active 90/91` `y0 - cos(B) * 50` (`#1779`, `#1784`) | `bobbing_pieces.gd:95-100` | **IGUAL** |
| 3. Animación | Ninguna | Ninguna | **IGUAL** |
| 4. Sonido | Ninguno | Ninguno | **IGUAL** |
| 5. Orden de dibujo | Capa 1 | `bobbing_pieces.gd:136-143` | **IGUAL** |
| 6. Reaparición / descarga | Fase corre siempre | `bobbing_pieces.gd:73-75` | **IGUAL** |
| 7. Tails y Knuckles | Sin diferencias | Sin diferencias | **IGUAL** |

### 8. Puertas (`door`), plataformas inclinables (`specialplatform`) y agarres móviles (`Start Hang Down 50 Cos`, `100 Sin`)
Archivos: `port/levels/wood_works/common/objects/door.gd`, `port/levels/wood_works/act_2/objects/tilting_platform.gd`, `port/levels/wood_works/common/objects/moving_hang_grip.gd`.

| Objeto | Aspectos comprobados (`ev14.txt` vs port) | Resultado |
|---|---|---|
| `door` | 49×96 sólida; sube 100 px al inicio (`#1779`), cierra 5 px/tick × 20 ticks al cruzar `x < px - 50` (`#1782-#1783`). Port: `door.gd:56-97` | **IGUAL** (3. anim / 4. sonido / 7. Tails/Knuckles sin diferencias) |
| `specialplatform` | 82×23 (`q[15]`); impulsos `±3`/`±5`, peso `±0.05`/`±0.1`, tope `±90°`, retorno `±0.1` (`#68-#89`). Port: `tilting_platform.gd:65-146`; `physics_constants.gd:3797-3817`. Signo visual `code=88` marcado como `ESTIMADO` | **SIN CONFIRMAR** (signo exacto de rotación `code=88` en Fusion) |
| `Start Hang Down 50 Cos / 100 Sin` | `Active 4` `±cos(B) * 55` / `±cos(B) * 110`, periodo 360 (`#2260-#2268`). Port: `moving_hang_grip.gd:44-86`; `physics_constants.gd:1791-1800` | **IGUAL** |

### 9. Badniks en `x >= 9000` (`sawfly`, `flybot`, `worm` + `wheelbotR 2/3`, `monkeypos`, `FishSpawn`)
Archivos: `port/levels/wood_works/common/objects/{sawfly,flybot,worm,monkey,jumping_fish,zone_badnik}.gd`.

| Objeto | Comparación resumida (`ev14.txt` vs port) | Resultado |
|---|---|---|
| `sawfly` (`id 401`) | Movimiento, vaivén `cos * 3`, picado `+0.5`, `tinysaw` mortal en `(0, +12)` (`#1805-#1822`). Correcciones documentadas (no arranca `flybot`, sierra propia) | **IGUAL** (salvo correcciones documentadas) |
| `flybot` (`id 690, 746`) | Despierta `±170/±130`, duerme `±180/±150`, speed `1→13` (agua tope `6`), reapuntado `40+Random(30)`, capa 2/3 (`#1944-#1965`). Velocidad exacta `n/8` y `code=6` marcados `SIN CONFIRMAR` en guía | **SIN CONFIRMAR** (velocidad integrada de Fusion) |
| `worm` + `wheelbotR 2/3` (`id 459, 460, 463`) | Avance `±0.75` en `frame > 10`, topes, ataque de chispas `wormglownew` en 2 pasadas, sin ajuste `+2` bajo el agua (`#1825-#1854`). `Active object 5` omitido (siempre oculto) | **IGUAL** |
| `monkeypos` (`id 468, 650`) | Péndulo `±80°`, fase `+2` aire / `+1` agua, estiramiento `1.0→1.7`, 6 restos `bossexplod 3` (`#1863-#1883`) | **IGUAL** |
| `FishSpawn` (`id 757`) | Genera `Active object 28` cada 201 ticks en `A == 100`, `vy = -9`, `+0.2`, giro `-15°` hasta `-540°` (`#2572-#2587`). Corrección documentada de hélices de Tails en A2 | **IGUAL** (salvo corrección documentada) |

### 10. Objetos comunes del motor, escenario y cápsula final
Comprobación de presencia en `act2.json` (`x >= 9000`). No se reaudita aquí el motor común salvo su asignación en `act2.json`:
- **Corrientes / toboganes** (`Rushing water`, `Rushing water 2`, `WaterSlideRightEnd`, `WaterslideLeftEnd`): decisión de Zuy (2026-12-27), ver sección anterior.
- **Cápsula final** (`Active 43`, `Active 44`, `Active 45`, `Active 46`, `Active 47`, `Active object 18`): gestionada por `ActEnd` (`wood_works_scene.gd:26-29`).
- **Comunes del motor:** `Object_Ring` (93), `Monitor_10Rings 2` (1), `Monitor_1up 2` (2), `Monitor_LightingShield 2` (1), `RedSpring_Left` (1), `YellowSpring_Up` (1), `Hazard_Spikes_Up 3` (3), `Lamp Post` (3), `LayerChange_Switch` (2), `LayerChange_To0` (10), `LayerChange_To1` (3).
- **Escenario / debug:** `Splashback` (5), `Waterfall` (18), `Waterfall 3` (22), `ZoneSkipDebug` (1, oculto siempre por `A2 #10`).

---

## Cobertura de tipos en `act2.json` (`x >= 9000`)

Verificado contra `port/assets/wood_works/layout/act2.json` (mapa `15000 × 2500`, `333` instancias con `x >= 9000`):
- **Dentro del frame (77 tipos):** `Activate boss camera`, `Activate boss camera min`, `Activate boss camera min 2`, `Active 102`, `Active 106`, `Active 108`, `Active 14`, `Active 18`, `Active 43`, `Active 44`, `Active 45`, `Active 46`, `Active 47`, `Active 61`, `Active 64`, `Active 65`, `Active 8`, `Active 90`, `Active 91`, `Active 98`, `Active 99`, `Active object 18`, `Active object 30`, `Active object 32`, `Active object 33`, `Active object 34`, `Active object 35`, `Active object 6`, `Boss Cannon L`, `Boss Cannon R`, `ConveyerLeft 2`, `ConveyerRight`, `ConveyerRight 2`, `ConveyerRight 3`, `Conveyerrightsmall`, `Fire Ball`, `FishSpawn`, `Hazard_Spikes_Up 3`, `Lamp Post`, `LayerChange_Switch`, `LayerChange_To0`, `LayerChange_To1`, `Monitor_10Rings 2`, `Monitor_1up 2`, `Monitor_LightingShield 2`, `Object_Ring`, `RedSpring_Left`, `Rushing water`, `Rushing water 2`, `Splashback`, `Start Hang Down 100 Sin`, `Start Hang Down 50 Cos`, `WaterSlideRightEnd`, `Waterfall`, `Waterfall 3`, `WaterslideLeftEnd`, `YellowSpring_Up`, `ZoneSkipDebug`, `bossdisk`, `cutscebe`, `door`, `eggman chase big`, `fangboss`, `fangboss 2`, `fangstart`, `flybot`, `liftchamber`, `monkeypos`, `razorleft`, `razorright`, `sawfly`, `specialplatform`, `switch 2`, `waterrise`, `wheelbotR 2`, `wheelbotR 3`, `worm`.
- **Solo fuera del frame (19 tipos, plantillas/restos):** `Active 100`, `Active 101`, `Active 103`, `Active 28`, `Active 31`, `Active 33`, `Active 88`, `Active 89`, `Active 93`, `Active 94`, `Active 96`, `Active 97`, `Active object 13`, `Boss_MechaSonic`, `Mantis Badnik`, `door 2`, `fangescape`, `spinwheelrleft 2`, `waterlower`.
