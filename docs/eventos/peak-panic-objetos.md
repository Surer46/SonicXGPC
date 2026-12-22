# Peak Panic: objetos por familia (T147 / A156)

> **ESTADO: BLOQUEADA E INCOMPLETA.** El ejecutor no pudo leer `C:/ProyectosNE/SXGPC/.scratch/pp/`.
> Solo hay **nombres e instancias**, tomados de `docs/objetos-por-zona.md`.
> La agrupación en familias se deduce **solo del nombre**: está SIN CONFIRMAR.
> Estados, velocidades, temporizadores, colisión, daño, puntos, sonidos, animaciones,
> decoración y números de evento están **SIN CONFIRMAR** en todos los objetos.
> `objetos-por-zona.md` solo cuenta objetos colocados en el layout: faltan los que crean los eventos.

`—` indica que el objeto no está colocado en ese acto.

| Familia (deducida del nombre) | Objeto | Acto 1 | Acto 2 |
|---|---|---:|---:|
| Conejos | `bounceyrabbitbaby` | 9 | 7 |
| | `bounceyrabbit` | 8 | 6 |
| | `rabbitleft`, `rabbitright` (cada uno) | 5 | 7 |
| | `bounceyrabbitbabyggg` | — | 1 |
| Icer | `icer1` | 6 | 2 |
| | `icer2` | 5 | 1 |
| | `icerup1` | 3 | 1 |
| | `icerup2`, `icesblow1`, `iceblow2` (cada uno) | 3 | 2 |
| Crab | `crabfire`, `crabice` (cada uno) | 3 | 3 |
| | `crab bullet`, `crab bullet 2`, `crabexplode`, `crabexplode 2`, `crabexplode2` (cada uno) | — | 2 |
| Spiker | `spikerA` | 6 | 6 |
| | `spikerB` | 5 | 7 |
| | `spikerdown`, `spikerup` (cada uno) | 2 | — |
| | `spikerup 2` | 1 | — |
| | `spikeleftfireA/B`, `spikerightfireA/B` (cada uno) | 2 | 2 |
| | `spikeAleft`, `spikeAright` (cada uno) | 1 | 1 |
| Pinchos | `Spike` | 10 | 15 |
| Snowboard | `Snowboard` | 2 | — |
| | `Create snowboard`, `Embedded Snowboard` (cada uno) | 1 | — |
| | `snowtrailleft`, `snowtrailright` (cada uno) | 2 | — |
| | `snowtrail` | — | 2 |
| | `snowboard trick` | — | 7 |
| Nieve | `Snow 2` | 2 | — |
| | `Snow` | — | 2 |
| | `SnowValues` | — | 1 |
| Ciclón | `cyclone` | 2 | — |
| Bola de demolición | `Wrecking Ball base1` | 4 | 2 |
| | `Wrecking Ball base2` | 4 | 3 |
| | `Wrecking Ball cover1`, `cover2` (cada uno) | 1 | 1 |
| | `Wrecking Ball 2`, `3`, `4`; `Chain Link 4`, `5` (cada uno) | — | 3 |
| Puente que se cae | `collapsebridge` | 15 | 18 |
| Hielo | `freezeblock` | 2 | 1 |
| | `freezeblockbreak1` a `4` (cada uno) | 3 | 2 |
| Bloque flotante | `floatingblock` | 6 | — |
| Ataques | `leftattack`, `rightattack` (cada uno) | 2 | — |
| | `rightattack 2` | 1 | — |
| Jefe (¿Fang?) | `fangescape` | 1 | — |
| | `fangvehicle` | — | 1 |
| | `bossmash1`, `3`, `4`, `bossmash 2`, `4` a `11` (cada uno) | — | 2 |
| | `bossmash 3` | — | 1 |
| | `bosschain1`, `bosschain 2`, `clawL`, `clawR`, `LclawL`, `LclawR`, `RclawL`, `RclawR`, `PP Boss Boulder Mask` (cada uno) | — | 1 |
| Metal Sonic | `create metal sonic` | — | 4 |
| | `Destroy Metal Sonic`, `metalbomb`, `bombexplode` (cada uno) | — | 2 |
| | `metalsonicattackbegin`, `metalsonicthro`, `metal attack!` (cada uno) | — | 1 |
| Burbujas | `tubebubble`, `tubebubble 2` (cada uno) | — | 2 |
| Otros | `Active object 4` | 6 | 6 |
| | `Active object 19`, `Active object 27` (cada uno) | 2 | 2 |
| | `d1`, `d2` (cada uno) | 2 | 2 |
| | `Fly bot` | 1 | 1 |
| | `Tails / Sonic Tornado check` | 1 | — |
| | `SuperNewValues` | — | 1 |
| | `Fluffy cloud` | — | 7 |
| Sin nombre útil | `Active 84` (sólido) | 1 | 3 |
| | `Active 85` | 2 | 1 |
| | `Active 86` | 1 | 2 |
| | `Active 87` | 3 | 1 |
| | `Active 88`, `Active 95` (cada uno) | 2 | — |
| | `Active 93` | 5 | — |
| | `Active 89`, `90`, `91`, `92`, `94`, `96` (cada uno) | 1 | — |

## Reparto PROVISIONAL (rehacer cuando exista la guía completa)

Sale de los nombres, no del comportamiento. Las dependencias están SIN CONFIRMAR.

**Previo, fuera de las tandas:** completar esta guía y extraer el terreno y el layout de los frames 11 y 12.

| Tanda | Tres tareas | Depende de |
|---|---|---|
| 1 | Puente que se cae · Bloque flotante · Conejos | Cargador de objetos actual |
| 2 | Spiker · Crab · Icer | Proyectiles de enemigo |
| 3 | Bloques de hielo · Bola de demolición · Ciclón | Tanda 2 (congelación, si la causa el Icer) |
| 4 | Snowboard · Nieve y rastros · Burbujas | Snowboard antes que rastros |
| 5 | Metal Sonic · Jefe · Fin de acto y transiciones | Tandas 1 a 4 |

Sistemas del motor que probablemente hagan falta (SIN CONFIRMAR):

- Modo snowboard del jugador (animaciones 33 a 37).
- Estado de jugador congelado.
- Objetos sólidos móviles.
- Secuencia de ataque de Metal Sonic.
- Controlador del jefe.
