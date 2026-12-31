extends RefCounted
## A593: Cosmic Engine — suelo, rodar y aire del jugador conectados a C++.
## Recorre los seis actos con los tres personajes, con la librería y sin ella,
## por tramos que fuerzan cada caso (agua, zapatillas, pluma, Super, spindash,
## habilidades, rampas, caer del nivel). Todo tiene que ser igual tick por tick
## y cada caso tiene que haber ocurrido.

const A589 := preload("res://engine/tests/test_a589_jugador_cosmic.gd")
const SEGMENT_TICKS := 240
const SPOTS := 6
const SEED := 593000
## Lo que tiene que pasar alguna vez.
const EXPECTED := [
	"agua", "zapatillas", "pluma", "super", "spindash", "spindash_suelta", "rodando",
	"salto", "aterrizaje", "frenazo", "rampa", "caida_del_nivel", "herido",
	"escudo", "peelout", "salto_de_pared", "vuelo", "planeo", "trepa",
]


class ScriptInput extends A589.RandomInput:
	var mode := "azar"
	var t := 0
	var side := 1
	var held := false

	func poll() -> InputState:
		var base := super.poll()
		var now := t
		t += 1
		var l := side < 0
		var r := side > 0
		var u := false
		var d := false
		var jump := false
		var swap := false
		var super_button := false
		match mode:
			"azar":
				return base
			"spindash":
				l = false
				r = now % 80 > 50
				d = now % 80 >= 8 and now % 80 < 40
				jump = d and now % 8 < 2
			"rodar":
				d = now % 100 > 40
				l = now % 100 <= 40 and side < 0
				r = now % 100 <= 40 and side > 0
				jump = now % 100 == 90
			"peelout":
				l = false
				r = false
				u = now % 80 < 55
				jump = now % 80 >= 10 and now % 80 < 14
			"habilidad":
				jump = now % 60 < 8 or (now % 60 >= 14 and now % 60 < 40)
				swap = now % 60 == 46
			"pared":
				jump = now >= 2 and not (now % 120 >= 110)
				u = now % 120 > 70
				d = now % 120 > 100
			"super":
				jump = now % 60 < 30
				super_button = now % 60 == 20 or now % 60 == 28
		var pressed := jump and not held
		held = jump
		return InputState.make(l, r, u, d, pressed, jump, swap, super_button)


func test_a_recorridos_iguales() -> Variant:
	CosmicLink.enabled = true
	if not CosmicLink.is_available():
		return "CosmicTerrain no está cargado: no se puede probar Cosmic Engine"
	var native := LevelCollisionMap.create(4, 4).native_terrain()
	for method in ["suelo_paso", "suelo_sigue", "rodar_paso", "aire_paso", "aire_sigue", "choca_en_aire"]:
		if native == null or not native.has_method(method):
			return "falta método nativo %s" % method
	var helper := A589.new()
	var seen := {}
	var case_number := 0
	for act_key: String in helper.ACT_SCENES:
		var scene_path: String = helper.ACT_SCENES[act_key]
		var spots: Array[Vector2i] = helper._find_ground_spots(scene_path, SPOTS)
		if spots.is_empty():
			return "%s: sin puntos con suelo" % act_key
		for cid: int in helper.CHARACTERS:
			case_number += 1
			var seed_value := SEED + case_number
			var native_trace := _run_case(scene_path, cid, seed_value, spots, true, seen)
			var script_trace := _run_case(scene_path, cid, seed_value, spots, false, {})
			CosmicLink.enabled = true
			var err := _first_difference(native_trace, script_trace)
			if err != "":
				return "%s personaje=%d semilla=%d %s" % [act_key, cid, seed_value, err]
	for what: String in EXPECTED:
		if not seen.has(what):
			return "nunca ocurrió: %s (vistos: %s)" % [what, str(seen)]
	return true


func test_b_replay_ff1() -> Variant:
	CosmicLink.enabled = true
	if not CosmicLink.is_available():
		return "CosmicTerrain no está cargado"
	var native_trace := _run_replay(true)
	var script_trace := _run_replay(false)
	CosmicLink.enabled = true
	var err := _first_difference(native_trace, script_trace)
	return true if err == "" else "replay: " + err


func _first_difference(a: Array, b: Array) -> String:
	if a.size() < 2 or a.size() != b.size():
		return "longitudes %d / %d: %s / %s" % [a.size(), b.size(), str(a.slice(0, 1)), str(b.slice(0, 1))]
	for i in a.size():
		if a[i] != b[i]:
			return "tick %d:\n cosmic=%s\n gd=%s" % [i, str(a[i]), str(b[i])]
	return ""


func _run_replay(use_cosmic: bool) -> Array:
	CosmicLink.enabled = use_cosmic
	var path := ProjectSettings.globalize_path("res://").path_join("../tests/replays/ff1-ejemplo.sxr")
	var s: Node = A589.SESSION.instantiate()
	if not s.start(PackedStringArray(["--replay", path]), true):
		var why: String = s.error_message
		s.free()
		AudioCatalog.set_zone("")
		return [why]
	var lv: Level = s.level
	var p: Player = s.player
	var sounds := _listen(p)
	var trace: Array = [_snapshot(lv, p, sounds)]
	for i in A589.MAX_REPLAY_TICKS:
		lv.tick()
		trace.append(_snapshot(lv, p, sounds))
		if s.get("finished") == true:
			break
	s.free()
	AudioCatalog.set_zone("")
	return trace


func _listen(p: Player) -> Array:
	var sounds: Array = []
	p.sound_requested.connect(func(sample: String) -> void: sounds.append("+" + sample))
	p.sound_stopped.connect(func(sample: String) -> void: sounds.append("-" + sample))
	return sounds


func _run_case(scene_path: String, cid: int, seed_value: int, spots: Array[Vector2i],
		use_cosmic: bool, seen: Dictionary) -> Array:
	CosmicLink.enabled = use_cosmic
	var packed: PackedScene = load(scene_path)
	var scene: Node2D = packed.instantiate()
	var input := ScriptInput.new(seed_value)
	if not scene.setup(Vector2i(384, 240), false, input):
		scene.free()
		AudioCatalog.set_zone("")
		return ["setup falló"]
	var lv: Level = scene.level
	var p: Player = scene.player
	lv.rng_seed = seed_value
	p.character = CharacterFactory.create(cid)
	var sounds := _listen(p)
	var trace: Array = []
	var segments := ["azar", "spindash", "rodar", "agua", "zapatillas", "pluma", "super",
			"escudo", "peelout", "pared", "rampa", "caida"]
	for n in segments.size():
		var segment: String = segments[n]
		if not _start_segment(lv, p, input, segment, spots[n % spots.size()]):
			continue
		var was_grounded := p.grounded
		var was_spindash := false
		for i in SEGMENT_TICKS:
			if segment == "escudo" and i % 80 == 0:
				p.shield = [PlayerHealth.SHIELD_FIRE, PlayerHealth.SHIELD_LIGHTNING,
						PlayerHealth.SHIELD_AQUA][(i / 80) % 3]
			lv.tick()
			trace.append(_snapshot(lv, p, sounds))
			_note(p, was_grounded, was_spindash, sounds, seen)
			was_grounded = p.grounded
			was_spindash = p.spindash
		p.water_level = null
		lv.water_level = null
		p.underwater = false
		p.speed_shoes = false
		p.feather = false
		p.super_form.revert()
	scene.free()
	AudioCatalog.set_zone("")
	return trace


## Coloca al jugador y prepara el caso. false: este acto no lo tiene.
func _start_segment(lv: Level, p: Player, input: ScriptInput, segment: String, spot: Vector2i) -> bool:
	var at := spot
	var ramp: CorkscrewRamp = null
	if segment == "pared":
		at = _wall_spot(lv.collision_map, input)
		if at.x < 0:
			return false
	elif segment == "rampa":
		for r: CorkscrewRamp in lv.ramps:
			if r.behavior == "corkscrew_collision" and r.xs.size() > 8:
				ramp = r
				break
		if ramp == null:
			return false
	p.lives = 9
	if p.dead or p.gone:
		PlayerHealth.respawn(p, at.x, at.y)
	p.reset_abilities()
	p.hurt = false
	p.shield = PlayerHealth.SHIELD_NONE
	p.rolling = false
	p.set_stand_radii()
	p.set_pixel_position(at.x, at.y)
	p.xsp = 0
	p.ysp = 0
	p.gsp = 0
	p.ground_angle = 0
	p.move_lock = 0
	p.grounded = false
	p.jumping = false
	p.pushing = false
	p.on_object = false
	p.standing_on = null
	input.mode = "azar"
	input.t = 0
	input.held = false
	input.side = 1 if segment != "pared" else input.side
	match segment:
		"spindash", "peelout", "super", "rodar":
			input.mode = segment
		"agua":
			input.mode = "habilidad"
			p.water_level = WaterLevel.create(at.y - 200)
			lv.water_level = p.water_level
		"zapatillas":
			PlayerHealth.give_speed_shoes(p)
		"pluma":
			input.mode = "habilidad"
			PlayerHealth.give_feather(p)
		"escudo":
			input.mode = "habilidad"
		"pared":
			input.mode = "pared"
			p.jumping = true
			p.rolling = true
			p.set_roll_radii()
		"rampa":
			p.set_pixel_position(ramp.xs[4], ramp.ys[4] - p.height_radius - 1)
			p.grounded = true
			p.gsp = 0x800
			p.xsp = 0x800
		"caida":
			var bottom := p.level_bottom if p.level_bottom >= 0 else lv.collision_map.height_px
			p.set_pixel_position(at.x, bottom + 100)
			p.grounded = segment == "caida" and at.x % 2 == 0
	# Level.super_allowed sale de las esmeraldas en cada tick.
	lv.save_state.emeralds = PhysicsConstants.EMERALD_COUNT if segment == "super" else 0
	if segment == "super":
		p.rings = 200
	if lv.camera != null:
		lv.camera.reset_to_target()
	return true


## Un punto en el aire junto a una pared alta; deja en input.side el lado.
func _wall_spot(map: LevelCollisionMap, input: ScriptInput) -> Vector2i:
	for x in range(400, map.width_px - 400, 48):
		for y in range(200, map.height_px - 200, 64):
			for side: int in [1, -1]:
				var free := true
				var solid := true
				for dy in range(-32, 97, 16):
					free = free and not map.is_solid_at(x, y + dy) and not map.is_solid_at(x + side * 16, y + dy)
					solid = solid and map.is_solid_at(x + side * 40, y + dy)
				if free and solid:
					input.side = side
					return Vector2i(x, y)
	return Vector2i(-1, -1)


func _note(p: Player, was_grounded: bool, was_spindash: bool, sounds: Array, seen: Dictionary) -> void:
	var pose := p.character.pose()
	var checks := {
		"agua": p.underwater,
		"zapatillas": p.speed_shoes,
		"pluma": p.feather and not p.grounded,
		"super": p.super_form.active,
		"spindash": p.spindash,
		"spindash_suelta": was_spindash and not p.spindash and p.rolling,
		"rodando": p.rolling and p.grounded,
		"salto": p.jumping and not p.grounded,
		"aterrizaje": p.grounded and not was_grounded,
		"frenazo": p.skidding,
		"rampa": p.ramp != null,
		"caida_del_nivel": p.fell_out,
		"herido": p.hurt,
		"escudo": p.shield_move != 0,
		"peelout": pose == CharacterMoves.Pose.PEELOUT_CHARGE,
		"salto_de_pared": pose == CharacterMoves.Pose.WALL_GRAB,
		"vuelo": pose == CharacterMoves.Pose.FLY,
		"planeo": pose == CharacterMoves.Pose.GLIDE,
		"trepa": pose == CharacterMoves.Pose.CLIMB_HOLD or pose == CharacterMoves.Pose.CLIMB_UP,
	}
	for what: String in checks:
		if checks[what]:
			seen[what] = true


## Estado físico, ranuras, cámara, anillos y los sonidos del tick, en orden.
func _snapshot(lv: Level, p: Player, sounds: Array) -> Array:
	var out := [
		p.x_sub, p.y_sub, p.xsp, p.ysp, p.gsp, p.ground_angle,
		p.grounded, p.pushing, p.rolling, p.on_object, p.collision_layer_index,
		p.width_radius, p.height_radius,
		p._angle_slots[0], p._angle_slots[1],
		p._sensors.crossed_angles[0], p._sensors.crossed_angles[1],
		p.move_lock, p.spindash, p.spindash_counter, p.balance,
		p.jumping, p.rolljumping, p.facing_left, p.skidding, p.ducking,
		p.horiz_scroll_delay, p.in_roll_tunnel, p.chain_bonus, p.spring_launched,
		p.fell_out, p.dead, p.hurt, p.underwater, p.rings, p.shield, p.lives,
		p.ramp_pos if p.ramp != null else -1,
		p.camera_bias_offset, p.look_delay_counter,
		lv.camera.cam_x if lv.camera != null else 0,
		lv.camera.cam_y if lv.camera != null else 0,
		p.super_form.active, p.character.pose(), p.shield_move,
		",".join(sounds),
	]
	sounds.clear()
	return out
