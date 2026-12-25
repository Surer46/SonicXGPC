extends RefCounted
## A169: meteoritos del jefe de Final Fall 2 centrados en la arena con pantalla
## ancha y sacudida de Fang en el Acto 1 por Camera2D.offset.

const H := preload("res://engine/tests/helpers.gd")
const ACT_1 :=preload("res://levels/final_fall/act_1/final_fall_1.tscn")
const LEVEL_SCENE := preload("res://engine/simulation/level/level.tscn")
const BOSS_SCRIPT := preload("res://levels/final_fall/act_2/boss/act2_boss.gd")
const C = preload("res://engine/physics_constants.gd")
const MAP_W := 12000
const MAP_H := 4000
const LOCK_X := 11000
const LOCK_Y := 1200
const ROCK_COUNT := 20
const SEED := 12345


static func _make_level(width: int) -> Level:
	var lv: Level = LEVEL_SCENE.instantiate()
	lv.rng_seed = SEED
	lv._ensure_camera()
	lv.camera.screen_size_override = Vector2i(width, 240)
	lv.camera.set_limits_from_map(MAP_W, MAP_H)
	lv.camera.lock_x(LOCK_X)
	lv.camera.lock_y(LOCK_Y)
	return lv


static func _spawn_sequence(width: int) -> Dictionary:
	var lv := _make_level(width)
	var boss: FinalFallAct2Boss = BOSS_SCRIPT.create(1, FinalFallAct2Boss.BODY_NAME, LOCK_X + 200, LOCK_Y + 100)
	var arena_x: int = lv.camera.cam_x + lv.camera.inset_x()
	var rows: Array = []
	for i in ROCK_COUNT:
		boss._spawn_rock(lv)
		var r: Dictionary = boss.rocks[i]
		rows.append([r["x"] - arena_x, r["dir"], r["vx"], r["vy"]])
	var inset := lv.camera.inset_x()
	var cam_x := lv.camera.cam_x
	lv.free()
	return {"inset": inset, "cam_x": cam_x, "arena_x": arena_x, "rows": rows}


static func _reference_sequence() -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = SEED
	var rows: Array = []
	for i in ROCK_COUNT:
		var rel_x: int = int(rng.randi() % C.FF2_METEOR_SPAWN_RAND_X)
		var dirs := C.FF2_METEOR_DIRS_RIGHT if rel_x < C.FF2_METEOR_SPLIT_X \
			else C.FF2_METEOR_DIRS_LEFT
		var dir: int = dirs[int(rng.randi() % dirs.size())]
		var speed: int = C.FF2_METEOR_SPEED_MIN + int(rng.randi() % C.FF2_METEOR_SPEED_RAND)
		var v: Vector2i = C.FF2_METEOR_VECTORS[dir]
		rows.append([rel_x, dir, v.x * speed / C.FF2_METEOR_SPEED_DIV,
			v.y * speed / C.FF2_METEOR_SPEED_DIV])
	return rows


func test_meteoritos_en_arena_ancha() -> Variant:
	var base := _spawn_sequence(427)
	for w: int in [520, 576]:
		var got := _spawn_sequence(w)
		var expected_inset := (w - C.BOSS_ARENA_MAX_VIEW_WIDTH) / 2
		if got["inset"] != expected_inset:
			return "vista %d: inset_x %d, esperado %d" % [w, got["inset"], expected_inset]
		if got["rows"] != base["rows"]:
			return "vista %d: secuencia distinta relativa a la arena" % w
		for row: Array in got["rows"]:
			var rel_x: int = row[0]
			if rel_x < 0 or rel_x >= C.FF2_METEOR_SPAWN_RAND_X:
				return "vista %d: roca en x relativa %d fuera de [0, %d)" \
					% [w, rel_x, C.FF2_METEOR_SPAWN_RAND_X]
	return true


func test_meteoritos_identicos_hasta_427() -> Variant:
	var ref := _reference_sequence()
	for w: int in [427, 384, 320]:
		var got := _spawn_sequence(w)
		if got["inset"] != 0:
			return "vista %d: inset_x %d, esperado 0" % [w, got["inset"]]
		if got["arena_x"] != got["cam_x"]:
			return "vista %d: arena_x %d != cam_x %d" % [w, got["arena_x"], got["cam_x"]]
		if got["rows"] != ref:
			return "vista %d: secuencia distinta a la referencia" % w
	return true


func test_fang_sacudida_en_acto_1() -> Variant:
	var sc: Node2D = ACT_1.instantiate()
	H.allow_fang_in_scene(sc)
	sc.setup(Vector2i(427, 240), true, ReplayInput.new())
	var lv: Level = sc.level
	var fang: FangBoss = H.fang(lv)
	if fang == null:
		sc.free()
		return "el Acto 1 no tiene FangBoss"
	# Mantenemos la cámara quieta para comprobar que cam_x no varía por la sacudida.
	var cam_x_before := lv.camera.cam_x
	lv.camera.lock_x(cam_x_before)
	fang.shake_ticks = C.FANG_SHAKE_TICKS
	var non_zero_seen := false
	var mismatch := ""
	for i in C.FANG_SHAKE_TICKS + 3:
		lv.tick()
		if fang.shake != Vector2i.ZERO:
			non_zero_seen = true
		if lv.camera.offset != Vector2(fang.shake):
			mismatch = "tick %d: offset %s != fang.shake %s" \
				% [i, str(lv.camera.offset), str(fang.shake)]
			break
		if lv.camera.cam_x != cam_x_before:
			mismatch = "tick %d: cam_x cambió de %d a %d" \
				% [i, cam_x_before, lv.camera.cam_x]
			break
	var final_offset := lv.camera.offset
	var final_shake := fang.shake
	sc.free()
	if mismatch != "":
		return mismatch
	if not non_zero_seen:
		return "fang.shake nunca salió de cero"
	if final_shake != Vector2i.ZERO or final_offset != Vector2.ZERO:
		return "al acabar: fang.shake=%s offset=%s" % [str(final_shake), str(final_offset)]
	return true
