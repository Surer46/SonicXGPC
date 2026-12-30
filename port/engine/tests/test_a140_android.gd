extends RefCounted
## A140: configuración del APK de prueba para Android.
##
## Verifica port/export_presets.cfg (preset «Android prueba»), las claves de
## project.godot que necesita Android, que el arte no cambia (filtro nearest,
## ninguna textura con compresión con pérdida) y que .gitignore no deja subir
## APK ni firmas. La prueba lee archivos de texto del proyecto; no exporta nada.

const PRESET := "res://export_presets.cfg"
const PROJECT := "res://project.godot"


func test_preset_android_prueba_existe() -> Variant:
	var p := FileAccess.get_file_as_string(PRESET)
	if p.is_empty():
		return "no se pudo leer %s" % PRESET
	for linea: String in [
		"name=\"Android prueba\"",
		"platform=\"Android\"",
		"export_filter=\"all_resources\"",
		"architectures/arm64-v8a=true",
		"architectures/armeabi-v7a=false",
		"architectures/x86=false",
		"architectures/x86_64=false",
		"gradle_build/use_gradle_build=false",
		"gradle_build/compress_native_libraries=false",
		"gradle_build/export_format=0",
		"version/code=2",
		"version/name=\"v0.1.1-demo\"",
		"package/unique_name=\"org.sonicxgclassic.prueba\"",
		"package/name=\"Sonic XG+ Classic\"",
		"screen/immersive_mode=true",
	]:
		if not _linea_presente(p, linea):
			return "falta «%s» en %s" % [linea, PRESET]
	return true


func test_filtro_incluye_extensiones_que_se_leen_en_marcha() -> Variant:
	var p := FileAccess.get_file_as_string(PRESET)
	if p.is_empty():
		return "no se pudo leer %s" % PRESET
	var include := _valor_clave(p, "include_filter")
	if include == "":
		return "sin include_filter en %s" % PRESET
	# FileAccess en marcha: .json de niveles (colisión, agua, layout),
	# manifiestos de imágenes, animaciones, fuente, cintas, GUI del HUD,
	# catálogo de audio y escenas de vuelo; .sxr para los replays
	# (replay_file.gd).
	for ext: String in ["*.json", "*.sxr"]:
		if not include.contains(ext):
			return "include_filter «%s» no incluye %s" % [include, ext]
	var exclude := _valor_clave(p, "exclude_filter")
	if exclude == "":
		return "sin exclude_filter en %s" % PRESET
	# De engine/debug solo se queda fuera lo que no usa el juego: el APK de prueba
	# lleva play_recorder.gd (A565).
	for carpeta: String in ["engine/tests/*", "engine/debug/demo_*",
			"engine/debug/level_debug_view*", "engine/debug/medir_*", "tests/*", ".scratch/*"]:
		if not exclude.contains(carpeta):
			return "exclude_filter «%s» no excluye %s" % [exclude, carpeta]
	for invalida: String in ["port/tests/*", "port/.scratch/*"]:
		if exclude.contains(invalida):
			return "exclude_filter «%s» no debe usar %s (las rutas son relativas a res://)" % [exclude, invalida]
	return true


func test_preset_sin_permisos() -> Variant:
	var p := FileAccess.get_file_as_string(PRESET)
	if p.is_empty():
		return "no se pudo leer %s" % PRESET
	var re := RegEx.new()
	if re.compile("(?m)^permissions/.*=true") != OK:
		return "no se pudo compilar la expresión de permisos"
	if re.search(p) != null:
		return "hay permisos activados en el preset"
	if p.contains("INTERNET"):
		return "el preset menciona el permiso INTERNET"
	return true


func test_preset_sin_contrasenas_ni_rutas_locales() -> Variant:
	var p := FileAccess.get_file_as_string(PRESET)
	if p.is_empty():
		return "no se pudo leer %s" % PRESET
	var bajo := p.to_lower()
	for palabra: String in ["password", "keystore", ".jks", "user://"]:
		if bajo.contains(palabra):
			return "el preset menciona «%s»" % palabra
	var ruta := RegEx.new()
	if ruta.compile("(?<![A-Za-z])[A-Za-z]:[/\\\\]|/Users/|/home/") != OK:
		return "no se pudo compilar la expresión de rutas"
	if ruta.search("C:/x") == null:
		return "la expresión de rutas no detecta «C:/x»"
	if ruta.search("res://x") != null:
		return "la expresión de rutas confunde «res://x» con una unidad de Windows"
	if ruta.search(p) != null:
		return "el preset contiene una ruta absoluta de esta PC"
	if not _linea_presente(p, "export_path=\"\""):
		return "export_path no está vacío: no debe apuntar a una ruta de esta PC"
	return true


func test_project_godot_solo_android() -> Variant:
	var p := FileAccess.get_file_as_string(PROJECT)
	if p.is_empty():
		return "no se pudo leer %s" % PROJECT
	for linea: String in [
		"window/handheld/orientation=\"sensor_landscape\"",
		"textures/vram_compression/import_etc2_astc=true",
		"textures/canvas_textures/default_texture_filter=0",
	]:
		if not _linea_presente(p, linea):
			return "falta «%s» en %s" % [linea, PROJECT]
	return true


func test_texturas_sin_compresion_con_perdida() -> Variant:
	var rutas: Array[String] = []
	_recolectar_imports("res://", rutas)
	if rutas.is_empty():
		return "no se encontró ninguna textura importada en el proyecto"
	for ruta in rutas:
		var texto := FileAccess.get_file_as_string(ruta)
		for modo: String in ["compress/mode=1", "compress/mode=2", "compress/mode=3", "compress/mode=4"]:
			if texto.contains(modo):
				return "%s usa %s (compresión con pérdida)" % [ruta, modo]
	return true


func test_gitignore_no_versiona_apk() -> Variant:
	var raiz := ProjectSettings.globalize_path("res://")
	var gi := FileAccess.get_file_as_string(raiz.path_join("../.gitignore"))
	if gi.is_empty():
		return "no se pudo leer .gitignore de la raíz del repo"
	for patron: String in ["*.apk", "*.aab", "*.idsig", "*.keystore"]:
		if not _linea_presente(gi, patron):
			return ".gitignore no ignora %s" % patron
	if gi.contains("password") or gi.contains("C:\\") or gi.contains("C:/"):
		return ".gitignore contiene una contraseña o una ruta de esta PC"
	return true


func _linea_presente(texto: String, linea: String) -> bool:
	for l: String in texto.split("\n"):
		if l.strip_edges() == linea:
			return true
	return false


func _valor_clave(texto: String, clave: String) -> String:
	for l: String in texto.split("\n"):
		var s := l.strip_edges()
		if s.begins_with(clave + "="):
			return s.substr(clave.length() + 1)
	return ""


func _recolectar_imports(dir_path: String, out: Array[String]) -> void:
	var dir := DirAccess.open(dir_path)
	if dir == null:
		return
	dir.include_hidden = false
	for sub in dir.get_directories():
		if sub.begins_with("."):
			continue
		_recolectar_imports(dir_path.path_join(sub), out)
	for f in dir.get_files():
		if f.ends_with(".png.import") or f.ends_with(".jpg.import") \
				or f.ends_with(".webp.import") or f.ends_with(".svg.import"):
			out.append(dir_path.path_join(f))
