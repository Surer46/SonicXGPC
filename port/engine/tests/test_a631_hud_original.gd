extends RefCounted
## A631: HUD original del juego en niveles, fases especiales y Bonus Stages.
## Verifica ajustes (guardar/cargar, desconocido -> DEMO, CUSTOM, global),
## cada modo con DEMO y CLASSIC, cambio en vivo sin nodos ni imágenes extra,
## tiempo M"SS (0"00, 1"05, 9"59), límites en 4:3/16:9/21:9, separación de
## SCORE con 7 cifras en CLASSIC y rectángulos idénticos en DEMO.

const LEVEL_SCENE := preload("res://levels/final_fall/act_1/final_fall_1.tscn")
const SPECIAL_SCENE := preload("res://levels/emerald_stages/special_stage.tscn")
const BONUS_SCENE := preload("res://levels/bonus_stages/bonus_stage.tscn")
const A26 := preload("res://engine/tests/test_a26_hud.gd")
const TEST_CONFIG := "user://test_a631_settings.cfg"
const THEME := UserSettings.HudTheme
const VIEWS: Array[Vector2i] = [
	Vector2i(320, 224), # 4:3
	Vector2i(427, 240), # 16:9
	Vector2i(560, 240), # 21:9
]


static func _isolate(mobile := false) -> Dictionary:
	var state := {
		"config": ScreenMode.config_path,
		"args": LevelHud.cmdline_args_override,
	}
	ScreenMode.config_path = TEST_CONFIG
	DirAccess.remove_absolute(TEST_CONFIG)
	TouchAvailability.reset_runtime_state()
	TouchAvailability.force_mobile = mobile
	TouchAvailability.force_touchscreen = mobile
	LevelHud.cmdline_args_override = PackedStringArray()
	ScreenOverlay.shown_rect = Rect2()
	UserSettings.active().reset_to_defaults()
	return state


static func _restore(state: Dictionary) -> void:
	DirAccess.remove_absolute(TEST_CONFIG)
	ScreenMode.config_path = str(state["config"])
	LevelHud.cmdline_args_override = state["args"]
	TouchAvailability.reset_runtime_state()
	ScreenOverlay.shown_rect = Rect2()
	UserSettings.active().reset_to_defaults()
	AudioCatalog.set_zone("")


static func _count_nodes(root: Node) -> int:
	var total := 1
	for child in root.get_children():
		total += _count_nodes(child)
	return total


static func _level_scene(view: Vector2i) -> Node2D:
	var sc: Node2D = LEVEL_SCENE.instantiate()
	sc.setup(view, true, ReplayInput.new())
	sc.hud.tick()
	return sc


static func _special_scene(view: Vector2i) -> SpecialStage:
	var st: SpecialStage = SPECIAL_SCENE.instantiate()
	st.auto_step = false
	st.setup(1, PhysicsConstants.CHARACTER_SONIC, InputSource.new(), view)
	for _i in SpecialStageConstants.CARD_EXIT_END_TICK + 5:
		st.step()
	return st


static func _bonus_scene(view: Vector2i) -> BonusStage:
	var st: BonusStage = BONUS_SCENE.instantiate()
	st.setup(1, PhysicsConstants.CHARACTER_SONIC, view, InputSource.new())
	return st


func test_ajustes_guardar_cargar_desconocido_y_custom() -> Variant:
	var state := _isolate()
	var s := UserSettings.new()
	var err := ""
	if s.hud_levels != THEME.DEMO or s.hud_special != THEME.DEMO \
			or s.hud_bonus != THEME.DEMO or s.global_hud_style() != THEME.DEMO:
		err = "valores de fábrica inesperados"
	if err == "":
		s.set_global_hud_style(THEME.CLASSIC)
		if s.hud_levels != THEME.CLASSIC or s.hud_special != THEME.CLASSIC \
				or s.hud_bonus != THEME.CLASSIC or s.global_hud_style() != THEME.CLASSIC:
			err = "set_global_hud_style(CLASSIC) no aplicó los tres"
	if err == "":
		s.hud_special = THEME.DEMO
		if s.global_hud_style() != THEME.CUSTOM:
			err = "con mezcla no dio CUSTOM: %d" % s.global_hud_style()
		s.set_global_hud_style(THEME.CUSTOM)
		if s.hud_levels != THEME.CLASSIC or s.hud_special != THEME.DEMO:
			err = "set_global_hud_style(CUSTOM) no debe alterar valores"
	if err == "":
		s.save_to(TEST_CONFIG)
		var loaded := UserSettings.new()
		if not loaded.load_from(TEST_CONFIG) or loaded.hud_levels != THEME.CLASSIC \
				or loaded.hud_special != THEME.DEMO or loaded.hud_bonus != THEME.CLASSIC:
			err = "recarga incorrecta: %d/%d/%d" % [
					loaded.hud_levels, loaded.hud_special, loaded.hud_bonus]
	if err == "":
		var cfg := ConfigFile.new()
		cfg.load(TEST_CONFIG)
		cfg.set_value(UserSettings.SECTION_VIDEO, "hud_levels", "futuro_99")
		cfg.set_value(UserSettings.SECTION_VIDEO, "hud_bonus", 123)
		cfg.save(TEST_CONFIG)
		var bad := UserSettings.new()
		bad.load_from(TEST_CONFIG)
		if bad.hud_levels != THEME.DEMO or bad.hud_bonus != THEME.DEMO:
			err = "valor desconocido no volvió a DEMO: %d/%d" % [bad.hud_levels, bad.hud_bonus]
	_restore(state)
	return true if err == "" else err


func test_nivel_classic_tiempo_placas_puas_y_efectos() -> Variant:
	var state := _isolate(false)
	var s := UserSettings.active()
	s.hud_style = UserSettings.HudStyle.PLUS
	s.hud_levels = THEME.CLASSIC
	s.effect_hud_style = UserSettings.EffectHudStyle.COMPACT
	var sc := _level_scene(Vector2i(427, 240))
	var hud: LevelHud = sc.hud
	var p: Player = sc.player
	hud.character = PhysicsConstants.CHARACTER_TAILS
	p.score = 1234560
	p.rings = 0
	var err := ""
	# Tiempos 0"00, 1"05 y 9"59 con separador 55 en las posiciones de gui.json.
	var cases := {0: "0\"00", 3900: "1\"05", 35940: "9\"59", 35999: "9\"59"}
	for ticks: int in cases:
		p.act_time = ticks
		hud.tick()
		var got := A26._read(hud.time_node)
		if got != cases[ticks] or hud.time_text != cases[ticks]:
			err = "tiempo %d: %s / %s != %s" % [ticks, got, hud.time_text, cases[ticks]]
			break
	if err == "":
		var g0 := (hud.time_node.get_child(0) as Sprite2D).position + hud.time_node.position
		var g1 := (hud.time_node.get_child(1) as Sprite2D).position + hud.time_node.position
		var g3 := (hud.time_node.get_child(3) as Sprite2D).position + hud.time_node.position
		if g0 != Vector2(84, 25) or g1 != Vector2(93, 25) or g3 != Vector2(111, 25):
			err = "posiciones tiempo CLASSIC: %s %s %s" % [g0, g1, g3]
	if err == "":
		for row: String in LevelHud.ROW_PIECES:
			if (hud.plates[row] as HudPlate).visible:
				err = "placa %s visible en CLASSIC" % row
				break
	if err == "":
		# Púas azules en CLASSIC aunque HUD STYLE sea PLUS y el personaje sea Tails.
		var base_panel := hud._panel_data.get_direction(LevelHud.PANEL_ANIM_NORMAL, 0).textures[0]
		if hud.panel.texture != base_panel:
			err = "púas no son azules en CLASSIC con Tails+PLUS"
		# Efectos COMPACT conserva su placa visible.
		if not hud.effects.compact_plate.visible:
			err = "COMPACT perdió su placa en CLASSIC"
		# Parpadeo rojo sin anillos.
		var saw_red := false
		for _i in 20:
			hud.tick()
			if hud.panel.texture.resource_path.get_file() == "1964.png":
				saw_red = true
				break
		if not saw_red:
			err = "RINGS no parpadeó en rojo en CLASSIC"
		# 7 cifras de SCORE no pisan el rótulo (SCORE termina en x=54 de pantalla).
		var first_digit := (hud.score_node.get_child(0) as Sprite2D).position.x
		if first_digit <= 55.0:
			err = "SCORE con 7 cifras pisa rótulo: x=%s" % first_digit
	sc.free()
	_restore(state)
	return true if err == "" else err


func test_nivel_movil_classic_y_move_hud() -> Variant:
	var state := _isolate(true)
	var s := UserSettings.active()
	s.hud_levels = THEME.DEMO
	var sc := _level_scene(Vector2i(427, 240))
	var hud: LevelHud = sc.hud
	var lives_demo := hud.group_rect("lives")
	s.hud_levels = THEME.CLASSIC
	UserSettings.notify_subscribers()
	var lives_classic := hud.group_rect("lives")
	var stats_before := hud.group_rect("stats")
	hud.set_override_offsets({"stats": Vector2i(10, 8)})
	var stats_moved := hud.group_rect("stats")
	var err := ""
	if hud.layout_name != HudLayout.MOBILE:
		err = "no usó disposición móvil: %s" % hud.layout_name
	elif lives_demo != lives_classic:
		err = "vidas se movieron en móvil CLASSIC: %s vs %s" % [lives_demo, lives_classic]
	elif hud.time_text != "0\"00" or (hud.plates["score"] as HudPlate).visible:
		err = "móvil CLASSIC: tiempo=%s placa=%s" % [hud.time_text, (hud.plates["score"] as HudPlate).visible]
	elif stats_moved.position != stats_before.position + Vector2i(10, 8):
		err = "MOVE HUD no movió stats en CLASSIC: %s -> %s" % [stats_before, stats_moved]
	sc.free()
	_restore(state)
	return true if err == "" else err


func test_cambio_en_vivo_sin_nodos_ni_imagenes_extra() -> Variant:
	var state := _isolate(false)
	var s := UserSettings.active()
	var err := ""
	# Nivel.
	var lv := _level_scene(Vector2i(427, 240))
	var lv_nodes := _count_nodes(lv.hud)
	s.hud_levels = THEME.CLASSIC
	UserSettings.notify_subscribers()
	var lv_classic_nodes := _count_nodes(lv.hud)
	var lv_classic_ok: bool = not (lv.hud.plates["score"] as HudPlate).visible and lv.hud.time_text == "0\"00"
	s.hud_levels = THEME.DEMO
	UserSettings.notify_subscribers()
	var lv_back_nodes := _count_nodes(lv.hud)
	var lv_demo_ok: bool = (lv.hud.plates["score"] as HudPlate).visible and lv.hud.time_text == "0'00\"00"
	lv.free()
	if not lv_classic_ok or not lv_demo_ok or lv_nodes != lv_classic_nodes or lv_nodes != lv_back_nodes:
		err = "nivel vivo: nodes=%d/%d/%d ok=%s/%s" % [
				lv_nodes, lv_classic_nodes, lv_back_nodes, lv_classic_ok, lv_demo_ok]
	# Fase especial.
	if err == "":
		var sp := _special_scene(Vector2i(427, 240))
		var sp_nodes := _count_nodes(sp.hud)
		var demo_time := sp.hud.time_counter_rect()
		s.hud_special = THEME.CLASSIC
		UserSettings.notify_subscribers()
		var sp_classic_nodes := _count_nodes(sp.hud)
		var classic_rings := sp.hud.rings_counter_rect()
		var classic_time := sp.hud.time_counter_rect()
		s.hud_special = THEME.DEMO
		UserSettings.notify_subscribers()
		var sp_back_nodes := _count_nodes(sp.hud)
		var back_time := sp.hud.time_counter_rect()
		sp.free()
		if not demo_time.has_area() or not classic_rings.has_area() or classic_time.has_area() \
				or not back_time.has_area() or sp_nodes != sp_classic_nodes or sp_nodes != sp_back_nodes:
			err = "especial vivo: nodes=%d/%d/%d rects=%s/%s/%s" % [
					sp_nodes, sp_classic_nodes, sp_back_nodes, demo_time, classic_rings, classic_time]
	# Bonus stage.
	if err == "":
		var bn := _bonus_scene(Vector2i(427, 240))
		var bn_nodes := _count_nodes(bn.hud)
		var bn_imgs := bn.images_loaded
		s.hud_bonus = THEME.CLASSIC
		UserSettings.notify_subscribers()
		bn.hud.blits()
		var bn_classic_style := bn.hud.style
		var bn_classic_nodes := _count_nodes(bn.hud)
		var bn_classic_imgs := bn.images_loaded
		s.hud_bonus = THEME.DEMO
		UserSettings.notify_subscribers()
		bn.hud.blits()
		var bn_back_style := bn.hud.style
		var bn_back_nodes := _count_nodes(bn.hud)
		var bn_back_imgs := bn.images_loaded
		bn.audio.stop()
		bn.free()
		if bn_classic_style != &"classic" or bn_back_style != &"demo" \
				or bn_nodes != bn_classic_nodes or bn_nodes != bn_back_nodes \
				or bn_imgs != bn_classic_imgs or bn_imgs != bn_back_imgs:
			err = "bonus vivo: style=%s/%s nodes=%d/%d/%d imgs=%d/%d/%d" % [
					bn_classic_style, bn_back_style, bn_nodes, bn_classic_nodes, bn_back_nodes,
					bn_imgs, bn_classic_imgs, bn_back_imgs]
	_restore(state)
	return true if err == "" else err


func test_classic_en_4_3_16_9_y_21_9_sin_salirse_ni_encimarse() -> Variant:
	var state := _isolate(false)
	UserSettings.active().set_global_hud_style(THEME.CLASSIC)
	var err := ""
	for view: Vector2i in VIEWS:
		var screen := Rect2(Vector2.ZERO, view)
		# Nivel.
		var lv := _level_scene(view)
		lv.player.score = 9999999
		lv.player.rings = 999
		lv.player.lives = 99
		lv.player.act_time = 35940
		lv.hud.tick()
		err = A26._outside(lv.hud, view)
		if err == "" and lv.hud.group_rect("stats").intersects(lv.hud.group_rect("lives")):
			err = "nivel %s: stats pisa lives" % view
		lv.free()
		if err != "":
			break
		# Fase especial.
		var sp := _special_scene(view)
		var rr := sp.hud.rings_counter_rect()
		var tr := sp.hud.time_counter_rect()
		if not rr.has_area() or not Rect2(ScreenMode.safe_rect(view)).encloses(rr) or tr.has_area():
			err = "especial %s: rings=%s time=%s" % [view, rr, tr]
		sp.free()
		if err != "":
			break
		# Bonus stage (también comprueba SCORE con 7 cifras en CLASSIC).
		var bn := _bonus_scene(view)
		bn.run.score = 1234560
		bn.run.rings = 999
		bn.run.blue_orbs = 128
		bn.run.time_left = 9
		bn.run.combo.count = 6
		bn.run.combo.timer = 60
		var blits := bn.hud.blits()
		var label_r := Rect2()
		var digits_r := Rect2()
		for blit: Dictionary in blits:
			if not screen.encloses(blit["rect"]):
				err = "bonus %s: %s fuera %s" % [view, blit["id"], blit["rect"]]
				break
			if blit["id"] == "score_label":
				label_r = blit["rect"]
			elif blit["id"] == "score":
				digits_r = blit["rect"] if digits_r.size == Vector2.ZERO else digits_r.merge(blit["rect"])
		if err == "" and label_r.intersects(digits_r):
			err = "bonus CLASSIC %s: SCORE pisa 7 cifras %s vs %s" % [view, label_r, digits_r]
		bn.audio.stop()
		bn.free()
		if err != "":
			break
	_restore(state)
	return true if err == "" else err


func test_demo_conserva_los_mismos_rectangulos() -> Variant:
	var state := _isolate(false)
	UserSettings.active().set_global_hud_style(THEME.DEMO)
	var err := ""
	# Nivel PC 16:9: placas y grupos idénticos a hud_layouts.json.
	var lv := _level_scene(Vector2i(427, 240))
	var hud: LevelHud = lv.hud
	var want_score := Rect2i(4, 9, 133, 14)
	var want_time := Rect2i(4, 25, 133, 14)
	var want_rings := Rect2i(4, 41, 113, 14)
	if (hud.plates["score"] as HudPlate).rect != want_score \
			or (hud.plates["tiempo"] as HudPlate).rect != want_time \
			or (hud.plates["anillos"] as HudPlate).rect != want_rings \
			or hud.panel.position != Vector2(7, 5):
		err = "nivel DEMO cambió rectángulos: %s %s %s %s" % [
				(hud.plates["score"] as HudPlate).rect,
				(hud.plates["tiempo"] as HudPlate).rect,
				(hud.plates["anillos"] as HudPlate).rect,
				hud.panel.position]
	lv.free()
	# Fase especial 16:9: discos RINGS y TIME exactos.
	if err == "":
		var sp := _special_scene(Vector2i(427, 240))
		var rr := sp.hud.rings_counter_rect()
		var tr := sp.hud.time_counter_rect()
		var want_r := Rect2(13, 86, 76, 82)
		var want_t := Rect2(340, 86, 75, 82)
		if rr != want_r or tr != want_t:
			err = "especial DEMO cambió rectángulos: %s / %s != %s / %s" % [rr, tr, want_r, want_t]
		sp.free()
	_restore(state)
	return true if err == "" else err
