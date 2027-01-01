extends RefCounted
## Trazas guardadas de las pruebas de Cosmic Engine sobre mapas inventados
## (engine/tests/referencias/): lo que daba el GDScript, una huella por tick y
## una línea por caso. Las graba cosmic/herramientas/graba_trazas.gd.

const DIR := "res://engine/tests/referencias/"
const HASH_LENGTH := 8

## "" en la suite (compara la librería con lo guardado), "grabar" o "comprobar"
## (guarda o compara lo que da el GDScript).
static var mode := ""
## Lo que dejaron las grabaciones y comprobaciones: nombre -> mensajes.
static var report := {}

var _name: String
var _stored := {} # caso -> PackedStringArray de huellas
var _seen := {} # caso -> PackedStringArray de huellas


func _init(p_name: String) -> void:
	_name = p_name
	var file := FileAccess.open(_path(), FileAccess.READ)
	if file == null:
		return
	while not file.eof_reached():
		var parts := file.get_line().split("\t")
		if parts.size() == 2:
			_stored[parts[0]] = parts[1].split(" ")


## "" si el caso coincide; si no, en qué caso y tick difiere.
func check(key: String, native_trace: Array, script_trace: Array) -> String:
	# Dos casos con la misma clave se pisarían al grabar.
	if _seen.has(key):
		return "%s: el caso %s está repetido" % [_name, key]
	_seen[key] =_hashes(script_trace if mode != "" else native_trace)
	if mode != "":
		return ""
	if _stored.is_empty():
		return "falta la referencia %s" % _path()
	if not _stored.has(key):
		return "%s: falta el caso %s en la referencia" % [_name, key]
	return _difference(key, _stored[key], _seen[key])


## Al terminar todos los casos: no puede sobrar ninguno. Grabando, escribe.
func finish() -> String:
	var changed: Array[String] = []
	for key: String in _seen:
		if not _stored.has(key) or _stored[key] != _seen[key]:
			changed.append(key)
	var removed: Array = _stored.keys().filter(func(key: String) -> bool: return not _seen.has(key))
	if mode == "":
		return "" if removed.is_empty() else "%s: sobran casos en la referencia: %s" % [_name, str(removed)]
	if changed.is_empty() and removed.is_empty():
		return ""
	report[_name] = "%d casos nuevos o cambiados (%s), %d quitados" % [changed.size(),
			", ".join(changed.slice(0, 20)), removed.size()]
	if mode == "grabar":
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIR))
		var file := FileAccess.open(_path(), FileAccess.WRITE)
		if file == null:
			return "no se puede escribir %s" % _path()
		for key: String in _seen:
			file.store_string("%s\t%s\n" % [key, " ".join(_seen[key])])
	return ""


func _path() -> String:
	return DIR + _name + ".txt"


func _hashes(trace: Array) -> PackedStringArray:
	var out := PackedStringArray()
	for row: Variant in trace:
		out.append(var_to_str(row).md5_text().left(HASH_LENGTH))
	return out


func _difference(key: String, stored: PackedStringArray, got: PackedStringArray) -> String:
	for i in mini(stored.size(), got.size()):
		if stored[i] != got[i]:
			return "%s: el caso %s difiere de la referencia en el tick %d" % [_name, key, i]
	if stored.size() != got.size():
		return "%s: el caso %s tiene %d ticks y la referencia %d" % [_name, key, got.size(), stored.size()]
	return ""
