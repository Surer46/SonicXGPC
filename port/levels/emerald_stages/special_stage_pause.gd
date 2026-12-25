class_name SpecialStagePause
extends Node
## Integra el menú de pausa existente (PauseMenu, clásico y táctil) con SpecialStage.
## Congela la fase y su audio al abrirse, reanuda al cerrarse y atiende RESTART/EXIT.

signal paused_changed(is_paused: bool)
signal restart_requested
signal exit_requested
signal view_changed(view: Vector2i)

var menu: PauseMenu = null
var is_paused: bool = false

var _stage: SpecialStage = null
var _was_touch_suppressed: bool = false


func setup(p_stage: SpecialStage, p_view_size: Vector2i) -> void:
	_stage = p_stage
	if menu == null:
		menu = PauseMenu.new()
		menu.title_texture_path = SpecialStageConstants.PAUSE_TITLE_TEXTURE
		menu.can_open = _can_open
		menu.checkpoint_state = _checkpoint_state
		menu.options_factory = _make_options
		menu.zone_label = "SPECIAL STAGE"
		menu.act_label = "STAGE %d" % _stage.stage_number
		menu.exit_hint = "LEAVE THE STAGE"
		add_child(menu)
		menu.setup(p_view_size, UserSettings.active(), TouchAvailability.is_mobile())
		menu.opened.connect(_on_opened)
		menu.opened.connect(MenuAudio.pause)
		menu.resume_cued.connect(MenuAudio.resume)
		menu.resumed.connect(_on_resumed)
		menu.restart_requested.connect(_on_restart)
		menu.exit_requested.connect(_on_exit)
		menu.view_changed.connect(_on_view_changed)
		menu.cursor_cued.connect(MenuAudio.cursor)
		menu.accept_cued.connect(MenuAudio.accept)
		menu.back_cued.connect(MenuAudio.back)
	else:
		menu.act_label = "STAGE %d" % _stage.stage_number
		menu.view_size = p_view_size
	_connect_touch()


func set_view_size(p_view_size: Vector2i) -> void:
	if menu != null:
		menu.view_size = p_view_size


func _connect_touch() -> void:
	if _stage == null or _stage.touch_controls == null:
		return
	if not _stage.touch_controls.action_pressed.is_connected(_on_touch_action):
		_stage.touch_controls.action_pressed.connect(_on_touch_action)


func _on_touch_action(action: StringName) -> void:
	if action == PauseMenu.ACTION and menu != null:
		menu.open()


func _can_open() -> bool:
	if _stage == null or _stage.run == null:
		return false
	if _stage.run.roads.start_fade_ticks < SpecialStageConstants.CARD_EXIT_END_TICK:
		return false
	if _stage.run.failing or _stage.run.emerald_reached or _stage.run.finished:
		return false
	if _stage.results != null and _stage.results.active:
		return false
	return true


func _checkpoint_state() -> PauseMenu.Checkpoint:
	return PauseMenu.Checkpoint.HIDDEN


func _make_options() -> Node2D:
	return PauseOptionsPanel.new()


func _on_opened() -> void:
	is_paused = true
	if _stage != null and _stage.touch_controls != null:
		_was_touch_suppressed = _stage.touch_controls.suppressed
		_stage.touch_controls.suppressed = true
	if _stage != null and _stage.audio_controller != null:
		_stage.audio_controller.set_paused(true)
	paused_changed.emit(true)


func _on_resumed() -> void:
	is_paused = false
	if _stage != null and _stage.touch_controls != null:
		_stage.touch_controls.suppressed = _was_touch_suppressed
	if InputMap.has_action(&"jump"):
		Input.action_release(&"jump")
	if _stage != null and _stage.audio_controller != null:
		_stage.audio_controller.set_paused(false)
	paused_changed.emit(false)


func _on_restart() -> void:
	if _stage != null and _stage.audio_controller != null:
		_stage.audio_controller.stop_all_stage_audio()
	restart_requested.emit()


func _on_exit() -> void:
	if _stage != null and _stage.audio_controller != null:
		_stage.audio_controller.stop_all_stage_audio()
	exit_requested.emit()


func _on_view_changed(view: Vector2i) -> void:
	if _stage != null:
		_stage.resize_view(view)
	view_changed.emit(view)
