extends RefCounted
## A533: las luces de la cruceta de Sonic CD quedan centradas en sus brazos.

const CD_DIR := "res://assets/ui/tactil/estilos/sonic_cd/"


static func _rgba(path: String) -> Image:
	var image := Image.load_from_file(ProjectSettings.globalize_path(path))
	if image == null or image.is_empty():
		return null
	image.convert(Image.FORMAT_RGBA8)
	return image


func test_luz_cruceta_cd_simetria_de_flechas() -> Variant:
	var err := ""
	var left := _rgba(CD_DIR + "palanca_flecha_izquierda.png")
	var right := _rgba(CD_DIR + "palanca_flecha_derecha.png")
	var up := _rgba(CD_DIR + "palanca_flecha_arriba.png")
	var down := _rgba(CD_DIR + "palanca_flecha_abajo.png")
	for entry: Array in [
		["izquierda", left], ["derecha", right], ["arriba", up], ["abajo", down]
	]:
		var name := str(entry[0])
		var image: Image = entry[1]
		if image == null:
			return "%s no carga; " % name
		if image.get_size() != Vector2i(64, 64):
			return "%s mide %s, no 64x64; " % [name, str(image.get_size())]
	for y in 64:
		for x in 64:
			if left.get_pixel(x, y) != right.get_pixel(63 - x, y):
				err += "izquierda difiere del espejo de derecha en (%d,%d); " % [x, y]
				break
		if err != "":
			break
	for y in 64:
		for x in 64:
			if up.get_pixel(x, y) != up.get_pixel(63 - x, y):
				err += "arriba difiere de su espejo horizontal en (%d,%d); " % [x, y]
				break
		if err != "" and err.contains("arriba difiere"):
			break
	for y in 63:
		for x in 64:
			if down.get_pixel(x, y) != up.get_pixel(x, 62 - y):
				err += "abajo difiere de arriba reflejada en (%d,%d); " % [x, y]
				break
		if err.contains("abajo difiere"):
			break
	return true if err == "" else err
