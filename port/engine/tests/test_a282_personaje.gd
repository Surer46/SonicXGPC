extends RefCounted
## A282: el jugador tiene un personaje (CharacterMoves) que interviene en puntos
## concretos del tick.

const H := preload("res://engine/tests/helpers.gd")


## Personaje de prueba: solo anota las llamadas.
class Spy extends CharacterMoves:
	var calls := {}
	var air_result := CharacterMoves.AirStep.CONTINUE

	func _count(point: String) -> void:
		calls[point] = int(calls.get(point, 0)) + 1

	func of(point: String) -> int:
		return int(calls.get(point, 0))

	func air_begin(_p: Player, _input: InputState) -> CharacterMoves.AirStep:
		_count("air_begin")
		return air_result

	func air_action(_p: Player, _input: InputState) -> void:
		_count("air_action")

	func land(_p: Player) -> void:
		_count("land")

	func rebound_before_move(_p: Player) -> void:
		_count("before")

	func rebound_after_move(_p: Player) -> void:
		_count("after")

	func cancel_lost_states(_p: Player) -> void:
		_count("lost")

	func cancel() -> void:
		_count("cancel")

	func reset(_p: Player) -> void:
		_count("reset")


## Salto, caída con una segunda pulsación en el tick 20.
static func _double_press() -> ReplayInput:
	var r := H.jump_input(10, 19)
	r.add(InputState.make(false, false, false, false, true, true), 1)
	r.add(InputState.make(), 100)
	return r


static func _player(source: InputSource, moves: CharacterMoves, map := H.flat_floor_map()) -> Player:
	var p := H.make_player(map, source)
	p.character = moves
	return p


static func _run(p: Player, ticks: int) -> void:
	for i in ticks:
		p.step()


func test_a_puntos_del_tick() -> Variant:
	var s := Spy.new()
	var p := _player(_double_press(), s)
	_run(p, 1)   # salta: termina el paso en el suelo, sin paso en el aire
	var first := [s.of("air_begin"), s.of("air_action"), s.of("land")]
	_run(p, 18)
	var held := [s.of("air_begin"), s.of("air_action")]
	_run(p, 1)
	var pressed := s.of("air_action")
	_run(p, 80)
	var got := [first, held, pressed, s.of("air_action"), s.of("land"), p.grounded,
			s.of("before"), s.of("after"), s.of("lost")]
	p.free()
	var want := [[0, 0, 0], [18, 0], 1, 1, 1, true, 100, 100, 100]
	return true if got == want else "llamadas %s, esperado %s" % [got, want]


func test_b_el_personaje_se_queda_con_el_tick_o_quita_la_accion() -> Variant:
	var taken := Spy.new()
	taken.air_result = CharacterMoves.AirStep.TAKEN
	var p := _player(_double_press(), taken)
	_run(p, 1)
	var y0 := p.y_sub
	_run(p, 30)
	var frozen := p.y_sub == y0
	p.free()
	var leapt := Spy.new()
	leapt.air_result = CharacterMoves.AirStep.LEAPT
	var q := _player(_double_press(), leapt)
	_run(q, 1)
	var y1 := q.y_sub
	_run(q, 30)
	var moved := q.y_sub != y1
	q.free()
	var got := [frozen, taken.of("air_action"), moved, leapt.of("air_action")]
	var want := [true, 0, true, 0]
	return true if got == want else "%s, esperado %s" % [got, want]


func test_c_cancelar_y_reiniciar() -> Variant:
	var s := Spy.new()
	var p := _player(ReplayInput.new(), s)
	p.cancel_shield_move()
	var direct := s.of("cancel")
	p.shield = PlayerHealth.SHIELD_FIRE
	var changed := s.of("cancel")
	p.reset_abilities()
	var reset := s.of("reset")
	p.grab_hang(RotateWheel.create(0, Vector2i(64, 100)), 0)
	var got := [direct, changed, reset, s.of("reset")]
	p.free()
	var want := [1, 2, 1, 2]
	return true if got == want else "%s, esperado %s" % [got, want]


func test_d_sin_sobrescribir_anda_salta_y_rueda() -> Variant:
	var input := H.hold(true, false, 60)
	input.add(InputState.make(false, false, false, true), 2)
	input.add(InputState.make(), 100)
	var p := _player(input, CharacterMoves.new())
	_run(p, 60)
	var walked := p.pixel_x() > 64
	_run(p, 1)
	var rolled := p.rolling
	p.free()
	var q := _player(H.jump_input(10, 100), CharacterMoves.new())
	_run(q, 10)
	var jumped := not q.grounded and q.pixel_y() < 140
	_run(q, 90)
	var got := [walked, rolled, jumped, q.grounded]
	q.free()
	return true if got == [true, true, true, true] else "andar, rodar, saltar, caer: %s" % [got]


## Salta hacia una pared (x = 96) y vuelve a pulsar salto pegado a ella.
static func _wall_case(moves: CharacterMoves) -> bool:
	var map := H.flat_floor_map()
	map.fill_rect(6, 0, 1, 10, map.add_tile(TileCollision.make_full()))
	var r := H.jump_input(28, 29, true)
	r.add(InputState.make(false, true, false, false, true, true), 1)
	var p := _player(r, moves, map)
	_run(p, 30)
	var stuck := p.character.pose() == CharacterMoves.Pose.WALL_GRAB
	p.free()
	return stuck


static func _shield_case(moves: CharacterMoves) -> int:
	var p := _player(_double_press(), moves)
	p.shield = PlayerHealth.SHIELD_FIRE
	_run(p, 20)
	var move := p.shield_move
	p.free()
	return move


func test_e_sin_sobrescribir_no_hay_salto_de_pared_ni_escudo() -> Variant:
	# El primer valor de cada par (Sonic) demuestra que el caso llega.
	var got := [_wall_case(SonicMoves.new()), _wall_case(CharacterMoves.new()),
			_shield_case(SonicMoves.new()), _shield_case(CharacterMoves.new())]
	var want := [true, false, int(PlayerShieldMoves.Move.FIRE), 0]
	return true if got == want else "%s, esperado %s" % [got, want]


func test_f_cada_jugador_su_personaje() -> Variant:
	var a := H.make_player(H.flat_floor_map(), ReplayInput.new())
	var b := H.make_player(H.flat_floor_map(), ReplayInput.new())
	var ok := a.character is SonicMoves and b.character is SonicMoves \
			and a.character != b.character and a._shield_moves != b._shield_moves
	a.free()
	b.free()
	return true if ok else "personaje compartido o distinto de SonicMoves"
