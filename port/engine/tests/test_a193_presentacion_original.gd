extends RefCounted
## Pruebas de A193: presentación fiel al original (salida de SEGA, carteles de
## autores y personajes sin fogonazo blanco y orden de dibujo de corredores).

const INTRO_SCENE := preload("res://menus/intro/intro_screen.tscn")
const CARD_VIEWS := [
	Vector2i(520, 240),
	Vector2i(427, 240),
	Vector2i(384, 240),
	Vector2i(320, 224),
]


static func _audio() -> GameAudio:
	return GameAudio.new()


static func _make(view: Vector2i, audio: GameAudio, p_seed: int = 1) -> IntroScreen:
	var intro: IntroScreen = INTRO_SCENE.instantiate()
	intro.auto_step = false
	intro.auto_change_scene = false
	intro.setup(view, false, p_seed, audio)
	return intro


static func _run(intro: IntroScreen, ticks: int) -> void:
	for _i in ticks:
		intro.step()


static func _run_to(intro: IntroScreen, phase: IntroScreen.Phase) -> void:
	for _i in 2000:
		if intro.phase == phase:
			return
		intro.step()


static func _key() -> InputEventKey:
	var ev := InputEventKey.new()
	ev.physical_keycode = KEY_ENTER
	ev.pressed = true
	return ev


## El logo de SEGA mantiene escala 1 en todos los ticks de su fase y su salida
## no usa crecimiento del logo ni fundido negro encima.
func test_logo_escala_uno_en_todos_los_ticks() -> Variant:
	var audio := _audio()
	var intro := _make(Vector2i(427, 240), audio)
	var logo := intro.sega().logo_sprite()
	var err := ""
	for t in 195:
		if logo.scale != Vector2.ONE:
			err = "tick %d: escala del logo %s, esperada (1, 1)" % [t, str(logo.scale)]
			break
		if intro.cover_rect().visible:
			err = "tick %d: hay un rectángulo de fundido encima de SEGA" % t
			break
		intro.step()
	intro.free()
	audio.free()
	return true if err == "" else err


## Aparición y salida exactas según los eventos #22 a #32 y fundidos del .mfa,
## incluyendo la salida del fondo claro y la ausencia de fogonazo blanco.
func test_ticks_aparicion_salida_y_fundidos() -> Variant:
	var audio := _audio()
	var intro := _make(Vector2i(427, 240), audio)
	var sega := intro.sega()
	var bg := sega.background_sprite()
	var logo := sega.logo_sprite()
	var card := intro.card_sprite()
	var base_bg_pos := bg.position
	var base_bg_scale := bg.scale
	var err := ""

	# Tick 0: fondo visible, logo oculto.
	if not bg.visible or bg.modulate.a != 1.0 or logo.visible:
		err = "tick 0: fondo=%s/%f logo=%s" % [str(bg.visible), bg.modulate.a, str(logo.visible)]

	# Tick 14: logo todavía oculto; tick 15: inicia entrada.
	_run(intro, 14)
	if err == "" and logo.visible:
		err = "tick 14: el logo ya aparece"
	_run(intro, 1)
	if err == "" and logo.modulate.a != 0.0:
		err = "tick 15: alfa inicial del logo %f" % logo.modulate.a

	# Mitad de entrada del logo (15 + 9 = 24).
	_run(intro, 9)
	if err == "" and (not logo.visible or absf(logo.modulate.a - 0.5) > 0.01):
		err = "tick 24: alfa del logo %f, esperada 0.5" % logo.modulate.a

	# Entrada completa (33).
	_run(intro, 9)
	if err == "" and absf(logo.modulate.a - 1.0) > 0.001:
		err = "tick 33: alfa del logo %f, esperada 1.0" % logo.modulate.a

	# Tick 155: empieza salida de logo y fondo.
	_run(intro, 155 - 33)
	if err == "" and (bg.scale != base_bg_scale or bg.modulate.a != 1.0 or logo.modulate.a != 1.0):
		err = "tick 155: bg escala=%s alfa=%f logo alfa=%f" % [str(bg.scale), bg.modulate.a, logo.modulate.a]

	# Tick 156: fondo * 1.07 desde esquina superior izquierda y semitransparencia +5.
	_run(intro, 1)
	if err == "" and (bg.position != base_bg_pos or absf(bg.scale.x - base_bg_scale.x * 1.07) > 0.001):
		err = "tick 156: bg pos=%s escala=%s" % [str(bg.position), str(bg.scale)]
	if err == "" and absf(bg.modulate.a - (123.0 / 128.0)) > 0.001:
		err = "tick 156: bg alfa=%f, esperada %.4f" % [bg.modulate.a, 123.0 / 128.0]

	# Mitad de salida del logo (155 + 7 = 162 -> 8/15; 155 + 8 = 163 -> 7/15).
	_run(intro, 7)
	if err == "" and absf(logo.modulate.a - (7.0 / 15.0)) > 0.01:
		err = "tick 163: alfa del logo %f, esperada %.4f" % [logo.modulate.a, 7.0 / 15.0]

	# Fin de salida del logo (170).
	_run(intro, 7)
	if err == "" and logo.visible:
		err = "tick 170: el logo sigue visible"

	# Fondo invisible antes del tick 195 (en 181: 26 * 5 = 130 > 128).
	_run(intro, 11)
	if err == "" and bg.visible:
		err = "tick 181: el fondo claro sigue visible"

	# Tick 194 sigue en SEGA; tick 195 entra AUTORES.
	_run(intro, 13)
	if err == "" and intro.phase != IntroScreen.Phase.SEGA:
		err = "tick 194: ya salió de SEGA (%d)" % intro.phase
	_run(intro, 1)
	if err == "" and (intro.phase != IntroScreen.Phase.AUTHORS or card.visible):
		err = "tick 195: fase=%d card=%s" % [intro.phase, str(card.visible)]

	# AUTORES mitad de entrada (195 + 15 = 210).
	_run(intro, 15)
	if err == "" and (not card.visible or absf(card.modulate.a - 0.5) > 0.01):
		err = "tick 210: autores alfa=%f, esperada 0.5" % card.modulate.a

	# AUTORES mitad de salida (345 + 15 = 360).
	_run(intro, 360 - 210)
	if err == "" and absf(card.modulate.a - 0.5) > 0.01:
		err = "tick 360: autores salida alfa=%f, esperada 0.5" % card.modulate.a

	# Tick 375 entra PERSONAJES sin fogonazo blanco.
	_run(intro, 375 - 360)
	if err == "" and (intro.phase != IntroScreen.Phase.CHARACTERS or intro.cover_rect().visible or card.visible):
		err = "tick 375: fase=%d cover=%s card=%s" % [intro.phase, str(intro.cover_rect().visible), str(card.visible)]

	# PERSONAJES mitad de entrada (375 + 15 = 390).
	_run(intro, 15)
	if err == "" and (not card.visible or absf(card.modulate.a - 0.5) > 0.01):
		err = "tick 390: personajes alfa=%f, esperada 0.5" % card.modulate.a

	# PERSONAJES mitad de salida (535 + 15 = 550).
	_run(intro, 550 - 390)
	if err == "" and absf(card.modulate.a - 0.5) > 0.01:
		err = "tick 550: personajes salida alfa=%f, esperada 0.5" % card.modulate.a

	# Tick 565 ya oculto; tick 595 entra EMBLEM.
	_run(intro, 15)
	if err == "" and card.visible:
		err = "tick 565: personajes sigue visible"
	_run(intro, 30)
	if err == "" and intro.phase != IntroScreen.Phase.EMBLEM:
		err = "tick 595: fase=%d, esperada EMBLEM" % intro.phase

	intro.free()
	audio.free()
	return true if err == "" else err


## La música del título empieza una sola vez en el tick 255 (195 + 60) y no se corta.
func test_musica_una_sola_vez_en_tick_255() -> Variant:
	var audio := _audio()
	var intro := _make(Vector2i(427, 240), audio)
	var starts := 0
	var prev := ""
	var first_at := -1
	for t in range(1, 900):
		intro.step()
		var cur := audio.current_music_id()
		if cur == "titlescreen" and prev != "titlescreen":
			starts += 1
			if first_at < 0:
				first_at = t
		prev = cur
	var final_music := audio.current_music_id()
	intro.free()
	audio.free()
	if starts != 1 or first_at != 255 or final_music != "titlescreen":
		return "arranques=%d primero=%d final='%s'" % [starts, first_at, final_music]
	return true


## Carteles autores.png y personajes.png enteros, centrados y 1:1 en 520, 427, 384 y 320.
func test_carteles_centrados_y_enteros_en_cuatro_anchos() -> Variant:
	for view: Vector2i in CARD_VIEWS:
		var audio := _audio()
		var intro := _make(view, audio)
		var err := ""
		for caso: Array in [[IntroScreen.Phase.AUTHORS, "autores.png"], [IntroScreen.Phase.CHARACTERS, "personajes.png"]]:
			_run_to(intro, caso[0])
			_run(intro, 30)
			var card := intro.card_sprite()
			if card.texture == null or not card.texture.resource_path.ends_with(caso[1]):
				err = "%s: textura inesperada %s" % [str(view), str(card.texture)]
				break
			if card.scale != Vector2.ONE:
				err = "%s %s: escala %s, no 1:1" % [str(view), caso[1], str(card.scale)]
				break
			var size := card.texture.get_size()
			var cx := card.position.x + size.x * 0.5
			var cy := card.position.y + size.y * 0.5
			if absf(cx - view.x * 0.5) > 0.5 or absf(cy - view.y * 0.5) > 0.5:
				err = "%s %s: descentrado (%.2f, %.2f)" % [str(view), caso[1], cx, cy]
				break
			var used := card.texture.get_image().get_used_rect()
			var drawn := Rect2(card.position + Vector2(used.position), Vector2(used.size))
			if not Rect2(Vector2.ZERO, Vector2(view)).encloses(drawn):
				err = "%s %s: recortado %s en %s" % [str(view), caso[1], str(drawn), str(view)]
				break
		intro.free()
		audio.free()
		if err != "":
			return err
	return true


## Decisión de Zuy: en SEGA los corredores se dibujan por delante del logo
## (orden: fondo, logo, corredores), para héroes y villanos y tras cambiar de vista.
func test_orden_dibujo_corredores_delante_del_logo() -> Variant:
	var err := ""
	for villains: bool in [false, true]:
		var sega := IntroSega.new()
		for view: Vector2i in [Vector2i(520, 240), Vector2i(320, 224), Vector2i(427, 240)]:
			sega.setup(view, villains)
			var bg_idx := sega.background_sprite().get_index()
			var logo_idx := sega.logo_sprite().get_index()
			if bg_idx >= logo_idx:
				err = "villanos=%s %s: fondo (%d) no va antes que logo (%d)" % [str(villains), str(view), bg_idx, logo_idx]
				break
			for i in IntroSega.RUNNERS.size():
				var runner_idx := sega.runner_sprite(i).get_index()
				if runner_idx <= logo_idx:
					err = "villanos=%s %s: corredor %d (%d) no va delante del logo (%d)" % [
						str(villains), str(view), i, runner_idx, logo_idx
					]
					break
			if err != "":
				break
		sega.free()
		if err != "":
			return err
	return true


## Saltar la presentación funciona en cualquier fase y deja la música y el título listos.
func test_saltar_en_cada_fase() -> Variant:
	for phase: IntroScreen.Phase in [
			IntroScreen.Phase.SEGA, IntroScreen.Phase.AUTHORS, IntroScreen.Phase.CHARACTERS,
			IntroScreen.Phase.EMBLEM, IntroScreen.Phase.LETTERS]:
		var audio := _audio()
		var intro := _make(Vector2i(427, 240), audio)
		_run_to(intro, phase)
		_run(intro, 10)
		var handled := intro.handle_input(_key())
		var ok := handled and intro.phase == IntroScreen.Phase.TITLE \
			and not intro.sega().visible and not intro.card_sprite().visible \
			and not intro.cover_rect().visible and audio.current_music_id() == "titlescreen"
		intro.free()
		audio.free()
		if not ok:
			return "saltar falló en fase %d" % phase
	return true
