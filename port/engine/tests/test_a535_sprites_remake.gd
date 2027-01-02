extends RefCounted
## A535: ajuste SPRITES (CLASSIC / REMAKE) en Options -> GAME, con los sprites
## mejorados de Sonic en las subidas de la tabla de nieve (Peak Panic).

const OPTIONS_SCENE := preload("res://menus/options/options_screen.tscn")
const PP_RULES := preload("res://levels/peak_panic/common/peak_panic_rules.gd")
const PP_BG := preload("res://levels/peak_panic/common/peak_panic_background.gd")
const WATER := "res://assets/water/water.json"
const TEST_CONFIG := "user://test_a535_settings.cfg"

const WIDE := Vector2i(424, 240)
const CLASSIC := Vector2i(320, 224)
const EDGE_TOLERANCE := 2.0

const EXPECTED_HASHES := {
	"sonic_tabla_empinada_0.png": "e7ef319c80fdc660c500aefba66d57e155b308b771fb6772ec223feff5faf5c0",
	"sonic_tabla_empinada_1.png": "b0f0f3653c15820936c3e19698da20de7d85bac5ad8e95dfc2d60f152ad326a8",
	"sonic_tabla_suave_0.png": "60bbc8656acf5e1ca317c2126024936586cc9ff8c7adc95724c8b30efb19a3ec",
	"sonic_tabla_suave_1.png": "66ea2b34f9107dc78ac3cdbfe6f735a5cfe8a7523baeb8270cdd045753642ca6",
}


class IdlePad:
	extends InputSource
	func poll() -> InputState:
		return InputState.new()


static func _isolate() -> Dictionary:
	var s := UserSettings.active()
	var cfg := ConfigFile.new()
	var had := FileAccess.file_exists(TEST_CONFIG)
	if had:
		DirAccess.remove_absolute(TEST_CONFIG)
	var st := {
		"sprite_style": s.sprite_style,
		"bg_style": s.background_style,
		"animation": s.animation,
		"mobile": TouchAvailability.force_mobile,
		"touch": TouchAvailability.force_touchscreen,
		"debug": GameProgress.force_debug_build,
		"aspect": ScreenMode.selected,
		"had_cfg": had,
		"cfg": cfg,
	}
	s.sprite_style = UserSettings.SpriteStyle.CLASSIC
	s.animation = UserSettings.AnimationStyle.SMOOTH
	TouchAvailability.reset_runtime_state()
	TouchAvailability.force_mobile = false
	TouchAvailability.force_touchscreen = false
	GameProgress.force_debug_build = true
	ScreenMode.selected = ScreenMode.Aspect.ASPECT_16_9
	return st


static func _restore(st: Dictionary) -> void:
	var s := UserSettings.active()
	s.sprite_style = st["sprite_style"]
	s.background_style = st["bg_style"]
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


static func _make_level() -> Level:
	var level := Level.new()
	var rules := PP_RULES.new(2)
	level.zone = rules
	level.load_level(rules.collision_path(), WATER, PP_BG.FRAME_ACT_2, rules.start_position,
			rules.layout_path())
	return level


static func _make_remake_animator(p: Player) -> PlayerAnimator:
	var a := PlayerAnimator.new()
	a.target = p
	a.classic_rotation = false
	a._sprite_replacements.load_from_settings(a.skin.body_handle)
	return a


static func _edge_gap_to_ground(p: Player, a: PlayerAnimator) -> float:
	var d := a.current_direction()
	var img := d.textures[clampi(a.frame, 0, d.frame_count() - 1)].get_image()
	if img.is_compressed():
		img.decompress()
	var used := img.get_used_rect()
	var hs := d.hotspots[clampi(a.frame, 0, d.frame_count() - 1)]
	var line := BoardRest.edge_line(d)
	var span := BoardRest.edge_span(d)
	var nearest := INF
	var center := Vector2(p.pixel_x(), p.pixel_y())
	var feet := p.height_radius + PlayerAnimator.FLOOR_GAP
	var ground := p.ground_angle * TAU / PlayerAnimator.ANGLE_FULL
	for col in range(used.position.x, used.end.x):
		var lx := col + 0.5 - hs.x
		if lx < span.x or lx > span.y:
			continue
		for row in range(used.end.y - 1, used.position.y - 1, -1):
			if img.get_pixel(col, row).a <= 0.0:
				continue
			var ly := row + 1 - hs.y
			if absf(ly - line.x * lx - line.y) > BoardRest.EDGE_CONTACT:
				break
			var local := Vector2(col + 0.5, row + 1) + a.sprite.offset
			var world := center + a.sprite.position + local.rotated(a.sprite.rotation)
			var surf := BoardRest._ground_at(p, world.x, center.y + feet + tan(ground) * (world.x - center.x))
			if not is_nan(surf):
				nearest = minf(nearest, absf(surf - world.y))
			break
	return nearest


func test_sha256_de_las_cuatro_imagenes() -> Variant:
	var err := ""
	for file_name: String in EXPECTED_HASHES.keys():
		var path := SpriteReplacements.REMAKE_ASSETS_DIR.path_join(file_name)
		if not FileAccess.file_exists(path):
			err += "falta %s; " % path
			continue
		var actual := FileAccess.get_sha256(path)
		if actual != EXPECTED_HASHES[file_name]:
			err += "sha256 distinto en %s: %s; " % [file_name, actual]
	return true if err == "" else err


func test_ajuste_por_defecto_guardado_y_valores_invalidos() -> Variant:
	var st := _isolate()
	var err := ""
	var s := UserSettings.new()
	if s.sprite_style != UserSettings.SpriteStyle.CLASSIC \
			or OptionValues.label(s, "sprite_style") != "CLASSIC":
		err += "por defecto no es CLASSIC: %d; " % s.sprite_style
	s.sprite_style = UserSettings.SpriteStyle.REMAKE
	if OptionValues.label(s, "sprite_style") != "REMAKE":
		err += "etiqueta no es REMAKE; "
	s.save_to(TEST_CONFIG)

	var loaded := UserSettings.new()
	loaded.load_from(TEST_CONFIG)
	if loaded.sprite_style != UserSettings.SpriteStyle.REMAKE:
		err += "no recuperó REMAKE: %d; " % loaded.sprite_style

	loaded.sprite_style = UserSettings.SpriteStyle.CLASSIC
	loaded.save_to(TEST_CONFIG)
	var loaded_cls := UserSettings.new()
	loaded_cls.load_from(TEST_CONFIG)
	if loaded_cls.sprite_style != UserSettings.SpriteStyle.CLASSIC:
		err += "no recuperó CLASSIC: %d; " % loaded_cls.sprite_style

	# Valor desconocido y tipo inválido caen en CLASSIC.
	var cfg := ConfigFile.new()
	cfg.load(TEST_CONFIG)
	cfg.set_value(UserSettings.SECTION_GAME, UserSettings.KEY_SPRITE_STYLE, "inventado")
	cfg.save(TEST_CONFIG)
	var s_bad := UserSettings.new()
	s_bad.load_from(TEST_CONFIG)
	if s_bad.sprite_style != UserSettings.SpriteStyle.CLASSIC:
		err += "valor desconocido no cayó en CLASSIC; "

	cfg.set_value(UserSettings.SECTION_GAME, UserSettings.KEY_SPRITE_STYLE, 123)
	cfg.save(TEST_CONFIG)
	var s_type := UserSettings.new()
	s_type.load_from(TEST_CONFIG)
	if s_type.sprite_style != UserSettings.SpriteStyle.CLASSIC:
		err += "tipo inválido no cayó en CLASSIC; "

	_restore(st)
	return true if err == "" else err


func test_fila_en_opciones_y_no_en_pausa_y_cabe() -> Variant:
	var st := _isolate()
	var s := UserSettings.active()
	var err := ""

	# Clásica WIDE y CLASSIC.
	for view: Vector2i in [WIDE, CLASSIC]:
		s.sprite_style = UserSettings.SpriteStyle.CLASSIC
		TouchAvailability.force_mobile = false
		TouchAvailability.force_touchscreen = false
		var opt: OptionsScreen = OPTIONS_SCENE.instantiate()
		opt.auto_step = false
		opt.auto_change_scene = false
		opt.setup(view, false, s, TEST_CONFIG)
		opt.handle_input(_joy(JOY_BUTTON_RIGHT_SHOULDER))
		opt.handle_input(_joy(JOY_BUTTON_RIGHT_SHOULDER))
		opt.handle_input(_joy(JOY_BUTTON_RIGHT_SHOULDER))
		var rows := opt.visible_row_ids()
		var bg_idx := rows.find("background_style")
		var sp_idx := rows.find("sprite_style")
		if bg_idx < 0 or sp_idx != bg_idx + 1:
			err += "%s: sprite_style no va tras background_style: %s; " % [str(view), str(rows)]
		var row := opt.option_row("sprite_style")
		var back := opt.option_row("back")
		if row == null or row.label != "SPRITES" or row.value_text != "CLASSIC":
			err += "%s: fila SPRITES mal; " % str(view)
		elif back != null:
			var sfx_row := opt.option_row("sfx_volume")
			if sfx_row != null and sfx_row.position.y + UiStyle.glyph_height() > back.position.y:
				err += "%s: SFX pisa BACK (%d vs %d); " % [str(view), sfx_row.position.y, back.position.y]
		if view == WIDE and row != null:
			for _i in sp_idx:
				opt.handle_input(_key(KEY_DOWN))
			opt.handle_input(_key(KEY_RIGHT))
			if s.sprite_style != UserSettings.SpriteStyle.REMAKE \
					or opt.option_row("sprite_style").value_text != "REMAKE":
				err += "cambiar SPRITES en clásica no aplicó REMAKE; "
		opt.free()

	# Sin background_style (p. ej. no jugable), va tras camera.
	var tabs := OptionRows.build_tabs(false, false, true, s, false)
	var game_rows: Array = tabs[3]["rows"]
	var ids: Array[String] = []
	for r: Dictionary in game_rows:
		ids.append(str(r["id"]))
	if ids.find("sprite_style") != ids.find("background_style") + 1:
		err += "orden build_tabs mal: %s; " % str(ids)

	# Táctil en OptionsScreen.
	s.sprite_style = UserSettings.SpriteStyle.CLASSIC
	TouchAvailability.force_mobile = true
	TouchAvailability.force_touchscreen = true
	var opt_t: OptionsScreen = OPTIONS_SCENE.instantiate()
	opt_t.auto_step = false
	opt_t.auto_change_scene = false
	opt_t.setup(WIDE, true, s, TEST_CONFIG)
	opt_t._on_touch_tab(3)
	var t_rows := opt_t.visible_row_ids()
	if t_rows.find("sprite_style") != t_rows.find("background_style") + 1:
		err += "táctil GAME sin sprite_style tras background_style: %s; " % str(t_rows)
	opt_t.free()

	# Pausa táctil y clásica: NO aparece.
	var panel_t := PauseOptionsPanel.new()
	panel_t.config_path = TEST_CONFIG
	panel_t.open(WIDE, s, true)
	panel_t._on_touch_tab(2)
	if panel_t.row_ids().has("sprite_style"):
		err += "pausa táctil muestra sprite_style; "
	panel_t.free()

	TouchAvailability.force_mobile = false
	TouchAvailability.force_touchscreen = false
	var panel_c := PauseOptionsPanel.new()
	panel_c.config_path = TEST_CONFIG
	panel_c.open(WIDE, s, false)
	if panel_c.row_ids().has("sprite_style"):
		err += "pausa clásica muestra sprite_style; "
	panel_c.free()

	_restore(st)
	return true if err == "" else err


func test_classic_original_y_remake_en_cuestas_reales_pp2() -> Variant:
	var st := _isolate()
	var err := ""
	var level := _make_level()
	var p := level.add_start_player(IdlePad.new())
	p.invulnerable_time = 100000

	# CLASSIC: imágenes originales 10126 / 9799.
	UserSettings.active().sprite_style = UserSettings.SpriteStyle.CLASSIC
	var a_cls := _make_remake_animator(p)
	p.grounded = true
	p.board.riding = true
	p.board.pose = PlayerBoard.POSE_UP
	p.ground_angle = roundi(256.0 - 26.6 * 256.0 / 360.0) & 0xFF
	p.set_pixel_position(1900, 1036)
	a_cls.tick()
	var cls_path := a_cls.sprite.texture.resource_path if a_cls.sprite.texture != null else ""
	if not cls_path.ends_with("/10126.png") and not cls_path.ends_with("/9799.png"):
		err += "CLASSIC no usó original: %s; " % cls_path
	a_cls.free()

	# REMAKE: se lee al montar (_ready / load_remake_sprites), no cambia en vivo.
	UserSettings.active().sprite_style = UserSettings.SpriteStyle.REMAKE
	var a := _make_remake_animator(p)
	UserSettings.active().sprite_style = UserSettings.SpriteStyle.CLASSIC
	var seen_textures := {}

	# 1) Cuesta real suave (~26.6°) en recorrido de Peak Panic 2.
	p.board.mount(p)
	p.ground_angle = 0
	p.gsp = 0
	p.xsp = 0
	p.ysp = 0
	p.set_pixel_position(PP_RULES.new(2).start_position.x, PP_RULES.new(2).start_position.y)
	p.grounded = true
	var suave_gap := INF
	for _t in 600:
		level.tick()
		a.tick()
		if p.grounded and p.board.riding and a.anim == PlayerBoard.POSE_UP:
			var slope := BoardRest.ground_slope(p)
			if not is_nan(slope) and -slope > 20.0 and -slope < 32.0:
				seen_textures[a.sprite.texture.resource_path.get_file()] = true
				suave_gap = minf(suave_gap, _edge_gap_to_ground(p, a))
	if not seen_textures.has("sonic_tabla_suave_0.png") or not seen_textures.has("sonic_tabla_suave_1.png"):
		err += "REMAKE no mostró suave_0 y suave_1 en PP2: %s; " % str(seen_textures.keys())
	if suave_gap > EDGE_TOLERANCE:
		err += "borde suave lejos del suelo: %.2f px; " % suave_gap

	# 2) Cuesta real empinada (45°) en Peak Panic 2 (x=18840..18968, y=4360..4248).
	var found_y := -1
	for y in range(4240, 4380):
		var found := [null]
		var dist := TileSensor.find_floor(level.collision_map, 0, true, y, 18900, 16, false, true, found)
		if found[0] != null and abs(dist) <= 16:
			found_y = y + dist - p.height_radius
			break
	if found_y < 0:
		err += "no encontró suelo en cuesta 45° de PP2; "
	else:
		p.set_pixel_position(18900, found_y)
		p.grounded = true
		p.board.riding = true
		p.board.pose = PlayerBoard.POSE_UP
		p.ground_angle = 224  # -45°
		p.facing_left = false
		var emp_gap := INF
		for _t in 30:
			a.tick()
			if a.sprite.texture != null:
				seen_textures[a.sprite.texture.resource_path.get_file()] = true
			emp_gap = minf(emp_gap, _edge_gap_to_ground(p, a))
		if not seen_textures.has("sonic_tabla_empinada_0.png") \
				or not seen_textures.has("sonic_tabla_empinada_1.png"):
			err += "REMAKE no mostró empinada_0 y empinada_1 en cuesta 45°: %s; " % str(seen_textures.keys())
		if emp_gap > EDGE_TOLERANCE:
			err += "borde empinada lejos del suelo: %.2f px; " % emp_gap

	# 3) En el aire subiendo: usa suave.
	p.grounded = false
	p.ysp = -512
	p.board.pose = PlayerBoard.POSE_UP
	a.tick()
	var air_file := a.sprite.texture.resource_path.get_file() if a.sprite.texture != null else ""
	if not air_file.begins_with("sonic_tabla_suave_"):
		err += "aire subiendo no usó suave: %s; " % air_file

	# 4) Mirando a la izquierda: mantiene el comportamiento de hoy (dir 0).
	p.facing_left = true
	a.tick()
	if a.drawn_direction() != PlayerAnimator.DIR_RIGHT:
		err += "mirando a la izquierda cambió dirección: %d; " % a.drawn_direction()
	p.facing_left = false

	# 5) Poses llano, bajada, truco siguen con originales.
	for pose: int in [PlayerBoard.POSE_FLAT, PlayerBoard.POSE_DOWN, PlayerBoard.POSE_TRICK]:
		p.board.pose = pose
		p.grounded = false
		a.tick()
		var fname := a.sprite.texture.resource_path.get_file() if a.sprite.texture != null else ""
		if fname.begins_with("sonic_tabla_"):
			err += "pose %d usó sprite remake: %s; " % [pose, fname]

	a.free()
	level.free()
	_restore(st)
	return true if err == "" else err


func test_histeresis_y_conserva_cuadro() -> Variant:
	var st := _isolate()
	var err := ""
	var p := Player.new()
	p.grounded = true
	p.board.riding = true
	p.board.pose = PlayerBoard.POSE_UP
	var rs := SpriteReplacements.new()
	var base_data := PlayerAnimationData.for_object(PlayerArt.SONIC_HANDLE)
	rs.load_for(PlayerArt.SONIC_HANDLE, base_data, SpriteReplacements.SETTING_SPRITES)

	# Mapa de prueba: pendiente artificial controlada por columnas.
	var cmap := LevelCollisionMap.create(6, 6)
	p.collision_map = cmap
	p.set_pixel_position(48, 48)
	var cases := [
		[34.0, "suave"],
		[35.0, "suave"],
		[37.0, "empinada"],
		[34.0, "empinada"],
		[33.5, "empinada"],
		[31.5, "suave"],
	]
	for c: Array in cases:
		var deg: float = c[0]
		var expect: String = c[1]
		p.collision_map = _slope_map(deg, 48.0, float(48 + p.height_radius + 1))
		p.ground_angle = roundi(256.0 - deg * 256.0 / 360.0) & 0xFF
		var measured := -BoardRest.ground_slope(p)
		var d := rs.select_direction(p, PlayerArt.SONIC_HANDLE, PlayerBoard.POSE_UP, 0)
		var fname := d.textures[0].resource_path.get_file()
		if not fname.begins_with("sonic_tabla_%s_" % expect):
			err += "deg=%.1f (medido=%.2f) dio %s en vez de %s; " % [deg, measured, fname, expect]

	# Conservación del cuadro al cambiar suave -> empinada en el animador.
	UserSettings.active().sprite_style = UserSettings.SpriteStyle.REMAKE
	var a := _make_remake_animator(p)
	p.set_pixel_position(48, 48)
	# Empezar en 25° (suave) y avanzar hasta frame 1.
	var m_suave := _slope_map(25.0, 48.0, float(48 + p.height_radius + 1))
	p.collision_map = m_suave
	p.ground_angle = roundi(256.0 - 25.0 * 256.0 / 360.0) & 0xFF
	for _t in 20:
		a.tick()
		if a.frame == 1:
			break
	if a.frame != 1:
		err += "no llegó a frame 1 en suave; "
	else:
		var m_steep := _slope_map(45.0, 48.0, float(48 + p.height_radius + 1))
		p.collision_map = m_steep
		p.ground_angle = 224
		a.tick()
		var fname2 := a.sprite.texture.resource_path.get_file()
		if not fname2.ends_with("empinada_1.png"):
			err += "al pasar a empinada no conservó cuadro 1: %s; " % fname2

	a.free()
	p.free()
	_restore(st)
	return true if err == "" else err


static func _slope_map(deg: float, cx0: float, cy0: float) -> LevelCollisionMap:
	var m := LevelCollisionMap.create(6, 6)
	var slope_tan := tan(deg_to_rad(deg))
	for cx in 6:
		for cy in 6:
			var tile := TileCollision.new()
			tile.heights.resize(16)
			tile.widths.resize(16)
			var any_solid := false
			for x in 16:
				var wx := cx * 16 + x + 0.5
				var surf_y := cy0 - slope_tan * (wx - cx0)
				var h := clampi(roundi(16.0 - (surf_y - cy * 16)), 0, 16)
				tile.heights[x] = h
				if h > 0:
					any_solid = true
			if any_solid:
				m.set_cell(0, cx, cy, m.add_tile(tile))
	return m


func test_super_tails_y_knuckles_no_cambian() -> Variant:
	var st := _isolate()
	var err := ""
	UserSettings.active().sprite_style = UserSettings.SpriteStyle.REMAKE
	var rs := SpriteReplacements.new()
	for cid: int in [PhysicsConstants.CHARACTER_TAILS, PhysicsConstants.CHARACTER_KNUCKLES]:
		var sk := PlayerArt.skin_for(cid)
		rs.load_for(sk.body_handle, PlayerAnimationData.for_object(sk.body_handle),
				SpriteReplacements.SETTING_SPRITES)
		if rs.has_loaded(sk.body_handle):
			err += "cargó remake para personaje %d; " % cid
	var super_sk := SuperSkin.for_character(PhysicsConstants.CHARACTER_SONIC)
	rs.load_for(super_sk.body_handle, PlayerAnimationData.for_object(super_sk.body_handle),
			SpriteReplacements.SETTING_SPRITES)
	if rs.has_loaded(super_sk.body_handle):
		err += "cargó remake para Super Sonic; "
	_restore(st)
	return true if err == "" else err


class JumpOnRampsPad:
	extends InputSource
	var player: Player = null
	var jump_xs: Array[Vector2i] = []
	var prev_in := false
	func poll() -> InputState:
		var s := InputState.new()
		if player == null:
			return s
		s.jump_held = true
		var px := player.pixel_x()
		var want := false
		if player.grounded:
			for rng: Vector2i in jump_xs:
				if px >= rng.x and px <= rng.y:
					want = true
					break
		if want and not prev_in:
			s.jump_pressed = true
		prev_in = want
		return s


func test_empinada_en_aire_histeresis_conserva_cuadro_y_aterrizar() -> Variant:
	var st := _isolate()
	var err := ""
	var p := Player.new()
	p.board.riding = true
	p.board.pose = PlayerBoard.POSE_UP
	p.grounded = false
	var rs := SpriteReplacements.new()
	var base_data := PlayerAnimationData.for_object(PlayerArt.SONIC_HANDLE)
	rs.load_for(PlayerArt.SONIC_HANDLE, base_data, SpriteReplacements.SETTING_SPRITES)

	var cases := [
		[-0x3FF, "suave"],
		[-0x400, "empinada"],
		[-0x300, "empinada"],
		[-0x2FF, "suave"],
		[-0x380, "suave"],
		[-0x500, "empinada"],
		[-0x301, "empinada"],
		[-0x200, "suave"],
	]
	for c: Array in cases:
		p.ysp = int(c[0])
		var expect := str(c[1])
		var d := rs.select_direction(p, PlayerArt.SONIC_HANDLE, PlayerBoard.POSE_UP, 0)
		var fname := d.textures[0].resource_path.get_file()
		if not fname.begins_with("sonic_tabla_%s_" % expect):
			err += "aire ysp=%d dio %s en vez de %s; " % [p.ysp, fname, expect]

	# Conserva el cuadro al pasar suave -> empinada -> suave en el aire y no gira.
	UserSettings.active().sprite_style = UserSettings.SpriteStyle.REMAKE
	var a := _make_remake_animator(p)
	p.grounded = false
	p.ysp = -0x380
	for _t in 20:
		a.tick()
		if a.frame == 1:
			break
	if a.frame != 1:
		err += "no llegó a frame 1 en suave en el aire; "
	else:
		p.ysp = -0x500
		a.tick()
		var fname_on := a.sprite.texture.resource_path.get_file()
		if not fname_on.ends_with("empinada_1.png"):
			err += "aire suave->empinada no conservó cuadro 1: %s; " % fname_on
		if absf(a.sprite.rotation) > 0.0001:
			err += "aire empinada giró sprite: %.4f; " % a.sprite.rotation
		p.ysp = -0x200
		a.tick()
		var fname_off := a.sprite.texture.resource_path.get_file()
		if not fname_off.ends_with("suave_1.png"):
			err += "aire empinada->suave no conservó cuadro 1: %s; " % fname_off

	# Al aterrizar manda otra vez la regla del suelo aunque ysp siga bajo.
	p.ysp = -0x600
	a.tick()
	if not a.sprite.texture.resource_path.get_file().begins_with("sonic_tabla_empinada_"):
		err += "no volvió a empinada antes de aterrizar; "
	p.collision_map = _slope_map(25.0, 48.0, float(48 + p.height_radius + 1))
	p.set_pixel_position(48, 48)
	p.ground_angle = roundi(256.0 - 25.0 * 256.0 / 360.0) & 0xFF
	p.grounded = true
	a.tick()
	var fname_land := a.sprite.texture.resource_path.get_file()
	if not fname_land.begins_with("sonic_tabla_suave_"):
		err += "al aterrizar en 25° no volvió a suave: %s; " % fname_land

	# Desde aire suave (ysp=-0x200), aterrizar en 45° activa empinada por el suelo.
	p.grounded = false
	p.ysp = -0x200
	a.tick()
	if not a.sprite.texture.resource_path.get_file().begins_with("sonic_tabla_suave_"):
		err += "no volvió a suave en aire lento; "
	p.collision_map = _slope_map(45.0, 48.0, float(48 + p.height_radius + 1))
	p.ground_angle = 224
	p.grounded = true
	a.tick()
	var fname_land_steep := a.sprite.texture.resource_path.get_file()
	if not fname_land_steep.begins_with("sonic_tabla_empinada_"):
		err += "al aterrizar en 45° no activó empinada: %s; " % fname_land_steep

	a.free()
	p.free()
	_restore(st)
	return true if err == "" else err


func test_recorrido_tabla_empinada_en_saltos() -> Variant:
	var st := _isolate()
	var err := ""

	# 1) Recorrido sin salto manual: salto pequeño (x~2050) sin empinada; CLASSIC sin remake.
	var lv_idle := _make_level()
	var p_idle := lv_idle.add_start_player(IdlePad.new())
	p_idle.invulnerable_time = 100000
	UserSettings.active().sprite_style = UserSettings.SpriteStyle.REMAKE
	var a_idle := _make_remake_animator(p_idle)
	UserSettings.active().sprite_style = UserSettings.SpriteStyle.CLASSIC
	var a_cls := _make_remake_animator(p_idle)
	var small_jump_emp := 0
	var small_jump_seen := false
	var cls_remake := 0
	for _t in 400:
		lv_idle.tick()
		a_idle.tick()
		a_cls.tick()
		var f := a_idle.sprite.texture.resource_path.get_file() if a_idle.sprite.texture != null else ""
		var fc := a_cls.sprite.texture.resource_path.get_file() if a_cls.sprite.texture != null else ""
		if fc.begins_with("sonic_tabla_"):
			cls_remake += 1
		if not p_idle.grounded and p_idle.pixel_x() >= 2040 and p_idle.pixel_x() <= 2240:
			small_jump_seen = true
			if f.begins_with("sonic_tabla_empinada_"):
				small_jump_emp += 1
	a_cls.free()
	a_idle.free()
	lv_idle.free()
	if not small_jump_seen:
		err += "no pasó por el salto pequeño (x~2050); "
	if small_jump_emp != 0:
		err += "salto pequeño mostró empinada %d ticks; " % small_jump_emp
	if cls_remake != 0:
		err += "CLASSIC mostró remake %d ticks; " % cls_remake

	# 2) Recorrido saltando en dos rampas grandes de la tabla (x~3391 y x~13482).
	var lv := _make_level()
	var pad := JumpOnRampsPad.new()
	pad.jump_xs.assign([Vector2i(3390, 3450), Vector2i(13480, 13540)])
	var p := lv.add_start_player(pad)
	pad.player = p
	p.invulnerable_time = 100000
	UserSettings.active().sprite_style = UserSettings.SpriteStyle.REMAKE
	var a := _make_remake_animator(p)
	UserSettings.active().sprite_style = UserSettings.SpriteStyle.CLASSIC
	var a2_cls := _make_remake_animator(p)
	var runs: Array[Dictionary] = []
	var in_emp := false
	var run_start_x := 0
	var run_len := 0
	var max_air_rot := 0.0
	var cls2_remake := 0
	for _t in 2200:
		lv.tick()
		a.tick()
		a2_cls.tick()
		var f := a.sprite.texture.resource_path.get_file() if a.sprite.texture != null else ""
		var fc := a2_cls.sprite.texture.resource_path.get_file() if a2_cls.sprite.texture != null else ""
		if fc.begins_with("sonic_tabla_"):
			cls2_remake += 1
		var is_emp := f.begins_with("sonic_tabla_empinada_")
		if not p.grounded and is_emp:
			max_air_rot = maxf(max_air_rot, absf(a.sprite.rotation))
		if is_emp and not in_emp:
			in_emp = true
			run_start_x = p.pixel_x()
			run_len = 1
		elif is_emp:
			run_len += 1
		elif in_emp:
			in_emp = false
			runs.append({"x": run_start_x, "len": run_len})
		if p.pixel_x() > 14000:
			break
	if in_emp:
		runs.append({"x": run_start_x, "len": run_len})
	a2_cls.free()
	a.free()
	lv.free()

	if cls2_remake != 0:
		err += "CLASSIC mostró remake %d ticks en rampas grandes; " % cls2_remake
	if max_air_rot > 0.0001:
		err += "imagen girada en el aire: %.4f rad; " % max_air_rot
	var big_runs: Array[Dictionary] = []
	for r: Dictionary in runs:
		var rx := int(r["x"])
		if (rx >= 3350 and rx <= 3500) or (rx >= 13440 and rx <= 13600):
			big_runs.append(r)
	if big_runs.size() != 2:
		err += "esperaba 2 tramos de empinada en rampas grandes, salieron %d: %s; " % [big_runs.size(), str(runs)]
	else:
		for r: Dictionary in big_runs:
			var rlen := int(r["len"])
			if rlen < 25 or rlen > 36:
				err += "rampa x=%d empinada=%d ticks fuera de 25..36; " % [int(r["x"]), rlen]

	_restore(st)
	return true if err == "" else err
