extends RefCounted
## A338: sonido de las estrellas del título, ranas enterradas, inclinación
## clásica tras una rampa y Metal Sonic en HYPER.

const H := preload("res://engine/tests/helpers.gd")
const INTRO := preload("res://menus/intro/intro_screen.tscn")
const ACT_1 := preload("res://levels/final_fall/act_1/final_fall_1.tscn")
const ACT_2 := preload("res://levels/final_fall/act_2/final_fall_2.tscn")


func test_las_estrellas_suenan_mientras_haya() -> Variant:
	var audio := GameAudio.new()
	var intro: IntroScreen = INTRO.instantiate()
	intro.auto_step = false
	intro.auto_change_scene = false
	intro.setup(Vector2i(427, 240), false, 1, audio)
	var heard: Array[int] = []
	while intro.phase != IntroScreen.Phase.LETTERS:
		var before := audio.sample_count(IntroScreen.STAR)
		if before >= GameAudio.EFFECT_PLAYER_COUNT:
			audio.stop_sample(IntroScreen.STAR)
			before = 0
		intro.step()
		if audio.sample_count(IntroScreen.STAR) > before:
			heard.append(intro.phase_tick if intro.phase == IntroScreen.Phase.EMBLEM else -1)
	var after_letters := audio.sample_count(IntroScreen.STAR)
	intro.free()
	audio.free()
	var end_tick := IntroScreen.phase_duration(IntroScreen.Phase.EMBLEM)
	var want: Array[int] = []
	for star: Array in IntroEmblem.SPARKLES:
		var t := int(star[1])
		while t < end_tick:
			if not want.has(t):
				want.append(t)
			t += IntroEmblem.SPARKLE_PERIOD
	want.sort()
	if heard != want:
		return "suena en %s, esperado %s" % [heard, want]
	if after_letters != 0:
		return "sigue sonando al entrar en letras: %d" % after_letters
	return true


## Ninguna rana en reposo asoma más que los ojos: el suelo tapa al menos
## 17 de sus 29 px.
func test_ranas_enterradas() -> Variant:
	var err := ""
	var seen := 0
	for act: PackedScene in [ACT_1, ACT_2]:
		var sc: Node = act.instantiate()
		sc.setup(Vector2i(427, 240), true, ReplayInput.new())
		for b: Badnik in sc.level.badniks:
			if not b is Frog:
				continue
			seen += 1
			var d := TileSensor.object_floor_dist(
					sc.level.collision_map, LevelCollisionMap.Layer.A, b.x, b.y, PhysicsConstants.FROG_Y_RADIUS)
			if d > -17:
				err += "rana %d a %d; " % [b.id, d]
		sc.free()
	if seen != 14:
		err += "%d ranas; " % seen
	return true if err == "" else err


## Bajar una cuesta de 45° y entrar en una rampa suave (14°): va recto a los 24 px, o
## a los 8 ticks si los cruza antes (A363).
func test_clasico_no_se_queda_inclinado() -> Variant:
	var err := ""
	for speed: int in [3, 6, 15]:
		var p := H.make_player(H.flat_floor_map(), null)
		p.grounded = true
		p.gsp = speed * 256
		var a := p.get_node("Animator") as PlayerAnimator
		a.classic_rotation = true
		p.ground_angle = 32
		a.tick()
		if a.rotation_angle != 32:
			err += "%d px: no se inclina; " % speed
		p.ground_angle = 10
		var travelled := 0
		while a.rotation_angle != 0 and travelled < 200:
			a.tick()
			travelled += speed
		if travelled > maxi(24, ClassicTilt.HOLD_TICKS * speed) + speed:
			err += "%d px: sigue inclinado %d px; " % [speed, travelled]
		# En el aire manda el ángulo.
		p.ground_angle = 32
		a.tick()
		p.grounded = false
		p.ground_angle = 10
		for i in ClassicTilt.RETURN_TICKS:
			a.tick()
		if a.rotation_angle != 0:
			err += "%d px: inclinado en el aire; " % speed
		p.free()
	return true if err == "" else err


func test_metal_en_hyper_solo_lleva_la_master() -> Variant:
	var settings := UserSettings.active()
	var form := settings.doomsday_form
	var err := ""
	for case: Array in [[UserSettings.DoomsdayForm.HYPER, 0], [UserSettings.DoomsdayForm.SUPER, 7]]:
		settings.doomsday_form = case[0]
		var sc: Node = ACT_2.instantiate()
		sc.setup(Vector2i(427, 240), true, ReplayInput.new())
		var names: Array = (sc.level.zone_scenes as FinalFallAct2Scenes).get_pieces().map(
				func(piece: Dictionary) -> String: return str(piece["object"]))
		if names.count("Active 19") != case[1] or names.count("Master Emerald") != 1:
			err += "forma %d: %d esmeraldas; " % [case[0], names.count("Active 19")]
		sc.free()
	settings.doomsday_form = form
	return true if err == "" else err


## En cualquier ancho los textos esperan fuera de la pantalla y acaban en su
## sitio; con las siete esmeraldas, el título sale entero por la izquierda.
func test_resultados_de_fase_en_pantalla_ancha() -> Variant:
	var err := ""
	for width: int in [320, 384, 427, 520, 576]:
		var results := SpecialStageResults.new()
		results.start(7, 0, 10, false, [true, true, true, true, true, true, false])
		var view := SpecialStageResultsView.new()
		view.setup(results, Vector2i(width, 240))
		var pieces: Array[Sprite2D] = [
			view._title_sprite, view._ring_label, view._perfect_label, view._total_label]
		for piece in pieces:
			if piece.position.x < width:
				err += "%d: %s espera a la vista en %d; " % [width, piece.name, piece.position.x]
		while results.total_offset > 0.0:
			results.step()
		view.sync()
		var side := (width - 320) / 2
		if view._total_value.position.x != side + SpecialStageConstants.RESULTS_COUNTER_RIGHT_X:
			err += "%d: TOTAL no acaba en su sitio; " % width
		var checked := false
		for _i in 3000:
			results.step()
			if results.super_message_active and not checked:
				checked = true
				view.sync()
				if view._super_msg_sprite.position.x < width - 20:
					err += "%d: el mensaje entra a la vista en %d; " % [width, view._super_msg_sprite.position.x]
			if checked and results.super_msg_offset <= 0.0:
				break
		view.sync()
		var title := view._title_sprite
		if not checked or title.position.x + title.texture.get_width() > 0.0:
			err += "%d: el título no sale; " % width
		view.free()
	return true if err == "" else err
