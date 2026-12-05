extends RefCounted
## Aterrizaje por rangos de ángulo (Sonic 2: Sonic_DoLevelCollision, cuadrante
## de bajada) y Sonic_ResetOnFloor. Valores a mano (entrega A2).
## Tras el ajuste al suelo, ResetOnFloor sube 5 px (radios 7/14 -> 9/19).

const H := preload("res://engine/tests/helpers.gd")


func test_aterriza_en_plano() -> Variant:
	# y0 = 36608, ysp 1000, xsp 300. Mueve: y 37608 (py 146; pies 160: d = -1).
	# y = 37608 - 256 - 1280 = 36072. Plano: ysp = 0, gsp = xsp = 300.
	var p := H.make_air_player(H.flat_floor_map(), null, 64 * 256, 36608, 300, 1000)
	p.step()
	var r := [p.grounded, p.jumping, p.y_sub, p.x_sub, p.ysp, p.xsp, p.gsp, p.ground_angle, p.height_radius]
	p.free()
	if r != [true, false, 36072, 16684, 0, 300, 300, 0, 19]:
		return "estado: %s" % str(r)
	return true


func test_aterriza_en_pendiente_media() -> Variant:
	# Rampa 45° (0xE0): (0xE0 + 0x10) & 0x20 != 0 -> rango medio.
	# x0 = 150 px, y0 = 160 px, xsp 300, ysp 1000.
	# Mueve: x 38700 (151), y 41960 (163); sensor derecho x 158: T = 177,
	#   pies 177: d = 177 - 177 - 1 = -1 -> y = 41960 - 256 - 1280 = 40424.
	# Gravedad: ysp 1056 -> medio: ysp = 1056 >> 1 = 528; ángulo negativo: gsp = -528.
	var p := H.make_air_player(H.ramp_45_map(), null, 150 * 256, 160 * 256, 300, 1000)
	p.step()
	var r := [p.grounded, p.y_sub, p.ysp, p.gsp, p.xsp, p.ground_angle]
	p.free()
	if r != [true, 40424, 528, -528, 300, 0xE0]:
		return "estado: %s, esperado [true, 40424, 528, -528, 300, 224]" % str(r)
	return true


func test_aterriza_en_pendiente_empinada() -> Variant:
	# Celdas "\" (alturas 16 - c, ángulo 0x20) en (cx, cx + 4), llenas debajo:
	# T(x) = 64 + x. (0x20 + 0x20) & 0x40 != 0 -> rango empinado.
	# x = 100 px, y0 = 32774, ysp 4090. Mueve: y 36864 (144); gravedad 4146 ->
	#   tope 4096. Sensores x 93 (T 157) y 107 (T 171); pies 158:
	#   izquierdo d = 157 - 158 - 1 = -2 (el más cercano) -> y = 36864 - 512 - 1280 = 35072.
	# Empinado: xsp = 0, ysp = min(4096, 4032) = 4032, ángulo positivo: gsp = 4032.
	var m := LevelCollisionMap.create(16, 16)
	var h := []
	for c in 16:
		h.append(16 - c)
	var t := m.add_tile(H.make_tile(h, 0x20, false))
	var full := m.add_tile(TileCollision.make_full())
	for cx in 12:
		m.set_cell(LevelCollisionMap.Layer.A, cx, cx + 4, t)
		if cx + 4 < 15:
			m.fill_rect(cx, cx + 5, 1, 11 - cx, full)
	var p := H.make_air_player(m, null, 100 * 256, 32774, 0, 4090)
	p.step()
	var r := [p.grounded, p.y_sub, p.xsp, p.ysp, p.gsp, p.ground_angle]
	p.free()
	if r != [true, 35072, 0, 4032, 4032, 0x20]:
		return "estado: %s, esperado [true, 35072, 0, 4032, 4032, 32]" % str(r)
	return true
