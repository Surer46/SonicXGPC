extends RefCounted
## Bloque A41b: esquinas de plataformas planas y bases de pared en L corregidas
## en los datos de colisión (build_collision.py -> act1.json), manteniendo el
## motor de player.gd fiel a Sonic 2 para no romper los loops (regresión Loop 3).

const H := preload("res://engine/tests/helpers.gd")
const C := preload("res://engine/physics_constants.gd")
const ACT1 := "res://assets/final_fall/collision/act1.json"

static var _act1: LevelCollisionMap = null


static func _map() -> LevelCollisionMap:
	if _act1 == null:
		_act1 = LevelCollisionMap.load_json(ACT1)
	return _act1


static func _solid_px(m: LevelCollisionMap, px: int, py: int, layer: int = LevelCollisionMap.Layer.A) -> bool:
	var t := m.get_cell_at(layer, px, py)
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
## celda (240,75)): la esquina izquierda L (233,77) debe llevar ángulo 0x00 en
## los datos para que Sonic aterrice plano sin entrar en modo pared 0xC0.
func test_caida_esquina_izquierda_plataforma_no_atrapa_ni_entra() -> Variant:
	var m := _map()
	var cell := m.get_cell(LevelCollisionMap.Layer.A, 233, 77)
	if cell == null or cell.angle != 0:
		return "L (233,77) en act1.json tiene ángulo %s, esperado 0x00" % [
			("0x%02X" % cell.angle) if cell != null else "null"
		]
	var p := H.make_player(m, ReplayInput.new())
	p.set_pixel_position(3750, 1194)
	p.grounded = false
	var landed := false
	var ungrounded_after_land := 0
	for t in 60:
		p.step()
		if _solid_px(m, p.pixel_x(), p.pixel_y(), p.collision_layer_index):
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


## Esquina derecha R (430,83): debe llevar ángulo 0x00 en los datos para que
## Sonic aterrice plano sin oscilar ni deslizarse dentro del bloque sólido.
func test_caida_esquina_derecha_no_atrapa_ni_entra() -> Variant:
	var m := _map()
	var cell := m.get_cell(LevelCollisionMap.Layer.A, 430, 83)
	if cell == null or cell.angle != 0:
		return "R (430,83) en act1.json tiene ángulo %s, esperado 0x00" % [
			("0x%02X" % cell.angle) if cell != null else "null"
		]
	var p := H.make_player(m, ReplayInput.new())
	p.set_pixel_position(6893, 1291)
	p.grounded = false
	var landed := false
	var ungrounded_after_land := 0
	for t in 60:
		p.step()
		if _solid_px(m, p.pixel_x(), p.pixel_y(), p.collision_layer_index):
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


## Caer con velocidad horizontal (|xsp| >= 4*256) y cuadrante vertical q == 0
## (entrando por PlayerAir.land, no por _hit_ceiling_or_floor) sobre la esquina L (233,77):
## si la celda tuviera 0xC0, la rama LANDING_STEEP de PlayerAir.land pondría xsp = 0 y
## gsp = -ysp. Con ángulo 0x00 en los datos, conserva gsp = xsp y sigue avanzando.
func test_aterrizar_en_esquina_con_velocidad_no_frena() -> Variant:
	var m := _map()
	# Con xsp=+4*256 y ysp inicial=+5*256 desde (3750-16, 1194), en 4 ticks x llega
	# exactamente a 3750 (pie izquierdo sobre L (233,77)) con ysp > |xsp| (q == 0).
	var p := H.make_player(m, ReplayInput.new())
	p.set_pixel_position(3750 - 16, 1194)
	p.grounded = false
	p.xsp = 4 * 256
	p.ysp = 5 * 256
	var landed_tick := -1
	var landing_q := -1
	var landing_pre_xsp := 0
	for t in 20:
		var was_air := not p.grounded
		var pre_xsp := p.xsp
		var pre_ysp := mini(p.ysp + C.GRAVITY, C.MAX_FALL_SPEED)
		p.step()
		if _solid_px(m, p.pixel_x(), p.pixel_y(), p.collision_layer_index):
			return _fail(p, "tick %d: centro dentro del sólido en (%d,%d)" % [t + 1, p.pixel_x(), p.pixel_y()])
		if was_air and p.grounded and landed_tick < 0:
			landed_tick = t + 1
			landing_q = (MdTrig.calc_angle(pre_xsp, pre_ysp) - C.ANGLE_QUADRANT_ROUND) & C.ANGLE_QUADRANT_MASK
			landing_pre_xsp = pre_xsp
			if p.ground_angle != 0:
				return _fail(p, "tick %d: ángulo 0x%02X al aterrizar, esperado 0x00" % [landed_tick, p.ground_angle])
			if p.gsp < 3 * 256:
				return _fail(p, "tick %d: frenó al aterrizar en esquina (gsp=%d)" % [landed_tick, p.gsp])
		elif landed_tick > 0 and t + 1 <= landed_tick + 5:
			if not p.grounded:
				return _fail(p, "tick %d: se soltó tras aterrizar en L (233,77)" % [t + 1])
			if p.gsp < 3 * 256:
				return _fail(p, "tick %d: perdió velocidad tras aterrizar (gsp=%d)" % [t + 1, p.gsp])
	p.free()
	if landed_tick < 0:
		return "no aterrizó sobre la esquina L (233,77)"
	if landing_q != 0:
		return "aterrizó con q=0x%02X en vez de 0x00 (PlayerAir.land)" % landing_q
	if absi(landing_pre_xsp) < 4 * 256:
		return "aterrizó con |xsp|=%d < 4*256" % absi(landing_pre_xsp)
	return true


## Base de pared en L sobre suelo plano (578,72): al caer pegado a la pared
## derecha de (578,70..71) y aterrizar en el suelo inferior, Sonic debe aterrizar
## con ángulo 0x00 sin entrar en modo pared 0x40 ni atravesar el suelo.
func test_base_pared_en_L_no_mete_en_solido() -> Variant:
	var m := _map()
	var cell := m.get_cell(LevelCollisionMap.Layer.A, 578, 72)
	if cell == null or cell.angle != 0:
		return "base en L (578,72) tiene ángulo %s, esperado 0x00" % [
			("0x%02X" % cell.angle) if cell != null else "null"
		]
	var p := H.make_player(m, ReplayInput.new())
	p.set_pixel_position(9263, 1086)
	p.grounded = false
	var landed := false
	for t in 35:
		p.step()
		if _solid_px(m, p.pixel_x(), p.pixel_y(), p.collision_layer_index):
			return _fail(p, "tick %d: atravesó el suelo en (%d,%d)" % [t + 1, p.pixel_x(), p.pixel_y()])
		if p.grounded:
			if p.ground_angle != 0:
				return _fail(p, "tick %d: aterrizó con ángulo 0x%02X en base de pared" % [t + 1, p.ground_angle])
			landed = true
	p.free()
	if not landed:
		return "no aterrizó en el suelo bajo (578,70)"
	return true


## Regresión Loop 3 (auditoría A41, caso 1): entrando desde suelo plano en
## (3520, 2221) con gsp=6*256 y manteniendo derecha 20 ticks, Sonic sube el
## Loop 3, cae sobre la pared interior derecha ((235,134)/(236,134), ángulo 0xC0)
## y se desliza por la curva hasta el suelo inferior en vez de quedar parado.
func test_loop3_desde_suelo_desliza_por_pared() -> Variant:
	var m := _map()
	for coord in [[235, 134], [236, 134]]:
		var c := m.get_cell(LevelCollisionMap.Layer.A, coord[0], coord[1])
		if c == null or c.angle != 0xC0:
			return "Loop 3 (%d,%d) cambió de ángulo (%s), debe seguir en 0xC0" % [
				coord[0], coord[1], ("0x%02X" % c.angle) if c != null else "null"
			]
	var p := H.make_player(m, ReplayInput.new().add(InputState.make(false, true), 20).add(InputState.make(false, false), 110))
	p.collision_layer_index = LevelCollisionMap.Layer.A
	p.use_map_switchers = true
	p.set_pixel_position(3520, 2221)
	p.grounded = true
	p.gsp = 6 * 256
	var landed_on_wall := false
	for _t in 130:
		var was_air := not p.grounded
		p.step()
		if was_air and p.grounded and p.ground_angle == 0xC0 and p.gsp < 0:
			landed_on_wall = true
	var end_x := p.pixel_x()
	var end_y := p.pixel_y()
	var end_gsp := p.gsp
	p.free()
	if not landed_on_wall:
		return "no aterrizó en la pared 0xC0 del Loop 3 deslizando hacia abajo"
	if end_x > 3660 or end_y < 2200:
		return "quedó parado en la pared del Loop 3 en (%d,%d) gsp=%d" % [end_x, end_y, end_gsp]
	return true


## Regresión Loop 3 (auditoría A41, caso 2): caída directa dentro del Loop 3
## desde (3766, 2120) con ysp=6*256 (capa A). Debe aterrizar en modo pared 0xC0
## y deslizar por la curva hasta el fondo, no clavarse plano con gsp=0.
func test_loop3_caida_directa_desliza_por_pared() -> Variant:
	var m := _map()
	var p := H.make_player(m, ReplayInput.new())
	p.collision_layer_index = LevelCollisionMap.Layer.A
	p.set_pixel_position(3766, 2120)
	p.grounded = false
	p.ysp = 6 * 256
	var landed_on_wall := false
	for _t in 15:
		var was_air := not p.grounded
		p.step()
		if was_air and p.grounded and p.ground_angle == 0xC0 and p.gsp < -4 * 256:
			landed_on_wall = true
	var end_x := p.pixel_x()
	var end_y := p.pixel_y()
	var end_gsp := p.gsp
	p.free()
	if not landed_on_wall:
		return "caída en Loop 3 no aterrizó con ángulo 0xC0 y gsp < -4*256"
	if end_x > 3730 or end_y < 2190 or end_gsp > -4 * 256:
		return "caída en Loop 3 se clavó en (%d,%d) gsp=%d" % [end_x, end_y, end_gsp]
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
		if _solid_px(m, p.pixel_x(), p.pixel_y(), p.collision_layer_index):
			return _fail(p, "tick %d: atravesó la pared real en (%d,%d)" % [t + 1, p.pixel_x(), p.pixel_y()])
		if p.gsp == 0 and p.pushing:
			braked = true
			break
	p.free()
	if not braked:
		return "no frenó contra la pared real de cx=503"
	return true
