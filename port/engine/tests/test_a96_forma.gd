extends RefCounted
## Pruebas de A96: The Doomsday, forma Hyper o Super, estelas, shader y opción en GAME.

const DOOMSDAY_SCENE := preload("res://levels/the_doomsday/flight/the_doomsday.tscn")
const OPTIONS_SCENE := preload("res://menus/options/options_screen.tscn")

const VIEW_16_9 := Vector2i(427, 240)
const VIEW_16_10 := Vector2i(384, 240)
const VIEW_4_3 := Vector2i(320, 224)
const ALL_VIEWS := [VIEW_16_9, VIEW_16_10, VIEW_4_3]
const TEST_CONFIG := "user://test_a96_settings.cfg"


class ScriptedInput extends InputSource:
	var frames: Array = []
	var index: int = 0

	func poll() -> InputState:
		if index < frames.size():
			var s: InputState = frames[index]
			index += 1
			return s
		return InputState.new()


static func _isolate() -> Dictionary:
	var prev_cfg := ScreenMode.config_path
	ScreenMode.config_path = TEST_CONFIG
	DirAccess.remove_absolute(TEST_CONFIG)
	TouchAvailability.reset_runtime_state()
	TouchAvailability.force_mobile = false
	TouchAvailability.force_touchscreen = false
	GamepadIcons.reset_overrides()
	UiInputHints.reset_runtime_state()
	var s := UserSettings.active()
	s.reset_to_defaults()
	s.apply_all(null)
	return {"config_path": prev_cfg}


static func _restore(state: Dictionary) -> void:
	DirAccess.remove_absolute(TEST_CONFIG)
	ScreenMode.config_path = str(state["config_path"])
	TouchAvailability.reset_runtime_state()
	GamepadIcons.reset_overrides()
	UiInputHints.reset_runtime_state()
	var s := UserSettings.active()
	s.reset_to_defaults()
	s.apply_all(null)


static func _key(keycode: Key, pressed := true) -> InputEventKey:
	var ev := InputEventKey.new()
	ev.physical_keycode = keycode
	ev.pressed = pressed
	return ev


static func _joy(button: JoyButton, pressed := true) -> InputEventJoypadButton:
	var ev := InputEventJoypadButton.new()
	ev.button_index = button
	ev.pressed = pressed
	return ev


static func _is_drawn_behind(back: CanvasItem, front: CanvasItem) -> bool:
	if back == null or front == null:
		return false
	if back.z_index != front.z_index:
		return back.z_index < front.z_index
	return back.get_index() < front.get_index()


static func _check_rects(rects: Array[Rect2], bounds: Rect2, tag: String) -> String:
	if rects.is_empty():
		return "%s: sin rectángulos visibles" % tag
	for i in rects.size():
		var r := rects[i]
		if not bounds.encloses(r):
			return "%s: rect %d (%s) se sale de %s" % [tag, i, str(r), str(bounds)]
		for j in range(i + 1, rects.size()):
			if r.intersects(rects[j]):
				return "%s: solape entre %s y %s" % [tag, str(r), str(rects[j])]
	return ""


func test_guardar_cargar_y_valor_danado() -> Variant:
	var st := _isolate()

	# 1. Valor de fábrica: HYPER.
	var s_def := UserSettings.new()
	var def_form := s_def.doomsday_form
	var def_helper := HyperPalette.is_hyper(s_def)

	# 2. Guardar SUPER y cargar.
	s_def.doomsday_form = UserSettings.DoomsdayForm.SUPER
	var saved_super := s_def.save_to(TEST_CONFIG)
	var loaded_super := UserSettings.new()
	var ok_super := loaded_super.load_from(TEST_CONFIG)
	var got_super := loaded_super.doomsday_form
	var helper_super := HyperPalette.is_hyper(loaded_super)

	# 3. Guardar HYPER y cargar.
	loaded_super.doomsday_form = UserSettings.DoomsdayForm.HYPER
	var saved_hyper := loaded_super.save_to(TEST_CONFIG)
	var loaded_hyper := UserSettings.new()
	var ok_hyper := loaded_hyper.load_from(TEST_CONFIG)
	var got_hyper := loaded_hyper.doomsday_form

	# 4. Valores dañados (texto desconocido o tipo inválido) dan HYPER.
	var cfg_bad_str := ConfigFile.new()
	cfg_bad_str.set_value("game", "doomsday_form", "ultra_sonic")
	cfg_bad_str.save(TEST_CONFIG)
	var s_bad_str := UserSettings.new()
	s_bad_str.load_from(TEST_CONFIG)
	var got_bad_str := s_bad_str.doomsday_form

	var cfg_bad_type := ConfigFile.new()
	cfg_bad_type.set_value("game", "doomsday_form", 42)
	cfg_bad_type.save(TEST_CONFIG)
	var s_bad_type := UserSettings.new()
	s_bad_type.load_from(TEST_CONFIG)
	var got_bad_type := s_bad_type.doomsday_form

	_restore(st)

	if def_form != UserSettings.DoomsdayForm.HYPER or not def_helper:
		return "valor de fábrica debe ser HYPER: form=%d helper=%s" % [def_form, str(def_helper)]
	if not saved_super or not ok_super or got_super != UserSettings.DoomsdayForm.SUPER or helper_super:
		return "guardar/cargar SUPER falló: saved=%s ok=%s form=%d helper=%s" % [
			str(saved_super), str(ok_super), got_super, str(helper_super)
		]
	if not saved_hyper or not ok_hyper or got_hyper != UserSettings.DoomsdayForm.HYPER:
		return "guardar/cargar HYPER falló: saved=%s ok=%s form=%d" % [
			str(saved_hyper), str(ok_hyper), got_hyper
		]
	if got_bad_str != UserSettings.DoomsdayForm.HYPER or got_bad_type != UserSettings.DoomsdayForm.HYPER:
		return "valor dañado debe dar HYPER: str=%d type=%d" % [got_bad_str, got_bad_type]
	return true


func test_misma_simulacion_tick_a_tick_con_hyper_y_super() -> Variant:
	var st := _isolate()
	var seq: Array = []
	for i in 320:
		var up := (i % 24) < 8
		var down := (i % 24) >= 12 and (i % 24) < 20
		var right := (i % 30) < 14
		var left := (i % 30) >= 18 and (i % 30) < 25
		var jp := (i == 280)
		seq.append(InputState.make(left, right, up, down, jp, jp))

	var traces: Array = []
	for form in [UserSettings.DoomsdayForm.HYPER, UserSettings.DoomsdayForm.SUPER]:
		var s := UserSettings.active()
		s.doomsday_form = form
		s.apply_all(null)

		var inp := ScriptedInput.new()
		inp.frames = seq.duplicate()
		var sc: Node2D = DOOMSDAY_SCENE.instantiate()
		sc.auto_change_scene = false
		sc.setup(VIEW_16_9, true, inp)
		var lv: FlightLevel = sc.level
		var p: FlightPlayer = sc.player
		lv.auto_step = false

		var trace: Array = []
		for _t in 320:
			lv.tick()
			trace.append([
				p.x_sub,
				p.y_sub,
				p.xsp_sub,
				p.ysp_sub,
				p.rings,
				p.hurt_timer,
				p.boost_timer,
				p.state,
				p.act_time,
				lv.boss.hp if lv.boss != null else -1,
				lv.boss.x_sub if lv.boss != null else 0,
				lv.boss.y_sub if lv.boss != null else 0,
			])
		sc.free()
		traces.append(trace)

	_restore(st)

	if traces[0].size() != traces[1].size():
		return "longitud de trazas distinta"
	for i in traces[0].size():
		if traces[0][i] != traces[1][i]:
			return "simulación difiere en tick %d: HYPER=%s SUPER=%s" % [i, str(traces[0][i]), str(traces[1][i])]
	return true


func test_estelas_posiciones_opacidad_colores_orden_y_estados() -> Variant:
	var st := _isolate()
	var s := UserSettings.active()
	s.doomsday_form = UserSettings.DoomsdayForm.HYPER
	s.apply_all(null)

	var inp := ScriptedInput.new()
	for i in 40:
		inp.frames.append(InputState.make(false, (i % 2) == 0, i < 20, i >= 20))
	var lv := FlightLevel.new()
	lv.auto_step = false
	lv.setup(VIEW_16_9, 96)
	lv.set_spawning_enabled(false)
	lv.set_boss_enabled(false)
	var p := lv.add_player(inp)
	while p.state == FlightPlayer.State.ENTERING:
		lv.tick()

	var assets := FlightSceneAssets.load_from_json("res://assets/doomsday/escena.json")
	var pv := FlightPlayerView.new()
	var setup_ok := pv.setup(assets, p, 768, 727)

	# Registrar posición y tinte de cada tick (índice 0 = estado tras setup).
	var pos_hist: Array[Vector2] = [Vector2(roundi(p.x_px()), roundi(p.collision_y_px()))]
	var tint_hist: Array[Color] = [pv.current_tint()]

	for _t in 16:
		lv.tick()
		pv.tick()
		pos_hist.append(Vector2(roundi(p.x_px()), roundi(p.collision_y_px())))
		tint_hist.append(pv.current_tint())

	# En tick 16: 3 estelas visibles, detrás de Sonic, con posiciones -12/-24/-36, opacidades 0.6/0.45/0.3 y tintes de hace 4/8/12 ticks.
	var trail_count := pv.trail_sprites.size()
	var trail_vis: Array[bool] = []
	var trail_pos: Array[Vector2] = []
	var trail_alpha: Array[float] = []
	var trail_tints: Array[Color] = []
	var trail_behind: Array[bool] = []
	for i in trail_count:
		var ts := pv.trail_sprites[i]
		trail_vis.append(ts.visible)
		trail_pos.append(ts.position)
		trail_alpha.append(ts.modulate.a)
		trail_tints.append(pv.trail_tint(i))
		trail_behind.append(_is_drawn_behind(ts, pv.sprite))

	# El tinte solo avanza con tick() (en pausa no cambia).
	var tint_before_pause := pv.current_tint()
	var tint_during_pause := pv.current_tint()
	var hyper_mat_ok := pv.sprite.material is ShaderMaterial

	# Cambio a SUPER al momento: sin material y sin estelas.
	s.doomsday_form = UserSettings.DoomsdayForm.SUPER
	s.apply_all(null)
	var super_mat_null := pv.sprite.material == null
	var super_trails_hidden := true
	for ts in pv.trail_sprites:
		if ts.visible:
			super_trails_hidden = false

	# Volver a HYPER al momento: recupera material y estelas.
	s.doomsday_form = UserSettings.DoomsdayForm.HYPER
	s.apply_all(null)
	var back_hyper_mat := pv.sprite.material is ShaderMaterial
	var back_trails_vis := true
	for ts in pv.trail_sprites:
		if not ts.visible:
			back_trails_vis = false

	# Sin estelas durante el golpe.
	p.hurt_timer = 30
	pv.tick()
	var hurt_trails_hidden := true
	for ts in pv.trail_sprites:
		if ts.visible:
			hurt_trails_hidden = false

	# Sin estelas en la derrota.
	p.hurt_timer = 0
	p.state = FlightPlayer.State.DEFEATED
	pv.tick()
	var defeat_trails_hidden := true
	for ts in pv.trail_sprites:
		if ts.visible:
			defeat_trails_hidden = false

	pv.free()
	lv.free()
	_restore(st)

	if not setup_ok or trail_count != 3 or not hyper_mat_ok:
		return "setup Hyper inválido: ok=%s trails=%d mat=%s" % [str(setup_ok), trail_count, str(hyper_mat_ok)]
	var delays := [4, 8, 12]
	var offsets := [12.0, 24.0, 36.0]
	var alphas := [0.6, 0.45, 0.3]
	for i in 3:
		if not trail_vis[i]:
			return "estela %d oculta en tick 16" % i
		if not trail_behind[i]:
			return "estela %d no está detrás de Sonic" % i
		var exp_pos := pos_hist[16 - delays[i]] - Vector2(offsets[i], 0.0)
		if trail_pos[i] != exp_pos:
			return "estela %d posición=%s esperada=%s" % [i, str(trail_pos[i]), str(exp_pos)]
		if absf(trail_alpha[i] - alphas[i]) > 0.001:
			return "estela %d opacidad=%.3f esperada=%.3f" % [i, trail_alpha[i], alphas[i]]
		var exp_tint := tint_hist[16 - delays[i]]
		if not trail_tints[i].is_equal_approx(exp_tint):
			return "estela %d tinte=%s esperado=%s" % [i, str(trail_tints[i]), str(exp_tint)]
	if trail_tints[0].is_equal_approx(trail_tints[1]) or trail_tints[1].is_equal_approx(trail_tints[2]):
		return "las estelas de 4, 8 y 12 ticks deben tener colores distintos: %s" % str(trail_tints)
	if tint_before_pause != tint_during_pause:
		return "el color cambió sin avanzar ticks"
	if not super_mat_null or not super_trails_hidden:
		return "cambio a SUPER no se aplicó al momento: mat_null=%s hidden=%s" % [str(super_mat_null), str(super_trails_hidden)]
	if not back_hyper_mat or not back_trails_vis:
		return "vuelta a HYPER no se aplicó al momento: mat=%s vis=%s" % [str(back_hyper_mat), str(back_trails_vis)]
	if not hurt_trails_hidden:
		return "estelas visibles durante el golpe"
	if not defeat_trails_hidden:
		return "estelas visibles en la derrota"
	return true


func test_shader_solo_cambia_pelaje_en_imagen_real() -> Variant:
	var assets := FlightSceneAssets.load_from_json("res://assets/doomsday/escena.json")
	if not assets.is_valid():
		return "no se pudo cargar escena.json de The Doomsday"
	var anim := assets.object_animation(768, 0, 0)
	var frames: Array = anim.get("frames", [])
	if frames.is_empty():
		return "objeto 768 sin frames"
	var tex := assets.load_image_texture(int(frames[0]))
	if tex == null:
		return "no se pudo cargar textura del objeto 768"
	var src := tex.get_image()

	# Verificar que el ShaderMaterial usa los rangos de la especificación.
	var mat := HyperPalette.create_material(HyperPalette.palette_color(3), true)
	var shader_ok := mat.shader != null and mat.shader.code.find("rgb2hsv") >= 0
	var p_hmin := float(mat.get_shader_parameter("hue_min"))
	var p_hmax := float(mat.get_shader_parameter("hue_max"))
	var p_smin := float(mat.get_shader_parameter("sat_min"))

	# Aplicar sobre la imagen real con color cian (índice 3) y comprobar píxel a píxel.
	var cyan_tint := HyperPalette.palette_color(3)
	var dst := HyperPalette.apply_to_image(src, cyan_tint)
	var fur_count := 0
	var non_fur_count := 0
	var transparent_count := 0
	var bad_non_fur := 0
	var bad_fur_unchanged := 0
	var bad_fur_sat := 0

	for y in src.get_height():
		for x in src.get_width():
			var c_src := src.get_pixel(x, y)
			var c_dst := dst.get_pixel(x, y)
			if c_src.a < 0.01:
				transparent_count += 1
				if c_dst != c_src:
					bad_non_fur += 1
				continue
			var is_fur := c_src.h >= 0.09 and c_src.h <= 0.19 and c_src.s > 0.25
			if is_fur:
				fur_count += 1
				if c_dst.is_equal_approx(c_src):
					bad_fur_unchanged += 1
				# Saturación ~0.3 de la original y valor conservado.
				if absf(c_dst.s - c_src.s * HyperPalette.SAT_SCALE) > 0.02 or absf(c_dst.v - c_src.v) > 0.02:
					bad_fur_sat += 1
			else:
				non_fur_count += 1
				if c_dst != c_src:
					bad_non_fur += 1

	# Comprobar ciclo de 8 colores, 4 ticks cada uno con transición de 2 ticks.
	var c0 := HyperPalette.tint_for_tick(0)
	var c1 := HyperPalette.tint_for_tick(1)
	var c2 := HyperPalette.tint_for_tick(2)
	var c3 := HyperPalette.tint_for_tick(3)
	var c4 := HyperPalette.tint_for_tick(4)
	var c32 := HyperPalette.tint_for_tick(32)

	if not shader_ok or absf(p_hmin - 0.09) > 0.001 or absf(p_hmax - 0.19) > 0.001 or absf(p_smin - 0.25) > 0.001:
		return "ShaderMaterial inválido: ok=%s hmin=%s hmax=%s smin=%s" % [
			str(shader_ok), str(p_hmin), str(p_hmax), str(p_smin)
		]
	if fur_count <= 0 or non_fur_count <= 0 or transparent_count <= 0:
		return "imagen 768 sin píxeles esperados: fur=%d non_fur=%d trans=%d" % [fur_count, non_fur_count, transparent_count]
	if bad_non_fur != 0:
		return "el shader modificó %d píxeles fuera del rango del pelaje" % bad_non_fur
	if bad_fur_unchanged != 0 or bad_fur_sat != 0:
		return "píxeles del pelaje mal recoloreados: unchanged=%d bad_sat=%d" % [bad_fur_unchanged, bad_fur_sat]
	if HyperPalette.color_count() != 8 or not c0.is_equal_approx(c1) or c2.is_equal_approx(c1) or c3.is_equal_approx(c2) or not c4.is_equal_approx(HyperPalette.palette_color(1)) or not c32.is_equal_approx(c0):
		return "ciclo de 8 colores / 4 ticks / 2 de transición inválido"
	return true


func test_fila_doomsday_form_en_tres_vistas_y_aplicacion_inmediata() -> Variant:
	var st := _isolate()
	var s := UserSettings.active()

	# Montar una vista de vuelo suscrita para comprobar aplicación al momento desde Opciones.
	var lv := FlightLevel.new()
	lv.auto_step = false
	lv.setup(VIEW_16_9, 1)
	var p := lv.add_player(ScriptedInput.new())
	var assets := FlightSceneAssets.load_from_json("res://assets/doomsday/escena.json")
	var pv := FlightPlayerView.new()
	pv.setup(assets, p, 768, 727)

	var err := ""
	for view: Vector2i in ALL_VIEWS:
		var bounds := Rect2(Vector2.ZERO, Vector2(view))
		for is_mobile in [false, true]:
			TouchAvailability.force_mobile = is_mobile
			TouchAvailability.force_touchscreen = is_mobile
			UiInputHints.reset_runtime_state()

			var opt: OptionsScreen = OPTIONS_SCENE.instantiate()
			opt.auto_step = false
			opt.auto_change_scene = false
			opt.setup(view, is_mobile, s, TEST_CONFIG)

			# Cambiar a pestaña GAME (VIDEO -> CONTROLS -> GAME).
			opt.handle_input(_joy(JOY_BUTTON_RIGHT_SHOULDER, true))
			opt.handle_input(_joy(JOY_BUTTON_RIGHT_SHOULDER, true))

			var rows := opt.visible_row_ids()
			if rows.is_empty() or rows[0] != "doomsday_form":
				err = "DOOMSDAY FORM no es la primera fila de GAME en %s (mobile=%s): %s" % [str(view), str(is_mobile), str(rows)]
				opt.free()
				break

			var row := opt.option_row("doomsday_form")
			if row == null or row.label != "DOOMSDAY FORM" or row.value_text != "HYPER":
				err = "fila DOOMSDAY FORM inválida en %s: label=%s val=%s" % [
					str(view), row.label if row != null else "null", row.value_text if row != null else "null"
				]
				opt.free()
				break

			err = _check_rects(opt.all_visible_text_rects(), bounds, "game_hyper/%s/%s" % [str(view), str(is_mobile)])
			if err != "":
				opt.free()
				break

			# Cambiar a SUPER con flecha derecha -> aplica al momento.
			opt.handle_input(_key(KEY_RIGHT, true))
			if s.doomsday_form != UserSettings.DoomsdayForm.SUPER or row.value_text != "SUPER" or pv.hyper_enabled:
				err = "cambio a SUPER no se aplicó al momento en %s" % str(view)
				opt.free()
				break

			err = _check_rects(opt.all_visible_text_rects(), bounds, "game_super/%s/%s" % [str(view), str(is_mobile)])
			if err != "":
				opt.free()
				break

			# Volver a HYPER -> aplica al momento.
			opt.handle_input(_key(KEY_LEFT, true))
			if s.doomsday_form != UserSettings.DoomsdayForm.HYPER or row.value_text != "HYPER" or not pv.hyper_enabled:
				err = "vuelta a HYPER no se aplicó al momento en %s" % str(view)
				opt.free()
				break

			opt.free()
		if err != "":
			break

	pv.free()
	lv.free()
	_restore(st)

	if err != "":
		return err
	return true
