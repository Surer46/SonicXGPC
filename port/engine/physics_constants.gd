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
const SUBPIXEL_MASK := 255         # x_sub & 255 == subpíxel (palabra baja de x_pos)
const TILE_SIZE := 16              # celda de colisión de 16x16 px (SPG: Solid Tiles)
const TILE_SHIFT := 4              # px >> 4 == celda
const TILE_MASK := 15              # px & 15 == columna/fila dentro de la celda

# --- Subpasos a alta velocidad (A47) -----------------------------------------

## Desplazamiento máximo por subpaso en el aire (en píxeles y en subpíxeles).
## Si |xsp| o |ysp| supera SUBSTEP_MAX_SUB en _air_step, el movimiento del tick
## se divide en subpasos iguales para no atravesar paredes ni suelos delgados.
const SUBSTEP_MAX_PX := 11
const SUBSTEP_MAX_SUB := SUBSTEP_MAX_PX * SUBPIXELS_PER_PIXEL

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

## Velocidad mínima para frenazo y choque sonoros (misma que la animación).
const SKID_MIN_SPEED := 1024       # 4 px/frame ($400)

## Velocidad máxima (en subpíxeles/tick) con la que se mantiene la animación
## de empujar contra una pared entre dos choques (A189). Al chocar, gsp vuelve
## a 0 y sube con la aceleración a cada tick hasta cruzar 1 px (256 subpx), es
## decir, a * k * (k + 1) / 2 >= 256 (en plano; en pendiente de 45° se escala
## por cos 45° ≈ 0,707):
## - Normal (Sonic, Tails, Knuckles), a = 12 (ACCEL):
##   plano: 6 ticks (252 < 256) -> gsp = 72; 45°: 7 ticks (237 < 256) -> gsp = 84.
## - Zapatillas (todos) / Super Tails / Super Knuckles, a = 24 (SHOES_ACCEL):
##   plano: 4 ticks (240 < 256) -> gsp = 96; 45°: 5 ticks (254 < 256) -> gsp = 120.
## - Super Sonic (S2/S3K), a = 48 ($30):
##   plano: 2 ticks (144 < 256) -> gsp = 96; 45°: 3 ticks (204 < 256) -> gsp = 144.
## 160 ($A0 = 0,625 px/tick) cubre todos los casos con margen.
const PUSH_ANIM_MAX_SPEED := 160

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
## SonicKnux_Roll (Sonic 3): solo se empieza a rodar con |gsp| >= $100
## (1 px/frame). Por debajo, con abajo sin izquierda ni derecha, se agacha.
const ROLL_MIN_SPEED := 256
## Sonic_RollLeft/Right (frenar rodando): al cruzar se pasa a ∓$80 (0.5 px/frame).
## Asimetría como en Sonic_TurnLeft/Right (ver player.gd).
const ROLL_DECEL_QUIRK_SPEED := 128
## A257: parado rodando bajo un techo donde no cabe de pie, la dirección le da
## esta velocidad para salir ($200, el de S2 al rodar parado).
const ROLL_LOW_CEILING_PUSH := 512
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
## Derecha: Camera_Max_X_pos + $128 + $40 (sin jefe); $128 = 320 - 24. Como
## Camera_Max_X_pos = ancho del nivel - ancho de la vista, el límite queda en
## ancho del nivel + 40 con cualquier vista (Level._apply_bounds suma la vista).
## No cambia con la decisión #3 (427 o 320).
const LEVEL_BOUND_RIGHT_MARGIN := 40
## Margen desde el borde derecho de la vista cuando la cámara está bloqueada
## (arena de jefe): simétrico con LEVEL_BOUND_LEFT_MARGIN (16 px).
const BOSS_ARENA_RIGHT_MARGIN := 16
## Abajo: Camera_Max_Y_pos + $E0 ($E0 = el alto de pantalla de S2). Como
## Camera_Max_Y_pos = alto del nivel - alto de la vista, el límite queda en alto
## del nivel + 0 con cualquier vista (Level._apply_bounds suma la vista; 240 en
## 16:9 y 224 en 4:3 desde A24b).
const LEVEL_BOUND_BOTTOM_MARGIN := 0

# --- Bajo el agua (todos los actos con agua; SPG: Underwater; s2.asm) ---------

const UW_ACCEL := 6                # 0.0234375 px/frame
const UW_DECEL := 64               # 0.25 px/frame
const UW_FRICTION := 6             # 0.0234375 px/frame
const UW_TOP_SPEED := 768          # 3 px/frame
const UW_GRAVITY := 16             # 0.0625 px/frame
const UW_JUMP_FORCE := 896         # 3.5 px/frame
const UW_JUMP_FORCE_KNUCKLES := 768  # 3 px/frame (S3K Knux_Jump, -$300)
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
# Tails (S3K: Tails_Init 30/2 y 18/2; Tails_Jump $E y 7, y_pos += 1).
const TAILS_WIDTH_RADIUS := 9
const TAILS_HEIGHT_RADIUS := 15
const TAILS_ROLL_WIDTH_RADIUS := 7
const TAILS_ROLL_HEIGHT_RADIUS := 14
# Vuelo y nado (A299; S3K: Tails_Test_For_Flight y Tails_Move_FlySwim).
const TAILS_FLY_DURATION_TICKS := 480   # (8*60)/2, baja 1 de cada 2 frames
const TAILS_FLY_GRAVITY := 8            # addi.w #8,y_vel
const TAILS_FLY_ASCEND_ACCEL := 32      # subi.w #$20,y_vel
const TAILS_FLY_ASCEND_Y_LIMIT := -256  # con y_vel < -$100 no hay impulso
const TAILS_FLY_ASCEND_MAX_TICKS := 30# double_jump_flag de 2 a $20
const TAILS_FLY_TOP_MARGIN_PX := 16     # Camera_min_Y_pos + $10
const TAILS_FLY_SFX_INTERVAL := 16      # andi.b #$F
const TAILS_FLY_SFX_PHASE := 8          # addq.b #8
# Golpe de las colas (A301; S3K Touch_Enemy): ángulo de enemigo a Tails menos
# $20 dentro de $40, o sea con el enemigo encima. Rebote de Touch_EnemyNormal.
const TAILS_HIT_SECTOR_START := 0x20
const TAILS_HIT_SECTOR_WIDTH := 0x40
const TAILS_HIT_REBOUND_STEP := 0x100
# Planeo, caída y deslizamiento de Knuckles (A303; S3K: Knux_Test_For_Glide,
# Knuckles_Move_Glide, Knuckles_Glide y Knuckles_Sliding).
const GLIDE_WIDTH_RADIUS := 10
const GLIDE_HEIGHT_RADIUS := 10
const GLIDE_START_Y_ADD := 0x200        # se suma a y_vel; si queda subiendo, 0
const GLIDE_START_SPEED := 0x400
const GLIDE_LOW_SPEED_LIMIT := 0x400    # por debajo acelera el doble, también girando
const GLIDE_ACCEL_LOW := 8
const GLIDE_ACCEL := 4
const GLIDE_MAX_SPEED := 0x1800
## Ángulo de giro (byte): 0 derecha, $80 izquierda.
const GLIDE_TURN_LEFT := 0x80
const GLIDE_TURN_STEP := 2
const GLIDE_SINK_SPEED := 0x80          # paracaídas: y_vel tiende aquí
const GLIDE_SINK_ACCEL := 0x20
const GLIDE_TOP_MARGIN_PX := 16         # Camera_min_Y_pos + $10
const GLIDE_RELEASE_X_SHIFT := 2      # al soltar, x_vel a la cuarta parte
const GLIDE_LAND_LOCK_FRAMES := 15      # move_lock al aterrizar o levantarse
const GLIDE_SLIDE_DECEL := 0x20
const GLIDE_SLIDE_MAX_FLOOR_DIST := 14  # desde aquí se ha salido del borde

# Agarre, escalada y subida al borde de Knuckles (A304; S3K:
# Knuckles_Gliding_HitWall, Knuckles_Wall_Climb y Knuckles_ClimbLedge_Frames).
# Agarrado conserva la caja de planeo. Distancias en px desde el centro.
const CLIMB_WALL_PROBE_Y := 11          # sensor de pared: arriba o abajo (±11)
const CLIMB_FLOOR_PROBE_Y := 19         # suelo al bajar: y + 9 + radio
const CLIMB_CEILING_PROBE_Y := 18       # techo al subir: y - 8 - radio
const CLIMB_LEDGE_SNAP_MAX := 12        # al agarrarse baja al borde menos de esto
const CLIMB_SPEED_PX := 1
const CLIMB_LEDGE_GAP := 4              # pared a esta distancia: es el borde
const CLIMB_TOP_MARGIN_PX := 16         # Camera_min_Y_pos + 16
# El ciclo dura lo de Sonic 3 (6 cuadros $B7..$BC x 4 ticks = 24 ticks),
# repartido entre las 8 imágenes de la animación 28 (A305).
const CLIMB_ANIM_RELOAD := 2            # un cuadro cada 3 ticks en movimiento
const CLIMB_ANIM_FRAMES := 8
## Desplazamiento (x hacia la pared, y) de cada paso de la subida al borde.
const CLIMB_LEDGE_STEPS: Array[Vector2i] = [
	Vector2i(3, -3), Vector2i(8, -10), Vector2i(-8, -12), Vector2i(8, -5),
]
const CLIMB_LEDGE_STEP_TICKS := 6
const CLIMB_LEDGE_FIT_PX := 14          # margen para apoyarse en un borde inclinado
const CLIMB_JUMP_XSP := 0x400           # hacia el lado contrario a la pared
const CLIMB_JUMP_YSP := -0x380
## F9 #758/#759. «Impact1» (#760/#761) es el de Super Knuckles.
const CLIMB_GRAB_SOUND := "phut"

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
## Sonic_Balance (s2.asm, Sonic_Move; SPG: Balancing): solo se mira el borde
## si ChkFloorEdge (sensor en x, y + radio_y) no ve suelo a menos de $C px
## ("cmpi.w #$C,d1 / blt.w Sonic_Lookup").
const BALANCE_MIN_FLOOR_DISTANCE := 12
## Sonic_Balance sobre un objeto: d1 = width_pixels + x - x_obj; borde a la
## izquierda si d1 < 2, a la derecha si d1 >= width_pixels*2 - 2
## ("cmpi.w #2,d1" / "subq.w #2,d2").
const BALANCE_OBJECT_MARGIN := 2

# --- Ángulos (unidades Mega Drive, 256 = vuelta; ver engine/simulation/math/md_trig.gd) ---

## Ángulo marcado ("sin ángulo", SPG: flagged tiles). Sonic 2 marca con
## cualquier impar (btst #0); aquí SOLO 255, porque los datos de Final Fall
## tienen ángulos impares reales (decisión del orquestador, A3). Debe ser igual
## a TileCollision.FLAGGED_ANGLE.
const FLAGGED_ANGLE := 255
const ANGLE_QUADRANT_MASK := 0xC0  # cuadrante = (ángulo + 0x20) & 0xC0
const ANGLE_QUADRANT_ROUND := 0x20 # 45°: redondeo al cuadrante más cercano
const ANGLE_QUADRANT_ROUND_LOW := 0x1F  # CalcRoomInFront redondea con $1F/$20
const ANGLE_DIAGONAL_MASK := 0x3F # ángulo & máscara == ROUND: diagonal exacta de 45°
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
## A50: con los pies en el suelo, un techo o saliente que baje por delante hasta
## dejar el CENTRO del cuerpo dentro del sólido (los sensores de pared del suelo
## miran 8 px por debajo del centro y no lo ven) detiene el avance. Cuenta como
## dentro cuando la cabeza se hunde height_radius - BODY_CLIP_MARGIN píxeles o más.
const BODY_CLIP_MARGIN := 2
## A51: en _check_walls_on_ground, si la corrección de pared invierte xsp con
## más de esto en píxeles, Sonic está enterrado y no tocando una pared: xsp = 0.
const WALL_PUSH_OUT_MAX_PX := 14
## A496: cuánto puede subir una columna más que la anterior antes de contar como
## escalón y no suelo por el que se sube: cerca de la vertical la curva supera
## esto por columna, y un muro en llano salta de golpe.
const MAX_CLIMB_PER_COLUMN := 4
## A507: paso corto con el que se repite un tick que se suelta o choca en una
## curva cerrada (4 px).
const TRACK_STEP_SUB := 4 * SUBPIXELS_PER_PIXEL
## A517: paso cuando el tick salió del techo (2 px): con 4 px el primer paso ya
## no pisa la parte convexa de la esquina del techo a la pared.
## A522: también es el segundo intento de una curva hacia dentro que con 4 px falla.
const TRACK_FINE_STEP_SUB := 2 * SUBPIXELS_PER_PIXEL
## A507: giro máximo de la pista en un paso corto (unos 34°).
const TRACK_MAX_TURN := 0x18
## A507: una curva hacia fuera solo se sigue si acaba más empinada que esto (45°).
const TRACK_STEEP_SLOPE := 0x20
## A517: inclinación de la vertical (90°). A una curva hacia fuera que venía del
## techo le basta con acabar así, aunque sea menos empinada que al empezar.
const TRACK_WALL_SLOPE := 0x40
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

## A354 (se aparta de S2): al caer en la curva del pie de una pared apretando
## hacia ella, los ticks en los que esa dirección no frena la bajada. Sin esto
## se clava en la curva, se suelta y vuelve a caer desde parado.
const LANDING_WALL_SLIDE_LOCK := 16
## A354: lo que sobresale de una pared recta este ancho o menos, en píxeles, es
## parte de la pared y no un suelo donde posarse.
const WALL_LEDGE_MAX_WIDTH := 12

## A257: al aterrizar en ángulo empinado se muestrea la superficie (rayos hacia
## el "abajo" del ángulo, separados SURFACE_SAMPLE_STEP px, HALF_SAMPLES a cada
## lado) para saber si de verdad se puede correr por ella. En píxeles.
const SURFACE_SAMPLE_STEP := 4
const SURFACE_HALF_SAMPLES := 8
## El rayo llega hasta radio_y más este margen.
const SURFACE_CAST_EXTRA := 24
## Si el rayo central no toca, se prueba a esta distancia en muestras (8 px).
const SURFACE_ANCHOR_SAMPLES := 2
## Salto máximo entre muestras vecinas para que la superficie sea continua.
const SURFACE_MAX_STEP := 6
## Muestras mínimas (intervalos) del tramo continuo: 24 px.
const SURFACE_MIN_SAMPLES := 6
## Bulto convexo de radio menor de ~40 px: a ±12 px (SPAN muestras) la suma de
## los extremos supera al doble del centro en BULGE px o más.
const SURFACE_CONVEX_SPAN := 3
const SURFACE_CONVEX_BULGE := 4
## Rincón: a ±SPAN muestras los extremos quedan al menos esto más cerca que el
## doble del centro (radio menor de ~24 px).
const SURFACE_CORNER_BEND := 6
## Curva cóncava: los extremos del tramo quedan al menos esto más cerca.
const SURFACE_CONCAVE_BULGE := 5
## Lo mismo con ángulo de pared exacto (0x40 / 0xC0): el costado de un tubo.
const SURFACE_TUBE_BULGE := 3
## Recta vertical: sus extremos difieren como mucho esto en x (con escalones de
## 3 px sigue siendo una pared).
const SURFACE_VERTICAL_SPREAD := 4
## Si el centro del tramo se aparta de la cuerda STRAIGHT_BEND / 2 px o menos es
## una recta, y entonces también es pared si sube o baja RATIO veces lo que
## avanza en x o más (a menos de ~18° de la vertical).
const SURFACE_STRAIGHT_BEND := 4
const SURFACE_WALL_RATIO := 3

# --- Cámara (A5; s2.asm ScrollHoriz / ScrollVerti / LevelSizeLoad; en PÍXELES) --
# El tamaño de pantalla se lee del viewport en tiempo de ejecución; aquí solo va
# el ancho máximo de vista 4:3 (VIEW_4_3_MAX_WIDTH) para distinguir vista ancha.
# Con 320x224 las fórmulas dan los números fijos de S2 ($90, $A0, $60).

## Ancho máximo de vista en píxeles que cuenta como 4:3; cualquier vista más
## ancha cuenta como formato ancho (16:9). Compartido con ScreenMode.
const VIEW_4_3_MAX_WIDTH := 320
## A167: ancho máximo de una arena de jefe con la cámara bloqueada (la vista de
## 16:9, la más ancha del original). Una vista mayor muestra más a los lados,
## pero el jugador no pasa de aquí.
const BOSS_ARENA_MAX_VIEW_WIDTH := 427

## ScrollHoriz: zona muerta horizontal. No hay scroll si
## x - camX está en [w/2 - 16, w/2) ("subi.w #(screen_width/2)-16" y
## "subi.w #16"). Es el mismo 16 para el borde y para el ancho de la zona.
const CAMERA_X_DEADZONE_OFFSET := 16
const CAMERA_X_DEADZONE_WIDTH := 16
## Cámara de Sonic CD del original (G189 #1752-#1761): el adelanto crece un 3 %
## por tick hacia 100 px mientras no pase del tope de su velocidad (1/256 px por
## tick) y se deshace un 10 % por tick. Van en px.
const CAMERA_LEAD_GOAL := 100
const CAMERA_LEAD_GROW_PCT := 3
const CAMERA_LEAD_DECAY_PCT := 10
const CAMERA_LEAD_SLOW_SPEED := 0x400
const CAMERA_LEAD_SLOW_MAX := 30
const CAMERA_LEAD_FAST_SPEED := 0x680
const CAMERA_LEAD_FAST_MAX := 70
## ScrollHoriz: tope de 16 px por frame (".scrollLeft: cmpi.w #-16" /
## ".scrollRight: cmpi.w #16").
const CAMERA_X_MAX_SPEED := 16
## Camera_Y_pos_bias por defecto = h/2 - 16 ($60 con 224, $68 con 240; LevelSizeLoad y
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

# --- Habilidades de escudo (A170; Sonic_ShieldMoves de Sonic 3 & Knuckles) ----
## Fuego: |xsp| al lanzarse y retraso de cámara.
const SHIELD_FIRE_SPEED := 0x800
const SHIELD_FIRE_CAMERA_DELAY := 0x2000
## Rayo: ysp del segundo salto.
const SHIELD_LIGHTNING_Y_VEL := -0x580
## Burbuja: ysp de la caída y fuerza del rebote (fuera y bajo el agua).
const SHIELD_BUBBLE_DIVE_Y_VEL := 0x800
const SHIELD_BUBBLE_BOUNCE := 0x780
const SHIELD_BUBBLE_BOUNCE_UW := 0x400

# --- Modo Sonic & Tails (Fase 3b; aún no se usa) ------------------------------

const TAILS_AI_DELAY_FRAMES := 16  # retraso fijo de la IA de Tails (estilo Sonic 3)

# --- Objetos (A6): anillos, SolidObject, resortes, cambiadores de capa -------

## Touch_Rings (s2.asm L32000): caja del jugador. left = x - 8, ancho 16
## ("subq.w #8,d2 / moveq #$10,d4"); top = y - (y_radius - 3), alto
## 2 * (y_radius - 3) ("subq.b #3,d5 / sub.w d5,d3 / add.w d5,d5").
## A331: medio ancho de Player_CharacterSensor (27 x 34 de pie, 27 x 27 en bola);
## Sonic 2 usa 8, 16 y 3, y se quedaba corta (Zuy, 2026-12-25).
const PLAYER_TOUCH_X_OFFSET := 13
const PLAYER_TOUCH_Y_SHRINK := 1
## Touch_Rings: agachado (mapping_frame $4D) "addi.w #$C,d3 / moveq #$A,d5":
## top += 12 y d5 = 10, alto 20.
const PLAYER_TOUCH_DUCK_TOP := 12
const PLAYER_TOUCH_DUCK_HALF := 10
## Touch_Rings: caja del anillo. d0 = (anillo.x - 6) - left; toca si
## -12 <= d0 <= d4 ("subq.w #6,d0 / ... addi.w #$C,d0"). Igual en y.
const RING_TOUCH_OFFSET := 8
const RING_TOUCH_WIDTH := 16
## Touch_Rings: "cmpi.b #$5A,invulnerable_time(a0) / bhs.w Touch_Rings_Done".
## invulnerable_time lo pone HurtCharacter (A7, player_health.gd).
const RING_INVULNERABLE_LIMIT := 0x5A
## A171: escudo eléctrico (AttractedRing, como Obj_Attracted_Ring de S3K).
## Un Ring activo a RING_MAGNET_RANGE px o menos del centro del jugador en X
## y en Y se atrae. Sonic 3 usa 64, 0x30 y 0xC0: Zuy lo pidió más fuerte
## (2026-12-25), con 1,5 veces el alcance y 2,5 veces la aceleración.
const RING_MAGNET_RANGE := 96
## Aceleración por tick de cada eje hacia el jugador, en subpíxeles.
const RING_MAGNET_ACCEL := 0x78
## Aceleración del eje cuando su velocidad va en sentido contrario al jugador:
## frena más deprisa de lo que acelera.
const RING_MAGNET_TURN := 0x1E0

## SolidObject_cont (L35204): "addq.w #4,d3" (margen vertical de la caja).
const SOLID_Y_MARGIN := 4
## SolidObject_cont: "andi.w #$7FF,d3" (envuelve y a 2048).
const SOLID_Y_WRAP_MASK := 0x7FF
## SolidObject_LeftRight: "cmpi.w #4,d1 / bls.s SolidObject_SideAir".
const SOLID_SIDE_AIR_LIMIT := 4
## SolidObject_TopBottom: "cmpi.w #$10,d3 / blo.s SolidObject_Landed".
const SOLID_LAND_LIMIT := 0x10
## SolidObject.top_solid: los pies pueden estar hasta 16 px por debajo de la cara superior al
## caer. El original (#399/#403) admite 13; con 16 también llega Knuckles con su salto de
## Sonic 3 (1536, sube 85,3 px en una plataforma de 99 px).
const TOP_SOLID_TOLERANCE := 16
## SolidObject_Squash: "cmpi.w #$10,d0 / blo.w SolidObject_LeftRight".
const SOLID_SQUASH_LIMIT := 0x10

## Obj41_Init: objoff_30 = -$1000 (rojo) / -$A00 (amarillo, bit 1 del
## subtipo) ("move.w #-$1000,objoff_30(a0)" / "move.w #-$A00,objoff_30(a0)").
## Desde A38 los resortes no las usan (ver SPRING_FORCES): quedan para los
## monitores spring (monitor.gd) y, la amarilla, para el pushspring.
const SPRING_FORCE_RED := -0x1000
const SPRING_FORCE_YELLOW := -0xA00
## Fuerzas de los resortes según el original (A38, decisión de Zuy 2026-12-08).
## Subpíxeles/tick, siempre negativas como objoff_30: spring.gd pone el signo
## según la dirección. En los diagonales X e Y tienen la misma magnitud.
## Evento citado: acto 1 (frame 9) / acto 2 (frame 10).
const SPRING_RED_UP := -0xE00                # #1229 / #1143: G = -14
const SPRING_RED_RIGHT := -0x1000            # #1231 / #1145: B = 16
const SPRING_RED_LEFT := -0x1000             # #1232 / #1146: B = -16
const SPRING_RED_DOWN := -0x1000             # #1233 / #1147: G = 16
const SPRING_RED_UP_RIGHT := -0xC00          # #1234 / #1148: B = 12, G = -12
const SPRING_RED_UP_LEFT := -0xC00           # #1235 / #1149: B = -12, G = -12
const SPRING_YELLOW_UP := -0xA00             # #1238 / #1153: G = -10
const SPRING_YELLOW_RIGHT := -0xA00          # #1239 / #1154: B = 10
const SPRING_YELLOW_LEFT := -0xA00           # #1240 / #1155: B = -10
const SPRING_YELLOW_DOWN := -0xA00           # #1241 / #1156: G = 10
const SPRING_YELLOW_UP_RIGHT := -0x600       # #1242 / #1157: B = 6, G = -6
const SPRING_YELLOW_UP_LEFT := -0x800        # #1243 / #1158: B = -8, G = -8
## Por color y dirección del layout.
const SPRING_FORCES := {
	"red": {
		"up": SPRING_RED_UP,
		"right": SPRING_RED_RIGHT,
		"left": SPRING_RED_LEFT,
		"down": SPRING_RED_DOWN,
		"diagonal_up_right": SPRING_RED_UP_RIGHT,
		"diagonal_up_left": SPRING_RED_UP_LEFT,
	},
	"yellow": {
		"up": SPRING_YELLOW_UP,
		"right": SPRING_YELLOW_RIGHT,
		"left": SPRING_YELLOW_LEFT,
		"down": SPRING_YELLOW_DOWN,
		"diagonal_up_right": SPRING_YELLOW_UP_RIGHT,
		"diagonal_up_left": SPRING_YELLOW_UP_LEFT,
	},
}
## Obj41_Up / Obj41_Down (L33966, L34218): SolidObject con d1 = $1B,
## d2 = 8, d3 = $10; width_pixels = $10 (Obj41_Init).
const SPRING_V_D1 := 0x1B
const SPRING_V_D2 := 8
const SPRING_V_D3 := 0x10
const SPRING_V_WIDTH_PIXELS := 0x10
## Pushspring de Final Fall 2 (A8; no existe en S2). Su imagen (1652) mide
## 33 x 54: caja sólida con media anchura 16 (d1 = 16 + $B, como Obj41) y
## media altura 27 (d2); d3 = d2 + 8, el mismo patrón que Obj41_Up.
const PUSH_SPRING_D1 := 0x1B
const PUSH_SPRING_D2 := 0x1B
const PUSH_SPRING_D3 := 0x23
const PUSH_SPRING_WIDTH_PIXELS := 0x10
## Eventos #2204 / #2205: mientras el jugador lo empuja, el pushspring y el
## jugador avanzan 1 px por tick.
const PUSH_SPRING_STEP := 1
## Obj41_Horizontal (L34041): d1 = $13, d2 = $E, d3 = $F; width_pixels = 8.
const SPRING_H_D1 := 0x13
const SPRING_H_D2 := 0xE
const SPRING_H_D3 := 0xF
const SPRING_H_WIDTH_PIXELS := 8
## Obj41_DiagonallyUp (L34293): SlopedSolid con d1 = $1B, d2 = $10;
## width_pixels = $10 (como Up; supuesto, ver entrega A6).
const SPRING_D_D1 := 0x1B
const SPRING_D_D2 := 0x10
const SPRING_D_WIDTH_PIXELS := 0x10
## Obj41_SlopeData_DiagUp: alturas por cada 2 px de la caja (28 bytes).
const SPRING_DIAG_SLOPE := [
	0x10, 0x10, 0x10, 0x10, 0x10, 0x10, 0x10, 0x10, 0x10, 0x10, 0x10, 0x10,
	0x0E, 0x0C, 0x0A, 0x08, 0x06, 0x04, 0x02, 0x00, 0xFE,
	0xFC, 0xFC, 0xFC, 0xFC, 0xFC, 0xFC, 0xFC,
]
## loc_189CA (Up): "addq.w #8,y_pos(a1)"; loc_18CC6 (Down): "subq.w #8,y_pos(a1)".
const SPRING_V_PUSH := 8
## loc_18AEE (Horizontal): "addq.w #8,x_pos(a1)" y, sin volteo,
## "subi.w #$10,x_pos(a1)".
const SPRING_H_PUSH := 8
const SPRING_H_PUSH_FLIP := 0x10
## loc_18AEE: "move.w #$F,move_lock(a1)".
const SPRING_H_MOVE_LOCK := 0xF
## loc_18BC6: zona de disparo por cercanía, x en [xo, xo + $28) (volteado
## [xo - $28, xo)) e y en [yo - $18, yo + $18).
const SPRING_H_ZONE_X := 0x28
const SPRING_H_ZONE_Y := 0x18
## loc_18DD8 (Diagonal): "addq.w #6,y_pos(a1) / addq.w #6,x_pos(a1)" y,
## sin volteo, "subi.w #$C,x_pos(a1)".
const SPRING_D_PUSH := 6
const SPRING_D_PUSH_FLIP := 0xC
## Obj41_DiagonallyUp: se dispara si xo - 4 < xj (sin volteo) o
## xo + 4 >= xj (volteado) ("subq.w #4,d0" / "addq.w #4,d0").
const SPRING_D_TRIGGER_X := 4
## Ani_obj41 (scripts de AnimateSprite: duración, frames..., comando).
## $FF = volver al frame 0, $FD = cambiar a la animación del byte siguiente.
const ANIM_CMD_LOOP := 0xFF
const ANIM_CMD_CHANGE := 0xFD
const SPRING_ANIMS := [
	[0x0F, 0, 0xFF],                                 # 0: vertical quieto
	[0, 1, 0, 0, 2, 2, 2, 2, 2, 2, 0xFD, 0],         # 1: vertical disparo
	[0x0F, 3, 0xFF],                                 # 2: horizontal quieto
	[0, 4, 3, 3, 5, 5, 5, 5, 5, 5, 0xFD, 2],         # 3: horizontal disparo
	[0x0F, 7, 0xFF],                                 # 4: diagonal quieto
	[0, 8, 7, 7, 9, 9, 9, 9, 9, 9, 0xFD, 4],         # 5: diagonal disparo
]
const SPRING_ANIM_V_FIRE := 1
const SPRING_ANIM_H_IDLE := 2
const SPRING_ANIM_H_FIRE := 3
const SPRING_ANIM_D_IDLE := 4
const SPRING_ANIM_D_FIRE := 5

## Cambiadores de capa de Final Fall (eventos #514-#517 del .mfa): la prueba
## es solape de rectángulos con la caja del Player de Fusion, 28x28 con
## hotspot (14, 14), constante (no cambia al rodar).
const FUSION_PLAYER_BOX_HALF := 14
const FUSION_PLAYER_BOX_SIZE := 28

# --- Daño, muerte y vidas (A7; s2.asm HurtCharacter, KillCharacter, Obj01) ----
#
# Sin acceso a s2.asm en la sesión de A7: las rutinas se citan por nombre y los
# valores se cruzaron a mano (ver entrega A7, sección de citas).

## HurtCharacter: "move.w #-$400,y_vel / move.w #-$200,x_vel"; bajo el agua
## "move.w #-$200,y_vel / move.w #-$100,x_vel". x_vel se niega si el jugador
## no está a la izquierda del objeto ("cmp.w x_pos(a2),d0 / blo").
const HURT_Y_VEL := -0x400
const HURT_X_VEL := 0x200
const UW_HURT_Y_VEL := -0x200
const UW_HURT_X_VEL := 0x100
## Obj01_Hurt: "addi.w #$30,y_vel" y bajo el agua "subi.w #$20,y_vel" (neto $10).
const HURT_GRAVITY := 0x30
const UW_HURT_GRAVITY := 0x10
## HurtCharacter y Obj01_HurtStop: "move.b #$78,invulnerable_time".
const INVULNERABLE_TIME := 0x78
## KillCharacter: "move.w #-$700,y_vel / move.w #0,x_vel / move.w #0,inertia".
const DEATH_Y_VEL := -0x700
## ObjectMoveAndFall (Obj01_Dead): "addi.w #$38,y_vel".
const DEATH_GRAVITY := 0x38
## CheckGameOver: muerto y con y > Camera_Max_Y_pos + $100 pasa a la rutina 8.
## Aquí relativo a level_bottom (= Camera_Max_Y_pos + alto de la vista, que en S2
## es $E0; ver LEVEL_BOUND_BOTTOM_MARGIN): $100 - $E0 = $20 px bajo el nivel.
## A275: el mismo margen se cuenta bajo el borde inferior de la vista quieta (224 o
## 240 px de alto) del jugador que sigue la cámara (S3: Camera_Y_pos + $100).
const DEATH_GONE_MARGIN := 0x100 - 0xE0
## CheckGameOver: "move.w #60,restart_countdown"; Obj01_Gone lo descuenta y
## al llegar a 0 reinicia el nivel (aquí: el jugador reaparece en el inicio).
const RESTART_COUNTDOWN := 60
## Life_count inicial de S2.
const LIVES_START := 3

# --- Anillos perdidos (Obj37; s2.asm HurtCharacter -> Obj37) -------------------

## Obj37_Init: "cmpi.w #32,d5 / blo" (como mucho 32 anillos).
const LOST_RINGS_MAX := 32
## SpillRingData: velocidades (x_vel, y_vel) de cada anillo, en orden. Los
## 16 primeros son el círculo grande, los 16 siguientes el pequeño (la mitad).
## Se generan en S1 con CalcSine en pasos de $10 de ángulo y velocidad $400
## (y $200 tras 16 anillos); S2 los guarda ya calculados.
const LOST_RING_VELS := [
	[-0xC4, -0x3EC], [0xC4, -0x3EC], [-0x238, -0x350], [0x238, -0x350],
	[-0x350, -0x238], [0x350, -0x238], [-0x3EC, -0xC4], [0x3EC, -0xC4],
	[-0x3EC, 0xC4], [0x3EC, 0xC4], [-0x350, 0x238], [0x350, 0x238],
	[-0x238, 0x350], [0x238, 0x350], [-0xC4, 0x3EC], [0xC4, 0x3EC],
	[-0x62, -0x1F6], [0x62, -0x1F6], [-0x11C, -0x1A8], [0x11C, -0x1A8],
	[-0x1A8, -0x11C], [0x1A8, -0x11C], [-0x1F6, -0x62], [0x1F6, -0x62],
	[-0x1F6, 0x62], [0x1F6, 0x62], [-0x1A8, 0x11C], [0x1A8, 0x11C],
	[-0x11C, 0x1A8], [0x11C, 0x1A8], [-0x62, 0x1F6], [0x62, 0x1F6],
]
## Obj37_Main: "addi.w #$18,y_vel".
const LOST_RING_GRAVITY := 0x18
## Obj37_Main: busca suelo solo si "(Vint_runcount + d7) & 7 == 0". d7 es el
## contador de ExecuteObjects; aquí se usa el índice del anillo (aproximación).
const LOST_RING_FLOOR_MASK := 7
## y_radius de Obj37 (RingCheckFloorDist mira y + 8).
const LOST_RING_Y_RADIUS := 8
## Rebote: "asr.w #2,d0 / sub.w d0,y_vel / neg.w y_vel" (pierde 1/4).
const LOST_RING_BOUNCE_SHIFT := 2
## Ring_spill_anim_counter: "move.b #-1" al soltar; ChangeRingFrame le resta 1
## por frame después de los objetos; con 0 los anillos se borran.
const LOST_RING_LIFE := 0xFF
## collision_flags $47 = Touch_Sizes 7: medio ancho y medio alto 6.
const LOST_RING_TOUCH_HALF := 8
## Obj37_ChkDel: se borran con y > Camera_Max_Y_pos + $E0 (= level_bottom).
const LOST_RING_BOTTOM_MARGIN := 0

# --- TouchResponse (s2.asm TouchResponse / Touch_Monitor) ---------------------

## Touch_ChkValue: los objetos de clase $40 (anillos perdidos) no se recogen
## con invulnerable_time >= 90 ("cmpi.w #90,invulnerable_time / bhs").
const TOUCH_INVULNERABLE_LIMIT := 90
## Touch_Monitor: rompe desde abajo solo si y_jugador - $10 >= y_monitor.
const MONITOR_BELOW_MARGIN := 0x10
## Touch_Monitor: "move.w #-$180,y_vel(a1)" (el monitor salta y cae).
const MONITOR_BUMP_Y_VEL := -0x180

# --- Monitores (Obj26 / Obj2E) -------------------------------------------------

## collision_flags $46 = Touch_Sizes 6: medio ancho y medio alto $10.
const MONITOR_TOUCH_HALF := 0x10
## Los monitores siguen con la caja del jugador de Sonic 2, que encaja con su
## parte sólida: con la grande, estar pegado a uno ya sería tocarlo.
const MONITOR_PLAYER_HALF_WIDTH := 8
const MONITOR_PLAYER_Y_SHRINK := 3
## Obj26_Main: SolidObject_Monitor con d1 = $1A, d2 = $F, d3 = $10.
const MONITOR_SOLID_D1 := 0x1A
const MONITOR_SOLID_D2 := 0x0F
const MONITOR_SOLID_D3 := 0x10
## Obj26_Init: y_radius $F (ObjCheckFloorDist al caer), width_pixels $E.
const MONITOR_Y_RADIUS := 0x0F
const MONITOR_WIDTH_PIXELS := 0x0E
## Obj26 cayendo: ObjectMoveAndFall ("addi.w #$38,y_vel").
const MONITOR_GRAVITY := 0x38
## Obj2E_Init: "move.w #-$300,y_vel"; Obj2E_Raise: "addi.w #$18,y_vel"; el
## efecto se aplica cuando y_vel deja de ser negativa (32 frames después).
const MONITOR_ICON_Y_VEL := -0x300
const MONITOR_ICON_GRAVITY := 0x18
## Obj2E: anillos del monitor de anillos ("addi.w #10,(Ring_count)").
const MONITOR_RINGS := 10
## Corrección del port (regla 11b; docs/DECISIONES.md, A287): frame_index ->
## {id del layout: contenido real}. En Final Fall 2 (frame 10) el
## Monitor_SuperForm id 148, en (4629, 839), se rompe sin dar nada; pasa a ser
## el monitor de la pluma (Monitor_Feather 2). El layout sigue reflejando el
## .mfa.
const MONITOR_CONTENT_FIXES := {10: {148: "feather"}}
## Obj2E: "move.w #20*60,invincibility_time". Sonic 2 usa 20*60; aquí manda la
## decisión de Zuy (A276): la invencibilidad dura lo mismo que su música
## (DemoInvincibility), que suena hasta 21,9 s.
const INVINCIBILITY_TIME := 1314
## Obj2E: "move.w #20*60,speedshoes_time".
const SPEEDSHOES_TIME := 20 * 60
## Obj2E (zapatillas): "move.w #$C00,(Sonic_top_speed) / #$18,(Sonic_acceleration)
## / #$80,(Sonic_deceleration)". Como en Sonic_Move y Sonic_ChgJumpDir, la
## fricción es la aceleración y la del aire es el doble; la de rodar es
## ROLL_FRICTION siempre (Sonic 3 & Knuckles), no la mitad de la aceleración
## (ver FRICTION, AIR_ACCEL y ROLL_FRICTION).
const SHOES_TOP_SPEED := 0xC00
const SHOES_ACCEL := 0x18
const SHOES_DECEL := 0x80
const SHOES_FRICTION := 0x18
const SHOES_AIR_ACCEL := 0x30
## Monitor Feather (frame 9, G233 #2280-#2284): baja la gravedad 0.07 px/tick2
## (de 0.21875 a 0.14875; 0.14875 * 256 ≈ 38). En agua aplica la misma
## proporción sobre UW_GRAVITY (16 * 38 / 56 ≈ 11). Dura lo que suena su música
## (22 s, mismo criterio de Zuy que INVINCIBILITY_TIME).
const FEATHER_GRAVITY := 38
const FEATHER_UW_GRAVITY := 11
const FEATHER_TIME := 1320

# --- Pinchos (Obj36) -----------------------------------------------------------

## Obj36_InitData subtipo 0 ($10, $10): width_pixels y y_radius. Las imágenes
## de Final Fall (31x30 y 30x31) son el grupo de dos pinchos de S2.
const SPIKES_WIDTH_PIXELS := 0x10
const SPIKES_Y_RADIUS := 0x10
## Obj36_Upright / _Upsidedown: SolidObject con d1 = width_pixels + $B,
## d2 = y_radius, d3 = y_radius + 1. Obj36_Sideways usa los mismos d1/d2/d3
## (con width_pixels = y_radius = $10 la caja es cuadrada).
const SPIKES_SOLID_EXTRA_W := 0x0B
const SPIKES_SOLID_EXTRA_D3 := 1

# --- MarkObjGone (s2.asm MarkObjGone) -------------------------------------------

## El objeto se descarga si ((x & $FF80) - Camera_X_pos_coarse) sin signo
## > $280, con coarse = (Camera_X_pos - $80) & $FF80.
const OBJ_GONE_MASK := 0xFF80
const OBJ_GONE_CAMERA_OFFSET := 0x80
const OBJ_GONE_RANGE := 0x280
## A24: $280 = 128 + 320 (pantalla) + 192. Con una vista más ancha se suma lo
## que sobra de 320 y se redondea hacia arriba a bloques de $80 (768 con 427),
## para que los márgenes fuera de pantalla no encojan. DECISIONES.md, A24.
const OBJ_GONE_BASE_WIDTH := VIEW_4_3_MAX_WIDTH
const OBJ_GONE_STEP := 0x80

# --- Badniks (A9) ----------------------------------------------------------------
#
# Velocidades en subpíxeles por tick (1 px/frame de Fusion = $100). Los
# movimientos de Fusion con "speed n" se toman como n/8 px por frame (supuesto
# marcado como ESTIMADO). Las medias cajas de contacto de badniks y proyectiles
# salen de las imágenes de Fusion en manifest.json.

## Medias cajas por defecto de Badnik y BadnikProjectile (sobrescritas por cada subclase).
const BADNIK_DEFAULT_TOUCH_HALF := 8
const PROJECTILE_DEFAULT_HALF := 4

## Rebote al destruir un badnik (#1715, #1719, #2171, #2174): G = min(-5, -G).
## Siempre sube al menos 5 px/frame (-$500 subpíxeles/tick).
const BADNIK_BOUNCE_MIN_Y := -0x500
## badnikkillpoints (#2252-2263): puntos por posición en la cadena
## (NewVolumeController.B - 1, tope 4): 100, 200, 500, 1000, 10000.
const BADNIK_CHAIN_POINTS := [100, 200, 500, 1000, 10000]
## badnikkillpoints (#2252, #2255-2260): sube 32 ticks antes de sumar los puntos.
const BADNIK_SCORE_DELAY := 32
## Caminantes (TileSensor): se pegan al suelo si -8 <= d < 12 (como
## ObjFloorDist en el Motobug/Crabmeat de S1); fuera de eso, giran.
const BADNIK_FLOOR_MIN := -8
const BADNIK_FLOOR_MAX := 12

## Motobug (HazardEnemy_Test 2, #2169-2188). Imagen 42 x 24.
const MOTOBUG_TOUCH_HW := 21
const MOTOBUG_TOUCH_HH := 12
# La imagen es par: su última fila queda 11 px por debajo del centro (A259).
const MOTOBUG_Y_RADIUS := 11
## x = C + cos(D) * 30 (truncado simétrico por cuadrante), D += 2 grados por
## frame (180 pasos por vuelta). Tabla entera fija para determinismo entre
## plataformas (sin punto flotante).
const MOTOBUG_SWAY_OFFSETS := [
	30, 29, 29, 29, 29, 29, 29, 29, 28, 28, 28, 27, 27, 26, 26,
	25, 25, 24, 24, 23, 22, 22, 21, 20, 20, 19, 18, 17, 16, 15,
	15, 14, 13, 12, 11, 10, 9, 8, 7, 6, 5, 4, 3, 2, 1,
	0, -1, -2, -3, -4, -5, -6, -7, -8, -9, -10, -11, -12, -13, -14,
	-15, -15, -16, -17, -18, -19, -20, -20, -21, -22, -22, -23, -24, -24, -25,
	-25, -26, -26, -27, -27, -28, -28, -28, -29, -29, -29, -29, -29, -29, -29,
	-30, -29, -29, -29, -29, -29, -29, -29, -28, -28, -28, -27, -27, -26, -26,
	-25, -25, -24, -24, -23, -22, -22, -21, -20, -20, -19, -18, -17, -16, -15,
	-15, -14, -13, -12, -11, -10, -9, -8, -7, -6, -5, -4, -3, -2, -1,
	0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14,
	15, 15, 16, 17, 18, 19, 20, 20, 21, 22, 22, 23, 24, 24, 25,
	25, 26, 26, 27, 27, 28, 28, 28, 29, 29, 29, 29, 29, 29, 29,
]
## Jugador en +-100 x / +-60 y: E += 1; con E == 40 se para (anim1).
const MOTOBUG_RANGE_X := 100
const MOTOBUG_RANGE_Y := 60
const MOTOBUG_STOP_COUNT := 40
## Parado y jugador fuera de rango: F += 1; con F >= 60 vuelve a moverse.
const MOTOBUG_RESUME_COUNT := 60
## #2171, #2174: suma 100 puntos fijos inmediatos sin entrar en la cadena.
const MOTOBUG_KILL_POINTS := 100
## #2173: parado (anim1) y jugador con G >= 0 hace de bumper (G = -4 px/frame).
const MOTOBUG_BUMPER_Y := -0x400

## Crabmeat (Badnik_Crabmeat, #1295-1321). Imagen 42 x 31.
const CRAB_TOUCH_HW := 21
const CRAB_TOUCH_HH := 15
const CRAB_Y_RADIUS := 15
## C += B con B = +-1 px/frame.
const CRAB_SPEED := 0x100
## Pausa al girar (anim6 de Badnik_Crabmeat en animations.json: 4 frames a
## speed 4, repeat 1 -> 4 * 100 / 4 = 100 ticks) y disparo dentro de la pausa
## si el jugador está a menos de 220 px en x (#1308-1311: G = 70, baja 1 por
## tick y dispara un par por frame mientras 0 < G < 10 -> 9 pares).
const CRAB_PAUSE_TICKS := 100 # ESTIMADO: fórmula de animación de Fusion sin confirmar (docs/DECISIONES.md)
const CRAB_FIRE_COUNTDOWN := 70
const CRAB_FIRE_BURST_END := 10
const CRAB_FIRE_RANGE_X := 220
## Bolas en (+-13, -5): Active object 5/6 (#1311), imágenes 1467/1469 y
## 1470/1471 (alternan entre 6x6 hotspot 3,3 y 12x12 hotspot 6,6). La caja fija
## toma el frame grande (12x12 -> media caja 6).
const CRAB_SHOT_DX := 13
const CRAB_SHOT_DY := -5
const CRAB_SHOT_XSP := 0x100 # ESTIMADO: movimiento de Active object 5/6 no volcado (misil Crabmeat S1)
const CRAB_SHOT_YSP := -0x400 # ESTIMADO: movimiento de Active object 5/6 no volcado (misil Crabmeat S1)
const CRAB_SHOT_GRAVITY := 0x38 # ESTIMADO: gravedad de Active object 5/6 no volcada (ObjectFall S1)
const CRAB_SHOT_HALF := 6

## Buzzbomber (Badnik_Buzzbomber, #1262-1283). Imagen 64 x 48.
const BUZZ_TOUCH_HW := 32
const BUZZ_TOUCH_HH := 24
## +-3 px/frame, gira al pasar C +- 320.
const BUZZ_SPEED := 0x300
const BUZZ_RANGE := 320
## #1270-1272: D = (bx - px) - (by - py) sin valor absoluto; dispara si D < 4
## con el jugador delante y debajo.
const BUZZ_FIRE_TOLERANCE := 4
## Parado mientras dispara (anim6 de Badnik_Buzzbomber en animations.json:
## 17 frames a speed 30, repeat 1 -> ceil(17 * 100 / 30) = 57 ticks).
const BUZZ_FIRE_PAUSE := 57 # ESTIMADO: fórmula de animación de Fusion sin confirmar (docs/DECISIONES.md)
## Bala en (+-12, +20); avanza (+-2, +2) px/frame. Imagen 672: 12 x 12.
const BUZZ_SHOT_DX := 12
const BUZZ_SHOT_DY := 20
const BUZZ_SHOT_SPEED := 0x200
const BUZZ_SHOT_HALF := 6

## Shooter bot (#1699-1723). Imagen 55 x 39.
const SHOOTER_TOUCH_HW := 27
const SHOOTER_TOUCH_HH := 19
## Jugador en +-120 x / +-130 y: A += 1; con A >= 120 empieza a disparar.
const SHOOTER_RANGE_X := 120
const SHOOTER_RANGE_Y := 130
const SHOOTER_WAKE_COUNT := 120
## Tras las 5 balas A = -60 (espera 180 frames hasta volver a disparar).
const SHOOTER_COOLDOWN := -60
## Ciclo de anim6 por bala (Shooter bot en animations.json: 4 frames a speed
## 25, repeat 1 -> 4 ticks/frame, ciclo 16 ticks, entra en frame 2 en tick 9).
const SHOOTER_FIRE_PERIOD := 16 # ESTIMADO: fórmula de animación de Fusion sin confirmar (docs/DECISIONES.md)
const SHOOTER_FIRE_TICK := 9 # ESTIMADO: frame 2 de anim6; fórmula de animación de Fusion sin confirmar (docs/DECISIONES.md)
## Bala B = 1..5: velocidad de Fusion -8, -4, 0, 4, 8 (n/8 px/frame).
const SHOOTER_SHOT_XSP := [-0x100, -0x80, 0, 0x80, 0x100] # ESTIMADO: speed n de Fusion como n/8 px/frame
## y += A/2 con A = -10 y A += 0.5: y_vel -5 px/frame, +0,25 px/frame^2.
const SHOOTER_SHOT_YSP := -0x500
const SHOOTER_SHOT_GRAVITY := 0x40
## Imagen 1835 (Shooterbullet): 7 x 7 (hotspot 3, 3).
const SHOOTER_SHOT_HALF := 3

## Frog / Mantis Badnik (#1624-1663). Imagen 33 x 29.
const FROG_TOUCH_HW := 16
const FROG_TOUCH_HH := 14
# Tras saltar, su última fila opaca queda 13 px por debajo del centro (A259).
const FROG_Y_RADIUS := 13
## Corrección del port (regla 11b; docs/DECISIONES.md, A338): frame_index ->
## {id del layout: px que baja}. Estas ranas esperan enterradas, pero el .mfa las
## deja casi enteras a la vista: bajan hasta asomar solo los ojos, como las
## demás, y la 387, que está en un suelo de piedra, hasta no verse.
const HIDDEN_BADNIK_DROPS := {9: {230: 6, 387: 20}, 10: {119: 10, 171: 6}}
## Salta con el jugador delante a menos de 100 px en x y +-100 en y.
const FROG_JUMP_RANGE_X := 100
const FROG_JUMP_RANGE_Y := 100
## y += A/3 con A = -12 y A += 0,4: y_vel -4 px/frame, +0,133 px/frame^2.
const FROG_JUMP_YSP := -0x400
const FROG_JUMP_GRAVITY := 0x22
## Ataque: C += 2 por frame (#1629 y #1630 duplicados) con el jugador en
## +-100 x / +-130 y; C > 120 -> C = -Random(40) y saca la lengua.
const FROG_ATTACK_RANGE_X := 100
const FROG_ATTACK_RANGE_Y := 130
const FROG_ATTACK_STEP := 2
const FROG_ATTACK_COUNT := 120
const FROG_ATTACK_RANDOM := 40
## Semilla por defecto del generador pseudoaleatorio de Level (replays deterministas).
const LEVEL_DEFAULT_RNG_SEED := 1
## D > 10: lengua; D > 120: fin del ataque.
const FROG_TONGUE_TICK := 10
const FROG_ATTACK_END := 120
## Lengua: vive 80 frames; al tocar al jugador lo atrae (x_vel +-2 px/frame,
## y_vel 0) sin dañar. Imágenes 6380/6385 (frogtongueleft/right): 54 x 10 con
## hotspot en el extremo unido a la rana -> centro a +-27 px, media caja 27 x 5.
const FROG_TONGUE_LIFE := 80
const FROG_TONGUE_PULL := 0x200
const FROG_TONGUE_DX := 27
const FROG_TONGUE_HW := 27
const FROG_TONGUE_HH := 5

## Butterfly (#1666-1688). Imagen 32 x 32.
const BUTTERFLY_TOUCH_HW := 16
const BUTTERFLY_TOUCH_HH := 16
## Despierta con el jugador en +-170 x / +-130 y; se para fuera de
## +-180 x / +-150 y.
const BUTTERFLY_WAKE_X := 170
const BUTTERFLY_WAKE_Y := 130
const BUTTERFLY_SLEEP_X := 180
const BUTTERFLY_SLEEP_Y := 150
## #1678: persiguiendo, pasa a atacar (animación 6) con |dx| < 60 y |dy| < 80
## respecto al jugador más cercano; sigue atacando hasta dormirse o reiniciarse.
const BUTTERFLY_ATTACK_X := 60
const BUTTERFLY_ATTACK_Y := 80
## Velocidad de Fusion 1 al despertar, +1 cada 50 ms (3 frames a 60 Hz, #1680)
## mientras esté entre 1 y 9 (tope 10); 1 = $20 subpíxeles por frame.
const BUTTERFLY_SPEED_START := 1
const BUTTERFLY_SPEED_MAX := 10
const BUTTERFLY_SPEED_PERIOD := 3
const BUTTERFLY_SPEED_UNIT := 0x20 # ESTIMADO: speed 1 de Fusion como 1/8 px/frame

## Asteron (Asteron 2, #2191-2200). Imagen 32 x 28.
const ASTERON_TOUCH_HW := 16
const ASTERON_TOUCH_HH := 14
## Despierta con el jugador en +-70 x / +-60 y: va hacia él a velocidad 2
## (0,25 px/frame) y explota a los 100 frames en 5 flechas de velocidad 12.
const ASTERON_RANGE_X := 70
const ASTERON_RANGE_Y := 60
const ASTERON_SPEED := 0x40 # ESTIMADO: speed 2 de Fusion como 2/8 px/frame
const ASTERON_FUSE := 100
const ASTERON_SHOT_SPEED := 0x180 # ESTIMADO: speed 12 de Fusion como 12/8 px/frame
## Flechas en diagonal: 1,5 * cos(45) px/frame.
## Cajas desde manifest.json: stararrowup (855, 7x6 -> 3x3), stararrowl/r
## (852/854, 7x4 -> 3x2), stararrowdl/dr (857/859, 5x5 -> 2x2).
const ASTERON_SHOT_DIAG := 0x10F # ESTIMADO: speed 12 de Fusion * cos(45)
const ASTERON_ARROW_UP_HW := 3
const ASTERON_ARROW_UP_HH := 3
const ASTERON_ARROW_SIDE_HW := 3
const ASTERON_ARROW_SIDE_HH := 2
const ASTERON_ARROW_DIAG_HW := 2
const ASTERON_ARROW_DIAG_HH := 2

# --- Lamp Post (A9, #1924-1928) -----------------------------------------------

## Imagen 30 x 64 (hotspot abajo). Caja de contacto de S2 (Obj79): |dx| < 8 y
## -$40 <= dy < $28 respecto del centro.
const LAMP_POST_TOUCH_X := 8
const LAMP_POST_TOUCH_TOP := 0x40
const LAMP_POST_TOUCH_BOTTOM := 0x28
## Media altura de la imagen (30 x 64, hotspot [15, 63]): el pie del poste es
## y_centro + LAMP_POST_HALF_HEIGHT - 1 (coincide con Y('Lamp Post') en Fusion).
const LAMP_POST_HALF_HEIGHT := 32
## #1926: reaparición en Y('Lamp Post') - 16 (Y = pie del poste).
const LAMP_POST_RESPAWN_RISE := 16
## #13: con 25 anillos o más y Timer > 3000 ms (180 ticks a 60 Hz) aparece la
## estrella del bonus en (x, pie - 77).
const LAMP_POST_STAR_RINGS := 25
const LAMP_POST_STAR_MIN_TICKS := 180
const LAMP_POST_STAR_RISE := 77

# --- Estrella de los Bonus Stages (A617; docs/eventos/bonus-stages.md, §1.1) ---
# Ángulo, giro y radio van en veinteavos (de grado o de píxel): los pasos del
# original (0.05, 0.2, 0.25) quedan enteros.
const BONUS_STAR_PARTICLES := 8
const BONUS_STAR_UNIT := 20
## #15: (360 / AnimNum - 1) * índice grados. HIPÓTESIS: AnimNum = 8.
const BONUS_STAR_PHASE_DEGREES := 360 / BONUS_STAR_PARTICLES - 1
## #14, #20, #22: giro por tick, de 3° a 8° a pasos de 0.05°.
const BONUS_STAR_SPIN_MIN := 60
const BONUS_STAR_SPIN_MAX := 160
const BONUS_STAR_SPIN_STEP := 1
## #18, #19: radio, crece 0.25 px hasta 35 px y mengua 0.2 px.
const BONUS_STAR_RADIUS_MAX := 700
const BONUS_STAR_RADIUS_GROW := 5
const BONUS_STAR_RADIUS_SHRINK := 4
## El radio vertical de la elipse es el horizontal entre esto (#17).
const BONUS_STAR_FLATTEN := 5
## S < 240 crece y acelera; S > 300 mengua y frena.
const BONUS_STAR_GROW_UNTIL := 240
const BONUS_STAR_SHRINK_AFTER := 300
## #26: 100 < S < 350, |x - cx| < 20 y cy - 5 <= y <= cy + 10, cayendo.
const BONUS_STAR_CATCH_AFTER := 100
const BONUS_STAR_CATCH_BEFORE := 350
const BONUS_STAR_CATCH_HALF_WIDTH := 20
const BONUS_STAR_CATCH_ABOVE := 5
const BONUS_STAR_CATCH_BELOW := 10

# --- Reloj del acto y Time Over (A9e, Final Fall 1 #1860-#1864) ---------------

## Frame 9 #1860-#1864: General Time 2 sube 1 por tick a 60 Hz; en #1861
## Score_minutes = General Time 2 / 3600 y Score_Seconds = (General Time 2 / 60) mod 60.
## #1864 mata al jugador (Player_MovementValues.R = 2, #841) al llegar a 9:59
## (9 * 3600 + 59 * 60 = 35940 ticks).
const TIME_OVER_TICKS := 35940


# --- A14 fin de acto (Final Fall, frame 9; docs/eventos/final-fall-fin-de-acto.txt) -----------
# Cada constante cita el evento de Fusion de donde sale. Los valores de Fusion que son
# velocidades (0..100) se convierten a px/tick con ACT_END_FUSION_SPEED_DIV (ESTIMADO, igual
# que ASTERON_SPEED: 1/8 px por unidad).

## EvenMoreValues H (tipo de fin de acto): 1 = letrero (#2030), 2 = cápsula (#2061, #2114).
const ACT_END_KIND_SIGNPOST := 1
const ACT_END_KIND_CAPSULE := 2
## H inicial por frame: el frame 9 (Final Fall 1) empieza con 1 y el 10 (Final Fall 2) con 2
## (#2113 / #2114 eligen la animación "Act 1" / "Act 2" por H). El frame 12 (Peak Panic
## 2) termina con cápsula por decisión del port: el letrero del original (#2397) no
## sale nunca. Otro frame: letrero.
const ACT_END_KIND_BY_FRAME := {9: 1, 10: 2, 12: 2}
const ACT_END_KIND_DEFAULT := 1
## Unidades de velocidad de Fusion -> px por tick (ESTIMADO, 1/8 px por unidad).
const ACT_END_FUSION_SPEED_DIV := 8.0
## Fusion mide los temporizadores en ms; a 60 Hz: ms * 60 / 1000 redondeado (como 50 ms = 3).
## #2046 every 100 ms; #2055 every 80 ms (4,8 -> 5); #2105 / #2107 every 40 ms (2,4 -> 2).
const ACT_END_DECEL_TICKS := 6
const ACT_END_SPARKLE_TICKS := 5
const ACT_END_BLIP_TICKS := 2

# Cámara de jefe (G213, G189).
## #1956-#1958: Activate boss camera B sube 1 por tick hasta 100 y baja 5 por tick con J == 1.
const BOSS_CAM_B_MAX := 100
const BOSS_CAM_B_UP := 1
const BOSS_CAM_B_DOWN := 5
## #1769: la vista sube B / 2 píxeles.
const BOSS_CAM_Y_DIVISOR := 2
## A270: px por tick con los que la vista va a la Y fija de la arena.
const BOSS_CAM_VIEW_SPEED := 2
## #1770: con J == 1, M avanza 2 px por tick hacia la X de la cápsula.
const BOSS_CAM_CAPSULE_STEP := 2
## #1959: con B == 100 y la cámara entre los dos disparadores, F = 1.
const BOSS_CAM_F_START := 1
## #5: suena una vez al aparecer las plataformas de la arena.
const BOSS_PLATFORMS_SOUND := "2c"

# Plataformas del jefe (G226).
## #2221 / #2222: B baja o sube 0,2 por tick entre 0 y 3 (en quintos, para no acumular error).
const BOSS_PLATFORM_STEPS_PER_PX := 5
const BOSS_PLATFORM_MAX_STEPS := 15
## Imagen 3368: 61 x 50, hotspot (30, 32).
const BOSS_PLATFORM_HALF_WIDTH := 30
const BOSS_PLATFORM_HALF_HEIGHT := 25

# Letrero (G215, Active 41).
## #2030: nace 32 px sobre el borde superior de la vista.
const SIGNPOST_SPAWN_ABOVE := 32
## #2031 / #2032: A += 0,06 (flag 1 activo) o 0,1 mientras A < 6.
const SIGNPOST_GRAVITY_SLOW := 0.06
const SIGNPOST_GRAVITY_FAST := 0.1
const SIGNPOST_FALL_LIMIT := 6.0
## #2033: Y += A / 2.
const SIGNPOST_FALL_DIVISOR := 2.0
## #2036-#2041: hasta 6 px por tick hacia arriba si está dentro del terreno.
const SIGNPOST_EMBED_PUSH_MAX := 6
## #2042 / #2043: al golpe A = -3 y velocidad = Int(B del jugador) * 10; puntos Min(100 * D, 1000).
const SIGNPOST_HIT_A := -3.0
const SIGNPOST_HIT_SPEED_FACTOR := 10
const SIGNPOST_POINTS_STEP := 100
const SIGNPOST_POINTS_MAX := 1000
## #2046: la velocidad baja 1 cada 100 ms.
const SIGNPOST_DECEL_STEP := 1
## #2047 / #2048: D (fin de acto) = 1 cuando C > 60.
const SIGNPOST_REST_TICKS := 60
## Imagen 2437: 48 x 49, hotspot (24, 48): caja desde Y - 48 hasta Y.
const SIGNPOST_HALF_WIDTH := 24
const SIGNPOST_HEIGHT := 48
## #2055-#2057: destello en X + (Random(50) - 25), Y - 30 + (Random(30) - 15).
const SIGNPOST_SPARKLE_RANGE_X := 50
const SIGNPOST_SPARKLE_RANGE_Y := 30
const SIGNPOST_SPARKLE_RISE := 30
## #2057: el destello se destruye al acabar su animación. port/assets/final_fall/animations.json,
## Active 42, animación 0: 3 fotogramas a velocidad 15 sin repetir = 3 * 100 / 15 = 20 ticks.
const SIGNPOST_SPARKLE_LIFE := 20
## #2049-#2054: animación del letrero por personaje (GlobalVal B: 0, 1, 2) como
## [en movimiento (flag 0 activo), quieto].
const SIGNPOST_ANIMS := [[0, 1], [0, 7], [5, 6]]

# Cápsula (G216).
## #2064: con el contador del botón en 120 y L == 0, D = 1.
const CAPSULE_BUTTON_TICKS := 120
## Imagen 1817 (botón): 26 x 4, hotspot (0, 0). Sensor inferior grande: ESTIMADO, ancho del
## jugador y 4 px bajo sus pies.
const CAPSULE_BUTTON_WIDTH := 26
const CAPSULE_BUTTON_HEIGHT := 4
const CAPSULE_SENSOR_DEPTH := 4
## A202: cajas sólidas de la cápsula, medidas en las imágenes 1924 / 1931 (66 x 83,
## hotspot (33, 82)), en px respecto al hotspot. Cuerpo: columnas 1..64 desde lo alto de
## la cúpula (fila 17) hasta la base (fila 82). Botón: columnas 17..48 desde la fila 0;
## abierta (1931) empieza en la fila 7.
const CAPSULE_BODY_TOP := -65
const CAPSULE_BODY_HALF_WIDTH := 32
const CAPSULE_BODY_HALF_HEIGHT := 33
const CAPSULE_KNOB_TOP := -82
const CAPSULE_KNOB_HALF_WIDTH := 16
## Llega 1 px dentro del cuerpo (cerrada), para que no quede hueco entre las dos cajas.
const CAPSULE_KNOB_HALF_HEIGHT := 9
const CAPSULE_KNOB_SINK := 7
## SolidObject: d1 = medio ancho + $B (radio de empuje del jugador), como Obj41.
const CAPSULE_SOLID_SIDE_MARGIN := 0x0B
## #2062: animación 12 de la cápsula y puertas en (-17, -38) y (18, -37) respecto a la cápsula.
const CAPSULE_OPEN_ANIM := 12
const CAPSULE_DOOR_A_OFFSET := Vector2i(-17, -38)
const CAPSULE_DOOR_B_OFFSET := Vector2i(18, -37)
## #2062: velocidad 7 y A = -4 (puerta A); #2066: A += 0,2 hasta 10; #2067: Y += A / 2.
const CAPSULE_DOOR_SPEED := 7
const CAPSULE_DOOR_A_START := -4.0
const CAPSULE_DOOR_GRAVITY := 0.2
const CAPSULE_DOOR_A_LIMIT := 10.0
const CAPSULE_DOOR_DIVISOR := 2.0
## #2068: las puertas se destruyen 20 px bajo el borde inferior de la vista.
const CAPSULE_DOOR_DESTROY_MARGIN := 20
## #2069: A = Random(60) + 60 y D = Random(3).
const CAPSULE_ANIMAL_DELAY_BASE := 60
const CAPSULE_ANIMAL_DELAY_RANGE := 60
const CAPSULE_ANIMAL_KINDS := 3
## #2070 / #2071: C = -4 al llegar el contador; luego C += 0,2 por tick; #2074: Y += C / 2.
const CAPSULE_ANIMAL_RELEASE_C := -4.0
const CAPSULE_ANIMAL_GRAVITY := 0.2
const CAPSULE_ANIMAL_DIVISOR := 2.0
## #2072: primer contacto con el suelo: C = -4 - Random(3), velocidad 10 + Random(10).
const CAPSULE_ANIMAL_FIRST_HOP := -4.0
const CAPSULE_ANIMAL_FIRST_HOP_RANGE := 3
const CAPSULE_ANIMAL_RUN_BASE := 10
const CAPSULE_ANIMAL_RUN_RANGE := 10
## #2073: cada contacto siguiente: C = -3 - Random(4).
const CAPSULE_ANIMAL_HOP := -3.0
const CAPSULE_ANIMAL_HOP_RANGE := 4
## #2075 / #2076: se destruyen 10 px fuera de la vista.
const CAPSULE_ANIMAL_OFFSCREEN_MARGIN := 10
## Imagen 1943 (animal): 11 x 18, hotspot (5, 9): la base queda 8 px bajo Y.
const CAPSULE_ANIMAL_FOOT := 8
## #2077-#2082: animación por D con el flag 1 activo (cayendo) o apagado (corriendo).
const CAPSULE_ANIMAL_ANIM_FALL := [0, 2, 6]
const CAPSULE_ANIMAL_ANIM_RUN := [1, 5, 7]

# Cuenta de bonos (G217).
## #2087: Active 36 se desplaza -300; 37-40, +300. #2098-#2101: 20 px por tick (aspect == 1).
const BONUS_PANEL_SLIDE := 300
const BONUS_PANEL_STEP := 20
## G258 #2394-#2397 (F10 #2346-#2349), aspect == 0 (16:9): Active 36 entra a 23
## px por tick y 37-40 a 17; los cinco acaban 45 px a la derecha de su sitio.
const BONUS_PANEL_STEP_WIDE_FIRST := 23
const BONUS_PANEL_STEP_WIDE := 17
## Ventanas de F (exclusivas en ambos extremos) por panel Active 36..40; el 36 y el 37 comparten la
## primera (#2098), cada una de 15 ticks.
const BONUS_PANEL_WINDOWS := [[130, 146], [175, 191], [190, 206], [205, 221]]
## #2102 / #2103 / #2104: F == 230 / 245 / 260 muestran TimeBonus, RingBonus y TotalBonus.
const BONUS_SHOW_TIME_F := 230
const BONUS_SHOW_RING_F := 245
const BONUS_SHOW_TOTAL_F := 260
## #2105-#2108: con F > 300 pasan 100 por tick.
const BONUS_TALLY_START_F := 300
const BONUS_TALLY_STEP := 100
## #2089: RingBonus = anillos * 100.
const BONUS_RING_VALUE := 100
## #2093-#2097: TimeBonus por el reloj del acto en ticks (General Time 2).
const BONUS_TIME_LIMITS := [2400, 3600, 5400, 7200]
const BONUS_TIME_VALUES := [50000, 10000, 5000, 1000]
const BONUS_TIME_DEFAULT := 500
## #2111: Ring Flash 2 con G == 120. #2112: con G == 150, siguiente frame 6.
const BONUS_FLASH_G := 120
const BONUS_END_G := 150
const BONUS_NEXT_FRAME := 6
## El frame 10 (Final Fall 2) termina en otro: su #2030 va al frame 51 (el 9, #2112, al 6).
const BONUS_NEXT_FRAME_BY_FRAME := {9: 6, 10: 51}

# --- Plataformas (A11) --------------------------------------------------------

## Margen horizontal (+$B) y ajuste de altura (+1) de SolidObject (mismo patrón
## que Obj36/Spikes en Sonic 2 para aterrizar y mantener al jugador sin salto
## de 1 px).
const PLATFORM_SOLID_EXTRA_W := 0x0B
const PLATFORM_SOLID_EXTRA_D3 := 1

## PlatformFall (Final Fall 1, Grupo 207 #1897-#1904). Imagen 8239: 75 x 13.
const PLATFORM_FALL_WIDTH_PIXELS := 37
const PLATFORM_FALL_Y_RADIUS := 6
## Desplazamiento de velocidad 16.16 (1/65536 px/tick) a subpíxeles 1/256 (8 bits).
const PLATFORM_FALL_SPEED_TO_SUB_SHIFT := 8
## #1900: AltVal A sube 0,02 px/frame mientras el jugador está encima hasta
## tope 1,5 px/frame. En 16.16 (1/65536 px/tick): 0,02 * 65536 = 1310,72 -> 1311.
const PLATFORM_FALL_ACCEL := 1311
## #1901: AltVal A baja 0,01 px/frame cuando el jugador está en el aire sin
## pisarla. En 16.16: 0,01 * 65536 = 655,36 -> 655 (tope a 0 en 151 ticks, +-1 vs Fusion 150).
const PLATFORM_FALL_DECEL := 655
## #1900: tope de velocidad 1,5 px/frame = 98304 (1,5 * 65536) en 16.16.
const PLATFORM_FALL_MAX_SPEED := 98304
## #1899, #1902, #1903: tope sobre el horizonte del agua (Y('General_Water_Horizon') - 10).
const PLATFORM_FALL_WATER_OFFSET := 10
## Desfase hotspot -> centro en Y para imagen 8239 (75x13, hotspot (-9, -6)):
## center_y = hotspot_y - (-6) + (13 + 1) / 2 = hotspot_y + 13 (#1902/#1903).
const PLATFORM_FALL_HOTSPOT_TO_CENTER_Y := 13

## MovingBlock1 y MovingBlock 2 (Final Fall 1, Grupo 186 #1727-#1735).
## Imágenes 842 y 847: 64 x 64.
const MOVING_BLOCK_WIDTH_PIXELS := 32
const MOVING_BLOCK_Y_RADIUS := 32
## #1728, #1729: B sube de 0 a 60 (59 ticks de pausa; en el tick 60 B == 60 y
## empieza a girar C += 1 mod 360).
const MOVING_BLOCK_PAUSE_TICKS := 60
## #1730: tras 180 grados (D >= 180) reinicia B = 0 y D = 0 para otra pausa.
const MOVING_BLOCK_HALF_CYCLE := 180
## #1731: y = A +/- Cos(C) * 27. En Fusion se evalúa en float y se trunca al
## entero Y al final; para A positiva equivale a A + floor(+/-Cos(C) * 27).
## Tabla entera fija de 360 entradas escalada por 4096 (1 << 12) para aplicar
## (phase_sign * MOVING_BLOCK_COS_27[C]) >> 12 sin punto flotante.
const MOVING_BLOCK_COS_SHIFT := 12
const MOVING_BLOCK_COS_27 := [
	110592, 110575, 110525, 110440, 110323, 110171, 109986, 109768, 109516, 109230,
	108912, 108560, 108175, 107758, 107307, 106824, 106308, 105760, 105179, 104567,
	103922, 103247, 102539, 101800, 101031, 100230, 99399, 98538, 97647, 96726,
	95775, 94796, 93787, 92750, 91685, 90592, 89471, 88323, 87148, 85946,
	84718, 83465, 82186, 80882, 79553, 78200, 76824, 75424, 74000, 72555,
	71087, 69598, 68087, 66556, 65004, 63433, 61842, 60233, 58605, 56959,
	55296, 53616, 51920, 50208, 48480, 46738, 44982, 43212, 41428, 39633,
	37825, 36005, 34175, 32334, 30483, 28623, 26755, 24878, 22993, 21102,
	19204, 17300, 15391, 13478, 11560, 9639, 7715, 5788, 3860, 1930,
	0, -1930, -3860, -5788, -7715, -9639, -11560, -13478, -15391, -17300,
	-19204, -21102, -22993, -24878, -26755, -28623, -30483, -32334, -34175, -36005,
	-37825, -39633, -41428, -43212, -44982, -46738, -48480, -50208, -51920, -53616,
	-55296, -56959, -58605, -60233, -61842, -63433, -65004, -66556, -68087, -69598,
	-71087, -72555, -74000, -75424, -76824, -78200, -79553, -80882, -82186, -83465,
	-84718, -85946, -87148, -88323, -89471, -90592, -91685, -92750, -93787, -94796,
	-95775, -96726, -97647, -98538, -99399, -100230, -101031, -101800, -102539, -103247,
	-103922, -104567, -105179, -105760, -106308, -106824, -107307, -107758, -108175, -108560,
	-108912, -109230, -109516, -109768, -109986, -110171, -110323, -110440, -110525, -110575,
	-110592, -110575, -110525, -110440, -110323, -110171, -109986, -109768, -109516, -109230,
	-108912, -108560, -108175, -107758, -107307, -106824, -106308, -105760, -105179, -104567,
	-103922, -103247, -102539, -101800, -101031, -100230, -99399, -98538, -97647, -96726,
	-95775, -94796, -93787, -92750, -91685, -90592, -89471, -88323, -87148, -85946,
	-84718, -83465, -82186, -80882, -79553, -78200, -76824, -75424, -74000, -72555,
	-71087, -69598, -68087, -66556, -65004, -63433, -61842, -60233, -58605, -56959,
	-55296, -53616, -51920, -50208, -48480, -46738, -44982, -43212, -41428, -39633,
	-37825, -36005, -34175, -32334, -30483, -28623, -26755, -24878, -22993, -21102,
	-19204, -17300, -15391, -13478, -11560, -9639, -7715, -5788, -3860, -1930,
	0, 1930, 3860, 5788, 7715, 9639, 11560, 13478, 15391, 17300,
	19204, 21102, 22993, 24878, 26755, 28623, 30483, 32334, 34175, 36005,
	37825, 39633, 41428, 43212, 44982, 46738, 48480, 50208, 51920, 53616,
	55296, 56959, 58605, 60233, 61842, 63433, 65004, 66556, 68087, 69598,
	71087, 72555, 74000, 75424, 76824, 78200, 79553, 80882, 82186, 83465,
	84718, 85946, 87148, 88323, 89471, 90592, 91685, 92750, 93787, 94796,
	95775, 96726, 97647, 98538, 99399, 100230, 101031, 101800, 102539, 103247,
	103922, 104567, 105179, 105760, 106308, 106824, 107307, 107758, 108175, 108560,
	108912, 109230, 109516, 109768, 109986, 110171, 110323, 110440, 110525, 110575,
]

## Active 74 / CrumblingBlock (Final Fall 1, Grupo 221 #2152-#2157).
## Imagen 911: 61 x 65.
const CRUMBLING_BLOCK_WIDTH_PIXELS := 30
const CRUMBLING_BLOCK_Y_RADIUS := 32
## #2154, #2155: AltVal A sube 1 por tick al pisarlo; con A > 60 pierde solidez
## (Flag 0 ON) y cae (A - 60) / 4 px por tick.
const CRUMBLING_BLOCK_DELAY := 60
const CRUMBLING_BLOCK_FALL_DIV := 4
## #2156: se destruye si Y > borde inferior visible + 150.
const CRUMBLING_BLOCK_DESTROY_MARGIN := 150

# --- A15 hazards (Final Fall, G4 / G222) --------------------------------------

## Arietes con pinchos: Active 67 (spiked_ram_right) y Active 69
## (spiked_ram_left). Frame 9 G4 (#69-#72) y frame 10 G224 (#2198-#2201).
## Imágenes 1646 / 1444: 115 x 33; calificador [14] -> sólido por todos lados.
const SPIKED_RAM_WIDTH_PIXELS := 57
const SPIKED_RAM_Y_RADIUS := 16
const SPIKED_RAM_SOLID_EXTRA_W := 0x0B
const SPIKED_RAM_SOLID_EXTRA_D3 := 1
## #69 / #2198: AltVal C = 40 (amplitud en píxeles desde A = X inicial).
const SPIKED_RAM_AMPLITUDE := 40
## #70 / #2199: AltVal B = (B + 0.7) mod 360. Representado en décimas de grado
## enteras: +7 mod 3600 (sin acumulación de error en punto flotante).
const SPIKED_RAM_ANGLE_STEP_TENTHS := 7
const SPIKED_RAM_ANGLE_MOD_TENTHS := 3600
const SPIKED_RAM_QUARTER_TENTHS := 900
const SPIKED_RAM_HALF_TENTHS := 1800
const SPIKED_RAM_THREE_QUARTER_TENTHS := 2700
const SPIKED_RAM_TENTHS_PER_DEG := 10
## Escala entera (4096 = 1 << 12) de la tabla de cuarto de onda cos(deg) * 40
## para interpolación lineal entera por décima de grado sin sin/cos en float.
const SPIKED_RAM_COS_SCALE := 4096
const SPIKED_RAM_COS_SHIFT := 12
const SPIKED_RAM_COS_40_Q := [
	163840, 163815, 163740, 163615, 163441, 163217, 162942, 162619, 162246, 161823,
	161351, 160830, 160260, 159641, 158973, 158257, 157493, 156681, 155821, 154914,
	153959, 152958, 151910, 150816, 149675, 148489, 147258, 145983, 144662, 143298,
	141890, 140438, 138944, 137408, 135830, 134210, 132549, 130848, 129108, 127328,
	125509, 123652, 121757, 119825, 117857, 115852, 113813, 111739, 109630, 107489,
	105314, 103108, 100870, 98601, 96303, 93975, 91618, 89234, 86822, 84384,
	81920, 79431, 76918, 74382, 71823, 69242, 66640, 64017, 61376, 58715,
	56037, 53341, 50629, 47902, 45160, 42405, 39636, 36856, 34064, 31262,
	28451, 25630, 22802, 19967, 17126, 14280, 11429, 8575, 5718, 2859,
	0,
]

## Identificadores de personaje de Player_MovementValues AltVal 0:A
## (G222 #2160-#2163: A == 2 es Knuckles).
const CHARACTER_SONIC := 0
const CHARACTER_TAILS := 1
const CHARACTER_KNUCKLES := 2

## Knux Rocks (Final Fall 1 G222 #2160-#2166; Final Fall 2 G218 #2087-#2093).
## Imagen 2581: 99 x 128, hotspot (-6, -10). Solidez por Qualifier:14 con
## Flag 0 OFF (Qualifier:33 corresponde a superficies escalables por Knuckles).
const KNUX_ROCK_WIDTH_PIXELS := 49
const KNUX_ROCK_Y_RADIUS := 64
const KNUX_ROCK_SOLID_EXTRA_W := 0x0B
const KNUX_ROCK_SOLID_EXTRA_D3 := 1
## Desfase hotspot -> centro para imagen 2581 (99x128, hotspot (-6, -10)):
## center = hotspot - (-6, -10) + ((99+1)/2, (128+1)/2) = hotspot + (56, 74).
const KNUX_ROCK_HOTSPOT_TO_CENTER_X := 56
const KNUX_ROCK_HOTSPOT_TO_CENTER_Y := 74
## Margen de los sensores grandes (Player_SensorLeftBig / RightBig / BottomBig)
## para detectar contacto de Knuckles contra Knux Rocks (#2161-#2163).
const KNUX_ROCK_SENSOR_MARGIN := 2
## #2163 / #2090: rebote hacia arriba al pisar Knux Rocks con Knuckles
## (Player_MovementValues AltVal(6:G) = -5 px/frame -> -$500 subpíxeles/tick).
const KNUX_ROCK_BOUNCE_Y := -0x500
## #2161-#2163 / #2088-#2090: muestra de audio de Fusion al romperse la roca.
const KNUX_ROCK_BREAK_SOUND := "39lo"
## #2161-#2163 / #2088-#2090: posiciones relativas (rx, ry) de los 10 trozos
## Knux Rocks 2 respecto al hotspot de Knux Rocks.
const KNUX_ROCK_CHUNK_OFFSETS := [
	[53, 116], [76, 83], [29, 88], [73, 38], [36, 17],
	[86, 122], [18, 120], [19, 45], [25, 79], [93, 50],
]
## Trozos Knux Rocks 2 (#2164-#2166 / #2091-#2093):
## - #2164: direction(65537) = bit 0 (derecha) o bit 16 (izquierda), 2 opciones.
## - #2164: speed = Random(20); unidad speed 1 de Fusion = $20 subpx/tick (ESTIMADO, igual que A9).
## - #2164: AltVal A = -(Random(20) + 10); AltVal B = 1 + Random(2); AltVal C = Random(360).
## - #2165: A += 1, Y += A / 4 (división entera truncada), C = (C + B) mod 360.
## - #2166: destruir si Y > Storyboard.expr_5 + 50 (borde inferior cámara + 50).
const KNUX_ROCK_CHUNK_DIR_COUNT := 2
const KNUX_ROCK_CHUNK_SPEED_RAND := 20
const KNUX_ROCK_CHUNK_SPEED_UNIT := 0x20 # ESTIMADO: speed n de Fusion como n/8 px/frame
const KNUX_ROCK_CHUNK_Y_VEL_RAND := 20
const KNUX_ROCK_CHUNK_Y_VEL_BASE := 10
const KNUX_ROCK_CHUNK_Y_ACCEL := 1
const KNUX_ROCK_CHUNK_Y_DIV := 4
const KNUX_ROCK_CHUNK_SPIN_BASE := 1
const KNUX_ROCK_CHUNK_SPIN_RAND := 2
const KNUX_ROCK_CHUNK_ANGLE_RAND := 360
const KNUX_ROCK_CHUNK_ANGLE_MOD := 360
const KNUX_ROCK_CHUNK_DESTROY_MARGIN := 50

# --- Habilidades propias de Sonic del fangame (A17) ----------------------------
# Fuente: docs/eventos/final-fall-a17.txt (frame 9; el frame 10 es igual salvo
# los números de grupo y de evento). 1 px/frame de Fusion = 256 subpíxeles.

## Peel-out, G3 #39/#40: se sale si el contador CS.G (que suma 1 por tick de
## carga, antes de comparar) es > 80; si no, se cancela. Con G == 80 exacto el
## original no hace nada (hueco): aquí 80 cancela (docs/DECISIONES.md).
const PEELOUT_CHARGE_TICKS := 80
## G3 #39: B = Q * 12 px/frame al soltar arriba.
const PEELOUT_SPEED := 0x0C00
## G3 #37 (suena al empezar), #45 (dash + Peel Out Boom al pasar de 80).
const PEELOUT_CHARGE_SOUND := "peelout_charge"
const PEELOUT_DASH_SOUND := "dash"
const PEELOUT_BOOM_EFFECT := "Peel Out Boom"
## G3 #47/#48: polvo "Effects_Dust01" en (0, 16) cada tick con CS.G > 40.
const PEELOUT_DUST_EFFECT := "Effects_Dust01"
const PEELOUT_DUST_MIN_TICKS := 40
const PEELOUT_DUST_OFFSET_Y := 16

## Salto de pared, G75 #595/#596: contador "walljump" = 30 al pegarse.
const WALLJUMP_STICK_TICKS := 30
## G85 #710/#711: se salta con el contador en 1..28 (walljump > 0 y < 29).
const WALLJUMP_LEAP_MAX_COUNTER := 28
## G85 #710/#711: B = ±3 (alejándose de la pared) y G = -5 px/frame.
const WALLJUMP_LEAP_XSP := 0x0300
const WALLJUMP_LEAP_YSP := -0x0500
## G85 #712 (code 33 resta -1 a la posición Y): pegado, resbala 1 px por tick.
const WALLJUMP_SLIDE_SPEED := 0x0100
## ESTIMADO: alcance extra del sensor de pared grande (SensorLeftBig/RightBig,
## Z == 1) sobre el sensor normal; mismo margen que KNUX_ROCK_SENSOR_MARGIN.
const WALLJUMP_SENSOR_MARGIN := 2
## Sonidos: G85 #710 (Sound_Jump al saltar); al pegarse, G85 #706 (frame 10:
## G82 #632).
const WALLJUMP_STICK_SOUND := "walljump"
const WALLJUMP_LEAP_SOUND := "Sound_Jump"

## Chaos dash, G86 #717-#722: cuenta mientras |B| >= 5 px/frame (B = gsp en el
## suelo, xsp en el aire), vuelve a 0 por debajo; al pasar de 100, una vez por
## racha, suena "dash", sale "Peel Out Boom" y B *= 1.2.
const CHAOS_DASH_MIN_SPEED := 0x0500
const CHAOS_DASH_TICKS := 100
## B * 1.2 del original = 6 / 5.
const CHAOS_DASH_MULT_NUM := 6
const CHAOS_DASH_MULT_DEN := 5
## PROVISIONAL (adaptación de Zuy, docs/DECISIONES.md): velocidad mínima tras el
## impulso; el x1.2 del original es muy bajo con las físicas nuevas.
const CHAOS_DASH_SPEED := 0x0A00
## G86 #722: destello "starl 4" cada Timer every(30). El delay de Fusion es en
## MILISEGUNDOS (entregas/auditoria-A9b.md): 30 ms = 1.8 ticks -> cada 2 ticks a
## 60 Hz. El (-21, -33) de #722 es solo el punto de creación: #723 lo mueve en el
## mismo tick a la posición del jugador + Random(SPREAD) + OFFSET en cada eje
## (de -16 a +15 px). El reparto aleatorio lo hará el sistema de efectos.
const CHAOS_DASH_BURST_EFFECT := "Sunburst"
const CHAOS_DASH_SOUND := "demo_boost"
const CHAOS_DASH_STAR_EFFECT := "starl 4"
const CHAOS_DASH_STAR_INTERVAL_TICKS := 2
const CHAOS_DASH_STAR_SPREAD := 40
const CHAOS_DASH_STAR_OFFSET := -20

# --- A16 disparadores (Final Fall, frames 9 y 10) -----------------------------

## Índices de frame en el .mfa para los disparadores que cambian según el acto.
const FRAME_FINAL_FALL_1 := 9
const FRAME_FINAL_FALL_2 := 10

## Estado inicial del contador `background` de Fusion (A17 parallax).
## Los valores y reglas por acto viven en port/levels/<zona>/ (A65).
const BG_STATE_DEFAULT := 0

## Caja de Player_CharacterSensor en Fusion (imagen 400 en manifest.json:
## 27x34 con hotspot (13, 20), usado en #2390 y #2391 para Active 5 y
## FlagAllowXto1). El borde inferior se extiende a max(14, y_radius + 1)
## para compensar la diferencia de radio vertical entre Sonic Worlds (14 px)
## y Sonic 2 (SONIC_HEIGHT_RADIUS = 19 px) y permitir tocar FlagAllowXto1 al aterrizar.
const FUSION_CHAR_SENSOR_LEFT := 13
const FUSION_CHAR_SENSOR_TOP := 20
const FUSION_CHAR_SENSOR_WIDTH := 27
const FUSION_CHAR_SENSOR_BOTTOM := 14
## Margen inferior sobre y_radius (en píxeles) para compensar Sonic Worlds (14)
## frente a Sonic 2 (19) en Player_CharacterSensor al tocar FlagAllowXto1 (#2391).
const FUSION_CHAR_SENSOR_FLOOR_MARGIN := 1

## "Great! A WALL!" (CharacterBarrier): márgenes sólidos como los de Knux Rocks
## (SolidObject de S2: medio ancho + $B; al caminar, medio alto + 1) y el
## disparador que la quita ("cutscebe 4", frame 9 #2330).
const BARRIER_SOLID_EXTRA_W := 0x0B
const BARRIER_SOLID_EXTRA_D3 := 1
const TRIGGER_BARRIER_OPEN_TYPE := "cutscene_trigger_4"
## knuckles destroy (frame 9 G225 #2206; frame 10 G222 #2173): destruye los
## RedSpring_Up 2 (imagen 334: 32x15, centro -> media caja 16x8) que solapen
## el disparador cuando GlobalVal(1) == 2 (Knuckles).
const TRIGGER_KNUX_SPRING_NAME := "RedSpring_Up 2"
const TRIGGER_KNUX_SPRING_HALF_W := 16
const TRIGGER_KNUX_SPRING_HALF_H := 8
const TRIGGER_KNUX_SPRING_W := 32
const TRIGGER_KNUX_SPRING_H := 15

# --- Parallax (A18b) ----------------------------------------------------------
## Fondo de Final Fall: frames 9 y 10 (valores D, E, F y G en el layout).

## z_index del parallax: por debajo de "Level (Low) Layer" de LevelDecor (-3).
## No sale de un evento: en el frame las piezas son las de más atrás.
const PARALLAX_Z_INDEX := -4
## H = ancho de la vista + 1 (F9 #235, F10 #161).
const PARALLAX_VIEW_MARGIN := 1
## Anchos de imagen que se suman a H / A para el ancho de la caja (F9 #237, F10 #163).
const PARALLAX_EXTRA_TILES := 2

## Acto 1, hp1.3 con background == 1: Z += 1 e Y += 5 por tick (F9 G225 #2209);
## con Z > 47, Y = Z = 0 (F9 G225 #2210).
const PARALLAX_FF1_HP1_3_STEP := 5.0
const PARALLAX_FF1_HP1_3_Z_STEP := 1
const PARALLAX_FF1_HP1_3_Z_LIMIT := 47

## Acto 2, "ff2. 6": mientras Y > -240, Y -= 0.25 por tick, sin condición de
## background (F10 G209 #1899). No vuelve a 0. El grupo 209 lo activa #1878.
const PARALLAX_FF2_FF2__6_STEP := -0.25
const PARALLAX_FF2_FF2__6_LIMIT := -240.0

## Acto 2 con background == 1: paso de Y por tick de cada pieza (F10 G222 #2179).
const PARALLAX_FF2_HP1_3_STEP := 5.0
const PARALLAX_FF2_HP1_2_STEP := -0.25
const PARALLAX_FF2_HP1_1_STEP := -0.5
const PARALLAX_FF2_HP1__2_STEP := -1.3
const PARALLAX_FF2_HP1__7_STEP := -0.25
## hp1.3: con Y >= 480, Y = 0 (F10 G222 #2180).
const PARALLAX_FF2_HP1_3_LIMIT := 480.0
## hp1.2: con Y <= -240, Y = 0 en hp1.2 y en "hp1. 7" (F10 G222 #2181).
const PARALLAX_FF2_HP1_2_LIMIT := -240.0
## hp1.1: con Y <= -240, Y = 0 (F10 G222 #2182).
const PARALLAX_FF2_HP1_1_LIMIT := -240.0
## "hp1. 2": con Y <= -240, Y = 0 (F10 G222 #2183).
const PARALLAX_FF2_HP1__2_LIMIT := -240.0

## Acto 2, "hp1. 4" con background == 2: Z += 1 e Y -= 5 por tick (F10 G222
## #2184); con Z > 47, Y = Z = 0 (F10 G222 #2185).
const PARALLAX_FF2_HP1__4_STEP := -5.0
const PARALLAX_FF2_HP1__4_Z_STEP := 1
const PARALLAX_FF2_HP1__4_Z_LIMIT := 47


# --- Fang (A19a) ---------------------------------------------------------------
# Minijefe del Acto 1 (frame 9): G5, G6, G7, G10 y G189. Velocidades en
# subpíxeles por tick; posiciones y tamaños en píxeles.
## #75 / #76: tipos de disparador del layout (LevelTriggers).
const FANG_TRIGGER_START := "fang_boss_start"
const FANG_TRIGGER_STOP := "fang_boss_stop"
## A37 (#75 / #76): margen vertical por encima de fangstart / fangboss que
## sigue contando como cruzar la arena (impide saltarse la pelea saltando a la
## altura de la arena, sin alcanzar rutas superiores como el sacacorchos id 170).
## En el Acto 1 el techo de la arena es sólido en y = 2256..2448: 128 px quedan
## dentro de ese techo (2444 - 128 = 2316).
const FANG_TRIGGER_HEADROOM := 128
## #115 / #116: 'Fang limit [Left]' y '[Right]'.
const FANG_TRIGGER_LIMIT_LEFT := "fang_limit_left"
const FANG_TRIGGER_LIMIT_RIGHT := "fang_limit_right"
## #78 / #79: aceleración de la caminata de entrada (0,1 normal; 0,2 Super).
const FANG_WALK_ACCEL := 26
const FANG_WALK_ACCEL_SUPER := 51
## #78 / #79: acelera mientras B < 2.
const FANG_WALK_MIN_SPEED := 0x200
## #80: frena 0,2 mientras B > 3.
const FANG_WALK_MAX_SPEED := 0x300
const FANG_WALK_BRAKE := 51
## #81: frenado tras tocar fangboss (0,2 por tick).
const FANG_STOP_BRAKE := 51
## #82: con B <= 0,2 devuelve el control y empieza la pelea.
const FANG_STOP_SPEED := 51
## #77 / #93: fangstart B, píxeles que sube la vista (#1769), de 1 en 1.
const FANG_CAMERA_RISE_MAX := 50
## #84-#91: paneo de vuelta (dos eventos de 1 px por tick en cada eje).
const FANG_CAMERA_PAN_SPEED := 2
## #92: el paneo acaba con la cámara a menos de 2 px del jugador.
const FANG_CAMERA_PAN_THRESHOLD := 2
## #75: volumen del canal 32 (música del nivel) al entrar. HIPÓTESIS.
const FANG_LEVEL_MUSIC_VOLUME := 100
## #94 / #97: fundido de 1 por tick.
const FANG_MUSIC_FADE_STEP := 1
## #94: se funde mientras Active 8 E < 120; #97: vuelve con E > 120.
const FANG_MUSIC_RETURN_E := 120
## #95 / #96: volumen del canal 20 (música de Fang).
const FANG_MUSIC_BOSS_VOLUME := 90
## #98: con el volumen sobre 64, la música del nivel queda en 64 y Preview 4 en 100.
const FANG_MUSIC_LEVEL_CAP := 64
const FANG_MUSIC_SUPER_VOLUME := 100
const FANG_MUSIC_BOSS := "Fang Boss 1"
const FANG_MUSIC_LEVEL := "Final Fall Act 1"
const FANG_MUSIC_SUPER := "Preview 4"
## Golpes iniciales (Active 8 C; params.alterable_values["2"] del layout).
const FANG_HITS := 8
## #107: con Active 8 A > 80 empieza la patrulla.
const FANG_START_DELAY := 80
## #109 / #111 / #113: px por tick con el jugador en el suelo (L == 1).
const FANG_SPEED_PLAYER_GROUNDED := 2
## #110 / #112 / #114: px por tick con el jugador en el aire (L == 0).
const FANG_SPEED_PLAYER_AIRBORNE := 5
## #109-#114: tramos de B (extremos excluidos): [desde, hasta, sentido].
const FANG_PATROL_SEGMENTS := [[0, 180, -1], [200, 460, 1], [480, 740, -1]]
## #115 / #116: B que ponen Fang limit [Left] y [Right].
const FANG_PATROL_AT_LEFT_LIMIT := 740
const FANG_PATROL_AT_RIGHT_LIMIT := 480
## #117: con B > 760 vuelve a 200.
const FANG_PATROL_END := 760
const FANG_PATROL_RESTART := 200
## Caja del cuerpo (imagen 835: 115x72, hotspot (44, 31); la 5364, mirando a la
## izquierda, tiene hotspot (70, 31)). ESTIMADO: Fusion usa la máscara.
const FANG_BODY_W := 115
const FANG_BODY_H := 72
const FANG_BODY_HOT_X_RIGHT := 44
const FANG_BODY_HOT_X_LEFT := 70
const FANG_BODY_HOT_Y := 31
## #123 / #124: Active 9 a (-57, 20) o (57, 20) del hotspot de Fang.
const FANG_HITBOX_DX := 57
const FANG_HITBOX_DY := 20
## Imagen 5386 de Active 9: 46x32, hotspot (23, 15).
const FANG_HITBOX_W := 46
const FANG_HITBOX_H := 32
const FANG_HITBOX_HOT_X := 23
const FANG_HITBOX_HOT_Y := 15
## #121 / #125: con C <= 1 cambian las animaciones y dispara.
const FANG_LOW_HITS := 1
## #121 / #122 / #135 / #136: animaciones de Active 8.
const FANG_ANIM_NORMAL := 0
const FANG_ANIM_LOW := 1
const FANG_ANIM_HURT := 2
const FANG_ANIM_HURT_LOW := 3
## #125 / #126: la bala sale a (-38, 19) o (38, 19).
const FANG_BULLET_DX := 38
const FANG_BULLET_DY := 19
## Movimiento propio de Active object 3 (no está en los eventos). ESTIMADO.
const FANG_BULLET_SPEED := 0x600
## Imagen 5380 de la bala: 32x23, hotspot (0, 11).
const FANG_BULLET_W := 32
const FANG_BULLET_H := 23
const FANG_BULLET_HOT_Y := 11
## #148 / #149: se borra al pasar el borde derecho de la vista + 60.
const FANG_OFFSCREEN_MARGIN := 60
const FANG_SOUND_SHOT := "Sound_Release"
## #101-#103: frase cuando el jugador salta.
const FANG_SOUND_TAUNT := "A cheap trick"
## #131-#134: Active 8 D tras un golpe.
const FANG_HIT_INVULN := 40
## #128: la hitbox Active 9 solo daña con C > 1.
const FANG_HITBOX_MIN_HITS := 2
## #131: rebote con invencibilidad, G = Min(-6, -G).
const FANG_BOUNCE_INVINCIBLE := -0x600
## #132-#134: rebote atacando, G = Min(-5, -G).
const FANG_BOUNCE := -0x500
## #132 / #133: velocidad horizontal mínima de rebote, Max(3, -B) o Min(-3, -B).
const FANG_BOUNCE_SIDE_X := 0x300
const FANG_SOUND_HIT := "2c"
## Player_SensorBottomBig (a los pies) y LeftBig / RightBig (a ±12, -2; G35
## #318). Los tamaños son ESTIMADOS (los sensores no están en el layout).
const FANG_SENSOR_BOTTOM_HALF_W := 8
const FANG_SENSOR_BOTTOM_MARGIN := 2
const FANG_SENSOR_SIDE_DX := 12
const FANG_SENSOR_SIDE_DY := -2
const FANG_SENSOR_SIDE_HALF_W := 2
const FANG_SENSOR_SIDE_HALF_H := 8
## #138 / #140 y #139: "Every" de 110 ms y 200 ms. A 60 Hz se acumulan 1000
## unidades por tick y se dispara al llegar a ms * 60 (6,6 y 12 ticks).
const FANG_TIMER_SHORT_MS := 110
const FANG_TIMER_LONG_MS := 200
const FANG_TIMER_PER_TICK := 1000
const FANG_TICKS_PER_SECOND := 60
## #138-#140: explosiones mientras 0 < E < 80.
const FANG_DEFEAT_EXPLOSIONS_END := 80
## #141: destello 'Boss Destroy' y fin de 'Fang Boss 1'.
const FANG_DEFEAT_FLASH_E := 80
## #143 / #167: Fang se oculta, huye y suelta restos.
const FANG_DEFEAT_ESCAPE_E := 120
## #144: crabexplode1 en X + Random(86) - 43, Y + 15 + Random(48) - 24.
const FANG_EXPLOSION_RAND_X := 86
const FANG_EXPLOSION_RAND_Y := 48
const FANG_EXPLOSION_DY := 15
const FANG_SOUND_BOOM := "39lo"
## #143: Active object 14 sale a (4, -7) de Fang.
const FANG_ESCAPE_DX := 4
const FANG_ESCAPE_DY := -7
## #146 / #147: acelera 0,2 px/tick hasta 3. Se cuenta en quintos de píxel.
const FANG_FIFTHS := 5
const FANG_ESCAPE_MAX_SPEED_5 := 15
const FANG_ESCAPE_ACCEL_5 := 1
## #167: restos [objeto, dx, dy] respecto a Fang.
const FANG_DEBRIS := [[76, 19, 11], [80, -14, 5], [77, -21, 24], [77, 41, 22], [77, 18, 25], [77, -11, 23]]
## #170-#173: orden en que se sortea el ángulo (Active 77 no gira) y #179-#184.
const FANG_DEBRIS_SPIN_ORDER := [80, 78, 79, 76]
const FANG_DEBRIS_ANGLE_MOD := 360
const FANG_DEBRIS_SPIN := 3
## #174: dirección al azar entre dos, velocidad 2 + Random(7) y B = -3 - Random(8).
const FANG_DEBRIS_DIR_COUNT := 2
const FANG_DEBRIS_SPEED_BASE := 2
const FANG_DEBRIS_SPEED_RAND := 7
const FANG_DEBRIS_SPEED_UNIT := 0x20 # ESTIMADO: speed n de Fusion como n/8 px/tick
const FANG_DEBRIS_VY_BASE := 3
const FANG_DEBRIS_VY_RAND := 8
## #177: gravedad 0,2 (1 quinto por tick).
const FANG_DEBRIS_GRAVITY_5 := 1
## #178: se borra bajo la vista + 50.
const FANG_DEBRIS_BOTTOM_MARGIN := 50
## #185: Active 76 con B > 2 que toca fangboss 2. Imagen 5389: 65x32, hs (32, 16).
const FANG_TRIGGER_FLOOR := "fang_boss_floor"
const FANG_DEBRIS_IMPACT_VY_5 := 10
## #185: 'Active 76', el resto grande que se parte al chocar.
const FANG_DEBRIS_BIG_OBJECT := 76
const FANG_DEBRIS_BIG_W := 65
const FANG_DEBRIS_BIG_H := 32
const FANG_DEBRIS_BIG_HOT_X := 32
const FANG_DEBRIS_BIG_HOT_Y := 16
## #185: Active 78 a (10, -1) y 79 a (-8, 0) del resto que explota.
const FANG_DEBRIS_SPLIT := [[78, 10, -1], [79, -8, 0]]
## #185 / #2322: Player_Others M, ticks de temblor de pantalla; N y O =
## Random(6) - 3.
const FANG_SHAKE_TICKS := 15
const FANG_SHAKE_RAND := 6
const FANG_SHAKE_OFFSET := 3

# --- Anillo gigante (A19b) ------------------------------------------------------
## Active 28 de Final Fall: frame 9 G9 #163 y G211 #1932-#1943; frame 10 G6 #97
## y G206 #1847-#1858.

## GlobalVal(7:H): con 7 esmeraldas el anillo da anillos (#1937) en lugar de
## abrir la Special Stage (#1938).
const EMERALD_COUNT := 7
## #1932-#1935, #1939-#1941: |X del anillo - X de referencia| < 200.
const GIANT_RING_ID_RANGE := 200
## #163 / #97: destellos solo con |X del anillo - X del jugador| < 230.
const GIANT_RING_SPARKLE_RANGE := 230
## #163: cada 40 ms (2,4 ticks -> 2).
const GIANT_RING_SPARKLE_TICKS := 2
## #163: posición = anillo - 25 + Random(50) en cada eje.
const GIANT_RING_SPARKLE_OFFSET := 25
const GIANT_RING_SPARKLE_SPREAD := 50
## #161: el destello baja 1 px por tick.
const GIANT_RING_SPARKLE_FALL := 1
## #162: se destruye al acabar la animación 0 (7 imágenes a velocidad 20).
const GIANT_RING_SPARKLE_LIFE := 35
## F10 #97: menos de 20 sparklegold vivos (el port lo aplica en los dos actos).
const GIANT_RING_SPARKLE_MAX := 20
## #1932: Timer > 500 ms y < 1000 ms (30 < tick_count < 60).
const GIANT_RING_REMOVE_AFTER_TICKS := 30
const GIANT_RING_REMOVE_BEFORE_TICKS := 60
## #1937 / #1938: Timer > 1000 ms (tick_count > 60).
const GIANT_RING_TOUCH_AFTER_TICKS := 60
## #1937: GUI_Rings + 50.
const GIANT_RING_BONUS_RINGS := 50
## Imagen 2525 de Active 28 (para anillos creados sin manifiesto).
const GIANT_RING_W := 52
const GIANT_RING_H := 62
const GIANT_RING_HOT_X := 26
const GIANT_RING_HOT_Y := 31
const GIANT_RING_SOUND := "WarpRing"
const GIANT_RING_SPARKLE_EFFECT := "sparklegold"
## Invulnerabilidad del jugador oculto mientras espera la Special Stage (no se
## descuenta porque el nivel no lo avanza).
const GIANT_RING_CAPTURE_INVULNERABLE := 600
## Corrección del port (regla 11b; docs/DECISIONES.md, A19b, Zuy 2026-12-07):
## frame_index -> {id del layout: posición del hotspot}. En el frame 10 el
## Active 28 id 4 está en (7430, -111), sobre el borde superior del mapa; se
## carga en (7430, 225). El layout sigue reflejando el .mfa.
const GIANT_RING_POSITION_FIXES := {10: {4: Vector2i(7430, 225)}}


# --- Túneles de rodar (A191) ------------------------------------------------------
# F10 G214 #2042-#2046 (roll_tunnel.gd).
## #2044: con B < 7 px/frame, B += 0.5 por tick, siempre hacia la derecha.
const ROLL_TUNNEL_SPEED := 0x0700
const ROLL_TUNNEL_ACCEL := 0x0080
## Alto en px del sensor de abajo, desde los pies. ESTIMADO.
const ROLL_TUNNEL_SENSOR_DEPTH := 16

# --- Rotate Block (A30) -----------------------------------------------------------
# F9 G208 #1907-#1910, G167 #1398, G163 #1337 y G96 #801-#808 (F10 #1822-#1825).
## Objeto del layout alrededor del que gira la rueda (#1910).
const ROTATE_ANCHOR_NAME := "Rotate Hang Position"
## #1908: cuatro brazos, B = índice * 90 grados.
const ROTATE_ARMS := 4
const ROTATE_ARM_SPREAD_DEG := 90
## #1909: B += 1 en cada tick (sentido horario en pantalla), módulo 360.
const ROTATE_STEP_DEG := 1
const ROTATE_ANGLE_MOD := 360
## #1909: radio de la barra 'Active 4' (Qualifier:46), la única que se agarra.
const ROTATE_HANG_RADIUS := 62
## Barra 'Active 4' (imagen 146): 30x9 con hotspot (15, 4).
const ROTATE_BAR_SIZE := Vector2i(30, 9)
const ROTATE_BAR_HOT := Vector2i(15, 4)
## Player_SensorTopBig (imagen 17): 11x11 con hotspot (5, 5), en (X, Y - 13)
## (B = -13). ESTIMADO: Fusion compara máscaras; aquí, rectángulos.
const ROTATE_SENSOR_SIZE := Vector2i(11, 11)
const ROTATE_SENSOR_HOT := Vector2i(5, 5)
const ROTATE_SENSOR_OFFSET_Y := -13
## #1337 / #1398: Y del jugador = Y de la barra + 28.
const ROTATE_HANG_OFFSET_Y := 28
## #805: al saltar, G = -6 px/tick.
const ROTATE_JUMP_YSP := -0x0600
## #805 (Player_Others H = 1, bajo el agua): -3,6 px/tick.
const ROTATE_JUMP_YSP_UNDERWATER := -922
## #807 / #808: B = ±2 px/tick según la dirección pulsada (#804: sin ella, 0).
const ROTATE_JUMP_XSP := 0x0200
## #1398: Sample('25').
const ROTATE_GRAB_SOUND := "25"

# --- Barra para colgarse (A480) ---------------------------------------------------
# F11 #1359, #1369, #1430 y G97 #857-#864. Sensor, alto de colgado, velocidades y
# sonido son los ROTATE_* de arriba.
## trigger_type del layout que es una barra.
const HANG_BAR_TRIGGER_TYPE := "hanging_idle"
## Sensor de la barra, 50x5 con hotspot (0, 0).
const HANG_BAR_SIZE := Vector2i(50, 5)
## El dibujo sobresale de la zona del original por los dos lados.
const HANG_BAR_REACH := 8

# --- Agarre que sube y baja (A555) -------------------------------------------------
# F13 #2074-#2087; se cuelga como en una barra (#1376, #1315, #810).
## params.behavior del marcador -> (amplitud con signo en px, tick de arranque).
## Y = marcador + amplitud * cos(B); B sube 1 grado por tick desde que se crea
## (al segundo 1,0 / 1,1 / 1,2 / 1,3).
const MOVING_GRIPS := {
	"hang_down_start_50_cos": Vector2i(55, 60),
	"hang_down_start_50_sin": Vector2i(-55, 66),
	"hang_down_start_100_cos": Vector2i(110, 72),
	"hang_down_start_100_sin": Vector2i(-110, 78),
}
const MOVING_GRIP_PERIOD := 360
## Imagen del agarre y su hotspot.
const MOVING_GRIP_SIZE := Vector2i(30, 9)
const MOVING_GRIP_HOT := Vector2i(15, 4)

# --- Sacacorchos (A35) -------------------------------------------------------------
# Máscaras sólidas (qualifier 14) que F9 G218 / F10 G214 encienden y apagan.
# Ver docs/DECISIONES.md, A35.
## params.behavior del layout que es una rampa recorrible.
const RAMP_BEHAVIORS := ["corkscrew_collision", "speed_ramp", "speed_ramp_long", "speed_ramp_mirror"]
## F9 #2121 / F10 #2039: 'Active 54' apagado con Int(B) < 4 (en el original con
## signo); decisión de Zuy (A45): en el port aplica en ambos sentidos (|gsp| >= 4).
const CORKSCREW_MIN_SPEED := 0x0400
## F10 #2053 / #2054: 'Active 14' apagado con Int(B) < 9, encendido con >= 9.
const RAMP_LONG_MIN_SPEED := 0x0900
## F9 #2127 / F10 #2051: 'Active 23' y 'Active 71' encendidos con ángulo >= 45°.
## ESTIMADO: solo la pared que la rampa continúa, de 45° a 135° sobre la
## horizontal. Ángulos MD: pared derecha $C0 (23), pared izquierda $40 (71).
const RAMP_RIGHT_WALL_ANGLE := 0xC0
const RAMP_LEFT_WALL_ANGLE := 0x40
const RAMP_WALL_ANGLE_SPREAD := 0x20
## ESTIMADO: Fusion compara máscaras. Distancia máxima, en px, entre el centro
## del jugador y donde lo pondría la superficie para entrar en una rampa.
const RAMP_ENTRY_TOLERANCE := 16
## ESTIMADO: solo se entra en 'Active 23' o 'Active 71' dentro de esta fracción
## de puntos desde el extremo pegado al terreno (1 / 2 de la altura), para no
## engancharse por la punta aérea.
const RAMP_SIDE_ENTRY_DIVISOR := 2
## ESTIMADO: distancia máxima, en px, entre el final de una pieza y el principio
## de la siguiente para encadenarlas (en el layout quedan a 1 o 2 px).
const RAMP_LINK_TOLERANCE := 16
## ESTIMADO: el ángulo de cada punto sale de los puntos a esta distancia (en
## puntos, uno por columna o fila) por cada lado.
const RAMP_TANGENT_WINDOW := 8
## Columnas de 'Active 14' (imagen 4434) que son superficie: de su vértice
## izquierdo (8, 147), que toca el final de 'Active 23', a donde empieza
## 'Active 71' (919, 160). Medido en la imagen.
const RAMP_LONG_FIRST_COLUMN := 8
const RAMP_LONG_LAST_COLUMN := 919


# --- Eggman Acto 1 (A39) -----------------------------------------------------------
# Minijefe del final del Acto 1 (frame 9): G213, G214 y G8. Posiciones y tamaños
# en píxeles. Los pasos decimales de Fusion se cuentan en enteros: grados y
# velocidad de giro en décimas, velocidad horizontal en veinteavos (0,05), chispas
# en décimas. Ver docs/DECISIONES.md, A39.
## params.enemy_type del layout que es el cuerpo ('Active 64').
const EGGMAN_ENEMY_TYPE := "eggman_act1"
## #1965: Active 64 O, golpes.
const EGGMAN_HITS := 6
## #1826 / #1960: volumen del canal 32 al arrancar 'Final Fall Act 1' (80);
## baja 1 por tick y #1961 / #1962 esperan a que sea 0.
const EGGMAN_LEVEL_MUSIC_VOLUME := 80
const EGGMAN_MUSIC_FADE_STEP := 1
## #1961 / #1962: canal 32 a 70 y Sample('boss').
const EGGMAN_MUSIC_BOSS := "boss"
const EGGMAN_MUSIC_BOSS_VOLUME := 70
const EGGMAN_MUSIC_LEVEL := "Final Fall Act 1"
## #1970 / #1976: baja 1 px por tick hasta D == 140.
const EGGMAN_DESCENT := 140
## #1977: con H > 60 (bandera 0) empieza la pelea.
const EGGMAN_FIGHT_DELAY := 60
## #1971: Y = A + Sin(C) * 3 - Cos(K) * 40, con K siempre 0.
const EGGMAN_BOB := 3
const EGGMAN_BASE_DY := -40
## #1972: C += 2 grados (módulo 360).
const EGGMAN_BOB_STEP := 2
const EGGMAN_BOB_CIRCLE := 360
## #1971: cañones a Sin(E) * G (G = 38, #1965) y a Y + 10.
const EGGMAN_CANNON_RADIUS := 38
const EGGMAN_CANNON_DY := 10
const EGGMAN_SPIN_TENTHS := 10
const EGGMAN_CIRCLE_TENTHS := 3600
## #1965 / #1973-#1975: velocidad de giro F, en décimas de grado por tick.
const EGGMAN_SPIN_START := 30
const EGGMAN_SPIN_CRUISE := 40
const EGGMAN_SPIN_STEP := 2
const EGGMAN_SPIN_AIR_MAX := 100
const EGGMAN_SPIN_AIR_STEP := 5
## #1980 / #1981: velocidad I en veinteavos de px: paso 0,05 y tope 2.
const EGGMAN_X_UNIT := 20
const EGGMAN_X_ACCEL := 1
const EGGMAN_X_MAX := 40
## #1983: con L > 300 y E en [80, 90) grados empieza el ataque.
const EGGMAN_ATTACK_WAIT := 300
const EGGMAN_ATTACK_ANGLE_FROM := 800
const EGGMAN_ATTACK_ANGLE_TO := 900
## #1984: al atacar, con |I| < 0,3 queda en 0.
const EGGMAN_X_STOP := 6
## #1991-#1996: un disparo cada 40 ticks (6, alternando R y L).
const EGGMAN_SHOT_EVERY := 40
const EGGMAN_SHOTS := 6
## #1997: fin del ataque con M >= 300.
const EGGMAN_ATTACK_TICKS := 300
## #1991: retroceso del cañón y punto donde nace 'Fire Ball' (0, 15 del cañón).
const EGGMAN_RECOIL := -10
const EGGMAN_BALL_DY := 15
const EGGMAN_SOUND_SHOT := "Shoot1"
## #1971: la bola cae 5 px por tick.
const EGGMAN_BALL_SPEED := 5
## 'Fire Ball' (imagen 1985): 17x45, hotspot (8, 42). ESTIMADO: Fusion usa la máscara.
const EGGMAN_BALL_SIZE := Vector2i(17, 45)
const EGGMAN_BALL_HOT := Vector2i(8, 42)
## Fila inferior de la imagen respecto al hotspot (#2014: toca el suelo).
const EGGMAN_BALL_FOOT := 2
## #2014: 4 chispas, A = -(Random(6) + 4) y B = Random(6) - 3.
const EGGMAN_SPARKS := 4
const EGGMAN_SPARK_VY_BASE := 4
const EGGMAN_SPARK_RAND := 6
const EGGMAN_SPARK_VX_OFFSET := 3
## #2015: gravedad 0,3 (A en décimas) y avance a la mitad de la velocidad.
const EGGMAN_SPARK_TENTHS := 10
const EGGMAN_SPARK_GRAVITY := 3
const EGGMAN_SPARK_SPEED_DIV := 2
## 'Active 65' (imagen 1973): 9x10, hotspot (4, 5). Fila inferior (#2016).
const EGGMAN_SPARK_FOOT := 4
## #156-#158: 2 llamas por tick en una chispa, ± Random(6) - 3.
const EGGMAN_FLAMES_PER_TICK := 2
const EGGMAN_FLAME_RAND := 6
const EGGMAN_FLAME_OFFSET := 3
## 'Active 82' (imagen 5581): 14x14, hotspot (6, 6). ESTIMADO como arriba.
const EGGMAN_FLAME_SIZE := Vector2i(14, 14)
const EGGMAN_FLAME_HOT := Vector2i(6, 6)
## #155 / #157: se destruyen en el cuadro 8 (velocidad 50: 16 ticks).
const EGGMAN_PARTICLE_LIFE := 16
## #153 / #154: estela 'Active 81' a X ± Random(16) - 8.
const EGGMAN_TRAIL_RAND := 16
const EGGMAN_TRAIL_OFFSET := 8
## 'Boss Cannon' (imágenes 1940 / 1941): 16x29, hotspot (6, 11).
const EGGMAN_CANNON_SIZE := Vector2i(16, 29)
const EGGMAN_CANNON_HOT := Vector2i(6, 11)
## Cuerpo 'Active 64' (imágenes 660 / 665): 55x50; hotspot (29, 24) mirando a la
## derecha y (25, 24) a la izquierda. ESTIMADO: Fusion usa la máscara.
const EGGMAN_BODY_SIZE := Vector2i(55, 50)
const EGGMAN_BODY_HOT_RIGHT := Vector2i(29, 24)
const EGGMAN_BODY_HOT_LEFT := Vector2i(25, 24)
## #2000-#2009: invulnerabilidad N tras un golpe.
const EGGMAN_HIT_INVULN := 40
const EGGMAN_SOUND_HIT := "2c"
## #2002-#2004: golpe desde abajo, G = 4; #2002 / #2003 además B = -2 / 2.
const EGGMAN_BOUNCE_DOWN := 0x400
const EGGMAN_BOUNCE_DOWN_X := 0x200
## #2005 / #2006 / #2009: G = Min(-5, -G); con lado, B = 3 / -3.
const EGGMAN_BOUNCE_UP := -0x500
const EGGMAN_BOUNCE_UP_X := 0x300
## #2007 / #2008: G = -2; B = 3 (izquierda) o -2 (derecha).
const EGGMAN_BOUNCE_SIDE_Y := -0x200
const EGGMAN_BOUNCE_SIDE_LEFT_X := 0x300
const EGGMAN_BOUNCE_SIDE_RIGHT_X := -0x200
## #2017 / #2018: animaciones del cuerpo y los cañones.
const EGGMAN_ANIM_NORMAL := 0
const EGGMAN_ANIM_HURT := 1
## #2021-#2023: "Every" de 110 y 200 ms mientras P < 80 (como FANG_TIMER_*).
const EGGMAN_TIMER_SHORT_MS := 110
const EGGMAN_TIMER_LONG_MS := 200
const EGGMAN_TIMER_PER_TICK := 1000
const EGGMAN_TICKS_PER_SECOND := 60
const EGGMAN_DEFEAT_EXPLOSIONS_END := 80
## #2024 / #2025 / #2026: destello, huida y letrero.
const EGGMAN_DEFEAT_FLASH := 80
const EGGMAN_DEFEAT_ESCAPE := 120
const EGGMAN_DEFEAT_SIGN := 160
const EGGMAN_SOUND_BOOM := "39lo"
## #2027: 'Boss Explosion' en X + Random(64) - 32, Y + 15 + Random(48) - 24.
const EGGMAN_EXPLOSION_RAND_X := 64
const EGGMAN_EXPLOSION_RAND_Y := 48
const EGGMAN_EXPLOSION_DY := 15
## #1968 / #1969: la huida sube 1 px por tick y acelera 0,05 hasta 3.
const EGGMAN_ESCAPE_RISE := 1
const EGGMAN_ESCAPE_ACCEL := 1
const EGGMAN_ESCAPE_MAX := 60
## Sin evento: se borra pasado el borde derecho de la vista + 60. ESTIMADO.
const EGGMAN_ESCAPE_MARGIN := 60

# --- Vuelo libre (A93: nivel sin terreno, subpíxeles 1/256) -------------------

## Velocidades objetivo verticales (arriba -2, abajo +2, nada 0) y aceleración
## 0,1875 px/tick hacia el objetivo (48 / 256).
const FLIGHT_TARGET_Y_UP := -512
const FLIGHT_TARGET_Y_DOWN := 512
const FLIGHT_TARGET_Y_IDLE := 0
const FLIGHT_ACCEL_Y := 48

## Velocidades objetivo horizontales (derecha +2, izquierda -4, nada o ambas -1
## de deriva) y aceleración 0,25 px/tick hacia el objetivo (64 / 256).
const FLIGHT_TARGET_X_RIGHT := 512
const FLIGHT_TARGET_X_LEFT := -1024
const FLIGHT_TARGET_X_IDLE := -256
const FLIGHT_ACCEL_X := 64

## Límites de la vista en píxeles: x en [20, ancho - 17], y en [12, alto - 17]. El
## original usa alto - 12, donde el balanceo saca los pies de la pantalla (A364).
const FLIGHT_BOUND_LEFT_PX := 20
const FLIGHT_BOUND_RIGHT_MARGIN_PX := 17
const FLIGHT_BOUND_TOP_PX := 12
const FLIGHT_BOUND_BOTTOM_MARGIN_PX := 17
## Frenado al acercarse al borde de arriba o de abajo (A364, no está en el
## original): desde 2 px/tick se detiene en unos 32 px.
const FLIGHT_BOUND_BRAKE_SUB := 16

## Balanceo visual y de colisión: y + 4 * sin(a), con a + 3 grados por tick.
const FLIGHT_BOB_AMPLITUDE_PX := 4
const FLIGHT_BOB_DEG_PER_TICK := 3

## Impulso: salto recién pulsado con x < 160 pone el contador en 30 ticks.
## Baja 1 por tick y avanza según lo que quede (>20: 5, >15: 4, >12: 3, >8: 2, >5: 1).
const FLIGHT_BOOST_MAX_X_PX := 160
const FLIGHT_BOOST_MAX_X_SUB := FLIGHT_BOOST_MAX_X_PX * SUBPIXELS_PER_PIXEL
const FLIGHT_BOOST_DURATION := 30
const FLIGHT_BOOST_T1 := 20
const FLIGHT_BOOST_T2 := 15
const FLIGHT_BOOST_T3 := 12
const FLIGHT_BOOST_T4 := 8
const FLIGHT_BOOST_T5 := 5
const FLIGHT_BOOST_SPEED_1 := 5 * SUBPIXELS_PER_PIXEL
const FLIGHT_BOOST_SPEED_2 := 4 * SUBPIXELS_PER_PIXEL
const FLIGHT_BOOST_SPEED_3 := 3 * SUBPIXELS_PER_PIXEL
const FLIGHT_BOOST_SPEED_4 := 2 * SUBPIXELS_PER_PIXEL
const FLIGHT_BOOST_SPEED_5 := 1 * SUBPIXELS_PER_PIXEL

## Entrada del nivel: desde x = -47 a 5 px/tick con y = 114, frena hasta x = 160.
const FLIGHT_ENTRY_START_X_PX := -47
const FLIGHT_ENTRY_Y_PX := 114
const FLIGHT_ENTRY_SPEED_SUB := 5 * SUBPIXELS_PER_PIXEL
const FLIGHT_ENTRY_TARGET_X_PX := 160
const FLIGHT_ENTRY_TARGET_X_SUB := FLIGHT_ENTRY_TARGET_X_PX * SUBPIXELS_PER_PIXEL
const FLIGHT_ENTRY_DECEL_SUB := FLIGHT_ACCEL_X

## Estado inicial del jugador en vuelo (anillos y vidas).
const FLIGHT_START_RINGS := 50
const FLIGHT_START_LIVES := LIVES_START

# --- Peligros, anillos y derrota en vuelo (A94) -------------------------------

## Radios de colisión en píxeles (círculo-círculo).
const FLIGHT_PLAYER_RADIUS_PX := 11
const FLIGHT_RING_RADIUS_PX := 8
## Los anillos se recogen con el sprite entero de Super Sonic (38 x 37, imagen
## 9648), como en el original; los peligros siguen con el radio.
const FLIGHT_PLAYER_RING_BOX := Rect2i(-23, -25, 38, 37)
const FLIGHT_ASTEROID_SMALL_RADIUS_PX := 12
const FLIGHT_ASTEROID_MEDIUM_RADIUS_PX := 20
const FLIGHT_ASTEROID_LARGE_RADIUS_PX := 34

## Asteroides: velocidades (subpíxeles/tick hacia la izquierda), desplazamiento
## de nacimiento desde el borde derecho, borde de borrado y rango vertical.
const FLIGHT_ASTEROID_SMALL_SPEED_SUB := 5 * SUBPIXELS_PER_PIXEL
const FLIGHT_ASTEROID_MEDIUM_SPEED_SUB := 6 * SUBPIXELS_PER_PIXEL
const FLIGHT_ASTEROID_LARGE_SPEED_SUB := 7 * SUBPIXELS_PER_PIXEL
const FLIGHT_ASTEROID_SMALL_SPAWN_OFFSET_X_PX := 23
const FLIGHT_ASTEROID_MEDIUM_SPAWN_OFFSET_X_PX := 73
const FLIGHT_ASTEROID_LARGE_SPAWN_OFFSET_X_PX := 73
const FLIGHT_ASTEROID_DESPAWN_X_PX := -150
const FLIGHT_ASTEROID_DESPAWN_X_SUB := FLIGHT_ASTEROID_DESPAWN_X_PX * SUBPIXELS_PER_PIXEL
const FLIGHT_ASTEROID_Y_RANGE := 240

## Cadencias de nacimiento de asteroides en ticks (rangos inclusivos).
const FLIGHT_ASTEROID_SMALL_MIN_TICKS := 20
const FLIGHT_ASTEROID_SMALL_MAX_TICKS := 49
const FLIGHT_ASTEROID_MEDIUM_FIRST_MIN_TICKS := 75
const FLIGHT_ASTEROID_MEDIUM_FIRST_MAX_TICKS := 149
const FLIGHT_ASTEROID_MEDIUM_MIN_TICKS := 50
const FLIGHT_ASTEROID_MEDIUM_MAX_TICKS := 99
const FLIGHT_ASTEROID_LARGE_FIRST_MIN_TICKS := 100
const FLIGHT_ASTEROID_LARGE_FIRST_MAX_TICKS := 224
const FLIGHT_ASTEROID_LARGE_MIN_TICKS := 75
const FLIGHT_ASTEROID_LARGE_MAX_TICKS := 174

## Número de trozos visuales al romperse cada tamaño de asteroide.
const FLIGHT_ASTEROID_SMALL_DEBRIS := 4
const FLIGHT_ASTEROID_MEDIUM_DEBRIS := 7
const FLIGHT_ASTEROID_LARGE_DEBRIS := 11

## Empuje hacia la izquierda al chocar con asteroide mediano (23 ticks):
## 4 px x 12 ticks, 3 px x 3 ticks, 2 px x 4 ticks, 1 px x 4 ticks.
const FLIGHT_PUSH_MEDIUM_DURATION := 23
const FLIGHT_PUSH_MEDIUM_T1 := 11
const FLIGHT_PUSH_MEDIUM_T2 := 8
const FLIGHT_PUSH_MEDIUM_T3 := 4
## Empuje hacia la izquierda al chocar con asteroide grande (36 ticks):
## 4 px x 17 ticks, 3 px x 8 ticks, 2 px x 11 ticks.
const FLIGHT_PUSH_LARGE_DURATION := 36
const FLIGHT_PUSH_LARGE_T1 := 19
const FLIGHT_PUSH_LARGE_T2 := 11
const FLIGHT_PUSH_SPEED_4_SUB := -4 * SUBPIXELS_PER_PIXEL
const FLIGHT_PUSH_SPEED_3_SUB := -3 * SUBPIXELS_PER_PIXEL
const FLIGHT_PUSH_SPEED_2_SUB := -2 * SUBPIXELS_PER_PIXEL
const FLIGHT_PUSH_SPEED_1_SUB := -1 * SUBPIXELS_PER_PIXEL

## Anillos en vuelo: 5 px/tick a la izquierda, ciclo de 3416 ticks (0..427 a 1/8).
const FLIGHT_RING_SPEED_SUB := 5 * SUBPIXELS_PER_PIXEL
const FLIGHT_RING_SPAWN_OFFSET_X_PX := 33
const FLIGHT_RING_DESPAWN_X_PX := -32
const FLIGHT_RING_DESPAWN_X_SUB := FLIGHT_RING_DESPAWN_X_PX * SUBPIXELS_PER_PIXEL
const FLIGHT_RING_CYCLE_TICKS := 3416
const FLIGHT_RING_MARKER_STEP_TICKS := 8

## Gasto y pérdida de anillos en vuelo.
const FLIGHT_RING_DRAIN_INTERVAL_TICKS := 60
const FLIGHT_LOSE_RINGS_COUNT := 5
const FLIGHT_HURT_RING_LOSS_TICKS := 24

## Derrota con 0 anillos: gravedad 0,1 px/tick^2 (~26/256 sub/tick^2) y borde inferior.
const FLIGHT_DEFEAT_GRAVITY_SUB := 26
const FLIGHT_DEFEAT_BOTTOM_MARGIN_PX := DEATH_GONE_MARGIN

# --- Jefe de vuelo, ataques y final (A95) -------------------------------------

## Robot jefe: 6 golpes, radio 46, reposo en (ancho + 120, 113), balanceo 5*sin(a), +2 deg/tick.
const FLIGHT_BOSS_MAX_HP := 6
const FLIGHT_BOSS_RADIUS_PX := 46
const FLIGHT_BOSS_REST_OFFSET_X_PX := 120
const FLIGHT_BOSS_BASE_Y_PX := 113
const FLIGHT_BOSS_BOB_AMPLITUDE_PX := 5
const FLIGHT_BOSS_BOB_DEG_PER_TICK := 2
const FLIGHT_BOSS_ENTRY_TICKS := 240
const FLIGHT_BOSS_APPROACH_SPEED_SUB := 1 * SUBPIXELS_PER_PIXEL
## Posición de combate: x = 220 en 427 (distancia 207 al borde derecho en cualquier vista).
const FLIGHT_BOSS_FIGHT_RIGHT_MARGIN_PX := 207
## Retroceso acelerado: contador desde 6, +1 por tick, avanza contador/6 px a la derecha.
const FLIGHT_BOSS_RETREAT_COUNTER_START := 6
const FLIGHT_BOSS_RETREAT_DIVISOR := 6
## Espera fuera de pantalla: 240 + (6 - golpes_restantes) * 60 ticks.
const FLIGHT_BOSS_WAIT_BASE_TICKS := 240
const FLIGHT_BOSS_WAIT_PER_HIT_TICKS := 60
## Duración visual de la animación de golpe del robot (animación 12).
const FLIGHT_BOSS_HIT_ANIM_TICKS := 30
## Mitad izquierda del sprite del robot (hotspot x = 113) para detectar entrada en vista.
const FLIGHT_BOSS_ENTER_VIEW_MARGIN_PX := 113

## Rebote de Sonic al chocar con el robot en la entrada hasta frenar en x = 160.
const FLIGHT_ENTRY_REBOUND_SPEED_SUB := 4 * SUBPIXELS_PER_PIXEL

## Cohete (objeto 749, radio 10): nace en (ancho + 20, 120), ángulo [-35..34], 8 px/tick, +1%/tick, gira 1 deg/tick.
const FLIGHT_ROCKET_RADIUS_PX := 10
const FLIGHT_ROCKET_SPAWN_OFFSET_X_PX := 20
const FLIGHT_ROCKET_SPAWN_Y_PX := 120
const FLIGHT_ROCKET_ANGLE_MIN_DEG := -35
const FLIGHT_ROCKET_ANGLE_MAX_DEG := 34
const FLIGHT_ROCKET_START_SPEED_PX := 8.0
const FLIGHT_ROCKET_SPEED_GROWTH := 1.01
const FLIGHT_ROCKET_TURN_DEG_PER_TICK := 1
const FLIGHT_ROCKET_EXPLOSION_COUNT := 4
const FLIGHT_ROCKET_DESPAWN_MARGIN_PX := 64

## Láser (objeto 762, alto 50): 170 ticks (0..99 sigue y-20, 100..129 aviso, 130..169 opaco y daño).
const FLIGHT_LASER_HEIGHT_PX := 50
const FLIGHT_LASER_DURATION_TICKS := 170
const FLIGHT_LASER_TRACK_END_TICK := 100
const FLIGHT_LASER_WARN_END_TICK := 130
const FLIGHT_LASER_PLAYER_Y_OFFSET_PX := -20
const FLIGHT_LASER_RING_LOSS := 5

## Golpe de cohete o láser: animación 1 (40 ticks), empuje -3 px/tick y luego baja 0,2 px/tick hasta 0.
const FLIGHT_HIT_STUN_TICKS := 40
const FLIGHT_HIT_PUSH_SPEED_SUB := -3 * SUBPIXELS_PER_PIXEL
const FLIGHT_HIT_PUSH_DECAY_SUB := 51

## Victoria al sexto golpe (frame 7, eventos #302-#304, con el -1 en X de #81):
## hasta el tick 60 se frena en el sitio; del 61 al 120 baja y avanza a 1 px/tick;
## desde el 121 baja y avanza a 2 px/tick hasta salir por abajo; luego fundido a negro.
const FLIGHT_VICTORY_WAIT_TICKS := 60
const FLIGHT_VICTORY_SLOW_END_TICK := 120
const FLIGHT_VICTORY_SLOW_SPEED_SUB := 1 * SUBPIXELS_PER_PIXEL
const FLIGHT_VICTORY_FAST_SPEED_SUB := 2 * SUBPIXELS_PER_PIXEL
const FLIGHT_VICTORY_EXIT_MARGIN_PX := 64
const FLIGHT_VICTORY_FADE_TICKS := 45

# --- Jefe final del Acto 2 (A157) ---------------------------------------------
# Frame 10, G208 #1876-#1878.
## Volumen del canal 32 antes de fundirse (#1745).
const FF2_BOSS_LEVEL_MUSIC_VOLUME := 64
const FF2_BOSS_MUSIC_FADE_STEP := 1
const FF2_BOSS_MUSIC := "boss"
const FF2_BOSS_MUSIC_VOLUME := 70
const FF2_BOSS_MUSIC_LEVEL := "Final Fall Zone (2007)"
const FF2_BOSS_MUSIC_SUPER := "Preview 4"

# G209 #1900-#1946. Posiciones en px, tiempos en ticks.
const FF2_BOSS_HITS := 8
## X de las entradas (Active 64 B): izquierda y derecha; el centro decide el lado.
const FF2_BOSS_LEFT_X := 13711
const FF2_BOSS_RIGHT_X := 13961
const FF2_BOSS_MID_X := 13840
## Distancia fuera de la vista a la que sale y reaparece (#1905-#1922).
const FF2_BOSS_ENTRY_MARGIN := 100
## Cos(K) * 40 con K = 0 (#1917).
const FF2_BOSS_BODY_DY := -40
const FF2_BOSS_AIM_WAIT := 100
const FF2_BOSS_ANIM_AIM := 2
const FF2_BOSS_SOUND_CHARGE := "son3k_025b"
const FF2_BOSS_SOUND_SHOT := "son3k_003b"
## Imagen 1786 (86x79).
const FF2_BOSS_BODY_SIZE := Vector2i(86, 79)
const FF2_BOSS_BODY_HOT := Vector2i(43, 32)
## 'Boss Cannon L 2' (imagen 2815, sensor de puntería): desfase y caja.
const FF2_BOSS_BEAM_DY := 32
const FF2_BOSS_BEAM_SIZE := Vector2i(341, 12)
const FF2_BOSS_BEAM_HOT_Y := 5
## 'Boss Cannon L 3' (imagen 2822, daña): desfase y caja.
const FF2_BOSS_CANNON_OFFSET := Vector2i(2, 31)
const FF2_BOSS_CANNON_SIZE := Vector2i(93, 31)
const FF2_BOSS_CANNON_HOT := Vector2i(46, 15)
## 'Active object 10' (dispara a la derecha) y '11' (a la izquierda).
const FF2_BOSS_SHOT_OFFSETS_RIGHT: Array[Vector2i] = [Vector2i(38, 28), Vector2i(12, 30)]
const FF2_BOSS_SHOT_OFFSETS_LEFT: Array[Vector2i] = [Vector2i(-38, 28), Vector2i(12, 30)]
## Bouncing Ball de Fusion con velocidad 50 (.mfa): 50 / 8 = 6,25 px por tick,
## en subpíxeles (1/256).
const FF2_BOSS_SHOT_SPEED := 1600
const FF2_BOSS_SHOT_SIZE := Vector2i(29, 24)
const FF2_BOSS_SHOT_HOT_RIGHT := Vector2i(6, 12)
const FF2_BOSS_SHOT_HOT_LEFT := Vector2i(22, 12)
const FF2_BOSS_SHOT_MARGIN := 200
## #1929 / #1930: xsp * -0.9.
const FF2_BOSS_BOUNCE_X_NUM := -9
const FF2_BOSS_BOUNCE_X_DEN := 10

# G210 #1882-#1897: meteoritos.
const FF2_METEOR_WAIT_MIN := 120
const FF2_METEOR_WAIT_RAND := 240
const FF2_METEOR_SPAWN_DY := -40
const FF2_METEOR_SPAWN_RAND_X := 320
## Mitad de la vista que decide si cae hacia la derecha o la izquierda (#1885 / #1886).
const FF2_METEOR_SPLIT_X := 160
## Direcciones de Fusion (0..31) posibles: 25-28 y 20-23.
const FF2_METEOR_DIRS_RIGHT: Array[int] = [25, 26, 27, 28]
const FF2_METEOR_DIRS_LEFT: Array[int] = [20, 21, 22, 23]
## Vector por dirección en 1/256; Y positiva hacia abajo.
const FF2_METEOR_VECTORS := {
	20: Vector2i(-181, 181), 21: Vector2i(-142, 213), 22: Vector2i(-98, 237), 23: Vector2i(-50, 251),
	25: Vector2i(50, 251), 26: Vector2i(98, 237), 27: Vector2i(142, 213), 28: Vector2i(181, 181),
}
const FF2_METEOR_SPEED_MIN := 50
const FF2_METEOR_SPEED_RAND := 20
## Speed n de Fusion = n/8 px/tick.
const FF2_METEOR_SPEED_DIV := 8
## Media altura de la imagen 4717 (24x24), para tocar el suelo.
const FF2_METEOR_FOOT := 12
const FF2_METEOR_SOUND := "39lo"
const FF2_CHUNK_OFFSETS: Array[Vector2i] = [Vector2i(-8, -8), Vector2i(10, -7), Vector2i(1, 9)]
const FF2_CHUNK_SPEED_RAND := 20
## Velocidad vertical en quintos de px (0.2 = 1 quinto, #1890 / #1891).
const FF2_CHUNK_FIFTHS := 5
const FF2_CHUNK_VY_BASE := 2
const FF2_CHUNK_VY_RAND := 8
const FF2_CHUNK_GRAVITY_5 := 1
const FF2_CHUNK_KILL_MARGIN := 20
## 'Active 73': ticks de vida (8 imágenes a velocidad 50) y dispersión.
const FF2_DUST_LIFE := 16
const FF2_DUST_RAND_ROCK := 40
const FF2_DUST_RAND_CHUNK := 10
const FF2_METEOR_SHAKE_TICKS := 20

# #1937-#1946: derrota.
const FF2_BOSS_DEFEAT_EXPLOSIONS_END := 80
const FF2_BOSS_DEFEAT_FLASH := 80
const FF2_BOSS_DEFEAT_ESCAPE := 120
const FF2_BOSS_DEFEAT_SIGN := 160
const FF2_BOSS_TIMER_SOUND_MS := 110
const FF2_BOSS_TIMER_EXPLOSION_MS := 200
const FF2_BOSS_ESCAPE_OFFSET := Vector2i(2, -6)

# --- Peak Panic: conejos (A372; docs/eventos/peak-panic-objetos.md) -----------

## Activación en suelo: jugador en +-170 x / +-130 y (A1 #1664, #1685; A2 #324).
const RABBIT_RANGE_X := 170
const RABBIT_RANGE_Y := 130
## Espera en suelo: C > 20 + Random(20) ticks (A1 #1661, #1666-#1669, #1671,
## #1682, #1687-#1690, #1692).
const RABBIT_WAIT_BASE := 20
const RABBIT_WAIT_RANDOM := 20
## Espera fija de bounceyrabbitbabyggg: C > 30 ticks (A2 #326-#329).
const RABBIT_GROUND_WAIT := 30
## Salto: vy = -5 px/tick, vx = +-1 px/tick (A1 #1666-#1669, #1687-#1690).
const RABBIT_JUMP_YSP := -0x500
const RABBIT_JUMP_XSP := 0x100
## Aire: vy += 0,15 px/tick^2 (~38/256) hasta 4 px/tick (A1 #1670, #1691).
const RABBIT_GRAVITY := 38
const RABBIT_MAX_FALL_YSP := 0x400
## Vuelve a animación 0 con vy > 3 px/tick (A1 #1674, #1695).
const RABBIT_FALL_ANIM_YSP := 0x300
## Si queda hundido en el terreno, sube 1 px hasta 10 veces (A1 #1672-#1673,
## #1693-#1694; A2 #332-#333).
const RABBIT_FLOOR_PUSH_MAX := 10
## Conejo adulto (imagen 3456: 21 x 31, hotspot 12, 30).
const RABBIT_TOUCH_HW := 10
const RABBIT_TOUCH_HH := 15
const RABBIT_Y_RADIUS := 15
## Conejo pequeño (imagen 3855: 15 x 23, hotspot 8, 22).
const RABBIT_BABY_TOUCH_HW := 7
const RABBIT_BABY_TOUCH_HH := 11
const RABBIT_BABY_Y_RADIUS := 11

# --- Peak Panic: Spiker A y Spiker B (A373; docs/eventos/peak-panic-objetos.md) ---

## Spiker A (A1 #1703-#1731; A2 #1841-#1869). Imagen 3358: 65 x 17, hotspot (34, 9).
const SPIKER_A_TOUCH_HW := 32
const SPIKER_A_TOUCH_HH := 8
## Activación y persecución: jugador en +-170 x / +-130 y (A1 #1705).
const SPIKER_A_RANGE_X := 170
const SPIKER_A_RANGE_Y := 130
## Persecución: x +-= 0,4 (~102/256), y +-= 0,6 (~154/256) con banda muerta +-15 en Y (A1 #1707-#1710).
const SPIKER_A_SPEED_X := 102
const SPIKER_A_SPEED_Y := 154
const SPIKER_A_DEADZONE_Y := 15
## Pinchos laterales antes de disparar (spikeAleft/spikeAright: 14 x 11, hotspot
## [9, 5] y [4, 5], colocados en +-18 px -> centro a +-21 px; A1 #1711-#1713).
const SPIKER_A_SIDE_SPIKE_DX := 21
const SPIKER_A_SIDE_SPIKE_HW := 7
const SPIKER_A_SIDE_SPIKE_HH := 5
## Disparo: cuenta C en +-170 x / +-30 y; C > 30 anim 1; C > 50 dispara (A1 #1706, #1718-#1722).
const SPIKER_A_FIRE_RANGE_Y := 30
const SPIKER_A_WARN_TICKS := 30
const SPIKER_A_FIRE_TICKS := 50
## Desfases de disparo en X: atrás 12 px, delante 9 px (espejados al mirar a la izquierda; A1 #1721-#1722).
const SPIKER_A_SHOT_BACK_DX := 12
const SPIKER_A_SHOT_FRONT_DX := 9
## Pinchos disparados (spike{left,right}fire{A,B}: 22-23 x 17): +-3 px/tick (A1 #1704).
const SPIKER_A_SHOT_SPEED := 0x300
const SPIKER_A_SHOT_HW := 11
const SPIKER_A_SHOT_HH := 8
## Borrado al salir de la vista por cualquier lado con margen de 40 px (A1 #1723-#1726, defecto 6).
const SPIKER_A_SHOT_OFFSCREEN_MARGIN := 40

## Spiker B (A1 #1734-#1754; A2 #1872-#1892). Imagen 4549: 18 x 40, hotspot (9, 8).
const SPIKER_B_TOUCH_HW := 9
const SPIKER_B_TOUCH_HH := 20
## Activación: jugador en +-170 x / +-130 y (A1 #1736).
const SPIKER_B_RANGE_X := 170
const SPIKER_B_RANGE_Y := 130
## Vuelo: x -/+ 1 px/tick, y -= 0,25 px/tick (A1 #1739-#1740).
const SPIKER_B_SPEED_X := 0x100
const SPIKER_B_SPEED_Y := 0x40
## Suelta el proyectil: a menos de +-50 px en X empieza C; C > 30 dispara (A1 #1741-#1743).
const SPIKER_B_DROP_RANGE_X := 50
const SPIKER_B_DROP_TICKS := 30
## Desfase vertical del proyectil al soltarlo (A1 #1743: -4; A2 #1881 usa +4).
const SPIKER_B_SHOT_OFFSET_Y := -4
## Proyectil (Active 85 / Active 86, imagen 4726: 18 x 40): +3 px/tick (+2 bajo el agua; A1 #1745-#1746).
const SPIKER_B_SHOT_AIR_YSP := 0x300
const SPIKER_B_SHOT_WATER_YSP := 0x200
const SPIKER_B_SHOT_HW := 9
const SPIKER_B_SHOT_HH := 20
## Borrado de Spiker B sobre la vista y del proyectil bajo la vista: margen 100 px (A1 #1753-#1754).
const SPIKER_B_OFFSCREEN_MARGIN := 100

# --- Peak Panic: cangrejo de fuego y hielo (A374; docs/eventos/peak-panic-objetos.md) ---

## Cangrejo (Active object 4, A1 #1878-#1907; A2 #2060-#2089). Imagen 2884: 42 x 31, hotspot (20, 18).
const FIRE_ICE_CRAB_TOUCH_HW := 21
const FIRE_ICE_CRAB_TOUCH_HH := 15
## Patrulla con contador B de 0 a 280: 1..119 +1 px/tick (anim 1), 121..139 quieto (0),
## 141..259 -1 px/tick (anim 1), 261..279 quieto (0), > 280 vuelve a 0 (A1 #1880-#1885).
const FIRE_ICE_CRAB_PATROL_SPEED := 0x100
const FIRE_ICE_CRAB_WALK_RIGHT_END := 120
const FIRE_ICE_CRAB_IDLE_1_END := 140
const FIRE_ICE_CRAB_WALK_LEFT_END := 260
const FIRE_ICE_CRAB_PATROL_CYCLE := 280
## Detección de ataque: jugador en +-130 x / +-130 y con recarga G == 0 suma E; E > 40 -> D = 1 (A1 #1886-#1887).
const FIRE_ICE_CRAB_RANGE_X := 130
const FIRE_ICE_CRAB_RANGE_Y := 130
const FIRE_ICE_CRAB_DETECT_TICKS := 40
## Temporizador de ataque D: > 30 anim 6; fotograma 11 de anim 6 (58 ticks a vel 19) -> F = 10;
## > 120 vuelve a patrullar con recarga G = 80 (A1 #1888-#1891, #1897).
const FIRE_ICE_CRAB_ANIM_ATTACK_TICKS := 30
const FIRE_ICE_CRAB_FIRE_DELAY_TICKS := 58
const FIRE_ICE_CRAB_ATTACK_END_TICKS := 120
const FIRE_ICE_CRAB_COOLDOWN_TICKS := 80
const FIRE_ICE_CRAB_BURST_COUNT := 10
## Creación de proyectiles: crabice (+17, -12) y crabfire (-17, -12) (A1 #1898).
const FIRE_ICE_CRAB_SHOT_OFFSET_X := 17
const FIRE_ICE_CRAB_SHOT_OFFSET_Y := -12
## Proyectiles crabice (1467) y crabfire (1470): 6 x 6, hotspot (3, 3).
const FIRE_ICE_CRAB_SHOT_HW := 3
const FIRE_ICE_CRAB_SHOT_HH := 3
## Rapidez 4 + azar(8) en unidad speed de Fusion (ESTIMADO: 1/8 px/tick = 32/256; A1 #1899-#1900).
const FIRE_ICE_CRAB_SHOT_SPEED_UNIT := 0x20
const FIRE_ICE_CRAB_SHOT_SPEED_BASE := 4
const FIRE_ICE_CRAB_SHOT_SPEED_RAND := 8
## Velocidad vertical: y += vy / 2, vy inicial = -(2 + azar(4)), vy += 0,25 (A1 #1892, #1899-#1900).
const FIRE_ICE_CRAB_SHOT_VY_HALF_UNIT := 0x80
const FIRE_ICE_CRAB_SHOT_VY_BASE := 2
const FIRE_ICE_CRAB_SHOT_VY_RAND := 4
const FIRE_ICE_CRAB_SHOT_GRAVITY := 0x20
## Rebote único contra terreno: vy = -3 -> dy = -1,5 px/tick (A1 #1895-#1896).
const FIRE_ICE_CRAB_SHOT_BOUNCE_YSP := -0x180
## Desvío por escudo (fuego -> crabfire, eléctrico -> crabice): vy = -8 -> dy = -4 px/tick,
## rapidez = Dir + 5 (Dir crabice = 0 -> 5, Dir crabfire = 16 -> 21; A1 #1893-#1894).
const FIRE_ICE_CRAB_SHOT_DEFLECT_YSP := -0x400
const FIRE_ICE_CRAB_SHOT_DEFLECT_ICE_SPEED := 5
const FIRE_ICE_CRAB_SHOT_DEFLECT_FIRE_SPEED := 21

# --- Peak Panic: Metal Sonic del Acto 2 (A397; docs/eventos/peak-panic-objetos.md) ---
# Eventos #109-#140, #296, #297, #313-#318, #2731, #2734. HIPÓTESIS = dato que ni
# la guía ni el volcado del Acto 2 dan.

## Cajas de los disparadores (imágenes 6645, 572 y 5398): tamaño y hotspot.
const METAL_SPAWN_SIZE := Vector2i(55, 461)
const METAL_SPAWN_HOT := Vector2i(39, 156)
const METAL_OFF_SIZE := Vector2i(124, 64)
const METAL_OFF_HOT := Vector2i(62, 32)
const METAL_CHARGE_TRIGGER_SIZE := Vector2i(28, 462)
const METAL_CHARGE_TRIGGER_HOT := Vector2i(14, 231)
## Entrada de 'Active 68' (#110, #125): sale de (izquierda + 185, arriba - 40),
## x + 2, y + 1 por tick durante 200 ticks.
const METAL_ENTRY_OFFSET := Vector2i(185, -40)
const METAL_ENTRY_TICKS := 200
const METAL_ENTRY_STEP := Vector2i(2, 1)
const METAL_ENTRY_HANDLE := 1571
## Metal sale a 50 px del borde derecho (#125), a 40 px del borde superior con un
## vaivén de 4 px y 3 grados por tick (#115).
const METAL_BODY_RIGHT_DX := 50
const METAL_BODY_VIEW_DY := 40
const METAL_BOB_RADIUS := 4
const METAL_BOB_SPEED := 3
## La bomba que lleva: en x a -16 (#125; HIPÓTESIS: respecto a Metal) y a
## arriba + 30 con el mismo vaivén (#116).
const METAL_BOMB_HELD_DX := -16
const METAL_BOMB_HELD_DY := 30
## Colocación: x - 1 por tick 70 ticks; 40 ticks después suelta la bomba.
const METAL_PLACE_TICKS := 70
const METAL_DROP_DELAY_TICKS := 40
const METAL_PLACE_SPEED := 1
## Con la bomba ya cayendo espera 30 ticks (#121, #122) y se va: x - 4 por tick y
## sube 2 por tick hasta 80 px (#123, #124).
const METAL_TURN_TICKS := 30
const METAL_LEAVE_SPEED := 4
const METAL_LEAVE_RISE := 2
const METAL_LEAVE_TICKS := 40
const METAL_SOUND_ENTRY := "dash"
const METAL_SOUND_DROP := "Something is falling"
const METAL_SOUND_IMPACT := "S3K_4E"
const METAL_SOUND_HURT := "Sound_Hurt"

## Bomba: vy = -3, +0,2 hasta 10 (en quintos), y += vy / 2 truncado a píxel
## (vy en quintos / 10), x - 1. Relativa a la vista.
const METAL_BOMB_VY_START_5 := -15
const METAL_BOMB_GRAVITY_5 := 1
const METAL_BOMB_VY_MAX_5 := 50
const METAL_BOMB_Y_UNIT := 10
const METAL_BOMB_SPEED_X := 1
## Giro que acelera 0,2 por tick hasta 8 grados/tick (#127, #128), en quintos.
const METAL_BOMB_SPIN_ACCEL_5 := 1
const METAL_BOMB_SPIN_MAX_5 := 40
const METAL_BOMB_ANGLE_UNIT := 5
## Del hotspot al borde inferior de la imagen 6469 (28x44, hotspot 14, 30).
const METAL_BOMB_FOOT := 14
const METAL_BOMB_HANDLE := 1570

## Sacudida de 150 ticks; amplitud como #2322.
const METAL_SHAKE_TICKS := 150
const METAL_SHAKE_RAND := FANG_SHAKE_RAND
const METAL_SHAKE_OFFSET := FANG_SHAKE_OFFSET
## Onda 'bombexplode' (imagen 6646): queda hasta que la tocan (#137) o se va el
## último Metal (#124). HIPÓTESIS: fija en el mundo.
const METAL_BLAST_SIZE := Vector2i(28, 28)
const METAL_BLAST_HOT := Vector2i(14, 19)
const METAL_BLAST_HANDLE := 1729
## La onda lanza al jugador con vy = -10 px/tick.
const METAL_BLAST_LAUNCH_YSP := -0xA00

## 5 restos 'bossmash 11' en (0, 20) de la bomba (#126). Cada uno elige animación
## Random(3) y gira 3 grados/tick desde un ángulo al azar (#252, #256).
## HIPÓTESIS: velocidades y caída (quintos de px).
const METAL_DEBRIS_COUNT := 5
const METAL_DEBRIS_HANDLE := 1734
const METAL_DEBRIS_SPAWN_DY := 20
const METAL_DEBRIS_ANIMS := 3
const METAL_DEBRIS_SPIN := 3
const METAL_DEBRIS_ANGLE_MOD := 360
const METAL_DEBRIS_VX_RAND := 9
const METAL_DEBRIS_VY_BASE := 3
const METAL_DEBRIS_VY_RAND := 5
const METAL_DEBRIS_FIFTHS := 5
const METAL_DEBRIS_GRAVITY_5 := 1
const METAL_DEBRIS_MARGIN := 32
## Explosiones de los restos (#129: cada 150 ms = 9 ticks; #130-#134: cada
## 70 ms = 4 ticks, 4 'crabexplode 2' repartidas en +-20 px).
const METAL_DEBRIS_BIG_TICKS := 9
const METAL_DEBRIS_SMALL_TICKS := 4
const METAL_DEBRIS_SMALL_COUNT := 4
const METAL_DEBRIS_SMALL_RAND := 40

## Embestida (#313-#316): en la x del jugador, desde abajo + 50, sube 8 px/tick y
## desaparece 100 px por encima de la vista.
const METAL_CHARGE_SPEED := 8
const METAL_CHARGE_VIEW_DY := 50
const METAL_CHARGE_END_MARGIN := 100
## 'metal attack!' (imagen 6643).
const METAL_CHARGE_SIZE := Vector2i(29, 66)
const METAL_CHARGE_HOT := Vector2i(9, 30)
## Caída de la tabla: vx = -2, vy = -4.
const METAL_KNOCK_XSP := -0x200
const METAL_KNOCK_YSP := -0x400

# --- Peak Panic: carámbano y puente que se cae (A387; docs/eventos/peak-panic-objetos.md) ---

## Carámbano (Spike, imagen 2923: 32 x 64, hotspot (0, 0)). A1 #2411-#2415; A2 #2586-#2591.
const PP_ICICLE_WIDTH := 32
const PP_ICICLE_HEIGHT := 64
const PP_ICICLE_HALF_W := 16
const PP_ICICLE_HALF_H := 32
## Activación: jugador debajo hasta 300 px en Y y dentro de ±50 px en X (A1 #2411; A2 #2586).
const PP_ICICLE_TRIGGER_Y := 300
const PP_ICICLE_TRIGGER_X := 50
## Gravedad: 0,15 px/tick² en aire (~38/256) y 0,05 px/tick² bajo el agua (~13/256) (A1 #2412-#2413; A2 #2587-#2588).
const PP_ICICLE_GRAVITY_AIR := 38
const PP_ICICLE_GRAVITY_WATER := 13
## Rebote contra collapsebridge: vy = -4 (-2 bajo el agua en A2) (A1 #2415; A2 #2590-#2591).
const PP_ICICLE_BOUNCE_AIR_YSP := -0x400
const PP_ICICLE_BOUNCE_WATER_YSP := -0x200
const PP_ICICLE_BREAK_SOUND := "39lo"
const PP_ICICLE_IMPACT_SOUND := "Impact1"

## Cajas de los bloques que aguantan al caer, desde su hotspot (imágenes 2854,
## 2853 y 5538 del manifiesto: 48 x 51).
const FALLING_SOLID_BOXES := {
	"Active 16": Rect2i(-48, 0, 48, 51),
	"Active 70": Rect2i(0, 0, 48, 51),
	"Active 71": Rect2i(0, 0, 48, 51),
}
## Pared de arena 'Active 18' (imagen 2543, hotspot (0, 0)).
const ARENA_WALL_SIZE := Vector2i(13, 949)

## Puente que se cae (collapsebridge, imagen 2930: 128 x 16, hotspot (0, 0)). A1 #2415, #2417; A2 #2377-#2379, #2590-#2593.
const PP_BRIDGE_WIDTH := 128
const PP_BRIDGE_HEIGHT := 16
const PP_BRIDGE_HALF_W := 64
const PP_BRIDGE_HALF_H := 8
const PP_BRIDGE_BREAK_SOUND := "39lo"
## Trozos de decoración al romperse (A1 #2417; A2 #2593): offsets 0, 16, ..., 112.
const PP_BRIDGE_DEBRIS_STEP := 16
const PP_BRIDGE_DEBRIS_OFFSETS: Array[int] = [0, 16, 32, 48, 64, 80, 96, 112]
const PP_BRIDGE_DEBRIS_KINDS: Array[String] = ["d1", "d2", "d1", "d1", "d2", "d2", "d1", "d2"]
## A1 #2418-#2419: vy = -(1 + Random(4)), div = Random(2) + 1, vy += 0,15.
const PP_BRIDGE_DEBRIS_A1_VY_BASE := 1
const PP_BRIDGE_DEBRIS_A1_VY_RAND := 4
const PP_BRIDGE_DEBRIS_A1_GRAVITY := 38
## A2 #2594-#2595: vy = -(2 + Random(6)), div = Random(2) + 1, vy += 0,2.
const PP_BRIDGE_DEBRIS_A2_VY_BASE := 2
const PP_BRIDGE_DEBRIS_A2_VY_RAND := 6
const PP_BRIDGE_DEBRIS_A2_GRAVITY := 51
const PP_BRIDGE_DEBRIS_DIV_RAND := 2
## Distancia máxima de caída de los trozos del puente antes de dejar de simularse y dibujarse.
const PP_BRIDGE_DEBRIS_MAX_DROP := 512
## A2, jefe (#2377-#2379): umbrales Y de derrumbe (flags 21 y 22).
const PP_BRIDGE_BOSS_FLAG21_Y := 4672
const PP_BRIDGE_BOSS_FLAG22_Y := 4911

# --- Peak Panic: nube esponjosa y bola péndulo (A390; docs/eventos/peak-panic-objetos.md) ---

## Nube esponjosa (Fluffy cloud, A2 #4, #346-#358). Imagen 2975: 60 x 29, hotspot (30, 14).
const FLUFFY_CLOUD_TOUCH_HW := 30
const FLUFFY_CLOUD_TOUCH_HH := 14
## Rebote del jugador cayendo encima: vy = -6 px/tick (-$600; A2 #347).
const FLUFFY_CLOUD_BOUNCE_Y := -0x600
## Hundimiento y retorno en décimas de px/tick (escala 10 para evitar deriva flotante):
## velocidad inicial +2,0, freno -0,2 hasta -5,0, retorno +0,4 hasta 0 (A2 #347-#349, #357-#358).
const FLUFFY_CLOUD_VEL_SCALE := 10
const FLUFFY_CLOUD_SINK_VEL := 20
const FLUFFY_CLOUD_SINK_DECEL := 2
const FLUFFY_CLOUD_VEL_MIN := -50
const FLUFFY_CLOUD_RETURN_ACCEL := 4
## Desgaste C: +26 por rebote; con C >= 128 pasa 120 ticks desactivada y recupera 1/tick (A2 #4, #347, #351-#356).
const FLUFFY_CLOUD_WEAR_STEP := 26
const FLUFFY_CLOUD_WEAR_MAX := 128
const FLUFFY_CLOUD_DISABLED_TICKS := 120
const FLUFFY_CLOUD_WEAR_RECOVERY := 1
## Recolocación vertical: +1 px/tick cuando y < spawn_y (A2 #355).
const FLUFFY_CLOUD_RECOVER_Y_STEP := 1

## Bola péndulo (Wrecking Ball y Chain Link 1-3, A2 #2093-#2095).
## Imagen 6959: 71 x 71, hotspot (0, 0) -> centro a (+35, +35), media caja 35.
const PENDULUM_BALL_HALF_SIZE := 35
## Ángulo C + 1 por tick (mod 360); theta = cos(C) * 90° (A2 #2094).
const PENDULUM_ANGLE_STEP := 1
const PENDULUM_ANGLE_MOD := 360
const PENDULUM_SWING_DEG := 90.0
## Radio de la bola (120 px) y de los tres eslabones (25, 45 y 67 px; A2 #2093-#2094).
const PENDULUM_BALL_RADIUS := 120
const PENDULUM_CHAIN_RADII := [25, 45, 67]

# --- Peak Panic: Icer, congelación y pistón de hielo (A392) -------------------

## Reloj común 'freezeblock' C: +1 por tick y vuelve a 0 al pasar de 240 (A1 #2425, #2428).
const ICER_CLOCK_PERIOD := 241
## Sopla mientras 20 < C < 100 o 140 < C < 220 (A1 #2426-#2427).
const ICER_BLOW_WINDOW_1 := Vector2i(20, 100)
const ICER_BLOW_WINDOW_2 := Vector2i(140, 220)
## Cada 60 ms (~4 ticks; A1 #2426-#2427).
const ICER_BLOW_INTERVAL := 4
## El soplo nace en (0, +5) hacia abajo y (0, -5) hacia arriba (A1 #2426-#2427).
const ICER_PUFF_OFFSET_Y := 5
## Rapidez 12 + azar(12) (A1 #2429, #2432). ESTIMADO: unidad speed = 1/8 px/tick = 32/256.
const ICER_PUFF_SPEED_BASE := 12
const ICER_PUFF_SPEED_RAND := 12
const ICER_PUFF_SUB_PER_SPEED := 32
## Direcciones de Fusion (0..31): 7-9 arriba (#2429) y 23-25 abajo (#2432).
const ICER_PUFF_DIR_UP := 7
const ICER_PUFF_DIR_DOWN := 23
const ICER_PUFF_DIR_COUNT := 3
const ICER_PUFF_DIRECTIONS := 32
## Animación a velocidad 12; desde su fotograma 4, A += 8 por tick y se borra con
## A > 128 (A1 #2430-#2431, #2433-#2434).
const ICER_PUFF_ANIM_SPEED := 12
const ICER_PUFF_ANIM_FRAME_STEP := 100
const ICER_PUFF_AGE_FRAME := 4
const ICER_PUFF_AGE_STEP := 8
const ICER_PUFF_AGE_MAX := 128
## Huecos de soplo por emisor y sentido (viven ~51 ticks, uno cada 4).
const ICER_PUFF_SLOTS := 16
## Imagen 3446: 8 x 8, hotspot (4, 4).
const ICER_PUFF_HALF := 4
## Solo un soplo con A < 32 congela o levanta el pistón (A1 #2435-#2436, #2443-#2444).
const ICER_PUFF_FRESH_AGE := 32
## El hielo se rompe con B > 120 (A1 #2439, #2441).
const ICE_FREEZE_TICKS := 120
## Retroceso: vx = -2,2 x lado, vy = -4,2 px/tick (A1 #895; A2 #1060).
const ICE_KNOCK_X_VEL := 563
const ICE_KNOCK_Y_VEL := -1075
## Trozos al romper (A1 #2441).
const ICE_CHUNK_OFFSETS: Array[Vector2i] = [Vector2i(-11, -4), Vector2i(14, -6),
	Vector2i(-11, 7), Vector2i(14, 6)]
const ICER_SOUND_FREEZE := "IcerFreeze"
const ICER_SOUND_BREAK := "2c"

## Pistón de hielo, 'Wrecking Ball base1/2': imagen 3280, 72 x 36, hotspot (36, 18).
const ICE_PISTON_HALF_W := 36
const ICE_PISTON_HALF_H := 18
## Cada soplo fresco resta 1,5 a C (A1 #2444) y lo frena a speed 1.
const ICE_PISTON_PUSH := 0x180
const ICE_PISTON_PUSHED_PUFF_SPEED := 1
## Solo frena soplos con speed > 2 (A1 #2443-#2444).
const ICE_PISTON_PUFF_MIN_SPEED := 2
## C += 0,15 (~38/256) mientras C < 5 (A1 #2445).
const ICE_PISTON_GRAVITY := 38
const ICE_PISTON_MAX_FALL := 5 * SUBPIXELS_PER_PIXEL
## Alto de 'icerup' (imagen 3871, hotspot arriba: 30 x 18).
const ICE_PISTON_EMITTER_HALF_W := 15
## Cuenco de la imagen 3280 (pistón y columpio): paredes y distancia del borde
## al piso.
const BOWL_WALL := 13
const BOWL_DEPTH := 21
## El golpe suena solo cerca del jugador: +-250 x / +-500 y (A1 #2448).
const ICE_PISTON_NEAR_X := 250
const ICE_PISTON_NEAR_Y := 500
const ICE_PISTON_SOUND_LAND := "Impact1"
## Los pies cuentan como sobre la base desde 2 px por encima.
const ICE_PISTON_FEET_MARGIN := 2

# --- Peak Panic Acto 2: columpio, corrientes, burbujas y lanzadera (A391) ----
# Columpio (A2 #1820-#1831). Ángulo en centésimas de grado, velocidad angular D
# en centésimas y altura en centésimas de píxel: enteros exactos.
const PP_SWING_RADIUS := 124                 # #1820: x = x0 + cos(C) * 124
const PP_SWING_CHAIN_RADII: Array[int] = [35, 63]  # #1820: Chain Link 4 y 5
const PP_SWING_CHAIN_RISE := 10              # #1820: cadenas 10 px arriba
const PP_SWING_UNIT := 100
const PP_SWING_TURN := 36000                 # #1825: mod 360
const PP_SWING_START_ANGLE := 18000          # #1821: C = 180
const PP_SWING_SPEED_START := 50             # #1822: D = 0,5
const PP_SWING_SPEED_STEP := 2               # #1826: D += 0,02
const PP_SWING_SPEED_MAX := 300              # #1826: mientras D < 3
const PP_SWING_DROP_MIN_SPEED := 100         # #1827: con D > 1, Y += D - 1
const PP_SWING_DROP_TICKS := 320             # #1827 / #1828: E < 320
const PP_SWING_STOP_ANGLE := 35500           # #1828: C >= 355
const PP_SWING_HALF_W := 36                  # Wrecking Ball 3: 72 x 36, hotspot
const PP_SWING_HALF_H := 18                  # en el centro (imagen 3280)
# Corrientes (A2 #382-#384). Cajas relativas al hotspot (imágenes 2952 y 2963).
const PP_UPDRAFT_BOX := Rect2i(-44, -594, 89, 595)     # Active 55
const PP_SIDE_CURRENT_BOX := Rect2i(0, -36, 307, 72)   # Active 59
const PP_UPDRAFT_ACCEL := 102                # #384: vy -= 0,4
const PP_UPDRAFT_MAX_YSP := -0x400           # #384: mientras vy > -4
const PP_SIDE_CURRENT_ACCEL := 51            # #382: vx += 0,2
const PP_SIDE_CURRENT_MAX_XSP := 0x500       # #382: mientras vx < 5
# Burbujas (A2 #317, #385-#393). Solo dibujo.
const PP_BUBBLE_LIMIT := 50                  # #385 / #386: menos de 50 por tipo
const PP_BUBBLE_CLEAR_TICK := 120            # #317: a los 2000 ms del acto
const PP_BUBBLE_UP_OFFSET := Vector2i(0, 50)     # #386 (respecto al jugador)
const PP_BUBBLE_SIDE_OFFSET := Vector2i(-200, 0) # #385
const PP_BUBBLE_JITTER := 90                 # #387 / #391: Random(90) - 45
const PP_BUBBLE_PHASE := 360                 # C = Random(360)
const PP_BUBBLE_RADIUS_BASE := 2             # D = 2 + Random(4)
const PP_BUBBLE_RADIUS_RAND := 4
const PP_BUBBLE_TURN_BASE := 1               # E = 1 + Random(4)
const PP_BUBBLE_TURN_RAND := 4
const PP_BUBBLE_UP_SPEED_BASE := 2           # #387: F = 2 + Random(5)
const PP_BUBBLE_UP_SPEED_RAND := 5
const PP_BUBBLE_SIDE_SPEED_BASE := 4         # #391: F = 4 + Random(6)
const PP_BUBBLE_SIDE_SPEED_RAND := 6
const PP_BUBBLE_EDGE := 10                   # #387-#393: margen de vista y agua
# Lanzadera (A2 #375-#378, #1033-#1037).
const PP_LAUNCHER_BOX := Rect2i(-63, -6, 126, 14)  # Active 58 (imagen 1760)
const PP_LAUNCHER_MIN_YSP := 0x200           # #375 / #376: |vy| >= 2
const PP_LAUNCHER_HOLD_TICKS := 25           # #1035: sale con A > 25
const PP_LAUNCHER_COOLDOWN_TICKS := 10       # #1035 / #1036: C = 10
const PP_LAUNCHER_BOOST_NUM := 3             # vy guardada * 1,5
const PP_LAUNCHER_BOOST_DEN := 2
const PP_LAUNCHER_MAX_UP := -0xF00           # #1035: tope -15
const PP_LAUNCHER_MAX_DOWN := 0xA00          # #1036: tope 10

## A393: Peak Panic, tabla de nieve (subpíxeles/tick salvo que se diga otra cosa).
## Solo Sonic, colocado con x < 14000. #281 lo monta a los 50 ms de acto (los
## tiempos de Fusion son milisegundos): en el port aparece ya montado.
const PP_SNOW_START_MAX_X := 14000
## vx < 3: + 0,5 (#283). vx > 12: vuelve a 10 (#284). Cuesta arriba: - 0,09 (#285).
const PP_SNOW_MIN_SPEED := 768
const PP_SNOW_PUSH := 128
const PP_SNOW_MAX_SPEED := 3072
const PP_SNOW_RESET_SPEED := 2560
const PP_SNOW_UPHILL_DRAG := 23
## Grados de Fusion de las poses y del freno cuesta arriba (#285-#289).
const PP_SNOW_UPHILL_END_DEG := 90
const PP_SNOW_UP_END_DEG := 45
const PP_SNOW_STEEP_DOWN_DEG := 270
const PP_SNOW_GENTLE_DOWN_DEG := 325
## Poses en el aire: vy < -2 subida; vy >= 1 bajada (#290, #292, #293).
const PP_SNOW_AIR_UP_YSP := -512
const PP_SNOW_AIR_DOWN_YSP := 256
## Truco: vx > 4, vx x 1,2 (#308). Duración de la animación 37 a velocidad 15
## con sus 13 cuadros (#294, #310; ESTIMADO).
const PP_SNOW_TRICK_MIN_SPEED := 1024
const PP_SNOW_TRICK_BOOST_PERCENT := 120
const PP_SNOW_TRICK_TICKS := 87
## Caída: vx = -2, vy = -4 (#296, #314).
const PP_SNOW_FALL_XSP := -512
const PP_SNOW_FALL_YSP := -1024
## Active 20 (28 x 462, hotspot 14, 231) y rampa de truco (32 x 32, hotspot 0, 0).
const PP_SNOW_OBSTACLE_HALF_W := 14
const PP_SNOW_OBSTACLE_HALF_H := 231
const PP_SNOW_RAMP_SIZE := 32
## Tabla despedida (Active 19): vy = -(6 + azar(4)) px, + 0,3 y 8 grados por tick;
## se borra 30 px bajo la vista (#299-#301).
const PP_SNOW_THROWN_SPEED_BASE := 6
const PP_SNOW_THROWN_SPEED_RAND := 4
const PP_SNOW_THROWN_GRAVITY := 77
const PP_SNOW_THROWN_SPIN_DEG := 8
const PP_SNOW_THROWN_MARGIN := 30
## Estela (snowtrail): suelo llano con vx > 4; transparencia desde 50 (valor
## inicial de su alterable A), + 4 por tick y se borra en 128; sale 2 px bajo los
## pies (#302-#304).
const PP_SNOW_TRAIL_MIN_SPEED := 1024
const PP_SNOW_TRAIL_FADE_START := 50
const PP_SNOW_TRAIL_FADE_STEP := 4
const PP_SNOW_TRAIL_FADE_END := 128
const PP_SNOW_TRAIL_BELOW_FEET := 2
## Música de la tabla: volumen del canal (#2204); al caer baja 2 por tick y a los
## 80 ticks vuelve la del nivel (#305, #306).
const PP_SNOW_MUSIC_VOLUME := 64
const PP_SNOW_MUSIC_FADE_STEP := 2
const PP_SNOW_MUSIC_OFF_TICKS := 80
## Nieve que cae (#363-#370): un copo cada 80 ms (4,8 -> 5 ticks) hasta 40, con
## el jugador por encima de agua + 120.
const PP_SNOWFALL_EVERY_TICKS := 5
const PP_SNOWFALL_MAX := 40
const PP_SNOWFALL_WATER_MARGIN := 120
## Nace 10 px sobre la vista, hasta 30 más abajo (#364).
const PP_SNOWFALL_SPAWN_ABOVE := 10
const PP_SNOWFALL_SPAWN_SPREAD := 30
## Fuera de la vista por este margen reaparece por el lado contrario, a este otro
## del borde (#366-#369).
const PP_SNOWFALL_OUT_MARGIN := 20
const PP_SNOWFALL_BACK_MARGIN := 10
## Caída 2-3 px/tick, vaivén de radio 2-6, giro 3-7 grados y 2 dibujos (#364).
const PP_SNOWFALL_FALL_BASE := 2
const PP_SNOWFALL_FALL_RAND := 2
const PP_SNOWFALL_RADIUS_BASE := 2
const PP_SNOWFALL_RADIUS_RAND := 5
const PP_SNOWFALL_TURN_BASE := 3
const PP_SNOWFALL_TURN_RAND := 5
const PP_SNOWFALL_ANIMS := 2
## Semilla del azar propio: es decoración y no gasta el del nivel.
const PP_SNOWFALL_SEED := 1625
## Acto 1: la tabla cae tras el jefe desde Create snowboard (#36, #37). El
## original usa un movimiento de Fusion sin volcar: caída con la gravedad del
## aire (ESTIMADO). Se clava a esta altura sobre Embedded Snowboard.
const PP_SNOW_DROP_GRAVITY := 56
const PP_SNOW_DROP_LAND_ABOVE := 27
# --- Peak Panic Acto 1: bloque flotante (A388; eventos A1 #53-#61) ---

## floatingblock (imagen 3441: 32 x 64, hotspot (16, 16)).
## Centro Y respecto al hotspot: -16 + 32 = +16.
const FLOATING_BLOCK_OBJECT_NAME := "floatingblock"
const FLOATING_BLOCK_WIDTH_PIXELS := 16
const FLOATING_BLOCK_Y_RADIUS := 32
const FLOATING_BLOCK_HOTSPOT_TO_CENTER_Y := 16
## Vaivén: y = A + cos(B) * 3, B = (B + C) mod 360, C = 2 sin jugador y 0 con jugador (#53, #57, #58, #61).
const FLOATING_BLOCK_BOB_AMP := 3
const FLOATING_BLOCK_PHASE_STEP := 2
const FLOATING_BLOCK_PHASE_CYCLE := 360
## Hundimiento y recuperación: 1 px por tick (#59, #60).
const FLOATING_BLOCK_SINK_STEP := 1
const FLOATING_BLOCK_RISE_STEP := 1


# --- Fang en arena (A394; frame 11, G9-G11 #109-#225) -------------------------
## #146: volumen del canal 20 (música 'Fang Boss 1') en esta arena.
const FANG_ARENA_MUSIC_BOSS_VOLUME := 64
## #149: Active 25 H, golpes iniciales.
const FANG_ARENA_HITS := 8
## #150: X = X('fangboss') + cos(A) * 90; C += 2 mod 360; Y = B + sin(C) * 3.
const FANG_ARENA_ORBIT_RADIUS := 90
const FANG_ARENA_ORBIT_STEP := 1
const FANG_ARENA_ANGLE_MOD := 360
const FANG_ARENA_BOB_STEP := 2
const FANG_ARENA_BOB_AMP := 3
## #156 / #157: A > 180 mira a la derecha; 0 < A < 180 mira a la izquierda.
const FANG_ARENA_HALF_TURN := 180
## #151: Active 25 D sube hasta 120 al empezar la pelea (bandera 0 en el primer tick).
const FANG_ARENA_START_LIMIT := 120
## #149 / #153: F = 160 + Random(120); al soltar bomba G = 40 y bomba en (0, 20).
const FANG_ARENA_BOMB_BASE := 160
const FANG_ARENA_BOMB_RAND := 120
const FANG_ARENA_BOMB_PAUSE := 40
const FANG_ARENA_BOMB_SPAWN_DY := 20
## #159-#166 / #179-#183: física de la bomba (Active 26) en décimas de píxel.
## Gravedad +0.1/tick, ajuste suelo hasta 5 px ('bombground'), mecha 120 ticks,
## patada rodando (M == 6): umbral 2 px/tick, jugador * -0.8, bomba +-4, freno
## 0.1/tick, zona muerta (-0.2, 0.2).
const FANG_ARENA_TENTHS := 10
const FANG_ARENA_BOMB_GRAVITY_10 := 1
const FANG_ARENA_BOMB_GROUND_LOOPS := 5
const FANG_ARENA_BOMB_FUSE := 120
const FANG_ARENA_BOMB_KICK_MIN_XSP := 0x200
const FANG_ARENA_BOMB_KICK_REBOUND_NUM := -4
const FANG_ARENA_BOMB_KICK_REBOUND_DEN := 5
const FANG_ARENA_BOMB_ROLL_SPEED_10 := 40
const FANG_ARENA_BOMB_FRICTION_10 := 1
const FANG_ARENA_BOMB_STOP_10 := 2
## Imagen 5203 de Active 26: 28x44, hotspot (13, 34). Fondo = y + 10.
const FANG_ARENA_BOMB_W := 28
const FANG_ARENA_BOMB_H := 44
const FANG_ARENA_BOMB_HOT_X := 13
const FANG_ARENA_BOMB_HOT_Y := 34
const FANG_ARENA_BOMB_BOTTOM_DY := 10
## #161 / #167: sonidos de impacto y explosión de la bomba; sacudida M = 25.
const FANG_ARENA_SOUND_IMPACT := "Impact1"
const FANG_ARENA_SOUND_BOMB := "39short"
const FANG_ARENA_BOMB_SHAKE := 25
## #167: cuatro Effects_Explosion01 relativas a la bomba, fangbomb en (0, -9) y
## leftattack / rightattack en (0, 7).
const FANG_ARENA_BOMB_EXPLOSIONS := [Vector2i(-5, -23), Vector2i(-11, -4),
	Vector2i(9, 0), Vector2i(9, -19)]
const FANG_ARENA_BLAST_DY := -9
const FANG_ARENA_WAVE_DY := 7
## #168: fangbomb (imagen 5385: 76x71, hotspot 36, 34) se destruye con A > 10.
const FANG_ARENA_BLAST_LIFE := 10
const FANG_ARENA_BLAST_W := 76
const FANG_ARENA_BLAST_H := 71
const FANG_ARENA_BLAST_HOT_X := 36
const FANG_ARENA_BLAST_HOT_Y := 34
## #167 / #170 / #171: olas leftattack / rightattack (movimiento Ball #4 del
## .mfa, velocidad 30 -> 30/8 = 3,75 px/tick = 0x3c0 subpíxeles; borradas a
## 20 px fuera de la vista).
const FANG_ARENA_WAVE_SPEED := 0x3c0
const FANG_ARENA_WAVE_MARGIN := 20
## #172-#178: estela snowtrailleft / snowtrailright en (0, 8) de la ola;
## valor inicial A = 50, alfa +4/tick (empieza visible en 54/128), daña
## mientras < 64, se borra con >= 128 (19 ticks viva). Imágenes 5406/5152:
## 31x25, hotspot (17, 24).
const FANG_ARENA_TRAIL_DY := 8
const FANG_ARENA_TRAIL_START := 50
const FANG_ARENA_TRAIL_ALPHA_STEP := 4
const FANG_ARENA_TRAIL_HURT_LIMIT := 64
const FANG_ARENA_TRAIL_MAX_ALPHA := 128
const FANG_ARENA_TRAIL_W := 31
const FANG_ARENA_TRAIL_H := 25
const FANG_ARENA_TRAIL_HOT_X := 17
const FANG_ARENA_TRAIL_HOT_Y := 24
## Cuerpo de Active 25 (imágenes 5401 / 5407: 72x86, hotspot (36, 45) derecha y
## (35, 45) izquierda).
const FANG_ARENA_BODY_W := 72
const FANG_ARENA_BODY_H := 86
const FANG_ARENA_BODY_HOT_X_RIGHT := 36
const FANG_ARENA_BODY_HOT_X_LEFT := 35
const FANG_ARENA_BODY_HOT_Y := 45
## #172 / #184: rightattack 2 en (0, 30) de Active 25 (imagen 5415: 69x32,
## hotspot 34, 15). Daña al solapar junto con el cuerpo.
const FANG_ARENA_FLAME_DY := 30
const FANG_ARENA_FLAME_W := 69
const FANG_ARENA_FLAME_H := 32
const FANG_ARENA_FLAME_HOT_X := 34
const FANG_ARENA_FLAME_HOT_Y := 15
## #190 / #191: animaciones de Active 25 (0 normal, 1 golpeado durante 40 ticks).
const FANG_ARENA_ANIM_NORMAL := 0
const FANG_ARENA_ANIM_HURT := 1
## #196: crabexplode1 en X + Random(64) - 32, Y + Random(48) - 24.
const FANG_ARENA_EXPLOSION_RAND_X := 64
const FANG_ARENA_EXPLOSION_RAND_Y := 48
## #207 / #224 / #225: restos iniciales y división al chocar con fangboss 2.
const FANG_ARENA_DEBRIS := [[76, 0, 0], [80, 0, 0]]
const FANG_ARENA_DEBRIS_76_W := 72
const FANG_ARENA_DEBRIS_76_H := 22
const FANG_ARENA_DEBRIS_76_HOT_X := 36
const FANG_ARENA_DEBRIS_76_HOT_Y := 11
const FANG_ARENA_DEBRIS_80_W := 64
const FANG_ARENA_DEBRIS_80_H := 28
const FANG_ARENA_DEBRIS_80_HOT_X := 31
const FANG_ARENA_DEBRIS_80_HOT_Y := 7
const FANG_ARENA_DEBRIS_80_EXPLODE := Vector2i(-1, 2)
const FANG_ARENA_DEBRIS_80_SPLIT := [[77, -1, 6], [81, 6, 4]]

# --- A396: Fang con vehículo (Peak Panic Acto 2, frame 12) ----------------------
## Capa del layout de 'Active 21' y sus piezas.
const PP_FANG2_LAYER := 1
## #163: golpes.
const PP_FANG2_HITS := 6
## #212-#215: invulnerabilidad (P).
const PP_FANG2_HIT_INVULN := 40
## Los valores en quintos llevan los pasos de 0,2 de Fusion sin decimales.
const PP_FANG2_FIFTHS := 5
## #163 / #177: espera del primer salto y de los siguientes (E).
const PP_FANG2_FIRST_WAIT := 120
const PP_FANG2_FIRST_WAIT_RAND := 180
const PP_FANG2_WAIT := 180
const PP_FANG2_WAIT_RAND := 240
## #165: balanceo cos * 10 y sin * 40 de las anclas.
const PP_FANG2_SWING_X := 10
const PP_FANG2_SWING_Y := 40
## #166: + 2 grados (C) y + 0,5 (D, en medios grados) por tick.
const PP_FANG2_SWING_STEP := 2
const PP_FANG2_LIFT_STEP_HALF := 1
## #166: la navecilla flota cos(C) * 2, C + 2.
const PP_FANG2_PILOT_BOB := 2
const PP_FANG2_PILOT_STEP := 2
## #167 / #168: A hasta 3 (en quintos); se borra 100 px sobre la vista.
const PP_FANG2_PILOT_MAX5 := 15
const PP_FANG2_PILOT_GONE_ABOVE := 100
## #169-#172 / #178: a los 60 ticks salta con A = -4 hasta 2; las anclas, 2 A.
const PP_FANG2_EMERGE_DELAY := 60
const PP_FANG2_JUMP_SPEED5 := -20
const PP_FANG2_JUMP_END5 := 10
const PP_FANG2_CLAW_JUMP_SCALE := 2
## #174 / #175: con C > 120 vuelve a 1 px por tick.
const PP_FANG2_SINK_AFTER := 120
## #181 / #182: apertura E (0..50, de 2 en 2) con la cuenta > 60.
const PP_FANG2_OPEN_MAX := 50
const PP_FANG2_OPEN_STEP := 2
const PP_FANG2_OPEN_AFTER := 60
## #184-#187: con I > 30 dispara y retrocede G = 2 .. -2 (en quintos).
const PP_FANG2_CHARGE := 30
const PP_FANG2_RECOIL5 := 10
## #185: la bala nace en (0, -28) de la pinza.
const PP_FANG2_SHOT_DY := -28
## #185 / #194 / #201 / #202: balas 'crab bullet' y 'crab bullet 2' (movimiento
## Ball #4 del .mfa, dir 8 arriba y luego 24 abajo, velocidad 60 -> 60/8 =
## 7,5 px/tick = 0x780 subpíxeles).
const PP_FANG2_SHOT_SPEED := 0x780
## #201 / #202: cae 400 px sobre la vista, en x = jefe - 100 + azar(3) * 100.
const PP_FANG2_SHOT_TURN_ABOVE := 400
const PP_FANG2_DROP_STEP := 100
const PP_FANG2_DROP_SLOTS := 3
## #203 / #204 (Player_Others M = 30) y #171.
const PP_FANG2_SHAKE_TICKS := 30
## #2511 / #2513: tres 'Explosion 2', speed 5 + azar(15), A = -(25 + azar(20)),
## y += A / 4, fuera 15 px bajo la vista.
const PP_FANG2_WAVE_COUNT := 3
const PP_FANG2_WAVE_SPEED_BASE := 5
const PP_FANG2_WAVE_SPEED_RAND := 15
const PP_FANG2_WAVE_VY_BASE := 25
const PP_FANG2_WAVE_VY_RAND := 20
const PP_FANG2_WAVE_VY_DIV := 4
const PP_FANG2_WAVE_BOTTOM_MARGIN := 15
## ESTIMADO: speed n de Fusion como n / 8 px/tick (subpíxeles).
const PP_FANG2_SPEED_UNIT := 0x20
## #199 / #200: chispa en la bala +- azar(32) - 16.
const PP_FANG2_SPARK_SPREAD := 32
## 'Active 73' / '75' / '80', anim 4: 9 cuadros a velocidad 50.
const PP_FANG2_SPARK_TICKS := 18
const PP_FANG2_SPARK_ANIM := 4
## Medio lado del primer cuadro (31 px en 73 / 75; 22 px en 80).
const PP_FANG2_SPARK_HALF := 15
const PP_FANG2_WAVE_HALF := 10
const PP_FANG2_SPARK_HANDLES := {"shot_l": 1274, "shot_r": 1646, "wave": 1655}
## 'Active 21': imagen 5519 (100 x 87, hotspot 50, 43).
const PP_FANG2_BODY_W := 100
const PP_FANG2_BODY_H := 87
const PP_FANG2_BODY_HOT_X := 50
const PP_FANG2_BODY_HOT_Y := 43
## #212-#215: en el suelo vx * -0,9; en el aire vy = min(-vy, -6) y vx = +- 3.
const PP_FANG2_BOUNCE_GROUND_TENTHS := 9
const PP_FANG2_BOUNCE_Y := -0x600
const PP_FANG2_BOUNCE_X := 0x300
const PP_FANG2_SOUND_HIT := "2c"
const PP_FANG2_SOUND_IMPACT := "Impact1"
const PP_FANG2_SOUND_SHOT := "Shoot1"
const PP_FANG2_SOUND_BOOM := "39lo"
## #224-#226: música del jefe (canal 20, volumen 95); la del nivel se funde.
const PP_FANG2_MUSIC := "Fang Boss 2"
const PP_FANG2_MUSIC_VOLUME := 95
## #219-#223: 'every' en ms: el primero para 2c y crabexplode; los demás, en el
## orden de PP_FANG2_BLASTS, para Effects_Explosion01 (#222, #220, #221).
const PP_FANG2_EVERY_MS := [110, 200, 370, 410]
const PP_FANG2_BLASTS := [Vector2i(0, 0), Vector2i(1, -24), Vector2i(7, -26)]
const PP_FANG2_BURST_W := 64
const PP_FANG2_BURST_H := 48
## #227 (Q == 80, destello) y #228 (Q == 120, restos).
const PP_FANG2_DEFEAT_FLASH := 80
const PP_FANG2_DEFEAT_END := 120
## #228: [handle, dx, dy] de 'bossmash 6', '7' y '8'.
## [handle, pieza padre (PP_FANG2_HANDLE_*), dx, dy] desde el hotspot del padre.
const PP_FANG2_CHUNKS := [[1681, 1619, 22, -40], [1681, 1614, -21, -32], [1685, 1572, -17, -39],
	[1685, 1689, 19, -44], [1688, 1619, 4, -6], [1688, 1614, -8, -7]]
## #269: al caer contra terreno con B > 2 (vy5 > 10), 'bossmash 7' (1685,
## 48x40, hotspot 24,20) se parte en 'bossmash 9' (1612) y 'bossmash 10' (1616)
## con explosión, sonido '39lo' y sacudida de 15 ticks.
const PP_FANG2_CHUNK_7_HANDLE := 1685
const PP_FANG2_CHUNK_7_BOTTOM_DY := 20
const PP_FANG2_CHUNK_SPLIT_VY5 := 10
const PP_FANG2_CHUNK_SPLIT_SHAKE := 15
const PP_FANG2_CHUNK_7_SPLIT := [[1612, -5, 4], [1616, 7, -12]]
## #253 / #254: speed 2 + azar(7), B = -(3 + azar(8)), + 0,2 por tick.
const PP_FANG2_CHUNK_SPEED_BASE := 2
const PP_FANG2_CHUNK_SPEED_RAND := 7
const PP_FANG2_CHUNK_VY_BASE := 3
const PP_FANG2_CHUNK_VY_RAND := 8
const PP_FANG2_CHUNK_BOTTOM_MARGIN := 500
## #261: ángulo + 3 por tick.
const PP_FANG2_CHUNK_SPIN := 3
## #165 / #166: handles de los brazos y posición respecto a su ancla (ESTIMADO:
## el volcado no dice el objeto padre de Pos).
const PP_FANG2_HANDLE_LCLAW_L := 1572
const PP_FANG2_HANDLE_LCLAW_R := 1619
const PP_FANG2_HANDLE_RCLAW_L := 1614
const PP_FANG2_HANDLE_RCLAW_R := 1689
const PP_FANG2_JAW_OFFSET := Vector2i(-3, -6)
## #143: las bolas de metal 'Active 72' / '81' cuelgan de LclawR en (9, 39) y de
## RclawL en (-9, 39), sin girar con la pieza.
const PP_FANG2_HANDLE_BALLS := [1585, 1640]
const PP_FANG2_BALL_OFFSET := Vector2i(9, 39)
## A612 (solo dibujo): número de instancia del .mfa de cada pieza, que la pone
## entre el decorado de su capa. #143 manda las bolas al fondo (código 58).
const PP_FANG2_DRAW_BALL := 0
const PP_FANG2_DRAW_BODY := 1391
const PP_FANG2_DRAW_LCLAW_L := 1392
const PP_FANG2_DRAW_RCLAW_R := 1393
const PP_FANG2_DRAW_RCLAW_L := 1394
const PP_FANG2_DRAW_LCLAW_R := 1395
## A610: la entrada a la vista. Las pinzas suben desde debajo de la vista y la
## navecilla baja desde encima, a ENTRY_SPEED px por tick y con ENTRY_MARGIN de
## sobra para el alto de su imagen.
const PP_FANG2_ENTRY_SPEED := 4
const PP_FANG2_ENTRY_MARGIN := 64
## A611 (solo cámara y dibujo): en la pelea la vista sube hasta que su borde de
## abajo queda CUT_MARGIN px por encima de lo más alto a lo que llega el borde del
## casco y del borde de las pinzas en reposo, así ninguno se ve flotando (cubre la
## sacudida). CLAW_TOP / CLAW_BOTTOM: px de la imagen de una pinza por encima y por
## debajo de su ancla.
const PP_FANG2_CUT_MARGIN := 4
const PP_FANG2_CLAW_TOP := 72
const PP_FANG2_CLAW_BOTTOM := 14
## Pared de hielo de la ruta obligatoria (a celdas enteras): camino de arriba y
## principal, antes del jefe (A613), y túnel de abajo.
const PP_FANG2_WALLS := [Rect2i(20704, 0, 256, 4224), Rect2i(21344, 5056, 48, 224)]
## Por encima de esta Y no se pasa la pared (trepando se saldría del mapa).
const PP_FANG2_WALL_TOP_GUARD := 96
## A613: el suelo que falta junto a la pared, por donde se baja a la arena.
const PP_FANG2_HOLE := Rect2i(20576, 4208, 128, 192)
## El segundo tablón de arriba (20597,4005) tampoco está: quien llega por ahí
## cae al mismo hueco.
const PP_FANG2_UPPER_HOLE := Rect2i(20608, 4000, 96, 32)
## El hueco con puentecito a la derecha de la arena, y las celdas que impiden
## salir por él desde abajo antes de vencer.
const PP_FANG2_BRIDGE_AREA := Rect2i(21246, 4200, 98, 200)
const PP_FANG2_BRIDGE_SEAL := Rect2i(21232, 4288, 112, 16)
## Dónde está el resorte rojo de la arena.
const PP_FANG2_ARENA_SPRING_AREA := Rect2i(21246, 4600, 98, 190)
## A613: tablones de bajada. Sus celdas se copian de las del tablón de los anillos
## ('Backdrop 3' en 20578,4726); cada desplazamiento es múltiplo de TILE_SIZE.
const PP_FANG2_STEP_TEMPLATE := Rect2i(20576, 4720, 144, 32)
const PP_FANG2_STEP_OFFSETS := [Vector2i(-96, -192), Vector2i(64, -96)]
## A613, solo dibujo. 'draw_order' del decorado que se quita mientras la ruta
## está cerrada: la pieza de suelo del hueco y su árbol, el tablón de arriba y
## sus cristales, y el bucle que la pared taparía a medias.
const PP_FANG2_HIDDEN_DECOR := [638, 503, 1351, 1352, 1340, 1341, 1342, 2238, 2239, 2406]
## Columnas de hielo ('Backdrop object 1', 128 x 174), solapadas como en el nivel:
## [x, y de la más baja, y de la más alta, capa del layout].
const PP_FANG2_ICE_IMAGE := 2857
const PP_FANG2_ICE_STEP := 117
const PP_FANG2_ICE_COLUMNS := [[20703, 4223, -200, 1], [20831, 4223, -200, 1],
	[20751, 4106, -200, 3], [20879, 4106, -200, 3], [21344, 5117, 5000, 1]]
## Remate del borde del hueco: la punta redonda de nieve ('Backdrop', img 2877)
## con la que el nivel termina sus suelos. [imagen, x, y, capa].
const PP_FANG2_HOLE_CAPS := [[2877, 20575, 4223, 1]]
## Dónde está el monitor de zapatillas que la pared deja flotando (20693,3970).
const PP_FANG2_MONITOR_AREA := Rect2i(20660, 3940, 72, 64)
## Tablones y sus cristales: [imagen, x, y, capa], esquina superior izquierda.
const PP_FANG2_STEP_DECOR := [[2855, 20482, 4534, 1], [2875, 20494, 4495, 1],
	[2855, 20642, 4630, 1], [2875, 20692, 4594, 1]]
## Resorte rojo de vuelta, sobre la cuesta del pozo izquierdo (suelo en y 5444) y
## justo a la izquierda del borde de la arena (x 20758).
const PP_FANG2_RETURN_SPRING := Vector2i(20742, 5436)
## Su fuerza: sube hasta pasar el suelo de la arena (y 4780), 665 px más arriba.
const PP_FANG2_RETURN_FORCE := -0x1200
## Estallidos al romperse la pared: camino principal y túnel.
const PP_FANG2_WALL_BLASTS := [Vector2i(20730, 4040), Vector2i(20730, 4110),
	Vector2i(20730, 4180), Vector2i(21368, 5100), Vector2i(21368, 5180), Vector2i(21368, 5250)]

# --- Peak Panic: Eggman del Acto 1 y ciclón (A395; A1 #2146-#2227) ------------
const PP_EGG_HITS := 6  # #2148
const PP_EGG_LEVEL_MUSIC_VOLUME := 70  # volumen del nivel; se funde (#2146)
const PP_EGG_MUSIC_FADE_STEP := 1  # #2146
const PP_EGG_MUSIC_BOSS := "boss"  # #2147
const PP_EGG_MUSIC_BOSS_VOLUME := 70  # #2147
const PP_EGG_SOUND_HIT := "2c"  # #2202, #2220
const PP_EGG_SOUND_BOOM := "39lo"  # #2223
const PP_EGG_DESCENT := 140  # #2174
const PP_EGG_FIGHT_DELAY := 60  # #2178
const PP_EGG_BOB := 3  # #2175
const PP_EGG_BOB_STEP := 2  # #2176
const PP_EGG_SWING := 20  # #2175: cos(K) * 20
## X en veinteavos de píxel: paso de 0,05 y tope de 2 px/tick (#2181, #2182).
const PP_EGG_X_UNIT := 20
const PP_EGG_X_ACCEL := 1
const PP_EGG_X_MAX := 40
## Esferas (#2150, #2183-#2199). Ángulos y velocidad en décimas de grado.
const PP_EGG_ANGLE_TENTHS := 10
const PP_EGG_ORB_RADIUS_Y := 42
const PP_EGG_ORB_RADIUS_X := 50
const PP_EGG_ORB_RADIUS_X_MIN := 32  # #2199
const PP_EGG_ORB_SPEED_START := 20  # #2150, #2186
const PP_EGG_ORB_SPEED_CRUISE := 60  # #2184
const PP_EGG_ORB_SPEED_MAX := 100  # #2183
const PP_EGG_ORB_SIZE := Vector2i(32, 32)  # imagen 2941, también la del ciclón
const PP_EGG_ORB_HOT := Vector2i(16, 16)
## Contador del ciclo Q (#2184-#2193).
const PP_EGG_CYCLE_SHIELD_FROM := 120  # #2184, #2209
const PP_EGG_CYCLE_DROP_FROM := 200  # #2189, #2190
const PP_EGG_CYCLE_SWING_FROM := 220  # #2191
const PP_EGG_CYCLE_OPEN := 500  # #2186, #2192
const PP_EGG_CYCLE_END := 600  # #2193
const PP_EGG_DROP := 32  # #2190, #2196
## Ataque del ciclón, ticks W (#2197-#2201).
const PP_EGG_SUMMON_DROP := 84  # #2198
const PP_EGG_SUMMON_CYCLONE := 140  # #2200
const PP_EGG_SUMMON_END := 180  # #2201
## Rebotes (#2202-#2211), en subpíxeles/tick.
const PP_EGG_BOUNCE_X := 0x400
const PP_EGG_BOUNCE_UP := -0x500
const PP_EGG_BOUNCE_SIDE_Y := -0x200
const PP_EGG_BOUNCE_DOWN := 0x400
const PP_EGG_HIT_INVULN := 40  # #2202
const PP_EGG_ANIM_NORMAL := 0  # #2217
const PP_EGG_ANIM_HURT := 1  # #2216
## Derrota (#2220-#2227).
const PP_EGG_TIMER_SHORT_MS := 110
const PP_EGG_TIMER_LONG_MS := 200
const PP_EGG_TIMER_PER_TICK := 1000
const PP_EGG_TICKS_PER_SECOND := 60
const PP_EGG_DEFEAT_FLASH := 80  # #2223
const PP_EGG_DEFEAT_ESCAPE := 120  # #2224
const PP_EGG_DEFEAT_SIGN := 160  # #2225
const PP_EGG_EXPLOSION_AREA := Vector2i(64, 48)  # #2226
const PP_EGG_EXPLOSION_DY := 15  # #2226
## Ciclón (#2154-#2167, #2200).
const PP_CYCLONE_DY := 100  # #2200
const PP_CYCLONE_GROW_END := 60  # #2154
const PP_CYCLONE_GROW_STEP := 2  # #2154
const PP_CYCLONE_LIFE := 160  # #2160
const PP_CYCLONE_CHASE_FROM := 50  # #2162
const PP_CYCLONE_SPEED := 1  # #2162
const PP_CYCLONE_CATCH_FROM := 20  # #2164
const PP_CYCLONE_LAUNCH := -0x400  # #2164
const PP_CYCLONE_BREAK_A := 30  # #2165
const PP_CYCLONE_BREAK_B := 60  # #2165
const PP_CYCLONE_BREAK_SNOW := 30  # #2165
const PP_CYCLONE_DUST_FROM := 25  # #2161
const PP_CYCLONE_DUST_MS := 70  # #2161
const PP_CYCLONE_DUST_DIR_MIN := 4  # #2161: máscara 8176 = direcciones 4..12
const PP_CYCLONE_DUST_DIRS := 9
const PP_CYCLONE_DUST_LIFE := 56  # ESTIMADO: 10 fotogramas a velocidad 18
## Nieve del ciclón ('Snow 2', #2155-#2159).
const PP_SNOW_SIZE_RAND := 50
const PP_SNOW_SIZE_BASE := 5
const PP_SNOW_REACH_RAND := 10
const PP_SNOW_REACH_SCALE := 0.8
const PP_SNOW_TURN_BASE := 4
const PP_SNOW_TURN_DIV := 3
const PP_SNOW_LIFE_BASE := 50
const PP_SNOW_LIFE_RAND := 120
const PP_SNOW_ANIMS := 3
const PP_SNOW_RISE_HALVES := 1  # #2157: 0,5 px/tick
const PP_SNOW_SHRINK_TENTHS := 6  # #2157: 0,6/tick

# --- Peak Panic Acto 2: Eggman con péndulo (A398; #2343-#2394 y #269-#274) ----
const PP_PEND_HITS := 8                      # #2344: O = 8
const PP_PEND_HIT_INVULN := 40               # #2360-#2364: N = 40
const PP_PEND_PHASE_1_HITS := 6              # #2390: T = 1 con O < 6
const PP_PEND_PHASE_2_HITS := 3              # #2389: T = 2 con O < 3
const PP_PEND_MUSIC_BOSS := "boss"           # #2343
const PP_PEND_MUSIC_BOSS_VOLUME := 70
const PP_PEND_DESCENT := 180                 # #2355: D < 180
const PP_PEND_BASE_DY := -20                 # #2356: - cos(K) * 20, K = 0
const PP_PEND_BOB := 3                       # #2356: sin(C) * 3
const PP_PEND_BOB_STEP := 2                  # #2357: C += 2
const PP_PEND_SWAY_TENTHS := 2000            # #2344: S = 200
const PP_PEND_SWAY_MIN_TENTHS := 1300        # #2391: S > 130
const PP_PEND_SWAY_SHRINK_TENTHS := 2        # #2391: S -= 0,2
const PP_PEND_SWAY_HALF_DEGREES := 720       # #2353: I = (I + 0,5) mod 360
const PP_PEND_PHASE_1_Y := 4650              # #2393
const PP_PEND_PHASE_2_Y := 4920              # #2392
const PP_PEND_VIEW_RISE := 32                # Port: la nave entera en la vista (A458)
const PP_PEND_SWING_DEGREES := 90            # #2347: θ = cos(a) * 90
const PP_PEND_ROCK_RADIUS := 70            # #2347-#2349
const PP_PEND_CHAIN_RADII: Array[int] = [18, 32]
const PP_PEND_PIVOT_DY := 20                 # #2347 / #2348
const PP_PEND_PIVOT_DY_PHASE_2 := 15         # #2349
const PP_PEND_ROCK_SIZE := Vector2i(58, 55)  # imagen 3282
const PP_PEND_ROCK_HOT := Vector2i(29, 27)
const PP_PEND_BODY_SIZE := Vector2i(60, 98)  # imágenes 7721 / 7735
const PP_PEND_BODY_HOT_RIGHT := Vector2i(33, 77)
const PP_PEND_BODY_HOT_LEFT := Vector2i(26, 77)
const PP_PEND_BOUNCE_HEAD_Y := 0x400         # #2360: vy = 4
const PP_PEND_BOUNCE_SIDE_X := 0x400         # #2362 / #2363: vx = -4 / 4
const PP_PEND_BOUNCE_SIDE_Y := -0x200        # #2362 / #2363: vy = -2
const PP_PEND_BOUNCE_UP_Y := -0x500          # #2361 / #2364: vy = -5
const PP_PEND_SOUND_HIT := "2c"
const PP_PEND_SOUND_BOOM := "39lo"
# Restos (#253-#255, #266, #269-#274). Posición y velocidad en décimas y octavos.
const PP_PEND_DEBRIS_VY_BASE := 30           # #253: B = -3 - Random(8)
const PP_PEND_DEBRIS_VY_RAND := 8
const PP_PEND_DEBRIS_GRAVITY := 2            # #254: B += 0,2
const PP_PEND_DEBRIS_BREAK_VY := 20          # #270-#274: B > 2
const PP_PEND_DEBRIS_SPEED_BASE := 2         # #253: velocidad 2 + Random(7)
const PP_PEND_DEBRIS_SPEED_RAND := 7
const PP_PEND_DEBRIS_PLATE_SPEED := 1        # #2353: 'bossmash 2' a velocidad 1
const PP_PEND_DEBRIS_SPEED_DIV := 8          # px por tick = velocidad / 8
const PP_PEND_DEBRIS_SPIN := 3               # #248-#251, #263-#267: ángulo + 3
const PP_PEND_DEBRIS_GONE_MARGIN := 500      # #255
const PP_PEND_DEBRIS_FLAG_Y: Array[int] = [4450, 4769, 5029]  # #270-#272: banderas 21-23
const PP_PEND_DEBRIS_CORE_OFFSET := Vector2i(1, 14)   # #241: 'bossmash 2'
const PP_PEND_DEBRIS_HULL_OFFSET := Vector2i(1, 31)   # #241: 'bossmash1'
const PP_PEND_DEBRIS_HULL_SIZE := Vector2i(54, 43)    # imagen 5324
const PP_PEND_DEBRIS_HULL_HOT := Vector2i(27, 15)
const PP_PEND_SHAKE_TICKS := 15              # #270-#274: Player_Others M = 15
const PP_PEND_SHAKE_RAND := 9                # como la sacudida de Fang (#2322)
const PP_PEND_SHAKE_OFFSET := 4
# Derrota (#2380-#2387, #2394). Relojes en ms de Fusion.
const PP_PEND_TIMER_SHORT_MS := 110          # #2382 / #2384
const PP_PEND_TIMER_LONG_MS := 200           # #2383
const PP_PEND_DEFEAT_FLASH := 80             # #2385: P == 80
const PP_PEND_DEFEAT_ESCAPE := 120           # #2386: P == 120
const PP_PEND_EXPLOSION_RAND := Vector2i(64, 48)  # #2394
const PP_PEND_EXPLOSION_DY := 3

# --- Peak Panic Acto 1: pinchos oscilantes (A389; A1 #53, #61-#64) ---

## Imagen 4238: 60 x 32, hotspot (29, 0); centro = hotspot + (1, 16).
const OSCILLATING_SPIKES_IMAGE_WIDTH := 60
const OSCILLATING_SPIKES_IMAGE_HEIGHT := 32
const OSCILLATING_SPIKES_HOTSPOT_X := 29
const OSCILLATING_SPIKES_HOTSPOT_Y := 0
const OSCILLATING_SPIKES_CENTER_OFFSET_X := 1
## #61: B = (B + paso) mod 360; Y = A +- Cos(B) * 48.
const OSCILLATING_SPIKES_AMPLITUDE := 48
const OSCILLATING_SPIKES_ANGLE_MOD := 360
const OSCILLATING_SPIKES_STEP := 1
const OSCILLATING_SPIKES_STEP_FAST := 2

# --- A443: cintas, ruedas que lanzan y suelo que se atraviesa por ángulo ------

## Cintas (A1 #1428-#1429; A2 #1603-#1606): [ancho, alto, hotspot x, hotspot y,
## empuje en px/tick (+ derecha)]. 'ConveyerRight 3' (calificador 15) no empuja.
const CONVEYOR_SPECS := {
	"ConveyerRight": [128, 32, 0, 0, 2],
	"ConveyerLeft": [128, 32, 0, 0, -2],
	"Conveyerrightsmall": [196, 32, -60, 0, 2],
	"ConveyerLeft 2": [196, 32, -60, 0, -2],
	"ConveyerRight 3": [539, 12, 269, 6, 0],
}
const CONVEYOR_ONE_WAY_NAME := "ConveyerRight 3"

## Ruedas (116 x 116, hotspot en el centro). ESTIMADO: la máscara es un disco.
const SPIN_WHEEL_RADIUS := 58
## Enfriamiento B tras lanzar (A1 #103, #110-#111).
const SPIN_WHEEL_COOLDOWN_TICKS := 20
## Lanzamientos en el orden de los eventos: [sensores que tocan, exige vy >= 0,
## vx, vy] en px/tick. La primera fila que se cumple gana.
## 'spinwheelleft' (A1 #103-#109; A2 #41-#47).
const SPIN_WHEEL_LEFT_LAUNCHES := [
	[["bottom", "right_edge"], true, -7, 5],
	[["bottom", "left_edge"], true, -5, -8],
	[["bottom"], true, -8, -2],
	[["left"], false, -2, -11],
	[["top", "right"], false, 3, 5],
	[["top"], false, 7, 0],
	[["left", "top"], false, 3, -8],
]
## 'spinwheelright' (A1 #112-#118; A2 #50-#56).
const SPIN_WHEEL_RIGHT_LAUNCHES := [
	[["bottom", "right_edge"], true, 5, -8],
	[["bottom", "left_edge"], true, 7, 5],
	[["bottom"], true, 8, -2],
	[["right"], false, 2, -11],
	[["top", "right"], false, -3, -8],
	[["top"], false, -7, 0],
	[["left", "top"], false, -3, 5],
]
const SPIN_WHEEL_SOUND := "Launched"
## Aceleradores 'spinwheelright 2' / 'spinwheelrleft 2' (A2 #59-#63), px/tick:
## velocidad mínima, umbral del impulso e impulso (una vez por contacto).
const SPIN_WHEEL_BOOST_MIN_SPEED := 10
const SPIN_WHEEL_BOOST_ABOVE := 8
const SPIN_WHEEL_BOOST_ADD := 4
## ESTIMADO: sensores del jugador (no están en el layout). BottomBig a los pies,
## esquinas de los pies, LeftBig / RightBig a (±12, -2) y TopBig 11x11 en (0, -13).
const SPIN_WHEEL_BOTTOM_HALF := Vector2i(8, 2)
const SPIN_WHEEL_EDGE_HALF := 1
const SPIN_WHEEL_SIDE_OFFSET := Vector2i(12, -2)
const SPIN_WHEEL_SIDE_HALF := Vector2i(2, 8)

## Suelo que se atraviesa: [ancho, alto, hotspot x, hotspot y, Y de la superficie
## en el borde izquierdo, en el derecho], desde la esquina de la imagen.
const ANGLE_GROUND_SPECS := {
	"anglethroughground": [128, 129, 82, 167, 33, 0],
	"Active 69": [128, 96, 0, 0, 0, 0],
}
## 'Active 69' solo tiene eventos en este acto (A1 #91-#92).
const ANGLE_GROUND_SLOPE_NAME := "Active 69"
const ANGLE_GROUND_SLOPE_ACT := 1
## ESTIMADO: grosor del tablón, para solapes y relleno bajo la superficie.
const ANGLE_GROUND_THICKNESS := 12

# --- Toboganes, chorros, agua al tocar y ascensor de agua (A444) ---

## Cajas relativas al hotspot: 'Rushing water' (164 x 92, hotspot 0,0) y
## 'Rushing water 2' (hotspot 163,0).
const SLIDE_RIGHT_BOX := Rect2i(0, 0, 164, 92)
const SLIDE_LEFT_BOX := Rect2i(-163, 0, 164, 92)
## A470: como OilSlides de Sonic 2 y la arena de Sandopolis, gsp va hacia 8
## px/tick y izquierda/derecha no responden 5 ticks al salir. La aceleración es
## la del original (A1 #1614/#1615, A2 #1791/#1792: 0,42).
const SLIDE_ACCEL := 108
const SLIDE_PUSH_SPEED := 0x800
const SLIDE_MOVE_LOCK := 5
## 'Active 55' (23 x 20, hotspot -4,-6). A1 #87, A2 #92: vy = -5.
const UPDRAFT_BOX := Rect2i(4, 6, 23, 20)
const UPDRAFT_YSP := -0x500
## 'waterrise' (49 x 96, hotspot 24,0). A1 #1604, #5: al tocarla en el Acto 1
## (frame 13) el agua sube 1 px/tick hasta 1200.
const TOUCH_WATER_BOX := Rect2i(-24, 0, 49, 96)
const TOUCH_WATER_FRAME := 13
const TOUCH_WATER_Y := 1200
const TOUCH_WATER_SPEED := 1
## 'liftchamber' (117 x 23, hotspot 0,0). A2 #7: sube 1 px/tick con el agua
## hasta el nivel 739, mientras el jugador tenga x < 10800.
const LIFT_CHAMBER_HALF_W := 58
const LIFT_CHAMBER_HALF_H := 11
const LIFT_CHAMBER_WATER_Y := 739
const LIFT_CHAMBER_STOP_X := 10800
const LIFT_CHAMBER_SPEED := 1
## Polvo Effects_Dust01 al solapar el ascensor con una barra sobre el agua (A2 #190-#191).
const LIFT_DUST_SPEED := 15
const LIFT_DUST_DIR_MIN := 5
const LIFT_DUST_DIR_COUNT := 7
## Fusion divide el círculo en 32 direcciones (0 = derecha, antihorario).
const FUSION_DIR_STEP_DEG := 11.25
## A2 #6, #8, #291, #2119: la vista sube con el ascensor, de 2 en 2 px hasta 60,
## mientras la esquina superior de este siga por debajo de y = 780.
const LIFT_VIEW_STEP := 2
const LIFT_VIEW_MAX := 60
const LIFT_VIEW_TOP_Y := 780
const LIFT_DUST_MAX_AGE := 55
const LIFT_DUST_FALLBACK_HALF := 32

# --- Badniks: mono, pez saltarín y pez nadador (A449) ---

## Rebote común al destruir estos badniks (A1 #1757-#1759, #2374-#2403):
## bajo el agua suma H * 2 px/tick; con las hélices de Tails fija vy = 3 px/tick.
const BADNIK_WATER_BOUNCE_ADD := 0x200
const BADNIK_TAILS_BOUNCE_Y := 0x300

## 'monkeypos' / 'monkeytits' (A1 #1740-#1760; A2 #1863-#1883).
const MONKEY_PHASE_STEP_AIR := 2
const MONKEY_PHASE_STEP_WATER := 1
const MONKEY_SWING_MAX_DEG := 80.0
const MONKEY_BODY_RADIUS := 60.0
const MONKEY_ARM_OFFSET_X := 10.0
const MONKEY_ARM_RADII := [50.0, 30.0, 15.0]
const MONKEY_RANGE_X := 230
const MONKEY_RANGE_Y := 180
const MONKEY_STRETCH_RANGE_X := 90
const MONKEY_STRETCH_RANGE_Y := 180
const MONKEY_STRETCH_DELAY := 80
const MONKEY_STRETCH_MIN := 1.0
const MONKEY_STRETCH_MAX := 1.7
const MONKEY_STRETCH_STEP_AIR := 0.05
const MONKEY_STRETCH_STEP_WATER := 0.02
## Caja de choque de 'monkeytits' (25 x 37, hotspot [13, 20] der. / [11, 20] izq.).
const MONKEY_BODY_W := 25
const MONKEY_BODY_H := 37
const MONKEY_BODY_HOT_X_RIGHT := 13
const MONKEY_BODY_HOT_X_LEFT := 11
const MONKEY_BODY_HOT_Y := 20
## 6 restos 'bossexplod 3' (Qualifier:52, A1 #172-#174, A2 #338-#340).
const MONKEY_DEBRIS_COUNT := 6
const MONKEY_DEBRIS_VX_MIN := 2.0
const MONKEY_DEBRIS_VX_RAND := 7
const MONKEY_DEBRIS_VY_MIN := -3.0
const MONKEY_DEBRIS_VY_RAND := 8
const MONKEY_DEBRIS_GRAVITY := 0.2
const MONKEY_DEBRIS_SPIN_DEG := 3.0 # ESTIMADO: giro común de bossexplod en la guía
const MONKEY_DEBRIS_DESPAWN_MARGIN := 50

## 'FishSpawn' y pez saltarín 'Active object 28' (A1 #2372-#2388; A2 #2572-#2587).
const FISH_SPAWN_RANGE_X := 200
const FISH_SPAWN_RANGE_Y := 200
const FISH_SPAWN_TICK := 100
const FISH_SPAWN_PERIOD_END := 200
const JUMPING_FISH_INIT_VY := -9.0
const JUMPING_FISH_GRAVITY := 0.2
const JUMPING_FISH_SPIN_VY := -2.0
const JUMPING_FISH_SPIN_STEP_DEG := -15.0
const JUMPING_FISH_SPIN_MIN_DEG := -540.0
const JUMPING_FISH_DESPAWN_MARGIN := 20
## Caja de choque de 'Active object 28' (30 x 32, hotspot [16, 16]).
const JUMPING_FISH_W := 30
const JUMPING_FISH_H := 32
const JUMPING_FISH_HOT_X := 16
const JUMPING_FISH_HOT_Y := 16

## Pez nadador 'Active object 29' (A1 #2373, #2387-#2403; A2 #2573, #2586-#2602).
const SWIMMING_FISH_AMP_INIT := 60.0
const SWIMMING_FISH_AMP_MAX := 100.0
const SWIMMING_FISH_AMP_STEP := 0.2
const SWIMMING_FISH_SPEED_INIT := 1.0
const SWIMMING_FISH_SPEED_MAX := 5.0
const SWIMMING_FISH_SPEED_STEP := 0.2
const SWIMMING_FISH_BOB_STEP_DEG := 2.0
const SWIMMING_FISH_BOB_AMP := 3.0
const SWIMMING_FISH_ALERT_X := 60
const SWIMMING_FISH_ALERT_Y := 80
const SWIMMING_FISH_CHASE_Y_STEP := 1.0
const SWIMMING_FISH_BUBBLE_PERIOD := 4 # ESTIMADO: every 60 ms a 60 Hz
const SWIMMING_FISH_BUBBLE_RANGE_X := 130
const SWIMMING_FISH_BUBBLE_RANGE_Y := 120
const SWIMMING_FISH_BUBBLE_LIMIT := 100
const SWIMMING_FISH_BUBBLE_LEFT_OFF := Vector2i(14, -1)
const SWIMMING_FISH_BUBBLE_RIGHT_OFF := Vector2i(-15, 2)
const SWIMMING_FISH_BUBBLE_RISE := 1 # ESTIMADO: subida de Bubble Small
## Caja de choque de 'Active object 29' (32 x 30, hotspot [16, 15] der. / [15, 15] izq.).
const SWIMMING_FISH_W := 32
const SWIMMING_FISH_H := 30
const SWIMMING_FISH_HOT_X_RIGHT := 16
const SWIMMING_FISH_HOT_X_LEFT := 15
const SWIMMING_FISH_HOT_Y := 15

# --- Vuelo libre de bonus (A465; guía docs/eventos/bonus-stages.md, §2, §3 y §5) ---
# Eventos: "B1 #n" = primer frame de bonus (ev44.txt).
#
# La velocidad de este vuelo va en CENTÉSIMAS de px/tick, no en subpíxeles: el
# rozamiento del original (0.05) no es un entero de 1/256 y los umbrales v > 2
# y v > 4 tienen que caer exactos. La posición sí va en subpíxeles.

# §3, jugador en vuelo.
# Objeto invisible Player del .mfa (handle 383, imagen 252): 28x28, hotspot (14, 14).
# B1 #30, #69, #79 comparan la caja de este objeto contra aros, orbes y peligros.
const BONUS_PLAYER_BOX := Rect2i(-14, -14, 28, 28)
const BONUS_FLIGHT_SPEED_UNIT := 100              # unidades de velocidad por px/tick
const BONUS_FLIGHT_START_SPEED := 300             # B1 #25: 3 px/tick
const BONUS_FLIGHT_START_ANGLE_DEG := 0           # B1 #8, #9, #24: derecha
const BONUS_FLIGHT_INTRO_TICKS := 240             # B1 #279, #280: 4000 ms sin control
const BONUS_FLIGHT_TURN_BASE_DEG := 2             # B1 #174-#176: 2 + v/3 grados
const BONUS_FLIGHT_TURN_SPEED_DIVISOR := 3        # B1 #174-#176
const BONUS_FLIGHT_BRAKE := 5                     # B1 #183: -0.05 con abajo
const BONUS_FLIGHT_BRAKE_MIN_SPEED := 200         # B1 #183: solo con v > 2
const BONUS_FLIGHT_FRICTION := 5                  # B1 #184: -0.05
const BONUS_FLIGHT_FRICTION_MIN_SPEED := 400      # B1 #184: solo con v > 4
const BONUS_FLIGHT_BOOST_THRESHOLD := 400         # B1 #177-#182: si v >= 4...
const BONUS_FLIGHT_BOOST_SPEED := 600             # ...v = 6
const BONUS_FLIGHT_BOOST_ADD := 300               # si no, v += 3
# §3, rumbo (B1 #41-#48).
const BONUS_FLIGHT_HEADING_LOW_DEG := 60          # B1 #41-#45: horizontal si a < 60...
const BONUS_FLIGHT_HEADING_HIGH_DEG := 300        # ...a > 300...
const BONUS_FLIGHT_HEADING_BACK_MIN_DEG := 120    # ...o 120 < a < 240
const BONUS_FLIGHT_HEADING_BACK_MAX_DEG := 240
const BONUS_FLIGHT_SIGN_RIGHT_DEG := 90           # B1 #46-#48: +1 si a < 90 o a > 270
const BONUS_FLIGHT_SIGN_LEFT_DEG := 270           # B1 #46-#48: -1 si 90 < a < 270
# §3, cámara propia del vuelo.
const BONUS_CAMERA_LEAD_MAX_PX := 50              # B1 #56-#61, #1996
const BONUS_CAMERA_LEAD_STEP_PX := 1              # B1 #56-#61
const BONUS_CAMERA_LEAD_MIN_SPEED := 300          # B1 #56-#61: solo con v > 3
const BONUS_CAMERA_VERTICAL_PX := 20              # B1 #1997: sin(a) * 20

# §2.1, recogibles.
const BONUS_ORB_BLUE_POINTS := 10                 # B1 #79: 10 * (linkchain + 1)
const BONUS_ORB_GREEN_SECONDS := 5                # B1 #88, #126-#128
const BONUS_HAZARD_RINGS_LOST := 10               # B1 #69
const BONUS_HAZARD_SPEED := 200                   # B1 #69: v = 2
const BONUS_HAZARD_BLINK_TICKS := 50              # B1 #69-#72
const BONUS_ORB_PARTICLES := 5                    # B1 #31-#33 y equivalentes
const BONUS_ORB_PARTICLE_SPEED_MIN := 5           # 5 + Random(10), unidades de Fusion
const BONUS_ORB_PARTICLE_SPEED_RAND := 10
const BONUS_ORB_PARTICLE_FRAMES := 3
const BONUS_ORB_PARTICLE_FADE := 4                # transparencia por tick
const BONUS_FADE_END := 128                       # transparencia total de Fusion
# §2.3, reloj.
const BONUS_CLOCK_TICKS_PER_SECOND := 60          # B1 #122, #123
const BONUS_CLOCK_END_TICK := 59                  # B1 #129, #130: tick del segundo que decide
const BONUS_CLOCK_PADDED_BELOW_S := 10            # B1 #124, #125
# §2.6, resultados. T = ticks desde la victoria.
const BONUS_RESULT_ORB_VALUE := 100               # B1 #138
const BONUS_RESULT_RING_VALUE := 100              # B1 #138
const BONUS_RESULT_LINK_VALUE := 100              # B1 #138
const BONUS_RESULT_STOP_T := 40                   # B1 #139: T > 40, v = 0
const BONUS_RESULT_FANFARE_T := 60                # B1 #162: T > 60
const BONUS_RESULT_SLIDE_FIRST_T := 80            # B1 #140-#161
const BONUS_RESULT_SLIDE_LAST_T := 160            # B1 #140-#161
const BONUS_RESULT_TALLY_T := 400                 # B1 #163: T > 400
const BONUS_RESULT_TALLY_STEP := 100              # B1 #163-#166: por tick
const BONUS_RESULT_BLIP_MS := 40                  # B1 #163-#166
const BONUS_RESULT_FLASH_TICKS := 120             # B1 #167-#170: tras 'Jingle'
const BONUS_RESULT_EXIT_TICKS := 150              # B1 #170

## Fallo (B1 #99-#104), en ticks desde que se pierde la fase.
const BONUS_FAIL_FLASH_TICKS := 10                # destello y 'S3K_6A'
const BONUS_FAIL_RESTORE_TICKS := 38              # vuelven escudo y anillos de entrada
const BONUS_FAIL_EXIT_TICKS := 40                 # salida, si el sonido ya acabó
const BONUS_FAIL_SOUND_TICKS := 110               # 'S3K_6A': 1819 ms (audio.json)
const BONUS_FAIL_TIME_EXTRA_TICKS := 50           # B1 #103: retraso de todo el fallo por tiempo
## Velocidad de animación de Fusion que avanza un cuadro por tick.
const BONUS_ANIM_SPEED_FULL := 100

# §5.3, aros.
const BONUS_HOOP_POINTS := 100                    # B1 #197...: 100 * (linkchain + 1)
const BONUS_HOOP_SPEED_ADD := 100                 # B1 #197, #211, #227, #259: v + 1
const BONUS_HOOP_SPEED_MAX := 600                 # los mismos: min(v + 1, 6)
const BONUS_HOOP_BEADS := 10                      # B1 #189-#264
const BONUS_HOOP_RADIUS := 50                     # D
const BONUS_HOOP_NARROW_DIVISOR := 4              # radio estrecho = D / 4
const BONUS_HOOP_ANGLE_STEP_DEG := 2              # C += 2
const BONUS_HOOP_BEAD_PHASE_DEG := 36             # E = 36 * k
const BONUS_HOOP_SCALE_DIVISOR := 5               # B1 #202...: 1 + sin|cos / 5
const BONUS_HOOP_SCALE_RANGE_PX := Vector2i(240, 200)  # solo escala cerca del jugador
const BONUS_HOOP_SHRINK_STEP := 3                 # B1 #198-#201: D -= 3
const BONUS_HOOP_FADE_RADIUS := -40               # se desvanece con D <= -40
const BONUS_HOOP_FADE_STEP := 8                   # hasta BONUS_FADE_END
# §5.4, aro de lanzamiento.
const BONUS_LAUNCH_SPEED := 900                   # B1 #267, #268: v = 9
const BONUS_LAUNCH_ANGLE_STEP := 3                # B1 #271: I += 3
const BONUS_LAUNCH_ANGLE_END := 360               # B1 #272 (120 ticks)
const BONUS_LAUNCH_LIFT_PX := 2                   # B1 #271: y -= sin(2 * I) * 2
const BONUS_LAUNCH_LIFT_FREQUENCY := 2            # B1 #271
const BONUS_LAUNCH_SCALE_DIVISOR := 2             # B1 #273-#276: 1 + sin(I) / 2
# §5.5, aviso de fuera del área y §1.4, fallo por alejarse.
const BONUS_AREA_WARNING_TICKS := 270             # B1 #283-#294: 4500 ms
const BONUS_AREA_FAIL_MARGIN_X_PX := 500          # B1 #291-#294
const BONUS_AREA_FAIL_MARGIN_Y_PX := 300          # B1 #291-#294
const BONUS_AREA_WARNING_FADE_STEP := 8           # B1 #283-#290
# §5.6, chispas.
const BONUS_SPARKLE_MIN_SPEED := 200              # B1 #64-#66: solo con v > 2
const BONUS_SPARKLE_PERIOD_MS := 80               # B1 #64-#66
const BONUS_SPARKLE_FADE := 2                     # hasta BONUS_FADE_END

# --- A451: Eggman de la cinta y el flotador (guía wood-works-jefes.md §9) ------
# Alturas y X del mapa en px; eventos del frame 14 (A2).

const BELT_EGG_HITS := 8                              # #2323: O = 8
const BELT_EGG_HIT_INVULN := 40                       # #2391-#2396: N = 40
const BELT_EGG_SOUND_HIT := "2c"
const BELT_EGG_SOUND_BOOM := "39lo"
const BELT_EGG_SOUND_LAND := "Impact1"                # #2340
const BELT_EGG_MUSIC_BOSS := "boss"                   # #2322
const BELT_EGG_MUSIC_BOSS_VOLUME := 70
# Entrada, posición y vista.
const BELT_EGG_DESCENT := 190                         # #2330 / #2331: D < 190
const BELT_EGG_SWAY := 30                             # #2332: x = B + cos(0) * 30
const BELT_EGG_LIFT := 20                             # #2332: y = A - cos(0) * 20
const BELT_EGG_VIEW_HALF_W := 160                     # vista del original, 320 px
# Cuerpo (imágenes 4245 / 4274, 67 x 60).
const BELT_EGG_BODY_SIZE := Vector2i(67, 60)
const BELT_EGG_HOT_RIGHT := Vector2i(36, 26)
const BELT_EGG_HOT_LEFT := Vector2i(30, 26)
# Ciclo: valores de S (#2335-#2374).
const BELT_EGG_FALL_AT := 120                         # #2338 / #2339
const BELT_EGG_FALL_ACCEL := 3                        # décimas: T += 0.3
const BELT_EGG_FALL_MAX := 30                         # décimas: T <= 3
const BELT_EGG_PUSH_RIGHT_END := 900                  # #2342: S < 900
const BELT_EGG_PUSH_LEFT_AT := 1000                   # #2341: S > 1000
const BELT_EGG_RISE_AT := 600                         # #2366
const BELT_EGG_RISE_END := 900
const BELT_EGG_RISE_Y := 1680
const BELT_EGG_LEFT_AT := 800                         # #2370
const BELT_EGG_LEFT_END := 1600
const BELT_EGG_LEFT_STOP := 150                       # vista_izq + 150
const BELT_EGG_SLIDE := 2                             # px/tick de B
const BELT_EGG_DRAIN_AT := 1400                       # #2337 / #2369
const BELT_EGG_EDGE_STOP := 15                        # #2369 / #2371: vista_izq + 15
const BELT_EGG_DROP_AT := 1800                        # #2371
const BELT_EGG_CLIMB_AT := 2200                       # #2372
const BELT_EGG_CLIMB_Y := 1756
const BELT_EGG_RETURN_AT := 2300                      # #2373
const BELT_EGG_RIGHT_STOP := 70                       # vista_der - 70
const BELT_EGG_RESET_AT := 2430                       # #2374
# Agua (#2325, #2335-#2338).
const BELT_EGG_WATER_START := 1920
const BELT_EGG_WATER_LOW := 1876
const BELT_EGG_WATER_HIGH := 1700
const BELT_EGG_FLOOD_X := 155                         # #2335: B < vista_izq + 155
# Cinta 'ConveyerRight 2' (384 x 32, hotspot 0,0); C en centésimas de px/tick.
const BELT_EGG_BELT_SIZE := Vector2i(384, 32)
const BELT_EGG_BELT_ACCEL := 20                       # #2341 / #2342: 0.2
const BELT_EGG_BELT_MAX := 200
const BELT_EGG_BELT_BRAKE := 5                        # #2344 / #2345: 0.05
const BELT_EGG_BELT_STOP := 50                        # #2343: |C| < 0.5
# Polvo de la cinta (#2378 / #2379); velocidad en octavos de px/tick.
const BELT_EGG_DUST_OFFSET := Vector2i(-2, 42)
const BELT_EGG_DUST_SPEED := 3
const BELT_EGG_DUST_SPEED_RAND := 10
const BELT_EGG_DUST_TICKS := 55                       # ESTIMADO: una vuelta de la animación
const BELT_EGG_DUST_DIR_COUNT := 5                    # #2378: direcciones 0 a 4
const BELT_EGG_DUST_DIR_LEFT := 12                    # #2379: direcciones 12 a 16
const BELT_EGG_BRAKE_LEFTWARD_X := 180                # #2344: flotador < vista_der - 180
const BELT_EGG_BRAKE_RIGHTWARD_X := 120               # #2345: flotador > vista_izq + 120
# Flotador 'Active object 6' (58 x 32, hotspot 29,22).
const BELT_EGG_FLOAT_SIZE := Vector2i(58, 32)
const BELT_EGG_FLOAT_HOT := Vector2i(29, 22)
const BELT_EGG_FLOAT_BACK := 280                      # #2323: A = x0 - 280
const BELT_EGG_FLOAT_WRAP := 80                       # #2376 / #2377: sale a 80 px
const BELT_EGG_FLOAT_REENTRY := 120                   # y vuelve a 120 px del otro borde
const BELT_EGG_FLOAT_BOB := 15                        # #2333: y = G - sin(I) * 15
const BELT_EGG_FLOAT_RADIUS_MIN := 400                # décimas: E = 40
const BELT_EGG_FLOAT_RADIUS_MAX := 800
const BELT_EGG_RADIUS_STEP := 2                       # #2361 / #2362: 0.2
const BELT_EGG_SPIN_ACCEL := 5                        # #2354: F += 0.05 (centésimas)
const BELT_EGG_SPIN_MAX := 800
const BELT_EGG_SPIN_BRAKE := 10                       # #2355: F -= 0.1
const BELT_EGG_LIFT_TICKS := 60                       # #2358: H de 0 a 60
const BELT_EGG_TILT_STEP := 4                         # #2360: I += 4
const BELT_EGG_PULL := 256                            # #2363 / #2364: 1 px/tick
# Burbujas 'bossbubble' (#2349-#2353); velocidad en octavos de px/tick.
const BELT_EGG_BUBBLE_SPREAD := 60
const BELT_EGG_BUBBLE_DY := 10
const BELT_EGG_BUBBLE_DY_RAND := 40
const BELT_EGG_BUBBLE_SPEED := 15                     # ESTIMADO: speed n = n / 8
const BELT_EGG_BUBBLE_SPEED_RAND := 30
const BELT_EGG_BUBBLE_AMP := 5
const BELT_EGG_BUBBLE_AMP_RAND := 15
const BELT_EGG_BUBBLE_TURN := 1
const BELT_EGG_BUBBLE_TURN_RAND := 5
const BELT_EGG_BUBBLE_ANGLE_RAND := 360               # #2350
const BELT_EGG_BUBBLES_TO_WHIRL := 10                 # #2353: más de 10
# Daño: 'Activate boss camera min 2' (imagen 3744, 85 x 15, hotspot 42,-5).
const BELT_EGG_UNDER_SIZE := Vector2i(85, 15)
const BELT_EGG_UNDER_HOT := Vector2i(42, -5)
const BELT_EGG_UNDER_OFFSET := Vector2i(-7, 38)       # #2327 / #2328
# Rebotes (#2391-#2396).
const BELT_EGG_BOUNCE_UP_Y := -0x500                  # vy = -5 como mucho
const BELT_EGG_BOUNCE_LOW_X := 0x300                  # #2392 / #2393: vx = 3 / -3
const BELT_EGG_BOUNCE_SIDE_X := 0x400                 # #2394 / #2395: vx = 4 / -4
const BELT_EGG_BOUNCE_SIDE_Y := -0x300                # #2394 / #2395: vy = -3
# Derrota (#2402-#2411); 110 y 200 ms en ticks (ESTIMADO).
const BELT_EGG_TIMER_SHORT := 7
const BELT_EGG_TIMER_LONG := 12
const BELT_EGG_DEFEAT_FLASH := 80
const BELT_EGG_DEFEAT_ESCAPE := 120
const BELT_EGG_EXPLOSION_RAND := Vector2i(64, 48)
const BELT_EGG_EXPLOSION_DY := 15
# Restos (#326, #338-#340, #354). ESTIMADO: velocidades y gravedad del movimiento
# de 'Qualifier:52', en décimas de px/tick.
const BELT_EGG_PLATE_OFFSET := Vector2i(-2, -21)      # #326: 'bossmash2'
const BELT_EGG_HULL_OFFSETS: Array[Vector2i] = [Vector2i(14, 14), Vector2i(-27, 17)]
const BELT_EGG_DEBRIS_VY := 30
const BELT_EGG_DEBRIS_VY_RAND := 20
const BELT_EGG_DEBRIS_VX := 10
const BELT_EGG_DEBRIS_VX_RAND := 20
const BELT_EGG_DEBRIS_GRAVITY := 2
const BELT_EGG_DEBRIS_SPIN := 3                       # +3 grados por tick
const BELT_EGG_DEBRIS_BREAK_VY := 20                  # #354: vy > 2
const BELT_EGG_DEBRIS_GONE := 64
const BELT_EGG_FLOOR := Rect2i(13097, 1851, 440, 24)  # 'Active 102' (13511, 1866)
const BELT_EGG_SHAKE_TICKS := 15
const BELT_EGG_SHAKE_RAND := 8                        # ESTIMADO

# --- Puertas verticales (A446; A1 #1602, #1605-#1606; A2 #288, #1779, #1782-#1783) ---

## Imágenes 6532 / 3359 (`door` / `door 2`): 49 x 96, hotspot (24, 0).
const VERTICAL_DOOR_HALF_W := 24
const VERTICAL_DOOR_HALF_H := 48
## #1602 / #1779: `door` sube 100 px al inicio. #1605 / #1782: cierra al pasar x + 50.
## #1606 / #1783: baja 5 px/tick durante 20 ticks (100 px).
const VERTICAL_DOOR_OPEN_OFFSET := 100
const VERTICAL_DOOR_TRIGGER_DX := 50
const VERTICAL_DOOR_CLOSE_TICKS := 20
const VERTICAL_DOOR_STEP := 5
## A2 #288: `door 2` sube 5 px/tick durante 19 ticks (E en 61..79, 95 px).
const VERTICAL_DOOR_TWO_OPEN_TICKS := 19
const VERTICAL_DOOR_TWO_OPEN_OFFSET := VERTICAL_DOOR_TWO_OPEN_TICKS * VERTICAL_DOOR_STEP

# --- Emisores de flechas y flechas (A446; A1 #125-#165; A2 #98-#138) ---

## Imágenes 6546 / 6548 (`arrowright` / `arrowleft`): 32 x 6, hotspots (4, 2) y (28, 2).
const ARROW_WIDTH := 32
const ARROW_HEIGHT := 6
const ARROW_HALF_W := 16
const ARROW_HALF_H := 3
const ARROW_HOT_RIGHT_X := 4
const ARROW_HOT_LEFT_X := 28
const ARROW_HOT_Y := 2
const ARROW_HANDLE_RIGHT := 1872
const ARROW_HANDLE_LEFT := 1875
const ARROW_LAYER := 1
## Máscaras `arrowrightmask` / `arrowleftmask` (6541 / 6471): 66 x 76, hotspot (0, 0).
const ARROW_MASK_WIDTH := 66
const ARROW_MASK_HEIGHT := 76
const ARROW_MASK_PAIR_RADIUS := 80
## #125-#129: contador inicial 60, rango +-230 x +-160, dispara cuando A > 160, offset +-10.
const ARROW_SPAWN_INIT := 60
const ARROW_SPAWN_PERIOD := 160
const ARROW_SPAWN_RANGE_X := 230
const ARROW_SPAWN_RANGE_Y := 160
const ARROW_SPAWN_OFFSET_X := 10
## #132-#140 / #149-#157: asoma 11 ticks (A > 10) a 1 px/tick, espera 41 ticks (B > 40),
## vuela a 4 px/tick en aire y 2 px/tick bajo agua.
const ARROW_EMERGE_TICKS := 10
const ARROW_WAIT_TICKS := 40
const ARROW_SPEED_AIR := 4
const ARROW_SPEED_WATER := 2
## #143-#147 / #160-#164: clavada 61 ticks (F > 60), cae con E += 0,2 hasta 6 px/tick
## (en décimas: +2 hasta 60). Destrucción fuera de vista: top - 50 y bottom + 10.
const ARROW_STUCK_TICKS := 60
const ARROW_FALL_ACCEL_TENTHS := 2
const ARROW_FALL_MAX_TENTHS := 60
const ARROW_FALL_TENTHS_SCALE := 10
const ARROW_DESPAWN_TOP_MARGIN := 50
const ARROW_DESPAWN_BOTTOM_MARGIN := 10
const ARROW_SOUND_LAUNCH := "Arrow Launch"
const ARROW_SOUND_LAND := "Arrow Land"

# --- Sierras y cuchillas oscilantes (A447) ---

## A1 #95-#100; A2 #180-#186. Por nombre: [usa sin (1) o cos (0), signo (+1/-1),
## paso en °/tick, amplitud en px, suma el ángulo antes de mover (1/0), daña
## (1/0), ancho, alto, hotspot x, hotspot y].
const OSCILLATING_BLADE_ANGLE_MOD := 360
const OSCILLATING_BLADE_SPECS := {
	"movingup": [0, 1, 1, 32, 0, 0, 11, 73, 0, -12],
	"movingdown": [0, -1, 1, 32, 0, 0, 11, 73, 0, -12],
	"movingsawup": [0, 1, 1, 32, 0, 1, 64, 64, 32, 32],
	"movingsawdown": [0, -1, 1, 32, 0, 1, 64, 64, 32, 32],
	"razor1": [1, 1, 2, 10, 1, 1, 64, 32, 32, 1],
	"razor 2": [1, -1, 2, 10, 1, 1, 64, 32, 32, 1],
	"razorright": [0, 1, 1, 64, 1, 1, 32, 64, 31, 32],
	"razorleft": [0, -1, 1, 64, 1, 1, 32, 64, 0, 32],
}
## Sierras horizontales del Acto 2 (A2 #180-#181, #187-#188; Q94/Q95).
## Formato idéntico a OSCILLATING_BLADE_SPECS.
const HORIZONTAL_BLADE_SPECS := {
	"Active 106": [0, 1, 1, 64, 1, 1, 64, 64, 32, 32],
	"Active 108": [0, -1, 1, 64, 1, 1, 64, 64, 32, 32],
}

# --- Jefe del taladro y los discos (A450) ---

## A1 #2142: 'Active 64' O. #2174: N = 40 tras cada golpe.
const DRILL_BOSS_HITS := 6
const DRILL_BOSS_HIT_INVULN := 40
## A1 #2140 / #2141 (música) y sonidos de #2170, #2172, #2202 y #2205.
const DRILL_BOSS_MUSIC := "boss"
const DRILL_BOSS_MUSIC_VOLUME := 70
const DRILL_BOSS_SOUND_HIT := "2c"
const DRILL_BOSS_SOUND_BOOM := "39lo"
const DRILL_BOSS_SOUND_SHOT := "Shoot1"
const DRILL_BOSS_SOUND_IMPACT := "Impact1"
const DRILL_BOSS_SOUND_RUMBLE := "Rumbling"
## A1 #2147-#2151: baja 120 px, espera H > 60, y = A + sin(C) * 3 - 20,
## x = B + sin(I) * 30; C += 2 mientras el brazo no está extendido del todo.
const DRILL_BOSS_DESCENT := 120
const DRILL_BOSS_FIGHT_DELAY := 60
const DRILL_BOSS_SWAY := 30
const DRILL_BOSS_BOB := 3
const DRILL_BOSS_BOB_STEP := 2
const DRILL_BOSS_LIFT := 20
## A1 #2156-#2167: ciclo S. Vaivén y discos (Q > 200) con S < 700, brazo en
## 760 < S < 960, retracción desde S > 960, disparo en S > 1060, subida en
## 1160 < S < 1210 y vuelta a empezar en S > 1240.
const DRILL_BOSS_SWAY_UNTIL := 700
const DRILL_BOSS_DISK_EVERY := 200
const DRILL_BOSS_EXTEND_FROM := 760
const DRILL_BOSS_EXTEND_UNTIL := 960
const DRILL_BOSS_EXTENSION := 136
const DRILL_BOSS_EXTEND_STEP := 4
const DRILL_BOSS_RETRACT_DROP := 3
const DRILL_BOSS_FIRE_AT := 1060
const DRILL_BOSS_RISE_FROM := 1160
const DRILL_BOSS_RISE_UNTIL := 1210
const DRILL_BOSS_RISE_STEP := 2
const DRILL_BOSS_CYCLE_END := 1240
## A1 #2170: Player_Others M = 30. Amplitud ESTIMADA.
const DRILL_BOSS_SHAKE_TICKS := 30
const DRILL_BOSS_SHAKE_RAND := 8
## A1 #2210: taladro en Y + 5 + X; pistón con escala vertical X + 10.
const DRILL_BOSS_HEAD_DY := 5
const DRILL_BOSS_PISTON_SCALE_BASE := 10
## Cajas de 'Active 64' (imágenes 4245 / 4274) y 'Active object 3' (2592 / 5597).
const DRILL_BOSS_BODY_SIZE := Vector2i(67, 60)
const DRILL_BOSS_BODY_HOT_RIGHT := Vector2i(36, 26)
const DRILL_BOSS_BODY_HOT_LEFT := Vector2i(30, 26)
const DRILL_BOSS_HEAD_SIZE := Vector2i(58, 55)
const DRILL_BOSS_HEAD_HOT_RIGHT := Vector2i(25, 22)
const DRILL_BOSS_HEAD_HOT_LEFT := Vector2i(32, 22)
## A1 #2173-#2177 y #2198 / #2199.
const DRILL_BOSS_ANIM_NORMAL := 0
const DRILL_BOSS_ANIM_HURT := 1
const DRILL_BOSS_HEAD_ANIM_NORMAL := 0
const DRILL_BOSS_HEAD_ANIM_HURT := 2
const DRILL_BOSS_HEAD_ANIM_OUT := 1
const DRILL_BOSS_HEAD_ANIM_OUT_HURT := 5
## A1 #2157-#2161 y #2145: 'bossdisk' (imagen 6482, igual que las sierras
## 'Active 88'), R = Random(2) + 1. speed 20 = 2,5 px/tick (ESTIMADO).
const DRILL_BOSS_DISK_SIDES := 2
const DRILL_BOSS_DISK_LEFT := Vector2i(14018, 639)
const DRILL_BOSS_DISK_RIGHT := Vector2i(14459, 639)
const DRILL_BOSS_DISK_SPEED := 640
const DRILL_BOSS_DISK_MAX_X := 14600
const DRILL_BOSS_DISK_MIN_X := 11350
const DRILL_BOSS_DISK_SIZE := Vector2i(64, 64)
const DRILL_BOSS_DISK_HOT := Vector2i(32, 32)
## A1 #2172: 'Active 93', '94', '95', '97' y '96' respecto a 'Active object 3'.
const DRILL_BOSS_SHARD_OFFSETS: Array[Vector2i] = [Vector2i(1, 16), Vector2i(12, 16),
	Vector2i(-5, 17), Vector2i(22, 14), Vector2i(-13, 9)]
## ESTIMADO (movimiento integrado sin confirmar): 3,75 px/tick hacia donde apunta
## cada imagen; en subpíxeles.
const DRILL_BOSS_SHARD_SPEEDS: Array[Vector2i] = [Vector2i(0, 960), Vector2i(367, 887),
	Vector2i(-367, 887), Vector2i(679, 679), Vector2i(-679, 679)]
const DRILL_BOSS_SHARD_SIZES: Array[Vector2i] = [Vector2i(5, 15), Vector2i(11, 18),
	Vector2i(11, 18), Vector2i(13, 13), Vector2i(13, 13)]
const DRILL_BOSS_SHARD_HOTS: Array[Vector2i] = [Vector2i(2, 0), Vector2i(1, 2),
	Vector2i(9, 1), Vector2i(1, 1), Vector2i(11, 1)]
## A1 #2178: se borran al bajar de la vista + 50.
const DRILL_BOSS_DESPAWN_MARGIN := 50
## A1 #2188-#2194: rebotes del jugador, en subpíxeles.
const DRILL_BOSS_BOUNCE_DOWN := 0x400
const DRILL_BOSS_BOUNCE_X := 0x300
const DRILL_BOSS_BOUNCE_SIDE_Y := -0x200
const DRILL_BOSS_BOUNCE_UP := -0x500
## A1 #2200-#2207: derrota (P).
const DRILL_BOSS_DEFEAT_FLASH := 80
const DRILL_BOSS_DEFEAT_ESCAPE := 120
const DRILL_BOSS_DEFEAT_END := 160
const DRILL_BOSS_TIMER_SHORT_MS := 110
const DRILL_BOSS_TIMER_LONG_MS := 200
const DRILL_BOSS_EXPLOSION_AREA := Vector2i(64, 48)
const DRILL_BOSS_EXPLOSION_DY := 15
## A1 #168-#178: 'bossexplod'. Gira 3°/tick; estalla cayendo a más de 2 px/tick.
const DRILL_BOSS_WRECK_SPIN := 3
const DRILL_BOSS_WRECK_BURST_VY := 512
const DRILL_BOSS_BURST_SHAKE_TICKS := 15
const DRILL_BOSS_WRECK_3_AT := Vector2i(13, 4)
const DRILL_BOSS_WRECK_1_AT := Vector2i(-5, 5)
## ESTIMADO: gravedad de los restos y velocidad de los dos que suelta el primero.
const DRILL_BOSS_WRECK_GRAVITY := 56
const DRILL_BOSS_WRECK_SPEED := Vector2i(512, -1024)

# --- Forma Super (A467; Sonic 3 & Knuckles, sonic3k.asm) ------------------------
# Velocidades en subpíxeles por tick. La fricción es la aceleración y la del aire
# el doble; la de rodar es ROLL_FRICTION (6), como en la forma normal (Sonic 3 &
# Knuckles), nunca la mitad de la aceleración.

const SUPER_SONIC_TOP_SPEED := 0xA00
const SUPER_SONIC_ACCEL := 0x30
const SUPER_SONIC_DECEL := 0x100
const SUPER_SONIC_UW_TOP_SPEED := 0x500
const SUPER_SONIC_UW_ACCEL := 0x18
const SUPER_SONIC_UW_DECEL := 0x80
const SUPER_SONIC_JUMP_FORCE := 0x800
## Super Tails y Super Knuckles. Saltan como en su forma normal.
const SUPER_TOP_SPEED := 0x800
const SUPER_ACCEL := 0x18
const SUPER_DECEL := 0xC0
const SUPER_UW_TOP_SPEED := 0x400
const SUPER_UW_ACCEL := 0x0C
const SUPER_UW_DECEL := 0x60
## Condiciones: anillos y velocidad de subida máxima (3 px/tick).
const SUPER_MIN_RINGS := 50
const SUPER_MAX_RISE_SPEED := 0x300
## Ticks quieto en el aire: Sonic, 16 de transformación y 12 de fundido.
const SUPER_SONIC_TRANSFORM_TICKS := 16 + 12
const SUPER_TRANSFORM_TICKS := 16
## Un anillo por segundo (S3K usa 61 por error).
const SUPER_RING_TICKS := 60
## Tubos (Q61). A2 #140-#145: nombre -> [imagen de la máscara, esquina de la
## imagen respecto al hotspot, solo capa A (calificador 17)].
const CURVED_TUBE_SPECS := {
	"tubeupleft": [1916, Vector2i(0, 592), false],
	"tubeupleft 2": [1914, Vector2i(0, 0), false],
	"tubeupleft 3": [1932, Vector2i(99, 0), true],
}
## A2 #143/#144: en llano rueda con vx > 2; si no, lo atraviesa.
const CURVED_TUBE_ROLL_SPEED := 0x200
## Plataforma inclinable (82 x 23, hotspot 41,11). A2 #68-#89. Los ángulos van
## en veinteavos de grado para que -0,05 y -0,1 sean exactos.
const TILT_HALF_W := 41
const TILT_HALF_H := 11
const TILT_UNITS_PER_DEGREE := 20
## A2 #68-#71: impulso al caer, |B| = 5 desde 15 px del centro y 3 desde 5.
const TILT_IMPULSE_FAR := 100
const TILT_IMPULSE_NEAR := 60
const TILT_IMPULSE_FAR_DX := 15
const TILT_IMPULSE_NEAR_DX := 5
## A2 #72-#76: peso fuerte desde 20 px del centro, suave desde 5.
const TILT_STRONG_DX := 20
const TILT_SOFT_DX := 5
## A2 #79-#85: -0,1 / -0,05 grados por tick, con |B| hasta 3; vuelve a 0 a
## menos de 2 grados.
const TILT_STRONG_ACCEL := 2
const TILT_SOFT_ACCEL := 1
const TILT_RETURN_ACCEL := 2
const TILT_MAX_SPEED := 60
const TILT_LEVEL_ANGLE := 40
## A2 #86, #88, #89: tope de 90 grados y vuelta de 1 grado sin nadie encima.
const TILT_MAX_ANGLE := 1800
const TILT_UNLOCK_SPEED := 20
## Piezas que oscilan. A1 #1607, A2 #1784: un grado por tick; 'Active 14'/'60'
## recorren 30 px y 'Active 88'-'91' Active88.C = 50 px.
const BOB_PLATFORM_AMPLITUDE := 30
const BOB_SAW_AMPLITUDE := 50
const BOB_PERIOD := 360
## Nombre -> signo del coseno.
const BOB_SIGNS := {
	"Active 14": 1, "Active 60": -1,
	"Active 88": 1, "Active 89": 1, "Active 90": -1, "Active 91": -1,
}
const BOB_PLATFORMS: Array[String] = ["Active 14", "Active 60"]
## Las que dañan (A1 #1891-#1892): sierra de 64 x 64 centrada en su hotspot.
## ESTIMADO: círculo en lugar de la máscara.
const BOB_SAWS: Array[String] = ["Active 88", "Active 90"]
const BOB_SAW_RADIUS := 32
## 'Active 14'/'60' (49 x 96, hotspot 0,0).
const BOB_PLATFORM_HALF_W := 24
const BOB_PLATFORM_HALF_H := 48
## 'Active 86' (66 x 237, hotspot -11,-11): muro que aparece con el agua (A1
## #1602, #1604).
const BOB_WALL_NAME := "Active 86"
const BOB_WALL_OFFSET := Vector2i(11, 11)
const BOB_WALL_SIZE := Vector2i(66, 237)

# --- A448: enemigos sawfly, flybot y worm -------------------------------------

## Ajuste bajo el agua en el rebote al matar badniks (A1 #1644-#1645, #1783-#1784):
## vy = min(-vy, -5) + H * 2 (+2 px/tick = $200 subpíxeles).
const BADNIK_UW_BOUNCE_ADD := 0x200

## sawfly (33 x 59, hotspot 16, 22) y tinysaw (28 x 28, hotspot 13, 14, h1944).
## A1 #1628-#1645; A2 #1805-#1822.
const SAWFLY_BODY_BOX := Rect2i(-16, -22, 33, 59)
const SAWFLY_TINYSAW_OFFSET_Y := 12
const SAWFLY_TINYSAW_BOX := Rect2i(-13, -14, 28, 28)
const SAWFLY_TINYSAW_HANDLE := 1944
const SAWFLY_LAYER := 1
## #1630: y = B + cos(E) * 3 + G; E = (E + 3) mod 360.
const SAWFLY_SWAY_AMP := 3.0
const SAWFLY_SWAY_STEP := 3
const SAWFLY_SWAY_MOD := 360
## #1631: persecución con el jugador en +-230 X, +-130 Y.
const SAWFLY_RANGE_X := 230
const SAWFLY_RANGE_Y := 130
## #1632-#1633: banda muerta +-16 X, acelera +-0,05 hasta +-1,5 px/tick.
const SAWFLY_DEADZONE_X := 16
const SAWFLY_ACCEL_X := 0.05
const SAWFLY_MAX_VEL_X := 1.5
## #1638-#1639: picado G += 0,5 si y < py - 32 y |x - px| < 48; si el jugador
## muere y G > 0, G -= 0,5.
const SAWFLY_DIVE_DY := 32
const SAWFLY_DIVE_DX := 48
const SAWFLY_DIVE_STEP := 0.5

## flybot (31 x 22, hotspot 16, 11 derecha / 14, 11 izquierda).
## A1 #1763-#1784; A2 #1944-#1965.
const FLYBOT_BOX_RIGHT := Rect2i(-16, -11, 31, 22)
const FLYBOT_BOX_LEFT := Rect2i(-14, -11, 31, 22)
const FLYBOT_HANDLE_ACT_1 := 1832
const FLYBOT_HANDLE_ACT_2 := 2220
const FLYBOT_FRAME_ACT_1 := 13
## #1763-#1768: capa 3 de Fusion (índice 2) por defecto; en +-32 X/Y pasa a capa 2 (índice 1).
const FLYBOT_LAYER_FRONT := 2
const FLYBOT_LAYER_NEAR := 1
const FLYBOT_LAYER_RANGE := 32
## #1769-#1773: duerme fuera de +-180 X / +-150 Y; despierta en +-170 X / +-130 Y.
const FLYBOT_SLEEP_X := 180
const FLYBOT_SLEEP_Y := 150
const FLYBOT_WAKE_X := 170
const FLYBOT_WAKE_Y := 130
## #1773-#1775: speed 1 al arrancar, +1 cada 30 ms (~2 ticks) hasta 13; bajo el
## agua tope 6.
const FLYBOT_SPEED_START := 1
const FLYBOT_SPEED_MAX := 13
const FLYBOT_UW_SPEED_MAX := 6
const FLYBOT_ACCEL_PERIOD := 2 # ESTIMADO: every 30 ms de Fusion a 60 Hz
const FLYBOT_SPEED_UNIT := 0x20 # ESTIMADO: speed 1 de Fusion como 1/8 px/tick
## #1776-#1778: reapunta cuando K > 40 + L con L = Random(30).
const FLYBOT_RETARGET_BASE := 40
const FLYBOT_RETARGET_RAND := 30
## #1779: muerte por hélices de Tails (Y == 20, SensorTopBig) fija vy = 3 px/tick.
const FLYBOT_PROPELLER_YSP := 0x300
## ESTIMADO: caja de Player_SensorTopBig (11 x 11 en (0, -13), igual que SPIN_WHEEL).
const FLYBOT_TOP_SENSOR_BOX := Rect2i(-5, -18, 11, 11)

## worm (87 x 19, hotspot 36, 9 derecha / 50, 9 izquierda), topes wheelbotR 2/3
## (25 x 25, hotspot 11, 12) y chispas wormglownew (23 x 23, hotspot 11, 11, h1963).
## A1 #1663-#1692; A2 #1825-#1854.
const WORM_BOX_RIGHT := Rect2i(-36, -9, 87, 19)
const WORM_BOX_LEFT := Rect2i(-50, -9, 87, 19)
const WORM_STOP_BOX := Rect2i(-11, -12, 25, 25)
const WORM_GLOW_BOX := Rect2i(-11, -11, 23, 23)
const WORM_GLOW_HANDLE := 1963
const WORM_GLOW_ANIM := 4
const WORM_LAYER := 1
## Animación 0 de worm en animations.json: 18 fotogramas a velocidad 37.
const WORM_ANIM_CRAWL := 0
const WORM_ANIM_SPARK := 1
const WORM_ANIM_SPEED := 37
const WORM_ANIM_FRAMES := 18
## #1667-#1668: avanza +-0,75 px/tick cuando el fotograma es > 10.
const WORM_MOVE_MIN_FRAME := 10
const WORM_SPEED := 0.75
## #1669-#1670: carga C += 1 en +-170 X / +-130 Y; con C > 160 y frame >= 16 ataca.
const WORM_CHARGE_RANGE_X := 170
const WORM_CHARGE_RANGE_Y := 130
const WORM_CHARGE_THRESHOLD := 160
const WORM_SPARK_MIN_FRAME := 16
## #1671-#1685: D sube hasta 120; cada 40 ms (~2 ticks) crea chispa en 4 tramos
## de D (10..20, 20..30, 30..40, 40..50) con desplazamientos [27, 10, -10, -28]
## y ruido Random(8) - 4; en D > 50 (E == 0) reinicia a D = 10, E = 1; acaba en
## E == 1 y D >= 80.
const WORM_ATTACK_MAX_D := 120
const WORM_GLOW_PERIOD := 2 # ESTIMADO: every 40 ms de Fusion a 60 Hz

# --- Respiradero de burbujas y toma de aire (A491; F12 #2176-#2199, #1106) ---
const AIR_BUBBLER_BEHAVIOR := "air_bubbler"
const AIR_BUBBLER_RANGE_X := 300
const AIR_BUBBLER_RANGE_Y := 200
const AIR_BUBBLER_SMALL_INTERVAL := 60
const AIR_BUBBLER_LARGE_INTERVAL := 240
const AIR_BUBBLER_MAX_SMALL := 16
const AIR_BUBBLER_MAX_LARGE := 8
const AIR_BUBBLER_HANDLE_SMALL := 1146
const AIR_BUBBLER_HANDLE_LARGE := 1154
const AIR_BUBBLER_SPEED_BASE := 4       # 1/8 px/tick
const AIR_BUBBLER_SPEED_SPREAD := 5     # Random(5) + 4
const AIR_BUBBLER_SPEED_SUBPX := 32     # (1/8) * 256
const AIR_BUBBLER_PHASE_STEP_BASE := 1  # grados/tick
const AIR_BUBBLER_PHASE_STEP_SPREAD := 3
const AIR_BUBBLER_AMP_BASE := 2         # px
const AIR_BUBBLER_AMP_SPREAD := 3
const AIR_BUBBLER_SURFACE_MARGIN := 5   # px bajo la superficie
const AIR_BUBBLER_MAX_LIFE := 540
const AIR_BUBBLER_GROW_SPEED := 12      # anim 0 velocidad en animations.json
const AIR_BUBBLER_GROW_FRAMES := 9      # anim 0 de Bubble Small 2
const AIR_BUBBLER_FRAME_STEP := 100
## Toma de aire (#2199, #1106).
const BREATHE_POSE_TICKS := 25
const BREATHE_XSP_NUM := 3              # xsp * 0,3
const BREATHE_XSP_DEN := 10
const BREATHE_YSP := -512               # -2 px/tick
const WORM_GLOW_BAND_DX := [27, 10, -10, -28]
const WORM_GLOW_BAND_START := 10
const WORM_GLOW_BAND_STEP := 10
const WORM_GLOW_JITTER_RANGE := 8
const WORM_GLOW_JITTER_HALF := 4
const WORM_FIRST_PASS_END := 50
const WORM_SECOND_PASS_START := 10
const WORM_SECOND_PASS_END := 80
## #1682-#1683: wormglownew (anim 4, speed 50) sube 1 px/tick y muere en frame >= 7.
const WORM_GLOW_RISE_Y := 1
const WORM_GLOW_ANIM_SPEED := 50
const WORM_GLOW_DESTROY_FRAME := 7

# --- A452: Fang del Acto 2, torreta eléctrica (solo Knuckles; A2 #197-#264) ----
# Lo que coincide con FangBoss (cámara, golpes, rebotes, relojes) usa FANG_*.

const FANG_TURRET_HITS := 8                     # #219: Active 98.H
## #203: caminata de entrada, 0,08 px/tick.
const FANG_TURRET_WALK_ACCEL := 20
const FANG_TURRET_MUSIC_VOLUME := 64            # #263
const FANG_TURRET_DRAW_MARGIN := 400            # sin piezas con la arena más lejos
const FANG_TURRET_LAYER := 1
## Cajas respecto al hotspot: 'Active 98' (60 x 91) y 'Active 61' (23 x 72).
const FANG_TURRET_BODY_BOX := Rect2i(-27, -73, 60, 91)
const FANG_TURRET_SPIKE_BOX := Rect2i(-11, 0, 23, 72)
## #220: ángulo E y velocidad D de 'Active 99', en medios grados (4 a 15 °/tick).
const FANG_TURRET_TURN_2 := 720
const FANG_TURRET_SPIN_MIN_2 := 8
const FANG_TURRET_SPIN_MAX_2 := 30
const FANG_TURRET_SPIN_STEP_2 := 1              # #224 / #225: 0,5 °/tick
## #221-#226: C = Random(60); umbrales de B (todos + C).
const FANG_TURRET_PHASE_RAND := 60
const FANG_TURRET_FOLLOW_END := 120             # #222 / #223
const FANG_TURRET_FOLLOW_DEAD := 16
const FANG_TURRET_FOLLOW_SPEED := 1
const FANG_TURRET_SPIN_UP_START := 180          # #224
const FANG_TURRET_SPIN_DOWN_START := 250        # #224 / #225
const FANG_TURRET_CYCLE_END := 370              # #226
const FANG_TURRET_SOUND_RAY := "20lightning"    # #228
## Rayos respecto a 'Active 99' (#220): `Active object 32`, `33` y `34`.
const FANG_TURRET_RAY_MID := Vector2i(1, 19)
const FANG_TURRET_RAY_LEFT := Vector2i(-25, 3)
const FANG_TURRET_RAY_RIGHT := Vector2i(28, 3)
## Cajas de `Active object 30, 32, 33, 34, 35` respecto a su hotspot.
const FANG_TURRET_RAY_BOXES := [Rect2i(-27, -32, 54, 65), Rect2i(-12, 0, 25, 160),
	Rect2i(-12, 0, 25, 173), Rect2i(-12, 0, 25, 173), Rect2i(-253, -12, 507, 25)]
## #220, #230-#231, #246-#251: satélites 'Active 100/101/103'. Fase, centro y
## tramo de E (grados) en que cada uno va detrás (si x > y, cruza el 0).
const FANG_TURRET_ORBIT_PHASES: Array[int] = [0, 120, 240]
const FANG_TURRET_ORBIT_RADIUS := 26
const FANG_TURRET_ORBIT_DX := 2
const FANG_TURRET_ORBIT_DY := 14
const FANG_TURRET_ORBIT_BEHIND: Array[Vector2i] = [
	Vector2i(0, 180), Vector2i(120, 300), Vector2i(240, 60)]
const FANG_TURRET_ANIM_HURT := 1                # #245
## #253-#258: explosiones en (0, -25) +- Random(64) - 32; huida desde (0, -30).
const FANG_TURRET_EXPLOSION_DY := -25
const FANG_TURRET_EXPLOSION_RAND := 64
const FANG_TURRET_ESCAPE_DY := -30
## #258: restos 'bossmash N' [N, dx, dy].
const FANG_TURRET_DEBRIS := [[9, 24, 10], [9, 1, 11], [9, -18, 8], [9, 27, 9], [9, -24, 6],
	[6, 1, -11], [10, -1, 10], [13, 0, 31], [13, 0, 57]]
## #355: 'bossmash 10' no sube a más de 2 px/tick (en quintos).
const FANG_TURRET_HEAVY_DEBRIS := 10
const FANG_TURRET_HEAVY_MIN_VY_5 := -10
## #352 / #353: N -> [caja respecto al hotspot, restos en que se parte].
## ESTIMADO: los dos trozos nacen en el hotspot del que se parte.
const FANG_TURRET_SPLITS := {
	10: [Rect2i(-27, -10, 54, 31), [11, 12]],
	6: [Rect2i(-27, -15, 54, 43), [7, 8]],
}

# --- Escena del puente roto (A562; A2 #304-#321) -----------------------------
## Contador A de la escena, en ticks: A vale 1 en el tick en que se toca.
## #305-#307 frenan y mueven mientras la bandera siga encendida; #314 la apaga.
const EGG_BRIDGE_BRAKE_END := 300               # #305-#306: A < 300
const EGG_BRIDGE_END := 240                     # #314, #317: termina con A > 240
## #305-#306: freno por tick en subpíxeles según la velocidad del jugador.
const EGG_BRIDGE_BRAKE_THRESHOLD := 5 * 256
const EGG_BRIDGE_BRAKE_FAST := 128
const EGG_BRIDGE_BRAKE_SLOW := 256
## #308: la nave se pone una vez en x del jugador + 120.
const EGG_BRIDGE_SHIP_DX := 120
## Velocidad vertical de la nave en décimas de px/tick (#309-#314).
const EGG_BRIDGE_LIFT_AFTER := 60               # #309: 60 < A <= 105
const EGG_BRIDGE_LIFT_END := 105
const EGG_BRIDGE_LIFT_VY := -40
const EGG_BRIDGE_GRAVITY := 2                   # #310: solo si sube y A < 360
const EGG_BRIDGE_GRAVITY_END := 360
const EGG_BRIDGE_DROP_AFTER := 170              # #311: 170 < A < 180
const EGG_BRIDGE_DROP_END := 180
const EGG_BRIDGE_DROP_VY := 10
const EGG_BRIDGE_HALT := 206                    # #313
const EGG_BRIDGE_FRONT_AFTER := 130             # #312
## #318-#321: el puente se rompe con A > 200; trozos en décimas.
const EGG_BRIDGE_BREAK_AFTER := 200
const EGG_BRIDGE_DEBRIS_VY_MIN := 2
const EGG_BRIDGE_DEBRIS_VY_RAND := 6
const EGG_BRIDGE_DEBRIS_GRAVITY := 3
const EGG_BRIDGE_DEBRIS_ANGLE_RAND := 10
const EGG_BRIDGE_DEBRIS_ANGLE_HALF := 5
const EGG_BRIDGE_BREAK_SOUND := "39lo"
## #315-#316, #319: caída del jugador con 205 < A < 240.
const EGG_BRIDGE_FALL_AFTER := 205
const EGG_BRIDGE_FALL_END := 240
const EGG_BRIDGE_FALL_SPEED := 4 * 256
const EGG_BRIDGE_FALL_SOUND := "Something is falling"
## Caja de 'cutscebe' desde su punto y tamaño de cada trozo de puente.
const EGG_BRIDGE_TRIGGER_SIZE := Vector2i(32, 450)
const EGG_BRIDGE_PIECE_SIZE := Vector2i(57, 23)
## Invulnerabilidad que se repone cada tick: nada hiere durante la escena.
const EGG_BRIDGE_SHIELD_TICKS := 5

# --- Estela al correr sobre el agua (A574; A1 #45-#48) -----------------------
## 'Active 118' (316 x 22, hotspot 158,11). Tramo disparador invisible.
const WATER_TRAIL_ZONE_BOX := Rect2i(-158, -11, 316, 22)
## #48: Int(vx) >= 8 px/tick (solo hacia la derecha).
const WATER_TRAIL_MIN_VX := 8 * 256
## #48: creación de 'snowtrailright 2' en el jugador + (0, 16); #45 luego fija
## su Y a la del agua (Master_Level.B).
const WATER_TRAIL_SPAWN_DY := 16
## #46-#47: AltVal A sube 4 por tick y con A >= 128 se destruye (32 ticks).
const WATER_TRAIL_FADE_STEP := 4
const WATER_TRAIL_FADE_END := 128

# --- Charcos y tuberías de aceite (A624; A1 #278-#304, A2 #62-#91) ------------
## Caja de 'Oil Ocean' (128x93, hotspot 0, 0).
const OIL_POOL_BOX := Rect2i(0, 0, 128, 93)
## #278-#279: freno horizontal de 0,3 px/tick cuando |vx| > 3 px/tick.
const OIL_POOL_DRAG_THRESHOLD := 3 * 256
const OIL_POOL_DRAG_STEP := 77
## #280: velocidad máxima de caída dentro del aceite (1 px/tick).
const OIL_POOL_MAX_FALL_SPEED := 256
## #281: salto dentro del aceite (vy = -5 px/tick si vy > -1 px/tick).
const OIL_POOL_JUMP_SPEED := 5 * 256
const OIL_POOL_JUMP_MIN_YSP := -256
const SAND_OIL_JUMP_SOUND := "jump"
## #282, #285, #288: ticks apoyado en llano antes de morir o entrar a la tubería.
const OIL_POOL_SINK_TICKS := 30
## #286: al morir el jugador, las copias delanteras pasan a L1 (capa 1).
const OIL_POOL_DEAD_LAYER := 1
const OIL_POOL_FRONT_MIN_LAYER := 3
const OIL_POOL_HANDLE_ACT_1 := 2379
const OIL_POOL_HANDLE_ACT_2 := 2529

## Cajas de cada nodo de tubería de aceite por acto y nombre (-hotspot, tamaño).
const OIL_TUBE_BOXES := {
	1: {
		"oiltube": Rect2i(-64, -20, 128, 40),
		"tubeleft": Rect2i(0, 0, 128, 65),
		"tubeleft 2": Rect2i(0, -128, 65, 128),
		"tubeleft 3": Rect2i(-65, 0, 65, 128),
		"tubeleft 4": Rect2i(0, 0, 128, 65),
	},
	2: {
		"oiltube": Rect2i(-64, -20, 128, 40),
		"tubeleft": Rect2i(0, 0, 108, 54),
		"tubeleft 2": Rect2i(0, -107, 54, 107),
		"tubeleft 3": Rect2i(-52, 0, 52, 103),
		"tubeleft 4": Rect2i(0, 0, 109, 55),
		"tubedown": Rect2i(0, -107, 54, 107),
	},
}
## Caja visual de 'tubeout' (handle 2315, 174x172, hotspot -2, -6).
const OIL_TUBE_OUT_HANDLE := 2315
const OIL_TUBE_OUT_BOX := Rect2i(2, 6, 174, 172)
## #291, #301: 'tubeout' salta a L4 (4) dentro de la tubería y vuelve a L1 (1).
const OIL_TUBE_OUT_FRONT_LAYER := 4
const OIL_TUBE_OUT_BACK_LAYER := 1
## #289-#290, #292: centrado en X hacia 'oiltube' (±2 px/tick; entra en ±3 px).
const OIL_TUBE_CENTER_STEP := 2 * 256
const OIL_TUBE_CENTER_MOVE_MARGIN := 2
const OIL_TUBE_CENTER_TOLERANCE := 4
## #293, #296, #299-#300, A2 #85: velocidades dentro de la tubería (px/tick).
const OIL_TUBE_SPEED_UP := 8 * 256
const OIL_TUBE_SPEED_SIDE := 7 * 256
const OIL_TUBE_SPEED_DOWN := 7 * 256

# --- Arenas movedizas y tuberías verticales (A625; A1 #1506-#1508, #1807-#1817,
#     A2 #1330-#1332, #1631-#1641) ---------------------------------------------
## Caja de 'Quicksand' (66x160, hotspot 0, 0, handle 2460, frames 3587-3589).
const QUICKSAND_HANDLE := 2460
const QUICKSAND_BOX := Rect2i(0, 0, 66, 160)
## #1508 / A2 #1332: cada tick mueve 'Quicksand' a capa 3 (L2 = 2) y al frente.
const QUICKSAND_DRAW_LAYER := 2
## #1507 / A2 #1331: freno de caída de 0,3 px/tick cuando vy > 3 px/tick.
const QUICKSAND_BRAKE_THRESHOLD := 3 * 256
const QUICKSAND_BRAKE_STEP := 77
## #1506 / A2 #1330: salto dentro de la arena (vy = -4 px/tick).
const QUICKSAND_JUMP_SPEED := 4 * 256

## Bocas de tuberías verticales (32x8, hotspot 16, 0) y tapas (64x200, hotspot 0, 0).
const VERTICAL_TUBE_MOUTH_BOX := Rect2i(-16, 0, 32, 8)
const VERTICAL_TUBE_COVER_BOX := Rect2i(0, 0, 64, 200)
const VERTICAL_TUBE_UP_COVER_HANDLE := 2382
const VERTICAL_TUBE_DOWN_COVER_HANDLE := 2438
const VERTICAL_TUBE_COVER_LAYER := 3
## Tolerancias para emparejar entrada, salida y tapas de una misma tubería.
const VERTICAL_TUBE_PAIR_X_TOLERANCE := 8
const VERTICAL_TUBE_COVER_X_OFFSET := 48
const VERTICAL_TUBE_COVER_X_TOLERANCE := 4
const VERTICAL_TUBE_COVER_Y_MARGIN := 16
## #1807, #1813 / A2 #1631, #1637: entra apoyado con |vx| < 2 px/tick.
const VERTICAL_TUBE_MAX_ENTRY_SPEED := 2 * 256
## #1809 / A2 #1633 (subida) y #1815 / A2 #1639 (bajada), en subpíxeles/tick.
const VERTICAL_TUBE_SPEED_UP := 6 * 256
const VERTICAL_TUBE_SPEED_DOWN := 7 * 256

# --- A637: enemigos mosquito, avispa y cocodrilo ------------------------------

## moskito (handle 2301; A1 #1847-#1860, A2 #1671-#1684).
const MOSQUITO_WAKE_X := 170
const MOSQUITO_WAKE_Y := 130
const MOSQUITO_FLY_SPEED := 2
const MOSQUITO_DIVE_X := 20
## animation(1): 9 cuadros a speed=80 (acumulador Fusion +80/tick, paso 100) = 12 ticks.
const MOSQUITO_TURN_TICKS := 12
const MOSQUITO_DIVE_SPEED := 5
const MOSQUITO_ANIM_FLY := 0
const MOSQUITO_ANIM_TURN := 1
const MOSQUITO_ANIM_DIVE := 2
const MOSQUITO_DIVE_SOUND := "Something is falling"
## Imágenes 3545/3549 (39x22, hs 19,11 / 20,11) y 3571/3572 (12x39, hs 0,20).
const MOSQUITO_BOX_RIGHT := Rect2i(-19, -11, 39, 22)
const MOSQUITO_BOX_LEFT := Rect2i(-20, -11, 39, 22)
const MOSQUITO_BOX_DIVE := Rect2i(0, -20, 12, 39)
const MOSQUITO_DIVE_FOOT_X := 6
const MOSQUITO_DIVE_FOOT_Y := 18

## Robo-wasp (handle 2376), Waspbullet (handle 2465) y estela Shooterbullet 2 (handle 1149).
## A1 #1863-#1891, A2 #1687-#1715.
const ROBO_WASP_WAKE_X := 170
const ROBO_WASP_WAKE_Y := 130
const ROBO_WASP_APPROACH_SPEED := 2
const ROBO_WASP_BRAKE_DIST := 80
const ROBO_WASP_FIRE_TICK := 30
const ROBO_WASP_PAUSE_TICKS := 60
const ROBO_WASP_RETREAT_SPEED := 3
const ROBO_WASP_RESET_DIST := 200
const ROBO_WASP_ANIM_FLY := 0
const ROBO_WASP_ANIM_SHOOT := 6
const ROBO_WASP_LAYER := 1
## Imágenes 1836/1880 (52x30, hs 26,15 / 25,15) y 1865/1867 (37x37, hs 14,13 / 22,13).
const ROBO_WASP_BOX_FLY_RIGHT := Rect2i(-26, -15, 52, 30)
const ROBO_WASP_BOX_FLY_LEFT := Rect2i(-25, -15, 52, 30)
const ROBO_WASP_BOX_SHOOT_RIGHT := Rect2i(-14, -13, 37, 37)
const ROBO_WASP_BOX_SHOOT_LEFT := Rect2i(-22, -13, 37, 37)
## Action point de animation(6) en A == 30 (cuadro 1: 1863/1884 -> ±5, +22).
const ROBO_WASP_MUZZLE_X := 5
const ROBO_WASP_MUZZLE_Y := 22
const ROBO_WASP_BULLET_HANDLE := 2465
const ROBO_WASP_TRAIL_HANDLE := 1149
const ROBO_WASP_TRAIL_TICKS := 11
## Movimiento Ball speed=20 (20/8 = 2,5 px/tick) a 45° hacia abajo (dir 28 / dir 20).
const WASP_BULLET_SPEED := 2.5
const WASP_BULLET_BOX := Rect2i(-3, -3, 7, 7)
const WASP_BULLET_MARGIN_X := 50
const WASP_BULLET_MARGIN_Y := 20

## crocodile (A1, handle 2468) / Active 12 (A2, handle 2476); topes Active 59 y Active 61.
## A1 #1827-#1844, A2 #1651-#1668. Velocidad en décimas de px/tick (sin deriva float).
const CROCODILE_PATROL_TENTHS := 10
const CROCODILE_CHARGE_TENTHS := 30
const CROCODILE_ACCEL_TENTHS := 1
const CROCODILE_CHARGE_X := 80
const CROCODILE_CHARGE_Y := 130
## Imágenes 3575/3580 (56x23, hs 25,12 / 30,12) y topes 3576/3578 (30x23, hs -1,12).
const CROCODILE_BOX_RIGHT := Rect2i(-25, -12, 56, 23)
const CROCODILE_BOX_LEFT := Rect2i(-30, -12, 56, 23)
const CROCODILE_STOP_BOX := Rect2i(1, -12, 30, 23)

# --- A640: interruptor con puerta, bloques que caen o explotan y pilar --------

## Interruptor con puerta vertical ('switch 2' + 'switchdoor 2'; A1 #325-#340).
## switch 2: 32x16, hotspot (16, 15). switchdoor 2: 35x128, hotspot (0, 0).
const SWITCH_DOOR_HALF_W := 17
const SWITCH_DOOR_HALF_H := 64
const SWITCH_DOOR_SW_HALF_W := 16
const SWITCH_DOOR_SW_HALF_H := 8
const SWITCH_DOOR_SW_CENTER_DY := -7
const SWITCH_DOOR_STEP := 2
const SWITCH_DOOR_OPEN_TICKS := 60
const SWITCH_DOOR_PRESS_BOX := Rect2i(-16, -15, 32, 16)
const SWITCH_DOOR_FEET_MARGIN := 2
const SWITCH_DOOR_SOUND := "Blip"

## Bloques que caen ('Active 13' y 'Active 17'; A2 #136-#139, #143-#149).
## Bloque: 128x76, hotspot (0, 0). Tope ('Active 15'): 128x16, hotspot (0, 2).
## Disparador ('Trigger'): 128x14, hotspot (0, 0).
const FALLING_BLOCK_HALF_W := 64
const FALLING_BLOCK_HALF_H := 38
const FALLING_BLOCK_STEP := 1
const FALLING_BLOCK_ALT_TRIGGER_DX := 15
const FALLING_BLOCK_STOP_BOX := Rect2i(0, -2, 128, 16)
const FALLING_BLOCK_TRIGGER_BOX := Rect2i(0, 0, 128, 14)

## Bloque explosivo ('Active 14' y onda 'Active 60'; A1 #348-#356, A2 #153-#161).
## Bloque: 45x48, hotspot (22, 24). Onda: 52x56, hotspot (25, 28).
const EXPLODING_BLOCK_HALF_W := 22
const EXPLODING_BLOCK_HALF_H := 24
const EXPLODING_BLOCK_FUSE_TICKS := 60
const EXPLODING_BLOCK_BLAST_BOX := Rect2i(-25, -28, 52, 56)
const EXPLODING_BLOCK_EFFECT := "Effects_Explosion01"
const EXPLODING_BLOCK_SOUND := "Explosion"

## Pilar aplastante ('Active 63'; A1 #312-#313, #1497-#1503; A2 #114-#115, #1321-#1327).
## Imagen 3591: 77x146, hotspot (-6, -10) -> centro en (+44, +83) del hotspot.
const CRUSHING_PILLAR_HALF_W := 38
const CRUSHING_PILLAR_HALF_H := 73
const CRUSHING_PILLAR_HOTSPOT_OFFSET := Vector2i(44, 83)
const CRUSHING_PILLAR_RISE_END := 121
const CRUSHING_PILLAR_FALL_START := 180
const CRUSHING_PILLAR_FALL_END := 196
const CRUSHING_PILLAR_CYCLE_END := 250
const CRUSHING_PILLAR_RISE_SUB := 128       # 0,5 px/tick
const CRUSHING_PILLAR_FALL_SUB := 1024      # 4 px/tick
const CRUSHING_PILLAR_SLAM_TICK := 195
const CRUSHING_PILLAR_SOUND_RANGE := 250
const CRUSHING_PILLAR_SOUND := "45"
