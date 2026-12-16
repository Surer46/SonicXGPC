extends RefCounted
## A50b: ángulo de la base de pared cuando la pared cuelga sobre suelo plano.
##
## Acto 1, capa A, celda (213, 70): base de pared colgada con columnas de techo
## (negativas), columnas de pared (16) y tramo plano de suelo (7) pegado a la
## vecina (214, 70). Con ángulo 0x40, al caer en (3428, 1100) Sonic entra en modo
## pared y mete el centro dentro del sólido. Con ángulo 0x00 aterriza en suelo.

const H := preload("res://engine/tests/helpers.gd")
const T := preload("res://engine/tests/test_a3_terreno.gd")


static func _solid_px(m: LevelCollisionMap, px: int, py: int, layer: int) -> bool:
	var t := m.get_cell_at(layer, px, py)
	if t == null or not t.is_solid_all_sides():
		return false
	var h: int = t.heights[px & 15]
	var r := py & 15
	if h > 0:
		return r >= 16 - h
	if h < 0:
		return r < -h
	return false


static func _is_floor_angle(angle: int) -> bool:
	return angle <= 0x20 or angle >= 0xE0


func _run_drop(label: String, input: InputSource) -> Variant:
	var m := T.act1()
	if m == null:
		return "act1.json no cargó"
	var p := H.make_player(m, input)
	p.collision_layer_index = LevelCollisionMap.Layer.A
	p.set_pixel_position(3428, 1100)
	p.grounded = false
	var landed := false
	var err: Variant = true
	for tick in range(1, 61):
		var was_air := not p.grounded
		p.step()
		if _solid_px(m, p.pixel_x(), p.pixel_y(), p.collision_layer_index):
			err = "%s: tick %d centro dentro del sólido en (%d, %d)" % [label, tick, p.pixel_x(), p.pixel_y()]
			break
		if was_air and p.grounded:
			landed = true
			if not _is_floor_angle(p.ground_angle):
				err = "%s: tick %d aterrizó con ángulo 0x%02X (esperado ángulo de suelo)" % [label, tick, p.ground_angle]
				break
	if err is bool and not landed:
		err = "%s: no tocó suelo en 60 ticks (pos=(%d, %d))" % [label, p.pixel_x(), p.pixel_y()]
	p.free()
	return err


func test_caida_base_colgada_sin_entrada() -> Variant:
	return _run_drop("sin_entrada", ReplayInput.new())


func test_caida_base_colgada_con_derecha() -> Variant:
	return _run_drop("derecha", H.hold(true, false, 60))


func test_caida_base_colgada_con_izquierda() -> Variant:
	return _run_drop("izquierda", H.hold(false, true, 60))
