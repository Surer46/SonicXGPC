extends RefCounted
## Bloque A41: aterrizaje y paso por esquinas exteriores con ángulo de pared
## (0x40 / 0xC0) en Final Fall Acto 1, y verificación de que una pared real
## sigue frenando sin atravesarla.

const H := preload("res://engine/tests/helpers.gd")
const C := preload("res://engine/physics_constants.gd")
const ACT1 := "res://assets/final_fall/collision/act1.json"

static var _act1: LevelCollisionMap = null


static func _map() -> LevelCollisionMap:
	if _act1 == null:
		_act1 = LevelCollisionMap.load_json(ACT1)
	return _act1


static func _solid_px(m: LevelCollisionMap, px: int, py: int) -> bool:
	var t := m.get_cell_at(LevelCollisionMap.Layer.A, px, py)
	if t == null or t.solidity == TileCollision.Solidity.TOP_ONLY:
		return false
	var h: int = t.heights[px & 15]
	var r := py & 15
	if h > 0:
		return r >= 16 - h
	if h < 0:
		return r < -h
	return false


func _fail(p: Player, msg: String) -> String:
	p.free()
	return msg


## Plataforma flotante de pasto con monitor a la derecha (Monitor_10Rings en
## celda (240,75)): esquina izquierda L (233,77) con ángulo 0xC0.
## Sin _landing_angle: al caer sobre el borde, Sonic entra en bucle de aterrizar
## y soltarse en modo pared 0xC0 durante 35 ticks y acaba dentro del sólido.
func test_caida_esquina_izquierda_plataforma_no_atrapa_ni_entra() -> Variant:
	var m := _map()
	var p := H.make_player(m, ReplayInput.new())
	p.set_pixel_position(3750, 1194)
	p.grounded = false
	var landed := false
	var ungrounded_after_land := 0
	for t in 60:
		p.step()
		if _solid_px(m, p.pixel_x(), p.pixel_y()):
			return _fail(p, "tick %d: centro dentro del sólido en (%d,%d)" % [t + 1, p.pixel_x(), p.pixel_y()])
		if p.grounded:
			if p.ground_angle != 0:
				return _fail(p, "tick %d: aterrizó con ángulo 0x%02X en vez de 0x00" % [t + 1, p.ground_angle])
			landed = true
		elif landed:
			ungrounded_after_land += 1
	p.free()
	if not landed:
		return "no aterrizó sobre la esquina L (233,77)"
	if ungrounded_after_land > 0:
		return "se soltó %d veces tras aterrizar en L (233,77)" % ungrounded_after_land
	return true


## Esquina derecha R (430,83) con ángulo 0x40: sin _landing_angle, oscila entre
## suelo y aire en modo pared 0x40 y acaba deslizándose dentro del bloque sólido.
func test_caida_esquina_derecha_no_atrapa_ni_entra() -> Variant:
	var m := _map()
	var p := H.make_player(m, ReplayInput.new())
	p.set_pixel_position(6893, 1291)
	p.grounded = false
	var landed := false
	var ungrounded_after_land := 0
	for t in 60:
		p.step()
		if _solid_px(m, p.pixel_x(), p.pixel_y()):
			return _fail(p, "tick %d: centro dentro del sólido en (%d,%d)" % [t + 1, p.pixel_x(), p.pixel_y()])
		if p.grounded:
			if p.ground_angle != 0:
				return _fail(p, "tick %d: aterrizó con ángulo 0x%02X en vez de 0x00" % [t + 1, p.ground_angle])
			landed = true
		elif landed:
			ungrounded_after_land += 1
	p.free()
	if not landed:
		return "no aterrizó sobre la esquina R (430,83)"
	if ungrounded_after_land > 0:
		return "se soltó %d veces tras aterrizar en R (430,83)" % ungrounded_after_land
	return true


## Caer con velocidad horizontal sobre la esquina L (233,77) (ángulo 0xC0):
## sin _landing_angle, la rama LANDING_STEEP de _land ponía xsp = 0 (frenado en
## seco sobre una esquina plana sin pared). Con la corrección conserva la
## velocidad y sigue corriendo por la plataforma.
func test_aterrizar_en_esquina_con_velocidad_no_frena() -> Variant:
	var m := _map()
	# Sin entrada en el aire, xsp=+4 px/tick constante: en 15 ticks llega
	# exactamente a x=3750 (pie izquierdo sobre la esquina 0xC0 de (233,77)).
	var p := H.make_player(m, ReplayInput.new())
	p.set_pixel_position(3750 - 60, 1194)
	p.grounded = false
	p.xsp = 4 * 256
	var landed_tick := -1
	for t in 30:
		p.step()
		if _solid_px(m, p.pixel_x(), p.pixel_y()):
			return _fail(p, "tick %d: centro dentro del sólido en (%d,%d)" % [t + 1, p.pixel_x(), p.pixel_y()])
		if p.grounded and landed_tick < 0:
			landed_tick = t + 1
			if p.ground_angle != 0:
				return _fail(p, "tick %d: ángulo 0x%02X al aterrizar, esperado 0x00" % [landed_tick, p.ground_angle])
			if p.gsp < 3 * 256:
				return _fail(p, "tick %d: frenó al aterrizar en esquina (gsp=%d)" % [landed_tick, p.gsp])
	p.free()
	if landed_tick < 0:
		return "no aterrizó sobre la esquina L (233,77)"
	return true


## Si un pie cae en una celda de pared (0xC0) y el otro pie también pisa una
## celda válida (other_dist <= 0), se adopta el ángulo del otro pie; si el otro
## pie está en el aire (other_dist > 0), no lee ranuras viejas y aterriza plano.
func test_landing_angle_usa_otro_pie_solo_si_toca() -> Variant:
	var m := LevelCollisionMap.create(24, 16)
	var corner := TileCollision.make_flat(16)
	corner.angle = C.ANGLE_LEFT_ANGLE
	var slope := TileCollision.make_flat(16)
	slope.angle = 0x10
	m.set_cell(LevelCollisionMap.Layer.A, 10, 8, m.add_tile(corner))
	m.set_cell(LevelCollisionMap.Layer.A, 11, 8, m.add_tile(slope))

	# Caso 1: pie izquierdo en (10,8) (0xC0), pie derecho en (11,8) (0x10).
	var p1 := H.make_player(m, ReplayInput.new())
	p1.set_pixel_position(170, 96)  # 170 - 9 = 161 (cx 10), 170 + 9 = 179 (cx 11)
	p1.grounded = false
	for _t in 20:
		p1.step()
		if p1.grounded:
			break
	var ang1 := p1.ground_angle
	p1.free()
	if ang1 != 0x10:
		return "con ambos pies tocando: ángulo 0x%02X, esperado 0x10" % ang1

	# Caso 2: pie derecho en (10,8) (0xC0), pie izquierdo en el aire (cx 9 vacío).
	# Dejamos una ranura vieja con 0x20 en SLOT_SECONDARY para comprobar que no se lee.
	var p2 := H.make_player(m, ReplayInput.new())
	p2.set_pixel_position(154, 96)  # 154 + 9 = 163 (cx 10), 154 - 9 = 145 (cx 9 vacío)
	p2.grounded = false
	p2._angle_slots[p2.SLOT_SECONDARY] = 0x20
	for _t in 20:
		p2.step()
		if p2.grounded:
			break
	var ang2 := p2.ground_angle
	p2.free()
	if ang2 != 0:
		return "con un solo pie tocando: ángulo 0x%02X, esperado 0x00" % ang2
	return true


## Pared real en Final Fall Acto 1: columna vertical en cx=503, cy=116..118
## (la celda base (503,118) tiene ángulo 0x3D). Al correr hacia la izquierda
## contra ella, Sonic debe frenar (gsp=0, pushing=true) sin entrar en el sólido.
func test_pared_real_sigue_frenando() -> Variant:
	var m := _map()
	var p := H.make_player(m, ReplayInput.new().add(InputState.make(true, false), 30))
	p.set_pixel_position(8088, 1882)
	p.grounded = true
	p.gsp = -5 * 256
	var braked := false
	for t in 30:
		p.step()
		if _solid_px(m, p.pixel_x(), p.pixel_y()):
			return _fail(p, "tick %d: atravesó la pared real en (%d,%d)" % [t + 1, p.pixel_x(), p.pixel_y()])
		if p.gsp == 0 and p.pushing:
			braked = true
			break
	p.free()
	if not braked:
		return "no frenó contra la pared real de cx=503"
	return true
