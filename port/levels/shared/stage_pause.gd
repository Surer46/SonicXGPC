class_name StagePause
extends Node
## Integra el menú de pausa existente (PauseMenu, clásico y táctil) con una fase.
## Congela la fase y su audio al abrirse, reanuda al cerrarse y atiende EXIT.
## RESTART sale bloqueado y CHECKPOINT oculto.

signal paused_changed(is_paused: bool)
signal exit_requested
signal view_changed(view: Vector2i)

const TITLE_TEXTURE := "res://assets/final_fall/images/7684.png"
const DEFAULT_EXIT_HINT := "LEAVE THE STAGE"

var menu: PauseMenu = null
var is_paused: bool = false

var _can_open_cb: Callable = Callable()
var _set_audio_paused_cb: Callable = Callable()
var _stop_audio_cb: Callable = Callable()
var _resize_view_cb: Callable = Callable()
var _touch_controls: TouchControls = null
var _was_touch_suppressed: bool = false


func setup(p_view_size: Vector2i, config: Dictionary) -> void:
	_can_open_cb = config.get("can_open", Callable()) as Callable
	_set_audio_paused_cb = config.get("set_audio_paused", Callable()) as Callable
	_stop_audio_cb = config.get("stop_audio", Callable()) as Callable
	_resize_view_cb = config.get("resize_view", Callable()) as Callable
	var zone_label := str(config.get("zone_label", ""))
	var act_label := str(config.get("act_label", ""))
	var exit_hint := str(config.get("exit_hint", DEFAULT_EXIT_HINT))
	var title_texture := str(config.get("title_texture_path", TITLE_TEXTURE))
	_set_touch_controls(config.get("touch_controls", null) as TouchControls)

	if menu == null:
		menu = PauseMenu.new()
		menu.title_texture_path = title_texture
		menu.can_open = _can_open
		menu.checkpoint_state = _checkpoint_state
		menu.restart_enabled = false
		menu.options_factory = _make_options
		menu.zone_label = zone_label
		menu.act_label = act_label
		menu.exit_hint = exit_hint
		add_child(menu)
		menu.setup(p_view_size, UserSettings.active(), TouchAvailability.is_mobile())
		menu.opened.connect(_on_opened)
		menu.opened.connect(MenuAudio.pause)
		menu.resume_cued.connect(MenuAudio.resume)
		menu.resumed.connect(_on_resumed)
		menu.exit_requested.connect(_on_exit)
		menu.view_changed.connect(_on_view_changed)
		menu.cursor_cued.connect(MenuAudio.cursor)
		menu.accept_cued.connect(MenuAudio.accept)
		menu.back_cued.connect(MenuAudio.back)
	else:
		menu.zone_label = zone_label
		menu.act_label = act_label
		menu.exit_hint = exit_hint
		menu.view_size = p_view_size


func set_view_size(p_view_size: Vector2i) -> void:
	if menu != null:
		menu.view_size = p_view_size


func _set_touch_controls(controls: TouchControls) -> void:
	if _touch_controls != null and _touch_controls != controls \
			and _touch_controls.action_pressed.is_connected(_on_touch_action):
		_touch_controls.action_pressed.disconnect(_on_touch_action)
	_touch_controls = controls
	if _touch_controls != null \
			and not _touch_controls.action_pressed.is_connected(_on_touch_action):
		_touch_controls.action_pressed.connect(_on_touch_action)


func _on_touch_action(action: StringName) -> void:
	if action == PauseMenu.ACTION and menu != null:
		menu.open()


func _can_open() -> bool:
	return _can_open_cb.is_valid() and bool(_can_open_cb.call())


func _checkpoint_state() -> PauseMenu.Checkpoint:
	return PauseMenu.Checkpoint.HIDDEN


func _make_options() -> Node2D:
	return PauseOptionsPanel.new()


func _on_opened() -> void:
	is_paused = true
	if _touch_controls != null:
		_was_touch_suppressed = _touch_controls.suppressed
		_touch_controls.suppressed = true
	if _set_audio_paused_cb.is_valid():
		_set_audio_paused_cb.call(true)
	paused_changed.emit(true)


func _on_resumed() -> void:
	is_paused = false
	if _touch_controls != null:
		_touch_controls.suppressed = _was_touch_suppressed
	if InputMap.has_action(&"jump"):
		Input.action_release(&"jump")
	if _set_audio_paused_cb.is_valid():
		_set_audio_paused_cb.call(false)
	paused_changed.emit(false)


func _on_exit() -> void:
	if _stop_audio_cb.is_valid():
		_stop_audio_cb.call()
	exit_requested.emit()


func _on_view_changed(view: Vector2i) -> void:
	if _resize_view_cb.is_valid():
		_resize_view_cb.call(view)
	view_changed.emit(view)
