extends RefCounted
## Pruebas de A139: presentación al abrir el juego.

const INTRO_SCENE := preload("res://menus/intro/intro_screen.tscn")
const TITLE_SCENE := preload("res://menus/title/title_screen.tscn")
const VIEWS := [Vector2i(427, 240), Vector2i(384, 240), Vector2i(320, 224)]
const PIECES := ["emblema", "sonic", "knuckles", "tails", "logo", "mar_1", "mar_2", "mar_3", "mar_4", "mar_5"]

## Tabla de la demo: fila superior e inferior visibles (-1, -1 = tapada o ilegible),
## una fila cada 2 ticks desde 10,87 s: [SONIC, XG].
const TABLE := [
	[-1, -1, 0, 15], [-1, -1, 13, 30], [-1, -1, 33, 49], [-1, -1, 56, 73],
	[-1, -1, 83, 100], [-1, -1, 114, 131], [-1, -1, 149, 166], [0, 21, 189, 205],
	[16, 44, 157, 174], [43, 71, 130, 147], [74, 103, 107, 124], [109, 138, 88, 98],
	[149, 177, 73, 90], [117, 146, 62, 79], [90, 119, 55, 72], [67, 95, -1, -1],
	[48, 76, -1, -1], [33, 61, 65, 75], [22, 50, 67, 84], [15, 43, 80, 97],
	[12, 40, 97, 114], [13, 41, 118, 135], [18, 46, 143, 160], [27, 55, 173, 189],
	[40, 68, 177, 193], [57, 85, 155, 172], [78, 107, 138, 155], [103, 132, 135, 142],
	[133, 161, 116, 121], [137, 165, 111, 125], [115, 144, -1, -1], [98, 127, -1, -1],
	[85, 114, 120, 137], [76, 105, 131, 148], [71, 100, 146, 163], [70, 98, 165, 182],
	[73, 101, 189, 205], [80, 109, 174, 190], [91, 120, 162, 179], [106, 135, 155, 172],
	[125, 154, 157, 169], [149, 177, -1, -1], [134, 162, 165, 175], [122, 151, 167, 184],
	[115, 144, 181, 197], [113, 142, 177, 194], [113, 142, 174, 191], [118, 147, 177, 194],
	[127, 156, 179, 195], [141, 169, 179, 195], [136, 164, 179, 195], [135, 163, 179, 195],
	[138, 166, 179, 195],
]
const SONIC_REST := 138
const XG_REST := 179
const SONIC_HEIGHT := 29
const XG_HEIGHT := 17
const TOLERANCE := 3


static func _audio() -> GameAudio:
	return GameAudio.new()


static func _make(view: Vector2i, audio: GameAudio, p_seed: int = 1) -> IntroScreen:
	var intro: IntroScreen = INTRO_SCENE.instantiate()
	intro.auto_step = false
	intro.auto_change_scene = false
	intro.setup(view, false, p_seed, audio)
	return intro


static func _key() -> InputEventKey:
	var ev := InputEventKey.new()
	ev.physical_keycode = KEY_ENTER
	ev.pressed = true
	return ev


static func _run(intro: IntroScreen, ticks: int) -> void:
	for _i in ticks:
		intro.step()


static func _run_to(intro: IntroScreen, phase: IntroScreen.Phase) -> void:
	for _i in 2000:
		if intro.phase == phase:
			return
		intro.step()


static func _title_state(title: TitleScreen) -> Array:
	var out: Array = []
	for piece: String in PIECES:
		var sprite := title.piece_sprite(piece)
		out.append([piece, sprite.position, sprite.texture.resource_path, sprite.visible, sprite.modulate])
	for layer: String in ["cielo", "nubes_grandes", "nubes_medianas", "nubes_chicas"]:
		for sprite in title.cloud_sprites(layer):
			out.append([layer, sprite.position, sprite.visible, sprite.modulate])
	var prompt := title.prompt_node()
	out.append([prompt.text, prompt.position, prompt.visible])
	out.append(title.fade_rect().visible)
	return out


func test_orden_y_duracion_de_fases() -> Variant:
	var audio := _audio()
	var intro := _make(VIEWS[0], audio)
	var seen: Array = [[intro.phase, 0]]
	var music_at := -1
	for t in range(1, 1200):
		intro.step()
		if intro.phase != seen.back()[0]:
			seen.append([intro.phase, t])
		if music_at < 0 and audio.current_music_id() == "titlescreen":
			music_at = t
		if intro.phase == IntroScreen.Phase.TITLE:
			break
	var still_playing := audio.current_music_id()
	_run(intro, 300)
	var after := audio.current_music_id()
	intro.free()
	audio.free()
	# SEGA 195, autores 180, personajes 220, emblema 78+60, letras 104.
	var want := [
		[IntroScreen.Phase.SEGA, 0], [IntroScreen.Phase.AUTHORS, 195],
		[IntroScreen.Phase.CHARACTERS, 375], [IntroScreen.Phase.EMBLEM, 595],
		[IntroScreen.Phase.LETTERS, 733], [IntroScreen.Phase.TITLE, 837],
	]
	if seen != want:
		return "fases %s, esperado %s" % [str(seen), str(want)]
	if music_at != 195 + 60:
		return "la música empieza en el tick %d, esperado 255" % music_at
	if still_playing != "titlescreen" or after != "titlescreen":
		return "la música se corta al llegar al título: '%s' '%s'" % [still_playing, after]
	return true


func test_fundidos_y_rotulos() -> Variant:
	var audio := _audio()
	var intro := _make(VIEWS[0], audio)
	var err := ""
	var cover := intro.cover_rect()
	var bg := intro.sega().background_sprite()
	var logo := intro.sega().logo_sprite()
	if not intro.sega().visible or not bg.visible or bg.modulate.a != 1.0:
		err = "SEGA no empieza con el fondo claro visible"
	if err == "" and (logo.visible or cover.visible):
		err = "SEGA muestra el logo o un fundido en el tick 0"
	_run(intro, 15 + 9)
	if err == "" and (not logo.visible or absf(logo.modulate.a - 0.5) > 0.01):
		err = "logo SEGA a media aparición: %f" % logo.modulate.a
	_run(intro, 155 + 8 - 24)
	if err == "" and (logo.scale != Vector2.ONE or absf(logo.modulate.a - 0.4667) > 0.05):
		err = "logo SEGA al salir: escala %s alfa %f" % [str(logo.scale), logo.modulate.a]
	if err == "" and bg.scale.x <= 1.0:
		err = "el fondo claro no se amplía al salir: %s" % str(bg.scale)

	_run_to(intro, IntroScreen.Phase.AUTHORS)
	var card := intro.card_sprite()
	if err == "" and (intro.sega().visible or card.visible):
		err = "autores no empieza en negro"
	_run(intro, 15)
	if err == "" and (not card.visible or absf(card.modulate.a - 0.5) > 0.01):
		err = "autores a media aparición: %f" % card.modulate.a
	if err == "" and not card.texture.resource_path.ends_with("autores.png"):
		err = "imagen de autores: %s" % card.texture.resource_path
	_run(intro, 150 + 15 - 15)
	if err == "" and absf(card.modulate.a - 0.5) > 0.01:
		err = "autores a medio apagado: %f" % card.modulate.a

	_run_to(intro, IntroScreen.Phase.CHARACTERS)
	if err == "" and cover.visible:
		err = "personajes no debe tener fogonazo blanco"
	_run(intro, 15)
	if err == "" and (not card.visible or absf(card.modulate.a - 0.5) > 0.01):
		err = "personajes a media aparición: %f" % card.modulate.a
	if err == "" and not card.texture.resource_path.ends_with("personajes.png"):
		err = "imagen de personajes: %s" % card.texture.resource_path
	_run(intro, 160 + 15 - 15)
	if err == "" and absf(card.modulate.a - 0.5) > 0.01:
		err = "personajes a medio apagado: %f" % card.modulate.a

	_run_to(intro, IntroScreen.Phase.EMBLEM)
	var title := intro.title_screen()
	var emblem := title.piece_sprite("emblema")
	_run(intro, 77)
	var lit := intro.emblem().sparkle_sprites().filter(func(s: Sprite2D) -> bool: return s.visible)
	if err == "" and (emblem.visible or lit.is_empty()):
		err = "antes de 1,3 s: emblema %s, destellos %d" % [str(emblem.visible), lit.size()]
	if err == "" and (title.piece_sprite("logo").visible or title.piece_sprite("mar_1").visible
			or title.cloud_sprites("cielo")[0].visible or title.fade_rect().visible):
		err = "el emblema no está sobre negro"
	_run(intro, 31)
	if err == "" and (not emblem.visible or absf(emblem.modulate.r - 0.5) > 0.01):
		err = "emblema a media aparición: %s" % str(emblem.modulate)
	for piece: String in ["emblema", "sonic", "tails", "knuckles"]:
		var sp := title.piece_sprite(piece)
		if err == "" and sp.modulate.a != 1.0:
			err = "%s se transparenta a media aparición: %s" % [piece, str(sp.modulate)]

	_run_to(intro, IntroScreen.Phase.TITLE)
	if err == "" and (not title.fade_rect().visible or title.fade_rect().color.a != 1.0):
		err = "sin fogonazo blanco pleno al asentarse"
	_run(intro, 59)
	if err == "" and title.phase != TitleScreen.Phase.FADE_IN:
		err = "el fogonazo dura menos de 1 s"
	_run(intro, 1)
	if err == "" and (title.fade_rect().visible or title.prompt_node().visible):
		err = "tras el fogonazo: fundido %s, aviso %s" % [
			str(title.fade_rect().visible), str(title.prompt_node().visible)]
	_run(intro, 29)
	if err == "" and title.prompt_node().visible:
		err = "el aviso sale antes de 0,5 s"
	_run(intro, 1)
	if err == "" and not title.prompt_node().visible:
		err = "el aviso no sale a los 0,5 s"
	intro.free()
	audio.free()
	return true if err == "" else err


func test_curvas_contra_la_tabla() -> Variant:
	var audio := _audio()
	var intro := _make(VIEWS[0], audio)
	_run_to(intro, IntroScreen.Phase.LETTERS)
	var logo := intro.title_screen().piece_sprite("logo").position
	var rest := {"sonic": logo + Vector2(10, 0), "xg": logo + Vector2(20, 42)}
	var err := ""
	var tick := 0
	for i in TABLE.size():
		if i == TABLE.size() - 1:
			# La última muestra coincide con el paso al título.
			break
		while tick < i * 2:
			intro.step()
			tick += 1
		for letter in [["sonic", 0, SONIC_REST, SONIC_HEIGHT], ["xg", 2, XG_REST, XG_HEIGHT]]:
			var first: int = TABLE[i][letter[1]]
			var last: int = TABLE[i][letter[1] + 1]
			if first < 0:
				continue
			var sprite := intro.emblem().letter_sprite(letter[0])
			var top: int = int(sprite.position.y - rest[letter[0]].y) + int(letter[2])
			var bottom: int = top + int(letter[3]) - 1
			# Lo visible cabe en la letra y al menos un borde coincide (el otro
			# puede estar tapado o fuera de pantalla).
			var inside := first >= top - TOLERANCE and last <= bottom + TOLERANCE
			var edge := absi(first - top) <= TOLERANCE or absi(last - bottom) <= TOLERANCE
			if err == "" and (not sprite.visible or not inside or not edge):
				err = "muestra %d %s: curva %d-%d, demo %d-%d" % [i, letter[0], top, bottom, first, last]
	_run_to(intro, IntroScreen.Phase.TITLE)
	var end_sonic := IntroEmblem.letter_offset(IntroEmblem.SONIC_TOPS, IntroEmblem.letters_ticks())
	var end_xg := IntroEmblem.letter_offset(IntroEmblem.XG_TOPS, IntroEmblem.letters_ticks())
	intro.free()
	audio.free()
	if err == "" and (end_sonic != 0 or end_xg != 0):
		err = "las letras no acaban en su sitio: %d %d" % [end_sonic, end_xg]
	return true if err == "" else err


func test_saltar_en_cada_fase() -> Variant:
	for phase: IntroScreen.Phase in [
			IntroScreen.Phase.SEGA, IntroScreen.Phase.AUTHORS, IntroScreen.Phase.CHARACTERS,
			IntroScreen.Phase.EMBLEM, IntroScreen.Phase.LETTERS]:
		var touch := InputEventScreenTouch.new()
		touch.pressed = true
		var joy := InputEventJoypadButton.new()
		joy.pressed = true
		for event: InputEvent in [_key(), joy, touch]:
			var audio := _audio()
			var intro := _make(VIEWS[0], audio)
			_run_to(intro, phase)
			_run(intro, 20)
			var handled := intro.handle_input(event)
			var title := intro.title_screen()
			var ok := handled and intro.phase == IntroScreen.Phase.TITLE and title.visible \
				and title.phase == TitleScreen.Phase.FADE_IN and title.fade_rect().visible \
				and title.fade_rect().color.a == 1.0 and not intro.sega().visible \
				and not intro.card_sprite().visible and not intro.cover_rect().visible \
				and not intro.emblem().letter_sprite("xg").visible \
				and audio.current_music_id() == "titlescreen" and audio.sample_count(intro.melody) == 0
			for piece: String in PIECES:
				var sprite := title.piece_sprite(piece)
				ok = ok and sprite.visible and sprite.modulate.a == 1.0
			# Durante el fogonazo no hace nada; después, el título de siempre.
			var during := intro.handle_input(event)
			_run(intro, 60)
			var requested: Array[String] = []
			intro.scene_requested.connect(func(path: String) -> void: requested.append(path))
			intro.handle_input(event)
			_run(intro, TitleScreen.FADE_OUT_TICKS)
			intro.free()
			audio.free()
			# La entrada de mando y toque queda en estado global: no se hereda.
			TouchAvailability.reset_runtime_state()
			UiInputHints.reset_runtime_state()
			if not ok or during or requested != [MenuRoutes.MAIN_MENU_SCENE]:
				return "saltar en fase %d con %s: ok=%s durante=%s pide=%s" % [
					phase, event.get_class(), str(ok), str(during), str(requested)]
	return true


func test_tres_formatos_y_final_igual_al_titulo() -> Variant:
	for view: Vector2i in VIEWS:
		var audio := _audio()
		var intro := _make(view, audio)
		var bg := intro.sega().background_sprite()
		var err := ""
		var bounds := Rect2(bg.position, bg.texture.get_size())
		if not bounds.encloses(Rect2(Vector2.ZERO, Vector2(view))):
			err = "%s: el fondo de SEGA deja bandas: %s" % [str(view), str(bounds)]
		if err == "" and intro.sega().logo_sprite().position != Vector2(view / 2):
			err = "%s: logo descentrado" % str(view)
		for phase: IntroScreen.Phase in [IntroScreen.Phase.AUTHORS, IntroScreen.Phase.CHARACTERS]:
			_run_to(intro, phase)
			_run(intro, 60)
			var card := intro.card_sprite()
			if err == "" and card.texture != null:
				var used := card.texture.get_image().get_used_rect()
				var drawn := Rect2(card.position + Vector2(used.position), Vector2(used.size))
				if not Rect2(Vector2.ZERO, Vector2(view)).encloses(drawn):
					err = "%s: cartel cortado: %s" % [str(view), str(drawn)]
				var center_err := absf((card.position.x + card.texture.get_width() * 0.5) - view.x * 0.5)
				if err == "" and center_err > 0.5:
					err = "%s: cartel descentrado: %.2f" % [str(view), center_err]

		_run_to(intro, IntroScreen.Phase.TITLE)
		_run(intro, 90)
		var title: TitleScreen = TITLE_SCENE.instantiate()
		title.auto_step = false
		title.auto_change_scene = false
		title.setup(view, false)
		# Mismos ticks de fondo y aviso en su primer parpadeo.
		for _i in 90:
			title.step()
		var got := _title_state(intro.title_screen())
		var want := _title_state(title)
		# El parpadeo del título suelto va por otra fase: se compara aparte.
		var got_prompt: Array = got[got.size() - 2]
		var want_prompt: Array = want[want.size() - 2]
		got_prompt[2] = true
		want_prompt[2] = true
		if err == "" and got != want:
			err = "%s: el final difiere del título: %s / %s" % [str(view), str(got), str(want)]
		if err == "" and (intro.sega().visible or intro.card_sprite().visible or intro.cover_rect().visible
				or intro.emblem().letter_sprite("sonic").visible):
			err = "%s: quedan capas de la presentación encima" % str(view)
		title.free()
		intro.free()
		audio.free()
		if err != "":
			return err
	return true


func test_villanos_segun_la_semilla() -> Variant:
	var audio := _audio()
	var count := 0
	var seed_villains := -1
	for s in 600:
		var rng := RandomNumberGenerator.new()
		rng.seed = s
		if rng.randi_range(0, 19) == 0:
			count += 1
			seed_villains = s
	var heroes := _make(VIEWS[0], audio, seed_villains + 1)
	var again := _make(VIEWS[0], audio, seed_villains)
	var bad := _make(VIEWS[0], audio, seed_villains)
	var same := again.villains and bad.villains
	_run(bad, 100)
	_run(again, 100)
	var runner := bad.sega().runner_sprite(0)
	var texture := runner.texture.resource_path
	var deterministic := runner.position == again.sega().runner_sprite(0).position
	heroes.free()
	again.free()
	bad.free()
	audio.free()
	if count < 10 or count > 60:
		return "1 de cada 20: %d de 600" % count
	if not same or not deterministic:
		return "la semilla no decide el sorteo"
	if not texture.ends_with("active_5322.png") and not texture.ends_with("active_5323.png"):
		return "villanos con otra imagen: %s" % texture
	return true


func test_arranque_y_vuelta_desde_menu_sin_repetir() -> Variant:
	var cfg := ConfigFile.new()
	cfg.load("res://project.godot")
	var main := str(cfg.get_value("application", "run/main_scene", ""))
	if main != MenuRoutes.INTRO_SCENE:
		return "escena de arranque: %s" % main
	var menu := MainMenuScreen.new()
	var back := menu.title_scene_path
	menu.free()
	if back != MenuRoutes.TITLE_SCENE or back == MenuRoutes.INTRO_SCENE:
		return "el menú vuelve a %s" % back
	return true
