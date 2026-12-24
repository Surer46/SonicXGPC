extends RefCounted
## A295: ningún archivo de engine/simulation/flight ni engine/presentation/flight
## nombra una clase definida en port/levels. Además level_audio.gd no nombra a
## FlightBoss ni FlightHazards.

const FLIGHT_DIRS := [
	"res://engine/simulation/flight",
	"res://engine/presentation/flight",
]
const LEVELS_ROOT := "res://levels"
const LEVEL_AUDIO_PATH := "res://engine/presentation/level/level_audio.gd"


static func _collect_gd_files(dir_path: String, out: Array[String]) -> void:
	var dir := DirAccess.open(dir_path)
	if dir == null:
		return
	dir.list_dir_begin()
	var entry := dir.get_next()
	while entry != "":
		if not entry.begins_with("."):
			var full := dir_path.path_join(entry)
			if dir.current_is_dir():
				_collect_gd_files(full, out)
			elif entry.ends_with(".gd"):
				out.append(full)
		entry = dir.get_next()
	dir.list_dir_end()


static func _collect_level_classes() -> Array[String]:
	var files: Array[String] = []
	_collect_gd_files(LEVELS_ROOT, files)
	var re := RegEx.new()
	re.compile("(?m)^\\s*class_name\\s+([A-Za-z_][A-Za-z0-9_]*)")
	var classes: Array[String] = []
	for path in files:
		var text := FileAccess.get_file_as_string(path)
		var m := re.search(text)
		if m != null:
			var cname := m.get_string(1)
			if not classes.has(cname):
				classes.append(cname)
	return classes


static func _find_class_hit(text: String, classes: Array[String]) -> String:
	var re := RegEx.new()
	for cname in classes:
		re.compile("\\b" + cname + "\\b")
		if re.search(text) != null:
			return cname
	return ""


func test_flight_no_nombra_clases_de_levels() -> Variant:
	var classes := _collect_level_classes()
	if classes.is_empty():
		return "no se encontró ninguna clase en %s" % LEVELS_ROOT
	for required in ["FlightBoss", "FlightBossView", "FlightHazards", "FlightHazardsView", "FlightBackdrop"]:
		if not classes.has(required):
			return "falta %s en las clases descubiertas de %s" % [required, LEVELS_ROOT]

	var checked := 0
	for dir_path in FLIGHT_DIRS:
		var files: Array[String] = []
		_collect_gd_files(dir_path, files)
		if files.is_empty():
			return "sin archivos .gd en %s" % dir_path
		for path in files:
			checked += 1
			var text := FileAccess.get_file_as_string(path)
			var hit := _find_class_hit(text, classes)
			if hit != "":
				return "%s nombra la clase %s definida en %s" % [path, hit, LEVELS_ROOT]

	if checked == 0:
		return "no se revisó ningún archivo en las carpetas de flight"

	var audio_text := FileAccess.get_file_as_string(LEVEL_AUDIO_PATH)
	var audio_hit := _find_class_hit(audio_text, ["FlightBoss", "FlightHazards"])
	if audio_hit != "":
		return "%s nombra la clase %s" % [LEVEL_AUDIO_PATH, audio_hit]

	return true
