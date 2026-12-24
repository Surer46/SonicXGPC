class_name AngelIslandDestruction
extends Node2D
## Escena de la cinemática The Destruction of Angel Island (A228).
##
## Va tras Final Fall Acto 2. Conecta AngelIslandDestructionSim con
## AngelIslandDestructionView, el audio (sin música, solo efectos de la demo y
## boom del Tornado) y la ayuda SKIP adaptable en PC, mando y táctil.

signal next_scene_requested(scene_path: String)

const SCENE_PATH := "res://levels/angel_island_destruction/angel_island_destruction.tscn"
const FINAL_FALL_2_SCENE := "res://levels/final_fall/final_fall_2.tscn"
const SKIP_HINT_LABEL := "SKIP"
const SKIP_SHOW_TICK := 150
const SKIP_HIDE_TICK := 600
const Z_UI := 1300

var auto_change_scene: bool = true
var auto_step: bool = true
var view_size: Vector2i = ScreenMode.SIZES[ScreenMode.Aspect.ASPECT_16_9]

var _is_mobile: bool = false
var _setup_done: bool = false
var _finished: bool = false
var _follows_window: bool = false
var _audio: GameAudio = null
var _sim: AngelIslandDestructionSim = null
var _view: AngelIslandDestructionView = null
var _input_hints: UiInputHints = null
## A245: montaje repartido en curso y lo que LevelGate ya cargó para él.
var _mount: CutsceneMount = null
var _held: Array[Resource] = []
var _demo_assets: FlightSceneAssets = null
var _complete_assets: FlightSceneAssets = null


## Lo que LevelGate carga en hilo antes de que haga falta (A245).
func prewarm_paths() -> Dictionary:
	return {
		"collision": "",
		"json": [AngelIslandDestructionData.DEMO_ESCENA_JSON,
				AngelIslandDestructionData.COMPLETE_ESCENA_JSON],
		"textures": AngelIslandDestructionView.texture_paths,
		"audio": [SampleNames.AID_GLOW, SampleNames.AID_FINAL_FLASH,
				SampleNames.AID_FRAGMENT, SampleNames.AID_TORNADO_BOOM],
	}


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
	_prepare(ScreenMode.size_of(ScreenMode.current(OS.get_cmdline_user_args())),
			null, null, AngelIslandDestructionData.DEFAULT_SEED)
	ScreenMode.apply(get_window(), view_size)
	_follows_window = true
	_mount = CutsceneMount.new()
	_mount.name = "Mount"
	add_child(_mount)
	_mount.mounted.connect(_on_mounted)
	_mount.start(_mount_steps(), LevelGate.entry_color(Color.WHITE),
			func() -> Array: return _view.materials(), 3)


func is_staged_setup_complete() -> bool:
	return _mount == null


## Paso pendiente del montaje (medidas).
func staged_stage_name() -> String:
	return "DONE" if _mount == null else _mount.stage_name()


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


func setup(
	p_size: Vector2i = Vector2i.ZERO,
	p_mobile: Variant = null,
	p_audio: GameAudio = null,
	p_seed: int = AngelIslandDestructionData.DEFAULT_SEED
) -> bool:
	if _setup_done:
		return true
	if _mount != null:
		_mount.flush()
		return _setup_done
	_prepare(p_size, p_mobile, p_audio, p_seed)
	for step_call: Callable in _mount_steps().values():
		step_call.call()
	_on_mounted()
	return _setup_done


## Con todo montado empieza el tick 0.
func _on_mounted() -> void:
	_mount = null
	_setup_done = _view != null and _input_hints != null


## Lo que no dibuja: simulación, tablas y silencio de la música anterior.
func _prepare(p_size: Vector2i, p_mobile: Variant, p_audio: GameAudio, p_seed: int) -> void:
	_held = LevelGate.held_resources(SCENE_PATH)
	view_size = p_size if p_size.x > 0 and p_size.y > 0 else ScreenMode.size_of(ScreenMode.current(OS.get_cmdline_user_args()))
	_is_mobile = bool(p_mobile) if typeof(p_mobile) == TYPE_BOOL else TouchAvailability.is_mobile()
	_audio = p_audio if p_audio != null else GameAudio.shared()

	_sim = AngelIslandDestructionSim.new()
	_sim.reset(p_seed)
	_sim.sound_requested.connect(_on_sound_requested)
	_sim.finished.connect(_finish)
	_demo_assets = FlightSceneAssets.load_from_json(AngelIslandDestructionData.DEMO_ESCENA_JSON)
	_complete_assets = FlightSceneAssets.load_from_json(
			AngelIslandDestructionData.COMPLETE_ESCENA_JSON)
	if _audio != null and is_instance_valid(_audio):
		_audio.stop_music()


func _mount_steps() -> Dictionary:
	return {"VIEW": _build_view, "HINTS": _build_hints}


func _build_view() -> void:
	_view = AngelIslandDestructionView.new()
	_view.name = "CutsceneView"
	add_child(_view)
	if not _view.setup(_sim, view_size, _demo_assets, _complete_assets):
		push_warning("angel_island_destruction: no se pudo construir la vista")


func _build_hints() -> void:
	_input_hints = UiInputHints.new()
	_input_hints.name = "InputHints"
	_input_hints.visible = false
	_input_hints.z_index = Z_UI
	_input_hints.set_accept_only(SKIP_HINT_LABEL)
	add_child(_input_hints)

	_apply_layout()


func _physics_process(_delta: float) -> void:
	if auto_step:
		step()


func step() -> void:
	if not _setup_done or _finished:
		return
	_sim.step()
	_update_skip_hint()
	if _view != null:
		_view.sync()


func _update_skip_hint() -> void:
	if _input_hints == null or _sim == null:
		return
	var t := _sim.tick_count()
	_input_hints.visible = not _is_mobile and t >= SKIP_SHOW_TICK and t < SKIP_HIDE_TICK


func _input(event: InputEvent) -> void:
	if not _setup_done or _finished or event == null:
		return
	if UiInput.is_emulated_mouse(event):
		return
	if UiInputHints.observe_input(event) and _input_hints != null:
		_input_hints.layout(view_size)
	if _is_skip_input(event):
		skip()
		var vp := get_viewport()
		if vp != null:
			vp.set_input_as_handled()


func skip() -> void:
	if _finished:
		return
	if _sim != null:
		_sim.skip()
	if _view != null:
		_view.sync()
	_finish()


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
	if _audio != null and is_instance_valid(_audio):
		_audio.play_effect(sound_id)


func _finish() -> void:
	if _finished:
		return
	_finished = true
	if _audio != null and is_instance_valid(_audio):
		_audio.stop_music()
	var next_path := MenuRoutes.consume_cutscene_return()
	next_scene_requested.emit(next_path)
	if auto_change_scene and next_path != "" and is_inside_tree():
		var tree := get_tree()
		if tree != null:
			LevelGate.go(tree, next_path)


func _apply_layout() -> void:
	if _view != null:
		_view.set_view_size(view_size)
	if _input_hints != null:
		_input_hints.layout(view_size)


func is_finished() -> bool:
	return _finished


func sim() -> AngelIslandDestructionSim:
	return _sim


func view() -> AngelIslandDestructionView:
	return _view


func input_hints() -> UiInputHints:
	return _input_hints
