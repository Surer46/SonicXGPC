class_name BouncyRabbitBase
extends Badnik
## Base común de los conejos saltarines (A372; docs/eventos/peak-panic-objetos.md).
##
## Estados: en suelo (airborne = false) y en salto (airborne = true).
## - En suelo, con el jugador más cercano en +-170 x / +-130 y, suma 1 por tick
##   a wait_count (#1664/#1665, #1685/#1686). Fuera de rango pausa la cuenta.
## - Al superar 20 + wait_random (o 30 fijo en la variante sin azar), salta con
##   ysp = -5 px/tick, xsp = +-1 px/tick y animación 1 (#1666-#1669, #1687-#1690).
##   La dirección sigue al jugador salvo al solapar un tope (turn_left /
##   turn_right), que fuerza izquierda o derecha.
## - En el aire suma gravedad (+0,15 px/tick^2) hasta 4 px/tick (#1670, #1691),
##   vuelve a animación 0 cuando ysp > 3 px/tick (#1674, #1695) y avanza xsp
##   (#1675, #1696).
## - Aterriza al bajar sobre terreno (ysp > 0 y d <= 0): ysp = 0, animación 0 y
##   sortea nuevo wait_random con Level.next_random() (#1671, #1692).
## - Si queda hundido en el suelo sube 1 px hasta 10 veces (#1672-#1673,
##   #1693-#1694; A2 #332-#333).
## - Defecto 9 corregido: cada instancia usa su propio wait_random.

var airborne := false
var jump_anim := false
var xsp := 0
var ysp := 0
var wait_count := 0
var wait_random := 0
var fixed_wait := false

var _rng_ready := false
var _y_radius := C.RABBIT_Y_RADIUS
var _turn_left_zones: Array[Rect2i] = []
var _turn_right_zones: Array[Rect2i] = []


## Asigna los topes invisibles que fuerzan el salto a izquierda o derecha.
func set_turn_zones(left_zones: Array[Rect2i], right_zones: Array[Rect2i]) -> void:
	_turn_left_zones = left_zones
	_turn_right_zones = right_zones


func _think(level: Node) -> void:
	if airborne:
		_step_airborne(level)
	else:
		_step_grounded(level)


func _step_airborne(level: Node) -> void:
	y_sub += ysp
	y = y_sub >> C.SUBPIXEL_SHIFT
	if ysp < C.RABBIT_MAX_FALL_YSP:
		ysp = mini(ysp + C.RABBIT_GRAVITY, C.RABBIT_MAX_FALL_YSP)
	var map: LevelCollisionMap = level.collision_map
	if ysp > 0 and map != null:
		var d := TileSensor.object_floor_dist(map, LevelCollisionMap.Layer.A, x, y, _y_radius)
		if d <= 0:
			airborne = false
			ysp = 0
			xsp = 0
			jump_anim = false
			if not fixed_wait:
				wait_random = level.next_random(C.RABBIT_WAIT_RANDOM)
			_push_out_of_floor(map)
			return
	if ysp > C.RABBIT_FALL_ANIM_YSP:
		jump_anim = false
	x_sub += xsp
	x = x_sub >> C.SUBPIXEL_SHIFT


func _step_grounded(level: Node) -> void:
	var map: LevelCollisionMap = level.collision_map
	if map != null:
		_push_out_of_floor(map)
	if not _rng_ready and not fixed_wait:
		wait_random = level.next_random(C.RABBIT_WAIT_RANDOM)
		_rng_ready = true
	var p := nearest_player(level)
	if not in_range(p, C.RABBIT_RANGE_X, C.RABBIT_RANGE_Y):
		return
	wait_count += 1
	var limit := C.RABBIT_GROUND_WAIT if fixed_wait else C.RABBIT_WAIT_BASE + wait_random
	if wait_count <= limit:
		return
	var dir := _jump_direction(p)
	if dir == 0:
		return
	wait_count = 0
	ysp = C.RABBIT_JUMP_YSP
	xsp = dir * C.RABBIT_JUMP_XSP
	facing_left = dir < 0
	airborne = true
	jump_anim = true


func _jump_direction(p: Player) -> int:
	if _overlaps_any(_turn_left_zones):
		return -1
	if _overlaps_any(_turn_right_zones):
		return 1
	if p.pixel_x() > x:
		return 1
	if p.pixel_x() < x:
		return -1
	return 0


func _overlaps_any(zones: Array[Rect2i]) -> bool:
	if zones.is_empty():
		return false
	var box := Rect2i(x - touch_hw, y - touch_hh, touch_hw * 2, touch_hh * 2)
	for z: Rect2i in zones:
		if box.intersects(z):
			return true
	return false


func _push_out_of_floor(map: LevelCollisionMap) -> void:
	for i in C.RABBIT_FLOOR_PUSH_MAX:
		var d := TileSensor.object_floor_dist(map, LevelCollisionMap.Layer.A, x, y, _y_radius)
		if d >= 0:
			break
		y -= 1
		y_sub = y << C.SUBPIXEL_SHIFT


func _reset_state() -> void:
	airborne = false
	jump_anim = false
	xsp = 0
	ysp = 0
	wait_count = 0
	wait_random = 0
	_rng_ready = false
