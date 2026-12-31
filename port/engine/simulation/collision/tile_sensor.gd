class_name TileSensor
extends RefCounted
## FindFloor / FindWall de Sonic 2 (s2.asm FindFloor L44021, FindFloor2) sobre
## el mapa de colisión, sin estado: los usan el jugador (sus sensores) y los
## objetos (ObjCheckFloorDist: monitores que caen, anillos perdidos).
##
## Antes (A2-A6) vivían dentro de player.gd; se movieron aquí en A7 para no
## duplicarlos en los objetos (regla 12). La lógica es la misma, línea por
## línea.
##
## El ángulo de la última celda que cuenta se escribe en angle_out[0]
## (Primary_Angle / Secondary_Angle de S2); si ninguna cuenta, queda como
## estaba.

const C = preload("res://engine/physics_constants.gd")


## FindFloor / FindWall (son la misma rutina sobre alturas o anchos).
## vertical: alturas (suelo/techo) o anchos (paredes). along: coordenada en el
## eje de búsqueda; across: la otra. dir: +16 o -16. Devuelve la distancia en
## píxeles (0 = en el último píxel libre; negativa = dentro del sólido).
## top: true = bit top_solid (ve FULL y TOP_ONLY); false = lrb_solid (solo FULL).
static func find_floor(map: LevelCollisionMap, layer: int, vertical: bool, along: int, across: int, dir: int, flip: bool, top: bool, angle_out: Array) -> int:
	if map != null:
		var native := map.native_terrain()
		if native != null:
			return native.find_floor(layer, vertical, along, across, dir, flip, top, angle_out)
	var h := tile_h(map, layer, vertical, along, across, flip, top, angle_out)
	var c := along & C.TILE_MASK
	if h == 0:
		return find_floor2(map, layer, vertical, along + dir, across, flip, top, angle_out, true) + C.TILE_SIZE
	if h == C.TILE_SIZE:
		return find_floor2(map, layer, vertical, along - dir, across, flip, top, angle_out) - C.TILE_SIZE
	if h > 0:
		return C.TILE_MASK - (h + c)
	if c + h >= 0:
		return find_floor2(map, layer, vertical, along + dir, across, flip, top, angle_out, true) + C.TILE_SIZE
	return find_floor2(map, layer, vertical, along - dir, across, flip, top, angle_out) - C.TILE_SIZE


## FindFloor2 / FindWall2: la celda vecina, sin seguir buscando. ahead: la celda
## que está delante del sensor.
##
## A487 (se aparta de S2): si el sólido de la celda de delante empieza en su
## borde cercano (h < 0), su cara se ve siempre. S2 solo la ve si el sólido
## llega a la posición del sensor dentro de la celda (c + h < 0), y así pierde
## la cara de abajo de una banda fina (en S2 esa celda iría volteada). Los
## sensores de empuje y de pared en el aire (anchos sin top) siguen como en S2.
static func find_floor2(map: LevelCollisionMap, layer: int, vertical: bool, along: int, across: int, flip: bool, top: bool, angle_out: Array, ahead := false) -> int:
	var h := tile_h(map, layer, vertical, along, across, flip, top, angle_out)
	var c := along & C.TILE_MASK
	if h == 0:
		return C.TILE_MASK - c
	if h > 0:
		return C.TILE_MASK - (h + c)
	if c + h >= 0 and not (ahead and (vertical or top)):
		return C.TILE_MASK - c
	return -c - 1


## Altura (o ancho) con signo de la celda en el punto; 0 si no hay celda o si
## no es sólida para este sensor (TOP_ONLY con lrb). Si cuenta, su ángulo se
## escribe en angle_out[0] aunque la altura sea 0.
static func tile_h(map: LevelCollisionMap, layer: int, vertical: bool, along: int, across: int, flip: bool, top: bool, angle_out: Array) -> int:
	if map == null:
		return 0
	var native := map.native_terrain()
	if native != null:
		return native.tile_h(layer, vertical, along, across, flip, top, angle_out)
	var cell := map.get_cell_at(layer, across, along) if vertical else map.get_cell_at(layer, along, across)
	if cell == null:
		return 0
	if not top and not cell.is_solid_all_sides():
		return 0
	angle_out[0] = cell.angle
	var idx := across & C.TILE_MASK
	var h := cell.height_at(idx) if vertical else cell.width_at(idx)
	return -h if flip else h


## ObjCheckFloorDist (s2.asm L44278): distancia al suelo bajo (x, y + y_radius)
## con el bit top_solid ($C), sin volteo, buscando hacia abajo. Negativa =
## dentro del suelo. Los anillos perdidos usan RingCheckFloorDist
## (Ring_FindFloor, L44326): igual, salvo que con la celda vacía devuelve $10
## sin mirar la de abajo; como FindFloor en ese caso tampoco da negativo
## (FindFloor2 + 16 >= 0), el signo (lo único que usa Obj37_Main) es el mismo.
static func object_floor_dist(map: LevelCollisionMap, layer: int, x: int, y: int, y_radius: int) -> int:
	if map != null:
		var native := map.native_terrain()
		if native != null:
			return native.object_floor_dist(layer, x, y, y_radius)
	var ang := [0]
	return find_floor(map, layer, true, y + y_radius, x, C.TILE_SIZE, false, true, ang)
