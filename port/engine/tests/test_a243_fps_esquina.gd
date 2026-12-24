extends RefCounted
## A243: subopción POSITION bajo FPS COUNTER y contador en la esquina elegida sin
## pisar el HUD, los controles táctiles ni las opciones.

const CONFIG := "user://test_a243_settings.cfg"
const OPTIONS_SCENE := preload("res://menus/options/options_screen.tscn")
const LEVEL_SCENE := preload("res://levels/final_fall/act_1/final_fall_1.tscn")
const WIDTHS: Array[int] = [320, 426, 520]
const TEXTS: Array[String] = ["60 FPS", "120 FPS"]
const WIDE := Vector2i(426, 240)


static func _isolate() -> Dictionary:
	var state := {
		"config_path": ScreenMode.config_path, "chars": UserSettings.playable_character_count,
	}
	ScreenMode.config_path = CONFIG
	DirAccess.remove_absolute(CONFIG)
	_devices(false, false, false)
	UiInputHints.reset_runtime_state()
	var s := UserSettings.active()
	s.reset_to_defaults()
	s.apply_all(null)
	ScreenOccupancy.clear()
	return state


static func _devices(mobile: bool, touch: bool, pad: bool) -> void:
	TouchAvailability.reset_runtime_state()
	TouchAvailability.force_mobile = mobile
	TouchAvailability.force_touchscreen = touch
	TouchAvailability.force_gamepad = pad


static func _restore(state: Dictionary) -> void:
	DirAccess.remove_absolute(CONFIG)
	ScreenMode.config_path = str(state["config_path"])
	UserSettings.playable_character_count = int(state["chars"])
	TouchAvailability.reset_runtime_state()
	UiInputHints.reset_runtime_state()
	UserSettings.active().reset_to_defaults()
	UserSettings.active().apply_all(null)
	ScreenOccupancy.clear()


static func _key(code: Key) -> InputEventKey:
	var ev := InputEventKey.new()
	ev.keycode = code
	ev.physical_keycode = code
	ev.pressed = true
	return ev


static func _overlay() -> ScreenOverlay:
	var overlay := ScreenOverlay.new()
	overlay._ready()
	overlay.fps_enabled = true
	return overlay


## Contador en `corner` con `text`; "" si está dentro de la vista y no pisa nada.
static func _check(overlay: ScreenOverlay, view: Vector2i, corner: int, text: String) -> String:
	overlay.view_size = view
	overlay.fps_position = corner as UserSettings.FpsPosition
	overlay.fps_node().text = text
	overlay._update_layout()
	var rect := overlay.fps_rect()
	if not Rect2(ScreenMode.safe_rect(view)).encloses(rect):
		return "fuera de la zona segura %s en %s" % [str(rect), str(view)]
	for other in ScreenOccupancy.rects():
		if rect.intersects(other):
			return "esquina %d %s: %s pisa %s en %s" % [corner, text, str(rect), str(other), str(view)]
	return ""


func test_guardar_cargar_y_valores_invalidos() -> Variant:
	var st := _isolate()
	var s := UserSettings.new()
	var result: Variant = true
	if s.fps_position != UserSettings.FpsPosition.BOTTOM_RIGHT:
		result = "por defecto no es BOTTOM RIGHT"
	for corner: int in OptionValues.FPS_POSITIONS:
		s.fps_position = corner as UserSettings.FpsPosition
		s.save_to(CONFIG)
		var loaded := UserSettings.new()
		loaded.load_from(CONFIG)
		if loaded.fps_position != corner:
			result = "esquina %d cargó %d" % [corner, loaded.fps_position]
	var cfg := ConfigFile.new()
	cfg.set_value("video", "fps_position", "centro")
	cfg.save(CONFIG)
	s.load_from(CONFIG)
	if s.fps_position != UserSettings.FpsPosition.BOTTOM_RIGHT:
		result = "un valor inválido no queda en BOTTOM RIGHT"
	var labels: Array = OptionValues.FPS_POSITIONS.values()
	if labels != ["TOP LEFT", "TOP RIGHT", "BOTTOM LEFT", "BOTTOM RIGHT"]:
		result = "orden de valores: %s" % str(labels)
	s.fps_position = UserSettings.FpsPosition.BOTTOM_RIGHT
	OptionValues.change(s, "fps_position", 1, true)
	if s.fps_position != UserSettings.FpsPosition.TOP_LEFT:
		result = "aceptar no da la vuelta a TOP LEFT"
	s.reset_to_defaults()
	if s.fps_position != UserSettings.FpsPosition.BOTTOM_RIGHT:
		result = "RESET no restaura la esquina"
	_restore(st)
	return result


func test_fila_aparece_y_desaparece_en_opciones() -> Variant:
	var st := _isolate()
	var result: Variant = true
	for touch: bool in [false, true]:
		_devices(touch, touch, false)
		var s := UserSettings.active()
		s.reset_to_defaults()
		var opt := OPTIONS_SCENE.instantiate() as OptionsScreen
		opt.auto_step = false
		opt.auto_change_scene = false
		opt.setup(WIDE, touch, s, CONFIG)
		var before := opt.visible_row_ids()
		var at := before.find("fps_counter")
		if touch:
			opt._on_touch_tab(0)
			opt._touch._on_toggled("fps_counter")
		else:
			opt._on_classic_row_clicked(at)
		var on := opt.visible_row_ids()
		if before.has("fps_position") or on.find("fps_position") != at + 1 or opt.selected_row != (0 if touch else at):
			result = "touch=%s ON: %s fila %d" % [str(touch), str(on), opt.selected_row]
		elif touch:
			var view := opt.touch_view()
			if view.row_plate("fps_position").position.x <= view.row_plate("fps_counter").position.x:
				result = "POSITION no va sangrada en la táctil"
			opt._touch._on_toggled("fps_counter")
		else:
			if opt.option_row("fps_position").text_rects()[0].position.x \
					<= opt.option_row("fps_counter").text_rects()[0].position.x:
				result = "POSITION no va sangrada en la clásica"
			opt.handle_input(_key(KEY_RIGHT))
		if opt.visible_row_ids() != before:
			result = "touch=%s OFF: %s" % [str(touch), str(opt.visible_row_ids())]
		opt.free()
	_restore(st)
	return result


func test_fila_aparece_y_desaparece_en_la_pausa() -> Variant:
	var st := _isolate()
	var result: Variant = true
	for touch: bool in [false, true]:
		_devices(touch, touch, false)
		var s := UserSettings.active()
		s.reset_to_defaults()
		var panel := PauseOptionsPanel.new()
		panel.config_path = CONFIG
		panel.open(WIDE, s, touch)
		var before := panel.row_ids()
		var at := before.find("fps_counter")
		if touch:
			panel._on_touch_toggled("fps_counter")
		else:
			panel._on_classic_row_clicked(at)
		var on := panel.row_ids()
		if on.find("fps_position") != at + 1 or (not touch and panel.selected_row != at):
			result = "touch=%s ON: %s" % [str(touch), str(on)]
		if not touch and result is bool:
			panel.set_box(Rect2i(Vector2i(105, 10), panel.box_size()))
			if panel.option_row("fps_position").text_rects()[0].position.x \
					<= panel.option_row("fps_counter").text_rects()[0].position.x:
				result = "POSITION no va sangrada en la pausa"
		if touch:
			panel._on_touch_toggled("fps_counter")
		else:
			panel._on_classic_row_clicked(at)
		if panel.row_ids() != before:
			result = "touch=%s OFF: %s" % [str(touch), str(panel.row_ids())]
		panel.free()
	_restore(st)
	return result


func test_esquinas_en_nivel_con_controles_y_piezas_movidas() -> Variant:
	var st := _isolate()
	_devices(true, true, false)
	var s := UserSettings.active()
	var result: Variant = true
	for width in WIDTHS:
		var view := Vector2i(width, 240)
		ScreenOccupancy.clear()
		var sc: Node2D = LEVEL_SCENE.instantiate()
		sc.setup(view, true, ReplayInput.new())
		var hud: LevelHud = sc.hud
		var controls := TouchControls.new()
		controls.setup(view, s)
		var overlay := _overlay()
		for layout_name: String in HudLayout.NAMES:
			hud.set_layout(layout_name)
			# De fábrica y con el marcador, las vidas y el salto en otras esquinas.
			for moved: bool in [false, true]:
				hud.set_override_offsets({
					"stats": Vector2i(width - 130, 170), "lives": Vector2i(0, -150),
				} if moved else {})
				controls.set_override_offsets({"jump": Vector2i(-90, -170)} if moved else {})
				for corner: int in OptionValues.FPS_POSITIONS:
					for text in TEXTS:
						var err := _check(overlay, view, corner, text)
						if err != "":
							result = "%s movido=%s: %s" % [layout_name, str(moved), err]
		if ScreenOccupancy.rects().size() < 6:
			result = "HUD o controles sin registrar: %s" % str(ScreenOccupancy.rects())
		overlay.free()
		controls.free()
		sc.free()
	_restore(st)
	return result


func test_esquinas_en_opciones() -> Variant:
	var st := _isolate()
	var result: Variant = true
	for touch: bool in [false, true]:
		for width in WIDTHS:
			var view := Vector2i(width, 240)
			_devices(touch, touch, false)
			ScreenOccupancy.clear()
			var s := UserSettings.active()
			var opt := OPTIONS_SCENE.instantiate() as OptionsScreen
			opt.auto_step = false
			opt.auto_change_scene = false
			opt.setup(view, touch, s, CONFIG)
			var overlay := _overlay()
			for corner: int in OptionValues.FPS_POSITIONS:
				for text in TEXTS:
					var err := _check(overlay, view, corner, text)
					if err != "":
						result = "táctil=%s: %s" % [str(touch), err]
			overlay.free()
			opt.free()
	_restore(st)
	return result


func test_sin_tocar_el_ajuste_mismo_sitio_en_pc() -> Variant:
	var st := _isolate()
	var result: Variant = true
	var h := UiStyle.glyph_height() + 2 * UiStyle.TEXT_BOX_PAD
	for width in WIDTHS:
		var view := Vector2i(width, 240)
		ScreenOccupancy.clear()
		var sc: Node2D = LEVEL_SCENE.instantiate()
		sc.setup(view, true, ReplayInput.new())
		var overlay := _overlay()
		for text in TEXTS:
			_check(overlay, view, UserSettings.FpsPosition.BOTTOM_RIGHT, text)
			var at := overlay.fps_node().position
			if at != Vector2(view.x - 4, view.y - h - 4):
				result = "en %s quedó en %s: %s" % [str(view), str(at), str(ScreenOccupancy.rects())]
		overlay.free()
		sc.free()
	_restore(st)
	return result


func test_video_con_todas_las_filas_no_se_corta() -> Variant:
	var st := _isolate()
	UserSettings.playable_character_count = 2
	var result: Variant = true
	for width in WIDTHS:
		var view := Vector2i(width, 240)
		_devices(true, true, true)
		var s := UserSettings.active()
		s.fps_counter = true
		s.interface_mode = UserSettings.InterfaceMode.CLASSIC
		var opt := OPTIONS_SCENE.instantiate() as OptionsScreen
		opt.auto_step = false
		opt.auto_change_scene = false
		opt.setup(view, true, s, CONFIG)
		var panel := PauseOptionsPanel.new()
		panel.config_path = CONFIG
		panel.open(view, s, true)
		var box := panel.box_size()
		panel.set_box(Rect2i(Vector2i((width - box.x) / 2, 8), box))
		var ids := opt.visible_row_ids()
		if not ids.has("fps_position") or not ids.has("interface") or not ids.has("hud_style"):
			result = "faltan filas: %s" % str(ids)
		for id: String in ids:
			var row := opt.option_row(id)
			if row != null and row.visible:
				var err := _row_fits(row, view)
				if err != "":
					result = "opciones %d %s: %s" % [width, id, err]
		for id: String in panel.row_ids():
			var row := panel.option_row(id)
			if row != null and row.visible:
				var err := _row_fits(row, view)
				if err != "":
					result = "pausa %d %s: %s" % [width, id, err]
		panel.free()
		opt.free()
	_restore(st)
	return result


## Con la fila elegida (flechas visibles): etiqueta y valor dentro y sin pisarse.
static func _row_fits(row: UiOptionRow, view: Vector2i) -> String:
	row.selected = true
	var rects := row.text_rects()
	for i in rects.size():
		if not Rect2(Vector2.ZERO, view).encloses(rects[i]):
			return "texto fuera %s" % str(rects[i])
		for j in range(i + 1, rects.size()):
			if rects[i].intersects(rects[j]):
				return "textos solapados %s %s" % [str(rects[i]), str(rects[j])]
	return ""
