extends RefCounted
## A625: Desert Dash — arenas movedizas ('Quicksand') y tuberías verticales
## ('tubeupbegin', 'tubeupbegin 2', 'tubedownbegin', 'tubedownbegin 2',
## 'uppipecover', 'downpipecover').
##
## Nota sobre el original: los eventos A1 #1506-#1508 y A2 #1330-#1332 de
## 'Quicksand' NO incluyen daño ni temporizador de muerte (solo 'Oil Ocean'
## mata tras 30 ticks). Esta prueba verifica el comportamiento fiel al .mfa:
## frenado de caída (-0,3 px/tick si vy > 3), salto de salida (vy = -4 px/tick
## con sonido 'jump', una vez por pulsación), guarda de vuelo de Tails (A1 #1506),
## y no muerte por espera.

const C := preload("res://engine/physics_constants.gd")
const ACT_1 := "res://levels/desert_dash/act_1/desert_dash_1.tscn"
const ACT_2 := "res://levels/desert_dash/act_2/desert_dash_2.tscn"
const VIEW := Vector2i(427, 240)
const CHARACTERS: Array[int] = [C.CHARACTER_SONIC, C.CHARACTER_TAILS, C.CHARACTER_KNUCKLES]
const CHAR_NAMES := {
	C.CHARACTER_SONIC: "sonic",
	C.CHARACTER_TAILS: "tails",
	C.CHARACTER_KNUCKLES: "knuckles",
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


static func _quicksand_objs(level: Level) -> Array:
	var out: Array = []
	for o: ZoneObject in level.zone_objects:
		if o.has_method("is_quicksand_leader"):
			out.append(o)
	return out


static func _pipe_entries(level: Level) -> Array:
	var out: Array = []
	for o: ZoneObject in level.zone_objects:
		if o.has_method("is_vertical_tube_leader") and o.get("pipe") != null:
			var nm: String = o.object_name
			if nm == "tubeupbegin" or nm == "tubedownbegin":
				out.append(o)
	return out


static func _pipe_covers(level: Level) -> Array:
	var out: Array = []
	for o: ZoneObject in level.zone_objects:
		if o.has_method("is_vertical_tube_leader"):
			var nm: String = o.object_name
			if nm == "uppipecover" or nm == "downpipecover":
				out.append(o)
	return out


static func test_quicksand_counts_and_layers() -> bool:
	var s1 := _open(ACT_1)
	var s2 := _open(ACT_2)
	if s1 == null or s2 == null:
		if s1 != null:
			_close(s1)
		if s2 != null:
			_close(s2)
		return false
	var q1 := _quicksand_objs(s1.level)
	var q2 := _quicksand_objs(s2.level)
	var ok := q1.size() == 42 and q2.size() == 6
	var err := "A1=%d A2=%d" % [q1.size(), q2.size()]
	if ok:
		for q: ZoneObject in q1 + q2:
			q.near_view = true
			var parts: Array = q.visible_parts()
			if parts.size() != 1 or int(parts[0]["layer"]) != C.QUICKSAND_DRAW_LAYER or not bool(parts[0].get("front", false)):
				ok = false
				err = "capa/front incorrecta en (%d,%d)" % [q.x, q.y]
				break
	_close(s1)
	_close(s2)
	if not ok:
		push_error("test_quicksand_counts_and_layers: " + err)
	return ok


static func test_quicksand_brake_jump_and_no_death() -> bool:
	var scene := _open(ACT_1)
	if scene == null:
		return false
	var lv: Level = scene.level
	var p: Player = lv.players[0]
	var sand := _find_leader(lv, "is_quicksand_leader")
	var ok := sand != null
	var err := ""
	if ok:
		# A1 (2030, 401): foso alto de 640 px (4 segmentos apilados de 160 px).
		# 1. Freno de caída cuando vy > 3 px/tick: -0,3 px/tick (77 subpíxeles).
		var brake_pos := Vector2i(2063, 460)
		_place_player(lv, p, brake_pos, 0, 5 * 256, false)
		var ysp_before := p.ysp
		sand.step(lv)
		var expected_ysp := ysp_before - C.QUICKSAND_BRAKE_STEP
		if p.ysp != expected_ysp:
			ok = false
			err = "freno esperado=%d obtenido=%d" % [expected_ysp, p.ysp]
	if ok:
		# 2. No frena si vy <= 3 px/tick.
		_place_player(lv, p, Vector2i(2063, 460), 0, 3 * 256, false)
		sand.step(lv)
		if p.ysp != 3 * 256:
			ok = false
			err = "freno indebido en vy=3: obtenido=%d" % p.ysp
	if ok:
		# 3. Salto dentro de la arena: vy = -4 px/tick y sonido 'jump' (los 3 personajes).
		for cid: int in CHARACTERS:
			p.character = CharacterFactory.create(cid)
			var sounds: Array = []
			var cb := func(nm: String) -> void: sounds.append(nm)
			lv.sound_requested.connect(cb)
			_place_player(lv, p, Vector2i(2063, 480), 0, 2 * 256, false)
			var inp := p.input_source as _FixedInput
			inp.state = InputState.new()
			inp.state.jump_pressed = true
			inp.state.jump_held = true
			p.last_input = inp.state.duplicate_state()
			sand.step(lv)
			lv.sound_requested.disconnect(cb)
			if p.ysp != -C.QUICKSAND_JUMP_SPEED or not p.rolling or not sounds.has(C.SAND_OIL_JUMP_SOUND) or sounds.has(SampleNames.JUMP):
				ok = false
				err = "%s salto arena: ysp=%d rolling=%s sounds=%s" % [
					CHAR_NAMES[cid], p.ysp, str(p.rolling), str(sounds)]
				break
	if ok:
		# 4. Guarda M != 20 (A1 #1506): si Tails ya está volando, no reinicia salto.
		p.character = CharacterFactory.create(C.CHARACTER_TAILS)
		_place_player(lv, p, Vector2i(2063, 480), 0, 0, false)
		var inp_t := p.input_source as _FixedInput
		inp_t.state = InputState.new()
		inp_t.state.jump_pressed = true
		p.character.air_action(p, inp_t.state)
		p.ysp = -256
		p.last_input = inp_t.state.duplicate_state()
		var pose_before := p.character.pose()
		sand.step(lv)
		if pose_before == CharacterMoves.Pose.FLY and p.ysp != -256:
			ok = false
			err = "arena corto vuelo de Tails: ysp=%d" % p.ysp
	if ok:
		# 5. El original NO mata al jugador por permanecer en Quicksand.
		# (Se coloca en la columna (29, 1099) / con invencibilidad para aislar
		#  de la Robo-wasp cercana al foso (2030, 401).)
		p.character = CharacterFactory.create(C.CHARACTER_SONIC)
		_place_player(lv, p, Vector2i(2063, 460), 0, 0, false)
		p.invincible = true
		p.invincibility_time = 200
		(p.input_source as _FixedInput).state = InputState.new()
		for _t in 120:
			lv.tick()
		if p.dead:
			ok = false
			err = "Quicksand mato al jugador sin evento de daño en el original"
	_close(scene)
	if not ok:
		push_error("test_quicksand_brake_jump_and_no_death: " + err)
	return ok


static func test_vertical_tubes_pairing_and_covers() -> bool:
	var expected := {ACT_1: 11, ACT_2: 8}
	var ok := true
	var err := ""
	for path: String in [ACT_1, ACT_2]:
		var scene := _open(path)
		if scene == null:
			return false
		var lv: Level = scene.level
		var leader := _find_leader(lv, "is_vertical_tube_leader")
		var count := int(leader.call("pipe_count")) if leader != null else 0
		if count != int(expected[path]):
			ok = false
			err = "%s pipe_count=%d esperado=%d" % [path, count, int(expected[path])]
		var entries := _pipe_entries(lv)
		var covers := _pipe_covers(lv)
		var active_covers := 0
		for cv: ZoneObject in covers:
			if cv.extra_handles().is_empty():
				continue
			if cv.get("pipe") == null:
				ok = false
				err = "%s tapa sin tuberia en (%d,%d)" % [path, cv.x, cv.y]
				break
			active_covers += 1
		if ok and entries.size() != count:
			ok = false
			err = "%s entries=%d != count=%d" % [path, entries.size(), count]
		# A1: 20 tapas unicas; A2: 16 tapas unicas (4 duplicadas en L1/L3).
		var expected_unique := 20 if path == ACT_1 else 16
		if ok and active_covers != expected_unique:
			ok = false
			err = "%s tapas unicas=%d esperado=%d" % [path, active_covers, expected_unique]
		_close(scene)
		if not ok:
			break
	if not ok:
		push_error("test_vertical_tubes_pairing_and_covers: " + err)
	return ok


static func test_vertical_tubes_all_acts_all_characters() -> bool:
	var ok := true
	var err := ""
	for path: String in [ACT_1, ACT_2]:
		var scene := _open(path)
		if scene == null:
			return false
		var lv: Level = scene.level
		var leader := _find_leader(lv, "is_vertical_tube_leader")
		var entries := _pipe_entries(lv)
		for cid: int in CHARACTERS:
			var p: Player = lv.players[0]
			p.character = CharacterFactory.create(cid)
			for en: ZoneObject in entries:
				var pipe_obj: RefCounted = en.get("pipe")
				var upward: bool = bool(pipe_obj.get("upward"))
				var start_y: int = en.y - p.character.height_radius
				var sounds: Array = []
				var cb := func(nm: String) -> void: sounds.append(nm)
				lv.sound_requested.connect(cb)
				leader.reset_spawn()
				_place_player(lv, p, Vector2i(en.x, start_y), 0, 0, true)
				(p.input_source as _FixedInput).state = InputState.new()
				leader.step(lv)
				var entered := bool(leader.call("is_riding", p))
				var exited := false
				var saw_cover := bool(en.call("is_cover_shown"))
				var other_cover_shown := false
				var expected_ysp := -C.VERTICAL_TUBE_SPEED_UP if upward else C.VERTICAL_TUBE_SPEED_DOWN
				var ride_ysp_ok := entered and p.ysp == expected_ysp
				if entered:
					for other: ZoneObject in entries:
						if other != en and bool(other.call("is_cover_shown")):
							other_cover_shown = true
				for _t in 180:
					lv.tick()
					if bool(leader.call("is_riding", p)):
						entered = true
						if p.ysp == expected_ysp:
							ride_ysp_ok = true
						if bool(en.call("is_cover_shown")):
							saw_cover = true
						for other: ZoneObject in entries:
							if other != en and bool(other.call("is_cover_shown")):
								other_cover_shown = true
					elif entered:
						exited = true
						break
				lv.sound_requested.disconnect(cb)
				if not entered or not exited or not saw_cover or other_cover_shown or not ride_ysp_ok or not sounds.has(SampleNames.SPIN):
					ok = false
					err = "%s %s %s (%d,%d): entered=%s exited=%s cover=%s other=%s ysp_ok=%s spin=%s y_end=%d" % [
						path.get_file(), CHAR_NAMES[cid], en.object_name, en.x, en.y,
						str(entered), str(exited), str(saw_cover), str(other_cover_shown),
						str(ride_ysp_ok), str(sounds.has(SampleNames.SPIN)), p.pixel_y()]
					break
			if not ok:
				break
		_close(scene)
		if not ok:
			break
	if not ok:
		push_error("test_vertical_tubes_all_acts_all_characters: " + err)
	return ok


static func test_vertical_tube_speed_gate() -> bool:
	var scene := _open(ACT_1)
	if scene == null:
		return false
	var lv: Level = scene.level
	var leader := _find_leader(lv, "is_vertical_tube_leader")
	var p: Player = lv.players[0]
	var en: ZoneObject = _pipe_entries(lv)[0]
	var start_y: int = en.y - p.character.height_radius
	_place_player(lv, p, Vector2i(en.x, start_y), C.VERTICAL_TUBE_MAX_ENTRY_SPEED, 0, true)
	(p.input_source as _FixedInput).state = InputState.new()
	leader.step(lv)
	var ok := not bool(leader.call("is_riding", p))
	var err := "entro con |vx| >= 2 px/tick"
	_close(scene)
	if not ok:
		push_error("test_vertical_tube_speed_gate: " + err)
	return ok


static func test_quicksand_held_jump_one_sound() -> bool:
	var scene := _open(ACT_1)
	if scene == null:
		return false
	var lv: Level = scene.level
	var p: Player = lv.players[0]
	var sand := _find_leader(lv, "is_quicksand_leader")
	var jump_sounds: Array = []
	var cb := func(nm: String) -> void:
		if nm == C.SAND_OIL_JUMP_SOUND:
			jump_sounds.append(nm)
	lv.sound_requested.connect(cb)
	sand.reset_spawn()
	var start_y := 650
	_place_player(lv, p, Vector2i(2063, start_y), 0, 0, false)
	p.invincible = true
	p.invincibility_time = 200
	var inp := p.input_source as _FixedInput
	var ok := true
	var err := ""
	for t in 40:
		inp.state = InputState.new()
		inp.state.jump_held = true
		inp.state.jump_pressed = (t == 0)
		lv.tick()
		if p.ysp != -C.QUICKSAND_JUMP_SPEED:
			ok = false
			err = "tick %d: ysp=%d esperado=%d" % [t, p.ysp, -C.QUICKSAND_JUMP_SPEED]
			break
	if ok and jump_sounds.size() != 1:
		ok = false
		err = "40 ticks salto mantenido: sonidos=%d esperado 1" % jump_sounds.size()
	if ok and p.pixel_y() >= start_y - 100:
		ok = false
		err = "no subio en arena: y_inicial=%d y_final=%d" % [start_y, p.pixel_y()]
	if ok:
		# Soltar y volver a pulsar: suena otra vez.
		inp.state = InputState.new()
		lv.tick()
		inp.state = InputState.new()
		inp.state.jump_held = true
		inp.state.jump_pressed = true
		lv.tick()
		if jump_sounds.size() != 2:
			ok = false
			err = "al soltar y volver a pulsar: sonidos=%d esperado 2" % jump_sounds.size()
	lv.sound_requested.disconnect(cb)
	_close(scene)
	if not ok:
		push_error("test_quicksand_held_jump_one_sound: " + err)
	return ok


static func _make_held_input(mode: int) -> InputState:
	var st := InputState.new()
	if mode == 0:
		st.left = true
	elif mode == 1:
		st.right = true
	else:
		st.jump_held = true
	return st


static func test_vertical_tubes_zero_drift_held_inputs() -> bool:
	var mode_names := ["left", "right", "jump"]
	var total_pipes := 0
	var ok := true
	var err := ""
	for path: String in [ACT_1, ACT_2]:
		var scene := _open(path)
		if scene == null:
			return false
		var lv: Level = scene.level
		var leader := _find_leader(lv, "is_vertical_tube_leader")
		var entries := _pipe_entries(lv)
		total_pipes += entries.size()
		var p: Player = lv.players[0]
		for cid: int in CHARACTERS:
			p.character = CharacterFactory.create(cid)
			for en: ZoneObject in entries:
				for mode in 3:
					leader.reset_spawn()
					var start_y: int = en.y - p.character.height_radius
					_place_player(lv, p, Vector2i(en.x, start_y), 0, 0, true)
					var inp := p.input_source as _FixedInput
					inp.state = InputState.new()
					leader.step(lv)
					var entered := bool(leader.call("is_riding", p))
					var exited := false
					var max_drift := absi(p.pixel_x() - en.x)
					inp.state = _make_held_input(mode)
					for _t in 180:
						lv.tick()
						var drift := absi(p.pixel_x() - en.x)
						if bool(leader.call("is_riding", p)):
							max_drift = maxi(max_drift, drift)
						elif entered:
							max_drift = maxi(max_drift, drift)
							exited = true
							break
					if not entered or not exited or max_drift != 0:
						ok = false
						err = "%s %s %s (%d,%d) %s: entered=%s exited=%s max_drift=%d" % [
							path.get_file(), CHAR_NAMES[cid], en.object_name, en.x, en.y,
							mode_names[mode], str(entered), str(exited), max_drift]
						break
				if not ok:
					break
			if not ok:
				break
		_close(scene)
		if not ok:
			break
	if ok and total_pipes != 19:
		ok = false
		err = "total_pipes=%d esperado 19" % total_pipes
	if not ok:
		push_error("test_vertical_tubes_zero_drift_held_inputs: " + err)
	return ok
