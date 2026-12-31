# Wood Works: revisión objeto por objeto contra el original (T531 / A538)

Fuentes: `docs/eventos/wood-works.md`, `wood-works-objetos.md`, `wood-works-jefes.md`, `port/assets/wood_works/animations.json` y `port/assets/wood_works/layout/act1.json` / `act2.json`. Conteos del port medidos montando `wood_works_1.tscn` (Sonic) y `wood_works_2.tscn` (Sonic y Knuckles) con `port/.scratch/ww_audit.gd`.

Nota de audio: `Arrow Launch`, `Arrow Land`, `Launched`, `20lightning` y `Something is falling` ya existen en `port/assets/audio/audio.json` (el aviso antiguo de `wood-works.md` está superado).

## 1. Tabla por archivo (24 archivos)

| Archivo / objeto | Layout (A1 / A2 dentro + fuera) → Port (A1 / A2) | Animación y velocidad (orig. / port) | Capa u orden de dibujo | Movimiento | Sonido | Qué hiere y cuándo | Muerte y recarga | Estado |
|---|---|---|---|---|---|---|---|---|
| `common/objects/angle_ground.gd` (`anglethroughground`, `Active 69`) | A1: 5+0 / 1+0 → **6**. A2: 4+0 / 2+0 → **6**. | `anglethroughground` h1836: a0 1f vel 50 rep 1; `Active 69` A1 h1830 / A2 h2225: a0 1f vel 50 rep 1 / igual (estático). | A1: L1/L3; A2: L1/L4 (`anglethroughground` duplicado). `Active 69` A2 en L4. | Fijo. Bandera 0 (atravesable) con `N == 90` o en `Active 69` A1 con `N != 0`. | Ninguno | No daña. | Indestructible; `reset_spawn()` limpia `_through`. | **dudoso** (A2 tiene 2 `Active 69` h2225 distintos de A1 h1830; guía §3 dice «no existe en A2», el port los reclama y desactiva por acto como comprueba `test_a443`). |
| `common/objects/arrow_launcher.gd` (`arrowrightspawn`, `arrowrightspawn 2`, `arrowrightmask`, `arrowleftmask`, `arrowright`, `arrowleft`) | A1: 3+0 / 2+1 (máscaras 3+0 / 2+1) → **5**. A2: 2+0 / 2+0 → **4**. | Todos: a0 1f vel 50 rep 1 / igual (estático). | L1; flechas antes de emisor y máscara con `front=true` (`code=58`). | Emisor fijo, `A=60`, +1 en ±230×±160, dispara en `A>160`. Flecha: asoma 11 px, pausa 41 t, vuela 4 px/t aire / 2 agua, cae tras 61 t (+0,2 hasta 6). | `Arrow Launch`, `Arrow Land` / igual (presentes en `audio.json`). | Flecha daña si `wait>40`, no clavada y no solapa máscara. Clavada es `Q15` (top_solid). | Se borra fuera de vista (`-50` arriba, `+10` abajo tras caer); `reset_spawn()` limpia flechas y `counter=60`. | **igual** |
| `common/objects/blades.gd` (`movingup`, `movingdown`, `movingsawup`, `movingsawdown`, `razor1`, `razor 2`, `razorleft`, `razorright`, `Active 106`, `Active 108`) | A1: 10+0/14+0/4+0/5+0/5+0/4+0 → **42**. A2: 5+0/10+0/2+0/3+0/7+0/1+0/4+0/3+0/1+0/1+0 → **37**. | Barras: a0 1f vel 50 rep 1. Sierras (`movingsaw*`, `razor*`, `Active 106`, `Active 108`): a0 11f vel 100 rep 0 (d0; `razorleft`/`razorright` d24) / igual (fallback de dirección). | L1; `bars + saws` (barras detrás, sierras delante; `code=58`/`57`). | `razor1`/`2`: ±sin(A)×10, +2°/t. `moving*`: ±cos(B)×32, +1°/t. `razorleft`/`right`: ±cos(B)×64, +1°/t. `Active 106`/`108` (A2 Q94/Q95): `x = x0 ± cos(B)×64`, +1°/t. Corre aunque `loaded=false`. | Ninguno | Sierras dañan salvo Super (`movingsawup` en ambos actos; A2 omitía su evento; `Active 106`/`108` en A2 #187-#188). Barras no dañan. | Indestructible; `reset_spawn()` pone `angle_deg=0`. | **corregido (A541)** (`Active 106` y `Active 108` añadidas a `blades.gd`, probadas en `test_a541_wood_works_revision.gd`). |
| `common/objects/bobbing_pieces.gd` (`Active 14`, `Active 60`, `Active 86`, `Active 88`, `Active 89`, `Active 90`, `Active 91`) | A1: 5+0/3+0/4+1/2+1/2+1 → **17** (`KEEP_OUTSIDE_MAP` conserva el tramo alto de `Active 86` en y=-226). A2: 2+0/0+1/0+0/0+1/0+1/4+1/2+1 → **8**. | `Active 14`/`60`/`86`/`89`/`91`: a0 1f vel 50 rep 1. `Active 88` A1 h1769 y `Active 90` A2 h2024: a0 11f vel 80 rep 0 / igual. | L1; `Active 86` oculto hasta tocar `waterrise` A1. | `Active 14`/`60`: ±cos(B)×30, +1°/t (sólidas). `Active 88`–`91`: ±cos(B)×50, +1°/t. `Active 86`: muro fijo unido en una sola caja. | Ninguno | `Active 88`/`90` dañan si el jefe final vive (condición heredada en A2, defecto 3 de guía §9). | Indestructible; `reset_spawn()` pone `phase=0`, `shown=false`. | **igual** |
| `common/objects/conveyor.gd` (`ConveyerRight`, `ConveyerLeft`, `ConveyerLeft 2`, `Conveyerrightsmall`, `ConveyerRight 3`) | A1: 17+1/7+0 → **24**. A2: 11+1/10+0/1+0/1+0/1+0 → **24** (`ConveyerRight 2` lo lleva `eggman_conveyor.gd`). | `ConveyerRight`/`Left`: a0 4f vel 40 rep 0. `ConveyerLeft 2`/`Conveyerrightsmall`: a0 3f vel 16 rep 0. `ConveyerRight 3`: a0 1f vel 16 rep 0 / igual. | L1. | Fijas; filas contiguas se unen en un solo sólido. Empujan ±2 px/t respetando `wall_room` del lado de avance (regla A2). `ConveyerRight 3` es `Q15` sin empuje. | Ninguno | No dañan. | Indestructible; `reset_spawn()` estándar. | **igual** |
| `common/objects/door.gd` (`door`, `door 2`) | A1: 10+0 → **10**. A2: 3+4 / `door 2`: 0+1 → **3** (`door 2` fuera del mapa, y=-108). | `door` h1750 / `door 2` h2232: a0 1f vel 50 rep 1 / igual. | L1. | `door` arranca subida 100 px; si `x < player.x - 50`, baja 5 px/t × 20 t. `door 2` muerta (no se conecta). | Ninguno | No dañan (sólidas `Q14`). | Indestructible; `reset_spawn()` vuelve a `spawn_y - 100`. | **igual** |
| `common/objects/flybot.gd` (`flybot`) | A1: 7+0 → **7**. A2: 8+1 → **8** (id 25 en y=-264 ignorado). | A1 h1832 / A2 h2220: a0 d0/d16 3f vel 80 rep 0 / igual. | Defecto capa 3 (índice 2); en ±32×±32 del jugador pasa a capa 2 (índice 1) / igual. | Duerme fuera ±180×±150; arranca en ±170×±130 (`speed=1`→13 cada 2 t, tope 6 bajo agua); reapunta cada `40+Random(30)` t. Velocidad `speed/8` ESTIMADA. | `Sound_Destroy` al morir | Daña sin ataque. Muere por ataque, invenc., Super, planeo Knuckles y hélices Tails (`vy=3`). | Explosión + cadena + rebote; `reset_spawn()` restaura. Sin duplicado A2 #1994 ni bug A1 #2377. | **igual** |
| `common/objects/jumping_fish.gd` (`FishSpawn`, `Active object 28`) | A1: 4+2 → **4**. A2: 1+2 (757 en y=2413, 764 en y=2510, 89 en y=-31) → antes **3**, ahora **2**. | `FishSpawn` h1982: a0 1f vel 50 rep 1 (oculto). Pez `Active object 28` h1766: a0 1f vel 100 rep 1 / igual. | L1; `FishSpawn` oculto (`shown=false`). | En ±200×±200 cada 201 t (en `A==100`) crea pez: `vy=-9`, `g=+0,2`, gira `-15°/t` si `vy>=-2` hasta `-540°`. | `Sound_Destroy` al morir | Daña sin ataque. Muere por ataque, invenc., Super, planeo Knuckles y hélices Tails (en ambos actos) y detiene su generador. | Se borra bajo vista+20; `reset_spawn()` revive `spawner_alive`. | **corregido** (A2 incluía la plantilla `id 89` en y=-31 por `KEEP_OUTSIDE_MAP[2] = ["FishSpawn"]`; ahora `claim()` omite `y < 0`). |
| `common/objects/monkey.gd` (`monkeypos`, `monkeytits`, `armleft 1–3`, `armright 1–3`, `bossexplod 3`) | A1: 9+0 → **9**. A2: 6+0 → **6**. | Todos: a0 1f vel 50 rep 1 (`monkeytits` y brazos d0/d16) / igual. | L1; brazos detrás, `monkeytits` delante (`code=57`). | Péndulo `θ=cos(A)×80°`, `+2°/t` aire / `+1°/t` agua; estira `B` `1.0→1.7` tras 80 t en ±90×±180. Propio por instancia. | `Sound_Destroy` al morir | Solo `monkeytits` colisiona; daña sin ataque. Muere por ataque, invenc., Super, Knuckles y hélices Tails. | Explosión + 6 restos `bossexplod 3` + cadena + rebote; `reset_spawn()` restaura. | **igual** |
| `common/objects/one_way_ground.gd` (base común) | — (sin objetos propios) | — | — | Clona `LevelCollisionMap` una vez por nivel y gestiona `_through` por jugador y `_cells` en el mapa. | — | — | `reset_spawn()` limpia `_through`. | **igual** |
| `common/objects/sawfly.gd` (`sawfly`, `tinysaw`) | A1: 4+0 / 1+0 → **4**. A2: 6+0 / 1+0 → **6**. | `sawfly` A1 h1745 / A2 h2107: a0 d0/d16 4f vel 80 rep 0. `tinysaw` h1944: a0 3f vel 100 rep 0 / igual. | L1; `tinysaw` antes que `sawfly` (`code=58`). | `y=B+cos(E)×3+G`, `E+3°/t`; persigue en ±230×±130 (±0,05 hasta ±1,5); pica `G+0,5` en `y<py-32` y `|dx|<48`. Sierra propia por `sawfly`. | `Sound_Destroy` al morir | `tinysaw` daña aunque el jugador ataque (salvo invenc./Super). `sawfly` daña sin ataque; sin hélices Tails. | Explosión + cadena + rebote; sierra muere con ella. No arranca `flybot` (A1 #1631). | **igual** |
| `common/objects/spin_wheel.gd` (`spinwheelleft`, `spinwheelright`, `spinwheelright 2`, `spinwheelrleft 2`) | A1: 1+0/11+0 → **12**. A2: 0+1/4+0/4+0/0+1 → **8**. | Todas: a0 6f vel 80 rep 0 / igual. | L1. | No sólidas. `spinwheelleft`/`right`: 7 vectores según sensores, `B=20` t. Aceleradores `*2`: `gsp` mínimo 10, +4 si `>8` (1 vez). | `Launched` / igual (presente en `audio.json`; A2 usa `B` en vez del defecto `A`). | No dañan. | Indestructibles; `reset_spawn()` limpia `_cooldown` y `_boosted`. | **igual** |
| `common/objects/swimming_fish.gd` (`Active object 29`, `Bubble Small`) | A1: 5+0 → **5**. A2: 0+1 → **0** (fuera en y=-102). | `Active object 29` h1781: a0 d0/d16 1f vel 100 rep 1. `Bubble Small` h1146: a0 1f vel 33 rep 0 / igual. | L1. | Patrulla `y=max(B+sin(C)×3, agua)`, `x=A+cos(D)×E`; alerta en ±60×±80 sube `E→100`, `F→5°/t`, sigue Y ±1/t. Burbujas con tope 100 y rango A1. | `Sound_Destroy` al morir | Daña sin ataque. Muere por ataque, invenc., Super, Knuckles y hélices Tails. | Burbujas siguen subiendo al morir; `reset_spawn()` restaura. | **igual** |
| `common/objects/updraft.gd` (`Active 55`) | A1: 9+0 → **9**. A2: 3+1 → **3** (id 586 en x=-134 ignorado). | h1817: a0 1f vel 50 rep 1 / oculto (`visible_parts()` vacío). | L1 (orig. sin evento `code=26` de ocultar en A1/A2; solo se usa en A1 #87 y A2 #92). | Fijo. Al solapar `Player_CharacterSensor`, suelta del suelo, pone `vy=-5` y `float_spin=true`. | Ninguno | No daña. | Indestructible. | **SIN CONFIRMAR** (A541: ningún evento en `ev13.txt`/`ev14.txt` oculta `Active 55` al empezar; se mantiene oculto como en el port y sin confirmar). |
| `common/objects/water_slide.gd` (`Rushing water`, `Rushing water 2`, `WaterSlideRightEnd`, `WaterslideLeftEnd`) | A1: 9+0/4+0/4+0/2+0 → **19**. A2: 18+1/9+1/8+1/4+1 → **39**. | `Rushing water*`: a0 4f vel 30 rep 0. Salidas: a0 1f vel 50 rep 1 (ocultas) / igual. | L1; salidas ocultas (`A1 #2083`, `A2 #2264`). | Decisión Zuy (2026-12-27): solo en suelo, empuja `gsp` hacia 8 px/t (+108 subpx/t), bloquea abajo/rodar, no lanza en salidas. | Ninguno | No dañan. | Indestructibles; `reset_spawn()` libera `SlideInput`. | **dudoso** (intencional por decisión de Zuy; difiere de §7 de la guía, no tocar). |
| `common/objects/water_triggers.gd` (`waterrise`) | A1: 1+0 → **1**. A2: 1+0 → **1** (`waterlower` en `water.json`). | h1760: a0 1f vel 50 rep 1 / oculto (`visible_parts()` vacío). | L1 (marcador invisible). | En A1 (frame 13), tocarlo lleva agua a `1200` a 1 px/t. Al reaparecer restaura nivel inicial. | Ninguno | No daña. | `reset_spawn()` pone `touched=false` y restaura agua. | **igual** |
| `common/objects/worm.gd` (`worm`, `wheelbotR 2`, `wheelbotR 3`, `wormglownew`) | A1: 7+0 (7 pares topes) → **7**. A2: 6+0 (6 pares topes) → **6**. | `worm` A1 h1768 / A2 h2089: a0 d0/d16 18f vel 37 rep 0; a1 d0/d16 1f vel 50 rep 0. `wormglownew` h1963: a4 9f vel 50 rep 1 / igual. | L1; topes invisibles. | Avanza ±0,75 px/t solo con `frame > 10`; gira en topes. En ±170×±130 `C>160` y `frame>=16`, 2 pasadas de chispas (`every 40 ms` → 2 t) que suben 1 px/t y mueren en `frame>=7`. | `Sound_Destroy` al morir | `worm` daña sin ataque; `wormglownew` daña aunque se ataque. Rebote sin ajuste agua, sin hélices Tails. | Explosión + cadena; chispas siguen subiendo hasta frame 7. Omite `Active object 5`. | **igual** |
| `common/objects/zone_badnik.gd` (base común) | — (base de `sawfly`, `flybot`, `worm`, `monkey`, `jumping_fish`, `swimming_fish`) | — | — | Helpers de `nearest_player`, `player_attacks_body`, `is_tails_propeller_hit`, `standard_bounce_ysp`, `award_kill`, `kill_by`. | `Sound_Destroy` (`BADNIK_DESTROY`) | Centraliza reglas comunes. | `reset_spawn()` limpia `dead=false`, `active=true`. | **igual** |
| `act_1/boss/eggman_drill.gd` (`Active 64`, `Active object 3`, `Active 20`, `bossdisk`, `Active 93–97`, `Active object 12`, `bossexplod1/3/4`) | A1: 1 cuerpo + taladro + pistón + 5 esquirlas + 2 muertos (`Fire Ball`, `Active 65`) → **1 jefe**. | `Active 64` h1989: a0 1f vel 50 / a1 2f vel 40. Taladro h1800: a0 3f vel 40 back 2, a1 1f, a2/a5 2f vel 40. `bossdisk` h1991: a0 11f vel 80. Nave h862: a1 2f vel 59 / igual. | Discos detrás (`z=-2`); pistón < taladro < cuerpo con `front=true`. | Baja 120 px, espera 60 t; ciclo `S`: vaivén + discos cada 201 t (`S<700`), extiende 136 px (`760..960`), retrae y dispara 5 esquirlas (`S>1060`), sube (`1160..1210`), reinicia `S>1240`. 6 golpes, `invuln=40`. | `boss`, `2c`, `39lo`, `Impact1`, `Rumbling`, `Shoot1` / igual. | Dañan esquirlas, discos, cuerpo sin ataque y taladro desde abajo (`top_sensor`). | `P=0..160`: explosiones cada 110/200 ms, `P=80` flash+stop, `P=120` nave+`bossexplod4`, `P=160` libera cápsula. `on_player_respawn` reinicia pelea. | **igual** |
| `act_2/boss/eggman_conveyor.gd` (`Active 64`, `ConveyerRight 2`, `Active object 6`, `bossbubble`, `Active object 12`, `bossmash1–4`) | A2: 1 cuerpo + cinta + flotador + 3 muertos (`bossdisk`, `Fire Ball`, `Active 65`) → **1 jefe**. | `Active 64` h2204: a0 3f vel 50 / a1 2f vel 40. `ConveyerRight 2` h2083: a0 d0/d16 4f vel 36 rep 0. `Active object 6` h2152: a0 1f vel 40. `Active object 12` h862: a1 2f vel 59. | Cinta detrás, cuerpo y flotador `front=true`; polvo `Effects_Dust01` a4. | Baja 190 px; ciclo `S=0..2430`: agua `1920→1876→1700→1876`, cae sobre cinta (empuje ±2 px/t), burbujas (>10 activan remolino y atracción ±1 px/t). 8 golpes, `invuln=40`. | `boss`, `2c`, `39lo`, `Impact1` / igual. | Dañan caja inferior (`top_sensor`), flotador armado (`flag 12`) y cuerpo sin ataque. | `P=0..160`: explosiones, `P=120` restos `bossmash1/2` (se parten en `3/4` sobre `Active 102` con todos los personajes). `on_player_respawn` restaura agua y reinicia. | **corregido (A541)** (`eggman_conveyor.gd` emite `"speed": absi(belt_speed) / 10` y `"anim": 1` en `Active object 12`; `level_objects_view.gd:_put_part()` pasa `part.get("speed", -1)` a `level_sprite_layer.gd`). |
| `act_2/boss/fang_turret.gd` (`Active 98`, `Active 99`, `Active 61`, `Active 100/101/103`, `Active object 30/32/33/34/35`, `fangescape`, `bossmash 6–13`) | A2: 1 jefe (solo Knuckles; Sonic/Tails quita sus piezas y crea **0**). | `Active 98` h2028: a0 d16 1f vel 50 / a1 d0/d16 2f vel 40. `Active 99` h2098: a0 1f / a1 2f vel 40. Rayos 32/33/34: a0 d8 8f vel 48; 30: a0 d0 8f vel 48; 35: a0 d0 4f vel 48 / igual (fallback d8). | Satélites en doble copia (detrás/delante según tramo angular de `E`). | Torreta sigue `px` (±1/t, banda ±16), acelera giro `4→15°/t`, enciende 5 rayos al máximo. 8 golpes, `invuln=40`. | `Fang Boss 1`, `20lightning`, `2c`, `39lo` / igual. | `Active 61` siempre; cuerpo sin ataque; rayos salvo escudo eléctrico. | `J=0..120`: explosiones `crabexplode1` y `Effects_Explosion01`; `J=120` 9 restos `bossmash` + `fangescape` y retorno cámara. | **igual** |
| `act_2/objects/curved_tube.gd` (`tubeupleft`, `tubeupleft 2`, `tubeupleft 3`) | A2: 1+0 / 2+0 / 2+0 → **1** (un único dueño para las 5 piezas). | Todas: a0 1f vel 50 rep 1 (ocultas por A2 #145) / igual. | Invisibles (`layout_ids()` y `visible_parts()` vacíos). | Máscaras de píxeles en copia del mapa. Aire: atravesables; suelo: sólidas; en cuesta o llano con `vx>2` fuerza bola; llano lento: atravesables. | Ninguno | No dañan. | Indestructibles; `reset_spawn()` limpia `_through`. | **igual** |
| `act_2/objects/lift_chamber.gd` (`liftchamber`) | A2: 2+0 → **2**. | h2231: a0 1f vel 50 rep 1 / igual. | L1. | Sube 1 px/t con el agua hasta `739` mientras `px < 10800`; genera polvo `Effects_Dust01` (h462, a4) al solapar `Q98` sobre el agua (A2 #190-#191) solo con `near_view=true`. | Ninguno | Sólida `Q14`; aplasta (`kill`) si la cabeza toca terreno estando encima. | Indestructible; `reset_spawn()` limpia polvo. | **corregido (A541)** (polvo `Effects_Dust01` de A2 #190-#191 añadido y probado en `test_a541_wood_works_revision.gd`). |
| `act_2/objects/tilting_platform.gd` (`specialplatform`) | A2: 18+0 → **18**. | h2178: a0 1f vel 50 rep 1 / igual. | L1. | `Q15` inclinable: `tilt` ±90° (en veinteavos), impulso al caer y peso por `dx`, retorno ±0,1°/t hacia 0°. | Ninguno | No daña. | Indestructible; `reset_spawn()` limpia `tilt`, `spin`, `mode`. | **igual** |

## 2. Objetos del layout visibles o con eventos que el port no crea

Objetos que quedan en `inert_objects` tras `create_objects()` y `create_bosses()` (excluyendo marcadores de inicio `Player_StartingPoint*`, `ZoneSkipDebug` y los comunes ya gestionados por el motor):

### Acto 1
- **Decorado animado de agua (sin eventos):** `Waterfall` (57 dentro), `Waterfall 3` (36), `Splashback` (13), `Splashback 2` (4). Se dibujan como sprites inertes animados (a0 4f vel 30 rep 0).
- **Cambios de agua por posición:** `waterlower` (1 dentro, `id 283 (7358, 608)`). Gestionado por `water.json` en lugar de `water_triggers.gd`.
- **Pendientes / columpios o disparadores sin clase propia (quedan inertes):**
  - Los `Start Hang Down *` ya no quedan inertes: cada uno es un agarre que sube y baja por su barra (A555, `moving_hang_grip.gd`; guía, «Agarres de las barras verticales»).
  - `Active 118` (1, `(9961, 2151)`, `trigger`): ya no queda inerte; reclamado por `act_1/objects/water_trail.gd` (A574, estela `snowtrailright 2` en A1 #45-#48).
  - `Active 111` (1, `(10051, 1445)`, `platform`: **visible** en port; orig. sin `code=26`, solo alterna bandera 0 en A1 #43/#44 sin lectores), `Active 114` (1, `(9923, 1445)`, `platform`: **visible** en port; orig. sin `code=26`, solo bandera 0 en A1 #43/#44 sin lectores), `Active 119` (1 fuera en `(12621, -46)` conservado por `KEEP_OUTSIDE_MAP[1]`; orig. oculto en A1 #10 `code=26`), `Active 126` (1, `(13414, 570)`, `platform`: **visible** en port; orig. sin `code=26`, bandera 0 en A1 #49/#50 sin lectores), `Active 132` (1, `(13040, 476)`, `platform`: **visible** en port; orig. sin `code=26`, bandera 0 en A1 #51/#52 sin lectores).
  - `LayerChange_Switch 2` (1, `(10096, 1251)`) y `LayerChange_To 1` (1, `(10194, 865)`): **no son cambiadores de capa** (no aparecen en `layer_switchers` de `collision/act1.json`). En A1 #43 y #44 solo ponen on/off la bandera 0 de `Active 111` y `Active 114`, que ningún evento lee. Se dejan sin conectar.

### Acto 2
- **Decorado animado de agua (sin eventos):** `Waterfall` (94 dentro), `Waterfall 3` (51), `Splashback` (10), `Splashback 2` (1).
- **Barras móviles horizontales `Q94`/`Q95` (guía §6):** `Active 106` (1, `(10268, 1404)`) y `Active 108` (1, `(10267, 1552)`). **Corregido en A541:** añadidas a `blades.gd` (`x = x0 ± cos(B) × 64`, daño al jugador, culling por `near_view`) y polvo `Effects_Dust01` (A2 #190-#191) añadido a `lift_chamber.gd`.
- **Suelo de restos de Eggman A2:** `Active 102` (1, `(13511, 1866)`). Visible como inerte; `eggman_conveyor.gd` usa la caja `C.BELT_EGG_FLOOR` para partir `bossmash1`.
- **Contenido muerto / sin eventos en Wood Works (no conectar):**
  - `Boss Cannon L` (1, `(13380, 252)`) y `Boss Cannon R` (1, `(13458, 251)`) — 0 eventos en `ev13.txt`/`ev14.txt` (restos de Final Fall).
  - `switch 2` (1, `(14162, 2327)`) — huérfano, solo escribe `Active 64.G = 0` que nadie lee.
  - Mini-jefe del grupo 13 del Acto 2 (`Active object 13`, `Active 96/97`, `door 2` en `y=-108`) — fuera del mapa / muerto.
- **Otros marcadores/piezas inertes visibles:** `Active 18` (6 en `x=9507..9792, y=781`, `scenery`: **visible** en port; orig. sin `code=26` al inicio, escombros de cinemática A2 #318-#321), `Active 8` (1, `(9767, 732)`, `scenery`: **visible** en port; orig. sin `code=26` al inicio, solo se oculta durante la cinemática A2 #307), `cutscebe` (1, `(9631, 354)`, `trigger`: **oculto** por `HIDDEN_KINDS`; orig. sin `code=26`), `eggman chase big` (1, `(9753, 732)`, `scenery`: **visible** en port; orig. sin `code=26` al inicio, A2 #322 solo gira izquierda y #307 hace `code=27`).
- **Creados por eventos que no se cumplen (A555, solo informe):** `Active 52` (A1 #1789–#1792) exige `Active 3`, que solo existe como plantilla fuera del mapa; `Active object 27` (#1831) exige `Fly bot`, igual (no es `flybot`); `secretsparkle` (#2316) exige la bandera de `Active 56`, que solo pone `Secret Sensor` (#2312), fuera del mapa; `Knuckles Climb 2` (A2 #294) es una tecla de depuración y se destruye en el mismo evento.

## 3. Resumen

- **Total de archivos revisados:** 24.
- **Igual:** 16.
- **Corregido:** 4 (`jumping_fish.gd` en A538; `blades.gd`, `lift_chamber.gd` y `eggman_conveyor.gd` en A541).
- **Dudoso / sin confirmar:** 3 (`angle_ground.gd`, `water_slide.gd`, `updraft.gd` SIN CONFIRMAR).
- **No modificados:** `water_slide.gd`, física del jugador y motor.

## 4. Máscaras y marcas del editor revisadas (A547 / T540)

Barrido de todas las imágenes de objetos `Active` visibles en Acto 1 (162 únicas) y Acto 2 (191 únicas), buscando rellenos planos, contornos rojos y letras `SP`/notas.

| Acto | Objeto | Imagen | Qué se ve | Evento que lo oculta | Estado en el port |
|---|---|---|---|---|---|
| A2 | `Active 63` (h2166) | 1979 | Relleno plano salmón con contorno rojo (máscara del tobogán doble, q[14, 61, 17]) | A2 #145 (`Qualifier:61` `code=26`); #140/#141 y #2735/#2736 gestionan bandera 0 y capa | **oculto en A547** (`visible_at_start: false` en `layout/act2.json` y `hidden_decor_handles` en `wood_works_object_kinds.json`) |
| A2 | `Active 71` (h2056) | 1980 | Relleno plano salmón con contorno rojo (máscara del tobogán doble, q[14, 18, 61]) | A2 #145 (`Qualifier:61` `code=26`); #140/#141 y #2735/#2736 | **oculto en A547** (`visible_at_start: false` en `layout/act2.json` y `hidden_decor_handles` en `wood_works_object_kinds.json`) |
| A2 | `Active 72` (h2109) | 1981 | Relleno plano salmón con contorno rojo (máscara del tobogán doble, q[14, 61, 18]) | A2 #145 (`Qualifier:61` `code=26`); #140/#141 y #2735/#2736 | **oculto en A547** (`visible_at_start: false` en `layout/act2.json` y `hidden_decor_handles` en `wood_works_object_kinds.json`) |
| A2 | `Active 59` (h2215) | 1913 | Rampa de troncos real (q[14, 17], sin q61) | Ninguno | Visible (correcto) |
| A2 | `Active 70` (h2058) | 1963 | Rampa de troncos real (q[14, 18], sin q61) | Ninguno | Visible (correcto) |
| A1, A2 | `monkeypos` (h1845) | 6563 | Media cabeza azul/amarilla con letras rojas «SP» (punto de anclaje) | Ninguno (plantilla) | **oculto en A547** (`monkey.gd`) |
| A1, A2 | `arrowrightspawn` (h1884) | 6547 | Cola de flecha con letras rojas «SP» (emisor) | Ninguno (plantilla) | **oculto en A547** (`arrow_launcher.gd`) |
| A1, A2 | `arrowrightspawn 2` (h1895) | 6542 | Cola de flecha con letras rojas «SP» (emisor izquierdo) | Ninguno (plantilla) | **oculto en A547** (`arrow_launcher.gd`) |
| A1, A2 | `Active 22` (h870) | 2942 | Caja verde con texto blanco escrito a mano «100 rings + 1 life» (fuera del mapa en x=-36, y=1250) | Ninguno (ayuda/contador fuera de mapa) | Solo anotado (fuera del mapa) |
| A2 | `Active 20` (h2116) | 2535 | Caja roja con contorno marrón (fuera del mapa en x=2538, y=-49; marcada `eggman_vehicle_part`) | Ninguno | Dudoso / solo anotado (fuera del mapa) |
| A1, A2 | `Active 55` (h1817) | 9815 | Caja plana de corriente de aire ascendente | Ninguno en `ev13`/`ev14` | Ya oculto por `updraft.gd` |
| A1, A2 | `Active 43` (h866), `Active 44` (h978) | 1812, 1817 | Rectángulos planos de un solo color (cápsula / disparador de fin de acto) | Gestionados por `act_end` | Ya ocultos/reclamados |

## 4. Los 27 giros que fallan en el medidor, con un jugador (A545)

**Ninguno es un fallo de la física: 25 sitios son (a) y 2 son (b). No hay ningún (c)** y no se cambió el motor.

- **(a):** ninguna llegada falla en el giro.
- **(b):** se llega y la pista acaba ahí de verdad.
- **(c):** se llega y Sonic se suelta o se frena en una curva que sigue.
- **Llegadas:** nivel completo con sus objetos, jugador invencible, salida desde el suelo a 300, 450, 700 y 1000 px de la caja del giro, en los dos sentidos, capas A y B, a 6, 8, 10, 12, 14 y 16 px por tick, corriendo y rodando.
- **Columnas:** «entran» son las llegadas que pisan la parte empinada del giro.
- **Límite:** con «entran 0», (a) solo dice que desde el suelo no se llega. No se probaron muelles de más lejos, saltos ni caídas.

| Acto | Giro | Punto del medidor | Clase | Llegadas | Entran | Fallan |
|---|---|---|---|---|---|---|
| 1 | 8 | (3248,1748) | a | 192 | 34 | 0 |
| 1 | 10 | (3568,538) | a | 96 | 0 | 0 |
| 1 | 11 | (3576,898) | a | 132 | 42 | 0 |
| 1 | 12 | (3856,858) | a | 132 | 57 | 0 |
| 1 | 13 | (4040,832) | a | 144 | 41 | 0 |
| 1 | 22 | (5026,878), falla en (5227,783) | a | 144 | 16 | 0 |
| 1 | 23 | (5152,1716) | a | 166 | 6 | 0 |
| 1 | 25 | (6432,475) | a | 240 | 68 | 0 |
| 1 | 29 | (6784,1385) | a | 72 | 0 | 0 |
| 1 | 39 | (9760,1896) | a | 132 | 13 | 0 |
| 1 | 45 | (10016,1025) | a | 24 | 0 | 0 |
| 1 | 46 | (10080,1552) | a | 192 | 64 | 0 |
| 1 | 54 | (11048,1826) | a | 156 | 28 | 0 |
| 1 | 58 | (12320,434) | a | 144 | 48 | 0 |
| 1 | 65 | (13152,261), falla en (13289,376) | **b** | 228 | 33 | 6 |
| 1 | 70 | (13536,1671) | a | 84 | 0 | 0 |
| 2 | 2 | (1296,1625) | a | 216 | 60 | 0 |
| 2 | 3 | (1312,1312) | a | 190 | 50 | 0 |
| 2 | 4 | (1504,1309) | a | 166 | 0 | 0 |
| 2 | 5 | (2392,1772) | a | 72 | 72 | 0 |
| 2 | 10 | (4176,1858) | a | 144 | 80 | 0 |
| 2 | 17 | (5344,2161) | a | 156 | 43 | 0 |
| 2 | 23 | (6984,1255), falla en (6942,1204) y (6942,1740) | a | 264 | 116 | 0 |
| 2 | 29 | (8592,345), falla en (8792,371) | a | 192 | 0 | 0 |
| 2 | 32 | (8960,1663), falla en (9098,1775) | **b** | 132 | 74 | 74 |
| 2 | 45 | (11920,627) | a | 120 | 24 | 0 |
| 2 | 49 | (12192,1203) | a | 132 | 36 | 0 |

### Los dos (b)

- **Acto 1, giro 65.** Desde la plataforma de la derecha (y 391), Sonic corre o cae hacia la izquierda contra la cara derecha del tambor (x 13280) y para en (13289,371): es una pared (4 llegadas). En las otras 2 baja pegado al tambor y al tocar el suelo sale hacia la derecha sin perder velocidad; el medidor cuenta como «clava» el tick de la esquina. Imagen: `mapa ww1:13152,261,65 13120 200 340 240 <png>`.
- **Acto 2, giro 32.** Sonic sube la cúpula, baja por su cara derecha y la deja en y 1779, donde acaba la curva (ángulo 64, cayendo). Debajo queda un poste recto de 12 px de ancho y unos 42 de alto (x 9075 a 9087) y después aire. **El poste tiene alturas pero anchos 0** (no toca los bordes de su celda), así que los sensores de pared no lo ven. Con anchos, Sonic lo seguiría 42 px más antes de caer. Es un límite de la tabla de colisión, no de la física. Imagen: `mapa ww2:8960,1663,32 8980 1660 260 180 <png>`.

### El giro 29 del Acto 2

No entra ninguna llegada desde 300 px. Desde las salidas del propio medidor, en el nivel completo:

- **(8592,345) hacia la derecha, rodando a 14 px por tick:** recorre el giro entero.
- **(9104,441) hacia la izquierda:** para en x 9027 contra la pared de x 9015.
- **(8848,371) hacia la izquierda:** deja la pista en x 8792, un escalón de 16 px.

### Repetir

```
godot --headless --path port --script <ruta>/tools/giros/alcanzables.gd -- real ww1:5026,878,22 ww2:8960,1663,32
godot --headless --path port --script <ruta>/tools/giros/alcanzables.gd -- mapa ww2:8960,1663,32 8980 1660 260 180 <png>
```

El sitio es `acto:x,y,giro`; sin el índice se toma el giro más cercano al punto. `real` prueba ahora los dos sentidos también en los seis sitios con nombre, así que sus totales salen más altos que los de A539.

La prueba `test_a545_giros_wood_works.gd` recorre los giros 22 y 65 del Acto 1 y 23, 29 y 32 del Acto 2.
