extends RefCounted
## A500: la pose de giro flotando se activa con corrientes ascendentes.

const C := preload("res://engine/physics_constants.gd")
const PEAK := preload("res://levels/peak_panic/common/peak_panic_rules.gd")
const BG := preload("res://levels/peak_panic/common/peak_panic_background.gd")
const WATER := preload("res://assets/water/water.json")
const CURRENTS := preload("res://levels/peak_panic/act_2/objects/water_currents.gd")
const UPDRAFT := preload("res://levels/wood_works/common/objects/updraft.gd")
const BOSS := preload("res://levels/peak_panic/act_1/boss/eggman_cyclone.gd")


func _level(act: int) -> Level:
	var level := Level.new()
	var rules := PEAK.new(act)
	level.zone = rules
	level.load_level(rules.collision_path(), WATER, BG.FRAME_ACT_1 if act == 1 else BG.FRAME_ACT_2,
			rules.start_position, rules.layout_path())
	return level


func test_pose_giro_flotando() -> Variant:
	var level := _level(2)
	var p := level.add_start_player(ReplayInput.new())
	var bad: Array = []
	var wanted := {C.CHARACTER_SONIC: 31, C.CHARACTER_TAILS: 32, C.CHARACTER_KNUCKLES: 35}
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
	for cid: int in wanted:
		p.character = CharacterFactory.create(cid)
		p.set_pixel_position(up.x, up.y)
		p.grounded = false
		p.height_radius = p.character.height_radius
		up.step(level)
		anim.tick()
		if not p.float_spin or anim.anim != PlayerAnimator.ANIM_FLOAT_SPIN \
				or anim.skin.body_anim(anim.anim) != wanted[cid]:
			bad.append("cid=%d pose=%s anim=%d skin=%d" % [cid, p.float_spin, anim.anim,
				anim.skin.body_anim(anim.anim)])
		if cid == C.CHARACTER_TAILS and anim.tail != null and anim.tail.visible:
			bad.append("colas visibles durante giro")
		p.set_pixel_position(up.x, up.y - 1000)
		p.grounded = false
		anim.tick()
		if anim.anim != PlayerAnimator.ANIM_FLOAT_SPIN:
			bad.append("giro no persiste al salir")
		p.grounded = true
		p._cancel_lost_states()
		if p.float_spin:
			bad.append("giro persiste al aterrizar")
		p.grounded = false
		p.float_spin = true
		p.hurt = true
		p._cancel_lost_states()
		if p.float_spin:
			bad.append("giro persiste al dañar")
		p.hurt = false
	for o: ZoneObject in level.zone_objects:
		if o is UPDRAFT:
			p.float_spin = false
			p.set_pixel_position(o.x, o.y)
			o.step(level)
			if not p.float_spin:
				bad.append("Wood Works no activa giro")
			break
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
