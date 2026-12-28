extends RefCounted
## A501: el escudo de fuego protege de los respiraderos de hielo.

const PEAK_PANIC := preload("res://levels/peak_panic/common/peak_panic_rules.gd")
const ICER := preload("res://levels/peak_panic/common/objects/icer.gd")
const BG := preload("res://levels/peak_panic/common/peak_panic_background.gd")
const C := preload("res://engine/physics_constants.gd")
const WATER := "res://assets/water/water.json"


func _level(act: int) -> Level:
	var level := Level.new()
	var rules := PEAK_PANIC.new(act)
	level.zone = rules
	var frame := BG.FRAME_ACT_1 if act == 1 else BG.FRAME_ACT_2
	level.load_level(rules.collision_path(), WATER, frame, rules.start_position, rules.layout_path())
	return level


func _emitter(level: Level) -> ICER.Emitter:
	for o: ZoneObject in level.zone_objects:
		if o is ICER.Emitter and not o.blows_up:
			return o
	return null


func _block(level: Level) -> ICER.Block:
	for o: ZoneObject in level.zone_objects:
		if o is ICER.Block:
			return o
	return null


func _touching_puff(e: ICER.Emitter, p: Player) -> void:
	var puff := ICER.Puff.new()
	puff.x_sub = p.pixel_x() << C.SUBPIXEL_SHIFT
	puff.y_sub = p.pixel_y() << C.SUBPIXEL_SHIFT
	e.slots[0] = puff


func test_escudo_fuego_no_congela_y_otros_si() -> Variant:
	var bad: Array = []
	for act: int in [1, 2]:
		var level := _level(act)
		var p := level.add_start_player(ReplayInput.new())
		var e := _emitter(level)
		var block := _block(level)
		if e == null or block == null:
			level.free()
			return "acto %d sin emisor o bloque" % act
		p.set_pixel_position(e.x, e.y)
		p.rings = 7
		p.shield = PlayerHealth.SHIELD_FIRE
		e.reset_spawn()
		var fresh_touches := 0
		for t in C.ICER_CLOCK_PERIOD:
			# Blow intervals deterministically within the full period.
			if t % C.ICER_BLOW_INTERVAL == 0:
				_touching_puff(e, p)
				fresh_touches += 1
			block.step(level)
			if p.frozen or p.hurt or p.rings != 7 or p.shield != PlayerHealth.SHIELD_FIRE:
				bad.append("acto %d fuego t=%d estado alterado" % [act, t])
		if fresh_touches == 0:
			bad.append("acto %d sin soplos frescos tocando" % act)
		for shield: int in [PlayerHealth.SHIELD_NONE, PlayerHealth.SHIELD_NORMAL,
				PlayerHealth.SHIELD_LIGHTNING, PlayerHealth.SHIELD_AQUA]:
			p.frozen = false
			p.hurt = false
			p.shield = shield
			_touching_puff(e, p)
			block.step(level)
			if not p.frozen:
				bad.append("acto %d escudo %d no congela" % [act, shield])
			PlayerFreeze.thaw(p)
			p.hurt = false
		p.shield = PlayerHealth.SHIELD_FIRE
		_touching_puff(e, p)
		block.step(level)
		if p.frozen:
			bad.append("acto %d fuego inicial congeló" % act)
		p.shield = PlayerHealth.SHIELD_NONE
		_touching_puff(e, p)
		block.step(level)
		if not p.frozen:
			bad.append("acto %d no congeló al perder fuego" % act)
		PlayerFreeze.thaw(p)
		for cid: int in [C.CHARACTER_TAILS, C.CHARACTER_KNUCKLES]:
			p.character = CharacterFactory.create(cid)
			p.shield = PlayerHealth.SHIELD_FIRE
			p.frozen = false
			p.hurt = false
			for t in C.ICER_CLOCK_PERIOD:
				_touching_puff(e, p)
				block.step(level)
				if p.frozen or p.hurt or p.shield != PlayerHealth.SHIELD_FIRE:
					bad.append("acto %d cid=%d t=%d alterado" % [act, cid, t])
					break
		level.free()
	return true if bad.is_empty() else str(bad)
