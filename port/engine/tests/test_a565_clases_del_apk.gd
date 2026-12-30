extends RefCounted
## A565: lo que un preset exporta no puede depender de lo que ese preset excluye.
##
## Un guion que nombra el class_name de un guion excluido no compila en la
## compilación exportada, aunque en la PC (con todos los archivos) sí. Para cada
## preset de export_presets.cfg se comprueban los nombres de clase, los preload
## y los ext_resource. La prueba solo lee texto; no exporta nada.

const PRESETS := "res://export_presets.cfg"
const MENU_SCRIPT := "res://menus/debug_level_return.gd"
const RECORDER_SCRIPT := "res://engine/debug/play_recorder.gd"
## Forma de mount_recorder_for_scene antes del arreglo.
const OLD_MENU_TEXT := """class_name DebugLevelReturn
extends Node

static func mount_recorder_for_scene(scene: Node) -> PlayRecorder:
	var recorder := PlayRecorder.new()
	recorder.name = PlayRecorder.NODE_NAME
	return recorder
"""

const STRINGS := "\"\"\"[\\s\\S]*?\"\"\"|'''[\\s\\S]*?'''|\"(?:\\\\.|[^\"\\\\\\n])*\"|'(?:\\\\.|[^'\\\\\\n])*'"

## Ruta -> texto de cada guion, escena y recurso de texto del proyecto.
var _files: Dictionary = {}
## Ruta -> guion sin comentarios ni textos entre comillas.
var _code_cache: Dictionary = {}
var _strings_or_comment := RegEx.create_from_string(STRINGS + "|#[^\\n]*")
var _keep_strings := RegEx.create_from_string("(" + STRINGS + ")|#[^\\n]*")
var _class_name := RegEx.create_from_string("\\bclass_name\\s+(\\w+)")
var _preload := RegEx.create_from_string("\\bpreload\\s*\\(\\s*[\"']([^\"']+)[\"']")
var _ext_resource := RegEx.create_from_string("(?m)^\\[ext_resource\\b.*?\\spath=\"([^\"]+)\"")


func test_ningun_preset_depende_de_lo_que_excluye() -> Variant:
	var cfg := ConfigFile.new()
	if cfg.load(PRESETS) != OK:
		return "no se pudo leer %s" % PRESETS
	_load_files()
	if not _files.has(MENU_SCRIPT) or not _files.has(RECORDER_SCRIPT):
		return "el recorrido del proyecto no encontró los guiones esperados"
	var errors: Array[String] = []
	var presets := 0
	for section: String in cfg.get_sections():
		if not cfg.has_section_key(section, "name"):
			continue
		presets += 1
		errors.append_array(_errors(cfg.get_value(section, "name"),
				cfg.get_value(section, "exclude_filter", ""), _files))
	if presets == 0:
		return "no hay presets en %s" % PRESETS
	return true if errors.is_empty() else "\n".join(errors)


func test_detecta_el_texto_de_antes() -> Variant:
	_load_files()
	var files := _files.duplicate()
	files[MENU_SCRIPT] = OLD_MENU_TEXT
	_code_cache.erase(MENU_SCRIPT)
	var errors := _errors("viejo", "engine/debug/*, engine/tests/*", files)
	_code_cache.erase(MENU_SCRIPT)
	var want := "preset «viejo»: %s nombra la clase PlayRecorder" % MENU_SCRIPT
	for error in errors:
		if error.begins_with(want):
			return true
	return "no detectó el caso antiguo: %s" % str(errors)


func test_comentarios_textos_y_rutas() -> Variant:
	var files := {
		"res://a565/fuera.gd": "class_name A565Fuera\n",
		"res://a565/quieto.gd": "# A565Fuera\nvar s := \"A565Fuera # x\"\nvar t := 'A565Fuera'\n",
		"res://a565/carga.gd": "const F := preload(\"fuera.gd\")\n",
		"res://a565/escena.tscn": "[ext_resource type=\"Script\" path=\"res://a565/fuera.gd\" id=\"1\"]\n",
	}
	var errors := _errors("p", "a565/fuera*", files)
	_code_cache.clear()
	if errors.size() != 2:
		return "se esperaban el preload y el ext_resource: %s" % str(errors)
	return true


func test_android_prueba_lleva_el_registro() -> Variant:
	var cfg := ConfigFile.new()
	if cfg.load(PRESETS) != OK:
		return "no se pudo leer %s" % PRESETS
	for section: String in cfg.get_sections():
		if cfg.get_value(section, "name", "") != "Android prueba":
			continue
		if _excluded(RECORDER_SCRIPT, cfg.get_value(section, "exclude_filter", "")):
			return "«Android prueba» excluye %s" % RECORDER_SCRIPT
		return true
	return "falta el preset «Android prueba»"


## Dependencias de los archivos exportados hacia los excluidos por el filtro.
func _errors(preset: String, filter: String, files: Dictionary) -> Array[String]:
	var exported: Array[String] = []
	var classes: Array[String] = []
	for path: String in files:
		if not _excluded(path, filter):
			exported.append(path)
		elif path.ends_with(".gd"):
			for found in _class_name.search_all(_code(path, files)):
				classes.append(found.get_string(1))
	var named: RegEx = null
	if not classes.is_empty():
		named = RegEx.create_from_string("\\b(?:%s)\\b" % "|".join(classes))
	var errors: Array[String] = []
	for path in exported:
		var text: String = files[path]
		var is_script := path.ends_with(".gd")
		# El texto crudo descarta casi todos antes de limpiar el guion.
		if is_script and named != null and named.search(text) != null:
			for found in named.search_all(_code(path, files)):
				var error := "preset «%s»: %s nombra la clase %s, de un guion excluido" \
						% [preset, path, found.get_string()]
				if not errors.has(error):
					errors.append(error)
		var loader := _preload if is_script else _ext_resource
		if is_script:
			text = _keep_strings.sub(text, "$1", true)
		for found in loader.search_all(text):
			var target := _resolve(found.get_string(1), path)
			if _excluded(target, filter):
				errors.append("preset «%s»: %s carga %s, que está excluido" % [preset, path, target])
	return errors


func _code(path: String, files: Dictionary) -> String:
	if not _code_cache.has(path):
		_code_cache[path] = _strings_or_comment.sub(files[path], " ", true)
	return _code_cache[path]


## Como el exportador de Godot: patrón relativo a res://, «*» cruza carpetas.
func _excluded(path: String, filter: String) -> bool:
	var relative := path.trim_prefix("res://")
	for pattern: String in filter.split(",", false):
		if relative.matchn(pattern.strip_edges()):
			return true
	return false


func _resolve(target: String, from: String) -> String:
	if target.begins_with("uid://"):
		var id := ResourceUID.text_to_id(target)
		return ResourceUID.get_id_path(id) if ResourceUID.has_id(id) else target
	if target.contains("://"):
		return target
	return from.get_base_dir().path_join(target).simplify_path()


func _load_files() -> void:
	if _files.is_empty():
		_collect("res://")


## Las carpetas ocultas o con .gdignore no se exportan.
func _collect(dir_path: String) -> void:
	var dir := DirAccess.open(dir_path)
	if dir == null or dir.file_exists(".gdignore"):
		return
	dir.include_hidden = false
	for sub in dir.get_directories():
		if not sub.begins_with("."):
			_collect(dir_path.path_join(sub))
	for f in dir.get_files():
		if f.get_extension() in ["gd", "tscn", "tres"]:
			var path := dir_path.path_join(f)
			_files[path] = FileAccess.get_file_as_string(path)
