# Cosmic Chasm: mecanismos uno por uno (T455 / A462)

Guía general de los actos: `docs/eventos/cosmic-chasm.md` (en `tarea/T444` si aún no está en esta rama). Unidades, conversiones y criterio de constantes en px/tick y ticks: ver `docs/eventos/peak-panic.md`, «Cómo leer los datos».

Convenciones de este documento:
- `A1 #n` = evento `#n` de `.scratch/cc/ev19.txt` (frame 19, Acto 1, `15000 × 2000`).
- `A2 #n` = evento `#n` de `.scratch/cc/ev20.txt` (frame 20, Acto 2, `15000 × 2000`).
- Ids y posiciones salen de `.scratch/cc/frame19.json` y `frame20.json` (`id` = índice en `instances`). «Dentro» = `0 ≤ x ≤ 15000` y `0 ≤ y ≤ 2000`.
- Variables del jugador: `vx`/`vy` = `Player_MovementValues` B y G; `x`/`y` = X e Y; `L` = en suelo (1 sí, 0 no); `M` = estado; `R` = daño (1 golpe, 2 muerte); `S` = levitación láser; `Z` = bloqueo de sensor lateral / ataque; `Y` (`Player_Others`) = animación; Super = `Player_Others` A = 1; personaje = `G(1:B)` (0 Sonic, 1 Tails, 2 Knuckles).
- Banderas en objetos: `code=-25` (on), `code=-24` (off), `code=35` (poner on), `code=36` (poner off).
- Orden de dibujo y visibilidad en Fusion: `code=24` = destruir, `code=26` = ocultar, `code=27` = mostrar, `code=39` = semitransparencia (`0` opaco, `64` medio, `128` invisible), `code=57` = al frente de su capa, `code=58` = al fondo de su capa, `code=59` = detrás de otro objeto, `code=61 [n]` = mover a la capa `n` (1-indexed).
- Los jefes (`Active 64`, `ffboss` y subpiezas `Active 91`–`131`) van en otra guía; aquí solo se citan donde tocan mecanismos compartidos (`Mirage Values`, `laserleft`/`laserright`, `glowthing`).
- Todo lo que no sale explícitamente de `ev19.txt`, `ev20.txt`, `frame19.json` o `frame20.json` se marca **SIN CONFIRMAR**.

---

## 1. Cristales interruptores y láseres (`SwitchCrystalA*`, `switchAlaser*`, `switchBlaser*`, `upcrystal`)

### Ids y posiciones
- **Acto 1**:
  - `SwitchCrystalA` (`h=3116`, 4 img, 1 dentro): `1233:(90,1156,L1)`.
  - `SwitchCrystalA 2` (`h=3120`, 4 img, 1 dentro): `1236:(290,1156,L1)`.
  - `SwitchCrystalA 3` (`h=3153`, 4 img, 8 dentro, **sin eventos**, extremo izq. de `floatlaserH`): `1234:(520,1689,L1)`, `1512:(1846,908,L1)`, `1515:(1846,1363,L1)`, `1595:(3244,617,L1)`, `1618:(5295,1256,L1)`, `1642:(7372,1312,L1)`, `1731:(9636,793,L1)`, `1809:(2163,367,L1)`.
  - `SwitchCrystalA 4` (`h=3070`, 4 img, 8 dentro, **sin eventos**, extremo der. de `floatlaserH`): `1235:(801,1691,L1)`, `1513:(2127,910,L1)`, `1516:(2127,1365,L1)`, `1596:(3523,619,L1)`, `1619:(5576,1258,L1)`, `1643:(7653,1314,L1)`, `1732:(9917,793,L1)`, `1810:(2444,369,L1)`.
  - `SwitchCrystalA 5` (`h=3036`, 4 img, 5 dentro, **sin eventos**, extremo sup. de `floatlaserV`): `1589:(3838,1500,L1)`, `1591:(4046,1531,L1)`, `1694:(8473,552,L1)`, `1697:(8654,607,L1)`, `1802:(2096,20,L1)`.
  - `SwitchCrystalA 6` (`h=3093`, 4 img, 5 dentro, **sin eventos**, extremo inf. de `floatlaserV`): `1590:(3836,1772,L1)`, `1592:(4044,1802,L1)`, `1695:(8471,824,L1)`, `1698:(8652,880,L1)`, `1803:(2094,294,L1)`.
  - `SwitchCrystalA 7` (`h=3087`, 4 img, 1 dentro): `1620:(6048,1413,L1)`.
  - `SwitchCrystalA 8` (`h=3046`, 4 img, 1 dentro): `1716:(9942,1435,L1)`.
  - `SwitchCrystalA 9` (`h=3107`, 4 img, 1 dentro): `1725:(9565,1076,L1)`.
  - `SwitchCrystalA bossr` (`h=3118`, 4 img, 1 dentro): `1733:(10439,720,L1)`.
  - `switchA` (`h=3109`, 0 dentro, 1 fuera): `1476:(-347,879,L1)`.
  - `switchB` (`h=3111`, 0 dentro, 1 fuera): `1477:(-352,843,L1)`.
  - `switchAlaser` (`h=3123`, 2 img, 1 dentro): `85:(90,957,L0)`.
  - `switchAlaser 2` (`h=3030`, 2 img, 1 dentro): `91:(6048,1212,L0)`.
  - `switchBlaser` (`h=3127`, 2 img, 1 dentro): `86:(290,959,L0)`.
  - `switchBlaser 2` (`h=3050`, 2 img, 1 dentro): `27:(9942,1236,L0)`.
  - `switchBlaser 3` (`h=3104`, 2 img, 1 dentro): `25:(9565,878,L0)`.
  - `switchBlaser bossr` (`h=3121`, 2 img, 1 dentro): `24:(10439,229,L0)`.
- **Acto 2**:
  - `SwitchCrystalA` (0 dentro, 1 fuera): `1491:(-332,1737,L1)`.
  - `SwitchCrystalA 2` (0 dentro, 1 fuera): `1492:(-132,1737,L1)`.
  - `SwitchCrystalA 3` (6 dentro, **sin eventos**): `1729:(1592,1446,L1)`, `1751:(2736,669,L1)`, `1858:(2024,1282,L1)`, `2044:(7957,1249,L1)`, `2157:(2864,269,L1)`, `2241:(10637,814,L1)`.
  - `SwitchCrystalA 4` (6 dentro, **sin eventos**): `1730:(1873,1448,L1)`, `1752:(3015,671,L1)`, `1859:(2305,1284,L1)`, `2045:(8235,1251,L1)`, `2158:(3143,271,L1)`, `2242:(10915,816,L1)`.
  - `SwitchCrystalA 6` (3 dentro, **sin eventos**): `1774:(8038,787,L1)`, `2029:(8176,991,L1)`, `2354:(11526,248,L1)`.
  - `SwitchCrystalA 10` (`h=3238`, 4 img, 2 dentro + 1 fuera, **sin eventos**, extremo sup. de `floatlaserV`): `1775:(8039,512,L1)`, `2030:(8177,712,L1)`. Fuera: `2355:(11527,-31,L1)`.
  - `SwitchCrystalA 7` (0 dentro, 1 fuera): `1765:(5714,-315,L1)`.
  - `SwitchCrystalA 8` (0 dentro, 1 fuera): `1781:(9824,2381,L1)`.
  - `SwitchCrystalA 9` (0 dentro, 1 fuera): `1785:(9498,-49,L1)`.
  - `SwitchCrystalA bossr` (0 dentro, 1 fuera): `1790:(15139,965,L1)`.
  - `switchAlaser` (0 dentro, 1 fuera): `85:(-332,1537,L0)`.
  - `switchAlaser 2` (0 dentro, 1 fuera): `91:(5717,-534,L0)`.
  - `switchBlaser` (0 dentro, 1 fuera): `86:(-132,1539,L0)`.
  - `switchBlaser 2` (0 dentro, 1 fuera): `29:(9824,2182,L0)`.
  - `switchBlaser 3` (0 dentro, 1 fuera): `28:(9498,-247,L0)`.
  - `switchBlaser bossr` (0 dentro, 1 fuera): `27:(15139,474,L0)`.
  - `switchBlaser 4` (`h=3329`, 2 img, 2 dentro): `23:(11523,561,L0)`, `154:(8864,364,L0)`.
  - `switchBlaser 5` (`h=3177`, 2 img, 1 dentro + 1 fuera): `153:(11807,617,L0)`. Fuera: `22:(4347,-70,L0)`.
  - `upcrystal` (`h=3254`, 4 img, 4 dentro): `2269:(11524,793,L1)`, `2275:(11807,894,L1)`, `2283:(4346,208,L1)`, `2306:(8864,599,L1)`.
  - Sensores de `switchBlaser 4`/`5` (solo A2):
    - `Active 75` (2 dentro): `2270:(11523,716,L1)`, `2307:(8863,522,L1)`, `2311:(8863,456,L1)`.
    - `Active 128` (3 dentro + 1 fuera): `2271:(11807,821,L1)`, `2276:(11807,664,L1)`, `2281:(4346,135,L1)`. Fuera: `2282:(4346,-22,L1)`.

### Estados y variables
- Cada `SwitchCrystalA` activo (`SwitchCrystalA`, `2`, `7`, `8`, `9`, `bossr`) usa banderas:
  - Bandera `1` = pulsado ahora mismo (jugador o cualquier clon temporal solapa el cristal). Se apaga cuando ninguno lo solapa (A1 #142–#149, #153–#160, #173, #184, #195, #207).
  - Bandera `2` = enclavado (solo en el par `SwitchCrystalA` + `SwitchCrystalA 2`).
- `Active 2` (plataforma móvil ligada a `SwitchCrystalA 8`): `A` = desplazamiento acumulado en `[0, 260]` px; `B` = Y inicial (**SIN CONFIRMAR** dónde se inicializa `B`).

### Activación y reglas tick a tick
- **Par `SwitchCrystalA` + `SwitchCrystalA 2`** (A1 #142–#166; A2 #333–#336):
  - Mientras bandera 1 está on (y 2 off) o bandera 2 on: muestra `switchAlaser`/`switchBlaser` y pasa a `animation(1)` (A1 #150–#151, #161–#162). Cuando ambas están off: oculta el láser y `animation(0)` (A1 #152, #163; A2 #333).
  - Al activarse bandera 1 (sin 2) suena `WarpRing` una sola vez (A1 #164–#165; A2 #334–#335).
  - Cuando **ambos** tienen bandera 1 on (un clon pisa uno y el jugador el otro): suena `54`, enclava bandera 2 en ambos y crea `RedSpring_Up 2` en `(189, 1166)` (A1 #166) o `(189, 1168)` (A2 #336).
- **`SwitchCrystalA 7`** (A1 #173–#177; A2 #343–#347):
  - Bandera 1 on: `animation(1)`, muestra `switchAlaser 2`, muestra y desbloquea (bandera 0 off) `YellowSpring_Up 2` y `Monitor_Spring [Red]` (A1 #175; A2 #345), suena `WarpRing` (A1 #177; A2 #347).
  - Bandera 1 off: `animation(0)`, oculta láser, oculta y bloquea (bandera 0 on) `YellowSpring_Up 2` y `Monitor_Spring [Red]` (A1 #176; A2 #346).
- **`SwitchCrystalA 8`** (A1 #184–#188, #211–#212; A2 #354–#358, #381–#382):
  - Bandera 1 on: `animation(1)`, muestra `switchBlaser 2`, muestra y desbloquea `Monitor_1up 2`, suena `WarpRing` (A1 #186, #188; A2 #356, #358).
  - Bandera 1 off: `animation(0)`, oculta láser y bloquea/oculta `Monitor_1up 2` (A1 #187; A2 #357).
  - `Active 2`: mientras bandera 1 on y `A < 260`, `A += 1` y `y -= 1 px/tick`; si off y `A > 0`, `A -= 1` y `y += 1 px/tick` (A1 #211–#212; A2 #381–#382).
- **`SwitchCrystalA 9`** (A1 #195–#199; A2 #365–#369):
  - Bandera 1 on: `animation(1)`, muestra `switchBlaser 3`, muestra y desbloquea `Active 8` y `RedSpring_Up 3` (A1 #197; A2 #367), suena `WarpRing` (A1 #199; A2 #369).
  - Bandera 1 off: `animation(0)`, oculta todo y pone bandera 0 on (A1 #198; A2 #368).
- **`SwitchCrystalA bossr`** (A1 #200–#209; A2 #376–#380):
  - En A1, con `Active 64.O > 0` y bandera 1 on: `animation(1)`, muestra `switchBlaser bossr`, `Active 64` y `Boss Cannon L` (A1 #208). Si off: oculta los tres (A1 #209).
  - En A2, solo muestra/oculta `switchBlaser bossr` (A2 #378–#379), suena `WarpRing` (A2 #380).
- **`upcrystal`, `switchBlaser 4` y `switchBlaser 5`** (solo A2 #70–#77):
  - El jugador solapa `Active 75`: `switchBlaser 4` pasa a capa 2 (`code=61 [2]`), detrás de `Hazard_Spikes_Up 5` y `upcrystal` (`code=59`), y se muestra (`code=27`, A2 #74). Si no lo solapa: capa 1 y oculto (A2 #75).
  - El jugador solapa `Active 128`: `switchBlaser 5` pasa a capa 2, detrás de `Hazard_Spikes_Up 3` y `upcrystal`, y se muestra (A2 #76). Si no lo solapa: capa 1 y oculto (A2 #77).
  - Sonido: `Sound_Teleport` mientras está visible tras 1 s (`A2 #70–#71`); se detiene al ocultarse (`A2 #72–#73`).
- **`SwitchCrystalA 3`, `4`, `5`, `6`, `10`**: sin eventos en ninguno de los actos; son terminales decorativos colocados en los extremos de `floatlaserH` (`3`/`4`) y `floatlaserV` (`5`/`6` en A1, `10`/`6` en A2).

### Efecto en el jugador
- Ningún cristal cambia directamente `vx`, `vy`, `M`, `L` ni `Y`, ni daña. El efecto ocurre a través de los objetos que revelan/mueven (`YellowSpring_Up 2`, `RedSpring_Up 2`/`3`, `Monitor_1up 2`, `Monitor_Spring [Red]`, `Active 2`, `Active 8`, `Active 64`).
- Efecto de daño de `switchBlaser 4`/`5` (si son haz de empuje o peligro): **SIN CONFIRMAR** (no aparecen en eventos de daño fuera de A2 #70–#77).

### Diferencias y defectos entre actos
- **Defecto en A2:** `SwitchCrystalA`, `2`, `7`, `8`, `9`, `bossr` y sus láseres (`switchAlaser`, `switchAlaser 2`, `switchBlaser`, `switchBlaser 2`, `switchBlaser 3`, `switchBlaser bossr`) están **fuera del frame** (restos de A1, junto con `RedSpring_Up 3`, `YellowSpring_Up 2`, `Active 8` y `Monitor_Spring [Red]`). No portar en A2 salvo que se recolocaran.
- `switchA` y `switchB` están fuera del frame y tienen 0 eventos en ambos actos (muertos).
- En A1 #208–#209 el cristal `bossr` también oculta/muestra `Active 64` y `Boss Cannon L`, mientras que A2 #378–#379 no.

### Sonido y dibujo
- Sonidos: `WarpRing` (cristal encendido), `54` (par enclavado), `Sound_Teleport` (`switchBlaser 4`/`5` en A2).
- Dibujo: cristales en `L1` (4 imágenes, `animation(0)` reposo / `animation(1)` activo); láseres `switchAlaser*`/`switchBlaser*` en `L0`, salvo `switchBlaser 4`/`5` que alternan entre `L1` (oculto) y `L2` detrás de pinchos/`upcrystal` (visible).

### Base reutilizable
- Nuevo. Los cristales de contacto se apoyan en `port/engine/simulation/objects/solid_object.gd` o detector de solapamiento de `ZoneObject`; los láseres no portan lógica de `spikes.gd` hasta confirmar daño de `switchBlaser 4`/`5`.

---

## 2. Láseres de levitación (`floatlaserH`, `floatlaserV`, `CosmicValues`)

### Ids y posiciones
- **Acto 1**:
  - `floatlaserH` (`h=3143`, 2 img, 8 dentro): `1232:(803,1690,L1)`, `1511:(2129,909,L1)`, `1514:(2129,1364,L1)`, `1594:(3527,618,L1)`, `1617:(5578,1257,L1)`, `1641:(7655,1313,L1)`, `1730:(9919,792,L1)`, `1808:(2446,368,L1)`.
  - `floatlaserV` (`h=3078`, 2 img, 5 dentro): `1227:(3836,1782,L1)`, `1330:(4044,1813,L1)`, `1693:(8471,834,L1)`, `1696:(8652,889,L1)`, `1801:(2094,304,L1)`.
  - `CosmicValues` (`h=3137`, controlador, 0 dentro + 1 fuera): `2481:(-68,-47,L4)`.
- **Acto 2**:
  - `floatlaserH` (6 dentro): `1728:(1875,1447,L1)`, `1750:(3019,670,L1)`, `1857:(2307,1283,L1)`, `2043:(8240,1250,L1)`, `2156:(3147,270,L1)`, `2240:(10920,815,L1)`.
  - `floatlaserV` (3 dentro): `1773:(8038,796,L1)`, `2028:(8176,1001,L1)`, `2353:(11526,258,L1)`.
  - `CosmicValues` (0 dentro + 1 fuera): `3012:(-67,-148,L4)`.

### Estados y variables
Resumen de `CosmicValues` (detalle completo de la física en `docs/eventos/cosmic-chasm.md`, §2):
- `A`: `1` mientras está en `floatlaserH`.
- `B`: enfriamiento tras soltarse (`15` ticks, decrece 1/tick).
- `C`: `1` mientras está en `floatlaserV`.
- `D`: auxiliar (limpiado a `0` al recibir daño, A1 #714; A2 #878).

### Activación, efecto y dibujo
- A1 #4 envía `floatlaserH` al fondo de su capa (`code=58`).
- Eventos principales: A1 #233–#252, #772; A2 #400–#406 (`floatlaserV`), #413–#418 (`floatlaserH`), #936.
- Ver reglas exactas de frenado/atracción (`±0.3`, `±0.2` px/tick, salto `× 1.2`, `Z = 1`, `Y = 3`, `S = 1`) en `cosmic-chasm.md`, §2.
- Base: nuevo (aislar en un bloque propio de la zona).

---

## 3. Plataformas alternantes (`Platform1`, `Platform2`)

### Ids y posiciones
- **Acto 1**:
  - `Platform1` (`h=3160`, 1 img, 4 dentro): `1572:(2982,1631,L1)`, `1574:(2982,1779,L1)`, `1597:(4642,1031,L1)`, `1598:(4642,1219,L1)`.
  - `Platform2` (`h=3161`, 1 img, 2 dentro): `1573:(2982,1704,L1)`, `1599:(4642,1128,L1)`.
  - Nota de disposición: en ambos grupos `Platform2` queda centrada verticalmente entre dos `Platform1` (`x = 2982`, `y = 1631 / 1704 / 1779`; y `x = 4642`, `y = 1031 / 1128 / 1219`).
- **Acto 2**:
  - `Platform1` (1 dentro): `1753:(4513,867,L1)`.
  - `Platform2` (0 dentro, 1 fuera): `1754:(4832,-351,L1)`.

### Estados y variables
- `A`: contador cíclico en ticks (`0..121`).
- `B`: coeficiente de semitransparencia (`code=39`), en rango **`0..64`** (`0` = totalmente opaca, `64` = semitransparente al 50%, alfa `(128 - 64) / 128 = 0.5`).
- Bandera `0`: controla si la plataforma se está desvaneciendo (`on`) o apareciendo (`off`).

### Movimiento y ciclo tick a tick
Eventos idénticos en ambos actos (A1 #97–#105; A2 #267–#275). **No se mueven espacialmente**; alternan fase y transparencia:
1. Cada tick (A1 #97; A2 #267): `A += 1` y se aplica `semitransparencia = B` (`code=39`) tanto a `Platform1` como a `Platform2`.
2. **`Platform1`** (A1 #98–#101; A2 #268–#271):
   - `A > 60`: bandera `0` **off** (A1 #98; A2 #268).
   - `A > 120`: bandera `0` **on** y `A = 0` (A1 #99; A2 #269).
   - Bandera `0` off y `B > 0`: `B -= 4` (tarda 16 ticks en pasar de `64` a `0`, volviéndose opaca; A1 #100; A2 #270).
   - Bandera `0` on y `B < 64`: `B += 4` (tarda 16 ticks en pasar de `0` a `64`, desvaneciéndose; A1 #101; A2 #271).
3. **`Platform2`** (A1 #102–#105; A2 #272–#275, **fase opuesta**):
   - `A > 60`: bandera `0` **on** (A1 #102; A2 #272).
   - `A > 120`: `A = 0` y bandera `0` **off** (A1 #103; A2 #273).
   - Bandera `0` off y `B > 0`: `B -= 4` (A1 #104; A2 #274).
   - Bandera `0` on y `B < 64`: `B += 4` (A1 #105; A2 #275).

### Efecto en el jugador
- No hay eventos propios de colisión en `ev19.txt`/`ev20.txt`: el calificador/solidez no aparece en `frame19.json`/`frame20.json` (**SIN CONFIRMAR** el umbral exacto de `B` o bandera `0` en que se vuelve atravesable; lo habitual con `Q14`/`Q15` y bandera `0` en este motor es sólido cuando bandera `0` está off / opaca). No dañan ni alteran `vx`/`vy` directamente.

### Diferencias y defectos entre actos
- **Defecto en A2:** `Platform2` (`1754:(4832,-351)`) está fuera del mapa y solo queda una `Platform1` (`1753:(4513,867)`). No hay diferencia de lógica entre actos.

### Sonido y dibujo
- Sonido: ninguno.
- Dibujo: capa `L1`, 1 única imagen (sin cambio de animación); solo cambia su semitransparencia `B` entre `0` y `64`.

### Base reutilizable
- `port/engine/simulation/objects/solid_object.gd` (`SolidObject`) activando/desactivando solidez según la bandera `0` del ciclo de 121 ticks.

---

## 4. Plataformas verticales (`PUp`, `PD`)

### Ids y posiciones
- **Acto 1**:
  - `PUp` (`h=3158`, 1 img, 4 dentro): `1530:(2310,766,L1)`, `1565:(3899,620,L1)`, `1624:(6288,558,L1)`, `1791:(843,713,L1)`.
  - `PD` (`h=3098`, 1 img, 4 dentro): `1531:(2606,616,L1)`, `1790:(1324,1188,L1)`, `1852:(6126,392,L1)`, `1859:(8762,389,L1)`.
- **Acto 2**:
  - `PUp` (3 dentro): `1743:(3554,495,L1)`, `1865:(2267,1741,L1)`, `1874:(3224,1332,L1)`.
  - `PD` (1 dentro): `1737:(3260,842,L1)`.

### Estados y movimiento tick a tick
Eventos idénticos en ambos actos (A1 #112–#118; A2 #282–#288). Solo usan la variable `A` (contador de ciclo en ticks, `0..361`):
- Cada tick: `A += 1` (A1 #112; A2 #282).
- **`PUp`** (sube primero, recorrido vertical = **120 px**):
  - `A < 120`: `y -= 1` px/tick (A1 #113; A2 #283).
  - `120 ≤ A ≤ 180`: pausa arriba (61 ticks).
  - `180 < A < 300`: `y += 1` px/tick (A1 #114; A2 #284).
  - `300 ≤ A ≤ 360`: pausa abajo (61 ticks).
  - `A > 360`: `A = 0` (A1 #115; A2 #285).
- **`PD`** (baja primero, recorrido vertical = **120 px**):
  - `A < 120`: `y += 1` px/tick (A1 #116; A2 #286).
  - `120 ≤ A ≤ 180`: pausa abajo (61 ticks).
  - `180 < A < 300`: `y -= 1` px/tick (A1 #117; A2 #287).
  - `300 ≤ A ≤ 360`: pausa arriba (61 ticks).
  - `A > 360`: `A = 0` (A1 #118; A2 #288).

### Efecto en el jugador, sonido y dibujo
- Sin eventos propios de daño o impulso; el tipo de plataforma (`Q14`/`Q15`) no figura en `frame19.json`/`frame20.json` (**SIN CONFIRMAR** si es sólida o atravesable por abajo). Sin sonido. Capa `L1`, 1 imagen.
- **Defecto menor:** `A < 120` ocurre 119 ticks tras pasar `A += 1` (de `1` a `119`) y `180 < A < 300` ocurre 119 ticks (de `181` a `299`), por lo que el ciclo vuelve exactamente a la `y` inicial (salvo el primer tick si `A` arrancara en `0`).

### Base reutilizable
- `port/engine/simulation/objects/gimmicks/moving_block.gd` (o subclase simple con ciclo de 361 ticks).

---

## 5. Puente colapsable (`collapsebridge`, `d1`, `d2`)

### Ids y posiciones
- **Acto 1**:
  - `collapsebridge` (`h=1369`, 0 dentro, 1 fuera): `1447:(11302,-45,L1)`.
  - `d1` (`h=1397`, 1 dentro + 1 fuera): `81:(0,0,L0)`. Fuera: `1238:(3779,-119,L1)`.
  - `d2` (`h=1406`, 1 dentro + 1 fuera): `82:(0,0,L0)`. Fuera: `1237:(3783,-103,L1)`.
- **Acto 2**:
  - `collapsebridge` (0 dentro, 1 fuera): `1700:(11302,-45,L1)`.
  - `d1` (1 dentro + 1 fuera): `82:(0,0,L0)`. Fuera: `1494:(3779,-119,L1)`.
  - `d2` (1 dentro + 1 fuera): `83:(0,0,L0)`. Fuera: `1493:(3783,-103,L1)`.

### Activación y comportamiento
- Al inicio del frame se destruyen las plantillas `d1` y `d2` (A1 #2378; A2 #2732).
- Cuando `Spike` (`B > 0`) choca con `collapsebridge` (bandera 1 off): fija `Spike.B = -4`, suena `39lo` y activa banderas `0` y `1` en `collapsebridge` (A1 #2373; A2 #2727).
- Con bandera 1 on, `collapsebridge` crea 8 fragmentos en fila cada 16 px (`d1` en `0, 32, 48, 96`; `d2` en `16, 64, 80, 112`) y se destruye (A1 #2375; A2 #2729).
- **Defecto en ambos actos:** la única instancia de `collapsebridge` está fuera del mapa (`y = -45`), resto de otra zona (Peak Panic). No portar en Cosmic Chasm.
- Base: `port/levels/peak_panic/common/objects/collapsing_bridge.gd`.

---

## 6. `Mirage Beryl`, `Mirage Beryl 2`, esquirlas y `Mirage Values`

### Ids y posiciones
- **Acto 1**:
  - `Mirage Beryl` (`h=3129`, 5 img, 5 dentro): `1478:(567,1195,L1)`, `1616:(5725,1505,L1)`, `1714:(9597,1413,L1)`, `1719:(10163,1002,L1)`, `1736:(10706,698,L1)`.
  - `emerald sparkle` (`h=3100`, 5 img, 1 dentro + 1 fuera): `88:(0,0,L0)`. Fuera: `1399:(-198,-68,L1)`.
  - Nota: cada `Mirage Beryl` tiene al lado un `Active 59` (disparador de clon temporal, §7) y un `Active 55`:
    - `(567, 1195)` ↔ `Active 59` `1473:(541,1184)` / `Active 55` `1472:(497,1199)`
    - `(5725, 1505)` ↔ `Active 59` `1615:(5699,1494)` / `Active 55` `1614:(5655,1510)`
    - `(9597, 1413)` ↔ `Active 59` `1713:(9571,1402)` / `Active 55` `1712:(9527,1417)`
    - `(10163, 1002)` ↔ `Active 59` `1718:(10137,991)` / `Active 55` `1717:(10093,1007)`
    - `(10706, 698)` ↔ `Active 59` `1735:(10680,687)` / `Active 55` `1734:(10636,702)`
- **Acto 2**:
  - `Mirage Beryl` (`h=3315`, 6 img, 2 dentro — **versión del jefe A2**): `129:(0,0,L0)` (plantilla destruida al inicio en A2 #2303), `1794:(14034,636,L1)`.
  - `Mirage Beryl 2` (`h=3247`, 5 img, 3 dentro + 1 fuera — **versión flotante de escenario**): `1764:(5730,1589,L1)`, `1784:(9288,477,L1)`, `1793:(13570,718,L1)`. Fuera: `1779:(9468,2360,L1)`.
  - `Mirage Values` (`h=3255`, 1 img, controlador del jefe A2, 1 dentro): `2188:(14026,548,L1)`.
  - `M. Beryl Shard 1.` (`h=3203`, 1 img, 2 dentro): `146:(0,0,L0)`, `2203:(14653,696,L1)`.
  - `M. Beryl Shard 2` (`h=3331`, 1 img, 2 dentro): `149:(0,0,L0)`, `2204:(14691,736,L1)`.
  - `M. Beryl Shard 3` (`h=3334`, 1 img, 2 dentro): `148:(0,0,L0)`, `2205:(14660,754,L1)`.
  - `emerald sparkle` (1 dentro + 1 fuera): `88:(0,0,L0)`. Fuera: `1653:(-198,-68,L1)`.

### Estados, variables y significado de `Mirage Values`
- **`Mirage Beryl` (A1) y `Mirage Beryl 2` (A2)** (flotación de escenario):
  - `A`: `y0` guardada al inicio del acto (A1 #224; A2 #391).
  - `B`: ángulo en grados (`0..359`), `B = (B + 2) mod 360` cada tick; `y = A + cos(B°) × 3` px (A1 #225; A2 #392).
  - Cada `80 ms` (**5 ticks** estimado), si `clonetime == 0` y el cristal está a `< 180 px` en X y `< 120 px` en Y del jugador, crea `emerald sparkle` en `(-23, -34)` (A1 #226; A2 #393).
  - `emerald sparkle` sin bandera `1` se coloca en `Mirage Beryl + (Random(32) - 16, Random(32) - 16)` y activa bandera `1` (A1 #227; A2 #394). Con bandera `1`: `C += 4` (semitransparencia) y `y += 1 px/tick` (A1 #228); se destruye al superar `C > 128` (~32 ticks, A1 #229). Si `clonetime > 0`, `C += 4` (acelera desvanecimiento, A1 #230).
- **`Mirage Values`** (exclusivo del jefe de A2, **no** de los cristales de escenario):
  - `A`: contador de golpes del jefe A2 (`+= 1` al golpear `ffboss` en A2 #2369–#2372, o `Active 123` en A2 #2509). Al llegar a `A >= 12` inicia la secuencia de derrota (A2 #2333, #2342–#2343).
  - `B`: temporizador de derrota tras `A >= 12`, `+= 1` por tick (A2 #2343). Con `B > 160` fija `EvenMoreValues!.I = 1` (fin de jefe, A2 #2345).
  - `C`: velocidad de retirada vertical de `Active 64` cuando `B > 120`: `C += 0.2` px/tick hasta `3` (A2 #2344), restada a `Active 64.A` en A2 #2310.
  - **`K`**: bandera «Mirage Beryl destruida / jefe terminado». Empieza en `0` (mientras `K == 0` suena `Cosmic Chasm Act 2` en A2 #2170 y puede arrancar la música `boss` en A2 #2302). Pasa a `1` en A2 #2516 cuando la `Mirage Beryl` del jefe se rompe en esquirlas.
  - `R`: selector aleatorio de fase/fondo (`2 + Random(5)`, ajustado a `5`, `3` o `2` según existan `Active 123`, `Active 120` o `Active object 5`, A2 #2334–#2338).
- **`Mirage Beryl` del jefe A2** (A2 #2510–#2516, #2520) y **esquirlas (`M. Beryl Shard 1.`–`3`)**:
  - Al llegar a `Mirage Values.A >= 12` y `TTFlash.A == 4`, A2 #2333 destruye `Mirage Beryl 2` y las piezas del jefe y crea `Mirage Beryl` en `(0, 0)` (junto a `Active 64`).
  - `A += 2` cada tick mientras `0 ≤ A < 128` (A2 #2510), suena `son3k_028b` una vez (A2 #2511) y crea dos `Active 115` por tick en `(13513, 701)` (A2 #2512).
  - Al llegar `A >= 128`: `J += 1` cada tick (A2 #2514). Entre `16 ≤ J ≤ 19` crea chispas `Active 126` (28 creaciones por tick, A2 #2515, posicionadas en A2 #2520 con `Random(32) - 16` y velocidad `15 + Random(25)` = **1.9–4.9 px/tick estimado**).
  - En `J >= 20` (A2 #2516): crea `M. Beryl Shard 1.` en `(-10, -6)`, `M. Beryl Shard 2` en `(11, -6)` y `M. Beryl Shard 3` en `(0, 8)`, se destruye `Mirage Beryl`, suena `39lo`, detiene canal `32` (`boss`), pone `Mirage Values.K = 1` y detiene `son3k_028b`.
  - Las tres esquirlas (`M. Beryl Shard 1.`–`3`): si bandera `0` off, toman ángulo inicial `Random(360)` (A2 #93–#95); con bandera `0` on, rotan **`+3°/tick`** (`code=88`, A2 #100–#102). `M. Beryl Shard 1.` también la crea `bossexplod4` (A2 #104).

### Efecto en el jugador
- Ninguno directo en `vx`, `vy`, `M`, `L`, `Y` ni daño por tocar `Mirage Beryl`, `Mirage Beryl 2` o sus esquirlas. El impacto del jefe ocurre en `ffboss`/`Active 123` (fuera de esta guía).

### Diferencias y defectos entre actos
- **Nombre reutilizado:** en A1 `Mirage Beryl` es el cristal flotante de escenario; en A2 ese papel lo toma `Mirage Beryl 2`, mientras `Mirage Beryl` pasa a ser el cristal rompible del jefe A2.
- En A2, `Mirage Beryl 2` `1779:(9468,2360)` y su `Active 59` `1778:(9442,2349)` están fuera del frame (`y > 2000`), y `Active 59` `1792:(15017,838)` también queda fuera (`x > 15000`).

### Sonido y dibujo
- Sonidos (solo secuencia del jefe A2): `son3k_028b`, `39lo`.
- Dibujo: `L1`; `emerald sparkle` usa semitransparencia `C` (`0 → 128`).

### Base reutilizable
- Nuevo (oscilador decorativo simple para `Mirage Beryl`/`2` + partículas `emerald sparkle`). `Mirage Values` pertenece al jefe A2.

---

## 7. `TTFlash`, clones temporales y viaje en el tiempo (`Active 59`, `clonet`, `clonetails`, `ssclonet`, `ssclonetails`, `KnucklesTT`, `PlayerSkin_SonicTT`, `SKTT`, `SSTT`)

### Ids y posiciones
- **Acto 1**:
  - `TTFlash` (`h=3032`, 1 img, 1 dentro + 1 fuera): `83:(0,0,L0)`. Fuera: `2525:(-3,-2,L5)`.
  - `Active 59` (disparador de grabación junto a `Mirage Beryl`, 5 dentro): `1473:(541,1184,L1)`, `1615:(5699,1494,L1)`, `1713:(9571,1402,L1)`, `1718:(10137,991,L1)`, `1735:(10680,687,L1)`.
  - Plantillas de clones (todas fuera, `L4` o `L1`):
    - `PlayerSkin_SonicTT` (`h=3135`, 181 img): `2470:(-538,292,L4)`.
    - `SSTT` (`h=3088`, 130 img): `2472:(-502,296,L4)`.
    - `KnucklesTT` (`h=3154`, 171 img): `2314:(-445,304,L4)`.
    - `SKTT` (`h=3029`, 155 img): `2316:(-418,304,L4)`.
    - `clonet` (`h=3125`, 157 img): `2468:(-572,189,L4)`.
    - `clonetails` (`h=3134`, 27 img): `2466:(-606,185,L4)`.
    - `ssclonet` (`h=3112`, 27 img): `1786:(-593,225,L1)`.
    - `ssclonetails` (`h=3110`, 153 img): `1788:(-572,225,L1)`.
  - Contadores (fuera, `L5`): `clone` `2509:(315,-34,L5)`, `clonetime` `2510:(315,-20,L5)`, `standard time` `2511:(315,-6,L5)`.
- **Acto 2**:
  - `TTFlash` (1 dentro + 1 fuera): `84:(0,0,L0)`. Fuera: `3079:(-17,-19,L5)`.
  - `Active 59` (2 dentro + 2 fuera): `1763:(5704,1578,L1)`, `1783:(9262,466,L1)`. Fuera: `1778:(9442,2349,L1)`, `1792:(15017,838,L1)`.
  - Plantillas de clones (todas fuera): `PlayerSkin_SonicTT` `3001:(-632,271,L4)`, `SSTT` `3003:(-597,280,L4)`, `KnucklesTT` `2845:(-537,276,L4)`, `SKTT` `2847:(-497,283,L4)`, `clonet` `2999:(-576,176,L4)`, `clonetails` `2997:(-559,122,L4)`, `ssclonet` `1810:(-606,126,L1)`, `ssclonetails` `1812:(-614,179,L1)`.
  - Contadores (fuera, `L5`): `clone` `3063:(315,-34,L5)`, `clonetime` `3064:(315,-20,L5)`, `standard time` `3065:(315,-6,L5)`.

### Estados y variables
- `standard time`: duración de la grabación/reproducción en ticks. Su valor inicial no figura en `frame19.json`/`frame20.json` ni en eventos (**SIN CONFIRMAR** el número exacto; vive en el objeto contador del `.mfa`).
- `clonetime`: cuenta atrás de grabación (`> 0` = grabando).
- `clone`: cuenta atrás de reproducción (`> 0` = reproduciendo clon).
- `AssArray Object`: almacena por tick `Str$(clonetime)` los campos `X`, `Y`, `A` (ángulo), `D` (dirección `ActionX`), `F` (velocidad de animación), `Z` (fotograma de animación), `S` (`Player_Others.A`, forma Super), y para Tails los equivalentes de sus colas (`XT`, `YT`, `AT`, `DT`, `FT`, `ZT`). Además guarda `XP`, `YP` y `T` (`General Time 2`).
- `TTFlash.A`: contador de vida en ticks; se incrementa `+1/tick` (A1 #4; A2 #4) y se destruye al superar `A > 5` (A1 #139), es decir **6 ticks de duración**.

### Activación y secuencia tick a tick
Eventos en A1 #121–#141; equivalentes en A2 #291–#311:
1. **Inicio de grabación** (A1 #121; A2 #291): con `clone == 0`, `clonetime == 0`, jugador solapando `Active 59` y `L == 1`:
   - `clonetime = standard time`.
   - Crea `TTFlash` en la esquina superior izquierda de la vista (`Storyboard.expr_2`, `Storyboard.expr_4`).
   - Guarda `XP = player.x`, `YP = player.y`, `T = General Time 2` en `AssArray Object`.
   - Suena `its supa time!` y muestra `laser 3` (`code=27`).
2. **Durante grabación (`clonetime > 0`)**:
   - Cada `200 ms` (**12 ticks** estimado) crea `Active 30` (A1 #122; A2 #292).
   - Cada tick decrementa `clonetime -= 1` y guarda la muestra en `AssArray Object` para Sonic (`G(1:B) == 0`, A1 #123), Tails + colas (`== 1`, A1 #124) o Knuckles (`== 2`, A1 #125). Fija `Active 55` `animation(1)` y muestra `GUI_ScoreTimeRings 2`.
   - Cuando `clonetime == 3` (A1 #127; A2 #297): crea `TTFlash` en la vista y suena `15`.
   - Mientras `clonetime > 0`, el contador `General Time 2` se congela (A1 #2037; A2 #2204).
3. **Salto a reproducción (`clonetime == 1`)** (A1 #128; A2 #298):
   - `clone = standard time`.
   - Teletransporta al jugador a `(XP, YP)` con `vx = 0` y restaura `General Time 2 = T`.
   - Oculta `laser 3` (`code=26`), pone `Active 2.A = 0` y `Active 2.Y = Active 2.B`.
4. **Durante reproducción (`clone > 0`)**:
   - Cada tick decrementa `clone -= 1` y mantiene `Active 55` `animation(1)` (A1 #129; A2 #299).
   - Aplica la muestra `Str$(clone)` al sprite de clon correspondiente según `G(1:B)` y `S` (A1 #130–#135; A2 #300–#305):
     - Sonic Super (`0, S=1`) → `SSTT`; aparca `PlayerSkin_SonicTT` en `(-145, 287)`.
     - Sonic normal (`0, S=0`) → `PlayerSkin_SonicTT`; aparca `SSTT`.
     - Tails Super (`1, S=1`) → `ssclonetails` + `ssclonet`; aparca `clonet` y `clonetails`.
     - Tails normal (`1, S=0`) → `clonet` + `clonetails`; aparca `ssclonetails`.
     - Knuckles Super (`2, S=1`) → `SKTT`; aparca `KnucklesTT`.
     - Knuckles normal (`2, S=0`) → `KnucklesTT`; aparca `SKTT`.
   - Cuando `clone == 3` (A1 #136; A2 #306): crea `TTFlash` en la vista y suena `15`.
5. **Fin (`clone == 0`)** (A1 #137, #141; A2 #307, #311):
   - Aparca los 8 sprites de clon en `(-145, 287)` y pone `Active 55` en `animation(0)`.
   - Al morir el jefe en A1 (`Active 64.P == 120`, A1 #2184), se destruye `Active 59` y se fija `clone = 0`.
   - Además, en A1 #221, si `G(7:H) == 7`, `GS(0:A) == 'SAVE TAILS'` y `L == 1` al tocar `Active 59`, salta directo a `frame(39)`.

### Efecto en el jugador
- Al terminar la grabación (`clonetime == 1`), teletransporta al jugador a `(XP, YP)` y fija `vx = 0` (no cambia `vy`, `M`, `L` ni `Y`, ni daña).
- `TTFlash` no toca al jugador; es un destello de pantalla completo.
- Los clones **no** dañan ni empujan al jugador: solo activan los cristales `SwitchCrystalA*` (§1).

### Diferencias y defectos entre actos
- **Defecto en A1 #134** (y su copia en A2 #304): cuando Tails normal se reproduce, aparca `ssclonetails` en `(-145, 287)` pero **olvida aparcar `ssclonet`** (en A1 #131 sí aparca los dos).
- **Defecto en A1 #126** (y A2 #296): mientras `clonetime == 0`, ejecuta `clonetime -= 1` y escribe las claves `Knuckles` en la posición `clonetime` (no tiene impacto si `clonetime` nunca queda negativo por clamp, pero es código defectuoso).
- En A1 #219–#220 mueve `Active 12` entre `(10000, 730)` y `(10000, 3000)` según `clonetime > 0` / `== 0`.

### Sonido y dibujo
- Sonidos: `its supa time!` (inicio grabación), `15` (aviso `clonetime == 3` y `clone == 3`).
- Dibujo: todos los sprites de clon se mueven a capa `2` cada tick (`code=61 [2]`, A1 #138). `TTFlash` se coloca en la esquina superior izquierda de la vista (`expr_2, expr_4`) y se destruye al inicio del frame (A1 #140; A2 #310).

### Base reutilizable
- Nuevo. La reproducción de muestras puede reutilizar el formato de fotogramas de `port/engine/` sin instanciar un segundo jugador físico.

---

## 8. `Future!` y final bueno (`GoodEndingStart`, `cutscebe goodending*`, `cutscene trigger*`, `Super Character`)

Exclusivo del **Acto 1** (ninguno aparece en A2).

### Ids y posiciones (Acto 1, todas `L1`, todas dentro)
- `GoodEndingStart` (`h=3165`, 1 img): `1887:(7855,1951,L1)`.
- `Super Character` (`h=3166`, 32 img): `1888:(8996,1786,L1)`.
- `cutscebe goodending` (`h=3168`, 1 img): `1890:(8776,1624,L1)`.
- `cutscebe goodending 2` (`h=3175`, 1 img): `1891:(8960,1628,L1)`.
- `cutscene trigger` (`h=3169`, 1 img): `1892:(8823,1719,L1)`.
- `cutscene trigger 2` (`h=3170`, 1 img): `1896:(8903,1719,L1)`.
- `cutscene trigger 3` (`h=3171`, 1 img): `1893:(8823,1751,L1)`.
- `cutscene trigger 4` (`h=3172`, 1 img): `1897:(8963,1751,L1)`.
- `cutscene trigger 5` (`h=3173`, 1 img): `1894:(8831,1783,L1)`.
- `cutscene trigger 6` (`h=3174`, 1 img): `1895:(8973,1783,L1)`.
- `Future!` (`h=3176`, 5 img): `1898:(9095,1751,L1)`.

### Activación y secuencia tick a tick
Eventos en A1 #2526–#2552 (Grupo 259 y Grupo 260):
1. **Inicio del frame** (A1 #2526–#2529):
   - `Super Character` arranca en movimiento (`code=4`) mirando a la derecha (`direction(1)`). Si es Knuckles (`G(1:B) == 2`), fija `animation(15)` (A1 #2528).
   - Si `G(7:H) == 7`, `GS(0:A) == 'SAVE TAILS'` y `L == 1`, teletransporta al jugador a `GoodEndingStart` `(7855, 1951)` (A1 #2529).
2. **Entrada en la cinemática** (A1 #2530–#2535):
   - Al tocar `cutscebe goodending` con bandera `0` off: pone bandera `0` on y detiene `cutscene trigger` (`code=5`, A1 #2530).
   - Mientras bandera `0` on y `1` off: **ignora control del jugador** (`Player code=2`, A1 #2531).
   - Mientras `cutscebe goodending.A < 300` y bandera `0` on: frena `vx -= 0.5` si `vx > 5` (A1 #2532) o `vx -= 0.1` si `0 < vx <= 5` (A1 #2533).
   - Al llegar a `vx == 0`: activa bandera `2` (A1 #2535), que fija `animation(11)` al jugador (A1 #2534).
3. **Coreografía de `Super Character`** (A1 #2536–#2544):
   - `cutscene trigger` solapa `cutscene trigger 2`: `Super Character` `animation(13)`, arranca `cutscene trigger` y detiene `cutscene trigger 3` (A1 #2536–#2537 Sonic/Tails; A1 #2538 Knuckles con `animation(16)`).
   - `cutscene trigger 3` solapa `cutscene trigger 4`: detiene `Super Character` y `cutscene trigger 5`, activa bandera `2` (mirar derecha), `animation(14)` y `direction(1)` para Sonic/Tails (A1 #2539–#2540) o `animation(17)` para Knuckles (A1 #2541).
   - `cutscene trigger 5` solapa `cutscene trigger 6`: bandera `2` on, bandera `1` off (A1 #2542).
   - Bandera `1` on → mira izquierda; bandera `2` on → mira derecha (A1 #2543–#2544).
4. **Ascenso con el jugador** (A1 #2545–#2546, #2552):
   - `Player_CharacterSensor` solapa `cutscebe goodending 2`: activa Grupo 260 (A1 #2545).
   - `Super Character` solapa `Player_CharacterSensor`: fija `animation(8)` en el jugador y lo pega a `(Super Character.x, Super Character.y)` (A1 #2546). En Grupo 260 además sube `Super Character` a **`y -= 3 px/tick`** (A1 #2552).
5. **Impacto con `Future!` y cambio de frame** (A1 #2547–#2550):
   - `Super Character` solapa `Future!`: suena `blast to the future`, oculta y destruye `Super Character` y `cutscebe goodending`, devuelve control (`Player code=3`) y fija `Future!` `animation(12)` (A1 #2550).
   - `Player_CharacterSensor` solapa `Future!`: suena `blast to the future` (A1 #2549). Si `G(7:H) == 7`, `GS(0:A) == 'SAVE TAILS'` y `L == 1`: cambia a `frame(39)` (Sonic o Knuckles, A1 #2547) o `frame(23)` (Tails, A1 #2548) y fija `Future!` `animation(12)`.

### Sonido, dibujo y base
- Sonido: `blast to the future`.
- Dibujo: todas en `L1`; las velocidades de desplazamiento de los `cutscene trigger*` proceden de su movimiento integrado en el `.mfa` (**SIN CONFIRMAR**).
- Base: nuevo (cinemática guionizada exclusiva de A1).

---

## 9. `gravitymod`

No es un mecanismo ni un objeto de escena. Es un contador (`h=3038`, 14 img, fuera del frame: A1 `2508:(424,-11,L5)`, A2 `3060:(421,-27,L5)`) que se fija a **`0`** al inicio de ambos actos (A1 #302; A2 #466).

Su único uso en los eventos está en **A1 #528** y **A2 #692**:
```
Player_MovementValues.Y = Player_MovementValues.Y + (Player_MovementValues.G * Cos(CounterValue('gravitymod')))
```
Al valer siempre `0`, `Cos(0) = 1`, de modo que simplemente suma `vy` (`G`) a la posición vertical `Y` del jugador (un modificador heredado de ángulo de gravedad que en Cosmic Chasm nunca se altera). **No** debe portarse como gravedad cero ni como estado especial.

---

## 10. Badniks y láseres de peligro (`Butterfly 2`, `fly laser`, `Active object 25`, `Active object 27`, `laser 3`, `laserleft`, `laserright`, `laser 2`, `glowthing`, `Valtron Flash`)

### `Butterfly 2` y `fly laser`
- **Acto 1** (12 dentro, todas `L1`, `h=3140`, 8 img): `1470:(1175,1085)`, `1501:(1319,625)`, `1553:(3525,487)`, `1639:(5927,1066)`, `1679:(7811,1171)`, `1680:(8356,1250)`, `1711:(8265,591)`, `1752:(10045,966)`, `1779:(8994,474)`, `1815:(2455,213)`, `1853:(5699,485)`, `1867:(8063,354)`. `fly laser` (`h=3105`, 2 img): plantilla `87:(0,0,L0)`, fuera `1474:(163,-17,L1)`.
- **Acto 2** (14 dentro + 1 fuera, `L1`): `1738:(3243,427)`, `1776:(7434,773)`, `1819:(5466,1499)`, `1984:(3715,1780)`, `1999:(4304,878)`, `2042:(7624,172)`, `2244:(9871,222)`, `2245:(10760,177)`, `2248:(11864,1119)`, `2249:(12055,305)`, `2252:(9859,1598)`, `2253:(9822,1049)`, `2300:(6682,1509)`, `2333:(10913,1736)`. Fuera: `1798:(9614,-138)`. `fly laser`: `87:(0,0,L0)`, fuera `1723:(163,-17,L1)`.
- **Movimiento y capas** (A1 #1747–#1760; A2 #1892–#1905):
  - Arranca moviéndose (`code=4`) en capa `3` al frente (`code=57`, A1 #1747). Se pasa a capa `2` cuando está a `±32 px` del jugador (A1 #1748) y vuelve a capa `3` fuera (A1 #1749–#1752).
  - Mira al jugador cada tick mientras `M != 9` (A1 #1760).
  - Si se aleja `≥ 180 px` en X o `≥ 150 px` en Y: reanuda movimiento (A1 #1753–#1756). Al entrar en `±170 px` X / `±130 px` Y: se detiene (`code=5`) y fija `dir = 1` (A1 #1757).
  - Mientras `1 ≤ dir < 13`, cada `30 ms` (**2 ticks** estimado) incrementa `dir += 1` (A1 #1759).
- **Daño, destrucción y `fly laser`** (A1 #1761–#1772, #2449; A2 #1906–#1917, #2848):
  - Si toca al jugador vulnerable (`Z == 0`, `R == 0`): daño `R = 1` (A1 #1764).
  - Si el jugador la golpea por abajo con `Y == 20` (A1 #1761): muere sin crear láser y fija `vy = 3`.
  - Al destruirla con ataque/invencibilidad/Super (`Player_Others.M > 0`, `EvenMoreValues!.C > 0` o `Z == 1`, A1 #1765–#1767): suena `Sound_Destroy`, crea `Effects_Explosion01`, `badnikkillpoints`, rebota `vy = min(-vy, -5)` y crea **`fly laser`** en `(-27, -15)` guardando `B = x`, `C = y` de la mariposa.
  - `fly laser` suma `A += 1` cada tick y aplica `semitransparencia = D` (A1 #1768). En `A == 25` se coloca en `(B, camera.top - 10)` y suena `son3k_003b` (A1 #1770; además A1 #2449 / A2 #2848 lo mantiene en `camera.top - 5`). Desde `A >= 25` suma `D += 4` por tick y se destruye en `D >= 128` (~32 ticks, A1 #1771–#1772). Tocarlo daña (`R = 1`, A1 #1763).

### `Active object 25` (badnik de patrulla)
- **Acto 1** (4 dentro, `L1`, `h=3048`, 12 img): `1500:(1378,767)`, `1571:(2785,1306)`, `1647:(3569,1847)`, `1753:(9691,1437)`.
- **Acto 2** (7 dentro + 1 fuera, `L1`): `1749:(2629,1521)`, `1983:(3941,1835)`, `2243:(8733,217)`, `2247:(10761,1030)`, `2251:(8307,1830)`, `2286:(1100,1708)`, `2287:(3895,857)`. Fuera: `1799:(9573,2383)`.
- **Movimiento y combate** (A1 #1713–#1719; A2 #1882–#1889):
  - `A += 1` cada tick. Cuando `A > 240` invierte `B` (`0 ↔ 1`), reinicia `A = 0` y cambia dirección (`65536` izq. / `1` der.).
  - Si `animFrame > 7`: camina `x += 2 px/tick` (`B == 0`) o `x -= 2 px/tick` (`B == 1`).
  - Daña (`R = 1`) con `Z == 0` y `R == 0`. Se destruye con `Sound_Destroy`, `Effects_Explosion01`, `badnikkillpoints` y rebote `vy = min(-vy, -5)`.
  - **Defecto en A2 #1887:** al destruir `Active object 25` con `Z == 1` también ejecuta `Mantis Badnik: Destroy` (sobrante de copypaste).

### `Active object 27` (proyectil de `Fly bot`)
- A1 `79:(0,0,L0)` y fuera `1432:(1108,-318,L1)`; A2 `80:(0,0,L0)` y fuera `1685:(1360,-244,L1)`.
- Se destruye al inicio del frame (A2 #2002) y solo lo crea `Fly bot` (A2 #2008). Cae con aceleración `A += 0.15` (`y += A`) sobre el límite inferior y `A += 0.1` (`y += A / 2`) por debajo (A2 #2003–#2004), desplazándose `±1 px/tick` en X según dirección (A2 #2011–#2012). `Fly bot` está fuera del mapa en Cosmic Chasm; **no se usa** salvo en prueba.

### `laser 3`, `laserleft`, `laserright`, `laser 2`, `glowthing`, `Valtron Flash`
- **`laser 3`** (`h=3045`, 2 img, `L0`):
  - A1 (6 dentro): `23:(10706,461)`, `26:(10163,770)`, `28:(9597,1172)`, `84:(567,959)`, `90:(5725,1271)`, `94:(10706,191)`.
  - A2 (2 dentro + 2 fuera): `26:(13570,480)`, `90:(5730,1361)`. Fuera: `30:(9468,2119)`, `94:(15106,522)`.
  - Se oculta al inicio del frame (A1 #140; A2 #310), se muestra al empezar la grabación temporal (`Active 59`, A1 #121; A2 #291) y se oculta al pasar a reproducción (`clonetime == 1`, A1 #128; A2 #298). En A2 #2333 también se oculta en la transición final del jefe.
- **`glowthing`**, **`laserright`** y **`laserleft`** (exclusivos del jefe `ffboss` en **Acto 2**):
  - `glowthing` (`152:(0,0,L0)`, `2187:(14159,776,L1)`): cada `40 ms` (~2 ticks) mientras `0 < ffboss.C < 90` se crea en `(14094, 739)` y se coloca a `±75 px` en X y `+30 px` en Y de `ffboss` con `Random(32)-16` / `Random(48)-24` y dirección `6 + Random(10)` (A2 #2358–#2360); se destruye cuando `dir >= 8` (A2 #2361).
  - Cuando `ffboss.C >= 90` (A2 #2362–#2363): destruye `glowthing`, crea `laserright` en `(16, 29)` o `laserleft` en `(-16, 29)` y suena `son3k_003b` (deteniendo `son3k_025b`). Dañan al jugador no-Super (`R = 1`, A2 #2382–#2383).
- **`laser 2`**: solo en jefe A2 (`2200:(15419,702,L1)`, fuera del frame; ocultado al inicio en A2 #2303 y destruido en A2 #2333).
- **`Valtron Flash`** (solo A2, efecto de fondo en la arena del jefe): `100:(0,0,L0)`, fuera `99:(642,-417,L0)`. Incrementa `A += 1` cada tick (A2 #2766–#2768), se crea en la esquina de la vista cuando `bgfun > bgtime` (`bgtime = 60 + Random(200)`, A2 #2769–#2770) y se destruye cuando `A > 15` (16 ticks, A2 #2773).

### Base reutilizable
- `Butterfly 2`: similar a `butterfly.gd` / `shooter_bot.gd` (con `fly laser` nuevo).
- `Active object 25`: similar a badnik de patrulla estándar (`fire_ice_crab.gd` / `ZoneObject`).
- `laserleft`/`laserright`/`glowthing`/`Valtron Flash`: pertenecen al bloque del jefe A2.
- `Active object 4` y `Active object 19`: **0 instancias dentro** en ambos actos; sin uso.

---

## 11. Suelo que se arma solo (calificador 56, solo Acto 2)

Exclusivo del **Acto 2** (`A2 #2789`–`#2804`, grupo `G267`).

### Ids y posiciones
- **Acto 2** (26 objetos, **251 piezas** en total, leídas del `.mfa`; ids y coordenadas individuales no volcados aquí):
  - `Active 12` (135 piezas), `Active 13` (9), `Active 18` (10), `Active 19` (20), `Active 20` (20), `Active 21` (19).
  - `Active 60` (3), `Active 67` (3), `Active 68` (3), `Active 69` (3), `Active 70` (1), `Active 71` (7), `Active 72` (2), `Active 76` (3), `Active 91` (2).
  - Una pieza de cada uno: `Active 79`, `Active 80`, `Active 81`, `Active 82`, `Active 83`, `Active 84`, `Active 85`, `Active 86`, `Active 87`, `Active 88`, `Active 89`.

### Estados y variables
Cada pieza del calificador `56` guarda:
- `A`: si está en rango del jugador o de algún clon (`1` = dentro de `±70 px` del ancla, `0` = fuera). Se reinicia a `0` al principio del tick.
- `B`: distancia actual en px desde el ancla `(D, E)` hasta la pieza (`0` = en su sitio, armada; hasta `C` = apartada).
- `C`: distancia máxima de reposo en px, elegida al inicio del frame con `(Random(4) * 10) + 40` (valores posibles: `40`, `50`, `60` o `70`).
- `D`: coordenada `X` inicial (ancla).
- `E`: coordenada `Y` inicial (ancla).
- `F`: ángulo de desplazamiento en grados (`Random(360)`), fijado al inicio del frame.
- `G`: fase de oscilación vertical en grados (`Random(360)` inicial; suma `3` módulo `360` cada tick).
- Bandera `0`: se enciende (`code=35`) en `A2 #2790`–`#2791` al colocar la pieza y se apaga (`code=36`) en `A2 #2803` cuando `B == 0`. **SIN CONFIRMAR**: que la bandera `0` apagada signifique pieza sólida.

### Activación y reglas tick a tick
Eventos `A2 #2789`–`#2804` (`code=31` asigna, `32` suma, `33` resta, `2` pone `X`, `3` pone `Y`, `35` enciende bandera, `36` apaga bandera, `-27` compara valor, `88` gira el dibujo, `Special 14` repite un bucle y `Special -16` es su cuerpo):

1. **Inicio del frame** (`A2 #2789`):
   - `C = (Random(4) * 10) + 40`
   - `D = X`, `E = Y`
   - `F = Random(360)`, `G = Random(360)`
2. **Colocación y rotación** (`A2 #2790`–`#2791`):
   - Reinicia `A = 0`, enciende bandera `0`, gira el dibujo a `B * 4` (`code=88 [B * 4, 0]`) y avanza `G = (G + 3) mod 360`.
   - Si `B > 0` (`A2 #2790`):
     - `X = D + Cos(F) * B`
     - `Y = E + Sin(F) * B + Cos(G) * 3`
   - Si `B == 0` (`A2 #2791`):
     - `X = D + Cos(F) * B` (`= D`)
     - `Y = E + Sin(F) * B` (`= E`)
3. **Detección de proximidad** (`A2 #2792`–`#2798`):
   - Comprueba si el ancla `(D, E)` cumple `X_ref - 70 < D < X_ref + 70` y `Y_ref - 70 < E < Y_ref + 70`.
   - Se evalúa contra `ssclonetails`, `SKTT`, `SSTT`, `clonet`, `KnucklesTT`, `PlayerSkin_SonicTT` (`A2 #2792`–`#2797`) y `Player` (`A2 #2798`). Si alguno cumple, pone `A = 1`.
4. **Alejarse (`A == 0` y `B < C`)** (`A2 #2799`–`#2800`):
   - Ejecuta el bucle `'plat1'` `N = 2 + Int(Player_MovementValues.B * 3)` veces (`Special 14`).
   - En cada vuelta (`Special -16`), mientras `B < C` y `A == 0`, suma `B += 1`.
5. **Acercarse / armarse (`A == 1` y `B > 0`)** (`A2 #2801`–`#2802`):
   - Ejecuta el bucle `'plat2'` `N = 2 + Int(Player_MovementValues.B * 3)` veces (`Special 14`).
   - En cada vuelta (`Special -16`), mientras `B > 0` y `A == 1`, resta `B -= 1`.
6. **Cierre del tick** (`A2 #2803`–`#2804`):
   - Si `B == 0`, apaga bandera `0` (`A2 #2803`).
   - Si `B < 0`, fija `B = 0` (`A2 #2804`).

- **Cuánto avanza por tick**: `N = 2 + Int(vx * 3)` px/tick (donde `vx` es `Player_MovementValues.B` en px/tick), limitado a `[0, C]`.
- **Ejemplo con una pieza a `60 px`** (`B = 60` / `C = 60`):
  - Jugador parado (`vx = 0`): `2 + Int(0 * 3) = 2` px/tick → tarda **`60 / 2 = 30` ticks**.
  - Jugador a `8 px/tick` (`vx = 8`): `2 + Int(8 * 3) = 26` px/tick → tarda **`3` ticks** (`60 -> 34 -> 8 -> 0`).
- **SIN CONFIRMAR**: si `Player_MovementValues.B` lleva signo en el original, al moverse hacia la izquierda `2 + Int(3 * B)` sale negativo (`≤ -1` para `vx ≤ -1`) y la pieza no se armaría ni se alejaría.

### Efecto en el jugador
- Los eventos `A2 #2789`–`#2804` no cambian `vx`, `vy`, `M`, `L` ni `Y`, ni dañan directamente.
- **SIN CONFIRMAR**: que la bandera `0` apagada (`B == 0`) sea lo que habilita la colisión sólida de la pieza.
- **Advertencia para el port**: a mucha velocidad la pieza puede no llegar a tiempo a `B == 0` antes de que el jugador la pise; el port debe decidir la solidez antes de evaluar el suelo del jugador.

### Sonido y dibujo
- Sin sonidos en `A2 #2789`–`#2804`.
- Dibujo: mientras `B > 0`, cada pieza flota con oscilación vertical `Cos(G) * 3` px y rotación `B * 4` (`code=88 [B * 4, 0]`). Al llegar a `B == 0`, queda en `(D, E)` con rotación `0`.

### Base reutilizable
- Nuevo (no hay referencia previa en el documento).
