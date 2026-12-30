extends RefCounted
## A343: el contador de FPS ignora el HUD y los controles, se mueve dentro del
## campo de su esquina, y el editor lleva botones grandes en la vista táctil.

const CONFIG := "user://test_a343.cfg"
const OPTIONS := preload("res://menus/options/options_screen.tscn")
const LEVEL := preload("res://levels/final_fall/act_1/final_fall_1.tscn")
const WIDTHS: Array[int] = [320, 426, 520]


static func _reset(touch: bool) -> UserSettings:
	TouchAvailability.reset_runtime_state()
	TouchAvailability.force_mobile = touch
	TouchAvailability.force_touchscreen = touch
	TouchAvailability.force_gamepad = false
	ScreenOccupancy.clear()
	var s := UserSettings.active()
	s.reset_to_defaults()
	s.fps_counter = true
	s.apply_all(null)
	return s


static func _restore() -> void:
	_reset(false)
	UserSettings.active().reset_to_defaults()
	UserSettings.active().apply_all(null)
	TouchAvailability.reset_runtime_state()
	DirAccess.remove_absolute(CONFIG)


static func _touch(at: Vector2, pressed := true) -> InputEventScreenTouch:
	var e := InputEventScreenTouch.new()
	e.position = at
	e.pressed = pressed
	return e


static func _drag(at: Vector2) -> InputEventScreenDrag:
	var e := InputEventScreenDrag.new()
	e.position = at
	return e


static func _overlay(view: Vector2i) -> ScreenOverlay:
	var overlay := ScreenOverlay.new()
	overlay._ready()
	overlay.fps_enabled = true
	overlay.view_size = view
	return overlay


func test_ignora_hud_y_controles() -> Variant:
	var s := _reset(true)
	var err := ""
	for width in WIDTHS:
		var view := Vector2i(width, 240)
		var sc: Node2D = LEVEL.instantiate()
		sc.setup(view, true, ReplayInput.new())
		var controls := TouchControls.new()
		controls.setup(view, s)
		if not ScreenOccupancy.rects().is_empty():
			err += "%d: el nivel aparta el contador; " % width
		var overlay := _overlay(view)
		for corner: int in OptionValues.FPS_POSITIONS:
			overlay.fps_position = corner as UserSettings.FpsPosition
			overlay._place_fps_text()
			var want := ScreenOverlay.corner_rect(
					overlay.fps_position, ScreenMode.safe_rect(view),
					ScreenOverlay.counter_size(overlay.fps_node().text))
			if overlay.fps_rect() != Rect2(want):
				err += "%d esquina %d: %s y no %s; " % [width, corner, overlay.fps_rect(), want]
		overlay.free()
		controls.free()
		sc.free()
	_restore()
	return true if err == "" else err


## Los cuatro campos cubren la zona segura sin pisarse y cada esquina recuerda lo suyo.
func test_campos_y_guardado() -> Variant:
	var s := _reset(false)
	var err := ""
	for width in WIDTHS:
		var safe := Rect2i(0, 0, width, 240)
		var fields: Array[Rect2i] = []
		for corner: int in OptionValues.FPS_POSITIONS:
			fields.append(ScreenOverlay.field_rect(corner as UserSettings.FpsPosition, safe))
		for i in fields.size():
			if not safe.encloses(fields[i]):
				err += "campo fuera %s; " % fields[i]
			for j in range(i + 1, fields.size()):
				if fields[i].intersects(fields[j]):
					err += "campos juntos %s %s; " % [fields[i], fields[j]]
			var corner := i as UserSettings.FpsPosition
			for far: Vector2i in [Vector2i(-999, -999), Vector2i(999, 999)]:
				var none: Array[Rect2] = []
				var rect := ScreenOverlay.place_fps(corner, safe, Vector2i(55, 12), none, far)
				if not Rect2(ScreenOverlay.field_rect(corner, safe)).encloses(rect):
					err += "sale de su campo: %s; " % rect
	s.set_fps_offset(UserSettings.FpsPosition.TOP_LEFT, Vector2i(30, 40))
	s.set_fps_offset(UserSettings.FpsPosition.BOTTOM_RIGHT, Vector2i(-7, -9))
	s.save_to(CONFIG)
	var loaded := UserSettings.new()
	loaded.load_from(CONFIG)
	if loaded.fps_offset(UserSettings.FpsPosition.TOP_LEFT) != Vector2i(30, 40) \
			or loaded.fps_offset(UserSettings.FpsPosition.BOTTOM_RIGHT) != Vector2i(-7, -9) \
			or loaded.fps_offset(UserSettings.FpsPosition.TOP_RIGHT) != Vector2i.ZERO:
		err += "guardado: %s; " % loaded.fps_offsets
	loaded.reset_to_defaults()
	if loaded.fps_offset(UserSettings.FpsPosition.TOP_LEFT) != Vector2i.ZERO:
		err += "RESET no lo devuelve; "
	_restore()
	return true if err == "" else err


func test_mover_desde_opciones() -> Variant:
	var err := ""
	for touch: bool in [true, false]:
		for width in WIDTHS:
			for corner: int in OptionValues.FPS_POSITIONS:
				var s := _reset(touch)
				s.fps_position = corner as UserSettings.FpsPosition
				var opt: OptionsScreen = OPTIONS.instantiate()
				opt.auto_step = false
				opt.auto_change_scene = false
				opt.preview_provider = func(_view: Vector2i) -> Node2D: return Node2D.new()
				var view := Vector2i(width, 240)
				opt.setup(view, touch, s, CONFIG)
				if touch:
					opt._touch.activate_button("move_fps")
				else:
					opt._on_classic_row_clicked(opt.visible_row_ids().find("move_fps"))
				err += _move_error(opt, view, corner)
				opt.free()
				if ScreenOverlay.edit_offset != null:
					err += "la prueba no terminó; "
				if err != "":
					_restore()
					return "táctil=%s %d esquina %d: %s" % [touch, width, corner, err]
	_restore()
	return true


## Arrastra hacia el centro desde un punto del campo, acepta y mira el contador.
static func _move_error(opt: OptionsScreen, view: Vector2i, corner: int) -> String:
	var ed := opt.layout_editor()
	if ed == null:
		return "no abre el editor; "
	var overlay := _overlay(view)
	overlay.fps_position = corner as UserSettings.FpsPosition
	var err := ""
	var field := ed.safe_area_rect()
	for id: String in LayoutEditorBar.IDS:
		var button := ed.button_hit_rect(id)
		if button.intersects(Rect2(field)) or not Rect2(Vector2.ZERO, view).encloses(button):
			err += "%s mal puesto %s; " % [id, button]
	var step := Vector2(12 if ScreenOverlay.is_left(overlay.fps_position) else -12,
			15 if ScreenOverlay.is_top(overlay.fps_position) else -15)
	overlay._place_fps_text()
	var before := overlay.fps_rect().position
	var from := Vector2(field.get_center())
	ed.handle_input(_touch(from))
	ed.handle_input(_drag(from + step))
	overlay._place_fps_text()
	if overlay.fps_rect().position != before + step:
		err += "no sigue al dedo: %s; " % overlay.fps_rect()
	ed.handle_input(_touch(from + step, false))
	ed.handle_input(_touch(ed.button_hit_rect("done").get_center()))
	if ed.bar() is LayoutEditorTouchBar:
		if not opt.in_layout_editor():
			err += "DONE no parpadea; "
		(ed.bar() as LayoutEditorTouchBar).advance(1.0)
	if opt.in_layout_editor() \
			or opt.settings().fps_offset(overlay.fps_position) != Vector2i(step):
		err += "no guarda; "
	overlay.free()
	return err


## Botones grandes en la táctil; lo que se suelta donde estaban se queda (A559).
func test_botones_tactiles() -> Variant:
	var err := ""
	for width in WIDTHS:
		for mode: LayoutEditor.Mode in [LayoutEditor.Mode.CONTROLS, LayoutEditor.Mode.HUD]:
			var s := _reset(true)
			var ed := LayoutEditor.new()
			ed.setup(mode, Vector2i(width, 240), s, HudLayout.MOBILE)
			var rects: Array[Rect2] = []
			for id: String in LayoutEditorBar.IDS:
				rects.append(ed.button_hit_rect(id))
			for i in rects.size():
				if rects[i].size.x < 72 or rects[i].size.y < 30 \
						or not Rect2(0, 0, width, 240).encloses(rects[i]):
					err += "%d botón %s; " % [width, rects[i]]
				for j in range(i + 1, rects.size()):
					if rects[i].intersects(rects[j]):
						err += "botones juntos; "
				for id in ed.piece_ids():
					if rects[i].intersects(Rect2(ed.piece_rect(id))):
						err += "%d modo %d: %s %s de fábrica bajo un botón %s; " % [width, mode, id, ed.piece_rect(id), rects[i]]
			var piece := ed.piece_ids()[0]
			var from := Vector2(ed.piece_rect(piece).get_center())
			ed.handle_input(_touch(from))
			ed.handle_input(_drag(rects[1].get_center()))
			ed.handle_input(_touch(rects[1].get_center(), false))
			if ed.working_offset(piece) == Vector2i.ZERO:
				err += "%d modo %d: la pieza volvió al soltarla sobre los botones; " % [width, mode]
			ed.free()
	_restore()
	return true if err == "" else err
