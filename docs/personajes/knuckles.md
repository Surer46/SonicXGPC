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
- **Port actual:** `port/engine/physics_constants.gd` (1 px = 256 subpx, 60 ticks/s).

---

## 1. Medidas y física base (solo diferencias respecto a Sonic)

| Dato | Original (Final Fall 1) | Sonic 3 & Knuckles (`s3k.asm`) | Port de Sonic (`physics_constants.gd`) |
|---|---|---|---|
| Radio de pie (ancho / alto) | Sensores fijos: izq./der. ±11 (`Big` ±12), arriba -12 (`Big` -13), abajo +12 (`Big` +13) (`#320`, igual que Sonic `#318`) | 9 / 19 px (`Knuckles_Init`) | 9 / 19 px (`SONIC_WIDTH_RADIUS` / `SONIC_HEIGHT_RADIUS`) |
| Radio en bola (ancho / alto) | No cambia sensores en `#320`; SIN CONFIRMAR si los encoge al rodar | 7 / 14 px (`Knux_Jump`, `Knuckles_Wall_Climb`) | 7 / 14 px (`SONIC_ROLL_*`) |
| Radio planeando / deslizando | SIN CONFIRMAR (usa `Player_Sensor*Big`) | 10 / 10 px (`Knux_Test_For_Glide`) | No existe |
| Fuerza de salto (aire) | `-6.22` px/t (~`-1592` subpx/t) (`#342`) vs Sonic `-6.52` (`#326`) | `-6.0` px/t (`-$600` = `-1536`) (`Knux_Jump`) | `-6.5` px/t (`-1664`); ya existe `JUMP_FORCE_KNUCKLES := 1536` |
| Corte al soltar salto | `-3.78125` px/t (`-968`) (`#342`, igual que Sonic) | `-4.0` px/t (`-$400` = `-1024`) (`Knux_JumpHeight`) | `-4.0` px/t (`-1024`) |
| Altura de salto teórica (`v²/2g`) | ~88.4 px (continuo) | ~82.3 px continuo (~85.3 px discreto, nota en `physics_constants.gd:409`) | ~96.6 px |
| Salto bajo el agua | `-4.4` px/t (~`-1126`) (`#345`) | `-3.0` px/t (`-$300` = `-768`) (`Knux_Jump`) | `-3.5` px/t (`-896`) |
| Corte salto bajo el agua | `-2.2342` px/t (`-572`) (`#345`) | `-2.0` px/t (`-$200` = `-512`) (`Knux_JumpHeight`) | `-2.0` px/t (`-512`) |
| Gravedad (normal / agua) | `0.21875` (`56`) / `0.10938` (`28`) (`#342`, `#345`) | `0.21875` (`$38` = `56`) / `0.0625` (`$10` = `16`) (`Knux_Stand_Freespace`) | `56` / `16` |
| Tope X (normal / agua) | `5` (`1280`) / `4` (`1024`) (`#342`, `#345`) vs Sonic `6` (`#326`) | `6` (`$600` = `1536`) / `3` (`$300` = `768`) (`Knuckles_Init`, `Knuckles_Water`) | `1536` / `768` |
| Aceleración (normal / agua) | `0.04688` (`12`) / `0.0234` (`6`) (`#342`, `#345`, igual que Sonic) | `0.046875` (`$C` = `12`) / `0.0234375` (`6`) | `12` / `6` |
| Deceleración (normal) | `0.20312` (`52`) (`#342`) vs Sonic `0.3` (`77`) (`#326`) | `0.5` (`$80` = `128`) (`Knuckles_Init`) | `128` (`DECEL`) |
| Super (tope / acel. / decel.) | `7` / `0.08715` / `0.20312` (`#344`); salto `-7` | `8` (`$800`) / `0.09375` (`$18`) / `0.75` (`$C0`) (`Knux_Transform`) | No existe |

> **Nota de coherencia:** el port usa `TOP_SPEED = 1536` y `UW_GRAVITY = 16` (Sonic 2/3), no los del `.mfa`.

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

### 2.6 Romper rocas (`Knux Rocks`)
- **En el original (`G222`, `#2160-#2166`):** si `Player_MovementValues.A == 2`, apaga solidez (`Flag 0 ON`). Al tocar con `Player_SensorLeftBig`/`RightBig` (`#2161-#2162`) destruye la roca, crea 10 trozos `Knux Rocks 2` y suena `39lo`. Si toca con `Player_SensorBottomBig` (`#2163`), además rebota `G = -5` (`-1280`), `L = 0`, `M = 1`.
- **En S3K:** no existe una rutina genérica en `Obj_Knuckles`; lo gestiona el objeto de pared rompible de cada zona (no incluido en esta ficha).
- **En el port:** ya implementado en `port/engine/simulation/objects/gimmicks/knux_rock.gd` (constantes `KNUX_ROCK_*` en `physics_constants.gd:1214-1253`).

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
| `#2206` | `RedSpring_Up 2` | `GlobalVal(1:B) == 2` | Destruye resortes que solapen `knuckles destroy` (ya en `level_triggers.gd:283`). |
| `#2214` | `FlagAllowXto1`, `Active 5` | `GlobalVal(1:B) == 2` | Destruye el bloqueo de la intro de caída (ya en `level_triggers.gd:313`). |
| `#2316-#2321` | `Monitor_1up 2`, `GUI_Icon` | `Player_MovementValues.A == 2` | Pone icono de 1-UP y HUD de Knuckles. |
| `#2330` | `cutscebe 4` | `GlobalVal(1:B) == 2` | Destruye `Great! A WALL!` al cruzarlo. |
| `#2403` | Discord Rich Presence | `GlobalVal(1:B) == 2` | Texto `"Final Fall Act 1 as Knuckles"`. |

---

## 5. Tabla de constantes propuestas

| Constante propuesta | Original (px/t) | Sonic 3 (subpx / px/t) | Recomendación | Fuente |
|---|---|---|---|---|
| `JUMP_FORCE_KNUCKLES` | `-6.22` (~`-1592`) | `1536` (`$600` = `6.0`) | `1536` (ya existe) | `Knux_Jump`, `physics_constants.gd:74` |
| `GLIDE_WIDTH_RADIUS` / `GLIDE_HEIGHT_RADIUS` | SensorBig `12`/`13` | `10` / `10` px | `10` / `10` px | `Knux_Test_For_Glide` |
| `GLIDE_INIT_Y_ADD` | no suma | `512` (`$200` = `2.0`) | `512` (tope `0`) | `Knux_Test_For_Glide` |
| `GLIDE_INIT_SPEED` | no fija | `1024` (`$400` = `4.0`) | `1024` | `Knux_Test_For_Glide` |
| `GLIDE_ACCEL_LOW` / `GLIDE_ACCEL_NORMAL` | `0.2` (~`51`) | `8` / `4` (`0.03125` / `0.015625`) | `8` / `4` | `Knuckles_Move_Glide` |
| `GLIDE_ACCEL_SUPER_BONUS` | `+0.1` (~`26`) | `8` (`0.03125`) | `8` | `Knuckles_Move_Glide` |
| `GLIDE_MAX_SPEED` | `4.0` (`1024`) | `6144` (`$1800` = `24.0`) | `6144` | `Knuckles_Move_Glide` |
| `GLIDE_TURN_STEP` | no gira (acelera) | `2` (escala 0..255) | `2` | `Knuckles_Move_Glide` |
| `GLIDE_GRAVITY` / `GLIDE_TARGET_Y_VEL` | `0.5` (`128`) / `1.0` (`256`) | `32` (`$20`) / `128` (`$80`) | `32` / `128` | `Knuckles_Move_Glide` |
| `GLIDE_RELEASE_X_SHIFT` | `>> 1` (`/ 2`) | `>> 2` (`/ 4`) | `>> 2` (`/ 4`) | `Knuckles_Glide` |
| `GLIDE_FALL_GRAVITY` | `56` (`0.21875`) | `56` (`$38`), agua `16` (`$10`) | `56` / `16` | `Knuckles_Fall_From_Glide` |
| `GLIDE_SLIDE_DECEL` | `0.15` (~`38`) | `32` (`$20` = `0.125`) | `32` | `Knuckles_Sliding` |
| `GLIDE_SLIDE_MAX_FLOOR_DIST` | SIN CONFIRMAR | `14` px | `14` px | `Knuckles_Sliding` |
| `GLIDE_LAND_LOCK_FRAMES` | no bloquea | `15` (`$F`) | `15` | `Knuckles_Fall_From_Glide`, `Knuckles_Sliding` |
| `CLIMB_SPEED` / `CLIMB_SPEED_SUPER` | `1` px/t | `1` / `2` px/t | `1` / `2` px/t | `Knuckles_Wall_Climb` |
| `CLIMB_WALL_GAP_LEDGE` | sensor lateral == 0 | `4` px (`d1 >= 4`) | `4` px | `Knuckles_Wall_Climb` |
| `CLIMB_ANIM_INTERVAL` | `Player_Others` auto | `4` ticks (`reload 3`) | `4` ticks | `Knuckles_Wall_Climb` |
| `WALL_JUMP_X_VEL` / `WALL_JUMP_Y_VEL` | `3.0` / `-5.0` (`768`/`-1280`) | `1024` / `-896` (`$400`/`-$380`) | `1024` / `-896` | `Knuckles_Wall_Climb` |
| `CLIMB_LEDGE_FRAME_TICKS` | anim `30` (una vez) | `6` ticks × 4 pasos | `6` ticks × 4 pasos | `Knuckles_ClimbLedge_Frames` |

---

## 6. Defectos del original que no hay que copiar

1. **Planeo sin giro ni velocidad inicial (`#589`, `#745-#755`):** activar el planeo subiendo conserva `G` hasta ir bajando con `±0.5`, y no existe la curva de giro característica de S3K.
2. **Deslizarse sin botón ni tope de caída (`G92`, `#783-#786`):** no deja cancelar soltando salto y usa corte arbitrario `[-0.2, 0.2]`; además no fuerza `Z = 1`, así que podría no dañar badniks al deslizar.
3. **Agarre solo por `Qualifier:33` (`#760-#761`):** en el port el terreno es por tiles, no por objetos cualificador. Usar los sensores de pared del jugador (y una marca explícita si alguna pared no debe agarrarse).
4. **Objeto temporal `Knuckles Climb` y evento `#188`:** `Knuckles Climb` es un temporizador de 5 ticks oculto (`#760-#763`) y `Knuckles Climb 2` un resto de tecla de depuración (`#188`). No copiar ninguno.
5. **Bug en `s3k.asm` al no moverse trepando:** sin `FixBugs`, `sub_F828` sobreescribe `d1` y reinicia el frame de trepar al soltar arriba/abajo (`Knuckles_Wall_Climb`). En el port no copiar ese bug.
6. **Bug en `s3k.asm` en `.checkFloorLeft/.checkFloorRight`:** suma `y_radius` a la coordenada `x` en lugar de `x_radius` (inofensivo porque ambos son 10). Usar `width_radius`.
7. **Super Knuckles/Hyper en `G105` (`#909`):** `Super Knuckles` fuerza anim `1` al caer (`M = 40`) en lugar de `20`.
