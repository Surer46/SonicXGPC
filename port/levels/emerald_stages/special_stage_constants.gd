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
const START_FADE_TOTAL_TICKS := 200
## Los fundidos de entrada y salida duran unos 43 ticks (128 / 3).
const START_FADE_STEP := 3
const NOTICE_RING_GOAL_TICKS := 120
const NOTICE_RING_CHECK_TICKS := 120
const NOTICE_TOP_APPEAR_DELAY := 20
const NOTICE_TOP_APPEAR_TICKS := 140
const NOTICE_FADE_MAX := 128
const NOTICE_FADE_STEP := 8
const FAIL_FADE_TICKS := 60
const FAIL_EXIT_TICKS := 110

## Meta de esmeralda y secuencia de victoria (#469-#488).
const EMERALD_MAX_DEPTH := 70.0
const EMERALD_START_Y := 140.0
const EMERALD_RISE_PER_TICK := 0.02
const EMERALD_SCALE_DIV := 140.0
const EMERALD_SCALE_MULT := 1.3
const EMERALD_SOUND_TICKS := 30
const WIN_FADE_TICKS := 200
const WIN_CLEAR_JINGLE_TICKS := 300
const WIN_FADE_STEP := 3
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
## Las líneas amarillas ocupan de x = 112 a 208 en la textura: su centro y la
## distancia al borde exterior, que es el de la pista (ROAD_OUTER_*).
const MODE7_LINE_CENTER := 160.5
const MODE7_LINE_HALF_W := 48.5
const MODE7_V_SCALE := 2200.0
## Los marcos son barras con altura (Zuy, A344): cuánto suben sobre la pista, en
## parte de la altura de la cámara, qué parte del ancho deja libre la barra y el
## tono de su cara interior.
const RAIL_HEIGHT := 0.12
const RAIL_INNER_RATIO := 0.79
const RAIL_SIDE_SHADE := Color(0.62, 0.42, 0.2)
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

## Anillos y bombas asoman a la vez, al llegar al final visible de la pista. En el
## original la fila de bombas se adelantaba como puntos rojos (Zuy, 2026-12-25).
const OBJ_VISIBLE_DEPTH := 12.0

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
const FAIL_FADE_DURATION := 45.0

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
## Cifras 0 a 9 de los contadores.
const DIGIT_HANDLES := ["53", "121", "2347", "2363", "2364", "2365", "2366", "2367", "2368", "2369"]
const OBJ_RESULTS_TITLE := "GetEmeraldText"
const OBJ_RESULTS_SUPER_MSG := "Active 17"
const OBJ_RESULTS_RING_BONUS := "RingBonusText"
const OBJ_RESULTS_PERFECT := "PerfectText"
const OBJ_RESULTS_TOTAL := "TotalText"

## Esmeraldas medianas (frame 51, HYPER) y grandes de resultados (frame 6, SUPER).
const EMERALD_CHAOS_MED_OBJECTS := [
	"Green Emerald",
	"L. Blue Emerald",
	"Purple Emerald",
	"Orange Emerald",
	"Blue Emerald",
	"Grey / Silver Emerald",
	"Red Emerald",
]
const EMERALD_SUPER_SMALL_OBJECTS := [
	"1green",
	"2lightblue",
	"3pink",
	"4orange",
	"5blue",
	"6silver",
	"7red",
]
const EMERALD_CHAOS_SMALL_PATHS := [
	"res://assets/ui/esmeraldas/verde.png",
	"res://assets/ui/esmeraldas/azul_claro.png",
	"res://assets/ui/esmeraldas/morada.png",
	"res://assets/ui/esmeraldas/naranja.png",
	"res://assets/ui/esmeraldas/azul.png",
	"res://assets/ui/esmeraldas/gris.png",
	"res://assets/ui/esmeraldas/roja.png",
]
const STONE_SOURCE_OBJECT := "6silver"
const PURPLE_STAGE_INDEX := 2

## Presentación de la demo de 2007 (SpecialStageCard): su segundo en blanco, la
## entrada, los 85 ticks de deriva y la salida. Acaba antes de INTRO_WAIT_TICKS.
const CARD_ENTER_START_TICK := 60
const CARD_ENTER_END_TICK := 76
const CARD_EXIT_START_TICK := 161
const CARD_EXIT_END_TICK := 193

const HUD_LAYER := 10
## Marcador de la demo de 2007 (su frame 8, pantalla de 320x240). Los números van
## por su esquina inferior derecha. RINGS se ancla a la izquierda y TIME a la derecha.
const HUD_ASSETS := "res://assets/special_stages/demo_hud/"
const HUD_RINGS_PANEL := Rect2(13.0, 78.0, 76.0, 82.0)
const HUD_SLASH_POS := Vector2(38.0, 117.0)
const HUD_RINGS_POS := Vector2(46.0, 126.0)
const HUD_GOAL_POS := Vector2(83.0, 145.0)
const HUD_TIME_PANEL := Rect2(233.0, 78.0, 75.0, 82.0)
const HUD_TIME_POS := Vector2(296.0, 137.0)
## En móvil los dos discos van más arriba: RINGS tocaba la palanca (Zuy).
const HUD_MOBILE_RAISE := 20.0
## Aparece fundiéndose al irse la tarjeta (eventos 29, 30 y 70 de la demo).
const HUD_SHOW_TICK := CARD_EXIT_START_TICK
const HUD_FADE_TICKS := 26
## Segundos de la cuenta atrás por fase (eventos 238 a 244). El recorrido acaba
## antes: aquí el tiempo solo informa.
const TIME_START := [125, 125, 125, 125, 125, 125, 150]
const HUD_GOAL_WIDE_THRESHOLD := 100
## Marcador clásico del original (frame 6, pantalla de 320x240).
const OBJ_HUD_LABEL := "GUI_ScoreTimeRings "
const OBJ_HUD_SLASH := "Active 60"
const HUD_CLASSIC_LABEL_POS := Vector2(13.0, 53.0)
const HUD_CLASSIC_SLASH_POS := Vector2(34.0, 109.0)
const HUD_CLASSIC_RINGS_POS := Vector2(34.0, 118.0)
const HUD_CLASSIC_GOAL_POS := Vector2(60.0, 127.0)
const HUD_CLASSIC_RECT := Rect2(7.0, 88.0, 63.0, 39.0)
## #84: con metas de tres cifras, la meta se corre a la derecha.
const HUD_GOAL_WIDE_SHIFT_X := 10.0

## Botón de pausa táctil (decisión de Zuy, arriba y en el centro de la pantalla).
const TOUCH_PAUSE_ANCHOR := TouchLayout.ANCHOR_TOP_CENTER
const TOUCH_PAUSE_MARGIN := Vector2i(0, 8)
const TOUCH_HIDDEN_PIECES: Array[String] = ["super", "cambio"]
const NOTICE_MIN_TOP_GAP := 6.0
const PAUSE_TITLE_TEXTURE := "res://assets/final_fall/images/7684.png"

## Resultados (#485-#522).
const RESULTS_LAYER := 12
const RESULTS_SLIDE_DISTANCE := 300.0
const RESULTS_SLIDE_STEP := 15.0
const RESULTS_TITLE_SLIDE_TICK := 30
const RESULTS_RING_SLIDE_TICK := 50
const RESULTS_PERFECT_SLIDE_TICK := 70
const RESULTS_TOTAL_SLIDE_TICK := 90
const RESULTS_EMERALD_REVEAL_TICK := 100
const RESULTS_EMERALD_FADE_STEP := 8
const RESULTS_HYPER_RISE_TICKS := 48
const RESULTS_HYPER_RISE_HEIGHT := 21.0
const RESULTS_HYPER_SPARKLE_TICKS := 24
const RESULTS_TALLY_START_TICK := 400
const RESULTS_TALLY_STEP := 100
const RESULTS_BLIP_INTERVAL_TICKS := 3
const RESULTS_EXIT_FADE_NORMAL := 100
const RESULTS_EXIT_DONE_NORMAL := 165
const RESULTS_SUPER_MSG_TICK := 150
const RESULTS_SUPER_SLIDE_DISTANCE := 390.0
const RESULTS_SUPER_SLIDE_STEP := 14.0
const RESULTS_EXIT_FADE_ALL_SEVEN := 300
const RESULTS_EXIT_DONE_ALL_SEVEN := 365
const RESULTS_EXIT_FADE_TICKS := 60.0

## Posiciones base de resultados (sobre 320x224 centrado en la vista ancha).
const RESULTS_TITLE_POS := Vector2(161.0, 48.0)
const RESULTS_EMERALD_XS := [70.0, 100.0, 130.0, 160.0, 190.0, 220.0, 251.0]
const RESULTS_EMERALD_Y := 94.0
## HYPER: las Super Emeralds de piedra van al doble de tamaño (36x24) y más
## separadas, para que se lea que las chicas salen de ellas.
const RESULTS_HYPER_STONE_PATH := "res://assets/special_stages/super_piedra.png"
const RESULTS_HYPER_XS := [40.0, 80.0, 120.0, 160.0, 200.0, 240.0, 280.0]
const RESULTS_HYPER_STONE_Y := 97.0
const RESULTS_LABEL_X := 142.0
const RESULTS_RING_LABEL_Y := 122.0
const RESULTS_PERFECT_LABEL_Y := 121.0
const RESULTS_TOTAL_LABEL_Y := 122.0
const RESULTS_COUNTER_RIGHT_X := 230.0
const RESULTS_RING_VALUE_Y := 134.0
const RESULTS_PERFECT_VALUE_Y := 153.0
const RESULTS_TOTAL_VALUE_Y := 172.0
const RESULTS_BG_COLOR := Color(248.0 / 255.0, 248.0 / 255.0, 248.0 / 255.0, 1.0)
const RESULTS_STONE_TINT := Color(0.58, 0.58, 0.62, 1.0)

## Audio de las fases especiales (frame 6).
const MUSIC_SPECIAL_STAGE := "Special Stage"
const MUSIC_SPECIAL_STAGE_VOLUME := 75
const SFX_RING := "Sound_Ring"
const SFX_JUMP := "jump"
const SFX_TRACK_SWITCH := "Something is falling"
const SFX_BOMB_HIT := "2c"
const SFX_LOSE_RINGS := "Sound_LoseRings"
const SFX_RING_CHECK_PASS := "49"
const SFX_RING_CHECK_FAIL := "S3K_B2"
const SFX_ROAD_APPEAR := "Island restored!"
const SFX_ROAD_DISAPPEAR := "Road disappeared"
const SFX_FALL_VOID := "You missed the road"
const SFX_WARP_FADE := "S3K_6A"
const SFX_EMERALD_SPAWN := "1d"
const SFX_STAGE_CLEAR := "zoneend"
const SFX_RESULTS_BLIP := "Blip"
const SFX_RESULTS_JINGLE := "Jingle"
const SFX_SUPER_UNLOCKED := "54"

## Entrada por el anillo gigante (F9 #1944-#1947): destello y EnterSS a los 30
## ticks de tocarlo y cambio de pantalla a los 90. El destello es la imagen
## blanca de «Ring Flash», estirada a la pantalla.
const DEPART_FLASH_TICK := 30
const DEPART_FLASH_FADE_TICKS := 40
const DEPART_CHANGE_TICK := 110
const DEPART_FLASH_TEXTURE := "res://assets/final_fall/images/9431.png"
const DEPART_LAYER := 90

## Argumentos para probar una fase sin menú (solo depuración).
const ARG_STAGE := "--stage="
const ARG_CHARACTER := "--character="
