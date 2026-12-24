class_name TitleScreen
extends Node2D
## Pantalla de título limpia (A76 / A85).
##
## Gestiona fundido de entrada, aviso inicial (PC / móvil) y fundido de salida
## hacia el menú principal al pulsar cualquier botón o tocar la pantalla.
## Delega el dibujo y movimiento del fondo a TitleBackdrop. Determinista por
## ticks mediante step(), sin Tween.

signal scene_requested(scene_path: String)

enum Phase {
	FADE_IN,
	PROMPT,
	FADE_OUT,
}

const VIEW_WIDE := TitleBackdrop.VIEW_WIDE
const VIEW_CLASSIC := TitleBackdrop.VIEW_CLASSIC
const CLASSIC_CENTER_SHIFT_X := TitleBackdrop.CLASSIC_CENTER_SHIFT.x

const FADE_IN_TICKS := 30
const FADE_OUT_TICKS := 25
const BLINK_TICKS := 25

## Posición vertical del aviso en 427x240 y 320x224.
const PROMPT_Y_WIDE := 221
const PROMPT_Y_CLASSIC := 213

var view_size: Vector2i = VIEW_WIDE:
	set(value):
		view_size = value
		if _setup_done:
			if _backdrop != null:
				_backdrop.view_size = value
			_apply_layout()

var auto_step: bool = true
var auto_change_scene: bool = true
## La presentación lo apaga: es ella quien le pasa la entrada.
var listen_input: bool = true
var fade_in_ticks: int = FADE_IN_TICKS
## Ticks sin aviso tras el fundido de entrada.
var prompt_delay_ticks: int = 0
var main_menu_scene_path: String = MenuRoutes.MAIN_MENU_SCENE

var phase: Phase = Phase.FADE_IN
var tick: int = 0
var phase_tick: int = 0
var blink_tick: int = 0
var pending_scene_path: String = ""
var missing_assets: Array[String] = []
## null = GameAudio.shared(). La presentación pone aquí el suyo.
var audio: GameAudio = null

var sea_braking: bool:
	get:
		return _backdrop.sea_braking if _backdrop != null else false

var sea_stopped: bool:
	get:
		return _backdrop.sea_stopped if _backdrop != null else false

var _setup_done := false
var _is_mobile := false
var _title_music_heard := false
## Área segura con la que está dispuesta la pantalla.
var _safe := Rect2i()

var _backdrop: TitleBackdrop = null
var _prompt_text: UiText = null
var _fade_rect: ColorRect = null


func _ready() -> void:
	if not _setup_done:
		var size := ScreenMode.size_of(ScreenMode.current(OS.get_cmdline_user_args()))
		setup(size)
		ScreenMode.apply(get_window(), size)
	# Dentro de la presentación la música la lleva ella.
	if listen_input:
		MenuAudio.title_music(audio)
	ScenePreloader.start()


func setup(p_size: Vector2i = VIEW_WIDE, p_mobile: Variant = null) -> void:
	view_size = p_size if p_size.x > 0 and p_size.y > 0 else VIEW_WIDE
	_is_mobile = bool(p_mobile) if typeof(p_mobile) == TYPE_BOOL else MenuRoutes.is_mobile_platform()
	tick = 0
	phase = Phase.FADE_IN
	phase_tick = 0
	blink_tick = 0
	pending_scene_path = ""
	_title_music_heard = false
	missing_assets.clear()

	_clear_children()
	_build_nodes()

	_setup_done = true
	ScreenOccupancy.register(self)
	_apply_layout()
	_apply_phase_visuals()


func screen_occupied_rects() -> Array[Rect2]:
	var out: Array[Rect2] = []
	var shown := is_visible_in_tree() if is_inside_tree() else visible
	if not _setup_done or not shown:
		return out
	var r := UiText.visible_rect(_prompt_text)
	if r.size != Vector2.ZERO:
		out.append(r)
	return out


func is_mobile() -> bool:
	return _is_mobile


func _physics_process(_delta: float) -> void:
	ScenePreloader.advance()
	if auto_step:
		step()


func _input(event: InputEvent) -> void:
	if listen_input and handle_input(event):
		var vp := get_viewport()
		if vp != null:
			vp.set_input_as_handled()


func step() -> void:
	if not _setup_done:
		return
	tick += 1
	# Dentro de la presentación la redispone ella, junto con sus otras capas.
	if listen_input:
		var next := ScreenMode.follow_menu(get_window() if is_inside_tree() else null, view_size, _safe)
		if next != Vector2i.ZERO:
			view_size = next
	if _backdrop != null:
		_backdrop.step()
	_step_phase()
	_apply_phase_visuals()
	_watch_music()


func handle_input(event: InputEvent) -> bool:
	if not _setup_done or event == null:
		return false
	if UiInput.is_emulated_mouse(event):
		return false
	TouchAvailability.observe_input(event)
	UiInputHints.observe_input(event)
	match phase:
		Phase.FADE_IN, Phase.FADE_OUT:
			return false
		Phase.PROMPT:
			if is_start_input(event):
				pending_scene_path = main_menu_scene_path
				phase = Phase.FADE_OUT
				phase_tick = 0
				_apply_phase_visuals()
				return true
			return false
	return false


## Entrada alargada desde blanco, para quien llega de la presentación.
func begin_reveal(p_fade_in_ticks: int, p_prompt_delay_ticks: int) -> void:
	fade_in_ticks = p_fade_in_ticks
	prompt_delay_ticks = p_prompt_delay_ticks
	_apply_phase_visuals()


func backdrop() -> TitleBackdrop:
	return _backdrop


func prompt_node() -> UiText:
	return _prompt_text


func fade_rect() -> ColorRect:
	return _fade_rect


func piece_sprite(piece_name: String) -> Sprite2D:
	return _backdrop.piece_sprite(piece_name) if _backdrop != null else null


func cloud_sprites(layer_name: String) -> Array[Sprite2D]:
	return _backdrop.cloud_sprites(layer_name) if _backdrop != null else []


func sonic_frame_index() -> int:
	return _backdrop.sonic_frame_index() if _backdrop != null else 0


func knuckles_frame_index() -> int:
	return _backdrop.knuckles_frame_index() if _backdrop != null else 0


func tails_frame_index() -> int:
	return _backdrop.tails_frame_index() if _backdrop != null else 0


func _clear_children() -> void:
	for child in get_children():
		remove_child(child)
		child.free()
	_backdrop = null
	_prompt_text = null
	_fade_rect = null


func _build_nodes() -> void:
	# Fondo animado
	_backdrop = TitleBackdrop.new()
	_backdrop.name = "Backdrop"
	add_child(_backdrop)
	_backdrop.setup(view_size)
	for path in _backdrop.missing_assets:
		missing_assets.append(path)

	# Aviso inicial (PC / móvil)
	_prompt_text = UiText.new()
	_prompt_text.name = "PromptText"
	_prompt_text.text = MenuRoutes.title_prompt(_is_mobile)
	_prompt_text.selected = true
	_prompt_text.align = UiText.Align.CENTER
	add_child(_prompt_text)

	# Fundido blanco encima de todo
	_fade_rect = ColorRect.new()
	_fade_rect.name = "WhiteFade"
	_fade_rect.color = Color(1.0, 1.0, 1.0, 1.0)
	_fade_rect.position = Vector2.ZERO
	_fade_rect.size = Vector2(view_size)
	_fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_fade_rect)


func _is_classic_view() -> bool:
	return ScreenMode.aspect_for_width(view_size.x) == ScreenMode.Aspect.ASPECT_4_3


func _step_phase() -> void:
	match phase:
		Phase.FADE_IN:
			phase_tick += 1
			if phase_tick >= fade_in_ticks:
				phase = Phase.PROMPT
				phase_tick = 0
				blink_tick = 0
		Phase.PROMPT:
			blink_tick += 1
		Phase.FADE_OUT:
			phase_tick += 1
			if phase_tick <= FADE_OUT_TICKS:
				MenuAudio.fade_music(phase_tick, FADE_OUT_TICKS, audio)
			if phase_tick == FADE_OUT_TICKS:
				MenuAudio.stop_music(audio)
				var target := pending_scene_path
				scene_requested.emit(target)
				if auto_change_scene and target != "" and is_inside_tree():
					var tree := get_tree()
					if tree != null:
						tree.change_scene_to_file(target)


## Al acabarse la música del título suena el remate, una sola vez.
func _watch_music() -> void:
	if phase == Phase.FADE_OUT:
		return
	if MenuAudio.is_title_music_playing(audio):
		_title_music_heard = true
	elif _title_music_heard:
		_title_music_heard = false
		MenuAudio.title_jingle(audio)


func _apply_layout() -> void:
	var classic := _is_classic_view()
	_safe = ScreenMode.safe_rect(view_size)
	var text_h := UiStyle.glyph_height() + 2 * UiStyle.TEXT_BOX_PAD
	var prompt_y := mini(PROMPT_Y_CLASSIC if classic else PROMPT_Y_WIDE, _safe.end.y - text_h)
	@warning_ignore("integer_division")
	_prompt_text.position = Vector2(view_size.x / 2, prompt_y)

	if _fade_rect != null:
		_fade_rect.size = Vector2(view_size)


func _apply_phase_visuals() -> void:
	match phase:
		Phase.FADE_IN:
			_prompt_text.visible = false
			_fade_rect.visible = true
			_fade_rect.color.a = clampf(1.0 - float(phase_tick) / float(fade_in_ticks), 0.0, 1.0)
		Phase.PROMPT:
			var shown := blink_tick - prompt_delay_ticks
			@warning_ignore("integer_division")
			_prompt_text.visible = shown >= 0 and ((shown / BLINK_TICKS) % 2) == 0
			_fade_rect.visible = false
			_fade_rect.color.a = 0.0
		Phase.FADE_OUT:
			_prompt_text.visible = false
			_fade_rect.visible = true
			_fade_rect.color.a = clampf(float(phase_tick) / float(FADE_OUT_TICKS), 0.0, 1.0)


## Cualquier tecla, botón, clic o toque (no rueda, stick, repetición ni botón
## del aparato).
static func is_start_input(event: InputEvent) -> bool:
	if UiInput.is_system_button(event):
		return false
	if event is InputEventKey:
		var k := event as InputEventKey
		return k.pressed and not k.echo
	if event is InputEventJoypadButton:
		return (event as InputEventJoypadButton).pressed
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if not mb.pressed:
			return false
		return not (
			mb.button_index == MOUSE_BUTTON_WHEEL_UP
			or mb.button_index == MOUSE_BUTTON_WHEEL_DOWN
			or mb.button_index == MOUSE_BUTTON_WHEEL_LEFT
			or mb.button_index == MOUSE_BUTTON_WHEEL_RIGHT
		)
	if event is InputEventScreenTouch:
		return (event as InputEventScreenTouch).pressed
	return false
