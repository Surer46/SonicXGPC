class_name LevelCollisionMap
extends Resource
## Mapa de colisión de un acto: responde "qué celda hay en (x, y)" para las
## capas A y B (loops; docs/PLAN.md, sección 3.1).
##
## Guarda una paleta de celdas distintas (tiles) y, por capa, una matriz de
## índices a esa paleta (-1 = celda vacía). Así varias celdas iguales comparten
## el mismo TileCollision. Coordenadas de celda: (cx, cy) = (px >> 4, py >> 4).
## Fuera de los límites del mapa no hay sólido.

enum Layer { A = 0, B = 1 }
const EMPTY := -1

@export var width_cells: int = 0
@export var height_cells: int = 0
@export var tiles: Array[TileCollision] = []
@export var cells_a: PackedInt32Array = PackedInt32Array()
@export var cells_b: PackedInt32Array = PackedInt32Array()


## Crea un mapa vacío de w x h celdas.
static func create(w: int, h: int) -> LevelCollisionMap:
	var m := LevelCollisionMap.new()
	m.width_cells = w
	m.height_cells = h
	m.cells_a.resize(w * h)
	m.cells_a.fill(EMPTY)
	m.cells_b.resize(w * h)
	m.cells_b.fill(EMPTY)
	return m


## Agrega una celda a la paleta y devuelve su índice.
func add_tile(tile: TileCollision) -> int:
	tiles.append(tile)
	return tiles.size() - 1


## Pone el índice de paleta tile_index (o EMPTY) en la celda (cx, cy) de layer.
func set_cell(layer: int, cx: int, cy: int, tile_index: int) -> void:
	if cx < 0 or cy < 0 or cx >= width_cells or cy >= height_cells:
		push_error("LevelCollisionMap.set_cell fuera de límites: (%d, %d)" % [cx, cy])
		return
	if layer == Layer.A:
		cells_a[cy * width_cells + cx] = tile_index
	else:
		cells_b[cy * width_cells + cx] = tile_index


## Llena un rectángulo de celdas (en ambas capas si both_layers).
func fill_rect(cx: int, cy: int, w: int, h: int, tile_index: int, both_layers := true) -> void:
	for y in range(cy, cy + h):
		for x in range(cx, cx + w):
			set_cell(Layer.A, x, y, tile_index)
			if both_layers:
				set_cell(Layer.B, x, y, tile_index)


## Celda en coordenadas de celda, o null si está vacía o fuera del mapa.
func get_cell(layer: int, cx: int, cy: int) -> TileCollision:
	if cx < 0 or cy < 0 or cx >= width_cells or cy >= height_cells:
		return null
	var idx: int = (cells_a if layer == Layer.A else cells_b)[cy * width_cells + cx]
	if idx == EMPTY:
		return null
	return tiles[idx]


## Celda que contiene el píxel (px, py), o null.
func get_cell_at(layer: int, px: int, py: int) -> TileCollision:
	return get_cell(layer, px >> PhysicsConstants.TILE_SHIFT, py >> PhysicsConstants.TILE_SHIFT)


## Altura (0..16) de la columna del píxel (px, py) dentro de su celda; 0 si vacía.
func height_at(layer: int, px: int, py: int) -> int:
	var t := get_cell_at(layer, px, py)
	if t == null:
		return 0
	return t.height_at(px & PhysicsConstants.TILE_MASK)
