extends RefCounted
## A310: Pruebas de tarjeta de entrada, marcador de anillos y meta, avisos,
## botón táctil de pausa centrado arriba, resultados (HYPER vs SUPER, 3ª morada,
## por fase, puntos a la partida, 7 esmeraldas y Super), audio y pausa.

const VIEW_SIZES: Array[Vector2i] = [
	Vector2i(427, 240),
	Vector2i(384, 240),
	Vector2i(320, 224),
]


class _NullInput extends InputSource:
	func poll() -> InputState:
		return InputState.new()


static func _save_ui_state() -> Dictionary:
	return {
		"doomsday_form": UserSettings.active().doomsday_form,
	}


static func _restore_ui_state(st: Dictionary) -> void:
	UserSettings.active().doomsday_form = st["doomsday_form"] as UserSettings.DoomsdayForm
	TouchAvailability.reset_runtime_state()
	UiInputHints.reset_runtime_state()
	ScreenOccupancy.clear()
	GameAudio.reset_shared()


static func _make_stage(
	stage_num: int,
	char_id: int,
	vsize: Vector2i,
	owned: Array = [],
	initial_score: int = 0,
	audio: GameAudio = null
) -> SpecialStage:
	var packed := load(SpecialStageConstants.SCENE_PATH) as PackedScene
	var stage := packed.instantiate() as SpecialStage
	stage.auto_step = false
	stage.setup(stage_num, char_id, _NullInput.new(), vsize, 1, owned, initial_score, audio)
	return stage


func test_entry_card_hud_and_safe_area_all_views() -> Variant:
	var saved := _save_ui_state()
	for vsize in VIEW_SIZES:
		var stage := _make_stage(1, PhysicsConstants.CHARACTER_SONIC, vsize)
		var safe := Rect2(ScreenMode.safe_rect(vsize))

		# Tick 100: la presentación, en reposo y dentro de la vista.
		for _i in 100:
			stage.step()
		if not stage.hud.is_card_visible():
			stage.free()
			_restore_ui_state(saved)
			return "Tarjeta de entrada no visible en tick 100 (%s)" % str(vsize)
		for rect: Rect2 in stage.hud.card_rects():
			if rect.position.x < 0.0 or rect.end.x > vsize.x:
				stage.free()
				_restore_ui_state(saved)
				return "Presentación fuera de la vista en %s: %s" % [str(vsize), str(rect)]

		# A los 192 ticks la franja ya salió por la derecha; al siguiente se quita.
		for _i in 92:
			stage.step()
		var ribbon: Rect2 = stage.hud.card_rects()[0]
		if ribbon.position.x < vsize.x:
			stage.free()
			_restore_ui_state(saved)
			return "La franja se quita a la vista en %s: %s" % [str(vsize), str(ribbon)]
		for _i in 3:
			stage.step()
		var card_after := stage.hud.is_card_visible()
		# El marcador aparece al irse la tarjeta: 125 s menos los 3 ya pasados.
		var time_left := stage.run.seconds_left()
		for rect: Rect2 in [stage.hud.rings_counter_rect(), stage.hud.time_counter_rect()]:
			if not rect.has_area() or not safe.encloses(rect):
				stage.free()
				_restore_ui_state(saved)
				return "Marcador fuera de zona segura en %s: %s vs %s" % [str(vsize), str(rect), str(safe)]
		if time_left != 122:
			stage.free()
			_restore_ui_state(saved)
			return "TIME a los 195 ticks: %d, esperado 122" % time_left
		stage.free()
		if card_after:
			_restore_ui_state(saved)
			return "Tarjeta de entrada siguió visible tras tick 193 (%s)" % str(vsize)
	_restore_ui_state(saved)
	return true


func test_touch_pause_centered_top_no_overlap_and_normal_unchanged() -> Variant:
	var saved := _save_ui_state()
	TouchAvailability.reset_runtime_state()
	TouchAvailability.force_mobile = true

	# En niveles normales, TouchControls mantiene pausa arriba a la derecha.
	var normal_tc := TouchControls.new()
	normal_tc.setup(Vector2i(427, 240), UserSettings.active(), false)
	var normal_pause := normal_tc.piece_rect("pause")
	normal_tc.free()
	if normal_pause.position.x < 300:
		_restore_ui_state(saved)
		return "TouchControls normal perdió pausa arriba-derecha: %s" % str(normal_pause)

	for vsize in VIEW_SIZES:
		var stage := _make_stage(1, PhysicsConstants.CHARACTER_SONIC, vsize)
		var safe := ScreenMode.safe_rect(vsize)
		var pause_rect := stage.touch_controls.piece_rect("pause")
		var expected_cx := float(safe.position.x) + float(safe.size.x) * 0.5
		var actual_cx := float(pause_rect.position.x) + float(pause_rect.size.x) * 0.5
		if absf(actual_cx - expected_cx) > 2.0:
			var err := "Botón de pausa táctil no centrado en %s: cx=%.1f esperado=%.1f" % [
				str(vsize), actual_cx, expected_cx
			]
			stage.free()
			_restore_ui_state(saved)
			return err
		if not Rect2(safe).encloses(Rect2(pause_rect)):
			var err := "Botón de pausa táctil fuera de zona segura en %s: %s vs %s" % [
				str(vsize), str(pause_rect), str(safe)
			]
			stage.free()
			_restore_ui_state(saved)
			return err

		# Durante la presentación no hay botones; al acabar, la pausa no tapa el contador.
		for _i in 100:
			stage.step()
		if not stage.touch_controls.suppressed:
			stage.free()
			_restore_ui_state(saved)
			return "Los botones táctiles salen durante la presentación en %s" % str(vsize)
		for _i in SpecialStageConstants.CARD_EXIT_END_TICK - 100:
			stage.step()
		var p_r := Rect2(stage.touch_controls.piece_rect("pause"))
		var rings_r := stage.hud.rings_counter_rect()
		if stage.touch_controls.suppressed or p_r.intersects(rings_r):
			stage.free()
			_restore_ui_state(saved)
			return "La pausa no aparece o tapa el contador de anillos en %s" % str(vsize)

		# Avisos (COOL!, pista superior, meta): si alguno subiera demasiado, baja él y no el botón.
		stage.run.roads.show_ring_check_notice(true)
		stage.run.roads.show_ring_goal_notice(0)
		stage.run.roads.trigger_top_appear()
		for _i in 25:
			stage.step()
		stage.view.entities.build_draw_list()
		for it in stage.view.entities.last_draw_items():
			var k := String(it["kind"])
			if k.begins_with("notice_"):
				var tex: Texture2D = it["texture"]
				var hs: Vector2 = it["hotspot"]
				var nr := Rect2(Vector2(float(it["x"]), float(it["y"])) - hs, tex.get_size())
				if p_r.intersects(nr):
					var err := "Botón de pausa tapa aviso %s en %s: %s vs %s" % [k, str(vsize), str(p_r), str(nr)]
					stage.free()
					_restore_ui_state(saved)
					return err
		stage.free()

	_restore_ui_state(saved)
	return true


func test_results_tally_score_characters_and_seven_emeralds() -> Variant:
	var saved := _save_ui_state()
	# Caso < 7 esmeraldas: fase 2 con Tails, 12 anillos, sin golpes (Perfect 10000).
	var audio := GameAudio.new()
	var owned_before := [true, false, false, false, false, false, false]
	var stage := _make_stage(2, PhysicsConstants.CHARACTER_TAILS, Vector2i(427, 240), owned_before, 5000, audio)
	stage.run.rings = 12
	stage.run.emerald_reached = true
	stage.run.end_ticks = SpecialStageConstants.WIN_FADE_TICKS + 1
	stage.run.win_fade_alpha = 0
	stage.step()

	if not stage.results.active:
		stage.free()
		audio.free()
		_restore_ui_state(saved)
		return "Los resultados no arrancaron al terminar WinFade"
	if stage.results_view.title_anim_index() != 1:
		var got := stage.results_view.title_anim_index()
		stage.free()
		audio.free()
		_restore_ui_state(saved)
		return "Animación de título esperada 1 (Tails <7), obtenida %d" % got

	# Avanzar hasta completar el conteo y salida.
	var completed_info := []
	stage.stage_completed.connect(func(out: String, earned: int, ems: Array) -> void:
		completed_info.append({"outcome": out, "earned": earned, "emeralds": ems})
	)
	for _i in 700:
		stage.step()
		if not completed_info.is_empty():
			break

	var expected_earned := 12 * SpecialStageConstants.RING_BONUS_MULT + SpecialStageConstants.PERFECT_BONUS
	var err := ""
	if completed_info.is_empty():
		err = "No terminó la secuencia de resultados (<7)"
	elif int(completed_info[0]["earned"]) != expected_earned:
		err = "Puntos ganados %d != %d" % [int(completed_info[0]["earned"]), expected_earned]
	elif stage.score_total != 5000 + expected_earned:
		err = "score_total %d != %d" % [stage.score_total, 5000 + expected_earned]
	elif stage.owned_emeralds != [true, true, false, false, false, false, false]:
		err = "Esmeraldas por fase incorrectas: %s" % str(stage.owned_emeralds)
	elif stage.results.super_message_active:
		err = "No debe salir aviso de Super con solo 2 esmeraldas"
	stage.free()
	audio.free()
	if err != "":
		_restore_ui_state(saved)
		return err

	# Caso 7ª esmeralda: fase 3 con Knuckles (las otras 6 ya ganadas) => mensaje Super + sonido 54.
	var audio7 := GameAudio.new()
	var owned6 := [true, true, false, true, true, true, true]
	var stage7 := _make_stage(3, PhysicsConstants.CHARACTER_KNUCKLES, Vector2i(427, 240), owned6, 1000, audio7)
	stage7.run.rings = 5
	stage7.run.runner.apply_hit()
	stage7.run.emerald_reached = true
	stage7.run.end_ticks = SpecialStageConstants.WIN_FADE_TICKS + 1
	stage7.run.win_fade_alpha = 0
	for _i in 900:
		stage7.step()
		if stage7.results.completed:
			break

	var saw_54 := false
	for entry in stage7.audio_controller.played_log:
		if String(entry.get("sample", "")) == SpecialStageConstants.SFX_SUPER_UNLOCKED:
			saw_54 = true
			break
	if stage7.results_view.title_anim_index() != 5:
		err = "Animación de título esperada 5 (Knuckles 7 esmeraldas), obtenida %d" % stage7.results_view.title_anim_index()
	elif stage7.results_view.super_msg_anim_index() != 2:
		err = "Animación de aviso Super esperada 2 (Knuckles), obtenida %d" % stage7.results_view.super_msg_anim_index()
	elif not stage7.results.super_message_active or not saw_54:
		err = "Faltó mensaje Super o sonido 54 con las 7 esmeraldas (msg=%s sfx=%s)" % [
			str(stage7.results.super_message_active), str(saw_54)
		]
	elif stage7.results.perfect_bonus != 0 or stage7.score_total != 1500:
		err = "Tras golpe Perfect debe ser 0 y score_total 1500, obtenido %d" % stage7.score_total
	stage7.free()
	audio7.free()
	_restore_ui_state(saved)
	return true if err == "" else err


func test_hyper_vs_super_emeralds_by_stage_and_purple_third() -> Variant:
	var saved := _save_ui_state()
	# Ganamos fase 3 teniendo ya fase 5 ganada (verifica por fase, NO por cantidad).
	var owned_before := [false, false, false, false, true, false, false]

	# --- HYPER ---
	UserSettings.active().doomsday_form = UserSettings.DoomsdayForm.HYPER
	var stage_h := _make_stage(3, PhysicsConstants.CHARACTER_SONIC, Vector2i(427, 240), owned_before)
	stage_h.run.objects.spawn_emerald("pink")
	stage_h.view.entities.build_draw_list()
	var end_em_handle_h := ""
	for it in stage_h.view.entities.last_draw_items():
		if String(it["kind"]) == "emerald":
			end_em_handle_h = String(it["handle"])
	var want_purple_med := SpecialStageAssets.get_frame_handle("Purple Emerald", 0, 0)
	if end_em_handle_h != want_purple_med:
		stage_h.free()
		_restore_ui_state(saved)
		return "En HYPER debe salir Purple Emerald de frame 51 (%s != %s)" % [end_em_handle_h, want_purple_med]

	stage_h.run.emerald_reached = true
	stage_h.run.end_ticks = SpecialStageConstants.WIN_FADE_TICKS + 1
	stage_h.run.win_fade_alpha = 0
	stage_h.step()
	var slot4_start := stage_h.results_view.emerald_slot_state(4)
	var slot2_start := stage_h.results_view.emerald_slot_state(2)
	if not bool(slot4_start["chaos_visible"]) or bool(slot4_start["super_color_visible"]):
		stage_h.free()
		_restore_ui_state(saved)
		return "En HYPER la fase ya ganada (5) debe mostrar su Chaos Emerald quieta sobre la piedra"
	if bool(slot2_start["chaos_visible"]):
		stage_h.free()
		_restore_ui_state(saved)
		return "En HYPER la fase recién ganada (3) no debe aparecer antes del tick 100"

	# Avanzar hasta mitad del ascenso (tick 120) y fin del ascenso (tick 160).
	for _i in 120:
		stage_h.step()
	var slot2_mid := stage_h.results_view.emerald_slot_state(2)
	for _i in 45:
		stage_h.step()
	var slot2_end := stage_h.results_view.emerald_slot_state(2)
	var err := ""
	if not bool(slot2_mid["chaos_visible"]) or not bool(slot2_mid["sparkle_visible"]):
		err = "En HYPER la Chaos Emerald debe nacer y subir con destello"
	elif float((slot2_end["chaos_pos"] as Vector2).y) >= float((slot2_mid["chaos_pos"] as Vector2).y) - 1.0:
		err = "En HYPER la Chaos Emerald no subió desde la piedra: mid=%.1f end=%.1f" % [
			float((slot2_mid["chaos_pos"] as Vector2).y), float((slot2_end["chaos_pos"] as Vector2).y)
		]
	elif bool(slot2_end["super_color_visible"]):
		err = "En HYPER la Super Emerald debe seguir de piedra"
	stage_h.free()
	if err != "":
		_restore_ui_state(saved)
		return err

	# --- SUPER ---
	UserSettings.active().doomsday_form = UserSettings.DoomsdayForm.SUPER
	var stage_s := _make_stage(3, PhysicsConstants.CHARACTER_SONIC, Vector2i(427, 240), owned_before)
	stage_s.run.objects.spawn_emerald("pink")
	stage_s.view.entities.build_draw_list()
	var end_em_tex_s: Texture2D = null
	for it in stage_s.view.entities.last_draw_items():
		if String(it["kind"]) == "emerald":
			end_em_tex_s = it["texture"] as Texture2D
	if end_em_tex_s == null:
		stage_s.free()
		_restore_ui_state(saved)
		return "En SUPER faltó la esmeralda grande al final"
	# Verificar que la 3ª esmeralda fue recoloreada a morado (azul >= rojo en píxeles saturados).
	var img_s := end_em_tex_s.get_image()
	var purple_pixels := 0
	for y in img_s.get_height():
		for x in img_s.get_width():
			var c := img_s.get_pixel(x, y)
			if c.a > 0.5 and c.b > c.g + 0.15 and c.b > c.r:
				purple_pixels += 1
	if purple_pixels < 50:
		stage_s.free()
		_restore_ui_state(saved)
		return "La 3ª esmeralda en SUPER no es morada (píxeles morados=%d)" % purple_pixels

	stage_s.run.emerald_reached = true
	stage_s.run.end_ticks = SpecialStageConstants.WIN_FADE_TICKS + 1
	stage_s.run.win_fade_alpha = 0
	for _i in 106:
		stage_s.step()
	var s2_mid := stage_s.results_view.emerald_slot_state(2)
	for _i in 20:
		stage_s.step()
	var s2_end := stage_s.results_view.emerald_slot_state(2)
	var s0_end := stage_s.results_view.emerald_slot_state(0)
	var s4_end := stage_s.results_view.emerald_slot_state(4)
	if bool(s2_mid["chaos_visible"]) or bool(s2_end["chaos_visible"]):
		err = "En SUPER no debe salir la Chaos Emerald chica"
	elif float(s2_mid["super_color_alpha"]) <= 0.0 or float(s2_mid["super_color_alpha"]) >= 1.0:
		err = "En SUPER la piedra debe recuperar el color poco a poco (mid alpha=%.2f)" % float(s2_mid["super_color_alpha"])
	elif float(s2_end["super_color_alpha"]) < 0.99:
		err = "En SUPER la piedra no llegó a color completo (alpha=%.2f)" % float(s2_end["super_color_alpha"])
	elif bool(s0_end["super_color_visible"]) or not bool(s4_end["super_color_visible"]):
		err = "En SUPER se contó por cantidad en lugar de por fase (slot0=%s slot4=%s)" % [
			str(s0_end["super_color_visible"]), str(s4_end["super_color_visible"])
		]
	stage_s.free()
	_restore_ui_state(saved)
	return true if err == "" else err


func test_audio_panning_music_lifecycle_and_pause_menu() -> Variant:
	var saved := _save_ui_state()
	var audio := GameAudio.new()
	var stage := _make_stage(1, PhysicsConstants.CHARACTER_SONIC, Vector2i(427, 240), [], 0, audio)

	if audio.current_music_id() != "special_stage" or not audio.is_music_looping():
		stage.free()
		audio.free()
		_restore_ui_state(saved)
		return "No arrancó la música Special Stage en bucle: id=%s loop=%s" % [
			audio.current_music_id(), str(audio.is_music_looping())
		]

	# Anillos alternan izquierda y derecha.
	stage.run.sound_requested.emit("ring")
	var s1 := stage.audio_controller.last_ring_side
	stage.run.sound_requested.emit("ring")
	var s2 := stage.audio_controller.last_ring_side
	stage.run.sound_requested.emit("ring")
	var s3 := stage.audio_controller.last_ring_side
	if [s1, s2, s3] != [GameAudio.SIDE_LEFT_CHANNEL, GameAudio.SIDE_RIGHT_CHANNEL, GameAudio.SIDE_LEFT_CHANNEL]:
		stage.free()
		audio.free()
		_restore_ui_state(saved)
		return "El anillo no alternó izq/der: %s" % str([s1, s2, s3])

	# No se puede pausar durante la tarjeta de entrada.
	if stage.pause_controller.menu.open():
		stage.free()
		audio.free()
		_restore_ui_state(saved)
		return "No debe abrirse pausa durante la tarjeta de entrada"

	# Tras la tarjeta sí se puede pausar: congela simulación y audio.
	for _i in SpecialStageConstants.CARD_EXIT_END_TICK:
		stage.step()
	var tick_before := stage.run.tick_count
	if not stage.pause_controller.menu.open():
		stage.free()
		audio.free()
		_restore_ui_state(saved)
		return "No abrió PauseMenu tras la tarjeta"
	if not audio.music_paused() or not audio.effects_paused():
		stage.free()
		audio.free()
		_restore_ui_state(saved)
		return "PauseMenu no pausó el audio de la fase"
	if stage.pause_controller.menu.row_ids().has("checkpoint"):
		stage.free()
		audio.free()
		_restore_ui_state(saved)
		return "PauseMenu en fase especial no debe mostrar CHECKPOINT"
	var pause_menu := stage.pause_controller.menu
	if not pause_menu.row_ids().has("restart") or pause_menu._is_enabled("restart"):
		stage.free()
		audio.free()
		_restore_ui_state(saved)
		return "RESTART debe verse bloqueado en una fase especial"
	for _i in 10:
		stage.step()
	if stage.run.tick_count != tick_before:
		stage.free()
		audio.free()
		_restore_ui_state(saved)
		return "La simulación avanzó estando en pausa"

	stage.pause_controller.menu.close()
	if stage.pause_controller.is_paused or audio.music_paused():
		stage.free()
		audio.free()
		_restore_ui_state(saved)
		return "Al cerrar PauseMenu no se reanudó la fase ni el audio"

	# Al caer al vacío para la música y suena You missed the road.
	stage.run.sound_requested.emit("fall_void")
	if audio.is_music_playing():
		stage.free()
		audio.free()
		_restore_ui_state(saved)
		return "Al caer al vacío no paró la música"
	var saw_fall := false
	for entry in stage.audio_controller.played_log:
		if String(entry.get("sample", "")) == SpecialStageConstants.SFX_FALL_VOID:
			saw_fall = true
			break
	if not saw_fall:
		stage.free()
		audio.free()
		_restore_ui_state(saved)
		return "Al caer al vacío no sonó You missed the road"

	# Al completar fase suena zoneend.
	stage.run.sound_requested.emit("stage_clear")
	if audio.current_music_id() != "zoneend":
		var cid := audio.current_music_id()
		stage.free()
		audio.free()
		_restore_ui_state(saved)
		return "Al ganar no sonó zoneend (id=%s)" % cid

	stage.free()
	audio.free()
	_restore_ui_state(saved)
	return true


func test_esmeraldas_hyper_en_pixeles_enteros() -> Variant:
	var saved := _save_ui_state()
	UserSettings.active().doomsday_form = UserSettings.DoomsdayForm.HYPER
	var results := SpecialStageResults.new()
	results.start(3, PhysicsConstants.CHARACTER_SONIC, 10, false,
			[true, true, false, false, false, false, false])
	var view := SpecialStageResultsView.new()
	view.setup(results, Vector2i(427, 240))
	var bad := ""
	for i in 200:
		results.step()
		view.sync()
		for slot in 3:
			var pos: Vector2 = view.emerald_slot_state(slot)["chaos_pos"]
			if pos != pos.floor():
				bad = "esmeralda %d a medio píxel en el tick %d: %s" % [slot + 1, i, str(pos)]
	view.free()
	_restore_ui_state(saved)
	return true if bad.is_empty() else bad
