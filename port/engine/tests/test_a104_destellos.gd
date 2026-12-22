extends RefCounted
## Pruebas de A104 / A109 / A127: estrellas blancas de Hyper y estela opcional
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
	var ok := pv.setup(assets, p, OBJ_SONIC, OBJ_SONIC_DEATH, FlightSparklesView.DEFAULT_SPARKLE_HANDLE, DeathEggFallSim.ESCENA_JSON_PATH)
	return {"level": lv, "player": p, "view": pv, "ok": ok}


static func _star_direction() -> PlayerAnimationData.Direction:
	var data := PlayerAnimationData.for_object(STAR_HANDLE)
	if data == null:
		return null
	return data.get_direction(0, 0)


## Etapa (0 pequeña, 1 mediana, 2 grande) según la textura; -1 si no es ninguna.
static func _hyper_stage(tex: Texture2D, star_dir: PlayerAnimationData.Direction) -> int:
	if tex == star_dir.textures[2]:
		return 0
	if tex == star_dir.textures[0]:
		return 1
	if tex != null and tex.get_size() == Vector2(29, 29):
		return 2
	return -1


static func _large_star_error(tex: Texture2D) -> String:
	var img := tex.get_image()
	var visible_pixels := 0
	for y in img.get_height():
		for x in img.get_width():
			var c := img.get_pixel(x, y)
			if c.a <= 0.0:
				continue
			visible_pixels += 1
			if c.r < 1.0 or c.g < 1.0 or c.b < 1.0:
				return "estrella grande: píxel visible no blanco en (%d,%d): %s" % [x, y, str(c)]
	if visible_pixels == 0:
		return "estrella grande vacía"
	# Centro y puntas de la cruz.
	for p: Vector2i in [Vector2i(14, 14), Vector2i(14, 2), Vector2i(2, 14)]:
		if img.get_pixelv(p).a <= 0.0:
			return "estrella grande sin dibujo en %s" % str(p)
	return ""


func test_hyper_tres_estrellas_nacen_crecen_y_se_alejan() -> Variant:
	var st := _isolate()
	var star_dir := _star_direction()
	var ctx := _make_active_setup(UserSettings.DoomsdayForm.HYPER, ScriptedInput.new(), false)
	var lv: FlightLevel = ctx["level"]
	var pv: FlightPlayerView = ctx["view"]
	var sv: FlightSparklesView = pv.sparkles_view

	var err := ""
	if star_dir == null or star_dir.textures.size() < 3:
		err = "no se pudo cargar 'starl 4' (handle %d) con PlayerAnimationData" % STAR_HANDLE
	if err == "" and (not bool(ctx["ok"]) or sv == null or sv.get_parent() != pv):
		err = "FlightPlayerView no creó FlightSparklesView como hija"
	if err == "" and (sv.hyper_stars == null or sv.hyper_stars.get_parent() != sv):
		err = "FlightSparklesView no creó HyperStars como hijo"

	var nodes: Array[Node] = []
	if err == "":
		nodes = sv.hyper_stars.get_children()
	var prev: Array[Dictionary] = [{}, {}, {}]
	var last_birth_angle := NAN
	var births := 0
	var seen_behind := false
	var seen_front := false
	var large_checked := false

	# t = 0 es el estado tras setup, sin ningún tick.
	for t in 80:
		if err != "":
			break
		if t > 0:
			lv.tick()
			pv.tick()
		if sv.visible_hyper_count() != 3 or sv.active_super_count() != 0:
			err = "tick %d: hyper=%d super=%d (esperado 3 y 0)" % [t, sv.visible_hyper_count(), sv.active_super_count()]
			break
		if sv.hyper_stars.get_children() != nodes:
			err = "tick %d: se crearon o cambiaron nodos de estrella" % t
			break

		var center := sv.hyper_center()
		var stages: Array[int] = []
		var born := 0
		for i in 3:
			var sp := sv.hyper_stars.hyper_sprites[i]
			var stage := _hyper_stage(sp.texture, star_dir)
			if stage < 0:
				err = "tick %d: estrella %d con textura desconocida" % [t, i]
				break
			stages.append(stage)
			if stage == 2 and not large_checked:
				large_checked = true
				err = _large_star_error(sp.texture)
				if err == "" and sp.offset != Vector2(-14, -14):
					err = "hotspot de la estrella grande: offset=%s" % str(sp.offset)
				if err != "":
					break

			var delta := sp.position - center
			var dist := delta.length()
			var angle := delta.angle()
			var before: Dictionary = prev[i]
			var is_birth := before.is_empty() and stage == 0 and absf(dist - 14.0) <= 0.8
			if not before.is_empty() and int(before["stage"]) == 2 and stage == 0:
				is_birth = true

			var age := 0
			if is_birth:
				born += 1
				if absf(dist - 14.0) > 0.8:
					err = "tick %d: estrella %d nace a %.2f px (esperado 14)" % [t, i, dist]
					break
				if not is_nan(last_birth_angle):
					# Antihorario en pantalla = ángulo decreciente con Y hacia abajo.
					var turn := angle_difference(last_birth_angle, angle)
					if absf(turn + TAU * 56.0 / 256.0) > deg_to_rad(5.0):
						err = "tick %d: giro entre nacimientos=%.1f° (esperado -78.75°)" % [t, rad_to_deg(turn)]
						break
				last_birth_angle = angle
				births += 1
			elif not before.is_empty():
				age = int(before["age"]) + 1
				if age >= 6:
					err = "tick %d: estrella %d vive más de 6 ticks" % [t, i]
					break
				if dist <= float(before["dist"]):
					err = "tick %d: estrella %d no se aleja: %.2f -> %.2f" % [t, i, float(before["dist"]), dist]
					break
				if absf(angle_difference(float(before["angle"]), angle)) > deg_to_rad(5.0):
					err = "tick %d: estrella %d cambia de dirección durante la vida" % [t, i]
					break

			# Las dos estrellas ya empezadas en setup no tienen edad conocida.
			var known_age := is_birth or (not before.is_empty() and bool(before["known"]))
			if known_age:
				if stage != floori(age / 2.0):
					err = "tick %d: estrella %d con edad %d en etapa %d" % [t, i, age, stage]
					break
				if age == 5 and absf(dist - 36.0) > 0.8:
					err = "tick %d: estrella %d muere a %.2f px (esperado 36)" % [t, i, dist]
					break
				if absf(dist - (14.0 + 22.0 * age / 5.0)) > 0.8:
					err = "tick %d: estrella %d no crece lineal: edad %d, %.2f px" % [t, i, age, dist]
					break

			if delta.y < 0.0:
				seen_behind = true
				if sp.z_index >= pv.sprite.z_index:
					err = "tick %d: estrella %d va arriba y no está detrás (z=%d)" % [t, i, sp.z_index]
					break
			else:
				seen_front = true
				if sp.z_index <= pv.sprite.z_index:
					err = "tick %d: estrella %d va abajo y no está delante (z=%d)" % [t, i, sp.z_index]
					break
			if sp.material != null:
				err = "tick %d: estrella Hyper %d no debe llevar material" % [t, i]
				break
			prev[i] = {"stage": stage, "dist": dist, "angle": angle, "age": age, "known": known_age}
		if err != "":
			break
		stages.sort()
		if stages != [0, 1, 2]:
			err = "tick %d: no hay una estrella de cada tamaño: %s" % [t, str(stages)]
		elif born != (1 if t % 2 == 0 else 0):
			err = "tick %d: nacimientos=%d (esperado uno cada 2 ticks)" % [t, born]

	if err == "" and births < 26:
		err = "pocos nacimientos en 80 ticks: %d" % births
	if err == "" and (not seen_behind or not seen_front):
		err = "no se observaron estrellas delante y detrás: behind=%s front=%s" % [str(seen_behind), str(seen_front)]

	if err == "":
		var s := UserSettings.active()
		s.doomsday_form = UserSettings.DoomsdayForm.SUPER
		s.apply_all(null)
		if sv.visible_hyper_count() != 0:
			err = "al cambiar a SUPER siguen visibles las estrellas Hyper"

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


static func _check_hyper_cycle_step(
	sv: FlightSparklesView,
	star_dir: PlayerAnimationData.Direction,
	tick_idx: int,
	prev: Array[Dictionary],
	label: String
) -> String:
	if sv.visible_hyper_count() != 3:
		return "%s tick %d: hyper=%d (esperado 3)" % [label, tick_idx, sv.visible_hyper_count()]
	var center := sv.hyper_center()
	var stages: Array[int] = []
	var born := 0
	for i in 3:
		var sp := sv.hyper_stars.hyper_sprites[i]
		var stage := _hyper_stage(sp.texture, star_dir)
		if stage < 0:
			return "%s tick %d: estrella %d textura desconocida" % [label, tick_idx, i]
		stages.append(stage)
		var dist := (sp.position - center).length()
		var before: Dictionary = prev[i]
		var is_birth := before.is_empty() and stage == 0 and absf(dist - 14.0) <= 0.8
		if not before.is_empty() and int(before["stage"]) == 2 and stage == 0:
			is_birth = true
		var age := 0
		if is_birth:
			born += 1
		elif not before.is_empty():
			age = int(before["age"]) + 1
			if dist <= float(before["dist"]):
				return "%s tick %d: estrella %d repitió o retrocedió (%.2f -> %.2f)" % [
					label, tick_idx, i, float(before["dist"]), dist
				]
		var known := is_birth or (not before.is_empty() and bool(before["known"]))
		if known and stage != floori(age / 2.0):
			return "%s tick %d: salto de etapa en estrella %d (edad %d, etapa %d)" % [
				label, tick_idx, i, age, stage
			]
		prev[i] = {"stage": stage, "dist": dist, "age": age, "known": known}
	stages.sort()
	if stages != [0, 1, 2]:
		return "%s tick %d: etapas=%s (esperado [0, 1, 2])" % [label, tick_idx, str(stages)]
	if born != (1 if tick_idx % 2 == 0 else 0):
		return "%s tick %d: nacimientos=%d (esperado %d)" % [label, tick_idx, born, 1 if tick_idx % 2 == 0 else 0]
	return ""


func test_no_hay_destellos_en_derrota_victoria_ni_entrada() -> Variant:
	var st := _isolate()
	var err := ""
	var star_dir := _star_direction()
	if star_dir == null or star_dir.textures.size() < 3:
		err = "no se pudo cargar 'starl 4' (handle %d)" % STAR_HANDLE

	# 1. En ENTERING DIRECT (HYPER): visibles desde la entrada y sin cortar ni repetir al pasar a ACTIVE.
	var s := UserSettings.active()
	s.doomsday_form = UserSettings.DoomsdayForm.HYPER
	s.apply_all(null)
	var assets := FlightSceneAssets.load_from_json(SCENE_JSON)
	if err == "":
		var lv_ent := FlightLevel.new()
		lv_ent.auto_step = false
		lv_ent.setup(VIEW_16_9, 1)
		lv_ent.set_spawning_enabled(false)
		lv_ent.set_boss_enabled(false)
		var p_ent := lv_ent.add_player(ScriptedInput.new())
		var pv_ent := FlightPlayerView.new()
		pv_ent.setup(assets, p_ent, OBJ_SONIC, OBJ_SONIC_DEATH, FlightSparklesView.DEFAULT_SPARKLE_HANDLE, DeathEggFallSim.ESCENA_JSON_PATH)
		var prev_d: Array[Dictionary] = [{}, {}, {}]
		var saw_entering := false
		var saw_active := false
		var active_ticks := 0
		for t in 160:
			if t > 0:
				lv_ent.tick()
				pv_ent.tick()
			if p_ent.state == FlightPlayer.State.ENTERING:
				saw_entering = true
			elif p_ent.state == FlightPlayer.State.ACTIVE:
				saw_active = true
				active_ticks += 1
			if pv_ent.sparkles_view.active_super_count() != 0:
				err = "en HYPER apareció estrella Super (tick %d)" % t
				break
			err = _check_hyper_cycle_step(pv_ent.sparkles_view, star_dir, t, prev_d, "DIRECT")
			if err != "" or active_ticks >= 20:
				break
		if err == "" and (not saw_entering or not saw_active):
			err = "DIRECT no pasó de ENTERING a ACTIVE: ent=%s act=%s" % [str(saw_entering), str(saw_active)]
		pv_ent.free()
		lv_ent.free()

	# 2. En ENTERING con jefe: ocultas en WAITING_BOSS; visibles en FLYING_IN, REBOUNDING y ACTIVE sin corte.
	if err == "":
		var lv_wb := FlightLevel.new()
		lv_wb.auto_step = false
		lv_wb.setup(VIEW_16_9, 2)
		lv_wb.set_spawning_enabled(false)
		lv_wb.set_boss_enabled(false)
		var p_wb := lv_wb.add_player(ScriptedInput.new())
		p_wb.set_entry_waits_for_boss(true)
		var pv_wb := FlightPlayerView.new()
		pv_wb.setup(assets, p_wb, OBJ_SONIC, OBJ_SONIC_DEATH, FlightSparklesView.DEFAULT_SPARKLE_HANDLE, DeathEggFallSim.ESCENA_JSON_PATH)
		if pv_wb.sparkles_view.visible_hyper_count() != 0:
			err = "en WAITING_BOSS (setup) hay %d estrellas" % pv_wb.sparkles_view.visible_hyper_count()
		if err == "":
			for t in 10:
				lv_wb.tick()
				pv_wb.tick()
				if pv_wb.sparkles_view.visible_hyper_count() != 0:
					err = "en WAITING_BOSS tick %d hay %d estrellas" % [t, pv_wb.sparkles_view.visible_hyper_count()]
					break
		if err == "":
			p_wb.begin_entry_fly_in()
			var prev_wb: Array[Dictionary] = [{}, {}, {}]
			var saw_fly_in := false
			var saw_rebound := false
			var saw_wb_active := false
			var wb_active_ticks := 0
			var cycle_t := 0
			for step in 220:
				if p_wb.entry_phase == FlightPlayer.EntryPhase.FLYING_IN and p_wb.x_sub >= PhysicsConstants.FLIGHT_ENTRY_TARGET_X_SUB + 20 * PhysicsConstants.SUBPIXELS_PER_PIXEL:
					p_wb.begin_entry_rebound()
				lv_wb.tick()
				pv_wb.tick()
				if p_wb.state == FlightPlayer.State.ENTERING:
					if p_wb.entry_phase == FlightPlayer.EntryPhase.FLYING_IN:
						saw_fly_in = true
					elif p_wb.entry_phase == FlightPlayer.EntryPhase.REBOUNDING:
						saw_rebound = true
				elif p_wb.state == FlightPlayer.State.ACTIVE:
					saw_wb_active = true
					wb_active_ticks += 1
				err = _check_hyper_cycle_step(pv_wb.sparkles_view, star_dir, cycle_t, prev_wb, "BOSS_ENTRY")
				cycle_t += 1
				if err != "" or wb_active_ticks >= 20:
					break
			if err == "" and (not saw_fly_in or not saw_rebound or not saw_wb_active):
				err = "fases incompletas en BOSS_ENTRY: fly=%s reb=%s act=%s" % [
					str(saw_fly_in), str(saw_rebound), str(saw_wb_active)
				]
		pv_wb.free()
		lv_wb.free()

	# 3. En DEFEATED (HYPER): siguen ocultas.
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

	# 4. En VICTORY (HYPER): visibles y sin cortar el ciclo hasta que Sonic sale; luego ocultas.
	if err == "":
		var ctx_v := _make_active_setup(UserSettings.DoomsdayForm.HYPER, ScriptedInput.new())
		var lv_v: FlightLevel = ctx_v["level"]
		var p_v: FlightPlayer = ctx_v["player"]
		var pv_v: FlightPlayerView = ctx_v["view"]
		var prev_v: Array[Dictionary] = [{}, {}, {}]
		var cycle_v := 0
		err = _check_hyper_cycle_step(pv_v.sparkles_view, star_dir, cycle_v, prev_v, "VICTORY")
		cycle_v += 1
		if err == "":
			lv_v.tick()
			pv_v.tick()
			err = _check_hyper_cycle_step(pv_v.sparkles_view, star_dir, cycle_v, prev_v, "VICTORY")
			cycle_v += 1
		if err == "":
			p_v.trigger_victory()
			var victory_visible_ticks := 0
			for _t in 600:
				lv_v.tick()
				pv_v.tick()
				if p_v.victory_exited_screen:
					if pv_v.sparkles_view.visible_hyper_count() != 0:
						err = "tras salir en VICTORY (HYPER) siguen visibles %d estrellas" % pv_v.sparkles_view.visible_hyper_count()
					break
				err = _check_hyper_cycle_step(pv_v.sparkles_view, star_dir, cycle_v, prev_v, "VICTORY")
				cycle_v += 1
				victory_visible_ticks += 1
				if err != "":
					break
			if err == "" and (not p_v.victory_exited_screen or victory_visible_ticks == 0):
				err = "VICTORY no salió correctamente: exited=%s ticks=%d" % [
					str(p_v.victory_exited_screen), victory_visible_ticks
				]
		pv_v.free()
		lv_v.free()

	# 5. En DEFEATED (SUPER): desaparecen las estrellas activas.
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
