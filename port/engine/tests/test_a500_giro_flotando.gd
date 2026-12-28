extends RefCounted
## A500: la pose de giro flotando se activa con corrientes ascendentes.

const C := preload("res://engine/physics_constants.gd")
const PEAK := preload("res://levels/peak_panic/common/peak_panic_rules.gd")
const BG := preload("res://levels/peak_panic/common/peak_panic_background.gd")
const WATER := "res://assets/water/water.json"
const CURRENTS := preload("res://levels/peak_panic/act_2/objects/water_currents.gd")
const UPDRAFT := preload("res://levels/wood_works/common/objects/updraft.gd")
const BOSS := preload("res://levels/peak_panic/act_1/boss/eggman_cyclone.gd")
const WW1 := "res://levels/wood_works/act_1/wood_works_1.tscn"
const WW2 := "res://levels/wood_works/act_2/wood_works_2.tscn"


func _level(act: int) -> Level:
	var level := Level.new()
	var rules := PEAK.new(act)
	level.zone = rules
	level.load_level(rules.collision_path(), WATER, BG.FRAME_ACT_1 if act == 1 else BG.FRAME_ACT_2,
			rules.start_position, rules.layout_path())
	return level


func _open(path: String) -> Node2D:
	var scene := (load(path) as PackedScene).instantiate() as Node2D
	if scene.setup(Vector2i(427, 240), false, InputSource.new()):
		return scene
	scene.free()
	AudioCatalog.set_zone("")
	return null


func _close(scene: Node2D) -> void:
	scene.free()
	AudioCatalog.set_zone("")


func test_pose_giro_flotando() -> Variant:
	var level := _level(2)
	var p := level.add_start_player(ReplayInput.new())
	var bad: Array = []
	var wanted := [
		[C.CHARACTER_SONIC, false, 31], [C.CHARACTER_TAILS, false, 32],
		[C.CHARACTER_KNUCKLES, false, 35], [C.CHARACTER_SONIC, true, 27],
		[C.CHARACTER_TAILS, true, 32], [C.CHARACTER_KNUCKLES, true, 34],
	]
	var up: ZoneObject = null
	var side: ZoneObject = null
	for o: ZoneObject in level.zone_objects:
		if o.get_script() == CURRENTS:
			if o.object_name == CURRENTS.UPDRAFT and up == null:
				up = o
			elif o.object_name == CURRENTS.SIDE and side == null:
				side = o
	if up == null or side == null:
		level.free()
		return "faltan corrientes ascendente/lateral"
	var anim := PlayerAnimator.new()
	anim.target = p
	p.add_child(anim)
	for row: Array in wanted:
		var cid: int = row[0]
		p.character = CharacterFactory.create(cid)
		p.super_allowed = row[1]
		p.set_pixel_position(up.x + 20, up.y - 200)
		p.grounded = false
		p.height_radius = p.character.height_radius
		up.step(level)
		p.float_spin = true
		anim.tick()
		anim.tick()
		if not p.float_spin or anim.anim != PlayerAnimator.ANIM_FLOAT_SPIN \
				or anim.skin.body_anim(anim.anim) != row[2]:
			bad.append("cid=%d pose=%s anim=%d skin=%d" % [cid, p.float_spin, anim.anim,
				anim.skin.body_anim(anim.anim)])
		if cid == C.CHARACTER_TAILS and anim.tail != null and anim.tail.visible:
			bad.append("colas visibles durante giro")
		p.float_spin = true
		p.grounded = true
		p.step()
		p.grounded = false
		p.float_spin = true
		anim.tick()
		if anim.anim != PlayerAnimator.ANIM_FLOAT_SPIN:
			bad.append("giro no persiste al salir")
		p.grounded = true
		p.step()
		if p.float_spin:
			bad.append("giro persiste al aterrizar")
		p.grounded = false
		p.float_spin = true
		p.hurt = true
		p.step()
		if p.float_spin:
			bad.append("giro persiste al dañar")
		p.hurt = false
	for path: String in ["res://levels/wood_works/act_1/wood_works_1.tscn",
			"res://levels/wood_works/act_2/wood_works_2.tscn"]:
		var wood := _open(path)
		if wood == null:
			bad.append("%s no monta" % path)
			continue
		var found_updraft := false
		for o: ZoneObject in wood.level.zone_objects:
			if o is UPDRAFT:
				found_updraft = true
				var wp := wood.level.players[0] as Player
				wp.float_spin = false
				wp.grounded = false
				wp.set_pixel_position(o.x, o.y)
				o.step(wood.level)
				if not wp.float_spin:
					bad.append("%s no activa giro" % path)
				break
		if not found_updraft:
			bad.append("%s no tiene corriente ascendente" % path)
		_close(wood)
	p.float_spin = false
	p.grounded = true
	var boss := BOSS.new()
	boss.cyclone = {"x": p.pixel_x(), "y": p.pixel_y(), "a": 100, "b": C.PP_CYCLONE_CHASE_FROM + 1}
	boss._step_contact(level)
	if not p.float_spin:
		bad.append("ciclón no activa giro")
	p.float_spin = false
	p.set_pixel_position(side.x, side.y)
	side.step(level)
	if p.float_spin:
		bad.append("corriente lateral activa giro")
	level.free()
	return true if bad.is_empty() else str(bad)
