class_name AngelIslandDestructionSim
extends RefCounted
## Simulación fija a 60 ticks de The Destruction of Angel Island (A228).
##
## Combina la explosión de la demo de 2007 (con sus ritmos, rayos, fragmentos,
## humo, islas, nubes, resplandor y blanco final) con el Tornado dañado de la
## completa (imágenes 9797/4141). Solo simulación: no carga texturas ni dibuja.

signal sound_requested(sound_id: String)
signal finished()

const D := preload("res://levels/angel_island_destruction/angel_island_destruction_data.gd")

enum TornadoState {
	PARKED,
	LEG_1,
	LEG_2_DAMAGED,
	EXITED,
}

var _data := AngelIslandDestructionData.new()
var _rng := RandomNumberGenerator.new()
var _seed: int = D.DEFAULT_SEED
var _tick: int = 0
var _finished: bool = false
var _next_id: int = 1
var _death_egg_phase: int = 0 # 0 = cayendo/explotando, 1 = resplandor
var _death_egg_b: int = 0
var _island_timer: int = 0
var _streek_count: int = 0
var _bar_spawned: bool = false
var _glow_started_tick: int = -1
var _whiteout_tick: int = -1
var _final_sound_ticks: int = D.final_sound_ticks()

var _tornado_state: int = TornadoState.PARKED
var _tornado_anim: int = 0
var _tornado_explosions: int = 0
var _tornado_leg1_done: float = 0.0
var _tornado_exit_x: float = 468.0
var _tornado_exp_id: String = ""

var _actors: Array[AngelIslandDestructionActor] = []
var _by_id: Dictionary = {}


func _init() -> void:
	_data.load()
	reset(D.DEFAULT_SEED)


func reset(p_seed: int = D.DEFAULT_SEED) -> void:
	_seed = p_seed
	_rng.seed = p_seed
	_tick = 0
	_finished = false
	_next_id = 1
	_death_egg_phase = 0
	_death_egg_b = 0
	_island_timer = 0
	_streek_count = 0
	_bar_spawned = false
	_glow_started_tick = -1
	_whiteout_tick = -1
	_tornado_state = TornadoState.PARKED
	_tornado_explosions = 0
	_tornado_leg1_done = 0.0
	_tornado_exp_id = ""
	_actors.clear()
	_by_id.clear()
	_spawn_initial_actors()


func _spawn_initial_actors() -> void:
	_spawn_cloud("cloud_5", D.HANDLE_CLOUD_5, 321.0, 135.0, D.Z_CLOUD_5, D.CLOUD_5_SPEED)
	_spawn_cloud("cloud_3", D.HANDLE_CLOUD_3, 320.0, 93.0, D.Z_CLOUD_3, D.CLOUD_3_SPEED)
	_spawn_cloud("cloud_2", D.HANDLE_CLOUD_2, 320.0, 26.0, D.Z_CLOUD_2, D.CLOUD_2_SPEED)
	_spawn_cloud("cloud_1", D.HANDLE_CLOUD_1, 318.0, 30.0, D.Z_CLOUD_1, D.CLOUD_1_SPEED)

	var de := _add_actor("death_egg", D.HANDLE_DEATH_EGG_2, AngelIslandDestructionActor.SOURCE_DEMO,
			D.DEATH_EGG_START.x, D.DEATH_EGG_START.y, D.Z_DEATH_EGG)
	_data.setup_anim(de, 0, 0, 0, true)

	_spawn_static("deb1", D.HANDLE_DEB1, 92.0, 191.0, D.Z_DEB1)
	_spawn_static("deb4", D.HANDLE_DEB4, 291.0, 146.0, D.Z_DEB4)
	_spawn_static("deb5", D.HANDLE_DEB5, 188.0, 165.0, D.Z_DEB5)
	_spawn_static("deb3", D.HANDLE_DEB3, 254.0, 212.0, D.Z_DEB3)
	_spawn_static("deb2", D.HANDLE_DEB2, 174.0, 233.0, D.Z_DEB2)

	var tor := _add_actor("tornado", D.HANDLE_TORNADO, AngelIslandDestructionActor.SOURCE_COMPLETE,
			D.TORNADO_START.x, D.TORNADO_START.y, D.Z_TORNADO)
	_data.setup_anim(tor, _tornado_anim, 0, 0, false)

	var veil := _add_actor("veil_ao8", D.HANDLE_VEIL_AO8, AngelIslandDestructionActor.SOURCE_DEMO,
			0.0, 0.0, D.Z_VEIL_AO8, "alpha", D.ALPHA_VEIL)
	veil.visible = false
	_data.setup_anim(veil, 0, 0, 0, false)


func _spawn_cloud(id: String, handle: int, x: float, y: float, z: int, spd: float) -> void:
	var c := _add_actor(id, handle, AngelIslandDestructionActor.SOURCE_DEMO, x, y, z)
	c.is_cloud = true
	c.cloud_speed = spd
	c.cloud_width = 640.0
	_data.setup_anim(c, 0, 0, 0, false)


func _spawn_static(id: String, handle: int, x: float, y: float, z: int) -> void:
	var a := _add_actor(id, handle, AngelIslandDestructionActor.SOURCE_DEMO, x, y, z)
	_data.setup_anim(a, 0, 0, 0, false)


func set_tornado_character(anim_idx: int) -> void:
	_tornado_anim = 1 if anim_idx == 1 else 0
	var tor := _get_actor("tornado")
	if tor != null:
		_data.setup_anim(tor, _tornado_anim, 0, 0, false)


func set_view_width(view_width: float) -> void:
	var right_edge := D.FRAME_WIDTH + maxf(0.0, (view_width - D.FRAME_WIDTH) * 0.5)
	_tornado_exit_x = maxf(
		D.FRAME_WIDTH + maxf(0.0, (D.MAX_VIEW_WIDTH - D.FRAME_WIDTH) * 0.5) + D.DEFAULT_EXIT_MARGIN,
		right_edge + D.DEFAULT_EXIT_MARGIN
	)


func step() -> void:
	if _finished:
		return
	_step_clouds()
	_step_islands()
	_step_death_egg()
	_step_spawners()
	_step_fragments()
	_step_smoke()
	_step_glow_and_flash()
	_step_tornado()
	_step_animations()
	_tick += 1


func _step_clouds() -> void:
	for a in _actors:
		if not a.is_cloud:
			continue
		a.x -= a.cloud_speed
		while a.x <= 0.0:
			a.x += 320.0


func _step_islands() -> void:
	_island_timer += 1
	if _island_timer == 30:
		_nudge_y("deb4", -1.0)
		_nudge_y("deb5", -1.0)
	elif _island_timer == 45:
		_nudge_y("deb3", -1.0)
	elif _island_timer == 60:
		_nudge_y("deb2", -1.0)
		_nudge_y("deb4", -1.0)
	elif _island_timer >= D.ISLAND_CYCLE_TICKS:
		_nudge_y("deb1", -1.0)
		_nudge_y("deb3", -1.0)
		_nudge_y("deb5", -1.0)
		_island_timer = 0


func _nudge_y(id: String, dy: float) -> void:
	var a := _get_actor(id)
	if a != null:
		a.y += dy


func _step_death_egg() -> void:
	var de := _get_actor("death_egg")
	if de == null:
		return
	if _death_egg_phase == 0:
		if _tick > 0 and _tick % D.DEATH_EGG_MOVE_EVERY == 0:
			de.x += 1.0
			de.y += 1.0
			for a in _actors:
				if a.handle == D.HANDLE_STREEK:
					a.x += 1.0
					a.y += 1.0
		if D.touches_trigger(de.image, Vector2(de.x, de.y)):
			_trigger_glow_phase(de)
	else:
		_death_egg_b += 1
		if _death_egg_b > 100 and _death_egg_b < 120 and not _bar_spawned:
			_trigger_final_bar()


func _trigger_glow_phase(de: AngelIslandDestructionActor) -> void:
	_death_egg_phase = 1
	_glow_started_tick = _tick
	var flash := _add_actor("flash_ao4", D.HANDLE_FLASH_AO4, AngelIslandDestructionActor.SOURCE_DEMO,
			0.0, 0.0, D.Z_FLASH_AO4, "add", 1.0)
	flash.destroy_on_anim_end = true
	_data.setup_anim(flash, 0, 0, 0, false)
	var glow := _add_actor("glow_ao3", D.HANDLE_GLOW_AO3, AngelIslandDestructionActor.SOURCE_DEMO,
			de.x, de.y, D.Z_GLOW_AO3, "add", 1.0)
	_data.setup_anim(glow, 0, 0, 0, true)
	sound_requested.emit(SampleNames.AID_GLOW)


func _trigger_final_bar() -> void:
	_bar_spawned = true
	_death_egg_b = 222
	_whiteout_tick = _tick
	var bar := _add_actor("bar_ao5", D.HANDLE_BAR_AO5, AngelIslandDestructionActor.SOURCE_DEMO,
			160.0, 120.0, D.Z_BAR_AO5, "add", 1.0)
	bar.destroy_on_anim_end = true
	_data.setup_anim(bar, 0, 0, 0, false)
	var veil := _get_actor("veil_ao8")
	if veil != null:
		veil.visible = true
	sound_requested.emit(SampleNames.AID_FINAL_FLASH)


func _step_spawners() -> void:
	if _death_egg_phase != 0:
		return
	var de := _get_actor("death_egg")
	if de == null:
		return
	if _tick > 0 and _tick % D.STREEK_EVERY == 0:
		_spawn_streek(de)
	if _tick > 0 and _tick % D.FRAGMENT_EVERY == 0:
		_spawn_fragment(de)
	if _tick > 0 and _tick % D.BOSS_EXPLOSION_EVERY == 0:
		_spawn_boss_explosion()


func _spawn_streek(de: AngelIslandDestructionActor) -> void:
	var ox := float(_rng.randi_range(-D.STREEK_OFFSET_RANGE, D.STREEK_OFFSET_RANGE))
	var oy := float(_rng.randi_range(-D.STREEK_OFFSET_RANGE, D.STREEK_OFFSET_RANGE))
	if ox == 0.0 and oy == 0.0:
		ox = 1.0
	var st := _add_actor(_alloc_id("streek"), D.HANDLE_STREEK, AngelIslandDestructionActor.SOURCE_DEMO,
			de.x + ox, de.y + oy, D.Z_STREEK, "add", 1.0)
	_streek_count += 1
	_data.setup_anim(st, 0, _outward_dir(ox, oy), 11, true)


## Dirección de Fusion (32, 0 a la derecha, antihoraria) que se aleja del centro:
## la de mirar al Death Egg más 16 (evento #2).
static func _outward_dir(ox: float, oy: float) -> int:
	return posmod(roundi(atan2(-oy, ox) / TAU * 32.0), 32)


func _spawn_fragment(de: AngelIslandDestructionActor) -> void:
	var fx := de.x - 40.0 + float(_rng.randi_range(0, 79))
	var fy := de.y - 40.0 + float(_rng.randi_range(0, 79))
	var frag := _add_actor(_alloc_id("frag"), D.HANDLE_FRAGMENT_AO6, AngelIslandDestructionActor.SOURCE_DEMO,
			fx, fy, D.Z_FRAGMENT)
	frag.alt_a = _rng.randi_range(0, 4)
	frag.alt_c = 0
	frag.alt_z = 0
	var angle := _rng.randf_range(0.0, TAU)
	frag.speed = 2.5
	frag.vx = cos(angle) * frag.speed
	frag.vy = sin(angle) * frag.speed
	_data.setup_anim(frag, 0, 0, 0, true)
	sound_requested.emit(SampleNames.AID_FRAGMENT)


func _spawn_boss_explosion() -> void:
	var frags: Array[AngelIslandDestructionActor] = []
	for a in _actors:
		if a.handle == D.HANDLE_FRAGMENT_AO6:
			frags.append(a)
	if frags.is_empty():
		return
	var target := frags[frags.size() - 1]
	var ex := _add_actor(_alloc_id("bexp"), D.HANDLE_BOSS_EXPLOSION, AngelIslandDestructionActor.SOURCE_DEMO,
			target.x - 5.0 + float(_rng.randi_range(0, 9)), target.y, D.Z_BOSS_EXPLOSION, "or", D.ALPHA_BOSS_EXP)
	ex.destroy_on_anim_end = true
	_data.setup_anim(ex, 0, 0, 0, false)


func _step_fragments() -> void:
	var to_remove: Array[String] = []
	for a in _actors:
		if a.handle != D.HANDLE_FRAGMENT_AO6:
			continue
		if a.alt_c == 0:
			_spawn_smoke(a.x, a.y)
			a.alt_c = 1
		a.y -= float(a.alt_a)
		a.x += a.vx
		a.y += a.vy
		a.speed = maxf(0.0, a.speed - 0.14)
		var len_v := Vector2(a.vx, a.vy).length()
		if len_v > 0.001:
			a.vx = a.vx / len_v * a.speed
			a.vy = a.vy / len_v * a.speed
		a.alt_z += 1
		if _tick % D.FRAGMENT_GRAVITY_EVERY == 0:
			a.alt_a -= 1
		if a.alt_z >= D.FRAGMENT_LIFE_TICKS:
			_spawn_smoke(a.x, a.y)
			to_remove.append(a.id)
	for id in to_remove:
		_remove_actor(id)


func _spawn_smoke(x: float, y: float) -> void:
	var sm := _add_actor(_alloc_id("smoke"), D.HANDLE_SMOKE_AO19, AngelIslandDestructionActor.SOURCE_DEMO,
			x, y, D.Z_SMOKE, "or", 1.0)
	sm.alt_z = 0
	sm.scale = 1.0
	sm.destroy_on_anim_end = false
	_data.setup_anim(sm, 0, 0, 0, false)


func _step_smoke() -> void:
	var to_remove: Array[String] = []
	for a in _actors:
		if a.handle != D.HANDLE_SMOKE_AO19:
			continue
		a.alt_z += 1
		a.scale = maxf(0.0, 1.0 - float(a.alt_z) / float(D.SMOKE_LIFE_TICKS))
		if a.alt_z >= D.SMOKE_LIFE_TICKS:
			to_remove.append(a.id)
	for id in to_remove:
		_remove_actor(id)


func _step_glow_and_flash() -> void:
	var de := _get_actor("death_egg")
	var glow := _get_actor("glow_ao3")
	if de != null and glow != null:
		glow.x = de.x
		glow.y = de.y
	# Con el rayo acabado, el blanco se mantiene hasta que acaba su sonido.
	if _bar_spawned and _get_actor("bar_ao5") == null \
			and _tick - _whiteout_tick >= _final_sound_ticks:
		_finished = true
		finished.emit()


func _step_tornado() -> void:
	var tor := _get_actor("tornado")
	if tor == null:
		return
	if _tornado_state == TornadoState.PARKED:
		if _tick >= D.TORNADO_DEPART_TICK:
			_tornado_state = TornadoState.LEG_1
	elif _tornado_state == TornadoState.LEG_1:
		var step_x := minf(D.TORNADO_LEG1_SPEED, D.TORNADO_LEG1_DIST - _tornado_leg1_done)
		tor.x += step_x
		_tornado_leg1_done += step_x
		if _tornado_leg1_done >= D.TORNADO_LEG1_DIST:
			_explode_tornado_once(tor)
			_tornado_state = TornadoState.LEG_2_DAMAGED
	elif _tornado_state == TornadoState.LEG_2_DAMAGED:
		var dir := D.TORNADO_LEG2_VEC.normalized()
		tor.x += dir.x * D.TORNADO_LEG2_SPEED
		tor.y += dir.y * D.TORNADO_LEG2_SPEED
		var exp := _get_actor(_tornado_exp_id)
		if exp != null:
			exp.x = tor.x + D.TORNADO_EXP_OFFSET.x
			exp.y = tor.y + D.TORNADO_EXP_OFFSET.y
		if tor.x > _tornado_exit_x:
			_tornado_state = TornadoState.EXITED
			tor.visible = false
			if _tornado_exp_id != "":
				_remove_actor(_tornado_exp_id)
				_tornado_exp_id = ""


func _explode_tornado_once(tor: AngelIslandDestructionActor) -> void:
	_tornado_explosions += 1
	sound_requested.emit(SampleNames.AID_TORNADO_BOOM)
	var exp := _add_actor("tornado_exp", D.HANDLE_TORNADO_EXPLOSION,
			AngelIslandDestructionActor.SOURCE_COMPLETE,
			tor.x + D.TORNADO_EXP_OFFSET.x, tor.y + D.TORNADO_EXP_OFFSET.y, D.Z_TORNADO_EXPLOSION)
	exp.scale = D.TORNADO_EXP_SCALE
	exp.owner_id = tor.id
	_tornado_exp_id = exp.id
	_data.setup_anim(exp, 4, 0, 2, true)


func _step_animations() -> void:
	var to_remove: Array[String] = []
	for a in _actors:
		if _data.step_actor_anim(a):
			to_remove.append(a.id)
	for id in to_remove:
		_remove_actor(id)


func _add_actor(
	id: String,
	handle: int,
	source: int,
	x: float,
	y: float,
	order: int,
	blend: String = "normal",
	alpha: float = 1.0
) -> AngelIslandDestructionActor:
	var a := AngelIslandDestructionActor.create(id, handle, source, x, y, order, blend, alpha)
	_actors.append(a)
	_by_id[id] = a
	return a


func _get_actor(id: String) -> AngelIslandDestructionActor:
	return _by_id.get(id, null) as AngelIslandDestructionActor


func _remove_actor(id: String) -> void:
	if not _by_id.has(id):
		return
	var target: AngelIslandDestructionActor = _by_id[id]
	_by_id.erase(id)
	_actors.erase(target)


func _alloc_id(prefix: String) -> String:
	var id := "%s_%d" % [prefix, _next_id]
	_next_id += 1
	return id


func skip() -> void:
	if _finished:
		return
	_finished = true
	finished.emit()


func is_finished() -> bool:
	return _finished


func tick_count() -> int:
	return _tick


func seed_value() -> int:
	return _seed


func actors() -> Array[AngelIslandDestructionActor]:
	return _actors


func death_egg_phase() -> int:
	return _death_egg_phase


func glow_started_tick() -> int:
	return _glow_started_tick


func whiteout_tick() -> int:
	return _whiteout_tick


func tornado_state() -> int:
	return _tornado_state


func tornado_explosion_count() -> int:
	return _tornado_explosions


func tornado_position() -> Vector2:
	var tor := _get_actor("tornado")
	return Vector2(tor.x, tor.y) if tor != null else Vector2.ZERO


func whiteout_alpha() -> float:
	if _finished:
		return 1.0
	# Mientras se abre, el blanco lo pone el propio rayo.
	if not _bar_spawned or _get_actor("bar_ao5") != null:
		return 0.0
	return 1.0


func timeline_snapshot() -> Dictionary:
	var de := _get_actor("death_egg")
	var tor := _get_actor("tornado")
	return {
		"tick": _tick,
		"phase": _death_egg_phase,
		"de_x": de.x if de != null else -1.0,
		"de_y": de.y if de != null else -1.0,
		"streeks": _streek_count,
		"actors": _actors.size(),
		"tor_state": _tornado_state,
		"tor_x": tor.x if tor != null else -1.0,
		"tor_y": tor.y if tor != null else -1.0,
		"tor_exp": _tornado_explosions,
		"finished": _finished,
	}
