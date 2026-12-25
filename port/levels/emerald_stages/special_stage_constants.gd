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
const ANIMATIONS_JSON_PATH := "res://assets/special_stages/animations.json"
const MANIFEST_JSON_PATH := "res://assets/special_stages/images/manifest.json"
const ROAD_SHADER_PATH := "res://levels/emerald_stages/special_stage_road.gdshader"
const SCENE_PATH := "res://levels/emerald_stages/special_stage.tscn"

## Ventana base original (320x224 en 4:3) para centrar en 16:9 / 16:10 sin estirar.
const BASE_VIEW_WIDTH := 320.0
const BASE_VIEW_HEIGHT := 224.0

## Pistas y proyección Mode 7 (#52, #88, #556-#570).
const ROAD_BOTTOM_HORIZON_Y := 140.0
const ROAD_TOP_HORIZON_Y := 85.0
const ROAD_TEX_WIDTH := 336.0
const ROAD_TEX_HEIGHT := 100.0
const ROAD_OUTER_BASE_HALF_W := 6.5
const ROAD_OUTER_SLOPE := 2.48
const ROAD_INNER_SLOPE := 2.02
const ROAD_BOTTOM_BASE_TRANSP := 50.0
const ROAD_TOP_BASE_TRANSP := 32.0
const ROAD_WARN_STEP := 4.0
const MODE7_TEX_HANDLE := "6855"
const MODE7_SCROLL_PER_TICK := 3.0
const MODE7_REF_DY := 56.0
const MODE7_V_SCALE := 2200.0
const MODE7_TEX_WIDTH := 320.0
const MODE7_TEX_HEIGHT := 200.0

## Fondo espacial y estrellas (#542-#544).
const BACKDROP_SPACE_HANDLE := "6916"
const BACKDROP_PLANET_HANDLE := "6907"
const BACKDROP_PLANET_X := 217.0
const BACKDROP_PLANET_Y := -35.0
const STARS_FAR_HANDLE := "6914"
const STARS_MID_HANDLE := "6908"
const STARS_BIG_HANDLE := "6904"
const STARS_FAR_SPEED := 0.02
const STARS_MID_SPEED := 0.1
const STARS_BIG_SPEED := 0.2
const STARS_TILE_W := 224.0
const STARS_TILE_H := 247.0

## Sombras (#377-#395, #443-#453, #564, #568).
const SHADOW_BASE_TRANSP := 90.0
const SHADOW_AIR_SCALE_DIV := 120.0
const SHADOW_HIDE_TOP_Y := -50.0
const SHADOW_HIDE_BOTTOM_Y := 290.0
const RING_SHADOW_OFFSET_BASE := 2.0
const RING_SHADOW_OFFSET_SCALE := 10.0
const BOMB_SHADOW_OFFSET_BASE := 4.0
const BOMB_SHADOW_OFFSET_SCALE := 10.0

## Orden de profundidad respecto al jugador (#536-#539).
const FRONT_DEPTH_CENTER := 190.0
const FRONT_DEPTH_SIDE_RING := 240.0

## Animaciones y personaje (#98-#100, #411-#414, #576-#579).
const RING_ANIM_TICK_DIV := 4.0
const RING_ANIM_FRAME_COUNT := 10
const PLAYER_TILT_PER_VX := 3.0
const TAILS_OFFSET_Y := -7.0
const ANIM_SPEED_SCALE := 100.0
const ANIM_IDLE := 0
const ANIM_RUN := 1
const ANIM_JUMP := 7
const ANIM_HURT := 13
const SPARKLE_ANIM := 4
const EXPLOSION_ANIM := 0

## Posiciones de avisos en coordenadas base (#35-#42, #52-#57, #71-#82).
const NOTICE_RING_GOAL_POS := Vector2(163.0, 113.0)
const NOTICE_RING_CHECK_POS := Vector2(160.0, 113.0)
const NOTICE_TOP_APPEAR_POS := Vector2(160.0, 113.0)
const FADE_COLOR := Color(248.0 / 255.0, 248.0 / 255.0, 248.0 / 255.0, 1.0)
const FAIL_FADE_DURATION := 20.0

## Handles de objetos de arte en animations.json.
const OBJ_ROAD_BOTTOM := "RoadBottom"
const OBJ_ROAD_TOP := "RoadTop"
const OBJ_SONIC := "Special Sonic"
const OBJ_TAILS := "Special Tails"
const OBJ_KNUCKLES := "Special Knuckles"
const OBJ_SHADOW_PLAYER := "SonicShadowBottom"
const OBJ_RING := "Object_Ring Fake"
const OBJ_MOVING_RING := "Object_MovingRing"
const OBJ_RING_SHADOW := "RingShadow"
const OBJ_RING_SPARKLE := "Active 24"
const OBJ_BOMB_SINGLE := "Active 3"
const OBJ_BOMB_SHADOW := "BombShadow"
const OBJ_BOMB_ROWS := [
	"BombRowLeft1",
	"BombRowLeft2",
	"BombRowCentre",
	"BombRight1",
	"BombRowRight2",
]
const OBJ_BOMB_ROW_SHADOWS := [
	"BombShadowLeft",
	"BombShadowLeft 2",
	"BombShadowLeft 3",
	"BombShadowLeft 4",
	"BombShadowLeft 5",
]
const OBJ_EXPLOSION := "Boss Explosion"
const OBJ_EMERALD := "Active 10"
const OBJ_NOTICE_RING_GOAL := "Active 2"
const OBJ_NOTICE_RING_CHECK := "Active 6"
const OBJ_NOTICE_TOP_APPEAR := "Active 7"
