# Medidas del tick (T585 / A592)

Fecha: 2026-12-30. Equipo: Ryzen AI 7 350 (8n/16h), 16 GB RAM, Windows.
Godot 4.7.2 estable (edición estándar), headless (`--headless`).

Herramienta: `cosmic/herramientas/mide_tick.gd`.

Comando para repetir (desde la raíz del repo):

```
C:/Godot/4.7.2/Godot_v4.7.2-stable_win64_console.exe --headless --path port --script C:/ProyectosNE/SXGPC-wt/deepseek/cosmic/herramientas/mide_tick.gd
```

## Método

- Cada acto se abre con `setup(Vector2i(427, 240), false, entrada)` (sin decoración).
- `level.tick()` se cronometra 1800 veces seguidas con entrada aleatoria de semilla fija
  (`20261230`): direcciones con probabilidad 22 % izquierda / 22 % derecha, arriba 6 %,
  abajo 15 %, salto con flanco (`jump_pressed` solo al pulsar, `jump_held` mientras dura),
  swap y super 0,4 %.
- Cada tick se mide con `Time.get_ticks_usec()` alrededor de la llamada. Se informan
  mediana (p50) y p99 en µs/tick.
- Las subpartes se miden sueltas con el nivel abierto, 5000 llamadas
  (`REPS = 5000`): `player.step()`, `camera.tick()`, `water_level.update(players)` y
  `step(level)` de cada objeto agrupado por archivo de guion. Los objetos de clase
  interna sin `resource_path` se atribuyen a su archivo externo (p. ej.
  `icer.gd (clase interna)`).
- La fila `objetos` es la suma, por repetición, de todos los `step(level)` de las
  colecciones del nivel más los pasos especiales medidos con la misma técnica:
  `GiantRing.step_all`, `RotateWheel.step` de cada rueda, `act_end.step`,
  `triggers.step` y `zone_scenes.step` (si existe).
- `resto` = mediana (y p99) de `level.tick()` menos la suma de las medianas (y p99)
  de jugador, objetos, cámara y agua. Es una diferencia, no una medida directa.
- En Final Fall 2 la herramienta desconecta las señales de las escenas de zona antes
  de liberar la escena para evitar el ciclo de referencias de `FinalFallAct2Scenes`;
  no se modifica ninguna medida.
- Rampas y túneles van en bloque aparte: `CorkscrewRamp.find_entry(p, level.ramps)`
  5000 veces, `RollTunnel.update_player(p)` y `RollTunnel.touches(...)` 5000 veces, y
  el `step(level)` de `curved_tube.gd` cuando existe.
- The Doomsday: `FlightLevel.tick()` 1800 veces con la misma entrada aleatoria;
  `FlightPlayer.tick(view_size)`, `FlightHazards.tick(...)` y `FlightBoss.tick(...)`
  5000 veces sueltas. Si el jugador acaba en `DEFEATED` o `VICTORY` se reinicia con
  `reset_entry()` (y `begin_entry_fly_in()` si espera al jefe).
- Se corrieron dos veces seguidas en la misma sesión, solas (sin otros procesos del
  proyecto). Los valores están en µs.

## Resumen por acto (corrida 1 / corrida 2)

Cada celda: p50 / p99. `tick` es `level.tick()` (1800 muestras); las subpartes son
llamadas sueltas (5000 muestras) y `resto` es la diferencia de medianas y p99.

### Final Fall 1

| Parte | Corrida 1 | Corrida 2 |
|---|---|---|
| level.tick | 305 / 474 | 302 / 391 |
| player.step | 27 / 57 | 27 / 53 |
| objetos | 93 / 159 | 92 / 116 |
| camara.tick | 4 / 5 | 4 / 4 |
| agua.update | 0 / 1 | 0 / 1 |
| resto | 181 / 252 | 179 / 217 |

### Final Fall 2

| Parte | Corrida 1 | Corrida 2 |
|---|---|---|
| level.tick | 291 / 374 | 288 / 390 |
| player.step | 27 / 54 | 27 / 53 |
| objetos | 104 / 128 | 102 / 168 |
| camara.tick | 4 / 4 | 4 / 5 |
| agua.update | 0 / 1 | 0 / 1 |
| resto | 156 / 187 | 155 / 163 |

### Peak Panic 1

| Parte | Corrida 1 | Corrida 2 |
|---|---|---|
| level.tick | 561 / 710 | 540 / 825 |
| player.step | 27 / 63 | 26 / 48 |
| objetos | 266 / 332 | 256 / 379 |
| camara.tick | 4 / 4 | 4 / 6 |
| agua.update | 0 / 1 | 0 / 1 |
| resto | 264 / 310 | 254 / 391 |

### Peak Panic 2

| Parte | Corrida 1 | Corrida 2 |
|---|---|---|
| level.tick | 731 / 1157 | 697 / 803 |
| player.step | 27 / 53 | 26 / 48 |
| objetos | 290 / 360 | 276 / 325 |
| camara.tick | 4 / 4 | 4 / 4 |
| agua.update | 1 / 1 | 1 / 1 |
| resto | 409 / 739 | 390 / 425 |

### Wood Works 1

| Parte | Corrida 1 | Corrida 2 |
|---|---|---|
| level.tick | 792 / 893 | 800 / 889 |
| player.step | 25 / 47 | 25 / 46 |
| objetos | 364 / 419 | 361 / 411 |
| camara.tick | 4 / 6 | 4 / 4 |
| agua.update | 1 / 1 | 1 / 1 |
| resto | 398 / 420 | 409 / 427 |

### Wood Works 2

| Parte | Corrida 1 | Corrida 2 |
|---|---|---|
| level.tick | 544 / 1176 | 548 / 1176 |
| player.step | 25 / 43 | 26 / 44 |
| objetos | 148 / 180 | 149 / 187 |
| camara.tick | 4 / 4 | 4 / 4 |
| agua.update | 2 / 2 | 2 / 2 |
| resto | 365 / 947 | 367 / 939 |

### The Doomsday

| Parte | Corrida 1 | Corrida 2 |
|---|---|---|
| FlightLevel.tick | 16 / 25 | 16 / 25 |
| FlightPlayer.tick | 3 / 4 | 3 / 4 |
| FlightHazards.tick | 9 / 17 | 9 / 17 |
| FlightBoss.tick | 2 / 5 | 2 / 4 |
| resto | 2 / -1 | 2 / 0 |

## Top 10 de guiones de objetos por acto

Tiempo acumulado normalizado a 1800 ticks. `us/tick` es el acumulado de todas las
instancias del guion dividido entre 5000 repeticiones (equivalente a un tick).
`llamada` es el tiempo medio por llamada a `step` de una instancia en la corrida 1.
Se muestran las dos corridas en el orden de la corrida 1; `—` = no entró en el top 10
de la corrida 2.

### Final Fall 1

| # | Guion | inst | llamada µs | c1 µs/tick | c2 µs/tick |
|---|---|---|---|---|---|
| 1 | engine/simulation/objects/gimmicks/spring.gd | 11 | 2.07 | 22.72 | 22.03 |
| 2 | engine/simulation/level/level_triggers.gd | 1 | 13.86 | 13.86 | 13.48 |
| 3 | engine/simulation/objects/items/giant_ring.gd (step_all) | 1 | 10.09 | 10.09 | 9.67 |
| 4 | engine/simulation/objects/items/monitor.gd | 23 | 0.32 | 7.40 | 7.20 |
| 5 | engine/simulation/level/act_end.gd | 1 | 4.79 | 4.79 | 4.58 |
| 6 | engine/simulation/objects/gimmicks/spikes.gd | 12 | 0.37 | 4.46 | 4.33 |
| 7 | engine/simulation/objects/gimmicks/spiked_ram.gd | 7 | 0.63 | 4.41 | 4.30 |
| 8 | engine/simulation/objects/badniks/frog.gd | 9 | 0.44 | 3.96 | 3.81 |
| 9 | levels/final_fall/act_1/boss/boss_platform.gd | 2 | 1.70 | 3.41 | 3.25 |
| 10 | engine/simulation/objects/items/lamp_post.gd | 3 | 1.13 | 3.38 | 3.28 |

Corrida 2: puestos 9 y 10 intercambiados (lamp_post 3.28, boss_platform 3.25).

### Final Fall 2

| # | Guion | inst | llamada µs | c1 µs/tick | c2 µs/tick |
|---|---|---|---|---|---|
| 1 | engine/simulation/objects/gimmicks/spring.gd | 8 | 2.06 | 16.49 | 16.43 |
| 2 | levels/final_fall/act_2/scenes/act2_scenes.gd | 1 | 14.49 | 14.49 | 14.33 |
| 3 | engine/simulation/level/level_triggers.gd | 1 | 13.46 | 13.46 | 13.33 |
| 4 | engine/simulation/objects/items/giant_ring.gd (step_all) | 1 | 10.20 | 10.20 | 10.05 |
| 5 | engine/simulation/objects/gimmicks/spiked_ram.gd | 16 | 0.59 | 9.49 | 9.42 |
| 6 | engine/simulation/level/act_end.gd | 1 | 7.97 | 7.97 | 7.99 |
| 7 | engine/simulation/objects/items/lamp_post.gd | 5 | 1.08 | 5.41 | 5.38 |
| 8 | engine/simulation/objects/items/monitor.gd | 15 | 0.33 | 4.89 | 4.83 |
| 9 | engine/simulation/objects/gimmicks/knux_rock.gd | 6 | 0.55 | 3.32 | 3.28 |
| 10 | engine/simulation/objects/gimmicks/moving_block.gd | 4 | 0.73 | 2.94 | 2.89 |

### Peak Panic 1

| # | Guion | inst | llamada µs | c1 µs/tick | c2 µs/tick |
|---|---|---|---|---|---|
| 1 | levels/peak_panic/common/objects/icer.gd (clase interna) | 18 | 4.32 | 77.75 | 75.34 |
| 2 | levels/peak_panic/common/objects/ice_piston.gd (clase interna) | 6 | 10.08 | 60.49 | 58.54 |
| 3 | engine/simulation/objects/gimmicks/spring.gd | 15 | 2.05 | 30.79 | 29.86 |
| 4 | engine/simulation/objects/items/giant_ring.gd (step_all) | 1 | 16.58 | 16.58 | 16.07 |
| 5 | levels/peak_panic/act_1/boss/fang_arena.gd | 1 | 13.65 | 13.65 | 13.15 |
| 6 | engine/simulation/objects/gimmicks/spikes.gd | 32 | 0.37 | 11.97 | 11.59 |
| 7 | engine/simulation/level/level_triggers.gd | 1 | 7.12 | 7.12 | 6.87 |
| 8 | engine/simulation/objects/items/monitor.gd | 25 | 0.24 | 6.05 | 5.80 |
| 9 | levels/peak_panic/act_1/objects/oscillating_spikes.gd | 5 | 1.13 | 5.64 | 5.47 |
| 10 | engine/simulation/level/act_end.gd | 1 | 5.61 | 5.61 | 5.48 |

Corrida 2: puestos 9 y 10 intercambiados (act_end 5.48, oscillating_spikes 5.47).

### Peak Panic 2

| # | Guion | inst | llamada µs | c1 µs/tick | c2 µs/tick |
|---|---|---|---|---|---|
| 1 | levels/peak_panic/common/objects/icer.gd (clase interna) | 7 | 8.76 | 61.32 | 58.38 |
| 2 | levels/peak_panic/common/objects/snowfall.gd | 1 | 42.76 | 42.76 | 40.99 |
| 3 | engine/simulation/objects/gimmicks/spring.gd | 15 | 2.07 | 31.02 | 29.51 |
| 4 | engine/simulation/level/level_triggers.gd | 1 | 29.02 | 29.02 | 27.35 |
| 5 | levels/peak_panic/act_2/objects/water_currents.gd | 10 | 1.94 | 19.42 | 18.76 |
| 6 | levels/peak_panic/act_2/boss/fang_vehicle.gd | 1 | 15.32 | 15.32 | 14.29 |
| 7 | engine/simulation/objects/gimmicks/spikes.gd | 65 | 0.23 | 14.79 | 14.14 |
| 8 | levels/peak_panic/common/objects/snowboard.gd (clase interna) | 12 | 0.78 | 9.39 | 8.83 |
| 9 | engine/simulation/level/act_end.gd | 1 | 9.17 | 9.17 | 8.66 |
| 10 | engine/simulation/objects/items/giant_ring.gd (step_all) | 1 | 8.50 | 8.50 | 7.87 |

### Wood Works 1

| # | Guion | inst | llamada µs | c1 µs/tick | c2 µs/tick |
|---|---|---|---|---|---|
| 1 | levels/wood_works/common/objects/bobbing_pieces.gd | 17 | 14.56 | 247.51 | 245.91 |
| 2 | levels/wood_works/common/objects/blades.gd | 42 | 0.48 | 20.27 | 20.27 |
| 3 | engine/simulation/objects/gimmicks/spring.gd | 9 | 2.09 | 18.83 | 18.74 |
| 4 | levels/wood_works/common/objects/angle_ground.gd | 6 | 1.63 | 9.79 | 9.73 |
| 5 | engine/simulation/level/act_end.gd | 1 | 7.86 | 7.86 | 7.82 |
| 6 | engine/simulation/objects/items/giant_ring.gd (step_all) | 1 | 7.32 | 7.32 | 7.21 |
| 7 | levels/wood_works/common/objects/conveyor.gd | 24 | 0.23 | 5.47 | 5.07 |
| 8 | engine/simulation/objects/items/monitor.gd | 24 | 0.23 | 5.41 | 5.38 |
| 9 | levels/wood_works/common/objects/water_slide.gd | 19 | 0.25 | 4.73 | 4.91 |
| 10 | levels/wood_works/common/objects/updraft.gd | 9 | 0.50 | 4.49 | — |

Corrida 2: puestos 7 y 8 intercambiados (monitor 5.38, conveyor 5.07); el puesto 10 es
`levels/wood_works/common/objects/moving_hang_grip.gd` con 4.47 µs/tick.

### Wood Works 2

| # | Guion | inst | llamada µs | c1 µs/tick | c2 µs/tick |
|---|---|---|---|---|---|
| 1 | levels/wood_works/common/objects/blades.gd | 37 | 0.50 | 18.66 | 18.81 |
| 2 | engine/simulation/objects/gimmicks/spring.gd | 9 | 2.03 | 18.30 | 18.67 |
| 3 | levels/wood_works/common/objects/bobbing_pieces.gd | 8 | 1.91 | 15.26 | 15.46 |
| 4 | levels/wood_works/common/objects/water_slide.gd | 39 | 0.23 | 8.97 | 9.11 |
| 5 | engine/simulation/level/act_end.gd | 1 | 8.29 | 8.29 | 8.41 |
| 6 | levels/wood_works/common/objects/angle_ground.gd | 6 | 1.34 | 8.07 | 8.18 |
| 7 | levels/wood_works/act_2/objects/lift_chamber.gd | 2 | 4.03 | 8.05 | 8.19 |
| 8 | levels/wood_works/common/objects/monkey.gd | 6 | 1.31 | 7.87 | 7.90 |
| 9 | levels/wood_works/common/objects/worm.gd | 6 | 1.00 | 6.00 | 6.02 |
| 10 | engine/simulation/level/level_triggers.gd | 1 | 5.83 | 5.83 | 5.92 |

Corrida 2: puestos 6 y 7 intercambiados (lift_chamber 8.19, angle_ground 8.18).

## Rampas y túneles (aparte)

µs por llamada; 5000 llamadas sueltas.

| Acto | Medida | Corrida 1 p50 / p99 / media | Corrida 2 p50 / p99 / media |
|---|---|---|---|
| Final Fall 1 | CorkscrewRamp.find_entry (2 rampas) | 1 / 2 / 1.19 | 1 / 2 / 1.17 |
| Final Fall 2 | CorkscrewRamp.find_entry (6 rampas) | 3 / 3 / 2.87 | 3 / 8 / 2.75 |
| Final Fall 2 | RollTunnel.update_player | 4 / 4 / 3.66 | 3 / 4 / 3.38 |
| Final Fall 2 | RollTunnel.touches | 3 / 4 / 3.27 | 3 / 4 / 3.26 |
| Wood Works 2 | curved_tube.gd step(level) | 2 / — / 1.99 (us/tick) | 2 / — / 1.98 (us/tick) |
| Peak Panic 1, Peak Panic 2, Wood Works 1 | sin rampas ni túneles | — | — |

En Wood Works 2, `curved_tube.gd` es un objeto de `zone_objects`: su tiempo es el
`us/tick` acumulado de la tabla de objetos (`llamada_us` = 1.99 / 1.98 µs por
llamada). El coste de `player_ramps.gd` va dentro de `player.step()`.

## Notas de precisión

- El reloj de Godot (`Time.get_ticks_usec`) tiene resolución de 1 µs; las medidas de
  una llamada incluyen el coste del propio reloj.
- Las subpartes sueltas no reproducen el estado exacto que tienen dentro del tick
  (el jugador se reposiciona al caer o morir, y los objetos avanzan 5000 pasos
  seguidos); sirven para comparar costes entre partes, no para sumar exactamente
  contra `level.tick()`.
- `player.step` suelto no necesitó reposiciones en ninguna corrida; en The Doomsday
  `FlightPlayer.tick` se reinició 1 vez en ambas.
- En The Doomsday `resto` sale 2 µs (p50) y -1/0 µs (p99) por redondeo al restar
  medianas y p99 de partes medidas por separado.
