# Cosmic Chasm: guía de los dos actos (T444 / A456)

Acto 1 = frame 19 del `.mfa` (2554 eventos). Acto 2 = frame 20 (2924 eventos). `A1 #n` / `A2 #n` es el evento `#n` de `ev19.txt` / `ev20.txt`. Los conteos de objetos salen de `frame19.json` y `frame20.json` («dentro» = `0 ≤ x ≤ 15000`, `0 ≤ y ≤ 2000`). El detalle por objeto y de los jefes va en otra guía.

## Cómo leer los datos

- Unidades: posiciones en píxeles del frame; sumandos por evento (`+ 0.3`, `- 0.2`) en px/tick exactos.
- Temporizadores `every n` en ms; velocidad integrada de Fusion (`speed n`): `n / 8` px/tick, **ESTIMADO**.
- Bandera «on/off» = condiciones `-25`/`-24`, acciones `35`/`36`. «Letra» (`A`, `B`…) = variable alterable.
- Variables del jugador: `vx`/`vy` = `Player_MovementValues` B y G; estado = M; en suelo = L = 1; daño = R (1 golpe, 2 muerte); `S` = modo de control especial (levitación láser); `Z` = bloqueo lateral; `Y` (`Player_Others`) = animación; Super = `Player_Others` A = 1; personaje = `G(1:B)` (0 Sonic, 1 Tails, 2 Knuckles).

## 1. Datos por acto

| Dato | Acto 1 | Acto 2 | Eventos / fuente |
|---|---|---|---|
| Tamaño del frame | 15000 × 2000 | 15000 × 2000 | `frame19/20.json` |
| Color de fondo | (127, 127, 127) | (127, 127, 127) | `frame19/20.json` |
| Inicio de Sonic y Tails | (384, 1625) | (141, 1094) | marcador + 16 px: A1 #384–#385; A2 #548–#549 |
| Inicio de Knuckles | (365, 1625) | (110, 1094) y **2.º marcador** en (1789, 200) | marcador + 16 px: A1 #386; A2 #550 |
| Agua | No hay (`Master_Level.A == 0`) | No hay (`Master_Level.A == 0`) | A1 #307; A2 #471 (ver defecto 6) |
| Límite de cámara | todo el frame (ancho − 1, alto − 1) | igual | A1 #310; A2 #474 |
| Cámara de jefe: activación / mínimo | x 10289 / 10558 (y ≈ 716 / 715) | x 13295 / 13564 (y ≈ 860 / 859) | `Activate boss camera` / `… min` |
| Postes (`Lamp Post`) | 3 dentro (+1 plantilla en −139, −71) | 3 dentro (+1 plantilla en −139, −71) | `frame19/20.json` |
| Anillos sueltos (`Object_Ring`) | 185 dentro (190 total) | 213 dentro (222 total) | `frame19/20.json` |
| Jefe principal (`Active 64`) | (10562, 497), 6 golpes | (13678, 607), 6 golpes (con `ffboss` en 14120, 489) | A1 #2136; A2 #2303 |
| Otros jefes en el frame | `Boss_MechaSonic` fuera (15220, 1279), sin eventos | `Boss_MechaSonic` fuera (15220, 1279) y `fangboss` fuera (2210, −4) | ver defectos 2 y 3 |
| Música de acto | `16 - Cosmic Chasm Act 1` (vol. 90) | `Cosmic Chasm Act 2` (vol. 90) si `Mirage Values.K == 0` | A1 #2003; A2 #2170 |
| Música de jefe | `boss` (vol. 60 / 70) | `boss` (vol. 60 / 70); `Fang Boss 2` muerto | A1 #2007, #2135; A2 #2174, #2302, #224 |

Notas de cámara y muerte:
- `Activate boss camera min` inicia el desvanecimiento y arranque de `boss` (A1 #2134–#2135; A2 #2301–#2302).
- `Master_Level.B` (fondo de muerte por caída): alto del frame (`2000`) en A1 #4; alto + 300 (`2300`) en A2 #4.
- **SIN CONFIRMAR** el comportamiento de la cápsula y las transiciones al terminar cada acto: `Active 44` inicia el bono (`EvenMoreValues!.D = 1`) en A1 #2221–#2223 / #2248 y A2 #2572–#2574 / #2603, pero no aparece ningún `frame(n)` de salida de zona en `ev19.txt` ni `ev20.txt`.

## 2. Mecánica propia de la zona

Cosmic Chasm **no tiene agua** (A1 #307 y A2 #471 destruyen `General_Water_Horizon` y `General_Water`), y en `ev19 #302` / `ev20 #466` fija `gravitymod = 0` (**SIN CONFIRMAR** que `gravitymod` tenga otro uso: no aparece en más eventos).

La mecánica propia son los **láseres de levitación** (`floatlaserV` y `floatlaserH`) controlados por `CosmicValues`:

| Variable `CosmicValues` | Significado | Valores / efecto |
|---|---|---|
| `A` | En láser horizontal (`floatlaserH`) | `1` activa levitación vertical hacia el haz (`A1 #246–#248`) |
| `B` | Enfriamiento al soltarse | `15` ticks; fuerza `M = 1` y decrece 1/tick (`A1 #238, #249–#251`) |
| `C` | En láser vertical (`floatlaserV`) | `1` activa levitación horizontal hacia el haz (`A1 #233–#237`) |
| `D` | Estado auxiliar | Se limpia a `0` al recibir daño (`A1 #714`; `A2 #878`) |

- **Láser vertical (`floatlaserV`, A1 #233–#243):** al tocarlo en el aire (`L == 0`) con `C == 0` y `B == 0`, fija `C = 1`, `M = 0`, `S = 1`. Mientras está atrapado: frena `vy` hacia 0 en `0.3` px/tick (`#234–#235`; zona muerta `|vy| < 0.4` → `0`, `#240`), atrae `vx` hacia la X del láser en `±0.2` px/tick (`#236–#237`), permite subir/bajar a `vy = ±1` con arriba/abajo (`#241–#242`), bloquea sensores laterales (`Z = 1`) y fija animación `Y = 3` (`#243`). Pulsar salto (`joystick(16)`) suelta con `vx *= 1.2` y `B = 15` (`#238`).
- **Láser horizontal (`floatlaserH`, A1 #246–#252):** igual con `A = 1`, `M != 23`, `L == 0`. Atrae `vy` hacia la Y del láser en `±0.3` px/tick (`#247–#248`). Al tocar techo (`#249`) o pulsar salto (`#250`, `vy *= 1.2`), suelta con `B = 15`.
- **Salida por suelo o daño:** tocar suelo (`L == 1`) limpia `A`, `C` y las banderas de ambos láseres (A1 #239, #772; A2 #936). Recibir daño (`R == 1`) limpia `A`, `B`, `C`, `D` (A1 #712–#715; A2 #876–#879). El estado de pausa/reset limpia `S`, `vy`, `A`, `C` (A1 #840; A2 #1004).
- Con `S == 1`, la aceleración/frenado horizontal normal aplica si `C == 0` (p. ej. A2 #754–#756).

## 3. Fondo (parallax e interior/exterior)

Configurado en A1 #302 y A2 #466. Factor `D` = seguimiento horizontal (`1` pegado al nivel), `E = 1` en todas las piezas, `G` = desplazamiento propio por tick.

| Pieza | `D` | `G` | Actos |
|---|---:|---:|---|
| `Level_Parallax_Piece0` | 1.00 | 0 | A1, A2 |
| `Level_Parallax_Piece 1` | 0.99 | 0 | A1, A2 |
| `Level_Parallax_Piece 2` | 0.95 | −0.01 | A1, A2 |
| `Level_Parallax_Piece 3` | 0.90 | −0.02 | A1, A2 |
| `Level_Parallax_Piece 4` | 0.85 | −0.04 | A1, A2 |
| `Level_Parallax_Piece 5` | 0.78 | −0.07 | A1, A2 |
| `Level_Parallax_Piece 6` | 0.70 | −0.09 | A1, A2 |
| `Level_Parallax_Piece 7` | 0.70 | 0 | A1, A2 |
| `Level_Parallax_Piece 8` | 0.99 | −0.02 | A1, A2 |
| `Level_Parallax_Piece 9` | 0.97 | −0.04 | A1, A2 |
| `Level_Parallax_Piece 10` | 0.95 | −0.06 | A1, A2 |
| `Level_Parallax_Piece 11` | 0.65 | −0.12 | A1, A2 |
| `Level_Parallax_Piece 12` | 0.58 | −0.15 | A1, A2 |
| `hp1.1` / `hp1.2` / `hp1.3` / `hp1.4` | 0.80 / 0.90 / 0.85 / 0.95 | 0 (`F = 0`) | **solo A2 #466** |

- **Exterior / interior:** tocar `outside` pone `background = 0` y tocar `inside` pone `background = 1` (A1 #2365–#2366; A2 #2719–#2720). **Nota:** las instancias de `outside` e `inside` están **fuera del frame** en ambos actos (`(5130, -146)`, `(-82, 1218)`, `(5252, -145)`, `(-128, 1223)`), y en A1 #302 no se configuran `hp1.*`. Además en A2 #2758–#2768 `hp1.3`/`hp1.4`/`Level_Parallax_Piece0` animan un contador `Z` con `Valtron Flash`.

## 4. Familias de objetos

Conteos: `dentro/total`. «ev19/20» = eventos que mencionan la familia. **Nota:** muchos objetos con nombre genérico (`Active 91`–`131`, `Active object 25/27`) tienen comportamiento distinto al de otras zonas.

| Familia | Objetos | A1 (in/tot) | A2 (in/tot) | Eventos clave | Parecido ya portado / doc |
|---|---|---|---|---|---|
| Láseres de levitación | `floatlaserH`, `floatlaserV`, `CosmicValues` | 8/8, 5/5, 0/1 | 6/6, 3/3, 0/1 | A1 #233–#252, #772; A2 #936 | Nuevo (ver sección 2) |
| Cristales interruptor y láseres | `SwitchCrystalA` (1–10, `bossr`), `switchA`/`B`, `switchAlaser*`, `switchBlaser*`, `upcrystal` | 31/31 crist., 6/6 lás., 0/2 sw | 11/18 crist., 3/9 lás., 4/4 `up`, 0/2 sw | A1 #142–#143; A2 #74, #76 | Nuevo; base `solid_object.gd` |
| Láseres de peligro | `laser 3`, `laserleft`, `laserright`, `laser 2` | 6/6 | 2/4, 2/2, 2/2, 0/1 | A1 #121, #128; A2 #2362 | Nuevo; daño tipo `spikes.gd` |
| Plataformas alternantes | `Platform1`, `Platform2` | 4/4, 2/2 | 1/1, 0/1 | A1 #97–#102 | Similar a `moving_block.gd` / `platform_fall.gd` |
| Plataformas verticales | `PUp`, `PD` | 4/4, 4/4 | 3/3, 1/1 | A1 #112–#113 | Similar a `moving_block.gd` |
| Puente colapsable | `collapsebridge`, `d1`, `d2` | 0/1, 1/2, 1/2 | 0/1, 1/2, 1/2 | A2 #2729, #2732 | `port/levels/peak_panic/common/objects/collapsing_bridge.gd` |
| Badniks cangrejo fuego/hielo | `crabfire`, `crabice` (+ `crabexplode1`) | 1/3, 1/3 | 1/3, 1/3 | A1 #1882–#1883 | `port/engine/simulation/objects/badniks/fire_ice_crab.gd` |
| Badnik mariposa con láser | `Butterfly 2`, `fly laser`, `flyfire`, `trex laser` | 12/12, 1/2, 1/2, 1/2 | 14/15, 1/2, 1/2, 1/2 | A1 #1679–#1688, #1747–#1765 | Similar a `butterfly.gd` / `shooter_bot.gd` |
| `Mirage Beryl` y esquirlas | `Mirage Beryl`, `Mirage Beryl 2`, `M. Beryl Shard 1.`–`3` | 5/5 (sin 2/shards) | 2/2, 3/4, 2/2×3 | A1 #224–#225; A2 #391, #2516 | Nuevo (en A2 ligado a `Mirage Values.K`) |
| Efecto destello / clones tiempo | `TTFlash`, `clonet`, `clonetails`, `ssclonet`, `ssclonetails`, `KnucklesTT`, `PlayerSkin_SonicTT`, `SKTT`, `SSTT` | 1/2, 0/1×8 | 1/2, 0/1×8 | A1 #121, #128, #142–#143 | Nuevo (viaje/clone temporal) |
| Escena final bueno / futuro | `Future!`, `GoodEndingStart`, `cutscebe goodending*`, `cutscene trigger*` (1–6) | 1/1 cada uno | — | A1 #2530–#2531, #2547–#2550 | Nuevo (cinemática/final) |
| Objetos de decoración / efecto | `Active object 25`, `Active object 27`, `Active object 19`, `Active object 4`, `emerald sparkle`, `glowthing`, `Valtron Flash` | 4/4, 1/2, 0/2, 0/1, 1/2 | 7/8, 1/2, 0/2, 0/1, 1/2, 2/2, 1/2 | A1 #1713–#1714, #1835–#1836; A2 #2358, #2766–#2767 | Nuevo (efectos; **SIN CONFIRMAR** `Active object 4/19`) |
| Jefes A1 y A2 | `Active 64`, `bosstimerroutines`, `bgeggman`, `ffboss`, `bosschain1`/`2`, `PP Boss Boulder Mask 2`/`3` | 1/1, 1/1, 0/1 | 1/1, 0/1, 0/1, 2/2, 2/2×2, 2/2×2 | A1 #2136–#2185; A2 #2303–#2536 | `port/engine/simulation/objects/bosses/boss_actor.gd`, `boss_combat.gd`; péndulo en `peak_panic/act_2/boss/` |
| Piezas/mecanismos jefe A2 | `Active 91`–`131` (41 tipos) | — | 1–6 por tipo (varios fuera) | A2 #2303, #2333, #2582–#2585, #2758–#2764 | Nuevo (subpiezas jefe A2; `Active 94/111/114/127/129–131` sin eventos) |
| Resortes / monitores extra | `RedSpring_Up 3`, `YellowSpring_Up 2`, `Monitor_SuperForm 2`, `Super Character` | 3/3, 1/1, 0/2, 1/1 | 0/3, 0/1, 0/2, — | `ev19 #1284+` | `spring.gd`, `monitor.gd` |
| Cápsula / letrero fin | `Active 41`, `Active 44`–`47` | 1/2, 1/1, 2/2, 2/2, 10/10 | igual | A1 #2208–#2230; A2 #2559–#2581 | `capsule.gd`, `signpost.gd` |

## 5. Música, secretos y anillos gigantes

- **Música (A1 #2003–#2007; A2 #2170–#2174):** `16 - Cosmic Chasm Act 1` (A1) y `Cosmic Chasm Act 2` (A2, solo si `Mirage Values.K == 0`), ambas vol. 90; `SpeedShoes`, `Invincible`, `Preview 4` (Super), `boss` (jefe). Efectos propios: `blast to the future`, `son3k_003b`, `son3k_025b`, `son3k_028b`, `S2_26`, `Feather`, `Flameball shot`, `wee boom`. **SIN CONFIRMAR** si los audios nuevos están ya extraídos en `port/assets/audio/`.
- **Anillos gigantes (`Active 28`):** IDs de guardado **30, 31, 32** en A1 (`#2112–#2114`) y **33, 34, 35** en A2 (`#2279–#2281`).
  - A1: `(7299, 1036)` (`Active 31` en `7280, -44` → id 30), `(9260, 642)` (`Active 32` en `9242, -40` → id 31), `(3044, 259)` (`Active 33` en `3040, -126` → id 32).
  - A2: `(7323, -172)` (id 33, **fuera**), `(12340, 1461)` (id 34), `(2419, -454)` (id 35, **fuera**).
- **Sensor secreto:** `Secret Sensor` en `(2007, -440)` en **ambos** actos (A1 #2290; A2 #2645), fuera del frame.

## 6. Defectos del original (regla 11b)

| # | Acto | Dónde | Defecto | Corrección propuesta |
|---|---|---|---|---|
| 1 | 2 | `Active 28` (id 33 y 35) | Dos anillos gigantes fuera del frame (`y = -172`, `-454`). | Zuy: recolocar u omitir. |
| 2 | 1, 2 | `Boss_MechaSonic` (15220, 1279) | Fuera del frame y 0 eventos en ambos actos. | No portar (sobrante). |
| 3 | 2 | `fangboss` (2210, −4) + `#224` | Marcador fuera del frame y música `Fang Boss 2` sobrante de Peak Panic. | No portar (código muerto). |
| 4 | 1, 2 | `Secret Sensor` (2007, −440) | Fuera del frame en ambos actos. | Zuy: omitir o recolocar. |
| 5 | 1, 2 | `switchA`, `switchB`, `Monitor_SuperForm 2`, `Fly bot` | Fuera del frame o sin eventos (`switchA/B`, `Monitor_SuperForm 2`: 0 eventos). | No portar los muertos. |
| 6 | 1, 2 | A1 #4 vs A2 #4 | `Master_Level.B` = `height` (2000) en A1, `height + 300` (2300) en A2 sin motivo aparente. | Unificar criterio de muerte por caída (orquestador). |
| 7 | 2 | `Player_StartingPointKnuckles` | Dos instancias dentro del frame: `(94, 1078)` y `(1773, 184)`. | Verificar en el mapa cuál usa Knuckles (Zuy / orquestador). |
| 8 | 1, 2 | `outside` / `inside` | Todas las instancias están fuera del frame (`y = -146`, `x = -82`, `-128`). | No activar cambio de fondo si no se recolocan. |
| 9 | 1, 2 | `collapsebridge`, `Spike` | Única instancia fuera del frame en ambos actos (`Spike` en `11714, -490`, puente en `11302, -45`). | Verificar si se usan o son sobrantes. |
| 10 | 2 | `Active 94/111/114/127/129–131` | Sin eventos propios en `ev20.txt`. | Revisar en la guía de jefe A2 si son decorado o muertos. |
| 11 | 2 | `RedSpring_Up 3` (×3), `YellowSpring_Up 2` | Todos fuera del frame en A2 (`y = -28` y `2041`). | No portar fuera del mapa. |
| 12 | 1, 2 | `ZoneSkipDebug` | Objeto de depuración (A1 `10013, 709`; A2 `13022, 857`), oculto en `#4`. | No portar. |

## 7. Notas para el reparto

- Tanda previa: extraer layout/terreno de frames 19 y 20, sprites y audios nuevos (`port/assets/`).
- La mecánica nueva principal que toca al jugador es `floatlaserV`/`floatlaserH` + `CosmicValues` (aislarla en un único bloque).
- Las guías detalladas pendientes son: (a) objetos nuevos (cristales, plataformas alternantes, `Mirage Beryl`, `TTFlash`/clones, `Future!`/final bueno) y (b) jefes (`Active 64` A1, `Active 64` + `ffboss` + `Active 91`–`131` A2).
