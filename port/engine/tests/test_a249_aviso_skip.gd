extends RefCounted
## A249: aviso SKIP común a las cinemáticas (SkipHint), parpadeo, tiempos de
## cada una, texto táctil y posición dentro del área segura.

const DEATH_EGG_FALL_SCENE := preload("res://levels/the_doomsday/death_egg_fall/death_egg_fall.tscn")
const ANGEL_ISLAND_SCENE := preload("res://levels/angel_island_destruction/angel_island_destruction.tscn")
const VIEW := Vector2i(427, 240)


static func _finish(err: String) -> Variant:
	TouchAvailability.reset_runtime_state()
	UiInputHints.reset_runtime_state()
	return true if err == "" else err


static func _key(code: Key) -> InputEventKey:
	var ev := InputEventKey.new()
	ev.keycode = code
	ev.physical_keycode = code
	ev.pressed = true
	return ev


static func _pad(button: JoyButton) -> InputEventJoypadButton:
	var ev := InputEventJoypadButton.new()
	ev.device = 7
	ev.button_index = button
	ev.pressed = true
	return ev


static func _touch(pos := Vector2(100, 100)) -> InputEventScreenTouch:
	var ev := InputEventScreenTouch.new()
	ev.position = pos
	ev.pressed = true
	return ev


static func _make_hint() -> SkipHint:
	var hint := SkipHint.new()
	hint.setup(180, 600)
	hint.layout(VIEW)
	hint.step(180)
	return hint


static func _hint_state(hint: SkipHint) -> Dictionary:
	var hints: UiInputHints = hint.input_hints()
	var key := hints.get_node("SelectKey") as UiText
	var label := hints.get_node("SelectLabel") as UiText
	var icon := hints.get_node("SelectIcon") as Sprite2D
	var back_label := hints.get_node("BackLabel") as CanvasItem
	var back_key := hints.get_node("BackKey") as CanvasItem
	return {
		"key_text": key.text,
		"key_visible": key.visible,
		"label_text": label.text,
		"label_visible": label.visible,
		"back_hidden": not back_label.visible and not back_key.visible,
		"gamepad": hints.is_showing_gamepad(),
		"icon_visible": icon.visible,
		"icon_path": hints.select_icon_path(),
	}


static func _check_hint_rects(hint: SkipHint, view: Vector2i, safe: Rect2i) -> String:
	var hints: UiInputHints = hint.input_hints()
	var rects := hints.visible_rects()
	if rects.is_empty():
		return "sin rectángulos visibles en %s" % str(view)
	var union_r := rects[0]
	for r in rects:
		if r.position.x < float(safe.position.x) or r.position.y < float(safe.position.y) \
				or r.end.x > float(safe.end.x) or r.end.y > float(safe.end.y):
			return "rect %s fuera del área segura %s en %s" % [str(r), str(safe), str(view)]
		union_r = union_r.merge(r)
	var want_x := float(safe.end.x - UiInputHints.RIGHT_MARGIN)
	var want_y := float(safe.end.y - UiInputHints.BOTTOM_MARGIN)
	if not is_equal_approx(union_r.end.x, want_x) or not is_equal_approx(union_r.end.y, want_y):
		return "ayuda en %s no está abajo a la derecha del área segura: rect=%s exp=%s,%s" % [
			str(view), str(union_r), str(want_x), str(want_y)
		]
	return ""


func test_parpadeo_tick_a_tick_y_fuera_de_ventana() -> Variant:
	var err := ""
	if SkipHint.BLINK_TICKS != 32:
		err = "BLINK_TICKS=%d, esperado 32" % SkipHint.BLINK_TICKS
	var hint := SkipHint.new()
	hint.setup(180, 600)
	hint.layout(VIEW)
	for tick in 700:
		hint.step(tick)
		@warning_ignore("integer_division")
		var expected := tick >= 180 and tick < 600 \
				and ((tick - 180) / SkipHint.BLINK_TICKS) % 2 == 0
		if err == "" and (hint.visible != expected or hint.input_hints().visible != expected):
			err = "tick %d: visible=%s hijo=%s esperado=%s" % [
				tick, str(hint.visible), str(hint.input_hints().visible), str(expected)
			]
		if err != "":
			break
		if tick == 180 and not hint.visible:
			err = "no empezó visible en show_tick"
		elif tick == 211 and not hint.visible:
			err = "la primera racha visible no duró 32 ticks"
		elif tick == 212 and hint.visible:
			err = "no se ocultó a los 32 ticks"
		elif tick == 243 and hint.visible:
			err = "la racha oculta no duró 32 ticks"
		elif tick == 244 and not hint.visible:
			err = "no volvió a los 32 ticks oculto"
		if err != "":
			break
	hint.free()
	return _finish(err)


func test_cinematicas_con_sus_tiempos() -> Variant:
	var err := ""
	var audio := GameAudio.new()
	var sc := DEATH_EGG_FALL_SCENE.instantiate()
	sc.auto_change_scene = false
	sc.auto_step = false
	sc.setup(VIEW, false, audio)
	if sc.skip_hint() == null:
		err = "Death Egg Fall no tiene SkipHint"
	for _i in 700:
		if err != "":
			break
		sc.step()
		var tick: int = sc.tick_count()
		@warning_ignore("integer_division")
		var expected := tick >= 180 and tick < 600 \
				and ((tick - 180) / SkipHint.BLINK_TICKS) % 2 == 0
		var shown: bool = sc.input_hints() != null and sc.input_hints().visible
		if shown != expected:
			err = "Death Egg Fall tick %d: visible=%s esperado=%s" % [
				tick, str(shown), str(expected)
			]
			break
		if sc.is_finished():
			if tick < 600:
				err = "Death Egg Fall terminó antes del hide_tick: %d" % tick
			break
	sc.free()
	audio.free()
	if err != "":
		return _finish(err)

	var audio_a := GameAudio.new()
	var aid := ANGEL_ISLAND_SCENE.instantiate()
	aid.auto_change_scene = false
	aid.auto_step = false
	aid.setup(VIEW, false, audio_a, AngelIslandDestructionData.DEFAULT_SEED)
	if aid.skip_hint() == null:
		err = "Angel Island Destruction no tiene SkipHint"
	for _i in 640:
		if err != "":
			break
		aid.step()
		var tick: int = aid.sim().tick_count()
		@warning_ignore("integer_division")
		var expected := tick >= 180 and tick < 600 \
				and ((tick - 180) / SkipHint.BLINK_TICKS) % 2 == 0
		var shown: bool = aid.input_hints() != null and aid.input_hints().visible
		if shown != expected:
			err = "Angel Island Destruction tick %d: visible=%s esperado=%s" % [
				tick, str(shown), str(expected)
			]
			break
	aid.free()
	audio_a.free()
	return _finish(err)


func test_texto_touch_enter_e_icono() -> Variant:
	var err := ""
	# PC con teclado: ENTER SKIP.
	TouchAvailability.reset_runtime_state()
	UiInputHints.reset_runtime_state()
	TouchAvailability.force_mobile = false
	TouchAvailability.force_gamepad = false
	var hint := _make_hint()
	hint.observe_input(_key(KEY_ENTER))
	var st := _hint_state(hint)
	if st["key_text"] != "ENTER" or not st["key_visible"] or st["gamepad"] \
			or st["label_text"] != "SKIP" or not st["back_hidden"]:
		err = "PC teclado inválido: %s" % str(st)
	# PC con mando: icono y SKIP.
	if err == "":
		TouchAvailability.force_gamepad = true
		hint.observe_input(_pad(JOY_BUTTON_A))
		st = _hint_state(hint)
		if not st["gamepad"] or not st["icon_visible"] or st["icon_path"] == "" \
				or st["label_text"] != "SKIP":
			err = "PC mando inválido: %s" % str(st)
	hint.free()

	# Móvil sin mando: TOUCH SKIP aunque llegue un botón de mando.
	if err == "":
		TouchAvailability.reset_runtime_state()
		UiInputHints.reset_runtime_state()
		TouchAvailability.force_mobile = true
		TouchAvailability.force_gamepad = false
		var mob := _make_hint()
		st = _hint_state(mob)
		if st["key_text"] != "TOUCH" or not st["key_visible"] or st["gamepad"] \
				or st["label_text"] != "SKIP":
			err = "móvil sin mando inválido: %s" % str(st)
		elif err == "":
			mob.observe_input(_pad(JOY_BUTTON_A))
			st = _hint_state(mob)
			if st["key_text"] != "TOUCH" or st["gamepad"]:
				err = "móvil sin mando cambió a mando: %s" % str(st)
		mob.free()

	# Móvil con mando real: icono; tras tocar la pantalla, TOUCH SKIP.
	if err == "":
		TouchAvailability.reset_runtime_state()
		UiInputHints.reset_runtime_state()
		TouchAvailability.force_mobile = true
		TouchAvailability.force_gamepad = true
		var mpad := _make_hint()
		mpad.observe_input(_pad(JOY_BUTTON_A))
		st = _hint_state(mpad)
		if not st["gamepad"] or not st["icon_visible"] or st["icon_path"] == "" \
				or st["label_text"] != "SKIP":
			err = "móvil con mando no mostró icono: %s" % str(st)
		if err == "":
			mpad.observe_input(_touch())
			st = _hint_state(mpad)
			if st["gamepad"] or not st["key_visible"] or st["key_text"] != "TOUCH" \
					or st["label_text"] != "SKIP":
				err = "toque tras mando no mostró TOUCH SKIP: %s" % str(st)
		if err == "":
			mpad.observe_input(_pad(JOY_BUTTON_A))
			st = _hint_state(mpad)
			if not st["gamepad"] or not st["icon_visible"]:
				err = "mando tras toque no recuperó el icono: %s" % str(st)
		mpad.free()
	return _finish(err)


func test_dentro_de_area_segura_y_se_recoloca() -> Variant:
	var err := ""
	var prev_screen := ScreenMode.screen_size_override
	var prev_safe := ScreenMode.safe_area_override
	var prev_selected := ScreenMode.selected

	ScreenMode.screen_size_override = Vector2i(1920, 1080)
	ScreenMode.safe_area_override = Rect2i(0, 0, 1700, 1080)
	ScreenMode.select(ScreenMode.Aspect.ASPECT_AUTO)
	var view1 := ScreenMode.size_of(ScreenMode.Aspect.ASPECT_AUTO, ScreenMode.screen_size_override)
	var safe1 := ScreenMode.safe_rect(view1)
	if safe1.end.x >= view1.x:
		err = "la muesca de prueba no reduce el área segura: view=%s safe=%s" % [
			str(view1), str(safe1)
		]
	var hint := _make_hint()
	if err == "":
		hint.layout(view1)
		hint.step(180)
		err = _check_hint_rects(hint, view1, safe1)

	ScreenMode.screen_size_override = Vector2i(2400, 1080)
	ScreenMode.safe_area_override = Rect2i(0, 0, 2100, 1080)
	var view2 := ScreenMode.size_of(ScreenMode.Aspect.ASPECT_AUTO, ScreenMode.screen_size_override)
	var safe2 := ScreenMode.safe_rect(view2)
	if err == "":
		hint.layout(view2)
		hint.step(180)
		err = _check_hint_rects(hint, view2, safe2)
		if err == "" and view2 == view1:
			err = "la vista de prueba no cambió de tamaño"
	hint.free()

	ScreenMode.screen_size_override = prev_screen
	ScreenMode.safe_area_override = prev_safe
	ScreenMode.select(prev_selected)
	return _finish(err)


func test_demas_menus_siguen_con_enter_y_esc() -> Variant:
	var err := ""
	for mobile: bool in [false, true]:
		TouchAvailability.reset_runtime_state()
		UiInputHints.reset_runtime_state()
		TouchAvailability.force_mobile = mobile
		TouchAvailability.force_gamepad = false
		var hints := UiInputHints.new()
		hints.layout(VIEW)
		var select_key := hints.get_node("SelectKey") as UiText
		var back_key := hints.get_node("BackKey") as UiText
		var select_label := hints.get_node("SelectLabel") as UiText
		var back_label := hints.get_node("BackLabel") as UiText
		if select_key.text != "ENTER" or back_key.text != "ESC" \
				or not select_key.visible or not back_key.visible \
				or select_label.text != "SELECT" or not select_label.visible \
				or back_label.text != "BACK" or not back_label.visible \
				or hints.is_showing_gamepad():
			err = "menú móvil=%s cambió sus ayudas: sel=%s/%s back=%s/%s" % [
				str(mobile), select_key.text, str(select_key.visible),
				back_key.text, str(back_key.visible)
			]
		hints.free()
		if err != "":
			break
	return _finish(err)
