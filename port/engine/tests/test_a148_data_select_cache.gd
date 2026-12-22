extends RefCounted
## Pruebas de caché estática y preload de DataSelectAssets (A148).

const DataSelectAssets := preload("res://menus/data_select/data_select_assets.gd")


func test_shared_textures_between_instances() -> Variant:
	var a := DataSelectAssets.new()
	var b := DataSelectAssets.new()
	a.load_all()
	b.load_all()

	if not a.missing_assets.is_empty():
		return "instancia a reporta imágenes faltantes: %s" % [a.missing_assets]
	if not b.missing_assets.is_empty():
		return "instancia b reporta imágenes faltantes: %s" % [b.missing_assets]

	var fixed_pairs := [
		["marco_ranura", a.marco_ranura, b.marco_ranura],
		["marco_no_save", a.marco_no_save, b.marco_no_save],
		["nuevo", a.nuevo, b.nuevo],
		["robotnik_del", a.robotnik_del, b.robotnik_del],
		["etiqueta_no_save", a.etiqueta_no_save, b.etiqueta_no_save],
		["etiqueta_delete", a.etiqueta_delete, b.etiqueta_delete],
		["cursor", a.cursor, b.cursor],
		["emerald_grey", a.emerald_grey, b.emerald_grey],
	]
	for pair in fixed_pairs:
		if pair[1] == null:
			return "%s es null en instancia a" % pair[0]
		if not is_same(pair[1], pair[2]):
			return "%s no comparte la misma textura entre instancias" % pair[0]

	if a.emerald_phases.size() != DataSelectAssets.EMERALD_PHASE_FILES.size():
		return "emerald_phases tiene %d elementos, esperaba %d" % [
			a.emerald_phases.size(), DataSelectAssets.EMERALD_PHASE_FILES.size()
		]
	if b.emerald_phases.size() != a.emerald_phases.size():
		return "emerald_phases difiere de tamaño entre instancias"
	for i in a.emerald_phases.size():
		if a.emerald_phases[i] == null:
			return "emerald_phases[%d] es null" % i
		if not is_same(a.emerald_phases[i], b.emerald_phases[i]):
			return "emerald_phases[%d] no comparte la misma textura" % i

	return true


func test_shared_outlined_arrows_and_dimensions() -> Variant:
	var a := DataSelectAssets.new()
	var b := DataSelectAssets.new()
	a.load_all()
	b.load_all()

	var arrows := [
		["arrow_up", a.arrow_up, b.arrow_up, DataSelectAssets.FLECHA_ARRIBA_PATH],
		["arrow_down", a.arrow_down, b.arrow_down, DataSelectAssets.FLECHA_ABAJO_PATH],
		["arrow_left", a.arrow_left, b.arrow_left, DataSelectAssets.FLECHA_IZQUIERDA_PATH],
		["arrow_right", a.arrow_right, b.arrow_right, DataSelectAssets.FLECHA_DERECHA_PATH],
	]
	for entry in arrows:
		var label: String = entry[0]
		var ta: Texture2D = entry[1]
		var tb: Texture2D = entry[2]
		var path: String = entry[3]
		if ta == null:
			return "%s es null en instancia a" % label
		if not is_same(ta, tb):
			return "%s no comparte la misma textura con contorno entre instancias" % label
		var orig := load(path) as Texture2D
		if orig == null:
			return "no se pudo cargar la imagen original %s" % path
		if ta.get_width() != orig.get_width() + 2 or ta.get_height() != orig.get_height() + 2:
			return "%s mide %dx%d, esperaba %dx%d" % [
				label,
				ta.get_width(),
				ta.get_height(),
				orig.get_width() + 2,
				orig.get_height() + 2,
			]

	return true


func test_shared_thumbnail_and_portrait_cache() -> Variant:
	var a := DataSelectAssets.new()
	var b := DataSelectAssets.new()
	var path := DataSelectAssets.HEADER_PATH
	var thumb_a := a.load_thumbnail(path)
	var thumb_b := b.load_thumbnail(path)
	if thumb_a == null or not is_same(thumb_a, thumb_b):
		return "load_thumbnail no comparte la misma textura entre instancias"
	var port_a := a.load_portrait(path)
	var port_b := b.load_portrait(path)
	if port_a == null or not is_same(port_a, port_b):
		return "load_portrait no comparte la misma textura entre instancias"
	return true
