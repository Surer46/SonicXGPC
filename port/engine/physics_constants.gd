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
# Sonic 2 (Sonic_RollRepel) no usa dos factores: d0 = (sin * $50) >> 8 y, si
# d0 va contra el movimiento (cuesta arriba), d0 = d0 asr 2. Da lo mismo que
# (sin * 20) >> 8 (pisos anidados), pero se escribe como el original.
# SLOPE_FACTOR_ROLL_UP queda como referencia del plan (= 80 / 4).
const ROLL_REPEL_UP_SHIFT := 2          # asr.l #2 (Sonic_RollRepel)
## Sonic_Roll: solo se empieza a rodar con |gsp| >= $80 (0.5 px/frame).
const ROLL_MIN_SPEED := 128
## Sonic_RollLeft/Right (frenar rodando): al cruzar se pasa a ∓$80 (0.5 px/frame).
## Asimetría como en Sonic_TurnLeft/Right (ver player.gd).
const ROLL_DECEL_QUIRK_SPEED := 128
## Sonic_SetRollSpeeds: xsp se recorta a ±$1000 (16 px/frame) al rodar.
const ROLL_X_SPEED_CAP := 4096

# --- Spindash (Sonic 2: Sonic_CheckSpindash / Sonic_UpdateSpindash) ----------

const SPINDASH_BASE_SPEED := 2048      # $800 = 8 px/frame (SpindashSpeeds[0])
const SPINDASH_SPEED_STEP := 128       # $80 por índice (SpindashSpeeds: $800..$C00)
const SPINDASH_CHARGE_ADD := 512       # $200 por cada salto presionado al cargar
const SPINDASH_CHARGE_MAX := 2048      # $800 (índice máximo 8 -> $C00 = 12 px/frame)
const SPINDASH_CHARGE_INDEX_SHIFT := 8 # índice = byte alto del contador (move.b)
const SPINDASH_DECAY_SHIFT := 5        # contador -= contador lsr 5 cada frame

# --- Modos de 360° y control lock (Sonic_SlopeRepel, Sonic_JumpAngle) ---------

## Sonic_SlopeRepel: en pared o techo con |gsp| < $280 (2.5 px/frame) se
## suelta del suelo y se bloquea el control 30 frames ($1E, move_lock).
const SLOPE_REPEL_MIN_SPEED := 640
const MOVE_LOCK_FRAMES := 30
## Sonic_JumpAngle: en el aire el ángulo vuelve hacia 0 de 2 en 2.
const JUMP_ANGLE_STEP := 2

# --- Límites del nivel (Sonic_LevelBound; en PÍXELES) -------------------------

## Izquierda: Camera_Min_X_pos + $10.
const LEVEL_BOUND_LEFT_MARGIN := 16
## Derecha: Camera_Max_X_pos + $128 + $40 (sin jefe). Con la cámara de 320 px
## de ancho, Camera_Max_X_pos = ancho del nivel - 320, así que el límite queda
## en ancho del nivel + 40. Depende de la decisión #3 (resolución).
const LEVEL_BOUND_RIGHT_MARGIN := 40
## Abajo: Camera_Max_Y_pos + $E0; con 224 px de alto = alto del nivel + 0.
const LEVEL_BOUND_BOTTOM_MARGIN := 0

# --- Bajo el agua (todos los actos con agua; SPG: Underwater; s2.asm) ---------

const UW_ACCEL := 6                # 0.0234375 px/frame
const UW_DECEL := 64               # 0.25 px/frame
const UW_FRICTION := 6             # 0.0234375 px/frame
const UW_TOP_SPEED := 768          # 3 px/frame
const UW_GRAVITY := 16             # 0.0625 px/frame
const UW_JUMP_FORCE := 896         # 3.5 px/frame
# Bloque A4. Valores de Sonic 2 (s2.asm) en TODOS los actos con agua (decisión
# de Zuy, docs/DECISIONES.md). Ninguno sale del .mfa (perfiles de la entrega B4 §5).
# UW_ACCEL/UW_DECEL/UW_TOP_SPEED: Obj01_InWater ($6, $40, $300). UW_FRICTION =
# aceleración (Sonic_Move usa d5 para la fricción). UW_GRAVITY = $38 - $28
# (Obj01_MdAir/MdJump: "btst #6,status / subi.w #$28,y_vel" tras ObjectMoveAndFall).
# UW_JUMP_FORCE: Sonic_Jump "move.w #$380,d2".
const UW_AIR_ACCEL := 12           # S2: aceleración asl 1 = $C (Sonic_ChgJumpDir)
const UW_ROLL_FRICTION := 3        # S2: aceleración asr 1 = 3 (Sonic_RollSpeed)
const UW_JUMP_RELEASE_CAP := 512   # S2: -$200 (Sonic_JumpHeight bajo el agua)
## Al entrar (Obj01_InWater): "asr.w x_vel" una vez y "asr.w y_vel" dos veces.
const UW_ENTRY_XSP_SHIFT := 1      # S2: xsp asr 1 (mitad)
const UW_ENTRY_YSP_SHIFT := 2      # S2: ysp asr 2 (cuarta parte)
## Al salir (Obj01_OutWater): "asl y_vel" (salvo herido) y tope "-$1000".
const UW_EXIT_YSP_SHIFT := 1       # S2: ysp asl 1 (doble)
const UW_EXIT_YSP_CAP := 4096      # S2: y_vel <= -$1000 queda en -$1000 (16 px/frame)

# --- Aire bajo el agua (Obj0A, subtipo $81; ResumeMusic) ----------------------

const AIR_START := 30              # S2: "move.b #30,air_left" (ResumeMusic)
## Obj0A_Countdown: "subq.w #1,obj0a_timer / bpl" y recarga "#59": un segundo
## de aire cada 60 frames; el primero se descuenta el mismo frame de entrar
## (el temporizador de un objeto nuevo vale 0).
const AIR_SECOND_RELOAD := 59      # S2: move.w #59,obj0a_timer
const AIR_WARNING_1 := 25          # S2: cmpi.w #25,d0 (aviso; sonido en la Fase 3)
const AIR_WARNING_2 := 20          # S2: cmpi.w #20,d0
const AIR_WARNING_3 := 15          # S2: cmpi.w #15,d0
const AIR_COUNTDOWN_START := 12    # S2: cmpi.w #12,d0 (música y números desde aquí)
const AIR_NUMBER_INTERVAL := 1     # S2: subtipo $81 & $7F = 1 (un número cada 2 s)
const DROWN_FREEZE_FRAMES := 120   # S2: obj0a_time_until_freeze = 120
const DROWN_GRAVITY := 16          # S2: "addi.w #$10,y_vel(a2)" (Obj0A_PlayerHasDrowned)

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
## Valor inicial de los ángulos de sensor en AnglePos ("sin ángulo").
## Sonic 2 usa 3 (impar = marca); aquí solo 255 es marca (ver FLAGGED_ANGLE).
const SENSOR_ANGLE_INIT := 255

# --- Ángulos (unidades Mega Drive, 256 = vuelta; ver engine/math/md_trig.gd) ---

## Ángulo marcado ("sin ángulo", SPG: flagged tiles). Sonic 2 marca con
## cualquier impar (btst #0); aquí SOLO 255, porque los datos de Final Fall
## tienen ángulos impares reales (decisión del orquestador, A3). Debe ser igual
## a TileCollision.FLAGGED_ANGLE.
const FLAGGED_ANGLE := 255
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

# --- Cámara (A5; s2.asm ScrollHoriz / ScrollVerti / LevelSizeLoad; en PÍXELES) --
# El tamaño de pantalla NO va aquí: se lee del viewport en tiempo de ejecución.
# Con 320x224 las fórmulas dan los números fijos de S2 ($90, $A0, $60).

## ScrollHoriz: zona muerta horizontal. No hay scroll si
## x - camX está en [w/2 - 16, w/2) ("subi.w #(screen_width/2)-16" y
## "subi.w #16"). Es el mismo 16 para el borde y para el ancho de la zona.
const CAMERA_X_DEADZONE_OFFSET := 16
const CAMERA_X_DEADZONE_WIDTH := 16
## ScrollHoriz: tope de 16 px por frame (".scrollLeft: cmpi.w #-16" /
## ".scrollRight: cmpi.w #16").
const CAMERA_X_MAX_SPEED := 16
## Camera_Y_pos_bias por defecto = h/2 - 16 ($60 con 224; LevelSizeLoad y
## Obj01_ResetScr: "cmpi.w #(screen_height/2)-16").
const CAMERA_Y_BIAS_OFFSET := 16
## ScrollVerti en el aire: ventana de $20 arriba y $40 de alto alrededor del
## bias ("addi.w #$20,d0" / "subi.w #$40,d0").
const CAMERA_Y_AIR_WINDOW_TOP := 32
const CAMERA_Y_AIR_WINDOW_HEIGHT := 64
## ScrollVerti: topes por frame. Lento 2 (bias movido, ".doScroll_slow"),
## medio 6 (suelo con |inertia| < $800), rápido 16 (aire o |inertia| >= $800,
## ".doScroll_fast").
const CAMERA_Y_SPEED_SLOW := 2
const CAMERA_Y_SPEED_MEDIUM := 6
const CAMERA_Y_SPEED_FAST := 16
## ScrollVerti: |inertia| >= $800 (8 px/frame, en subpíxeles) usa el tope rápido.
const CAMERA_Y_FAST_INERTIA := 2048
## ScrollVerti: rodando se restan 5 px ("subq.w #5,d0"); es la diferencia de
## alto entre de pie y rodando (igual a ROLL_Y_SHIFT, se deja aparte porque es
## otra rutina).
const CAMERA_Y_ROLL_OFFSET := 5

## Sonic_Lookup / Sonic_Duck: frames con arriba/abajo antes de mover el bias
## ("cmpi.w #$78,(Sonic_Look_delay_counter)").
const LOOK_DELAY_FRAMES := 120
## Paso del bias por frame al mirar y al volver (addq/subq #2; ResetScr:
## "addq.w #4 / subq.w #2" = +2 o -2).
const LOOK_BIAS_STEP := 2
## Desplazamiento del bias respecto al de defecto (S2: $C8 - $60 = 104 hacia
## arriba, 8 - $60 = -88 hacia abajo). Se guarda como desplazamiento para no
## depender del alto de pantalla.
const LOOK_UP_MAX_OFFSET := 104
const LOOK_DOWN_MIN_OFFSET := -88

## Sonic_RecordPos: 64 entradas (índice de byte que avanza de 4 en 4).
const POS_RECORD_ENTRIES := 64
## Sonic_UpdateSpindash (rama original, sin fixBugs):
## Horiz_scroll_delay_val = $2000 - (((inertia - $800) * 2) & $1F00).
## ScrollHoriz le resta $100 por frame y usa el byte alto como frames atrás.
const SPINDASH_CAMERA_DELAY_BASE := 0x2000
const SPINDASH_CAMERA_DELAY_MASK := 0x1F00
const CAMERA_DELAY_STEP := 0x100

# --- Modo Sonic & Tails (Fase 3b; aún no se usa) ------------------------------

const TAILS_AI_DELAY_FRAMES := 16  # retraso fijo de la IA de Tails (estilo Sonic 3)
