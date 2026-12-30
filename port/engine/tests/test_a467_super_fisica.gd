extends RefCounted
## A467: física de Super Sonic, Super Tails y Super Knuckles (Sonic 3 &
## Knuckles). Los valores esperados van escritos a mano.

const C = preload("res://engine/physics_constants.gd")
const H = preload("res://engine/tests/helpers.gd")
const LEVEL_SCENE := preload("res://engine/simulation/level/level.tscn")

const FLOOR_Y := 80 * 16
const WHO := [C.CHARACTER_SONIC, C.CHARACTER_TAILS, C.CHARACTER_KNUCKLES]
## Por personaje: tope, aceleración, freno; bajo el agua; salto; espera.
const EXPECTED := [
	[0xA00, 0x30, 0x100, 0x500, 0x18, 0x80, 0x800, 28],
	[0x800, 0x18, 0xC0, 0x400, 0x0C, 0x60, 1664, 16],
	[0x800, 0x18, 0xC0, 0x400, 0x0C, 0x60, 1536, 16],
]


class Pad extends InputSource:
	var state := InputState.new()

	func poll() -> InputState:
		var s := state.duplicate_state()
		state.jump_pressed = false
		state.super_pressed = false
		return s


static func _map() -> LevelCollisionMap:
	var m := LevelCollisionMap.create(400, 100)
	var full := m.add_tile(TileCollision.make_full())
	m.fill_rect(0, 80, 400, 6, full)
	return m


static func _player(who: int) -> Player:
	var p := H.make_player(_map(), Pad.new())
	p.character = CharacterFactory.create(who)
	p.set_stand_radii()
	_on_floor(p)
	return p


static func _on_floor(p: Player) -> void:
	p.set_pixel_position(200, FLOOR_Y - p.height_radius - 1)
	p.grounded = true
	p.jumping = false
	p.rolling = false
	p.set_stand_radii()
	p.ground_angle = 0
	p.gsp = 0
	p.xsp = 0
	p.ysp = 0


## En lo alto de un salto, con todo lo necesario para transformarse.
static func _in_jump(p: Player) -> void:
	p.set_pixel_position(200, 200)
	p.grounded = false
	p.jumping = true
	p.rolling = true
	p.set_roll_radii()
	p.xsp = 0
	p.ysp = 0
	p.rings = 50
	p.super_allowed = true


static func _press_super(p: Player) -> void:
	(p.input_source as Pad).state.super_pressed = true
	p.step()


## Ya transformado y sin espera pendiente.
static func _transformed(who: int) -> Player:
	var p := _player(who)
	_in_jump(p)
	for i in EXPECTED[who][7]:
		(p.input_source as Pad).state.super_pressed = i == 0
		p.step()
	return p


static func _done(p: Player, error: String) -> Variant:
	p.free()
	return true if error == "" else error


func test_a_condiciones() -> Variant:
	var cases := {
		"esmeraldas": func(p: Player) -> void: p.super_allowed = false,
		"anillos": func(p: Player) -> void: p.rings = 49,
		"salto": func(p: Player) -> void: p.jumping = false,
		"ysp": func(p: Player) -> void: p.ysp = -0x301,
		"herido": func(p: Player) -> void: p.hurt = true,
		"muerto": func(p: Player) -> void: p.dead = true,
		"ahogo": func(p: Player) -> void: p.drowning = true,
		"bloqueado": func(p: Player) -> void: p.control_locked = true,
	}
	for who: int in WHO:
		var p := _player(who)
		for key: String in cases:
			PlayerHealth.respawn(p, 200, 200)
			p.control_locked = false
			_in_jump(p)
			(cases[key] as Callable).call(p)
			_press_super(p)
			if p.super_form.active:
				return _done(p, "personaje %d: se transformó sin %s" % [who, key])
		PlayerHealth.respawn(p, 200, 200)
		p.control_locked = false
		_in_jump(p)
		# El botón de saltar no es el de Super.
		(p.input_source as Pad).state.jump_pressed = true
		p.step()
		if p.super_form.active:
			return _done(p, "personaje %d: se transformó con el salto" % who)
		_in_jump(p)
		p.ysp = -0x300
		_press_super(p)
		if not p.super_form.active:
			return _done(p, "personaje %d: no se transformó con 50 anillos y ysp -3 px" % who)
		p.free()
	return true


func test_b_espera() -> Variant:
	for who: int in WHO:
		var p := _player(who)
		var seen: Array[String] = []
		p.super_form.transform_started.connect(func() -> void: seen.append("start"))
		p.super_form.transform_finished.connect(func() -> void: seen.append("end"))
		_in_jump(p)
		p.xsp = 0x200
		p.ysp = 0x100
		var at := Vector2i(p.x_sub, p.y_sub)
		var ticks: int = EXPECTED[who][7]
		var pad := p.input_source as Pad
		pad.state.super_pressed = true
		pad.state.right = true
		for i in ticks:
			p.step()
			if Vector2i(p.x_sub, p.y_sub) != at or p.xsp != 0x200 or p.ysp != 0x100:
				return _done(p, "personaje %d: se movió en el tick %d de la espera" % [who, i + 1])
			var expected: Array[String] = ["start"]
			if i == ticks - 1:
				expected.append("end")
			if seen != expected:
				return _done(p, "personaje %d: señales %s en el tick %d" % [who, str(seen), i + 1])
		p.step()
		if p.y_sub == at.y:
			return _done(p, "personaje %d: siguió quieto tras %d ticks" % [who, ticks])
		p.free()
	return true


func test_c_topes_en_tierra_aire_y_agua() -> Variant:
	for who: int in WHO:
		var p := _transformed(who)
		var pad := p.input_source as Pad
		var v: Array = EXPECTED[who]
		for water in 2:
			var top: int = v[water * 3]
			var acc: int = v[water * 3 + 1]
			var dec: int = v[water * 3 + 2]
			var tag := "personaje %d agua %d" % [who, water]
			p.underwater = water == 1
			# Las zapatillas no cambian nada.
			p.speed_shoes = water == 0
			p.speedshoes_time = 1000
			_on_floor(p)
			pad.state = InputState.make(false, true)
			p.step()
			if p.gsp != acc:
				return _done(p, "%s: aceleración %d" % [tag, p.gsp])
			for i in 100:
				p.step()
			if p.gsp != top:
				return _done(p, "%s: tope %d" % [tag, p.gsp])
			pad.state = InputState.make()
			p.step()
			if p.gsp != top - acc:
				return _done(p, "%s: fricción %d" % [tag, top - p.gsp])
			p.gsp = top
			pad.state = InputState.make(true)
			p.step()
			if p.gsp != top - dec:
				return _done(p, "%s: freno %d" % [tag, top - p.gsp])
			_on_floor(p)
			PlayerRoll.start_rolling(p)
			p.gsp = 0x300
			pad.state = InputState.make()
			p.step()
			var rf := C.ROLL_FRICTION if water == 0 else C.UW_ROLL_FRICTION
			if p.gsp != 0x300 - rf:
				return _done(p, "%s: fricción rodando %d" % [tag, 0x300 - p.gsp])
			_on_floor(p)
			p.set_pixel_position(200, 200)
			p.grounded = false
			pad.state = InputState.make(false, true)
			p.step()
			if p.xsp != acc * 2:
				return _done(p, "%s: aceleración en el aire %d" % [tag, p.xsp])
		p.free()
	return true


func test_d_salto() -> Variant:
	for who: int in WHO:
		var p := _transformed(who)
		var pad := p.input_source as Pad
		for water in 2:
			p.underwater = water == 1
			_on_floor(p)
			pad.state = InputState.make(false, false, false, false, true, true)
			p.step()
			var expected: int = p.character.uw_jump_force if water == 1 else EXPECTED[who][6]
			if p.ysp != -expected or (who == C.CHARACTER_SONIC and water == 1 and expected != 0x380):
				return _done(p, "personaje %d agua %d: salto %d" % [who, water, -p.ysp])
		p.free()
	return true


func test_e_anillos_y_vuelta() -> Variant:
	for who: int in WHO:
		var p := _transformed(who)
		var back: Array[int] = [0]
		p.super_form.reverted.connect(func() -> void: back[0] += 1)
		# La espera ya corrió: el primer anillo se gasta en el tick 60.
		for i in 59 - EXPECTED[who][7]:
			p.step()
		if p.rings != 50:
			return _done(p, "personaje %d: %d anillos en el tick 59" % [who, p.rings])
		p.step()
		if p.rings != 49:
			return _done(p, "personaje %d: %d anillos en el tick 60" % [who, p.rings])
		p.rings += 1
		_on_floor(p)
		for i in 60:
			p.step()
		if p.rings != 49:
			return _done(p, "personaje %d: %d anillos tras recoger uno" % [who, p.rings])
		p.rings = 1
		for i in 59:
			p.step()
		if not p.super_form.active:
			return _done(p, "personaje %d: volvió antes de gastar el último" % who)
		p.step()
		if p.super_form.active or p.rings != 0 or back[0] != 1:
			return _done(p, "personaje %d: sin anillos no volvió (%d, señales %d)" % [who, p.rings, back[0]])
		if PlayerSpeeds.top_speed(p) != 1536 or PlayerSpeeds.accel(p) != 12:
			return _done(p, "personaje %d: no recuperó los valores normales" % who)
		p.underwater = true
		if PlayerSpeeds.top_speed(p) != 768 or PlayerSpeeds.accel(p) != 6:
			return _done(p, "personaje %d: no recuperó los valores del agua" % who)
		p.free()
	return true


func test_f_dano_muerte_y_escudo() -> Variant:
	for who: int in WHO:
		var p := _transformed(who)
		p.shield = PlayerHealth.SHIELD_FIRE
		if PlayerHealth.touch_chk_hurt(p, 0, null) or PlayerHealth.touch_chk_hurt2(p, 0, null):
			return _done(p, "personaje %d: lo hirieron" % who)
		PlayerHealth.hurt(p, 0, null)
		if p.hurt or p.shield != PlayerHealth.SHIELD_FIRE or p.rings != 50:
			return _done(p, "personaje %d: el golpe quitó algo" % who)
		(p.input_source as Pad).state.jump_pressed = true
		p.step()
		# Knuckles planea con esa pulsación: su xsp no dice nada del escudo.
		if p.shield_move != 0 or (who == C.CHARACTER_SONIC and p.xsp != 0):
			return _done(p, "personaje %d: actuó el escudo" % who)
		PlayerHealth.kill(p)
		if p.super_form.active or not p.dead:
			return _done(p, "personaje %d: al morir siguió en Super" % who)
		PlayerHealth.respawn(p, 200, 200)
		_in_jump(p)
		_press_super(p)
		PlayerWater.drown(p)
		p.step()
		if p.super_form.active:
			return _done(p, "personaje %d: ahogándose siguió en Super" % who)
		p.free()
	return true


func test_g_enemigos_y_jefes() -> Variant:
	for who: int in WHO:
		var p := _transformed(who)
		_on_floor(p)
		var bug := Motobug.create(1, "bug", p.pixel_x(), p.pixel_y())
		if not bug.touch(p, null) or not bug.dead:
			return _done(p, "personaje %d: no venció al badnik andando" % who)
		var star := Asteron.create(2, "star", p.pixel_x(), p.pixel_y())
		star.touch(p, null)
		if p.hurt or p.rings != 50:
			return _done(p, "personaje %d: el asteron lo hirió" % who)
		if not Badnik.player_attacks(p) or not BossCombat.is_super(p) or not BossCombat.is_attacking(p):
			return _done(p, "personaje %d: no ataca al contacto" % who)
		p.super_form.revert()
		if Badnik.player_attacks(p) or BossCombat.is_super(p):
			return _done(p, "personaje %d: sigue atacando tras volver" % who)
		p.free()
	return true


func test_h_nivel_esmeraldas_y_fin_de_acto() -> Variant:
	for who: int in WHO:
		for emeralds: int in [6, 7]:
			var lv: Level = LEVEL_SCENE.instantiate()
			lv.load_map(_map())
			lv.save_state.emeralds = emeralds
			var pad := Pad.new()
			var p := lv.add_player(pad, 200, 200, who)
			_in_jump(p)
			p.super_allowed = false
			pad.state.super_pressed = true
			lv.tick()
			var error := ""
			if p.super_form.active != (emeralds == 7):
				error = "personaje %d con %d esmeraldas: Super=%s" % [who, emeralds, p.super_form.active]
			lv.act_end = ActEnd.create(C.FRAME_FINAL_FALL_1)
			lv.act_end.finished = 1
			lv.tick()
			if error == "" and p.super_form.active:
				error = "personaje %d: siguió en Super al terminar el acto" % who
			lv.free()
			if error != "":
				return error
	return true


func test_i_replay_y_entrada() -> Variant:
	var mask := ReplayFile.mask_of(InputState.make(false, false, false, false, false, false, false, true))
	if mask != 256 or not ReplayFile.state_of(256 | 2).super_pressed or ReplayFile.state_of(127).super_pressed:
		return "bit de Super: máscara %d" % mask
	var text := "SXR 1\nframe 9\nrng_seed 1\nscreen 320 224\ngodot x\nticks 1\nbody\n%d 1\nchecks\nhash 0\npos 0 0\nend\n"
	var file := ReplayFile.new()
	if not file.from_text(text % 258) or not file.frames[0].super_pressed or file.to_text() != text % 258:
		return "el replay no guarda el botón Super: %s" % file.error_message

	var human := HumanInput.new()
	human.action_super = &"test_a467_super"
	if human.poll().super_pressed:
		return "sin la acción hay pulsación"
	InputMap.add_action(human.action_super)
	Input.action_press(human.action_super)
	var first := human.poll().super_pressed
	var second := human.poll().super_pressed
	Input.action_release(human.action_super)
	InputMap.erase_action(human.action_super)
	return true if first and not second else "flanco: %s, %s" % [first, second]
