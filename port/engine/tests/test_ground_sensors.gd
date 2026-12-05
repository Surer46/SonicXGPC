extends RefCounted
## Sensores de suelo sobre un piso de celdas de altura 16 (superficie en y = 160).
## De pie, el centro queda en y = 160 - 19 - 1 = 140 (sensor en el último píxel libre).

const H := preload("res://engine/tests/helpers.gd")


func test_se_mantiene_apoyado_corriendo() -> Variant:
	var p := H.make_player(H.flat_floor_map(), H.hold(true, false, 300))
	for f in range(1, 301):
		p.step()
		if not p.grounded or p.y_sub != 35840:
			var got := p.y_sub
			p.free()
			return "frame %d: y_sub %d, esperado 35840 (140 px)" % [f, got]
	p.free()
	return true


func test_se_pega_desde_2px_arriba() -> Variant:
	var p := H.make_player(H.flat_floor_map(), null)
	p.set_pixel_position(64, 138)
	p.step()
	var y := p.pixel_y()
	var g := p.grounded
	p.free()
	if y != 140 or not g:
		return "y %d, esperado 140" % y
	return true


func test_sale_desde_2px_dentro() -> Variant:
	var p := H.make_player(H.flat_floor_map(), null)
	p.set_pixel_position(64, 142)
	p.step()
	var y := p.pixel_y()
	p.free()
	if y != 140:
		return "y %d, esperado 140" % y
	return true


func test_conserva_subpixel_al_ajustar() -> Variant:
	var p := H.make_player(H.flat_floor_map(), null)
	p.y_sub = 138 * 256 + 77
	p.step()
	var y := p.y_sub
	p.free()
	# Se suma 2 px a la parte entera: 140*256 + 77 = 35917.
	if y != 35917:
		return "y_sub %d, esperado 35917" % y
	return true


func test_sin_suelo_deja_de_estar_apoyado() -> Variant:
	var p := H.make_player(LevelCollisionMap.create(8, 8), null)
	p.step()
	var g := p.grounded
	p.free()
	if g:
		return "sigue grounded sin suelo"
	return true


func test_celda_parcial() -> Variant:
	# Celda de altura 5 en la fila 10: superficie en 160 + 16 - 5 = 171.
	# Centro esperado: 171 - 19 - 1 = 151.
	var m := LevelCollisionMap.create(16, 16)
	var t := m.add_tile(TileCollision.make_flat(5))
	m.fill_rect(0, 10, 16, 1, t)
	var p := H.make_player(m, null)
	p.set_pixel_position(64, 149)
	p.step()
	var y := p.pixel_y()
	p.free()
	if y != 151:
		return "y %d, esperado 151" % y
	return true
