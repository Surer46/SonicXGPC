extends RefCounted
## Salto y aire (Sonic 2: Sonic_Jump, Sonic_JumpHeight, Sonic_ChgJumpDir,
## Sonic_JumpPeakDecelerate, ObjectMoveAndFall). Valores calculados a mano
## (entrega A2). Orden por frame en el aire: tope al soltar, control/arrastre
## (con el ysp de antes de la gravedad), mover, gravedad, colisión.

const H := preload("res://engine/tests/helpers.gd")


func _fail(p: Player, msg: String) -> String:
	p.free()
	return msg


func test_salto_en_plano_completo() -> Variant:
	var p := H.make_player(H.flat_floor_map(), H.jump_input(70, 70))
	# Frame 1: ysp = -1664, y += 5 px (radios de rodar 7/14): 145 * 256 = 37120.
	# Ese frame no se mueve (Sonic_Jump sale sin mover).
	p.step()
	if [p.ysp, p.y_sub, p.width_radius, p.height_radius, p.grounded, p.jumping] != [-1664, 37120, 7, 14, false, true]:
		return _fail(p, "frame 1: %s" % str([p.ysp, p.y_sub, p.width_radius, p.height_radius, p.grounded, p.jumping]))
	# Frame n >= 2: y_n = y_(n-1) + ysp_(n-1); ysp_n = ysp_(n-1) + 56.
	#   ysp_n = 56n - 1720; y_n = 37120 + 28n(n-1) - 1720(n-1).
	#   n=2: ysp -1608, y 35456. n=30: ysp -40, y 37120 + 24360 - 49880 = 11600. n=31: ysp 16, y 37120 + 26040 - 51600 = 11560.
	#   n=61: y 37120 + 102480 - 103200 = 36400 (py 142; pies 156, d = 3: en el aire).
	#   n=62: y 37120 + 105896 - 104920 = 38096 (py 148; pies 162, d = -3) -> aterriza:
	#     y = 38096 - 3*256 - 5*256 = 36048 (px 140), ysp 0, gsp = xsp = 0.
	var expected := {2: [-1608, 35456], 30: [-40, 11600], 31: [16, 11560], 61: [1696, 36400]}
	for f in range(2, 62):
		p.step()
		if p.grounded:
			return _fail(p, "frame %d: aterrizó antes de tiempo" % f)
		if expected.has(f) and [p.ysp, p.y_sub] != expected[f]:
			return _fail(p, "frame %d: %s, esperado %s" % [f, str([p.ysp, p.y_sub]), str(expected[f])])
		if p.y_sub < 11560:
			return _fail(p, "frame %d: subió de más (y %d)" % [f, p.y_sub])
	p.step()
	var r := [p.grounded, p.jumping, p.y_sub, p.pixel_y(), p.ysp, p.gsp, p.xsp, p.width_radius, p.height_radius]
	p.free()
	if r != [true, false, 36048, 140, 0, 0, 0, 9, 19]:
		return "frame 62: %s" % str(r)
	return true


func _ysp_after(held: int, frames: int) -> Array:
	var p := H.make_player(H.flat_floor_map(), H.jump_input(held, frames))
	for i in frames:
		p.step()
	var r := [p.ysp, p.y_sub]
	p.free()
	return r


func test_salto_corto_al_soltar() -> Variant:
	# Suelta en el frame 5: ysp_4 = 56*4 - 1720 = -1496 < -1024 -> tope -1024;
	#   mueve con -1024: y_5 = y_4 - 1024 = 32296 - 1024 = 31272; gravedad: -968.
	#   (y_4 = 37120 + 28*12 - 1720*3 = 32296.)
	var r := _ysp_after(4, 5)
	if r != [-968, 31272]:
		return "suelta en 5: %s, esperado [-968, 31272]" % str(r)
	# Suelta en 13: ysp_12 = -1048 -> -1024 -> +56 = -968 (sostenido daría -992).
	r = _ysp_after(12, 13)
	if r[0] != -968:
		return "suelta en 13: ysp %d, esperado -968" % r[0]
	# Suelta en 14: ysp_13 = -992 > -1024: no hay tope -> -936, igual que sostenido.
	r = _ysp_after(13, 14)
	if r[0] != -936:
		return "suelta en 14: ysp %d, esperado -936" % r[0]
	return true


func _jump_on_slope(map: LevelCollisionMap, px: int, py: int, angle: int, gsp: int, xsp: int, ysp: int) -> Array:
	var p := H.make_player(map, H.jump_input(1, 1))
	p.set_pixel_position(px, py)
	p.ground_angle = angle
	p.gsp = gsp
	p.xsp = xsp
	p.ysp = ysp
	p.step()
	var r := [p.xsp, p.ysp, p.grounded]
	p.free()
	return r


func test_salto_perpendicular_a_la_pendiente() -> Variant:
	# Dirección = ángulo - 0x40. xsp += (1664 * cos) >> 8; ysp += (1664 * sin) >> 8.
	# 0xE0 -> 0xA0: cos = sin 0xE0 = -181, sin = -181:
	#   1664 * -181 = -301184 >> 8 = -1176.5 -> -1177 (piso).
	var r := _jump_on_slope(H.ramp_45_map(), 150, 156, 0xE0, 0, 0, 0)
	if r != [-1177, -1177, false]:
		return "45° quieto: %s, esperado [-1177, -1177, false]" % str(r)
	# 0xF0 -> 0xB0: cos = sin 0xF0 = -97, sin = -sin 0x30 = -236.
	#   1664 * -97 = -161408 >> 8 = -630.5 -> -631; 1664 * -236 = -392704 >> 8 = -1534.
	# Rampa 22.5°: x = 40, y = T(49) - 20 = 231 - 20 = 211.
	r = _jump_on_slope(H.ramp_22_map(), 40, 211, 0xF0, 0, 0, 0)
	if r != [-631, -1534, false]:
		return "22.5° quieto: %s, esperado [-631, -1534, false]" % str(r)
	# Corriendo a 1536 sobre 0xF0: xsp = 1536*236 >> 8 = 1416, ysp = -148992 >> 8 = -582.
	#   Tras saltar: 1416 - 631 = 785; -582 - 1534 = -2116.
	r = _jump_on_slope(H.ramp_22_map(), 40, 211, 0xF0, 1536, 1416, -582)
	if r != [785, -2116, false]:
		return "22.5° corriendo: %s, esperado [785, -2116, false]" % str(r)
	return true


func _drag(ysp: int, xsp: int) -> int:
	# Un frame en el aire, saltando, con salto sostenido y sin dirección; sin terreno.
	var src := ReplayInput.new().add(InputState.make(false, false, false, false, false, true), 1)
	var p := H.make_air_player(LevelCollisionMap.create(8, 8), src, 64 * 256, 64 * 256, xsp, ysp)
	p.step()
	var r := p.xsp
	p.free()
	return r


func test_arrastre_del_aire() -> Variant:
	# Sonic_JumpPeakDecelerate: si -1024 <= ysp < 0, xsp -= xsp asr 5 (piso).
	#   100 >> 5 = 3 -> 97.  -100 >> 5 = -4 -> -96 (truncar daría -97).
	#   ysp -1024 entra (límite inclusivo); -1025 y 0 no.
	#   31 >> 5 = 0 -> 31.  -1 >> 5 = -1 -> 0.
	var cases := [[-500, 100, 97], [-500, -100, -96], [-1024, 100, 97], [-1025, 100, 100],
		[0, 100, 100], [-500, 31, 31], [-500, -1, 0]]
	for c in cases:
		var got := _drag(c[0], c[1])
		if got != c[2]:
			return "ysp %d, xsp %d -> %d, esperado %d" % [c[0], c[1], got, c[2]]
	return true


func test_caida_maxima() -> Variant:
	# Sin salto, ysp 0, sin terreno: ysp = 56N. N=73: 4088; N=74: 4144 -> tope 4096.
	var p := H.make_air_player(LevelCollisionMap.create(8, 8), null, 64 * 256, 64 * 256, 0, 0)
	p.jumping = false
	var expected := {1: 56, 73: 4088, 74: 4096, 200: 4096}
	for f in range(1, 201):
		p.step()
		if expected.has(f) and p.ysp != expected[f]:
			return _fail(p, "frame %d: ysp %d, esperado %d" % [f, p.ysp, expected[f]])
	p.free()
	return true
