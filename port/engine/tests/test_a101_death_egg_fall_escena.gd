extends RefCounted
## Pruebas de A101/A114: escena de la cinemática Death Egg Fall y su enlace desde The Doomsday.

const DOOMSDAY_SCENE := preload("res://levels/the_doomsday/flight/the_doomsday.tscn")
const DEATH_EGG_FALL_SCENE := preload("res://levels/the_doomsday/death_egg_fall/death_egg_fall.tscn")
const DEATH_EGG_FALL_PATH := "res://levels/the_doomsday/death_egg_fall/death_egg_fall.tscn"
const FINAL_FALL_1_PATH := "res://levels/final_fall/act_1/final_fall_1.tscn"
const MUSIC_ID := "metal_attacks_cutscene_2007"
const EXPECTED_BG := Color8(64, 64, 224)
const VIEW_16_9 := Vector2i(427, 240)
const VIEW_16_10 := Vector2i(384, 240)
const VIEW_4_3 := Vector2i(320, 224)
const ALL_VIEWS := [VIEW_16_9, VIEW_16_10, VIEW_4_3]
const MAX_TICKS := 3000


func _key_event(keycode: Key, pressed: bool = true) -> InputEventKey:
	var ev := InputEventKey.new()
	ev.keycode = keycode
	ev.physical_keycode = keycode
	ev.pressed = pressed
	return ev


func _action_event(action: StringName, pressed: bool = true) -> InputEventAction:
	var ev := InputEventAction.new()
	ev.action = action
	ev.pressed = pressed
	return ev


func _joy_button_event(button: JoyButton, pressed: bool = true) -> InputEventJoypadButton:
	var ev := InputEventJoypadButton.new()
	ev.button_index = button
	ev.pressed = pressed
	return ev


func _touch_event(pressed: bool = true) -> InputEventScreenTouch:
	var ev := InputEventScreenTouch.new()
	ev.position = Vector2(100, 100)
	ev.pressed = pressed
	return ev


func test_victoria_de_the_doomsday_pide_death_egg_fall_sin_tocar_catalogo() -> Variant:
	var sc := DOOMSDAY_SCENE.instantiate()
	sc.auto_change_scene = false
	var requested: Array[String] = []
	sc.next_scene_requested.connect(func(path: String) -> void:
		requested.append(path)
	)
	sc._on_victory_finished()
	sc.free()

	var catalog_next := ActCatalog.next_act_scene("res://levels/the_doomsday/flight/the_doomsday.tscn")
	if requested != [DEATH_EGG_FALL_PATH]:
		return "The Doomsday pidió %s en vez de %s" % [str(requested), DEATH_EGG_FALL_PATH]
	if catalog_next != FINAL_FALL_1_PATH:
		return "ActCatalog cambió su siguiente acto de The Doomsday: %s" % catalog_next
	return true


func test_termina_con_la_simulacion_y_pide_final_fall_1() -> Variant:
	var ref_sim := DeathEggFallSim.new()
	var expected_ticks := 0
	while not ref_sim.is_finished() and expected_ticks < MAX_TICKS:
		ref_sim.step()
		expected_ticks += 1
	if not ref_sim.is_finished():
		return "la simulación de referencia no terminó en %d ticks" % MAX_TICKS

	var audio := GameAudio.new()
	var sc := DEATH_EGG_FALL_SCENE.instantiate()
	sc.auto_change_scene = false
	sc.auto_step = false
	var requested: Array[String] = []
	sc.next_scene_requested.connect(func(path: String) -> void:
		requested.append(path)
	)
	sc.setup(VIEW_16_9, false, audio)

	var music_before := audio.current_music_id()
	var loop_before := audio.is_music_looping()
	var initial_db: float = audio.music_player().volume_db
	var expected_initial_db: float = linear_to_db(float(DeathEggFallSim.MUSIC_INITIAL_VOLUME) / 100.0)
	var stream_loop := true
	if audio._music_player != null and audio._music_player.stream is AudioStreamOggVorbis:
		stream_loop = (audio._music_player.stream as AudioStreamOggVorbis).loop

	var seen_effects: Array[String] = []
	var requested_sounds: Array[String] = []
	sc.sim().sound_requested.connect(func(id: String) -> void:
		requested_sounds.append(id)
	)
	var music_stopped_before_end := false
	var min_db := initial_db
	for _i in MAX_TICKS:
		sc.step()
		var last_fx := audio.last_effect_id()
		if last_fx != "" and not (last_fx in seen_effects):
			seen_effects.append(last_fx)
		min_db = minf(min_db, audio.music_player().volume_db)
		if not audio.is_music_playing() and not sc.is_finished():
			music_stopped_before_end = true
		if sc.is_finished():
			break

	var ticks_done: int = sc.tick_count()
	var finished: bool = sc.is_finished()
	var sim_finished: bool = sc.sim() != null and sc.sim().is_finished()
	var music_after := audio.current_music_id()
	var playing_after := audio.is_music_playing()
	var final_db: float = audio.music_player().volume_db
	var loaded_fx_count := 0
	for p in audio.effect_players():
		if p != null and p.stream != null:
			loaded_fx_count += 1

	sc.step()
	var requested_count := requested.size()

	sc.free()
	audio.free()

	if music_before != MUSIC_ID or loop_before or stream_loop:
		return "música inicial inválida: id=%s loop=%s stream_loop=%s" % [music_before, str(loop_before), str(stream_loop)]
	if absf(initial_db - expected_initial_db) > 0.05:
		return "volumen inicial inválido: db=%s esperado=%s" % [str(initial_db), str(expected_initial_db)]
	if not finished or not sim_finished or ticks_done != expected_ticks:
		return "no terminó junto con la simulación: finished=%s sim=%s ticks=%d esperado=%d" % [
			str(finished), str(sim_finished), ticks_done, expected_ticks
		]
	if requested != [FINAL_FALL_1_PATH] or requested_count != 1:
		return "ruta pedida inválida al terminar: %s (count=%d)" % [str(requested), requested_count]
	if playing_after or music_after != "":
		return "no detuvo la música al terminar: playing=%s id=%s" % [str(playing_after), music_after]
	if not music_stopped_before_end or min_db > -79.0 or final_db > -79.0:
		return "no bajó el volumen ni detuvo la música antes del final: stopped_early=%s min_db=%s final_db=%s" % [
			str(music_stopped_before_end), str(min_db), str(final_db)
		]
	# son3k_003b y 39short se piden en el mismo tick; verificamos las señales y que
	# GameAudio cargó los 5 efectos en sus reproductores.
	for req_fx in [DeathEggFallSim.SFX_METAL_ENTRY, DeathEggFallSim.SFX_LASER_1, DeathEggFallSim.SFX_LASER_2]:
		if not (req_fx in requested_sounds):
			return "la simulación no pidió efecto %s; pedidos=%s" % [req_fx, str(requested_sounds)]
	if loaded_fx_count != 5 or not (DeathEggFallSim.SFX_METAL_ENTRY in seen_effects) or not (DeathEggFallSim.SFX_LASER_2 in seen_effects):
		return "GameAudio no cargó todos los efectos: count=%d last_seen=%s" % [loaded_fx_count, str(seen_effects)]
	return true


func test_physics_process_avanza_ticks() -> Variant:
	var audio := GameAudio.new()
	var sc := DEATH_EGG_FALL_SCENE.instantiate()
	sc.auto_change_scene = false
	var requested: Array[String] = []
	sc.next_scene_requested.connect(func(path: String) -> void:
		requested.append(path)
	)
	sc.setup(VIEW_16_9, false, audio)
	for _i in MAX_TICKS:
		sc._physics_process(1.0 / 60.0)
		if sc.is_finished():
			break
	var ticks_done: int = sc.tick_count()
	var finished: bool = sc.is_finished()
	sc.free()
	audio.free()

	if not finished or ticks_done <= 0 or requested != [FINAL_FALL_1_PATH]:
		return "_physics_process no completó la cinemática: finished=%s ticks=%d req=%s" % [
			str(finished), ticks_done, str(requested)
		]
	return true


func test_saltar_con_confirmar_y_otros_controles_termina_antes() -> Variant:
	var cases: Array[Dictionary] = [
		{"name": "menu_accept", "event": _action_event(&"menu_accept", true)},
		{"name": "enter", "event": _key_event(KEY_ENTER, true)},
		{"name": "start", "event": _joy_button_event(JOY_BUTTON_START, true)},
		{"name": "touch", "event": _touch_event(true)},
		{"name": "key_p", "event": _key_event(KEY_P, true)},
	]
	for case_data in cases:
		var audio := GameAudio.new()
		var sc := DEATH_EGG_FALL_SCENE.instantiate()
		sc.auto_change_scene = false
		sc.auto_step = false
		var requested: Array[String] = []
		sc.next_scene_requested.connect(func(path: String) -> void:
			requested.append(path)
		)
		sc.setup(VIEW_16_9, false, audio)
		sc.step()
		sc._input(case_data["event"] as InputEvent)
		var ticks_after: int = sc.tick_count()
		var finished: bool = sc.is_finished()
		var sim_finished: bool = sc.sim() != null and sc.sim().is_finished()
		var playing_after := audio.is_music_playing()
		sc.free()
		audio.free()
		if not finished or not sim_finished or ticks_after != 1:
			return "no saltó con %s: finished=%s sim=%s ticks=%d" % [
				case_data["name"], str(finished), str(sim_finished), ticks_after
			]
		if requested != [FINAL_FALL_1_PATH]:
			return "al saltar con %s pidió %s en vez de %s" % [case_data["name"], str(requested), FINAL_FALL_1_PATH]
		if playing_after:
			return "no detuvo la música al saltar con %s" % case_data["name"]

	var audio_ignore := GameAudio.new()
	var sc_ignore := DEATH_EGG_FALL_SCENE.instantiate()
	sc_ignore.auto_change_scene = false
	sc_ignore.auto_step = false
	sc_ignore.setup(VIEW_16_9, false, audio_ignore)
	sc_ignore._input(_key_event(KEY_A, true))
	sc_ignore._input(_key_event(KEY_ESCAPE, true))
	sc_ignore._input(_key_event(KEY_F1, true))
	var skipped_by_unrelated: bool = sc_ignore.is_finished()
	sc_ignore.free()
	audio_ignore.free()
	if skipped_by_unrelated:
		return "una tecla ajena (A, ESC o F1) saltó la cinemática"

	UiInputHints.reset_runtime_state()
	TouchAvailability.reset_runtime_state()
	return true


func test_fondo_y_ayuda_skip_en_todos_los_aspectos() -> Variant:
	UiInputHints.observe_input(_key_event(KEY_ENTER, true))
	var audio := GameAudio.new()
	var sc := DEATH_EGG_FALL_SCENE.instantiate()
	sc.auto_change_scene = false
	sc.auto_step = false
	sc.setup(ALL_VIEWS[0], false, audio)
	var hints: UiInputHints = sc.input_hints()
	for _i in 700:
		if hints != null and hints.visible:
			break
		sc.step()
		if sc.is_finished():
			break
	for view in ALL_VIEWS:
		sc.resize_view(view)
		var bg: ColorRect = sc.background_rect()
		var bg_color: Color = bg.color if bg != null else Color.TRANSPARENT
		var bg_rect: Rect2 = Rect2(bg.position, bg.size) if bg != null else Rect2()
		var hints_visible: bool = hints != null and hints.visible
		var select_label := hints.get_node_or_null("SelectLabel") as UiText if hints != null else null
		var back_label := hints.get_node_or_null("BackLabel") as CanvasItem if hints != null else null
		var back_key := hints.get_node_or_null("BackKey") as CanvasItem if hints != null else null
		var label_text: String = select_label.text if select_label != null else ""
		var back_hidden: bool = back_label != null and not back_label.visible and back_key != null and not back_key.visible
		var rects: Array[Rect2] = hints.visible_rects() if hints != null else []

		if not bg_color.is_equal_approx(EXPECTED_BG):
			sc.free()
			audio.free()
			UiInputHints.reset_runtime_state()
			return "color de fondo inválido en %s: %s" % [str(view), str(bg_color)]
		if bg_rect != Rect2(Vector2.ZERO, Vector2(view)):
			sc.free()
			audio.free()
			UiInputHints.reset_runtime_state()
			return "fondo no cubre la vista %s: %s" % [str(view), str(bg_rect)]
		if not hints_visible or label_text != "SKIP" or not back_hidden or rects.is_empty():
			sc.free()
			audio.free()
			UiInputHints.reset_runtime_state()
			return "ayuda SKIP inválida en %s: vis=%s txt=%s back_hidden=%s rects=%d" % [
				str(view), str(hints_visible), label_text, str(back_hidden), rects.size()
			]
		var union_r: Rect2 = rects[0]
		for i in range(1, rects.size()):
			union_r = union_r.merge(rects[i])
		var expected_right: float = float(view.x - UiInputHints.RIGHT_MARGIN)
		var expected_bottom: float = float(view.y - UiInputHints.BOTTOM_MARGIN)
		if not is_equal_approx(union_r.end.x, expected_right) or not is_equal_approx(union_r.end.y, expected_bottom):
			sc.free()
			audio.free()
			UiInputHints.reset_runtime_state()
			return "ayuda SKIP no está abajo a la derecha en %s: rect=%s exp_r=%s exp_b=%s" % [
				str(view), str(union_r), str(expected_right), str(expected_bottom)
			]
	sc.free()
	audio.free()

	# Verificar que una instancia normal de UiInputHints conserva SELECT y BACK.
	var menu_hints := UiInputHints.new()
	menu_hints.layout(VIEW_16_9)
	var m_sel := menu_hints.get_node_or_null("SelectLabel") as UiText
	var m_back := menu_hints.get_node_or_null("BackLabel") as UiText
	var m_ok := m_sel != null and m_sel.text == UiInputHints.LABEL_SELECT and m_sel.visible and m_back != null and m_back.visible
	menu_hints.free()
	if not m_ok:
		UiInputHints.reset_runtime_state()
		return "UiInputHints rompió el modo normal SELECT/BACK de los menús"

	TouchAvailability.force_mobile = true
	TouchAvailability.force_gamepad = false
	var audio_mob := GameAudio.new()
	var sc_mob := DEATH_EGG_FALL_SCENE.instantiate()
	sc_mob.auto_change_scene = false
	sc_mob.auto_step = false
	sc_mob.setup(VIEW_16_9, true, audio_mob)
	for _i in 200:
		sc_mob.step()
		if sc_mob.is_finished():
			break
	var mob_hints: UiInputHints = sc_mob.input_hints()
	var mob_key: UiText = null
	if mob_hints != null:
		mob_key = mob_hints.get_node_or_null("SelectKey") as UiText
	var mob_visible: bool = mob_hints != null and mob_hints.visible
	var mob_touch: bool = mob_key != null and mob_key.text == UiInputHints.KEY_TOUCH
	sc_mob.free()
	audio_mob.free()
	UiInputHints.reset_runtime_state()
	TouchAvailability.reset_runtime_state()
	if not mob_visible or not mob_touch:
		return "la ayuda SKIP móvil no mostró TOUCH: vis=%s touch=%s" % [
			str(mob_visible), str(mob_touch)
		]
	return true


func test_aviso_skip_parpadea_y_desaparece_como_el_original() -> Variant:
	var audio := GameAudio.new()
	var sc := DEATH_EGG_FALL_SCENE.instantiate()
	sc.auto_change_scene = false
	sc.auto_step = false
	sc.setup(VIEW_16_9, false, audio)

	var shown_before_3s := false
	var flips := 0
	var prev_visible: bool = sc.input_hints() != null and sc.input_hints().visible
	for _i in 700:
		sc.step()
		var now_visible: bool = sc.input_hints() != null and sc.input_hints().visible
		var tick: int = sc.tick_count()
		if tick < DeathEggFallSim.SKIP_HINT_SHOW_TICKS and now_visible:
			shown_before_3s = true
		if tick > DeathEggFallSim.SKIP_HINT_SHOW_TICKS and tick <= DeathEggFallSim.SKIP_HINT_HIDE_TICKS and now_visible != prev_visible:
			flips += 1
		prev_visible = now_visible
		if sc.is_finished():
			break

	var visible_after_10s := false
	for _i in 60:
		sc.step()
		if sc.input_hints() != null and sc.input_hints().visible:
			visible_after_10s = true
		if sc.is_finished():
			break
	sc.free()
	audio.free()

	if shown_before_3s:
		return "el aviso SKIP se vio antes de 3 s"
	if flips < 4:
		return "el aviso SKIP no parpadeó entre 3 y 10 s: cambios=%d" % flips
	if visible_after_10s:
		return "el aviso SKIP siguió visible después de 10 s"

	# En móvil se muestra como TOUCH SKIP.
	TouchAvailability.force_mobile = true
	TouchAvailability.force_gamepad = false
	var audio_mob := GameAudio.new()
	var sc_mob := DEATH_EGG_FALL_SCENE.instantiate()
	sc_mob.auto_change_scene = false
	sc_mob.auto_step = false
	sc_mob.setup(VIEW_16_9, true, audio_mob)
	var mob_visible := false
	var mob_label_ok := false
	for _i in 400:
		sc_mob.step()
		var mob_hints: UiInputHints = sc_mob.input_hints()
		if mob_hints != null and mob_hints.visible:
			mob_visible = true
			var mob_key := mob_hints.get_node_or_null("SelectKey") as UiText
			var mob_label := mob_hints.get_node_or_null("SelectLabel") as UiText
			mob_label_ok = mob_key != null and mob_key.text == UiInputHints.KEY_TOUCH \
					and mob_label != null and mob_label.text == "SKIP"
			break
		if sc_mob.is_finished():
			break
	sc_mob.free()
	audio_mob.free()
	TouchAvailability.reset_runtime_state()
	UiInputHints.reset_runtime_state()
	if not mob_visible or not mob_label_ok:
		return "el aviso SKIP en móvil no se mostró como TOUCH SKIP: vis=%s txt=%s" % [
			str(mob_visible), str(mob_label_ok)
		]

	# Saltar con el aviso oculto sigue funcionando.
	var audio_skip := GameAudio.new()
	var sc_skip := DEATH_EGG_FALL_SCENE.instantiate()
	sc_skip.auto_change_scene = false
	sc_skip.auto_step = false
	sc_skip.setup(VIEW_16_9, false, audio_skip)
	var hidden_before_skip: bool = sc_skip.input_hints() != null and not sc_skip.input_hints().visible
	sc_skip._input(_key_event(KEY_ENTER, true))
	var skipped: bool = sc_skip.is_finished()
	sc_skip.free()
	audio_skip.free()
	UiInputHints.reset_runtime_state()
	TouchAvailability.reset_runtime_state()
	if not hidden_before_skip or not skipped:
		return "saltar con el aviso oculto falló: oculto=%s saltó=%s" % [str(hidden_before_skip), str(skipped)]
	return true


func test_debug_level_return_f1_sigue_funcionando() -> Variant:
	var prev_dbg: Variant = GameProgress.force_debug_build
	GameProgress.force_debug_build = true
	var dbg := DebugLevelReturn.new()
	dbg.armed = true
	dbg.auto_change_scene = false
	var requested: Array[String] = []
	dbg.return_requested.connect(func(path: String) -> void:
		requested.append(path)
	)

	var audio := GameAudio.new()
	var sc := DEATH_EGG_FALL_SCENE.instantiate()
	sc.auto_change_scene = false
	sc.setup(VIEW_16_9, false, audio)
	var f1 := _key_event(KEY_F1, true)
	sc._input(f1)
	var skipped: bool = sc.is_finished()
	var handled: bool = dbg.handle_input(f1)
	sc.free()
	audio.free()
	dbg.free()
	GameProgress.force_debug_build = prev_dbg

	if skipped or not handled or requested != [MenuRoutes.ACT_SELECT_SCENE]:
		return "F1 no volvió a Act Select desde Death Egg Fall: skipped=%s handled=%s req=%s" % [
			str(skipped), str(handled), str(requested)
		]
	return true
