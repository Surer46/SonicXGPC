extends RefCounted
## A465: vuelo libre de bonus, tick a tick contra la guía
## (docs/eventos/bonus-stages.md, §1.3, §1.4 y §3). Velocidad en centésimas.

## Fase 1: bordes 896..7211 x 482..1372; inicio de stages.json (184, 910).
const AREA := Rect2i(896, 482, 6315, 890)
const START := Vector2i(184, 910)
const ANIM_TICKS := 6
const START_X := 184 * 256
const START_Y := 910 * 256


static func _new_flight() -> BonusFlight:
	return BonusFlight.new(AREA, START, ANIM_TICKS)


static func _past_intro() -> BonusFlight:
	var f := _new_flight()
	for i in 240:
		f.step(InputState.new())
	return f


static func _input(l := false, r := false, d := false, jp := false) -> InputState:
	return InputState.make(l, r, false, d, jp, jp)


func test_intro_sin_control() -> Variant:
	var f := _new_flight()
	var boosts := [0]
	f.boosted.connect(func() -> void: boosts[0] += 1)
	for i in range(1, 241):
		f.step(_input(false, true, true, true))
		if (f.x_sub != START_X + 768 * i or f.y_sub != START_Y or f.speed != 300
				or f.angle_units != 0 or f.anim != BonusFlight.ANIM_FLY or f.too_far):
			return "intro, tick %d: x=%d y=%d v=%d a=%d" % [i, f.x_sub, f.y_sub, f.speed,
					f.angle_units]
	if boosts[0] != 0 or f.position_px() != Vector2i(904, 910) or f.outside_area:
		return "fin de intro: %s acelerones=%d" % [f.position_px(), boosts[0]]
	f.step(_input(false, true))
	if f.angle_degrees() != 3.0:
		return "el control no vuelve en el tick 241: a=%f" % f.angle_degrees()
	return true


func test_giro_a_los_dos_lados() -> Variant:
	for side: int in [1, -1]:
		var f := _past_intro()
		var x := f.x_sub
		var y := f.y_sub
		for i in range(1, 126):
			# Avanza con el ángulo anterior y después gira 3 grados.
			var before := deg_to_rad(float(posmod(side * 3 * (i - 1), 360)))
			x += roundi(cos(before) * 768.0)
			y += roundi(sin(before) * 768.0)
			f.step(_input(side < 0, side > 0))
			var expected := float(posmod(side * 3 * i, 360))
			if f.angle_degrees() != expected or f.x_sub != x or f.y_sub != y:
				return "lado %d, tick %d: a=%f (%f) pos=(%d, %d) esperado (%d, %d)" % [
						side, i, f.angle_degrees(), expected, f.x_sub, f.y_sub, x, y]
	var both := _past_intro()
	both.step(_input(true, true))
	if both.angle_units != 0:
		return "las dos direcciones se anulan: %d" % both.angle_units
	return true


func test_giro_depende_de_la_velocidad() -> Variant:
	# [velocidad, unidades de 1/300 de grado]: 3 -> 3°, 6 -> 4°, 3.95 -> 2 + 3.95/3.
	for pair: Array in [[300, 900], [600, 1200], [200, 800], [395, 995]]:
		var f := _past_intro()
		f.speed = pair[0]
		f.step(_input(false, true))
		if f.angle_units != pair[1]:
			return "v=%d: giro %d, esperado %d" % [pair[0], f.angle_units, pair[1]]
	return true


func test_rumbos_rectos() -> Variant:
	# [grados, dx, dy, horizontal, signo]
	for row: Array in [[0, 768, 0, true, 1], [90, 0, 768, false, 0], [180, -768, 0, true, -1],
			[270, 0, -768, false, 0], [59, 396, 658, true, 1], [60, 384, 665, false, 1],
			[120, -384, 665, false, -1], [121, -396, 658, true, -1],
			[300, 384, -665, false, 1], [301, 396, -658, true, 1]]:
		var f := _past_intro()
		f.angle_units = row[0] * 300
		var from := Vector2i(f.x_sub, f.y_sub)
		f.step(InputState.new())
		var moved := Vector2i(f.x_sub, f.y_sub) - from
		if moved != Vector2i(row[1], row[2]):
			return "a=%d: avanza %s" % [row[0], moved]
		if f.is_heading_horizontal() != row[3] or f.horizontal_sign() != row[4]:
			return "a=%d: horizontal=%s signo=%d" % [row[0], f.is_heading_horizontal(),
					f.horizontal_sign()]
	return true


func test_freno() -> Variant:
	var f := _past_intro()
	var x := f.x_sub
	# Avance del tick i: el de la velocidad del tick anterior, en 1/256.
	var steps := [768, 755, 742, 730, 717]
	for i in range(1, 31):
		f.step(_input(false, false, true))
		var expected := maxi(300 - 5 * i, 200)
		if f.speed != expected:
			return "freno, tick %d: v=%d (%d)" % [i, f.speed, expected]
		if i <= steps.size():
			x += steps[i - 1]
			if f.x_sub != x:
				return "freno, tick %d: x=%d (%d)" % [i, f.x_sub, x]
	f.step(InputState.new())
	if f.speed != 200:
		return "sin abajo la velocidad se queda: %d" % f.speed
	return true


func test_aceleron_y_rozamiento() -> Variant:
	var f := _past_intro()
	var boosts := [0]
	f.boosted.connect(func() -> void: boosts[0] += 1)
	var x := f.x_sub
	f.step(_input(false, false, false, true))
	# 6, y el rozamiento del mismo tick.
	if f.speed != 595 or f.x_sub != x + 768 or boosts[0] != 1:
		return "acelerón: v=%d dx=%d señales=%d" % [f.speed, f.x_sub - x, boosts[0]]
	x = f.x_sub
	f.step(InputState.make(false, false, false, false, false, true))
	if f.speed != 590 or f.x_sub != x + 1523 or boosts[0] != 1:
		return "botón mantenido: v=%d dx=%d" % [f.speed, f.x_sub - x]
	for i in range(3, 61):
		f.step(InputState.new())
		var expected := maxi(600 - 5 * i, 400)
		if f.speed != expected:
			return "rozamiento, tick %d: v=%d (%d)" % [i, f.speed, expected]
	# [velocidad antes, velocidad al acabar el tick]
	for pair: Array in [[400, 595], [395, 690], [390, 685], [200, 495]]:
		f.speed = pair[0]
		f.step(_input(false, false, false, true))
		if f.speed != pair[1]:
			return "acelerón desde %d: %d, esperado %d" % [pair[0], f.speed, pair[1]]
	return true


func test_tope_de_velocidad() -> Variant:
	var f := _past_intro()
	for i in 120:
		f.step(_input(false, false, false, true))
		if f.speed != 595:
			return "acelerones seguidos, tick %d: v=%d" % [i, f.speed]
	return true


func test_freno_y_rozamiento_se_suman() -> Variant:
	var f := _past_intro()
	f.step(_input(false, false, true, true))
	if f.speed != 590:
		return "acelerón con abajo: v=%d" % f.speed
	for i in 19:
		f.step(_input(false, false, true))
	if f.speed != 400:
		return "freno y rozamiento: v=%d, esperado 400" % f.speed
	f.step(_input(false, false, true))
	if f.speed != 395:
		return "por debajo de 4 solo frena: v=%d" % f.speed
	return true


func test_animacion_del_aceleron() -> Variant:
	var f := _past_intro()
	f.step(_input(false, false, false, true))
	for i in ANIM_TICKS - 1:
		f.step(InputState.new())
		if f.anim != BonusFlight.ANIM_BOOST:
			return "la animación 1 se corta en el tick %d" % (i + 2)
	f.step(InputState.new())
	if f.anim != BonusFlight.ANIM_FLY:
		return "la animación 1 no vuelve a la 0"
	return true


func test_control_bloqueado() -> Variant:
	var f := _past_intro()
	f.controls_locked = true
	f.speed = 900
	f.step(_input(false, true, true, true))
	if f.has_control() or f.angle_units != 0 or f.speed != 895:
		return "bloqueado: a=%d v=%d" % [f.angle_units, f.speed]
	return true


func test_limites() -> Variant:
	# [x, y, fuera, lejos] con el jugador quieto, pasada la espera.
	for row: Array in [[896, 482, false, false], [7211, 1372, false, false],
			[895, 900, true, false], [7212, 900, true, false],
			[2000, 481, true, false], [2000, 1373, true, false],
			[396, 900, true, false], [395, 900, true, true],
			[7711, 900, true, false], [7712, 900, true, true],
			[2000, 182, true, false], [2000, 181, true, true],
			[2000, 1672, true, false], [2000, 1673, true, true]]:
		var f := _new_flight()
		f.ticks = 270
		f.speed = 0
		f.x_sub = row[0] * 256
		f.y_sub = row[1] * 256
		f.step(InputState.new())
		if f.outside_area != row[2] or f.too_far != row[3]:
			return "(%d, %d): fuera=%s lejos=%s" % [row[0], row[1], f.outside_area, f.too_far]
	var early := _new_flight()
	early.speed = 0
	for i in range(1, 272):
		early.step(InputState.new())
		if early.too_far != (i > 270):
			return "espera de 4500 ms, tick %d: lejos=%s" % [i, early.too_far]
	early.x_sub = 2000 * 256
	early.step(InputState.new())
	if early.outside_area or not early.too_far:
		return "el fallo por alejarse no se deshace al volver"
	return true
