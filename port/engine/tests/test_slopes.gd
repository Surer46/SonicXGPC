extends RefCounted
## Pendientes en modo suelo (Sonic 2: Sonic_SlopeResist, Obj01_Traction,
## AnglePos/Sonic_Angle). Valores esperados calculados a mano (entrega A2).
## Tablas usadas: sin 0xE0 = -181, cos 0xE0 = 181, sin 0xF0 = -97, cos 0xF0 = 236.
## ">> 8" es piso (asr): -2172 >> 8 = -9.

const H := preload("res://engine/tests/helpers.gd")


## Jugador de pie en la rampa de 45° con el ángulo ya fijado (de suelo plano a
## 45° directo, Sonic_Angle redondea; los niveles reales tienen celdas de transición).
func _on_45(source: InputSource) -> Player:
	var p := H.make_player(H.ramp_45_map(), source)
	# T(x) = 335 - x; sensor derecho (x + 9) más cercano:
	# d = T(px + 9) - (py + 19) - 1 = 0  ->  py = 335 - px - 29 = 306 - px.
	p.set_pixel_position(150, 156)
	p.ground_angle = 0xE0
	return p


func _on_22(source: InputSource, px: int) -> Player:
	var p := H.make_player(H.ramp_22_map(), source)
	# T(x) = 255 - floor(x / 2); py = T(px + 9) - 20.
	p.set_pixel_position(px, (255 - (px + 9) / 2) - 20)
	p.ground_angle = 0xF0
	return p


func test_45_subiendo_desde_reposo() -> Variant:
	var p := _on_45(H.hold(true, false, 120))
	# Frame 1: gsp 0 -> SlopeResist no actúa; +12 = 12.
	#   xsp = (12*181)>>8 = 2172>>8 = 8; ysp = (12*-181)>>8 = -2172>>8 = -9.
	# Frame 2: resist (-181*32)>>8 = -5792>>8 = -23 -> 12-23 = -11; derecha con
	#   gsp < 0: -11+128 = 117 >= 0 -> 128. xsp = 23168>>8 = 90; ysp = -23168>>8 = -91.
	# Frame 3: 128-23+12 = 117. xsp = 21177>>8 = 82; ysp = -21177>>8 = -83.
	# Frames 2+k: 128 - 11k hasta 18 (frame 12): xsp = 3258>>8 = 12, ysp = -13.
	# Frame 13: el resist va primero: 18-23 = -5 < 0 -> derecha: -5+128 = 123
	#   >= 0 -> 128 (se repite el ciclo; periodo 11, frame 24 = 128 otra vez).
	var expected := {1: [12, 8, -9], 2: [128, 90, -91], 3: [117, 82, -83],
		12: [18, 12, -13], 13: [128, 90, -91], 24: [128, 90, -91]}
	for f in range(1, 121):
		p.step()
		# Pegado al suelo: px + py = 306 en todo el tramo, ángulo 0xE0, apoyado.
		if not p.grounded or p.pixel_x() + p.pixel_y() != 306 or p.ground_angle != 0xE0:
			var s := "frame %d: apoyado %s, x %d, y %d, ángulo %d" % [f, p.grounded, p.pixel_x(), p.pixel_y(), p.ground_angle]
			p.free()
			return s
		if expected.has(f) and [p.gsp, p.xsp, p.ysp] != expected[f]:
			var s2 := "frame %d: %s, esperado %s" % [f, str([p.gsp, p.xsp, p.ysp]), str(expected[f])]
			p.free()
			return s2
	p.free()
	return true


func test_45_quieto_no_desliza() -> Variant:
	# Sonic 2 (Sonic_SlopeResist: tst.w inertia / beq) no aplica el factor con
	# gsp == 0, y a 45° (0xE0) Sonic_SlopeRepel no actúa. Se queda quieto.
	var p := _on_45(null)
	for i in 60:
		p.step()
	var r := [p.gsp, p.xsp, p.ysp, p.x_sub, p.y_sub, p.grounded]
	p.free()
	if r != [0, 0, 0, 150 * 256, 156 * 256, true]:
		return "estado: %s" % str(r)
	return true


func test_22_subiendo_a_vmax() -> Variant:
	var p := _on_22(H.hold(true, false, 40), 40)
	p.gsp = 1536
	# resist = (-97*32)>>8 = -3104>>8 = -13. Cada frame: -13 + 12 = -1.
	# Frame n: gsp = 1536 - n.
	#  n=1: 1535: xsp = 1535*236 = 362260 >> 8 = 1415; ysp = -148895 >> 8 = -582.
	#  n=10: 1526: xsp = 360136 >> 8 = 1406; ysp = -148022 >> 8 = -579.
	#  n=40: 1496: xsp = 353056 >> 8 = 1379; ysp = -145112 >> 8 = -567.
	var expected := {1: [1535, 1415, -582], 10: [1526, 1406, -579], 40: [1496, 1379, -567]}
	for f in range(1, 41):
		p.step()
		var t := (255 - (p.pixel_x() + 9) / 2) - 20
		if not p.grounded or p.pixel_y() != t or p.ground_angle != 0xF0:
			var s := "frame %d: apoyado %s, x %d, y %d (esperado %d), ángulo %d" % [f, p.grounded, p.pixel_x(), p.pixel_y(), t, p.ground_angle]
			p.free()
			return s
		if expected.has(f) and [p.gsp, p.xsp, p.ysp] != expected[f]:
			var s2 := "frame %d: %s, esperado %s" % [f, str([p.gsp, p.xsp, p.ysp]), str(expected[f])]
			p.free()
			return s2
	p.free()
	return true


func test_22_bajando_se_pega() -> Variant:
	var p := _on_22(H.hold(false, true, 40), 300)
	p.gsp = -1536
	# Bajando a la izquierda: resist suma -13; MoveLeft no acelera más allá de
	# -1536 pero conserva lo que ya hay: frame n: gsp = -1536 - 13n.
	#  n=1: -1549: xsp = -365564 >> 8 = -1428; ysp = 150253 >> 8 = 586.
	#  n=10: -1666: xsp = -393176 >> 8 = -1536; ysp = 161602 >> 8 = 631.
	var expected := {1: [-1549, -1428, 586], 10: [-1666, -1536, 631]}
	for f in range(1, 41):
		p.step()
		var t := (255 - (p.pixel_x() + 9) / 2) - 20
		if not p.grounded or p.pixel_y() != t or p.ground_angle != 0xF0:
			var s := "frame %d: apoyado %s, x %d, y %d (esperado %d), ángulo %d" % [f, p.grounded, p.pixel_x(), p.pixel_y(), t, p.ground_angle]
			p.free()
			return s
		if expected.has(f) and [p.gsp, p.xsp, p.ysp] != expected[f]:
			var s2 := "frame %d: %s, esperado %s" % [f, str([p.gsp, p.xsp, p.ysp]), str(expected[f])]
			p.free()
			return s2
	p.free()
	return true


func _two_angle_map(angle_left: int, angle_right: int, h_right: int) -> LevelCollisionMap:
	# Suelo plano en y = 160; la columna de celdas cx = 3 (x 48..63) tiene el
	# ángulo angle_left y la cx = 4 (x 64..79) angle_right con altura h_right.
	var m := H.flat_floor_map()
	var l := m.add_tile(H.make_tile([16, 16, 16, 16, 16, 16, 16, 16, 16, 16, 16, 16, 16, 16, 16, 16], angle_left))
	var hr := []
	for c in 16:
		hr.append(h_right)
	var r := m.add_tile(H.make_tile(hr, angle_right))
	m.set_cell(LevelCollisionMap.Layer.A, 3, 10, l)
	m.set_cell(LevelCollisionMap.Layer.A, 4, 10, r)
	return m


func _angle_after_step(m: LevelCollisionMap) -> int:
	# Jugador en x = 64: sensor A en x = 55 (cx 3), sensor B en x = 73 (cx 4).
	var p := H.make_player(m, null)
	p.step()
	var a := p.ground_angle
	p.free()
	return a


func test_angulo_empate_gana_sensor_izquierdo() -> Variant:
	# Ambos sensores a distancia 0: Sonic_Angle (cmp.w d0,d1 / ble) se queda con A.
	var a := _angle_after_step(_two_angle_map(4, 8, 16))
	if a != 4:
		return "ángulo %d, esperado 4 (sensor A)" % a
	return true


func test_angulo_gana_el_mas_alto() -> Variant:
	# B sobre altura 16 y A sobre altura 15 (1 px más abajo): B está más cerca
	# (d = 0 contra d = 1) y gana su ángulo.
	var m := _two_angle_map(4, 8, 16)
	var l := m.add_tile(H.make_tile([15, 15, 15, 15, 15, 15, 15, 15, 15, 15, 15, 15, 15, 15, 15, 15], 4))
	m.set_cell(LevelCollisionMap.Layer.A, 3, 10, l)
	var a := _angle_after_step(m)
	if a != 8:
		return "ángulo %d, esperado 8 (sensor B)" % a
	return true


func test_angulo_marcado_redondea_al_cuadrante() -> Variant:
	# Celda con ángulo 255 (impar = marca): el ángulo actual se redondea a su
	# cuadrante: (0xE4 + 0x20) & 0xC0 = 0x04 & 0xC0 = 0.
	var m := LevelCollisionMap.create(16, 16)
	m.fill_rect(0, 10, 16, 6, m.add_tile(H.make_tile([16, 16, 16, 16, 16, 16, 16, 16, 16, 16, 16, 16, 16, 16, 16, 16], 255)))
	var p := H.make_player(m, null)
	p.ground_angle = 0xE4
	p.step()
	var a := p.ground_angle
	p.free()
	if a != 0:
		return "ángulo %d, esperado 0" % a
	return true
