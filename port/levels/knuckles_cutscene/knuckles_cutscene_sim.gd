class_name KnucklesCutsceneSim
extends RefCounted
## Simulación determinista a 60 ticks/s de la cinemática de Knuckles (escena 47).
##
## Solo lógica: no carga texturas ni crea nodos. Expone actores, telón negro,
## volumen de música y señales para que KnucklesCutsceneView dibuje la escena.

signal sound_requested(sound_id: String)
signal music_stopped()
signal finished()

const ESCENA_JSON_PATH := "res://assets/knuckles_cutscene/escena.json"
const DEATH_EGG_JSON_PATH := "res://assets/death_egg_fall/escena.json"

const MUSIC_ID := "knuckles_cutscene"
const SFX_EGGMOBILE := "eggmobile"
const MUSIC_VOLUME_PCT := 64

const SKY_COLOR := Color8(8, 48, 216)
const BASE_WIDTH := 427.0
const BASE_HEIGHT := 224.0

const FADE_IN_TICKS := 30
const LABEL_HOLD_TICKS := 240
const LABEL_FADE_TICKS := 34
const FANG_SOUND_TICK := 390
const FANG_ANIM1_TICK := 444
const FADE_OUT_START_TICK := 600
const FADE_OUT_TICKS := 27
const END_TICK := 642

const SKIP_HINT_SHOW_TICKS := 180
const SKIP_HINT_HIDE_TICKS := 600
const DEFAULT_SEED := 47

const SOURCE_MAIN := 0
const SOURCE_DEATH_EGG := 1

# Handles de port/assets/knuckles_cutscene/escena.json.
const HANDLE_SKY := 5453
const HANDLE_STRIP := 5459
const HANDLE_ISLAND_R := 5452
const HANDLE_CLOUD_SMALL := 834
const HANDLE_CLOUD_LARGE := 851
const HANDLE_CLOUD_SM_MED := 823
const HANDLE_CLOUD_MED := 849
const HANDLE_LABEL := 5451
const HANDLE_ISLAND_L := 1147
const HANDLE_TERRAIN_L := 5449
const HANDLE_TERRAIN_R := 5462
const HANDLE_TREE := 879
const HANDLE_TRIGGER_WALL := 5456
const HANDLE_KNUCKLES := 5457
const HANDLE_FANG := 5450
const HANDLE_FOREGROUND := 5454

# Handles de port/assets/death_egg_fall/escena.json (decisión de Zuy).
const HANDLE_DEATH_EGG := 815
const IMAGE_DEATH_EGG := 1164
const HANDLE_EXPLOSION := 759

# Órdenes de dibujo (de atrás adelante).
const Z_DEATH_EGG := 5
const Z_EXPLOSION := 6
const Z_LAYER_STRIDE := 20
const Z_LAYER_BASE := 10

# Velocidades y geometría.
const STRIP_SPEED := 0.3
const CLOUD_SPEEDS := {
	HANDLE_CLOUD_SMALL: 1.0,
	HANDLE_CLOUD_SM_MED: 2.5,
	HANDLE_CLOUD_MED: 4.0,
	HANDLE_CLOUD_LARGE: 6.0,
}
const CLOUD_Y_RATIO := 0.1
const CLOUD_MIN_Y := -50.0
const CLOUD_RESET_Y := 280.0

const DEATH_EGG_START := Vector2(-15.0, -23.0)
const DEATH_EGG_SPEED := 0.3
const DEATH_EGG_DIR := Vector2(0.5556, 0.8315)
const EXPLOSION_EVERY_TICKS := 6
const EXPLOSION_RANGE := 40
const EXPLOSION_OFFSET := 20

const FANG_BASE_START := Vector2(-99.0, 55.0)
const FANG_SPEED := 4.0
const KNUCKLES_SPEED := 3.125
const KNUCKLES_LEGS: Array[Vector2] = [
	Vector2(49.0, -7.0),
	Vector2(54.0, -23.0),
	Vector2(145.0, 0.0),
]


class Actor extends RefCounted:
	var id: String = ""
	var handle: int = 0
	var source: int = SOURCE_MAIN
	var x: float = 0.0
	var y: float = 0.0
	var image: int = 0
	var order: int = 0
	var alpha: float = 1.0
	var visible: bool = true
	var is_strip: bool = false
	var fixed_to_view: bool = false
	var fixed_vertical: bool = false
	var cloud_speed: float = 0.0
	var anim_index: int = 0
	var anim_dir: int = 0
	var anim_frame: int = 0
	var anim_acc: float = 0.0
	var anim_speed: float = 100.0
	var loops: bool = false
	var anim_finished: bool = false
	var destroy_on_anim_end: bool = false


var _main_data: Dictionary = {}
var _de_data: Dictionary = {}
var _rng := RandomNumberGenerator.new()
var _seed: int = DEFAULT_SEED
var _view_width: float = BASE_WIDTH

var _tick: int = 0
var _finished: bool = false
var _next_exp_id: int = 1
var _fang_start_tick: int = FANG_SOUND_TICK
var _fang_start_x: float = FANG_BASE_START.x
var _fang_active: bool = false
var _fang_entered_tick: int = -1
var _knuckles_looked: bool = false
var _knuckles_looked_tick: int = -1
var _knuckles_running: bool = false
var _knuckles_run_tick: int = -1
var _knuckles_leg: int = 0
var _knuckles_leg_progress: float = 0.0
var _explosions_spawned: int = 0

var _actors: Array[Actor] = []
var _by_id: Dictionary = {}


func _init() -> void:
	_main_data = _load_json(ESCENA_JSON_PATH)
	_de_data = _load_json(DEATH_EGG_JSON_PATH)
	reset(DEFAULT_SEED)


static func _load_json(path: String) -> Dictionary:
	var parsed: Variant = LevelDataCache.get_json(path)
	return parsed as Dictionary if typeof(parsed) == TYPE_DICTIONARY else {}


func reset(p_seed: int = DEFAULT_SEED) -> void:
	_seed = p_seed
	_rng.seed = p_seed
	_tick = 0
	_finished = false
	_next_exp_id = 1
	_fang_active = false
	_fang_entered_tick = -1
	_knuckles_looked = false
	_knuckles_looked_tick = -1
	_knuckles_running = false
	_knuckles_run_tick = -1
	_knuckles_leg = 0
	_knuckles_leg_progress = 0.0
	_explosions_spawned = 0
	_actors.clear()
	_by_id.clear()
	_recompute_fang_entry()
	_spawn_initial_actors()


func set_view_width(width: float) -> void:
	if width <= 0.0:
		return
	_view_width = width
	_recompute_fang_entry()
	var fang := actor_by_id("fang")
	if fang != null and not _fang_active and _tick < _fang_start_tick:
		fang.x = _fang_start_x


func shift_x() -> float:
	return maxf(0.0, _view_width - BASE_WIDTH)


func _recompute_fang_entry() -> void:
	var extra_ticks := int(ceilf(shift_x() / FANG_SPEED))
	_fang_start_tick = FANG_SOUND_TICK - extra_ticks
	_fang_start_x = FANG_BASE_START.x - FANG_SPEED * float(extra_ticks)


func _spawn_initial_actors() -> void:
	var de := _create_actor("death_egg", HANDLE_DEATH_EGG, SOURCE_DEATH_EGG,
			DEATH_EGG_START.x, DEATH_EGG_START.y, Z_DEATH_EGG)
	de.image = IMAGE_DEATH_EGG
	de.fixed_vertical = true

	var instancias: Array = _main_data.get("instancias", [])
	for idx in instancias.size():
		var inst: Dictionary = instancias[idx]
		var handle := int(inst.get("handle", 0))
		if handle == HANDLE_SKY:
			continue
		var capa := int(inst.get("capa", 0))
		var order := Z_LAYER_BASE + capa * Z_LAYER_STRIDE + idx
		var aid := _instance_id(handle, idx)
		var a := _create_actor(aid, handle, SOURCE_MAIN,
				float(inst.get("x", 0)), float(inst.get("y", 0)), order)
		_configure_instance(a, handle)


func _instance_id(handle: int, idx: int) -> String:
	match handle:
		HANDLE_STRIP:
			return "strip"
		HANDLE_LABEL:
			return "label"
		HANDLE_KNUCKLES:
			return "knuckles"
		HANDLE_FANG:
			return "fang"
		HANDLE_TRIGGER_WALL:
			return "trigger_wall"
		_:
			return "inst_%d_%d" % [handle, idx]


func _configure_instance(a: Actor, handle: int) -> void:
	if handle == HANDLE_STRIP:
		a.is_strip = true
	elif handle == HANDLE_LABEL:
		a.fixed_to_view = true
	elif CLOUD_SPEEDS.has(handle):
		a.cloud_speed = float(CLOUD_SPEEDS[handle])
	elif handle == HANDLE_FANG:
		a.visible = false
		a.x = _fang_start_x
	if handle == HANDLE_KNUCKLES:
		_setup_anim(a, 0, 16)
	else:
		_setup_anim(a, 0, 0)


func _create_actor(
	p_id: String,
	p_handle: int,
	p_source: int,
	p_x: float,
	p_y: float,
	p_order: int
) -> Actor:
	var a := Actor.new()
	a.id = p_id
	a.handle = p_handle
	a.source = p_source
	a.x = p_x
	a.y = p_y
	a.order = p_order
	_actors.append(a)
	_by_id[p_id] = a
	return a


func step() -> void:
	if _finished:
		return
	_tick += 1
	_step_label()
	_step_strip()
	_step_clouds()
	_step_death_egg()
	_step_fang()
	_step_knuckles()
	_step_animations()
	if _tick >= END_TICK:
		_finished = true
		music_stopped.emit()
		finished.emit()


func skip() -> void:
	if _finished:
		return
	_finished = true
	music_stopped.emit()
	finished.emit()


func _step_label() -> void:
	var label := actor_by_id("label")
	if label == null or not label.visible:
		return
	if _tick < LABEL_HOLD_TICKS:
		return
	var elapsed := _tick - LABEL_HOLD_TICKS
	if elapsed >= LABEL_FADE_TICKS:
		label.alpha = 0.0
		label.visible = false
	else:
		label.alpha = 1.0 - float(elapsed) / float(LABEL_FADE_TICKS)


func _step_strip() -> void:
	var strip := actor_by_id("strip")
	if strip != null:
		strip.x -= STRIP_SPEED


func _step_clouds() -> void:
	var left_edge := -shift_x()
	var right_edge := _view_width - shift_x()
	for a in _actors:
		if a.cloud_speed <= 0.0:
			continue
		a.x -= a.cloud_speed
		a.y -= a.cloud_speed * CLOUD_Y_RATIO
		var info := _image_info(SOURCE_MAIN, a.image)
		var hs_x := float(_hotspot(info).x)
		var w := float(info.get("ancho", 0))
		if a.x - hs_x + w < left_edge:
			a.x = right_edge + hs_x
		if a.y < CLOUD_MIN_Y:
			a.y = CLOUD_RESET_Y


func _step_death_egg() -> void:
	var de := actor_by_id("death_egg")
	if de == null:
		return
	de.x += DEATH_EGG_SPEED * DEATH_EGG_DIR.x
	de.y += DEATH_EGG_SPEED * DEATH_EGG_DIR.y
	if _tick % EXPLOSION_EVERY_TICKS == 0:
		_spawn_explosion(de.x, de.y)


func _spawn_explosion(cx: float, cy: float) -> void:
	var ox := float(_rng.randi_range(0, EXPLOSION_RANGE - 1) - EXPLOSION_OFFSET)
	var oy := float(_rng.randi_range(0, EXPLOSION_RANGE - 1) - EXPLOSION_OFFSET)
	var eid := "exp_%d" % _next_exp_id
	_next_exp_id += 1
	_explosions_spawned += 1
	var e := _create_actor(eid, HANDLE_EXPLOSION, SOURCE_DEATH_EGG,
			cx + ox, cy + oy, Z_EXPLOSION)
	e.fixed_vertical = true
	e.destroy_on_anim_end = true
	_setup_anim(e, 0, 0)


func _step_fang() -> void:
	if _tick == FANG_SOUND_TICK:
		sound_requested.emit(SFX_EGGMOBILE)
	var fang := actor_by_id("fang")
	if fang == null:
		return
	if _tick == _fang_start_tick:
		fang.x = _fang_start_x
		fang.visible = true
		_fang_active = true
	if not _fang_active:
		return
	fang.x += FANG_SPEED
	if _tick == FANG_ANIM1_TICK:
		_setup_anim(fang, 1, 0)
	var fang_rect := _actor_rect(fang)
	if not _knuckles_looked and fang_rect.end.x > -shift_x():
		_fang_entered_tick = _tick
		_knuckles_looked = true
		_knuckles_looked_tick = _tick
		var knux := actor_by_id("knuckles")
		if knux != null:
			_setup_anim(knux, 2, 16)
	var wall := actor_by_id("trigger_wall")
	if not _knuckles_running and wall != null and fang_rect.intersects(_actor_rect(wall)):
		_knuckles_running = true
		_knuckles_run_tick = _tick
		_setup_anim(fang, 1, 0)
		var knux := actor_by_id("knuckles")
		if knux != null:
			_setup_anim(knux, 1, 0)
	if fang_rect.position.x > _view_width - shift_x():
		fang.visible = false
		_fang_active = false


func _step_knuckles() -> void:
	if not _knuckles_running:
		return
	var knux := actor_by_id("knuckles")
	if knux == null or not knux.visible:
		return
	var remaining := KNUCKLES_SPEED
	while remaining > 0.0:
		if _knuckles_leg < KNUCKLES_LEGS.size():
			var leg: Vector2 = KNUCKLES_LEGS[_knuckles_leg]
			var leg_len := leg.length()
			var left := leg_len - _knuckles_leg_progress
			if remaining >= left:
				var frac := left / leg_len
				knux.x += leg.x * frac
				knux.y += leg.y * frac
				remaining -= left
				_knuckles_leg += 1
				_knuckles_leg_progress = 0.0
			else:
				var frac := remaining / leg_len
				knux.x += leg.x * frac
				knux.y += leg.y * frac
				_knuckles_leg_progress += remaining
				remaining = 0.0
		else:
			knux.x += remaining
			remaining = 0.0
	if _actor_rect(knux).position.x > _view_width - shift_x():
		knux.visible = false


func _step_animations() -> void:
	var to_remove: Array[Actor] = []
	for a in _actors:
		if not a.visible or a.anim_finished:
			continue
		var frames := _anim_frames(a)
		if frames.size() <= 1:
			continue
		a.anim_acc += a.anim_speed / 100.0
		while a.anim_acc >= 1.0:
			a.anim_acc -= 1.0
			a.anim_frame += 1
			if a.anim_frame >= frames.size():
				if a.loops:
					a.anim_frame = 0
				else:
					a.anim_frame = frames.size() - 1
					a.anim_finished = true
					break
		a.image = int(frames[a.anim_frame])
		if a.anim_finished and a.destroy_on_anim_end:
			to_remove.append(a)
	for a in to_remove:
		_actors.erase(a)
		_by_id.erase(a.id)


func _setup_anim(a: Actor, anim_idx: int, dir_idx: int) -> void:
	a.anim_index = anim_idx
	a.anim_dir = dir_idx
	a.anim_frame = 0
	a.anim_acc = 0.0
	a.anim_finished = false
	var dir_data := _find_anim_dir(a)
	if dir_data.is_empty():
		var obj := _object_data(a.source, a.handle)
		var imgs: Array = obj.get("imagenes", [])
		if not imgs.is_empty():
			a.image = int(imgs[0])
		return
	a.anim_speed = maxf(1.0, float(dir_data.get("velocidad_max", 50)))
	a.loops = int(dir_data.get("repeticion", 1)) == 0
	var frames: Array = dir_data.get("imagenes", [])
	if not frames.is_empty():
		a.image = int(frames[0])


func _anim_frames(a: Actor) -> Array:
	var dir_data := _find_anim_dir(a)
	return dir_data.get("imagenes", [])


func _find_anim_dir(a: Actor) -> Dictionary:
	var obj := _object_data(a.source, a.handle)
	var anims: Array = obj.get("animaciones", [])
	for anim_var in anims:
		var anim: Dictionary = anim_var
		if int(anim.get("indice", -1)) != a.anim_index:
			continue
		var dirs: Array = anim.get("direcciones", [])
		for dir_var in dirs:
			var d: Dictionary = dir_var
			if int(d.get("direccion", -1)) == a.anim_dir:
				return d
		if not dirs.is_empty():
			return dirs[0]
	return {}


func _object_data(source: int, handle: int) -> Dictionary:
	var bank := _main_data if source == SOURCE_MAIN else _de_data
	var objs: Dictionary = bank.get("objetos", {})
	return objs.get(str(handle), {}) as Dictionary


func _image_info(source: int, image_id: int) -> Dictionary:
	var bank := _main_data if source == SOURCE_MAIN else _de_data
	var imgs: Dictionary = bank.get("imagenes", {})
	return imgs.get(str(image_id), {}) as Dictionary


static func _hotspot(info: Dictionary) -> Vector2i:
	var hs: Variant = info.get("hotspot", [0, 0])
	if typeof(hs) == TYPE_ARRAY and (hs as Array).size() >= 2:
		return Vector2i(int(hs[0]), int(hs[1]))
	return Vector2i.ZERO


func _actor_rect(a: Actor) -> Rect2:
	var info := _image_info(a.source, a.image)
	var hs := _hotspot(info)
	var w := float(info.get("ancho", 0))
	var h := float(info.get("alto", 0))
	return Rect2(a.x - float(hs.x), a.y - float(hs.y), w, h)


func fade_alpha() -> float:
	if _tick < FADE_IN_TICKS:
		return clampf(1.0 - float(_tick) / float(FADE_IN_TICKS), 0.0, 1.0)
	if _tick >= FADE_OUT_START_TICK:
		return clampf(float(_tick - FADE_OUT_START_TICK) / float(FADE_OUT_TICKS), 0.0, 1.0)
	return 0.0


func music_volume() -> int:
	return MUSIC_VOLUME_PCT


func tick_count() -> int:
	return _tick


func is_finished() -> bool:
	return _finished


func actors() -> Array[Actor]:
	return _actors


func actor_by_id(id: String) -> Actor:
	return _by_id.get(id, null) as Actor


func fang_start_tick() -> int:
	return _fang_start_tick


func fang_entered_tick() -> int:
	return _fang_entered_tick


func knuckles_looked_tick() -> int:
	return _knuckles_looked_tick


func knuckles_run_tick() -> int:
	return _knuckles_run_tick


func explosions_spawned() -> int:
	return _explosions_spawned
