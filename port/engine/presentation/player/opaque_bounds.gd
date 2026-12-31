class_name OpaqueBounds
extends RefCounted
## Parte opaca de una imagen, por su ruta (A583).
##
## La tabla la escribe tools/fusion/export_opaque_bounds.py y se lee una vez, en
## la carga: preguntar a la textura (get_image) pide la imagen a la tarjeta
## gráfica y la hace esperar. Lo que no está en la tabla (una imagen creada en
## memoria) se sigue midiendo así.

const TABLE_PATH := "res://assets/opaque_bounds.json"

## ruta -> [x, y, ancho, alto] de los píxeles con alfa > 0.
static var _rects := {}
## ruta -> fila opaca más baja de cada columna de ese rectángulo (-1: ninguna).
static var _bottoms := {}
static var _loaded := false


## Lee la tabla si aún no se ha leído.
static func load_table() -> void:
	if _loaded:
		return
	_loaded = true
	if not FileAccess.file_exists(TABLE_PATH):
		push_warning("OpaqueBounds: no existe %s; las imágenes se medirán en juego" % TABLE_PATH)
		return
	var json: Variant = JSON.parse_string(FileAccess.get_file_as_string(TABLE_PATH))
	if typeof(json) != TYPE_DICTIONARY:
		push_error("OpaqueBounds: %s no es un objeto JSON válido" % TABLE_PATH)
		return
	_rects = (json as Dictionary).get("images", {})
	_bottoms = (json as Dictionary).get("bottoms", {})


## true si la tabla trae el rectángulo de la imagen.
static func has_rect(path: String) -> bool:
	load_table()
	return _rects.has(path)


## true si la tabla trae el borde inferior por columna de la imagen.
static func has_bottoms(path: String) -> bool:
	load_table()
	return _bottoms.has(path)


## Lo mismo que Image.get_used_rect() sobre la imagen de la textura.
static func used_rect(texture: Texture2D) -> Rect2i:
	load_table()
	var found: Variant = _rects.get(texture.resource_path)
	if found == null:
		return _image_of(texture).get_used_rect()
	var r: Array = found
	return Rect2i(int(r[0]), int(r[1]), int(r[2]), int(r[3]))


## Fila opaca más baja de cada columna de used_rect(), o -1 si no tiene ninguna.
static func bottom_rows(texture: Texture2D) -> PackedInt32Array:
	load_table()
	var found: Variant = _bottoms.get(texture.resource_path)
	if found != null:
		return PackedInt32Array(found as Array)
	var image := _image_of(texture)
	var used := image.get_used_rect()
	var rows := PackedInt32Array()
	for x in range(used.position.x, used.end.x):
		var row := -1
		for y in range(used.end.y - 1, used.position.y - 1, -1):
			if image.get_pixel(x, y).a > 0.0:
				row = y
				break
		rows.append(row)
	return rows


static func _image_of(texture: Texture2D) -> Image:
	var image := texture.get_image()
	if image.is_compressed():
		image.decompress()
	return image
