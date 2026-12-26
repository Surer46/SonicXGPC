extends RefCounted
## A351: los controles táctiles del nivel y los de los menús comparten ajustes y
## suelta de botones (TouchRig).

const VIEW := UiStyle.MENU_VIEW_WIDE
const SIZE_PERCENT := 150
const OPACITY := 40
const OFFSET := Vector2i(12, -9)


static func _settings() -> UserSettings:
	var s := UserSettings.new()
	s.touch_opacity = OPACITY
	var aspect := ScreenMode.aspect_for_width(VIEW.x)
	s.set_touch_piece_size(aspect, TouchLayout.STICK_ID, SIZE_PERCENT)
	s.set_touch_offset(aspect, TouchLayout.STICK_ID, OFFSET)
	return s


static func _stick_of(controls: Node, root_name: String) -> Node2D:
	return controls.get_node("%s/Stick" % root_name)


func test_a351_nivel_y_menu_aplican_los_mismos_ajustes() -> Variant:
	var s := _settings()
	var level := TouchControls.new()
	level.setup(VIEW, s)
	var menu := MenuTouchControls.new()
	menu.setup(VIEW, s)
	var plain := MenuTouchControls.new()
	plain.setup(VIEW, UserSettings.new())

	var err := ""
	var a := level.piece_rect(TouchLayout.STICK_ID)
	var b := menu.piece_rect(TouchLayout.STICK_ID)
	var base := plain.piece_rect(TouchLayout.STICK_ID)
	if a != b:
		err += "palanca: nivel %s, menú %s. " % [a, b]
	if a.size == base.size or a.position == base.position:
		err += "no se aplicó el tamaño o la posición guardados (%s, de fábrica %s). " % [a, base]
	for pair: Array in [[level, "TouchRoot"], [menu, "MenuTouchRoot"]]:
		var root: Node2D = (pair[0] as Node).get_node(str(pair[1]))
		var stick := _stick_of(pair[0], str(pair[1]))
		if not is_equal_approx(root.modulate.a, OPACITY / 100.0):
			err += "%s: opacidad %s. " % [pair[1], root.modulate.a]
		var expected: Rect2i = (pair[0] as Object).call("piece_rect", TouchLayout.STICK_ID)
		if stick.position != Vector2(expected.position) or stick.scale.x <= 1.0:
			err += "%s: palanca dibujada en %s x%s. " % [pair[1], stick.position, stick.scale.x]

	level.free()
	menu.free()
	plain.free()
	return true if err == "" else err


func test_a351_perder_el_foco_suelta_los_botones_en_los_dos() -> Variant:
	TouchAvailability.reset_runtime_state()
	TouchAvailability.force_touchscreen = true
	var s := UserSettings.new()
	var level := TouchControls.new()
	level.setup(VIEW, s)
	var menu := MenuTouchControls.new()
	menu.setup(VIEW, s)

	var err := ""
	for controls: Object in [level, menu]:
		var id := str(TouchLayout.all_button_defs()[0]["id"]) if controls == level \
				else str(TouchLayout.MENU_BUTTON_DEFS[0]["id"])
		var rect: Rect2i = controls.call("piece_rect", id)
		var touch := InputEventScreenTouch.new()
		touch.index = 0
		touch.pressed = true
		touch.position = Vector2(rect.get_center())
		controls.call("handle_input", touch)
		var sprite: Sprite2D = (controls as Node).find_child("Button_%s" % id, true, false)
		var held := sprite.texture
		(controls as Node).notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
		if sprite.texture == held:
			err += "%s: el botón %s sigue pulsado al perder el foco. " % [(controls as Node).get_class(), id]

	level.free()
	menu.free()
	TouchAvailability.reset_runtime_state()
	return true if err == "" else err
