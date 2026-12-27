extends RefCounted
## A386: el nivel avanza, descarga y dibuja los objetos que aporta la zona.

const PEAK_PANIC := preload("res://levels/peak_panic/common/peak_panic_rules.gd")
const VIEW := preload("res://engine/presentation/level/level_objects_view.gd")
const BG := preload("res://levels/peak_panic/common/peak_panic_background.gd")
const WATER := "res://assets/water/water.json"
const SAMPLE_OBJECT := "collapsebridge"


class Probe:
	extends ZoneObject
	var steps := 0
	## object_handle de una pieza creada en juego; -1 = ninguna.
	var spawned := -1

	func extra_handles() -> Array:
		return [spawned] if spawned >= 0 else []

	func visible_parts() -> Array:
		var out := super.visible_parts()
		if spawned >= 0:
			out.append({"key": "spawned", "handle": spawned, "layer": 0, "x": x, "y": y})
		return out

	func step(_level: Node) -> void:
		steps += 1


class Rules:
	extends "res://levels/peak_panic/common/peak_panic_rules.gd"

	func create_objects(inert: Array, _params: Dictionary) -> Array:
		for e: Dictionary in inert:
			if str(e["object"]) == SAMPLE_OBJECT:
				var o := Probe.new()
				o.id = int(e["id"])
				o.x = int(e["x"])
				o.y = int(e["y"])
				o.spawn_x = o.x
				o.spawn_y = o.y
				inert.erase(e)
				return [o]
		return []


func _level() -> Level:
	var level := Level.new()
	var rules := Rules.new(1)
	level.zone = rules
	level.load_level(rules.collision_path(), WATER, BG.FRAME_ACT_1, rules.start_position, rules.layout_path())
	return level


func test_avanza_se_dibuja_y_se_oculta_lejos() -> Variant:
	var level := _level()
	if level.zone_objects.size() != 1:
		var found := level.zone_objects.size()
		level.free()
		return "objetos de zona: %d" % found
	var o: Probe = level.zone_objects[0]
	var view: LevelObjectsView = VIEW.new()
	view.culling = false
	view.setup(level)
	level.camera.cam_x = o.x - 100
	level.tick()
	view.tick()
	var key := o.get_instance_id()
	var bad: Array = []
	if o.steps != 1:
		bad.append("ticks %d" % o.steps)
	if not view._entries.has(key) or not view._entries[key].sprite.visible:
		bad.append("no se dibuja")
	o.loaded = false
	view.tick()
	if view._entries.has(key) and view._entries[key].sprite.visible:
		bad.append("se dibuja descargado")
	view.free()
	level.free()
	return true if bad.is_empty() else str(bad)


func test_vuelve_a_su_sitio_al_reaparecer() -> Variant:
	var level := _level()
	var p := level.add_start_player(ReplayInput.new())
	var o: Probe = level.zone_objects[0]
	var start := Vector2i(o.x, o.y)
	o.x += 50
	level._respawn(p)
	var got := Vector2i(o.x, o.y)
	level.free()
	return true if got == start else "queda en %s y no en %s" % [got, start]


func test_cada_archivo_de_la_zona_cumple_el_contrato() -> Variant:
	for act: int in [1, 2]:
		var rules := PEAK_PANIC.new(act)
		for script: Script in PEAK_PANIC.COMMON_OBJECTS + PEAK_PANIC.ACT_OBJECTS[act] + PEAK_PANIC.BOSSES[act]:
			for type: String in script.TRIGGER_TYPES:
				if not type in rules.trigger_types:
					return "%s: falta el disparador %s" % [script.resource_path, type]
	return true


func test_dibuja_y_retira_una_pieza_creada_en_juego() -> Variant:
	var level := _level()
	var o: Probe = level.zone_objects[0]
	o.spawned = 1539
	var view: LevelObjectsView = VIEW.new()
	view.culling = false
	view.setup(level)
	view.tick()
	var bad: Array = []
	if not view._entries.has("spawned") or not view._entries["spawned"].sprite.visible:
		bad.append("no se dibuja")
	o.spawned = -1
	view.tick()
	if view._entries.has("spawned") and view._entries["spawned"].sprite.visible:
		bad.append("sigue dibujada")
	view.free()
	level.free()
	return true if bad.is_empty() else str(bad)
