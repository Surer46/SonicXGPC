class_name DeathEggFall
extends Node2D
## Escena de la cinemática Death Egg Fall (A101, A114).
##
## Va entre The Doomsday y Final Fall Acto 1. Conecta DeathEggFallSim con
## DeathEggFallView, el audio (música sin bucle, volumen y efectos) y la ayuda
## SKIP adaptable en PC.

signal next_scene_requested(scene_path: String)

const SCENE_PATH := "res://levels/the_doomsday/death_egg_fall.tscn"
const THE_DOOMSDAY_SCENE := "res://levels/the_doomsday/the_doomsday.tscn"
const BACKGROUND_COLOR := Color8(64, 64, 224)
const SKIP_HINT_LABEL := "SKIP"
## Imagen del texto del aviso (la otra del parpadeo es una imagen vacía).
const SKIP_HINT_TEXT_IMAGE := 4205
const Z_BACKGROUND := -100
const MUTED_DB := -80.0

var auto_change_scene: bool = true
var auto_step: bool = true
var view_size: Vector2i = ScreenMode.SIZES[ScreenMode.Aspect.ASPECT_16_9]

var _is_mobile: bool = false
var _setup_done: bool = false
var _finished: bool = false
var _tick: int = 0
var _last_music_volume: int = -1
var _audio: GameAudio = null
var _background: ColorRect = null
var _sim: DeathEggFallSim = null
var _view: DeathEggFallView = null
var _input_hints: UiInputHints = null
## A167: solo la escena que se juega sola sigue a la ventana.
var _follows_window := false
## A245: montaje repartido en curso y lo que LevelGate ya cargó para él.
var _mount: CutsceneMount = null
var _held: Array[Resource] = []
var _assets: FlightSceneAssets = null


## Lo que LevelGate carga en hilo antes de que haga falta (A245).
func prewarm_paths() -> Dictionary:
	return {
		"collision": "",
		"json": [DeathEggFallSim.ESCENA_JSON_PATH],
		"textures": DeathEggFallView.texture_paths,
		"audio": [DeathEggFallSim.MUSIC_ID, DeathEggFallSim.SFX_METAL_ENTRY,
				DeathEggFallSim.SFX_LASER_1, DeathEggFallSim.SFX_LASER_2],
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
	_prepare(ScreenMode.size_of(ScreenMode.current(OS.get_cmdline_user_args())), null, null)
	ScreenMode.apply(get_window(), view_size)
	_follows_window = true
	_mount = CutsceneMount.new()
	_mount.name = "Mount"
	add_child(_mount)
	_mount.mounted.connect(_on_mounted)
	_mount.start(_mount_steps(), LevelGate.entry_color(DeathEggFallSim.FADE_COLOR),
			func() -> Array: return _view.materials(), 3)


func is_staged_setup_complete() -> bool:
	return _mount == null


## Paso pendiente del montaje (medidas).
func staged_stage_name() -> String:
	return "DONE" if _mount == null else _mount.stage_name()


## A167: nueva vista a mitad de la cinemática.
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


## Arma la escena. Idempotente: si ya está armada no repite la configuración.
func setup(
	p_size: Vector2i = Vector2i.ZERO,
	p_mobile: Variant = null,
	p_audio: GameAudio = null
) -> bool:
	if _setup_done:
		return true
	if _mount != null:
		_mount.flush()
		return _setup_done
	_prepare(p_size, p_mobile, p_audio)
	for step_call: Callable in _mount_steps().values():
		step_call.call()
	_on_mounted()
	return _setup_done


## Con todo montado arranca la música y empieza el tick 0.
func _on_mounted() -> void:
	_mount = null
	if _view == null or _input_hints == null:
		return
	if _audio != null and is_instance_valid(_audio):
		_audio.play_music(DeathEggFallSim.MUSIC_ID, false)
	_apply_music_volume(_sim.music_volume())
	_setup_done = true


## Lo que no dibuja: simulación y tablas.
func _prepare(p_size: Vector2i, p_mobile: Variant, p_audio: GameAudio) -> void:
	_held = LevelGate.held_resources(SCENE_PATH)
	view_size = p_size if p_size.x > 0 and p_size.y > 0 else ScreenMode.size_of(ScreenMode.current(OS.get_cmdline_user_args()))
	_is_mobile = bool(p_mobile) if typeof(p_mobile) == TYPE_BOOL else TouchAvailability.is_mobile()
	_audio = p_audio if p_audio != null else GameAudio.shared()

	_background = ColorRect.new()
	_background.name = "Background"
	_background.color = BACKGROUND_COLOR
	_background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_background.z_index = Z_BACKGROUND
	add_child(_background)

	_sim = DeathEggFallSim.new()
	_sim.sound_requested.connect(_on_sound_requested)
	_sim.music_stopped.connect(_on_music_stopped)
	_assets = FlightSceneAssets.load_from_json(DeathEggFallSim.ESCENA_JSON_PATH)


func _mount_steps() -> Dictionary:
	return {"TEXTURES": _build_view, "HINTS": _build_hints}


func _build_view() -> void:
	_view = DeathEggFallView.new()
	_view.name = "CutsceneView"
	add_child(_view)
	if not _view.setup(_sim, view_size, _assets):
		push_warning("death_egg_fall: no se pudo construir la vista")
		return
	_view.preload_textures()


func _build_hints() -> void:
	_input_hints = UiInputHints.new()
	_input_hints.name = "InputHints"
	_input_hints.visible = false
	_input_hints.z_index = DeathEggFallView.Z_UI
	_input_hints.set_accept_only(SKIP_HINT_LABEL)
	add_child(_input_hints)

	_apply_layout()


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


func _step_cutscene() -> void:
	if _sim == null:
		return
	_sim.step()
	_apply_music_volume(_sim.music_volume())
	_update_skip_hint()
	if _view != null:
		_view.sync()


## El aviso SKIP parpadea como el rótulo Active 12 del original: solo se ve en
## PC mientras el actor skip_hint muestre la imagen del texto.
func _update_skip_hint() -> void:
	if _input_hints == null:
		return
	_input_hints.visible = not _is_mobile and _skip_hint_text_shown()


func _skip_hint_text_shown() -> bool:
	if _sim == null:
		return false
	for actor in _sim.actors():
		if int(actor.get("handle", -1)) == DeathEggFallSim.HANDLE_SKIP_HINT:
			return int(actor.get("image", 0)) == SKIP_HINT_TEXT_IMAGE
	return false


func _cutscene_done() -> bool:
	return _sim != null and _sim.is_finished()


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


## Termina la cinemática en el acto (salto del jugador).
func skip() -> void:
	if _finished:
		return
	if _sim != null:
		_sim.skip()
	if _view != null:
		_view.sync()
	_finish()


func tick_count() -> int:
	return _tick


func is_finished() -> bool:
	return _finished


func background_rect() -> ColorRect:
	return _background


func input_hints() -> UiInputHints:
	return _input_hints


func sim() -> DeathEggFallSim:
	return _sim


func view() -> DeathEggFallView:
	return _view


func _on_sound_requested(sound_id: String) -> void:
	if _audio == null or not is_instance_valid(_audio):
		return
	if sound_id == DeathEggFallSim.MUSIC_ID:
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
			LevelGate.go(tree, next_path)


func _apply_layout() -> void:
	if _background != null:
		_background.position = Vector2.ZERO
		_background.size = Vector2(view_size)
	# Las nubes dan la vuelta fuera de la banda que muestra la vista (A167).
	if _sim != null:
		_sim.cloud_wrap_margin = maxf(DeathEggFallSim.CLOUD_WRAP_MARGIN,
				DeathEggFallView.side_band(view_size.x))
	if _view != null:
		_view.set_view_size(view_size)
	if _input_hints != null:
		_input_hints.layout(view_size)
