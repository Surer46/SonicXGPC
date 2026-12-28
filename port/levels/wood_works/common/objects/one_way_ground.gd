extends ZoneObject
## Base común del terreno dinámico atravesable de Wood Works (A474).
##
## Clona el `LevelCollisionMap` compartido una sola vez por nivel para añadir o
## retirar celdas de colisión sin alterar la caché, y mantiene por jugador el
## estado atravesable (`_through`). Lo comparten `angle_ground` y `curved_tube`.

const OWN_MAP := "one_way_ground_own_map"

## Jugadores para los que el terreno es atravesable (bandera 0 on).
var _through := {}
var _map: LevelCollisionMap = null
## Celdas gestionadas: [capa, cx, cy, índice sólido, índice al retirar].
var _cells: Array = []
var _solid := false


func reset_spawn() -> void:
	super.reset_spawn()
	_through.clear()


func is_through(p: Player) -> bool:
	return _through.has(p.get_instance_id())


## true si las celdas de este objeto están puestas en el mapa.
func is_solid() -> bool:
	return _solid


func _set_through(p: Player, through: bool) -> void:
	var key := p.get_instance_id()
	if through:
		_through[key] = true
	else:
		_through.erase(key)


func _apply_cells(solid: bool) -> void:
	if solid == _solid:
		return
	_solid = solid
	for cell: Array in _cells:
		_map.set_cell(cell[0], cell[1], cell[2], cell[3] if solid else cell[4])


## Devuelve una copia propia del mapa de colisión del nivel (la crea una vez y
## actualiza `level.collision_map` y el de todos los jugadores).
static func own_map(level: Node) -> LevelCollisionMap:
	var shared: LevelCollisionMap = level.collision_map
	if shared.has_meta(OWN_MAP):
		return shared
	var m := LevelCollisionMap.new()
	m.width_cells = shared.width_cells
	m.height_cells = shared.height_cells
	m.width_px = shared.width_px
	m.height_px = shared.height_px
	m.tiles.assign(shared.tiles)
	m.cells_a = shared.cells_a.duplicate()
	m.cells_b = shared.cells_b.duplicate()
	m.switcher_rects.assign(shared.switcher_rects)
	m.switcher_kinds = shared.switcher_kinds.duplicate()
	m.set_meta(OWN_MAP, true)
	level.collision_map = m
	for p: Player in level.players:
		p.collision_map = m
	return m
