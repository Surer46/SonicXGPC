class_name CosmicBody
extends RefCounted
## Puente de estado entre Player y CosmicTerrain.
## Una sola responsabilidad: empaquetar el estado en un PackedInt64Array y
## escribir de vuelta en Player solo los campos que cada operación puede cambiar.
##
## El orden de Field debe coincidir exactamente con enum Campo en
## cosmic/godot/registro.cpp.

enum Field {
	X_SUB = 0,
	Y_SUB,
	XSP,
	YSP,
	GSP,
	GROUND_ANGLE,
	GROUNDED,
	PUSHING,
	ROLLING,
	ON_OBJECT,
	CAPA,
	WIDTH_RADIUS,
	HEIGHT_RADIUS,
	ANCHO_PERSONAJE,
	ALTO_PERSONAJE,
	STAND_RISE,
	RANURA_0,
	RANURA_1,
	CRUZADO_0,
	CRUZADO_1,
	TOTAL_ENTRADA,
	RESULTADO = TOTAL_ENTRADA,
	TOTAL_SALIDA,
}

static var _buf: PackedInt64Array = _make_buf()


static func _make_buf() -> PackedInt64Array:
	var b := PackedInt64Array()
	b.resize(Field.TOTAL_ENTRADA)
	return b


static func pack(p: Player) -> PackedInt64Array:
	if _buf.size() != Field.TOTAL_ENTRADA:
		_buf.resize(Field.TOTAL_ENTRADA)
	_fill(p, _buf)
	return _buf


static func _fill(p: Player, b: PackedInt64Array) -> void:
	b[Field.X_SUB] = p.x_sub
	b[Field.Y_SUB] = p.y_sub
	b[Field.XSP] = p.xsp
	b[Field.YSP] = p.ysp
	b[Field.GSP] = p.gsp
	b[Field.GROUND_ANGLE] = p.ground_angle
	b[Field.GROUNDED] = 1 if p.grounded else 0
	b[Field.PUSHING] = 1 if p.pushing else 0
	b[Field.ROLLING] = 1 if p.rolling else 0
	b[Field.ON_OBJECT] = 1 if p.on_object else 0
	b[Field.CAPA] = p.collision_layer_index
	b[Field.WIDTH_RADIUS] = p.width_radius
	b[Field.HEIGHT_RADIUS] = p.height_radius
	if p.character != null:
		b[Field.ANCHO_PERSONAJE] = p.character.width_radius
		b[Field.ALTO_PERSONAJE] = p.character.height_radius
	else:
		b[Field.ANCHO_PERSONAJE] = p.width_radius
		b[Field.ALTO_PERSONAJE] = p.height_radius
	b[Field.STAND_RISE] = p.stand_rise()
	b[Field.RANURA_0] = p._angle_slots[0]
	b[Field.RANURA_1] = p._angle_slots[1]
	b[Field.CRUZADO_0] = p._sensors.crossed_angles[0]
	b[Field.CRUZADO_1] = p._sensors.crossed_angles[1]


static func write_crossed(p: Player, out: PackedInt64Array) -> void:
	p._sensors.crossed_angles[0] = out[Field.CRUZADO_0]
	p._sensors.crossed_angles[1] = out[Field.CRUZADO_1]


static func write_track(p: Player, out: PackedInt64Array) -> void:
	p.x_sub = out[Field.X_SUB]
	p.y_sub = out[Field.Y_SUB]
	p.ground_angle = out[Field.GROUND_ANGLE]
	p.xsp = out[Field.XSP]
	p.ysp = out[Field.YSP]
	p.grounded = out[Field.GROUNDED] != 0
	p.pushing = out[Field.PUSHING] != 0
	p.gsp = out[Field.GSP]
	p._angle_slots[0] = out[Field.RANURA_0]
	p._angle_slots[1] = out[Field.RANURA_1]
	p._sensors.crossed_angles[0] = out[Field.CRUZADO_0]
	p._sensors.crossed_angles[1] = out[Field.CRUZADO_1]


static func write_keep_center_out(p: Player, out: PackedInt64Array) -> void:
	p.x_sub = out[Field.X_SUB]
	p.y_sub = out[Field.Y_SUB]
	p.xsp = out[Field.XSP]
	p.ysp = out[Field.YSP]
	p.gsp = out[Field.GSP]


static func write_check_walls(p: Player, out: PackedInt64Array) -> void:
	p.xsp = out[Field.XSP]
	p.ysp = out[Field.YSP]
	p.gsp = out[Field.GSP]
	p.pushing = out[Field.PUSHING] != 0
	p._angle_slots[0] = out[Field.RANURA_0]
	p._angle_slots[1] = out[Field.RANURA_1]
	p._sensors.crossed_angles[0] = out[Field.CRUZADO_0]
	p._sensors.crossed_angles[1] = out[Field.CRUZADO_1]


static func write_angle_pos(p: Player, out: PackedInt64Array) -> void:
	p.x_sub = out[Field.X_SUB]
	p.y_sub = out[Field.Y_SUB]
	p.ground_angle = out[Field.GROUND_ANGLE]
	p.grounded = out[Field.GROUNDED] != 0
	p.pushing = out[Field.PUSHING] != 0
	p._angle_slots[0] = out[Field.RANURA_0]
	p._angle_slots[1] = out[Field.RANURA_1]
	p._sensors.crossed_angles[0] = out[Field.CRUZADO_0]
	p._sensors.crossed_angles[1] = out[Field.CRUZADO_1]
