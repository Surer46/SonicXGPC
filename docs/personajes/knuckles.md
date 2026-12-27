# Ficha de Knuckles — Sonic XG+ Classic

Documento de referencia para programar a Knuckles en el port. No toca código.
Fuentes citadas:
- **Original (`f9-all.txt`, Final Fall 1):** eventos `#n`, grupo `[Gn]`.
  - Identificador de personaje: `GlobalVal(1:B)` y `Player_MovementValues.A`: `0` = Sonic, `1` = Tails, `2` = Knuckles (`#318-#320`, `#342-#347`, `#2316-#2321`, `#2401-#2403`).
  - Super: `Player_Others.A == 1` (`#748-#755`, `#913`, `#977-#980`).
  - Variables de `Player_MovementValues`: `B` = vel. X, `G` = vel. Y, `L` = en el suelo (`1`/`0`), `M` = estado (`1` bola, `20` vuelo Tails, `21` planeo, `22` deslizamiento, `23` trepar), `Q` = dirección (`1` der., `-1` izq.), `X`/`Y` = posición, `Z` = postura ofensiva (`1` activo).
  - Variables de `Player_Others`: `M` = contador de impacto/temblor de muro al planear, `Y` = índice lógico de animación.
  - `Player_MovementValues` de parámetros (`#326`, `#342-#347`): `C` = tope X, `D` = tope Y, `E` = aceleración, `F` = deceleración, `H` = tope X secundario, `I` = gravedad, `J` = factor pendiente; `Player_ActionValuesA.A` = salto, `B` = corte al soltar salto.
- **Sonic 3 & Knuckles (`s3k.asm`):** etiquetas de rutina.
- **Port actual:**
  - `port/engine/physics_constants.gd` (1 px = 256 subpx, 60 ticks/s).
  - `port/engine/simulation/player/characters/knuckles_moves.gd` (`KnucklesMoves`).
  - `port/engine/simulation/player/characters/knuckles_glide.gd` (`KnucklesGlide`: planeo, caída tras planeo, deslizamiento).
  - `port/engine/simulation/player/characters/knuckles_climb.gd` (`KnucklesClimb`: agarre, escalada, salida por borde superior, salto de pared).
  - `port/engine/simulation/player/characters/knuckles_box.gd` (`KnucklesBox`: restauración de radios al salir de planeo o pared).

---

## 1. Medidas y física base (solo diferencias respecto a Sonic)

| Dato | Original (Final Fall 1) | Sonic 3 & Knuckles (`s3k.asm`) | Port actual (`physics_constants.gd`) |
|---|---|---|---|
| Radio de pie (ancho / alto) | Sensores fijos: izq./der. ±11 (`Big` ±12), arriba -12 (`Big` -13), abajo +12 (`Big` +13) (`#320`, igual que Sonic `#318`) | 9 / 19 px (`Knuckles_Init`) | 9 / 19 px (`SONIC_WIDTH_RADIUS` / `SONIC_HEIGHT_RADIUS`) |
| Radio en bola (ancho / alto) | No cambia sensores en `#320`; SIN CONFIRMAR si los encoge al rodar | 7 / 14 px (`Knux_Jump`, `Knuckles_Wall_Climb`) | 7 / 14 px (`SONIC_ROLL_WIDTH_RADIUS` / `SONIC_ROLL_HEIGHT_RADIUS`, `ROLL_Y_SHIFT` = 5) |
| Radio planeando / deslizando / trepando | SIN CONFIRMAR (usa `Player_Sensor*Big`) | 10 / 10 px (`Knux_Test_For_Glide`) | 10 / 10 px (`GLIDE_WIDTH_RADIUS` / `GLIDE_HEIGHT_RADIUS`) |
| Fuerza de salto (aire) | `-6.22` px/t (~`-1592` subpx/t) (`#342`) vs Sonic `-6.52` (`#326`) | `-6.0` px/t (`-$600` = `-1536`) (`Knux_Jump`) | `-6.0` px/t (`JUMP_FORCE_KNUCKLES` = `1536`); Sonic usa `JUMP_FORCE` (`1664`) |
| Corte al soltar salto | `-3.78125` px/t (`-968`) (`#342`, igual que Sonic) | `-4.0` px/t (`-$400` = `-1024`) (`Knux_JumpHeight`) | `-4.0` px/t (`JUMP_RELEASE_CAP` = `1024`) |
| Altura de salto teórica (`v²/2g`) | ~88.4 px (continuo) | ~82.3 px continuo (~85.3 px discreto, nota en `physics_constants.gd`) | ~82.3 px continuo (Knuckles); ~96.6 px (Sonic) |
| Salto bajo el agua | `-4.4` px/t (~`-1126`) (`#345`) | `-3.0` px/t (`-$300` = `-768`) (`Knux_Jump`) | `-3.0` px/t (`UW_JUMP_FORCE_KNUCKLES` = `768`); Sonic usa `UW_JUMP_FORCE` (`896`) |
| Corte salto bajo el agua | `-2.2342` px/t (`-572`) (`#345`) | `-2.0` px/t (`-$200` = `-512`) (`Knux_JumpHeight`) | `-2.0` px/t (`UW_JUMP_RELEASE_CAP` = `512`) |
| Gravedad (normal / agua) | `0.21875` (`56`) / `0.10938` (`28`) (`#342`, `#345`) | `0.21875` (`$38` = `56`) / `0.0625` (`$10` = `16`) (`Knux_Stand_Freespace`) | `56` (`GRAVITY`) / `16` (`UW_GRAVITY`) |
| Tope X (normal / agua) | `5` (`1280`) / `4` (`1024`) (`#342`, `#345`) vs Sonic `6` (`#326`) | `6` (`$600` = `1536`) / `3` (`$300` = `768`) (`Knuckles_Init`, `Knuckles_Water`) | `1536` (`TOP_SPEED`) / `768` (`UW_TOP_SPEED`) |
| Aceleración (normal / agua) | `0.04688` (`12`) / `0.0234` (`6`) (`#342`, `#345`, igual que Sonic) | `0.046875` (`$C` = `12`) / `0.0234375` (`6`) | `12` (`ACCEL`) / `6` (`UW_ACCEL`) |
| Deceleración (normal) | `0.20312` (`52`) (`#342`) vs Sonic `0.3` (`77`) (`#326`) | `0.5` (`$80` = `128`) (`Knuckles_Init`) | `128` (`DECEL`) |
| Super (tope / acel. / decel.) | `7` / `0.08715` / `0.20312` (`#344`); salto `-7` | `8` (`$800`) / `0.09375` (`$18`) / `0.75` (`$C0`) (`Knux_Transform`) | SIN CONFIRMAR (sin constantes de Super Knuckles en `physics_constants.gd`) |

> **Nota de coherencia:** el port usa `TOP_SPEED = 1536` y `UW_GRAVITY = 16` (Sonic 2/3), no los del `.mfa`. La fuerza de salto de Knuckles (`JUMP_FORCE_KNUCKLES = 1536`) coincide con la decisión de Zuy en `docs/DECISIONES.md`.

---

## 2. Habilidades

### 2.1 Planeo y giro en el aire
- **Activación:**
  - *Original:* en estado `M = 1` (aire/salto, `G75`), nueva pulsación de salto (`Player_Input.K == 1`) con `A == 2` → `M = 21`, `S = 1`, desactiva `G75` (`#589`). No exige que `ysp >= -4`.
  - *S3K:* en `Knux_JumpHeight`, si `jumping != 0`, `ysp >= -$400` (`-4` px/t) y nueva pulsación de A/B/C → `Knux_Test_For_Glide` (`double_jump_flag = 1`, radios `10/10`, quita roll/rolljump). Si tiene 7 esmeraldas y ≥50 anillos, prioriza `Knux_Transform`.
- **Inicio (tick 0):**
  - *Original:* no fija velocidad inicial explícita en `#589`; solo activa `G90` (`#558`), que fija `Y = 24` y `U = 0` (`#745`).
  - *S3K:* `ysp += $200` (`+2` px/t) y si sigue `< 0`, `ysp = 0`. `ground_vel = $400` (`4` px/t); `xsp = ±$400` según dirección. `double_jump_property = 0` (der.) o `$80` (`-128`, izq.).
- **Tick a tick:**
  - *Original (`G90`, `#746-#755`):*
    - Vertical: si `G < 1` suma `0.5` (`+128`), si `G > 1` resta `0.5` (`-128`) → converge a `G = 1` px/t (`256`).
    - Horizontal (normal, `Player_Others.A == 0`): acelera `±0.2` (`±51.2`) hacia `±4` px/t (`±1024`); si ya superaba `±4`, frena `±0.4` (`±102.4`) (`#752-#755`). Super (`A == 1`): acelera `±0.3` hacia `±5` px/t (`±1280`), frena `±0.4` si supera (`#748-#751`).
  - *S3K (`Knuckles_Move_Glide`):*
    - Velocidad base (`ground_vel`): si `< $400` suma `8` (`0.03125` px/t). Si `$400 <= v < $1800` y no está girando (`(prop & $7F) == 0`), suma `4` (`0.015625` px/t); Super/Hyper suma `12` (`4 + 8`). Tope `$1800` (`24` px/t).
    - Giro (`double_jump_property` en `[0, 255]`): sostener izquierda acerca hacia `$80` de 2 en 2; sostener derecha acerca hacia `0` de 2 en 2; sin dirección, termina de completar el giro hasta `0` o `$80` de 2 en 2. `xsp = (cos(prop) * ground_vel) >> 8`.
    - Vertical (paracaídas): si `ysp >= $80` (`0.5` px/t), `ysp -= $20` (`-0.125` px/t); si `< $80`, `ysp += $20` (`+0.125` px/t). Oscila en torno a `0.5` px/t.
    - Borde superior del nivel: si `y < Camera_min_Y_pos + 16`, divide `xsp` y `ground_vel` entre 2 (`asr`).
- **Término:** soltar botón de salto (`#757` / `Knuckles_Glide`), tocar suelo (`#756` / `Knux_Gliding_HitFloor`), tocar pared (`#760-#761` / `Knuckles_Gliding_HitWall`).
- **Agua:**
  - *Original:* no cambia `G90` bajo el agua.
  - *S3K:* `Knuckles_Move_Glide` tampoco cambia la física de planeo bajo el agua.
- **Escudo:**
  - *Original:* Knuckles no activa habilidades de escudo (`A == 0` exigido en `#1005`, `#1019`, `#1035-#1036`).
  - *S3K:* Knuckles no usa escudos elementales (solo protección pasiva); el port ya lo bloquea (`player_shield_moves.gd:39`).
- **Colisiones:**
  - *Suelo:* *Original* pasa a `M = 22` (`#756`). *S3K* si ángulo plano (`(angle + $20) & $C0 == 0`) → deslizar (`flag = 3`); si pendiente empinada → `xsp = ground_vel`, `ysp = 0`, aterriza corriendo (`Knux_TouchFloor`).
  - *Pared:* *Original* solo agarra objetos del `Qualifier:33` (`#760-#761`). *S3K* si `Disable_wall_grab >= 0`, comprueba pared lateral; si falla, intenta encajar en borde superior (`d1` en `[0, 11]`). Si logra agarrarse → `flag = 4`, sonido `sfx_Grab` (Hyper a `ground_vel >= $480`: `sfx_Thump`, temblor `$14`, daña enemigos en pantalla). Si falla → caída (`flag = 2`).
  - *Techo:* SIN CONFIRMAR en *Original* (`G90` no lee `Player_SensorTop`). *S3K* `Knux_DoLevelCollision_CheckRet` resuelve techo como colisión de nivel.
- **Daño:** *Original* `M = 21` mantiene `Z = 1` (`#558`), postura ofensiva como bola. *S3K* `Touch_Enemy` y `Touch_Monitor`: `flag == 1` destruye badniks y monitores; contra jefes quita vida, rebota y pasa a `flag = 2` (caída). También desvía proyectiles con `shield_reaction` bit 3 (`Touch_ChkHurt_NoPowerUp`).
- **Sonidos:** *Original* `Impact1` al chocar pared escalable (`#760-#761`). *S3K* `sfx_Grab` (o `sfx_Thump` Hyper).
- **Animaciones:** *Original* `Player_Others.Y = 24` → `Knuckles` anim `25` (`#898`). *S3K* `anim = $20`, frames `$C0..$C4` según `RawAni_Knuckles_GlideTurn` (5 frames con espejo para `$C4`).
- **En el port (`port/engine/simulation/player/characters/knuckles_glide.gd`, `KnucklesGlide.State.GLIDE`):**
  - Activación (`try_start`): requiere `state == State.NONE`, `p.jumping`, y `p.ysp >= -cap` (`UW_JUMP_RELEASE_CAP` = `512` bajo el agua, `JUMP_RELEASE_CAP` = `1024` en aire). Desactiva `rolling` y `rolljumping`, fija radios `GLIDE_WIDTH_RADIUS` (`10`) / `GLIDE_HEIGHT_RADIUS` (`10`).
  - Inicio (tick 0): `p.ysp = maxi(p.ysp + GLIDE_START_Y_ADD, 0)` (`0x200` = `512`), `p.gsp = GLIDE_START_SPEED` (`0x400` = `1024`), `p.xsp = ±GLIDE_START_SPEED`, `turn = GLIDE_TURN_LEFT` (`0x80` = `128`) si mira a la izquierda o `0` si mira a la derecha, `p.ground_angle = 0`.
  - Cada tick (`_glide_step` / `_glide_speed`): si `p.gsp < 0` (rebote contra jefe) invierte `facing_left` y pasa a `State.FALL`. Si `p.gsp < GLIDE_LOW_SPEED_LIMIT` (`0x400` = `1024`), suma `GLIDE_ACCEL_LOW` (`8`); si no, y `p.gsp < GLIDE_MAX_SPEED` (`0x1800` = `6144`) y `turn & (GLIDE_TURN_LEFT - 1) == 0`, suma `GLIDE_ACCEL` (`4`). Gira `turn` en pasos de `GLIDE_TURN_STEP` (`2`) hacia `GLIDE_TURN_LEFT` (izquierda) o `0` (derecha). `p.xsp = (MdTrig.cos_md(turn) * p.gsp) >> SUBPIXEL_SHIFT`. Vertical: si `p.ysp >= GLIDE_SINK_SPEED` (`0x80` = `128`) resta `GLIDE_SINK_ACCEL` (`0x20` = `32`), si no suma `GLIDE_SINK_ACCEL`. Borde superior: si `p.pixel_y() < p.camera_top + GLIDE_TOP_MARGIN_PX` (`16`), divide `xsp` y `gsp` entre 2 (`>>= 1`).
  - Salida: suelo → `_hit_floor()` (llano → `State.SLIDE`, pendiente → aterriza corriendo conservando sentido `p.gsp * signi(p.xsp)`); pared → `_hit_wall()` llama a `climb.try_grab(p, side)` o cae; soltar `input.jump_held` → `p.xsp >>= GLIDE_RELEASE_X_SHIFT` (`2`, cuarta parte) y pasa a `State.FALL`.
  - Ataque: `KnucklesMoves.hits_from_below()` y `breaks_monitors()` devuelven `glide.attacking()` (`State.GLIDE` o `State.SLIDE`).
  - Agua y escudo: la física de planeo no cambia bajo el agua; `player_shield_moves.gd:39` bloquea las habilidades de escudo con `KnuxRock.is_knuckles(p)`.
  - Super Knuckles: sin bonus de aceleración implementado en `KnucklesGlide`.

### 2.2 Caída tras el planeo
- **Activación:**
  - *Original:* soltar salto en planeo (`#757`) o bajar de un muro sin saltar (`#777-#778`).
  - *S3K:* soltar A/B/C en planeo (`Knuckles_Glide`), fallar agarre de pared (`.fail`), deslizarse fuera de un borde (`.fail`), soltar pared (`Knuckles_LetGoOfWall`), o golpear un jefe planeando (`Touch_Enemy`).
- **Tick a tick:**
  - *Original:* `M = 0`, `B = B / 2`, `Y = 25` (`#757`). No hay estado dedicado: vuelve a física aérea normal (`M = 0`).
  - *S3K (`Knuckles_Fall_From_Glide`):* `flag = 2`, `xsp >>= 2` (cuarta parte al soltar planeo), restaura radios `9/19`. Cada tick permite control aéreo (`Knux_ChgJumpDir`) y suma gravedad `$38` (`56`), menos `$28` (`40`) bajo el agua (neto `16`).
- **Aterrizaje:**
  - *S3K:* pone `ground_vel = xsp = ysp = 0`, ajusta `y_pos`, reproduce `sfx_GlideLand`. Si el suelo es plano (`(angle + $20) & $C0 == 0`), pone `move_lock = $F` (`15` ticks) y `anim = $23` (agacharse/recuperar).
- **Animaciones:** *Original* `Y = 25` → anim `26` (`#899`). *S3K* `anim = $21`.
- **En el port (`port/engine/simulation/player/characters/knuckles_glide.gd`, `KnucklesGlide.State.FALL`):**
  - Activación (`fall`): al soltar salto en planeo (`xsp >>= GLIDE_RELEASE_X_SHIFT`, cuarta parte), al fallar `climb.try_grab()`, al rebotar contra un jefe (`p.gsp < 0`), al salirse del borde deslizando o al soltarse de la pared (`KnucklesClimb.Result.LET_GO`). Pone `p.jumping = false` y restaura radios con `KnucklesBox.restore_radii(p, false)` (si no cabe de pie, se hace bola).
  - Tick a tick (`_fall_step`): mueve con `(dx, dy)` previos y aplica `PlayerAir.chg_jump_dir`, `PlayerLook.reset_scr_part2`, `PlayerAir.jump_peak_decelerate` y `PlayerAir.air_gravity(p)` (`GRAVITY` = `56`, `UW_GRAVITY` = `16` en agua) con tope `MAX_FALL_SPEED` (`4096`).
  - Aterrizaje: pone `xsp = 0`, `gsp = 0` y llama a `PlayerAir.reset_on_floor(p)`. Si el ángulo es llano (`_is_flat`: `(angle + ANGLE_QUADRANT_ROUND) & ANGLE_QUADRANT_MASK == 0`), fija `p.move_lock = GLIDE_LAND_LOCK_FRAMES` (`15`) y `recover = CharacterMoves.Pose.LAND`. No reproduce `sfx_GlideLand`.

### 2.3 Deslizarse por el suelo
- **Activación:**
  - *Original:* tocar suelo (`L == 1`) durante el planeo (`#756`) → `M = 22` (`G92`).
  - *S3K:* aterrizar planeando en ángulo plano → `flag = 3` (`Knux_Gliding_HitFloor`), crea polvo (`mapping_frame $15`) salvo si `air_left < 12`.
- **Tick a tick:**
  - *Original (`G92`, `#783-#786`):* `S = 0`, `Y = 26`. Si `B < 0` suma `0.15` (`~38.4` subpx/t); si `B > 0` resta `0.15`. Termina cuando `-0.2 <= B < 0.2` → `M = 0`, `S = 1`.
  - *S3K (`Knuckles_Sliding`):* mientras mantenga A/B/C, frena `xsp` hacia 0 de `$20` (`32` = `0.125` px/t) en `$20`. Ajusta `y_pos` y `angle` al suelo; si `d1 >= 14` (cae por un borde), pasa a `flag = 2` (caída).
- **Término:**
  - *S3K:* soltar A/B/C o llegar a `xsp == 0` → `ground_vel = xsp = ysp = 0`, restaura radios `9/19`, `move_lock = $F` (`15` ticks), `anim = $22` (levantarse).
- **Daño:** *S3K* `flag == 3` sí destruye badniks y monitores (`Touch_Enemy`, `Touch_Monitor`). *Original* `M = 22` no fuerza `Z = 1` en `#559`.
- **Sonidos:** *S3K* `sfx_GroundSlide` cada 8 frames (`(Level_frame_counter+1) & 7 == 0`). *Original* ninguno.
- **Animaciones:** *Original* `Y = 26` → anim `27` (`#900`). *S3K* `mapping_frame $CC`, al levantarse `anim = $22`.
- **En el port (`port/engine/simulation/player/characters/knuckles_glide.gd`, `KnucklesGlide.State.SLIDE`):**
  - Activación: al aterrizar planeando en suelo llano (`_is_flat(p.ground_angle)`). En pendiente aterriza corriendo (`_stop_on_floor`, conservando `p.gsp * signi(p.xsp)`).
  - Tick a tick (`_slide_step`): mientras se mantenga `input.jump_held`, frena `p.xsp` hacia `0` en `GLIDE_SLIDE_DECEL` (`0x20` = `32`). Ajusta `y_sub` y `ground_angle` al suelo; si `f.x >= GLIDE_SLIDE_MAX_FLOOR_DIST` (`14` px), pasa a `State.FALL`.
  - Término (`_get_up`): al soltar `input.jump_held` o cruzar `0`, pone `xsp = ysp = gsp = 0`, llama a `_stop_on_floor(p)` (`KnucklesBox.restore_radii(p, true)`), fija `p.move_lock = GLIDE_LAND_LOCK_FRAMES` (`15`) y `recover = CharacterMoves.Pose.GET_UP`.
  - Daño: `attacking()` es `true` en `State.SLIDE`. No reproduce `sfx_GroundSlide`.

### 2.4 Agarrarse y trepar paredes
- **Activación:**
  - *Original (`#760-#761`):* planeando (`G90`) contra `Qualifier:33` con sensor lateral (`Player_SensorLeftBig` / `RightBig`) → `M = 23` (`G91`), `Player_Others.M = 10`, sonido `Impact1`, crea `Knuckles Climb` oculto (`#760-#763`, se autodestruye en 5 ticks).
  - *S3K (`Knuckles_Gliding_HitWall`):* `flag = 4`, guarda `x_pos+2 = x_pos` (si algo lo empuja en X o se sube a un objeto `Status_OnObj`, se suelta), `ground_vel = xsp = ysp = 0`.
- **Tick a tick:**
  - *Original (`G91`, `#766-#774`):* `S = 0`, `G = 0`, `Y = 27` (entra en anim `28`). Arriba: si `Player_SensorTop.Z == 0`, `Y -= 1` px/t y `Player_Others.Y = 27` (`#770`). Abajo: si `Player_SensorBottomBig.Z == 0`, `Y += 1` px/t y `Player_Others.Y = 28` (`#771`).
  - *S3K (`Knuckles_Wall_Climb`):* Arriba: `1` px/t (Super/Hyper: `2` px/t), tope en `Camera_min_Y_pos + 16`; si hay techo, empuja fuera. Abajo: `1` px/t (Super/Hyper: `2` px/t); si toca suelo (`d1 < 0`), aterriza con `anim = 5`. Anima cada 4 frames entre `$B7..$BC`.
- **Salir de la pared:**
  - *Salto de pared:* *Original (`#779-#780`):* botón de salto (`joystick 16`) → `M = 1`, `L = 0`, `G = -5` (`-1280`), `B = ∓3` (`∓768`) opuesto a la pared. *S3K:* A/B/C → `ysp = -$380` (`-3.5` px/t), `xsp = ±$400` (`±4` px/t) opuesto a la pared, cambia `facing`, radios `7/14`, `jumping = 1`, `rolling = 1`, `anim = 2`, `flag = 0`.
  - *Suelo / fondo de pared:* *Original* `L == 1` → `M = 0` (`#774`). *S3K* si baja más allá de la pared (`GetDistanceFromWall != 0`), `Knuckles_LetGoOfWall` (`flag = 2`, `anim = $21`).
  - *Bajar por el borde (arriba):* *Original* `Y = 25`, `B = G = 0` (`#777-#778`).
- **Animaciones:** *Original* `Y = 27` → anim `28`, `Y = 28` → anim `29` (`#901-#902`). *S3K* frames `$B7..$BC`.
- **En el port (`port/engine/simulation/player/characters/knuckles_climb.gd`, `KnucklesClimb.State.CLIMB`):**
  - Activación (`try_grab`): solo terreno (descarta `collision_map == null` o `p.on_object`). Sondea pared en `±p.width_radius`; si no toca, intenta encajar en borde superior con `CLIMB_WALL_PROBE_Y` (`11`) y `drop < CLIMB_LEDGE_SNAP_MAX` (`12`). Descarta superficies corribles (`PlayerSurface.runnable`). Conserva la caja de planeo (`GLIDE_WIDTH_RADIUS` / `GLIDE_HEIGHT_RADIUS`), guarda `_latch_x`, detiene velocidades y emite `CLIMB_GRAB_SOUND` (`"phut"` — usa el sonido de choque de F9 `#758/#759` en lugar de `Impact1` de `#760/#761` o `sfx_Grab` de S3K).
  - Tick a tick (`_climb_tick`): si `p.pixel_x() != _latch_x` (empujado en X), devuelve `Result.LET_GO` (pasa a `KnucklesGlide.State.FALL`). Arriba: si `_wall_dist(p, side, -CLIMB_WALL_PROBE_Y) >= CLIMB_LEDGE_GAP` (`4`) intenta `_start_ledge()`; si es `0`, sube `CLIMB_SPEED_PX` (`1` px/t) comprobando techo a `CLIMB_CEILING_PROBE_Y` (`18`) y tope `p.camera_top + CLIMB_TOP_MARGIN_PX` (`16`). Abajo: si `_wall_dist(p, side, CLIMB_WALL_PROBE_Y) != 0` devuelve `Result.LET_GO`; si detecta suelo a `CLIMB_FLOOR_PROBE_Y` (`19`) aterriza (de pie o en bola si no cabe bajo el techo); si no, baja `CLIMB_SPEED_PX` (`1` px/t).
  - Animación: `CLIMB_ANIM_RELOAD` (`2`, un cuadro cada 3 ticks en movimiento) ciclando sobre `CLIMB_ANIM_FRAMES` (`8`). Poses: `CLIMB_UP`, `CLIMB_DOWN`, `CLIMB_HOLD`.
  - Salto de pared (`_jump`): `input.jump_pressed` → `p.xsp = -side * CLIMB_JUMP_XSP` (`0x400` = `1024`), `p.ysp = CLIMB_JUMP_YSP` (`-0x380` = `-896`), `p.facing_left = side > 0`, `jumping = true`, `rolling = true`, `set_roll_radii()`.
  - Super Knuckles: no hay `CLIMB_SPEED_SUPER` en el port (siempre `CLIMB_SPEED_PX` = `1`).

### 2.5 Subirse al borde
- **Activación:**
  - *Original (`#775-#776`):* trepando (`G91`) con Arriba y el sensor lateral libre (`Z == 0`) → `M = 0`, `S = 1`, `G = -2` (`-512`), `B = ±1` (`±256`), `Y = 29` (anim `30`; al acabar vuelve a anim `1`, `#904`).
  - *S3K (`Knuckles_ClimbUp` / `Knuckles_Climb_Ledge`):* trepando con Arriba y `GetDistanceFromWall >= 4` → `flag = 5`.
- **Secuencia en S3K (`Knuckles_ClimbLedge_Frames`):** 4 pasos de `6` ticks de duración (total ~24 ticks; `x` se niega si mira a la izquierda):
  1. Frame `$BD`: `dx = +3`, `dy = -3`
  2. Frame `$BE`: `dx = +8`, `dy = -10`
  3. Frame `$BF`: `dx = -8`, `dy = -12`
  4. Frame `$D2`: `dx = +8`, `dy = -5` (reemplazado enseguida por `anim = 5` al terminar)
  Al acabar: `ground_vel = xsp = ysp = 0`, `Knux_TouchFloor`, `anim = 5` (`Knuckles_Climb_Ledge`).
- **En el port (`port/engine/simulation/player/characters/knuckles_climb.gd`, `KnucklesClimb.State.LEDGE`):**
  - Activación (`_start_ledge`): desde `State.CLIMB` con `input.up` y `_wall_dist(p, side, -CLIMB_WALL_PROBE_Y) >= CLIMB_LEDGE_GAP` (`4`). Simula los 4 desplazamientos de `CLIMB_LEDGE_STEPS` (`Vector2i(3, -3)`, `Vector2i(8, -10)`, `Vector2i(-8, -12)`, `Vector2i(8, -5)`) y exige que los pasos intermedios no metan el centro en sólido y que al final quepa de pie con `absi(fix) <= CLIMB_LEDGE_FIT_PX` (`14`) y `KnucklesBox.ceiling_dist(p) >= 0`.
  - Ejecución (`_ledge_tick`): avanza un paso cada `CLIMB_LEDGE_STEP_TICKS` (`6` ticks). Al alcanzar el último paso termina en el mismo tick (`set_stand_radii()`, `p.y_sub += _ledge_fix << SUBPIXEL_SHIFT`, `p.ground_angle = 0`, `PlayerAir.reset_on_floor(p)`). Pose: `CharacterMoves.Pose.CLIMB_LEDGE`.

### 2.6 Romper rocas (`Knux Rocks`)
- **En el original (`G222`, `#2160-#2166`):** si `Player_MovementValues.A == 2`, apaga solidez (`Flag 0 ON`). Al tocar con `Player_SensorLeftBig`/`RightBig` (`#2161-#2162`) destruye la roca, crea 10 trozos `Knux Rocks 2` y suena `39lo`. Si toca con `Player_SensorBottomBig` (`#2163`), además rebota `G = -5` (`-1280`), `L = 0`, `M = 1`.
- **En S3K:** no existe una rutina genérica en `Obj_Knuckles`; lo gestiona el objeto de pared rompible de cada zona (no incluido en esta ficha).
- **En el port:** ya implementado en `port/engine/simulation/objects/gimmicks/knux_rock.gd` (constantes `KNUX_ROCK_*` en `port/engine/physics_constants.gd:1318-1357`).

### 2.7 Objetos `Knuckles Climb` y `Knuckles Climb 2`
- **`Knuckles Climb`:** creado oculto al chocar contra pared escalable en planeo (`#760-#761`); solo vive 5 ticks (`#762-#763`) y se destruye también al empezar el frame (`#231`). En paralelo, `#760-#761` ponen `Player_Others.M = 10`, que en `G223` (`#2176`) destruye cualquier `HazardEnemy_Test 2` (Motobug) a ±170 px en X y ±130 px en Y.
- **`Knuckles Climb 2`:** resto de depuración; se crea y destruye al pulsar tecla 53 (`#188`). No tiene efecto de juego.

---

## 3. Diferencias de habilidades respecto a Sonic (en el original)

- **Sonic tiene y Knuckles no:**
  - Habilidades de escudo de fuego (`#1005`), eléctrico (`#1019`) y burbuja (`#1035-#1036`): todas exigen `Player_MovementValues.A == 0`.
  - Instashield / ataques de Sonic: SIN CONFIRMAR en `f9-all.txt` (solo se revisaron los tramos indicados).
- **Knuckles tiene y Sonic no:**
  - Planeo (`#589`, `G90`), deslizamiento (`G92`), agarre/escalada (`G91`), subirse al borde (`#775-#776`).
  - Romper `Knux Rocks` (`G222`, `#2160-#2166`).
  - Onda de choque contra Motobug al chocar con pared (`#760-#761` + `#2176`).

---

## 4. Objetos de Final Fall 1 que miran al personaje

| Evento | Objeto / sistema | Condición | Efecto con Knuckles |
|---|---|---|---|
| `#9`, `#320` | `Player_StartingPointKnuckles` | `GlobalVal(1:B) == 2` | Punto de aparición propio de Knuckles (y límite de reset de timer en `#11`). |
| `#1670` (línea) | Inicio de acto | `GlobalVal(1:B) == 2` | Configuración inicial (SIN CONFIRMAR detalle completo). |
| `#2049-#2054` | `Active 41` (cápsula/prisión) | `GlobalVal(1:B) == 2` | Animaciones propias `5`/`6` (vs `0`/`1` Sonic). |
| `#2090-#2092` | `Active 36/38/39/40` (tarjeta fin acto) | `GlobalVal(1:B) == 2` | Cambia retratos/texto a anim `1`. |
| `#2160-#2166` | `Knux Rocks` | `Player_MovementValues.A == 2` | Apaga solidez y las rompe al contacto (ya en `knux_rock.gd`). |
| `#2176` | `HazardEnemy_Test 2` (Motobug) | `Player_Others.M > 0` | Destruye Motobug en ±170 × ±130 px al chocar muro planeando. |
| `#2204-#2205` | `Great! A WALL!` | `GlobalVal(1:B) < 2` | Solo existe para Knuckles; se destruye con Sonic y Tails. |
| `#2206` | `RedSpring_Up 2` | `GlobalVal(1:B) == 2` | Destruye resortes que solapen `knuckles destroy` (ya en `level_triggers.gd:296,310`). |
| `#2214` | `FlagAllowXto1`, `Active 5` | `GlobalVal(1:B) == 2` | Destruye el bloqueo de la intro de caída (ya en `level_triggers.gd:323`). |
| `#2316-#2321` | `Monitor_1up 2`, `GUI_Icon` | `Player_MovementValues.A == 2` | Pone icono de 1-UP y HUD de Knuckles. |
| `#2330` | `cutscebe 4` | `GlobalVal(1:B) == 2` | Destruye `Great! A WALL!` al cruzarlo. |
| `#2403` | Discord Rich Presence | `GlobalVal(1:B) == 2` | Texto `"Final Fall Act 1 as Knuckles"`. |

---

## 5. Constantes en `port/engine/physics_constants.gd`

| Constante en el port | Valor en el port | Original (`.mfa`) | Sonic 3 (`s3k.asm`) | Estado / notas |
|---|---|---|---|---|
| `JUMP_FORCE_KNUCKLES` | `1536` (`6.0` px/t) | `-6.22` (~`-1592`) | `$600` (`1536`) | Implementada (`Knux_Jump`, `docs/DECISIONES.md`) |
| `UW_JUMP_FORCE_KNUCKLES` | `768` (`3.0` px/t) | `-4.4` (~`-1126`) | `$300` (`768`) | Implementada (`Knux_Jump`) |
| `GLIDE_WIDTH_RADIUS` / `GLIDE_HEIGHT_RADIUS` | `10` / `10` px | SensorBig `12`/`13` | `10` / `10` px | Implementadas (`Knux_Test_For_Glide`) |
| `GLIDE_START_Y_ADD` | `0x200` (`512`) | no suma | `$200` (`512`) | Implementada (tope `0` con `maxi`) |
| `GLIDE_START_SPEED` | `0x400` (`1024`) | no fija | `$400` (`1024`) | Implementada (`Knux_Test_For_Glide`) |
| `GLIDE_LOW_SPEED_LIMIT` | `0x400` (`1024`) | — | `$400` (`1024`) | Implementada (`Knuckles_Move_Glide`) |
| `GLIDE_ACCEL_LOW` / `GLIDE_ACCEL` | `8` / `4` | `0.2` (~`51`) | `8` / `4` | Implementadas (`Knuckles_Move_Glide`) |
| `GLIDE_MAX_SPEED` | `0x1800` (`6144`) | `4.0` (`1024`) | `$1800` (`6144`) | Implementada (`Knuckles_Move_Glide`) |
| `GLIDE_TURN_LEFT` / `GLIDE_TURN_STEP` | `0x80` (`128`) / `2` | no gira (acelera) | `$80` / `2` | Implementadas (`Knuckles_Move_Glide`) |
| `GLIDE_SINK_SPEED` / `GLIDE_SINK_ACCEL` | `0x80` (`128`) / `0x20` (`32`) | `1.0` (`256`) / `0.5` (`128`) | `$80` / `$20` | Implementadas (`Knuckles_Move_Glide`) |
| `GLIDE_TOP_MARGIN_PX` | `16` px | — | `$10` (`16` px) | Implementada (`Camera_min_Y_pos + $10`) |
| `GLIDE_RELEASE_X_SHIFT` | `2` (`/ 4`) | `>> 1` (`/ 2`) | `>> 2` (`/ 4`) | Implementada (`Knuckles_Glide`) |
| `GLIDE_SLIDE_DECEL` | `0x20` (`32`) | `0.15` (~`38`) | `$20` (`32`) | Implementada (`Knuckles_Sliding`) |
| `GLIDE_SLIDE_MAX_FLOOR_DIST` | `14` px | SIN CONFIRMAR | `14` px | Implementada (`Knuckles_Sliding`) |
| `GLIDE_LAND_LOCK_FRAMES` | `15` ticks | no bloquea | `$F` (`15`) | Implementada (`Knuckles_Fall_From_Glide`, `Knuckles_Sliding`) |
| `CLIMB_WALL_PROBE_Y` | `11` px | sensor `Big` | `±11` px | Implementada (`Knuckles_Wall_Climb`) |
| `CLIMB_FLOOR_PROBE_Y` / `CLIMB_CEILING_PROBE_Y` | `19` / `18` px | — | `y + 9 + radio` / `y - 8 - radio` | Implementadas (`Knuckles_Wall_Climb`) |
| `CLIMB_LEDGE_SNAP_MAX` | `12` px | — | `< 12` px | Implementada (`Knuckles_Gliding_HitWall`) |
| `CLIMB_SPEED_PX` | `1` px/t | `1` px/t | `1` px/t (Super `2`) | Implementada (`Knuckles_Wall_Climb`) |
| `CLIMB_LEDGE_GAP` | `4` px | sensor lateral == 0 | `4` px (`d1 >= 4`) | Implementada (`Knuckles_Wall_Climb`) |
| `CLIMB_TOP_MARGIN_PX` | `16` px | — | `16` px | Implementada (`Camera_min_Y_pos + 16`) |
| `CLIMB_ANIM_RELOAD` / `CLIMB_ANIM_FRAMES` | `2` / `8` | `Player_Others` auto | `3` / `6` cuadros | Implementadas (24 ticks totales repartidos en 8 imágenes de anim `28`) |
| `CLIMB_LEDGE_STEPS` / `CLIMB_LEDGE_STEP_TICKS` | `[(3,-3),(8,-10),(-8,-12),(8,-5)]` / `6` | anim `30` (una vez) | 4 pasos × `6` ticks | Implementadas (`Knuckles_ClimbLedge_Frames`) |
| `CLIMB_LEDGE_FIT_PX` | `14` px | — | — | Implementada (margen para apoyarse en borde inclinado) |
| `CLIMB_JUMP_XSP` / `CLIMB_JUMP_YSP` | `0x400` (`1024`) / `-0x380` (`-896`) | `768` / `-1280` | `$400` / `-$380` | Implementadas (`Knuckles_Wall_Climb`) |
| `CLIMB_GRAB_SOUND` | `"phut"` | `Impact1` (`#760/#761`) | `sfx_Grab` | Implementada (F9 `#758/#759` para Knuckles normal) |
| Super Knuckles (`GLIDE_ACCEL_SUPER_BONUS`, `CLIMB_SPEED_SUPER`) | No existe | `+0.1` / `1` px/t | `8` / `2` px/t | Pendiente (no existe en `physics_constants.gd`) |

---

## 6. Defectos del original que no hay que copiar

1. **Planeo sin giro ni velocidad inicial (`#589`, `#745-#755`):** activar el planeo subiendo conserva `G` hasta ir bajando con `±0.5`, y no existe la curva de giro característica de S3K.
2. **Deslizarse sin botón ni tope de caída (`G92`, `#783-#786`):** no deja cancelar soltando salto y usa corte arbitrario `[-0.2, 0.2]`; además no fuerza `Z = 1`, así que podría no dañar badniks al deslizar.
3. **Agarre solo por `Qualifier:33` (`#760-#761`):** en el port el terreno es por tiles, no por objetos cualificador. Usar los sensores de pared del jugador (y una marca explícita si alguna pared no debe agarrarse).
4. **Objeto temporal `Knuckles Climb` y evento `#188`:** `Knuckles Climb` es un temporizador de 5 ticks oculto (`#760-#763`) y `Knuckles Climb 2` un resto de tecla de depuración (`#188`). No copiar ninguno.
5. **Bug en `s3k.asm` al no moverse trepando:** sin `FixBugs`, `sub_F828` sobreescribe `d1` y reinicia el frame de trepar al soltar arriba/abajo (`Knuckles_Wall_Climb`). En el port no copiar ese bug.
6. **Bug en `s3k.asm` en `.checkFloorLeft/.checkFloorRight`:** suma `y_radius` a la coordenada `x` en lugar de `x_radius` (inofensivo porque ambos son 10). Usar `width_radius`.
7. **Super Knuckles/Hyper en `G105` (`#909`):** `Super Knuckles` fuerza anim `1` al caer (`M = 40`) en lugar de `20`.
