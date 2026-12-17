extends RefCounted
## A84b: vista 16:10 (384x240), escalado FILL por defecto, fitted_size,
## detección de aspecto por pantalla, parallax 16:10, ciclo en Opciones,
## centrado en título y guardado de desplazamientos táctiles/HUD en 16:10.

const TEST_CONFIG := "user://test_a84_settings.cfg"
const LEVEL_SCENE := preload("res://engine/simulation/level/level.tscn")
const PARALLAX_SCRIPT := preload("res://engine/presentation/level/level_parallax.gd")
const TITLE_SCENE := preload("res://menus/title/title_screen.tscn")
const OPTIONS_SCENE := preload("res://menus/options/options_screen.tscn")
const C = preload("res://engine/physics_constants.gd")
const H := preload("res://engine/tests/helpers.gd")

const LAYOUT_1 := "res://assets/final_fall/layout/act1.json"
const LAYOUT_2 := "res://assets/final_fall/layout/act2.json"

const VIEW_16_9 := Vector2i(427, 240)
const VIEW_16_10 := Vector2i(384, 240)
const VIEW_4_3 := Vector2i(320, 224)


static func _isolate() -> Dictionary:
	var prev_cfg := ScreenMode.config_path
	var prev_screen := ScreenMode.screen_size_override
	var prev_chars := UserSettings.playable_character_count
	ScreenMode.config_path = TEST_CONFIG
	ScreenMode.screen_size_override = Vector2i.ZERO
	DirAccess.remove_absolute(TEST_CONFIG)
	UserSettings.playable_character_count = UserSettings.PLAYABLE_CHARACTER_COUNT
	TouchAvailability.reset_runtime_state()
	TouchAvailability.force_mobile = false
	TouchAvailability.force_touchscreen = false
	OptionsControlsTab.joy_name_override = null
	var s := UserSettings.active()
	s.reset_to_defaults()
	s.apply_all(null)
	return {"config_path": prev_cfg, "screen": prev_screen, "chars": prev_chars}


static func _restore(state: Dictionary) -> void:
	DirAccess.remove_absolute(TEST_CONFIG)
	ScreenMode.config_path = str(state["config_path"])
	ScreenMode.screen_size_override = state["screen"]
	UserSettings.playable_character_count = int(state["chars"])
	TouchAvailability.reset_runtime_state()
	OptionsControlsTab.joy_name_override = null
	MenuRoutes.consume_title_menu_request()
	var s := UserSettings.active()
	s.reset_to_defaults()
	s.apply_all(null)


static func _key(key: Key, pressed := true) -> InputEventKey:
	var ev := InputEventKey.new()
	ev.physical_keycode = key
	ev.keycode = key
	ev.pressed = pressed
	return ev


static func _joy(btn: JoyButton, pressed := true) -> InputEventJoypadButton:
	var ev := InputEventJoypadButton.new()
	ev.button_index = btn
	ev.pressed = pressed
	return ev


static func _touch(pos: Vector2, pressed := true) -> InputEventScreenTouch:
	var ev := InputEventScreenTouch.new()
	ev.position = pos
	ev.pressed = pressed
	return ev


static func _sprite_rect(sp: Sprite2D) -> Rect2:
	var sz := sp.region_rect.size if sp.region_enabled else sp.texture.get_size()
	return Rect2(sp.position, sz)


static func _text_rect(ut: UiText) -> Rect2:
	return Rect2(
		ut.position + Vector2(ut.align_offset_x(), 0),
		Vector2(UiText.text_width(ut.text), UiStyle.glyph_height() + 2 * UiStyle.TEXT_BOX_PAD)
	)


static func _covers_horizontal(sprites: Array[Sprite2D], view_width: int) -> bool:
	var intervals: Array[Vector2i] = []
	for sp in sprites:
		if sp == null or sp.texture == null:
			return false
		var w := int(sp.region_rect.size.x) if sp.region_enabled else int(sp.texture.get_width())
		var x0 := int(roundf(sp.position.x))
		intervals.append(Vector2i(x0, x0 + w))
	intervals.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.x < b.x)
	var covered := 0
	for iv in intervals:
		if iv.x > covered:
			return false
		if iv.y > covered:
			covered = iv.y
		if covered >= view_width:
			return true
	return covered >= view_width


static func _check_option_rects(opt: OptionsScreen, bounds: Rect2, tag: String) -> String:
	var rects := opt.all_visible_text_rects()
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


func test_fitted_size_tres_vistas_y_dos_escalados() -> Variant:
	if int(ScreenMode.Aspect.ASPECT_16_9) != 0 \
			or int(ScreenMode.Aspect.ASPECT_4_3) != 1 \
			or int(ScreenMode.Aspect.ASPECT_16_10) != 2:
		return "valores de enum Aspect cambiaron"
	if ScreenMode.size_of(ScreenMode.Aspect.ASPECT_16_10) != VIEW_16_10:
		return "size_of 16:10 = %s" % str(ScreenMode.size_of(ScreenMode.Aspect.ASPECT_16_10))
	if ScreenMode.DEFAULT_SCALING != ScreenMode.Scaling.FILL:
		return "DEFAULT_SCALING != FILL"
	if ScreenMode.aspect_for_width(320) != ScreenMode.Aspect.ASPECT_4_3 \
			or ScreenMode.aspect_for_width(384) != ScreenMode.Aspect.ASPECT_16_10 \
			or ScreenMode.aspect_for_width(427) != ScreenMode.Aspect.ASPECT_16_9 \
			or ScreenMode.aspect_for_width(400) != ScreenMode.Aspect.ASPECT_16_9:
		return "aspect_for_width incorrecto"

	var cases := [
		# [view, screen, scaling, expected]
		[VIEW_16_9, Vector2i(1920, 1200), ScreenMode.Scaling.SHARP, Vector2i(1708, 960)],
		[VIEW_16_9, Vector2i(1920, 1200), ScreenMode.Scaling.FILL, Vector2i(1920, 1079)],
		[VIEW_16_10, Vector2i(1920, 1200), ScreenMode.Scaling.SHARP, Vector2i(1920, 1200)],
		[VIEW_16_10, Vector2i(1920, 1200), ScreenMode.Scaling.FILL, Vector2i(1920, 1200)],
		[VIEW_4_3, Vector2i(1920, 1200), ScreenMode.Scaling.SHARP, Vector2i(1600, 1120)],
		[VIEW_4_3, Vector2i(1920, 1200), ScreenMode.Scaling.FILL, Vector2i(1714, 1200)],

		[VIEW_16_9, Vector2i(1920, 1080), ScreenMode.Scaling.SHARP, Vector2i(1708, 960)],
		[VIEW_16_9, Vector2i(1920, 1080), ScreenMode.Scaling.FILL, Vector2i(1920, 1079)],
		[VIEW_16_10, Vector2i(1920, 1080), ScreenMode.Scaling.SHARP, Vector2i(1536, 960)],
		[VIEW_16_10, Vector2i(1920, 1080), ScreenMode.Scaling.FILL, Vector2i(1728, 1080)],
		[VIEW_4_3, Vector2i(1920, 1080), ScreenMode.Scaling.SHARP, Vector2i(1280, 896)],
		[VIEW_4_3, Vector2i(1920, 1080), ScreenMode.Scaling.FILL, Vector2i(1543, 1080)],

		[VIEW_16_9, Vector2i(2560, 1600), ScreenMode.Scaling.SHARP, Vector2i(2135, 1200)],
		[VIEW_16_9, Vector2i(2560, 1600), ScreenMode.Scaling.FILL, Vector2i(2560, 1439)],
		[VIEW_16_10, Vector2i(2560, 1600), ScreenMode.Scaling.SHARP, Vector2i(2304, 1440)],
		[VIEW_16_10, Vector2i(2560, 1600), ScreenMode.Scaling.FILL, Vector2i(2560, 1600)],
		[VIEW_4_3, Vector2i(2560, 1600), ScreenMode.Scaling.SHARP, Vector2i(2240, 1568)],
		[VIEW_4_3, Vector2i(2560, 1600), ScreenMode.Scaling.FILL, Vector2i(2286, 1600)],

		[VIEW_16_9, Vector2i(1366, 768), ScreenMode.Scaling.SHARP, Vector2i(1281, 720)],
		[VIEW_16_9, Vector2i(1366, 768), ScreenMode.Scaling.FILL, Vector2i(1366, 768)],
		[VIEW_16_10, Vector2i(1366, 768), ScreenMode.Scaling.SHARP, Vector2i(1152, 720)],
		[VIEW_16_10, Vector2i(1366, 768), ScreenMode.Scaling.FILL, Vector2i(1229, 768)],
		[VIEW_4_3, Vector2i(1366, 768), ScreenMode.Scaling.SHARP, Vector2i(960, 672)],
		[VIEW_4_3, Vector2i(1366, 768), ScreenMode.Scaling.FILL, Vector2i(1097, 768)],
	]
	for c: Array in cases:
		var got := ScreenMode.fitted_size(c[0], c[1], c[2])
		if got != c[3]:
			return "fitted_size(%s, %s, %d) = %s, esperado %s" % [
				str(c[0]), str(c[1]), int(c[2]), str(got), str(c[3])
			]
	if ScreenMode.fitted_size(VIEW_16_10, Vector2i.ZERO, ScreenMode.Scaling.FILL) != Vector2i.ZERO:
		return "fitted_size con pantalla cero no dio ZERO"
	return true


func test_aspect_for_screen_y_primer_arranque() -> Variant:
	var st := _isolate()
	var screen_cases := [
		[Vector2i(1920, 1200), ScreenMode.Aspect.ASPECT_16_10],
		[Vector2i(2560, 1600), ScreenMode.Aspect.ASPECT_16_10],
		[Vector2i(1920, 1080), ScreenMode.Aspect.ASPECT_16_9],
		[Vector2i(1366, 768), ScreenMode.Aspect.ASPECT_16_9],
		[Vector2i(1024, 768), ScreenMode.Aspect.ASPECT_16_10], # nunca 4:3
		[Vector2i(2560, 1080), ScreenMode.Aspect.ASPECT_16_9],
		[Vector2i.ZERO, ScreenMode.Aspect.ASPECT_16_9],
		[Vector2i(0, 1080), ScreenMode.Aspect.ASPECT_16_9],
	]
	for c: Array in screen_cases:
		var got := ScreenMode.aspect_for_screen(c[0])
		if got != c[1]:
			_restore(st)
			return "aspect_for_screen(%s) = %d, esperado %d" % [str(c[0]), got, int(c[1])]

	# En headless sin override, load_config y UserSettings dan 16:9.
	var headless_sm := ScreenMode.load_config()
	var headless_us := UserSettings.new()
	headless_us.load_from(TEST_CONFIG)

	# Con pantalla 16:10 y sin video/aspect guardado, ambos dan 16:10.
	ScreenMode.screen_size_override = Vector2i(1920, 1200)
	var first_sm := ScreenMode.load_config()
	var first_us := UserSettings.new()
	first_us.load_from(TEST_CONFIG)

	# Archivo existente sin clave video/aspect también usa default_aspect().
	var cfg := ConfigFile.new()
	cfg.set_value("video", "fullscreen", true)
	cfg.save(TEST_CONFIG)
	var nokey_sm := ScreenMode.load_config()
	var nokey_us := UserSettings.new()
	nokey_us.load_from(TEST_CONFIG)

	# Un valor guardado manda siempre sobre el tamaño de pantalla.
	ScreenMode.save_config(ScreenMode.Aspect.ASPECT_16_9)
	var saved_16_9_sm := ScreenMode.load_config()
	var saved_16_9_us := UserSettings.new()
	saved_16_9_us.load_from(TEST_CONFIG)

	ScreenMode.save_config(ScreenMode.Aspect.ASPECT_4_3)
	var saved_4_3_sm := ScreenMode.load_config()
	var saved_4_3_us := UserSettings.new()
	saved_4_3_us.load_from(TEST_CONFIG)
	var arg_16_10 := ScreenMode.current(PackedStringArray(["--aspect", "16:10"]))

	_restore(st)

	if headless_sm != ScreenMode.Aspect.ASPECT_16_9 or headless_us.aspect != ScreenMode.Aspect.ASPECT_16_9:
		return "headless sin archivo no dio 16:9: sm=%d us=%d" % [headless_sm, headless_us.aspect]
	if first_sm != ScreenMode.Aspect.ASPECT_16_10 or first_us.aspect != ScreenMode.Aspect.ASPECT_16_10:
		return "primer arranque 1920x1200 no dio 16:10: sm=%d us=%d" % [first_sm, first_us.aspect]
	if nokey_sm != ScreenMode.Aspect.ASPECT_16_10 or nokey_us.aspect != ScreenMode.Aspect.ASPECT_16_10:
		return "archivo sin video/aspect no dio 16:10: sm=%d us=%d" % [nokey_sm, nokey_us.aspect]
	if saved_16_9_sm != ScreenMode.Aspect.ASPECT_16_9 or saved_16_9_us.aspect != ScreenMode.Aspect.ASPECT_16_9:
		return "valor guardado 16:9 no mandó: sm=%d us=%d" % [saved_16_9_sm, saved_16_9_us.aspect]
	if saved_4_3_sm != ScreenMode.Aspect.ASPECT_4_3 or saved_4_3_us.aspect != ScreenMode.Aspect.ASPECT_4_3:
		return "valor guardado 4:3 no mandó: sm=%d us=%d" % [saved_4_3_sm, saved_4_3_us.aspect]
	if arg_16_10 != ScreenMode.Aspect.ASPECT_16_10:
		return "--aspect 16:10 devolvió %d" % arg_16_10
	return true


func test_ciclo_opciones_en_los_dos_sentidos() -> Variant:
	var st := _isolate()
	var s := UserSettings.active()
	var opt: OptionsScreen = OPTIONS_SCENE.instantiate()
	opt.auto_step = false
	opt.auto_change_scene = false
	opt.setup(VIEW_16_9, false, s, TEST_CONFIG)

	var ss_row := opt.option_row("screen_size")
	var forward_labels := [ss_row.value_text]
	var forward_sizes := [opt.view_size]
	for _i in 3:
		opt.handle_input(_key(KEY_RIGHT, true))
		forward_labels.append(ss_row.value_text)
		forward_sizes.append(opt.view_size)

	var backward_labels := [ss_row.value_text]
	var backward_sizes := [opt.view_size]
	for _i in 3:
		opt.handle_input(_key(KEY_LEFT, true))
		backward_labels.append(ss_row.value_text)
		backward_sizes.append(opt.view_size)

	opt.free()
	_restore(st)

	if forward_labels != ["16:9", "16:10", "4:3", "16:9"]:
		return "ciclo derecha etiquetas: %s" % str(forward_labels)
	if forward_sizes != [VIEW_16_9, VIEW_16_10, VIEW_4_3, VIEW_16_9]:
		return "ciclo derecha tamaños: %s" % str(forward_sizes)
	if backward_labels != ["16:9", "4:3", "16:10", "16:9"]:
		return "ciclo izquierda etiquetas: %s" % str(backward_labels)
	if backward_sizes != [VIEW_16_9, VIEW_4_3, VIEW_16_10, VIEW_16_9]:
		return "ciclo izquierda tamaños: %s" % str(backward_sizes)
	return true


func test_parallax_dos_actos_16_10_sin_huecos() -> Variant:
	if PARALLAX_SCRIPT.original_width(384) != 427 \
			or PARALLAX_SCRIPT.original_width(427) != 427 \
			or PARALLAX_SCRIPT.original_width(320) != 320:
		return "original_width incorrecto: 384->%d 427->%d 320->%d" % [
			PARALLAX_SCRIPT.original_width(384),
			PARALLAX_SCRIPT.original_width(427),
			PARALLAX_SCRIPT.original_width(320),
		]

	var acts := [
		{
			"layout": LAYOUT_1,
			"frame": C.FRAME_FINAL_FALL_1,
			"states": [H.FF_RULES.BG_STATE_FF1_OUTSIDE, H.FF_RULES.BG_STATE_FF1_INSIDE],
		},
		{
			"layout": LAYOUT_2,
			"frame": C.FRAME_FINAL_FALL_2,
			"states": [
				H.FF_RULES.BG_STATE_FF2_OUTSIDE_2,
				H.FF_RULES.BG_STATE_FF2_OUTSIDE,
				H.FF_RULES.BG_STATE_FF2_INSIDE,
			],
		},
	]
	for act: Dictionary in acts:
		var px: Node2D = PARALLAX_SCRIPT.new()
		if not px.build(str(act["layout"]), int(act["frame"])):
			px.free()
			return "no cargó layout %s" % str(act["layout"])
		var map_w: int = px._map_width
		if px.original_left(1000, 384) != 979 or px.original_left(0, 384) != 0 \
				or px.original_left(map_w - 384, 384) != map_w - 427:
			var got_lefts := [px.original_left(0, 384), px.original_left(1000, 384), px.original_left(map_w - 384, 384)]
			px.free()
			return "frame %d original_left(384) = %s" % [int(act["frame"]), str(got_lefts)]

		var lv: Level = LEVEL_SCENE.instantiate()
		lv.screen_size_override = VIEW_16_10
		lv._ensure_camera()
		lv.camera.cam_y = 1936

		var gap_err := ""
		var cams := [0, 21, 500, 1000, map_w / 2, map_w - 384]
		for bg_state: int in act["states"]:
			lv.triggers.background_state = bg_state
			for cam_x: int in cams:
				lv.camera.cam_x = cam_x
				for _t in 4:
					px.step(lv)
				for p in px.pieces:
					if not p.sprite.visible:
						continue
					var x0 := int(p.sprite.position.x)
					var x1 := x0 + int(p.box_width)
					if x0 > cam_x or x1 < cam_x + 384:
						gap_err = "frame %d bg %d cam %d pieza %s: [%d, %d] no cubre [%d, %d]" % [
							int(act["frame"]), bg_state, cam_x, p.object, x0, x1, cam_x, cam_x + 384
						]
						break
				if gap_err != "":
					break
			if gap_err != "":
				break

		# En Acto 2, 16:10 aplica FF2_VISIBILITY_16_9 (hp1.2 oculta, hp1. 7 visible en OUTSIDE).
		var ff2_vis_ok := true
		if int(act["frame"]) == C.FRAME_FINAL_FALL_2:
			lv.triggers.background_state = H.FF_RULES.BG_STATE_FF2_OUTSIDE
			lv.camera.cam_x = 1000
			px.step(lv)
			ff2_vis_ok = (not px.piece("hp1.2").sprite.visible) and px.piece("hp1. 7").sprite.visible

		px.free()
		lv.free()
		if gap_err != "":
			return gap_err
		if not ff2_vis_ok:
			return "Acto 2 en 16:10 no aplicó FF2_VISIBILITY_16_9"
	return true


func test_titulo_y_opciones_en_16_10() -> Variant:
	var st := _isolate()

	# Título en 427x240 vs 384x240 y 320x224.
	var ts: TitleScreen = TITLE_SCENE.instantiate()
	ts.auto_step = false
	ts.auto_change_scene = false
	ts.setup(VIEW_16_9, false)
	var wide_pos := {
		"emblema": ts.piece_sprite("emblema").position,
		"sonic": ts.piece_sprite("sonic").position,
		"tails": ts.piece_sprite("tails").position,
		"knuckles": ts.piece_sprite("knuckles").position,
		"logo": ts.piece_sprite("logo").position,
	}

	ts.view_size = VIEW_16_10
	var err := ""
	for key in wide_pos.keys():
		var want: Vector2 = wide_pos[key] + Vector2(-21, 0)
		var got := ts.piece_sprite(key).position
		if got != want:
			err = "título 16:10 %s = %s, esperado %s" % [key, str(got), str(want)]
			break
	if err == "":
		var bounds := Rect2(Vector2.ZERO, Vector2(VIEW_16_10))
		var logo_r := _sprite_rect(ts.piece_sprite("logo"))
		var prompt_r := _text_rect(ts.prompt_node())
		if not bounds.encloses(prompt_r) or logo_r.intersects(prompt_r):
			err = "título 16:10 aviso inválido: %s vs logo %s" % [str(prompt_r), str(logo_r)]
		for idx in ts.visible_row_ids().size():
			ts.selected_index = idx
			ts.view_size = VIEW_16_10
			var cursor_r := _sprite_rect(ts.piece_sprite("cursor"))
			if not bounds.encloses(cursor_r) or logo_r.intersects(cursor_r):
				err = "título 16:10 cursor(%d) inválido: %s" % [idx, str(cursor_r)]
				break
		if err == "":
			for child in ts.menu_node().get_children():
				var r := Rect2()
				if child is Sprite2D:
					r = _sprite_rect(child as Sprite2D)
				elif child is UiText:
					r = _text_rect(child as UiText)
				else:
					continue
				if not bounds.encloses(r) or logo_r.intersects(r):
					err = "título 16:10 %s inválido: %s" % [child.name, str(r)]
					break
		if err == "":
			for cname in ["cielo", "nubes_grandes", "nubes_medianas", "nubes_chicas"]:
				if not _covers_horizontal(ts.cloud_sprites(cname), VIEW_16_10.x):
					err = "título 16:10 hueco en %s" % cname
					break
	if err == "":
		ts.view_size = VIEW_4_3
		for key in wide_pos.keys():
			var want_c: Vector2 = wide_pos[key] + Vector2(-53, -8)
			if ts.piece_sprite(key).position != want_c:
				err = "título 4:3 %s cambió: %s" % [key, str(ts.piece_sprite(key).position)]
				break
	ts.free()
	if err != "":
		_restore(st)
		return err

	# Opciones en 384x240: todas las pestañas (con HUD STYLE y TOUCH CONTROLS).
	UserSettings.playable_character_count = 2
	TouchAvailability.force_touchscreen = true
	var s := UserSettings.active()
	var bounds_opt := Rect2(Vector2.ZERO, Vector2(VIEW_16_10))
	var opt: OptionsScreen = OPTIONS_SCENE.instantiate()
	opt.auto_step = false
	opt.auto_change_scene = false
	opt.setup(VIEW_16_10, false, s, TEST_CONFIG)
	for tab_i in opt.visible_tab_ids().size():
		if tab_i > 0:
			opt.handle_input(_joy(JOY_BUTTON_RIGHT_SHOULDER, true))
		var tab_id := opt.visible_tab_ids()[tab_i]
		err = _check_option_rects(opt, bounds_opt, "384x240/%s" % tab_id)
		if err != "":
			break
		if tab_id == "controls":
			opt.handle_input(_key(KEY_ENTER, true))
			err = _check_option_rects(opt, bounds_opt, "384x240/controls/PRESS_KEY")
			opt.handle_input(_key(KEY_ESCAPE, true))
			if err != "":
				break
			opt.handle_input(_key(KEY_RIGHT, true))
			opt.handle_input(_key(KEY_ENTER, true))
			err = _check_option_rects(opt, bounds_opt, "384x240/controls/PRESS_BUTTON")
			opt.handle_input(_key(KEY_ESCAPE, true))
			if err != "":
				break
			var touch_r := opt.control_action_hit_rect("touch_controls")
			opt.handle_input(_touch(touch_r.get_center(), true))
			err = _check_option_rects(opt, bounds_opt, "384x240/touch_page")
			opt.handle_input(_key(KEY_ESCAPE, true))
			if err != "":
				break
	opt.free()
	_restore(st)
	return true if err == "" else err


func test_desplazamientos_tactil_y_hud_en_16_10() -> Variant:
	var st := _isolate()
	var s := UserSettings.new()
	s.set_touch_offset(ScreenMode.Aspect.ASPECT_16_10, "stick", Vector2i(14, -10))
	s.set_hud_offset(ScreenMode.Aspect.ASPECT_16_10, HudLayout.PC, "stats", Vector2i(8, 6))
	s.set_hud_offset(ScreenMode.Aspect.ASPECT_16_10, HudLayout.MOBILE, "stats", Vector2i(4, 12))
	var saved := s.save_to(TEST_CONFIG)

	var raw := ConfigFile.new()
	var raw_ok := raw.load(TEST_CONFIG) == OK
	var has_touch_key := raw.has_section_key(UserSettings.SECTION_TOUCH, "offset_16_10_stick")
	var has_hud_pc_key := raw.has_section_key(UserSettings.SECTION_HUD_OFFSETS, "offset_16_10_pc_stats")
	var has_hud_mob_key := raw.has_section_key(UserSettings.SECTION_HUD_OFFSETS, "offset_16_10_movil_stats")

	var loaded := UserSettings.new()
	var load_ok := loaded.load_from(TEST_CONFIG)
	var got_touch := loaded.touch_offset(ScreenMode.Aspect.ASPECT_16_10, "stick")
	var got_hud_pc := loaded.hud_offset(ScreenMode.Aspect.ASPECT_16_10, HudLayout.PC, "stats")
	var got_hud_mob := loaded.hud_offset(ScreenMode.Aspect.ASPECT_16_10, HudLayout.MOBILE, "stats")

	_restore(st)

	if not saved or not raw_ok or not load_ok:
		return "fallo al guardar/cargar: saved=%s raw=%s load=%s" % [str(saved), str(raw_ok), str(load_ok)]
	if not has_touch_key or not has_hud_pc_key or not has_hud_mob_key:
		return "faltan claves 16_10: touch=%s pc=%s movil=%s" % [
			str(has_touch_key), str(has_hud_pc_key), str(has_hud_mob_key)
		]
	if got_touch != Vector2i(14, -10) or got_hud_pc != Vector2i(8, 6) or got_hud_mob != Vector2i(4, 12):
		return "offsets 16:10 incorrectos: touch=%s pc=%s movil=%s" % [
			str(got_touch), str(got_hud_pc), str(got_hud_mob)
		]
	return true
