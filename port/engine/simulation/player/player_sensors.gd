class_name PlayerSensors
extends RefCounted
## Sensores de terreno del jugador (A2, A3, A53).
##
## Pares de sensores (Sonic_CheckFloor, Sonic_CheckCeiling,
## CheckRightCeilingDist, CheckLeftCeilingDist, CheckRightWallDist,
## CheckLeftWallDist) y sensores sueltos (FindFloor / FindWall). Solo leen el
## mapa de colisión y devuelven distancias y ángulos sin conocer a Player ni
## crear objetos por llamada.

const C = preload("res://engine/physics_constants.gd")

## Ranuras de ángulo de los sensores (Primary_Angle / Secondary_Angle de S2).
const SLOT_PRIMARY := 0
const SLOT_SECONDARY := 1

## Salida de ángulo de TileSensor (un elemento; se copia a/desde la ranura).
var _angle_out := [0]

## Por ranura: ángulo de la celda que el último sensor cruzó sin superficie
## (columna o fila vacía) antes de acabar en un bloque marcado (255); 255 si no
## hubo tal celda. Ver PlayerTerrain._sonic_angle (A130).
var crossed_angles: Array[int] = [C.FLAGGED_ANGLE, C.FLAGGED_ANGLE]
var _crossed_out := [0]


# --- Pares de sensores ----------------------------------------------------------

## Sonic_CheckFloor: sensores A/B bajo los pies. Vector3i(más cercano, otro, ángulo).
func check_floor(map: LevelCollisionMap, layer: int, px: int, py: int, width_radius: int, height_radius: int, angle_slots: Array[int]) -> Vector3i:
	var sy := py + height_radius
	var dr := sense_floor(map, layer, px + width_radius, sy, SLOT_PRIMARY, true, angle_slots)
	var dl := sense_floor(map, layer, px - width_radius, sy, SLOT_SECONDARY, true, angle_slots)
	return nearest(dr, dl, 0, angle_slots)


## Sonic_CheckCeiling: sensores C/D sobre la cabeza.
func check_ceiling(map: LevelCollisionMap, layer: int, px: int, py: int, width_radius: int, height_radius: int, angle_slots: Array[int]) -> Vector3i:
	var sy := py - height_radius
	var dr := sense_ceiling(map, layer, px + width_radius, sy, SLOT_PRIMARY, false, angle_slots)
	var dl := sense_ceiling(map, layer, px - width_radius, sy, SLOT_SECONDARY, false, angle_slots)
	return nearest(dr, dl, C.ANGLE_HALF_TURN, angle_slots)


## CheckRightCeilingDist: par de sensores hacia la derecha a x + radio_y.
func check_right_ceiling_dist(map: LevelCollisionMap, layer: int, px: int, py: int, width_radius: int, height_radius: int, angle_slots: Array[int]) -> Vector3i:
	var sx := px + height_radius
	var dr := sense_right_wall(map, layer, sx, py - width_radius, SLOT_PRIMARY, false, angle_slots)
	var dl := sense_right_wall(map, layer, sx, py + width_radius, SLOT_SECONDARY, false, angle_slots)
	return nearest(dr, dl, C.ANGLE_QUADRANT_MASK, angle_slots)


## CheckLeftCeilingDist: par de sensores hacia la izquierda a x - radio_y.
func check_left_ceiling_dist(map: LevelCollisionMap, layer: int, px: int, py: int, width_radius: int, height_radius: int, angle_slots: Array[int]) -> Vector3i:
	var sx := px - height_radius
	var dr := sense_left_wall(map, layer, sx, py - width_radius, SLOT_PRIMARY, false, angle_slots)
	var dl := sense_left_wall(map, layer, sx, py + width_radius, SLOT_SECONDARY, false, angle_slots)
	return nearest(dr, dl, C.ANGLE_RIGHT_ANGLE, angle_slots)


## CheckRightWallDist (sensor F en el aire): x + 10, a la altura del centro.
func check_right_wall_dist(map: LevelCollisionMap, layer: int, px: int, py: int, angle_slots: Array[int]) -> int:
	return sense_right_wall(map, layer, px + C.PUSH_SENSOR_DISTANCE, py, SLOT_PRIMARY, false, angle_slots)


## CheckLeftWallDist (sensor E en el aire): x - 10, a la altura del centro.
func check_left_wall_dist(map: LevelCollisionMap, layer: int, px: int, py: int, angle_slots: Array[int]) -> int:
	return sense_left_wall(map, layer, px - C.PUSH_SENSOR_DISTANCE, py, SLOT_PRIMARY, false, angle_slots)


## Cola común de los pares de sensores: gana el más cercano (empate:
## Secondary); ángulo marcado (255) -> flag_default.
static func nearest(d_primary: int, d_secondary: int, flag_default: int, angle_slots: Array[int]) -> Vector3i:
	var a: int = angle_slots[SLOT_SECONDARY]
	var near := d_secondary
	var other := d_primary
	if d_secondary > d_primary:
		a = angle_slots[SLOT_PRIMARY]
		near = d_primary
		other = d_secondary
	if a == C.FLAGGED_ANGLE:
		a = flag_default
	return Vector3i(near, other, a)


# --- Sensores sueltos (FindFloor / FindWall) ------------------------------------

## top: true = bit top_solid (ve FULL y TOP_ONLY); false = lrb_solid (solo FULL).
func sense_floor(map: LevelCollisionMap, layer: int, sx: int, sy: int, slot: int, top: bool, angle_slots: Array[int]) -> int:
	return find_floor(map, layer, true, sy, sx, C.TILE_SIZE, false, slot, top, angle_slots)


## Techo: la coordenada se invierte dentro de la celda (eori.w #$F) y las
## alturas se niegan (bit de volteo vertical en d6).
func sense_ceiling(map: LevelCollisionMap, layer: int, sx: int, sy: int, slot: int, top: bool, angle_slots: Array[int]) -> int:
	return find_floor(map, layer, true, sy ^ C.TILE_MASK, sx, -C.TILE_SIZE, true, slot, top, angle_slots)


func sense_right_wall(map: LevelCollisionMap, layer: int, sx: int, sy: int, slot: int, top: bool, angle_slots: Array[int]) -> int:
	return find_floor(map, layer, false, sx, sy, C.TILE_SIZE, false, slot, top, angle_slots)


func sense_left_wall(map: LevelCollisionMap, layer: int, sx: int, sy: int, slot: int, top: bool, angle_slots: Array[int]) -> int:
	return find_floor(map, layer, false, sx ^ C.TILE_MASK, sy, -C.TILE_SIZE, true, slot, top, angle_slots)


## FindFloor / FindWall: la rutina vive en TileSensor (A7, compartida con los
## objetos); aquí solo se pasa la capa y la ranura de ángulo.
## Devuelve la distancia en píxeles (0 = en el último píxel libre; negativa =
## dentro del sólido) y deja el ángulo de la última celda no vacía en la
## ranura slot.
func find_floor(map: LevelCollisionMap, layer: int, vertical: bool, along: int, across: int, dir: int, flip: bool, slot: int, top: bool, angle_slots: Array[int]) -> int:
	_angle_out[0] = angle_slots[slot]
	var d := TileSensor.find_floor(map, layer, vertical, along, across, dir, flip, top, _angle_out)
	angle_slots[slot] = _angle_out[0]
	crossed_angles[slot] = C.FLAGGED_ANGLE
	if angle_slots[slot] == C.FLAGGED_ANGLE:
		_crossed_out[0] = C.FLAGGED_ANGLE
		if TileSensor.tile_h(map, layer, vertical, along, across, flip, top, _crossed_out) == 0:
			crossed_angles[slot] = _crossed_out[0]
	return d
