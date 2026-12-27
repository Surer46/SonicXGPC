extends RefCounted
## A342: MUSIC y SFX llevan en la interfaz clásica la barra de la táctil, y al
## mantener pulsado o arrastrar el volumen cambia en vivo.

const OPTIONS := preload("res://menus/options/options_screen.tscn")
const CONFIG := "user://test_a342.cfg"
const DELAY := TouchLayout.MENU_REPEAT_DELAY_TICKS
const INTERVAL := TouchLayout.MENU_REPEAT_INTERVAL_TICKS


static func _key(code: Key, pressed := true) -> InputEventKey:
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.keycode = code
	e.pressed = pressed
	return e


static func _mouse(at: Vector2, pressed := true) -> InputEventMouseButton:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.position = at
	e.pressed = pressed
	return e


static func _bus(bus: StringName) -> float:
	var index := AudioServer.get_bus_index(bus)
	return 0.0 if AudioServer.is_bus_mute(index) else db_to_linear(AudioServer.get_bus_volume_db(index))


static func _reset() -> UserSettings:
	TouchAvailability.reset_runtime_state()
	TouchAvailability.force_mobile = false
	TouchAvailability.force_touchscreen = false
	var s := UserSettings.active()
	s.reset_to_defaults()
	s.apply_all(null)
	return s


static func _restore() -> void:
	_reset()
	TouchAvailability.force_mobile = null
	TouchAvailability.force_touchscreen = null
	DirAccess.remove_absolute(ProjectSettings.globalize_path(CONFIG))


## Una sola barra por ajuste, con los segmentos del valor.
static func _bar_error(row: UiOptionRow, volume: int) -> String:
	var want := UiBar.segments_for(volume, 0, 10)
	var bar := row.get_node_or_null("Bar") as UiBar
	if bar == null or not bar.visible or bar.value != want or row.value_text != str(volume):
		return "barra %s con volumen %d, texto %s; " % [
			"no hay" if bar == null else str(bar.value), volume, row.value_text]
	return ""


func test_opciones_clasicas() -> Variant:
	var err := ""
	for view: Vector2i in [Vector2i(320, 240), Vector2i(427, 240), Vector2i(520, 240)]:
		var s := _reset()
		var opt: OptionsScreen = OPTIONS.instantiate()
		opt.auto_step = false
		opt.auto_change_scene = false
		opt.setup(view, false, s, CONFIG)
		opt._on_classic_tab_clicked(opt.visible_tab_ids().find("game"))
		opt._on_classic_accept()
		if opt.option_row("animation").has_bar():
			err += "ANIMATION con barra; "
		for _i in opt.visible_row_ids().find("music_volume"):
			opt.handle_input(_key(KEY_DOWN))
			opt.handle_input(_key(KEY_DOWN, false))
		err += _bar_error(opt.option_row("music_volume"), 10)
		# Una pulsación, un paso; mantener, uno más cada INTERVAL.
		opt.handle_input(_key(KEY_LEFT))
		if s.music_volume != 9:
			err += "un paso: %d; " % s.music_volume
		for _i in DELAY + 2 * INTERVAL:
			opt.step()
		if s.music_volume != 6 or absf(_bus(GameAudio.BUS_MUSIC) - 0.6) > 0.01:
			err += "manteniendo: %d, suena a %.2f; " % [s.music_volume, _bus(GameAudio.BUS_MUSIC)]
		err += _bar_error(opt.option_row("music_volume"), 6)
		opt.handle_input(_key(KEY_LEFT, false))
		for _i in 60:
			opt.step()
		if s.music_volume != 6:
			err += "sigue bajando al soltar: %d; " % s.music_volume
		# La flecha con el ratón, en SFX.
		opt.handle_input(_key(KEY_DOWN))
		opt.handle_input(_key(KEY_DOWN, false))
		var arrow := opt.option_row("sfx_volume").left_arrow_hit_rect().get_center()
		opt.handle_input(_mouse(arrow))
		for _i in DELAY:
			opt.step()
		opt.handle_input(_mouse(arrow, false))
		for _i in 60:
			opt.step()
		if s.sfx_volume != 8 or absf(_bus(GameAudio.BUS_EFFECTS) - 0.8) > 0.01:
			err += "ratón: %d; " % s.sfx_volume
		# Fuera de las barras no se repite.
		var steps_up := opt.visible_row_ids().find("sfx_volume") \
				- opt.visible_row_ids().find("animation")
		for _i in steps_up:
			opt.handle_input(_key(KEY_UP))
			opt.handle_input(_key(KEY_UP, false))
		var before := s.animation
		opt.handle_input(_key(KEY_RIGHT))
		for _i in 60:
			opt.step()
		if s.animation == before:
			err += "ANIMATION se repite; "
		opt.free()
		if err != "":
			err = "%s: %s" % [view, err]
			break
	_restore()
	return true if err == "" else err


func test_pausa_clasica() -> Variant:
	var s := _reset()
	var err := ""
	for view: Vector2i in [Vector2i(320, 240), Vector2i(427, 240)]:
		s.reset_to_defaults()
		var menu := PauseMenu.new()
		menu.setup(view, s, false)
		menu.options_factory = func() -> Node2D: return PauseOptionsPanel.new()
		menu.open()
		menu._open_options()
		menu._panel.config_path = CONFIG
		var panel: PauseOptionsPanel = menu._panel
		var ids := panel._rows.map(func(r: Dictionary) -> String: return str(r["id"]))
		for id: String in ["music_volume", "sfx_volume"]:
			panel.selected_row = ids.find(id)
			panel._refresh()
			var row := panel._classic.option_row(id)
			err += _bar_error(row, 10)
			var rects := row.text_rects()
			if rects.size() != 5:
				err += "%s: %d piezas; " % [id, rects.size()]
			for i in rects.size():
				for j in range(i + 1, rects.size()):
					if rects[i].intersects(rects[j]):
						err += "%s: solape %s y %s; " % [id, rects[i], rects[j]]
		menu.handle_input(_key(KEY_LEFT))
		for _i in DELAY + INTERVAL:
			menu.step()
		if s.sfx_volume != 7 or absf(_bus(GameAudio.BUS_EFFECTS) - 0.7) > 0.01:
			err += "manteniendo: %d; " % s.sfx_volume
		err += _bar_error(panel._classic.option_row("sfx_volume"), 7)
		menu.handle_input(_key(KEY_LEFT, false))
		menu.free()
	_restore()
	return true if err == "" else err
