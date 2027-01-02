extends RefCounted
## A639: ajuste JUMP STYLE (CLASSIC / DEMO) en Options -> GAME, con la bola de
## salto y rodar de Sonic (12 cuadros) y Knuckles (8 cuadros) de la demo de 2007.

const OPTIONS_SCENE := preload("res://menus/options/options_screen.tscn")
const TEST_CONFIG := "user://test_a639_settings.cfg"
const WIDE := Vector2i(424, 240)
const CLASSIC := Vector2i(320, 224)

const BOLA_JSON := "res://assets/jump_style/bola.json"


static func _isolate() -> Dictionary:
	var s := UserSettings.active()
	if FileAccess.file_exists(TEST_CONFIG):
		DirAccess.remove_absolute(TEST_CONFIG)
	var st := {
		"sprite_style": s.sprite_style,
		"jump_style": s.jump_style,
		"animation": s.animation,
		"mobile": TouchAvailability.force_mobile,
		"touch": TouchAvailability.force_touchscreen,
		"debug": GameProgress.force_debug_build,
		"aspect": ScreenMode.selected,
	}
	s.sprite_style = UserSettings.SpriteStyle.CLASSIC
	s.jump_style = UserSettings.JumpStyle.CLASSIC
	s.animation = UserSettings.AnimationStyle.CLASSIC
	TouchAvailability.reset_runtime_state()
	TouchAvailability.force_mobile = false
	TouchAvailability.force_touchscreen = false
	GameProgress.force_debug_build = true
	ScreenMode.selected = ScreenMode.Aspect.ASPECT_16_9
	return st


static func _restore(st: Dictionary) -> void:
	var s := UserSettings.active()
	s.sprite_style = st["sprite_style"]
	s.jump_style = st["jump_style"]
	s.animation = st["animation"]
	TouchAvailability.reset_runtime_state()
	TouchAvailability.force_mobile = st["mobile"]
	TouchAvailability.force_touchscreen = st["touch"]
	GameProgress.force_debug_build = st["debug"]
	ScreenMode.selected = st["aspect"]
	if FileAccess.file_exists(TEST_CONFIG):
		DirAccess.remove_absolute(TEST_CONFIG)


static func _key(code: Key) -> InputEventKey:
	var ev := InputEventKey.new()
	ev.physical_keycode = code
	ev.keycode = code
	ev.pressed = true
	return ev


static func _joy(button: JoyButton) -> InputEventJoypadButton:
	var ev := InputEventJoypadButton.new()
	ev.button_index = button
	ev.pressed = true
	return ev


static func _load_bola_json() -> Dictionary:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(BOLA_JSON))
	return parsed as Dictionary if typeof(parsed) == TYPE_DICTIONARY else {}


static func _make_player(cid: int) -> Player:
	var p := Player.new()
	p.character = CharacterFactory.create(cid)
	p.rolling = true
	p.grounded = true
	return p


static func _make_animator(p: Player, classic_rot := true) -> PlayerAnimator:
	var a := PlayerAnimator.new()
	a.target = p
	a.classic_rotation = classic_rot
	a._sprite_replacements.load_from_settings(a.skin.body_handle)
	return a


func test_ajuste_defecto_guardado_y_valores_invalidos() -> Variant:
	var st := _isolate()
	var err := ""
	var s := UserSettings.new()
	if s.jump_style != UserSettings.JumpStyle.CLASSIC \
			or OptionValues.label(s, "jump_style") != "CLASSIC":
		err += "por defecto no es CLASSIC: %d; " % s.jump_style
	s.jump_style = UserSettings.JumpStyle.DEMO
	if OptionValues.label(s, "jump_style") != "DEMO":
		err += "etiqueta no es DEMO; "
	s.save_to(TEST_CONFIG)

	var loaded := UserSettings.new()
	loaded.load_from(TEST_CONFIG)
	if loaded.jump_style != UserSettings.JumpStyle.DEMO:
		err += "no recuperó DEMO: %d; " % loaded.jump_style

	loaded.jump_style = UserSettings.JumpStyle.CLASSIC
	loaded.save_to(TEST_CONFIG)
	var loaded_cls := UserSettings.new()
	loaded_cls.load_from(TEST_CONFIG)
	if loaded_cls.jump_style != UserSettings.JumpStyle.CLASSIC:
		err += "no recuperó CLASSIC: %d; " % loaded_cls.jump_style

	# Archivo viejo sin clave jump_style cae en CLASSIC.
	var cfg := ConfigFile.new()
	cfg.load(TEST_CONFIG)
	cfg.erase_section_key(UserSettings.SECTION_GAME, UserSettings.KEY_JUMP_STYLE)
	cfg.save(TEST_CONFIG)
	var s_old := UserSettings.new()
	s_old.load_from(TEST_CONFIG)
	if s_old.jump_style != UserSettings.JumpStyle.CLASSIC:
		err += "archivo sin clave no cayó en CLASSIC; "

	# Valor desconocido y tipo inválido caen en CLASSIC.
	cfg.set_value(UserSettings.SECTION_GAME, UserSettings.KEY_JUMP_STYLE, "raro")
	cfg.save(TEST_CONFIG)
	var s_bad := UserSettings.new()
	s_bad.load_from(TEST_CONFIG)
	if s_bad.jump_style != UserSettings.JumpStyle.CLASSIC:
		err += "valor desconocido no cayó en CLASSIC; "

	cfg.set_value(UserSettings.SECTION_GAME, UserSettings.KEY_JUMP_STYLE, 42)
	cfg.save(TEST_CONFIG)
	var s_type := UserSettings.new()
	s_type.load_from(TEST_CONFIG)
	if s_type.jump_style != UserSettings.JumpStyle.CLASSIC:
		err += "tipo inválido no cayó en CLASSIC; "

	_restore(st)
	return true if err == "" else err


func test_fila_en_opciones_y_no_en_pausa_y_cabe() -> Variant:
	var st := _isolate()
	var s := UserSettings.active()
	var err := ""

	for view: Vector2i in [WIDE, CLASSIC]:
		s.jump_style = UserSettings.JumpStyle.CLASSIC
		TouchAvailability.force_mobile = false
		TouchAvailability.force_touchscreen = false
		var opt: OptionsScreen = OPTIONS_SCENE.instantiate()
		opt.auto_step = false
		opt.auto_change_scene = false
		opt.setup(view, false, s, TEST_CONFIG)
		for _t in opt.visible_tab_ids().size():
			if opt.visible_tab_ids()[opt.selected_tab] == "game":
				break
			opt.handle_input(_joy(JOY_BUTTON_RIGHT_SHOULDER))
		var rows := opt.visible_row_ids()
		var sp_idx := rows.find("sprite_style")
		var js_idx := rows.find("jump_style")
		if sp_idx < 0 or js_idx != sp_idx + 1:
			err += "%s: jump_style no va tras sprite_style: %s; " % [str(view), str(rows)]
		var row := opt.option_row("jump_style")
		var back := opt.option_row("back")
		if row == null or row.label != "JUMP STYLE" or row.value_text != "CLASSIC":
			err += "%s: fila JUMP STYLE mal; " % str(view)
		elif back != null:
			var sfx_row := opt.option_row("sfx_volume")
			if sfx_row != null and sfx_row.position.y + UiStyle.glyph_height() > back.position.y:
				err += "%s: SFX pisa BACK (%d vs %d); " % [str(view), sfx_row.position.y, back.position.y]
		if view == WIDE and row != null:
			for _i in js_idx:
				opt.handle_input(_key(KEY_DOWN))
			opt.handle_input(_key(KEY_RIGHT))
			if s.jump_style != UserSettings.JumpStyle.DEMO \
					or opt.option_row("jump_style").value_text != "DEMO":
				err += "cambiar JUMP STYLE en clásica no aplicó DEMO; "
		opt.free()

	# Táctil en OptionsScreen.
	s.jump_style = UserSettings.JumpStyle.CLASSIC
	TouchAvailability.force_mobile = true
	TouchAvailability.force_touchscreen = true
	var opt_t: OptionsScreen = OPTIONS_SCENE.instantiate()
	opt_t.auto_step = false
	opt_t.auto_change_scene = false
	opt_t.setup(WIDE, true, s, TEST_CONFIG)
	opt_t._on_touch_tab(opt_t.visible_tab_ids().find("game"))
	var t_rows := opt_t.visible_row_ids()
	if t_rows.find("jump_style") != t_rows.find("sprite_style") + 1:
		err += "táctil GAME sin jump_style tras sprite_style: %s; " % str(t_rows)
	opt_t.free()

	# Pausa táctil y clásica: NO aparece.
	var panel_t := PauseOptionsPanel.new()
	panel_t.config_path = TEST_CONFIG
	panel_t.open(WIDE, s, true)
	panel_t._on_touch_tab(panel_t.visible_tab_ids().find("game"))
	if panel_t.row_ids().has("jump_style"):
		err += "pausa táctil muestra jump_style; "
	panel_t.free()

	TouchAvailability.force_mobile = false
	TouchAvailability.force_touchscreen = false
	var panel_c := PauseOptionsPanel.new()
	panel_c.config_path = TEST_CONFIG
	panel_c.open(WIDE, s, false)
	if panel_c.row_ids().has("jump_style"):
		err += "pausa clásica muestra jump_style; "
	panel_c.free()

	_restore(st)
	return true if err == "" else err


func test_cuatro_combinaciones_con_sprites() -> Variant:
	var st := _isolate()
	var err := ""
	var p := _make_player(PhysicsConstants.CHARACTER_SONIC)
	var cases := [
		[UserSettings.SpriteStyle.CLASSIC, UserSettings.JumpStyle.CLASSIC, false, false],
		[UserSettings.SpriteStyle.REMAKE, UserSettings.JumpStyle.CLASSIC, true, false],
		[UserSettings.SpriteStyle.CLASSIC, UserSettings.JumpStyle.DEMO, false, true],
		[UserSettings.SpriteStyle.REMAKE, UserSettings.JumpStyle.DEMO, true, true],
	]
	for c: Array in cases:
		UserSettings.active().sprite_style = c[0]
		UserSettings.active().jump_style = c[1]
		var want_remake: bool = c[2]
		var want_demo: bool = c[3]
		var sr := SpriteReplacements.new()
		sr.load_from_settings(PlayerArt.SONIC_HANDLE)
		var base := PlayerAnimationData.for_object(PlayerArt.SONIC_HANDLE)

		# Comprobar POSE_UP (SPRITES).
		var up_d := sr.select_direction(p, PlayerArt.SONIC_HANDLE, PlayerBoard.POSE_UP,
				PlayerAnimator.DIR_RIGHT)
		if (up_d != null) != want_remake:
			err += "combo %s/%s: POSE_UP dio %s; " % [c[0], c[1], str(up_d != null)]

		# Comprobar ANIM_ROLL (JUMP STYLE).
		p.rolling = true
		var roll_d := sr.select_direction(p, PlayerArt.SONIC_HANDLE, PlayerAnimator.ANIM_ROLL,
				PlayerAnimator.DIR_RIGHT)
		if (roll_d != null) != want_demo:
			err += "combo %s/%s: ANIM_ROLL dio %s; " % [c[0], c[1], str(roll_d != null)]
		if want_demo and roll_d != null and roll_d.frame_count() != 12:
			err += "combo %s/%s: ANIM_ROLL Sonic frame_count=%d; " % [c[0], c[1], roll_d.frame_count()]
		if not want_demo and base.get_direction(PlayerAnimator.ANIM_ROLL, 0).frame_count() != 8:
			err += "base Sonic CLASSIC != 8; "
	p.free()
	_restore(st)
	return true if err == "" else err


func test_cuadros_orden_y_hotspot_por_direccion() -> Variant:
	var st := _isolate()
	var err := ""
	var bola := _load_bola_json()
	if bola.is_empty():
		_restore(st)
		return "no se pudo leer %s" % BOLA_JSON

	var specs := [
		["sonic", PlayerArt.SONIC_HANDLE, 12],
		["knuckles", PlayerArt.KNUCKLES_HANDLE, 8],
	]
	for spec: Array in specs:
		var cname: String = spec[0]
		var handle: int = spec[1]
		var expected_count: int = spec[2]
		var p := _make_player(
				PhysicsConstants.CHARACTER_SONIC if cname == "sonic"
				else PhysicsConstants.CHARACTER_KNUCKLES)
		var base_data := PlayerAnimationData.for_object(handle)
		var sr := SpriteReplacements.new()
		sr.load_for(handle, base_data, SpriteReplacements.SETTING_JUMP)

		for dir_key: String in ["0", "16"]:
			var dir_idx := int(dir_key)
			var expected_list: Array = bola[cname][dir_key]
			if expected_list.size() != expected_count:
				err += "%s dir %d: bola.json tiene %d cuadros (esperados %d); " % [
					cname, dir_idx, expected_list.size(), expected_count]
				continue
			var d := sr.select_direction(p, handle, PlayerAnimator.ANIM_ROLL, dir_idx)
			if d == null:
				err += "%s dir %d: no hay reemplazo DEMO; " % [cname, dir_idx]
				continue
			if d.frame_count() != expected_count:
				err += "%s dir %d: frame_count %d != %d; " % [
					cname, dir_idx, d.frame_count(), expected_count]
				continue
			for i in expected_count:
				var exp_item: Dictionary = expected_list[i]
				var exp_file := str(exp_item["file"])
				var exp_hs_arr: Array = exp_item["hotspot"]
				var exp_hs := Vector2i(int(exp_hs_arr[0]), int(exp_hs_arr[1]))
				# Knuckles dir 16 usa hotspot x=29 para coincidir con el centro de CLASSIC.
				if cname == "knuckles" and dir_idx == PlayerAnimator.DIR_LEFT:
					exp_hs = Vector2i(29, 30)
				var got_file := d.textures[i].resource_path.get_file()
				if got_file != exp_file:
					err += "%s dir %d cuadro %d: %s != %s; " % [cname, dir_idx, i, got_file, exp_file]
				if d.hotspots[i] != exp_hs:
					err += "%s dir %d cuadro %d hotspot: %s != %s; " % [
						cname, dir_idx, i, str(d.hotspots[i]), str(exp_hs)]
			# Mismo foot_line y centro de la bola que CLASSIC (margen de 0.5 px).
			var cls_d := base_data.get_direction(PlayerAnimator.ANIM_ROLL, dir_idx)
			if PlayerAnimator.foot_line(d) != PlayerAnimator.foot_line(cls_d):
				err += "%s dir %d: foot_line %d != CLASSIC %d; " % [
					cname, dir_idx, PlayerAnimator.foot_line(d), PlayerAnimator.foot_line(cls_d)]
			var cls_center := _ball_center(cls_d)
			for i in d.frame_count():
				var demo_center := _frame_center(d, i)
				if absf(demo_center.x - cls_center.x) > 0.5 \
						or absf(demo_center.y - cls_center.y) > 0.5:
					err += "%s dir %d cuadro %d centro: %s vs CLASSIC %s; " % [
						cname, dir_idx, i, str(demo_center), str(cls_center)]
		p.free()
	_restore(st)
	return true if err == "" else err


static func _frame_center(d: PlayerAnimationData.Direction, i: int) -> Vector2:
	var rect := OpaqueBounds.used_rect(d.textures[i])
	return Vector2(rect.position) + Vector2(rect.size) * 0.5 - Vector2(d.hotspots[i])


static func _ball_center(d: PlayerAnimationData.Direction) -> Vector2:
	var sum := Vector2.ZERO
	for i in d.frame_count():
		sum += _frame_center(d, i)
	return sum / float(d.frame_count())


func test_tails_y_super_sin_cambios() -> Variant:
	var st := _isolate()
	var err := ""
	UserSettings.active().jump_style = UserSettings.JumpStyle.DEMO
	var sr := SpriteReplacements.new()
	var tails_h := PlayerArt.TAILS_HANDLE
	sr.load_for(tails_h, PlayerAnimationData.for_object(tails_h), SpriteReplacements.SETTING_JUMP)
	if sr.has_loaded(tails_h):
		err += "cargó JUMP STYLE para Tails; "
	for cid: int in [PhysicsConstants.CHARACTER_SONIC, PhysicsConstants.CHARACTER_TAILS,
			PhysicsConstants.CHARACTER_KNUCKLES]:
		var sk := SuperSkin.for_character(cid)
		sr.load_for(sk.body_handle, PlayerAnimationData.for_object(sk.body_handle),
				SpriteReplacements.SETTING_JUMP)
		if sr.has_loaded(sk.body_handle):
			err += "cargó JUMP STYLE para Super personaje %d; " % cid
	_restore(st)
	return true if err == "" else err


func test_misma_duracion_de_vuelta_a_tres_velocidades() -> Variant:
	var st := _isolate()
	var err := ""
	var speeds := [0, 0x200, 0x500]  # 0, 2 y 5 px/tick
	for classic_rot: bool in [true, false]:
		for spd: int in speeds:
			var cls_ticks := _measure_revolution(
					UserSettings.JumpStyle.CLASSIC, spd, classic_rot)
			var demo_ticks := _measure_revolution(
					UserSettings.JumpStyle.DEMO, spd, classic_rot)
			if cls_ticks <= 0 or demo_ticks <= 0:
				err += "rot=%s spd=%d no completó vuelta (cls=%d demo=%d); " % [
					str(classic_rot), spd, cls_ticks, demo_ticks]
			elif cls_ticks != demo_ticks:
				err += "rot=%s spd=%d vuelta distinta: CLASSIC=%d DEMO=%d; " % [
					str(classic_rot), spd, cls_ticks, demo_ticks]
	_restore(st)
	return true if err == "" else err


static func _measure_revolution(style: UserSettings.JumpStyle, gsp: int, classic_rot: bool) -> int:
	UserSettings.active().jump_style = style
	var p := _make_player(PhysicsConstants.CHARACTER_SONIC)
	p.gsp = gsp
	var a := _make_animator(p, classic_rot)
	a.tick()  # entra en ANIM_ROLL, frame 0
	var wrapped := false
	var prev_frame := a.frame
	var ticks := 0
	for _t in 120:
		a.tick()
		ticks += 1
		if a.frame < prev_frame:
			wrapped = true
			break
		prev_frame = a.frame
	a.free()
	p.free()
	return ticks if wrapped else -1


func test_nada_se_carga_en_juego_y_classic_identico() -> Variant:
	var st := _isolate()
	var err := ""

	# CLASSIC no carga reemplazos y coincide con la textura base.
	UserSettings.active().jump_style = UserSettings.JumpStyle.CLASSIC
	var p := _make_player(PhysicsConstants.CHARACTER_SONIC)
	var a_cls := _make_animator(p)
	UserSettings.active().jump_style = UserSettings.JumpStyle.DEMO  # cambia en vivo
	a_cls.tick()
	var base_tex := PlayerAnimationData.for_object(PlayerArt.SONIC_HANDLE) \
			.get_direction(PlayerAnimator.ANIM_ROLL, PlayerAnimator.DIR_RIGHT).textures[0]
	if a_cls.sprite.texture != base_tex:
		err += "CLASSIC cambió en vivo al cambiar ajuste; "
	if a_cls._sprite_replacements.has_loaded(PlayerArt.SONIC_HANDLE):
		err += "CLASSIC cargó reemplazos innecesariamente; "
	a_cls.free()

	# DEMO queda fijado al montar: cambiar a CLASSIC en vivo no altera lo cargado.
	UserSettings.active().jump_style = UserSettings.JumpStyle.DEMO
	var a_demo := _make_animator(p)
	UserSettings.active().jump_style = UserSettings.JumpStyle.CLASSIC
	a_demo.tick()
	var demo_path := a_demo.sprite.texture.resource_path if a_demo.sprite.texture != null else ""
	if not demo_path.begins_with(SpriteReplacements.JUMP_ASSETS_DIR):
		err += "DEMO cambió en vivo o no cargó jump_style: %s; " % demo_path
	a_demo.free()
	p.free()
	_restore(st)
	return true if err == "" else err
