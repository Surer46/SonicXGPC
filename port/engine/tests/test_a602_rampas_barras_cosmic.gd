extends RefCounted
## A602: Cosmic Engine — rampas, barras, ruedas, cambiadores del mapa y las
## funciones sueltas del jugador, con la librería y sin ella iguales tick por
## tick. Con la librería puesta, en los seis actos nada sigue por el GDScript.

const A589 := preload("res://engine/tests/test_a589_jugador_cosmic.gd")
const A593 := preload("res://engine/tests/test_a593_movimiento_cosmic.gd")
const A600 := preload("res://engine/tests/test_a600_jugador_cosmic_completo.gd")
const A601 := preload("res://engine/tests/test_a601_tails_knuckles_cosmic.gd")
const C = preload("res://engine/physics_constants.gd")
## Los casos de mapa inventado se comparan además con las trazas guardadas.
const Reference := preload("res://engine/tests/referencia_cosmic.gd")

const FAST := 0x900
const ENTRY_SPEED := 0x600
const RAMP_TICKS := 90
const HANG_TICKS := 40
const FUNCTION_TICKS := 20
const FUNCTIONS := [
	"hurt", "hurt_sin_anillos", "hurt_escudo", "touch_chk_hurt", "touch_chk_hurt2", "kill", "respawn",
	"reset_abilities", "freeze", "breathe", "grab_hang", "grab_bar", "mount", "fall", "start_trick",
	"reset_on_floor", "jump", "land", "start_rolling", "start_rolling_on_surface", "enter_roll_tunnel",
	"exit_roll_tunnel", "traction", "wall_room", "cancel_shield_move",
]
const SONIC_ABILITIES := ["suelo", "aire", "spindash", "peelout", "pared", "fuego", "rayo", "burbuja"]


func test_a_rampas() -> Variant:
	if not _loaded():
		return "CosmicPlayer no está cargado"
	var seen := {}
	var expected := {}
	var acts := A589.new()
	for act: String in acts.ACT_SCENES:
		for cid: int in acts.CHARACTERS:
			var ticks := CosmicTick.script_ticks
			var native_trace := _run_ramps(acts.ACT_SCENES[act], cid, true, seen, expected)
			if CosmicTick.script_ticks != ticks:
				return "%s personaje=%d: %d ticks por el GDScript" % [act, cid, CosmicTick.script_ticks - ticks]
			if native_trace.is_empty():
				continue
			var script_trace := _run_ramps(acts.ACT_SCENES[act], cid, false, {}, {})
			CosmicLink.enabled = true
			var err: String = A600.new()._first_difference(native_trace, script_trace)
			if err != "":
				return "%s personaje=%d %s" % [act, cid, err]
	if expected.is_empty():
		return "ningún acto tiene rampas"
	for what: String in expected:
		if not seen.has(what):
			return "nunca ocurrió: %s (vistos: %s)" % [what, str(seen.keys())]
	return true


## Dos cintas inventadas que admiten los dos sentidos: se pasa de una a otra
## hacia delante y hacia atrás.
func test_a_cadena_en_los_dos_sentidos() -> Variant:
	if not _loaded():
		return "CosmicPlayer no está cargado"
	var reference := Reference.new("a602_cadena")
	for cid: int in A589.CHARACTERS:
		for forward: bool in [true, false]:
			var chained := {}
			var ticks := CosmicTick.script_ticks
			var native_trace := _run_chain(cid, forward, true, chained)
			if CosmicTick.script_ticks != ticks:
				return "personaje=%d: ticks por el GDScript" % cid
			var script_trace := _run_chain(cid, forward, false, {})
			CosmicLink.enabled = true
			var err: String = A600.new()._first_difference(native_trace, script_trace)
			if err == "":
				err = reference.check("%d %s" % [cid, str(forward)], native_trace, script_trace)
			if err != "":
				return "personaje=%d delante=%s %s" % [cid, str(forward), err]
			if not chained.has("paso"):
				return "nunca ocurrió: cadena delante=%s personaje=%d" % [str(forward), cid]
	var rest := reference.finish()
	return true if rest == "" else rest


func _run_chain(cid: int, forward: bool, use_cosmic: bool, chained: Dictionary) -> Array:
	CosmicLink.enabled = use_cosmic
	var mask := Image.create_empty(64, 200, false, Image.FORMAT_RGBA8)
	mask.fill_rect(Rect2i(0, 0, 8, 200), Color.WHITE)
	var low := CorkscrewRamp.create(1, "a", "speed_ramp", mask, Vector2i(600, 600))
	var high := CorkscrewRamp.create(2, "b", "speed_ramp", mask, Vector2i(600, 400))
	CorkscrewRamp.link([low, high])
	var lv: Level = A601.new()._level()
	lv.ramps = [low, high]
	var input := A600.CutInput.new(A600.SEED + 4)
	input.mode = "quieto"
	var p: Player = lv.add_player(input, 400, 1400, cid)
	var events: Array = A600.new()._listen(p)
	var from := low if forward else high
	var to := high if forward else low
	p.ramp = from
	p.ramp_pos = from.length() - 0x200 if forward else 0x200
	p.gsp = FAST if forward else -FAST
	PlayerRamps.ramp_place(p)
	var trace: Array = []
	for t in 30:
		lv.tick()
		if p.ramp == to:
			chained["paso"] = true
		trace.append(["cadena %d" % t] + _snapshot(lv, p, events))
	lv.free()
	return trace


func test_b_barras_y_ruedas() -> Variant:
	if not _loaded():
		return "CosmicPlayer no está cargado"
	var seen := {}
	var expected := {}
	var acts := A589.new()
	for act: String in acts.ACT_SCENES:
		for cid: int in acts.CHARACTERS:
			var ticks := CosmicTick.script_ticks
			var native_trace := _run_hangs(acts.ACT_SCENES[act], cid, true, seen, expected)
			if CosmicTick.script_ticks != ticks:
				return "%s personaje=%d: %d ticks por el GDScript" % [act, cid, CosmicTick.script_ticks - ticks]
			if native_trace.is_empty():
				continue
			var script_trace := _run_hangs(acts.ACT_SCENES[act], cid, false, {}, {})
			CosmicLink.enabled = true
			var err: String = A600.new()._first_difference(native_trace, script_trace)
			if err != "":
				return "%s personaje=%d %s" % [act, cid, err]
	for what: String in ["barra", "rueda"]:
		var found := false
		for key: String in expected:
			found = found or key.begins_with(what)
		if not found:
			return "ningún acto tiene %s" % what
	for what: String in expected:
		if not seen.has(what):
			return "nunca ocurrió: %s (vistos: %s)" % [what, str(seen.keys())]
	return true


func test_c_cambiadores_del_mapa() -> Variant:
	if not _loaded():
		return "CosmicPlayer no está cargado"
	var layers := {}
	var before := CosmicTick.script_ticks
	var native_trace := _run_switchers(true, layers)
	if CosmicTick.script_ticks != before:
		return "ticks por el GDScript: %d" % (CosmicTick.script_ticks - before)
	var script_trace := _run_switchers(false, {})
	CosmicLink.enabled = true
	var reference := Reference.new("a602_cambiadores")
	var err: String = A600.new()._first_difference(native_trace, script_trace)
	if err == "":
		err = reference.check("cambiadores", native_trace, script_trace)
	if err == "":
		err = reference.finish()
	if err != "":
		return err
	if layers.size() != 2:
		return "capas vistas: %s" % str(layers.keys())
	return true


func test_d_funciones_sueltas() -> Variant:
	if not _loaded():
		return "CosmicPlayer no está cargado"
	var abilities: Array = []
	for name: String in SONIC_ABILITIES:
		abilities.append([name, C.CHARACTER_SONIC])
	for name: String in A601.ABILITIES:
		abilities.append([name, A601.ABILITIES[name][0]])
	var reference := Reference.new("a602_funciones")
	for ability: Array in abilities:
		for function: String in FUNCTIONS:
			var seen := {}
			var calls := CosmicOrders.script_calls
			var native_trace := _run_function(ability[0], ability[1], function, true, seen)
			if CosmicOrders.script_calls != calls:
				return "%s/%s siguió por el GDScript" % [ability[0], function]
			var script_trace := _run_function(ability[0], ability[1], function, false, {})
			CosmicLink.enabled = true
			var err: String = A600.new()._first_difference(native_trace, script_trace)
			if err == "":
				# El personaje va en la clave: Sonic y Knuckles repiten nombres de habilidad.
				err = reference.check("%d %s/%s" % [ability[1], ability[0], function], native_trace, script_trace)
			if err != "":
				return "%s/%s %s" % [ability[0], function, err]
			if not seen.has("llamada"):
				return "nunca ocurrió: %s durante %s" % [function, ability[0]]
	var rest := reference.finish()
	return true if rest == "" else rest


func test_e_seis_actos_sin_gdscript() -> Variant:
	if not _loaded():
		return "CosmicPlayer no está cargado"
	var helper := A593.new()
	var acts := A589.new()
	var runner := A600.new()
	var seen := {}
	for act: String in acts.ACT_SCENES:
		var path: String = acts.ACT_SCENES[act]
		var spots: Array[Vector2i] = acts._find_ground_spots(path, A600.SPOTS)
		for cid: int in acts.CHARACTERS:
			var ticks := CosmicTick.script_ticks
			var calls := CosmicOrders.script_calls
			var trace: Array = runner._run_case(helper, path, cid, A600.SEED + cid, spots, true, seen)
			if trace.size() < 100:
				return "%s personaje=%d: recorrido vacío" % [act, cid]
			if CosmicTick.script_ticks != ticks or CosmicOrders.script_calls != calls:
				return "%s personaje=%d: %d ticks y %d llamadas por el GDScript" % [act, cid,
						CosmicTick.script_ticks - ticks, CosmicOrders.script_calls - calls]
	for what: String in ["rampa", "barra", "tabla", "herido", "reaparicion"]:
		if not seen.has(what):
			return "nunca ocurrió: %s" % what
	return true


func _loaded() -> bool:
	CosmicLink.enabled = true
	return CosmicLink.is_available() and ClassDB.class_exists(CosmicTick.PLAYER_CLASS)


## La escena de un acto lista para mover al jugador; null si no carga.
func _open(path: String, cid: int, input: InputSource) -> Node2D:
	var scene: Node2D = (load(path) as PackedScene).instantiate()
	if not scene.setup(Vector2i(384, 240), false, input):
		_close(scene)
		return null
	scene.level.rng_seed = A600.SEED
	scene.player.character = CharacterFactory.create(cid)
	return scene


func _close(scene: Node2D) -> void:
	scene.free()
	AudioCatalog.set_zone("")


func _place(p: Player, x: int, y: int) -> void:
	p.lives = 9
	p.game_over = false
	PlayerHealth.respawn(p, x, y)


func _snapshot(lv: Level, p: Player, events: Array) -> Array:
	var out: Array = A600.new()._snapshot(lv, p, events)
	out.append(lv.ramps.find(p.ramp) if p.ramp != null else -1)
	out.append(p.hang_arm)
	out.append(lv.lost_rings.size())
	return out


func _run_ramps(path: String, cid: int, use_cosmic: bool, seen: Dictionary, expected: Dictionary) -> Array:
	CosmicLink.enabled = use_cosmic
	var input := A600.CutInput.new(A600.SEED + 1)
	var scene := _open(path, cid, input)
	if scene == null:
		return [["setup falló"]]
	var lv: Level = scene.level
	var p: Player = scene.player
	var events: Array = A600.new()._listen(p)
	var trace: Array = []
	for i in lv.ramps.size():
		var r: CorkscrewRamp = lv.ramps[i]
		var who := " %d" % cid
		var cases: Array = []
		if r.behavior != "speed_ramp_long":
			cases.append(["entrada", "entrada_" + r.behavior + who])
		if r.behavior == "corkscrew_collision":
			cases.append(["salto", "salto_en_rampa" + who])
		if r.next != null and r.accepts(FAST) and r.next.accepts(FAST):
			cases.append(["adelante", "cadena_adelante" + who])
		# Hacia atrás: en los actos, la anterior de las cintas solo admite ir hacia
		# delante, así que se sale por el principio; el paso se prueba aparte.
		if r.prev != null and r.accepts(-FAST):
			cases.append(["atras", ("cadena_atras" if r.prev.accepts(-FAST) else "extremo_atras") + who])
		cases.append(["lento", "rampa" + who])
		for case: Array in cases:
			var kind: String = case[0]
			expected[case[1]] = true
			_place(p, r.xs[0], r.ys[0] - 64)
			events.clear()
			input.side = 1
			input.mode = "quieto"
			_start_ramp(p, r, kind)
			var jumped := false
			for t in RAMP_TICKS:
				if kind == "salto" and t == 3:
					input.mode = "agarre"
				var before := p.ramp
				lv.tick()
				trace.append(["%d %s %d" % [i, kind, t]] + _snapshot(lv, p, events))
				if before == null and p.ramp == r and kind == "entrada":
					seen[case[1]] = true
				if before == r and p.ramp != null and p.ramp == r.next and kind == "adelante":
					seen[case[1]] = true
				if before == r and p.ramp != r and kind == "atras":
					seen[case[1]] = true
				if before == r and p.jumping and p.ramp == null and kind == "salto":
					jumped = true
					seen[case[1]] = true
				if before != null and kind == "lento":
					seen[case[1]] = true
				if jumped and t > 30:
					break
	_close(scene)
	return trace


## Deja al jugador a punto de entrar en r, o ya sobre ella.
func _start_ramp(p: Player, r: CorkscrewRamp, kind: String) -> void:
	p.grounded = true
	if kind == "entrada":
		var radius := p.height_radius + 1
		if r.behavior == "corkscrew_collision":
			p.set_pixel_position(r.xs[1], r.ys[1] - radius)
			p.gsp = ENTRY_SPEED
		elif r.behavior == "speed_ramp":
			p.set_pixel_position(r.xs[1] - radius, r.ys[0] - 1)
			p.ground_angle = C.RAMP_RIGHT_WALL_ANGLE
			p.gsp = ENTRY_SPEED
		else:
			var along := r.xs.size() - 2
			p.set_pixel_position(r.xs[along] + radius, r.ys[0] + along)
			p.ground_angle = C.RAMP_LEFT_WALL_ANGLE
			p.gsp = -ENTRY_SPEED
		return
	p.ramp = r
	p.ramp_pos = r.horizontal_length() / 2 if r.is_horizontal_corkscrew() else r.length() / 2
	p.gsp = FAST
	if kind == "adelante":
		p.ramp_pos = (r.horizontal_length() if r.is_horizontal_corkscrew() else r.length()) - 0x200
	elif kind == "atras":
		p.ramp_pos = 0x200
		p.gsp = -FAST
	elif kind == "lento":
		p.gsp = 0x80
	PlayerRamps.ramp_place(p)


func _run_hangs(path: String, cid: int, use_cosmic: bool, seen: Dictionary, expected: Dictionary) -> Array:
	CosmicLink.enabled = use_cosmic
	var input := A600.CutInput.new(A600.SEED + 2)
	var scene := _open(path, cid, input)
	if scene == null:
		return [["setup falló"]]
	var lv: Level = scene.level
	var p: Player = scene.player
	var events: Array = A600.new()._listen(p)
	var trace: Array = []
	var spots: Array = []
	for o: Variant in lv.zone_objects:
		if o is HangBar:
			var bar := o as HangBar
			spots.append(["barra", bar.x + C.HANG_BAR_SIZE.x / 2, bar.y - C.ROTATE_SENSOR_OFFSET_Y])
			break
	if not lv.wheels.is_empty():
		spots.append(["rueda", 0, 0])
	for spot: Array in spots:
		var what: String = "%s %d" % [spot[0], cid]
		expected[what] = true
		expected[what + " salto"] = true
		var at := Vector2i(spot[1], spot[2])
		if spot[0] == "rueda":
			var wheel: RotateWheel = lv.wheels[0]
			at = wheel.bar_position(0) - Vector2i(0, C.ROTATE_SENSOR_OFFSET_Y)
		_place(p, at.x, at.y)
		events.clear()
		p.grounded = false
		p.ysp = 0x100
		input.side = 1
		input.mode = "quieto"
		var hung := 0
		for t in HANG_TICKS:
			if hung == 8:
				input.mode = "agarre"
			var was := p.is_hanging()
			lv.tick()
			trace.append(["%s %d" % [what, t]] + _snapshot(lv, p, events))
			if p.is_hanging():
				seen[what] = true
				hung += 1
			elif was and p.jumping:
				seen[what + " salto"] = true
				input.mode = "quieto"
				hung = 0
	_close(scene)
	return trace


func _run_switchers(use_cosmic: bool, layers: Dictionary) -> Array:
	CosmicLink.enabled = use_cosmic
	var map := LevelCollisionMap.create(128, 16)
	var tile := map.add_tile(TileCollision.make_full())
	map.fill_rect(0, 10, 128, 2, tile)
	map.add_switcher(LevelCollisionMap.SwitcherKind.TO_B, Rect2i(200, 96, 16, 96))
	map.add_switcher(LevelCollisionMap.SwitcherKind.TOGGLE, Rect2i(300, 96, 48, 96))
	map.add_switcher(LevelCollisionMap.SwitcherKind.TOGGLE, Rect2i(400, 96, 16, 96))
	map.add_switcher(LevelCollisionMap.SwitcherKind.TO_A, Rect2i(500, 96, 16, 96))
	var lv := Level.new()
	lv.load_map(map)
	var input := A600.CutInput.new(A600.SEED + 3)
	input.mode = "correr"
	var p: Player = lv.add_player(input, 100, 140)
	p.use_map_switchers = true
	var events: Array = A600.new()._listen(p)
	var trace: Array = []
	for t in 240:
		lv.tick()
		layers[p.collision_layer_index] = true
		trace.append(["cambiador %d" % t] + _snapshot(lv, p, events) + [Array(p._switcher_inside)])
	lv.free()
	return trace


func _run_function(ability: String, cid: int, function: String, use_cosmic: bool, seen: Dictionary) -> Array:
	CosmicLink.enabled = use_cosmic
	var helper := A601.new()
	var lv: Level = helper._level()
	# Los de Sonic se ponen a mano; los de Tails y Knuckles, jugando como en A601.
	var forced := cid != C.CHARACTER_SONIC
	var pad := A601.Pad.new()
	var spec: Array = A601.ABILITIES[ability] if forced else [cid, 400, A601.FLOOR_Y - 20]
	var p: Player = lv.add_player(pad, spec[1], spec[2], cid)
	var events: Array = A600.new()._listen(p)
	var trace: Array = []
	if forced:
		p.grounded = false
		p.jumping = true
		p.rolling = true
		p.set_roll_radii()
		if ability.begins_with("nado"):
			p.water_level = WaterLevel.create(int(spec[2]) - 300)
			lv.water_level = p.water_level
			p.underwater = true
		var active := 0
		for i in A601.LIMIT:
			if active >= A601.HOLD_TICKS:
				break
			helper._drive(p, pad, ability, i)
			lv.tick()
			if helper._doing(p, ability):
				active += 1
		if active < A601.HOLD_TICKS:
			lv.free()
			return [["habilidad no alcanzada"]]
	else:
		for i in 4:
			lv.tick()
		_force_sonic(p, ability)
	seen["llamada"] = true
	events.clear()
	var result: Variant = _call(lv, p, function)
	trace.append(["llamada", result] + _snapshot(lv, p, events))
	for i in FUNCTION_TICKS:
		lv.tick()
		trace.append(["%d" % i] + _snapshot(lv, p, events))
	lv.free()
	return trace


func _force_sonic(p: Player, ability: String) -> void:
	var sonic := p.character as SonicMoves
	match ability:
		"aire":
			PlayerAir.jump(p)
		"spindash":
			p.spindash = true
			p.ducking = true
			p.spindash_counter = 0x200
			PlayerRoll.start_rolling(p)
		"peelout":
			sonic.peelout.active = true
			sonic.peelout.counter = 20
		"pared":
			PlayerAir.jump(p)
			sonic.wall_jump.stuck = true
			sonic.wall_jump.side = 1
		"fuego", "rayo", "burbuja":
			PlayerAir.jump(p)
			p.shield = {"fuego": PlayerHealth.SHIELD_FIRE, "rayo": PlayerHealth.SHIELD_LIGHTNING,
					"burbuja": PlayerHealth.SHIELD_AQUA}[ability]
			sonic.shield_moves.move = {"fuego": PlayerShieldMoves.Move.FIRE, "rayo": PlayerShieldMoves.Move.LIGHTNING,
					"burbuja": PlayerShieldMoves.Move.BUBBLE}[ability]
			sonic.shield_moves.used = true


func _call(lv: Level, p: Player, function: String) -> Variant:
	match function:
		"hurt":
			p.rings = 40
			PlayerHealth.hurt(p, p.pixel_x() + 8, lv)
		"hurt_sin_anillos":
			p.rings = 0
			PlayerHealth.hurt(p, p.pixel_x() - 8, lv)
		"hurt_escudo":
			p.shield = PlayerHealth.SHIELD_NORMAL
			PlayerHealth.hurt(p, p.pixel_x() + 8, lv)
		"touch_chk_hurt":
			p.rings = 3
			return PlayerHealth.touch_chk_hurt(p, p.pixel_x() + 8, lv)
		"touch_chk_hurt2":
			p.rings = 3
			return PlayerHealth.touch_chk_hurt2(p, p.pixel_x() + 8, lv)
		"kill":
			PlayerHealth.kill(p)
		"respawn":
			p.rings = 9
			PlayerHealth.respawn(p, 500, 1300)
		"reset_abilities":
			p.reset_abilities()
		"freeze":
			PlayerFreeze.freeze(p)
		"breathe":
			p.underwater = true
			PlayerWater.breathe(p)
		"grab_hang":
			p.grab_hang(RotateWheel.create(1, Vector2i(p.pixel_x(), p.pixel_y() - 60)), 1)
		"grab_bar":
			var bar := HangBar.new()
			bar.x = p.pixel_x()
			bar.y = p.pixel_y() - 8
			PlayerHang.grab_bar(p, bar)
		"mount":
			p.board.mount(p)
		"fall":
			p.board.mount(p)
			PlayerBoard.set_speed(p, 0x400)
			return p.board.fall(p, SampleNames.HURT)
		"start_trick":
			p.board.mount(p)
			PlayerBoard.set_speed(p, 0x700)
			p.board.start_trick(p)
			return [p.board.trick_ticks, p.board.pose]
		"reset_on_floor":
			p.reset_on_floor()
		"jump":
			return PlayerAir.jump(p)
		"land":
			PlayerAir.land(p, 2, 0x10)
		"start_rolling":
			PlayerRoll.start_rolling(p)
		"start_rolling_on_surface":
			p.ground_angle = 0xC0
			PlayerRoll.start_rolling_on_surface(p)
		"enter_roll_tunnel":
			p.enter_roll_tunnel()
		"exit_roll_tunnel":
			p.enter_roll_tunnel()
			p.exit_roll_tunnel()
		"traction":
			p.gsp = 0x345
			p.ground_angle = 0x23
			PlayerGround.traction(p)
		"wall_room":
			p.x_sub = (A601.WALL_X - 14) << C.SUBPIXEL_SHIFT
			return [p.wall_room(1), p.wall_room(-1)]
		"cancel_shield_move":
			p.cancel_shield_move()
	return null
