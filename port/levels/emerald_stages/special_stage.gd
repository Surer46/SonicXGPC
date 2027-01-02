class_name SpecialStage
extends Node2D
## Escena instanciable de una fase especial (special_stage.tscn).
## Recibe número de fase (1..7), identificador de personaje (Sonic, Tails o
## Knuckles) y fuente de entrada intercambiable. Integra simulación, vista,
## HUD, presentación, resultados, audio, controles táctiles y menú de pausa.

signal stage_completed(outcome: String, score_earned: int, emeralds_after: Array)

@export var stage_number: int = 1
@export var character_id: int = PhysicsConstants.CHARACTER_SONIC
@export var auto_step: bool = true

var input_source: InputSource = null
var view_size: Vector2i = ScreenMode.SIZES[ScreenMode.Aspect.ASPECT_16_9]
var run: SpecialStageRun = null
var results: SpecialStageResults = null
var view: SpecialStageView = null
var hud: SpecialStageHud = null
var results_view: SpecialStageResultsView = null
var audio_controller: SpecialStageAudio = null
var touch_controls: TouchControls = null
var pause_controller: StagePause = null

## Estado de esmeraldas y puntuación de la partida en curso.
var owned_emeralds: Array[bool] = []
var score_total: int = 0
var persist_to_save_store: bool = false

var _setup_done: bool = false
var _follows_window: bool = false
var _results_started: bool = false
var _completion_emitted: bool = false


func _ready() -> void:
	if _setup_done:
		return
	var chosen_size := ScreenMode.size_of(ScreenMode.current(OS.get_cmdline_user_args()))
	EmeraldTrip.enter_stage(self, chosen_size, OS.get_cmdline_user_args())
	ScreenMode.apply(get_window(), view_size)
	_follows_window = true


func setup(
	p_stage_number: int,
	p_character_id: int,
	p_input_source: InputSource,
	p_view_size: Vector2i = Vector2i.ZERO,
	rng_seed: int = 1,
	p_owned_emeralds: Array = [],
	p_initial_score: int = 0,
	p_audio: GameAudio = null
) -> void:
	stage_number = p_stage_number
	character_id = p_character_id
	input_source = p_input_source if p_input_source != null else HumanInput.new()
	view_size = (
		p_view_size
		if p_view_size.x > 0 and p_view_size.y > 0
		else ScreenMode.SIZES[ScreenMode.Aspect.ASPECT_16_9]
	)
	owned_emeralds = _sanitize_emeralds(p_owned_emeralds)
	score_total = maxi(0, p_initial_score)
	_results_started = false
	_completion_emitted = false

	run = SpecialStageRun.new()
	run.setup(stage_number, input_source, rng_seed)

	results = SpecialStageResults.new()
	results.reset()
	results.score_added.connect(_on_results_score_added)
	results.finished.connect(_on_results_finished)

	if view == null:
		view = SpecialStageView.new()
		view.name = "SpecialStageView"
		add_child(view)
	view.setup(run, character_id, view_size)

	if hud == null:
		hud = SpecialStageHud.new()
		add_child(hud)
	hud.setup(run, results, view_size)

	if results_view == null:
		results_view = SpecialStageResultsView.new()
		add_child(results_view)
	results_view.setup(results, view_size)

	if touch_controls == null:
		touch_controls = TouchControls.new()
		touch_controls.name = "TouchControls"
		add_child(touch_controls)
	touch_controls.setup(view_size, UserSettings.active(), false)
	touch_controls.set_piece_anchor(
		"pause",
		SpecialStageConstants.TOUCH_PAUSE_ANCHOR,
		SpecialStageConstants.TOUCH_PAUSE_MARGIN
	)
	touch_controls.set_hidden_pieces(SpecialStageConstants.TOUCH_HIDDEN_PIECES)

	_setup_pause()

	if audio_controller == null:
		audio_controller = SpecialStageAudio.new()
	audio_controller.setup(run, results, p_audio, true)

	_sync_touch()
	_sync_top_clearance()
	_setup_done = true


func _setup_pause() -> void:
	if pause_controller == null:
		pause_controller = StagePause.new()
		pause_controller.name = "StagePause"
		add_child(pause_controller)
	pause_controller.setup(view_size, {
		"zone_label": "SPECIAL STAGE",
		"act_label": "STAGE %d" % stage_number,
		"title_texture_path": SpecialStageConstants.PAUSE_TITLE_TEXTURE,
		"can_open": _can_open_pause,
		"touch_controls": touch_controls,
		"set_audio_paused": _set_audio_paused,
		"stop_audio": _stop_stage_audio,
		"resize_view": resize_view,
	})


func resize_view(p_size: Vector2i) -> void:
	view_size = p_size
	if view != null:
		view.set_view_size(view_size)
	if hud != null:
		hud.set_view_size(view_size)
	if results_view != null:
		results_view.set_view_size(view_size)
	if touch_controls != null:
		touch_controls.view_size = view_size
	if pause_controller != null:
		pause_controller.set_view_size(view_size)
	_sync_top_clearance()


func step() -> void:
	if not _setup_done or run == null:
		return
	if pause_controller != null and pause_controller.is_paused:
		return

	if not run.finished:
		run.tick()

	if run.emerald_reached and run.win_fade_alpha == 0 and not _results_started:
		_results_started = true
		results.start(stage_number, character_id, run.rings, run.is_perfect(), owned_emeralds)
		owned_emeralds = results.owned_after.duplicate()

	if _results_started and not results.completed:
		results.step()

	if run.finished and run.outcome != "win" and not _completion_emitted:
		_completion_emitted = true
		stage_completed.emit(run.outcome, 0, owned_emeralds.duplicate())

	_sync_top_clearance()
	if view != null:
		view.step_visual(run.speed_factor)
	if hud != null:
		hud.sync()
	if results_view != null:
		results_view.sync()
	_sync_touch()


## Los botones aparecen al acabar la presentación, como en los actos.
func _sync_touch() -> void:
	touch_controls.suppressed = (
		run.roads.start_fade_ticks < SpecialStageConstants.CARD_EXIT_END_TICK
		or _results_started or run.failing or run.emerald_reached
	)


func _sync_top_clearance() -> void:
	var clearance := 0.0
	if touch_controls != null and touch_controls.visible and touch_controls.is_button_visible("pause"):
		var pr := touch_controls.piece_rect("pause")
		if pr.size.y > 0:
			clearance = float(pr.end.y) + SpecialStageConstants.NOTICE_MIN_TOP_GAP
	if view != null and view.entities != null:
		view.entities.top_clearance_y = clearance


func _can_open_pause() -> bool:
	if run == null:
		return false
	if run.roads.start_fade_ticks < SpecialStageConstants.CARD_EXIT_END_TICK:
		return false
	if run.failing or run.emerald_reached or run.finished:
		return false
	if results != null and results.active:
		return false
	return true


func _set_audio_paused(paused: bool) -> void:
	if audio_controller != null:
		audio_controller.set_paused(paused)


func _stop_stage_audio() -> void:
	if audio_controller != null:
		audio_controller.stop_all_stage_audio()


func _on_results_score_added(delta: int) -> void:
	score_total += delta


func _on_results_finished() -> void:
	if _completion_emitted:
		return
	_completion_emitted = true
	if persist_to_save_store and SaveStore.active_slot >= 0:
		SaveStore.update_progress({
			"score": score_total,
			"emeralds": owned_emeralds.duplicate(),
		})
	stage_completed.emit("win", results.score_earned, owned_emeralds.duplicate())


func _process(_delta: float) -> void:
	if not _follows_window:
		return
	var next_view := ScreenMode.follow_window(get_window(), view_size)
	if next_view != Vector2i.ZERO:
		resize_view(next_view)


func _physics_process(_delta: float) -> void:
	if auto_step:
		step()


static func _sanitize_emeralds(raw: Array) -> Array[bool]:
	var out: Array[bool] = []
	for i in SpecialStageConstants.STAGE_COUNT:
		out.append(i < raw.size() and bool(raw[i]))
	return out
