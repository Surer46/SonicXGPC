class_name DeathEggFallCore
extends RefCounted
## Núcleo de la cinemática Death Egg Fall (A230): constantes de la escena,
## estado de los actores, datos de animación de escena.json y fábrica de actores.
## DeathEggFallSim (su subclase) lleva el reloj, el tick lógico y la API pública.
##
## Fuente de datos: port/assets/death_egg_fall/escena.json.
## Referencia de eventos: docs/eventos/death-egg-fall.md.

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

var _clouds: Array[DeathEggActor.Cloud] = []
var _flickies: Array[DeathEggActor.Flicky] = []
var _flickies_started: bool = false
var _debris: Array[DeathEggActor.Debris] = []
var _debris_alive: bool = true

var _super_sonic: DeathEggActor.SuperSonic = null
var _sensor_mask_pos := Vector2.ZERO
var _sensor_mask_flag_0: bool = false
var _sensor_mask_alt_a: int = 0
var _active_2: DeathEggActor = null

var _tornado: DeathEggActor.Tornado = null
var _sonic_rider: DeathEggActor.Rider = null
var _surprised: DeathEggActor.Surprised = null
var _me2: DeathEggActor.Me2 = null
var _me: DeathEggActor.Me = null
var _ao7_flag_0: bool = false
var _ao7_a: int = 0
var _laser_1_triggered: bool = false
var _laser_2_triggered: bool = false
var _laser_1: DeathEggActor = null
var _laser_2: DeathEggActor = null
var _metal_dive: DeathEggActor.MetalDive = null
var _death_egg: DeathEggActor.DeathEgg = null
var _metal_me: DeathEggActor.MetalMe = null
var _island: DeathEggActor = null
var _skip_hint: DeathEggActor = null

var _rockets: Array[DeathEggActor.Rocket] = []
var _super_sonic_2_effects: Array[DeathEggActor] = []
var _explosions: Array[DeathEggActor.Explosion] = []
var _boss_explosions: Array[DeathEggActor.BossExplosion] = []
var _emerald_sparkles: Array[DeathEggActor.Sparkle] = []
var _next_dyn_id: int = 1


## Crea un actor con lo común ya resuelto (tinta, animación e imagen inicial).
func _fill_actor(a: DeathEggActor, id: String, handle: int, pos: Vector2, order: int,
		anim: int, dir: int) -> DeathEggActor:
	var blend_info: Dictionary = _blend_cache.get(handle, {"blend": "normal", "alpha": 1.0})
	var dir_data := _dir_data(handle, anim, dir)
	var frames: Array = dir_data.get("frames", [])
	var first_img := int(frames[0]) if not frames.is_empty() else 0
	a.setup(id, handle, pos, order, anim, dir, String(blend_info["blend"]), float(blend_info["alpha"]))
	a.image = first_img
	return a


func _export_actor(a: DeathEggActor) -> Dictionary:
	return {
		"id": a.id,
		"handle": a.handle,
		"anim": a.anim,
		"dir": a.dir,
		"frame": a.frame,
		"image": a.image,
		"position": a.pos,
		"anchor_x": a.anchor_for_draw(),
		"order": a.order,
		"blend": a.blend,
		"alpha": a.alpha,
	}


func _set_actor_anim(a: DeathEggActor, new_anim: int, speed_override: int = 0) -> void:
	a.anim = new_anim
	a.speed_override = speed_override
	a.has_speed_override = true
	a.frame = 0
	a.accum = 0
	a.loops = 0
	a.anim_finished = false
	var dir_data := _dir_data(a.handle, new_anim, a.dir)
	var frames: Array = dir_data.get("frames", [])
	if not frames.is_empty():
		a.image = int(frames[0])


## Avanza una animación un tick lógico usando el acumulador FRAME_STEP = 100.
## Los objetos estáticos de Fusion con velocidad min != max corren a velocidad_max,
## salvo que el actor traiga "speed_override".
func _advance_actor_anim(a: DeathEggActor) -> void:
	if a.anim_finished:
		return
	var dir_data := _dir_data(a.handle, a.anim, a.dir)
	var frames: Array = dir_data.get("frames", [])
	var count := frames.size()
	if count <= 1:
		if int(dir_data.get("repeat", 0)) > 0:
			a.anim_finished = true
		return
	var speed := clampi(int(dir_data.get("speed", 0)), 0, ANIM_SPEED_MAX)
	if a.speed_override > 0:
		speed = a.speed_override
	if speed <= 0:
		return
	var frame := clampi(a.frame, 0, count - 1)
	var accum := a.accum + speed
	var loops := a.loops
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
	a.frame = frame
	a.accum = accum
	a.loops = loops
	a.anim_finished = done
	a.image = int(frames[frame])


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
			var c := DeathEggActor.Cloud.new()
			_fill_actor(c, "cloud_%d" % cloud_idx, h, pos, i, 0, 0)
			var meta: Dictionary = _image_meta.get(c.image, {"width": 0.0, "hotspot_x": 0.0})
			c.speed = float(CLOUD_SPEEDS[h])
			c.width = float(meta["width"])
			c.hotspot_x = float(meta["hotspot_x"])
			_clouds.append(c)
			cloud_idx += 1
		elif h == HANDLE_FLICKY_1 or h == HANDLE_FLICKY_3 or h == HANDLE_FLICKY_8:
			var f := DeathEggActor.Flicky.new()
			_fill_actor(f, "flicky_%d" % flicky_idx, h, pos, i, 0, 0)
			f.move_vel = Vector2.ZERO
			_flickies.append(f)
			flicky_idx += 1
		elif DEBRIS_SPECS.has(h):
			var spec: Dictionary = DEBRIS_SPECS[h]
			var d := DeathEggActor.Debris.new()
			_fill_actor(d, "debris_%d" % h, h, pos, i, 0, 0)
			d.dir = int(spec["dir"])
			d.move_vel = _fusion_velocity(int(spec["dir"]), float(spec["speed"]))
			_debris.append(d)


func _spawn_super_sonic_2(pos: Vector2) -> void:
	var id := "ss2_%d" % _next_dyn_id
	_next_dyn_id += 1
	var a := DeathEggActor.new()
	_fill_actor(a, id, HANDLE_SUPER_SONIC_2, pos, 33, 4, 0)
	_super_sonic_2_effects.append(a)


func _spawn_rocket(pos: Vector2) -> void:
	var id := "rocket_%d" % _next_dyn_id
	_next_dyn_id += 1
	var r := DeathEggActor.Rocket.new()
	_fill_actor(r, id, HANDLE_ROCKET, pos, 48, 0, 0)
	r.alt_a = 0
	r.alt_b = 0
	_rockets.append(r)


func _spawn_explosion(handle: int, pos: Vector2, anchor_x: float) -> void:
	var id := "exp_%d" % _next_dyn_id
	_next_dyn_id += 1
	var order := DEBRIS_EXPLOSION_ORDER if handle == HANDLE_EXPLOSION_2 else EXPLOSION_ORDER
	var e := DeathEggActor.Explosion.new()
	_fill_actor(e, id, handle, pos, order, 4, 0)
	e.anchor_x = anchor_x
	_explosions.append(e)


func _spawn_boss_explosion(pos: Vector2, anchor_x: float) -> void:
	var id := "bexp_%d" % _next_dyn_id
	_next_dyn_id += 1
	var dir: int = BOSS_EXPLOSION_DIRS[_rng.randi_range(0, BOSS_EXPLOSION_DIRS.size() - 1)]
	var be := DeathEggActor.BossExplosion.new()
	_fill_actor(be, id, HANDLE_BOSS_EXPLOSION, pos, BOSS_EXPLOSION_ORDER, 0, dir)
	be.move_vel = _fusion_velocity(dir, BOSS_EXPLOSION_SPEED)
	be.pos_accum = pos
	be.anchor_x = anchor_x
	_boss_explosions.append(be)


func _spawn_emerald_sparkle(pos: Vector2, anchor_x: float) -> void:
	var id := "sparkle_%d" % _next_dyn_id
	_next_dyn_id += 1
	var dir := _rng.randi_range(0, 15) * 2
	var sp := DeathEggActor.Sparkle.new()
	_fill_actor(sp, id, HANDLE_EMERALD_SPARKLE, pos, 56, 0, dir)
	sp.anchor_x = anchor_x
	_emerald_sparkles.append(sp)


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
