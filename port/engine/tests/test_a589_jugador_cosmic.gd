extends RefCounted
## A589: Cosmic Engine — el jugador sobre el terreno conectado a C++.
## Comprueba:
## a) Para cada una de las 8 operaciones conectadas, 2000 estados reales con
##    semilla fija y pegados al terreno dan el mismo estado completo y valor
##    devuelto con la librería encendida y apagada.
## b) El replay completo tests/replays/ff1-ejemplo.sxr y recorridos de 3000
##    ticks en los 6 actos (Sonic, Tails y Knuckles, con semilla fija y entrada
##    al azar desde distintos puntos con suelo a lo ancho del acto) dan
##    x_sub, y_sub, xsp, ysp, gsp, ground_angle, grounded, rolling, capa y
##    ranuras de ángulo idénticos tick por tick.
## c) Falla si la librería no está cargada.

const SESSION := preload("res://engine/replay/replay_session.tscn")
const COLLISION_ACTS := [
	"res://assets/final_fall/collision/act1.json",
	"res://assets/final_fall/collision/act2.json",
	"res://assets/peak_panic/collision/act1.json",
	"res://assets/peak_panic/collision/act2.json",
	"res://assets/wood_works/collision/act1.json",
	"res://assets/wood_works/collision/act2.json",
]
const ACT_SCENES := {
	"ff1": "res://levels/final_fall/act_1/final_fall_1.tscn",
	"ff2": "res://levels/final_fall/act_2/final_fall_2.tscn",
	"pp1": "res://levels/peak_panic/act_1/peak_panic_1.tscn",
	"pp2": "res://levels/peak_panic/act_2/peak_panic_2.tscn",
	"ww1": "res://levels/wood_works/act_1/wood_works_1.tscn",
	"ww2": "res://levels/wood_works/act_2/wood_works_2.tscn",
}
const CHARACTERS := [
	PhysicsConstants.CHARACTER_SONIC,
	PhysicsConstants.CHARACTER_TAILS,
	PhysicsConstants.CHARACTER_KNUCKLES,
]
const TOTAL_STATES := 2000
const RANDOM_TICKS := 3000
const MAX_REPLAY_TICKS := 20000


class RandomInput extends InputSource:
	var rng := RandomNumberGenerator.new()
	var left := false
	var right := false
	var up := false
	var down := false
	var jump_held := false
	var hold := 0

	func _init(p_seed: int) -> void:
		rng.seed = p_seed

	func poll() -> InputState:
		var jp := false
		if hold <= 0:
			hold = rng.randi_range(4, 28)
			var dir := rng.randi_range(0, 4)
			left = dir == 1
			right = dir == 2 or dir == 3
			up = rng.randi_range(0, 7) == 0
			down = not up and rng.randi_range(0, 5) == 0
			var want_jump := rng.randi_range(0, 3) == 0
			jp = want_jump and not jump_held
			jump_held = want_jump
		hold -= 1
		return InputState.make(left, right, up, down, jp, jump_held)


func test_c_libreria_cargada() -> Variant:
	CosmicLink.enabled = true
	if not CosmicLink.is_available():
		return "CosmicTerrain no está cargado: no se puede probar Cosmic Engine"
	var map := LevelCollisionMap.create(4, 4)
	if map.native_terrain() == null:
		return "native_terrain() devolvió null con la librería encendida"
	var native := map.native_terrain()
	for method in ["keep_on_track", "curves_ahead", "curves_to_floor", "runnable", "keep_center_out", "can_stand", "check_walls_on_ground", "angle_pos"]:
		if not native.has_method(method):
			return "falta método nativo %s" % method
	return true


func test_a_2000_estados_ocho_operaciones() -> Variant:
	CosmicLink.enabled = true
	if not CosmicLink.is_available():
		return "CosmicTerrain no está cargado"
	var rng := RandomNumberGenerator.new()
	rng.seed = 589100
	var per_act := int(ceili(float(TOTAL_STATES) / COLLISION_ACTS.size()))
	var checked := 0
	for act_path in COLLISION_ACTS:
		if checked >= TOTAL_STATES:
			break
		CosmicLink.enabled = true
		var map := LevelCollisionMap.load_json(act_path)
		if map == null:
			return "no se pudo cargar %s" % act_path
		if map.native_terrain() == null:
			return "no hay terreno nativo para %s" % act_path
		var want := mini(per_act, TOTAL_STATES - checked)
		var states := _sample_states(map, rng, want)
		if states.size() < want:
			CosmicLink.enabled = true
			return "%s solo produjo %d/%d estados" % [act_path, states.size(), want]
		var err := _compare_states(map, states, act_path)
		if err != "":
			CosmicLink.enabled = true
			return err
		checked += states.size()
	CosmicLink.enabled = true
	return true


func test_b_replay_ff1_completo() -> Variant:
	CosmicLink.enabled = true
	if not CosmicLink.is_available():
		return "CosmicTerrain no está cargado"
	var trace_c := _run_replay_full(true)
	var trace_g := _run_replay_full(false)
	CosmicLink.enabled = true
	if trace_c.is_empty() or typeof(trace_c[0]) == TYPE_STRING:
		return "replay con Cosmic falló: %s" % str(trace_c)
	if trace_g.is_empty() or typeof(trace_g[0]) == TYPE_STRING:
		return "replay sin Cosmic falló: %s" % str(trace_g)
	if trace_c.size() != trace_g.size():
		return "longitud distinta en replay: cosmic=%d gd=%d" % [trace_c.size(), trace_g.size()]
	for i in trace_c.size():
		if trace_c[i] != trace_g[i]:
			return "replay tick %d difiere: cosmic=%s gd=%s" % [i, str(trace_c[i]), str(trace_g[i])]
	return true


func test_b_ff1_azar() -> Variant:
	return _check_act_all_chars("ff1", 589201)


func test_b_ff2_azar() -> Variant:
	return _check_act_all_chars("ff2", 589211)


func test_b_pp1_azar() -> Variant:
	return _check_act_all_chars("pp1", 589221)


func test_b_pp2_azar() -> Variant:
	return _check_act_all_chars("pp2", 589231)


func test_b_ww1_azar() -> Variant:
	return _check_act_all_chars("ww1", 589241)


func test_b_ww2_azar() -> Variant:
	return _check_act_all_chars("ww2", 589251)


func _check_act_all_chars(act_key: String, base_seed: int) -> Variant:
	CosmicLink.enabled = true
	if not CosmicLink.is_available():
		return "CosmicTerrain no está cargado"
	var scene_path: String = ACT_SCENES[act_key]
	var spots := _find_ground_spots(scene_path, CHARACTERS.size())
	for idx in CHARACTERS.size():
		var cid: int = CHARACTERS[idx]
		var seed_val := base_seed + idx
		var spot: Vector2i = spots[idx] if idx < spots.size() else Vector2i(-1, -1)
		var err := _compare_act_run(act_key, scene_path, cid, seed_val, spot, RANDOM_TICKS)
		if err != "":
			CosmicLink.enabled = true
			return err
	CosmicLink.enabled = true
	return true


func _compare_act_run(act_key: String, scene_path: String, cid: int, seed_val: int, spot: Vector2i, ticks: int) -> String:
	var t_c := _run_act(scene_path, cid, seed_val, spot, ticks, true)
	var t_g := _run_act(scene_path, cid, seed_val, spot, ticks, false)
	if t_c.is_empty() or typeof(t_c[0]) == TYPE_STRING:
		return "%s char=%d seed=%d cosmic error: %s" % [act_key, cid, seed_val, str(t_c)]
	if t_g.is_empty() or typeof(t_g[0]) == TYPE_STRING:
		return "%s char=%d seed=%d gd error: %s" % [act_key, cid, seed_val, str(t_g)]
	for i in t_c.size():
		if t_c[i] != t_g[i]:
			return "%s char=%d seed=%d spot=%s tick=%d: cosmic=%s gd=%s" % [
				act_key, cid, seed_val, str(spot), i, str(t_c[i]), str(t_g[i])
			]
	return ""


func _find_ground_spots(scene_path: String, count: int) -> Array[Vector2i]:
	CosmicLink.enabled = true
	var out: Array[Vector2i] = []
	var packed: PackedScene = load(scene_path)
	var scene: Node2D = packed.instantiate()
	if not scene.setup(Vector2i(384, 240), false):
		scene.free()
		AudioCatalog.set_zone("")
		return out
	var map: LevelCollisionMap = scene.level.collision_map
	if map != null and map.width_px > 256:
		var span := map.width_px - 256
		for i in count:
			var target_x := 128 + int(span * (float(i) + 0.5) / float(count))
			var found := _scan_floor_near(map, target_x)
			if found.x >= 0:
				out.append(found)
	scene.free()
	AudioCatalog.set_zone("")
	return out


func _scan_floor_near(map: LevelCollisionMap, target_x: int) -> Vector2i:
	for dx in [0, 32, -32, 64, -64, 128, -128]:
		var x := clampi(target_x + dx, 64, map.width_px - 64)
		var y := 64
		while y < map.height_px - 64:
			var ang_out := [null]
			var d := TileSensor.find_floor(map, 0, true, y, x, 16, false, true, ang_out)
			if ang_out[0] != null and d >= -4 and d <= 15:
				var cy := y + d - 20
				if cy > 40 and not map.is_solid_at(x, cy) and not map.is_solid_at(x, cy - 12):
					return Vector2i(x, cy)
			y += 16
	return Vector2i(-1, -1)


func _run_act(scene_path: String, cid: int, seed_val: int, spot: Vector2i, ticks: int, use_cosmic: bool) -> Array:
	CosmicLink.enabled = use_cosmic
	var packed: PackedScene = load(scene_path)
	var scene: Node2D = packed.instantiate()
	var inp := RandomInput.new(seed_val)
	if not scene.setup(Vector2i(384, 240), false, inp):
		scene.free()
		AudioCatalog.set_zone("")
		return ["setup falló"]
	var lv: Level = scene.level
	var p: Player = scene.player
	p.character = CharacterFactory.create(cid)
	p.width_radius = p.character.width_radius
	p.height_radius = p.character.height_radius
	p.invincible = true
	if spot.x >= 0:
		p.x_sub = spot.x << PhysicsConstants.SUBPIXEL_SHIFT
		p.y_sub = spot.y << PhysicsConstants.SUBPIXEL_SHIFT
		p.xsp = 0
		p.ysp = 0
		p.gsp = 0
		p.ground_angle = 0
		p.grounded = false
		p.rolling = false
		p.pushing = false
		p.on_object = false
		p.standing_on = null
		if lv.camera != null:
			lv.camera.reset_to_target()
	var trace: Array = []
	for i in ticks:
		lv.tick()
		trace.append([
			p.x_sub, p.y_sub, p.xsp, p.ysp, p.gsp,
			p.ground_angle, p.grounded, p.rolling,
			p.collision_layer_index,
			p._angle_slots[0], p._angle_slots[1],
		])
	scene.free()
	AudioCatalog.set_zone("")
	return trace


func _run_replay_full(use_cosmic: bool) -> Array:
	CosmicLink.enabled = use_cosmic
	var path := ProjectSettings.globalize_path("res://").path_join("../tests/replays/ff1-ejemplo.sxr")
	var s: Node = SESSION.instantiate()
	if not s.start(PackedStringArray(["--replay", path]), true):
		var why: String = s.error_message
		s.free()
		AudioCatalog.set_zone("")
		return [why]
	var lv: Level = s.level
	var p: Player = s.player
	var total: int = s.replay_data.tick_count() if s.get("replay_data") != null else MAX_REPLAY_TICKS
	if total <= 0:
		total = MAX_REPLAY_TICKS
	var trace: Array = [_snapshot(p)]
	for i in total:
		lv.tick()
		trace.append(_snapshot(p))
		if s.get("finished") == true:
			break
	s.free()
	AudioCatalog.set_zone("")
	return trace


func _sample_states(map: LevelCollisionMap, rng: RandomNumberGenerator, count: int) -> Array:
	var out: Array = []
	var tries := 0
	var max_tries := count * 200
	while out.size() < count and tries < max_tries:
		tries += 1
		var layer := rng.randi_range(0, 1)
		var x := rng.randi_range(32, maxi(33, map.width_px - 32))
		var y := rng.randi_range(32, maxi(33, map.height_px - 32))
		var ang_out := [null]
		var d := TileSensor.find_floor(map, layer, true, y, x, 16, false, true, ang_out)
		if ang_out[0] == null or d < -8 or d > 14:
			continue
		var ang := int(ang_out[0])
		if ang == 255:
			ang = 0
		var rolling := rng.randi_range(0, 3) == 0
		var h_rad := 14 if rolling else 19
		var y_center := y + d - h_rad
		var gsp := rng.randi_range(-2560, 2560)
		if gsp == 0:
			gsp = 1536
		var cs := MdTrig.cos_md(ang)
		var sn := MdTrig.sin_md(ang)
		var xsp := (gsp * cs) >> 8
		var ysp := (gsp * sn) >> 8
		var x_sub := (x << 8) + rng.randi_range(0, 255)
		var y_sub := (y_center << 8) + rng.randi_range(0, 255)
		var prev_x := x_sub - xsp
		var prev_y := y_sub - ysp
		var on_obj := rng.randi_range(0, 15) == 0
		var pushing := rng.randi_range(0, 7) == 0
		var slot0 := rng.randi_range(0, 255)
		var slot1 := rng.randi_range(0, 255)
		var cross0 := 255 if rng.randi_range(0, 1) == 0 else rng.randi_range(0, 255)
		var cross1 := 255 if rng.randi_range(0, 1) == 0 else rng.randi_range(0, 255)
		out.append([
			x_sub, y_sub, xsp, ysp, gsp, ang,
			true, pushing, rolling, on_obj, layer,
			7 if rolling else 9, h_rad,
			slot0, slot1, cross0, cross1,
			prev_x, prev_y, y_center + rng.randi_range(8, 128),
		])
	return out


func _compare_states(map: LevelCollisionMap, states: Array, label: String) -> String:
	var pc := Player.new()
	var pg := Player.new()
	pc.collision_map = map
	pg.collision_map = map
	var sonic := CharacterFactory.create(PhysicsConstants.CHARACTER_SONIC)
	pc.character = sonic
	pg.character = sonic
	for i in states.size():
		var s: Array = states[i]
		for op in 8:
			_apply(pc, s)
			_apply(pg, s)
			var rc: Variant
			var rg: Variant
			var op_name := ""
			CosmicLink.enabled = true
			match op:
				0:
					op_name = "angle_pos"
					rc = PlayerTerrain.angle_pos(pc)
				1:
					op_name = "check_walls_on_ground"
					PlayerTerrain.check_walls_on_ground(pc)
					rc = null
				2:
					op_name = "can_stand"
					rc = PlayerTerrain.can_stand(pc)
				3:
					op_name = "keep_center_out"
					rc = PlayerTerrain.keep_center_out(pc, s[17], s[18])
				4:
					op_name = "runnable"
					rc = PlayerSurface.runnable(pc, s[5])
				5:
					op_name = "curves_ahead"
					rc = TrackFollow.curves_ahead(pc)
				6:
					op_name = "curves_to_floor"
					rc = TrackFollow.curves_to_floor(pc, s[17], s[18], s[5], s[4], s[19])
				7:
					op_name = "keep_on_track"
					rc = TrackFollow.keep_on_track(pc, s[17], s[18], s[5], s[4])
			CosmicLink.enabled = false
			match op:
				0:
					rg = PlayerTerrain.angle_pos(pg)
				1:
					PlayerTerrain.check_walls_on_ground(pg)
					rg = null
				2:
					rg = PlayerTerrain.can_stand(pg)
				3:
					rg = PlayerTerrain.keep_center_out(pg, s[17], s[18])
				4:
					rg = PlayerSurface.runnable(pg, s[5])
				5:
					rg = TrackFollow.curves_ahead(pg)
				6:
					rg = TrackFollow.curves_to_floor(pg, s[17], s[18], s[5], s[4], s[19])
				7:
					rg = TrackFollow.keep_on_track(pg, s[17], s[18], s[5], s[4])
			if rc != rg or _snapshot(pc) != _snapshot(pg):
				return "%s %s #%d ret=%s/%s cosmic=%s gd=%s" % [
					label, op_name, i, str(rc), str(rg), str(_snapshot(pc)), str(_snapshot(pg))
				]
	return ""


func _apply(p: Player, s: Array) -> void:
	p.x_sub = s[0]
	p.y_sub = s[1]
	p.xsp = s[2]
	p.ysp = s[3]
	p.gsp = s[4]
	p.ground_angle = s[5]
	p.grounded = s[6]
	p.pushing = s[7]
	p.rolling = s[8]
	p.on_object = s[9]
	p.collision_layer_index = s[10]
	p.width_radius = s[11]
	p.height_radius = s[12]
	p._angle_slots[0] = s[13]
	p._angle_slots[1] = s[14]
	p._sensors.crossed_angles[0] = s[15]
	p._sensors.crossed_angles[1] = s[16]


func _snapshot(p: Player) -> Array:
	return [
		p.x_sub, p.y_sub, p.xsp, p.ysp, p.gsp,
		p.ground_angle, p.grounded, p.pushing, p.rolling,
		p.on_object, p.collision_layer_index,
		p.width_radius, p.height_radius,
		p._angle_slots[0], p._angle_slots[1],
		p._sensors.crossed_angles[0], p._sensors.crossed_angles[1],
	]
