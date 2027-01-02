extends RefCounted
## A624: Desert Dash — charcos de aceite ('Oil Ocean', 'oilval') y tuberías de
## aceite ('oiltube', 'tubeleft' a 'tubeleft 4', 'tubedown', 'tubeout').

const C := preload("res://engine/physics_constants.gd")
const ACT_1 := "res://levels/desert_dash/act_1/desert_dash_1.tscn"
const ACT_2 := "res://levels/desert_dash/act_2/desert_dash_2.tscn"
const VIEW := Vector2i(427, 240)
const SPEEDS: Array[int] = [0x200, 0x600, 0xC00]
const CHARACTERS: Array[int] = [C.CHARACTER_SONIC, C.CHARACTER_TAILS, C.CHARACTER_KNUCKLES]
const CHAR_NAMES := {
	C.CHARACTER_SONIC: "sonic",
	C.CHARACTER_TAILS: "tails",
	C.CHARACTER_KNUCKLES: "knuckles",
}

## Entradas de tubería y la X aproximada de su salida ('tubeleft 2') por acto.
## entry_by_speed permite entrar a 0x200, 0x600 y 0xC00 cayendo sobre la entrada
## en pozos anchos con dos charcos contiguos (A1 t2, A2 t1).
const TUBES := {
	ACT_1: [
		{"entry": Vector2i(1780, 845), "dir": 1, "exit_x": 1538, "exit_y": 272},
		{"entry": Vector2i(4490, 2085), "dir": 1, "exit_x": 4188, "exit_y": 644},
		{"entry": Vector2i(7630, 2410), "dir": -1, "exit_x": 7745, "exit_y": 629},
	],
	ACT_2: [
		{"entry": Vector2i(1010, 365), "dir": 1, "exit_x": 1783, "exit_y": 1856},
		{"entry": Vector2i(4433, 1580), "dir": -1, "lead": {0x200: 15, 0x600: 85, 0xC00: 220},
			"exit_x": 4121, "exit_y": 1032, "exit_spikes": true},
		{"entry": Vector2i(4585, 1560), "dir": 1, "exit_x": 5184, "exit_y": 1069},
	],
}


class _FixedInput:
	extends InputSource
	var state := InputState.new()

	func poll() -> InputState:
		return state.duplicate_state()


static func _open(path: String, decor := false) -> Node2D:
	var prev := MenuRoutes.launched_character_id
	MenuRoutes.launched_character_id = "sonic"
	var scene: Node2D = (load(path) as PackedScene).instantiate()
	var ok: bool = scene.setup(VIEW, decor, _FixedInput.new())
	MenuRoutes.launched_character_id = prev
	if ok and scene.level != null:
		return scene
	_close(scene)
	return null


static func _close(scene: Node2D) -> void:
	scene.free()
	AudioCatalog.set_zone("")


static func _find_leader(level: Level, method_name: String) -> ZoneObject:
	for o: ZoneObject in level.zone_objects:
		if o.has_method(method_name) and bool(o.call(method_name)):
			return o
	return null


static func _place_player(level: Level, p: Player, pos: Vector2i,
		xsp := 0, ysp := 0, grounded := false) -> void:
	if level.is_captured(p):
		level.release_captured_player(p)
	for o: LevelObject in level.platforms + level.zone_objects + level.spikes:
		o.set_standing(p, false)
	p.standing_on = null
	p.on_object = false
	p.dead = false
	p.gone = false
	p.hurt = false
	p.drowning = false
	p.visible = true
	p.control_locked = false
	p.rolling = false
	p.jumping = false
	p.rolljumping = false
	p.spindash = false
	p.set_stand_radii()
	p.character.reset(p)
	p.grounded = grounded
	p.ground_angle = 0
	p.x_sub = pos.x << C.SUBPIXEL_SHIFT
	p.y_sub = pos.y << C.SUBPIXEL_SHIFT
	p.xsp = xsp
	p.gsp = xsp if grounded else 0
	p.ysp = ysp
	p.sync_position()
	level.camera.reset_to_target()


static func _ride_tube(level: Level, p: Player, tube: ZoneObject,
		entry: Vector2i, speed: int, sounds: Array) -> Dictionary:
	_place_player(level, p, entry, speed, 0, false)
	(p.input_source as _FixedInput).state = InputState.new()
	var saw_captured := false
	var saw_hidden := false
	var saw_exit_visible := false
	var entered_tick := -1
	var exited_tick := -1
	for t in 700:
		level.tick()
		if tube.call("is_riding", p):
			if entered_tick < 0:
				entered_tick = t
			if level.is_captured(p):
				saw_captured = true
			if not p.visible:
				saw_hidden = true
			if int(tube.call("phase_of", p)) == 3 and p.visible:
				saw_exit_visible = true
		elif entered_tick >= 0:
			exited_tick = t
			break
		if p.dead:
			break
	return {
		"entered": entered_tick, "exited": exited_tick,
		"captured": saw_captured, "hidden": saw_hidden,
		"exit_visible": saw_exit_visible,
		"spindash": sounds.has(SampleNames.SPINDASH),
		"dash": sounds.has(SampleNames.DASH),
	}


func test_aceite_freno_caida_salto_y_muerte() -> Variant:
	var scene := _open(ACT_1)
	if scene == null:
		return "no carga Acto 1"
	var lv: Level = scene.level
	var p: Player = scene.player
	var input := p.input_source as _FixedInput
	var pool := _find_leader(lv, "is_oil_pool_leader")
	var sounds: Array = []
	lv.sound_requested.connect(func(s: String) -> void: sounds.append(s))
	var errors := ""

	# 1. Arrastre horizontal (> 3 px/tick frena 0,3; <= 3 no frena) y tope de caída (1 px/tick).
	_place_player(lv, p, Vector2i(410, 890), 0x600, 0x600, false)
	lv.tick()
	if p.xsp != 0x600 - C.OIL_POOL_DRAG_STEP:
		errors += "freno +vx esperado %d, dio %d; " % [0x600 - C.OIL_POOL_DRAG_STEP, p.xsp]
	if p.ysp != C.OIL_POOL_MAX_FALL_SPEED:
		errors += "tope caida esperado %d, dio %d; " % [C.OIL_POOL_MAX_FALL_SPEED, p.ysp]
	_place_player(lv, p, Vector2i(410, 890), -0x600, 0, false)
	lv.tick()
	if p.xsp != -0x600 + C.OIL_POOL_DRAG_STEP:
		errors += "freno -vx esperado %d, dio %d; " % [-0x600 + C.OIL_POOL_DRAG_STEP, p.xsp]
	_place_player(lv, p, Vector2i(410, 890), 0x300, 0, false)
	lv.tick()
	if p.xsp != 0x300:
		errors += "sin freno en <= 3 px/tick: dio %d; " % p.xsp

	# 2. Salto dentro del aceite (vy = -5, bola, sonido 'jump') para los 3 personajes.
	for cid: int in CHARACTERS:
		p.character = CharacterFactory.create(cid)
		sounds.clear()
		_place_player(lv, p, Vector2i(410, 900), 0, C.OIL_POOL_MAX_FALL_SPEED, false)
		p.jumping = true
		input.state = InputState.new()
		input.state.jump_held = true
		input.state.jump_pressed = true
		lv.tick()
		input.state = InputState.new()
		if p.ysp != -C.OIL_POOL_JUMP_SPEED or not p.rolling or not sounds.has(C.SAND_OIL_JUMP_SOUND):
			errors += "salto aceite %s: ysp=%d roll=%s sounds=%s; " % [
				CHAR_NAMES[cid], p.ysp, p.rolling, str(sounds)]

	# 3. Hundimiento > 30 ticks sin oiltube mata al jugador y baja Oil Ocean delantero a L1.
	p.character = CharacterFactory.create(C.CHARACTER_SONIC)
	_place_player(lv, p, Vector2i(410, 950 - p.height_radius), 0, 0, true)
	for i in C.OIL_POOL_SINK_TICKS:
		lv.tick()
	if p.dead or int(pool.call("sink_ticks_of", p)) != C.OIL_POOL_SINK_TICKS:
		errors += "a los 30 ticks no debe morir (dead=%s, sink=%d); " % [
			p.dead, int(pool.call("sink_ticks_of", p))]
	lv.tick()
	if not p.dead:
		errors += "en tick 31 hundido en aceite debe morir; "
	lv.tick()
	var front_moved := false
	for o: ZoneObject in lv.zone_objects:
		if o.object_name == "Oil Ocean" and o.near_view:
			for part: Dictionary in o.visible_parts():
				if int(part["layer"]) == C.OIL_POOL_DEAD_LAYER:
					front_moved = true
	if not front_moved:
		errors += "Oil Ocean no paso a L1 al morir; "

	_close(scene)
	return true if errors == "" else errors


func test_todas_las_tuberias_tres_personajes_y_velocidades() -> Variant:
	var errors := ""
	for path: String in [ACT_1, ACT_2]:
		var scene := _open(path)
		if scene == null:
			errors += "no carga %s; " % path.get_file()
			continue
		var lv: Level = scene.level
		var p: Player = scene.player
		var tube := _find_leader(lv, "is_oil_tube_leader")
		var sounds: Array = []
		lv.sound_requested.connect(func(s: String) -> void: sounds.append(s))
		for cid: int in CHARACTERS:
			p.character = CharacterFactory.create(cid)
			for idx: int in TUBES[path].size():
				var spec: Dictionary = TUBES[path][idx]
				var dir: int = int(spec["dir"])
				var leads: Dictionary = spec.get("lead", {})
				var has_spikes := bool(spec.get("exit_spikes", false))
				for spd: int in SPEEDS:
					sounds.clear()
					p.rings = 10 if has_spikes else 0
					var pos: Vector2i = spec["entry"] - Vector2i(int(leads.get(spd, 0)) * dir, 0)
					var r := _ride_tube(lv, p, tube, pos, spd * dir, sounds)
					var dx := absi(p.pixel_x() - int(spec["exit_x"]))
					var dy := absi(p.pixel_y() + p.height_radius - int(spec["exit_y"]))
					var landed_ok: bool = p.grounded or (has_spikes and p.hurt)
					if r["exited"] < 0 or p.dead or not landed_ok or p.control_locked \
							or not r["captured"] or not r["hidden"] or not r["exit_visible"] \
							or not r["spindash"] or not r["dash"] or dx > 72 or dy > 64:
						errors += "%s %s t%d v=0x%X: r=%s pos=(%d,%d) g=%s lock=%s dead=%s; " % [
							path.get_file(), CHAR_NAMES[cid], idx, spd, str(r),
							p.pixel_x(), p.pixel_y(), p.grounded, p.control_locked, p.dead]
		_close(scene)
	return true if errors == "" else errors


func test_salir_y_volver_a_entrar_y_multijugador() -> Variant:
	var scene := _open(ACT_1)
	if scene == null:
		return "no carga Acto 1"
	var lv: Level = scene.level
	var p1: Player = scene.player
	var tube := _find_leader(lv, "is_oil_tube_leader")
	var sounds: Array = []
	lv.sound_requested.connect(func(s: String) -> void: sounds.append(s))
	var spec: Dictionary = TUBES[ACT_1][0]
	var errors := ""

	# Dos viajes seguidos: salir, andar un poco y volver a entrar.
	for lap in 2:
		sounds.clear()
		var r := _ride_tube(lv, p1, tube, spec["entry"], 0x600, sounds)
		if r["exited"] < 0 or p1.dead or not p1.grounded or p1.control_locked:
			errors += "vuelta %d fallo: %s; " % [lap + 1, str(r)]
		var start_x := p1.pixel_x()
		var inp := p1.input_source as _FixedInput
		inp.state = InputState.new()
		inp.state.right = true
		for _i in 10:
			lv.tick()
		inp.state = InputState.new()
		if p1.pixel_x() <= start_x:
			errors += "vuelta %d bloqueado tras salir (x=%d->%d); " % [lap + 1, start_x, p1.pixel_x()]

	# Dos jugadores: p1 entra en tubería, p2 fuera no queda capturado ni oculto.
	var p2 := lv.add_player(_FixedInput.new(), 319, 801, C.CHARACTER_TAILS)
	_place_player(lv, p1, spec["entry"], 0, 0, false)
	_place_player(lv, p2, Vector2i(319, 801), 0, 0, true)
	for _i in 80:
		lv.tick()
		if tube.call("is_riding", p1):
			break
	if not tube.call("is_riding", p1) or tube.call("is_riding", p2) \
			or lv.is_captured(p2) or not p2.visible:
		errors += "multijugador: p1=%s p2=%s p2_cap=%s p2_vis=%s; " % [
			tube.call("is_riding", p1), tube.call("is_riding", p2),
			lv.is_captured(p2), p2.visible]
	lv.remove_player(p2)
	_close(scene)
	return true if errors == "" else errors


func test_super_escudos_y_boost_en_aceite_y_tuberia() -> Variant:
	var scene := _open(ACT_1)
	if scene == null:
		return "no carga Acto 1"
	var lv: Level = scene.level
	var p: Player = scene.player
	var tube := _find_leader(lv, "is_oil_tube_leader")
	var sounds: Array = []
	lv.sound_requested.connect(func(s: String) -> void: sounds.append(s))
	var spec: Dictionary = TUBES[ACT_1][0]
	var errors := ""

	# Escudos (fuego, burbuja, rayo).
	for sh: int in [PlayerHealth.SHIELD_FIRE, PlayerHealth.SHIELD_AQUA, PlayerHealth.SHIELD_LIGHTNING]:
		p.shield = sh
		var r := _ride_tube(lv, p, tube, spec["entry"], 0x600, sounds)
		if r["exited"] < 0 or p.dead or p.shield != sh or not p.visible:
			errors += "escudo %d fallo: r=%s shield=%d vis=%s; " % [sh, str(r), p.shield, p.visible]

	# Super Sonic.
	p.shield = PlayerHealth.SHIELD_NONE
	p.rings = 60
	p.super_allowed = true
	p.super_form.try_start(p, InputState.make(false, false, false, false, false, false, false, true))
	var rs := _ride_tube(lv, p, tube, spec["entry"], 0x600, sounds)
	if rs["exited"] < 0 or p.dead or not p.visible or p.control_locked:
		errors += "super sonic fallo: %s; " % str(rs)
	p.super_form.revert()

	# Boost de Sonic.
	p.rings = 20
	_place_player(lv, p, spec["entry"], 0xC00, 0, false)
	var rb := _ride_tube(lv, p, tube, spec["entry"], 0xC00, sounds)
	if rb["exited"] < 0 or p.dead or not p.visible or p.control_locked:
		errors += "boost sonic fallo: %s; " % str(rb)

	_close(scene)
	return true if errors == "" else errors


func test_dibujo_lejos_y_capa_de_tubeout() -> Variant:
	var scene := _open(ACT_1, true)
	if scene == null:
		return "no carga Acto 1 con decor"
	scene.flush_staged_setup()
	var lv: Level = scene.level
	var p: Player = scene.player
	var tube := _find_leader(lv, "is_oil_tube_leader")
	var errors := ""

	# Nodos trigger de tubería no devuelven visible_parts().
	for o: ZoneObject in lv.zone_objects:
		if o.object_name in ["oiltube", "tubeleft", "tubeleft 2", "tubeleft 3", "tubeleft 4", "tubedown"]:
			if not o.visible_parts().is_empty():
				errors += "nodo invisible %s devolvio visible_parts; " % o.object_name

	# tubeout en L1 fuera de tubería y en L4 mientras alguien viaja.
	var spec: Dictionary = TUBES[ACT_1][0]
	_place_player(lv, p, Vector2i(1550, 120), 0, 0, false)
	lv.tick()
	var out_obj: ZoneObject = null
	for o: ZoneObject in lv.zone_objects:
		if o.object_name == "tubeout" and o.near_view:
			out_obj = o
			break
	if out_obj == null or int(out_obj.visible_parts()[0]["layer"]) != C.OIL_TUBE_OUT_BACK_LAYER:
		errors += "tubeout fuera de tuberia debe estar en L1; "

	# Lejos de la cámara, tubeout no devuelve piezas.
	_place_player(lv, p, Vector2i(9000, 800), 0, 0, false)
	lv.tick()
	if out_obj != null and not out_obj.visible_parts().is_empty():
		errors += "tubeout lejos devolvio visible_parts; "

	# Dentro de la tubería, tubeout pasa a L4.
	_place_player(lv, p, spec["entry"], 0, 0, false)
	var saw_front := false
	for _i in 300:
		lv.tick()
		if tube.call("is_riding", p) and out_obj != null and out_obj.near_view:
			var parts := out_obj.visible_parts()
			if not parts.is_empty() and int(parts[0]["layer"]) == C.OIL_TUBE_OUT_FRONT_LAYER:
				saw_front = true
				break
	if not saw_front:
		errors += "tubeout no subio a L4 durante el viaje; "

	_close(scene)
	return true if errors == "" else errors


func test_aceite_sonido_una_vez_por_pulsacion() -> Variant:
	var scene := _open(ACT_1)
	if scene == null:
		return "no carga Acto 1"
	var lv: Level = scene.level
	var p: Player = scene.player
	var input := p.input_source as _FixedInput
	var pool := _find_leader(lv, "is_oil_pool_leader")
	var sounds: Array = []
	lv.sound_requested.connect(func(s: String) -> void:
		if s == C.SAND_OIL_JUMP_SOUND:
			sounds.append(s))
	var errors := ""
	pool.reset_spawn()
	_place_player(lv, p, Vector2i(410, 910), 0, C.OIL_POOL_MAX_FALL_SPEED, false)
	for t in 30:
		input.state = InputState.new()
		input.state.jump_held = true
		input.state.jump_pressed = (t == 0)
		p.y_sub = 910 << C.SUBPIXEL_SHIFT
		p.ysp = C.OIL_POOL_MAX_FALL_SPEED
		p.last_input = input.state.duplicate_state()
		pool.step(lv)
	if sounds.size() != 1:
		errors += "salto mantenido en aceite: sonidos=%d esperado 1; " % sounds.size()
	input.state = InputState.new()
	p.last_input = input.state.duplicate_state()
	pool.step(lv)
	input.state.jump_held = true
	input.state.jump_pressed = true
	p.ysp = C.OIL_POOL_MAX_FALL_SPEED
	p.last_input = input.state.duplicate_state()
	pool.step(lv)
	if sounds.size() != 2:
		errors += "re-pulsacion en aceite: sonidos=%d esperado 2; " % sounds.size()
	_close(scene)
	return true if errors == "" else errors
