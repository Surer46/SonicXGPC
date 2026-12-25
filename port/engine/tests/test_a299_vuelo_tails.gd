extends RefCounted
## A299: Tails vuela y nada como en Sonic 3. Las cifras van escritas a mano, en
## subpíxeles por tick, para que un cambio de constante también falle.

const H := preload("res://engine/tests/helpers.gd")
const C = preload("res://engine/physics_constants.gd")


## Entrada gobernada por la prueba: press vale para un solo tick.
class Pad:
	extends InputSource
	var press := false

	func poll() -> InputState:
		var s := InputState.make(false, false, false, false, press, press)
		press = false
		return s


## Jugador en el aire de un salto, hecho bola, en un mapa sin suelo.
static func _jumping(moves: CharacterMoves = TailsMoves.new()) -> Player:
	var p := H.make_player(LevelCollisionMap.create(128, 2000), Pad.new())
	p.character = moves
	p.set_pixel_position(1000, 1000)
	p.grounded = false
	p.jumping = true
	p.rolling = true
	p.set_roll_radii()
	return p


static func _press(p: Player) -> void:
	(p.input_source as Pad).press = true
	p.step()


static func _flying() -> Player:
	var p := _jumping()
	_press(p)
	return p


static func _flight(p: Player) -> TailsFlight:
	return (p.character as TailsMoves).flight


static func _result(got: Array, want: Array) -> Variant:
	return true if got == want else "obtenido %s, esperado %s" % [str(got), str(want)]


## Sale de bola con los radios de pie (sube 1 px) y ese tick aún cae normal.
func test_empieza_al_pulsar() -> Variant:
	var p := _jumping()
	var y := p.y_sub
	_press(p)
	var got := [_flight(p).active, _flight(p).ticks_left, p.rolling, p.height_radius,
			p.width_radius, p.ysp, p.y_sub - y, p.character.pose()]
	p.free()
	return _result(got, [true, 480, false, 15, 9, 56, -256, CharacterMoves.Pose.FLY])


func test_condiciones_para_empezar() -> Variant:
	var got := []
	# [jumping, ysp, bajo el agua]
	for c: Array in [[false, 0, false], [true, -1025, false], [true, -1024, false],
			[true, -513, true], [true, -512, true]]:
		var p := _jumping()
		p.jumping = c[0]
		p.ysp = c[1]
		p.underwater = c[2]
		(p.input_source as Pad).press = true
		p.step()
		got.append(_flight(p).active)
		p.free()
	var q := _jumping()
	q.step()   # sin pulsación
	got.append(_flight(q).active)
	q.free()
	return _result(got, [false, false, true, false, true, false])


## Gravedad 8: la ysp cambia antes de moverse.
func test_caida_tick_a_tick() -> Variant:
	var p := _flying()
	var got := []
	var y := p.y_sub
	for i in 4:
		p.step()
		got.append([p.ysp, p.y_sub - y])
		y = p.y_sub
	p.free()
	return _result(got, [[64, 64], [72, 72], [80, 80], [88, 88]])


func test_impulso_hasta_el_limite_de_subida() -> Variant:
	var p := _flying()
	p.ysp = 100
	_press(p)
	var got := [p.ysp]
	var y := p.y_sub
	for i in 14:
		p.step()
		got.append(p.ysp)
	var moved := p.y_sub - y
	p.free()
	var want := [108, 76, 44, 12, -20, -52, -84, -116, -148, -180, -212, -244, -276,
			-276, -268]
	var sum := 0
	for i in range(1, want.size()):
		sum += want[i]
	return _result([got, moved], [want, sum])


func test_impulso_dura_30_ticks() -> Variant:
	var p := _flying()
	p.ysp = 2000
	_press(p)
	var got := [p.ysp]
	for i in 30:
		p.step()
	got.append(p.ysp)
	p.step()
	got.append(p.ysp)
	p.free()
	return _result(got, [2008, 2008 - 30 * 32, 2008 - 30 * 32 + 8])


func test_no_impulsa_si_sube_mas_de_256() -> Variant:
	var got := []
	for start: int in [-257, -256]:
		var p := _flying()
		p.ysp = start
		_press(p)
		p.step()
		got.append(p.ysp)
		p.free()
	return _result(got, [-241, -280])


func test_cansancio_exacto() -> Variant:
	var p := _flying()
	for i in 479:
		p.step()
	var before := [_flight(p).ticks_left, p.character.pose()]
	p.step()
	var after := [_flight(p).ticks_left, p.character.pose()]
	p.ysp = 100
	_press(p)
	p.step()
	var got := [before, after, p.ysp, _flight(p).active]
	p.free()
	return _result(got, [[1, CharacterMoves.Pose.FLY], [0, CharacterMoves.Pose.FLY_TIRED],
			116, true])


func test_techo_de_la_camara() -> Variant:
	var got := []
	# [camera_top, y en píxeles, ysp]
	for c: Array in [[0, 16, -100], [0, 17, -100], [500, 516, -100], [500, 516, 100]]:
		var p := _flying()
		p.camera_top = c[0]
		p.set_pixel_position(1000, c[1])
		p.ysp = c[2]
		p.step()
		got.append(p.ysp)
		p.free()
	return _result(got, [0, -92, 0, 108])


## Misma física bajo el agua; cambian la pose y el sonido.
func test_nadar() -> Variant:
	var p := _flying()
	var heard := []
	var stopped := []
	p.sound_requested.connect(func(n: String) -> void: heard.append(n))
	p.sound_stopped.connect(func(n: String) -> void: stopped.append(n))
	for i in 20:
		p.step()
	heard.clear()
	stopped.clear()
	p.underwater = true
	p.ysp = 100
	_press(p)
	var got := [p.ysp]
	for i in 40:
		p.step()
		if i == 0:
			got.append(p.ysp)
	got.append_array([p.character.pose(), heard, stopped, p.character.rising()])
	_flight(p).ticks_left = 1
	p.step()
	got.append(p.character.pose())
	p.free()
	return _result(got, [108, 76, CharacterMoves.Pose.SWIM, [], ["Sound_TailsFly"], true,
			CharacterMoves.Pose.SWIM_TIRED])


func test_sonidos_cada_16_ticks() -> Variant:
	var p := _flying()
	var heard := []
	p.sound_requested.connect(func(n: String) -> void: heard.append([p.frame_count % 16, n]))
	for i in 32:
		p.step()
	var got := [heard.duplicate()]
	heard.clear()
	var stopped := []
	p.sound_stopped.connect(func(n: String) -> void: stopped.append(n))
	_flight(p).ticks_left = 1
	for i in 16:
		p.step()
	got.append_array([heard.duplicate(), stopped.has("Sound_TailsFly")])
	stopped.clear()
	p.reset_on_floor()
	got.append(stopped)
	p.free()
	var fly := [8, "Sound_TailsFly"]
	return _result(got, [[fly, fly], [[8, "Sound_TailsFlyTired"]], true,
			["Sound_TailsFlyTired"]])


func test_cada_forma_de_terminar() -> Variant:
	var endings := {
		"suelo": func(p: Player) -> void: p.reset_on_floor(),
		"daño": func(p: Player) -> void:
			p.rings = 1
			PlayerHealth.hurt(p, 0, null),
		"muerte": func(p: Player) -> void: PlayerHealth.kill(p),
		"ahogo": func(p: Player) -> void: PlayerWater.drown(p),
		"resorte": func(p: Player) -> void: p.cancel_shield_move(),
		"rampa": func(p: Player) -> void:
			p.ramp = CorkscrewRamp.new()
			p.step(),
		"barra": func(p: Player) -> void:
			p.grab_hang(RotateWheel.create(0, Vector2i(64, 100)), 0),
		"túnel": func(p: Player) -> void:
			p.enter_roll_tunnel()
			p.step(),
		"objeto": func(p: Player) -> void:
			p.on_object = true
			p.step(),
	}
	var errors := []
	for name: String in endings:
		var p := _flying()
		var stopped := []
		for i in 20:
			p.step()
		p.sound_stopped.connect(func(n: String) -> void: stopped.append(n))
		(endings[name] as Callable).call(p)
		if _flight(p).active or not stopped.has("Sound_TailsFly"):
			errors.append(name)
		p.free()
	return true if errors.is_empty() else "no terminan bien: %s" % str(errors)


func test_cambiar_de_escudo_no_termina() -> Variant:
	var p := _flying()
	p.shield = PlayerHealth.SHIELD_NORMAL
	var got := [_flight(p).active]
	p.free()
	return _result(got, [true])


## Al aterrizar se recarga; tras un resorte no se vuela hasta aterrizar.
func test_recarga_y_resorte() -> Variant:
	var p := _flying()
	for i in 100:
		p.step()
	p.cancel_shield_move()
	_press(p)
	var got := [_flight(p).active]
	p.reset_on_floor()
	p.grounded = false
	p.jumping = true
	p.ysp = 0
	_press(p)
	got.append_array([_flight(p).active, _flight(p).ticks_left])
	p.free()
	return _result(got, [false, true, 480])


func test_aterriza_en_el_suelo_del_mapa() -> Variant:
	var p := _jumping()
	p.collision_map = H.flat_floor_map()
	p.set_pixel_position(64, 100)
	_press(p)
	for i in 120:
		p.step()
	var got := [p.grounded, _flight(p).active, p.jumping, p.pixel_y()]
	p.free()
	return _result(got, [true, false, false, 160 - 15 - 1])


func test_dos_jugadores_separados() -> Variant:
	var a := _flying()
	var b := _jumping()
	for i in 10:
		a.step()
	_press(b)
	a.reset_on_floor()
	var got := [_flight(a).active, _flight(b).active, _flight(b).ticks_left]
	a.free()
	b.free()
	return _result(got, [false, true, 480])


func test_sonic_no_vuela() -> Variant:
	var p := _jumping(SonicMoves.new())
	_press(p)
	p.step()
	var got := [p.ysp, p.character.pose(), p.character.rising(), p.rolling]
	p.free()
	return _result(got, [112, CharacterMoves.Pose.NONE, false, true])
