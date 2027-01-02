extends RefCounted
## A567: EFFECT HUD STYLE en Options, en la pausa y en MOVE HUD.

const SCENE := preload("res://levels/final_fall/act_1/final_fall_1.tscn")
const PAUSE_HELPERS := preload("res://engine/tests/test_a218_opciones_pausa_tactil.gd")
const TEST_CONFIG := "user://test_a567_settings.cfg"
const VIEW := Vector2i(427, 240)
const STYLE := UserSettings.EffectHudStyle
const SIDE := UserSettings.EffectHudSide
const ROW := "effect_hud_style"
const SUB := "effect_hud_side"


static func _isolate(mobile := false) -> Dictionary:
	var state := {
		"config": ScreenMode.config_path,
		"chars": UserSettings.playable_character_count,
		"args": LevelHud.cmdline_args_override,
	}
	ScreenMode.config_path = TEST_CONFIG
	DirAccess.remove_absolute(TEST_CONFIG)
	UserSettings.playable_character_count = 2
	LevelHud.cmdline_args_override = PackedStringArray()
	TouchAvailability.reset_runtime_state()
	TouchAvailability.force_mobile = mobile
	TouchAvailability.force_touchscreen = mobile
	TouchAvailability.force_gamepad = false
	UiInputHints.reset_runtime_state()
	ScreenOverlay.shown_rect = Rect2()
	ScreenOccupancy.clear()
	UserSettings.active().reset_to_defaults()
	return state


static func _restore(state: Dictionary) -> void:
	DirAccess.remove_absolute(TEST_CONFIG)
	ScreenMode.config_path = str(state["config"])
	UserSettings.playable_character_count = int(state["chars"])
	LevelHud.cmdline_args_override = state["args"]
	TouchAvailability.reset_runtime_state()
	UiInputHints.reset_runtime_state()
	ScreenOverlay.shown_rect = Rect2()
	UserSettings.active().reset_to_defaults()
	UserSettings.active().apply_all(null)


static func _ids(rows: Array) -> Array[String]:
	var out: Array[String] = []
	for row: Dictionary in rows:
		out.append(str(row["id"]))
	return out


## Las listas de HUD de todos los menús: Options, sus filas táctiles, la
## pausa táctil (in_game) y la pausa clásica.
static func _hud_lists(mobile: bool) -> Dictionary:
	var s := UserSettings.active()
	var out := {}
	for in_game: bool in [false, true]:
		var rows: Array[Dictionary] = []
		rows.assign(OptionRows.build_tabs(mobile, mobile, false, s, in_game)[1]["rows"])
		var tag := "pausa" if in_game else "options"
		out[tag] = _ids(rows)
		out[tag + " táctil"] = _ids(OptionRows.build_touch_rows("hud", rows, s))
	out["pausa clásica"] = _ids(OptionRows.build_pause_rows(mobile, false, s))
	return out


func test_orden_de_filas_y_position_solo_con_compact() -> Variant:
	var error := ""
	for mobile: bool in [false, true]:
		var state := _isolate(mobile)
		for style: int in [STYLE.CLASSIC, STYLE.COMPACT, STYLE.NO_HUD]:
			UserSettings.active().effect_hud_style = style as UserSettings.EffectHudStyle
			var lists := _hud_lists(mobile)
			for menu: String in lists:
				var ids: Array[String] = lists[menu]
				var anchor := OptionRows.ROW_GLOBAL_HUD if menu == "pausa clásica" else "hud_style"
				var at := ids.find(anchor)
				var compact: bool = style == STYLE.COMPACT
				if at < 0 or ids.find(ROW) != at + 1 or ids.has(SUB) != compact \
						or (compact and ids.find(SUB) != at + 2):
					error = "%s, estilo %d: %s" % [menu, style, ids]
		var tab: Array[Dictionary] = []
		tab.assign(OptionRows.build_tabs(mobile, mobile, false, UserSettings.active())[1]["rows"])
		for row: Dictionary in OptionRows.build_touch_rows("hud", tab, UserSettings.active()):
			if str(row["id"]) == SUB:
				error = "NO HUD con POSITION"
		UserSettings.active().effect_hud_style = STYLE.COMPACT
		tab.assign(OptionRows.build_tabs(mobile, mobile, false, UserSettings.active())[1]["rows"])
		var sub_rows := 0
		for row: Dictionary in OptionRows.build_touch_rows("hud", tab, UserSettings.active()):
			if str(row["id"]) == SUB:
				sub_rows += 1
				if not bool(row["sub"]) or str(row["label"]) != "POSITION":
					error = "subfila táctil: %s" % row
		if sub_rows != 1:
			error = "subfilas táctiles: %d" % sub_rows
		_restore(state)
	return true if error == "" else error


func test_valores_en_los_dos_sentidos() -> Variant:
	var state := _isolate()
	var s := UserSettings.active()
	var error := ""
	for case: Array in [
		[1, ["COMPACT", "NO HUD", "CLASSIC"]],
		[-1, ["NO HUD", "COMPACT", "CLASSIC"]],
	]:
		s.effect_hud_style = STYLE.CLASSIC
		for want: String in case[1]:
			if not OptionValues.change(s, ROW, case[0], false) or OptionValues.label(s, ROW) != want:
				error = "sentido %d: %s, esperado %s" % [case[0], OptionValues.label(s, ROW), want]
	for delta: int in [1, -1]:
		s.effect_hud_side = SIDE.TOP_RIGHT
		for want: String in ["TOP LEFT", "TOP RIGHT"]:
			if not OptionValues.change(s, SUB, delta, false) or OptionValues.label(s, SUB) != want:
				error = "lado %d: %s, esperado %s" % [delta, OptionValues.label(s, SUB), want]
	_restore(state)
	return true if error == "" else error


static func _editor(layout: String) -> LayoutEditor:
	var sc: Node2D = SCENE.instantiate()
	sc.setup(VIEW, true, ReplayInput.new())
	var editor := LayoutEditor.new()
	editor.setup(LayoutEditor.Mode.HUD, VIEW, UserSettings.active(), layout, sc)
	return editor


func test_move_hud_con_los_tres_estilos() -> Variant:
	var error := ""
	for mobile: bool in [false, true]:
		var state := _isolate(mobile)
		var s := UserSettings.active()
		var layout := HudLayout.MOBILE if mobile else HudLayout.PC
		var aspect := ScreenMode.aspect_for_width(VIEW.x)
		# Las placas movidas arrastran la fila compacta de la izquierda.
		s.set_hud_offset(aspect, layout, "stats", Vector2i(30, 40))
		s.set_hud_offset(aspect, layout, "effects", Vector2i(-7, 5))
		for case: Array in [
			[STYLE.CLASSIC, SIDE.TOP_RIGHT], [STYLE.COMPACT, SIDE.TOP_RIGHT],
			[STYLE.COMPACT, SIDE.TOP_LEFT], [STYLE.NO_HUD, SIDE.TOP_RIGHT],
		]:
			s.effect_hud_style = case[0] as UserSettings.EffectHudStyle
			s.effect_hud_side = case[1] as UserSettings.EffectHudSide
			var editor := _editor(layout)
			var hud := editor.preview_hud()
			var tag := "%s %s" % [layout, case]
			if case[0] == STYLE.NO_HUD:
				if editor.piece_ids().has("effects") or editor.frames_drawer().rects.size() != 2:
					error = "%s: piezas %s, marcos %s" % [tag, editor.piece_ids(), editor.frames_drawer().rects]
				editor.done()
				if s.hud_offset(aspect, layout, "effects") != Vector2i(-7, 5):
					error = "%s: DONE perdió el sitio de los efectos" % tag
			else:
				var index := editor.piece_ids().find("effects")
				var drawn := hud.group_rect("effects")
				var compact: bool = case[0] == STYLE.COMPACT
				var size := Vector2i(86, 18) if compact else Vector2i(24, 152)
				if index < 0 or drawn.size != size or editor.frames_drawer().rects[index] != drawn:
					error = "%s: marco %s, dibujo %s" % [tag, editor.frames_drawer().rects, drawn]
				while editor.selected_piece_id() != "effects" and editor.selected_piece_index < index:
					editor.selected_piece_index += 1
				var down := InputEventKey.new()
				down.keycode = KEY_DOWN
				down.physical_keycode = KEY_DOWN
				down.pressed = true
				for _i in 30:
					editor.handle_input(down)
				var moved := hud.group_rect("effects")
				if moved.position.y <= drawn.position.y or editor.frames_drawer().rects[index] != moved:
					error = "%s: al mover, marco %s, dibujo %s (antes %s)" % [
							tag, editor.frames_drawer().rects[index], moved, drawn]
			editor.free()
		_restore(state)
	return true if error == "" else error


func test_con_un_personaje_sale_sin_hud_style() -> Variant:
	var error := ""
	for mobile: bool in [false, true]:
		var state := _isolate(mobile)
		UserSettings.playable_character_count = 1
		for style: int in [STYLE.CLASSIC, STYLE.COMPACT]:
			UserSettings.active().effect_hud_style = style as UserSettings.EffectHudStyle
			var lists := _hud_lists(mobile)
			for menu: String in lists:
				var ids: Array[String] = lists[menu]
				if ids.has("hud_style") or not ids.has(ROW) or ids.has(SUB) != (style == STYLE.COMPACT):
					error = "%s, estilo %d: %s" % [menu, style, ids]
		_restore(state)
	return true if error == "" else error


## Cambios que recorren los tres estilos en los dos sentidos.
const STEPS: Array = [
	[1, STYLE.COMPACT], [1, STYLE.NO_HUD], [1, STYLE.CLASSIC],
	[-1, STYLE.NO_HUD], [-1, STYLE.COMPACT], [-1, STYLE.CLASSIC],
]


static func test_options_reconstruye_la_lista() -> Variant:
	var error := ""
	for mobile: bool in [false, true]:
		var state := _isolate(mobile)
		var s := UserSettings.active()
		var opt: OptionsScreen = load("res://menus/options/options_screen.tscn").instantiate()
		opt.auto_step = false
		opt.auto_change_scene = false
		opt.setup(Vector2i(320, 240), mobile, s, TEST_CONFIG)
		opt.selected_tab = opt.visible_tab_ids().find("hud")
		opt.rebuild_tabs()
		var view := opt.touch_view()
		var row := -1
		var scrolled := 0.0
		if mobile:
			view.set_cursor(ROW)
			scrolled = view.scroll_position()
			if scrolled <= 0.0:
				error = "táctil sin desplazamiento que conservar"
		else:
			var rows := _hud_lists(false)["options"] as Array[String]
			row = rows.find(ROW)
			opt.selected_row = row
			opt.focus_in_tabs = false
		var scroll := opt.scroll_offset
		for step: Array in STEPS:
			if mobile:
				view.row_stepped.emit(ROW, step[0])
			else:
				opt.classic_view().cursor_requested.emit(step[0], 0)
			var compact: bool = step[1] == STYLE.COMPACT
			var tag := "%s estilo %d" % ["táctil" if mobile else "clásica", step[1]]
			if s.effect_hud_style != step[1]:
				error = "%s: quedó %d" % [tag, s.effect_hud_style]
			elif mobile:
				var want := minf(scrolled, view.max_scroll())
				if view.row_ids().has(SUB) != compact or view.cursor_id() != ROW \
						or not is_equal_approx(view.scroll_position(), want):
					error = "%s: filas %s, cursor %s, desplazamiento %s (%s)" % [
							tag, view.row_ids(), view.cursor_id(), view.scroll_position(), want]
			elif (opt.classic_view().find_child("Row_" + SUB, true, false) != null) != compact \
					or opt.selected_row != row or opt.scroll_offset != scroll:
				error = "%s: fila %d (%d), desplazamiento %d (%d)" % [
						tag, opt.selected_row, row, opt.scroll_offset, scroll]
		opt.free()
		_restore(state)
	return true if error == "" else error


static func test_pausa_reconstruye_la_lista() -> Variant:
	var error := ""
	for mobile: bool in [false, true]:
		var state := _isolate(mobile)
		var s := UserSettings.active()
		var menu: PauseMenu = PAUSE_HELPERS._pause_menu(VIEW, mobile)
		var panel: PauseOptionsPanel = null
		var view: OptionsTouchView = null
		var row := -1
		var scrolled := 0.0
		if mobile:
			panel = PAUSE_HELPERS._open_touch_options(menu)
			panel.touch_view().tab_selected.emit(panel.visible_tab_ids().find("hud"))
			view = panel.touch_view()
			view.set_cursor(ROW)
			scrolled = view.scroll_position()
		else:
			menu.open()
			menu.handle_input(PAUSE_HELPERS._key(KEY_DOWN))
			menu.handle_input(PAUSE_HELPERS._key(KEY_ENTER))
			panel = menu.options_panel() as PauseOptionsPanel
			row = panel.row_ids().find(ROW)
			for _i in row:
				menu.handle_input(PAUSE_HELPERS._key(KEY_DOWN))
		var scroll := panel.scroll_offset
		for step: Array in STEPS:
			if mobile:
				view.row_stepped.emit(ROW, step[0])
			else:
				menu.handle_input(PAUSE_HELPERS._key(KEY_RIGHT if step[0] > 0 else KEY_LEFT))
			var compact: bool = step[1] == STYLE.COMPACT
			var tag := "pausa %s estilo %d" % ["táctil" if mobile else "clásica", step[1]]
			if s.effect_hud_style != step[1]:
				error = "%s: quedó %d" % [tag, s.effect_hud_style]
			elif panel.row_ids().has(SUB) != compact:
				error = "%s: filas %s" % [tag, panel.row_ids()]
			elif mobile:
				var want := minf(scrolled, view.max_scroll())
				if view.cursor_id() != ROW or not is_equal_approx(view.scroll_position(), want):
					error = "%s: cursor %s, desplazamiento %s (%s)" % [
							tag, view.cursor_id(), view.scroll_position(), want]
			elif panel.selected_row != row or panel.scroll_offset != scroll \
					or not panel.option_row(ROW).visible:
				error = "%s: fila %d (%d), desplazamiento %d (%d)" % [
						tag, panel.selected_row, row, panel.scroll_offset, scroll]
		menu.free()
		GameAudio.shared().stop_all()
		_restore(state)
	return true if error == "" else error


static func test_done_con_no_hud_guarda_el_sitio_de_los_efectos() -> Variant:
	var state := _isolate()
	var s := UserSettings.active()
	var aspect := ScreenMode.aspect_for_width(VIEW.x)
	s.set_hud_offset(aspect, HudLayout.PC, "effects", Vector2i(-7, 5))
	s.effect_hud_style = STYLE.NO_HUD
	var editor := _editor(HudLayout.PC)
	editor.reset_positions()
	editor.done()
	editor.free()
	s.save_to(TEST_CONFIG)
	var loaded := UserSettings.new()
	loaded.load_from(TEST_CONFIG)
	var saved := loaded.hud_offset(aspect, HudLayout.PC, "effects")
	_restore(state)
	return true if saved == Vector2i(-7, 5) else "quedó %s" % saved


func test_cabe_en_las_dos_vistas() -> Variant:
	var error := ""
	for mobile: bool in [false, true]:
		for view: Vector2i in [VIEW, Vector2i(320, 240)]:
			var state := _isolate(mobile)
			var s := UserSettings.active()
			s.effect_hud_style = STYLE.COMPACT
			var opt: OptionsScreen = load("res://menus/options/options_screen.tscn").instantiate()
			opt.auto_step = false
			opt.auto_change_scene = false
			opt.setup(view, mobile, s, TEST_CONFIG)
			for tab_i in 2:
				opt.selected_tab = tab_i
				opt.rebuild_tabs()
				var rects := opt.all_visible_text_rects()
				for i in rects.size():
					if not Rect2(Vector2.ZERO, Vector2(view)).encloses(rects[i]):
						error = "%s móvil=%s tab=%d: fuera %s" % [view, mobile, tab_i, rects[i]]
					for j in range(i + 1, rects.size()):
						if rects[i].intersects(rects[j]):
							error = "%s móvil=%s tab=%d: %s pisa %s" % [view, mobile, tab_i, rects[i], rects[j]]
			opt.free()
			_restore(state)
	return true if error == "" else error
