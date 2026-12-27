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

### Arquitectura actual de audio (`port/engine/audio/`, `port/engine/presentation/level/`)

- **Catálogo (`port/engine/audio/audio_catalog.gd`)**: lee `res://assets/audio/audio.json`, `res://assets/audio_demo/audio.json` y el `audio.json` de la zona activa mediante `set_zone()`. Ya indexa tanto por `id` (`_by_id`) como por `nombre` de Fusion (`_id_by_name`, `find_id()`, `resolve()`). Las 75 muestras referenciadas por F7, F9 y F10 existen en `audio.json`.
- **Nombres heredados inexistentes en `audio.json`** (solo aparecen dentro de `Sound.expr_10(...)` en `code=32`): `Music_TestLevel`, `Music_SuperSonic`, `sk_robotnik1`.
- **Desajuste `nombre` vs `id`**: 53 de las 75 muestras tienen un `id` diferente al nombre del `.mfa` (normalizado a minúsculas y guiones bajos); `AudioCatalog.resolve()` lo resuelve de forma transparente.
- **Efectos (`port/engine/presentation/level/level_audio.gd`)**: conecta `sound_requested` y `sound_stopped` del nivel (y en vuelo: `FlightPlayer`, `FlightHazards` y `FlightBoss`). Ignora las muestras que devuelve `SampleNames.is_music_sample()`. Para `SampleNames.RING` alterna paneo izquierdo/derecho en todos los actos (unifica D3). Las muestras en `SampleNames.LOOPED` (`"Sound_TailsFly"`, `"Sound_TailsFlyTired"`) se reproducen en bucle.
- **Música y prioridades (`port/engine/presentation/level/level_music.gd`)**: controla la pista activa de mayor a menor prioridad:
  1. `GAME_OVER` (`SampleNames.GAME_OVER` = `"00game over"`, `VOLUME_GAME_OVER` = `100`, 1 vez)
  2. `ACT_END` (`SampleNames.ACT_END` = `"zoneend"`, `VOLUME_ACT_END` = `100`, 1 vez)
  3. `DEAD` (silencio hasta reaparecer cuando todos los jugadores caen)
  4. `DROWN` (`SampleNames.DROWN` = `"drown"`, `VOLUME_DROWN` = `100`, 1 vez; cuando `p.air_left <= AIR_COUNTDOWN_START`)
  5. `BOSS_DEFEATED_SILENCE` (silencio tras derrotar al jefe final del acto hasta `zoneend`)
  6. `BOSS` (pista y volumen pedidos por `BossActor.music_requested`)
  7. `SUPER` (`SampleNames.SUPER_MUSIC` = `"Preview 4"`, `VOLUME_SUPER` = `100`, bucle; guarda y reanuda posición al pausarla un jefe)
  8. `SUPER_FORM_JINGLE` (`SampleNames.SUPER_FORM_JINGLE` = `"invincibility"`, `VOLUME_DEFAULT` = `100`, 1 vez)
  9. `INVINCIBLE` (`SampleNames.INVINCIBLE` = `"DemoInvincibility"`, `VOLUME_INVINCIBLE` = `90`, 1 vez; viene de `port/assets/audio_demo/audio.json`, no de `"Invincible"` del `.mfa`)
  10. `FEATHER` (`SampleNames.FEATHER` = `"Feather"`, `VOLUME_FEATHER` = `65`, 1 vez)
  11. `SPEED_SHOES` (`SampleNames.SPEED_SHOES` = `"DemoSpeedShoes"`, `VOLUME_SPEED_SHOES` = `70`, 1 vez; viene de `port/assets/audio_demo/audio.json`, no de `"SpeedShoes"` del `.mfa`)
  12. `LEVEL` (pista de `ZoneRules`, con fases `INTRO`, `TRANSITION` y `MAIN`; al terminar `INVINCIBLE`, `FEATHER`, `SPEED_SHOES` o `SUPER`, vuelve a `LEVEL`)
  - Al tomar otro monitor mientras dura `INVINCIBLE` o `FEATHER` (si sube `invincibility_time` o `feather_time`), `LevelMusic` reinicia la pista desde el inicio.

### Tabla de cruce por muestra (F7 / F9 / F10 y motor)

| Muestra (`.mfa`) | `id` en `audio.json` | Quién la pide hoy en `port/engine/` o `port/levels/` |
|---|---|---|
| `Sound_Jump` | `sound_jump` | `player_air.gd` (`SampleNames.JUMP`); `player_hang.gd` (`SampleNames.JUMP`); `sonic_wall_jump.gd` (`WALLJUMP_LEAP_SOUND`); `act2_scene_fang.gd` |
| `Sound_Spin` | `sound_spin` | `player_roll.gd` (`_restart_sound(SampleNames.SPIN)`) |
| `Sound_Skidding` | `sound_skidding` | `player_ground.gd` (`SampleNames.SKID`) |
| `Sound_Spindash` | `sound_spindash` | `player_roll.gd` (`SampleNames.SPINDASH`, también `sound_stopped` al soltar) |
| `Sound_Release` | `sound_release` | `player_roll.gd` (`SampleNames.SPINDASH_RELEASE`); `fang_boss.gd` (`FANG_SOUND_SHOT`) |
| `peelout_charge` | `peelout_charge` | `sonic_peelout.gd` (`_restart_sound(PEELOUT_CHARGE_SOUND)`) |
| `dash` | `dash` | `sonic_peelout.gd` / `sonic_chaos_dash.gd` (`PEELOUT_DASH_SOUND`); `player_roll.gd` (`SampleNames.DASH`); `level_audio.gd` (vuelo, `boost_started`); `flight_boss.gd` (`SampleNames.DASH`); `act2_scene_eggman.gd`, `act2_scene_metal.gd`; `metal_sonic.gd` (`METAL_SOUND_ENTRY`) |
| `walljump` | `walljump` | `sonic_wall_jump.gd` (`WALLJUMP_STICK_SOUND`) |
| `25` | `25` | `player_hang.gd` (`ROTATE_GRAB_SOUND`) |
| `Sound_Ring` | `sound_ring` | `ring.gd`, `touch_response.gd`, `flight_hazards.gd` (`SampleNames.RING`); `monitor.gd` (`ObjectSampleNames.RING`, `10rings`); `special_stage_audio.gd` (`SFX_RING`, estéreo L/R) |
| `Sound_Hurt` | `sound_hurt` | `player.gd` (`SampleNames.HURT`, en `dead` y `hurt`); `metal_sonic.gd` (`METAL_SOUND_HURT`) |
| `32` | `32` | `player.gd` (`SampleNames.HURT_UNDERWATER`, al morir bajo el agua sin ahogo) |
| `Sound_LoseRings` | `sound_loserings` | `level.gd` (`SampleNames.LOSE_RINGS`); `level_audio.gd` (vuelo, `rings_lost`); `special_stage_audio.gd` (`SFX_LOSE_RINGS`) |
| `Sound_BlueShieldGet` | `sound_blueshieldget` | `monitor.gd` (`ObjectSampleNames.SHIELD_BLUE`) |
| `Sound_MagneticShieldGet` | `sound_magneticshieldget` | `monitor.gd` (`ObjectSampleNames.SHIELD_MAGNETIC`) |
| `Sound_FlameShieldGet` | `sound_flameshieldget` | `monitor.gd` (`ObjectSampleNames.SHIELD_FLAME`) |
| `Sound_AquaticShieldGet` | `sound_aquaticshieldget` | `monitor.gd` (`ObjectSampleNames.SHIELD_AQUATIC`) |
| `18flame` | `18flame` | `player_shield_moves.gd` (`SampleNames.SHIELD_FIRE_DASH`) |
| `20lightning` | `20lightning` | `player_shield_moves.gd` (`SampleNames.SHIELD_LIGHTNING_JUMP`) |
| `15` | `15` | `player_water.gd` (`SampleNames.SHIELD_EXTINGUISH`, al apagar escudo de fuego/rayo bajo el agua) |
| `Bounce` | `bounce` | `player_shield_moves.gd` (`SampleNames.SHIELD_BUBBLE_BOUNCE`); `fluffy_cloud.gd` |
| `Spring Monitor` | `spring_monitor` | `monitor.gd` (`ObjectSampleNames.SPRING_MONITOR`, `spring_red` y `spring_yellow`) |
| `KC_42` | `kc_42` | `monitor.gd` (`ObjectSampleNames.ONE_UP`) |
| `Whistle` | `whistle` | `monitor.gd` (`ObjectSampleNames.SUPER_FORM`) |
| `its supa time!` | `its_supa_time` | no lo pide nadie |
| `Super Cancel` | `super_cancel` | no lo pide nadie |
| `Sound_TailsFly` | `sound_tailsfly` | `tails_flight.gd` (`SOUND_FLY`, en bucle `SampleNames.LOOPED`) |
| `Sound_TailsFlyTired` | `sound_tailsflytired` | `tails_flight.gd` (`SOUND_TIRED`, en bucle `SampleNames.LOOPED`) |
| `Phut!` | `phut` | `player_terrain.gd` (`SampleNames.WALL_HIT`); `launcher.gd`; `knuckles_climb.gd` (`CLIMB_GRAB_SOUND = "phut"`, `id` directo en `audio.json`) |
| `Impact1` | `impact1` | `ice_piston.gd` (`ICE_PISTON_SOUND_LAND`); `icicle.gd` (`PP_ICICLE_IMPACT_SOUND`); `fang_arena.gd` (`FANG_ARENA_SOUND_IMPACT`); `fang_vehicle.gd` (`PP_FANG2_SOUND_IMPACT`) |
| `Sound_Spring` | `sound_spring` | `spring.gd` (`ObjectSampleNames.SPRING`) |
| `Sound_Destroy` | `sound_destroy` | `monitor.gd` (`ObjectSampleNames.DESTROY`); `capsule.gd` (`level.act_end.sound_requested`) |
| `Bumper` | `bumper` | `motobug.gd` (`ObjectSampleNames.BUMPER`) |
| `Shoot1` | `shoot1` | `shooter_bot.gd`, `spiker_a.gd`, `spiker_b.gd` (`ObjectSampleNames.SHOOT`); `eggman_boss.gd` (`EGGMAN_SOUND_SHOT`); `fang_vehicle.gd` (`PP_FANG2_SOUND_SHOT`) |
| `Flameball shot` | `flameball_shot` | no lo pide nadie |
| `wee boom` | `wee_boom` | no lo pide nadie |
| `Sound_CollapsingPlatform` | `sound_collapsingplatform` | `platform_fall.gd` (`ObjectSampleNames.PLATFORM_FALL`) |
| `Sound_Flipper` | `sound_flipper` | no lo pide nadie |
| `Sound_Carni_Thing` | `sound_carni_thing` | no lo pide nadie |
| `Sound_Charging` | `sound_charging` | no lo pide nadie |
| `Sound_TeleportFire` | `sound_teleportfire` | `hidden_palace_room.gd` (`Data.ARRIVAL_SOUND`) |
| `Sound_Teleport` | `sound_teleport` | no lo pide nadie |
| `Sound_WaterSplash` | `sound_watersplash` | `player_water.gd` (`SampleNames.WATER_SPLASH`) |
| `Breathe` | `breathe` | no lo pide nadie |
| `bells` | `bells` | `player_water.gd` (`SampleNames.AIR_BELLS`) |
| `49check` | `49check` | `lamp_post.gd` (`ObjectSampleNames.LAMP_POST`) |
| `WarpRing` | `warpring` | `giant_ring.gd` (`GIANT_RING_SOUND`) |
| `EnterSS` | `enterss` | `emerald_departure.gd`, `hidden_palace_room.gd` (`SampleNames.SPECIAL_STAGE_ENTER`) |
| `twinkie star` | `twinkie_star` | `signpost.gd` (`level.act_end.sound_requested`) |
| `Blip` | `blip` | `act_end.gd`; `special_stage_audio.gd` (`SFX_RESULTS_BLIP`) |
| `Jingle` | `jingle` | `act_end.gd`; `special_stage_audio.gd` (`SFX_RESULTS_JINGLE`) |
| `54` | `54` | `level_triggers.gd` (`FinalFallRules.TRIGGER_SECRET_SOUND_FF1`); `special_stage_audio.gd` (`SFX_SUPER_UNLOCKED`) |
| `Secret!` | `secret` | `level_triggers.gd` (`FinalFallRules.TRIGGER_SECRET_SOUND_FF2`) |
| `A cheap trick` | `a_cheap_trick` | `fang_boss.gd` (`FANG_SOUND_TAUNT`) |
| `2c` | `2c` | `act_end.gd` (`BOSS_PLATFORMS_SOUND`); `fang_boss.gd` (`FANG_SOUND_HIT`); `eggman_boss.gd` (`EGGMAN_SOUND_HIT`); `act2_boss.gd`; `flight_boss.gd` (`SampleNames.FLIGHT_HIT`); `eggman_cyclone.gd` (`PP_EGG_SOUND_HIT`); `fang_arena.gd`; `eggman_pendulum.gd` (`PP_PEND_SOUND_HIT`); `fang_vehicle.gd` (`PP_FANG2_SOUND_HIT`); `icer.gd` (`ICER_SOUND_BREAK`); `special_stage_audio.gd` (`SFX_BOMB_HIT`) |
| `39lo` | `39lo` | `knux_rock.gd` (`KNUX_ROCK_BREAK_SOUND`); `crumbling_block.gd` (`ObjectSampleNames.CRUMBLING_BLOCK_FALL`); `fang_boss.gd` (`FANG_SOUND_BOOM`); `eggman_boss.gd` (`EGGMAN_SOUND_BOOM`); `act2_boss.gd` (`FF2_METEOR_SOUND`, `EGGMAN_SOUND_BOOM`); `act2_scene_fang.gd`; `flight_hazards.gd` (`SampleNames.FLIGHT_EXPLOSION`); `eggman_cyclone.gd` (`PP_EGG_SOUND_BOOM`); `fang_arena.gd`; `eggman_pendulum.gd` (`PP_PEND_SOUND_BOOM`); `fang_vehicle.gd` (`PP_FANG2_SOUND_BOOM`); `collapsing_bridge.gd` (`PP_BRIDGE_BREAK_SOUND`); `icicle.gd` (`PP_ICICLE_BREAK_SOUND`) |
| `39short` | `39short` | `flight_hazards.gd` (`SampleNames.FLIGHT_EXPLOSION_SHORT`); `death_egg_fall_sim.gd` (`SFX_LASER_2`); `fang_arena.gd` (`FANG_ARENA_SOUND_BOMB`) |
| `son3k_025b` | `son3k_025b` | `flight_boss.gd` (`SampleNames.FLIGHT_LASER_CHARGE`, también `sound_stopped`); `act2_boss.gd` (`FF2_BOSS_SOUND_CHARGE`, también `sound_stopped`) |
| `son3k_003b` | `son3k_003b` | `flight_boss.gd` (`SampleNames.FLIGHT_LASER_SHOT`); `act2_boss.gd` (`FF2_BOSS_SOUND_SHOT`); `death_egg_fall_sim.gd` (`SFX_LASER_1`) |
| `39` | `39` | `flight_boss.gd` (`SampleNames.FLIGHT_BOSS_DEFEAT`) |
| `23` | `23` | `level_audio.gd` (`SampleNames.FLIGHT_DEFEAT`, cuando `FlightPlayer` emite `defeated`) |
| `Music transition` | `music_transition` | `final_fall_rules.gd` (`MUSIC_ACT_2_TRANSITION`); `act2_scene_eggman.gd` (`EGG_MUSIC_TRANSITION`) |
| `Doomsday (2007)` | `doomsday_2007` | `the_doomsday.gd` (`MUSIC_TRACK`, vol `64`, vía `LevelAudio.attach_flight`) |
| `Final Fall Act 1` | `final_fall_act_1` | `final_fall_rules.gd` (`MUSIC_ACT_1`, vol `80`); `fang_boss.gd` (`FANG_MUSIC_LEVEL`); `eggman_boss.gd` (`EGGMAN_MUSIC_LEVEL`) |
| `Final Fall Zone (2007)` | `final_fall_zone_2007` | `final_fall_rules.gd` (`MUSIC_ACT_2`, vol `64`); `act2_scene_eggman.gd` (`EGG_MUSIC_MAIN`); `act2_boss.gd` (`FF2_BOSS_MUSIC_LEVEL`) |
| `Fang Boss 1` | `fang_boss_1` | `fang_boss.gd` (`FANG_MUSIC_BOSS`, vol `90`); `fang_arena.gd` (`FANG_ARENA_MUSIC_BOSS_VOLUME` = `64`) |
| `boss` | `boss` | `act_end.gd`; `eggman_boss.gd` (`EGGMAN_MUSIC_BOSS`, vol `70`); `act2_boss.gd` (`FF2_BOSS_MUSIC`, vol `70`); `eggman_cyclone.gd` (`PP_EGG_MUSIC_BOSS`, vol `70`); `eggman_pendulum.gd` (`PP_PEND_MUSIC_BOSS`, vol `70`) |
| `Preview 4` | `preview_4` | `level_music.gd` (`SampleNames.SUPER_MUSIC`, vol `100`); `fang_boss.gd` (`FANG_MUSIC_SUPER`, pausa/reanuda); `fang_arena.gd` |
| `invincibility` | `invincibility` | `level_music.gd` (`SampleNames.SUPER_FORM_JINGLE`, vol `100`, 1 vez) |
| `Invincible` | `invincible` | Sustituida en el port por `DemoInvincibility` (`SampleNames.INVINCIBLE`, `port/assets/audio_demo/audio.json`) |
| `SpeedShoes` | `speedshoes` | Sustituida en el port por `DemoSpeedShoes` (`SampleNames.SPEED_SHOES`, `port/assets/audio_demo/audio.json`) |
| `Feather` | `feather` | `level_music.gd` (`SampleNames.FEATHER`, vol `65`, 1 vez) |
| `drown` | `drown` | `player_water.gd` (`SampleNames.DROWN`); `level_music.gd` (`State.DROWN`, vol `100`, 1 vez) |
| `zoneend` | `zoneend` | `act_end.gd`; `level_music.gd` (`SampleNames.ACT_END`, vol `100`, 1 vez); `special_stage_audio.gd` (`SFX_STAGE_CLEAR`) |
| `00game over` | `00game_over` | `level_music.gd` (`SampleNames.GAME_OVER`, vol `100`, 1 vez) |

### Fases especiales (`port/levels/emerald_stages/`)

`SpecialStageRun` (`special_stage_run.gd`) y `SpecialStageResults` (`special_stage_results.gd`) emiten identificadores lógicos por `sound_requested`, que `SpecialStageAudio` (`special_stage_audio.gd`) traduce a constantes de `SpecialStageConstants` (`special_stage_constants.gd`):

- **Música**: `MUSIC_SPECIAL_STAGE` (`"Special Stage"`, vol `75`, bucle), `SFX_STAGE_CLEAR` (`"zoneend"`, 1 vez).
- **Efectos**: `SFX_RING` (`"Sound_Ring"`, estéreo L/R), `SFX_JUMP` (`"jump"`), `SFX_TRACK_SWITCH` (`"Something is falling"`), `SFX_BOMB_HIT` (`"2c"`), `SFX_LOSE_RINGS` (`"Sound_LoseRings"`), `SFX_RING_CHECK_PASS` (`"49"`), `SFX_RING_CHECK_FAIL` (`"S3K_B2"`), `SFX_ROAD_APPEAR` (`"Island restored!"`), `SFX_ROAD_DISAPPEAR` (`"Road disappeared"`), `SFX_FALL_VOID` (`"You missed the road"`), `SFX_WARP_FADE` (`"S3K_6A"`), `SFX_EMERALD_SPAWN` (`"1d"`), `SFX_RESULTS_BLIP` (`"Blip"`), `SFX_RESULTS_JINGLE` (`"Jingle"`), `SFX_SUPER_UNLOCKED` (`"54"`).
- **Salida hacia Special Stage**: `emerald_departure.gd` llama directamente a `GameAudio.shared().play_effect(SampleNames.SPECIAL_STAGE_ENTER)` (`"EnterSS"`).

### Otras zonas y escenas en `port/levels/`

- **Hidden Palace (`port/levels/hidden_palace/`)**: música `MUSIC_TRACK` (`"Hidden Palace"`, vol `100`), llegada `ARRIVAL_SOUND` (`"Sound_TeleportFire"`), salida `SampleNames.SPECIAL_STAGE_ENTER` (`"EnterSS"`).
- **Cinemática de Knuckles (`port/levels/knuckles_cutscene/knuckles_cutscene_sim.gd`)**: música `MUSIC_ID` (`"knuckles_cutscene"`, vol `64`), efecto `SFX_EGGMOBILE` (`"eggmobile"`).
- **Death Egg Fall (`port/levels/the_doomsday/death_egg_fall/`)**: música `MUSIC_ID` (`"metal_attacks_cutscene_2007"`), efectos `SFX_METAL_ENTRY` (`"son3k_028b"`), `SFX_LASER_1` (`"son3k_003b"`), `SFX_LASER_2` (`"39short"`).
- **Destrucción de Angel Island (`port/levels/angel_island_destruction/`)**: `SampleNames.AID_GLOW` (`"Demo34"`), `SampleNames.AID_FINAL_FLASH` (`"Demo35"`), `SampleNames.AID_FRAGMENT` (`"Demo39"`), `SampleNames.AID_TORNADO_BOOM` (`"Explosion"`).
- **Peak Panic (`port/levels/peak_panic/`)**:
  - Jefe Fang 2 (`fang_vehicle.gd`): música `PP_FANG2_MUSIC` (`"Fang Boss 2"`, vol `95`), efectos `PP_FANG2_SOUND_HIT` (`"2c"`), `PP_FANG2_SOUND_IMPACT` (`"Impact1"`), `PP_FANG2_SOUND_SHOT` (`"Shoot1"`), `PP_FANG2_SOUND_BOOM` (`"39lo"`).
  - Jefe Metal Sonic (`metal_sonic.gd`): `METAL_SOUND_ENTRY` (`"dash"`), `METAL_SOUND_DROP` (`"Something is falling"`), `METAL_SOUND_IMPACT` (`"S3K_4E"`), `METAL_SOUND_HURT` (`"Sound_Hurt"`).
  - Objetos: `icer.gd` (`ICER_SOUND_FREEZE` = `"IcerFreeze"`, `ICER_SOUND_BREAK` = `"2c"`), `ice_piston.gd` (`ICE_PISTON_SOUND_LAND` = `"Impact1"`), `icicle.gd` (`PP_ICICLE_IMPACT_SOUND` = `"Impact1"`, `PP_ICICLE_BREAK_SOUND` = `"39lo"`), `collapsing_bridge.gd` (`PP_BRIDGE_BREAK_SOUND` = `"39lo"`), `fluffy_cloud.gd` (`SampleNames.SHIELD_BUBBLE_BOUNCE`), `launcher.gd` (`SampleNames.WALL_HIT`).

> Nota: `effect_requested` en `player.gd`, `fang_boss.gd`, `eggman_boss.gd` y `giant_ring.gd` pide efectos visuales (explosiones, polvo, chispas), no audio. La escuchan `port/engine/presentation/level/level_effects.gd` y `port/engine/presentation/player/player_effects.gd`.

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
