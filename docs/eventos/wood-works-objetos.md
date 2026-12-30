# Wood Works: mecanismos uno por uno (T413 / A423)

Guía general de los actos: `docs/eventos/wood-works.md` (en `tarea/T408` si aún no está en esta rama). Unidades, conversiones y criterio de constantes en px/tick y ticks: ver `docs/eventos/peak-panic.md`, «Cómo leer los datos».

Convenciones de este documento:
- `A1 #n` = evento `#n` de `.scratch/ww/ev13.txt` (frame 13, Acto 1).
- `A2 #n` = evento `#n` de `.scratch/ww/ev14.txt` (frame 14, Acto 2).
- Posiciones e ids salen de `.scratch/ww/out/act1.json` y `act2.json`; tamaños, calificadores (`q[...]`) y capas salen de `.scratch/ww/inventory.txt`. «Dentro» = `0 ≤ x ≤ 15000` y `0 ≤ y ≤ 2500`.
- Variables del jugador: `vx`/`vy` = `Player_MovementValues` B y G; `x`/`y` = X e Y; `L` = en suelo (1 sí, 0 no); `M` = estado (0 normal, 6 rodar); `N` = ángulo del suelo; `Q` = dirección visual (-1 izq., 1 der.); `R` = daño (1 golpe, 2 muerte); `Y` = `Player_Others` Y (animación/estado visual); `Z` = bloqueo de sensor lateral (`LeftBig`/`RightBig`).
- Calificadores usados: `Q14` = plataforma sólida; `Q15` = plataforma atravesable por abajo; `Q47` = cintas; `Q55` = `movingup`/`movingsawup`; `Q56` = `movingdown`/`movingsawdown`; `Q61` = tubos; `Q66` = piezas de jefe A1 (`Active 93`–`97`); `Q87` = objetos ocultos lejos del jugador (`Rushing water` en A1); `Q94`/`Q95` = barras móviles A2 (`Active 106`/`108`, `bar1`/`bar2`); `Q98` = objetos que echan polvo sobre `liftchamber` arriba del agua (`razorleft`, `razorright`, `Active 90`, `Active 106`, `Active 108`).
- Banderas en objetos: `code=-25` (on), `code=-24` (off), `code=35` (poner on), `code=36` (poner off).
- Orden de dibujo en Fusion: `code=57` = al frente de su capa, `code=58` = al fondo de su capa, `code=26` = ocultar, `code=27` = mostrar, `code=61 [n]` = mover a la capa `n` (1-indexed).
- Lo que no sale de `ev13.txt`/`ev14.txt`, `act1.json`/`act2.json` o `inventory.txt` (p. ej. fotogramas y velocidad exacta de animaciones, centros/hotspots de sprites) se marca **SIN CONFIRMAR**.

---

## 1. Cintas (`ConveyerRight`, `ConveyerLeft`, `Conveyerrightsmall`, `ConveyerLeft 2`, `ConveyerRight 2`, `ConveyerRight 3`)

### Ids y posiciones
- **Acto 1** (todas en `L1`, `128×32`, `q[14, 47]`):
  - `ConveyerLeft` (7 dentro): `219:(5694,489)`, `220:(5822,489)`, `492:(1658,1193)`, `493:(1786,1193)`, `603:(3202,1493)`, `604:(3330,1493)`, `605:(3458,1493)`.
  - `ConveyerRight` (17 dentro + 1 fuera): `161:(4996,343)`, `162:(5124,343)`, `163:(5252,343)`, `181:(5636,374)`, `182:(5764,374)`, `361:(11162,750)`, `362:(11290,750)`, `494:(6807,1197)`, `495:(6935,1197)`, `643:(6562,1601)`, `644:(6690,1601)`, `754:(2120,1881)`, `755:(2248,1881)`, `756:(2376,1881)`, `801:(11886,2065)`, `802:(12014,2065)`, `803:(12142,2065)`. Fuera: `30:(807,-124)`.
- **Acto 2** (todas en `L1`):
  - `ConveyerLeft` (`128×32`, `q[14, 47]`, 10 dentro): `158:(3973,436)`, `159:(4101,436)`, `174:(7007,491)`, `175:(7135,491)`, `176:(7263,491)`, `344:(8485,1079)`, `345:(8613,1079)`, `392:(7731,1234)`, `393:(7845,1234)`, `394:(7973,1234)`.
  - `ConveyerLeft 2` (`196×32`, `q[14, 47]`, 1 dentro): `699:(13463,2241)`.
  - `ConveyerRight` (`128×32`, `q[14, 47]`, 11 dentro + 1 fuera): `352:(6395,1111)`, `403:(4836,1263)`, `404:(4962,1263)`, `405:(5088,1263)`, `450:(1565,1447)`, `451:(1693,1447)`, `452:(1821,1447)`, `512:(8390,1726)`, `513:(8516,1726)`, `514:(8642,1726)`, `709:(13726,2260)`. Fuera: `58:(807,-124)`.
  - `Conveyerrightsmall` (`196×32`, `q[14, 47]`, 1 dentro): `706:(13190,2254)`.
  - `ConveyerRight 2` (`384×32`, `q[14]`, **cinta del jefe Eggman A2**, 1 dentro): `585:(13128,1851)`.
  - `ConveyerRight 3` (`539×12`, `q[15]`, sin eventos, 1 dentro): `751:(13544,2384)`.

### Estados y variables
- Cintas normales (`Q47`): `A` = velocidad de ciclo visual (valor inicial no visible en eventos, **SIN CONFIRMAR**); `B = (3 + (B + A × 0.232)) mod 3` (A1 #1427; A2 #1602). Si no existe ninguna instancia de `Q47`, se desactiva su grupo (A1 #1426; A2 #1601); al inicio se destruye la que coincida con la condición `code=-10` (A1 #1425; A2 #1600).
- `ConveyerRight 2` (jefe A2): `C` = velocidad de empuje en px/tick (rango `−2` a `+2`). Empieza parada (`code=15`, A2 #2323) y se detiene con `C = 0` al morir el jefe (A2 #2403).

### Activación y movimiento tick a tick
- Cintas normales (`Q47`): fijas en posición; solo actualizan `B` cada tick (A1 #1427; A2 #1602).
- `ConveyerRight 2` (A2 #2340–#2347, #2376–#2379): con `Active 64` (Eggman) tocándola y vivo (`O > 0`), si `S > 1000` hace `C −= 0.2` hasta `−2` y apunta a la izquierda (`direction(65536)`); si `S < 900` hace `C += 0.2` hasta `+2` y apunta a la derecha (`direction(1)`). Cuando Eggman no la toca, frena hacia 0 de `0.05` en `0.05` (con `Active object 6` dentro del rango `expr_2 + 120`..`expr_3 − 180`), y se fija `C = 0` si `−0.5 < C < 0.5`. Reproducción de animación: parada si `C == 0`, activa con velocidad `Int(C × 10)` si `C != 0` (A2 #2346–#2347). Suelta `Effects_Dust01` en `(-2, 42)` mientras Eggman la toca (A2 #2378–#2379).

### Efecto en el jugador
- **Sólidas** (`Q14`), salvo `ConveyerRight 3` (`Q15`, plataforma atravesable por abajo sin empuje).
- Cintas normales: si `L == 1` y el sensor inferior (`Player_SensorBottomBig`) las toca:
  - Empuje **+2 px/tick** (`x += 2`) en `ConveyerRight` (A1 #1428; A2 #1603) y `Conveyerrightsmall` (A2 #1605).
  - Empuje **−2 px/tick** (`x −= 2`) en `ConveyerLeft` (A1 #1429; A2 #1604) y `ConveyerLeft 2` (A2 #1606).
- `ConveyerRight 2` (A2 #2375): con `Active 64.O > 0`, `L == 1`, `LeftBig.Z == 0`, `RightBig.Z == 0` y `Player_SensorSlopes` encima: `x += C` px/tick.
- No cambian `vx`, `vy`, `M` ni `Y`; no dañan.

### Diferencias y defectos entre actos
- **Defecto en A1 #1428–#1429:** exigen que **ambos** sensores laterales estén libres (`LeftBig.Z == 0` y `RightBig.Z == 0`). En **A2 #1603–#1606** solo comprueban el sensor del lado de avance (`RightBig.Z == 0` para derecha, `LeftBig.Z == 0` para izquierda). Usar la regla de A2 para no atascarse contra muros.
- `ConveyerRight 3` no tiene eventos de cinta (solo plataforma `Q15`).

### Sonido y dibujo
- Sonido: ninguno.
- Dibujo: capa `L1`. Animaciones y fotogramas **SIN CONFIRMAR** (solo se ve `direction` y `speed = Int(C × 10)` en `ConveyerRight 2`).

### Base reutilizable
- `port/engine/simulation/objects/solid_object.gd` (`SolidObject`) + desplazamiento del jugador usando sensores de pared (`Player.wall_room`).

---

## 2. Ruedas (`spinwheelleft`, `spinwheelright`, `spinwheelright 2`, `spinwheelrleft 2`)

### Ids y posiciones
Todas `116×116`, `L1`, sin calificadores (`q[]`).
- **Acto 1**:
  - `spinwheelleft` (1 dentro): `275:(11232,599)`.
  - `spinwheelright` (11 dentro): `179:(12069,366)`, `205:(11402,452)`, `233:(11052,522)`, `374:(8804,771)`, `378:(7940,790)`, `391:(2633,830)`, `428:(6078,966)`, `439:(4766,988)`, `584:(5042,1429)`, `606:(4664,1496)`, `714:(8278,1780)`.
- **Acto 2**:
  - `spinwheelleft` (0 dentro, 1 fuera): `5:(2391,-496)`.
  - `spinwheelright` (4 dentro): `181:(7838,502)`, `293:(4488,829)`, `462:(6190,1510)`, `470:(5914,1594)`.
  - `spinwheelright 2` (4 dentro): `231:(3258,652)`, `681:(7463,2178)`, `744:(6556,2369)`, `746:(6429,2375)`.
  - `spinwheelrleft 2` (0 dentro, 1 fuera): `52:(9638,-148)`. (Nótese el typo `rleft` en el nombre del `.mfa`.)

### Estados y variables
- `spinwheelleft` / `spinwheelright`: `B` = enfriamiento en ticks (0 listo; al lanzar se fija en `20`, baja `1` por tick mientras `B > 0`; bandera 0 on mientras `B > 0`, off cuando `B == 0`; A1 #110–#111, #119–#120; A2 #48–#49, #57–#58).
- `spinwheelright 2` / `spinwheelrleft 2` (solo A2 #59–#63): sin variables propias; actúan como aceleradores de suelo.

### Efecto en el jugador
- **`spinwheelleft`** (A1 #103–#109; A2 #41–#47), cuando `B == 0`. Pone `B = 20`, `M = 0`, `L = 0`, `Y = 8` (animación de giro/rebote):
  | Condición de sensores | `vx` | `vy` | Evento |
  |---|---:|---:|---|
  | `vy ≥ 0`, `BottomBig` + `RightEdge` | `−7` | `+5` | A1 #103; A2 #41 |
  | `vy ≥ 0`, `BottomBig` + `LeftEdge` | `−5` | `−8` | A1 #104; A2 #42 |
  | `vy ≥ 0`, `BottomBig` | `−8` | `−2` | A1 #105; A2 #43 |
  | `LeftBig` | `−2` | `−11` | A1 #106; A2 #44 |
  | `TopBig` + `RightBig` | `+3` | `+5` | A1 #107; A2 #45 |
  | `TopBig` | `+7` | `0` | A1 #108; A2 #46 |
  | `LeftBig` + `TopBig` | `+3` | `−8` | A1 #109; A2 #47 |
- **`spinwheelright`** (A1 #112–#118; A2 #50–#56), cuando `B == 0`. Pone `B = 20`, `M = 0`, `L = 0`, `Y = 8`:
  | Condición de sensores | `vx` | `vy` | Evento |
  |---|---:|---:|---|
  | `vy ≥ 0`, `BottomBig` + `RightEdge` | `+5` | `−8` | A1 #112; A2 #50 |
  | `vy ≥ 0`, `BottomBig` + `LeftEdge` | `+7` | `+5` | A1 #113; A2 #51 |
  | `vy ≥ 0`, `BottomBig` | `+8` | `−2` | A1 #114; A2 #52 |
  | `RightBig` | `+2` | `−11` | A1 #115; A2 #53 |
  | `TopBig` + `RightBig` | `−3` | `−8` | A1 #116; A2 #54 |
  | `TopBig` | `−7` | `0` | A1 #117; A2 #55 |
  | `LeftBig` + `TopBig` | `−3` | `+5` | A1 #118; A2 #56 |
- **`spinwheelright 2`** (A2 #59–#61): con `N == 0`, `L == 1` y `BottomBig` encima: si `vx < 10` fija `vx = 10`; si `vx > 8` suma `vx += 4`. No cambia `M`, `L` ni `Y`.
- **`spinwheelrleft 2`** (A2 #62–#63): con `N == 0`, `L == 1` y `BottomBig` encima: si `vx > −10` fija `vx = −10`; si `vx < −8` suma `vx −= 4`. No cambia `M`, `L` ni `Y`.
- Ninguna daña al jugador.

### Diferencias y defectos entre actos
- **Defecto en A2 #65:** al reproducir `Launched` para `spinwheelleft`, comprueba `AltVal(0:A) > 0` en lugar de `AltVal(1:B) > 0` (en A1 #122 y para `spinwheelright` en A1 #121 / A2 #64 se comprueba `B > 0`). Usar `B > 0`.
- **Defecto en A2 #60:** la condición `vx > −10` junto a `vx > 8` es redundante (equivale a `vx > 8`).
- En A2, `spinwheelleft` y `spinwheelrleft 2` están fuera del frame.

### Sonido y dibujo
- Sonido: `Launched` (solo una vez por activación, `code=-7`), en A1 #121–#122 y A2 #60, #64–#65. **Falta extraer** `Launched` en `port/assets/audio/audio.json` (anotado en `wood-works.md`).
- Dibujo: capa `L1`. Animaciones y velocidad de giro **SIN CONFIRMAR**.

### Base reutilizable
- `port/engine/simulation/objects/gimmicks/rotate_wheel.gd` (revisar si conviene extenderla o crear un lanzador aparte, pues esta no agarra al jugador como la rueda de rotación de FF sino que lo lanza con 7 vectores según el sensor).

---

## 3. Suelo que se atraviesa por ángulo (`anglethroughground`, `Active 69`)

### Ids y posiciones
Ambos en `q[14]` (sólido cuando bandera 0 está off; atravesable cuando bandera 0 está on).
- **Acto 1**:
  - `anglethroughground` (`128×129`, 5 dentro en `L1` y `L3`): `265:(6160,588,L1)`, `266:(6160,588,L1)`, `837:(6160,588,L3)`, `632:(1689,1562,L1)`, `855:(1689,1562,L3)`.
  - `Active 69` (`128×96`, 1 dentro en `L1`): `461:(4267,1057,L1)`.
- **Acto 2**:
  - `anglethroughground` (`128×129`, 4 dentro en `L1` y `L4`): `476:(7771,1621,L1)`, `861:(7771,1621,L4)`, `624:(4684,1989,L1)`, `871:(4684,1989,L4)`.
  - `Active 69`: no existe en A2.

### Estados y reglas (bandera 0: off = sólido, on = atravesable)
- **`anglethroughground`** (A1 #88–#90; A2 #93–#95):
  - `N == 90` (corriendo verticalmente por una pared): bandera 0 **on** (se vuelve atravesable).
  - `L == 1` y `N != 90`: bandera 0 **off** (sólido).
  - `L == 0`, `vy ≥ 0` y `!Player_CharacterSensor` solapa `anglethroughground`: bandera 0 **off** (vuelve a ser sólido al caer fuera de él).
- **`Active 69`** (solo A1 #91–#92):
  - `L == 1` y `N != 0` (en cualquier pendiente o pared): bandera 0 **on** (atravesable).
  - `L == 0`, `vy ≥ 0` y `!Player_CharacterSensor` solapa `Active 69`: bandera 0 **off** (sólido).

### Movimiento, sonido y dibujo
- Fijos en su posición. Sin sonido. Sin efecto directo sobre velocidad ni daño.
- **Nota de dibujo:** `anglethroughground` tiene copias superpuestas en `L1` y `L3` (A1) o `L1` y `L4` (A2). El porqué del duplicado en la capa alta (probable recubrimiento visual delante del jugador) queda **SIN CONFIRMAR**.

### Base reutilizable
- `port/engine/simulation/objects/solid_object.gd` (`SolidObject`) activando/desactivando solidez según `player.ground_angle` y solapamiento.

---

## 4. Puertas (`door`, `door 2`)

### Ids y posiciones
Todas `49×96`, `L1`, `q[14]` (sólidas).
- **Acto 1**:
  - `door` (10 dentro): `267:(7100,588)`, `268:(7154,588)`, `269:(7229,588)`, `270:(7283,588)`, `666:(3933,1670)`, `667:(3987,1670)`, `703:(5984,1760)`, `704:(6038,1760)`, `705:(6113,1760)`, `706:(6167,1760)`.
  - `door 2`: no existe en A1.
- **Acto 2**:
  - `door` (3 dentro + 4 fuera): `228:(10826,635)`, `734:(10064,2311)`, `735:(10118,2311)`. Fuera: `47:(7112,-165)`, `48:(7166,-165)`, `49:(7241,-165)`, `50:(7295,-165)`.
  - `door 2` (0 dentro, 1 fuera): `64:(10895,-108)`.

### Estados, activación y movimiento tick a tick
- **`door`** (A1 #1602, #1605–#1606; A2 #1779, #1782–#1783):
  - Al inicio del acto sube instantáneamente **100 px** (`y −= 100`) para quedar abierta.
  - Se activa (bandera 1 on) cuando el jugador la rebasa hacia la derecha: `door.x < player.x − 50`.
  - Con bandera 1 on y `A < 20`: cada tick hace `A += 1` y `y += 5` (se cierra bajando 5 px/tick durante 20 ticks = 100 px, volviendo a su Y del editor).
- **`door 2`** (solo A2 #288): ligada al mini-jefe `Active object 13`. Cuando `Active object 13.E` está entre `61` y `79` (19 ticks tras morir, con `E > 60` y `E < 80`), hace `y −= 5` px/tick (95 px en total).

### Efecto en el jugador, sonido y dibujo
- Sólida (`Q14`), sin daño ni empuje propio. Sin sonido. Capa `L1`.
- **Defecto en A2:** `door 2` está fuera del frame (`y = −108`) y 4 instancias de `door` (`47`–`50`) también están fuera (`y = −165`, restos de A1).

### Base reutilizable
- `port/engine/simulation/objects/solid_object.gd` (`SolidObject`).

---

## 5. Flechas (`arrowleft`, `arrowright`, `arrowrightspawn`, `arrowrightspawn 2`, `arrowleftmask`, `arrowrightmask`)

### Ids y posiciones
Todas las colocadas están en `L1`. `arrowleft` y `arrowright` son plantillas `32×6`, `q[15]`, creadas en ejecución (`skipped:runtime_effect`).
- **Acto 1**:
  - `arrowrightspawn` (`32×6`, dispara `arrowright`, 3 dentro): `500:(5732,1209)`, `574:(2450,1424)`, `815:(12999,2174)`.
  - `arrowrightmask` (`66×76`, máscara visual que tapa la salida, 3 dentro): `480:(5704,1177)`, `551:(2422,1392)`, `814:(12971,2141)`.
  - `arrowrightspawn 2` (`32×6`, dispara `arrowleft`, 2 dentro + 1 fuera): `253:(4498,558)`, `475:(5894,1159)`. Fuera: `44:(2424,-75)`.
  - `arrowleftmask` (`66×76`, 2 dentro + 1 fuera): `234:(4458,524)`, `466:(5854,1125)`. Fuera: `36:(2384,-109)`.
- **Acto 2**:
  - `arrowrightspawn` (2 dentro): `194:(8064,534)`, `718:(3983,2274)`.
  - `arrowrightmask` (2 dentro): `182:(8036,502)`, `700:(3955,2242)`.
  - `arrowrightspawn 2` (2 dentro): `296:(8290,855)`, `510:(4029,1723)`.
  - `arrowleftmask` (2 dentro): `292:(8250,821)`, `495:(3989,1689)`.

### Estados y variables
- Emisores (`arrowrightspawn` y `arrowrightspawn 2`): `A` = contador en ticks (arranca en `60`, A1 #125; A2 #98).
- Proyectiles (`arrowleft` y `arrowright`):
  - `A` = ticks asomando (flag 3 off).
  - `B` = ticks parada antes de dispararse (flag 3 on).
  - `D` = Y guardada al clavarse (flag 2 on).
  - `E` = velocidad de caída tras despegarse.
  - `F` = ticks clavada (flag 2 on).
  - Banderas: `0` = ya cayendo; `1` = en vuelo; `2` = clavada en pared; `3` = término de asomarse.

### Activación y movimiento tick a tick
Eventos idénticos en ambos actos (A1 #125–#165; A2 #98–#138):
- Al inicio se destruyen las plantillas `arrowright`/`arrowleft` y ambos emisores ponen `A = 60` (A1 #125; A2 #98).
- Cada tick que el emisor esté a `±230 px` en X y `±160 px` en Y del jugador, `A += 1` (A1 #126–#127; A2 #99–#100).
- Cuando `A > 160` (primer disparo tras 101 ticks dentro de rango; siguientes cada 161 ticks), pone `A = 0`, suena `Arrow Launch` y crea:
  - `arrowrightspawn` → `arrowright` en `(-10, 0)` (A1 #128; A2 #101).
  - `arrowrightspawn 2` → `arrowleft` en `(+10, 0)` (A1 #129; A2 #102).
- Ciclo de vida de la flecha (`s = −1` para `arrowleft`, `s = +1` para `arrowright`):
  1. **Asomándose** (flag 3 off): `A += 1`, `x += s × 1` px/tick (A1 #132, #149; A2 #105, #122). Al llegar a `A > 10` (11 px), flag 3 on (A1 #133, #150; A2 #106, #123).
  2. **Pausa de aviso** (flag 3 on): `B += 1` (A1 #134, #151; A2 #107, #124). Al llegar a `B > 40` (41 ticks), flag 1 on (A1 #135, #152; A2 #108, #125).
  3. **Vuelo** (flag 1 on, flag 2 off, sin tocar terreno `code=-23`):
     - Bajo o igual al agua (`y ≥ Master_Level.B`): se mueve `x += s × 2` px/tick (dos eventos de `±1`, A1 #139–#140, #156–#157; A2 #112–#113, #129–#130).
     - Sobre el agua (`y < Master_Level.B`): se mueve `x += s × 4` px/tick (cuatro eventos de `±1`, A1 #137–#140, #154–#157; A2 #110–#113, #127–#130).
  4. **Clavada en pared**: al tocar terreno (`code=-23`), flag 2 on (A1 #141, #158; A2 #114, #131). En el primer tick suena `Arrow Land` y guarda `D = y` (A1 #142, #159; A2 #115, #132). Cada tick fija `y = D` y `F += 1` (A1 #143, #160; A2 #116, #133).
  5. **Desprendimiento**: con `F > 60` (61 ticks), activa flag 0, acelera `E += 0.2` hasta `6` px/tick y actualiza `D += E` (A1 #144–#145, #161–#162; A2 #117–#118, #134–#135).
  6. **Destrucción**: si `y < vista.top − 50` (A1 #146, #163; A2 #119, #136) o si `F > 60` y `y > vista.bottom + 10` (A1 #147, #164; A2 #120, #137).

### Efecto en el jugador
- **Daño** (`R = 1`): si `B > 40`, flag 2 off (aún no clavada), no solapa su máscara (`arrowleftmask`/`arrowrightmask`) y `Player_CharacterSensor` la toca (A1 #136, #153; A2 #109, #126).
- **Plataforma** (`q[15]`): al clavarse sirve como suelo atravesable por abajo (**SIN CONFIRMAR** si el port debe permitir pisarla también en vuelo; en el original tiene `Q15` siempre).

### Sonido y dibujo
- Sonidos: `Arrow Launch`, `Arrow Land`. **Faltan extraer** en `port/assets/audio/audio.json` (`wood-works.md`).
- Dibujo: cada tick las flechas se envían al fondo (`code=58`, A1 #130; A2 #103) para quedar detrás de `arrowleftmask`/`arrowrightmask`.

### Base reutilizable
- Nuevo (proyectil/emisor en `port/levels/wood_works/common/objects/`), heredando `ZoneObject` y usando `SolidObject` (`Q15`) si se pisa clavada.

---

## 6. Sierras y cuchillas (`movingup`, `movingdown`, `movingsawup`, `movingsawdown`, `razor1`, `razor 2`, `razorleft`, `razorright`)

### Ids y posiciones
Todas en `L1`.
- **Acto 1**:
  - `movingup` (`11×73`, `q[55]`, 10 dentro, barra): `133:(3065,279)`, `169:(3065,352)`, `195:(3065,425)`, `225:(3065,497)`, `255:(3065,570)`, `699:(11433,1755)`, `733:(11433,1813)`, `759:(11433,1886)`, `771:(11433,1958)`, `796:(11433,2030)`.
  - `movingsawup` (`64×64`, `q[55]`, 4 dentro, sierra): `197:(3071,433)`, `239:(3070,529)`, `764:(11439,1894)`, `779:(11438,1990)`.
  - `movingdown` (`11×73`, `q[56]`, 14 dentro, barra): `134:(3192,280)`, `170:(3192,353)`, `196:(3192,426)`, `226:(3192,497)`, `256:(3192,570)`, `651:(6325,1622)`, `668:(6325,1671)`, `693:(6325,1742)`, `702:(11561,1756)`, `734:(11562,1814)`, `735:(6325,1815)`, `760:(11562,1887)`, `772:(11562,1958)`, `797:(11562,2031)`.
  - `movingsawdown` (`64×64`, `q[56]`, 5 dentro, sierra): `199:(3199,435)`, `241:(3199,531)`, `697:(6330,1743)`, `765:(11569,1896)`, `780:(11569,1992)`.
  - `razor1` (`64×32`, 5 dentro): `131:(5088,273)`, `193:(5784,414)`, `582:(3294,1428)`, `727:(2212,1811)`, `781:(11978,1995)`.
  - `razor 2` (`64×32`, 4 dentro): `132:(5288,273)`, `583:(3494,1428)`, `728:(2412,1811)`, `782:(12178,1995)`.
- **Acto 2**:
  - `movingup` (5 dentro): `146:(892,371)`, `147:(892,394)`, `169:(892,467)`, `197:(892,539)`, `217:(892,612)`.
  - `movingsawup` (2 dentro): `171:(898,475)`, `209:(897,571)`.
  - `movingdown` (10 dentro): `145:(1148,369)`, `156:(1148,431)`, `183:(1148,504)`, `184:(6256,507)`, `201:(6256,552)`, `210:(1148,575)`, `223:(6256,625)`, `230:(1148,648)`, `254:(6256,697)`, `277:(6256,769)`.
  - `movingsawdown` (3 dentro): `185:(1155,513)`, `216:(1155,609)`, `246:(6263,677)`.
  - `razor1` (7 dentro): `141:(4052,356)`, `142:(4148,356)`, `195:(7153,535)`, `196:(7249,535)`, `435:(1661,1378)`, `489:(8461,1661)`, `490:(8684,1661)`.
  - `razor 2` (1 dentro): `436:(1861,1378)`.
  - `razorleft` (`32×64`, `q[98]`, 4 dentro): `303:(10176,925)`, `542:(10177,1781)`, `710:(10177,2262)`, `731:(9932,2306)`.
  - `razorright` (`32×64`, `q[98]`, 3 dentro): `302:(10365,923)`, `538:(10366,1779)`, `708:(10365,2260)`.

### Movimiento tick a tick
Eventos: A1 #95–#100; A2 #180–#186. Todas oscilan verticalmente alrededor de su Y inicial (`y0`):
- **`razor1`**: `A = (A + 2) mod 360`; `y = y0 + sin(A°) × 10` (A1 #95–#96; A2 #180–#181).
- **`razor 2`**: `A = (A + 2) mod 360`; `y = y0 − sin(A°) × 10` (A1 #95–#96; A2 #180–#181).
- **`Q55` (`movingup`, `movingsawup`)**: `B = (B + 1) mod 360`; `y = y0 + cos(B°) × 32` (A1 #95–#96; A2 #180–#181).
- **`Q56` (`movingdown`, `movingsawdown`)**: `B = (B + 1) mod 360`; `y = y0 − cos(B°) × 32` (A1 #95–#96; A2 #180–#181).
- **`razorright`** (solo A2): `B = (B + 1) mod 360`; `y = y0 + cos(B°) × 64` (A2 #180–#181).
- **`razorleft`** (solo A2): `B = (B + 1) mod 360`; `y = y0 − cos(B°) × 64` (A2 #180–#181).
- *(Relacionados en A2 #180–#181)* `Q94` (`Active 106`, `bar2`) y `Q95` (`Active 108`, `bar1`) oscilan **horizontalmente**: `x = x0 ± cos(B°) × 64`, `B = (B + 1) mod 360`; `bar1`/`bar2` se envían al fondo (`code=58`).

### Efecto en el jugador, sonido y dibujo
- **Daño** (`R = 1` si `R == 0` y `Player_CharacterSensor` los toca): `razor1`, `razor 2`, `movingsawdown`, `movingsawup` (A1 #97–#100; A2 #182–#184), y `razorright`/`razorleft` en A2 (#185–#186). Las barras (`movingup`, `movingdown`) no dañan.
- **Polvo en A2 #190:** si `razorleft` o `razorright` (u otro `Q98`) está sobre el agua (`y < Master_Level.B`) y solapa `liftchamber`, crea `Effects_Dust01` (dirección `4064`, speed `15`, flag 5 on).
- Sonido: ninguno.
- Dibujo: `movingsawdown`/`movingsawup` al frente (`code=57`); `movingup`/`movingdown` al fondo (`code=58`). Capa `L1`.

### Base reutilizable
- `port/levels/peak_panic/act_1/objects/oscillating_spikes.gd` (misma fórmula `y0 ± cos(t) × amp`, con soporte opcional de fase `sin` y amplitud configurable).

---

## 7. Toboganes (`Rushing water`, `Rushing water 2`, `WaterSlideRightEnd`, `WaterslideLeftEnd`)

### Ids y posiciones
Todas en `L1`.
- **Acto 1**:
  - `Rushing water` (`164×92`, `q[87]`, empuje derecha, 9 dentro): `346:(7447,717)`, `380:(8423,792)`, `382:(7611,800)`, `452:(10791,1028)`, `464:(10955,1111)`, `572:(7319,1423)`, `609:(7483,1506)`, `638:(7647,1588)`, `669:(7811,1671)`.
  - `Rushing water 2` (`164×92`, `q[87]`, empuje izquierda, 4 dentro): `396:(9077,850)`, `416:(8913,932)`, `460:(8039,1052)`, `468:(7875,1134)`.
  - `WaterSlideRightEnd` (`32×32`, 4 dentro): `402:(8586,879)`, `407:(7776,888)`, `496:(11118,1199)`, `701:(7975,1756)`.
  - `WaterslideLeftEnd` (`32×32`, 2 dentro): `450:(8753,1021)`, `507:(7724,1217)`.
- **Acto 2**:
  - `Rushing water` (`164×92`, `q[]`, 18 dentro + 1 fuera): `255:(1346,704)`, `280:(5325,781)`, `287:(1510,787)`, `298:(1673,869)`, `379:(9252,1182)`, `406:(9415,1264)`, `420:(5164,1321)`, `441:(5327,1403)`, `453:(3499,1482)`, `454:(5491,1486)`, `466:(3663,1565)`, `492:(9362,1674)`, `530:(9526,1757)`, `568:(10517,1832)`, `599:(10680,1914)`, `628:(10843,1994)`, `644:(5653,2061)`, `673:(5817,2144)`. Fuera: `11:(2075,-446)`.
  - `Rushing water 2` (`164×92`, `q[]`, 9 dentro + 1 fuera): `421:(5164,1322)`, `442:(5000,1404)`, `445:(10025,1408)`, `447:(11093,1421)`, `456:(9861,1490)`, `460:(10929,1503)`, `469:(6445,1583)`, `491:(6281,1665)`, `521:(6118,1746)`. Fuera: `10:(2460,-447)`.
  - `WaterSlideRightEnd` (`32×32`, 8 dentro + 1 fuera): `297:(5485,864)`, `310:(1836,955)`, `427:(9573,1344)`, `467:(5646,1565)`, `487:(3822,1653)`, `575:(9686,1837)`, `653:(11006,2079)`, `695:(5970,2225)`. Fuera: `16:(2241,-358)`.
  - `WaterslideLeftEnd` (`32×32`, 4 dentro + 1 fuera): `455:(4847,1488)`, `468:(9701,1574)`, `472:(10770,1594)`, `571:(5957,1834)`. Fuera: `15:(2299,-359)`.

### Estado compartido
- `EvenMoreValues! 2` var `A` = flag «en tobogán» (1 sí, 0 no). Se apaga (`0`) cuando el jugador está en el suelo (`L == 1`) y no solapa ningún `Rushing water` ni `Rushing water 2` (A1 #1618; A2 #1795).

### Efecto en el jugador (A1 #1610–#1617; A2 #1787–#1794)
Solo actúa con `vy ≥ 0` (excepto el defecto de A1 #1617):
- **`Rushing water` (derecha):** pone `EvenMoreValues! 2.A = 1`, `Q = +1`. Si `vx < 4`, hace `vx += 0.42` px/tick (A1 #1615; A2 #1792). Si `vx ≥ 6`, recorta a `vx = 6` (A1 #1613; A2 #1790).
- **`Rushing water 2` (izquierda):** pone `EvenMoreValues! 2.A = 1`, `Q = −1`. Si `vx > −4`, hace `vx −= 0.42` px/tick (A1 #1614; A2 #1791). Si `vx ≤ −6`, recorta a `vx = −6` (A1 #1612; A2 #1789).
- **`WaterslideLeftEnd`:** con `vy ≥ 0`, `vx < 0` y `EvenMoreValues! 2.A == 1`, lanza: `vx = −4`, `vy = −4`, `L = 0` (A1 #1616; A2 #1793).
- **`WaterSlideRightEnd`:** con `vx > 0` y `EvenMoreValues! 2.A == 1`, lanza: `vx = +4`, `vy = −4`, `L = 0`. A2 #1794 exige además `vy ≥ 0`.
- En el port, guardar el flag «en tobogán» **por jugador** (regla de multi-jugador de `AGENTS.md`).

### Diferencias y defectos entre actos
- **Defecto en A1 #1617:** omite `vy ≥ 0` en `WaterSlideRightEnd` (A2 #1794 sí lo exige, igual que `WaterslideLeftEnd` en ambos actos). Exigir `vy ≥ 0` en ambos actos.
- En A1, `Rushing water` y `Rushing water 2` están en `Q87`: se ocultan fuera de `±300 px` del jugador (A1 #2505–#2506); en A2 no tienen `Q87`.
- **Nótese el par superpuesto en A2:** `420:(5164,1321)` (`Rushing water`) y `421:(5164,1322)` (`Rushing water 2`) están en el mismo punto (bifurcación/cruce).

### Salidas a 8 px/tick (T539 / A546)

Comprobación en los niveles completos (`wood_works_1.tscn` y `wood_works_2.tscn`) con las reglas vigentes (`water_slide.gd`, 8 px/tick solo en el suelo, sin lanzamiento al final). Criterios de **PROBLEMA**: daño en menos de 30 ticks desde soltarse, quedar atrapado sin salida, o ir y volver sin fin entre dos corrientes.

| Salida | Personaje | Entrada | Dónde aterriza | Daño | Reentradas | Resultado |
|---|---|---|---|---|---|---|
| S1 A1 `(11133,1191)` | Sonic | nada | `(11391,1739)` (+59 ticks, sobre `Hazard_Spikes_Up 6(11388,1775)`) | no | 0 | OK |
| S1 A1 `(11133,1191)` | Sonic | favor | `(11159,1015)` (+27 ticks, vía muelle rojo `11136,1281`) | no | 0 | OK |
| S1 A1 `(11133,1191)` | Sonic | contra | `(10771,944)` (+107 ticks, vía muelle rojo) | no | 0 | OK |
| S1 A1 `(11133,1191)` | Sonic | salto | `(11391,1739)` (+88 ticks) | no | 0 | OK |
| S1 A1 `(11133,1191)` | Tails | nada | muelle rojo `11136,1281` (+7 ticks, sube a `y=905`) | no | 0 | OK |
| S1 A1 `(11133,1191)` | Tails | favor | `(11158,1010)` (+28 ticks, vía muelle rojo) | no | 0 | OK |
| S1 A1 `(11133,1191)` | Tails | contra | `(10767,948)` (+107 ticks, vía muelle rojo) | no | 0 | OK |
| S1 A1 `(11133,1191)` | Tails | salto | `(11391,1743)` (+88 ticks) | no | 0 | OK |
| S1 A1 `(11133,1191)` | Knuckles | nada | `(11391,1739)` (+59 ticks, sobre `Hazard_Spikes_Up 6`) | no | 0 | OK |
| S1 A1 `(11133,1191)` | Knuckles | favor | `(11159,1015)` (+27 ticks, vía muelle rojo) | no | 0 | OK |
| S1 A1 `(11133,1191)` | Knuckles | contra | `(10771,944)` (+107 ticks, vía muelle rojo) | no | 0 | OK |
| S1 A1 `(11133,1191)` | Knuckles | salto | `(11391,1739)` (+85 ticks) | no | 0 | OK |
| S2 A1 `(8601,872)` | Sonic | nada | `(8513,1288)` (+67 ticks, tras `Rushing water 2` una vez) | golpe +83 / muerte +253 | 1 | OK |
| S2 A1 `(8601,872)` | Sonic | favor | `(8635,1301)` (+37 ticks) | golpe +82 | 0 | OK |
| S2 A1 `(8601,872)` | Sonic | contra | `(8498,1284)` (+65 ticks, tras `Rushing water 2` una vez) | golpe +77 / muerte +479 | 1 | OK |
| S2 A1 `(8601,872)` | Sonic | salto | `(8472,1277)` (+104 ticks, tras `Rushing water 2` una vez) | golpe +117 / muerte +470 | 1 | OK |
| S2 A1 `(8601,872)` | Tails | nada | `(8602,1305)` (+40 ticks) | golpe +247 | 0 | OK |
| S2 A1 `(8601,872)` | Tails | favor | `(8631,1305)` (+38 ticks) | golpe +85 | 0 | OK |
| S2 A1 `(8601,872)` | Tails | contra | `(8537,1298)` (+53 ticks) | golpe +81 | 0 | OK |
| S2 A1 `(8601,872)` | Tails | salto | `(8472,1281)` (+104 ticks, tras `Rushing water 2` una vez) | golpe +182 / muerte +348 | 1 | OK |
| S2 A1 `(8601,872)` | Knuckles | nada | `(8513,1288)` (+67 ticks, tras `Rushing water 2` una vez) | golpe +83 / muerte +253 | 1 | OK |
| S2 A1 `(8601,872)` | Knuckles | favor | `(8635,1301)` (+37 ticks) | golpe +82 | 0 | OK |
| S2 A1 `(8601,872)` | Knuckles | contra | `(8498,1284)` (+65 ticks, tras `Rushing water 2` una vez) | golpe +77 / muerte +479 | 1 | OK |
| S2 A1 `(8601,872)` | Knuckles | salto | `(8474,1278)` (+101 ticks, tras `Rushing water 2` una vez) | golpe +114 / muerte +464 | 1 | OK |
| S3 A2 `(9704,1838)` | Sonic | nada | `(10015,2387)` (+56 ticks) | no | 0 | OK |
| S3 A2 `(9704,1838)` | Sonic | favor | `(10016,2387)` (+54 ticks) | muerte +202 `(10377,2373)` | 0 | OK |
| S3 A2 `(9704,1838)` | Sonic | contra | `(10008,2387)` (+66 ticks) | golpe +126 `(9942,2387)` | 0 | OK |
| S3 A2 `(9704,1838)` | Sonic | salto | `(10015,2387)` (+137 ticks) | no | 0 | OK |
| S3 A2 `(9704,1838)` | Tails | nada | `(9705,2379)` (+46 ticks) | no | 0 | OK |
| S3 A2 `(9704,1838)` | Tails | favor | `(9744,2351)` (+39 ticks) | no | 0 | OK |
| S3 A2 `(9704,1838)` | Tails | contra | `(9692,2100)` (+29 ticks) | no | 0 | OK |
| S3 A2 `(9704,1838)` | Tails | salto | `(10015,2391)` (+82 ticks) | no | 0 | OK |
| S3 A2 `(9704,1838)` | Knuckles | nada | `(10015,2387)` (+56 ticks) | no | 0 | OK |
| S3 A2 `(9704,1838)` | Knuckles | favor | `(10016,2387)` (+54 ticks) | muerte +202 `(10377,2373)` | 0 | OK |
| S3 A2 `(9704,1838)` | Knuckles | contra | `(10008,2387)` (+66 ticks) | golpe +126 `(9942,2387)` | 0 | OK |
| S3 A2 `(9704,1838)` | Knuckles | salto | `(10015,2387)` (+135 ticks) | no | 0 | OK |

- Ninguna de las tres salidas cumple los criterios de **PROBLEMA**: en S2 la corriente contraria `Rushing water 2` solo se entra una vez (`re=1`) y deja caer al piso inferior sin ir y volver; todos los golpes ocurren a partir de `+77` ticks tras soltarse.
- En S1 (`nada`/`salto`), Sonic y Knuckles se detienen sobre `Hazard_Spikes_Up 6(11388,1775)` sin daño inmediato y pueden salir a la izquierda hacia `(11257,2078)`.
- En S3, Sonic y Knuckles salen a la derecha hacia `liftchamber(10213,2457)` sin daño.

### Sonido y dibujo
- Sonido: ninguno.
- Los marcadores `WaterSlideRightEnd` y `WaterslideLeftEnd` se ocultan siempre (A1 #2083; A2 #2264). Capa `L1`.

### Base reutilizable
- `port/levels/peak_panic/act_2/objects/water_currents.gd` (para la mecánica de zonas de corriente que ajustan velocidad por tick).

---

## 8. `Active 55` (chorro/resorte invisible que alza al jugador)

**Confirmado:** es un disparador que **alza al jugador hacia arriba** cada tick que lo solapa. En `inventory.txt` figura como `objects:spring`, `23×20`, `L1`, `q[]`.

### Ids y posiciones
- **Acto 1** (9 dentro): `171:(11683,356)`, `357:(4941,737)`, `463:(1803,1103)`, `534:(580,1320)`, `568:(247,1419)`, `597:(4302,1474)`, `600:(205,1490)`, `700:(2707,1756)`, `707:(13203,1760)`.
- **Acto 2** (3 dentro + 1 fuera): `170:(6881,474)`, `198:(6816,541)`, `301:(8405,917)`. Fuera: `586:(-134,1853)`.

### Efecto en el jugador (A1 #87; A2 #92)
Mientras `Player_CharacterSensor` solapa `Active 55`:
- `vy = −5` px/tick.
- `M = 0` (estado normal, sale de rodar si lo estaba).
- `Y = 112` (misma animación de corriente ascendente/giro vertical que `Active 55` de Peak Panic).
- No cambia `vx` ni `L` directamente; no daña.

### Sonido, dibujo y base reutilizable
- Sonido: ninguno. Dibujo: ningún evento lo oculta ni lo muestra (búsqueda completa en `ev13.txt`: solo `A1 #87`; en `ev14.txt`: solo `A2 #92`).
- Base reutilizable: `port/engine/simulation/objects/gimmicks/spring.gd` o `port/levels/peak_panic/act_2/objects/water_currents.gd` (al ser solapamiento continuo sin rebote ni sonido).

---

## 9. Plataforma inclinable (`specialplatform`)

Solo existe en el **Acto 2** (no hay instancias ni eventos en A1).

### Ids y posiciones
- **Acto 2** (`82×23`, `L1`, `q[15]` plataforma atravesable por abajo, 18 dentro): `153:(7624,422)`, `154:(7476,424)`, `288:(4828,795)`, `289:(4968,795)`, `319:(5833,1000)`, `320:(5973,1000)`, `463:(4686,1530)`, `480:(4685,1625)`, `587:(12436,1863)`, `605:(12437,1943)`, `631:(11469,2005)`, `632:(11772,2007)`, `633:(11909,2007)`, `640:(12436,2031)`, `660:(11468,2093)`, `684:(12163,2186)`, `701:(11138,2244)`, `740:(11137,2332)`.

### Estados y variables
Eventos: A2 #68–#89.
- `A` = ángulo en grados (tope `−90` a `+90`).
- `B` = velocidad angular en °/tick (tope `−3` a `+3`).
- Banderas: `1` = centrarse/recuperar equilibrio; `2` = inclinación suave izq. (`−0.05`); `3` = inclinación suave der. (`+0.05`); `4` = inclinación fuerte izq. (`−0.1`); `5` = inclinación fuerte der. (`+0.1`).

### Activación y movimiento tick a tick
1. **Impulso al aterrizar** (`Player_SensorPlatform` encima, `vy > 0`, `L == 0`; pone flag 2 on, flags 1 y 3 off):
   - Si `dx = plat.x − player.x ≥ +15`: `B = +5` (A2 #68).
   - Si `dx ≤ −15`: `B = −5` (A2 #69).
   - Si `+5 < dx < +15`: `B = +3` (A2 #70).
   - Si `−15 < dx < −5`: `B = −3` (A2 #71).
2. **Peso estando encima** (`L == 1`, `BottomBig` encima):
   - `dx ≥ +20` → flag 5 on (A2 #72).
   - `dx ≤ −20` → flag 4 on (A2 #73).
   - `+5 < dx < +20` → flag 3 on (A2 #74).
   - `−20 < dx < −5` → flag 2 on (A2 #75).
   - `−5 < dx < +5` → flag 1 on (A2 #76).
3. **Sin jugador encima** (`!BottomBig` o `L == 0`): flag 1 on, flags 2–5 off (A2 #77–#78).
4. **Actualización de `B`**:
   - Flag 1 (retorno): si `A < −2` y `B < 3`, `B += 0.1` (A2 #79); si `A > +2` y `B > −3`, `B −= 0.1` (A2 #80); si `−2 < A < +2`, fija `A = 0` y `B = 0` (A2 #81).
   - Flag 4: si `B > −3`, `B −= 0.1` (A2 #82). Flag 5: si `B < 3`, `B += 0.1` (A2 #83).
   - Flag 2: si `B > −3`, `B −= 0.05` (A2 #84). Flag 3: si `B < 3`, `B += 0.05` (A2 #85).
5. **Integración y tope de ángulo**:
   - Si `−90 < A < 90`: `A += B` (A2 #86).
   - Si `A ≥ 90` y `!BottomBig`: `A −= 1` (A2 #88). Si `A ≤ −90` y `!BottomBig`: `A += 1` (A2 #89).
   - Aplica la rotación visual cada tick (`code=88`, A2 #87).

### Efecto en el jugador, sonido y dibujo
- Plataforma atravesable por abajo (`Q15`) que gira bajo el peso del jugador. No daña; no cambia `vx`/`vy` por evento directo (el propio ángulo de colisión depende de si el port inclina su superficie). **SIN CONFIRMAR** el signo visual exacto de la rotación `code=88` en Fusion (sentido horario/antihorario).
- Sonido: ninguno. Capa `L1`.

### Base reutilizable
- Nuevo (`port/levels/wood_works/act_2/objects/`), extendiendo `SolidObject`.

---

## 10. Ascensor de agua (`liftchamber`)

Solo existe en el **Acto 2** (no hay instancias ni eventos en A1).

### Ids y posiciones
- **Acto 2** (`117×23`, `L1`, `q[14]` sólida, 2 dentro): `759:(10155,2446)`, `760:(10271,2446)`.

### Activación y movimiento tick a tick
Eventos: A2 #6–#8, #189–#190, #2119.
- Empieza quieto en `y = 2446`.
- Cuando `waterrise` activa flag 1 (`player.x > waterrise.x + 50`), mientras `player.x < 10800`, `waterlower` esté off y `Master_Level.B > 739`:
  - Sube **1 px/tick** (`y −= 1`), a la vez que baja `Master_Level.B` en 1 (sube el agua) (A2 #7).
  - Mientras `liftchamber.y > 780` y `waterrise.A < 60`, suma `waterrise.A += 2` (A2 #6); cuando `liftchamber.y ≤ 780` y `waterrise.A > 0`, resta `waterrise.A −= 2` (A2 #8). Ese valor desplaza verticalmente la cámara en A2 #2119 (`− waterrise.A`).
- Si `player.x > 10800`, fija `waterrise.A = 0` (A2 #291).

### Efecto en el jugador, sonido y dibujo
- **Sólida** (`Q14`).
- **Aplastamiento (muerte):** si `BottomBig` toca `liftchamber` y `TopBig` solapa terreno (`code=-23`), pone `R = 2` (muerte instantánea, A2 #189).
- **Polvo de contacto:** si un `Q98` (`razorleft`, `razorright`, `Active 90`, `Active 106`, `Active 108`) está sobre el agua (`y < Master_Level.B`) y solapa `liftchamber`, genera `Effects_Dust01` (A2 #190).
- Sonido: ninguno. Capa `L1`.

### Base reutilizable
- `port/engine/simulation/objects/solid_object.gd` (`SolidObject`) + lógica de nivel de agua (`water_level.gd`).

---

## 11. Tubos (`tubeupleft`, `tubeupleft 2`, `tubeupleft 3`)

Solo existen en el **Acto 2** (no hay instancias ni eventos en A1).

### Ids y posiciones
Todas en `L1`.
- `tubeupleft` (`244×134`, `q[14, 61]`, 1 dentro): `227:(2593,634)`.
- `tubeupleft 2` (`329×642`, `q[14, 61]`, 2 dentro): `143:(2511,366)`, `272:(2512,750)`.
- `tubeupleft 3` (`166×406`, `q[14, 61, 17]`, 2 dentro): `413:(6858,1295)`, `563:(6861,1824)`.
- *(También están en `Q61` los objetos `Active 63`, `Active 71` y `Active 72` en A2; **SIN CONFIRMAR** sus posiciones y función visual sin leer sus eventos propios.)*

### Estados y reglas (A2 #140–#145, #2735–#2736)
- Al inicio se oculta todo `Q61` (`code=26`, A2 #145).
- En el aire (`L == 0`): activa flag 0 (atravesable) en `tubeupleft`, `tubeupleft 2` y `Q61` (A2 #140), y mueve `Q61` a la capa 1 (A2 #2735).
- En el suelo (`L == 1`): desactiva flag 0 (sólido) en `tubeupleft`, `tubeupleft 2` y `Q61` (A2 #141), y mueve `Q61` a la capa 2 (A2 #2736).
- **Forzar bola (`M = 6`):** si el jugador está en el suelo (`L == 1`) con `BottomBig` solapando `Q61`:
  - Si `N != 0` (cuesta/pared): pone `M = 6` (rodar, A2 #142).
  - Si `N == 0` y `vx > 2`: pone `M = 6` (A2 #143).
  - Si `N == 0` y `vx ≤ 2`: pone flag 0 on en `Q61` (atravesable si va lento en llano, A2 #144).

### Sonido, dibujo y base reutilizable
- Sonido: ninguno. Sin daño.
- Base reutilizable: `port/engine/simulation/objects/gimmicks/roll_tunnel.gd` (revisar compatibilidad con `N != 0` y flag 0 dinámico).

### La boca del primer tobogán (A548)
- **Síntoma:** al salir por arriba, ya entre las hojas (cresta en x 2746, y ~420), el jugador chocaba como con una pared.
- **Causa:** a la derecha de la cresta, la máscara de `tubeupleft 2` (imagen 1914) tiene una tapa de 28 px con corte recto. Al convertirla en celdas era suelo, así que los sensores doblaban el borde y bajaban por el corte.
- **Original:** ningún evento del tubo (A2 #140–#145, #2735–#2736) sostiene ni lanza al jugador arriba; solo cambian la solidez y lo hacen rodar. Deducimos que sale al aire al acabarse la cara.
- **Port:** `curved_tube.gd` quita de las celdas la boca: desde la cresta hacia la derecha, dos tiles de alto. Tampoco cuenta como arista para el ángulo. El sensor de rodar sigue usando la máscara dibujada.
- El tobogán doble (`tubeupleft 3`, solo capa A) no se recorta: ya soltaba bien y sus recorridos quedan idénticos.

### Caída con poca velocidad (A564)
- **Decisión (Zuy, 2026-12-30):** cambio intencional respecto al original. Quien pierde velocidad subiendo dentro del tubo y se despega sin saltar rueda de vuelta por la madera en vez de atravesarla.
- `curved_tube.gd` guarda por jugador el último ángulo y `gsp` mientras está en el suelo sobre una pieza. Si en el tick siguiente `SlopeRepel` lo suelta (`!grounded` con `move_lock > 0`, sin saltar, herirse ni morir), lo devuelve a `grounded` con ese ángulo, `gsp = -signi(last_gsp) * SLOPE_REPEL_MIN_SPEED` y `move_lock = 0`, manteniendo el tubo sólido.
- El registro se borra al aplicar la vuelta, saltar, herirse, morir, salir del suelo sobre el tubo, entrar en la rama lenta en llano o retirarse del nivel.

---

## 12. `waterrise` y `waterlower`

Ambos `49×96`, `L1`, `q[]`, `objects:trigger`.

### Ids y posiciones
- **Acto 1**:
  - `waterrise` (1 dentro): `712:(6078,1775)`.
  - `waterlower` (1 dentro): `278:(7358,608)`.
- **Acto 2**:
  - `waterrise` (1 dentro): `742:(10204,2337)`.
  - `waterlower` (0 dentro, 1 fuera): `60:(11417,-117)`.

### Reglas y diferencias (A1 #4–#6, #1603–#1604; A2 #5–#9, #291, #1780–#1781)
- **Acto 1:**
  - Inicio (`waterrise` flag 1 off y `waterlower` flag 1 off): `Master_Level.B = 1907` (A1 #6).
  - `waterrise`: se activa al **tocarla** (`Player` solapa `waterrise`, A1 #1604). Pone flag 1 on, muestra `Active 86` y apaga flag 0 de `Active 86`. Baja `Master_Level.B` en `1` px/tick hasta `1200` (A1 #5).
  - `waterlower`: se activa al rebasarla (`waterlower.x < player.x − 50`, A1 #1603). Fija `Master_Level.B = 2142` al instante (A1 #4).
- **Acto 2:**
  - Inicio (`player.x < 10800`, ambas flags off): `Master_Level.B = 2455` (A2 #9).
  - `waterrise`: se activa al rebasarla (`waterrise.x < player.x − 50`, A2 #1781). Mientras `player.x < 10800`, sube el agua y `liftchamber` a `1` px/tick hasta `Master_Level.B = 739` (A2 #7). Su var `A` desplaza la cámara hacia arriba (ver sección 10). Con `player.x > 10800`, `A = 0` (A2 #291).
  - `waterlower`: se activa al rebasarla (`waterlower.x < player.x − 50`, A2 #1780). Si `player.x < 10800` y `Active 64` tiene flag 0 off, fija `Master_Level.B = 2455` (A2 #5).
- **Defectos:** en A2 `waterlower` está fuera del frame (`11417, −117`) y exige `x < 10800` en A2 #5 tras activarse con `x > 11467` (solo actuaría volviendo atrás; ya listado en `wood-works.md`). Además, el modo de activación de `waterrise` difiere (solapamiento en A1 vs. cruce `x − 50` en A2).

### Sonido, dibujo y base reutilizable
- Sin sonido. Marcadores invisibles en el port (**SIN CONFIRMAR** si el `.mfa` los oculta en algún evento común).
- Base reutilizable: `port/engine/simulation/water/water_level.gd`.

---

## 13. `Active 86`, `Active 88`–`91`, `Active 93` y `Active 94` (y pares `Active 14`/`60`)

Todos en `L1` (salvo `Active 93`/`94` de A1 que aparecen en `L0, L1` en `inventory.txt`).

### Ids y posiciones
- **`Active 86`**:
  - A1 (`66×237`, `q[14]`, `objects:scenery`, 4 dentro + 1 fuera): `64:(6382,6)`, `117:(6382,239)`, `210:(6382,475)`, `344:(6382,712)`. Fuera: `19:(6382,-226)`.
  - A2 (`16×105`, `q[]`, 0 dentro + 1 fuera): `31:(5778,-242)` — **resto de Peak Panic**, sin eventos en A2.
- **`Active 88`** (`64×64`, cabeza oscilante que daña):
  - A1 (2 dentro + 1 fuera): `227:(14369,498)`, `228:(14087,499)`. Fuera: `10:(1327,-337)`.
  - A2 (0 dentro + 1 fuera): `27:(9319,-261)`.
- **`Active 89`** (`11×108`, barra de `Active 88`):
  - A1 (2 dentro + 1 fuera): `186:(14087,397)`, `187:(14369,397)`. Fuera: `8:(1328,-438)`.
  - A2 (0 dentro + 1 fuera): `14:(9320,-362)`.
- **`Active 90`** (`64×64`, cabeza oscilante en fase opuesta que daña):
  - A1 (0 dentro + 1 fuera): `21:(1938,-191)`.
  - A2 (`q[98]`, 4 dentro + 1 fuera): `360:(10273,1129)`, `391:(10273,1227)`, `613:(10270,1972)`, `648:(10270,2068)`. Fuera: `42:(9449,-191)`.
- **`Active 91`** (`11×108`, barra de `Active 90`):
  - A1 (0 dentro + 1 fuera): `26:(1970,-152)`.
  - A2 (2 dentro + 1 fuera): `358:(10273,1125)`, `611:(10270,1967)`. Fuera: `22:(9450,-293)`.
- **`Active 93` y `Active 94`**: **son objetos distintos en cada acto**:
  - A1 (`5×15` y `11×18`, `q[66]`, `skipped:runtime_effect`, 2/2 en `act1.json` no exportados con coords): piezas del jefe final.
  - A2 (`64×64`, `objects:hazard`, 0 dentro + 1 fuera cada una): `Active 93` `41:(10196,-201)`, `Active 94` `39:(10379,-204)`.
- **Pares relacionados `Active 14` y `Active 60`** (`49×96`, `q[14, 16]` plataformas sólidas móviles):
  - A1: `Active 14` (5 dentro): `525:(5506,1287)`, `719:(5667,1790)`, `732:(6453,1813)`, `805:(3400,2085)`, `821:(13037,2243)`. `Active 60` (3 dentro): `526:(5604,1287)`, `720:(5765,1790)`, `806:(3498,2085)`.
  - A2: `Active 14` (2 dentro): `208:(11255,564)`, `250:(11029,687)`. `Active 60` (0 dentro + 1 fuera): `57:(2307,-129)`.

### Comportamiento tick a tick y efecto en el jugador
- **`Active 86`** (solo A1): al inicio se oculta (`code=26`) y se activa flag 0 (no sólida, A1 #1602). Cuando el jugador toca `waterrise`, se muestra (`code=27`) y se desactiva flag 0 (pasa a ser muro/plataforma sólida `Q14`, A1 #1604). No se mueve ni daña.
- **`Active 88`–`91`, `Active 14`, `Active 60`** (A1 #1602, #1607; A2 #1779, #1784):
  - Al inicio guardan `A = y0` y ponen `Active 88.C = 50`.
  - Cada tick incrementan su fase `B = (B + 1) mod 360` y posicionan:
    - `Active 14`: `y = A + cos(B°) × 30` (sólida `Q14`, sin daño).
    - `Active 60`: `y = A − cos(B°) × 30` (sólida `Q14`, sin daño).
    - `Active 88` y `Active 89`: `y = A + cos(B°) × Active88.C` (`±50 px`).
    - `Active 90` y `Active 91`: `y = A − cos(B°) × Active88.C` (`±50 px`).
  - **Daño:** `Active 88` (A1 #1891; A2 #2072) y `Active 90` (A1 #1892; A2 #2073) ponen `R = 1` si `R == 0`, `Active 64.O > 0` (jefe final vivo) y `Player_CharacterSensor` los toca. `Active 89` y `Active 91` no dañan.
  - **Polvo en A2 #190:** `Active 90` está en `Q98`, así que emite `Effects_Dust01` cuando toca `liftchamber` sobre el agua.
- **`Active 93` y `Active 94`**:
  - En A1: solo se destruyen al inicio del acto (A1 #2142) y al morir el jefe Eggman en `P == 120` (A1 #2206).
  - En A2 (A2 #298–#301): guardan `A = y0`, incrementan `B = (B + 1) mod 360` y oscilan `Active 93`: `y = A + cos(B°) × 32`, `Active 94`: `y = A − cos(B°) × 32`. Si `R == 0` y `Player_CharacterSensor` las toca, ponen `R = 1`.

### Defectos y diferencias entre actos
- `Active 86` en A2 es un resto de Peak Panic fuera del frame (no portar).
- `Active 90` y `Active 91` en A2 dependen de `Active 88.C` aunque `Active 88` esté fuera del frame (funciona solo porque A2 #1779 inicializa la plantilla fuera del frame).
- `Active 93` y `Active 94` en A2 tienen lógica completa de peligro oscilante pero sus únicas instancias están fuera del frame (`y = −201/−204`): no alcanzan el área jugable.

### Base reutilizable
- `Active 86`: `port/engine/simulation/objects/solid_object.gd` (`SolidObject`, activable por señal de `water_level.gd`).
- `Active 14`/`60`: `port/engine/simulation/objects/solid_object.gd` (`SolidObject` con oscilación vertical).
- `Active 88`–`91` y `Active 93`/`94` (A2): `port/levels/peak_panic/act_1/objects/oscillating_spikes.gd`.
