extends RefCounted
## A246: el dibujo se limita a 60 y lo quieto no se vuelve a enviar.

const TEST_CONFIG := "user://test_a246_settings.cfg"
const VIEW := Vector2i(427, 240)
## Subproceso del menú: tick en que se empieza a contar y en el que se termina.
const COUNT_FROM := 30
const COUNT_TO := 90


func test_dibujo_limitado_a_60() -> Variant:
	var fps := int(ProjectSettings.get_setting("application/run/max_fps"))
	var ticks := int(ProjectSettings.get_setting("physics/common/physics_ticks_per_second"))
	if fps != 60 or fps != ticks:
		return "max_fps=%d, ticks=%d: se esperaban 60 y 60" % [fps, ticks]
	return true


func test_franjas_cubren_solo_el_margen() -> Variant:
	for case: Array in [
		[Vector2i(1920, 1080), Rect2(106, 60, 1708, 960), 4],
		[Vector2i(1920, 1080), Rect2(0, 1, 1920, 1079), 1],
		[Vector2i(1920, 1200), Rect2(0, 0, 1920, 1200), 0],
	]:
		var window: Vector2i = case[0]
		var rect: Rect2 = case[1]
		var strips := HdLayer.margin_rects(window, rect)
		var area := rect.get_area()
		for i in strips.size():
			area += strips[i].get_area()
			if strips[i].intersects(rect):
				return "%s en %s: la franja %s pisa la imagen" % [rect, window, strips[i]]
			for j in range(i + 1, strips.size()):
				if strips[i].intersects(strips[j]):
					return "franjas solapadas: %s y %s" % [strips[i], strips[j]]
		if strips.size() != int(case[2]) or area != float(window.x * window.y):
			return "%s en %s: franjas %s" % [rect, window, strips]
	return true


func test_capa_hd_quieta_no_reenvia() -> Variant:
	var root := (Engine.get_main_loop() as SceneTree).root
	var config := ScreenMode.config_path
	var screen := ScreenMode.screen_size_override
	var view := root.content_scale_size
	ScreenMode.config_path = TEST_CONFIG
	DirAccess.remove_absolute(TEST_CONFIG)
	TouchAvailability.reset_runtime_state()
	TouchAvailability.force_mobile = true
	UserSettings.active().reset_to_defaults()
	ScreenMode.screen_size_override = Vector2i(1920, 1080)
	root.content_scale_size = VIEW
	HdLayer.force_enabled = true

	var controls := TouchControls.new()
	controls.setup(VIEW, UserSettings.active(), false)
	var mirror := controls.hd_mirror()
	mirror.sync()
	var err := ""
	var sent := mirror.emissions
	for i in 5:
		mirror.sync()
	if sent != 1 or mirror.emissions != sent:
		err = "quietos: %d envíos al montar, %d tras 5 cuadros más" % [sent, mirror.emissions]
	# Cada cambio visible vuelve a enviar, una sola vez.
	var changes := {
		"textura pulsada": func() -> void:
			var touch := InputEventScreenTouch.new()
			touch.position = Vector2(controls.piece_rect("jump").get_center())
			touch.pressed = true
			controls.handle_input(touch),
		"posición": func() -> void: controls.button_sprite("jump").position.x -= 1.0,
		"opacidad": func() -> void: controls.button_sprite("jump").modulate.a = 0.5,
		"oculto": func() -> void: controls.button_sprite("jump").visible = false,
		"tapado": func() -> void: controls.cover_rects.append(Rect2(0, 0, 10, 10)),
	}
	for label: String in changes:
		if err != "":
			break
		sent = mirror.emissions
		(changes[label] as Callable).call()
		mirror.sync()
		mirror.sync()
		if mirror.emissions != sent + 1:
			err = "%s: %d envíos, se esperaba 1" % [label, mirror.emissions - sent]
	if err == "":
		# Al soltar la capa y volver, se envía de nuevo.
		sent = mirror.emissions
		mirror.release()
		mirror.sync()
		if mirror.emissions != sent + 1:
			err = "tras soltar la capa no se volvió a enviar"

	controls.free()
	HdLayer.force_enabled = false
	ScreenMode.config_path = config
	ScreenMode.screen_size_override = screen
	root.content_scale_size = view
	DirAccess.remove_absolute(TEST_CONFIG)
	TouchAvailability.reset_runtime_state()
	Input.action_release(&"jump")
	UserSettings.active().reset_to_defaults()
	UserSettings.active().apply_all(null)
	return true if err == "" else err


## Las señales draw solo salen con el árbol en marcha: va en un subproceso.
func test_menu_quieto_no_redibuja() -> Variant:
	var probe_path := "user://test_a246_probe.gd"
	var code := """extends SceneTree
var _n := 0
var _menu: PauseMenu = null
var _draws := 0


func _hook(node: Node) -> void:
	if node is CanvasItem:
		(node as CanvasItem).draw.connect(func() -> void:
			if _n > %d:
				_draws += 1)
	for child in node.get_children():
		_hook(child)


func _process(_delta: float) -> bool:
	_n += 1
	if _n == 1:
		TouchAvailability.force_mobile = false
		TouchAvailability.force_touchscreen = false
		_menu = PauseMenu.new()
		_menu.setup(Vector2i(427, 240), UserSettings.active(), false)
		root.add_child(_menu)
		_menu.open()
		_hook(_menu)
	if _n < %d:
		return false
	print("A246_DRAWS=%%d OPEN=%%s" %% [_draws, str(_menu.is_open())])
	paused = false
	_menu.free()
	quit(0)
	return true
""" % [COUNT_FROM, COUNT_TO]
	var file := FileAccess.open(probe_path, FileAccess.WRITE)
	if file == null:
		return "no se pudo escribir %s" % probe_path
	file.store_string(code)
	file.close()
	var out: Array = []
	var rc := OS.execute(OS.get_executable_path(), [
		"--headless", "--path", ProjectSettings.globalize_path("res://"),
		"--script", ProjectSettings.globalize_path(probe_path),
	], out, true)
	DirAccess.remove_absolute(probe_path)
	var text := "\n".join(out)
	if rc != 0 or not text.contains("A246_DRAWS=0 OPEN=true"):
		return "menú de pausa quieto (rc=%d): %s" % [rc, text.strip_edges()]
	return true
