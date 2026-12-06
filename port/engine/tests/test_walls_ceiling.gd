extends RefCounted
## Sensores de empuje (E/F) y de techo (C/D). Sonic 2: Obj01_CheckWallsOnGround,
## CalcRoomInFront, Sonic_DoLevelCollision, CalcRoomOverHead. Valores a mano
## (entrega A2).

const H := preload("res://engine/tests/helpers.gd")


func _fail(p: Player, msg: String) -> String:
	p.free()
	return msg


## Suelo plano + pared llena en la columna cx (filas 0..9).
func _wall_map(cx: int) -> LevelCollisionMap:
	var m := H.flat_floor_map()
	m.fill_rect(cx, 0, 1, 10, m.add_tile(TileCollision.make_full()))
	return m


func test_pared_derecha_en_suelo() -> Variant:
	# Pared en x = 320. Sensor en (x' + 10, y + 8), x' = posición prevista.
	# d = 319 - (x' + 10) = 309 - x'.
	# x0 = 290 px = 74240; gsp 1536: frames 1..3: 75776 (296), 77312 (302), 78848 (308).
	# Frame 4: x' = (78848 + 1536) >> 8 = 314 -> d = -5 -> xsp = 1536 - 5*256 = 256,
	#   gsp = 0, empujando; x = 78848 + 256 = 79104 (309).
	var src := ReplayInput.new().add(InputState.make(false, true), 4)
	var p := H.make_player(_wall_map(20), src)
	p.set_pixel_position(290, 140)
	p.gsp = 1536
	var px := {1: 296, 2: 302, 3: 308}
	for f in range(1, 4):
		p.step()
		if p.pixel_x() != px[f]:
			return _fail(p, "frame %d: x %d, esperado %d" % [f, p.pixel_x(), px[f]])
	p.step()
	if [p.x_sub, p.xsp, p.gsp, p.pushing] != [79104, 256, 0, true]:
		return _fail(p, "frame 4: %s" % str([p.x_sub, p.xsp, p.gsp, p.pushing]))
	# Soltando: gsp 0 -> xsp 0; no se mueve.
	for f in range(5, 21):
		p.step()
		if [p.x_sub, p.xsp, p.gsp] != [79104, 0, 0]:
			return _fail(p, "frame %d: %s" % [f, str([p.x_sub, p.xsp, p.gsp])])
	p.free()
	return true


func test_pared_derecha_sostenida_no_atraviesa() -> Variant:
	# Con derecha sostenida, gsp crece desde 0 y cada vez que x' llega a 310 la
	# pared lo devuelve: la x en píxeles se queda en 309.
	var p := H.make_player(_wall_map(20), H.hold(true, false, 60))
	p.set_pixel_position(290, 140)
	p.gsp = 1536
	for f in range(1, 61):
		p.step()
		if f >= 4 and p.pixel_x() != 309:
			return _fail(p, "frame %d: x %d, esperado 309" % [f, p.pixel_x()])
		if not p.grounded:
			return _fail(p, "frame %d: dejó el suelo" % f)
	p.free()
	return true


func test_pared_izquierda_en_suelo() -> Variant:
	# Pared en cx = 2 (x 32..47). Sensor en x' - 10; d = (x' - 10) - 47 - 1 = x' - 58.
	# x0 = 80 px = 20480; gsp -1536: frames 1..3: 74, 68, 62 px.
	# Frame 4: x' = (15872 - 1536) >> 8 = 56 -> d = -2 -> xsp = -1536 + 512 = -1024;
	#   x = 15872 - 1024 = 14848 (58).
	var p := H.make_player(_wall_map(2), H.hold(false, true, 4))
	p.set_pixel_position(80, 140)
	p.gsp = -1536
	var px := {1: 74, 2: 68, 3: 62}
	for f in range(1, 4):
		p.step()
		if p.pixel_x() != px[f]:
			return _fail(p, "frame %d: x %d, esperado %d" % [f, p.pixel_x(), px[f]])
	p.step()
	var r := [p.x_sub, p.xsp, p.gsp]
	p.free()
	if r != [14848, -1024, 0]:
		return "frame 4: %s, esperado [14848, -1024, 0]" % str(r)
	return true


func test_pared_en_el_aire() -> Variant:
	# En el aire hacia la derecha (cuadrante 0xC0): mueve y luego CheckRightWallDist
	# en (x + 10, y). x0 = 300 px = 76800, xsp 1536, ysp 0, radios 9/19, sin salto.
	# Frame 1: x 78336 (306), sensor 316: d = 3; ysp 56.
	# Frame 2: x 79872 (312), sensor 322: d = -3 -> x = 79872 - 768 = 79104,
	#   xsp = 0, gsp = ysp = 112.
	var p := H.make_air_player(_wall_map(20), null, 300 * 256, 100 * 256, 1536, 0)
	p.jumping = false
	p.rolling = false
	p.width_radius = 9
	p.height_radius = 19
	p.step()
	if [p.x_sub, p.xsp, p.ysp] != [78336, 1536, 56]:
		return _fail(p, "frame 1: %s" % str([p.x_sub, p.xsp, p.ysp]))
	p.step()
	var r := [p.x_sub, p.xsp, p.ysp, p.gsp, p.grounded]
	p.free()
	if r != [79104, 0, 112, 112, false]:
		return "frame 2: %s, esperado [79104, 0, 112, 112, false]" % str(r)
	return true


func test_techo_corta_el_salto() -> Variant:
	# Techo lleno en la fila cy = 4 (y 64..79). Salto desde (64, 140).
	# y_n = 37120 + 28n(n-1) - 1720(n-1). Frame 10: 37120 + 2520 - 15480 = 24160
	#   (py 94, cabeza 80: d = 80 - 79 - 1 = 0); ysp_10 = 560 - 1720 = -1160.
	# Frame 11: y = 24160 - 1160 = 23000 (py 89, cabeza 75: d = -5) ->
	#   y = 23000 + 5*256 = 24280, ysp = 0.
	var m := H.flat_floor_map()
	m.fill_rect(0, 4, 128, 1, m.add_tile(TileCollision.make_full()))
	var p := H.make_player(m, H.jump_input(20, 20))
	for f in 10:
		p.step()
	if [p.y_sub, p.ysp] != [24160, -1160]:
		return _fail(p, "frame 10: %s" % str([p.y_sub, p.ysp]))
	p.step()
	var r := [p.y_sub, p.ysp, p.grounded]
	p.free()
	if r != [24280, 0, false]:
		return "frame 11: %s, esperado [24280, 0, false]" % str(r)
	return true


func _ceiling_jump(h: int, py: int) -> Array:
	# Techo lleno cy = 6 (último píxel sólido y = 111); suelo lleno filas 10..15
	# y en la fila 9 celdas planas de altura h (superficie 160 - h).
	var m := LevelCollisionMap.create(16, 16)
	var full := m.add_tile(TileCollision.make_full())
	m.fill_rect(0, 6, 16, 1, full)
	m.fill_rect(0, 10, 16, 6, full)
	m.fill_rect(0, 9, 16, 1, m.add_tile(TileCollision.make_flat(h)))
	var p := H.make_player(m, H.jump_input(1, 1))
	p.set_pixel_position(64, py)
	p.step()
	var r := [p.grounded, p.ysp]
	p.free()
	return r


func test_techo_demasiado_cerca_no_salta() -> Variant:
	# Sonic_Jump: no salta si la distancia al techo es < 6 (cmpi.w #6 / blt).
	# h = 4: superficie 156, y = 136, cabeza 136 - 19 = 117: d = 117 - 111 - 1 = 5.
	var r := _ceiling_jump(4, 136)
	if r != [true, 0]:
		return "h=4: %s, esperado [true, 0] (no salta)" % str(r)
	# h = 3: superficie 157, y = 137, cabeza 118: d = 6 -> salta.
	r = _ceiling_jump(3, 137)
	if r != [false, -1664]:
		return "h=3: %s, esperado [false, -1664] (salta)" % str(r)
	return true


func test_pushing_se_limpia_al_girar() -> Variant:
	# Sonic_MoveLeft / Sonic_MoveRight (S2): al cambiar facing_left se limpia pushing.
	# 1) Pared a la derecha: 4 frames derecha dejan pushing = true; pulsar izquierda
	#    en el frame 5 gira a facing_left = true y limpia pushing = false.
	var src_r := ReplayInput.new()
	src_r.add(InputState.make(false, true), 4)
	src_r.add(InputState.make(true, false), 1)
	var pr := H.make_player(_wall_map(20), src_r)
	pr.set_pixel_position(290, 140)
	pr.gsp = 1536
	for _i in 4:
		pr.step()
	var against_r := [pr.facing_left, pr.pushing]
	pr.step()
	var turned_l := [pr.facing_left, pr.pushing]
	pr.free()
	if against_r != [false, true]:
		return "contra pared derecha: %s" % str(against_r)
	if turned_l != [true, false]:
		return "al girar a izquierda: %s" % str(turned_l)

	# 2) Simétrico con pared a la izquierda: girar a derecha limpia pushing.
	var src_l := ReplayInput.new()
	src_l.add(InputState.make(true, false), 4)
	src_l.add(InputState.make(false, true), 1)
	var pl := H.make_player(_wall_map(2), src_l)
	pl.set_pixel_position(80, 140)
	pl.gsp = -1536
	for _i in 4:
		pl.step()
	var against_l := [pl.facing_left, pl.pushing]
	pl.step()
	var turned_r := [pl.facing_left, pl.pushing]
	pl.free()
	if against_l != [true, true]:
		return "contra pared izquierda: %s" % str(against_l)
	if turned_r != [false, false]:
		return "al girar a derecha: %s" % str(turned_r)
	return true
