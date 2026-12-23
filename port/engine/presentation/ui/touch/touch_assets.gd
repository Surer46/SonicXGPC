class_name TouchAssets
extends RefCounted
## Piezas gráficas compartidas de los menús táctiles (A207).
##
## Único lugar que lee port/assets/ui/menu_tactil/piezas.json. Cada textura se
## carga una sola vez y la comparten todos los componentes.

const DIR := "res://assets/ui/menu_tactil/"
const JSON_PATH := DIR + "piezas.json"

static var _data: Dictionary = {}
static var _pieces: Dictionary = {}
static var _textures: Dictionary = {}
static var _derived: Dictionary = {}


static func _ensure() -> void:
	if not _data.is_empty():
		return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(JSON_PATH))
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("TouchAssets: no se pudo leer %s" % JSON_PATH)
		return
	_data = parsed
	for entry in _data.get("piezas", []):
		_pieces[str(entry["nombre"])] = entry


static func has_piece(piece: String) -> bool:
	_ensure()
	return _pieces.has(piece)


static func texture(piece: String) -> Texture2D:
	if _textures.has(piece):
		return _textures[piece]
	if not has_piece(piece):
		push_error("TouchAssets: no existe la pieza '%s'" % piece)
		return null
	var tex := load(DIR + str(_pieces[piece]["archivo"])) as Texture2D
	_textures[piece] = tex
	return tex


static func size(piece: String) -> Vector2:
	if not has_piece(piece):
		return Vector2.ZERO
	return Vector2(float(_pieces[piece]["ancho"]), float(_pieces[piece]["alto"]))


static func anchor(piece: String) -> Vector2:
	if not has_piece(piece):
		return Vector2.ZERO
	var a: Array = _pieces[piece]["ancla"]
	return Vector2(float(a[0]), float(a[1]))


## Medidas (radios o altos) disponibles en los nombres «<prefijo><n><sufijo>».
static func sizes_of(prefix: String, suffix: String) -> Array[int]:
	_ensure()
	var out: Array[int] = []
	for piece: String in _pieces:
		if piece.begins_with(prefix) and piece.ends_with(suffix):
			var middle := piece.trim_prefix(prefix).trim_suffix(suffix)
			if middle.is_valid_int():
				out.append(middle.to_int())
	out.sort()
	return out


## La medida disponible más cercana a la pedida (en empate, la menor).
static func nearest(requested: int, available: Array[int]) -> int:
	var best := 0
	for value in available:
		if best == 0 or absi(value - requested) < absi(best - requested):
			best = value
	return best


## Bloque «placa» de piezas.json: anchos lógicos de los tres trozos.
static func plate_parts() -> Dictionary:
	_ensure()
	return _data.get("placa", {})


## Bloque «letra_grande» de piezas.json.
static func big_font() -> Dictionary:
	_ensure()
	return _data.get("letra_grande", {})


## Textura calculada a partir de otra; se construye una vez por clave.
static func derived(key: Array, build: Callable) -> Texture2D:
	if not _derived.has(key):
		_derived[key] = build.call()
	return _derived[key]


static func reset_runtime_state() -> void:
	_data = {}
	_pieces.clear()
	_textures.clear()
	_derived.clear()
