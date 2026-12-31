extends RefCounted
## A599: Menús táctiles centrados con el título cuando hay recorte lateral.
##
## Comprueba Main Menu, Data Select, Act Select (+ pregunta de forma), Sound Test,
## Options y Options desde pausa en 320, 384, 427, 520 y 545 px de ancho, con
## recorte de 27 px a la izquierda, a la derecha y sin recorte.

const WIDTHS: Array[int] = [320, 384, 427, 520, 545]
const CUTOUTS := [
	["sin", 0, 0],
	["izq27", 27, 0],
	["der27", 0, 27],
]
const MAX_CENTER_ERR := 1.0


static func _setup_env(view: Vector2i, cut_left: int, cut_right: int) -> Dictionary:
	var saved := {
		"aspect": ScreenMode.selected,
		"screen": ScreenMode.screen_size_override,
		"safe": ScreenMode.safe_area_override,
		"mobile": TouchAvailability.force_mobile,
		"touch": TouchAvailability.force_touchscreen,
		"pad": TouchAvailability.force_gamepad,
	}
	TouchAvailability.force_mobile = true
	TouchAvailability.force_touchscreen = true
	TouchAvailability.force_gamepad = false
	ScreenMode.selected = ScreenMode.Aspect.ASPECT_AUTO
	ScreenMode.screen_size_override = view
	if cut_left == 0 and cut_right == 0:
		ScreenMode.safe_area_override = Rect2i()
	else:
		ScreenMode.safe_area_override = Rect2i(cut_left, 0, view.x - cut_left - cut_right, view.y)
	return saved


static func _restore_env(saved: Dictionary) -> void:
	ScreenMode.selected = saved["aspect"]
	ScreenMode.screen_size_override = saved["screen"]
	ScreenMode.safe_area_override = saved["safe"]
	TouchAvailability.force_mobile = saved["mobile"]
	TouchAvailability.force_touchscreen = saved["touch"]
	TouchAvailability.force_gamepad = saved["pad"]
	TouchAvailability.reset_runtime_state()


static func _view_for(w: int) -> Vector2i:
	return Vector2i(w, 224 if w == 320 else 240)


static func _check_inside_safe(rects: Array[Rect2], safe: Rect2, tag: String) -> String:
	for r in rects:
		if not r.has_area():
			continue
		if not safe.grow(0.5).encloses(r):
			return "%s: pieza fuera de safe_rect (%s no cabe en %s)" % [tag, str(r), str(safe)]
	return ""


static func _check_center(got: float, want: float, tag: String) -> String:
	var diff := absf(got - want)
	if diff > MAX_CENTER_ERR:
		return "%s: centro %.1f != título %.1f (diff=%.1f > %.1f)" % [tag, got, want, diff, MAX_CENTER_ERR]
	return ""


static func test_centered_safe_rect_helper():
	var err := ""
	for w in WIDTHS:
		var view := _view_for(w)
		for cut: Array in CUTOUTS:
			var saved := _setup_env(view, int(cut[1]), int(cut[2]))
			var safe := ScreenMode.safe_rect(view)
			var csafe := ScreenMode.centered_safe_rect(view)
			var want_inset := maxi(int(cut[1]), int(cut[2]))
			if want_inset == 0 and csafe != safe:
				err = "w=%d sin: centered_safe_rect %s != safe_rect %s" % [w, str(csafe), str(safe)]
			elif csafe.position.x != want_inset or (view.x - csafe.end.x) != want_inset:
				err = "w=%d %s: márgenes asimétricos en %s" % [w, str(cut[0]), str(csafe)]
			elif csafe.position.y != safe.position.y or csafe.end.y != safe.end.y:
				err = "w=%d %s: cambió margen vertical %s vs %s" % [w, str(cut[0]), str(csafe), str(safe)]
			_restore_env(saved)
			if err != "":
				return err
	return true


static func test_main_menu_centered():
	var settings := UserSettings.new()
	for w in WIDTHS:
		var view := _view_for(w)
		for cut: Array in CUTOUTS:
			var saved := _setup_env(view, int(cut[1]), int(cut[2]))
			var tag := "MainMenu w=%d %s" % [w, str(cut[0])]
			var safe := Rect2(ScreenMode.safe_rect(view))
			var scr := MainMenuScreen.new()
			scr.setup(view, null, settings)
			var tv := scr.touch_view()
			tv.set_active(true)
			tv.set_layout(view, scr.header().bottom_y())
			var header_cx := scr.header().rect().get_center().x
			var err := _check_center(tv.title_node().position.x, header_cx, tag + " título")
			if err == "":
				err = _check_center(tv.dots_node().position.x, header_cx, tag + " puntos")
			if err == "":
				var back := Rect2(tv.back_button().position - Vector2(tv.back_button().radius(), tv.back_button().radius()),
					Vector2.ONE * (2 * tv.back_button().radius()))
				err = _check_inside_safe([back], safe, tag)
			scr.free()
			_restore_env(saved)
			if err != "":
				return err
	return true


static func test_data_select_centered():
	var settings := UserSettings.new()
	for w in WIDTHS:
		var view := _view_for(w)
		for cut: Array in CUTOUTS:
			var saved := _setup_env(view, int(cut[1]), int(cut[2]))
			var tag := "DataSelect w=%d %s" % [w, str(cut[0])]
			var safe := Rect2(ScreenMode.safe_rect(view))
			var scr := DataSelectScreen.new()
			scr.setup(view, null, settings)
			var tv := scr.touch_view()
			tv.set_active(true)
			tv.set_layout(view, scr.header().bottom_y())
			var header_cx := scr.header().rect().get_center().x
			var csafe := ScreenMode.centered_safe_rect(view)
			var err := ""
			# Lista y columna derecha viven dentro de centered_safe_rect con márgenes iguales.
			var left_margin := tv.list_rect().position.x - csafe.position.x
			var side_cx := (tv.list_rect().end.x + csafe.end.x) / 2.0
			if absf(tv.medal().position.x - side_cx) > 1.0:
				err = "%s: medallón %.1f != centro columna derecha %.1f" % [tag, tv.medal().position.x, side_cx]
			elif left_margin < 0.0:
				err = "%s: lista fuera por la izquierda" % tag
			elif not safe.grow(0.5).encloses(tv.list_rect()):
				err = "%s: lista fuera de safe_rect" % tag
			# Verificar la ventana de confirmación centrada con el título.
			if err == "":
				var st := {
					"rows": [{"column_label": "NO SAVE", "occupied": false, "char_ready": true}],
					"selected": 0,
					"can_play": true,
					"can_delete": false,
					"arrows": false,
					"can_prev": false,
					"can_next": false,
					"confirm": true,
					"confirm_yes": false,
					"confirm_title": "DELETE SAVE",
					"confirm_hint": "",
					"confirm_answers": ["NO", "YES"],
					"confirm_danger": true,
				}
				tv.show_state(st)
				var panel := tv.confirm_window().panel_rect()
				err = _check_center(panel.get_center().x, header_cx, tag + " confirm")
				if err == "":
					err = _check_inside_safe([panel], safe, tag + " confirm")
			scr.free()
			_restore_env(saved)
			if err != "":
				return err
	return true


static func test_act_select_and_form_question_centered():
	var settings := UserSettings.new()
	for w in WIDTHS:
		var view := _view_for(w)
		for cut: Array in CUTOUTS:
			var saved := _setup_env(view, int(cut[1]), int(cut[2]))
			var tag := "ActSelect w=%d %s" % [w, str(cut[0])]
			var safe := Rect2(ScreenMode.safe_rect(view))
			var csafe := ScreenMode.centered_safe_rect(view)
			var scr := ActSelectScreen.new()
			scr.setup(view, null, settings)
			var tv := scr.touch_view()
			tv.set_active(true)
			tv.set_layout(view, scr.header().bottom_y())
			var header_cx := scr.header().rect().get_center().x
			var err := ""
			var is_compact := csafe.size.x < ActSelectTouchView.COMPACT_WIDTH
			if is_compact:
				var char_right := tv.char_medal(0).position.x + ActSelectTouchView.CHAR_RADIUS + ActSelectTouchView.CHAR_COL_GAP
				var space_cx := (char_right + float(csafe.end.x - ActSelectTouchView.EDGE_MARGIN)) / 2.0
				err = _check_center(tv.title_node().position.x, space_cx, tag + " compacto")
			else:
				err = _check_center(tv.title_node().position.x, header_cx, tag + " título")
				if err == "":
					err = _check_center(tv.dots_node().position.x, header_cx, tag + " puntos")
			if err == "":
				err = _check_inside_safe(tv.occupied_rects(), safe, tag)
			if err == "":
				var q := scr.form_question()
				q.open(UserSettings.DoomsdayForm.HYPER)
				var qpanel := q.touch_window().panel_rect()
				err = _check_center(qpanel.get_center().x, header_cx, tag + " pregunta")
				if err == "":
					err = _check_inside_safe([qpanel], safe, tag + " pregunta")
			scr.free()
			_restore_env(saved)
			if err != "":
				return err
	return true


static func test_sound_test_centered():
	var settings := UserSettings.new()
	for w in WIDTHS:
		var view := _view_for(w)
		for cut: Array in CUTOUTS:
			var saved := _setup_env(view, int(cut[1]), int(cut[2]))
			var tag := "SoundTest w=%d %s" % [w, str(cut[0])]
			var safe := Rect2(ScreenMode.safe_rect(view))
			var csafe := ScreenMode.centered_safe_rect(view)
			var scr := SoundTestScreen.new()
			scr.setup(view, null, settings)
			var tv := scr.touch_view()
			tv.set_active(true)
			tv.set_layout(view, scr.header().bottom_y())
			var header_cx := scr.header().rect().get_center().x
			var left_edge := tv.list_rect().position.x
			var right_edge := float(csafe.end.x - SoundTestTouchView.RIGHT_MARGIN)
			var block_cx := (left_edge + right_edge) / 2.0
			var err := _check_center(block_cx, header_cx, tag + " bloque")
			if err == "":
				var left_m := left_edge - csafe.position.x
				var right_m := csafe.end.x - right_edge
				if absf(left_m - right_m) > 1.0:
					err = "%s: márgenes desiguales izq=%.0f der=%.0f" % [tag, left_m, right_m]
			if err == "":
				err = _check_inside_safe(tv.occupied_rects(), safe, tag)
			scr.free()
			_restore_env(saved)
			if err != "":
				return err
	return true


static func test_options_and_pause_options_centered():
	var settings := UserSettings.new()
	for w in WIDTHS:
		var view := _view_for(w)
		for cut: Array in CUTOUTS:
			var saved := _setup_env(view, int(cut[1]), int(cut[2]))
			var safe := Rect2(ScreenMode.safe_rect(view))
			var tag := "Options w=%d %s" % [w, str(cut[0])]
			var scr := OptionsScreen.new()
			scr.setup(view, null, settings)
			var tv := scr.touch_view()
			tv.set_active(true)
			tv.set_layout(view, scr.header().bottom_y())
			var header_cx := scr.header().rect().get_center().x
			var tab_l := tv.tab_plate(1).position.x
			var row_r := tv.list_rect().end.x
			var block_cx := (tab_l + row_r) / 2.0
			var err := _check_center(block_cx, header_cx, tag + " bloque")
			if err == "":
				err = _check_inside_safe(tv.occupied_rects(), safe, tag)
			scr.free()

			# Options desde pausa
			if err == "":
				var ptag := "PauseOptions w=%d %s" % [w, str(cut[0])]
				var panel := PauseOptionsPanel.new()
				panel.open(view, settings, true)
				var ptv: OptionsTouchView = panel.touch_view()
				var pheader_cx := panel.header().rect().get_center().x
				var ptab_l := ptv.tab_plate(1).position.x
				var prow_r := ptv.list_rect().end.x
				err = _check_center((ptab_l + prow_r) / 2.0, pheader_cx, ptag + " bloque")
				if err == "":
					err = _check_inside_safe(ptv.occupied_rects(), safe, ptag)
				panel.free()

			_restore_env(saved)
			if err != "":
				return err
	return true
