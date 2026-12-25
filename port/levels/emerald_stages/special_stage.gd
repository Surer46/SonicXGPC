class_name SpecialStage
extends Node2D
## Escena instanciable de una fase especial (special_stage.tscn).
## Recibe número de fase (1..7), identificador de personaje (Sonic, Tails o
## Knuckles) y fuente de entrada intercambiable.

@export var stage_number: int = 1
@export var character_id: int = PhysicsConstants.CHARACTER_SONIC
@export var auto_step: bool = true

var input_source: InputSource = null
var view_size: Vector2i = ScreenMode.SIZES[ScreenMode.Aspect.ASPECT_16_9]
var run: SpecialStageRun = null
var view: SpecialStageView = null

var _setup_done: bool = false
var _follows_window: bool = false


func _ready() -> void:
	if _setup_done:
		return
	var chosen_size := ScreenMode.size_of(ScreenMode.current(OS.get_cmdline_user_args()))
	setup(stage_number, character_id, input_source, chosen_size)
	ScreenMode.apply(get_window(), view_size)
	_follows_window = true


func setup(
	p_stage_number: int,
	p_character_id: int,
	p_input_source: InputSource,
	p_view_size: Vector2i = Vector2i.ZERO,
	rng_seed: int = 1
) -> void:
	stage_number = p_stage_number
	character_id = p_character_id
	input_source = p_input_source if p_input_source != null else HumanInput.new()
	view_size = (
		p_view_size
		if p_view_size.x > 0 and p_view_size.y > 0
		else ScreenMode.SIZES[ScreenMode.Aspect.ASPECT_16_9]
	)
	run = SpecialStageRun.new()
	run.setup(stage_number, input_source, rng_seed)

	if view == null:
		view = SpecialStageView.new()
		view.name = "SpecialStageView"
		add_child(view)
	view.setup(run, character_id, view_size)
	_setup_done = true


func resize_view(p_size: Vector2i) -> void:
	view_size = p_size
	if view != null:
		view.set_view_size(view_size)


func step() -> void:
	if not _setup_done or run == null:
		return
	run.tick()
	if view != null:
		view.step_visual(run.speed_factor)


func _process(_delta: float) -> void:
	if not _follows_window:
		return
	var next_view := ScreenMode.follow_window(get_window(), view_size)
	if next_view != Vector2i.ZERO:
		resize_view(next_view)


func _physics_process(_delta: float) -> void:
	if auto_step:
		step()
