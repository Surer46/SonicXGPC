class_name PhysicsConstants
extends RefCounted
## Única fuente de constantes de física (regla 7 de AGENTS.md).
##
## Todas las velocidades, aceleraciones y distancias de física van en SUBPÍXELES
## ENTEROS: 1 píxel = 256 subpíxeles (regla 8). Un valor de la Sonic Physics
## Guide (SPG) en px/frame se convierte multiplicando por 256; todos los valores
## clásicos dan enteros exactos, así que no hay redondeo.
##
## Referencias: SPG (info.sonicretro.org), páginas "Running", "Rolling",
## "Slope Physics", "Air State", "Underwater" y "Solid Tiles".
## Tabla de origen: docs/PLAN.md, sección 3.
##
## Ningún otro archivo debe contener números de física: se leen de aquí.

# --- Unidades -----------------------------------------------------------------

const SUBPIXELS_PER_PIXEL := 256
const SUBPIXEL_SHIFT := 8          # x_sub >> 8 == píxel (piso), 256 = 1 << 8
const TILE_SIZE := 16              # celda de colisión de 16x16 px (SPG: Solid Tiles)
const TILE_SHIFT := 4              # px >> 4 == celda
const TILE_MASK := 15              # px & 15 == columna/fila dentro de la celda

# --- Suelo (SPG: Running) -----------------------------------------------------

const ACCEL := 12                  # 0.046875 px/frame  (acceleration_speed)
const DECEL := 128                 # 0.5 px/frame       (deceleration_speed, al frenar)
const FRICTION := 12               # 0.046875 px/frame  (friction_speed, sin input)
const TOP_SPEED := 1536            # 6 px/frame         (top_speed)
const DECEL_QUIRK_SPEED := 128     # 0.5 px/frame       (SPG Running: al frenar y cruzar
                                   #  0, gsp pasa a -0.5 "deceleration quirk")
# Asimetría del quirk en Sonic 2 (s2.asm, Sonic_TurnLeft / Sonic_TurnRight):
# a la izquierda solo salta a -0.5 si el resultado es < 0 (exactamente 0 se queda
# en 0); a la derecha salta a +0.5 si el resultado es >= 0. No es una constante:
# es el orden de las comparaciones en player.gd (_move_left / _move_right).

# --- Aire (SPG: Air State, Jumping) -------------------------------------------

const AIR_ACCEL := 24              # 0.09375 px/frame   (air_acceleration_speed)
const GRAVITY := 56                # 0.21875 px/frame   (gravity_force)
const JUMP_FORCE := 1664           # 6.5 px/frame       (Sonic y Tails). Decisión #1 pendiente.
const JUMP_FORCE_KNUCKLES := 1536  # 6 px/frame
const JUMP_RELEASE_CAP := 1024     # 4 px/frame         (ysp se limita a -4 al soltar salto)
const MAX_FALL_SPEED := 4096       # 16 px/frame        (top_y_speed). OJO: Sonic 2 no
                                   #  tiene este tope hacia abajo (ver entrega A2); se
                                   #  aplica porque lo pide docs/PLAN.md.
const UP_VEL_CAP := 4032           # 15.75 px/frame ($FC0, Sonic_UpVelCap): tope hacia
                                   #  arriba cuando NO se está en un salto
const JUMP_MIN_CEILING_ROOM := 6   # px. SPG Jumping / Sonic_Jump: no salta si el techo
                                   #  está a menos de 6 px (CalcRoomOverHead)

# Resistencia del aire (SPG Air State): si -4 < ysp < 0, xsp -= (xsp div 0.125) / 256.
# En subpíxeles: xsp -= xsp div 32 (ver docs/PLAN.md, sección 3, sobre el truncado).
# Sonic 2 (Sonic_JumpPeakDecelerate) usa asr.w #5 (piso, no truncado) y aplica la
# resistencia con -1024 <= ysp <= -1 (cmpi.w #-$400 / blo, comparación sin signo).
const AIR_DRAG_YSP_LIMIT := 1024   # 4 px/frame
const AIR_DRAG_DIVISOR := 32       # 0.125 px/frame
const AIR_DRAG_SHIFT := 5          # xsp >> 5 == piso(xsp / 32)

# --- Pendientes y rodar (SPG: Slope Physics, Rolling) -------------------------

const SLOPE_FACTOR_NORMAL := 32         # 0.125 px/frame
const SLOPE_FACTOR_ROLL_UP := 20        # 0.078125 px/frame
const SLOPE_FACTOR_ROLL_DOWN := 80      # 0.3125 px/frame
const ROLL_FRICTION := 6                # 0.0234375 px/frame
const ROLL_DECEL := 32                  # 0.125 px/frame

# --- Bajo el agua (Hydro Haven; SPG: Underwater) ------------------------------

const UW_ACCEL := 6                # 0.0234375 px/frame
const UW_DECEL := 64               # 0.25 px/frame
const UW_FRICTION := 6             # 0.0234375 px/frame
const UW_TOP_SPEED := 768          # 3 px/frame
const UW_GRAVITY := 16             # 0.0625 px/frame
const UW_JUMP_FORCE := 896         # 3.5 px/frame

# --- Tamaño del jugador (SPG: Characters / Solid Tiles; en PÍXELES) -----------

const SONIC_WIDTH_RADIUS := 9      # sensores A/B a x ± 9
const SONIC_HEIGHT_RADIUS := 19    # sensores A/B a y + 19 (de pie)
# Al saltar Sonic 2 pasa a los radios de rodar (SPG Jumping; s2.asm Sonic_Jump:
# y_radius = $E, x_radius = 7, y_pos += 5). Al aterrizar vuelve a 19/9 y y -= 5
# (Sonic_ResetOnFloor).
const SONIC_ROLL_WIDTH_RADIUS := 7
const SONIC_ROLL_HEIGHT_RADIUS := 14
const ROLL_Y_SHIFT := 5            # px = SONIC_HEIGHT_RADIUS - SONIC_ROLL_HEIGHT_RADIUS

# --- Sensores de pared y techo (SPG: Solid Tiles; en PÍXELES) -----------------

## Sensores de empuje E/F: x ± 10 desde el centro (CheckLeft/RightWallDist).
const PUSH_SENSOR_DISTANCE := 10
## En suelo plano (bits 3..5 del ángulo de prueba en 0) los sensores de empuje
## bajan 8 px (y + 8) para detectar escalones bajos (CalcRoomInFront).
const PUSH_SENSOR_FLAT_Y_OFFSET := 8
## Sensor frontal de suelo/techo usado por CalcRoomInFront cuando la dirección
## de movimiento cae en el cuadrante de suelo o techo: y ± 10.
const FRONT_SENSOR_DISTANCE := 10
## Máscara de bits del ángulo que decide si el sensor de empuje baja 8 px
## ($38: CalcRoomInFront, andi.b #$38).
const PUSH_SENSOR_FLAT_MASK := 0x38

# --- Sensores de suelo (SPG: Solid Tiles, Ground sensors; en PÍXELES) ----------

## Si la distancia al suelo es menor que esto, el sensor está demasiado dentro
## del sólido y se ignora (no se reajusta la posición).
const GROUND_SNAP_MIN_DISTANCE := -14
## Distancia máxima hacia abajo a la que el jugador se "pega" al suelo:
## min(|xsp en px| + GROUND_SNAP_SPEED_MARGIN, GROUND_SNAP_MAX_DISTANCE) (Sonic 2).
const GROUND_SNAP_SPEED_MARGIN := 4
const GROUND_SNAP_MAX_DISTANCE := 14
## Valor inicial de los ángulos de sensor en AnglePos (impar = "sin ángulo").
const SENSOR_ANGLE_INIT := 3

# --- Ángulos (unidades Mega Drive, 256 = vuelta; ver engine/math/md_trig.gd) ---

const ANGLE_FLAG_BIT := 1          # ángulo impar = marca (SPG: flagged tiles)
const ANGLE_QUADRANT_MASK := 0xC0  # cuadrante = (ángulo + 0x20) & 0xC0
const ANGLE_QUADRANT_ROUND := 0x20 # 45°: redondeo al cuadrante más cercano
const ANGLE_QUADRANT_ROUND_LOW := 0x1F  # CalcRoomInFront redondea con $1F/$20
const ANGLE_RIGHT_ANGLE := 0x40    # 90°
const ANGLE_HALF_TURN := 0x80      # 180°
const ANGLE_FULL_TURN := 0x100     # 360°
## Sonic_Angle: si el ángulo nuevo difiere 0x20 (45°) o más del actual, se
## redondea el ACTUAL al cuadrante (SPG: "the angle difference is greater than 45°").
const ANGLE_SNAP_THRESHOLD := 0x20
## Sonic_SlopeResist no actúa si ((ángulo + 0x60) & 0xFF) >= 0xC0 (techos).
const SLOPE_RESIST_OFFSET := 0x60
const SLOPE_RESIST_LIMIT := 0xC0
## Obj01_CheckWallsOnGround no mira paredes si ((ángulo + 0x40) & 0x80) != 0.
const GROUND_WALL_CHECK_OFFSET := 0x40
## Salto: dirección = ángulo - 0x40 (perpendicular al suelo). Techo = ángulo + 0x80.

# --- Aterrizaje (SPG: Air State, "Reacquisition of the ground"; Sonic 2) -------

## Cuadrante de movimiento = (CalcAngle(xsp, ysp) - 0x20) & 0xC0:
## 0x00 abajo, 0x40 izquierda, 0x80 arriba, 0xC0 derecha.
## Rango del ángulo del suelo al aterrizar (Sonic_DoLevelCollision):
##  - empinado si (ángulo + 0x20) & 0x40 != 0  (0x20..0x5F y 0xA0..0xDF):
##      xsp = 0, ysp = min(ysp, LANDING_STEEP_YSP_CAP), gsp = ±ysp
##  - medio si (ángulo + 0x10) & 0x20 != 0     (0x10..0x1F y 0xE0..0xEF):
##      ysp = ysp >> 1, gsp = ±ysp
##  - plano en otro caso                       (0xF0..0x0F): ysp = 0, gsp = xsp
const LANDING_STEEP_OFFSET := 0x20
const LANDING_STEEP_MASK := 0x40
const LANDING_SLOPE_OFFSET := 0x10
const LANDING_SLOPE_MASK := 0x20
const LANDING_STEEP_YSP_CAP := 4032   # 15.75 px/frame ($FC0)
## Sólo aterriza si el sensor está a lo sumo (ysp en px + 8) px dentro del suelo.
const LANDING_SANITY_MARGIN := 8

# --- Modo Sonic & Tails (Fase 3b; aún no se usa) ------------------------------

const TAILS_AI_DELAY_FRAMES := 16  # retraso fijo de la IA de Tails (estilo Sonic 3)
