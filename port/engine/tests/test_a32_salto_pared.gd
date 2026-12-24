extends RefCounted
## A32: salto de pared con pulsación nueva (decisión de Zuy, 2026-12-08).
## Tanto pegarse a la pared (_try_wall_stick) como saltar desde ella
## (_wall_stuck_step) exigen input.jump_pressed; mantener el botón nunca
## encadena pegarse ni saltar por sí solo.

const H := preload("res://engine/tests/helpers.gd")
const C := preload("res://engine/physics_constants.gd")


static func _is(l: bool, r: bool, jp: bool, jh: bool) -> InputState:
	return InputState.make(l, r, false, false, jp, jh)


## Mapa con suelo en y = 160 y una pared derecha en columnas 20..21 (x 320..351).
static func _wall_map() -> LevelCollisionMap:
	var m := H.flat_floor_map()
	var full := m.add_tile(TileCollision.make_full())
	m.fill_rect(20, 0, 2, 10, full)
	return m


## Pozo de dos paredes enfrentadas para trepar (64x32 celdas = 1024x512 px):
## suelo en y = 448, pared izquierda en x 160..191 (cols 10..11) y pared
## derecha en x 256..287 (cols 16..17). Hueco libre de 64 px (x 192..255).
static func _shaft_map() -> LevelCollisionMap:
	var m := LevelCollisionMap.create(64, 32)
	var full := m.add_tile(TileCollision.make_full())
	m.fill_rect(0, 28, 64, 4, full)
	m.fill_rect(10, 0, 2, 28, full)
	m.fill_rect(16, 0, 2, 28, full)
	return m


# a) Saltar hacia una pared manteniendo el salto todo el tiempo: Sonic llega a
# la pared pero NO se pega en ningún tick.
func test_a_saltar_manteniendo_no_se_pega() -> Variant:
	var r := ReplayInput.new()
	r.add(_is(false, true, true, true), 1)
	r.add(_is(false, true, false, true), 45)
	var p := H.make_player(_wall_map(), r)
	p.set_pixel_position(296, 140)
	var ever_stuck := false
	var max_x := p.pixel_x()
	for i in 46:
		p.step()
		if p.character.wall_jump.stuck:
			ever_stuck = true
		if p.pixel_x() > max_x:
			max_x = p.pixel_x()
	p.free()
	if max_x < 308:
		return "no llegó a la pared: max_x = %d" % max_x
	return true if not ever_stuck else "se pegó manteniendo el salto desde el salto inicial"


# b) Saltar hacia la pared, soltar el salto en el aire y volver a pulsar al
# tocar la pared: se pega (wall_stuck = true, contador = 30, velocidades = 0).
func test_b_soltar_y_pulsar_al_tocar_se_pega() -> Variant:
	var r := ReplayInput.new()
	r.add(_is(false, true, true, true), 1)     # tick 1: salta hacia la derecha
	r.add(_is(false, true, false, false), 19)  # ticks 2..20: suelta salto, llega a la pared
	r.add(_is(false, true, true, true), 1)     # tick 21: nueva pulsación tocando la pared
	var p := H.make_player(_wall_map(), r)
	p.set_pixel_position(296, 140)
	var stuck_before := false
	for i in 20:
		p.step()
		if p.character.wall_jump.stuck:
			stuck_before = true
	p.step()
	var got := [stuck_before, p.character.wall_jump.stuck, p.character.wall_jump.counter, p.character.wall_jump.side, p.xsp, p.ysp]
	p.free()
	var want := [false, true, C.WALLJUMP_STICK_TICKS, 1, 0, 0]
	return true if got == want else "%s; esperado %s" % [str(got), str(want)]


# c) Pegado a la pared, pulsar de nuevo dentro de la ventana (1..28): salta
# desde la pared con velocidad de salto de pared.
func test_c_pegado_pulsar_de_nuevo_salta() -> Variant:
	var r := ReplayInput.new()
	r.add(_is(false, false, true, true), 1)    # tick 1: se pega (contador = 30)
	r.add(_is(false, false, false, false), 2)  # ticks 2..3: contador 30 -> 29 -> 28
	r.add(_is(false, false, true, true), 1)    # tick 4: pulsación nueva con contador 28
	var p := H.make_air_player(_wall_map(), r, 309 << 8, 100 << 8, 0, 0)
	var sounds: Array[String] = []
	p.sound_requested.connect(func(n: String) -> void: sounds.append(n))
	for i in 4:
		p.step()
	var got := [p.character.wall_jump.stuck, p.xsp, p.ysp, p.jumping, sounds.count(C.WALLJUMP_LEAP_SOUND)]
	p.free()
	var want := [false, -C.WALLJUMP_LEAP_XSP, C.WALLJUMP_LEAP_YSP + C.GRAVITY, true, 1]
	return true if got == want else "%s; esperado %s" % [str(got), str(want)]


# d) Pegado a la pared, mantener el salto sin volver a pulsar: nunca salta,
# resbala 1 px/tick durante 29 ticks y cae al agotarse el contador (tick 31).
func test_d_pegado_mantener_no_salta_resbala_y_cae() -> Variant:
	var r := ReplayInput.new()
	r.add(_is(false, false, true, true), 1)    # tick 1: se pega
	r.add(_is(false, false, false, true), 30)  # ticks 2..31: mantiene salto sin volver a pulsar
	var p := H.make_air_player(_wall_map(), r, 309 << 8, 100 << 8, 0, 0)
	p.step()
	if not p.character.wall_jump.stuck or p.character.wall_jump.counter != C.WALLJUMP_STICK_TICKS:
		var m := "tick 1: wall_stuck=%s counter=%d" % [str(p.character.wall_jump.stuck), p.character.wall_jump.counter]
		p.free()
		return m
	for i in 29:
		p.step()
		if not p.character.wall_jump.stuck or p.xsp != 0 or p.ysp != 0:
			var m := "tick %d: se soltó o saltó antes de tiempo (wall_stuck=%s xsp=%d ysp=%d)" % [
				i + 2, str(p.character.wall_jump.stuck), p.xsp, p.ysp]
			p.free()
			return m
	var before_fall := [p.character.wall_jump.stuck, p.character.wall_jump.counter, p.y_sub]
	p.step()
	var after_fall := [p.character.wall_jump.stuck, p.character.wall_jump.counter, p.xsp, p.ysp, p.jumping]
	p.free()
	if before_fall != [true, 1, 129 << 8]:
		return "tick 30: %s; esperado [true, 1, 33024]" % str(before_fall)
	var want_after := [false, 0, 0, C.GRAVITY, false]
	return true if after_fall == want_after else "tick 31: %s; esperado %s" % [str(after_fall), str(want_after)]


# e) Trepar encadenando entre dos paredes enfrentadas: pulsar, soltar y volver
# a pulsar en cada pared para subir alternando derecha e izquierda.
func test_e_trepar_encadenando_dos_paredes() -> Variant:
	var r := ReplayInput.new()
	# Salto inicial desde el suelo hacia la pared derecha (x = 232 -> x = 243 en tick 18).
	r.add(_is(false, true, true, true), 1)
	r.add(_is(false, true, false, false), 17)
	# Pared derecha #1: pegar, esperar ventana (2 ticks), saltar a la izquierda.
	r.add(_is(false, false, true, true), 1)
	r.add(_is(false, false, false, false), 2)
	r.add(_is(true, false, true, true), 1)
	# Vuelo derecha -> izquierda (13 ticks) sin salto, guiando a la izquierda.
	r.add(_is(true, false, false, false), 13)
	# Pared izquierda #1: pegar, esperar ventana (2 ticks), saltar a la derecha.
	r.add(_is(false, false, true, true), 1)
	r.add(_is(false, false, false, false), 2)
	r.add(_is(false, true, true, true), 1)
	# Vuelo izquierda -> derecha (13 ticks) sin salto, guiando a la derecha.
	r.add(_is(false, true, false, false), 13)
	# Pared derecha #2: pegar, esperar ventana (2 ticks), saltar a la izquierda.
	r.add(_is(false, false, true, true), 1)
	r.add(_is(false, false, false, false), 2)
	r.add(_is(true, false, true, true), 1)
	# Vuelo derecha -> izquierda (13 ticks) sin salto, guiando a la izquierda.
	r.add(_is(true, false, false, false), 13)
	# Pared izquierda #2: pegar.
	r.add(_is(false, false, true, true), 1)

	var p := H.make_player(_shaft_map(), r)
	p.set_pixel_position(232, 428)
	var sticks: Array = []
	var was_stuck := false
	for i in 75:
		p.step()
		if p.character.wall_jump.stuck and not was_stuck:
			sticks.append([p.character.wall_jump.side, p.pixel_y()])
		was_stuck = p.character.wall_jump.stuck
	p.free()

	if sticks.size() != 4:
		return "pegados %d (%s); esperado 4" % [sticks.size(), str(sticks)]
	var sides := [sticks[0][0], sticks[1][0], sticks[2][0], sticks[3][0]]
	if sides != [1, -1, 1, -1]:
		return "lados %s; esperado [1, -1, 1, -1]" % str(sides)
	for i in range(1, sticks.size()):
		if sticks[i][1] >= sticks[i - 1][1]:
			return "no subió en el salto %d: %s" % [i, str(sticks)]
	var climb: int = sticks[0][1] - sticks[3][1]
	if climb < 90:
		return "subió solo %d px (%s); esperado >= 90" % [climb, str(sticks)]
	return true
