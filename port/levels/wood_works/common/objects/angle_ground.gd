extends ZoneObject
## Suelo que se atraviesa según el ángulo (`anglethroughground`, `Active 69`).
## Guía: wood-works-objetos.md §3.
##
## Mientras es sólido son celdas de una sola cara en el mapa de colisión (tablas
## de altura y ángulo, como el resto del terreno); al volverse atravesable se
## quitan. El mapa cargado es compartido y no se modifica: el nivel pasa a usar
## una copia propia. La bandera se lleva por jugador y el suelo solo desaparece
## cuando todos lo atraviesan.

const TRIGGER_TYPES: Array[String] = []

## Marca de la copia propia del mapa.
const OWN_MAP := "angle_ground_own_map"

## false = copia superpuesta en otra capa: solo se dibuja.
var owns_terrain := true
## Jugadores para los que es atravesable (bandera 0 on).
var _through := {}
## Mapa en el que están calculadas las celdas, y celdas vacías que ocupa:
## [capa, cx, cy, índice de paleta].
var _map: LevelCollisionMap = null
var _cells: Array = []
var _solid := false


static func claim(inert: Array, _params: Dictionary) -> Array:
	var out: Array = []
	var keep: Array = []
	var taken := {}
	for e: Dictionary in inert:
		var name := str(e["object"])
		if not C.ANGLE_GROUND_SPECS.has(name):
			keep.append(e)
			continue
		var o: ZoneObject = new()
		o.id = int(e["id"])
		o.object_name = name
		o.kind = str(e.get("kind", "platform"))
		o.spawn_x = int(e["x"])
		o.spawn_y = int(e["y"])
		o.x = o.spawn_x
		o.y = o.spawn_y
		var spot := Vector3i(o.x, o.y, hash(name))
		o.owns_terrain = not taken.has(spot)
		taken[spot] = true
		out.append(o)
	inert.assign(keep)
	return out


func reset_spawn() -> void:
	super.reset_spawn()
	_through.clear()


func is_through(p: Player) -> bool:
	return _through.has(p.get_instance_id())


## Rectángulo de la imagen en el mundo.
func image_rect() -> Rect2i:
	var spec: Array = C.ANGLE_GROUND_SPECS[object_name]
	return Rect2i(x - int(spec[2]), y - int(spec[3]), int(spec[0]), int(spec[1]))


## Y del primer píxel sólido en la columna world_x.
func surface_y(world_x: int) -> int:
	var spec: Array = C.ANGLE_GROUND_SPECS[object_name]
	var rect := image_rect()
	var t := float(world_x - rect.position.x) / float(rect.size.x - 1)
	return rect.position.y + roundi(lerpf(float(spec[4]), float(spec[5]), t))


func step(level: Node) -> void:
	if not owns_terrain or not _has_events(level):
		return
	var solid: bool = level.players.is_empty()
	for p: Player in level.players:
		_update_flag(p)
		solid = solid or not is_through(p)
	_apply(level, solid)


func _has_events(level: Node) -> bool:
	return object_name != C.ANGLE_GROUND_SLOPE_NAME \
			or (level as Level).zone.act == C.ANGLE_GROUND_SLOPE_ACT


## A1 #88-#92; A2 #93-#95.
func _update_flag(p: Player) -> void:
	var key := p.get_instance_id()
	if p.grounded:
		if object_name == C.ANGLE_GROUND_SLOPE_NAME:
			if p.ground_angle != 0:
				_through[key] = true
		elif _runs_up_wall(p):
			_through[key] = true
		else:
			_through.erase(key)
	elif p.ysp >= 0 and not LevelTriggers.character_sensor_box(p).intersects(_board_rect()):
		_through.erase(key)


## N == 90. ESTIMADO: todo el cuadrante de la pared que se sube.
static func _runs_up_wall(p: Player) -> bool:
	var rounded := (p.ground_angle + C.ANGLE_QUADRANT_ROUND) & C.ANGLE_QUADRANT_MASK
	return rounded == C.ANGLE_FULL_TURN - C.ANGLE_RIGHT_ANGLE


## Banda que ocupa el tablón (lo de debajo en la imagen es andamio).
func _board_rect() -> Rect2i:
	var spec: Array = C.ANGLE_GROUND_SPECS[object_name]
	var rect := image_rect()
	var low := maxi(int(spec[4]), int(spec[5]))
	return Rect2i(rect.position, Vector2i(rect.size.x, low + C.ANGLE_GROUND_THICKNESS))


func _apply(level: Node, solid: bool) -> void:
	if _map != level.collision_map:
		_map = _own_map(level)
		_build_cells()
		_solid = false
	if solid == _solid:
		return
	_solid = solid
	for cell: Array in _cells:
		_map.set_cell(cell[0], cell[1], cell[2], cell[3] if solid else LevelCollisionMap.EMPTY)


static func _own_map(level: Node) -> LevelCollisionMap:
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


## Rasteriza la superficie en celdas; el terreno fijo del acto no se pisa.
func _build_cells() -> void:
	_cells.clear()
	var rect := image_rect()
	var size := C.TILE_SIZE
	var angle := _surface_angle()
	var low := maxi(surface_y(rect.position.x), surface_y(rect.end.x - 1))
	var high := mini(surface_y(rect.position.x), surface_y(rect.end.x - 1))
	for cx in range(rect.position.x >> C.TILE_SHIFT, ((rect.end.x - 1) >> C.TILE_SHIFT) + 1):
		for cy in range(high >> C.TILE_SHIFT, (low >> C.TILE_SHIFT) + 2):
			var tile := _tile_at(cx * size, cy * size, angle)
			if tile == null:
				continue
			var index := -1
			for layer: int in [LevelCollisionMap.Layer.A, LevelCollisionMap.Layer.B]:
				if _map.get_cell(layer, cx, cy) != null:
					continue
				if index < 0:
					index = _map.add_tile(tile)
				_cells.append([layer, cx, cy, index])


## Celda con esquina (left, top), o null si el tablón no la toca. Bajo una
## superficie que apura su celda, la de abajo va llena para no hundirse.
func _tile_at(left: int, top: int, angle: int) -> TileCollision:
	var rect := image_rect()
	var tile := TileCollision.new()
	var used := false
	for col in C.TILE_SIZE:
		var wx := left + col
		if wx < rect.position.x or wx >= rect.end.x:
			continue
		var surface := surface_y(wx)
		var height := clampi(top + C.TILE_SIZE - surface, 0, C.TILE_SIZE)
		if surface < top and top - surface >= C.ANGLE_GROUND_THICKNESS:
			height = 0
		tile.heights[col] = height
		used = used or height > 0
	if not used:
		return null
	tile.angle = angle
	tile.solidity = TileCollision.Solidity.TOP_ONLY
	tile.widths_exact = false
	return tile


## Ángulo Mega Drive de la superficie (crece en sentido horario).
func _surface_angle() -> int:
	var spec: Array = C.ANGLE_GROUND_SPECS[object_name]
	var rise := float(int(spec[4]) - int(spec[5]))
	var turns := atan2(rise, float(int(spec[0]) - 1)) / TAU
	return posmod(-roundi(turns * C.ANGLE_FULL_TURN), C.ANGLE_FULL_TURN)
