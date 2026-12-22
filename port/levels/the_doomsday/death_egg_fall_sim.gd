class_name DeathEggFallSim
extends RefCounted
## Simulación pura y determinista de la cinemática Death Egg Fall (A113).
##
## Reproduce la lógica del frame 8 (handle 9) de Clickteam Fusion a 60 Hz fijos
## con un acumulador exacto de 47 Hz para los contadores lógicos del original y
## temporizadores en tiempo real (60 Hz) para Timer y transiciones CCTrans.dll.
## No conoce nodos ni texturas: expone actors(), fade_alpha(), music_volume()
## y señales para que la presentación dibuje la escena.
## Como en Fusion, toda posición asignada por un evento (SetX/SetY) es entera y
## las divisiones entre enteros son enteras; los movimientos integrados (Bouncing
## Ball, Path, pinball) y las nubes conservan decimales.
##
## Fuente de datos: port/assets/death_egg_fall/escena.json.
## Referencia de eventos: docs/eventos/death-egg-fall.md.
## Decisiones aplicadas: sin Character ni Data.sk, sin humo (#71), Rocket con
## A = 0 (#64), D1-D6 desde el tick 0 (#95-#101), una sola parada de música
## (#110-#112), sin volver el volumen a 100 (#85) y destino Final Fall Acto 1.

signal sound_requested(id: String)
signal music_stopped
signal finished(destino: String)

const ESCENA_JSON_PATH := "res://assets/death_egg_fall/escena.json"
const NEXT_SCENE_PATH := "res://levels/final_fall/final_fall_1.tscn"
const MUSIC_ID := "metal_attacks_cutscene_2007"
const SFX_METAL_ENTRY := "son3k_028b"
const SFX_LASER_1 := "son3k_003b"
const SFX_LASER_2 := "39short"

const FADE_COLOR := Color8(0, 0, 8)
const FRAME_WIDTH := 320.0
const FRAME_HEIGHT := 480.0
const VIEW_HEIGHT := 240.0

## Conversión exacta entre el reloj de la simulación (60 Hz) y el framerate del
## original (#4: Storyboard code=16 [47]).
const REAL_HZ := 60
const LOGICAL_HZ := 47

## Acumulador de animación al estilo de Fusion (igual que PlayerAnimator).
const FRAME_STEP := 100
const ANIM_SPEED_MAX := 100

## Temporizadores en tiempo real (ms -> ticks exactos a 60 Hz).
const SKIP_HINT_SHOW_MS := 3000
const SKIP_HINT_HIDE_MS := 10000
const SKIP_HINT_SHOW_TICKS := SKIP_HINT_SHOW_MS * REAL_HZ / 1000
const SKIP_HINT_HIDE_TICKS := SKIP_HINT_HIDE_MS * REAL_HZ / 1000
const FADE_IN_MS := 500
const FADE_OUT_MS := 450
const FADE_IN_TICKS := FADE_IN_MS * REAL_HZ / 1000
const FADE_OUT_TICKS := FADE_OUT_MS * REAL_HZ / 1000
const EXPLOSION_INTERVAL_MS := 30
const EXPLOSION_INTERVAL_TICKS_MS := EXPLOSION_INTERVAL_MS * REAL_HZ

## División estándar de velocidad de movimiento Bouncing Ball / Path de Fusion.
const FUSION_SPEED_DIV := 8.0
const FUSION_DIR_COUNT := 32.0

## Handles de objetos en escena.json.
const HANDLE_ME_2 := 803
const HANDLE_FLICKY_1 := 806
const HANDLE_SUPER_SONIC := 808
const HANDLE_ROCKET := 810
const HANDLE_EMERALD_SPARKLE := 811
const HANDLE_DEATH_EGG := 815
const HANDLE_ACTIVE_2 := 820
const HANDLE_SUPER_SONIC_2 := 822
const HANDLE_SMALL_MEDIUM_CLOUD := 823
const HANDLE_ISLAND := 826
const HANDLE_ACTIVE_3 := 831
const HANDLE_SMALL_CLOUD := 834
const HANDLE_ME := 836
const HANDLE_AO5 := 837
const HANDLE_TORNADO := 842
const HANDLE_SKIP_HINT := 844
const HANDLE_FLICKY_3 := 845
const HANDLE_MEDIUM_CLOUD := 849
const HANDLE_AO44 := 850
const HANDLE_LARGE_CLOUD := 851
const HANDLE_AO20 := 855
const HANDLE_FLICKY_8 := 856
const HANDLE_LASER_1 := 821
const HANDLE_LASER_2 := 841
const HANDLE_EXPLOSION := 765
const HANDLE_EXPLOSION_2 := 741
const HANDLE_BOSS_EXPLOSION := 759

const HANDLE_D1 := 848
const HANDLE_D2 := 832
const HANDLE_D3 := 802
const HANDLE_D4 := 819
const HANDLE_D5 := 846
const HANDLE_D6 := 816

const CLOUD_SPEEDS := {
	HANDLE_SMALL_CLOUD: 1.0,
	HANDLE_SMALL_MEDIUM_CLOUD: 2.5,
	HANDLE_MEDIUM_CLOUD: 4.0,
	HANDLE_LARGE_CLOUD: 6.0,
}

## Parámetros decodificados de Bouncing Ball para D1..D6 (§1.3 de death-egg-fall.md).
const DEBRIS_SPECS := {
	HANDLE_D1: {"dir": 27, "speed": 60},
	HANDLE_D2: {"dir": 28, "speed": 54},
	HANDLE_D3: {"dir": 29, "speed": 43},
	HANDLE_D4: {"dir": 28, "speed": 51},
	HANDLE_D5: {"dir": 30, "speed": 76},
	HANDLE_D6: {"dir": 31, "speed": 47},
}

## Parámetros de ruta decodificados de Active object 20 (Metal Sonic embistiendo).
const AO20_START := Vector2(-82.0, 91.0)
const AO20_END := Vector2(410.0, 377.0)
const AO20_FUSION_SPEED := 100.0

## Semilla fija para reproducibilidad determinista del azar de la simulación.
const RNG_SEED := 0x44454601

## Música y progresión de la línea de tiempo.
const MUSIC_INITIAL_VOLUME := 80
const MUSIC_FADE_STEP := 2
const SUPER_SONIC_TARGET := Vector2(160.0, 120.0)
const SUPER_SONIC_WAIT_LIMIT := 50
const CLOUD_SPEED_DECAY := 0.005
const CLOUD_SPEED_Y_RISE := 0.05
const CLOUD_SPEED_Y_FALL := 0.05
const CLOUD_SPEED_RISE := 0.05
const CLOUD_WRAP_Y_MIN := -50.0
const CLOUD_WRAP_Y_RESET := 280.0
const FLICKY_TRIGGER_A := 200
const TORNADO_ADVANCE_START_A := 250
const TORNADO_ADVANCE_END_A := 450
const TORNADO_OSCILLATION_STEP_DEG := 5
const TORNADO_OSCILLATION_AMP := 3.0
const TORNADO_ME_TRIGGER_A := 500
const TORNADO_ME_OFFSET := Vector2(22.0, -83.0)
const TORNADO_AO5_OFFSET := Vector2(34.0, -56.0)
const TORNADO_ROCKET_OFFSET := Vector2(27.0, -10.0)
const TORNADO_TRIGGER_B := 60
const TORNADO_FALL_X_DIV := 15
const TORNADO_EXPLOSION_OFFSET := Vector2(35.0, -40.0)
const TORNADO_EXPLOSION_SPREAD := 15
const ROCKET_EXPLOSION_SPREAD := 25
const ROCKET_Y_DIV := 4
const ROCKET_X_DIV := 6
const AO7_LASER_1_START := 140
const AO7_LASER_1_END := 150
const AO7_LASER_2_START := 200
const AO7_LASER_2_END := 210
const TORNADO_SWITCH_FRAME := 28
## ESTIMADO sobre el vídeo: la animación dañada (vel. 10-80 en el .mfa) llega a
## la imagen 28 unos 60 ticks lógicos después del primer láser.
const TORNADO_HIT_ANIM_SPEED := 47
const LASER_1_START := Vector2(-239.0, 0.0)
const LASER_2_START := Vector2(-233.0, 0.0)
const LASER_1_ORDER := 47
const LASER_2_ORDER := 50
const ACTIVE_2_OFFSET := Vector2(0.0, -10.0)
const SENSOR_MASK_FALL_INITIAL_A := -20
const SENSOR_MASK_FALL_Y_DIV := 4
const SENSOR_MASK_FALL_X_STEP := -2.0
const ME2_FALL_Y_DIV := 25
const ME2_SPARKLE_HANDOFF_Y := 260.0
const ME2_DESTROY_Y := VIEW_HEIGHT + 55.0
const DEBRIS_DESTROY_X := 350.0
const DEATH_EGG_SPEED := 2.0
const DEATH_EGG_INITIAL_DIR := 10
const DEATH_EGG_FALL_DIR := 24
const DEATH_EGG_STOP_Y := -30.0
const BOSS_EXPLOSION_SPREAD := 20
const BOSS_EXPLOSION_MAX_FRAME := 7
const BOSS_EXPLOSION_SPEED := 9.0
const BOSS_EXPLOSION_DIRS: Array[int] = [6, 7, 8, 9, 10]
## #95-#100: cada explosión sale en X(Dn) - 15 + Random(30), igual en Y.
const DEBRIS_EXPLOSION_MIN := -15
const DEBRIS_EXPLOSION_RANDOM := 30
## Los objetos creados quedan delante de lo que los crea (trozos 58..63, Death Egg 53).
const EXPLOSION_ORDER := 49
const DEBRIS_EXPLOSION_ORDER := 70
const BOSS_EXPLOSION_ORDER := 54
const SPARKLE_SPREAD_HALF := 30
const AO44_ASCEND_TICKS := 120
const AO44_COS_STEP_DEG := 3
const AO44_COS_AMP := 4.0
const AO44_ME_OFFSET_Y := -18.0
const ISLAND_ASCEND_STEP := 0.7
const AO44_FADE_TRIGGER_D := 200
const AO44_STOP_MUSIC_D := 246
const AO44_FINISH_D := 250
const OFFSCREEN_LIMIT_Y := 520.0
const OFFSCREEN_LIMIT_LEFT_X := -160.0
const ROCKET_OFFSCREEN_LEFT_X := -120.0

## Orden de dibujo "al frente" para #45 (Active 3).
const FRONT_ORDER := 1000
const DEFAULT_DYNAMIC_ORDER := 50

## ESTIMADO sobre el vídeo (sustituye pinball.mvx: velocidad 46, gravedad 16,
## dirección 12 = arriba a la izquierda). Píxeles por tick lógico.
const SURPRISED_FALL_INITIAL_VX := -2.2
const SURPRISED_FALL_INITIAL_VY := -3.2
const SURPRISED_FALL_GRAVITY := 0.17

## Banda lateral de la vista de 16:9 (427 frente a 320). Las nubes dan la vuelta
## fuera de la banda para no aparecer ni desaparecer a la vista; la escena sube
## cloud_wrap_margin si la vista muestra más (A167).
const CLOUD_WRAP_MARGIN := 54.0
var cloud_wrap_margin := CLOUD_WRAP_MARGIN

static var _cached_escena: Dictionary = {}

var _rng := RandomNumberGenerator.new()
var _escena: Dictionary = {}
var _anim_cache: Dictionary = {}
var _blend_cache: Dictionary = {}
var _image_meta: Dictionary = {}

var _real_tick: int = 0
var _logic_tick: int = 0
var _logic_accum: int = 0
var _exp_ms_accum: int = 0
var _started: bool = false
var _finished: bool = false
var _music_stopped_emitted: bool = false
var _music_volume: int = MUSIC_INITIAL_VOLUME

var _fade_in_elapsed: int = 0
var _fade_out_started: bool = false
var _fade_out_elapsed: int = 0

var _cloud_speed: float = 1.0
var _cloud_speed_y: float = 0.1

var _clouds: Array[Dictionary] = []
var _flickies: Array[Dictionary] = []
var _flickies_started: bool = false
var _debris: Array[Dictionary] = []
var _debris_alive: bool = true

var _super_sonic: Dictionary = {}
var _sensor_mask_pos := Vector2.ZERO
var _sensor_mask_flag_0: bool = false
var _sensor_mask_alt_a: int = 0
var _active_2: Dictionary = {}

var _ao9: Dictionary = {}
var _ao5: Dictionary = {}
var _active_3: Dictionary = {}
var _me2: Dictionary = {}
var _me: Dictionary = {}
var _ao7_flag_0: bool = false
var _ao7_a: int = 0
var _laser_1_triggered: bool = false
var _laser_2_triggered: bool = false
var _laser_1: Dictionary = {}
var _laser_2: Dictionary = {}
var _ao20: Dictionary = {}
var _death_egg: Dictionary = {}
var _ao44: Dictionary = {}
var _island: Dictionary = {}
var _skip_hint: Dictionary = {}

var _rockets: Array[Dictionary] = []
var _super_sonic_2_effects: Array[Dictionary] = []
var _explosions: Array[Dictionary] = []
var _boss_explosions: Array[Dictionary] = []
var _emerald_sparkles: Array[Dictionary] = []
var _next_dyn_id: int = 1


func _init() -> void:
	_escena = _load_escena()
	_index_escena_metadata()
	reset()


## Reinicia toda la simulación a su estado inicial determinista (tick 0).
func reset() -> void:
	_rng = RandomNumberGenerator.new()
	_rng.seed = RNG_SEED

	_real_tick = 0
	_logic_tick = 0
	_logic_accum = 0
	_exp_ms_accum = 0
	_started = false
	_finished = false
	_music_stopped_emitted = false
	_music_volume = MUSIC_INITIAL_VOLUME

	_fade_in_elapsed = 0
	_fade_out_started = false
	_fade_out_elapsed = 0

	_cloud_speed = 1.0
	_cloud_speed_y = 0.1

	_clouds.clear()
	_flickies.clear()
	_flickies_started = false
	_debris.clear()
	_debris_alive = true
	_rockets.clear()
	_super_sonic_2_effects.clear()
	_explosions.clear()
	_boss_explosions.clear()
	_emerald_sparkles.clear()
	_next_dyn_id = 1

	_ao7_flag_0 = false
	_ao7_a = 0
	_laser_1_triggered = false
	_laser_2_triggered = false
	_sensor_mask_flag_0 = false
	_sensor_mask_alt_a = 0
	_sensor_mask_pos = Vector2(166.0, -125.0)

	_super_sonic = _make_actor("super_sonic", HANDLE_SUPER_SONIC, Vector2(19.0, -21.0), 32, 0, 0)
	_super_sonic["alive"] = true
	_super_sonic["alt_a"] = 0

	_active_2 = _make_actor("active_2", HANDLE_ACTIVE_2, Vector2(166.0, -135.0), 84, 0, 0)
	_active_2["visible"] = false

	_ao9 = _make_actor("tornado", HANDLE_TORNADO, Vector2(-68.0, 193.0), 39, 0, 0)
	_ao9["alt_a"] = 0
	_ao9["alt_b"] = 0
	_ao9["alt_c"] = 193.0
	_ao9["alt_d"] = 0
	_ao9["alt_e"] = 0
	_ao9["alt_f"] = 0
	_ao9["flag_4"] = false
	_ao9["flag_5"] = false

	_ao5 = _make_actor("sonic_on_tornado", HANDLE_AO5, Vector2(-36.0, 137.0), 44, 0, 0)
	_ao5["alive"] = false
	_ao5["visible"] = false

	_active_3 = _make_actor("sonic_surprised", HANDLE_ACTIVE_3, Vector2(453.0, 374.0), 86, 0, 0)
	_active_3["visible"] = false
	_active_3["falling"] = false
	_active_3["vx"] = 0.0
	_active_3["vy"] = 0.0

	_me2 = _make_actor("me_2", HANDLE_ME_2, Vector2(160.0, -39.0), 23, 0, 0)
	_me2["alive"] = true
	_me2["alt_a"] = 0
	_me2["alt_h"] = -39.0
	_me2["flag_1"] = false
	_me2["flag_99"] = false

	_me = _make_actor("me", HANDLE_ME, Vector2(165.0, 302.0), 28, 0, 0)
	_me["flag_5"] = false

	_ao20 = _make_actor("metal_sonic_dive", HANDLE_AO20, AO20_START, 54, 0, 0)
	_ao20["active"] = false
	_ao20["done"] = false
	_ao20["visible"] = false

	_death_egg = _make_actor("death_egg", HANDLE_DEATH_EGG, Vector2(291.0, 94.0), 53, 0, 0)
	_death_egg["falling"] = false
	_death_egg["move_vel"] = _fusion_velocity(DEATH_EGG_INITIAL_DIR, DEATH_EGG_SPEED)

	_laser_1 = _make_actor("laser_1", HANDLE_LASER_1, LASER_1_START, LASER_1_ORDER, 0, 0)
	_laser_1["visible"] = false
	_laser_2 = _make_actor("laser_2", HANDLE_LASER_2, LASER_2_START, LASER_2_ORDER, 0, 0)
	_laser_2["visible"] = false

	_ao44 = _make_actor("metal_sonic_me", HANDLE_AO44, Vector2(183.0, 321.0), 55, 0, 0)
	_ao44["alt_a"] = 321.0
	_ao44["alt_b"] = 0
	_ao44["alt_c"] = 0
	_ao44["alt_d"] = 0
	_ao44["flag_0"] = false

	_island = _make_actor("island", HANDLE_ISLAND, Vector2(161.0, 289.0), 6, 0, 0)
	_island["visible"] = false
	_skip_hint = _make_actor("skip_hint", HANDLE_SKIP_HINT, Vector2(17.0, 212.0), 64, 0, 0)
	_skip_hint["visible"] = false

	_populate_instances_from_escena()


## Avanza un tick fijo de 60 Hz.
func step() -> void:
	if _finished:
		return
	if not _started:
		_started = true
		sound_requested.emit(MUSIC_ID)

	_real_tick += 1

	if _fade_in_elapsed < FADE_IN_TICKS:
		_fade_in_elapsed += 1
	if _fade_out_started and _fade_out_elapsed < FADE_OUT_TICKS:
		_fade_out_elapsed += 1

	_skip_hint["visible"] = (_real_tick >= SKIP_HINT_SHOW_TICKS and _real_tick < SKIP_HINT_HIDE_TICKS)

	# Explosiones cada 30 ms reales (#67 cohete, #72 Tornado dañado).
	_exp_ms_accum += 1000
	while _exp_ms_accum >= EXPLOSION_INTERVAL_TICKS_MS:
		_exp_ms_accum -= EXPLOSION_INTERVAL_TICKS_MS
		for r in _rockets:
			var rpos: Vector2 = r["pos"]
			_spawn_explosion(
				HANDLE_EXPLOSION,
				rpos + Vector2(
					float(_rng.randi_range(-ROCKET_EXPLOSION_SPREAD, ROCKET_EXPLOSION_SPREAD)),
					float(_rng.randi_range(-ROCKET_EXPLOSION_SPREAD, ROCKET_EXPLOSION_SPREAD))
				),
				rpos.x
			)
		var tornado_pos: Vector2 = _ao9["pos"]
		if bool(_ao9["flag_4"]) and tornado_pos.x > OFFSCREEN_LIMIT_LEFT_X and tornado_pos.y < OFFSCREEN_LIMIT_Y:
			_spawn_explosion(
				HANDLE_EXPLOSION,
				tornado_pos + TORNADO_EXPLOSION_OFFSET + Vector2(
					float(_rng.randi_range(-TORNADO_EXPLOSION_SPREAD, TORNADO_EXPLOSION_SPREAD)),
					float(_rng.randi_range(-TORNADO_EXPLOSION_SPREAD, TORNADO_EXPLOSION_SPREAD))
				),
				tornado_pos.x
			)

	# Acumulador exacto de 47 ticks lógicos por cada 60 ticks reales.
	_logic_accum += LOGICAL_HZ
	while _logic_accum >= REAL_HZ:
		_logic_accum -= REAL_HZ
		_step_logic()
		if _finished:
			return


## Termina la cinemática en el acto (tecla P / botón de salto).
func skip() -> void:
	if _finished:
		return
	_fade_out_started = true
	_fade_out_elapsed = FADE_OUT_TICKS
	_finish()


func is_finished() -> bool:
	return _finished


func real_tick() -> int:
	return _real_tick


func logic_tick() -> int:
	return _logic_tick


## Opacidad del fundido RGB(0, 0, 8) en [0..1].
func fade_alpha() -> float:
	if _fade_out_started:
		return clampf(float(_fade_out_elapsed) / float(FADE_OUT_TICKS), 0.0, 1.0)
	if _fade_in_elapsed < FADE_IN_TICKS:
		return clampf(1.0 - float(_fade_in_elapsed) / float(FADE_IN_TICKS), 0.0, 1.0)
	return 0.0


## Volumen actual de la música en [0..100].
func music_volume() -> int:
	return _music_volume


## Lista ordenada de actores visibles en este tick (coordenadas del frame 320x480).
func actors() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if bool(_island["visible"]):
		out.append(_export_actor(_island))
	for c in _clouds:
		out.append(_export_actor(c))
	if bool(_me2["alive"]):
		out.append(_export_actor(_me2))
	out.append(_export_actor(_me))
	if bool(_super_sonic["alive"]):
		out.append(_export_actor(_super_sonic))
	for s in _super_sonic_2_effects:
		out.append(_export_actor(s))
	out.append(_export_actor(_ao9))
	if bool(_ao5["alive"]) and bool(_ao5["visible"]):
		out.append(_export_actor(_ao5))
	for r in _rockets:
		out.append(_export_actor(r))
	for e in _explosions:
		out.append(_export_actor(e))
	for be in _boss_explosions:
		out.append(_export_actor(be))
	var egg_pos: Vector2 = _death_egg["pos"]
	if egg_pos.y < OFFSCREEN_LIMIT_Y:
		out.append(_export_actor(_death_egg))
	for laser in [_laser_1, _laser_2]:
		if bool(laser["visible"]):
			out.append(_export_actor(laser))
	if bool(_ao20["visible"]):
		out.append(_export_actor(_ao20))
	out.append(_export_actor(_ao44))
	for sp in _emerald_sparkles:
		out.append(_export_actor(sp))
	if _debris_alive:
		for d in _debris:
			out.append(_export_actor(d))
	if bool(_skip_hint["visible"]):
		out.append(_export_actor(_skip_hint))
	for f in _flickies:
		out.append(_export_actor(f))
	if bool(_active_2["visible"]):
		out.append(_export_actor(_active_2))
	if bool(_active_3["visible"]):
		out.append(_export_actor(_active_3))
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var oa := int(a["order"])
		var ob := int(b["order"])
		if oa != ob:
			return oa < ob
		return String(a["id"]) < String(b["id"])
	)
	return out


func _step_logic() -> void:
	_logic_tick += 1

	# 1. Nubes con paralaje (#50-#56) y wrap usando dimensiones reales (§6 #52).
	for c in _clouds:
		var pos: Vector2 = c["pos"]
		var spd := float(c["speed"])
		pos.x -= spd * _cloud_speed
		pos.y -= spd * _cloud_speed_y
		var hs_x := float(c["hotspot_x"])
		var w := float(c["width"])
		if pos.x - hs_x + w < -cloud_wrap_margin:
			pos.x = FRAME_WIDTH + cloud_wrap_margin + hs_x
		if pos.y < CLOUD_WRAP_Y_MIN:
			pos.y = CLOUD_WRAP_Y_RESET
		c["pos"] = pos

	# 2. Oscilación base del Tornado (#104).
	_ao9["alt_d"] = (int(_ao9["alt_d"]) + TORNADO_OSCILLATION_STEP_DEG) % 360
	var ao9_pos: Vector2 = _ao9["pos"]
	ao9_pos.y = _fusion_int(float(_ao9["alt_c"]) + sin(deg_to_rad(float(_ao9["alt_d"]))) * TORNADO_OSCILLATION_AMP)
	_ao9["pos"] = ao9_pos

	# 3. Entrada y transformación de Super Sonic (#34-#37).
	if bool(_super_sonic["alive"]):
		var ss_pos: Vector2 = _super_sonic["pos"]
		if ss_pos.x < SUPER_SONIC_TARGET.x or ss_pos.y < SUPER_SONIC_TARGET.y:
			if ss_pos.x < SUPER_SONIC_TARGET.x:
				ss_pos.x += 1.0
			if ss_pos.y < SUPER_SONIC_TARGET.y:
				ss_pos.y += 1.0
			_super_sonic["pos"] = ss_pos
		else:
			_super_sonic["alt_a"] = int(_super_sonic["alt_a"]) + 1
			if int(_super_sonic["alt_a"]) > SUPER_SONIC_WAIT_LIMIT:
				_sensor_mask_pos = SUPER_SONIC_TARGET
				_spawn_super_sonic_2(SUPER_SONIC_TARGET)
				_super_sonic["alive"] = false
				_active_2["visible"] = true
				_active_2["pos"] = _sensor_mask_pos + ACTIVE_2_OFFSET

	# 4. Secuencia tras llegar Sensor - Mask a Y >= 120 (#38-#43, #46-#47).
	if _sensor_mask_pos.y >= SUPER_SONIC_TARGET.y:
		_ao9["alt_a"] = int(_ao9["alt_a"]) + 1
		var ao9_a := int(_ao9["alt_a"])
		if ao9_a < TORNADO_ADVANCE_END_A:
			if _cloud_speed > 0.0:
				_cloud_speed = maxf(0.0, _cloud_speed - CLOUD_SPEED_DECAY)
			if _cloud_speed_y < 1.0:
				_cloud_speed_y = minf(1.0, _cloud_speed_y + CLOUD_SPEED_Y_RISE)

	var ao9_a_cur := int(_ao9["alt_a"])
	if ao9_a_cur >= FLICKY_TRIGGER_A and not _flickies_started:
		_flickies_started = true
		for f in _flickies:
			var f_dir := 13 + _rng.randi_range(0, 2)
			var f_spd := 8 + _rng.randi_range(0, 3)
			f["dir"] = f_dir
			f["move_vel"] = _fusion_velocity(f_dir, float(f_spd))
	if _flickies_started:
		for f in _flickies:
			f["pos"] = (f["pos"] as Vector2) + (f["move_vel"] as Vector2)

	if ao9_a_cur > TORNADO_ADVANCE_START_A and ao9_a_cur < TORNADO_ADVANCE_END_A:
		ao9_pos = _ao9["pos"]
		ao9_pos.x += 1.0
		_ao9["pos"] = ao9_pos
		for laser in [_laser_1, _laser_2]:
			laser["pos"] = (laser["pos"] as Vector2) + Vector2.RIGHT

	if ao9_a_cur >= TORNADO_ADVANCE_END_A:
		if not bool(_ao5["alive"]) and not bool(_ao9["flag_5"]):
			_ao5["alive"] = true
			_ao5["visible"] = true
			_active_2["visible"] = false
		if int(_ao9["anim"]) == 0:
			if _cloud_speed_y > 0.0:
				_cloud_speed_y = maxf(0.0, _cloud_speed_y - CLOUD_SPEED_Y_FALL)
			if _cloud_speed < 1.0:
				_cloud_speed = minf(1.0, _cloud_speed + CLOUD_SPEED_RISE)

	# 5. Caída de Sensor - Mask (#73) y seguimiento de Active 2 (#104).
	if _sensor_mask_flag_0:
		_sensor_mask_alt_a += 1
		_sensor_mask_pos.y += float(_sensor_mask_alt_a / SENSOR_MASK_FALL_Y_DIV)
		_sensor_mask_pos.x += SENSOR_MASK_FALL_X_STEP
	_active_2["pos"] = _sensor_mask_pos + ACTIVE_2_OFFSET

	# 6. Descenso, oscilación y caída de ME 2 (#58, #60-#61, #75-#76, #78, #93).
	ao9_pos = _ao9["pos"]
	if bool(_me2["alive"]):
		var me2_pos: Vector2 = _me2["pos"]
		if not bool(_me2["flag_99"]) and not bool(_me2["flag_1"]) and ao9_a_cur >= TORNADO_ME_TRIGGER_A and not bool(_ao9["flag_4"]):
			me2_pos.x = ao9_pos.x + TORNADO_ME_OFFSET.x
			var target_y := ao9_pos.y + TORNADO_ME_OFFSET.y
			var h := float(_me2["alt_h"])
			if h < target_y:
				h += 1.0
			if h >= target_y:
				h = target_y
				_me2["flag_99"] = true
			_me2["alt_h"] = h
			me2_pos.y = h
		if bool(_me2["flag_99"]):
			me2_pos.x = ao9_pos.x + TORNADO_ME_OFFSET.x
			me2_pos.y = ao9_pos.y + TORNADO_ME_OFFSET.y
			_me2["alt_h"] = me2_pos.y
			if int(_ao9["alt_b"]) < TORNADO_TRIGGER_B:
				_ao9["alt_b"] = int(_ao9["alt_b"]) + 1
		if bool(_me2["flag_1"]):
			var m_a := int(_me2["alt_a"]) + 1
			_me2["alt_a"] = m_a
			me2_pos.y += float(m_a / ME2_FALL_Y_DIV)
			_me2["alt_h"] = me2_pos.y
		_me2["pos"] = me2_pos
		if me2_pos.y > ME2_SPARKLE_HANDOFF_Y:
			_me["flag_5"] = true
		if me2_pos.y > ME2_DESTROY_Y:
			_me2["alive"] = false
			_ao44["flag_0"] = true
			_me["flag_5"] = true

	# 7. Disparo del ataque de Metal Sonic (#62-#63).
	if int(_ao9["alt_b"]) >= TORNADO_TRIGGER_B and not _ao7_flag_0:
		_ao7_flag_0 = true
		_ao20["active"] = true
		_ao20["visible"] = true
		sound_requested.emit(SFX_METAL_ENTRY)

	# 8. Secuencia de ataques, láseres y cohete (#64-#69, #77).
	var ao9_anim_changed := false
	var ao5_anim_changed := false
	# Los rayos avanzan antes de mostrarse para que salgan en su primera imagen.
	for laser in [_laser_1, _laser_2]:
		if bool(laser["visible"]):
			_advance_actor_anim(laser)
	if _ao7_flag_0:
		_ao7_a += 1
		if _ao7_a > AO7_LASER_1_START and not _laser_1_triggered:
			_laser_1_triggered = true
			_laser_1["visible"] = true
			_set_actor_anim(_ao9, 1, TORNADO_HIT_ANIM_SPEED)
			ao9_anim_changed = true
			_spawn_rocket((_ao9["pos"] as Vector2) + TORNADO_ROCKET_OFFSET)
			_ao9["flag_5"] = true
			if bool(_ao5["alive"]):
				_set_actor_anim(_ao5, 1)
				ao5_anim_changed = true
			sound_requested.emit(SFX_LASER_1)
			sound_requested.emit(SFX_LASER_2)
		if _ao7_a > AO7_LASER_1_END:
			_laser_1["visible"] = false
		if _ao7_a > AO7_LASER_2_START and not _laser_2_triggered:
			_laser_2_triggered = true
			_laser_2["visible"] = true
			_ao9["flag_4"] = true
			_sensor_mask_flag_0 = true
			_sensor_mask_alt_a = SENSOR_MASK_FALL_INITIAL_A
			_me2["flag_99"] = false
			_active_2["visible"] = false
			sound_requested.emit(SFX_LASER_1)
			sound_requested.emit(SFX_LASER_2)
		if _ao7_a > AO7_LASER_2_END and not bool(_death_egg["falling"]):
			_laser_2["visible"] = false
			_me2["flag_1"] = true
			_death_egg["falling"] = true
			_death_egg["move_vel"] = _fusion_velocity(DEATH_EGG_FALL_DIR, DEATH_EGG_SPEED)

	# 9. Actualización de animación del Tornado antes de comprobar #45
	# (en el tick del cambio de animación no se avanza).
	if not ao9_anim_changed:
		_advance_actor_anim(_ao9)

	# 10. Sonic en Tornado (#59) y cambio a Active 3 sorprendido (#45).
	if bool(_ao5["alive"]):
		_ao5["pos"] = (_ao9["pos"] as Vector2) + TORNADO_AO5_OFFSET
		if int(_ao9["anim"]) == 1 and int(_ao9["frame"]) >= TORNADO_SWITCH_FRAME:
			_active_3["pos"] = _ao5["pos"]
			_active_3["visible"] = true
			_active_3["falling"] = true
			_active_3["order"] = FRONT_ORDER
			_active_3["vx"] = SURPRISED_FALL_INITIAL_VX
			_active_3["vy"] = SURPRISED_FALL_INITIAL_VY
			_ao5["alive"] = false
			_ao5["visible"] = false
	if bool(_ao9["flag_5"]):
		_ao9["alt_f"] = int(_ao9["alt_f"]) + 1

	# 11. Caída parabólica de Active 3 (ESTIMADO, sustituye pinball.mvx).
	if bool(_active_3["falling"]):
		var vy := float(_active_3["vy"]) + SURPRISED_FALL_GRAVITY
		var vx := float(_active_3["vx"])
		var a3_pos: Vector2 = _active_3["pos"]
		a3_pos.x += vx
		a3_pos.y += vy
		_active_3["vy"] = vy
		_active_3["pos"] = a3_pos
		if a3_pos.y > OFFSCREEN_LIMIT_Y:
			_active_3["falling"] = false
			_active_3["visible"] = false

	# 12. Caída del Tornado dañado (#74).
	if bool(_ao9["flag_4"]):
		var e_val := int(_ao9["alt_e"]) + 1
		_ao9["alt_e"] = e_val
		var t_pos: Vector2 = _ao9["pos"]
		t_pos.x -= float(e_val / TORNADO_FALL_X_DIV)
		var c_val := float(_ao9["alt_c"]) + 1.0
		_ao9["alt_c"] = c_val
		t_pos.y = _fusion_int(c_val + sin(deg_to_rad(float(_ao9["alt_d"]))) * TORNADO_OSCILLATION_AMP)
		_ao9["pos"] = t_pos

	# 13. Metal Sonic embistiendo (#62, Path decodificado).
	if bool(_ao20["active"]) and not bool(_ao20["done"]):
		var dir_vec := AO20_END - AO20_START
		var dist := dir_vec.length()
		var step_len := AO20_FUSION_SPEED / FUSION_SPEED_DIV
		var m_pos: Vector2 = _ao20["pos"]
		m_pos += (dir_vec / dist) * step_len
		if (m_pos - AO20_START).dot(dir_vec) >= dist * dist:
			m_pos = AO20_END
			_ao20["done"] = true
			_ao20["visible"] = false
		_ao20["pos"] = m_pos

	# 14. Cohetes (#59, Rocket.A nace en 0 según decisión de DECISIONES.md).
	for i in range(_rockets.size() - 1, -1, -1):
		var r: Dictionary = _rockets[i]
		r["alt_a"] = int(r["alt_a"]) + 1
		var r_pos: Vector2 = r["pos"]
		r_pos.y += float(int(r["alt_a"]) / ROCKET_Y_DIV)
		r_pos.x += float(int(r["alt_b"]) / ROCKET_X_DIV)
		r["alt_b"] = int(r["alt_b"]) - 1
		r["pos"] = r_pos
		if r_pos.y > OFFSCREEN_LIMIT_Y or r_pos.x < ROCKET_OFFSCREEN_LEFT_X:
			_rockets.remove_at(i)

	# 15. Trozos D1..D6 desde el tick 0 con Explosion 2 (#95-#101).
	if _debris_alive:
		var d3_x := 0.0
		for d in _debris:
			var d_pos: Vector2 = (d["pos"] as Vector2) + (d["move_vel"] as Vector2)
			d["pos"] = d_pos
			_spawn_explosion(HANDLE_EXPLOSION_2, Vector2(
				_fusion_int(d_pos.x) + DEBRIS_EXPLOSION_MIN + _rng.randi_range(0, DEBRIS_EXPLOSION_RANDOM - 1),
				_fusion_int(d_pos.y) + DEBRIS_EXPLOSION_MIN + _rng.randi_range(0, DEBRIS_EXPLOSION_RANDOM - 1)
			), d_pos.x)
			if int(d["handle"]) == HANDLE_D3:
				d3_x = d_pos.x
		if d3_x > DEBRIS_DESTROY_X:
			_debris_alive = false

	# 16. Death Egg: sube desde el tick 0, se detiene al salir por arriba (#94),
	# baja tras el segundo láser (#69) y explota cada tick mientras exista (#88).
	var egg_vel: Vector2 = _death_egg["move_vel"]
	var egg_pos: Vector2 = (_death_egg["pos"] as Vector2) + egg_vel
	_death_egg["pos"] = egg_pos
	if egg_vel.y < 0.0 and egg_pos.y < DEATH_EGG_STOP_Y:
		_death_egg["move_vel"] = Vector2.ZERO
	_spawn_boss_explosion(Vector2(
		_fusion_int(egg_pos.x) + _rng.randi_range(-BOSS_EXPLOSION_SPREAD, BOSS_EXPLOSION_SPREAD),
		_fusion_int(egg_pos.y) + _rng.randi_range(-BOSS_EXPLOSION_SPREAD, BOSS_EXPLOSION_SPREAD)
	), egg_pos.x)

	# 17. Destellos alrededor de la Master Emerald (#90-#91).
	var sparkle_anchor_active := bool(_me["flag_5"]) or bool(_me2["alive"])
	if sparkle_anchor_active:
		var anchor: Vector2 = _me["pos"] if bool(_me["flag_5"]) else _me2["pos"]
		var sp_pos := anchor + Vector2(
			float(-SPARKLE_SPREAD_HALF + _rng.randi_range(0, SPARKLE_SPREAD_HALF * 2 - 1)),
			float(-SPARKLE_SPREAD_HALF + _rng.randi_range(0, SPARKLE_SPREAD_HALF * 2 - 1))
		)
		_spawn_emerald_sparkle(sp_pos, anchor.x)

	# 18. Parte final: Metal Sonic con Master Emerald y Angel Island (#80-#86, #110).
	if bool(_ao44["flag_0"]):
		var c44 := int(_ao44["alt_c"])
		if c44 < AO44_ASCEND_TICKS:
			_ao44["alt_c"] = c44 + 1
			var b44 := (int(_ao44["alt_b"]) + AO44_COS_STEP_DEG) % 360
			_ao44["alt_b"] = b44
			var a44 := float(_ao44["alt_a"]) - 1.0
			_ao44["alt_a"] = a44
			var p44: Vector2 = _ao44["pos"]
			p44.y = _fusion_int(a44 + cos(deg_to_rad(float(b44))) * AO44_COS_AMP)
			_ao44["pos"] = p44
			var me_p: Vector2 = _me["pos"]
			me_p.y = p44.y + AO44_ME_OFFSET_Y
			_me["pos"] = me_p
			for c in _clouds:
				var cp: Vector2 = c["pos"]
				cp.y -= 1.0
				if cp.y < CLOUD_WRAP_Y_MIN:
					cp.y = CLOUD_WRAP_Y_RESET
				c["pos"] = cp
			_island["visible"] = true
			var isl_p: Vector2 = _island["pos"]
			isl_p.y = _fusion_int(isl_p.y - ISLAND_ASCEND_STEP)
			_island["pos"] = isl_p
		else:
			var a44_exit := float(_ao44["alt_a"]) + 1.0
			_ao44["alt_a"] = a44_exit
			var p44_exit: Vector2 = _ao44["pos"]
			p44_exit.x += 1.0
			p44_exit.y = _fusion_int(a44_exit + cos(deg_to_rad(float(_ao44["alt_b"]))) * AO44_COS_AMP)
			_ao44["pos"] = p44_exit
			var me_exit: Vector2 = _me["pos"]
			me_exit.x += 1.0
			me_exit.y = p44_exit.y + AO44_ME_OFFSET_Y
			_me["pos"] = me_exit
			var d44 := int(_ao44["alt_d"]) + 1
			_ao44["alt_d"] = d44
			if d44 > AO44_FADE_TRIGGER_D:
				if not _fade_out_started:
					_fade_out_started = true
					_fade_out_elapsed = 0
				if _music_volume > 0:
					_music_volume = maxi(0, _music_volume - MUSIC_FADE_STEP)
			if d44 > AO44_STOP_MUSIC_D and not _music_stopped_emitted:
				_music_stopped_emitted = true
				music_stopped.emit()
			if d44 > AO44_FINISH_D:
				_finish()
				return

	# 19. Avanzar animaciones restantes y borrar efectos terminados (#89, #92).
	if bool(_super_sonic["alive"]):
		_advance_actor_anim(_super_sonic)
	if bool(_me2["alive"]):
		_advance_actor_anim(_me2)
	_advance_actor_anim(_me)
	if bool(_ao5["alive"]) and not ao5_anim_changed:
		_advance_actor_anim(_ao5)
	if bool(_active_2["visible"]):
		_advance_actor_anim(_active_2)
	if bool(_ao20["visible"]):
		_advance_actor_anim(_ao20)
	_advance_actor_anim(_death_egg)
	_advance_actor_anim(_ao44)
	_advance_actor_anim(_island)
	if bool(_skip_hint["visible"]):
		_advance_actor_anim(_skip_hint)
	for f in _flickies:
		_advance_actor_anim(f)
	for r in _rockets:
		_advance_actor_anim(r)

	for i in range(_super_sonic_2_effects.size() - 1, -1, -1):
		var s: Dictionary = _super_sonic_2_effects[i]
		_advance_actor_anim(s)
		if bool(s["anim_finished"]):
			_super_sonic_2_effects.remove_at(i)

	for i in range(_explosions.size() - 1, -1, -1):
		var e: Dictionary = _explosions[i]
		_advance_actor_anim(e)
		if bool(e["anim_finished"]):
			_explosions.remove_at(i)

	for i in range(_boss_explosions.size() - 1, -1, -1):
		var be: Dictionary = _boss_explosions[i]
		var be_accum: Vector2 = (be["pos_accum"] as Vector2) + (be["move_vel"] as Vector2)
		be["pos_accum"] = be_accum
		be["pos"] = be_accum
		_advance_actor_anim(be)
		if int(be["frame"]) > BOSS_EXPLOSION_MAX_FRAME or bool(be["anim_finished"]):
			_boss_explosions.remove_at(i)

	for i in range(_emerald_sparkles.size() - 1, -1, -1):
		var sp: Dictionary = _emerald_sparkles[i]
		_advance_actor_anim(sp)
		if bool(sp["anim_finished"]):
			_emerald_sparkles.remove_at(i)


func _finish() -> void:
	if _finished:
		return
	_finished = true
	if not _music_stopped_emitted:
		_music_stopped_emitted = true
		music_stopped.emit()
	finished.emit(NEXT_SCENE_PATH)


func _populate_instances_from_escena() -> void:
	var insts: Variant = _escena.get("instancias", [])
	if not (insts is Array):
		return
	var cloud_idx := 0
	var flicky_idx := 0
	for i in range((insts as Array).size()):
		var ins: Variant = (insts as Array)[i]
		if not (ins is Dictionary):
			continue
		var h := int((ins as Dictionary).get("handle", -1))
		var pos := Vector2(float((ins as Dictionary).get("x", 0.0)), float((ins as Dictionary).get("y", 0.0)))
		if CLOUD_SPEEDS.has(h):
			var c := _make_actor("cloud_%d" % cloud_idx, h, pos, i, 0, 0)
			var img_id := int(c["image"])
			var meta: Dictionary = _image_meta.get(img_id, {"width": 0.0, "hotspot_x": 0.0})
			c["speed"] = float(CLOUD_SPEEDS[h])
			c["width"] = float(meta["width"])
			c["hotspot_x"] = float(meta["hotspot_x"])
			_clouds.append(c)
			cloud_idx += 1
		elif h == HANDLE_FLICKY_1 or h == HANDLE_FLICKY_3 or h == HANDLE_FLICKY_8:
			var f := _make_actor("flicky_%d" % flicky_idx, h, pos, i, 0, 0)
			f["move_vel"] = Vector2.ZERO
			_flickies.append(f)
			flicky_idx += 1
		elif DEBRIS_SPECS.has(h):
			var spec: Dictionary = DEBRIS_SPECS[h]
			var d := _make_actor("debris_%d" % h, h, pos, i, 0, 0)
			d["dir"] = int(spec["dir"])
			d["move_vel"] = _fusion_velocity(int(spec["dir"]), float(spec["speed"]))
			_debris.append(d)


func _spawn_super_sonic_2(pos: Vector2) -> void:
	var id := "ss2_%d" % _next_dyn_id
	_next_dyn_id += 1
	_super_sonic_2_effects.append(_make_actor(id, HANDLE_SUPER_SONIC_2, pos, 33, 4, 0))


func _spawn_rocket(pos: Vector2) -> void:
	var id := "rocket_%d" % _next_dyn_id
	_next_dyn_id += 1
	var r := _make_actor(id, HANDLE_ROCKET, pos, 48, 0, 0)
	r["alt_a"] = 0
	r["alt_b"] = 0
	_rockets.append(r)


func _spawn_explosion(handle: int, pos: Vector2, anchor_x: float) -> void:
	var id := "exp_%d" % _next_dyn_id
	_next_dyn_id += 1
	var order := DEBRIS_EXPLOSION_ORDER if handle == HANDLE_EXPLOSION_2 else EXPLOSION_ORDER
	var e := _make_actor(id, handle, pos, order, 4, 0)
	e["anchor_x"] = anchor_x
	_explosions.append(e)


func _spawn_boss_explosion(pos: Vector2, anchor_x: float) -> void:
	var id := "bexp_%d" % _next_dyn_id
	_next_dyn_id += 1
	var dir: int = BOSS_EXPLOSION_DIRS[_rng.randi_range(0, BOSS_EXPLOSION_DIRS.size() - 1)]
	var be := _make_actor(id, HANDLE_BOSS_EXPLOSION, pos, BOSS_EXPLOSION_ORDER, 0, dir)
	be["move_vel"] = _fusion_velocity(dir, BOSS_EXPLOSION_SPEED)
	be["pos_accum"] = pos
	be["anchor_x"] = anchor_x
	_boss_explosions.append(be)


func _spawn_emerald_sparkle(pos: Vector2, anchor_x: float) -> void:
	var id := "sparkle_%d" % _next_dyn_id
	_next_dyn_id += 1
	var dir := _rng.randi_range(0, 15) * 2
	var sp := _make_actor(id, HANDLE_EMERALD_SPARKLE, pos, 56, 0, dir)
	sp["anchor_x"] = anchor_x
	_emerald_sparkles.append(sp)


func _make_actor(id: String, handle: int, pos: Vector2, order: int, anim: int, dir: int) -> Dictionary:
	var blend_info: Dictionary = _blend_cache.get(handle, {"blend": "normal", "alpha": 1.0})
	var dir_data := _dir_data(handle, anim, dir)
	var frames: Array = dir_data.get("frames", [])
	var first_img := int(frames[0]) if not frames.is_empty() else 0
	return {
		"id": id,
		"handle": handle,
		"pos": pos,
		"order": order,
		"anim": anim,
		"dir": dir,
		"frame": 0,
		"image": first_img,
		"accum": 0,
		"loops": 0,
		"anim_finished": false,
		"blend": String(blend_info["blend"]),
		"alpha": float(blend_info["alpha"]),
		"visible": true,
	}


func _export_actor(a: Dictionary) -> Dictionary:
	return {
		"id": String(a["id"]),
		"handle": int(a["handle"]),
		"anim": int(a["anim"]),
		"dir": int(a["dir"]),
		"frame": int(a["frame"]),
		"image": int(a["image"]),
		"position": a["pos"] as Vector2,
		"anchor_x": float(a.get("anchor_x", (a["pos"] as Vector2).x)),
		"order": int(a["order"]),
		"blend": String(a["blend"]),
		"alpha": float(a["alpha"]),
	}


func _set_actor_anim(a: Dictionary, new_anim: int, speed_override: int = 0) -> void:
	a["anim"] = new_anim
	a["speed_override"] = speed_override
	a["frame"] = 0
	a["accum"] = 0
	a["loops"] = 0
	a["anim_finished"] = false
	var dir_data := _dir_data(int(a["handle"]), new_anim, int(a["dir"]))
	var frames: Array = dir_data.get("frames", [])
	if not frames.is_empty():
		a["image"] = int(frames[0])


## Avanza una animación un tick lógico usando el acumulador FRAME_STEP = 100.
## Los objetos estáticos de Fusion con velocidad min != max corren a velocidad_max,
## salvo que el actor traiga "speed_override".
func _advance_actor_anim(a: Dictionary) -> void:
	if bool(a["anim_finished"]):
		return
	var dir_data := _dir_data(int(a["handle"]), int(a["anim"]), int(a["dir"]))
	var frames: Array = dir_data.get("frames", [])
	var count := frames.size()
	if count <= 1:
		if int(dir_data.get("repeat", 0)) > 0:
			a["anim_finished"] = true
		return
	var speed := clampi(int(dir_data.get("speed", 0)), 0, ANIM_SPEED_MAX)
	if int(a.get("speed_override", 0)) > 0:
		speed = int(a["speed_override"])
	if speed <= 0:
		return
	var frame := clampi(int(a["frame"]), 0, count - 1)
	var accum := int(a["accum"]) + speed
	var loops := int(a["loops"])
	var repeat_count := int(dir_data.get("repeat", 0))
	var repeat_frame := clampi(int(dir_data.get("repeat_frame", 0)), 0, count - 1)
	var done := false
	while accum >= FRAME_STEP:
		accum -= FRAME_STEP
		if frame + 1 < count:
			frame += 1
			continue
		if repeat_count > 0:
			loops += 1
			if loops >= repeat_count:
				done = true
				accum = 0
				break
		frame = repeat_frame
	a["frame"] = frame
	a["accum"] = accum
	a["loops"] = loops
	a["anim_finished"] = done
	a["image"] = int(frames[frame])


func _dir_data(handle: int, anim: int, dir: int) -> Dictionary:
	var by_anim: Variant = _anim_cache.get(handle, null)
	if not (by_anim is Dictionary):
		return {}
	var by_dir: Variant = (by_anim as Dictionary).get(anim, null)
	if not (by_dir is Dictionary):
		return {}
	if (by_dir as Dictionary).has(dir):
		return (by_dir as Dictionary)[dir]
	var keys := (by_dir as Dictionary).keys()
	if keys.is_empty():
		return {}
	var best_key: int = int(keys[0])
	var best_dist := 32
	for k in keys:
		var kd := int(k)
		var raw_dist := absi(kd - dir) % 32
		var dist := mini(raw_dist, 32 - raw_dist)
		if dist < best_dist:
			best_dist = dist
			best_key = kd
	return (by_dir as Dictionary)[best_key]


## Entero que guarda Fusion al asignar una posición (trunca hacia cero).
static func _fusion_int(value: float) -> float:
	return float(int(value))


static func _fusion_velocity(dir: int, speed: float) -> Vector2:
	var angle := float(dir) * TAU / FUSION_DIR_COUNT
	var mag := speed / FUSION_SPEED_DIV
	return Vector2(cos(angle) * mag, -sin(angle) * mag)


static func _load_escena() -> Dictionary:
	if not _cached_escena.is_empty():
		return _cached_escena
	if not FileAccess.file_exists(ESCENA_JSON_PATH):
		return {}
	var raw := FileAccess.get_file_as_string(ESCENA_JSON_PATH)
	var parsed: Variant = JSON.parse_string(raw)
	if parsed is Dictionary:
		_cached_escena = parsed
	return _cached_escena


func _index_escena_metadata() -> void:
	_anim_cache.clear()
	_blend_cache.clear()
	_image_meta.clear()

	var imgs: Variant = _escena.get("imagenes", {})
	if imgs is Dictionary:
		for k in (imgs as Dictionary).keys():
			var info: Variant = (imgs as Dictionary)[k]
			if info is Dictionary:
				var hs: Variant = (info as Dictionary).get("hotspot", [0.0, 0.0])
				var hs_x := float((hs as Array)[0]) if hs is Array and (hs as Array).size() > 0 else 0.0
				_image_meta[int(k)] = {
					"width": float((info as Dictionary).get("ancho", 0.0)),
					"hotspot_x": hs_x,
				}

	var objs: Variant = _escena.get("objetos", {})
	if not (objs is Dictionary):
		return
	for k in (objs as Dictionary).keys():
		var o: Variant = (objs as Dictionary)[k]
		if not (o is Dictionary):
			continue
		var h := int(k)
		var tinta := int((o as Dictionary).get("tinta", 0))
		var op_val: Variant = (o as Dictionary).get("opacidad", null)
		var blend := "normal"
		var alpha := 1.0
		if tinta == 5:
			blend = "or"
		elif tinta == 9:
			blend = "add"
		elif tinta == 1:
			blend = "alpha"
			alpha = float(op_val) if op_val != null else 1.0
		_blend_cache[h] = {"blend": blend, "alpha": alpha}

		var by_anim: Dictionary = {}
		var anims: Variant = (o as Dictionary).get("animaciones", [])
		if anims is Array:
			for a_entry in (anims as Array):
				if not (a_entry is Dictionary):
					continue
				var a_idx := int((a_entry as Dictionary).get("indice", 0))
				var by_dir: Dictionary = {}
				var dirs: Variant = (a_entry as Dictionary).get("direcciones", [])
				if dirs is Array:
					for d_entry in (dirs as Array):
						if not (d_entry is Dictionary):
							continue
						var d_idx := int((d_entry as Dictionary).get("direccion", 0))
						var frames_raw: Variant = (d_entry as Dictionary).get("imagenes", [])
						var frames: Array[int] = []
						if frames_raw is Array:
							for img_v in (frames_raw as Array):
								frames.append(int(img_v))
						by_dir[d_idx] = {
							"frames": frames,
							"speed": int((d_entry as Dictionary).get("velocidad_max", 0)),
							"repeat": int((d_entry as Dictionary).get("repeticion", 0)),
							"repeat_frame": int((d_entry as Dictionary).get("cuadro_retorno", 0)),
						}
				by_anim[a_idx] = by_dir
		_anim_cache[h] = by_anim
