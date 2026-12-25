class_name SpecialStageAssets
extends RefCounted
## Carga y caché de texturas, hotspots y animaciones de port/assets/special_stages/.

static var _loaded: bool = false
static var _images_meta: Dictionary = {}
static var _anims_by_name: Dictionary = {}
static var _textures: Dictionary = {}


static func ensure_loaded() -> void:
	if _loaded:
		return
	var m_text := FileAccess.get_file_as_string(SpecialStageConstants.MANIFEST_JSON_PATH)
	var m_parsed: Variant = JSON.parse_string(m_text)
	assert(typeof(m_parsed) == TYPE_DICTIONARY, "manifest.json inválido")
	_images_meta = (m_parsed as Dictionary).get("images", {})

	var a_text := FileAccess.get_file_as_string(SpecialStageConstants.ANIMATIONS_JSON_PATH)
	var a_parsed: Variant = JSON.parse_string(a_text)
	assert(typeof(a_parsed) == TYPE_DICTIONARY, "animations.json inválido")
	_anims_by_name = {}
	for obj_var in (a_parsed as Dictionary).get("objects", []):
		var obj: Dictionary = obj_var
		var obj_name := String(obj.get("object_name", ""))
		var anim_map: Dictionary = {}
		for anim_var in obj.get("animations", []):
			var anim: Dictionary = anim_var
			anim_map[int(anim.get("index", 0))] = anim.get("directions", [])
		_anims_by_name[obj_name] = anim_map
	_loaded = true


static func clear_cache() -> void:
	_loaded = false
	_images_meta = {}
	_anims_by_name = {}
	_textures = {}


static func get_texture(image_handle: String) -> Texture2D:
	ensure_loaded()
	if _textures.has(image_handle):
		return _textures[image_handle]
	var info: Dictionary = _images_meta.get(image_handle, {})
	var raw_path := String(info.get("path", ""))
	if raw_path == "":
		return null
	var res_path := _to_res_path(raw_path)
	var tex: Texture2D = load(res_path) as Texture2D
	_textures[image_handle] = tex
	return tex


static func get_hotspot(image_handle: String) -> Vector2:
	ensure_loaded()
	var info: Dictionary = _images_meta.get(image_handle, {})
	var hs: Array = info.get("hotspot", [0, 0])
	return Vector2(float(hs[0]), float(hs[1]))


static func get_image_size(image_handle: String) -> Vector2:
	ensure_loaded()
	var info: Dictionary = _images_meta.get(image_handle, {})
	return Vector2(float(info.get("width", 0)), float(info.get("height", 0)))


static func get_animation(obj_name: String, anim_index: int, direction: int = 0) -> Dictionary:
	ensure_loaded()
	var anim_map: Dictionary = _anims_by_name.get(obj_name, {})
	var dirs: Array = anim_map.get(anim_index, [])
	if dirs.is_empty():
		return {}
	for d_var in dirs:
		var d: Dictionary = d_var
		if int(d.get("direction", 0)) == direction:
			return d
	return dirs[0]


static func get_frame_handle(
	obj_name: String,
	anim_index: int,
	frame_index: int,
	direction: int = 0
) -> String:
	var anim := get_animation(obj_name, anim_index, direction)
	var frames: Array = anim.get("frames", [])
	if frames.is_empty():
		return ""
	var idx := posmod(frame_index, frames.size())
	return str(int(frames[idx]))


static func character_object_name(character_id: int) -> String:
	match character_id:
		PhysicsConstants.CHARACTER_TAILS:
			return SpecialStageConstants.OBJ_TAILS
		PhysicsConstants.CHARACTER_KNUCKLES:
			return SpecialStageConstants.OBJ_KNUCKLES
	return SpecialStageConstants.OBJ_SONIC


static func _to_res_path(raw_path: String) -> String:
	if raw_path.begins_with("res://"):
		return raw_path
	if raw_path.begins_with("port/"):
		return "res://" + raw_path.substr(5)
	return "res://" + raw_path
