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

const SEGA_FADE_IN_TICKS := 18
const SEGA_MELODY_TICK := 15
const SEGA_ZOOM_TICK := 155
const SEGA_ZOOM_TICKS := 24

const AUTHORS_BLACK_TICKS := 18
const AUTHORS_IN_TICKS := 60
const AUTHORS_HOLD_TICKS := 60
const AUTHORS_OUT_TICKS := 36
## Evento #31: la música entra 60 ticks después de acabar SEGA.
const MUSIC_TICK := 60

const CHARACTERS_FLASH_TICKS := 54
const CHARACTERS_HOLD_TICKS := 96
const CHARACTERS_OUT_TICKS := 30

const REVEAL_TICKS := 60
const PROMPT_DELAY_TICKS := 30

const DURATIONS := {
	Phase.SEGA: SEGA_ZOOM_TICK + SEGA_ZOOM_TICKS,
	Phase.AUTHORS: AUTHORS_BLACK_TICKS + AUTHORS_IN_TICKS + AUTHORS_HOLD_TICKS + AUTHORS_OUT_TICKS,
	Phase.CHARACTERS: CHARACTERS_FLASH_TICKS + CHARACTERS_HOLD_TICKS + CHARACTERS_OUT_TICKS,
	Phase.EMBLEM: IntroEmblem.SPARKLE_ONLY_TICKS + IntroEmblem.EMBLEM_FADE_TICKS,
}

const AUTHORS_LINES := ["EUAN GALLACHER", "& JOSEPH WATERS", "PRESENT"]
const CHARACTERS_LINES := [
	"SONIC THE HEDGEHOG", "KNUCKLES THE ECHIDNA", "& MILES \"TAILS\" PROWER", "IN...",
]

const MELODY := "sonic_3d_blast"
const SHOUT := "sega"
const MUSIC := "titlescreen"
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
var _caption: IntroCaption = null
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


func caption() -> IntroCaption:
	return _caption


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
	_emblem.setup(view_size, _title.piece_sprite("logo").position)
	_apply_visuals()


func _skip() -> void:
	var audio := _game_audio()
	audio.stop_sample(melody)
	_start_music()
	_enter(Phase.TITLE)


func _enter(next: Phase) -> void:
	phase = next
	phase_tick = 0
	_apply_visuals()
	if phase == Phase.TITLE:
		_title.begin_reveal(REVEAL_TICKS, PROMPT_DELAY_TICKS)


func _start_music() -> void:
	if _music_started:
		return
	_music_started = true
	_game_audio().play_music(MUSIC, false)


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
	_title.scene_requested.connect(func(path: String) -> void: scene_requested.emit(path))
	_title.setup(view_size, p_mobile)
	add_child(_title)

	_sega = IntroSega.new()
	_sega.name = "Sega"
	add_child(_sega)
	_sega.setup(view_size, villains)

	_caption = IntroCaption.new()
	_caption.name = "Rotulo"
	add_child(_caption)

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
	_caption.visible = false
	_caption.modulate.a = 1.0
	_cover.visible = false
	_title.visible = phase >= Phase.EMBLEM
	_emblem.hide_all()

	match phase:
		Phase.SEGA:
			var zoom_ticks := phase_tick - SEGA_ZOOM_TICK
			_sega.show_tick(phase_tick, zoom_ticks)
			var alpha := 1.0 - float(phase_tick) / SEGA_FADE_IN_TICKS
			if zoom_ticks > 0:
				alpha = float(zoom_ticks) / SEGA_ZOOM_TICKS
			_set_cover(Color.BLACK, alpha)
		Phase.AUTHORS:
			var local := phase_tick - AUTHORS_BLACK_TICKS
			var out := local - AUTHORS_IN_TICKS - AUTHORS_HOLD_TICKS
			var alpha := float(local) / AUTHORS_IN_TICKS
			if out > 0:
				alpha = 1.0 - float(out) / AUTHORS_OUT_TICKS
			_show_caption(AUTHORS_LINES, alpha)
		Phase.CHARACTERS:
			var out := phase_tick - CHARACTERS_FLASH_TICKS - CHARACTERS_HOLD_TICKS
			_show_caption(CHARACTERS_LINES, 1.0 - float(maxi(out, 0)) / CHARACTERS_OUT_TICKS)
			_set_cover(Color.WHITE, 1.0 - float(phase_tick) / CHARACTERS_FLASH_TICKS)
		Phase.EMBLEM:
			_show_title_emblem(_emblem.show_emblem_tick(phase_tick))
		Phase.LETTERS:
			_show_title_emblem(1.0)
			_emblem.show_letters_tick(phase_tick)
		Phase.TITLE:
			_title.backdrop().show_all()


func _show_caption(lines: Array, alpha: float) -> void:
	_caption.show_lines(lines, view_size)
	_caption.modulate.a = clampf(alpha, 0.0, 1.0)
	_caption.visible = _caption.modulate.a > 0.0


func _set_cover(color: Color, alpha: float) -> void:
	_cover.color = Color(color, clampf(alpha, 0.0, 1.0))
	_cover.visible = _cover.color.a > 0.0


func _show_title_emblem(alpha: float) -> void:
	_title.backdrop().show_emblem_only(alpha)
	_title.fade_rect().visible = false
