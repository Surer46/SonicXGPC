extends RefCounted
## A600 y A601: Cosmic Engine — el tick entero del jugador en un solo cruce. Los
## seis actos con los tres personajes, con la librería y sin ella: estado físico,
## habilidades, pose, cámara, anillos, vidas, señales en su orden y objeto que se
## pisa, todo igual tick por tick.

const A589 := preload("res://engine/tests/test_a589_jugador_cosmic.gd")
const A593 := preload("res://engine/tests/test_a593_movimiento_cosmic.gd")
const Reference := preload("res://engine/tests/referencia_cosmic.gd")
## Se carga al usarlo: A601 ya precarga este archivo.
const INVENTED_MAP := "res://engine/tests/test_a601_tails_knuckles_cosmic.gd"
const SEGMENT_TICKS := 300
const SPOTS := 6
const SEED := 600000
const CUT_LIMIT := 400
const CUT_TAIL := 60
## Habilidad: [tramo de A593 que la provoca, escudo].
const ABILITIES := {
	"peelout": ["peelout", PlayerHealth.SHIELD_NONE],
	"spindash": ["spindash", PlayerHealth.SHIELD_NONE],
	"pared": ["pared", PlayerHealth.SHIELD_NONE],
	"fuego": ["escudo", PlayerHealth.SHIELD_FIRE],
	"rayo": ["escudo", PlayerHealth.SHIELD_LIGHTNING],
	"burbuja_rebote": ["escudo", PlayerHealth.SHIELD_AQUA],
}
const CUTS := ["golpe", "muerte", "hielo", "tabla", "barra", "burbuja", "agua", "fuera"]
const SEGMENTS := [
	"azar", "spindash", "rodar", "agua", "zapatillas", "pluma", "super", "escudo", "peelout",
	"pared", "rampa", "caida", "dano", "dano_habilidad", "dano_pared", "muerte", "ahogo", "tabla",
	"resorte", "boost", "barra", "cambio",
]
const EXPECTED := [
	"agua", "zapatillas", "pluma", "super", "super_fin", "spindash", "rampa", "herido",
	"hielo", "muerte", "reaparicion", "ahogo", "respira", "tabla", "tabla_caida", "barra",
	"resorte", "boost", "cambio", "peelout", "salto_de_pared", "escudo_fuego", "escudo_rayo",
	"escudo_burbuja", "vuelo", "planeo", "trepa", "nativo_0", "nativo_1", "nativo_2",
]


## Como la de A593, con un modo más: empuja hacia la pared y pulsa salto cada 4
## ticks hasta pegarse.
class CutInput extends A593.ScriptInput:
	func poll() -> InputState:
		if mode == "correr":
			return InputState.make(false, true)
		if mode != "agarre":
			return super.poll()
		t += 1
		return InputState.make(side < 0, side > 0, false, false, t % 4 == 0, t % 4 < 2)


func test_a_recorridos_iguales() -> Variant:
	CosmicLink.enabled = true
	if not CosmicLink.is_available() or not ClassDB.class_exists(CosmicTick.PLAYER_CLASS):
		return "CosmicPlayer no está cargado"
	var helper := A593.new()
	var acts := A589.new()
	var seen := {}
	var case_number := 0
	for act_key: String in acts.ACT_SCENES:
		var scene_path: String = acts.ACT_SCENES[act_key]
		var spots: Array[Vector2i] = acts._find_ground_spots(scene_path, SPOTS)
		if spots.is_empty():
			return "%s: sin puntos con suelo" % act_key
		for cid: int in acts.CHARACTERS:
			case_number += 1
			var native_trace := _run_case(helper, scene_path, cid, SEED + case_number, spots, true, seen)
			var script_trace := _run_case(helper, scene_path, cid, SEED + case_number, spots, false, {})
			CosmicLink.enabled = true
			var err: String = _first_difference(native_trace, script_trace)
			if err != "":
				return "%s personaje=%d %s" % [act_key, cid, err]
	for what: String in EXPECTED:
		if not seen.has(what):
			return "nunca ocurrió: %s (vistos: %s)" % [what, str(seen.keys())]
	return true


func test_b_dos_jugadores() -> Variant:
	CosmicLink.enabled = true
	if not CosmicLink.is_available():
		return "CosmicTerrain no está cargado"
	var acts := A589.new()
	var scene_path: String = acts.ACT_SCENES["pp1"]
	var spots: Array[Vector2i] = acts._find_ground_spots(scene_path, 2)
	var pairs := 0
	for first: int in acts.CHARACTERS:
		for other: int in acts.CHARACTERS:
			if other < first:
				continue
			pairs += 1
			var native_trace := _run_pair(scene_path, first, other, spots[0], true)
			var script_trace := _run_pair(scene_path, first, other, spots[0], false)
			CosmicLink.enabled = true
			var err: String = _first_difference(native_trace, script_trace)
			if err != "":
				return "personaje %d con %d: %s" % [first, other, err]
	return true if pairs == 6 else "parejas: %d" % pairs


## Cada corte (golpe, muerte, hielo, tabla, barra, burbuja, agua, caída del
## nivel) en mitad de cada habilidad de Sonic: los ganchos del personaje corren
## en el mismo punto que en GDScript. Los de Tails y Knuckles, en test_a601.
func test_c_cortes_en_habilidades() -> Variant:
	CosmicLink.enabled = true
	if not CosmicLink.is_available():
		return "CosmicTerrain no está cargado"
	var native_seen := {}
	var native_trace := _run_cuts(true, native_seen)
	var script_trace := _run_cuts(false, {})
	CosmicLink.enabled = true
	var err: String = _first_difference(native_trace, script_trace)
	if err != "":
		return err
	for ability: String in ABILITIES:
		for cut: String in CUTS:
			if not native_seen.has(ability + "/" + cut):
				return "nunca ocurrió: %s durante %s" % [cut, ability]
	return true


## Los mismos cortes sobre el mapa inventado de A601, que no cambia al corregir
## un acto: además de con y sin librería, contra las trazas guardadas.
func test_d_cortes_en_mapa_inventado() -> Variant:
	CosmicLink.enabled = true
	if not CosmicLink.is_available():
		return "CosmicTerrain no está cargado"
	var native_seen := {}
	var native_trace := _run_cuts(true, native_seen, true)
	var script_trace := _run_cuts(false, {}, true)
	CosmicLink.enabled = true
	var reference := Reference.new("a600_cortes")
	var err: String = _first_difference(native_trace, script_trace)
	if err == "":
		err = reference.check("cortes", native_trace, script_trace)
	if err == "":
		err = reference.finish()
	if err != "":
		return err
	for ability: String in ABILITIES:
		for cut: String in CUTS:
			if not native_seen.has(ability + "/" + cut):
				return "nunca ocurrió: %s durante %s" % [cut, ability]
	return true


## En Final Fall 1, o con invented en el mapa de A601.
func _run_cuts(use_cosmic: bool, seen: Dictionary, invented := false) -> Array:
	CosmicLink.enabled = use_cosmic
	var helper := A593.new()
	var input := CutInput.new(SEED + 200)
	var scene: Node2D = null
	var lv: Level
	var p: Player
	var spot: Vector2i
	if invented:
		var a601: GDScript = load(INVENTED_MAP)
		lv = a601.new()._level()
		spot = Vector2i(400, a601.FLOOR_Y - 20)
		p = lv.add_player(input, spot.x, spot.y)
	else:
		var acts := A589.new()
		var scene_path: String = acts.ACT_SCENES["ff1"]
		spot = acts._find_ground_spots(scene_path, 1)[0]
		scene = (load(scene_path) as PackedScene).instantiate()
		if not scene.setup(Vector2i(384, 240), false, input):
			scene.free()
			AudioCatalog.set_zone("")
			return ["setup falló"]
		lv = scene.level
		p = scene.player
	lv.rng_seed = SEED
	var events := _listen(p)
	var bar := HangBar.new()
	var trace: Array = []
	for ability: String in ABILITIES:
		for cut: String in CUTS:
			var bottom := p.level_bottom
			p.lives = 9
			p.game_over = false
			PlayerHealth.respawn(p, spot.x, spot.y)
			p.invulnerable_time = 0
			p.breathing_ticks = 0
			p.underwater = false
			p.water_level = null
			lv.water_level = null
			input.side = 1
			helper._start_segment(lv, p, input, ABILITIES[ability][0], spot)
			p.shield = ABILITIES[ability][1]
			if ability == "spindash":
				input.t = 10   # agacharse antes de la primera pulsación
			elif ability == "pared":
				input.mode = "agarre"
			events.clear()
			var active_ticks := 0
			var after := 0
			for i in CUT_LIMIT:
				if active_ticks == 2 and after == 0:
					bar.x = p.pixel_x()
					bar.y = p.pixel_y() - 8
					_cut(lv, p, bar, cut)
					seen[ability + "/" + cut] = true
					after = 1
				lv.tick()
				trace.append(["%s %s %d" % [ability, cut, i]] + _snapshot(lv, p, events))
				if after > 0:
					after += 1
					if after > CUT_TAIL:
						break
				elif _doing(p, ability):
					active_ticks += 1
			p.level_bottom = bottom
			p.super_form.revert()
	if scene != null:
		scene.free()
		AudioCatalog.set_zone("")
	else:
		lv.free()
	return trace


func _doing(p: Player, ability: String) -> bool:
	match ability:
		"peelout":
			return p.character.pose() == CharacterMoves.Pose.PEELOUT_CHARGE
		"pared":
			return p.character.pose() == CharacterMoves.Pose.WALL_GRAB
		"spindash":
			return p.spindash
		"fuego":
			return p.shield_move == PlayerShieldMoves.Move.FIRE
		"rayo":
			return p.shield_move == PlayerShieldMoves.Move.LIGHTNING
		_:
			return p.shield_move == PlayerShieldMoves.Move.BUBBLE


func _cut(lv: Level, p: Player, bar: HangBar, cut: String) -> void:
	match cut:
		"golpe":
			p.rings = 5
			PlayerHealth.hurt(p, p.pixel_x() + 8, lv)
		"muerte":
			PlayerHealth.kill(p)
		"hielo":
			PlayerFreeze.freeze(p)
		"tabla":
			p.board.mount(p)
			p.board.fall(p, SampleNames.HURT)
		"barra":
			PlayerHang.grab_bar(p, bar)
		"burbuja":
			p.underwater = true
			PlayerWater.breathe(p)
		"agua":
			# Entra al agua dentro del tick.
			p.water_level = WaterLevel.create(p.pixel_y() - 64)
			lv.water_level = p.water_level
		"fuera":
			# Cae del nivel dentro del tick.
			p.level_bottom = p.pixel_y() - 400


## La primera diferencia, campo a campo.
func _first_difference(a: Array, b: Array) -> String:
	if a.size() < 2 or a.size() != b.size():
		return "longitudes %d / %d: %s / %s" % [a.size(), b.size(), str(a.slice(0, 1)), str(b.slice(0, 1))]
	for i in a.size():
		if a[i] == b[i]:
			continue
		for k in mini((a[i] as Array).size(), (b[i] as Array).size()):
			if a[i][k] != b[i][k]:
				return "tick %d (%s) campo %d:\n cosmic=%s\n gd=%s" % [i, str(a[i][0]), k, str(a[i][k]), str(b[i][k])]
		return "tick %d: distinto número de campos" % i
	return ""


func _run_pair(scene_path: String, first_id: int, other: int, spot: Vector2i, use_cosmic: bool) -> Array:
	CosmicLink.enabled = use_cosmic
	var scene: Node2D = (load(scene_path) as PackedScene).instantiate()
	var first := A593.ScriptInput.new(SEED + 90)
	if not scene.setup(Vector2i(384, 240), false, first):
		scene.free()
		AudioCatalog.set_zone("")
		return ["setup falló"]
	var lv: Level = scene.level
	lv.rng_seed = SEED
	var second := A593.ScriptInput.new(SEED + 91)
	var a: Player = scene.player
	a.character = CharacterFactory.create(first_id)
	a.set_pixel_position(spot.x, spot.y)
	var b: Player = lv.add_player(second, spot.x + 24, spot.y, other)
	var log_a := _listen(a)
	var log_b := _listen(b)
	var trace: Array = []
	for i in 900:
		if i % 300 == 100:
			a.shield = PlayerHealth.SHIELD_LIGHTNING
			b.shield = PlayerHealth.SHIELD_FIRE
		lv.tick()
		trace.append(["a%d" % i] + _snapshot(lv, a, log_a) + _snapshot(lv, b, log_b))
	scene.free()
	AudioCatalog.set_zone("")
	return trace


func _run_case(helper: RefCounted, scene_path: String, cid: int, seed_value: int, spots: Array[Vector2i],
		use_cosmic: bool, seen: Dictionary) -> Array:
	CosmicLink.enabled = use_cosmic
	var scene: Node2D = (load(scene_path) as PackedScene).instantiate()
	var input := A593.ScriptInput.new(seed_value)
	if not scene.setup(Vector2i(384, 240), false, input):
		scene.free()
		AudioCatalog.set_zone("")
		return ["setup falló"]
	var lv: Level = scene.level
	var p: Player = scene.player
	lv.rng_seed = seed_value
	p.character = CharacterFactory.create(cid)
	var events := _listen(p)
	var trace: Array = []
	for n in SEGMENTS.size():
		var segment: String = SEGMENTS[n]
		var spot := spots[n % spots.size()]
		if p.character.id != cid:
			p.character = CharacterFactory.create(cid)
		p.lives = 9
		p.game_over = false
		PlayerHealth.respawn(p, spot.x, spot.y)
		if not _start(helper, lv, p, input, segment, spot):
			continue
		var was_dead := false
		for i in SEGMENT_TICKS:
			_provoke(lv, p, segment, i)
			lv.tick()
			trace.append(["%s %d" % [segment, i]] + _snapshot(lv, p, events))
			_note(p, was_dead, seen)
			was_dead = p.dead
		p.water_level = null
		lv.water_level = null
		p.underwater = false
		p.super_form.revert()
		events.clear()
	scene.free()
	AudioCatalog.set_zone("")
	return trace


func _start(helper: RefCounted, lv: Level, p: Player, input: A593.ScriptInput, segment: String, spot: Vector2i) -> bool:
	var base: String = {"ahogo": "agua", "muerte": "super", "dano_habilidad": "peelout",
			"dano_pared": "pared", "cambio": "escudo"}.get(segment, segment)
	var at := spot
	if segment == "resorte":
		at = Vector2i(-1, -1)
		for s: Spring in lv.springs:
			at = Vector2i(s.x, s.y - 48)
			break
	elif segment == "barra":
		at = Vector2i(-1, -1)
		for o: Variant in lv.zone_objects:
			if o is HangBar:
				at = Vector2i((o as HangBar).x, (o as HangBar).y - 8)
				break
	if at.x < 0 or not helper._start_segment(lv, p, input, base, at):
		return false
	if segment == "tabla":
		p.grounded = true
		p.board.mount(p)
	return true


## Lo que en el juego hacen los objetos, entre un tick y otro.
func _provoke(lv: Level, p: Player, segment: String, i: int) -> void:
	match segment:
		"escudo":
			if i % 80 == 0:
				p.shield = [PlayerHealth.SHIELD_FIRE, PlayerHealth.SHIELD_LIGHTNING,
						PlayerHealth.SHIELD_AQUA][(i / 80) % 3]
		"agua":
			if i == 100 or i == 200:
				PlayerWater.breathe(p)
		"dano", "dano_habilidad", "dano_pared":
			if i % 37 == 12:
				p.invulnerable_time = 0
				p.rings = 0 if i % 3 == 0 else 5
				PlayerHealth.hurt(p, p.pixel_x() + (8 if i % 2 == 0 else -8), lv)
			if i % 90 == 50:
				p.shield = PlayerHealth.SHIELD_NORMAL
			if segment == "dano" and i == 200:
				p.invulnerable_time = 0
				PlayerFreeze.freeze(p)
			if segment == "dano" and i == 270:
				PlayerFreeze.thaw(p)
		"muerte":
			if i == 70:
				PlayerHealth.kill(p)
		"ahogo":
			if i == 5:
				p.air_left = 1
		"tabla":
			if i == 40:
				p.board.start_trick(p)
			if i % 20 == 0 and p.board.riding:
				p.gsp = 0x500
			if i == 120:
				p.board.fall(p, SampleNames.HURT)
		"boost":
			if i < 200 and p.grounded:
				p.gsp = 0x600
			elif i < 200:
				p.xsp = 0x600
		"cambio":
			if i % 45 == 44:
				p.character = CharacterFactory.create((p.character.id + 1) % 3)


## Señales en orden. Los efectos y la salpicadura, con la posición que lee quien
## las oye.
func _listen(p: Player) -> Array:
	var events: Array = []
	p.sound_requested.connect(func(n: String) -> void: events.append(["+", n]))
	p.sound_stopped.connect(func(n: String) -> void: events.append(["-", n]))
	p.effect_requested.connect(func(n: String, at: Vector2i, left: bool) -> void:
		events.append(["fx", n, at, left, p.x_sub, p.y_sub]))
	p.water_splash.connect(func(entering: bool) -> void: events.append(["splash", entering, p.x_sub, p.y_sub]))
	p.air_warning.connect(func() -> void: events.append(["aviso_aire"]))
	p.air_countdown.connect(func(n: int) -> void: events.append(["cuenta", n]))
	p.drowned.connect(func() -> void: events.append(["ahogado"]))
	p.super_form.transform_started.connect(func() -> void: events.append(["super_inicio"]))
	p.super_form.transform_finished.connect(func() -> void: events.append(["super_listo"]))
	p.super_form.reverted.connect(func() -> void: events.append(["super_fin"]))
	return events


func _snapshot(lv: Level, p: Player, events: Array) -> Array:
	var who := p.character
	var on := p.standing_on as LevelObject
	var out := [
		p.x_sub, p.y_sub, p.xsp, p.ysp, p.gsp, p.ground_angle, p.grounded, p.pushing, p.rolling,
		p.on_object, p.collision_layer_index, p.width_radius, p.height_radius,
		p._angle_slots[0], p._angle_slots[1], p._sensors.crossed_angles[0], p._sensors.crossed_angles[1],
		p.move_lock, p.spindash, p.spindash_counter, p.balance, p.jumping, p.rolljumping,
		p.facing_left, p.skidding, p.ducking, p.horiz_scroll_delay, p.in_roll_tunnel, p.chain_bonus,
		p.spring_launched, p.fell_out, p.dead, p.hurt, p.gone, p.game_over, p.lives,
		p.restart_countdown, p.rings, p.shield, p.invulnerable_time, p.invincible,
		p.invincibility_time, p.speed_shoes, p.speedshoes_time, p.feather, p.feather_time,
		p.super_form.active, p.super_form.transform_ticks, p.super_form.ring_ticks, p.underwater,
		p.drowning, p.air_left, p._air_timer, p._air_number_timer, p._drown_timer, p.frozen,
		p.ice_knocked, p.camera_bias_offset, p.look_delay_counter, p.bar_spin, p.float_spin,
		p.sliding, p.breathing_ticks, p.blink_time, p.frame_count, p.position,
		p.pos_record_index, p.pos_record, p.board.riding, p.board.pose, p.board.trick_ticks,
		p.is_hanging(), p.ramp_pos if p.ramp != null else -1,
		who.id, who.pose(), who.shield_move(), who.pose_frame(), who.pose_offset(), who.pose_ticks(),
		who.wall_side(), who.wall_gap(), who.glide_angle(), who.rising(), p.is_boosting(),
		_ability_state(who),
		[on.x, on.y] if on != null else [],
		lv.camera.cam_x if lv.camera != null else 0,
		lv.camera.cam_y if lv.camera != null else 0,
		events.duplicate(true),
	]
	events.clear()
	return out


## Todo el estado propio de la ficha, también el privado. _player solo importa
## con la habilidad en curso.
func _ability_state(who: CharacterMoves) -> Array:
	var tails := who as TailsMoves
	if tails != null:
		var flight := tails.flight
		return [flight.active, flight.ticks_left, flight.flap_ticks, flight.launched, flight._sound,
				flight.active and flight._player == null]
	var knuckles := who as KnucklesMoves
	if knuckles != null:
		var glide := knuckles.glide
		var climb := knuckles.climb
		return [glide.state, glide.turn, glide.recover, climb.state, climb.side, climb.frame,
				climb.moving, climb.ledge_step, climb._latch_x, climb._anim_timer, climb._ledge_ticks,
				climb._ledge_fix, glide.state != KnucklesGlide.State.NONE and glide._player == null,
				climb.state != KnucklesClimb.State.NONE and climb._player == null]
	var sonic := who as SonicMoves
	return [sonic.peelout.active, sonic.peelout.counter, sonic.chaos_dash.counter,
			sonic.chaos_dash.fired, sonic.wall_jump.stuck, sonic.wall_jump.counter,
			sonic.wall_jump.side, sonic.wall_jump.gap, sonic.shield_moves.move,
			sonic.shield_moves.used, sonic.shield_moves.bounce_pending]


func _note(p: Player, was_dead: bool, seen: Dictionary) -> void:
	var pose := p.character.pose()
	var move := p.character.shield_move()
	var checks := {
		"agua": p.underwater,
		"zapatillas": p.speed_shoes,
		"pluma": p.feather and not p.grounded,
		"super": p.super_form.active,
		"super_fin": p.super_form.active and p.super_form.transform_ticks == 0,
		"spindash": p.spindash,
		"rampa": p.ramp != null,
		"herido": p.hurt,
		"hielo": p.frozen,
		"muerte": p.dead,
		"reaparicion": was_dead and not p.dead,
		"ahogo": p.drowning,
		"respira": p.breathing_ticks > 0,
		"tabla": p.board.riding,
		"tabla_caida": p.board.fell,
		"barra": p.is_hanging(),
		"resorte": p.spring_launched,
		"boost": p.is_boosting() and not p.super_form.active,
		"cambio": p.character.id != PhysicsConstants.CHARACTER_SONIC,
		"peelout": pose == CharacterMoves.Pose.PEELOUT_CHARGE,
		"salto_de_pared": pose == CharacterMoves.Pose.WALL_GRAB,
		"escudo_fuego": move == PlayerShieldMoves.Move.FIRE,
		"escudo_rayo": move == PlayerShieldMoves.Move.LIGHTNING,
		"escudo_burbuja": move == PlayerShieldMoves.Move.BUBBLE,
		"vuelo": pose == CharacterMoves.Pose.FLY,
		"planeo": pose == CharacterMoves.Pose.GLIDE,
		"trepa": pose == CharacterMoves.Pose.CLIMB_HOLD or pose == CharacterMoves.Pose.CLIMB_UP,
		"nativo_%d" % p.character.id: p.character.native_tick != null,
	}
	for what: String in checks:
		if checks[what]:
			seen[what] = true
