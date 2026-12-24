extends RefCounted
## Pruebas de A136: precarga de pantallas de menú (ScenePreloader).
##
## Comprueba el orden de MenuRoutes, que conserva las referencias, que no
## repite trabajo, que un fallo no la detiene y que el estado sigue al cambiar
## de pantalla. Usa recursos pequeños ya existentes y termina siempre la
## precarga antes de resetear el estado estático.

const SCRIPT_A := "res://menus/menu_routes.gd"
const SCRIPT_B := "res://menus/act_catalog.gd"
const SCRIPT_C := "res://menus/character_catalog.gd"
const MISSING := "res://menus/no_existe_a136.tscn"
const MAX_ADVANCES := 5000


static func _clean() -> void:
	if ScenePreloader.is_started() and not ScenePreloader.is_finished():
		_finish()
	ScenePreloader.reset()


static func _finish() -> String:
	var i := 0
	while not ScenePreloader.is_finished() and i < MAX_ADVANCES:
		ScenePreloader.advance()
		if not ScenePreloader.is_finished():
			OS.delay_msec(1)
		i += 1
	if not ScenePreloader.is_finished():
		return "la precarga no terminó en %d avances" % MAX_ADVANCES
	return ""


static func _paths_equal(a: Array, b: Array) -> bool:
	if a.size() != b.size():
		return false
	for i in a.size():
		if a[i] != b[i]:
			return false
	return true


func test_a136_orden() -> Variant:
	_clean()
	var expected: Array[String] = [
		MenuRoutes.MAIN_MENU_SCENE,
		MenuRoutes.OPTIONS_SCENE,
		MenuRoutes.ACT_SELECT_SCENE,
		MenuRoutes.DATA_SELECT_SCENE,
		MenuRoutes.SOUND_TEST_SCENE,
	]
	# A244: detrás de los menús van todos los niveles, el primero delante.
	expected.append_array(MenuRoutes.level_scenes())
	var msg := ""
	if not _paths_equal(ScenePreloader.default_paths(), expected):
		msg = "default_paths no sigue el orden de MenuRoutes: %s" % str(ScenePreloader.default_paths())
	if msg == "" and not ScenePreloader.start([SCRIPT_A, SCRIPT_B], true):
		msg = "start no arrancó con allow_headless"
	if msg == "" and not _paths_equal(ScenePreloader.requested_paths(), [SCRIPT_A, SCRIPT_B]):
		msg = "requested_paths distinto del pedido: %s" % str(ScenePreloader.requested_paths())
	if msg == "":
		msg = _finish()
	_clean()
	return true if msg == "" else msg


func test_a136_conserva_referencias() -> Variant:
	_clean()
	var msg := ""
	if not ScenePreloader.start([SCRIPT_A, SCRIPT_B], true):
		msg = "start no arrancó con allow_headless"
	if msg == "":
		msg = _finish()
	if msg == "":
		for path in [SCRIPT_A, SCRIPT_B]:
			var kept := ScenePreloader.resource_for(str(path))
			if kept == null or not is_instance_valid(kept):
				msg = "no conserva el recurso de %s" % path
				break
			if not ScenePreloader.loaded_paths().has(path):
				msg = "loaded_paths no tiene %s" % path
				break
	_clean()
	return true if msg == "" else msg


func test_a136_no_repite() -> Variant:
	_clean()
	var msg := ""
	if not ScenePreloader.start([SCRIPT_A], true):
		msg = "start no arrancó con allow_headless"
	if msg == "":
		msg = _finish()
	var loaded := ScenePreloader.loaded_paths().size()
	if msg == "" and ScenePreloader.start([SCRIPT_B], true):
		msg = "start repitió trabajo ya hecho"
	if msg == "" and not _paths_equal(ScenePreloader.requested_paths(), [SCRIPT_A]):
		msg = "start cambió las rutas: %s" % str(ScenePreloader.requested_paths())
	if msg == "":
		ScenePreloader.advance()
		if ScenePreloader.loaded_paths().size() != loaded:
			msg = "advance volvió a cargar tras terminar"
	_clean()
	return true if msg == "" else msg


func test_a136_fallo_no_para() -> Variant:
	_clean()
	var msg := ""
	if not ScenePreloader.start([SCRIPT_A, MISSING, SCRIPT_B], true):
		msg = "start no arrancó con allow_headless"
	if msg == "":
		msg = _finish()
	if msg == "" and not ScenePreloader.failed_paths().has(MISSING):
		msg = "no anotó la ruta que falla: %s" % str(ScenePreloader.failed_paths())
	if msg == "" and not ScenePreloader.loaded_paths().has(SCRIPT_A):
		msg = "no cargó lo anterior al fallo"
	if msg == "" and not ScenePreloader.loaded_paths().has(SCRIPT_B):
		msg = "no siguió tras el fallo"
	_clean()
	return true if msg == "" else msg


func test_a136_sigue_al_cambiar_pantalla() -> Variant:
	_clean()
	var msg := ""
	if not ScenePreloader.start([SCRIPT_A, SCRIPT_B, SCRIPT_C], true):
		msg = "start no arrancó con allow_headless"
	var i := 0
	while msg == "" and not ScenePreloader.loaded_paths().has(SCRIPT_A) and i < MAX_ADVANCES:
		ScenePreloader.advance()
		if not ScenePreloader.loaded_paths().has(SCRIPT_A):
			OS.delay_msec(1)
		i += 1
	if msg == "" and not ScenePreloader.loaded_paths().has(SCRIPT_A):
		msg = "no cargó la primera"
	# Cambiar de pantalla vuelve a llamar a start(): no reinicia ni pierde lo hecho.
	if msg == "" and ScenePreloader.start([], true):
		msg = "start de otra pantalla reinició la precarga"
	if msg == "" and not _paths_equal(ScenePreloader.requested_paths(), [SCRIPT_A, SCRIPT_B, SCRIPT_C]):
		msg = "el cambio de pantalla perdió las rutas: %s" % str(ScenePreloader.requested_paths())
	if msg == "" and not ScenePreloader.loaded_paths().has(SCRIPT_A):
		msg = "el cambio de pantalla perdió lo cargado"
	if msg == "":
		msg = _finish()
	if msg == "" and not _paths_equal(ScenePreloader.loaded_paths(), [SCRIPT_A, SCRIPT_B, SCRIPT_C]):
		msg = "no siguió el orden tras el cambio: %s" % str(ScenePreloader.loaded_paths())
	_clean()
	return true if msg == "" else msg


func test_a136_headless_no_arranca_solo() -> Variant:
	_clean()
	if DisplayServer.get_name() != "headless":
		return true
	var msg := ""
	if ScenePreloader.start():
		msg = "arrancó en headless sin pedirlo"
	if msg == "" and ScenePreloader.is_started():
		msg = "quedó marcada como arrancada en headless"
	if msg == "" and not ScenePreloader.pending_paths().is_empty():
		msg = "dejó rutas pendientes en headless"
	_clean()
	return true if msg == "" else msg
