extends RefCounted
## A59: el fin de acto y la simulación consultan PixelCamera.is_wide_view() sin
## conocer ScreenMode (capa de presentación); ambos comparten VIEW_4_3_MAX_WIDTH.

const C = preload("res://engine/physics_constants.gd")


func _collect_gd(dir_path: String, out: Array[String]) -> void:
	var dir := DirAccess.open(dir_path)
	if dir == null:
		return
	dir.include_hidden = false
	for sub in dir.get_directories():
		if sub.begins_with("."):
			continue
		_collect_gd(dir_path.path_join(sub), out)
	for f in dir.get_files():
		if f.ends_with(".gd"):
			out.append(dir_path.path_join(f))


# 1. is_wide_view() es false con 320 y con un ancho menor, true con 321 y 427,
# y coincide con ScreenMode.aspect_for_width() en esos anchos.
func test_is_wide_view_y_coincidencia_con_screen_mode() -> Variant:
	var cam := PixelCamera.new()
	var cases := [
		[256, false],
		[320, false],
		[321, true],
		[384, true],
		[427, true],
	]
	var err := ""
	for c: Array in cases:
		var w: int = c[0]
		var want: bool = c[1]
		cam.screen_size_override = Vector2i(w, 224)
		var got := cam.is_wide_view()
		var from_mode := ScreenMode.aspect_for_width(w) != ScreenMode.Aspect.ASPECT_4_3
		if got != want:
			err = "ancho %d: is_wide_view() = %s, esperado %s" % [w, str(got), str(want)]
			break
		if got != from_mode:
			err = "ancho %d: is_wide_view() (%s) != ScreenMode (%s)" % [w, str(got), str(from_mode)]
			break
	cam.free()
	if err != "":
		return err
	if ScreenMode.SIZES[ScreenMode.Aspect.ASPECT_4_3].x != C.VIEW_4_3_MAX_WIDTH:
		return "SIZES 4:3 (%d) != VIEW_4_3_MAX_WIDTH (%d)" % [ScreenMode.SIZES[ScreenMode.Aspect.ASPECT_4_3].x, C.VIEW_4_3_MAX_WIDTH]
	return true


# 2. Ningún .gd de port/engine/simulation contiene "ScreenMode".
func test_simulacion_no_nombra_screen_mode() -> Variant:
	var files: Array[String] = []
	_collect_gd("res://engine/simulation", files)
	if files.is_empty():
		return "no se encontraron scripts en res://engine/simulation"
	var offenders: Array[String] = []
	for path in files:
		var text := FileAccess.get_file_as_string(path)
		if text.contains("ScreenMode"):
			offenders.append(path)
	if not offenders.is_empty():
		return "archivos de simulación que nombran ScreenMode: %s" % str(offenders)
	return true
