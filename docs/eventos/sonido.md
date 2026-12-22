# Mapa de sonidos y música — Final Fall y The Doomsday

Fuente de solo lectura: `C:/ProyectosNE/SXGPC/decompiled/_nebula/Dumps/Sonic XG Classic Community's Cut/SonicXGClassic-compressed 16by9ONLY.mfa`.

Frames analizados con `python -I -B tools/fusion/mfa_reader.py eventos "<mfa>" N`:
- **F7** — The Doomsday (363 eventos, 31 con acciones `Sound`).
- **F9** — Final Fall Act 1 (2406 eventos, 242 con acciones `Sound`).
- **F10** — Final Fall Act 2 (2358 eventos, 230 con acciones `Sound`).

Total de muestras distintas (`Sample('...')`) en F7/F9/F10: **75**.

## Convención de códigos de `Sound (ot=-2)` en Clickteam Fusion 2.5

| Código | Significado | Notas |
|---|---|---|
| `code=0` | `Play sample` (canal libre, 1 vez) | No corta otros canales |
| `code=4 [S, loops]` | `Play and loop sample` (`0` = bucle infinito) | Canal libre |
| `code=6 [S]` | `Stop sample` | Detiene la muestra por nombre |
| `code=7 [S]` | `Pause sample` | Pausa la muestra por nombre |
| `code=8 [S]` | `Resume sample` | Reanuda la muestra por nombre |
| `code=11 [S, ch]` | `Play sample on channel` (1 vez) | Reemplaza lo que suene en `ch` |
| `code=12 [S, ch, loops]` | `Play and loop sample on channel` (`0` = infinito, `1` = 1 vez) | Reemplaza lo que suene en `ch` |
| `code=13 [ch]` / `code=14 [ch]` / `code=15 [ch]` | `Pause` / `Resume` / `Stop channel` | Opera sobre el canal `ch` |
| `code=17 [ch, vol]` | `Set channel volume` (`0..100`) | |
| `code=18 [ch, pan]` | `Set channel pan` (`-100..100`) | |
| `code=21 [S, vol]` | `Set sample volume` (`0..100`) | |
| `code=24` / `code=25` | `Pause all sounds` / `Resume all sounds` | Usado en pausa (tecla `Enter` / `13`) |
| `code=32 [ch, expr]` | Acción con `Sound.expr_10('<muestra_antigua>') * factor` | **SIN CONFIRMAR** (posible ajuste de volumen/frecuencia desde muestra heredada) |
| `code=-1 [S]` | Condición: `Sample S is NOT playing` (`!Sound` = está sonando) | Confirmado por `EVFLAG2_NOT` en `mfa_reader.py:2437` |
| `code=-8 [ch]` | Condición: `Channel ch is NOT playing` | |

> `Sound.expr_232)` es el volumen actual del canal 32 (`0..100`), deducido de los bucles de atenuación/subida en F7 #307, F9 #94/#97/#1960 y F10 #1876.

---

## 1. Efectos (SFX)

Los canales `auto` usan `code=0` (o `code=4` en bucle). Cuando no se especifica `code=17`/`code=21`, Fusion reproduce a volumen por defecto del motor (100, **SIN CONFIRMAR** si el objeto tiene volumen global en propiedades del `.mfa`).

| Situación | F7 (Doomsday) | F9 (FF Act 1) | F10 (FF Act 2) | Muestra (`.mfa`) | Canal | Vol. | Repite / corta a otra |
|---|---|---|---|---|---|---|---|
| Salto normal / pared / trampolín | — | #584, #620, #639, #710, #711 | #75, #510, #546, #565, #636, #637 | `Sound_Jump` | auto | defecto | 1 vez; no corta |
| Rodar / giro (`spin`) | — | #582, #583, #593 | #508, #509, #519 | `Sound_Spin` | auto | defecto | #582/#583 y #508/#509 cortan `Sound_Spin` (`code=6`) y relanzan |
| Frenazo (`skid`) | — | #613 | #539 | `Sound_Skidding` | auto | defecto | 1 vez (`code=-7`) |
| Carga Spindash | — | #609, #625 | #535, #551, #2046 | `Sound_Spindash` | auto | defecto | #625 y #551 cortan `Sound_Spindash` y relanzan |
| Soltar Spindash | — | #624 | #550 | `Sound_Release` | auto | defecto | Corta `Sound_Spindash` (`code=6`) |
| Carga Peel-out | — | #37, #52 | #39, #54 | `peelout_charge` | auto | defecto | #37 y #39 cortan `peelout_charge` y relanzan |
| Arranque Peel-out / Chaos Dash / cohete / escena | #13, #141 | #45, #60, #720, #721 | #47, #62, #646, #647, #2042, #2142-#2145, #2168 | `dash` | auto | defecto | 1 vez (`code=-7` salvo #141 y #2042) |
| Pegarse a pared (`walljump`) | — | #706 | #632 | `walljump` | auto | defecto | 1 vez (`code=-7`) |
| Agarrar bloque rotatorio / techo (`Qualifier:46`) | — | #1398 | #1313 | `25` | auto | defecto | Sin `code=-7` (revisar estado en sim) |
| Recoger Ring (normal / rayo / móvil) | #231, #261 | #1058, #1059, #1063 | #983, #984, #987 | `Sound_Ring` | **F7/F9**: `8..15` (`NewVolumeController.A`) con pan `-100/+100`. **F10**: auto | 100 (F7/F9) | **Difiere entre actos**: F7/F9 alternan canales 8–15 estéreo; F10 usa `code=0` sin paneo |
| Monitor 10 Rings (icono) | — | #1179 | #1093 | `Sound_Ring` | auto | defecto | 1 vez al llegar `AltVal A == 64` |
| Daño (con/sin rings o sin escudo) | — | #837, #841 | #763, #767 | `Sound_Hurt` | auto | defecto | 1 vez |
| Perder rings al recibir daño | #200 | #838 | #764 | `Sound_LoseRings` | auto | defecto | 1 vez |
| Muerte bajo el agua (`Player_MovementValues R==2`, `EvenMoreValues N>0`) | — | #842 | #768 | `32` | auto | defecto | 1 vez (en lugar de `Sound_Hurt`) |
| Monitor: escudo azul | — | #1183 | #1097 | `Sound_BlueShieldGet` | auto | defecto | 1 vez |
| Monitor: escudo magnético/eléctrico | — | #1187 | #1101 | `Sound_MagneticShieldGet` | auto | defecto | 1 vez |
| Monitor: escudo de fuego | — | #1191 | #1105 | `Sound_FlameShieldGet` | auto | defecto | 1 vez |
| Monitor: escudo acuático/burbuja | — | #1195 | #1109 | `Sound_AquaticShieldGet` | auto | defecto | 1 vez |
| Habilidad escudo de fuego | — | #1005 | #931 | `18flame` | auto | defecto | 1 vez |
| Habilidad escudo eléctrico | — | #1019 | #945 | `20lightning` | auto | defecto | 1 vez |
| Habilidad escudo burbuja (rebote/acción) | — | #1011, #1018 | #937, #944 | `15` | auto | defecto | 1 vez |
| Rebote (acción de escudo / `AltVal B==4`) | — | #1037 | #963 | `Bounce` | auto | defecto | 1 vez |
| Monitor: resorte (amarillo / rojo) | — | #1171 (amarillo), #1175 (rojo) | #1089 (solo rojo) | `Spring Monitor` | auto | defecto | Acto 2 no tiene grupo de monitor amarillo |
| Monitor: 1-Up / vida extra por rings | — | #191, #192, #1218 | #120, #121, #1132 | `KC_42` | auto | defecto | 1 vez |
| Monitor: Super Form (silbato previo) | — | #1222 | #1136 | `Whistle` | auto | defecto | Va junto con música `invincibility` en ch32 |
| Transformarse en Super (tecla / botón) | — | #219-#221 | #145-#147 | `its supa time!` | auto | defecto | 1 vez |
| Cancelar Super (tecla `P` / `80`) | — | #2274 | #2233 | `Super Cancel` | auto | defecto | Corta `Preview 4` (`code=6`) |
| Vuelo de Tails (normal) | #329 (inicia), #331/#332 (corta) | #2334 (inicia), #2333/#2336/#2337 (corta) | #2290 (inicia), #2289/#2292/#2293 (corta) | `Sound_TailsFly` | auto | defecto | **Bucle infinito** (`code=4`, loops=`0`) |
| Vuelo de Tails (cansado) | #330 (inicia), #332 (corta) | #2335 (inicia), #2333/#2337 (corta) | #2291 (inicia), #2289/#2293 (corta) | `Sound_TailsFlyTired` | auto | defecto | **Bucle infinito** (`code=4`, loops=`0`) |
| Choque contra pared (Sonic normal) | — | #758, #759 | #684, #685 | `Phut!` | auto | defecto | Sin `code=-7`; depende de frenado inmediato |
| Choque contra pared (Super Sonic) | — | #760, #761 | #686, #687 | `Impact1` | auto | defecto | 1 vez (`code=-7`) |
| Resorte (rojo, amarillo, azul, `pushspring`) | — | #1229-#1235, #1238-#1243, #2290-#2292 (`Blue Spring`) | #1143-#1149, #1152-#1158 (`pushspring` incluido) | `Sound_Spring` | auto | defecto | 1 vez |
| Destruir monitor / badnik / cápsula (`Active 44`) | — | #1107-#1164 (monitores), #1255-#1321, #1658-#1719, #2062 (`Active 44`), #2171-#2176, #2193, #2277-#2279 | #1030-#1082 (monitores), #1170-#1236, #1573-#1634, #1980 (`Active 44`), #2098-#2103, #2120 | `Sound_Destroy` | auto | defecto | 1 vez |
| Rebote en `HazardEnemy_Test 2` (anim 1) | — | #2173 | #2100 | `Bumper` | auto | defecto | Corta `Sound_Destroy` (`code=6`) |
| Disparo de `Shooter bot` | — | #1707-#1711 | #1622-#1626 | `Shoot1` | auto | defecto | 1 vez (`code=-7`) |
| Disparo de `Gimmick_FireThrower` | — | #1384 | #1299 | `Flameball shot` | auto | defecto | 1 vez si `AltVal B==0` |
| Explosión de `Gimmick_FireThrower_Fire` | — | #1386 | #1301 | `wee boom` | auto | defecto | 1 vez al destruirse (`code=-13`) |
| Plataforma colapsable | — | #1410, #1433 | #1325, #1348 | `Sound_CollapsingPlatform` | auto | defecto | 1 vez (`code=-7`) |
| Flipper | — | #1504-#1506 | #1419-#1421 | `Sound_Flipper` | auto | defecto | 1 vez |
| Acelerador (`Gimmick_Accelerator`) | — | #1515, #1517 | #1430, #1432 | `Sound_Carni_Thing` | auto | defecto | 1 vez (`code=-7`) |
| Orbe teletransporte: carga | — | #1471 | #1386 | `Sound_Charging` | auto | defecto | 1 vez |
| Teletransporte: disparo | — | #1456, #1476 | #1371, #1391 | `Sound_TeleportFire` | auto | defecto | 1 vez |
| Teletransporte: viaje | — | #1461 | #1376 | `Sound_Teleport` | auto | defecto | 1 vez |
| Agua: chapoteo entrada/salida | — | #1043, #1045 | #969, #971 | `Sound_WaterSplash` | auto | defecto | 1 vez (`code=-7`) |
| Agua: respirar burbuja | — | #1821 | #1736 | `Breathe` | auto | defecto | 1 vez al colisionar (`code=-14`) |
| Agua: campanas de aviso ahogo (`M > 320/640/960`) | — | #1803-#1805 | #1718-#1720 | `bells` | auto | defecto | 1 vez (`code=-7`) |
| Lamp Post (checkpoint) | — | #1927 | #1842 | `49check` | auto | defecto | 1 vez (`code=-7`) |
| Anillo gigante: entrar | — | #1937 (`H==7`), #1938 (`H<7`) | #1852 (`H==7`), #1853 (`H<7`) | `WarpRing` | auto | defecto | Si `H<7`, corta ch32 (`code=15 [32]`) |
| Transición a Special Stage | — | #26, #1945 | #31, #1860 | `EnterSS` | auto | defecto | #26 y #31 cortan ch32 (`code=15 [32]`) |
| Cartel de fin de acto (`Active 41`: giro/aterrizaje) | — | #2042, #2043, #2115 | #1960, #1961, #2033 | `twinkie star` | auto | defecto | #2115 y #2033 sin `code=-7` |
| Conteo de bonus (tiempo y rings) | — | #2105, #2107 | #2023, #2025 | `Blip` | auto | defecto | Cada 40 ms (`every`) |
| Fin de conteo de bonus | — | #2109 | #2027 | `Jingle` | auto | defecto | 1 vez (`code=-7`) |
| Secreto de zona (`Secret Sensor`) | — | #2131 | #2058 | **F9**: `54` / **F10**: `Secret!` | auto | defecto | **Difiere entre actos** |
| Fang: burla ("A cheap trick") | — | #101-#103 | — | `A cheap trick` | auto | defecto | 1 vez (`code=-7`) |
| Fang: disparo | — | #125, #126 | — | `Sound_Release` | auto | defecto | 1 vez (`code=-7`) |
| Golpe a jefe / Egg Mask / roca / cohete | #148 (cohete), #270 (Egg Mask) | #5 (`G-`), #131-#134, #138 (Fang), #2000-#2009, #2021 (Eggman) | #1929, #1930, #1939 (Eggman) | `2c` | auto | defecto | #138/#2021/#1939 cada 110 ms en explosión |
| Disparo jefe Eggman | — | #1991-#1996 | — | `Shoot1` | auto | defecto | 1 vez (`code=-7`) |
| Explosión grande (jefe derrotado / rocas Knuckles / meteoros) | #197-#199 | #141-#143, #185 (Fang), #2024 (Eggman), #2157, #2161-#2163 | #83, #115, #1887, #1942 (Eggman), #2084, #2088-#2090, #2151 | `39lo` | auto | defecto | #141/#142 cortan `Fang Boss 1`; #2024 corta ch32; #1942 pone vol ch32 a 0 |
| Explosión corta (Doomsday / escena FF2) | #162-#164, #178-#180 | — | #2150, #2152-#2158 | `39short` | auto | defecto | 1 vez |
| Doomsday: láser disparo / fin / destruye | #190 (`son3k_025b`), #193 (`son3k_003b`) | — | #1925 (`son3k_025b`), #1926/#1927 (`son3k_003b` + corta `son3k_025b`) | `son3k_025b` / `son3k_003b` | auto | defecto | — |
| Doomsday: explosión Egg Mask derrotado | #274 | — | — | `39` | auto | defecto | 1 vez (`code=-7`) |
| Doomsday: muerte al llegar a 0 rings | #315 | — | — | `23` | auto | defecto | 1 vez (`ring 2 == 0` y `Death 2 == 0`); no es un aviso |
| Transición de música en escena FF2 | — | — | #2160 | `Music transition` | 32 | 64 | `code=12`, loops=`1` (1 vez) |

---

## 2. Música

| Situación | F7 (Doomsday) | F9 (FF Act 1) | F10 (FF Act 2) | Pista (`.mfa`) | Canal | Vol. | Bucle | Qué pasa con la música del nivel |
|---|---|---|---|---|---|---|---|---|
| Nivel (inicio / normal) | #65 (`Start of Frame`) | #1826 (cuando no suenan `Invincible`, `SpeedShoes`, ni `Final Fall Act 1`) | #1740 (`Start of Frame`: `Final Fall Act 1` vol 80) y #1745 (`Final Fall Zone (2007)` vol 64 cuando no hay `cutscebe`). También #6, #2161, #2282, #2283, #2286 | F7: `Doomsday (2007)` / F9: `Final Fall Act 1` / F10: `Final Fall Zone (2007)` | 32 | F7: 64 / F9: 80 (cap 64 tras Fang en #98) / F10: 64 (clamp en #2285) | Infinito (`loops=0`) | Es la base |
| Invencibilidad (monitor) | — | #1828 | #1742 | `Invincible` | 32 | 90 | 1 vez (`loops=1`) | Reemplaza ch32 (se corta la del nivel). Al terminar `Invincible`, #1826 (F9) o #1745 (F10) **reinician** la del nivel desde el principio |
| Zapatillas de velocidad | — | #1827 | #1741 | `SpeedShoes` | 32 | 90 | 1 vez (`loops=1`) | Reemplaza ch32. Al terminar, #1826 (F9) o #1745 (F10) **reinician** la del nivel |
| Super Sonic / Tails / Knuckles | — | #1829 | #1743 | `Preview 4` | 32 | 100 | Infinito (`loops=0`) | Reemplaza ch32. Si rings == 0 (#224 F9 / #150 F10) o cancela (#2274 F9 / #2233 F10), se detiene con `code=6` y la del nivel vuelve desde el inicio |
| Monitor Super Form (jingle corto) | — | #1222 | #1136 (#1137 restaura nivel si G191 inactivo) | `invincibility` | 32 | defecto | 1 vez (`loops=1`) | Reemplaza ch32 (en F10 primero hace `code=15 [32]`). Al terminar, vuelve música del nivel desde el inicio |
| Monitor Feather | — | #2281 | — | `Feather` | 32 | defecto | 1 vez (`code=11`) | Reemplaza ch32 |
| Minijefe Fang | — | #94 (fade ch32 `-1`/tick), #95 (arranca), #96 (si Super), #97/#98 (sube tras vencer), #141/#142 (detiene) | — | `Fang Boss 1` | **20** | 90 | 1 vez (`code=11`) | Si no es Super: baja ch32 a 0 y luego la sube a 64 (sigue corriendo o muda). Si es Super: **pausa** `Preview 4` (`code=7`) y la **reanuda** desde donde quedó (`code=8`) en #142 |
| Jefe Eggman (fase normal / entrada) | — | #1960 (fade ch32), #1961/#1962 (arranca `boss`), #2024 (`code=15 [32]` al caer) | #1876/#1877 (fade), #1878 (corta nivel y arranca `boss`), #1942 (vol ch32 = 0 al caer) | `boss` | 32 | 70 (#1961/#1962/#1878) | 1 vez (`code=11`) | En F9/F10 detiene ch32 (`code=15` en F9, `code=6` en F10) y reproduce `boss` |
| Jefe Eggman (estado `Master_Level.Y == 1` en grupo de música) | — | #1830 | #1744 (**bug**: `code=17 [75, 60]`) | `boss` | 32 | F9: 64 / F10: **SIN CONFIRMAR** (por typo canal 75) | Infinito (`loops=0`) | Reemplaza ch32 |
| Ahogo (`EvenMoreValues.M > 1280`) | — | #1806 | #1721 | `drown` | 32 | defecto | 1 vez (`code=11`) | Reemplaza ch32 |
| Fin de acto | — | #2089 | #2007 | `zoneend` | **F9**: 31 / **F10**: auto | defecto | 1 vez | En F9/F10, `Active 44` (#2062 F9 / #1980 — **no**: en F10 #2030 corta `Final Fall Zone (2007)` con `code=6`). F9 #2062 hace `code=15 [32]` al destruir la cápsula |
| Game Over | — | #652 | #578 | `00game over` | auto | defecto | 1 vez (`code=0`) | Previamente #648 (F9) / #574 (F10) hacen `code=15 [32]` |
| Pausa (tecla `Enter` / `13`) | #311 / #312 | #1840 / #1841 | #1755 / #1756 | — | 31, 32, 16 + todos | — | — | Pausa ch31, ch32, ch16, `Preview 4` y `code=24` (`Pause all`); al reanudar, `code=14` + `code=8` + `code=25` |

---

## 3. Cruce con el port

### Hallazgos globales del catálogo (`port/assets/audio/audio.json`)

- **Faltan en `port/assets/audio/audio.json`**: **0** muestras de F7, F9 o F10. Las 75 muestras referenciadas por `Sample('...')` existen en `audio.json` por su campo `nombre`.
- **Nombres heredados inexistentes en `audio.json`** (solo aparecen dentro de `Sound.expr_10(...)` en `code=32`): `Music_TestLevel`, `Music_SuperSonic`, `sk_robotnik1`.
- **Desajuste `nombre` vs `id`**: **53 de las 75** muestras tienen un `id` diferente al nombre del `.mfa` (normalizado a minúsculas y guiones bajos; p. ej. `"Sound_Jump"` → `sound_jump`, `"Final Fall Act 1"` → `final_fall_act_1`, `"A cheap trick"` → `a_cheap_trick`, `"Secret!"` → `secret`).
- **Problema actual en `AudioCatalog`**: `port/engine/audio/audio_catalog.gd` solo indexa por `id` (`_by_id`), no por `nombre`. Sin embargo, la simulación emite los **nombres del `.mfa`**, así que al conectar `GameAudio` hará falta un mapa o índice por `nombre`.

### Tabla de cruce por muestra

| Muestra (`.mfa`) | `id` en `audio.json` | Quién la pide hoy en `port/engine/simulation/` | Coincide `nombre == id` |
|---|---|---|---|
| `Sound_Jump` | `sound_jump` | `player.gd:989` (`sound_requested`, constante `WALLJUMP_LEAP_SOUND`; salto normal: no lo pide nadie) | No |
| `peelout_charge` | `peelout_charge` | `player.gd:843` (`sound_requested`, `PEELOUT_CHARGE_SOUND`) | Sí |
| `dash` | `dash` | `player.gd:858,1098` (`sound_requested`, `PEELOUT_DASH_SOUND`) | Sí |
| `walljump` | `walljump` | `player.gd:931` (`sound_requested`, `WALLJUMP_STICK_SOUND`) | Sí |
| `25` | `25` | `player.gd:1026` (`sound_requested`, `ROTATE_GRAB_SOUND`) | Sí |
| `39lo` | `39lo` | `knux_rock.gd:177` (`sound_requested`, `KNUX_ROCK_BREAK_SOUND`); `fang_boss.gd:616,623,699` (`sound_requested`, `FANG_SOUND_BOOM`); `eggman_boss.gd:516` (`sound_requested`, `EGGMAN_SOUND_BOOM`) | Sí |
| `WarpRing` | `warpring` | `giant_ring.gd:114` (`sound_requested`, `GIANT_RING_SOUND`) | No |
| `Sound_Destroy` | `sound_destroy` | `monitor.gd:138` (monitor roto); `capsule.gd:158` (`level.act_end.sound_requested`); badniks: ya no (usan `Explosion`, A152) | No |
| `twinkie star` | `twinkie_star` | `signpost.gd:138,154` (`level.act_end.sound_requested`) | No |
| `zoneend` | `zoneend` | `act_end.gd:156` (`sound_requested`) | Sí |
| `Blip` | `blip` | `act_end.gd:188,195` (`sound_requested`) | No |
| `Jingle` | `jingle` | `act_end.gd:204` (`sound_requested`) | No |
| `boss` | `boss` | `act_end.gd:298` (`sound_requested`); `eggman_boss.gd:180,183,229,517` (`music_requested`, `EGGMAN_MUSIC_BOSS`) | Sí |
| `54` | `54` | `level_triggers.gd:279` (`sound_requested`, vía `FinalFallRules.TRIGGER_SECRET_SOUND_FF1`) | Sí |
| `Secret!` | `secret` | `level_triggers.gd:279` (`sound_requested`, vía `FinalFallRules.TRIGGER_SECRET_SOUND_FF2`) | No |
| `Fang Boss 1` | `fang_boss_1` | `fang_boss.gd:176,363,620` (`music_requested`, `FANG_MUSIC_BOSS`) | No |
| `Final Fall Act 1` | `final_fall_act_1` | `fang_boss.gd:374` (`music_requested`, `FANG_MUSIC_LEVEL`); `eggman_boss.gd:210,228` (`music_requested`, `EGGMAN_MUSIC_LEVEL`) | No |
| `Preview 4` | `preview_4` | `fang_boss.gd:365,373,619` (`music_requested`, `FANG_MUSIC_SUPER`) | No |
| `A cheap trick` | `a_cheap_trick` | `fang_boss.gd:408` (`sound_requested`, `FANG_SOUND_TAUNT`) | No |
| `Sound_Release` | `sound_release` | `fang_boss.gd:474` (`sound_requested`, `FANG_SOUND_SHOT`; spindash: no lo pide nadie) | No |
| `2c` | `2c` | `fang_boss.gd:572,603` (`sound_requested`, `FANG_SOUND_HIT`); `eggman_boss.gd:471,509` (`sound_requested`, `EGGMAN_SOUND_HIT`) | Sí |
| `Shoot1` | `shoot1` | `eggman_boss.gd:335` (`sound_requested`, `EGGMAN_SOUND_SHOT`; Shooter bot: no lo pide nadie) | No |
| `00game over` | `00game_over` | no lo pide nadie | No |
| `15` | `15` | no lo pide nadie | Sí |
| `18flame` | `18flame` | no lo pide nadie | Sí |
| `20lightning` | `20lightning` | no lo pide nadie | Sí |
| `23` | `23` | no lo pide nadie | Sí |
| `32` | `32` | `player.gd:170` (`sound_requested`, `SampleNames.HURT_UNDERWATER`, al morir bajo el agua) | Sí |
| `39` | `39` | no lo pide nadie | Sí |
| `39short` | `39short` | no lo pide nadie | Sí |
| `49check` | `49check` | no lo pide nadie | Sí |
| `Bounce` | `bounce` | no lo pide nadie | No |
| `Breathe` | `breathe` | no lo pide nadie | No |
| `Bumper` | `bumper` | `motobug.gd:65` (`request_sound`, `ObjectSampleNames.BUMPER`, al rebotar sobre un Motobug parado) | No |
| `Doomsday (2007)` | `doomsday_2007` | no lo pide nadie | No |
| `drown` | `drown` | no lo pide nadie | Sí |
| `EnterSS` | `enterss` | no lo pide nadie | No |
| `Feather` | `feather` | no lo pide nadie | No |
| `Final Fall Zone (2007)` | `final_fall_zone_2007` | no lo pide nadie | No |
| `Flameball shot` | `flameball_shot` | no lo pide nadie | No |
| `Impact1` | `impact1` | no lo pide nadie | No |
| `Invincible` | `invincible` | no lo pide nadie | No |
| `invincibility` | `invincibility` | no lo pide nadie | Sí |
| `its supa time!` | `its_supa_time` | no lo pide nadie | No |
| `KC_42` | `kc_42` | no lo pide nadie | No |
| `Music transition` | `music_transition` | no lo pide nadie | No |
| `Phut!` | `phut` | no lo pide nadie | No |
| `son3k_003b` | `son3k_003b` | no lo pide nadie | Sí |
| `son3k_025b` | `son3k_025b` | no lo pide nadie | Sí |
| `Sound_AquaticShieldGet` | `sound_aquaticshieldget` | no lo pide nadie | No |
| `Sound_BlueShieldGet` | `sound_blueshieldget` | no lo pide nadie | No |
| `Sound_Carni_Thing` | `sound_carni_thing` | no lo pide nadie | No |
| `Sound_Charging` | `sound_charging` | no lo pide nadie | No |
| `Sound_CollapsingPlatform` | `sound_collapsingplatform` | no lo pide nadie | No |
| `Sound_FlameShieldGet` | `sound_flameshieldget` | no lo pide nadie | No |
| `Sound_Flipper` | `sound_flipper` | no lo pide nadie | No |
| `Sound_Hurt` | `sound_hurt` | no lo pide nadie | No |
| `Sound_LoseRings` | `sound_loserings` | no lo pide nadie | No |
| `Sound_MagneticShieldGet` | `sound_magneticshieldget` | no lo pide nadie | No |
| `Sound_Ring` | `sound_ring` | no lo pide nadie | No |
| `Sound_Skidding` | `sound_skidding` | no lo pide nadie | No |
| `Sound_Spin` | `sound_spin` | no lo pide nadie | No |
| `Sound_Spindash` | `sound_spindash` | no lo pide nadie | No |
| `Sound_Spring` | `sound_spring` | no lo pide nadie | No |
| `Sound_TailsFly` | `sound_tailsfly` | no lo pide nadie | No |
| `Sound_TailsFlyTired` | `sound_tailsflytired` | no lo pide nadie | No |
| `Sound_Teleport` | `sound_teleport` | no lo pide nadie | No |
| `Sound_TeleportFire` | `sound_teleportfire` | no lo pide nadie | No |
| `Sound_WaterSplash` | `sound_watersplash` | no lo pide nadie | No |
| `SpeedShoes` | `speedshoes` | no lo pide nadie | No |
| `Spring Monitor` | `spring_monitor` | no lo pide nadie | No |
| `Super Cancel` | `super_cancel` | no lo pide nadie | No |
| `wee boom` | `wee_boom` | no lo pide nadie | No |
| `Whistle` | `whistle` | no lo pide nadie | No |

> Nota: `effect_requested` en `player.gd`, `fang_boss.gd`, `eggman_boss.gd` y `giant_ring.gd` pide efectos visuales (explosiones, polvo, chispas), no audio. Ya la escuchan `port/engine/presentation/level/level_effects.gd` y `port/engine/presentation/player/player_effects.gd`.

### Decisión del port: explosión del badnik (A152)

- **`Explosion`** (`explosion`, `efectos/explosion.wav`) no la usa ningún evento de los frames portados del `.mfa`, pero el port la exporta y `badnik.gd` la pide al destruir un badnik (`ObjectSampleNames.BADNIK_DESTROY`), en lugar de `Sound_Destroy`. Es **decisión de Zuy** (A152), no del original de Community's Cut: allí `Explosion` es la muestra de la demo original y queda sin uso en los frames portados. `boom` es el mismo archivo: no se exporta.
- `Sound_Destroy` sigue siendo la de monitores (`monitor.gd`) y la cápsula (`capsule.gd`); los badniks ya no la piden.

---

## 4. Defectos del original (regla 11b)

| ID | Frame / Evento | Defecto en el `.mfa` | Corrección propuesta en el port |
|---|---|---|---|
| D1 | **F10 #1744** | `Set channel volume [75, 60]` para la música `boss` en `Master_Level.Y == 1`. Clickteam Fusion solo tiene canales `1..32`; el `75` es un error de dedo por `32` (en F9 #1830 es `[32, 64]`). | Reproducir `boss` en el canal de música normal a volumen 64 (igual que F9 #1830) o 70 (igual que #1878). |
| D2 | **F9 #1961 vs #1962** | Eventos duplicados para iniciar la música del jefe Eggman: #1962 es copia de #1961 sin la condición `Player_SensorBottomBig overlaps bossplatform`, así que dispara al instante sin pisar la plataforma. | Mantener una sola transición de música de jefe controlada por la simulación (`EggmanBoss`). |
| D3 | **F10 #983, #984, #987** vs **F7 #231, #261; F9 #1058, #1059, #1063** | En F7 y F9 los rings alternan canales `8..15` con paneo L/R (`-100/+100`). En F10 usan `code=0` (canal libre, sin paneo). | Unificar en el port: alternar paneo estéreo de rings en todos los actos (o decidir con Zuy si se prefiere mono). |
| D4 | **F9 #2089** vs **F10 #2007** | `zoneend` se reproduce en canal `31` en Acto 1 (`code=11 [..., 31]`), pero en canal libre (`code=0`) en Acto 2. | Usar siempre el mismo canal/bus de jingles de fin de acto. |
| D5 | **F10 #1740** vs **#1745** | Al iniciar Acto 2 (`Start of Frame`), #1740 arranca **`Final Fall Act 1`** en ch32 a vol 80 aunque la música del Acto 2 es `Final Fall Zone (2007)`. Probable resto de copiar eventos del Acto 1 (**SIN CONFIRMAR** si es intencionado durante la escena inicial antes de `Music transition` #2160). | Confirmar en el original si la escena inicial debe sonar con Acto 1 o con Acto 2; en el port fijar la pista explícitamente en `ZoneRules` / presentación. |
| D6 | **F9 #1222** vs **F10 #1136, #1137** | Al tomar `MonitorIcon_SuperForm`, F10 detiene ch32 (`code=15 [32]`) antes de `Whistle`+`invincibility` y añade #1137 para restaurar la música del nivel si G191 está inactivo. F9 omite ambos. | En el port gestionar `invincibility` como estado de música con restauración automática al terminar, igual en ambos actos. |
| D7 | **F9 #1826, #1828-#1830; F10 #1742-#1745** | Las acciones `code=32` referencian muestras antiguas que no existen en este `.mfa`: `'Music_TestLevel'`, `'Music_SuperSonic'` y `'sk_robotnik1'`. | Ignorar `code=32` en el port; usar los volúmenes explícitos (`code=17`) de las pistas reales. |
| D8 | **F9 #5** (`[G-]`) | Evento suelto fuera de grupo que dispara `2c` al activarse el grupo 214 (Eggman) con `Run this event once` (`code=-6`). | No reproducir `2c` al activar la pelea de Eggman; es un resto de depuración. |
| D9 | **F9 #1060; F7 #232, #262** | Evento `Always` (`0 == 0`) que fija volumen=100 y paneo `-100/+100` en canales `8..15` **cada tick**. | Configurar paneo solo al reproducir cada ring, no en cada tick. |
| D10 | **F9 #2115; F10 #2033** (`twinkie star`), **F9 #758/#759; F10 #684/#685** (`Phut!`), **F9 #1398; F10 #1313** (`25`) | Eventos con `Sound (code=0)` sin `Only one action when event loops` (`code=-7`): si la condición sigue siendo cierta varios ticks (p. ej. cartel fuera de pantalla antes de destruirse, empuje continuo en pared), el sonido puede dispararse **en cada tick**. | En el port emitir el sonido una sola vez en la transición de estado. |
| D11 | **F9 #2131** vs **F10 #2058** | El secreto de zona usa `54` en Acto 1 y `Secret!` en Acto 2 sin motivo documentado en el `.mfa`. | Ya parametrizado en `FinalFallRules` (`TRIGGER_SECRET_SOUND_FF1` / `TRIGGER_SECRET_SOUND_FF2`); si se quiere unificar, decisión de Zuy. |
| D12 | **F9 #1171** vs **F10** | En Acto 2 falta el grupo del monitor `Monitor_Spring [Yellow]` (`Spring Monitor`). | Solo relevante si se coloca ese monitor en Acto 2; la lógica de monitor debe compartir el mismo sonido para ambos colores. |
