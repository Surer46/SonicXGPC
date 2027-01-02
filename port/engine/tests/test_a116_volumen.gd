extends RefCounted
## A116: Volumen de música (MUSIC) y efectos (SFX) en UserSettings,
## OptionsScreen y GameAudio (buses Music y Effects en vivo).
##
## Todas las pruebas usan un archivo temporal propio, restauran
## ScreenMode.config_path, UserSettings y los buses de AudioServer al terminar,
## y nunca tocan user://settings.cfg.

const TEST_CONFIG := "user://test_a116_settings.cfg"
const OPTIONS_SCENE := preload("res://menus/options/options_screen.tscn")
const WIDE := Vector2i(427, 240)
const CLASSIC := Vector2i(320, 224)
const DB_EPS := 0.01


static func _isolate() -> Dictionary:
	GameAudio.ensure_buses()
	var music_idx := AudioServer.get_bus_index(GameAudio.BUS_MUSIC)
	var sfx_idx := AudioServer.get_bus_index(GameAudio.BUS_EFFECTS)
	var s := UserSettings.active()
	var prev := {
		"config_path": ScreenMode.config_path,
		"music_volume": s.music_volume,
		"sfx_volume": s.sfx_volume,
		"music_mute": AudioServer.is_bus_mute(music_idx),
		"music_db": AudioServer.get_bus_volume_db(music_idx),
		"sfx_mute": AudioServer.is_bus_mute(sfx_idx),
		"sfx_db": AudioServer.get_bus_volume_db(sfx_idx),
	}
	ScreenMode.config_path = TEST_CONFIG
	DirAccess.remove_absolute(TEST_CONFIG)
	TouchAvailability.reset_runtime_state()
	TouchAvailability.force_mobile = false
	TouchAvailability.force_touchscreen = false
	UiInputHints.reset_runtime_state()
	s.reset_to_defaults()
	s.apply_all(null)
	return prev


static func _restore(state: Dictionary) -> void:
	DirAccess.remove_absolute(TEST_CONFIG)
	ScreenMode.config_path = str(state["config_path"])
	TouchAvailability.reset_runtime_state()
	UiInputHints.reset_runtime_state()
	var s := UserSettings.active()
	s.reset_to_defaults()
	s.music_volume = int(state["music_volume"])
	s.sfx_volume = int(state["sfx_volume"])
	s.apply_all(null)
	var music_idx := AudioServer.get_bus_index(GameAudio.BUS_MUSIC)
	var sfx_idx := AudioServer.get_bus_index(GameAudio.BUS_EFFECTS)
	if music_idx >= 0:
		AudioServer.set_bus_mute(music_idx, bool(state["music_mute"]))
		AudioServer.set_bus_volume_db(music_idx, float(state["music_db"]))
	if sfx_idx >= 0:
		AudioServer.set_bus_mute(sfx_idx, bool(state["sfx_mute"]))
		AudioServer.set_bus_volume_db(sfx_idx, float(state["sfx_db"]))


static func _key_event(key: Key, pressed := true) -> InputEventKey:
	var ev := InputEventKey.new()
	ev.physical_keycode = key
	ev.keycode = key
	ev.pressed = pressed
	return ev


static func _joy_event(btn: JoyButton, pressed := true) -> InputEventJoypadButton:
	var ev := InputEventJoypadButton.new()
	ev.button_index = btn
	ev.pressed = pressed
	return ev


static func _touch_event(pos: Vector2, pressed := true) -> InputEventScreenTouch:
	var ev := InputEventScreenTouch.new()
	ev.position = pos
	ev.pressed = pressed
	return ev


## Las filas clásicas se pulsan con el ratón: un toque cambia a la vista táctil.
static func _click(pos: Vector2) -> InputEventMouseButton:
	var ev := InputEventMouseButton.new()
	ev.position = pos
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = true
	return ev


static func _make_options(size: Vector2i, settings: UserSettings) -> OptionsScreen:
	var opt: OptionsScreen = OPTIONS_SCENE.instantiate()
	opt.auto_step = false
	opt.auto_change_scene = false
	opt.setup(size, false, settings, TEST_CONFIG)
	return opt


func test_guardar_y_cargar_volumenes() -> Variant:
	var st := _isolate()
	var s_def := UserSettings.new()
	var def_music := s_def.music_volume
	var def_sfx := s_def.sfx_volume

	s_def.music_volume = 3
	s_def.sfx_volume = 7
	var saved := s_def.save_to(TEST_CONFIG)

	var loaded := UserSettings.new()
	var ok_load := loaded.load_from(TEST_CONFIG)

	var raw_cfg := ConfigFile.new()
	raw_cfg.load(TEST_CONFIG)
	var raw_music: Variant = raw_cfg.get_value(UserSettings.SECTION_GAME, UserSettings.KEY_MUSIC_VOLUME, -1)
	var raw_sfx: Variant = raw_cfg.get_value(UserSettings.SECTION_GAME, UserSettings.KEY_SFX_VOLUME, -1)

	_restore(st)

	if def_music != 10 or def_sfx != 10:
		return "fábrica debe ser 10/10, fue %d/%d" % [def_music, def_sfx]
	if not saved or not ok_load:
		return "save=%s load=%s" % [str(saved), str(ok_load)]
	if loaded.music_volume != 3 or loaded.sfx_volume != 7:
		return "cargado incorrecto: %d/%d" % [loaded.music_volume, loaded.sfx_volume]
	if typeof(raw_music) != TYPE_INT or int(raw_music) != 3 or typeof(raw_sfx) != TYPE_INT or int(raw_sfx) != 7:
		return "cfg guardado incorrecto: %s/%s" % [str(raw_music), str(raw_sfx)]
	return true


func test_saneado_valores_fuera_de_rango_e_invalidos() -> Variant:
	var st := _isolate()
	var err := ""

	var cfg1 := ConfigFile.new()
	cfg1.set_value(UserSettings.SECTION_GAME, UserSettings.KEY_MUSIC_VOLUME, -5)
	cfg1.set_value(UserSettings.SECTION_GAME, UserSettings.KEY_SFX_VOLUME, 15)
	cfg1.save(TEST_CONFIG)
	var s1 := UserSettings.new()
	s1.load_from(TEST_CONFIG)
	if s1.music_volume != 0 or s1.sfx_volume != 10:
		err = "clamp load -5/15 falló: %d/%d" % [s1.music_volume, s1.sfx_volume]

	if err == "":
		var cfg2 := ConfigFile.new()
		cfg2.set_value(UserSettings.SECTION_GAME, UserSettings.KEY_MUSIC_VOLUME, 99)
		cfg2.set_value(UserSettings.SECTION_GAME, UserSettings.KEY_SFX_VOLUME, -1)
		cfg2.save(TEST_CONFIG)
		var s2 := UserSettings.new()
		s2.load_from(TEST_CONFIG)
		if s2.music_volume != 10 or s2.sfx_volume != 0:
			err = "clamp load 99/-1 falló: %d/%d" % [s2.music_volume, s2.sfx_volume]

	if err == "":
		var cfg3 := ConfigFile.new()
		cfg3.set_value(UserSettings.SECTION_GAME, UserSettings.KEY_MUSIC_VOLUME, "alto")
		cfg3.set_value(UserSettings.SECTION_GAME, UserSettings.KEY_SFX_VOLUME, 5.5)
		cfg3.save(TEST_CONFIG)
		var s3 := UserSettings.new()
		s3.load_from(TEST_CONFIG)
		if s3.music_volume != 10 or s3.sfx_volume != 10:
			err = "tipos inválidos no conservaron fábrica: %d/%d" % [s3.music_volume, s3.sfx_volume]

	if err == "":
		var cfg4 := ConfigFile.new()
		cfg4.set_value(UserSettings.SECTION_GAME, UserSettings.KEY_MUSIC_VOLUME, true)
		cfg4.set_value(UserSettings.SECTION_GAME, UserSettings.KEY_SFX_VOLUME, false)
		cfg4.save(TEST_CONFIG)
		var s4 := UserSettings.new()
		s4.load_from(TEST_CONFIG)
		if s4.music_volume != 10 or s4.sfx_volume != 10:
			err = "bool inválido no conservó fábrica: %d/%d" % [s4.music_volume, s4.sfx_volume]

	if err == "":
		var s_save := UserSettings.new()
		s_save.music_volume = -4
		s_save.sfx_volume = 42
		s_save.save_to(TEST_CONFIG)
		var raw_cfg := ConfigFile.new()
		raw_cfg.load(TEST_CONFIG)
		var saved_m := int(raw_cfg.get_value(UserSettings.SECTION_GAME, UserSettings.KEY_MUSIC_VOLUME, -99))
		var saved_s := int(raw_cfg.get_value(UserSettings.SECTION_GAME, UserSettings.KEY_SFX_VOLUME, -99))
		if saved_m != 0 or saved_s != 10:
			err = "save_to no saneó valores: %d/%d" % [saved_m, saved_s]

	_restore(st)
	return true if err == "" else err


func test_buses_con_0_5_y_10_y_aplicacion_en_vivo() -> Variant:
	var st := _isolate()
	var ga := GameAudio.shared()
	var music_idx := AudioServer.get_bus_index(GameAudio.BUS_MUSIC)
	var sfx_idx := AudioServer.get_bus_index(GameAudio.BUS_EFFECTS)
	var s := UserSettings.active()
	var err := ""

	if ga.music_player() == null or ga.music_player().bus != GameAudio.BUS_MUSIC:
		err = "reproductor de música no usa bus Music"
	if err == "":
		for ep in ga.effect_players():
			if ep.bus != GameAudio.BUS_EFFECTS:
				err = "reproductor de efectos no usa bus Effects"
				break

	if err == "":
		# Nivel 10: sin mute, 0 dB.
		s.music_volume = 10
		s.sfx_volume = 10
		s.apply_all(null)
		if AudioServer.is_bus_mute(music_idx) or absf(AudioServer.get_bus_volume_db(music_idx) - 0.0) > DB_EPS:
			err = "bus Music en 10 incorrecto: mute=%s db=%.3f" % [
				str(AudioServer.is_bus_mute(music_idx)), AudioServer.get_bus_volume_db(music_idx)
			]
		elif AudioServer.is_bus_mute(sfx_idx) or absf(AudioServer.get_bus_volume_db(sfx_idx) - 0.0) > DB_EPS:
			err = "bus Effects en 10 incorrecto: mute=%s db=%.3f" % [
				str(AudioServer.is_bus_mute(sfx_idx)), AudioServer.get_bus_volume_db(sfx_idx)
			]

	if err == "":
		# Nivel 5 en vivo en Music y 0 en Effects.
		var expected_5 := linear_to_db(0.5)
		s.music_volume = 5
		s.sfx_volume = 0
		s.apply_all(null)
		if AudioServer.is_bus_mute(music_idx) or absf(AudioServer.get_bus_volume_db(music_idx) - expected_5) > DB_EPS:
			err = "bus Music en 5 incorrecto: mute=%s db=%.3f esperado=%.3f" % [
				str(AudioServer.is_bus_mute(music_idx)), AudioServer.get_bus_volume_db(music_idx), expected_5
			]
		elif not AudioServer.is_bus_mute(sfx_idx):
			err = "bus Effects en 0 no quedó en mute"

	if err == "":
		# Invertir en vivo: 0 en Music y 5 en Effects.
		var expected_5 := linear_to_db(0.5)
		s.music_volume = 0
		s.sfx_volume = 5
		s.apply_all(null)
		if not AudioServer.is_bus_mute(music_idx):
			err = "bus Music en 0 no quedó en mute"
		elif AudioServer.is_bus_mute(sfx_idx) or absf(AudioServer.get_bus_volume_db(sfx_idx) - expected_5) > DB_EPS:
			err = "bus Effects en 5 incorrecto: mute=%s db=%.3f esperado=%.3f" % [
				str(AudioServer.is_bus_mute(sfx_idx)), AudioServer.get_bus_volume_db(sfx_idx), expected_5
			]

	if err == "":
		# Volver a 10 en vivo quita mute y devuelve a 0 dB.
		s.music_volume = 10
		s.sfx_volume = 10
		s.apply_all(null)
		if AudioServer.is_bus_mute(music_idx) or absf(AudioServer.get_bus_volume_db(music_idx)) > DB_EPS:
			err = "bus Music no volvió a 0 dB sin mute"
		elif AudioServer.is_bus_mute(sfx_idx) or absf(AudioServer.get_bus_volume_db(sfx_idx)) > DB_EPS:
			err = "bus Effects no volvió a 0 dB sin mute"

	_restore(st)
	return true if err == "" else err


func test_opciones_music_y_sfx_en_vivo_teclado_y_toque() -> Variant:
	var st := _isolate()
	GameAudio.shared()
	var music_idx := AudioServer.get_bus_index(GameAudio.BUS_MUSIC)
	var sfx_idx := AudioServer.get_bus_index(GameAudio.BUS_EFFECTS)
	var s := UserSettings.active()
	var err := ""

	for view in [WIDE, CLASSIC]:
		TouchAvailability.reset_runtime_state()
		TouchAvailability.force_mobile = false
		TouchAvailability.force_touchscreen = false
		s.reset_to_defaults()
		s.apply_all(null)
		var bounds := Rect2(Vector2.ZERO, Vector2(view))
		var opt := _make_options(view, s)
		for _t in opt.visible_tab_ids().size():
			if opt.visible_tab_ids()[opt.selected_tab] == "game":
				break
			opt.handle_input(_joy_event(JOY_BUTTON_RIGHT_SHOULDER, true))

		var rows := opt.visible_row_ids()
		if rows != ["super_stars", "super_cancel", "tails_flight_cancel", "animation", "camera",
				"background_style", "sprite_style", "jump_style", "music_volume", "sfx_volume"]:
			err = "filas GAME inesperadas en %s: %s" % [str(view), str(rows)]
			opt.free()
			break

		var m_row := opt.option_row("music_volume")
		var s_row := opt.option_row("sfx_volume")
		if m_row == null or m_row.label != "MUSIC" or m_row.value_text != "10":
			err = "fila MUSIC inválida en %s" % str(view)
			opt.free()
			break
		if s_row == null or s_row.label != "SFX" or s_row.value_text != "10":
			err = "fila SFX inválida en %s" % str(view)
			opt.free()
			break

		# Bajar a MUSIC buscando su fila por nombre.
		for _i in rows.find("music_volume"):
			opt.handle_input(_key_event(KEY_DOWN, true))

		# Comprobar solapes/cortes con flechas visibles.
		var rects := opt.all_visible_text_rects()
		for i in rects.size():
			if not bounds.encloses(rects[i]):
				err = "rect %d se sale en GAME %s" % [i, str(view)]
				break
			for j in range(i + 1, rects.size()):
				if rects[i].intersects(rects[j]):
					err = "solape en GAME %s entre %s y %s" % [str(view), str(rects[i]), str(rects[j])]
					break
			if err != "":
				break
		if err != "":
			opt.free()
			break

		# Derecha desde 10 se queda en 10: no da la vuelta.
		opt.handle_input(_key_event(KEY_RIGHT, true))
		if s.music_volume != 10 or m_row.value_text != "10" or AudioServer.is_bus_mute(music_idx):
			err = "MUSIC derecha desde 10 falló en %s: val=%d txt=%s mute=%s" % [
				str(view), s.music_volume, m_row.value_text, str(AudioServer.is_bus_mute(music_idx))
			]
			opt.free()
			break

		# Confirmar desde 10 sí vuelve a 0 y mutea el bus al momento.
		opt.handle_input(_key_event(KEY_ENTER, true))
		if s.music_volume != 0 or m_row.value_text != "0" or not AudioServer.is_bus_mute(music_idx):
			err = "MUSIC Enter desde 10 falló en %s: val=%d txt=%s mute=%s" % [
				str(view), s.music_volume, m_row.value_text, str(AudioServer.is_bus_mute(music_idx))
			]
			opt.free()
			break

		# Izquierda desde 0 se queda en 0; derecha sube hasta 10 y quita el mute.
		opt.handle_input(_key_event(KEY_LEFT, true))
		var stayed := s.music_volume
		for _i in 11:
			opt.handle_input(_key_event(KEY_RIGHT, true))
		if stayed != 0 or s.music_volume != 10 or m_row.value_text != "10" or AudioServer.is_bus_mute(music_idx):
			err = "MUSIC izquierda en 0 / subida a 10 falló en %s: quieto=%d val=%d" % [
				str(view), stayed, s.music_volume
			]
			opt.free()
			break

		# Toque en flecha izquierda de MUSIC 5 veces -> 5.
		for _i in 5:
			m_row = opt.option_row("music_volume")
			opt.handle_input(_click(m_row.left_arrow_hit_rect().get_center()))
		m_row = opt.option_row("music_volume")
		if s.music_volume != 5 or m_row.value_text != "5" or absf(AudioServer.get_bus_volume_db(music_idx) - linear_to_db(0.5)) > DB_EPS:
			err = "MUSIC toque < 5 veces falló en %s: val=%d db=%.3f" % [
				str(view), s.music_volume, AudioServer.get_bus_volume_db(music_idx)
			]
			opt.free()
			break

		# Toque en fila SFX -> selecciona y envuelve 10 -> 0.
		s_row = opt.option_row("sfx_volume")
		opt.handle_input(_click(s_row.row_hit_rect().get_center()))
		s_row = opt.option_row("sfx_volume")
		if s.sfx_volume != 0 or s_row.value_text != "0" or not AudioServer.is_bus_mute(sfx_idx):
			err = "SFX toque fila falló en %s: val=%d txt=%s mute=%s" % [
				str(view), s.sfx_volume, s_row.value_text, str(AudioServer.is_bus_mute(sfx_idx))
			]
			opt.free()
			break

		# Comprobar que también se guardó en settings.cfg temporal.
		var saved_check := UserSettings.new()
		saved_check.load_from(TEST_CONFIG)
		if saved_check.music_volume != 5 or saved_check.sfx_volume != 0:
			err = "opciones no guardaron MUSIC=5/SFX=0 en cfg en %s: %d/%d" % [
				str(view), saved_check.music_volume, saved_check.sfx_volume
			]
			opt.free()
			break

		opt.free()

	_restore(st)
	return true if err == "" else err
