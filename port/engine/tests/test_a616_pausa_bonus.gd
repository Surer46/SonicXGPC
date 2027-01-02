extends RefCounted
## A616: la pausa común (StagePause) sirve para SpecialStage y BonusStage.

const BONUS_SCENE := "res://levels/bonus_stages/bonus_stage.tscn"
const SPECIAL_SCENE := SpecialStageConstants.SCENE_PATH
const STAGE_PAUSE_PATH := "res://levels/shared/stage_pause.gd"
const OLD_SPECIAL_PAUSE_PATH := "res://levels/emerald_stages/special_stage_pause.gd"
const VIEW := Vector2i(427, 240)

const FORBIDDEN_STAGE_WORDS: Array[String] = [
	"special_stage",
	"specialstage",
	"bonus_stage",
	"bonusstage",
	"bonus_run",
	"bonusrun",
	"bonus_audio",
	"bonusaudio",
	"emerald_stage",
	"emeraldstage",
	"special stage",
	"bonus stage",
	"especial",
	"bonus",
]


class _ScriptedInput extends InputSource:
	var tick := 0

	func poll() -> InputState:
		var s := InputState.new()
		tick += 1
		s.right = (tick % 40) < 15
		s.left = (tick % 40) >= 25
		s.jump_pressed = (tick % 30) == 10
		s.jump_held = s.jump_pressed
		return s


static func _save_state() -> Dictionary:
	return {
		"interface_mode": UserSettings.active().interface_mode,
		"touch_style": UserSettings.active().touch_style,
	}


static func _restore_state(saved: Dictionary) -> void:
	UserSettings.active().interface_mode = saved["interface_mode"] as UserSettings.InterfaceMode
	UserSettings.active().touch_style = str(saved["touch_style"])
	if InputMap.has_action(&"jump"):
		Input.action_release(&"jump")
	TouchAvailability.reset_runtime_state()
	UiInputHints.reset_runtime_state()
	ScreenOccupancy.clear()
	GameAudio.reset_shared()


static func _bonus_stage(phase := 1, source: InputSource = null,
		audio: GameAudio = null) -> BonusStage:
	var stage: BonusStage = (load(BONUS_SCENE) as PackedScene).instantiate()
	stage.auto_step = false
	stage.setup(phase, PhysicsConstants.CHARACTER_SONIC, VIEW,
			source if source != null else InputSource.new(), 0, BonusItems.SHIELD_NONE, audio)
	return stage


static func _steps(stage: BonusStage, count: int) -> void:
	for _i in count:
		stage.step()


static func _key(code: Key) -> InputEventKey:
	var ev := InputEventKey.new()
	ev.physical_keycode = code
	ev.keycode = code
	ev.pressed = true
	return ev


static func _pad(button: JoyButton) -> InputEventJoypadButton:
	var ev := InputEventJoypadButton.new()
	ev.button_index = button
	ev.pressed = true
	return ev


static func _touch(controls: TouchControls, at: Vector2, pressed: bool) -> void:
	var ev := InputEventScreenTouch.new()
	ev.index = 0
	ev.position = at
	ev.pressed = pressed
	controls.handle_input(ev)


static func _select_row(menu: PauseMenu, target_id: String) -> bool:
	var limit := menu.row_ids().size() + 2
	for _i in limit:
		if menu.selected_id() == target_id:
			return true
		menu.handle_input(_key(KEY_DOWN))
	return menu.selected_id() == target_id


static func _sim_snapshot(stage: BonusStage) -> Dictionary:
	var hoops_state: Array = []
	for h in stage.run.hoops:
		hoops_state.append([h.collected, h.gone, h.center])
	return {
		"ticks": stage.run.flight.ticks,
		"x_sub": stage.run.flight.x_sub,
		"y_sub": stage.run.flight.y_sub,
		"speed": stage.run.flight.speed,
		"angle": stage.run.flight.angle_units,
		"anim": stage.run.flight.anim,
		"anim_ticks": stage.run.flight.anim_ticks,
		"time_left": stage.run.time_left,
		"second_ticks": stage.run._second_ticks,
		"blue_orbs": stage.run.blue_orbs,
		"rings": stage.run.rings,
		"score": stage.run.score,
		"combo_count": stage.run.combo.count,
		"combo_timer": stage.run.combo.timer,
		"hoops": hoops_state,
	}


static func _particles_snapshot(stage: BonusStage) -> Array:
	var out: Array = []
	for eff in stage.view._effects:
		if eff.active:
			out.append([eff.pos, eff.age, eff.sprite.position, eff.sprite.modulate])
	return out


static func _spawn_test_particle(stage: BonusStage, at: Vector2) -> void:
	var variants: Array = stage.view._particle_anims.get("blue_orb", [])
	if variants.is_empty():
		return
	var effect: BonusView.Effect = stage.view._spawn(variants[0], at, BonusView.Z_EFFECTS)
	if effect == null:
		return
	effect.velocity = Vector2(1, -1)
	effect.move_ticks = PhysicsConstants.BONUS_FADE_END
	effect.fade_step = PhysicsConstants.BONUS_ORB_PARTICLE_FADE
	effect.fade_inclusive = true


func test_abrir_cerrar_rotulos_entradas_y_estilos() -> Variant:
	var saved := _save_state()
	var audio := GameAudio.new()
	var stage := _bonus_stage(3, InputSource.new(), audio)
	_steps(stage, PhysicsConstants.BONUS_FLIGHT_INTRO_TICKS + 5)

	var pause := stage.pause_controller
	var menu := pause.menu
	var err := ""

	if menu.zone_label != "BONUS STAGE" or menu.act_label != "STAGE 3":
		err = "rótulos incorrectos: '%s' / '%s'" % [menu.zone_label, menu.act_label]
	elif menu.row_ids().has("checkpoint"):
		err = "BonusStage no debe mostrar CHECKPOINT"
	elif not menu.row_ids().has("restart") or menu._is_enabled("restart"):
		err = "RESTART debe verse bloqueado en BonusStage"

	# 1. Teclado: abrir con ESC y cerrar con CONTINUE.
	if err == "":
		if not menu.handle_input(_key(KEY_ESCAPE)) or not pause.is_paused:
			err = "teclado (ESC) no abrió la pausa"
		elif not audio.music_paused() or not audio.effects_paused():
			err = "al abrir la pausa no pausó música y efectos"
		else:
			menu.close()
			if pause.is_paused or audio.music_paused() or audio.effects_paused():
				err = "al cerrar no se reanudó la fase ni el audio"

	# 2. Mando: abrir con START y cerrar con Atrás de Android.
	if err == "":
		if not menu.handle_input(_pad(JOY_BUTTON_START)) or not pause.is_paused:
			err = "mando (START) no abrió la pausa"
		else:
			menu.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
			if pause.is_paused or menu.is_open():
				err = "Atrás de Android no cerró la pausa"

	# 3. Botón táctil y los tres modos de interfaz / estilos táctiles.
	if err == "":
		TouchAvailability.reset_runtime_state()
		TouchAvailability.force_mobile = true
		TouchAvailability.force_touchscreen = true
		for style_id: String in TouchStyle.STYLES.keys():
			UserSettings.active().touch_style = style_id
			stage.touch_controls.apply_settings()
			TouchAvailability.forget_buttons()
			var rect := stage.touch_controls.piece_rect("pause")
			_touch(stage.touch_controls, Vector2(rect.get_center()), true)
			_touch(stage.touch_controls, Vector2(rect.get_center()), false)
			if not pause.is_paused or not menu.is_open():
				err = "botón táctil no abrió pausa con estilo %s" % style_id
				break
			if not menu.touch_view().is_active():
				err = "botón táctil no abrió la vista táctil con estilo %s" % style_id
				break
			if not stage.touch_controls.suppressed:
				err = "controles táctiles siguen activos en pausa (%s)" % style_id
				break
			menu.touch_view().advance(1.0)
			menu.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
			menu.touch_view().advance(1.0)
			if pause.is_paused or menu.is_open():
				err = "no cerró pausa táctil con estilo %s" % style_id
				break

	if err == "":
		TouchAvailability.force_mobile = true
		TouchAvailability.force_touchscreen = true
		TouchAvailability.force_gamepad = true
		for mode: UserSettings.InterfaceMode in [
			UserSettings.InterfaceMode.AUTO,
			UserSettings.InterfaceMode.TOUCH,
			UserSettings.InterfaceMode.CLASSIC,
		]:
			UserSettings.active().interface_mode = mode
			TouchAvailability.forget_buttons()
			if not menu.open():
				err = "no abrió pausa en InterfaceMode %d" % mode
				break
			var want_touch := TouchAvailability.use_touch_view()
			var expect_touch := mode != UserSettings.InterfaceMode.CLASSIC
			if want_touch != expect_touch:
				err = "InterfaceMode %d no decide la vista esperada" % mode
				break
			if want_touch and not menu.touch_view().is_active():
				err = "vista táctil inactiva en InterfaceMode %d" % mode
				break
			if not want_touch and not menu.classic_view().visible:
				err = "vista clásica oculta en InterfaceMode %d" % mode
				break
			menu.touch_view().advance(1.0)
			menu.close()
			menu.touch_view().advance(1.0)
			if pause.is_paused:
				err = "no cerró pausa en InterfaceMode %d" % mode
				break

	stage.free()
	audio.free()
	_restore_state(saved)
	return true if err == "" else err


func test_exit_emite_exit_requested_sin_cambiar_escena() -> Variant:
	var saved := _save_state()
	var audio := GameAudio.new()
	var stage := _bonus_stage(1, InputSource.new(), audio)
	_steps(stage, PhysicsConstants.BONUS_FLIGHT_INTRO_TICKS + 5)

	var exits := [0]
	stage.exit_requested.connect(func() -> void: exits[0] += 1)
	var menu := stage.pause_controller.menu
	var err := ""
	if not menu.open():
		err = "no abrió la pausa"
	elif not _select_row(menu, "exit"):
		err = "no se pudo seleccionar EXIT"
	else:
		menu.handle_input(_key(KEY_ENTER))
		if menu.screen() != PauseMenu.Screen.CONFIRM:
			err = "EXIT no pasó a confirmación"
		else:
			menu.handle_input(_key(KEY_RIGHT))
			menu.handle_input(_key(KEY_ENTER))
			if exits[0] != 1:
				err = "exit_requested emitida %d veces, esperado 1" % exits[0]
			elif audio.is_music_playing():
				err = "EXIT no detuvo la música de la fase"

	stage.free()
	audio.free()
	_restore_state(saved)
	return true if err == "" else err


func test_momentos_en_que_no_se_abre() -> Variant:
	var saved := _save_state()
	var err := ""

	# 1. Entrada (intro).
	var s_intro := _bonus_stage()
	if s_intro.pause_controller.menu.open():
		err = "abrió pausa en tick 0 (entrada)"
	if err == "":
		_steps(s_intro, PhysicsConstants.BONUS_FLIGHT_INTRO_TICKS)
		if s_intro.pause_controller.menu.open():
			err = "abrió pausa en el último tick de entrada"
	if err == "":
		s_intro.step()
		if not s_intro.pause_controller.menu.open():
			err = "no abrió pausa justo tras terminar la entrada"
		else:
			s_intro.pause_controller.menu.close()
	s_intro.free()

	# 2. Finales (orbe rojo, fuera de área, tiempo agotado) y resultados (victoria).
	if err == "":
		for reason: StringName in [
			BonusRun.END_RED_ORB,
			BonusRun.END_OUT_OF_AREA,
			BonusRun.END_TIME,
			BonusRun.END_WON,
		]:
			var s := _bonus_stage()
			_steps(s, PhysicsConstants.BONUS_FLIGHT_INTRO_TICKS + 5)
			s.run._end(reason)
			if s.pause_controller.menu.open():
				err = "abrió pausa durante final '%s'" % String(reason)
				s.free()
				break
			_steps(s, 10)
			if s.pause_controller.menu.open():
				err = "abrió pausa tras avanzar final '%s'" % String(reason)
				s.free()
				break
			s.free()

	_restore_state(saved)
	return true if err == "" else err


func test_congelado_exacto_tick_a_tick_y_particulas() -> Variant:
	var saved := _save_state()
	var audio_a := GameAudio.new()
	var audio_b := GameAudio.new()
	var stage_a := _bonus_stage(1, _ScriptedInput.new(), audio_a)
	var stage_b := _bonus_stage(1, _ScriptedInput.new(), audio_b)

	var pre_ticks := PhysicsConstants.BONUS_FLIGHT_INTRO_TICKS + 45
	var post_ticks := 80
	_steps(stage_a, pre_ticks)
	_steps(stage_b, pre_ticks)

	# Provocar partículas visibles en ambas fases justo antes de pausar B.
	var p_pos := Vector2(stage_b.run.flight.position_px())
	_spawn_test_particle(stage_a, p_pos)
	_spawn_test_particle(stage_b, p_pos)
	stage_a.step()
	stage_b.step()

	var err := ""
	var before_sim := _sim_snapshot(stage_b)
	var before_parts := _particles_snapshot(stage_b)
	if before_parts.is_empty():
		err = "no se crearon partículas para probar el congelado"

	if err == "":
		if not stage_b.pause_controller.menu.open():
			err = "no se pudo abrir la pausa en stage_b"
		else:
			if not audio_b.music_paused() or not audio_b.effects_paused():
				err = "audio_b no quedó pausado"
			_steps(stage_b, 60)
			if _sim_snapshot(stage_b) != before_sim:
				err = "la simulación cambió estando en pausa"
			elif _particles_snapshot(stage_b) != before_parts:
				err = "las partículas avanzaron estando en pausa"
			stage_b.pause_controller.menu.close()
			if audio_b.music_paused() or audio_b.effects_paused():
				err = "audio_b no se reanudó al cerrar la pausa"

	if err == "":
		for t in post_ticks:
			stage_a.step()
			stage_b.step()
			if _sim_snapshot(stage_a) != _sim_snapshot(stage_b):
				err = "divergencia tick a tick tras reanudar en tick +%d" % (t + 1)
				break

	stage_a.free()
	stage_b.free()
	audio_a.free()
	audio_b.free()
	_restore_state(saved)
	return true if err == "" else err


func test_salto_que_cierra_pausa_no_cuenta_en_la_fase() -> Variant:
	var saved := _save_state()
	var audio := GameAudio.new()
	var stage := _bonus_stage(1, HumanInput.new(), audio)
	_steps(stage, PhysicsConstants.BONUS_FLIGHT_INTRO_TICKS + 10)

	var boosted := [0]
	stage.run.flight.boosted.connect(func() -> void: boosted[0] += 1)
	var err := ""
	if not stage.pause_controller.menu.open():
		err = "no abrió la pausa"
	else:
		Input.action_press(&"jump")
		stage.pause_controller.menu.close()
		stage.step()
		if boosted[0] != 0:
			err = "el salto que cerró la pausa aceleró la fase (%d)" % boosted[0]

	stage.free()
	audio.free()
	_restore_state(saved)
	return true if err == "" else err


func test_stage_pause_no_nombra_ninguna_fase() -> Variant:
	if FileAccess.file_exists(OLD_SPECIAL_PAUSE_PATH):
		return "special_stage_pause.gd aún existe; debe borrarse"
	var src := FileAccess.get_file_as_string(STAGE_PAUSE_PATH)
	if src.is_empty():
		return "no se pudo leer %s" % STAGE_PAUSE_PATH
	var lower := src.to_lower()
	for word in FORBIDDEN_STAGE_WORDS:
		if lower.contains(word):
			return "StagePause nombra '%s' en %s" % [word, STAGE_PAUSE_PATH]
	return true


func test_special_stage_usa_stage_pause() -> Variant:
	var saved := _save_state()
	var audio := GameAudio.new()
	var packed := load(SPECIAL_SCENE) as PackedScene
	var stage := packed.instantiate() as SpecialStage
	stage.auto_step = false
	stage.setup(1, PhysicsConstants.CHARACTER_SONIC, InputSource.new(), VIEW, 1, [], 0, audio)
	var ok := stage.pause_controller is StagePause
	var labels := [stage.pause_controller.menu.zone_label, stage.pause_controller.menu.act_label]
	stage.free()
	audio.free()
	_restore_state(saved)
	if not ok:
		return "SpecialStage no usa StagePause"
	if labels != ["SPECIAL STAGE", "STAGE 1"]:
		return "rótulos de SpecialStage cambiaron: %s" % [labels]
	return true
