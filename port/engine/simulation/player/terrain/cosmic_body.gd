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
	## Las operaciones del terreno cruzan hasta aquí y devuelven además:
	RESULTADO = TOTAL_ENTRADA,
	TOTAL_SALIDA,
	## Los movimientos siguen con lo que solo ellos leen o escriben.
	MOVE_LOCK = TOTAL_ENTRADA,
	SPINDASH,
	DROWNING,
	BALANCE,
	ANCHO_RODANDO,
	ALTO_RODANDO,
	JUMPING,
	ROLLJUMPING,
	FACING_LEFT,
	SKIDDING,
	DUCKING,
	SPINDASH_COUNTER,
	HORIZ_SCROLL_DELAY,
	IN_ROLL_TUNNEL,
	CHAIN_BONUS,
	SPRING_LAUNCHED,
	FELL_OUT,
	TOTAL_MOVIMIENTO,
	## Vuelta de un movimiento: estado, corte, avisos y tramo (el tramo solo lo
	## lee el núcleo).
	CORTE = TOTAL_MOVIMIENTO,
	CUANTOS_AVISOS,
	AVISOS,
}

static var _buf: PackedInt64Array = _make_buf(Field.TOTAL_ENTRADA)
static var _moves_buf: PackedInt64Array = _make_buf(Field.TOTAL_MOVIMIENTO)


static func _make_buf(size: int) -> PackedInt64Array:
	var b := PackedInt64Array()
	b.resize(size)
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


## El estado completo para un movimiento. p.character nunca es null aquí.
static func pack_moves(p: Player) -> PackedInt64Array:
	var b := _moves_buf
	_fill(p, b)
	b[Field.MOVE_LOCK] = p.move_lock
	b[Field.SPINDASH] = 1 if p.spindash else 0
	b[Field.DROWNING] = 1 if p.drowning else 0
	b[Field.BALANCE] = p.balance
	b[Field.ANCHO_RODANDO] = p.character.roll_width_radius
	b[Field.ALTO_RODANDO] = p.character.roll_height_radius
	b[Field.JUMPING] = 1 if p.jumping else 0
	b[Field.ROLLJUMPING] = 1 if p.rolljumping else 0
	b[Field.FACING_LEFT] = 1 if p.facing_left else 0
	b[Field.SKIDDING] = 1 if p.skidding else 0
	b[Field.DUCKING] = 1 if p.ducking else 0
	b[Field.SPINDASH_COUNTER] = p.spindash_counter
	b[Field.HORIZ_SCROLL_DELAY] = p.horiz_scroll_delay
	b[Field.IN_ROLL_TUNNEL] = 1 if p.in_roll_tunnel else 0
	b[Field.CHAIN_BONUS] = p.chain_bonus
	b[Field.SPRING_LAUNCHED] = 1 if p.spring_launched else 0
	b[Field.FELL_OUT] = 1 if p.fell_out else 0
	return b


## Lo que un movimiento puede cambiar (on_object, la capa y drowning, no).
static func write_moves(p: Player, out: PackedInt64Array) -> void:
	write_track(p, out)
	p.rolling = out[Field.ROLLING] != 0
	p.width_radius = out[Field.WIDTH_RADIUS]
	p.height_radius = out[Field.HEIGHT_RADIUS]
	p.move_lock = out[Field.MOVE_LOCK]
	p.spindash = out[Field.SPINDASH] != 0
	p.balance = out[Field.BALANCE]
	p.jumping = out[Field.JUMPING] != 0
	p.rolljumping = out[Field.ROLLJUMPING] != 0
	p.facing_left = out[Field.FACING_LEFT] != 0
	p.skidding = out[Field.SKIDDING] != 0
	p.ducking = out[Field.DUCKING] != 0
	p.spindash_counter = out[Field.SPINDASH_COUNTER]
	p.horiz_scroll_delay = out[Field.HORIZ_SCROLL_DELAY]
	p.in_roll_tunnel = out[Field.IN_ROLL_TUNNEL] != 0
	p.chain_bonus = out[Field.CHAIN_BONUS]
	p.spring_launched = out[Field.SPRING_LAUNCHED] != 0
	p.fell_out = out[Field.FELL_OUT] != 0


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
