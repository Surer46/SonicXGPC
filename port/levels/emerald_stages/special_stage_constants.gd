class_name SpecialStageConstants
extends RefCounted
## Constantes numéricas de las fases especiales (frame 6 del original).
## Ningún número de simulación se escribe fuera de este archivo.

## Factor único de velocidad sobre la simulación (decisión de Zuy: 1,2x).
const SPEED_FACTOR := 1.2
const TICK_RATE := 60

## Viewport base del frame 6 en el original (320x240).
const VIEW_WIDTH := 320.0
const VIEW_HEIGHT := 240.0

## Pistas (SpecialControl 2.P: 0 = abajo, 1 = arriba).
const TRACK_BOTTOM := 0
const TRACK_TOP := 1

## Carriles de anillos y bombas sueltas (AltVal A).
const LANE_CENTER := 0
const LANE_RIGHT := 1
const LANE_LEFT := 2

## Carriles de filas de bombas (BombRowLeft1 .. BombRowRight2).
const ROW_LANE_FAR_LEFT := 0
const ROW_LANE_MID_LEFT := 1
const ROW_LANE_CENTER := 2
const ROW_LANE_MID_RIGHT := 3
const ROW_LANE_FAR_RIGHT := 4

## Avance del escáner de recorrido (#23, #24) e intro (#8, #9).
const SCANNER_STEP_PER_TICK := 0.1
const SCANNER_HOTSPOT_Y := 7
const INTRO_WAIT_TICKS := 200.0
const STAGE_COUNT := 7
const DEFECT_STAGE_NUMBER := 3

## Acercamiento de objetos (#88, SpecialControl 2.F = 3).
const APPROACH_RATE := 0.03
const INITIAL_DEPTH := 1.0

## Movimiento lateral del jugador (#399-#409).
const PLAYER_START_X := 160.0
const PLAYER_MIN_X := 40.0
const PLAYER_MAX_X := 280.0
const PLAYER_ACCEL := 0.2
const PLAYER_MAX_VX := 3.0
const PLAYER_GROUND_DECEL := 0.2
const PLAYER_AIR_DECEL := 0.05
const PLAYER_STOP_VX := 0.3

## Doble toque lateral (#417-#424, SpecialControl.D = 15).
const DOUBLE_TAP_WINDOW := 15.0
const DOUBLE_TAP_MIN_GAP := 2.0
const DOUBLE_TAP_DASH_VX := 5.0

## Movimiento vertical, salto y cambio de pista (#427-#456).
const SHADOW_BOTTOM_Y := 208.0
const SHADOW_TOP_Y := 18.0
const PLAYER_GROUND_OFFSET_Y := 20.0
const BOTTOM_GROUND_Y := 188.0
const TOP_GROUND_Y := 38.0
const JUMP_FORCE := 6.0
const GRAVITY_HOLD := 0.22
const GRAVITY_RELEASE := 0.32
const MAX_FALL_VY := 5.0
const SWITCH_SHADOW_TICKS := 40.0
const FLIP_ANGLE_BOTTOM := 0.0
const FLIP_ANGLE_TOP := 180.0
const FALL_OUT_BOTTOM_Y := 260.0
const FALL_OUT_TOP_Y := -20.0

## Caja de colisión del jugador (Special Sonic anim 1: 32x45, hotspot 16,23).
const PLAYER_HITBOX_HALF_W := 16.0
const PLAYER_HITBOX_TOP := 23.0
const PLAYER_HITBOX_BOTTOM := 22.0

## Golpe de bomba y dispersión de anillos (#322-#347).
const HURT_TICKS := 40.0
const HURT_BOUNCE_VY := -4.0
const HURT_SPIN_STEP := 15.0
const HURT_SPIN_MAX := 360.0
const MAX_RINGS_LOST_PER_HIT := 5
const MAX_SCATTER_RINGS := 32
const SCATTER_RING_BATCH := 16
const SCATTER_INIT_SPEED := 4.0
const SCATTER_STEP_DEC := 2.0
const SCATTER_BASE_ANGLE_DEG := 11.25
const SCATTER_ANGLE_STEP_DEG := 22.5
const SCATTER_TOP_ANGLE_OFFSET_DEG := 180.0
const SCATTER_GRAVITY := 0.09375
const SCATTER_SCALE_GROWTH := 1.02
const SCATTER_MAX_SCALE := 5.0
const SCATTER_MAX_AGE := 312.0
const EXPLOSION_COUNT := 3
const EXPLOSION_OFFSET_Y := 10.0
const EXPLOSION_JITTER_RANGE := 16
const EXPLOSION_JITTER_BIAS := 8

## Proyección 2.5D de anillos y bombas (#355-#372).
const RING_BASE_Y_BOTTOM := 138.0
const RING_BASE_Y_TOP := 88.0
const BOMB_BASE_Y_BOTTOM := 136.0
const BOMB_BASE_Y_TOP := 88.0
const OBJ_CENTER_X := 160.0
const OBJ_RIGHT_X0 := 157.0
const OBJ_LEFT_X0 := 163.0
const OBJ_SIDE_X_FACTOR := 0.4
const OBJ_DEPTH_Y_DIV := 3.0
const OBJ_SIDE_COS := 0.7071067811865476
const RING_SCALE_DIV := 70.0
const RING_SIDE_SCALE_MULT := 0.6
const RING_BASE_SIZE := 16.0
const BOMB_CENTER_SCALE_DIV := 140.0
const BOMB_CENTER_SCALE_MULT := 1.2
const BOMB_SIDE_SCALE_DIV := 200.0
const BOMB_SIDE_SCALE_MULT := 1.1
const BOMB_SINGLE_BASE_SIZE := 32.0
const BOMB_ROW_BASE_SIZE := 25.0
## Desplazamiento horizontal del centro de cada bomba de fila respecto a X=160,
## derivado de los hotspots [74, 43, 13, -18, -49] y ancho 25 px en el .mfa.
const BOMB_ROW_CENTER_OFFSETS := [-61.5, -30.5, -0.5, 30.5, 61.5]

## Ventanas de profundidad para contacto (#184, #185, #322-#324).
const RING_CENTER_MIN_DEPTH := 139.0
const RING_CENTER_MAX_DEPTH := 190.0
const RING_SIDE_MIN_DEPTH := 190.0
const RING_SIDE_MAX_DEPTH := 220.0
const BOMB_CENTER_MIN_DEPTH := 139.0
const BOMB_CENTER_MAX_DEPTH := 190.0
const BOMB_SIDE_MIN_DEPTH := 180.0
const BOMB_SIDE_MAX_DEPTH := 220.0
const BOMB_ROW_MIN_DEPTH := 139.0
const BOMB_ROW_MAX_DEPTH := 190.0

## Márgenes de borrado fuera de pantalla (#361-#372).
const RING_DESPAWN_MARGIN := 16.0
const BOMB_DESPAWN_MARGIN_BOTTOM := 100.0
const BOMB_DESPAWN_MARGIN_TOP := 50.0

## Pistas que aparecen y desaparecen (#50-#57, #555-#571).
const ROAD_DESTROY_WARNING_TICKS := 60.0
const ROAD_FADE_MAX := 128.0
const ROAD_FADE_STEP := 8.0

## Avisos y fundidos en tiempo real (no escalados por SPEED_FACTOR).
const START_FADE_DELAY_TICKS := 30
const START_FADE_TOTAL_TICKS := 180
const NOTICE_RING_GOAL_TICKS := 120
const NOTICE_RING_CHECK_TICKS := 120
const NOTICE_TOP_APPEAR_DELAY := 20
const NOTICE_TOP_APPEAR_TICKS := 140
const NOTICE_FADE_MAX := 128
const NOTICE_FADE_STEP := 8
const FAIL_FADE_TICKS := 60
const FAIL_EXIT_TICKS := 80

## Meta de esmeralda y secuencia de victoria (#469-#488).
const EMERALD_MAX_DEPTH := 70.0
const EMERALD_START_Y := 140.0
const EMERALD_RISE_PER_TICK := 0.02
const EMERALD_SCALE_DIV := 140.0
const EMERALD_SCALE_MULT := 1.3
const EMERALD_SOUND_TICKS := 30
const WIN_FADE_TICKS := 200
const WIN_CLEAR_JINGLE_TICKS := 300
const WIN_FADE_STEP := 8
const PERFECT_BONUS := 10000
const RING_BONUS_MULT := 100

## Datos exportados de las fases especiales.
const STAGES_JSON_PATH := "res://assets/special_stages/stages.json"
