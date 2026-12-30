extends "res://levels/wood_works/common/objects/one_way_ground.gd"
## Tubos curvos (`tubeupleft`, `tubeupleft 2`/`3`). Guía:
## wood-works-objetos.md §11 (A2 #140-#145).
##
## Son invisibles: solo su máscara de píxeles. En el aire se atraviesan y en el
## suelo son terreno (celdas en la copia del mapa del nivel). Sobre ellos el
## jugador rueda en pendiente, o en llano si va deprisa; en llano y despacio se
## cuela. Un solo objeto lleva la bandera y el terreno de todos; los demás solo
## sacan su entrada de la lista de inertes. La bandera es por jugador y el
## terreno solo desaparece cuando todos lo atraviesan.

const TRIGGER_TYPES: Array[String] = []

## Piezas {id, origin, mask, only_a}; solo las tiene el objeto principal.
var pieces: Array[Dictionary] = []
## Máscaras de todas las piezas, para el sensor de abajo.
var _sensor := RollTunnel.new()
## Jugadores que entraron al tubo por el suelo; siguen viendo el tubo sólido
## si se sueltan en el aire sin saltar (A564).
var _inside := {}


static func claim(inert: Array, _params: Dictionary) -> Array:
	var main: ZoneObject = null
	var out: Array = []
	for e: Dictionary in inert.duplicate():
		var name := str(e["object"])
		if not C.CURVED_TUBE_SPECS.has(name):
			continue
		if main == null:
			main = new()
			main.id = int(e["id"])
			main.object_name = name
			main.kind = str(e["kind"])
			main.x = int(e["x"])
			main.y = int(e["y"])
			main.spawn_x = main.x
			main.spawn_y = main.y
			out.append(main)
		main.add_piece(int(e["id"]), name, Vector2i(int(e["x"]), int(e["y"])))
		inert.erase(e)
	return out


func add_piece(piece_id: int, piece_name: String, hotspot: Vector2i) -> void:
	var spec: Array = C.CURVED_TUBE_SPECS[piece_name]
	pieces.append({"id": piece_id, "image": int(spec[0]),
		"origin": hotspot + (spec[1] as Vector2i), "only_a": bool(spec[2])})


func mark_obj_gone(_camera_x: int, _view_width := C_OBJ.OBJ_GONE_BASE_WIDTH) -> void:
	pass


func layout_ids() -> Array:
	return []


## A2 #145: todo el calificador 61 está oculto.
func visible_parts() -> Array:
	return []


func reset_spawn() -> void:
	super.reset_spawn()
	_inside.clear()


func step(level: Node) -> void:
	if _map != level.collision_map:
		_prepare(level as Level)
	var solid: bool = level.players.is_empty()
	for p: Player in level.players:
		_update_player(p)
		solid = solid or not is_through(p)
	if not _inside.is_empty():
		var active := {}
		for p: Player in level.players:
			active[p.get_instance_id()] = true
		for key: int in _inside.keys():
			if not active.has(key):
				_inside.erase(key)
	_apply_cells(solid)


## A2 #140-#144 y A564 (quien pierde velocidad dentro sigue viendo el tubo
## sólido en el aire para rodar de vuelta).
func _update_player(p: Player) -> void:
	var key := p.get_instance_id()
	if not p.grounded:
		if p.jumping or p.dead or p.hurt or not _in_pieces(p):
			_inside.erase(key)
			_set_through(p, true)
		else:
			_set_through(p, not _inside.has(key))
		return
	_set_through(p, false)
	if p.dead or p.hurt or not _sensor.touches(RollTunnel.sensor_rect(p)):
		_inside.erase(key)
		return
	if p.ground_angle == 0 and p.xsp <= C.CURVED_TUBE_ROLL_SPEED:
		_inside.erase(key)
		_set_through(p, true)
		return
	_inside[key] = true
	if not p.rolling and not p.spindash:
		PlayerRoll.start_rolling_on_surface(p)


func _in_pieces(p: Player) -> bool:
	var at := Vector2i(p.pixel_x(), p.pixel_y())
	for piece: Dictionary in pieces:
		if (piece["rect"] as Rect2i).has_point(at):
			return true
	return false


## Carga las máscaras y calcula las celdas sobre la copia propia del mapa. Donde
## ya hay terreno fijo, la celda une los dos.
func _prepare(level: Level) -> void:
	_map = own_map(level)
	_solid = false
	_cells.clear()
	_sensor = RollTunnel.new()
	for piece: Dictionary in pieces:
		var path := "%s/images/%d.png" % [level.zone.assets_dir, piece["image"]]
		var drawn := LevelDataCache.get_mask_image(path)
		_sensor.add_piece(piece["origin"], drawn)
		piece["rect"] = Rect2i(piece["origin"], drawn.get_size())
		# El doble (solo capa A) ya suelta al jugador con su máscara entera.
		piece["lip"] = Rect2i() if piece["only_a"] else _lip_of(drawn)
		piece["mask"] = _without_cap(drawn, piece["lip"])
	_add_cells(false, [LevelCollisionMap.Layer.A, LevelCollisionMap.Layer.B])
	_add_cells(true, [LevelCollisionMap.Layer.A])


## Boca del tubo: lo que queda a la derecha del punto más alto de la cara, desde
## él y hasta dos tiles más abajo (más que el alcance del agarre al suelo).
static func _lip_of(mask: Image) -> Rect2i:
	var used := mask.get_used_rect()
	var crest := used.end.x - 1
	while crest > used.position.x and mask.get_pixel(crest, used.position.y).a == 0.0:
		crest -= 1
	return Rect2i(crest + 1, used.position.y, used.end.x - crest - 1, 2 * C.TILE_SIZE)


## La tapa de la boca no es superficie: con ella los sensores doblan el borde y
## bajan por el corte recto. Sin ella el jugador sale al aire como en el original.
static func _without_cap(mask: Image, lip: Rect2i) -> Image:
	var trimmed := mask.duplicate() as Image
	if lip.has_area():
		trimmed.fill_rect(lip, Color(0, 0, 0, 0))
	return trimmed


## El recorte de la boca tampoco es una arista.
static func _in_lips(group: Array, at: Vector2i) -> bool:
	return group.any(func(piece: Dictionary) -> bool:
		return (piece["lip"] as Rect2i).has_point(at - (piece["origin"] as Vector2i)))


## Las piezas que se solapan forman una sola silueta.
func _add_cells(only_a: bool, layers: Array) -> void:
	var group := pieces.filter(func(piece: Dictionary) -> bool: return piece["only_a"] == only_a)
	var done := {}
	for piece: Dictionary in group:
		var area := Rect2i(piece["origin"], (piece["mask"] as Image).get_size())
		for cx in range(area.position.x >> C.TILE_SHIFT, ((area.end.x - 1) >> C.TILE_SHIFT) + 1):
			for cy in range(area.position.y >> C.TILE_SHIFT, ((area.end.y - 1) >> C.TILE_SHIFT) + 1):
				var cell := Vector2i(cx, cy)
				if done.has(cell):
					continue
				done[cell] = true
				_add_cell(cell, group, layers)


## Las celdas llenas y las de una sola cara se dejan como están.
func _add_cell(cell: Vector2i, group: Array, layers: Array) -> void:
	if cell.x < 0 or cell.y < 0 or cell.x >= _map.width_cells or cell.y >= _map.height_cells:
		return
	for layer: int in layers:
		var fixed := _map.get_cell(layer, cell.x, cell.y)
		if fixed != null and (fixed.solidity == TileCollision.Solidity.TOP_ONLY \
				or fixed.heights.count(C.TILE_SIZE) == C.TILE_SIZE):
			continue
		var tile := _tile_at(cell * C.TILE_SIZE, group, layer)
		if tile == null:
			continue
		var cells := _map.cells_a if layer == LevelCollisionMap.Layer.A else _map.cells_b
		_cells.append([layer, cell.x, cell.y, _map.add_tile(tile),
			cells[cell.y * _map.width_cells + cell.x]])


static func _tube_at(group: Array, x: int, y: int) -> bool:
	for piece: Dictionary in group:
		var local: Vector2i = Vector2i(x, y) - (piece["origin"] as Vector2i)
		var mask: Image = piece["mask"]
		if local.x >= 0 and local.y >= 0 and local.x < mask.get_width() \
				and local.y < mask.get_height() and mask.get_pixelv(local).a > 0.0:
			return true
	return false


## Tubo o terreno fijo de la capa.
func _solid_at(group: Array, layer: int, x: int, y: int) -> bool:
	if _tube_at(group, x, y):
		return true
	var fixed := _map.get_cell_at(layer, x, y)
	if fixed == null:
		return false
	var height := fixed.height_at(x & C.TILE_MASK)
	var row := y & C.TILE_MASK
	return row >= C.TILE_SIZE - height if height > 0 else row < -height


## Fuera de todas las imágenes: el corte recto de una imagen no es superficie.
static func _outside_images(group: Array, x: int, y: int) -> bool:
	for piece: Dictionary in group:
		if Rect2i(piece["origin"], (piece["mask"] as Image).get_size()).has_point(Vector2i(x, y)):
			return false
	return true


## Celda con la esquina en corner, o null si el tubo no la toca. Mismo formato y
## convenio de ángulo que tools/fusion/build_collision.py.
func _tile_at(corner: Vector2i, group: Array, layer: int) -> TileCollision:
	var bits: Array[PackedByteArray] = []
	var used := false
	var tangent := Vector2i.ZERO
	for row in C.TILE_SIZE:
		var line := PackedByteArray()
		line.resize(C.TILE_SIZE)
		for col in C.TILE_SIZE:
			var at := corner + Vector2i(col, row)
			if _solid_at(group, layer, at.x, at.y):
				line[col] = 1
				used = used or _tube_at(group, at.x, at.y)
				tangent += _edge_tangent(group, layer, at)
		bits.append(line)
	if not used:
		return null
	var tile := TileCollision.new()
	var full := true
	for i in C.TILE_SIZE:
		var column := PackedByteArray()
		for row in C.TILE_SIZE:
			column.append(bits[row][i])
		tile.heights[i] = _signed_run(column)
		tile.widths[i] = _signed_run(bits[i])
		full = full and tile.heights[i] == C.TILE_SIZE
	tile.angle = TileCollision.FLAGGED_ANGLE
	if not full and tangent != Vector2i.ZERO:
		var turns := atan2(float(tangent.y), float(tangent.x)) / TAU
		var angle := posmod(roundi(turns * C.ANGLE_FULL_TURN), C.ANGLE_FULL_TURN)
		tile.angle = 0 if angle == TileCollision.FLAGGED_ANGLE else angle
	tile.widths_exact = false
	return tile


## Suma de las aristas expuestas de un píxel, con el sólido a la derecha del
## avance: sumadas en una celda dan la cuerda de su superficie.
func _edge_tangent(group: Array, layer: int, at: Vector2i) -> Vector2i:
	var sum := Vector2i.ZERO
	for normal: Vector2i in [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]:
		var next := at + normal
		if not _solid_at(group, layer, next.x, next.y) and not _outside_images(group, next.x, next.y) \
				and not _in_lips(group, next):
			sum += Vector2i(-normal.y, normal.x)
	return sum


## Tramo pegado a un borde de la línea: positivo desde el final (abajo o
## derecha), negativo desde el principio. Gana el más largo.
static func _signed_run(line: PackedByteArray) -> int:
	var head := 0
	while head < line.size() and line[head] == 1:
		head += 1
	var tail := 0
	while tail < line.size() and line[line.size() - 1 - tail] == 1:
		tail += 1
	return tail if tail >= head else -head
