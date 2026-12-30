extends RefCounted
## A559: MOVE CONTROLS deja poner y agrandar los controles con libertad. Lo que se
## suelta se queda donde se suelta y con su tamaño; el único límite es la zona de
## controles.

const TEST_CONFIG := "user://test_a559_editor.cfg"
const WIDE := Vector2i(427, 240)
const CLASSIC := Vector2i(320, 224)
const VIEWS: Array[Vector2i] = [WIDE, Vector2i(533, 240), CLASSIC]
const BUTTON_SIZES: Array[int] = [100, 125, 150]


static func _isolate() -> Dictionary:
	var state := {"config_path": ScreenMode.config_path, "mode": ScreenMode.selected}
	ScreenMode.select(ScreenMode.DEFAULT_ASPECT)
	ScreenMode.config_path = TEST_CONFIG
	DirAccess.remove_absolute(TEST_CONFIG)
	TouchAvailability.reset_runtime_state()
	TouchAvailability.force_mobile = true
	UserSettings.active().reset_to_defaults()
	return state


static func _restore(state: Dictionary) -> void:
	DirAccess.remove_absolute(TEST_CONFIG)
	ScreenMode.config_path = str(state["config_path"])
	ScreenMode.select(state["mode"])
	TouchAvailability.reset_runtime_state()
	for action: StringName in [&"move_left", &"move_right", &"move_up", &"move_down", &"jump"]:
		Input.action_release(action)
	var s := UserSettings.active()
	s.reset_to_defaults()
	s.apply_all(null)


static func _editor(view: Vector2i, s: UserSettings) -> LayoutEditor:
	var ed := LayoutEditor.new()
	ed.setup(LayoutEditor.Mode.CONTROLS, view, s, HudLayout.MOBILE, null)
	return ed


static func _touch(ed: LayoutEditor, pos: Vector2, pressed: bool, index := 0) -> void:
	var ev := InputEventScreenTouch.new()
	ev.position = pos
	ev.pressed = pressed
	ev.index = index
	ed.handle_input(ev)


static func _drag(ed: LayoutEditor, pos: Vector2, index := 0) -> void:
	var ev := InputEventScreenDrag.new()
	ev.position = pos
	ev.index = index
	ed.handle_input(ev)


## Arrastra la pieza, ya elegida, hasta que su esquina quede en `target`.
static func _move(ed: LayoutEditor, id: String, target: Vector2i) -> void:
	ed.selected_piece_index = ed.piece_ids().find(id)
	var rect := ed.piece_rect(id)
	var from := Vector2(rect.get_center())
	var to := from + Vector2(target - rect.position)
	_touch(ed, from, true)
	_drag(ed, to)
	_touch(ed, to, false)


## Doce esquinas repartidas: rejilla, centro y encima de otra pieza.
static func _sites(ed: LayoutEditor, id: String) -> Array[Vector2i]:
	var area := ed.safe_area_rect()
	var room := area.size - ed.piece_rect(id).size
	var out: Array[Vector2i] = []
	for fx: float in [0.0, 0.25, 0.6, 0.8, 1.0]:
		for fy: float in [0.0, 1.0]:
			out.append(area.position + Vector2i(roundi(room.x * fx), roundi(room.y * fy)))
	out.append(area.position + room / 2)
	var other: String = ed.piece_ids()[(ed.piece_ids().find(id) + 1) % ed.piece_ids().size()]
	out.append((ed.piece_rect(other).position).clamp(area.position, area.position + room))
	return out


## Dos puntos sin pieza ni barra debajo, separados lo bastante para pellizcar.
static func _free_points(ed: LayoutEditor) -> Array[Vector2]:
	var taken: Array[Rect2] = ed.bar().occupied_rects()
	for id in ed.piece_ids():
		taken.append(Rect2(ed.piece_rect(id)))
	var out: Array[Vector2] = []
	for y in range(2, ed.view_size.y, 7):
		for x in range(2, ed.view_size.x, 7):
			var point := Vector2(x, y)
			if taken.any(func(r: Rect2) -> bool: return r.has_point(point)):
				continue
			if out.is_empty() or out[0].distance_to(point) >= 30.0:
				out.append(point)
				if out.size() == 2:
					return out
	return out


static func _pinch(ed: LayoutEditor, ratio: float) -> bool:
	var points := _free_points(ed)
	if points.size() < 2:
		return false
	var end := points[0] + (points[1] - points[0]) * ratio
	_touch(ed, points[0], true, 0)
	_touch(ed, points[1], true, 1)
	_drag(ed, end, 1)
	_touch(ed, end, false, 1)
	_touch(ed, points[0], false, 0)
	return true


static func _press_button(ed: LayoutEditor, id: String) -> void:
	_touch(ed, ed.button_hit_rect(id).get_center(), true)
	if ed.bar() is LayoutEditorTouchBar:
		(ed.bar() as LayoutEditorTouchBar).advance(1.0)
	_touch(ed, Vector2.ZERO, false)


func test_lo_que_se_suelta_se_queda_y_se_guarda() -> Variant:
	var st := _isolate()
	var s := UserSettings.active()
	var err := ""
	for view in VIEWS:
		for button_size in BUTTON_SIZES:
			for style: String in TouchStyle.STYLES:
				if err != "":
					break
				s.reset_to_defaults()
				s.touch_button_size = button_size
				s.touch_style = style
				var tag := "%s %d%% %s" % [str(view), button_size, style]
				err = _check_free_layout(view, s, tag)
	_restore(st)
	return true if err == "" else err


static func _check_free_layout(view: Vector2i, s: UserSettings, tag: String) -> String:
	var ed := _editor(view, s)
	var err := ""
	for id in ed.piece_ids():
		for target in _sites(ed, id):
			_move(ed, id, target)
			if ed.piece_rect(id).position != target:
				err = "%s/%s: soltada en %s quedó en %s" % [tag, id, str(target), str(ed.piece_rect(id))]
				break
		if err != "":
			break
		for step: Array in [[4.0, 200], [0.1, 50], [4.0, 100]]:
			var ratio: float = step[0] if step[1] != 100 else 2.0
			if not _pinch(ed, ratio) or ed.working_piece_size(id) != step[1] \
					or not ed.safe_area_rect().encloses(ed.piece_rect(id)):
				err = "%s/%s: pellizco %.1f dio %d%% en %s (quería %d%%)" % [
					tag, id, ratio, ed.working_piece_size(id), str(ed.piece_rect(id)), step[1]]
				break
		if err != "":
			break

	var rects := {}
	var sizes := {}
	for id in ed.piece_ids():
		rects[id] = ed.piece_rect(id)
		sizes[id] = ed.working_piece_size(id)
	ed.done()
	ed.free()
	if err != "":
		return err

	s.save_to(TEST_CONFIG)
	var loaded := UserSettings.new()
	loaded.load_from(TEST_CONFIG)
	var again := _editor(view, loaded)
	for id: String in rects:
		if again.piece_rect(id) != rects[id] or again.working_piece_size(id) != sizes[id]:
			err = "%s/%s: al releer %s %d%% != %s %d%%" % [tag, id, str(again.piece_rect(id)),
					again.working_piece_size(id), str(rects[id]), sizes[id]]
			break
	again.free()
	return err


func test_amontonadas_se_agarran_y_la_barra_responde() -> Variant:
	var st := _isolate()
	var s := UserSettings.active()
	var err := ""
	for view in VIEWS:
		for button_size in BUTTON_SIZES:
			if err != "":
				break
			s.reset_to_defaults()
			s.touch_button_size = button_size
			err = _check_pile(view, s, "%s %d%%" % [str(view), button_size])
	_restore(st)
	return true if err == "" else err


static func _check_pile(view: Vector2i, s: UserSettings, tag: String) -> String:
	var ed := _editor(view, s)
	var closed: Array[bool] = []
	ed.closed.connect(func(saved: bool) -> void: closed.append(saved))
	var middle := ed.safe_area_rect().get_center()
	for id in ed.piece_ids():
		_move(ed, id, middle - ed.piece_rect(id).size / 2)

	# Cada arrastre desde el montón saca una pieza distinta.
	var grabbed: Array[String] = []
	var corners: Array[Vector2] = [Vector2(-500, -500), Vector2(900, -500), Vector2(-500, 900), Vector2(900, 900)]
	var err := ""
	for corner in corners:
		_touch(ed, Vector2(middle), true)
		grabbed.append(ed.selected_piece_id())
		var done_hidden := not ed.bar().visible and ed.bar().occupied_rects().is_empty()
		_touch(ed, ed.button_hit_rect("done").get_center(), true, 1)
		_touch(ed, ed.button_hit_rect("done").get_center(), false, 1)
		_touch(ed, Vector2(middle), false)
		# El segundo dedo pellizcó; se vuelve a agarrar para sacarla del montón.
		_touch(ed, Vector2(middle), true)
		_drag(ed, corner)
		_touch(ed, corner, false)
		if not done_hidden or not closed.is_empty() or not ed.bar().visible:
			err = "%s: la barra estorbó al arrastrar (escondida=%s cerrado=%s)" % [tag, done_hidden, str(closed)]
			break
	for id in ed.piece_ids():
		if err == "" and not grabbed.has(id):
			err = "%s: del montón no salió %s (%s)" % [tag, id, str(grabbed)]

	# Con todo en el centro, RESET y DONE siguen respondiendo.
	for id in ed.piece_ids():
		_move(ed, id, middle - ed.piece_rect(id).size / 2)
	_press_button(ed, "reset")
	for id in ed.piece_ids():
		if err == "" and (ed.working_offset(id) != Vector2i.ZERO or ed.working_piece_size(id) != 100):
			err = "%s: RESET con montón no dejó %s de fábrica" % [tag, id]
	for id in ed.piece_ids():
		_move(ed, id, middle - ed.piece_rect(id).size / 2)
	_press_button(ed, "done")
	if err == "" and closed != [true]:
		err = "%s: DONE con montón no respondió" % tag
	ed.free()
	return err


func test_pasos_de_tamano_y_tirador() -> Variant:
	var st := _isolate()
	var s := UserSettings.active()
	s.touch_button_size = 150
	var ed := _editor(WIDE, s)
	ed.selected_piece_index = ed.piece_ids().find("jump")
	var key := InputEventKey.new()
	key.physical_keycode = KEY_E
	key.keycode = KEY_E
	key.pressed = true
	for _i in 30:
		ed.handle_input(key)
	var stepped := ed.working_piece_size("jump")

	# El tirador se toca en 32 px hacia fuera de la pieza, no hacia dentro.
	_press_button(ed, "reset")
	s.touch_button_size = 100
	_press_button(ed, "reset")
	ed.focus_in_buttons = false
	_move(ed, "jump", Vector2i(150, 60))
	var piece := ed.piece_rect("jump")
	var hit := ed.resize_handle_hit_rect("jump")
	var far := hit.end - Vector2(1, 1)
	_touch(ed, far, true)
	_drag(ed, far + Vector2(60, 60))
	_touch(ed, far + Vector2(60, 60), false)
	var grown := ed.working_piece_size("jump")
	ed.free()
	_restore(st)

	if stepped != 200:
		return "con teclado el salto no llegó al 200%%: %d" % stepped
	if hit.size != Vector2(32, 32) or hit.intersects(Rect2(piece)) or grown <= 100:
		return "tirador: zona=%s pieza=%s tamaño=%d" % [str(hit), str(piece), grown]
	return true


## En el nivel, lo encimado va a la pausa y, si no, a la pieza de centro más cercano.
func test_toque_en_zona_comun_del_nivel() -> Variant:
	var st := _isolate()
	var s := UserSettings.active()
	var probe := TouchControls.new()
	probe.setup(WIDE, s, false)
	var stick := probe.piece_rect(TouchLayout.STICK_ID)
	var jump := probe.piece_rect("jump")
	probe.free()
	# Salto medio encima de la palanca, a su derecha.
	var offset := stick.get_center() + Vector2i(20, 0) - jump.get_center()
	s.set_touch_offset(ScreenMode.Aspect.ASPECT_16_9, "jump", offset)

	var tc := TouchControls.new()
	tc.setup(WIDE, s, false)
	jump = tc.piece_rect("jump")
	var near_jump := Vector2(jump.get_center()) + Vector2(-4, 0)
	var near_stick := Vector2(stick.get_center()) + Vector2(4, 0)
	var shared := Rect2(stick).has_point(near_jump) and Rect2(jump).has_point(near_stick)
	_level_touch(tc, near_jump, true, 0)
	var jumped := tc.is_button_pressed("jump")
	_level_touch(tc, near_jump, false, 0)
	_level_touch(tc, near_stick, true, 0)
	var stick_taken := not tc.is_button_pressed("jump")
	_level_touch(tc, near_stick, false, 0)
	tc.free()

	var pause := Rect2i()
	var over := TouchControls.new()
	over.setup(WIDE, s, false)
	pause = over.piece_rect("pause")
	s.set_touch_offset(ScreenMode.Aspect.ASPECT_16_9, "jump",
			offset + pause.get_center() + Vector2i(6, 0) - jump.get_center())
	over.apply_settings()
	var point := Vector2(over.piece_rect("jump").get_center())
	var pause_shared := Rect2(pause).has_point(point)
	_level_touch(over, point, true, 0)
	var paused := over.is_button_pressed("pause") and not over.is_button_pressed("jump")
	_level_touch(over, point, false, 0)
	over.free()
	_restore(st)

	if not shared or not jumped or not stick_taken:
		return "salto sobre palanca: comun=%s salto=%s palanca=%s" % [shared, jumped, stick_taken]
	if not pause_shared or not paused:
		return "salto sobre pausa: comun=%s pausa=%s" % [pause_shared, paused]
	return true


static func _level_touch(tc: TouchControls, pos: Vector2, pressed: bool, index: int) -> void:
	var ev := InputEventScreenTouch.new()
	ev.position = pos
	ev.pressed = pressed
	ev.index = index
	tc.handle_input(ev)
