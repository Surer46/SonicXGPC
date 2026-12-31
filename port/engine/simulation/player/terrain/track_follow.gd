class_name TrackFollow
extends RefCounted
## A507 (se aparta de S2): a mucha velocidad, una curva cerrada no cabe en un
## solo paso. AnglePos deja en el aire un paso largo (queda más lejos que su
## tope de pegado) y el sensor de empuje, que mira el tick entero por delante,
## toma el final vertical de la curva por un muro. Cuando el paso normal ya ha
## fallado, se recorre el tick en pasos cortos para saber si la pista sigue.
## Con el paso normal bueno no se llama: la física de S2 no cambia.
##
## Funciones estáticas sobre un Player; el estado es suyo (regla 6c).

const C = preload("res://engine/physics_constants.gd")


## El paso que salió de (x0, y0, angle0) con la velocidad gsp0 ha fallado: se ha
## soltado o se va a parar hundido. Si en pasos cortos la pista sigue, lo deja al
## final de ese recorrido y devuelve true: en las curvas hacia dentro y en las de
## fuera que acaban empinadas (_ends_steep). Si no, no toca nada: en cimas de
## lomas y puntas de rampa sale volando, como en Sonic 2.
static func keep_on_track(p: Player, x0: int, y0: int, angle0: int, gsp0: int) -> bool:
	var native := p.collision_map.native_terrain() if p.collision_map != null else null
	if native != null:
		var out: PackedInt64Array = native.keep_on_track(CosmicBody.pack(p), x0, y0, angle0, gsp0)
		CosmicBody.write_track(p, out)
		return out[CosmicBody.Field.RESULTADO] != 0
	var lost := _save(p)
	p.x_sub = x0
	p.y_sub = y0
	p.ground_angle = angle0
	p.gsp = gsp0
	p.grounded = true
	var steps := _step_count(p)
	if steps > 1:
		var start := _save(p)
		var on_track := _walk(p, steps, steps) and (_is_inward(p, angle0) or _ends_steep(angle0, p.ground_angle))
		if not on_track:
			_restore(p, start)
			on_track = _walk_fine_inward(p, angle0, 0)
		if on_track:
			_set_speed(p)
			return true
	_restore(p, lost)
	return false


## True si lo que hay delante es una curva hacia dentro de la pista y no un
## muro. Mira un paso corto más que el tick y no mueve al jugador.
static func curves_ahead(p: Player) -> bool:
	var native := p.collision_map.native_terrain() if p.collision_map != null else null
	if native != null:
		var out: PackedInt64Array = native.curves_ahead(CosmicBody.pack(p))
		CosmicBody.write_crossed(p, out)
		return out[CosmicBody.Field.RESULTADO] != 0
	var steps := _step_count(p)
	if steps < 2 or p.on_object:
		return false
	var angle0 := p.ground_angle
	var saved := _save(p)
	var inward := _walk(p, steps, steps + 1) and _is_inward(p, angle0)
	_restore(p, saved)
	if not inward:
		saved = _save(p)
		inward = _walk_fine_inward(p, angle0, 1)
		_restore(p, saved)
	return inward


## True si desde (x0, y0, angle0) bajando hacia floor_y la pista sigue en
## curva hacia dentro hasta el suelo (cuarto de tubo, bajada de giro de 360) y
## no acaba en esquina de pared a piso plano. No mueve al jugador.
static func curves_to_floor(p: Player, x0: int, y0: int, angle0: int, gsp0: int, floor_y: int) -> bool:
	var native := p.collision_map.native_terrain() if p.collision_map != null else null
	if native != null:
		var out: PackedInt64Array = native.curves_to_floor(CosmicBody.pack(p), x0, y0, angle0, gsp0, floor_y)
		CosmicBody.write_crossed(p, out)
		return out[CosmicBody.Field.RESULTADO] != 0
	if p.on_object:
		return false
	var saved := _save(p)
	p.x_sub = x0
	p.y_sub = y0
	p.ground_angle = angle0
	p.gsp = gsp0
	p.grounded = true
	var steps := maxi(_count_steps(p, C.TRACK_FINE_STEP_SUB), 1)
	var max_steps := steps + maxi(floor_y - (y0 >> C.SUBPIXEL_SHIFT), 0) + 1
	var curved := _walk_to_floor_curve(p, steps, max_steps, angle0, floor_y)
	_restore(p, saved)
	return curved


static func _walk_to_floor_curve(p: Player, steps: int, max_steps: int, angle0: int, floor_y: int) -> bool:
	var sign_g := signi(p.gsp)
	for i in max_steps:
		_set_speed(p)
		p.x_sub += p.xsp / steps
		p.y_sub += p.ysp / steps
		var before := p.ground_angle
		if PlayerTerrain.angle_pos(p) or not p.grounded or PlayerTerrain._angle_gap(p, before) > C.TRACK_MAX_TURN:
			return false
		var turn := PlayerTerrain.sbyte(p.ground_angle - angle0) * sign_g
		if turn < 0 and PlayerTerrain.round_quadrant(p.ground_angle) == 0:
			return true
		if p.pixel_y() >= floor_y:
			return false
	return false


## Pasos cortos en que se reparte el tick: más cortos si se sale del techo.
static func _step_count(p: Player) -> int:
	var ceiling := absi(PlayerTerrain.sbyte(p.ground_angle)) > C.TRACK_WALL_SLOPE
	return _count_steps(p, C.TRACK_FINE_STEP_SUB if ceiling else C.TRACK_STEP_SUB)


static func _count_steps(p: Player, step: int) -> int:
	return (absi(p.gsp) + step - 1) / step


## A522: en una curva de banda fina un paso de 4 px puede quedar hundido donde
## uno de 2 px pasa. Segundo intento, solo para curvas hacia dentro que acaban
## empinadas: sin eso cambian lomas de Final Fall 2 y muros en llano de Final
## Fall 1. extra mira pasos de más.
static func _walk_fine_inward(p: Player, angle0: int, extra: int) -> bool:
	var steps := _count_steps(p, C.TRACK_FINE_STEP_SUB)
	return _walk(p, steps, steps + extra) and _is_inward(p, angle0) and _ends_steep(angle0, p.ground_angle)


## Avanza count pasos de 1/steps de tick, con AnglePos en cada uno. False en
## cuanto se hunde, se suelta o un paso gira demasiado.
static func _walk(p: Player, steps: int, count: int) -> bool:
	for i in count:
		_set_speed(p)
		p.x_sub += p.xsp / steps
		p.y_sub += p.ysp / steps
		var before := p.ground_angle
		if PlayerTerrain.angle_pos(p) or not p.grounded or PlayerTerrain._angle_gap(p, before) > C.TRACK_MAX_TURN:
			return false
	return true


static func _set_speed(p: Player) -> void:
	PlayerGround.traction(p)
	if p.rolling:
		p.xsp = clampi(p.xsp, -C.ROLL_X_SPEED_CAP, C.ROLL_X_SPEED_CAP)


## True si de angle0 al ángulo actual la pista se ha curvado hacia el lado del
## que pisa.
static func _is_inward(p: Player, angle0: int) -> bool:
	var turn := PlayerTerrain.sbyte(p.ground_angle - angle0)
	return turn * signi(p.gsp) < 0


## True si la pista acaba empinada: más de 45° y no menos que al empezar. Desde
## el techo la inclinación baja al llegar a la pared, así que allí basta con que
## no baje de la vertical.
static func _ends_steep(angle0: int, angle1: int) -> bool:
	var slope := absi(PlayerTerrain.sbyte(angle1))
	var start := mini(absi(PlayerTerrain.sbyte(angle0)), C.TRACK_WALL_SLOPE)
	return slope > C.TRACK_STEEP_SLOPE and slope >= start


static func _save(p: Player) -> Array:
	return [p.x_sub, p.y_sub, p.ground_angle, p.xsp, p.ysp, p.grounded, p.pushing, p._angle_slots.duplicate(), p.gsp]


static func _restore(p: Player, s: Array) -> void:
	p.x_sub = s[0]
	p.y_sub = s[1]
	p.ground_angle = s[2]
	p.xsp = s[3]
	p.ysp = s[4]
	p.grounded = s[5]
	p.pushing = s[6]
	p._angle_slots = s[7]
	p.gsp = s[8]
