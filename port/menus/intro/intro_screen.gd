class_name IntroScreen
extends Node2D
## Presentación al abrir el juego (A139): SEGA, autores, personajes, emblema y
## letras; termina en la pantalla de título, que es su hija (así la música sigue
## sin corte). Determinista por ticks mediante step(), sin Tween.

signal scene_requested(scene_path: String)

enum Phase {
	SEGA,
	AUTHORS,
	CHARACTERS,
	EMBLEM,
	LETTERS,
	TITLE,
}

## Tiempos de la escena 0 del original (eventos #22 a #32) y fundidos propios
## de cada objeto leídos del .mfa (60 ticks/s).
const SEGA_LOGO_IN_TICK := 15
const SEGA_LOGO_FADE_IN_TICKS := 18
const SEGA_MELODY_TICK := 15
const SEGA_OUT_TICK := 155
const SEGA_LOGO_FADE_OUT_TICKS := 15
const SEGA_DURATION := 195

const CAPTION_FADE_TICKS := 30
## Contador C = 1 al terminar SEGA (tick 195): C > 60 música, C > 150 sale
## autores, C > 180 entra personajes, C > 340 sale personajes, C > 400 termina.
const MUSIC_TICK := 60
const AUTHORS_OUT_TICK := 150
const AUTHORS_DURATION := 180
const CHARACTERS_OUT_TICK := 160
const CHARACTERS_DURATION := 220

const REVEAL_TICKS := 60
const PROMPT_DELAY_TICKS := 30

const DURATIONS := {
	Phase.SEGA: SEGA_DURATION,
	Phase.AUTHORS: AUTHORS_DURATION,
	Phase.CHARACTERS: CHARACTERS_DURATION,
	Phase.EMBLEM: IntroEmblem.SPARKLE_ONLY_TICKS + IntroEmblem.EMBLEM_FADE_TICKS,
}

const MELODY := "sonic_3d_blast"
const SHOUT := "sega"
## Cada estrella del emblema, como en la demo de 2007 (escena 1, #8 a #19).
const STAR := "demo_27"
## Sorteos del original: 1 de cada 20 salen los villanos; 1 de cada 16, "SEGA!".
const VILLAINS_ONE_IN := 20
const SHOUT_ONE_IN := 16

var view_size := TitleBackdrop.VIEW_WIDE
var auto_step := true
var auto_change_scene := true

var phase: Phase = Phase.SEGA
var tick := 0
var phase_tick := 0
var villains := false
var melody := MELODY

var _setup_done := false
var _audio: GameAudio = null
var _music_started := false
## Área segura con la que está dispuesta la pantalla.
var _safe := Rect2i()

var _black: ColorRect = null
var _title: TitleScreen = null
var _sega: IntroSega = null
var _card: Sprite2D = null
var _card_textures: Dictionary = {}
var _emblem: IntroEmblem = null
var _cover: ColorRect = null


func _ready() -> void:
	if not _setup_done:
		var size := ScreenMode.size_of(ScreenMode.current(OS.get_cmdline_user_args()))
		setup(size, null, randi())
		ScreenMode.apply(get_window(), size)
	# La avanza la pantalla de título hija en cada fotograma.
	ScenePreloader.start()


func setup(p_size: Vector2i, p_mobile: Variant, p_seed: int, p_audio: GameAudio = null) -> void:
	view_size = p_size if p_size.x > 0 and p_size.y > 0 else TitleBackdrop.VIEW_WIDE
	_audio = p_audio
	_music_started = false
	phase = Phase.SEGA
	tick = 0
	phase_tick = 0

	var rng := RandomNumberGenerator.new()
	rng.seed = p_seed
	villains = rng.randi_range(0, VILLAINS_ONE_IN - 1) == 0
	melody = SHOUT if rng.randi_range(0, SHOUT_ONE_IN - 1) == 0 else MELODY

	for child in get_children():
		remove_child(child)
		child.free()
	_build_nodes(p_mobile)
	_safe = ScreenMode.safe_rect(view_size)
	_setup_done = true
	_apply_visuals()


func _physics_process(_delta: float) -> void:
	if auto_step:
		step()


func _input(event: InputEvent) -> void:
	if handle_input(event):
		var viewport := get_viewport()
		if viewport != null:
			viewport.set_input_as_handled()


func step() -> void:
	if not _setup_done:
		return
	tick += 1
	var next := ScreenMode.follow_menu(get_window() if is_inside_tree() else null, view_size, _safe)
	if next != Vector2i.ZERO:
		_set_view(next)
	if phase == Phase.TITLE:
		_title.step()
		return
	phase_tick += 1
	if phase_tick >= phase_duration(phase):
		_enter((phase + 1) as Phase)
		return
	if phase == Phase.SEGA and phase_tick == SEGA_MELODY_TICK:
		_game_audio().play_effect(melody)
	elif phase == Phase.AUTHORS and phase_tick == MUSIC_TICK:
		_start_music()
	_play_star()
	_apply_visuals()


func handle_input(event: InputEvent) -> bool:
	if not _setup_done or event == null or UiInput.is_emulated_mouse(event):
		return false
	if phase == Phase.TITLE:
		return _title.handle_input(event)
	TouchAvailability.observe_input(event)
	UiInputHints.observe_input(event)
	if not TitleScreen.is_start_input(event):
		return false
	_skip()
	return true


static func phase_duration(of: Phase) -> int:
	if of == Phase.LETTERS:
		return IntroEmblem.letters_ticks()
	return int(DURATIONS.get(of, 0))


func title_screen() -> TitleScreen:
	return _title


func sega() -> IntroSega:
	return _sega


func card_sprite() -> Sprite2D:
	return _card


func emblem() -> IntroEmblem:
	return _emblem


func cover_rect() -> ColorRect:
	return _cover


## La ventana cambió (giro, plegado): redispone todas las capas sin reiniciar.
func _set_view(view: Vector2i) -> void:
	view_size = view
	_safe = ScreenMode.safe_rect(view_size)
	_black.size = Vector2(view_size)
	_cover.size = Vector2(view_size)
	_title.view_size = view_size
	_sega.setup(view_size, villains)
	_fit_card()
	_emblem.setup(view_size, _title.piece_sprite("logo").position)
	_apply_visuals()


func _skip() -> void:
	var audio := _game_audio()
	audio.stop_sample(melody)
	audio.stop_sample(STAR)
	_start_music()
	_enter(Phase.TITLE)


func _enter(next: Phase) -> void:
	phase = next
	phase_tick = 0
	if phase == Phase.LETTERS:
		_game_audio().stop_sample(STAR)
	_play_star()
	_apply_visuals()
	if phase == Phase.TITLE:
		_title.begin_reveal(REVEAL_TICKS, PROMPT_DELAY_TICKS)


func _play_star() -> void:
	if phase == Phase.EMBLEM and IntroEmblem.star_lights(phase_tick):
		_game_audio().play_effect(STAR)


func _start_music() -> void:
	if _music_started:
		return
	_music_started = true
	MenuAudio.title_music(_game_audio())


func _game_audio() -> GameAudio:
	if _audio == null:
		_audio = GameAudio.shared()
	return _audio


func _build_nodes(p_mobile: Variant) -> void:
	_black = _make_rect("Negro", Color.BLACK)

	_title = (load(MenuRoutes.TITLE_SCENE) as PackedScene).instantiate() as TitleScreen
	_title.name = "Titulo"
	_title.auto_step = false
	_title.auto_change_scene = auto_change_scene
	_title.listen_input = false
	_title.audio = _audio
	_title.scene_requested.connect(func(path: String) -> void: scene_requested.emit(path))
	_title.setup(view_size, p_mobile)
	add_child(_title)

	_sega = IntroSega.new()
	_sega.name = "Sega"
	add_child(_sega)
	_sega.setup(view_size, villains)

	_card_textures = _load_card_textures()
	_card = Sprite2D.new()
	_card.name = "Cartel"
	_card.centered = false
	_card.visible = false
	add_child(_card)

	_emblem = IntroEmblem.new()
	_emblem.name = "Emblema"
	add_child(_emblem)
	_emblem.setup(view_size, _title.piece_sprite("logo").position)

	_cover = _make_rect("Fundido", Color.BLACK)


func _make_rect(node_name: String, color: Color) -> ColorRect:
	var rect := ColorRect.new()
	rect.name = node_name
	rect.color = color
	rect.size = Vector2(view_size)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(rect)
	return rect


func _apply_visuals() -> void:
	_black.visible = phase != Phase.TITLE
	_sega.visible = phase == Phase.SEGA
	_card.visible = false
	_card.modulate.a = 1.0
	_cover.visible = false
	_title.visible = phase >= Phase.EMBLEM
	_emblem.hide_all()

	match phase:
		Phase.SEGA:
			_sega.show_tick(phase_tick, phase_tick - SEGA_OUT_TICK, sega_logo_alpha(phase_tick))
		Phase.AUTHORS:
			_show_card("autores", card_alpha(phase_tick, AUTHORS_OUT_TICK))
		Phase.CHARACTERS:
			_show_card("personajes", card_alpha(phase_tick, CHARACTERS_OUT_TICK))
		Phase.EMBLEM:
			_show_title_emblem(_emblem.show_emblem_tick(phase_tick))
		Phase.LETTERS:
			_show_title_emblem(1.0)
			_emblem.show_letters_tick(phase_tick)
		Phase.TITLE:
			_title.backdrop().show_all()


static func sega_logo_alpha(t: int) -> float:
	if t < SEGA_LOGO_IN_TICK:
		return 0.0
	if t < SEGA_OUT_TICK:
		return clampf(float(t - SEGA_LOGO_IN_TICK) / SEGA_LOGO_FADE_IN_TICKS, 0.0, 1.0)
	return clampf(1.0 - float(t - SEGA_OUT_TICK) / SEGA_LOGO_FADE_OUT_TICKS, 0.0, 1.0)


static func card_alpha(t: int, out_tick: int) -> float:
	if t <= out_tick:
		return clampf(float(t) / CAPTION_FADE_TICKS, 0.0, 1.0)
	return clampf(1.0 - float(t - out_tick) / CAPTION_FADE_TICKS, 0.0, 1.0)


func _load_card_textures() -> Dictionary:
	var out: Dictionary = {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(IntroSega.JSON_PATH))
	if typeof(parsed) != TYPE_DICTIONARY:
		return out
	var pieces: Dictionary = parsed.get("piezas", {})
	for key: String in ["autores", "personajes"]:
		if not pieces.has(key):
			continue
		var path := IntroSega.DIR + str(pieces[key]["archivo"])
		if ResourceLoader.exists(path):
			out[key] = load(path)
	return out


func _show_card(key: String, alpha: float) -> void:
	_card.texture = _card_textures.get(key)
	_fit_card()
	_card.modulate.a = clampf(alpha, 0.0, 1.0)
	_card.visible = _card.texture != null and _card.modulate.a > 0.0


func _fit_card() -> void:
	if _card == null or _card.texture == null:
		return
	var size := _card.texture.get_size()
	_card.scale = Vector2.ONE
	_card.position = Vector2(
		floorf((view_size.x - size.x) * 0.5),
		floorf((view_size.y - size.y) * 0.5)
	)


func _show_title_emblem(alpha: float) -> void:
	_title.backdrop().show_emblem_only(alpha)
	_title.fade_rect().visible = false
