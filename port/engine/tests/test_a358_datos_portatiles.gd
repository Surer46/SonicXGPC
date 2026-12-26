extends RefCounted
## A358: la versión de Windows guarda junto al ejecutable; las demás, en user://.

const DIR := "user://test_a358"


static func _clean() -> void:
	for file in ["data/saves.json", "data/settings.cfg", "data", "bloqueado/data", "bloqueado"]:
		DirAccess.remove_absolute(DIR.path_join(file))
	DirAccess.remove_absolute(DIR)


func test_fuera_de_la_version_exportada_usa_la_carpeta_de_usuario() -> Variant:
	if UserFiles.path("saves.json") != "user://saves.json":
		return "en pruebas la ruta es %s" % UserFiles.path("saves.json")
	if UserFiles.resolve_root(false, "C:/juego") != "user://":
		return "sin modo portátil no debe usar la carpeta del ejecutable"
	return true


func test_portatil_guarda_y_lee_partidas_y_opciones_en_data() -> Variant:
	_clean()
	var exe_dir := ProjectSettings.globalize_path(DIR)
	var root := UserFiles.resolve_root(true, exe_dir)
	var error := ""
	if root != exe_dir.path_join("data"):
		error = "carpeta inesperada: %s" % root
	elif DirAccess.get_files_at(root).size() != 0:
		error = "la comprobación de escritura dejó archivos"
	var settings := ConfigFile.new()
	settings.set_value("video", "aspect", 1)
	if error == "" and settings.save(root.path_join("settings.cfg")) != OK:
		error = "no se pudieron guardar las opciones"
	var previous := SaveStore.save_path
	SaveStore.save_path = root.path_join("saves.json")
	SaveStore.load_saves()
	if error == "" and not SaveStore.save():
		error = "no se pudieron guardar las partidas"
	if error == "" and not FileAccess.file_exists(DIR + "/data/saves.json"):
		error = "saves.json no quedó en data"
	SaveStore.save_path = previous
	SaveStore.load_saves()
	_clean()
	return true if error == "" else error


func test_si_no_se_puede_escribir_usa_la_carpeta_de_usuario() -> Variant:
	_clean()
	DirAccess.make_dir_recursive_absolute(DIR + "/bloqueado")
	# Un archivo llamado data impide crear la carpeta.
	FileAccess.open(DIR + "/bloqueado/data", FileAccess.WRITE).close()
	var root := UserFiles.resolve_root(true, ProjectSettings.globalize_path(DIR + "/bloqueado"))
	_clean()
	return true if root == "user://" else "carpeta inesperada: %s" % root
