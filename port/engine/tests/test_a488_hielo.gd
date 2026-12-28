extends RefCounted
## A488: Peak Panic, respiraderos de una boca, congelación visible sin mando y
## pose de giro en las barras que lanzan.

const PEAK_PANIC := preload("res://levels/peak_panic/common/peak_panic_rules.gd")
const ICER := preload("res://levels/peak_panic/common/objects/icer.gd")
const PISTON := preload("res://levels/peak_panic/common/objects/ice_piston.gd")
const LAUNCHER := preload("res://levels/peak_panic/act_2/objects/launcher.gd")
const BG := preload("res://levels/peak_panic/common/peak_panic_background.gd")
const C := preload("res://engine/physics_constants.gd")
const WATER := "res://assets/water/water.json"


class FixedInput:
	extends InputSource
	var state := InputState.new()
	var prev_jump := false

	func set_state(left: bool, right: bool, up: bool, down: bool, jump_held: bool) -> void:
		state = InputState.make(left, right, up, down, jump_held and not prev_jump, jump_held)
		prev_jump = jump_held

	func poll() -> InputState:
		var out := state.duplicate_state()
		state.jump_pressed = false
		return out


func _level(act: int) -> Level:
	var level := Level.new()
	var rules := PEAK_PANIC.new(act)
	level.zone = rules
	var frame := BG.FRAME_ACT_1 if act == 1 else BG.FRAME_ACT_2
	level.load_level(rules.collision_path(), WATER, frame, rules.start_position, rules.layout_path())
	return level


func _emitter(level: Level, object_name: String) -> ICER.Emitter:
	for o: ZoneObject in level.zone_objects:
		if o is ICER.Emitter and o.object_name == object_name:
			return o
	return null


func test_respiraderos_una_boca_y_una_ventana() -> Variant:
	var level := _level(1)
	var specs := {
		"icer1": [false, C.ICER_BLOW_WINDOW_2, 5, [23, 24, 25]],
		"icerup1": [true, C.ICER_BLOW_WINDOW_2, -5, [7, 8, 9]],
		"icerup2": [true, C.ICER_BLOW_WINDOW_1, -5, [7, 8, 9]],
		"icer2": [false, C.ICER_BLOW_WINDOW_1, 5, [23, 24, 25]],
	}
	var bad: Array = []
	for name: String in specs:
		var e := _emitter(level, name)
		if e == null:
			bad.append("%s no existe" % name)
			continue
		var want_up: bool = specs[name][0]
		var want_win: Vector2i = specs[name][1]
		var want_dy: int = specs[name][2]
		var want_dirs: Array = specs[name][3]
		var born: Array = []
		var want_born: Array = []
		e.reset_spawn()
		var saw_rising := false
		for t in C.ICER_CLOCK_PERIOD:
			var before := e._serial
			level._tick_count = t
			e.step(level)
			if e._serial != before:
				born.append(t)
				var puff: ICER.Puff = e.slots[(before) % C.ICER_PUFF_SLOTS]
				if puff == null or puff.y() - e.y != want_dy or not puff.direction in want_dirs:
					bad.append("%s t=%d: dy=%d dir=%d" % [name, t, -999 if puff == null else puff.y() - e.y, -1 if puff == null else puff.direction])
			if not e.rising_puffs().is_empty():
				saw_rising = true
			var c := t % C.ICER_CLOCK_PERIOD
			if t % C.ICER_BLOW_INTERVAL == 0 and c > want_win.x and c < want_win.y:
				want_born.append(t)
		if born != want_born:
			bad.append("%s born=%s != %s" % [name, born, want_born])
		if e.blows_up != want_up:
			bad.append("%s blows_up=%s" % [name, e.blows_up])
		if want_up and not saw_rising:
			bad.append("%s rising_puffs vacío" % name)
		if not want_up and saw_rising:
			bad.append("%s no debe tener rising_puffs" % name)
	level.free()
	return true if bad.is_empty() else str(bad)


func test_piston_sube_con_icerup() -> Variant:
	var level := _level(1)
	var p := level.add_start_player(ReplayInput.new())
	var bad: Array = []
	for name: String in ["icerup1", "icerup2"]:
		var e := _emitter(level, name)
		var piston: PISTON.Piston = null
		for o: ZoneObject in level.zone_objects:
			if o is PISTON.Piston and PISTON.RESTS[o.object_name] == name:
				piston = o
				break
		if e == null or piston == null:
			bad.append("%s sin pistón" % name)
			continue
		e.reset_spawn()
		piston.reset_spawn()
		p.set_pixel_position(piston.x + 200, piston.y)
		var puff := ICER.Puff.new()
		puff.x_sub = piston.x << C.SUBPIXEL_SHIFT
		puff.y_sub = (piston.y + 10) << C.SUBPIXEL_SHIFT
		puff.speed = 20
		e.slots[0] = puff
		piston.step(level)
		if not piston.raised or piston.c_sub >= 0:
			bad.append("%s no levanta pistón: raised=%s c=%d" % [name, piston.raised, piston.c_sub])
	level.free()
	return true if bad.is_empty() else str(bad)


func test_congelado_visible_pose_dano_y_sin_mando() -> Variant:
	var level := _level(1)
	var src := FixedInput.new()
	var p := level.add_start_player(src)
	var bad: Array = []
	var anim := PlayerAnimator.new()
	anim.target = p
	p.add_child(anim)
	for cid: int in [C.CHARACTER_SONIC, C.CHARACTER_TAILS, C.CHARACTER_KNUCKLES]:
		p.character = CharacterFactory.create(cid)
		p.reset_abilities()
		p.super_allowed = true
		for is_super: bool in [false, true]:
			p.super_form.active = is_super
			p.super_form.transform_ticks = 0
			p.grounded = true
			PlayerFreeze.freeze(p)
			p.hurt = false  # Pose debe seguir siendo ANIM_HURT aunque termine el retroceso.
			anim.tick()
			if not p.visible or not anim.sprite.visible:
				bad.append("cid=%d super=%s oculto" % [cid, is_super])
			if anim.anim != PlayerAnimator.ANIM_HURT:
				bad.append("cid=%d super=%s anim=%d" % [cid, is_super, anim.anim])
			if cid == C.CHARACTER_TAILS and anim.tail != null and anim.tail.visible:
				bad.append("tails super=%s cola visible" % is_super)
			p.grounded = false
			anim.tick()
			if anim.anim != PlayerAnimator.ANIM_HURT:
				bad.append("cid=%d super=%s aire anim=%d" % [cid, is_super, anim.anim])
	# Sin mando mientras está congelado y sin pulsación nueva al soltar.
	p.character = CharacterFactory.create(C.CHARACTER_SONIC)
	p.super_form.active = false
	p.reset_abilities()
	p.grounded = true
	p.xsp = 0
	p.ysp = 0
	p.gsp = 0
	PlayerFreeze.freeze(p)
	p.hurt = false
	src.set_state(false, true, false, true, true)
	p.step()
	if p.gsp != 0 or p.ducking or p.spindash or p.jumping or p.last_input.right or p.last_input.jump_held:
		bad.append("respondió congelado: gsp=%d duck=%s sd=%s j=%s" % [p.gsp, p.ducking, p.spindash, p.jumping])
	# Mantener salto pulsado al descongelar: no cuenta como pulsación nueva.
	PlayerFreeze.thaw(p)
	src.set_state(false, false, false, false, true)
	p.step()
	if p.jumping or p.last_input.jump_pressed:
		bad.append("salto al soltar con botón ya apretado")
	level.free()
	return true if bad.is_empty() else str(bad)


func test_lanzadera_bar_spin_y_suelta() -> Variant:
	var level := _level(2)
	var pad: LAUNCHER = null
	for o: ZoneObject in level.zone_objects:
		if o is LAUNCHER:
			pad = o
			break
	if pad == null:
		level.free()
		return "sin lanzadera en acto 2"
	var bad: Array = []
	var src := ReplayInput.new()
	var p := level.add_start_player(src)
	var anim := PlayerAnimator.new()
	anim.target = p
	p.add_child(anim)
	var want_anims := {
		C.CHARACTER_SONIC: 30,
		C.CHARACTER_TAILS: 31,
		C.CHARACTER_KNUCKLES: 34,
	}
	for cid: int in want_anims:
		p.character = CharacterFactory.create(cid)
		p.reset_abilities()
		pad.reset_spawn()
		p.facing_left = true
		p.set_pixel_position(pad.x, pad.y)
		p.ysp = C.PP_LAUNCHER_MIN_YSP
		pad.loaded = true
		pad.step(level)
		anim.tick()
		if not p.bar_spin or anim.anim != PlayerAnimator.ANIM_BAR_SPIN:
			bad.append("cid=%d bar_spin=%s anim=%d" % [cid, p.bar_spin, anim.anim])
		if anim.skin.body_anim(anim.anim) != want_anims[cid]:
			bad.append("cid=%d body_anim=%d != %d" % [cid, anim.skin.body_anim(anim.anim), want_anims[cid]])
		if anim.drawn_direction() != PlayerAnimator.DIR_RIGHT:
			bad.append("cid=%d dir=%d != 0" % [cid, anim.drawn_direction()])
		if cid == C.CHARACTER_TAILS and anim.tail != null and anim.tail.visible:
			bad.append("tails cola visible en bar_spin")
		# Al lanzar, se quita bar_spin y pasa a resorte.
		level._tick_count += C.PP_LAUNCHER_HOLD_TICKS
		pad.step(level)
		anim.tick()
		if p.bar_spin or not p.spring_launched:
			bad.append("cid=%d tras lanzar bar_spin=%s spring=%s" % [cid, p.bar_spin, p.spring_launched])
	# Las tres pieles Super.
	var want_super := {
		C.CHARACTER_SONIC: 26,
		C.CHARACTER_TAILS: 31,
		C.CHARACTER_KNUCKLES: 33,
	}
	for cid: int in want_super:
		p.character = CharacterFactory.create(cid)
		p.reset_abilities()
		p.super_allowed = true
		p.super_form.active = true
		p.super_form.transform_ticks = 0
		p.bar_spin = true
		anim.tick()
		if anim.skin != SuperSkin.for_character(cid) or anim.skin.body_anim(anim.anim) != want_super[cid]:
			bad.append("super cid=%d body_anim=%d != %d" % [cid, anim.skin.body_anim(anim.anim), want_super[cid]])
		p.bar_spin = false
		anim.tick()
		if anim.anim == PlayerAnimator.ANIM_BAR_SPIN:
			bad.append("super cid=%d sigue girando sin barra" % cid)
	p.super_form.active = false
	# Se quita al descargarse la lanzadera y al reiniciar.
	pad.reset_spawn()
	p.set_pixel_position(pad.x, pad.y)
	p.ysp = C.PP_LAUNCHER_MIN_YSP
	pad.loaded = true
	pad.step(level)
	pad.mark_obj_gone(pad.x + 4000)
	if p.bar_spin:
		bad.append("sigue bar_spin al descargar lanzadera")
	pad.reset_spawn()
	p.set_pixel_position(pad.x, pad.y)
	p.ysp = C.PP_LAUNCHER_MIN_YSP
	pad.loaded = true
	pad.step(level)
	p.reset_abilities()
	if p.bar_spin:
		bad.append("sigue bar_spin tras reset_abilities")
	level.free()
	return true if bad.is_empty() else str(bad)


func test_no_se_queda_congelado_en_bucle() -> Variant:
	var bad: Array = []
	for act: int in [1, 2]:
		var level := _level(act)
		var p := level.add_start_player(ReplayInput.new())
		var block: ICER.Block = null
		var emitters: Array = []
		for o: ZoneObject in level.zone_objects:
			if o is ICER.Block:
				block = o
			elif o is ICER.Emitter:
				emitters.append(o)
		for e: ICER.Emitter in emitters:
			for side: int in [-1, 1]:
				p.reset_abilities()
				e.reset_spawn()
				block.held.clear()
				p.facing_left = side > 0
				p.set_pixel_position(e.x + side * 8, e.y)
				level.camera.reset_to_target()
				var freezes := 0
				var was_frozen := false
				for t in 360:
					level.tick()
					if p.frozen and not was_frozen:
						freezes += 1
					was_frozen = p.frozen
				if freezes >= 3:
					bad.append("A%d %s id=%d (%d,%d) side=%d freezes=%d" % [act, e.object_name, e.id, e.x, e.y, side, freezes])
		level.free()
	return true if bad.is_empty() else str(bad)
