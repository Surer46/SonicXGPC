class_name LevelCollisionMap
extends Resource
## Mapa de colisión de un acto: responde "qué celda hay en (x, y)" para las
## capas A y B (loops; docs/PLAN.md, sección 3.1).
##
## Guarda una paleta de celdas distintas (tiles) y, por capa, una matriz de
## índices a esa paleta (-1 = celda vacía). Así varias celdas iguales comparten
## el mismo TileCollision. Coordenadas de celda: (cx, cy) = (px >> 4, py >> 4).
## Fuera de los límites del mapa no hay sólido.
##
## También guarda los cambiadores de capa del acto (rectángulos en píxeles,
## esquina superior izquierda). Los aplica el jugador: la capa es estado del
## jugador, no del mapa.
##
## load_json() lee el formato que genera el importador del Ejecutor B
## (tools/fusion/build_collision.py; res://assets/<zona>/collision/actN.json).

enum Layer { A = 0, B = 1 }
enum SwitcherKind { TO_A = 0, TO_B = 1, TOGGLE = 2 }
const EMPTY := -1
const JSON_SCHEMA_VERSION := 1
const SWITCHER_KIND_NAMES := {"to_a": SwitcherKind.TO_A, "to_b": SwitcherKind.TO_B, "toggle": SwitcherKind.TOGGLE}

@export var width_cells: int = 0
@export var height_cells: int = 0
## Tamaño del nivel en píxeles (puede no ser múltiplo de 16: Final Fall Acto 2
## mide 15000 px de ancho, 937.5 celdas).
@export var width_px: int = 0
@export var height_px: int = 0
@export var tiles: Array[TileCollision] = []:
	set(value):
		tiles = value
		_invalidate_native()
@export var cells_a: PackedInt32Array = PackedInt32Array():
	set(value):
		cells_a = value
		if not _updating_cell:
			_invalidate_native()
@export var cells_b: PackedInt32Array = PackedInt32Array():
	set(value):
		cells_b = value
		if not _updating_cell:
			_invalidate_native()
@export var switcher_rects: Array[Rect2i] = []
@export var switcher_kinds: PackedInt32Array = PackedInt32Array()

## Terreno nativo de Cosmic Engine. No es @export: no se guarda con el recurso.
var _native: RefCounted = null
var _native_tile_count: int = 0
var _native_failed: bool = false
var _updating_cell: bool = false


## Crea un mapa vacío de w x h celdas.
static func create(w: int, h: int) -> LevelCollisionMap:
	var m := LevelCollisionMap.new()
	m.width_cells = w
	m.height_cells = h
	m.width_px = w * PhysicsConstants.TILE_SIZE
	m.height_px = h * PhysicsConstants.TILE_SIZE
	m.cells_a.resize(w * h)
	m.cells_a.fill(EMPTY)
	m.cells_b.resize(w * h)
	m.cells_b.fill(EMPTY)
	return m


## Agrega una celda a la paleta y devuelve su índice.
func add_tile(tile: TileCollision) -> int:
	tiles.append(tile)
	_native_failed = false
	if _native != null:
		var idx: int = _native.add_tile(tile.heights, tile.widths, tile.angle, tile.solidity)
		if idx == tiles.size() - 1:
			_native_tile_count = tiles.size()
		else:
			_invalidate_native()
	return tiles.size() - 1


## Pone el índice de paleta tile_index (o EMPTY) en la celda (cx, cy) de layer.
func set_cell(layer: int, cx: int, cy: int, tile_index: int) -> void:
	if cx < 0 or cy < 0 or cx >= width_cells or cy >= height_cells:
		push_error("LevelCollisionMap.set_cell fuera de límites: (%d, %d)" % [cx, cy])
		return
	_updating_cell = true
	if layer == Layer.A:
		cells_a[cy * width_cells + cx] = tile_index
	else:
		cells_b[cy * width_cells + cx] = tile_index
	_updating_cell = false
	_native_failed = false
	if _native != null:
		if not _native.set_cell(layer, cx, cy, tile_index):
			_invalidate_native()


## Devuelve el terreno nativo de Cosmic Engine si está disponible (creándolo la
## primera vez en mapas hechos a mano o tras invalidarse), o null.
func native_terrain() -> RefCounted:
	if not CosmicLink.enabled:
		return null
	if _native != null and _native_tile_count == tiles.size():
		return _native
	if _native_failed:
		return null
	if not build_native():
		_native_failed = true
		return null
	return _native


## Construye (o reconstruye) el terreno nativo desde tiles, cells_a y cells_b.
func build_native() -> bool:
	_invalidate_native()
	if width_cells <= 0 or height_cells <= 0:
		return false
	var total := width_cells * height_cells
	if cells_a.size() != total or cells_b.size() != total:
		return false
	var t := CosmicLink.create_terrain()
	if t == null:
		return false
	var n := tiles.size()
	var palette := PackedInt32Array()
	palette.resize(n * 34)
	for i in n:
		var tile := tiles[i]
		if tile == null or tile.heights.size() != TileCollision.SIZE or tile.widths.size() != TileCollision.SIZE:
			return false
		var base := i * 34
		for k in TileCollision.SIZE:
			palette[base + k] = tile.heights[k]
			palette[base + 16 + k] = tile.widths[k]
		palette[base + 32] = tile.angle
		palette[base + 33] = tile.solidity
	if not t.load_cells(width_cells, height_cells, palette, cells_a, cells_b):
		return false
	_native = t
	_native_tile_count = n
	return true


func _invalidate_native() -> void:
	_native = null
	_native_tile_count = 0
	_native_failed = false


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


## true si el píxel (px, py) está dentro de una celda sólida de la capa A.
func is_solid_at(px: int, py: int) -> bool:
	var t := get_cell_at(Layer.A, px, py)
	if t == null:
		return false
	var h := t.height_at(px & PhysicsConstants.TILE_MASK)
	var r := py & PhysicsConstants.TILE_MASK
	if h > 0:
		return r >= PhysicsConstants.TILE_SIZE - h
	if h < 0:
		return r < -h
	return false


## Agrega un cambiador de capa (rectángulo en píxeles) y devuelve su índice.
func add_switcher(kind: SwitcherKind, rect: Rect2i) -> int:
	switcher_rects.append(rect)
	switcher_kinds.append(kind)
	return switcher_rects.size() - 1


func switcher_count() -> int:
	return switcher_rects.size()


## Altura con signo (-16..16) de la columna del píxel (px, py) dentro de su celda; 0 si vacía.
func height_at(layer: int, px: int, py: int) -> int:
	var t := get_cell_at(layer, px, py)
	if t == null:
		return 0
	return t.height_at(px & PhysicsConstants.TILE_MASK)


## Carga un mapa desde el JSON del importador. Valida schema_version 1,
## tile_size 16, tamaños, paleta e índices; ante cualquier error llama a
## push_error y devuelve null (no carga un mapa a medias).
static func load_json(path: String) -> LevelCollisionMap:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		push_error("LevelCollisionMap.load_json: no se pudo abrir %s" % path)
		return null
	var data: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	var err := _validate_header(data)
	if err != "":
		push_error("LevelCollisionMap.load_json(%s): %s" % [path, err])
		return null
	var m := LevelCollisionMap.new()
	m.width_cells = int(data["width_cells"])
	m.height_cells = int(data["height_cells"])
	m.width_px = int(data["width_px"])
	m.height_px = int(data["height_px"])
	err = m._load_tiles(data["tiles"])
	if err == "":
		err = m._load_layers(data["layers"])
	if err == "":
		err = m._load_switchers(data["layer_switchers"])
	if err != "":
		push_error("LevelCollisionMap.load_json(%s): %s" % [path, err])
		return null
	m.build_native()
	return m


static func _validate_header(data: Variant) -> String:
	if typeof(data) != TYPE_DICTIONARY:
		return "no es un objeto JSON"
	for k in ["schema_version", "tile_size", "width_px", "height_px", "width_cells", "height_cells", "tiles", "layers", "layer_switchers"]:
		if not data.has(k):
			return "falta la clave %s" % k
	if int(data["schema_version"]) != JSON_SCHEMA_VERSION:
		return "schema_version %s (se espera %d)" % [str(data["schema_version"]), JSON_SCHEMA_VERSION]
	if int(data["tile_size"]) != TileCollision.SIZE:
		return "tile_size %s (se espera %d)" % [str(data["tile_size"]), TileCollision.SIZE]
	if data.has("empty_index") and int(data["empty_index"]) != EMPTY:
		return "empty_index %s (se espera %d)" % [str(data["empty_index"]), EMPTY]
	if data.has("flagged_angle") and int(data["flagged_angle"]) != TileCollision.FLAGGED_ANGLE:
		return "flagged_angle %s (se espera %d)" % [str(data["flagged_angle"]), TileCollision.FLAGGED_ANGLE]
	var wp := int(data["width_px"])
	var hp := int(data["height_px"])
	var size := TileCollision.SIZE
	if wp <= 0 or hp <= 0:
		return "tamaño en píxeles inválido"
	if int(data["width_cells"]) != (wp + size - 1) / size or int(data["height_cells"]) != (hp + size - 1) / size:
		return "width_cells/height_cells no corresponden a width_px/height_px"
	if typeof(data["tiles"]) != TYPE_ARRAY or typeof(data["layers"]) != TYPE_DICTIONARY or typeof(data["layer_switchers"]) != TYPE_ARRAY:
		return "tiles, layers o layer_switchers con tipo incorrecto"
	return ""


func _load_tiles(list: Array) -> String:
	var loaded: Array[TileCollision] = []
	loaded.resize(list.size())
	for i in list.size():
		var e: Variant = list[i]
		if typeof(e) != TYPE_DICTIONARY or not e.has("heights") or not e.has("widths") or not e.has("angle"):
			return "tile %d incompleto" % i
		var hs: Array = e["heights"]
		var ws: Array = e["widths"]
		if hs.size() != TileCollision.SIZE or ws.size() != TileCollision.SIZE:
			return "tile %d: heights/widths no tienen 16 valores" % i
		var t := TileCollision.new()
		t.heights = PackedInt32Array(hs)
		t.widths = PackedInt32Array(ws)
		t.angle = int(e["angle"])
		var sol: String = e.get("solidity", "full")
		if sol == "full":
			t.solidity = TileCollision.Solidity.FULL
		elif sol == "top_only":
			t.solidity = TileCollision.Solidity.TOP_ONLY
		else:
			return "tile %d: solidity '%s' desconocida" % [i, sol]
		t.widths_exact = bool(e.get("widths_exact", true))
		if not t.is_valid():
			return "tile %d fuera de rango" % i
		loaded[i] = t
	tiles = loaded
	return ""


func _load_layers(layers: Dictionary) -> String:
	if not layers.has("A") or not layers.has("B"):
		return "faltan las capas A y B"
	var n := tiles.size()
	for name in ["A", "B"]:
		var rows: Variant = layers[name]
		if typeof(rows) != TYPE_ARRAY or rows.size() != height_cells:
			return "capa %s: se esperan %d filas" % [name, height_cells]
		var dst := PackedInt32Array()
		for cy in height_cells:
			var row: Variant = rows[cy]
			if typeof(row) != TYPE_ARRAY or row.size() != width_cells:
				return "capa %s, fila %d: se esperan %d columnas" % [name, cy, width_cells]
			var packed := PackedInt32Array(row)
			var sorted := packed.duplicate()
			sorted.sort()
			if sorted.size() > 0 and (sorted[0] < EMPTY or sorted[sorted.size() - 1] >= n):
				for cx in width_cells:
					var idx := int(row[cx])
					if idx < EMPTY or idx >= n:
						return "capa %s, celda (%d, %d): índice %d fuera de la paleta (%d)" % [name, cx, cy, idx, n]
			dst.append_array(packed)
		if name == "A":
			cells_a = dst
		else:
			cells_b = dst
	return ""


func _load_switchers(list: Array) -> String:
	for i in list.size():
		var e: Variant = list[i]
		if typeof(e) != TYPE_DICTIONARY:
			return "cambiador %d no es un objeto" % i
		var kind: String = e.get("kind", "")
		if not SWITCHER_KIND_NAMES.has(kind):
			return "cambiador %d: kind '%s' desconocido" % [i, kind]
		var r := Rect2i(int(e.get("x", 0)), int(e.get("y", 0)), int(e.get("width", 0)), int(e.get("height", 0)))
		if r.size.x <= 0 or r.size.y <= 0:
			return "cambiador %d: tamaño inválido" % i
		add_switcher(SWITCHER_KIND_NAMES[kind], r)
	return ""
