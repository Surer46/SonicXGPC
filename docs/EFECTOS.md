# Inventario de efectos visuales (Final Fall)

Referencia de objetos de efecto del `.mfa` original (Acto 1 = frame 9; Acto 2 = frame 10 cuando cambia el handle) y su estado en el port (`level_effects.gd` y `player_effects.gd`). Los efectos que dependen de habilidades de escudo, Super Sonic o Tails no se portan aquí.

| Objeto | Handle | Eventos (Acto 1) | Cuándo sale | Estado |
| --- | --- | --- | --- | --- |
| `Effects_Explosion01` | 424 | `#1255-#1259`, `#1287-#1288`, `#1320-#1321`, `#1658-#1663`, `#1682-#1688`, `#1715-#1719`, `#2171-#2176`, `#2193`, `#139`, `#185`, `#2022` | Al destruir badniks, explotar Asteron o explosiones de jefes | portado (`level_effects.gd`) |
| `Explosion 2` | 922 | G220 `#2143`, `#2145`, `#2146`, `#2149` (F10 `#2070`, `#2072`, `#2073`, `#2076`) | 3 pedazos lanzados con gravedad al aparecer `Effects_Explosion01` (anims 0..2) | nuevo (`level_effects.gd`, A48a) |
| `starl 3` | 1047 | G220 `#2143`, `#2144`, `#2146-#2148` (F10 `#2070`, `#2071`, `#2073-#2075`) | 3 emisores ocultos (`code=26`) lanzados con `Effects_Explosion01` que sueltan `Explosion` | nuevo (`level_effects.gd`, A48a) |
| `Explosion` | 913 | G220 `#2147` (F10 `#2074`) | Estela aditiva cada 100 ms (6 ticks) desde cada `starl 3` cerca del jugador | nuevo (`level_effects.gd`, A48a) |
| `badnikkillpoints` | 1069 | `#1658-#1663`, `#1682-#1688`, `#1715-#1719`, G229 `#2252-#2263` | Puntos flotantes al destruir badniks (en todos por decisión de Zuy) | portado (`level_effects.gd`) |
| `Effects_Explosion02` | 456 | `#1107-#1164`, `#2277-#2279` | Al romper un monitor | portado (`level_effects.gd`) |
| `MonitorIcon_*` | varios | G141-G156 `#1107-#1183`, `#2277-#2279`, `#2319-#2321` | Icono que sube al romper un monitor | portado (`level_effects.gd`) |
| `sparklegold` | 1084 (F10: 1332) | G9 `#161-#163` (F10 G6 `#95-#97`) | Destellos del anillo gigante | portado (`level_effects.gd`) |
| `Active 42` | 1116 | `#2055-#2057` | Destellos del letrero de fin de acto | portado (`level_effects.gd`) |
| `Knux Rocks 2` | 872 | `#2161-#2166` | Trozos al romper rocas de Knuckles | portado (`level_effects.gd`) |
| `Active 76..80` | 983, 1007, 1000, 996, 1042 | `#167`, `#185` | Restos de Fang | portado (`level_effects.gd`) |
| `crabexplode1` | 1074 | `#140`, `#144` | Explosión de Fang | portado (`level_effects.gd`) |
| `Boss Explosion` | 645 | `#2023` | Explosión del minijefe de Eggman | portado (`level_effects.gd`) |
| `Boss Destroy` | 900 | `#141-#142`, `#2024` | Destello de derrota de jefe | portado (`level_effects.gd`) |
| `Active 81` / `Active 82` | 1040 / 1048 | `#153`, `#158` | Estela y llamas del fuego de Eggman | portado (`level_effects.gd`) |
| `Active 7`, `6`, `4` / `Rotate Block` | 273, 264, 253 / 1022 | G208 `#1907-#1910`, `#2207-#2208` | Rueda y brazos del Rotate Block | portado (`level_effects.gd`) |
| `Peel Out Boom` | 546 (F10: 1336) | G3 `#45`, `#50-#51`, G86 `#720` | Destello aditivo al disparar peel-out o chaos dash | portado (`player_effects.gd`) |
| `starl 4` | 903 | G86 `#722-#724` | Destellos de estela del chaos dash | portado (`player_effects.gd`) |
| `Effects_Dust01` | 462 | G3 `#47-#48`, G191 `#1776-#1777` | Polvo al frenar (derrape) y al cargar peel-out | portado (`player_effects.gd`) |
| `Active 66` | 344 | G192 `#1780-#1785` | Polvo continuo del spindash | portado (`player_effects.gd`) |
| `Shield_*` (4 escudos) | 242, 471, 1003, 311, 1012 | G116-G119 `#991-#1034`, `#2299`, `#2302`, F10 `#931-#936`, `#961-#963` | Escudo visual alrededor del jugador (incluye impulso de fuego y caída de burbuja) | portado (`player_effects.gd`, A172) |
| `Active 30` | 1068 | G149 `#1201-#1203` | Estrellas de invencibilidad | portado (`player_effects.gd`) |
| `Effects_WaterSplash` | 213 | G120 `#1043`, `#1045` (F10 G117 `#969`, `#971`) | Salpicadura al entrar y salir del agua en `(X, altura del agua)` | nuevo (`player_effects.gd`, A48a) |
| `Bubble Small` | 1146 | G195 `#1800-#1801`, `#1816-#1818` (F10 `#1715-#1716`, `#1731-#1733`) | Burbujas del jugador bajo el agua sin escudo de agua | nuevo (`player_effects.gd`, A48a) |
| `Bubble Small 2` | 1154 | G195 `#1798`, `#1815`, `#1817`, `#1819-#1821` | Burbuja respirable desde `Active 48` (sin instancias en layout Acto 1/2) | espera a generador de burbujas (`Active 48`) |
| `Ring Flash` / `Ring Flash 2` | — | `#26`, `#653`, `#697`, `#1945`, `#2111` | Destello al recoger anillos / activar efectos | espera a vista de anillos recogidos |
| `LampPostStar` | — | `#14` | Estrellas giratorias del Lamp Post | espera a fase de pulido de Lamp Post |
| `Lightning Star 1..4` | 542, 362, 301, 179 | F10 G115 `#945-#948` | 4 chispas del doble salto del escudo eléctrico en direcciones 28, 0, 16 y 20 | portado (`player_effects.gd`, A172) |
| `Shield Flash` | — | F10 G115 `#949-#953` | Destello blanco (248, 252, 248) al usar el escudo eléctrico y al extinguirse el fuego | portado (`level_effects.gd`, `boss_flash.gd`, A172) |
| `Super Sonic 2` | — | `#60`, `#721` | Estela de Super Sonic | espera a Super Sonic |
| `secretsparkle` | — | `#2135` | Destello de secreto | espera a secretos / triggers |
| `bossexplod1` / `bossexplod3` | — | `#2153` | Escombros de plataforma `Active 74` | espera a plataforma `Active 74` |
| `Active object 5` / `6` | — | `#1309`, `#1311` | Destellos de proyectiles / ataques | espera a proyectiles de Crabmeat |
