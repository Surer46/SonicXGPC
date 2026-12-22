extends RefCounted
## A141: icono del juego para Android y PC.
##
## Comprueba que los seis archivos de port/assets/ui/icon/ existen con los
## tamaños esperados, que sus .import usan compresión sin pérdida y que
## project.godot y export_presets.cfg (preset «Android prueba») apuntan a ellos.

const ICON_DIR := "res://assets/ui/icon"
const PROJECT := "res://project.godot"
const PRESET := "res://export_presets.cfg"

const ICONOS_PNG := {
	"icon.png": Vector2i(256, 256),
	"icon_192.png": Vector2i(192, 192),
	"icon_foreground.png": Vector2i(432, 432),
	"icon_background.png": Vector2i(432, 432),
	"icon_monochrome.png": Vector2i(432, 432),
}

const ICONO_ICO := "icon.ico"


func test_archivos_existen_y_tamanos_png() -> Variant:
	var ico_path := ICON_DIR.path_join(ICONO_ICO)
	if not FileAccess.file_exists(ico_path):
		return "falta %s" % ico_path
	var f := FileAccess.open(ico_path, FileAccess.READ)
	if f == null or f.get_length() <= 0:
		return "%s está vacío o no se pudo abrir" % ico_path
	f.close()

	for nombre: String in ICONOS_PNG:
		var ruta := ICON_DIR.path_join(nombre)
		if not FileAccess.file_exists(ruta):
			return "falta %s" % ruta
		var img := Image.load_from_file(ProjectSettings.globalize_path(ruta))
		if img == null or img.is_empty():
			return "no se pudo cargar la imagen %s" % ruta
		var esperado: Vector2i = ICONOS_PNG[nombre]
		var real := Vector2i(img.get_width(), img.get_height())
		if real != esperado:
			return "%s mide %dx%d, se esperaba %dx%d" % [ruta, real.x, real.y, esperado.x, esperado.y]
	return true


func test_imports_sin_compresion_con_perdida() -> Variant:
	for nombre: String in ICONOS_PNG:
		var imp := ICON_DIR.path_join(nombre) + ".import"
		if not FileAccess.file_exists(imp):
			return "falta %s" % imp
		var texto := FileAccess.get_file_as_string(imp)
		if not _linea_presente(texto, "compress/mode=0"):
			return "%s no tiene compress/mode=0" % imp
	return true


func test_project_godot_apunta_a_iconos() -> Variant:
	var p := FileAccess.get_file_as_string(PROJECT)
	if p.is_empty():
		return "no se pudo leer %s" % PROJECT
	for linea: String in [
		"config/icon=\"res://assets/ui/icon/icon.png\"",
		"config/windows_native_icon=\"res://assets/ui/icon/icon.ico\"",
	]:
		if not _linea_presente(p, linea):
			return "falta «%s» en %s" % [linea, PROJECT]
	return true


func test_preset_android_apunta_a_iconos() -> Variant:
	var p := FileAccess.get_file_as_string(PRESET)
	if p.is_empty():
		return "no se pudo leer %s" % PRESET
	for linea: String in [
		"launcher_icons/main_192x192=\"res://assets/ui/icon/icon_192.png\"",
		"launcher_icons/adaptive_foreground_432x432=\"res://assets/ui/icon/icon_foreground.png\"",
		"launcher_icons/adaptive_background_432x432=\"res://assets/ui/icon/icon_background.png\"",
		"launcher_icons/adaptive_monochrome_432x432=\"res://assets/ui/icon/icon_monochrome.png\"",
	]:
		if not _linea_presente(p, linea):
			return "falta «%s» en %s" % [linea, PRESET]
	return true


func _linea_presente(texto: String, linea: String) -> bool:
	for l: String in texto.split("\n"):
		if l.strip_edges() == linea:
			return true
	return false
