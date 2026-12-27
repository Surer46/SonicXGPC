class_name PlayerAnimationData
extends RefCounted
## Datos de animación de un objeto Active de Fusion (bloque A10).
##
## Se leen en tiempo de carga de un animations.json
## (animaciones, direcciones, velocidad, repeat y repeat_frame; semántica en
## entregas/entrega-2026-12-05-B7.md, sección 2) y de su images/manifest.json
## (tamaño y hotspot de cada imagen). Sin decir rutas, los comunes (SHARED_DIR). Nada de SpriteFrames ni AnimationPlayer
## hechos a mano: si el JSON cambia, el dibujo cambia.
##
## Uso: PlayerAnimationData.for_object(372) devuelve los datos de
## PlayerSkin_Sonic. Se cachean por (ruta, object_handle): varios jugadores
## comparten una sola copia (solo lectura).

## Arte común a todas las zonas (personajes, HUD, efectos). Sigue en la carpeta
## de la primera zona que se extrajo; es la única ruta de zona del motor (A315).
const SHARED_DIR := "res://assets/final_fall"
const ANIMATIONS_PATH := SHARED_DIR + "/animations.json"
const IMAGES_DIR := SHARED_DIR + "/images"
const MANIFEST_PATH := IMAGES_DIR + "/manifest.json"

## Una dirección de una animación (direction 0..31 de Fusion; el jugador usa
## 0 = derecha y 16 = izquierda).
class Direction:
	extends RefCounted
	var direction := 0
	## Velocidad de Fusion (0..100). Se usa min_speed: en PlayerSkin_Sonic
	## min_speed == max_speed en todas las direcciones (B7, sección 2).
	var speed := 0
	var max_speed := 0
	## 0 = bucle infinito; N > 0 = se reproduce N veces y se queda en la última.
	var repeat := 0
	## Imagen (0-based) a la que vuelve el bucle.
	var repeat_frame := 0
	## Handles de imagen, en orden.
	var images := PackedInt32Array()
	## Textura y hotspot de cada imagen (mismo índice que images).
	var textures: Array[Texture2D] = []
	var hotspots: Array[Vector2i] = []

	func frame_count() -> int:
		return images.size()


static var _cache := {}
static var _json_cache := {}

var object_handle := 0
var object_name := ""
## índice de animación -> { direction (int) -> Direction }
var _anims := {}


## Datos del objeto object_handle. Devuelve null (y push_error con el motivo)
## si el archivo no existe o el objeto no está en él.
static func for_object(handle: int, animations_path := ANIMATIONS_PATH, manifest_path := MANIFEST_PATH) -> PlayerAnimationData:
	var key := "%s|%s|%d" % [animations_path, manifest_path, handle]
	if _cache.has(key):
		return _cache[key]
	var anims_json: Variant = _read_json(animations_path)
	var manifest: Variant = _read_json(manifest_path)
	if anims_json == null or manifest == null:
		return null
	var obj: Dictionary = {}
	for o in anims_json.get("objects", []):
		if int(o.get("object_handle", -1)) == handle:
			obj = o
			break
	if obj.is_empty():
		push_error("PlayerAnimationData: el objeto %d no está en %s" % [handle, animations_path])
		return null
	var data := PlayerAnimationData.new()
	if not data._build(obj, manifest, manifest_path.get_base_dir()):
		return null
	_cache[key] = data
	return data


## Datos de un objeto común o, si no está entre los comunes, de la zona cuya
## carpeta de arte es zone_dir.
static func for_zone_object(handle: int, zone_dir: String) -> PlayerAnimationData:
	if zone_dir == SHARED_DIR or _lists_object(handle, ANIMATIONS_PATH):
		return for_object(handle)
	return for_object(handle, zone_dir.path_join("animations.json"), ZoneRules.manifest_of(zone_dir))


static func _lists_object(handle: int, animations_path: String) -> bool:
	var json: Variant = _read_json(animations_path)
	return json != null and json.get("objects", []).any(
		func(o: Dictionary) -> bool: return int(o.get("object_handle", -1)) == handle)


## Suelta los datos de animación de objetos del nivel, conservando los de los
## personajes en uso (PlayerArt), y los JSON que no sean comunes.
static func clear_level_cache() -> void:
	for key: String in _cache.keys():
		var data: PlayerAnimationData = _cache[key]
		if data != null and key.begins_with(ANIMATIONS_PATH) \
				and PlayerArt.is_in_use(data.object_handle):
			continue
		_cache.erase(key)
	for path: String in _json_cache.keys():
		if not path.begins_with(SHARED_DIR + "/"):
			_json_cache.erase(path)


static func _read_json(path: String) -> Variant:
	if _json_cache.has(path):
		return _json_cache[path]
	if not FileAccess.file_exists(path):
		push_error("PlayerAnimationData: no existe %s" % path)
		return null
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("PlayerAnimationData: %s no es un objeto JSON válido" % path)
		return null
	_json_cache[path] = parsed
	return parsed


func _build(obj: Dictionary, manifest: Dictionary, images_dir: String) -> bool:
	object_handle = int(obj["object_handle"])
	object_name = str(obj.get("object_name", ""))
	var images: Dictionary = manifest.get("images", {})
	for a in obj.get("animations", []):
		var dirs := {}
		for d in a.get("directions", []):
			var dd := Direction.new()
			dd.direction = int(d["direction"])
			dd.speed = int(d["min_speed"])
			dd.max_speed = int(d["max_speed"])
			dd.repeat = int(d["repeat"])
			dd.repeat_frame = int(d["repeat_frame"])
			for h in d["frames"]:
				var handle := int(h)
				var key := str(handle)
				if not images.has(key):
					push_error("PlayerAnimationData: la imagen %d (objeto %d) no está en el manifest" % [handle, object_handle])
					return false
				var tex: Texture2D = load(images_dir.path_join("%d.png" % handle))
				if tex == null:
					push_error("PlayerAnimationData: no se pudo cargar %d.png" % handle)
					return false
				var hs: Array = images[key]["hotspot"]
				dd.images.append(handle)
				dd.textures.append(tex)
				dd.hotspots.append(Vector2i(int(hs[0]), int(hs[1])))
			dirs[dd.direction] = dd
		_anims[int(a["index"])] = dirs
	return true


## Número de animaciones del objeto (PlayerSkin_Sonic: 39; los índices no son
## consecutivos, faltan 3, 6, 9 y 39).
func animation_count() -> int:
	return _anims.size()


func has_animation(index: int) -> bool:
	return _anims.has(index)


## Índices de animación, ordenados.
func animation_indices() -> Array:
	var keys := _anims.keys()
	keys.sort()
	return keys


## Direcciones que tiene la animación, ordenadas.
func directions(index: int) -> Array:
	if not _anims.has(index):
		return []
	var keys: Array = _anims[index].keys()
	keys.sort()
	return keys


## La dirección pedida, o null si la animación no la tiene.
func get_direction(index: int, direction: int) -> Direction:
	if not _anims.has(index):
		return null
	return _anims[index].get(direction, null)
