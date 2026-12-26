class_name CutsceneScene
extends Node2D
## Base común de las escenas de cinemática (A349).
##
## Centraliza la entrada para saltar, el aviso SKIP adaptable, el montaje
## repartido, el seguimiento de ventana, el volumen de música, los efectos y la
## salida limpia. Cada cinemática redefine los ganchos de su simulación, vista,
## música, recursos y escena siguiente.

signal next_scene_requested(scene_path: String)

const Z_UI := 1300
const MUTED_DB := -80.0
const SKIP_HINT_SHOW_TICKS := 180
const SKIP_HINT_HIDE_TICKS := 600

var auto_change_scene: bool = true
var auto_step: bool = true
var view_size: Vector2i = ScreenMode.SIZES[ScreenMode.Aspect.ASPECT_16_9]

var _setup_done: bool = false
var _finished: bool = false
var _follows_window: bool = false
var _last_music_volume: int = -1
var _audio: GameAudio = null
var _sim: RefCounted = null
var _view: Node2D = null
var _skip_hint: SkipHint = null
## Montaje repartido en curso y lo que LevelGate ya cargó para él (A245).
var _mount: CutsceneMount = null
var _held: Array[Resource] = []


func _notification(what: int) -> void:
	MenuGoBack.handle_notification(self, what, _on_go_back_request)


func _on_go_back_request() -> void:
	if not _setup_done or _finished:
		return
	skip()


## Al jugarse sola, la simulación se arma ya y el resto, repartido (A245): el
## tick 0 empieza con todo montado.
func _ready() -> void:
	if _setup_done or _mount != null:
		return
	_prepare(ScreenMode.size_of(ScreenMode.current(OS.get_cmdline_user_args())), null)
	ScreenMode.apply(get_window(), view_size)
	_follows_window = true
	_mount = CutsceneMount.new()
	_mount.name = "Mount"
	add_child(_mount)
	_mount.mounted.connect(_on_mounted)
	_mount.start(_mount_steps(), LevelGate.entry_color(_entry_fade_color()),
			func() -> Array: return _view.call("materials"), _mount_warmup_frames())


func is_staged_setup_complete() -> bool:
	return _mount == null


## Paso pendiente del montaje (medidas).
func staged_stage_name() -> String:
	return "DONE" if _mount == null else _mount.stage_name()


## Nueva vista a mitad de la cinemática sin reiniciar el tick (A167).
func resize_view(view: Vector2i) -> void:
	view_size = view
	_apply_layout()


func _process(_delta: float) -> void:
	if not _follows_window:
		return
	var view := ScreenMode.follow_window(get_window(), view_size)
	if view != Vector2i.ZERO:
		resize_view(view)


func _exit_tree() -> void:
	if _audio != null and is_instance_valid(_audio):
		_audio.on_screen_exit()
		var player := _audio.music_player()
		if player != null:
			player.volume_db = 0.0


func _setup_scene(p_size: Vector2i, p_audio: GameAudio) -> bool:
	if _setup_done:
		return true
	if _mount != null:
		_mount.flush()
		return _setup_done
	_prepare(p_size, p_audio)
	for step_call: Callable in _mount_steps().values():
		step_call.call()
	_on_mounted()
	return _setup_done


## Con todo montado arranca la música (si hay) y empieza el tick 0.
func _on_mounted() -> void:
	_mount = null
	if _view == null or _skip_hint == null:
		return
	var music_id := _music_id()
	if music_id != "":
		if _audio != null and is_instance_valid(_audio):
			_audio.play_music(music_id, false)
		_apply_music_volume(int(_sim.call("music_volume")))
	_setup_done = true


func _prepare(p_size: Vector2i, p_audio: GameAudio) -> void:
	_held = LevelGate.held_resources(_scene_path())
	view_size = p_size if p_size.x > 0 and p_size.y > 0 \
			else ScreenMode.size_of(ScreenMode.current(OS.get_cmdline_user_args()))
	_audio = p_audio if p_audio != null else GameAudio.shared()
	_prepare_scene()
	if _sim != null:
		if _sim.has_signal("sound_requested"):
			_sim.connect("sound_requested", _on_sound_requested)
		if _sim.has_signal("music_stopped"):
			_sim.connect("music_stopped", _on_music_stopped)


func _mount_steps() -> Dictionary:
	return {"VIEW": _build_view, "HINTS": _build_hints}


func _build_hints() -> void:
	_skip_hint = SkipHint.new()
	_skip_hint.name = "SkipHint"
	_skip_hint.z_index = Z_UI
	_skip_hint.setup(SKIP_HINT_SHOW_TICKS, SKIP_HINT_HIDE_TICKS)
	add_child(_skip_hint)
	_apply_layout()


func _physics_process(_delta: float) -> void:
	if auto_step:
		step()


## Avanza un tick fijo (60 ticks/s) de la cinemática.
func step() -> void:
	if not _setup_done or _finished:
		return
	var hint_tick := _step_sim()
	if _skip_hint != null and hint_tick >= 0:
		_skip_hint.step(hint_tick)
	if _view != null:
		_view.call("sync")
	if _cutscene_done():
		_finish()


func _input(event: InputEvent) -> void:
	if not _setup_done or _finished or event == null:
		return
	if UiInput.is_emulated_mouse(event):
		return
	if _skip_hint != null:
		_skip_hint.observe_input(event)
	if _is_skip_input(event):
		skip()
		var vp := get_viewport()
		if vp != null:
			vp.set_input_as_handled()


## Termina la cinemática en el acto (salto del jugador).
func skip() -> void:
	if _finished:
		return
	if _exit_darken_frames(true) <= 0:
		if _sim != null:
			_sim.call("skip")
		if _view != null:
			_view.call("sync")
	_finish(true)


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


func _on_sound_requested(sound_id: String) -> void:
	if _audio == null or not is_instance_valid(_audio):
		return
	var music_id := _music_id()
	if music_id != "" and sound_id == music_id:
		if _audio.current_music_id() != sound_id:
			_audio.play_music(sound_id, false)
		return
	_audio.play_effect(sound_id)


func _on_music_stopped() -> void:
	if _audio != null and is_instance_valid(_audio):
		_audio.stop_music()


func _apply_music_volume(volume_pct: int) -> void:
	if volume_pct == _last_music_volume:
		return
	_last_music_volume = volume_pct
	if _audio == null or not is_instance_valid(_audio):
		return
	var player := _audio.music_player()
	if player == null:
		return
	var linear := clampf(float(volume_pct) / 100.0, 0.0, 1.0)
	player.volume_db = MUTED_DB if linear <= 0.0 else linear_to_db(linear)


func _finish(skipped: bool = false) -> void:
	if _finished:
		return
	_finished = true
	if _audio != null and is_instance_valid(_audio):
		_audio.stop_music()
	var darken: int = _exit_darken_frames(skipped)
	var next_path := _next_scene_path()
	next_scene_requested.emit(next_path)
	if auto_change_scene and next_path != "":
		var tree: SceneTree = get_tree() if is_inside_tree() else null
		if tree == null and get_parent() != null:
			var main := Engine.get_main_loop() as SceneTree
			if main != null and get_parent() == main.root:
				tree = main
		if tree != null:
			LevelGate.go(tree, next_path, darken)


func _apply_layout() -> void:
	_layout_scene()
	if _view != null:
		_view.call("set_view_size", view_size)
	if _skip_hint != null:
		_skip_hint.layout(view_size)


func is_finished() -> bool:
	return _finished


func input_hints() -> UiInputHints:
	return _skip_hint.input_hints() if _skip_hint != null else null


func skip_hint() -> SkipHint:
	return _skip_hint


func _scene_path() -> String:
	return ""


func _entry_fade_color() -> Color:
	return Color.BLACK


func _mount_warmup_frames() -> int:
	return 3


func _music_id() -> String:
	return ""


func _prepare_scene() -> void:
	pass


func _build_view() -> void:
	pass


func _step_sim() -> int:
	if _sim == null:
		return -1
	_sim.call("step")
	return int(_sim.call("tick_count"))


func _cutscene_done() -> bool:
	return false


func _next_scene_path() -> String:
	return ""


func _exit_darken_frames(_skipped: bool) -> int:
	return 0


func _layout_scene() -> void:
	pass
