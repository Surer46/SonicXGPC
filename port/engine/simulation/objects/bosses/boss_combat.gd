class_name BossCombat
extends RefCounted
## Reglas de golpes y rebotes comunes a todos los jefes: estado del jugador,
## sensores de Fusion contra el cuerpo, velocidad de rebote y suelo de lo que el
## jefe lanza. Sin estado.

const C = preload("res://engine/physics_constants.gd")


## Super (Player_Others A == 1, #913). El meta "super" lo usan todavía las
## pruebas de jefes anteriores a la forma.
static func is_super(p: Player) -> bool:
	return p != null and (p.super_form.active or bool(p.get_meta("super", false)))


## Player_MovementValues Z == 1: el jugador ataca.
static func is_attacking(p: Player) -> bool:
	return p.rolling or p.spindash or is_super(p)


## Touch_Enemy de S3 con un jefe: el golpe desde abajo (Player.character
## hits_from_below) invierte las velocidades. true si le dio.
static func strike_from_below(p: Player, body: Rect2i) -> bool:
	if not p.character.hits_from_below(p, body.get_center()) \
			or not LevelTriggers.character_sensor_box(p).intersects(body):
		return false
	p.xsp = -p.xsp
	p.ysp = -p.ysp
	p.gsp = -p.gsp
	return true


static func bottom_sensor(p: Player) -> Rect2i:
	var m := C.FANG_SENSOR_BOTTOM_MARGIN
	return Rect2i(p.pixel_x() - C.FANG_SENSOR_BOTTOM_HALF_W, p.pixel_y() + p.height_radius - m,
		C.FANG_SENSOR_BOTTOM_HALF_W * 2 + 1, m * 2 + 1)


## side: -1 = Player_SensorLeftBig, 1 = Player_SensorRightBig.
static func side_sensor(p: Player, side: int) -> Rect2i:
	var hw := C.FANG_SENSOR_SIDE_HALF_W
	var hh := C.FANG_SENSOR_SIDE_HALF_H
	return Rect2i(p.pixel_x() + side * C.FANG_SENSOR_SIDE_DX - hw,
		p.pixel_y() + C.FANG_SENSOR_SIDE_DY - hh, hw * 2, hh * 2)


## Player_MovementValues B: velocidad horizontal.
static func speed_x(p: Player) -> int:
	return p.gsp if p.grounded else p.xsp


static func set_speed_x(p: Player, v: int) -> void:
	if p.grounded:
		p.gsp = v
	else:
		p.xsp = v


static func in_floor(level: Level, px: int, py: int) -> bool:
	return TileSensor.object_floor_dist(level.collision_map, LevelCollisionMap.Layer.A, px, py, 0) < 0
