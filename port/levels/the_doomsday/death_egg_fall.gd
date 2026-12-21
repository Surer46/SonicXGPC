class_name DeathEggFall
extends Node2D
## Esqueleto de la cinemática Death Egg Fall (A101).
##
## Va entre The Doomsday y Final Fall Acto 1. Esta tarea solo gestiona el ciclo
## de vida de la escena (música sin bucle, fondo, salto, ayuda SKIP y salida);
## la simulación y el dibujo de la animación se enchufarán en tareas posteriores.

signal next_scene_requested(scene_path: String)

const SCENE_PATH := "res://levels/the_doomsday/death_egg_fall.tscn"
const THE_DOOMSDAY_SCENE := "res://levels/the_doomsday/the_doomsday.tscn"
const MUSIC_ID := "metal_attacks_cutscene_2007"
const BACKGROUND_COLOR := Color8(64, 64, 224)
const PLACEHOLDER_TICKS := 120
const SKIP_HINT_LABEL := "SKIP"

var auto_change_scene: bool = true
var auto_step: bool = true
var view_size: Vector2i = ScreenMode.SIZES[ScreenMode.Aspect.ASPECT_16_9]

var _is_mobile: bool = false
var _setup_done: bool = false
var _finished: bool = false
var _tick: int = 0
var _audio: GameAudio = null
var _background: ColorRect = null
var _input_hints: UiInputHints = null


func _ready() -> void:
	if not _setup_done:
		var size := ScreenMode.size_of(ScreenMode.current(OS.get_cmdline_user_args()))
		setup(size)
		ScreenMode.apply(get_window(), view_size)


func _exit_tree() -> void:
	if _audio != null and is_instance_valid(_audio):
		_audio.on_screen_exit()


## Arma la escena. Idempotente: si ya está armada no repite la configuración.
func setup(
	p_size: Vector2i = Vector2i.ZERO,
	p_mobile: Variant = null,
	p_audio: GameAudio = null
) -> bool:
	if _setup_done:
		return true
	view_size = p_size if p_size.x > 0 and p_size.y > 0 else ScreenMode.size_of(ScreenMode.current(OS.get_cmdline_user_args()))
	_is_mobile = bool(p_mobile) if typeof(p_mobile) == TYPE_BOOL else TouchAvailability.is_mobile()
	_audio = p_audio if p_audio != null else GameAudio.shared()

	_background = ColorRect.new()
	_background.name = "Background"
	_background.color = BACKGROUND_COLOR
	_background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_background)

	_input_hints = UiInputHints.new()
	_input_hints.name = "InputHints"
	_input_hints.visible = not _is_mobile
	add_child(_input_hints)

	_apply_layout()
	if _audio != null and is_instance_valid(_audio):
		_audio.play_music(MUSIC_ID, false)

	_setup_done = true
	return true


func _physics_process(_delta: float) -> void:
	if auto_step:
		step()


## Avanza un tick fijo (60 ticks/s) de la cinemática.
func step() -> void:
	if not _setup_done or _finished:
		return
	_step_cutscene()
	_tick += 1
	if _cutscene_done():
		_finish()


## Gancho para avanzar la simulación de Death Egg Fall.
## Marcador temporal: la simulación real de la cinemática reemplazará este método.
func _step_cutscene() -> void:
	pass


## Indica si la cinemática ha concluido.
## Marcador temporal: devuelve true tras PLACEHOLDER_TICKS hasta que exista la simulación real.
func _cutscene_done() -> bool:
	return _tick >= PLACEHOLDER_TICKS


func _input(event: InputEvent) -> void:
	if not _setup_done or _finished or event == null:
		return
	if UiInput.is_emulated_mouse(event):
		return
	if UiInputHints.observe_input(event) and _input_hints != null:
		_layout_skip_hint()
	if _is_skip_input(event):
		skip()
		var vp := get_viewport()
		if vp != null:
			vp.set_input_as_handled()


## Termina la cinemática en el acto (salto del jugador).
func skip() -> void:
	_finish()


func tick_count() -> int:
	return _tick


func is_finished() -> bool:
	return _finished


func background_rect() -> ColorRect:
	return _background


func input_hints() -> UiInputHints:
	return _input_hints


func _is_skip_input(event: InputEvent) -> bool:
	if event is InputEventScreenTouch:
		return (event as InputEventScreenTouch).pressed
	if event is InputEventJoypadButton:
		var jb := event as InputEventJoypadButton
		if jb.pressed and jb.button_index == JOY_BUTTON_START:
			return true
	if event is InputEventKey:
		var k := event as InputEventKey
		if k.pressed and not k.echo and (k.keycode == KEY_P or k.physical_keycode == KEY_P):
			return true
	return UiInput.is_accept(event)


func _finish() -> void:
	if _finished:
		return
	_finished = true
	if _audio != null and is_instance_valid(_audio):
		_audio.stop_music()
	var next_path := ActCatalog.next_act_scene(THE_DOOMSDAY_SCENE)
	next_scene_requested.emit(next_path)
	if auto_change_scene and next_path != "" and is_inside_tree():
		var tree := get_tree()
		if tree != null:
			tree.change_scene_to_file(next_path)


func _apply_layout() -> void:
	if _background != null:
		_background.position = Vector2.ZERO
		_background.size = Vector2(view_size)
	_layout_skip_hint()


func _layout_skip_hint() -> void:
	if _input_hints == null:
		return
	_input_hints.layout(view_size)
	_apply_skip_hint_override()


func _apply_skip_hint_override() -> void:
	if _input_hints == null:
		return
	for node_name in ["BackIcon", "BackKey", "BackLabel"]:
		var n := _input_hints.get_node_or_null(node_name) as CanvasItem
		if n != null:
			n.visible = false
	var select_icon := _input_hints.get_node_or_null("SelectIcon") as Sprite2D
	var select_key := _input_hints.get_node_or_null("SelectKey") as UiText
	var select_label := _input_hints.get_node_or_null("SelectLabel") as UiText
	if select_label == null:
		return
	select_label.text = SKIP_HINT_LABEL
	select_label.visible = true

	var text_h := UiStyle.glyph_height() + 2 * UiStyle.TEXT_BOX_PAD
	var max_h := text_h
	var show_gamepad := _input_hints.is_showing_gamepad()
	var icon_w := 0
	var icon_h := 0
	if show_gamepad and select_icon != null and select_icon.texture != null:
		var icon_sz := select_icon.texture.get_size()
		icon_w = int(roundf(icon_sz.x))
		icon_h = int(roundf(icon_sz.y))
		max_h = maxi(max_h, icon_h)

	var bottom_y := view_size.y - UiInputHints.BOTTOM_MARGIN
	var row_top_y := bottom_y - max_h
	@warning_ignore("integer_division")
	var text_y := row_top_y + (max_h - text_h) / 2
	@warning_ignore("integer_division")
	var icon_y := row_top_y + (max_h - icon_h) / 2

	var x := view_size.x - UiInputHints.RIGHT_MARGIN
	x -= UiText.text_width(SKIP_HINT_LABEL)
	select_label.position = Vector2(x, text_y)

	if show_gamepad:
		if select_key != null:
			select_key.visible = false
		if select_icon != null:
			if icon_w > 0:
				x -= UiInputHints.ICON_TEXT_GAP + icon_w
				select_icon.position = Vector2(x, icon_y)
				select_icon.visible = true
			else:
				select_icon.visible = false
	else:
		if select_icon != null:
			select_icon.visible = false
		if select_key != null:
			var key_w := UiText.text_width(select_key.text)
			x -= UiInputHints.KEY_LABEL_GAP + key_w
			select_key.position = Vector2(x, text_y)
			select_key.visible = true
