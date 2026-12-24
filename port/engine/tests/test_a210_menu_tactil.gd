extends RefCounted
## Pruebas de A210: menú principal táctil (carrusel de medallones).

const SAVE_PATH := "user://test_a210_saves.json"
const CONFIG_PATH := "user://test_a210_settings.cfg"
const VIEW := Vector2i(520, 240)
const VIEWS := [
	Vector2i(320, 224), Vector2i(320, 240), Vector2i(384, 240),
	Vector2i(426, 240), Vector2i(520, 240),
]


static func _isolate(mobile := true) -> Dictionary:
	var state := {"save": SaveStore.save_path, "config": ScreenMode.config_path}
	SaveStore.save_path = SAVE_PATH
	ScreenMode.config_path = CONFIG_PATH
	DirAccess.remove_absolute(SAVE_PATH)
	DirAccess.remove_absolute(CONFIG_PATH)
	SaveStore.load_saves()
	_reset_runtime()
	TouchAvailability.force_mobile = mobile
	TouchAvailability.force_touchscreen = mobile
	GameProgress.force_has_save = false
	GameProgress.force_completed_acts = 0
	GameProgress.force_debug_build = false
	return state


static func _restore(state: Dictionary) -> void:
	DirAccess.remove_absolute(SAVE_PATH)
	DirAccess.remove_absolute(CONFIG_PATH)
	SaveStore.save_path = str(state["save"])
	SaveStore.load_saves()
	ScreenMode.config_path = str(state["config"])
	_reset_runtime()


static func _reset_runtime() -> void:
	TouchAvailability.reset_runtime_state()
	UiInputHints.reset_runtime_state()
	GameProgress.reset_overrides()
	MenuRoutes.consume_main_menu_row()


static func _menu(size: Vector2i = VIEW, mobile := true) -> MainMenuScreen:
	var menu := MainMenuScreen.new()
	menu.auto_step = false
	menu.auto_change_scene = false
	menu.auto_quit = false
	menu.setup(size, mobile, UserSettings.active())
	return menu


## [escenas pedidas, veces que se pidió salir].
static func _listen(menu: MainMenuScreen) -> Array:
	var scenes: Array = []
	var quits: Array = []
	menu.scene_requested.connect(func(path: String) -> void: scenes.append(path))
	menu.quit_requested.connect(func() -> void: quits.append(1))
	return [scenes, quits]


static func _touch(pos: Vector2, pressed: bool) -> InputEventScreenTouch:
	var ev := InputEventScreenTouch.new()
	ev.position = pos
	ev.pressed = pressed
	return ev


static func _drag(menu: MainMenuScreen, from: Vector2, to: Vector2) -> void:
	menu.handle_input(_touch(from, true))
	var ev := InputEventScreenDrag.new()
	ev.position = to
	menu.handle_input(ev)


static func _tap(menu: MainMenuScreen, pos: Vector2) -> void:
	menu.handle_input(_touch(pos, true))
	menu.handle_input(_touch(pos, false))
	menu.touch_view().advance(1.0)


static func _key(keycode: Key) -> InputEventKey:
	var ev := InputEventKey.new()
	ev.physical_keycode = keycode
	ev.keycode = keycode
	ev.pressed = true
	return ev


static func _pad(button: JoyButton) -> InputEventJoypadButton:
	var ev := InputEventJoypadButton.new()
	ev.button_index = button
	ev.pressed = true
	return ev


static func _placed(piece: TouchPiece) -> Rect2:
	var rect := piece.logical_rect()
	rect.position += piece.position
	return rect


static func _text_rect(node: UiText) -> Rect2:
	return Rect2(
		node.position + Vector2(node.align_offset_x(), 0),
		Vector2(UiText.text_width(node.text), UiStyle.glyph_height() + 2 * UiStyle.TEXT_BOX_PAD)
	)


func test_a_aparece_solo_con_la_pantalla_tactil() -> Variant:
	var state := _isolate(false)
	var pc := _menu(VIEW, false)
	var pc_ok: bool = not pc.touch_view().visible and pc.classic_view().input_hints().visible \
		and (pc.classic_view().row_text_node("options").get_parent() as Node2D).visible
	pc.free()
	_restore(state)
	state = _isolate(true)
	var menu := _menu()
	var rows := menu.classic_view().row_text_node("options").get_parent() as Node2D
	var mobile_ok: bool = menu.touch_view().visible and not rows.visible \
		and not menu.classic_view().input_hints().visible and menu.missing_assets.is_empty() \
		and menu.find_children("*", "MenuTouchControls", true, false).is_empty()
	menu.free()
	_restore(state)
	if not pc_ok:
		return "en PC debe verse el menú de filas"
	return true if mobile_ok else "en móvil debe verse solo el carrusel"


func test_b_carrusel_dibujado() -> Variant:
	var state := _isolate()
	var menu := _menu()
	var view := menu.touch_view()
	var start := view.medal(0)
	var side := view.medal(1)
	var error := ""
	if view.title_node().position.y <= start.position.y or start.position.x != VIEW.x / 2:
		error += "el elegido no está centrado sobre su título. "
	if start.radius() <= side.radius():
		error += "radios centro %d y vecino %d. " % [start.radius(), side.radius()]
	if view.label_node(0).visible or not view.label_node(1).visible:
		error += "el central lleva título y el vecino rótulo. "
	if view.back_button().position.x < VIEW.x - 40 or view.back_button().position.y < VIEW.y - 40:
		error += "volver fuera de la esquina: %s. " % str(view.back_button().position)
	var start_medal := view.medal(0)
	if start_medal._figure == null or view.medal(1)._figure != null:
		error += "Sonic solo en START GAME. "
	if start_medal.radius() != 64 or start_medal._figure_pos != Vector2(-23, -15) \
			or not is_equal_approx(start_medal._figure_scale, 2.0):
		error += "Sonic fuera de sitio: radio %d pos %s escala %.1f. " % [
			start_medal.radius(), str(start_medal._figure_pos), start_medal._figure_scale
		]
	for i in menu.visible_row_ids().size():
		if view.medal(i).hit_rect().size.x < TouchPiece.MIN_HIT:
			error += "zona de toque %d pequeña. " % i
	if view.back_button().hit_rect().size.x < TouchPiece.MIN_HIT:
		error += "zona de volver pequeña. "
	if not menu.visible_row_ids().has(MainMenuScreen.ROW_ID_QUIT):
		error += "falta EXIT. "
	menu.free()
	_restore(state)
	return true if error == "" else error


func test_c_continue_usa_la_zona_guardada() -> Variant:
	var state := _isolate()
	GameProgress.force_has_save = true
	SaveStore.new_game(2, CharacterCatalog.ID_SONIC)
	SaveStore.start_session(2)
	SaveStore.update_progress({"zone_id": "peak_panic", "act_index": 0})
	var menu := _menu()
	var image: Texture2D = menu.touch_view().medal(0)._image
	var path := image.resource_path if image != null else ""
	var first := menu.visible_row_ids()[0]
	menu.free()
	_restore(state)
	if first != MainMenuScreen.ROW_ID_CONTINUE or not path.ends_with("peak_panic.png"):
		return "CONTINUE: fila %s, imagen %s" % [first, path]
	return true


func test_d_arrastre_sigue_al_dedo_y_cambia_una_opcion() -> Variant:
	var state := _isolate()
	var menu := _menu()
	var view := menu.touch_view()
	var focused: Array = []
	view.option_focused.connect(func(i: int) -> void: focused.append(i))
	var heard := _listen(menu)
	var from := view.medal(0).position
	var spacing := view.medal(1).position.x - from.x
	var big := view.medal(0).radius()
	var small := view.medal(1).radius()
	_drag(menu, from, from - Vector2(spacing / 2.0, 0))
	var moved := view.medal(0).position.x - from.x
	var middle := view.medal(0).radius()
	var scaled := view.medal(0).scale
	_drag_to(menu, from - Vector2(spacing * 0.8, 0))
	menu.handle_input(_touch(from - Vector2(spacing * 0.8, 0), false))
	view.advance(1.0)
	var error := ""
	if absf(moved + spacing / 2.0) > 1.0:
		error += "no sigue al dedo: %s de %s. " % [str(moved), str(spacing)]
	if middle >= big or middle <= small or scaled != Vector2.ONE:
		error += "radio a medio camino %d (%d..%d), escala %s. " % [middle, small, big, str(scaled)]
	if view.selected_index() != 1 or menu.selected_index != 1 or focused != [1]:
		error += "tras arrastrar: %d, avisos %s. " % [view.selected_index(), str(focused)]
	if not heard[0].is_empty():
		error += "el arrastre activó %s. " % str(heard[0])
	menu.free()
	_restore(state)
	return true if error == "" else error


static func _drag_to(menu: MainMenuScreen, to: Vector2) -> void:
	var ev := InputEventScreenDrag.new()
	ev.position = to
	menu.handle_input(ev)


func test_e_toques() -> Variant:
	var state := _isolate()
	var menu := _menu()
	var view := menu.touch_view()
	var heard := _listen(menu)
	var error := ""

	var center := view.medal(0).position
	menu.handle_input(_touch(center, true))
	if not view.medal(0).is_pressed():
		error += "el medallón no se hunde. "
	menu.handle_input(_touch(center, false))
	view.advance(1.0)
	if heard[0] != [menu.start_game_scene_path]:
		error += "toque central: %s. " % str(heard[0])
	heard[0].clear()

	_tap(menu, view.medal(1).position)
	if menu.selected_row_id() != "time_attack" or not heard[0].is_empty():
		error += "toque en vecino: %s %s. " % [menu.selected_row_id(), str(heard[0])]
	if not view.locked_node(1).visible or view.locked_node(1).text != "LOCKED":
		error += "bloqueada sin LOCKED. "
	var activated: Array = []
	view.option_activated.connect(func(i: int) -> void: activated.append(i))
	_tap(menu, view.medal(1).position)
	if not heard[0].is_empty() or not activated.is_empty():
		error += "la bloqueada se activó: %s %s. " % [str(heard[0]), str(activated)]

	var back := view.back_button().position
	menu.handle_input(_touch(back, true))
	if not view.back_button().is_pressed():
		error += "volver no se hunde. "
	menu.handle_input(_touch(back, false))
	view.advance(1.0)
	if heard[0] != [menu.title_scene_path]:
		error += "volver: %s. " % str(heard[0])

	var exit_index := menu.visible_row_ids().find(MainMenuScreen.ROW_ID_QUIT)
	for i in range(view.selected_index() + 1, exit_index + 1):
		_tap(menu, view.medal(i).position)
	_tap(menu, view.medal(exit_index).position)
	if heard[1].size() != 1:
		error += "EXIT: %d avisos. " % heard[1].size()
	menu.free()
	_restore(state)
	return true if error == "" else error


func test_f_mando_y_vuelta_al_tactil() -> Variant:
	var state := _isolate()
	var menu := _menu()
	var view := menu.touch_view()
	var heard := _listen(menu)
	var rows := menu.classic_view().row_text_node("options").get_parent() as Node2D
	var error := ""
	_tap(menu, view.medal(1).position)
	menu.handle_input(_pad(JOY_BUTTON_DPAD_DOWN))
	if view.visible or not rows.visible or menu.selected_row_id() != "act_select":
		error += "con mando: táctil=%s filas=%s %s. " % [
			str(view.visible), str(rows.visible), menu.selected_row_id()
		]
	menu.handle_input(_key(KEY_DOWN))
	# El primer toque cae en volver y no hace nada.
	_tap(menu, view.back_button().position)
	if not view.visible or rows.visible:
		error += "el toque no devolvió el táctil. "
	if view.selected_index() != menu.selected_index or menu.selected_row_id() != "options":
		error += "opción al volver: %d y %s. " % [view.selected_index(), menu.selected_row_id()]
	if not heard[0].is_empty():
		error += "el primer toque activó %s. " % str(heard[0])
	menu.free()
	_restore(state)
	return true if error == "" else error


func test_g_cancelacion() -> Variant:
	var state := _isolate()
	var menu := _menu()
	var view := menu.touch_view()
	var heard := _listen(menu)
	var center := view.medal(0).position
	var spacing := view.medal(1).position.x - center.x
	var far := center - Vector2(spacing * 0.8, 0)
	var error := ""
	for what: int in [
		Node.NOTIFICATION_APPLICATION_FOCUS_OUT, Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT,
		Node.NOTIFICATION_PAUSED,
	]:
		_drag(menu, center, far)
		view.notification(what)
		menu.handle_input(_touch(far, false))
		view.advance(1.0)
		if view.selected_index() != 0 or view.medal(0).position != center:
			error += "aviso %d no cancela el arrastre. " % what
		menu.handle_input(_touch(center, true))
		view.notification(what)
		if view.medal(0).is_pressed():
			error += "aviso %d deja hundido. " % what
		menu.handle_input(_touch(center, false))
	# Cambiar de vista a mitad de un toque.
	menu.handle_input(_touch(center, true))
	menu.handle_input(_key(KEY_SHIFT))
	menu.handle_input(_pad(JOY_BUTTON_Y))
	if view.medal(0).is_pressed():
		error += "cambiar de vista deja hundido. "
	if not heard[0].is_empty():
		error += "un gesto cancelado activó %s. " % str(heard[0])
	menu.free()
	_restore(state)
	return true if error == "" else error


func test_h_geometria_en_las_vistas() -> Variant:
	var state := _isolate()
	GameProgress.force_has_save = true
	GameProgress.force_debug_build = true
	var error := ""
	for size: Vector2i in VIEWS:
		var menu := _menu(size)
		var view := menu.touch_view()
		var count := menu.visible_row_ids().size()
		for i in count:
			menu.selected_index = i
			menu._push_touch_options()
			error += _layout_error(menu, size, i, count)
			if error != "":
				break
		view = null
		menu.free()
		if error != "":
			break
	_restore(state)
	return true if error == "" else error


static func _layout_error(menu: MainMenuScreen, size: Vector2i, index: int, count: int) -> String:
	var view := menu.touch_view()
	var tag := "%s opción %d" % [str(size), index]
	var bounds := Rect2(Vector2.ZERO, Vector2(size))
	var inside: Array[Rect2] = [
		menu.header().rect(), _placed(view.medal(index)), _placed(view.title_node()),
		_placed(view.dots_node()), _placed(view.back_button()),
	]
	var sides: Array[Rect2] = []
	for i: int in [index - 1, index + 1]:
		if i < 0 or i >= count:
			continue
		if not view.label_node(i).visible:
			return "%s: falta el rótulo del vecino %d" % [tag, i]
		inside.append(_text_rect(view.label_node(i)))
		sides.append(_placed(view.medal(i)))
		# Solo en 320 pueden asomar cortados.
		if size.x > 320 and not bounds.encloses(sides.back()):
			return "%s: vecino %d cortado" % [tag, i]
	for rect in inside:
		if not bounds.encloses(rect):
			return "%s: %s fuera de la vista" % [tag, str(rect)]
	var all: Array[Rect2] = inside.duplicate()
	all.append_array(sides)
	for a in all.size():
		for b in range(a + 1, all.size()):
			if all[a].intersects(all[b]):
				return "%s: %s pisa %s" % [tag, str(all[a]), str(all[b])]
	return ""
