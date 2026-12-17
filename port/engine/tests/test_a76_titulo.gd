extends RefCounted
## Pruebas de A76: pantalla de título con su menú.

const TITLE_SCENE := preload("res://menus/title/title_screen.tscn")
const WIDE := Vector2i(427, 240)
const CLASSIC := Vector2i(320, 224)
const TEST_CONFIG := "user://test_a76_settings.cfg"


static func _make_title(size: Vector2i = WIDE, mobile: Variant = false) -> TitleScreen:
	var ts: TitleScreen = TITLE_SCENE.instantiate()
	ts.auto_step = false
	ts.auto_change_scene = false
	ts.setup(size, mobile)
	return ts


static func _advance_to_prompt(ts: TitleScreen) -> void:
	for _i in TitleScreen.FADE_IN_TICKS:
		ts.step()


static func _key_event(physical_keycode: Key, pressed := true, echo := false) -> InputEventKey:
	var ev := InputEventKey.new()
	ev.physical_keycode = physical_keycode
	ev.pressed = pressed
	ev.echo = echo
	return ev


static func _joy_button_event(button: JoyButton, pressed := true) -> InputEventJoypadButton:
	var ev := InputEventJoypadButton.new()
	ev.button_index = button
	ev.pressed = pressed
	return ev


static func _joy_motion_event(axis: JoyAxis, value := 1.0) -> InputEventJoypadMotion:
	var ev := InputEventJoypadMotion.new()
	ev.axis = axis
	ev.axis_value = value
	return ev


static func _mouse_button_event(pos: Vector2, button: MouseButton = MOUSE_BUTTON_LEFT, pressed := true) -> InputEventMouseButton:
	var ev := InputEventMouseButton.new()
	ev.position = pos
	ev.button_index = button
	ev.pressed = pressed
	return ev


static func _touch_event(pos: Vector2, pressed := true) -> InputEventScreenTouch:
	var ev := InputEventScreenTouch.new()
	ev.position = pos
	ev.pressed = pressed
	return ev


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


static func _sprite_rect(sp: Sprite2D) -> Rect2:
	var sz := sp.region_rect.size if sp.region_enabled else sp.texture.get_size()
	return Rect2(sp.position, sz)


static func _text_rect(ut: UiText) -> Rect2:
	return Rect2(
		ut.position + Vector2(ut.align_offset_x(), 0),
		Vector2(UiText.text_width(ut.text), UiStyle.glyph_height() + 2 * UiStyle.TEXT_BOX_PAD)
	)


func test_posiciones_y_vistas() -> Variant:
	var ts := _make_title(WIDE, false)
	var missing := ts.missing_assets.duplicate()
	var mar_1 := ts.piece_sprite("mar_1")
	var mar_1_rect := _sprite_rect(mar_1)
	var mar_1_img := mar_1.texture.get_image()
	var mar_1_opaque_224_240 := true
	if mar_1_img == null:
		mar_1_opaque_224_240 = false
	else:
		var local_y0 := 224 - int(mar_1.position.y)
		var local_y1 := 240 - int(mar_1.position.y)
		for y in range(local_y0, local_y1):
			if y < 0 or y >= mar_1_img.get_height():
				mar_1_opaque_224_240 = false
				break
			for x in [0, 160, 319, 426, 800, 1279]:
				if mar_1_img.get_pixel(x, y).a < 0.99:
					mar_1_opaque_224_240 = false
					break
			if not mar_1_opaque_224_240:
				break
	var got_wide := {
		"cielo": [
			ts.cloud_sprites("cielo")[0].position,
			ts.cloud_sprites("cielo")[1].position,
			ts.cloud_sprites("cielo")[2].position,
		],
		"nubes_grandes": ts.cloud_sprites("nubes_grandes")[0].position,
		"nubes_medianas": ts.cloud_sprites("nubes_medianas")[0].position,
		"nubes_chicas": ts.cloud_sprites("nubes_chicas")[0].position,
		"mar_5": ts.piece_sprite("mar_5").position,
		"mar_4": ts.piece_sprite("mar_4").position,
		"mar_3": ts.piece_sprite("mar_3").position,
		"mar_2": ts.piece_sprite("mar_2").position,
		"mar_1": mar_1.position,
		"emblema": ts.piece_sprite("emblema").position,
		"sonic": ts.piece_sprite("sonic").position,
		"tails": ts.piece_sprite("tails").position,
		"knuckles": ts.piece_sprite("knuckles").position,
		"logo": ts.piece_sprite("logo").position,
		"prompt": ts.prompt_node().position,
	}

	var layout_err := ""
	for view: Vector2i in [WIDE, CLASSIC]:
		ts.view_size = view
		var bounds := Rect2(Vector2.ZERO, Vector2(view))
		var logo_r := _sprite_rect(ts.piece_sprite("logo"))
		var prompt_r := _text_rect(ts.prompt_node())
		if not bounds.encloses(prompt_r):
			layout_err = "vista %s aviso fuera de pantalla: %s" % [str(view), str(prompt_r)]
			break
		if logo_r.intersects(prompt_r):
			layout_err = "vista %s aviso toca logo: prompt=%s logo=%s" % [str(view), str(prompt_r), str(logo_r)]
			break

	ts.view_size = CLASSIC
	var got_classic := {
		"emblema": ts.piece_sprite("emblema").position,
		"sonic": ts.piece_sprite("sonic").position,
		"tails": ts.piece_sprite("tails").position,
		"knuckles": ts.piece_sprite("knuckles").position,
		"logo": ts.piece_sprite("logo").position,
		"mar_1": ts.piece_sprite("mar_1").position,
		"prompt": ts.prompt_node().position,
	}
	var has_mar_1_ext := ts.piece_sprite("mar_1_ext") != null
	ts.free()

	if not missing.is_empty():
		return "faltan assets: %s" % str(missing)
	if has_mar_1_ext:
		return "mar_1_ext no debe existir"
	if mar_1_rect.position.y > 165.0 or mar_1_rect.end.y < 240.0 or not mar_1_opaque_224_240:
		return "mar_1 no cubre 224..240 opaco: rect=%s opaco=%s" % [str(mar_1_rect), str(mar_1_opaque_224_240)]
	var want_wide := {
		"cielo": [Vector2(0, 0), Vector2(320, 0), Vector2(640, 0)],
		"nubes_grandes": Vector2(0, -4),
		"nubes_medianas": Vector2(0, 54),
		"nubes_chicas": Vector2(0, 83),
		"mar_5": Vector2(0, 125),
		"mar_4": Vector2(0, 115),
		"mar_3": Vector2(0, 132),
		"mar_2": Vector2(0, 136),
		"mar_1": Vector2(0, 165),
		"emblema": Vector2(83, 3),
		"sonic": Vector2(151, 12),
		"tails": Vector2(153, 59),
		"knuckles": Vector2(189, -4),
		"logo": Vector2(128, 114),
		"prompt": Vector2(213, 221),
	}
	for key in want_wide.keys():
		if got_wide[key] != want_wide[key]:
			return "427x240 %s = %s, esperado %s" % [key, str(got_wide[key]), str(want_wide[key])]
	for key in ["emblema", "sonic", "tails", "knuckles", "logo"]:
		var expected_c: Vector2 = want_wide[key] + Vector2(-53, -8)
		if got_classic[key] != expected_c:
			return "320x224 %s = %s, esperado %s" % [key, str(got_classic[key]), str(expected_c)]
	if got_classic["mar_1"] != want_wide["mar_1"]:
		return "320x224 mar_1 cambió: %s" % str(got_classic["mar_1"])
	if got_classic["prompt"] != Vector2(160, 213):
		return "320x224 prompt = %s, esperado (160, 213)" % str(got_classic["prompt"])
	if layout_err != "":
		return layout_err
	return true


func test_sin_huecos_3000_ticks_y_frenado_mar() -> Variant:
	for view: Vector2i in [WIDE, CLASSIC]:
		var ts := _make_title(view, false)
		var gap_err := ""
		var early_sea := []
		var stopped_pos := []
		var final_pos := []
		var stopped_tick := -1

		for t in range(1, 3001):
			ts.step()
			for cname in ["cielo", "nubes_grandes", "nubes_medianas", "nubes_chicas"]:
				if not _covers_horizontal(ts.cloud_sprites(cname), view.x):
					gap_err = "vista %s tick %d: hueco en %s" % [str(view), t, cname]
					break
			if gap_err != "":
				break
			for mname in ["mar_5", "mar_4", "mar_3", "mar_2", "mar_1"]:
				if not _covers_horizontal([ts.piece_sprite(mname)], view.x):
					gap_err = "vista %s tick %d: hueco en %s" % [str(view), t, mname]
					break
			if gap_err != "":
				break
			if t == 8:
				early_sea = [
					int(ts.piece_sprite("mar_1").position.x),
					int(ts.piece_sprite("mar_2").position.x),
					int(ts.piece_sprite("mar_3").position.x),
					int(ts.piece_sprite("mar_4").position.x),
				]
			if ts.sea_stopped and stopped_tick < 0:
				stopped_tick = t
				stopped_pos = [
					ts.piece_sprite("mar_1").position.x,
					ts.piece_sprite("mar_2").position.x,
					ts.piece_sprite("mar_3").position.x,
					ts.piece_sprite("mar_4").position.x,
				]
			if t == 3000:
				final_pos = [
					ts.piece_sprite("mar_1").position.x,
					ts.piece_sprite("mar_2").position.x,
					ts.piece_sprite("mar_3").position.x,
					ts.piece_sprite("mar_4").position.x,
				]
		var was_braking := ts.sea_braking
		var was_stopped := ts.sea_stopped
		ts.free()

		if gap_err != "":
			return gap_err
		if early_sea != [-4, -3, -2, -1]:
			return "velocidades del mar en tick 8: %s, esperado [-4, -3, -2, -1]" % str(early_sea)
		if not was_braking or not was_stopped or stopped_tick < 1520:
			return "frenado del mar inválido: braking=%s stopped=%s tick=%d" % [
				str(was_braking), str(was_stopped), stopped_tick
			]
		if stopped_pos != final_pos:
			return "el mar siguió moviéndose tras parar: %s -> %s" % [str(stopped_pos), str(final_pos)]
	return true


func test_animacion_caras() -> Variant:
	var ts := _make_title(WIDE, false)
	var sonic_seq := [0, 1, 2, 1]
	var tails_seq := [0, 1, 2, 3, 2, 1]
	for _i in 26:
		tails_seq.append(0)
	var err := ""
	for t in 140:
		var want_s: int = sonic_seq[int(t * 15 / 100) % 4]
		var want_k: int = int(t / 4) % 8
		var want_t: int = tails_seq[int(t / 4) % 32]
		if ts.sonic_frame_index() != want_s:
			err = "tick %d sonic=%d esperado %d" % [t, ts.sonic_frame_index(), want_s]
			break
		if ts.knuckles_frame_index() != want_k:
			err = "tick %d knuckles=%d esperado %d" % [t, ts.knuckles_frame_index(), want_k]
			break
		if ts.tails_frame_index() != want_t:
			err = "tick %d tails=%d esperado %d" % [t, ts.tails_frame_index(), want_t]
			break
		ts.step()
	ts.free()
	return true if err == "" else err


func test_fundido_parpadeo_y_textos_pc_movil() -> Variant:
	var ts := _make_title(WIDE, false)
	var start_phase := ts.phase
	var start_alpha := ts.fade_rect().color.a
	for _i in 29:
		ts.step()
	var mid_phase := ts.phase
	ts.step()
	var after_fade_phase := ts.phase
	var after_fade_alpha := ts.fade_rect().color.a
	var vis_0 := ts.prompt_node().visible
	for _i in 25:
		ts.step()
	var vis_25 := ts.prompt_node().visible
	for _i in 25:
		ts.step()
	var vis_50 := ts.prompt_node().visible
	ts.free()

	if start_phase != TitleScreen.Phase.FADE_IN or absf(start_alpha - 1.0) > 0.001:
		return "fade in inicial: phase=%d alpha=%f" % [start_phase, start_alpha]
	if mid_phase != TitleScreen.Phase.FADE_IN or after_fade_phase != TitleScreen.Phase.PROMPT or after_fade_alpha > 0.001:
		return "fin de fade in: mid=%d after=%d alpha=%f" % [mid_phase, after_fade_phase, after_fade_alpha]
	if not (vis_0 and not vis_25 and vis_50):
		return "parpadeo cada 25 ticks inválido: t0=%s t25=%s t50=%s" % [str(vis_0), str(vis_25), str(vis_50)]

	# PC y móvil: textos propios y centrados en 427 y 320.
	var cases := [
		{"mobile": false, "text": "PRESS ANY BUTTON"},
		{"mobile": true, "text": "TOUCH TO START"},
	]
	for cfg in cases:
		for view: Vector2i in [WIDE, CLASSIC]:
			var s := _make_title(view, bool(cfg["mobile"]))
			var p := s.prompt_node()
			var got_text := p.text
			var got_sel := p.selected
			var w := UiText.text_width(got_text)
			var left := int(p.position.x) + p.align_offset_x()
			var right := left + w
			var margin_l := left
			var margin_r := view.x - right
			var pos_y := int(p.position.y)
			var h := UiStyle.glyph_height() + 2 * UiStyle.TEXT_BOX_PAD
			s.free()
			if got_text != str(cfg["text"]) or not got_sel:
				return "mobile=%s texto='%s' selected=%s" % [str(cfg["mobile"]), got_text, str(got_sel)]
			if absi(margin_l - margin_r) > 1:
				return "mobile=%s vista %s no centrado: izq=%d der=%d" % [
					str(cfg["mobile"]), str(view), margin_l, margin_r
				]
			if view == WIDE and pos_y != 221:
				return "en 427x240 prompt y=%d, esperado 221" % pos_y
			if pos_y < 0 or pos_y + h > view.y:
				return "prompt fuera de %s: y=%d h=%d" % [str(view), pos_y, h]
	return true


func test_entradas_funden_al_menu_principal() -> Variant:
	var ts := _make_title(WIDE, false)
	_advance_to_prompt(ts)
	# Entradas que NO deben iniciar el fundido: stick, echo, release, movimiento
	# de ratón, rueda del ratón y clic de ratón emulado desde toque.
	var emulated_click := _mouse_button_event(Vector2(200, 215), MOUSE_BUTTON_LEFT, true)
	emulated_click.device = InputEvent.DEVICE_ID_EMULATION
	var rejected: Array[InputEvent] = [
		_joy_motion_event(JOY_AXIS_LEFT_X, 1.0),
		_key_event(KEY_ENTER, true, true),
		_key_event(KEY_ENTER, false, false),
		InputEventMouseMotion.new(),
		_mouse_button_event(Vector2(200, 215), MOUSE_BUTTON_WHEEL_UP, true),
		_mouse_button_event(Vector2(200, 215), MOUSE_BUTTON_WHEEL_DOWN, true),
		_mouse_button_event(Vector2(200, 215), MOUSE_BUTTON_WHEEL_LEFT, true),
		_mouse_button_event(Vector2(200, 215), MOUSE_BUTTON_WHEEL_RIGHT, true),
		emulated_click,
	]
	for ev in rejected:
		var handled := ts.handle_input(ev)
		if handled or ts.phase != TitleScreen.Phase.PROMPT:
			var got_phase := ts.phase
			ts.free()
			return "entrada rechazada inició fundido: %s (handled=%s phase=%d)" % [
				ev.get_class(), str(handled), got_phase
			]
	ts.free()

	# Cada tipo de entrada aceptado inicia el fundido a blanco en 25 ticks hacia el menú principal.
	var accepted: Array[InputEvent] = [
		_key_event(KEY_ENTER, true, false),
		_joy_button_event(JOY_BUTTON_A, true),
		_mouse_button_event(Vector2(200, 215), MOUSE_BUTTON_LEFT, true),
		_touch_event(Vector2(200, 215), true),
	]
	for ev in accepted:
		var s := _make_title(WIDE, false)
		var requested: Array[String] = []
		s.scene_requested.connect(func(path: String) -> void: requested.append(path))
		_advance_to_prompt(s)
		var handled := s.handle_input(ev)
		var ph := s.phase
		var pending := s.pending_scene_path
		for _i in 24:
			s.step()
		var req_before := requested.size()
		var alpha_24 := s.fade_rect().color.a
		s.step()
		var req_at_25 := requested.duplicate()
		var alpha_25 := s.fade_rect().color.a
		s.step()
		var req_at_26 := requested.size()
		s.free()
		if not handled or ph != TitleScreen.Phase.FADE_OUT or pending != MenuRoutes.MAIN_MENU_SCENE:
			return "entrada %s: handled=%s phase=%d pending='%s'" % [
				ev.get_class(), str(handled), ph, pending
			]
		if req_before != 0 or alpha_24 >= 1.0:
			return "entrada %s pidió escena antes de 25 ticks: before=%d alpha24=%f" % [
				ev.get_class(), req_before, alpha_24
			]
		if req_at_25 != [MenuRoutes.MAIN_MENU_SCENE] or absf(alpha_25 - 1.0) > 0.001 or req_at_26 != 1:
			return "entrada %s fin fade out: req25=%s alpha25=%f req26=%d" % [
				ev.get_class(), str(req_at_25), alpha_25, req_at_26
			]
	return true


func test_acciones_proyecto_y_sin_nodos_sueltos() -> Variant:
	for action in ["move_left", "move_right", "move_up", "move_down", "jump", "menu_accept", "menu_back"]:
		if not InputMap.has_action(action):
			return "falta acción %s en InputMap" % action
		var has_key := false
		var has_joy := false
		for ev in InputMap.action_get_events(action):
			if ev is InputEventKey:
				has_key = true
			elif ev is InputEventJoypadButton:
				has_joy = true
		if not has_key or not has_joy:
			return "acción %s sin teclado o mando: key=%s joy=%s" % [action, str(has_key), str(has_joy)]

	var tree := Engine.get_main_loop() as SceneTree
	if tree == null:
		return "sin SceneTree activo"

	var prev_cfg := ScreenMode.config_path
	ScreenMode.config_path = TEST_CONFIG
	DirAccess.remove_absolute(TEST_CONFIG)
	ScreenMode.save_config(ScreenMode.Aspect.ASPECT_4_3)

	var orphans_before := int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))

	# Arranca en árbol con ScreenMode.current() (4:3 -> 320x224) y funde al menú principal.
	var ts: TitleScreen = TITLE_SCENE.instantiate()
	ts.auto_step = false
	ts.auto_change_scene = false
	var requested: Array[String] = []
	ts.scene_requested.connect(func(path: String) -> void: requested.append(path))
	tree.root.add_child(ts)
	if not ts.is_node_ready():
		ts._ready()
	var started_size := ts.view_size
	_advance_to_prompt(ts)
	ts.handle_input(_key_event(KEY_ENTER, true, false))
	for _i in TitleScreen.FADE_OUT_TICKS:
		ts.step()
	tree.root.remove_child(ts)
	ts.free()

	DirAccess.remove_absolute(TEST_CONFIG)
	ScreenMode.config_path = prev_cfg

	if started_size != CLASSIC:
		return "arranque con ScreenMode 4:3 dio %s, esperado %s" % [str(started_size), str(CLASSIC)]
	if requested != [MenuRoutes.MAIN_MENU_SCENE]:
		return "escena pedida: %s, esperado [%s]" % [str(requested), MenuRoutes.MAIN_MENU_SCENE]

	var orphans_after := int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	if orphans_after != orphans_before:
		return "nodos huérfanos: antes %d, después %d" % [orphans_before, orphans_after]
	return true
