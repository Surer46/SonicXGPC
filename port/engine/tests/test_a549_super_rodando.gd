extends RefCounted
## A549: las Super Formas ruedan con el mismo freno que la forma normal
## (Sonic 3 & Knuckles): ROLL_FRICTION (6) en vez de la mitad de la
## aceleración (24 fuera del agua, 12 bajo ella).

const C = preload("res://engine/physics_constants.gd")
const H = preload("res://engine/tests/helpers.gd")

const WHO := [C.CHARACTER_SONIC, C.CHARACTER_TAILS, C.CHARACTER_KNUCKLES]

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


static func _player(who: int, es_super: bool) -> Player:
	var p: Player = H.make_player(_map(), Pad.new())
	p.character = CharacterFactory.create(who)
	p.set_stand_radii()
	p.set_pixel_position(200, 80 * 16 - p.height_radius - 1)
	p.grounded = true
	p.jumping = false
	p.rolling = false
	p.ground_angle = 0
	p.gsp = 0
	p.xsp = 0
	p.ysp = 0
	if es_super:
		p.super_form.active = true
		p.super_form.transform_ticks = 0
	return p


static func _done(p: Player, error: String) -> Variant:
	p.free()
	return true if error == "" else error


## roll_friction es igual en normal y en Super, fuera y bajo el agua.
func test_a_roll_friction_igual_normal_y_super() -> Variant:
	for who: int in WHO:
		for water in 2:
			var pn := _player(who, false)
			var ps := _player(who, true)
			pn.underwater = water == 1
			ps.underwater = water == 1
			var esperado := C.UW_ROLL_FRICTION if water == 1 else C.ROLL_FRICTION
			var real_normal := PlayerSpeeds.roll_friction(pn)
			var real_super := PlayerSpeeds.roll_friction(ps)
			if real_normal != esperado:
				return _done(pn, "%s agua %d: normal %d, esperado %d" % [who, water, real_normal, esperado])
			if real_super != esperado:
				return _done(ps, "%s agua %d: Super %d, esperado %d" % [who, water, real_super, esperado])
			pn.free()
			ps.free()
	return true


## Con zapatillas y sin Super es ROLL_FRICTION, igual que sin zapatillas.
func test_b_zapatillas_sin_super() -> Variant:
	for who: int in WHO:
		var p := _player(who, false)
		p.speed_shoes = true
		p.speedshoes_time = 1000
		var real := PlayerSpeeds.roll_friction(p)
		if real != C.ROLL_FRICTION:
			return _done(p, "%s: zapatillas %d, esperado %d" % [who, real, C.ROLL_FRICTION])
		p.free()
	return true


## Rodando 60 ticks en llano desde 0xC00 sin pulsar nada, Super acaba con la
## misma gsp que Sonic normal (la prueba falla con el código de antes).
func test_c_rodando_60_ticks_mismo_gsp() -> Variant:
	var pn := _player(C.CHARACTER_SONIC, false)
	var ps := _player(C.CHARACTER_SONIC, true)
	PlayerRoll.start_rolling(pn)
	PlayerRoll.start_rolling(ps)
	pn.gsp = 0xC00
	ps.gsp = 0xC00
	for i in 60:
		pn.step()
		ps.step()
	if pn.gsp != ps.gsp:
		return _done(pn, "Super %d != normal %d tras 60 ticks rodando" % [ps.gsp, pn.gsp])
	pn.free()
	ps.free()
	return true


## Rodando 60 ticks en llano desde 0xC00 sin pulsar nada, con zapatillas y sin
## ellas acaba con la misma gsp (la fricción de rodar ya no depende de ellas).
func test_e_rodando_60_ticks_zapatillas_mismo_gsp() -> Variant:
	var psin := _player(C.CHARACTER_SONIC, false)
	var pcon := _player(C.CHARACTER_SONIC, false)
	PlayerRoll.start_rolling(psin)
	PlayerRoll.start_rolling(pcon)
	pcon.speed_shoes = true
	pcon.speedshoes_time = 1000
	psin.gsp = 0xC00
	pcon.gsp = 0xC00
	for i in 60:
		psin.step()
		pcon.step()
	if psin.gsp != pcon.gsp:
		return _done(psin, "sin zapatillas %d != con zapatillas %d tras 60 ticks rodando" % [psin.gsp, pcon.gsp])
	psin.free()
	pcon.free()
	return true


## accel, top_speed, decel, friction_value y air_accel de Super no cambian.
func test_d_valores_super_sin_cambiar() -> Variant:
	var p := _player(C.CHARACTER_SONIC, true)
	var checks := [
		["accel", PlayerSpeeds.accel(p), 0x30],
		["top_speed", PlayerSpeeds.top_speed(p), 0xA00],
		["decel", PlayerSpeeds.decel(p), 0x100],
		["friction_value", PlayerSpeeds.friction_value(p), 0x30],
		["air_accel", PlayerSpeeds.air_accel(p), 0x60],
	]
	for c in checks:
		if c[1] != c[2]:
			return _done(p, "Super Sonic %s = %d, esperado %d" % [c[0], c[1], c[2]])
	p.free()
	return true
