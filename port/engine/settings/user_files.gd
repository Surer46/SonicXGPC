class_name UserFiles
extends RefCounted
## Dónde guarda el juego lo del jugador: partidas, opciones y grabaciones (A358).
##
## La versión exportada de Windows es portátil: usa la carpeta data, junto al
## ejecutable. Si ahí no se puede escribir, y en el resto de casos (editor,
## pruebas, Android), usa la carpeta de usuario de Godot.

const USER_ROOT := "user://"
const PORTABLE_DIR := "data"
const PROBE_FILE := ".write_test"

static var _root := ""


## Ruta de un archivo o carpeta del jugador.
static func path(file_name: String) -> String:
	if _root == "":
		var portable := OS.has_feature("template") and OS.has_feature("windows")
		_root = resolve_root(portable, OS.get_executable_path().get_base_dir())
	return _root.path_join(file_name)


## Carpeta que corresponde; crea la portátil si hace falta.
static func resolve_root(portable: bool, executable_dir: String) -> String:
	if not portable:
		return USER_ROOT
	var dir := executable_dir.path_join(PORTABLE_DIR)
	return dir if _is_writable(dir) else USER_ROOT


static func _is_writable(dir: String) -> bool:
	if DirAccess.make_dir_recursive_absolute(dir) != OK:
		return false
	var probe := dir.path_join(PROBE_FILE)
	var file := FileAccess.open(probe, FileAccess.WRITE)
	if file == null:
		return false
	var written := file.store_8(1)
	file.close()
	DirAccess.remove_absolute(probe)
	return written
