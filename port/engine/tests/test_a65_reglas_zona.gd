extends RefCounted
## Bloque A65: reglas de zona fuera del motor de simulación (ZoneRules).

const C = preload("res://engine/physics_constants.gd")
const H = preload("res://engine/tests/helpers.gd")
const LEVEL_SCENE := preload("res://engine/simulation/level/level.tscn")

const FORBIDDEN_TOKENS := ["FINAL_FALL", "FF1", "FF2"]


class _CustomZone extends ZoneRules:
	func _init() -> void:
		act = 7
		start_position = Vector2i(120, 140)
		bg_order.assign(["bg_inside", "bg_outside"])
		bg_states = {
			"bg_inside": 11,
			"bg_outside": 22,
		}
		secret_sound = "custom_secret"

	func initial_bg_for(p: Player) -> int:
		if p.pixel_y() > 500:
			return 33
		return -1

	func checkpoint_bg_for(p: Player, elapsed_ticks: int) -> int:
		if elapsed_ticks < 3 and p.pixel_x() > 400:
			return 44
		return -1


static func _collect_gd_files(dir_path: String, out: Array[String]) -> void:
	var dir := DirAccess.open(dir_path)
	if dir == null:
		return
	dir.list_dir_begin()
	var name := dir.get_next()
	while name != "":
		if not name.begins_with("."):
			var full := dir_path.path_join(name)
			if dir.current_is_dir():
				_collect_gd_files(full, out)
			elif name.ends_with(".gd"):
				out.append(full)
		name = dir.get_next()
	dir.list_dir_end()


## Devuelve la porción de código de una línea, sin el comentario de `#` fuera de comillas.
static func _strip_comment(line: String) -> String:
	var in_single := false
	var in_double := false
	var escaped := false
	for i in line.length():
		var ch := line[i]
		if escaped:
			escaped = false
			continue
		if ch == "\\" and (in_single or in_double):
			escaped = true
			continue
		if ch == "'" and not in_double:
			in_single = not in_single
		elif ch == "\"" and not in_single:
			in_double = not in_double
		elif ch == "#" and not in_single and not in_double:
			return line.substr(0, i)
	return line


func test_simulacion_no_nombra_final_fall() -> Variant:
	var files: Array[String] = []
	_collect_gd_files("res://engine/simulation", files)
	if files.is_empty():
		return "no se encontraron archivos .gd en res://engine/simulation"
	var hits: Array[String] = []
	for path: String in files:
		var text := FileAccess.get_file_as_string(path)
		var lines := text.split("\n")
		for idx in lines.size():
			var code := _strip_comment(lines[idx])
			for tok: String in FORBIDDEN_TOKENS:
				if code.contains(tok):
					hits.append("%s:%d (%s)" % [path, idx + 1, tok])
	if not hits.is_empty():
		return "engine/simulation nombra Final Fall fuera de comentarios: %s" % ", ".join(hits)
	return true


func test_nivel_con_zone_rules_de_prueba_usa_sus_valores() -> Variant:
	var lv: Level = LEVEL_SCENE.instantiate()
	lv.screen_size_override = Vector2i(320, 224)
	lv.zone = _CustomZone.new()
	if not lv.load_map(H.flat_floor_map(), null, 99, lv.zone.start_position):
		lv.free()
		return "no cargó el mapa con ZoneRules de prueba"

	var p := lv.add_start_player(ReplayInput.new())
	if Vector2i(p.pixel_x(), p.pixel_y()) != Vector2i(120, 140):
		var pos := Vector2i(p.pixel_x(), p.pixel_y())
		lv.free()
		return "start_position ignorado: esperado (120, 140), obtenido %s" % str(pos)

	var sounds: Array[String] = []
	lv.triggers.sound_requested.connect(func(s: String) -> void: sounds.append(s))
	var stages: Array = []
	lv.special_stage_requested.connect(func(a: int, rid: int) -> void: stages.append([a, rid]))

	var ring := GiantRing.create(1, "Active 28", 120, 140, 0)
	lv.set_objects([], [], [], [], [], [], [], [], [], [], [
		LevelTriggers.Trigger.create(1, "inside", "bg_inside", Rect2i(100, 100, 40, 60)),
		LevelTriggers.Trigger.create(2, "outside", "bg_outside", Rect2i(100, 100, 40, 60)),
		LevelTriggers.Trigger.create(3, "Secret Sensor", "zone_secret", Rect2i(100, 100, 40, 60)),
	], [ring])

	# Tick 1: bg_order evalúa bg_inside (11) y luego bg_outside (22) -> queda 22;
	# zone_secret emite "custom_secret".
	lv.tick()
	if lv.triggers.background_state != 22:
		var st := lv.triggers.background_state
		lv.free()
		return "bg_order/bg_states ignorados: esperado 22, obtenido %d" % st
	if sounds != ["custom_secret"]:
		lv.free()
		return "secret_sound ignorado: %s" % str(sounds)

	# Checkpoint rule: en tick < 3 y x > 400 fija 44.
	p.set_pixel_position(450, 140)
	lv.tick()
	if lv.triggers.background_state != 44:
		var st := lv.triggers.background_state
		lv.free()
		return "checkpoint_bg_for ignorado: esperado 44, obtenido %d" % st

	# GiantRing usa zone.act (7) cuando tick_count > GIANT_RING_TOUCH_AFTER_TICKS.
	lv.tick_count = C.GIANT_RING_TOUCH_AFTER_TICKS + 1
	p.set_pixel_position(120, 140)
	lv.tick()
	var used_7 := lv.save_state.is_ring_used(7, 0)
	var stages_got := stages.duplicate()

	# initial_bg_for: con jugador en y = 600 al iniciar, background_state = 33.
	var lv2: Level = LEVEL_SCENE.instantiate()
	lv2.screen_size_override = Vector2i(320, 224)
	lv2.zone = _CustomZone.new()
	lv2.load_map(H.flat_floor_map(), null, 99)
	lv2.add_player(ReplayInput.new(), 120, 600)
	lv2.set_objects([], [], [], [], [], [], [], [], [], [], [])
	lv2.tick()
	var init_bg := lv2.triggers.background_state
	lv2.free()
	lv.free()

	if not used_7 or stages_got != [[7, 0]]:
		return "GiantRing no usó zone.act=7: used=%s stages=%s" % [str(used_7), str(stages_got)]
	if init_bg != 33:
		return "initial_bg_for ignorado: esperado 33, obtenido %d" % init_bg
	return true


func test_sin_reglas_carga_y_no_cambia_de_fondo() -> Variant:
	var lv: Level = LEVEL_SCENE.instantiate()
	lv.screen_size_override = Vector2i(320, 224)
	# Asignar null también cae a las reglas neutras.
	lv.zone = null
	if not lv.load_map(H.flat_floor_map(), null, 99):
		lv.free()
		return "no cargó sin reglas"
	var p := lv.add_player(ReplayInput.new(), 120, 3000)
	var bg_events: Array[int] = []
	var sounds: Array[String] = []
	lv.triggers.background_changed.connect(func(st: int) -> void: bg_events.append(st))
	lv.triggers.sound_requested.connect(func(s: String) -> void: sounds.append(s))
	lv.set_objects([], [], [], [], [], [], [], [], [], [], [
		LevelTriggers.Trigger.create(1, "outside", "bg_outside", Rect2i(100, 2980, 40, 40)),
		LevelTriggers.Trigger.create(2, "inside", "bg_inside", Rect2i(100, 2980, 40, 40)),
		LevelTriggers.Trigger.create(3, "inside 2", "bg_inside_2", Rect2i(100, 2980, 40, 40)),
		LevelTriggers.Trigger.create(4, "outside 2", "bg_outside_2", Rect2i(100, 2980, 40, 40)),
		LevelTriggers.Trigger.create(5, "Secret Sensor", "zone_secret", Rect2i(100, 2980, 40, 40)),
	])
	lv.tick()
	p.set_pixel_position(2000, 140)
	lv.tick()
	var got := [lv.loaded, lv.zone.act, lv.zone.start_position, lv.triggers.background_state,
		bg_events, sounds, lv.triggers.secret_discovered]
	lv.free()
	var want := [true, 1, Vector2i.ZERO, C.BG_STATE_DEFAULT, [], [], true]
	if got != want:
		return "sin reglas: esperado %s, obtenido %s" % [str(want), str(got)]
	return true
