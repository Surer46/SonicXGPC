extends RefCounted
## Pruebas de A104 / A109: estrellas orbitales blancas de Hyper y estela opcional
## de estrellas blancas de Super en The Doomsday (FlightSparklesView integrada
## en FlightPlayerView).

const VIEW_16_9 := Vector2i(427, 240)
const VIEW_16_10 := Vector2i(384, 240)
const VIEW_4_3 := Vector2i(320, 224)
const ALL_VIEWS := [VIEW_16_9, VIEW_16_10, VIEW_4_3]
const SCENE_JSON := "res://assets/doomsday/escena.json"
const OPTIONS_SCENE := preload("res://menus/options/options_screen.tscn")
const OBJ_SONIC := 768
const OBJ_SONIC_DEATH := 727
const STAR_HANDLE := 903
const TEST_CONFIG := "user://test_a104_settings.cfg"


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
	var s := UserSettings.active()
	var prev_form := s.doomsday_form
	var prev_super_stars := s.super_stars
	ScreenMode.config_path = TEST_CONFIG
	DirAccess.remove_absolute(TEST_CONFIG)
	TouchAvailability.reset_runtime_state()
	TouchAvailability.force_mobile = false
	TouchAvailability.force_touchscreen = false
	GamepadIcons.reset_overrides()
	UiInputHints.reset_runtime_state()
	s.reset_to_defaults()
	s.apply_all(null)
	return {
		"config_path": prev_cfg,
		"doomsday_form": prev_form,
		"super_stars": prev_super_stars,
	}


static func _restore(state: Dictionary) -> void:
	DirAccess.remove_absolute(TEST_CONFIG)
	ScreenMode.config_path = str(state["config_path"])
	TouchAvailability.reset_runtime_state()
	GamepadIcons.reset_overrides()
	UiInputHints.reset_runtime_state()
	var s := UserSettings.active()
	s.reset_to_defaults()
	s.doomsday_form = state["doomsday_form"] as UserSettings.DoomsdayForm
	s.super_stars = bool(state["super_stars"])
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


static func _make_active_setup(form: UserSettings.DoomsdayForm, inp: InputSource, super_stars := true) -> Dictionary:
	var s := UserSettings.active()
	s.doomsday_form = form
	s.super_stars = super_stars
	s.apply_all(null)

	var lv := FlightLevel.new()
	lv.auto_step = false
	lv.setup(VIEW_16_9, 104)
	lv.set_spawning_enabled(false)
	lv.set_boss_enabled(false)
	var p := lv.add_player(ScriptedInput.new())
	while p.state == FlightPlayer.State.ENTERING:
		lv.tick()
	p.input_source = inp

	var assets := FlightSceneAssets.load_from_json(SCENE_JSON)
	var pv := FlightPlayerView.new()
	var ok := pv.setup(assets, p, OBJ_SONIC, OBJ_SONIC_DEATH)
	return {"level": lv, "player": p, "view": pv, "ok": ok}


static func _star_direction() -> PlayerAnimationData.Direction:
	var data := PlayerAnimationData.for_object(STAR_HANDLE)
	if data == null:
		return null
	return data.get_direction(0, 0)


func test_hyper_tres_estrellas_blancas_orbita_12_ticks_y_desfase() -> Variant:
	var st := _isolate()
	var star_dir := _star_direction()
	var ctx := _make_active_setup(UserSettings.DoomsdayForm.HYPER, ScriptedInput.new(), false)
	var lv: FlightLevel = ctx["level"]
	var pv: FlightPlayerView = ctx["view"]
	var sv: FlightSparklesView = pv.sparkles_view

	var err := ""
	if star_dir == null or star_dir.textures.is_empty():
		err = "no se pudo cargar 'starl 4' (handle %d) con PlayerAnimationData" % STAR_HANDLE
	if err == "" and (not bool(ctx["ok"]) or sv == null or sv.get_parent() != pv):
		err = "FlightPlayerView no creó FlightSparklesView como hija"

	if err == "":
		if FlightSparklesView.HYPER_ORBIT_PERIOD_TICKS != 18:
			err = "HYPER_ORBIT_PERIOD_TICKS=%d (esperado 18)" % FlightSparklesView.HYPER_ORBIT_PERIOD_TICKS
		elif absf(FlightSparklesView.HYPER_RADIUS_PX - 30.0) > 0.001:
			err = "HYPER_RADIUS_PX=%.2f (esperado 30.0)" % FlightSparklesView.HYPER_RADIUS_PX

	if err == "":
		var count0 := sv.visible_hyper_count()
		var super0 := sv.active_super_count()
		if count0 != 3 or super0 != 0:
			err = "tras setup en HYPER (con SUPER STARS OFF) se esperan 3 estrellas y 0 super: hyper=%d super=%d" % [count0, super0]

	var star_tex_set: Dictionary = {}
	if star_dir != null:
		for tex in star_dir.textures:
			star_tex_set[tex] = true

	var seen_textures: Dictionary = {}
	var seen_behind := false
	var seen_front := false
	var angle_start := sv.hyper_angle if sv != null else 0.0
	var prev_angle := angle_start
	var phase_step := floori(float(star_dir.textures.size()) / 3.0) if star_dir != null else 0

	if err == "":
		for t in 18:
			lv.tick()
			pv.tick()
			if sv.visible_hyper_count() != 3:
				err = "tick %d: estrellas Hyper visibles=%d (esperado 3)" % [t, sv.visible_hyper_count()]
				break
			var expected_angle := fposmod(angle_start + float(t + 1) * (TAU / 18.0), TAU)
			if absf(angle_difference(sv.hyper_angle, expected_angle)) > 0.001:
				err = "tick %d: ángulo=%.4f esperado=%.4f" % [t, sv.hyper_angle, expected_angle]
				break
			if t < 17 and is_equal_approx(sv.hyper_angle, prev_angle):
				err = "tick %d: el ángulo no avanzó" % t
				break
			prev_angle = sv.hyper_angle

			var center := sv.hyper_center()
			var frame0 := sv.hyper_frame_index(0)
			for i in 3:
				var sp := sv.hyper_sprites[i]
				var ang_i := sv.hyper_sparkle_angle(i)
				var ang_next := sv.hyper_sparkle_angle((i + 1) % 3)
				var diff := fposmod(ang_next - ang_i, TAU)
				if absf(diff - (TAU / 3.0)) > 0.001:
					err = "tick %d: separación entre %d y %d = %.4f (esperado 120°)" % [t, i, (i + 1) % 3, diff]
					break
				var dist := sp.position.distance_to(center)
				if absf(dist - 30.0) > 1.5:
					err = "tick %d: radio estrella %d = %.2f (esperado ~30.0)" % [t, i, dist]
					break
				if sin(ang_i) < -0.05:
					seen_behind = true
					if sp.z_index >= pv.sprite.z_index:
						err = "tick %d: estrella superior %d no está detrás de Sonic (z=%d)" % [t, i, sp.z_index]
						break
				elif sin(ang_i) > 0.05:
					seen_front = true
					if sp.z_index <= pv.sprite.z_index:
						err = "tick %d: estrella inferior %d no está delante de Sonic (z=%d)" % [t, i, sp.z_index]
						break
				if sp.material != null:
					err = "tick %d: estrella Hyper %d no debe llevar material de HyperPalette" % [t, i]
					break
				if not star_tex_set.has(sp.texture):
					err = "tick %d: estrella Hyper %d no usa textura de 'starl 4'" % [t, i]
					break
				var expected_frame := (frame0 + i * phase_step) % star_dir.textures.size()
				if sv.hyper_frame_index(i) != expected_frame:
					err = "tick %d: desfase incorrecto estrella %d: frame=%d esperado=%d" % [
						t, i, sv.hyper_frame_index(i), expected_frame
					]
					break
				if sp.texture != star_dir.textures[expected_frame]:
					err = "tick %d: textura estrella %d no coincide con frame desfasado %d" % [t, i, expected_frame]
					break
				seen_textures[sp.texture] = true
			if err != "":
				break

	if err == "" and absf(angle_difference(sv.hyper_angle, angle_start)) > 0.001:
		err = "tras 18 ticks el ángulo no dio una vuelta completa: start=%.4f end=%.4f" % [angle_start, sv.hyper_angle]
	if err == "" and (not seen_behind or not seen_front):
		err = "no se observaron ambas mitades de órbita: behind=%s front=%s" % [str(seen_behind), str(seen_front)]
	if err == "" and seen_textures.size() < 4:
		err = "las estrellas Hyper no recorrieron 'starl 4' (texturas vistas=%d)" % seen_textures.size()

	pv.free()
	lv.free()
	_restore(st)
	return true if err == "" else err


func test_super_estela_una_estrella_intervalos_deriva_y_desaparece() -> Variant:
	var st := _isolate()
	var star_dir := _star_direction()
	var star_tex_set: Dictionary = {}
	if star_dir != null:
		for tex in star_dir.textures:
			star_tex_set[tex] = true

	var inp := ScriptedInput.new()
	# 40 ticks sin impulso, luego impulso en tick 40 (jump_pressed), luego ticks libres.
	for i in 120:
		var jp := (i == 40)
		inp.frames.append(InputState.make(false, false, false, false, jp, jp))

	var ctx := _make_active_setup(UserSettings.DoomsdayForm.SUPER, inp, true)
	var lv: FlightLevel = ctx["level"]
	var p: FlightPlayer = ctx["player"]
	var pv: FlightPlayerView = ctx["view"]
	var sv: FlightSparklesView = pv.sparkles_view

	var err := ""
	if star_dir == null or star_dir.textures.is_empty():
		err = "no se pudo cargar 'starl 4' (handle %d)" % STAR_HANDLE

	# 1. Vuelo normal sin impulso (40 ticks): sale cada 18 ticks (0, 18, 36),
	#    a ~36 px detrás de Sonic, blanca ('starl 4', sin material), deriva -2 px/tick
	#    y desaparece al acabar su animación.
	var normal_spawns: Array[int] = []
	var tracked_sprite: Sprite2D = null
	var tracked_started := false
	var tracked_prev_x := 0.0
	var tracked_alive_ticks := 0
	var tracked_max_active := 0

	if err == "":
		for t in 40:
			var before_ids: Dictionary = {}
			for e in sv.super_entries:
				before_ids[e["sprite"]] = true

			lv.tick()
			pv.tick()

			if sv.visible_hyper_count() != 0:
				err = "en SUPER apareció estrella Hyper (tick=%d)" % t
				break
			if sv.active_super_count() > tracked_max_active:
				tracked_max_active = sv.active_super_count()

			for e in sv.super_entries:
				var sp: Sprite2D = e["sprite"]
				if not before_ids.has(sp):
					normal_spawns.append(t)
					var expected_x := float(roundi(p.x_px())) - 36.0
					if absf(sp.position.x - expected_x) > 0.5:
						err = "tick %d: estrella Super x=%.1f esperada=%.1f" % [t, sp.position.x, expected_x]
						break
					if sp.z_index >= pv.sprite.z_index:
						err = "tick %d: estrella Super no está detrás de Sonic (z=%d)" % [t, sp.z_index]
						break
					if sp.material != null:
						err = "tick %d: estrella Super no debe llevar material" % t
						break
					if not star_tex_set.has(sp.texture) or sp.texture != star_dir.textures[0]:
						err = "tick %d: estrella Super no inicia en frame 0 de 'starl 4'" % t
						break
					if not tracked_started:
						tracked_started = true
						tracked_sprite = sp
						tracked_prev_x = sp.position.x
						tracked_alive_ticks = 1
				elif tracked_started and is_instance_valid(tracked_sprite) and sp == tracked_sprite:
					if absf((tracked_prev_x - sp.position.x) - 2.0) > 0.001:
						err = "tick %d: deriva X=%.2f (esperado 2.0 px/tick a la izquierda)" % [t, tracked_prev_x - sp.position.x]
						break
					tracked_prev_x = sp.position.x
					tracked_alive_ticks += 1
			if err != "":
				break

	if err == "":
		if normal_spawns != [0, 18, 36]:
			err = "spawns en vuelo normal=%s (esperado [0, 18, 36])" % str(normal_spawns)
		elif tracked_max_active != 1:
			err = "en vuelo normal debe haber como máximo 1 estrella Super viva, hubo %d" % tracked_max_active
		elif not tracked_started or is_instance_valid(tracked_sprite):
			err = "la primera estrella Super no se liberó tras acabar su animación"
		elif tracked_alive_ticks < 6 or tracked_alive_ticks > 20:
			err = "duración anómala de la primera estrella Super: %d ticks" % tracked_alive_ticks

	# 2. Durante el impulso (ticks 40..69): sale cada 9 ticks.
	var boost_spawns: Array[int] = []
	if err == "":
		for bt in 30:
			var before_ids: Dictionary = {}
			for e in sv.super_entries:
				before_ids[e["sprite"]] = true

			lv.tick()
			pv.tick()

			var newly := false
			for e in sv.super_entries:
				var sp: Sprite2D = e["sprite"]
				if not before_ids.has(sp):
					newly = true
					break
			if newly and p.boost_timer > 0:
				boost_spawns.append(bt)

	if err == "":
		if boost_spawns.size() < 3:
			err = "se esperaban al menos 3 estrellas en impulso, hubo %s" % str(boost_spawns)
		else:
			for i in range(1, boost_spawns.size()):
				if boost_spawns[i] - boost_spawns[i - 1] != 9:
					err = "intervalo en impulso != 9 ticks: %s" % str(boost_spawns)
					break

	pv.free()
	lv.free()
	_restore(st)
	return true if err == "" else err


func test_super_stars_opcion_en_vivo_persistencia_y_opciones() -> Variant:
	var st := _isolate()
	var err := ""

	# 1. Fábrica = ON, guarda/carga OFF, valor inválido = ON.
	var s_def := UserSettings.new()
	if not s_def.super_stars:
		err = "super_stars debe ser ON (true) de fábrica"
	if err == "":
		s_def.super_stars = false
		var saved := s_def.save_to(TEST_CONFIG)
		var loaded := UserSettings.new()
		var ok_load := loaded.load_from(TEST_CONFIG)
		if not saved or not ok_load or loaded.super_stars:
			err = "guardar/cargar super_stars=false falló: saved=%s ok=%s val=%s" % [
				str(saved), str(ok_load), str(loaded.super_stars)
			]
	if err == "":
		var cfg := ConfigFile.new()
		cfg.set_value("game", "super_stars", "quizas")
		cfg.save(TEST_CONFIG)
		var s_bad := UserSettings.new()
		s_bad.load_from(TEST_CONFIG)
		if not s_bad.super_stars:
			err = "valor inválido de super_stars no conservó fábrica (true)"

	# 2. Aplicación en vivo en FlightSparklesView (OFF quita y bloquea estela de Super).
	if err == "":
		var ctx := _make_active_setup(UserSettings.DoomsdayForm.SUPER, ScriptedInput.new(), true)
		var lv: FlightLevel = ctx["level"]
		var pv: FlightPlayerView = ctx["view"]
		var sv: FlightSparklesView = pv.sparkles_view
		var s := UserSettings.active()

		lv.tick()
		pv.tick()
		if sv.active_super_count() != 1:
			err = "con SUPER STARS ON debe aparecer estrella en tick 0, hubo %d" % sv.active_super_count()

		if err == "":
			s.super_stars = false
			s.apply_all(null)
			if sv.active_super_count() != 0:
				err = "al pasar SUPER STARS a OFF no se limpió la estela activa"
		if err == "":
			for t in 30:
				lv.tick()
				pv.tick()
				if sv.active_super_count() != 0:
					err = "con SUPER STARS OFF salió estrella en tick %d" % t
					break
		if err == "":
			s.super_stars = true
			s.apply_all(null)
			lv.tick()
			pv.tick()
			if sv.active_super_count() != 1:
				err = "al reactivar SUPER STARS no volvió a salir estrella"

		# 3. Fila en OPTIONS -> GAME justo debajo de DOOMSDAY FORM, sin solapes.
		if err == "":
			for view: Vector2i in ALL_VIEWS:
				var bounds := Rect2(Vector2.ZERO, Vector2(view))
				var opt: OptionsScreen = OPTIONS_SCENE.instantiate()
				opt.auto_step = false
				opt.auto_change_scene = false
				opt.setup(view, false, s, TEST_CONFIG)
				opt.handle_input(_joy(JOY_BUTTON_RIGHT_SHOULDER, true))
				opt.handle_input(_joy(JOY_BUTTON_RIGHT_SHOULDER, true))
				var rows := opt.visible_row_ids()
				if rows.size() < 2 or rows[0] != "doomsday_form" or rows[1] != "super_stars":
					err = "SUPER STARS no está justo debajo de DOOMSDAY FORM en %s: %s" % [str(view), str(rows)]
					opt.free()
					break
				var row := opt.option_row("super_stars")
				if row == null or row.label != "SUPER STARS" or row.value_text != "ON":
					err = "fila SUPER STARS inválida en %s" % str(view)
					opt.free()
					break
				var rects := opt.all_visible_text_rects()
				for i in rects.size():
					if not bounds.encloses(rects[i]):
						err = "rect %d se sale en %s" % [i, str(view)]
						break
					for j in range(i + 1, rects.size()):
						if rects[i].intersects(rects[j]):
							err = "solape en GAME %s" % str(view)
							break
					if err != "":
						break
				if err != "":
					opt.free()
					break
				# Bajar a fila SUPER STARS y cambiar a OFF -> aplica en vivo.
				opt.handle_input(_key(KEY_DOWN, true))
				opt.handle_input(_key(KEY_RIGHT, true))
				if s.super_stars or row.value_text != "OFF" or sv.super_stars_enabled:
					err = "cambiar SUPER STARS a OFF en OPTIONS no aplicó en vivo en %s" % str(view)
					opt.free()
					break
				# Volver a ON para la siguiente vista.
				opt.handle_input(_key(KEY_LEFT, true))
				if not s.super_stars or row.value_text != "ON" or not sv.super_stars_enabled:
					err = "volver SUPER STARS a ON en OPTIONS falló en %s" % str(view)
					opt.free()
					break
				opt.free()

		pv.free()
		lv.free()

	_restore(st)
	return true if err == "" else err


func test_no_hay_destellos_en_derrota_victoria_ni_entrada() -> Variant:
	var st := _isolate()
	var err := ""

	# 1. En ENTERING (HYPER): no visibles.
	var s := UserSettings.active()
	s.doomsday_form = UserSettings.DoomsdayForm.HYPER
	s.apply_all(null)
	var lv_ent := FlightLevel.new()
	lv_ent.auto_step = false
	lv_ent.setup(VIEW_16_9, 1)
	lv_ent.set_spawning_enabled(false)
	lv_ent.set_boss_enabled(false)
	var p_ent := lv_ent.add_player(ScriptedInput.new())
	var assets := FlightSceneAssets.load_from_json(SCENE_JSON)
	var pv_ent := FlightPlayerView.new()
	pv_ent.setup(assets, p_ent, OBJ_SONIC, OBJ_SONIC_DEATH)
	lv_ent.tick()
	pv_ent.tick()
	if pv_ent.sparkles_view.visible_hyper_count() != 0 or pv_ent.sparkles_view.active_super_count() != 0:
		err = "en ENTERING no debe haber destellos: hyper=%d super=%d" % [
			pv_ent.sparkles_view.visible_hyper_count(), pv_ent.sparkles_view.active_super_count()
		]
	pv_ent.free()
	lv_ent.free()

	# 2. En DEFEATED y VICTORY (HYPER).
	if err == "":
		var ctx_h := _make_active_setup(UserSettings.DoomsdayForm.HYPER, ScriptedInput.new())
		var lv_h: FlightLevel = ctx_h["level"]
		var p_h: FlightPlayer = ctx_h["player"]
		var pv_h: FlightPlayerView = ctx_h["view"]
		lv_h.tick()
		pv_h.tick()
		p_h.trigger_defeat()
		lv_h.tick()
		pv_h.tick()
		if pv_h.sparkles_view.visible_hyper_count() != 0:
			err = "en DEFEATED (HYPER) siguen visibles %d estrellas" % pv_h.sparkles_view.visible_hyper_count()
		pv_h.free()
		lv_h.free()

	if err == "":
		var ctx_v := _make_active_setup(UserSettings.DoomsdayForm.HYPER, ScriptedInput.new())
		var lv_v: FlightLevel = ctx_v["level"]
		var p_v: FlightPlayer = ctx_v["player"]
		var pv_v: FlightPlayerView = ctx_v["view"]
		lv_v.tick()
		pv_v.tick()
		p_v.trigger_victory()
		lv_v.tick()
		pv_v.tick()
		if pv_v.sparkles_view.visible_hyper_count() != 0:
			err = "en VICTORY (HYPER) siguen visibles %d estrellas" % pv_v.sparkles_view.visible_hyper_count()
		pv_v.free()
		lv_v.free()

	# 3. En DEFEATED (SUPER): desaparecen las estrellas activas.
	if err == "":
		var ctx_s := _make_active_setup(UserSettings.DoomsdayForm.SUPER, ScriptedInput.new(), true)
		var lv_s: FlightLevel = ctx_s["level"]
		var p_s: FlightPlayer = ctx_s["player"]
		var pv_s: FlightPlayerView = ctx_s["view"]
		lv_s.tick()
		pv_s.tick()
		var had_super := pv_s.sparkles_view.active_super_count() > 0
		p_s.trigger_defeat()
		lv_s.tick()
		pv_s.tick()
		if not had_super or pv_s.sparkles_view.active_super_count() != 0:
			err = "en DEFEATED (SUPER) fallo al limpiar estela: had=%s now=%d" % [
				str(had_super), pv_s.sparkles_view.active_super_count()
			]
		pv_s.free()
		lv_s.free()

	_restore(st)
	return true if err == "" else err
