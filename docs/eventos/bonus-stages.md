# Bonus Stages: cómo funcionan los siete y qué hace falta para portarlos (A457, Demo 2)

## 0. Fuentes, notación y resumen

- `C #n`: evento del *Bonus Stage Controller* (frame 5 del `.mfa`, handle 32; `ev5.txt`).
- `B1 #n` … `B7 #n`: evento de Green, Light Blue, Purple, Orange, Blue, Grey y Red (frames 44 a 50; `ev44.txt` a `ev50.txt`).
- `PP1 #n`: evento de Peak Panic Acto 1 (`ev11.txt`), usado para la entrada desde un acto.
- Los siete frames tienen el mismo código salvo lo que dice la sección 7. Se cita `B1`; en B6 y B7 algunos números cambian.
- Las velocidades están en px/tick y los ángulos en grados. 1 s = 60 ticks.
- **SIN CONFIRMAR**: no sale de ningún dato. **Zuy**: decisión de diseño, sin decidir.

**Qué son:** una fase de vuelo libre. El jugador avanza siempre, gira con izquierda y derecha, frena con abajo y acelera con el botón. Recoge orbes azules y aros encadenando combos. Los orbes rojos acaban la fase. La fase dura un tiempo fijo; al agotarse se gana si se llegó a la cuota de orbes azules. No hay gravedad ni colisión con terreno.

Buena parte de cada frame es plantilla copiada de un acto (jefe `Boss_MechaSonic`, plataformas de cuerda, `Lamp Post`, monitores, sensores del jugador). Queda fuera del área jugable y **no se porta**.

## 1. Entrada y salida

### 1.1 Desde el acto: la estrella del Lamp Post

La entrada es la del poste de Sonic 3:

| Paso | Regla | Evento |
|---|---|---|
| Aparece la estrella | `GlobalVal(7:H) > 0` (número de esmeraldas), anillos ≥ 25, sin otra estrella activa, `Lamp Post` en animación 12 (frame 13) y reloj > 3000 ms. Centro: (X del poste, Y del poste − 77). | PP1 #14 |
| Partículas | 8 `LampPostStar` en elipse. Fase de cada una: `(360 / AnimNum - 1) * índice`. | PP1 #15, #16 |
| Giro | Ángulo `U += V` por tick; `V` empieza en 3, sube 0.05 hasta 8 mientras `S < 240` y baja 0.05 hasta 3 cuando `S > 300`. `S` cuenta ticks. | PP1 #14, #17, #20, #22 |
| Radio | `T` crece 0.25 por tick hasta 35 (`S < 240`) y mengua 0.2 cuando `S > 300`. Posición: `(cx + cos(U+fase)*T, cy + sin(U+fase)*T/5)`. | PP1 #18, #19, #21 |
| Desaparece | `T <= 0`, `V <= 3` y `S > 300`. | PP1 #23 |
| Delante y detrás | Capa 2 si la partícula está por encima del centro, capa 4 si está por debajo. | PP1 #24, #25 |
| Entrar | `100 < S < 350`, jugador cayendo, `|x − cx| < 20` y `cy − 5 <= y <= cy + 10`. Se frena la caída y se quita el control. | PP1 #26 |
| Salida del acto | Destello, sonido `EnterSS`, se guarda el frame actual en `GlobalVal(25:Z)`; 30 ticks después salta a `frame(32)`, el Controller. | PP1 #27, #28, #29 |

Vale para los tres personajes: estos eventos no miran `GlobalVal(1:B)`.

El salto a `frame(32)` es esta entrada, no la pausa: `peak-panic.md` y `desert-dash.md` lo describen como «pausa/salir» y están equivocados.

En el port (A617): las reglas están en `BonusStar`, que lleva su `LampPost`; el dibujo en `bonus_star_view.gd`. Zuy mantiene la condición de esmeraldas. La salida usa los tiempos del anillo gigante (destello a los 30 ticks, cambio a los 110) y en forma Super la estrella no capta. La fase de cada partícula toma `AnimNum` = 8 (HIPÓTESIS).

### 1.2 El Controller

| Regla | Evento |
|---|---|
| Música `Bonus Stage Select`. Lee `bscom1`–`bscom7` de la partida y los pone en los siete valores de `Emerald`. | C #4 |
| Fondo en movimiento: cinco `Parallaxer` a +1, +1, −1, +0.5 y −0.5 por tick. | C #5 |
| Muestra `bslink`, `bsscore` y `bsorbs` de la fase señalada. | C #6 |
| Si `bonusstages == 7`, activa un grupo vacío y destruye un fundido (sin efecto visible). | C #7, #34, #35 |
| Retrato según el personaje. | C #12–#14 |
| Derecha e izquierda mueven el cursor entre 0 y 6, con `Blip`. | C #24, #25, #26–#32 |
| El botón de salto elige: `EnterSS`, fundido y salto a la fase. | C #17–#23 |

**El jugador elige la fase.** No hay sorteo ni desbloqueo: las siete se pueden elegir siempre, y no hay forma de salir sin jugar una.

| Cursor | 0 | 1 | 2 | 3 | 4 | 5 | 6 |
|---|---|---|---|---|---|---|---|
| Fase | 1 Green | 2 Light Blue | 3 Purple | 4 Orange | 5 Blue | 6 Grey | 7 Red |
| `frame(h)` (handle) | 5 | 30 | 34 | 35 | 36 | 37 | 26 |
| Evento | C #17 | C #18 | C #19 | C #20 | C #21 | C #22 | C #23 |

Si se llega al Controller desde otro sitio (menú, Level Select): SIN CONFIRMAR.

### 1.3 Arranque de la fase

- La posición inicial es `Player_StartingPoint` + (16, 16); Sonic y Tails usan el de Sonic (B1 #458, #459) y Knuckles el suyo (B1 #460).
- Ángulo 0 (derecha) y velocidad 3 (B1 #8, #9, #24, #25).
- El inicio está **fuera** del rectángulo jugable. El control está quitado durante los primeros 4000 ms (B1 #279, #280) mientras el personaje vuela solo hacia la derecha y entra: a 3 px/tick recorre 720 px.
- Se guardan el escudo y los anillos de entrada (B1 #27). B6 guarda además la puntuación.
- El reloj de la fase ya cuenta durante esos 4 s (B1 #122, #123 no tienen condición de tiempo).

### 1.4 Cómo se acaba

No hay meta.

| Final | Condición | Resultado | Evento |
|---|---|---|---|
| Orbe rojo | Tocar `RedOrb` | Fallo inmediato | B1 #83, #84 |
| Fuera del área | Más de 500 px a los lados o 300 px arriba o abajo del rectángulo, pasados 4500 ms | Fallo | B1 #291–#294 |
| Tiempo, sin cuota | Tiempo a 0, combo terminado y `blueorbs < finalmaskbonustime 2` | Fallo, con `S3K_B2` y rótulo `Active 81` | B1 #129, #103, #104 |
| Tiempo, con cuota | Igual, con `blueorbs >= finalmaskbonustime 2` | Victoria, con `S3K_6A` | B1 #130 |

**Fallo** (B1 #99–#104): a los 10 ticks, destello blanco y `S3K_6A`; después de 38 se restauran escudo y anillos de entrada; después de 40, y cuando termina el sonido, salta a `GlobalVal(25:Z)`. No se guardan récords.

Por tiempo, B1 #103 pone el contador del fallo (`exitvalues.B`) en −50 y toca `S3K_B2`: todo lo anterior ocurre 50 ticks más tarde (destello a los 60, restauración a los 88).

**Momento de la decisión por tiempo** (B1 #122, #123, #129, #130): además de reloj a 0 y combo a 0, se exige `SpecialValues.A == 59`. El reloj llega a 0 cuando `A` vuelve a 0, así que se decide 59 ticks después; hasta entonces se sigue jugando y los orbes cuentan. Si el combo no ha terminado, se vuelve a mirar en el siguiente `A == 59`. Si un orbe verde da tiempo antes, el reloj sigue.

**Movimiento al fallar:** ningún evento que lea `exitvalues.A` o `B` cambia la velocidad (`sonicflyingspecial.B`): el personaje sigue volando. El orbe rojo (B1 #83, #84) y salirse del área (B1 #291–#294) quitan el control; el fallo por tiempo (B1 #129) no.

**Victoria** (B1 #133–#170): ver sección 2.6. También vuelve a `GlobalVal(25:Z)`.

En el port (`bonus_run.gd`): el sonido `S3K_6A` dura 110 ticks, así que el fallo sale a los 120 (170 por tiempo). «Combo terminado» es `SpecialValues.D == 0` (B1 #129).

### 1.5 A dónde se vuelve y qué se conserva

- Se vuelve al frame del acto, que arranca de nuevo; el jugador reaparece en el Lamp Post guardado.
- Puntos y vidas ganados se conservan. En el fallo, solo B6 devuelve la puntuación a la de entrada (B6 #27, #103).
- Fallo: anillos y escudo vuelven a los de entrada (B1 #101).
- Victoria: el original no restaura nada, así que viajarían los anillos y el escudo de la fase. Que el acto los conserve al recargar: SIN CONFIRMAR (depende de una propiedad de los objetos que el volcado no muestra).
- En el port (decidido por Zuy, A617): vuelven los anillos y el escudo con los que se sale de la fase, se gane o se pierda (en el fallo son los de entrada). Puntos (con premios) y vidas, los ganados en la fase, también en la 6. El viaje es `BonusTrip` (`port/levels/bonus_stages/bonus_trip.gd`); lo común con el anillo, `StageTicket`.

## 2. Reglas del juego

### 2.1 Tabla de objetos recogibles

| Objeto | Efecto | Sonido | Evento |
|---|---|---|---|
| `BlueOrb` | `blueorbs` +1; puntos `10 * (linkchain + 1)`; combo +1 | `S3K_6B` | B1 #79 |
| `RedOrb` | Acaba la fase (fallo); ignora escudos | `S3K_6B` | B1 #83, #84 |
| `GreenOrb` | Tiempo +5 s; combo +1; rótulo `Active 13` que sube | `S3K_6B` | B1 #88, #126–#128 |
| `Active 15` (peligro) | Anillos −10, velocidad 2, combo a 0, quita el escudo, parpadeo 50 ticks, explosión | `2c` | B1 #69–#72 |
| `Object_Ring` | Anillos +1 (no suma al combo) | `Sound_Ring` | B1 #1168 |
| `fireshieldbubble` (`Fire Shield Orb` en B3) | Escudo de fuego (valor 2); combo +1 | `Sound_FlameShieldGet` | B1 #30 |
| `WaterShieldBubble` | Escudo acuático (4); combo +1 | `Sound_AquaticShieldGet` | B1 #34 |
| `BlueOrb 4` (`Lightning Shield Orb ` en B3) | Escudo magnético (3); combo +1 | `Sound_MagneticShieldGet` | B1 #38 |
| `lifebubble` (`1up Orb` en B3) | Vida +1; combo +1 | `KC_42` | B1 #75 |
| Aros (sección 5.3) | Puntos `100 * (linkchain + 1)`; combo +1 | `WarpRing` | B1 #197, #211, #227, #244, #259 |

`BlueOrb 4` es el escudo magnético, no un orbe azul.

Cada orbe recogido suelta 5 partículas: dirección al azar (`0..31`), velocidad `5 + Random(10)` (unidades de movimiento de Fusion, `8 = 1 px/tick`), animación al azar entre 3 (`0..2`, 1 fotograma cada una), transparencia `+4` por tick y se destruye al llegar a `>= 128` (32 ticks).

| Objeto recogido | Partícula | Creación | Movimiento | Desaparición |
|---|---|---|---|---|
| `fireshieldbubble` | `GreenOrb 6` | B1 #30, #31 | B1 #32 | B1 #33 |
| `WaterShieldBubble` | `GreenOrb 5` | B1 #34, #35 | B1 #36 | B1 #37 |
| `BlueOrb 4` (magnético) | `GreenOrb 3` | B1 #38, #93 | B1 #94 | B1 #95 |
| `lifebubble` | `GreenOrb 7` | B1 #75, #76 | B1 #77 | B1 #78 |
| `BlueOrb` | `BlueOrbDestroy` | B1 #79, #80 | B1 #81 | B1 #82 |
| `RedOrb` | `GreenOrb 4` | B1 #83 (#84 repetido), #85 | B1 #86 | B1 #87 |
| `GreenOrb` | `GreenOrb 2` | B1 #88, #89 | B1 #90 | B1 #91 |
| `YellowOrb` (muerto) | `GreenOrb 3` | B1 #92, #93 | B1 #94 | B1 #95 |

`GreenOrb 8` no existe en ninguno de los siete frames (44–50); el exportador lo deja en `missing_objects`.

Sin ninguna instancia en el área de las siete fases, así que su código está muerto: `YellowOrb` (B1 #92), `Ring Orb` (B1 #2490), `Robotnik Orb` (B1 #2493) y `Blue Shield Orb A` y `B` (B1 #2496, #2497).

### 2.2 Combo («link»)

- Contador `SpecialValues.C`. Cada recogida lo sube en 1 y recarga el temporizador `D` con `E`. `E` es un valor inicial del objeto: 60 ticks (`combo_ticks` en `stages.json`).
- `D` baja 1 por tick, salvo durante el aro de lanzamiento (B1 #108). Al llegar a 0, el combo vuelve a 0 (B1 #109).
- Con `C > 1` se muestra `linkchain = C − 1` (B1 #110). Es el multiplicador de los puntos.
- `linkbonus2` guarda el `linkchain` máximo (B1 #112).
- El primer acelerón después de cada recogida, con combo activo, también cuenta como eslabón (B1 #179, #180; ver 3).

### 2.3 Tiempo

- `finalmaskmilli 2` es el reloj en segundos, descendente. Su valor inicial sale de `SpecialValues.B` (B1 #25): 25 s en las fases 1 a 3 y 20 s en la 4 y la 5; las siete están en `time_seconds` de `stages.json`.
- `SpecialValues.A` cuenta ticks de 0 a 59; al llegar a 60 resta 1 s (B1 #122, #123).
- Con menos de 10 s se muestran los dígitos con cero delante (B1 #124, #125).

### 2.4 Cuota

La cuota es el valor inicial del contador `finalmaskbonustime 2` (B1 #129, #130). El exportador la saca del `.mfa` junto con el tiempo y `E`: `quota`, `time_seconds` y `combo_ticks` de cada fase en `stages.json` (cuota 60 y `E` = 60 ticks).

### 2.5 Marcador, música y sonidos

- Marcador propio: `blueorbs`, `bonusscore` (`SpecialValues.F`, B1 #111), `linkchain`, reloj y anillos. Disposición ancha en B1 #2620.
- El rótulo `Active 25` aparece y se funde al inicio (B1 #115–#119).
- Port: `bonus_hud.gd` (marcador) y `bonus_results_view.gd` (resultados). El contador de anillos está oculto en el original (B1 #298); el port lo muestra sobre los orbes.
- Pausa en el port: pendiente. `SpecialStagePause` solo admite `SpecialStage`, así que no se reutiliza tal cual. El botón táctil emite `BonusStage.pause_requested`, sin menú que lo escuche; falta un control de pausa propio de la fase (o generalizar el de las Special Stages) que abra `PauseMenu`, congele la partida y su audio, y atienda EXIT y el cambio de tamaño de vista.
- Música: `0A Bonus Stage` en bucle (B1 #2054, #2055). En el Controller, `Bonus Stage Select` (C #4).
- Ya están en `port/assets/audio/audio.json`: `0A Bonus Stage`, `Bonus Stage Select`, `S3K_A0` (acelerón), `S3K_6A`, `S3K_6B`, `S3K_B2`, `WarpRing`, `EnterSS`, `Blip`, `Jingle`, `zoneend`, `2c`, `KC_42`, `Sound_Ring` y los de escudo.

### 2.6 Resultados (victoria)

| Paso | Regla | Evento |
|---|---|---|
| Inicio | Quita el control; un velo `endingfade` cubre la pantalla; `EnterSS` | B1 #133, #138 |
| Premios | `specialorbbonus = blueorbs * 100`; `specialringbonus = anillos * 100` (incluye los de entrada); `linkbonus2 = máximo * 100`; `specialtotal = bonusscore` | B1 #138 |
| Frenada | Con `T > 40`, velocidad 0 (`T` = `exitvalues.D`, ticks desde la victoria; no es el `D` del combo) | B1 #139 |
| Entran los rótulos | Deslizamiento escalonado entre `T > 80` y `T > 160`, según la relación de aspecto | B1 #140–#161 |
| Fanfarria | `T > 60`: `zoneend` | B1 #162 |
| Récords | `bs` (fase + 1), `bslink`, `bsorbs`, `bsscore` | B1 #134–#137 |
| Conteo | Desde `T > 400`, 100 por tick, en orden: combo, anillos, orbes; pasa a `specialtotal` y a la puntuación; `Blip` cada 40 ms mientras quede premio de orbes | B1 #163–#166 |
| Salida | `Jingle`; a los 120 ticks destello; a los 150 salta a `GlobalVal(25:Z)` | B1 #167–#170 |

El Controller lee `bscom1`–`bscom7` (C #4), pero en el volcado de B1 no hay ninguna escritura de esas claves: dónde se marca una fase como completada queda SIN CONFIRMAR.

## 3. Movimiento del jugador

No se usa la física de los actos. El objeto `sonicflyingspecial` manda: en cada tick pone a 0 velocidad en el suelo, velocidad vertical y estado de suelo, y suma a la posición (B1 #23):

```
x += cos(a) * v
y += sin(a) * v      (y crece hacia abajo: a = 0 derecha, 90 abajo)
```

| Regla | Valor | Evento |
|---|---|---|
| Velocidad inicial | 3 | B1 #25 |
| Giro con derecha (mantenida) | `a += 2 + v/3` (3° a v = 3; 4° a v = 6) | B1 #174 |
| Giro con izquierda (mantenida) | `a -= 2 + v/3`; si `a < 0`, `+360` | B1 #175, #176 |
| Abajo (mantenido) | `v -= 0.05` mientras `v > 2` | B1 #183 |
| Rozamiento | `v -= 0.05` mientras `v > 4` (se suma al freno) | B1 #184 |
| Acelerón (botón, pulsado) | Si `v >= 4`, `v = 6`; si no, `v += 3`. Animación 1 y `S3K_A0` | B1 #177–#182 |
| Aro (salvo E) | `v = min(v + 1, 6)` y animación 1 | B1 #197, #211, #227, #259 |
| Peligro | `v = 2` | B1 #69 |

- Con combo activo (`C > 1`), el primer acelerón tras una recogida recarga el temporizador y suma eslabón (B1 #179, #180); los siguientes no (B1 #177, #178). Sin combo, no cuenta (B1 #181, #182, #186).
- Al acabar la animación 1 vuelve a la 0 (B1 #185).
- **Los tres personajes se mueven igual.** Solo cambia el dibujo: Tails y Knuckles usan `tailsspecialflying` y `knucklesspecialflying`, que copian posición, fotograma, ángulo y escala del objeto de Sonic (B1 #14–#18).
- El sprite se rota `−a` (B1 #23).
- Sin daño de jefe, ahogo ni muerte normal: el único castigo es el de la tabla 2.1.
- Cámara: sigue al jugador con límites (objeto `Master_Camera`, común a los actos). Propio de la fase: adelanto horizontal de ±50 px, que crece 1 por tick con rumbo horizontal y `v > 3` y vuelve a 0 (B1 #56–#61, #1996), y un desplazamiento vertical `sin(a) * 20` (B1 #1997).
  - Dentro del área, `Master_Camera` sigue la posición del jugador (`Player_MovementValues` X/Y, que B1 #23 avanza cada tick; #1990) y el frame se centra en ella más el adelanto (`SpecialValues` M, #1996) y el seno (#1997). El adelanto genérico de `Master_Camera` (±100, #1980–#1989) no actúa: #23 deja a 0 la velocidad que lo dispara, así que vuelve a 0.
  - Port (`bonus_camera.gd`): centro en el `target` más adelanto y seno, recortado al frame.

**Rumbo** (usado por los aros): «horizontal» si `a < 60`, `a > 300` o `120 < a < 240`; «vertical» en `60..120` y `240..300` (B1 #41–#45). El signo horizontal es +1 si `a < 90` o `a > 270` y −1 si `90 < a < 270` (B1 #46–#48).

## 4. Las siete fases

Coordenadas de Fusion. Los conteos son de instancias dentro del rectángulo jugable en `frame44.json`–`frame50.json` (con 100 px de margen y capas de juego).

| | 1 Green | 2 Light Blue | 3 Purple | 4 Orange | 5 Blue | 6 Grey | 7 Red |
|---|---|---|---|---|---|---|---|
| Frame | 30000×2600 | 30000×2600 | 30000×2600 | 30000×3500 | 30000×2600 | 30000×2600 | 30000×2600 |
| `LeftBoundary` X | 896 | 896 | 912 | 819 | 896 | 827 | 891 |
| `RightBoundary` X | 7211 | 2521 | 3229 | 3857 | 4592 | 4471 | 4561 |
| `TopBoundary` Y | 482 | 570 | 226 | 334 | 330 | 570 | 378 |
| `BottomBoundary` Y | 1372 | 1868 | 2160 | 2638 | 2232 | 1856 | 2215 |
| Inicio Sonic (marcador) | 168, 894 | 168, 894 | 168, 826 | 202, 1435 | 168, 894 | 168, 894 | 168, 738 |
| Inicio Knuckles | 199, 896 | 199, 896 | 199, 828 | 233, 1437 | 199, 896 | 199, 896 | 199, 740 |
| `BlueOrb` | 110 | 115 | 160 | 255 | 98 | 206 | 190 |
| `RedOrb` | 274 | 208 | 284 | 396 | 264 | 436 | 308 |
| `GreenOrb` | 2 | 4 | 5 | 5 | 7 | 4 | 5 |
| `Active 15` (peligro) | 56 | 28 | 50 | 62 | 54 | 66 | 76 |
| `Object_Ring` | 63 | 75 | 144 | 199 | 110 | 192 | 156 |
| `CircleGet` | 7 | 2 | 2 | 2 | 8 | 10 | 5 |
| `CircleGetA` | 0 | 1 | 1 | 2 | 4 | 1 | 3 |
| `CircleGetB` | 3 | 1 | 2 | 3 | 6 | 6 | 4 |
| `CircleGetC` | 0 | 1 | 0 | 1 | 3 | 1 | 0 |
| `CircleGetE` | 2 | 0 | 0 | 0 | 2 | 1 | 4 |
| Escudo de fuego | 1 | 1 | 1 | 1 | 1 | 1 | 0 |
| Escudo acuático | 0 | 1 | 0 | 1 | 1 | 1 | 0 |
| Escudo magnético | 1 | 1 | 1 | 0 | 1 | 1 | 0 |
| Vida | 1 | 1 | 1 | 1 | 1 | 1 | 1 |
| Decorado `Active 71` | 6 | 2 | 1 | 6 | 4 | 5 | 4 |
| Decorado `Active 72` | 0 | 1 | 0 | 3 | 3 | 7 | 4 |
| Decorado `Active 75` | 0 | 1 | 0 | 6 | 0 | 1 | 2 |
| Decorado `Active 14` | 0 | 0 | 4 | 4 | 2 | 2 | 4 |
| Decorado `Active 83` | 0 | 0 | 1 | 0 | 1 | 0 | 0 |
| Decorado `Active 84` | 0 | 0 | 0 | 2 | 0 | 0 | 0 |

Además cada fase tiene un `Active 77`. A los `Active 14/71/72/75/77/83/84` no se les encontró ningún evento por nombre: se tratan como decorado, pero si algún calificador los mueve queda SIN CONFIRMAR.

**Fondo:** color (181, 140, 45) en las siete. Factores de desplazamiento (B1 #376):

| Capa | X | Y | Movimiento propio |
|---|---|---|---|
| `Level_Parallax_Piece0` | 0.99 | 1 | |
| `Level_Parallax_Piece 1` | 0.9 | 1 | |
| `Level_Parallax_Piece 2` | 0.85 | 1 | |
| `Level_Parallax_Piece 4` | 0.93 | 1 | −0.1 |
| `Level_Parallax_Piece 5` | 0.97 | 1 | |
| `Level_Parallax_Piece 6` | 0.96 | 1 | −0.2 |
| `hp1.4` | 0.9 | 0.9 | |
| `hp1.2` | 0.8 | 0.8 | |
| `hp1. 3` | 0.7 | 0.7 | |

B2–B7 tienen instancias `Level_Parallax_Piece` dentro del frame y B1 no. **Se ven las capas `hp`.** El contador `background` vale 1 en cada tick (B1 #23) y con 1 se muestran las `hp1.*` y se ocultan las `Level_Parallax_Piece` (B1 #2414; con 0, al revés, #2413; la misma regla que en `wood-works.md` y `peak-panic.md`). Solo `outside` lo pondría a 0 (B1 #2416) y todas sus instancias, como las de `inside`, caen fuera del frame.

Port (`bonus_background.gd`): las capas `hp` de `stages.json` se repiten hasta cubrir la vista (también 20:9), sin reflejar ni estirar.

**Port, vista (`bonus_view.gd`):** usa las partículas originales exportadas (`BlueOrbDestroy` y `GreenOrb 2`–`7`) a escala 1, con la reserva de nodos fija creada en `setup()` (cinco partículas también con el orbe rojo, defecto 6 de §7).

**Propio de una sola fase:** B3 usa otros nombres para escudos y vida; B6 restaura la puntuación al fallar; B4 es más alta y empieza más abajo.

## 5. Familias de objetos

### 5.1 Jugador volador

`sonicflyingspecial` más los dos dibujos sustitutos. Sección 3. Del port: nada directo. `port/engine/simulation/flight/` es el vuelo de The Doomsday (otra mecánica) y conviene no forzarlo.

### 5.2 Orbes, escudos, vida y peligro

Estáticos; se recogen por solape con el objeto `Player` (la caja exacta del jugador en vuelo: SIN CONFIRMAR). Efectos en 2.1. Imágenes (identificadores del banco de `frame47.json`): `BlueOrb` 907, `GreenOrb` 6793, `RedOrb` 6812, `Active 15` 2718. `port/engine/simulation/objects/items/ring.gd` depende de `Player` y `Level`, así que solo sirve de referencia.

### 5.3 Aros

Cada aro es un sensor invisible más 10 cuentas que giran en elipse.

| Sensor | Cuentas | Forma (radios X, Y) | Exige rumbo horizontal | Efecto extra | Eventos |
|---|---|---|---|---|---|
| `CircleGet` | `Hoop 1–10` | D/4, D (vertical) | sí | `v + 1` | B1 #252–#264 |
| `CircleGetA` | `Boop 1–10` | D, D/4 (horizontal) | no | `v + 1` | B1 #189–#202 |
| `CircleGetB` | `Doop 1–10` | D/4, D (vertical) | sí | `v + 1` | B1 #205–#218 |
| `CircleGetC` | `Soup 1–10` | D, D/4 (horizontal) | no | `v + 1` | B1 #221–#234 |
| `CircleGetE` | `Goop 1–10` | D/4, D (vertical) | sí | lanzamiento (5.4) | B1 #237–#249 |

Por tick:

- `D` empieza en 50. Ángulo común `C += 2`; cada cuenta tiene desfase `E = 36 * k`.
- Posición: centro + (`cos(C+E) * rx`, `sin(C+E) * ry`).
- Escala: `1 + sin(C+E)/5` o `1 + cos(C+E)/5` según el tipo (B1 #202, #218, #234, #249, #264). Solo se calcula a ±240 px en X y ±200 en Y del jugador.
- Unas cuentas pasan delante y otras detrás del jugador según `(C+E) mod 360` (B1 #192–#194 y sus equivalentes).
- Al recogerlo, las cuentas reciben una marca, `D` baja 3 por tick y, desde `D <= −40`, se desvanecen (+8 hasta 128). El sensor deja una copia que dura lo que las cuentas (B1 #198–#201).

### 5.4 Aro de lanzamiento (`CircleGetE`)

Al entrar (B1 #244) comienza una vuelta de 120 ticks:

- Sin control, sin daño por `Active 15` y sin gasto del temporizador de combo (B1 #174, #69, #108).
- El ángulo se fija en 0 o 180 según el signo horizontal y la velocidad en 9 (B1 #267, #268). Animación 1 (B1 #269, #270).
- Un contador `I` sube 3 por tick; cada tick `y -= sin(2 * I) * 2` (B1 #271).
- Escala del personaje y del escudo `1 + sin(I)/2`; pasa delante de todo mientras es mayor que 1 y detrás cuando es menor (B1 #273–#276, #2599).
- Al llegar a `I = 360` se devuelve el control (B1 #272).

### 5.5 Aviso de fuera del área

Fuera del rectángulo aparece `Returntolevel` (B1 #283–#290): tras 4500 ms, su transparencia baja 8 por tick fuera y sube 8 por tick dentro. `Active 78` usa la misma transparencia. El fallo por alejarse está en 1.4.

### 5.6 Chispas

Con `v > 2`, cada 80 ms se crea `secretsparkle 2` detrás del personaje; su transparencia sube 2 por tick y se destruye al pasar de 128 (B1 #64–#66).

## 6. Terreno

No hace falta colisión de tiles. Dentro del área jugable no hay ningún fondo sólido; los `Level_Backdrop_*` sólidos están alrededor de X = 19888–20112, en la arena de plantilla. Además el vuelo anula la velocidad y el estado de suelo en cada tick (B1 #23). **No hay que clasificar ningún objeto en `tools/fusion/build_collision.py`.**

## 7. Defectos del original y diferencias sin motivo

| # | Defecto | Evento | Propuesta |
|---|---|---|---|
| 1 | Solo B6 devuelve la puntuación al fallar. | B6 #27, #103 | Una regla para las siete. **Zuy**: se conservan los puntos o no. |
| 2 | B3 usa otros objetos para escudos y vida que las demás. | B3 #30, #34, #38, #75 | Un solo tipo por efecto. |
| 3 | El desplazamiento de rótulos `Active 36–40` exige relación de aspecto 1 solo en B1. | B1 #2297; B6 y B7 lo numeran #2299 | Maquetar según la vista en las siete. |
| 4 | B6 y B7 repiten eventos de control al arrancar. | B6 y B7 #67, #68, #281 | No portar. |
| 5 | Los aros horizontales (`A`, `C`) no miran el rumbo; los verticales sí. | B1 #197, #227 | **Zuy**: dejarlo o exigir rumbo vertical. |
| 6 | Sin `S3K_6A` sonando, un orbe rojo crea 10 partículas en vez de 5: #84 repite a #83. | B1 #83, #84 | Cinco. |
| 7 | Código sin instancias: orbe amarillo, `Ring Orb`, `Robotnik Orb`, escudos azules. | B1 #92, #2490–#2497 | No portar. |
| 8 | El Controller no permite salir y su caso `bonusstages == 7` no hace nada. | C #7 | **Zuy**: añadir salida y qué pasa al completar las siete. |
| 9 | Plantilla de acto fuera del área en los siete frames. | frames 44–50 | No exportar. |
| 10 | `peak-panic.md` y `desert-dash.md` llaman «pausa/salir» al salto al Controller. | PP1 #26–#29 | Corregir esos documentos. |

Decisiones abiertas para **Zuy**, además de las de la tabla:

- Exigir al menos una esmeralda para que salga la estrella.
- Mantener el selector libre de siete fases o repartirlas de otra forma.
- Anillos y escudo al volver al acto, y si los anillos de entrada cuentan en el premio.
- Si el orbe rojo debe seguir ignorando el escudo.
- Controles táctiles para girar, frenar y acelerar.

## 8. Reparto propuesto

Todo lo propio va en `port/levels/bonus_stages/` (el motor no nombra zonas). Las constantes van en `port/engine/physics_constants.gd`, nombradas por objeto; conviene que una sola tarea (la 3) añada el bloque entero para evitar choques.

| # | Tarea | Archivos | Depende de |
|---|---|---|---|
| 1 | Exportador: área, inicio, objetos, cuota, tiempo y `E` por fase; imágenes | `tools/fusion/export_bonus_stages.py`, `tests/fusion/test_bonus_stages.py`, `port/assets/bonus_stages/` | |
| 2 | Audio que falta (`0A Bonus Stage`, `Bonus Stage Select`, `S3K_A0`) | `tools/fusion/export_audio.py`, `port/assets/audio/`, pruebas de audio | |
| 3 | Vuelo: giro, freno, acelerón, límites, intro; constantes | `bonus_flight.gd`, `physics_constants.gd`, prueba | |
| 4 | Aros y lanzamiento (simulación) | `bonus_hoop.gd`, `bonus_launch.gd`, prueba | 3 |
| 5 | Orbes, peligro, escudos y combo (simulación) | `bonus_items.gd`, `bonus_combo.gd`, prueba | 3 |
| 6 | Reglas de la partida: reloj, cuota, fin, premios y récords | `bonus_run.gd`, `bonus_results.gd`, prueba | 4, 5 |
| 7 | Vista: personajes, objetos, fondo y cámara | `bonus_view.gd`, `bonus_background.gd`, `bonus_camera.gd` | 1, 3 |
| 8 | Marcador, resultados y controles táctiles | `bonus_hud.gd`, `bonus_results_view.gd` | 6 |
| 9 | Selector de fase (sustituye al Controller) | `bonus_select.gd` y escena | 1 |
| 10 | Estrella del Lamp Post y viaje de ida y vuelta | `lamp_post.gd`, vista de la estrella, `bonus_trip.gd`, prueba | 9 |

En paralelo: 1, 2 y 3 al principio; después 4, 5, 7 y 9; al final 6, 8 y 10.
