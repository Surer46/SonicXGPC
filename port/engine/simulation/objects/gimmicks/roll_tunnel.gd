class_name RollTunnel
extends RefCounted
## Túneles que hacen rodar y empujan hacia la derecha (A191; F10 G214
## #2042-#2046). Las piezas son las del layout marcadas "roll_tunnel"
## (cualificador 80 del original); cuenta su máscara de píxeles. El estado es de
## cada jugador (Player.in_roll_tunnel).
##   #2043: apoyado y el sensor de abajo toca una pieza -> P = 1.
##   #2044: con P == 1 y B < 7, B += 0.5 por tick, en cualquier sentido.
##   #2045: con P == 1, sin control y rodando (M = 6).
##   #2046 / #2042: un sonido al entrar y otro al salir (sensor sin pieza).

const C = preload("res://engine/physics_constants.gd")

## {origin: Vector2i, mask: Image} por pieza; origin es su esquina superior izquierda.
var _pieces: Array[Dictionary] = []


func add_piece(origin: Vector2i, mask: Image) -> void:
	_pieces.append({"origin": origin, "mask": mask})


func is_empty() -> bool:
	return _pieces.is_empty()


## Algún píxel sólido de una pieza cae dentro de rect.
func touches(rect: Rect2i) -> bool:
	for piece in _pieces:
		var origin: Vector2i = piece["origin"]
		var mask: Image = piece["mask"]
		var area := rect.intersection(Rect2i(origin, mask.get_size()))
		for y in range(area.position.y, area.end.y):
			for x in range(area.position.x, area.end.x):
				if mask.get_pixel(x - origin.x, y - origin.y).a > 0.0:
					return true
	return false


## Sensor de abajo de p: una franja bajo los pies, girada según el cuadrante del
## suelo (en el aire, hacia abajo).
static func sensor_rect(p: Player) -> Rect2i:
	var angle := p.ground_angle if p.grounded else 0
	var quadrant := ((angle + C.ANGLE_QUADRANT_ROUND) & C.ANGLE_QUADRANT_MASK) / C.ANGLE_RIGHT_ANGLE
	var near := p.height_radius
	var length := C.ROLL_TUNNEL_SENSOR_DEPTH
	var side := p.width_radius
	var center := Vector2i(p.pixel_x(), p.pixel_y())
	match quadrant:
		1:  # suelo a la izquierda
			return Rect2i(center + Vector2i(-near - length, -side), Vector2i(length, side * 2 + 1))
		2:  # suelo arriba
			return Rect2i(center + Vector2i(-side, -near - length), Vector2i(side * 2 + 1, length))
		3:  # suelo a la derecha
			return Rect2i(center + Vector2i(near, -side), Vector2i(length, side * 2 + 1))
	return Rect2i(center + Vector2i(-side, near), Vector2i(side * 2 + 1, length))


## Tras el paso de p.
func update_player(p: Player) -> void:
	if p.dead or p.hurt or p.drowning:
		p.in_roll_tunnel = false
		return
	if not p.in_roll_tunnel:
		if not p.grounded or not touches(sensor_rect(p)):
			return
		p.enter_roll_tunnel()
	elif not touches(sensor_rect(p)):
		p.exit_roll_tunnel()
		return
	if p.grounded and p.gsp < C.ROLL_TUNNEL_SPEED:
		p.gsp += C.ROLL_TUNNEL_ACCEL
