extends RefCounted
## Pruebas de A101: esqueleto de la cinemática Death Egg Fall y su enlace desde The Doomsday.

const DOOMSDAY_SCENE := preload("res://levels/the_doomsday/the_doomsday.tscn")
const DEATH_EGG_FALL_SCENE := preload("res://levels/the_doomsday/death_egg_fall.tscn")
const DEATH_EGG_FALL_PATH := "res://levels/the_doomsday/death_egg_fall.tscn"
const FINAL_FALL_1_PATH := "res://levels/final_fall/final_fall_1.tscn"
const MUSIC_ID := "metal_attacks_cutscene_2007"
const EXPECTED_BG := Color8(64, 64, 224)
const VIEW_16_9 := Vector2i(427, 240)
const VIEW_16_10 := Vector2i(384, 240)
const VIEW_4_3 := Vector2i(320, 224)
const ALL_VIEWS := [VIEW_16_9, VIEW_16_10, VIEW_4_3]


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

	var catalog_next := ActCatalog.next_act_scene("res://levels/the_doomsday/the_doomsday.tscn")
	if requested != [DEATH_EGG_FALL_PATH]:
		return "The Doomsday pidió %s en vez de %s" % [str(requested), DEATH_EGG_FALL_PATH]
	if catalog_next != FINAL_FALL_1_PATH:
		return "ActCatalog cambió su siguiente acto de The Doomsday: %s" % catalog_next
	return true


func test_termina_tras_placeholder_ticks_y_pide_final_fall_1() -> Variant:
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
	var stream_loop := true
	if audio._music_player != null and audio._music_player.stream is AudioStreamOggVorbis:
		stream_loop = (audio._music_player.stream as AudioStreamOggVorbis).loop

	var placeholder_ticks: int = sc.PLACEHOLDER_TICKS
	for _i in placeholder_ticks - 1:
		sc.step()
	var done_early: bool = not requested.is_empty() or sc.is_finished()
	sc.step()
	var ticks_done: int = sc.tick_count()
	var finished: bool = sc.is_finished()
	var music_after := audio.current_music_id()
	var playing_after := audio.is_music_playing()

	sc.step()
	var requested_count := requested.size()

	sc.free()
	audio.free()

	if music_before != MUSIC_ID or loop_before or stream_loop:
		return "música inicial inválida: id=%s loop=%s stream_loop=%s" % [music_before, str(loop_before), str(stream_loop)]
	if done_early:
		return "la cinemática terminó antes de PLACEHOLDER_TICKS"
	if not finished or ticks_done != placeholder_ticks:
		return "no terminó exactamente en PLACEHOLDER_TICKS: finished=%s ticks=%d" % [str(finished), ticks_done]
	if requested != [FINAL_FALL_1_PATH] or requested_count != 1:
		return "ruta pedida inválida al terminar: %s" % str(requested)
	if playing_after or music_after != "":
		return "no detuvo la música al terminar: playing=%s id=%s" % [str(playing_after), music_after]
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
	var placeholder_ticks: int = sc.PLACEHOLDER_TICKS
	for _i in placeholder_ticks:
		sc._physics_process(1.0 / 60.0)
	var ticks_done: int = sc.tick_count()
	var finished: bool = sc.is_finished()
	sc.free()
	audio.free()

	if not finished or ticks_done != placeholder_ticks or requested != [FINAL_FALL_1_PATH]:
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
		var placeholder_ticks: int = sc.PLACEHOLDER_TICKS
		var ticks_after: int = sc.tick_count()
		var finished: bool = sc.is_finished()
		var playing_after := audio.is_music_playing()
		sc.free()
		audio.free()
		if not finished or ticks_after >= placeholder_ticks:
			return "no saltó con %s: finished=%s ticks=%d" % [case_data["name"], str(finished), ticks_after]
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
	return true


func test_fondo_y_ayuda_skip_en_todos_los_aspectos() -> Variant:
	UiInputHints.observe_input(_key_event(KEY_ENTER, true))
	for view in ALL_VIEWS:
		var audio := GameAudio.new()
		var sc := DEATH_EGG_FALL_SCENE.instantiate()
		sc.auto_change_scene = false
		sc.setup(view, false, audio)
		var bg: ColorRect = sc.background_rect()
		var bg_color: Color = bg.color if bg != null else Color.TRANSPARENT
		var bg_rect: Rect2 = Rect2(bg.position, bg.size) if bg != null else Rect2()
		var hints: UiInputHints = sc.input_hints()
		var hints_visible: bool = hints != null and hints.visible
		var select_label := hints.get_node_or_null("SelectLabel") as UiText if hints != null else null
		var back_label := hints.get_node_or_null("BackLabel") as CanvasItem if hints != null else null
		var label_text: String = select_label.text if select_label != null else ""
		var back_hidden: bool = back_label != null and not back_label.visible
		var rects: Array[Rect2] = hints.visible_rects() if hints != null else []
		sc.free()
		audio.free()

		if not bg_color.is_equal_approx(EXPECTED_BG):
			UiInputHints.reset_runtime_state()
			return "color de fondo inválido en %s: %s" % [str(view), str(bg_color)]
		if bg_rect != Rect2(Vector2.ZERO, Vector2(view)):
			UiInputHints.reset_runtime_state()
			return "fondo no cubre la vista %s: %s" % [str(view), str(bg_rect)]
		if not hints_visible or label_text != "SKIP" or not back_hidden or rects.is_empty():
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
			UiInputHints.reset_runtime_state()
			return "ayuda SKIP no está abajo a la derecha en %s: rect=%s exp_r=%s exp_b=%s" % [
				str(view), str(union_r), str(expected_right), str(expected_bottom)
			]

	var audio_mob := GameAudio.new()
	var sc_mob := DEATH_EGG_FALL_SCENE.instantiate()
	sc_mob.auto_change_scene = false
	sc_mob.setup(VIEW_16_9, true, audio_mob)
	var mob_hidden: bool = sc_mob.input_hints() != null and not sc_mob.input_hints().visible
	sc_mob.free()
	audio_mob.free()
	UiInputHints.reset_runtime_state()
	if not mob_hidden:
		return "la ayuda SKIP no se ocultó en móvil"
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
