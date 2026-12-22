extends SceneTree
## Runner de pruebas headless del proyecto.
##
## Uso (desde la raíz del repo; normalmente vía tests/correr_pruebas.ps1):
##   godot --headless --path port --script res://tests/runner.gd
##
## Con la variable de entorno SXG_SUITE_PARTE="i/n" corre solo la parte i de n
## (ver reparto.gd); sin ella, corre todo. Es variable de entorno y no argumento
## para que el juego no la vea en OS.get_cmdline_user_args().
##
## Descubre todos los archivos res://**/tests/test_*.gd, instancia cada uno y
## llama a cada método que empiece con "test_". Una prueba pasa SOLO si
## devuelve exactamente el bool true; cualquier otra cosa (false, null, una
## String con el error...) es fallo. Un script que no carga cuenta como fallo.
## No hace falta heredar de ninguna clase base.
##
## Código de salida: 0 si todo pasa; 1 si hay fallos o no se encontró ninguna prueba.
##
## Antes de la primera prueba, ScreenMode.config_path pasa a SUITE_CONFIG (A24b):
## ninguna lee la configuración del equipo (user://settings.cfg). Una prueba que
## necesite escribir configuración usa su propio archivo y restaura la ruta.

const SUITE_CONFIG := "user://test_suite_settings.cfg"
const Reparto := preload("res://tests/reparto.gd")
const PART_ENV := "SXG_SUITE_PARTE"

var _total := 0
var _failures := 0


func _initialize() -> void:
	# El archivo no debe existir: sin él, el modo es el por defecto.
	DirAccess.remove_absolute(SUITE_CONFIG)
	ScreenMode.config_path = SUITE_CONFIG
	var files: Array[String] = []
	_collect("res://", files)
	files.sort()
	var part := OS.get_environment(PART_ENV)
	if part != "":
		files = Reparto.parte(files, int(part.get_slice("/", 0)), int(part.get_slice("/", 1)))
	for path in files:
		_run_file(path)
	print("")
	print("%d pruebas, %d fallos" % [_total, _failures])
	if _total == 0:
		print("ERROR: no se encontró ninguna prueba")
		quit(1)
		return
	quit(1 if _failures > 0 else 0)


func _collect(dir_path: String, out: Array[String]) -> void:
	var dir := DirAccess.open(dir_path)
	if dir == null:
		return
	dir.include_hidden = false
	for sub in dir.get_directories():
		if sub.begins_with("."):
			continue
		_collect(dir_path.path_join(sub), out)
	if dir_path.get_file() != "tests":
		return
	for f in dir.get_files():
		if f.begins_with("test_") and f.ends_with(".gd"):
			out.append(dir_path.path_join(f))


func _fail(name: String, why: String) -> void:
	_total += 1
	_failures += 1
	print("FALLA  %s  %s" % [name, why])


func _run_file(path: String) -> void:
	var script: Script = ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE)
	if script == null or not script.can_instantiate():
		_fail(path, "(el script no carga)")
		return
	var obj: Object = script.new()
	if obj == null:
		_fail(path, "(no se pudo instanciar)")
		return
	var names: Array[String] = []
	for m in script.get_script_method_list():
		var n: String = m["name"]
		if n.begins_with("test_") and not names.has(n):
			names.append(n)
	if names.is_empty():
		_fail(path, "(no tiene métodos test_)")
	for n in names:
		_total += 1
		var t0 := Time.get_ticks_msec()
		var result: Variant = obj.call(n)
		var ok: bool = typeof(result) == TYPE_BOOL and result == true
		var label := "%s::%s" % [path.trim_prefix("res://"), n]
		print("TIEMPO %d %s" % [Time.get_ticks_msec() - t0, label])
		if ok:
			print("ok     " + label)
		else:
			_failures += 1
			print("FALLA  %s  -> %s" % [label, str(result)])
	if obj is Node:
		obj.free()
