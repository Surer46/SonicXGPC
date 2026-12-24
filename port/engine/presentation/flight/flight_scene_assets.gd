class_name FlightSceneAssets
extends RefCounted
## Carga y caché de texturas, hotspots, animaciones e instancias desde un
## escena.json de nivel de vuelo (A93).
##
## No nombra ninguna zona: recibe la ruta del JSON desde quien monta la escena.

var base_dir: String = ""
var data: Dictionary = {}
var missing_assets: Array[String] = []

var _textures: Dictionary = {}


static func load_from_json(json_path: String) -> FlightSceneAssets:
	var assets := FlightSceneAssets.new()
	if not FileAccess.file_exists(json_path):
		assets.missing_assets.append(json_path)
		push_error("FlightSceneAssets: no existe %s" % json_path)
		return assets
	# Compartido y de solo lectura: LevelGate puede haberlo leído ya en hilo.
	var parsed: Variant = LevelDataCache.get_json(json_path)
	if typeof(parsed) != TYPE_DICTIONARY:
		assets.missing_assets.append(json_path)
		push_error("FlightSceneAssets: JSON inválido en %s" % json_path)
		return assets
	assets.data = parsed as Dictionary
	assets.base_dir = json_path.get_base_dir()
	return assets


func is_valid() -> bool:
	return not data.is_empty() and data.has("imagenes") and data.has("objetos")


## Rutas de las imágenes de los objetos pedidos; sin handles, las de todas.
func image_paths(handles: Array[int] = []) -> PackedStringArray:
	var ids: Array = []
	if handles.is_empty():
		for key: String in data.get("imagenes", {}):
			ids.append(int(key))
	else:
		var objects: Dictionary = data.get("objetos", {})
		for handle in handles:
			for image: Variant in (objects.get(str(handle), {}) as Dictionary).get("imagenes", []):
				ids.append(int(image))
	var out: PackedStringArray = []
	for id: int in ids:
		var rel := str(image_info(id).get("archivo", ""))
		var path := base_dir.path_join(rel)
		if rel != "" and not out.has(path):
			out.append(path)
	return out


func image_info(image_id: int) -> Dictionary:
	var imgs: Dictionary = data.get("imagenes", {})
	var key := str(image_id)
	if not imgs.has(key):
		return {}
	return imgs[key] as Dictionary


func image_hotspot(image_id: int) -> Vector2i:
	var info := image_info(image_id)
	var hs: Variant = info.get("hotspot", [0, 0])
	if typeof(hs) == TYPE_ARRAY and (hs as Array).size() >= 2:
		return Vector2i(int(hs[0]), int(hs[1]))
	return Vector2i.ZERO


func load_image_texture(image_id: int) -> Texture2D:
	if _textures.has(image_id):
		return _textures[image_id] as Texture2D
	var info := image_info(image_id)
	var rel := str(info.get("archivo", ""))
	if rel == "":
		missing_assets.append("image:%d" % image_id)
		return null
	var full_path := base_dir.path_join(rel)
	var tex: Texture2D = load(full_path) as Texture2D
	if tex == null:
		missing_assets.append(full_path)
		push_error("FlightSceneAssets: no se pudo cargar %s" % full_path)
		return null
	_textures[image_id] = tex
	return tex


func object_data(handle: int) -> Dictionary:
	var objs: Dictionary = data.get("objetos", {})
	var key := str(handle)
	if not objs.has(key):
		return {}
	return objs[key] as Dictionary


## Devuelve {frames: Array[int], speed: int, loop: bool} para una animación y
## dirección de un objeto Active, o imágenes de un Backdrop.
func object_animation(handle: int, anim_index: int = 0, dir_index: int = 0) -> Dictionary:
	var obj := object_data(handle)
	if obj.is_empty():
		return {}
	var anims: Variant = obj.get("animaciones", [])
	if typeof(anims) == TYPE_ARRAY and not (anims as Array).is_empty():
		for a_var in anims as Array:
			if typeof(a_var) != TYPE_DICTIONARY:
				continue
			var a := a_var as Dictionary
			if int(a.get("indice", -1)) != anim_index:
				continue
			var dirs: Variant = a.get("direcciones", [])
			if typeof(dirs) != TYPE_ARRAY or (dirs as Array).is_empty():
				return {}
			var chosen: Dictionary = dirs[0] as Dictionary
			for d_var in dirs as Array:
				if typeof(d_var) == TYPE_DICTIONARY and int((d_var as Dictionary).get("direccion", -1)) == dir_index:
					chosen = d_var as Dictionary
					break
			var frames: Array[int] = []
			for f_var in chosen.get("imagenes", []):
				frames.append(int(f_var))
			var rep := int(chosen.get("repeticion", 0))
			return {
				"frames": frames,
				"speed": int(chosen.get("velocidad_max", chosen.get("velocidad_min", 50))),
				"loop": rep == 0,
			}
	var imgs: Variant = obj.get("imagenes", [])
	if typeof(imgs) == TYPE_ARRAY and not (imgs as Array).is_empty():
		var frames_bd: Array[int] = []
		for f_var in imgs as Array:
			frames_bd.append(int(f_var))
		return {"frames": frames_bd, "speed": 0, "loop": false}
	return {}


func object_first_image(handle: int) -> int:
	var anim := object_first_animation(handle)
	var frames: Array = anim.get("frames", [])
	if frames.is_empty():
		return -1
	return int(frames[0])


## Devuelve la animación índice 0 si existe, o la primera animación disponible
## del objeto (útil para objetos como 727 índice 12 o 761 índice 4).
func object_first_animation(handle: int, dir_index: int = 0) -> Dictionary:
	var obj := object_data(handle)
	if obj.is_empty():
		return {}
	var anims: Variant = obj.get("animaciones", [])
	if typeof(anims) == TYPE_ARRAY and not (anims as Array).is_empty():
		for a_var in anims as Array:
			if typeof(a_var) == TYPE_DICTIONARY and int((a_var as Dictionary).get("indice", -1)) == 0:
				return object_animation(handle, 0, dir_index)
		var first_var: Variant = (anims as Array)[0]
		if typeof(first_var) == TYPE_DICTIONARY:
			return object_animation(handle, int((first_var as Dictionary).get("indice", 0)), dir_index)
	return object_animation(handle, 0, dir_index)


func instances_of(handle: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var all_inst: Variant = data.get("instancias", [])
	if typeof(all_inst) != TYPE_ARRAY:
		return out
	for item in all_inst as Array:
		if typeof(item) == TYPE_DICTIONARY and int((item as Dictionary).get("handle", -1)) == handle:
			out.append(item as Dictionary)
	return out
