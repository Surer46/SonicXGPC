class_name ActLoader
extends RefCounted
## Montaje repartido en fotogramas del dibujo y audio de un acto detrás de la
## tarjeta de acto (A137).
##
## Solo presentación: lee la simulación (level, player) ya cargada en el primer
## fotograma y nunca la modifica. Si la tarjeta está por descubrir el nivel o
## termina antes (pruebas), flush() completa lo pendiente de una vez.
##
## La escena aporta decor, level, player, act_card y _after_level_tick(); aquí
## se le crean objects_view, hud y touch_controls.

const OBJECTS_SCRIPT := preload("res://engine/presentation/level/level_objects_view.gd")

## Presupuesto por fotograma en microsegundos para pasos incrementales.
const STEP_BUDGET_USEC := 5000

enum Stage {
	DECOR_BEGIN,
	DECOR_STEP,
	OBJECTS_BEGIN,
	OBJECTS_STEP,
	HUD,
	TOUCH,
	AUDIO,
	DONE,
}

var _scene: Node2D = null
var _act_name := ""
var _layout_path := ""
var _stage: int = Stage.DONE


func start(scene: Node2D, act_name: String, layout_path: String) -> void:
	_scene = scene
	_act_name = act_name
	_layout_path = layout_path
	_stage = Stage.DECOR_BEGIN
	# Los efectos se piden ya en hilo: llegan cargados a la etapa de audio.
	LevelAudio.request_effects(scene.level.frame_index)


func is_done() -> bool:
	return _stage == Stage.DONE


## Nombre de la etapa pendiente (medidas).
func stage_name() -> String:
	return str(Stage.find_key(_stage))


## Ejecuta un paso del montaje repartido. Devuelve true cuando ya terminó.
func step(budget_usec: int = STEP_BUDGET_USEC) -> bool:
	if _stage == Stage.DONE:
		return true
	if _scene == null or not is_instance_valid(_scene) or _scene.level == null:
		_stage = Stage.DONE
		return true
	match _stage:
		Stage.DECOR_BEGIN:
			if not _scene.decor.begin_build(_layout_path):
				push_warning("%s: no se pudo construir el decorado (%s)" % [_act_name, _layout_path])
				_stage = Stage.OBJECTS_BEGIN
			else:
				_stage = Stage.DECOR_STEP
		Stage.DECOR_STEP:
			if _scene.decor.step_build(budget_usec):
				_stage = Stage.OBJECTS_BEGIN
		Stage.OBJECTS_BEGIN:
			_scene.objects_view = OBJECTS_SCRIPT.new()
			_scene.objects_view.name = "Objects"
			_scene.add_child(_scene.objects_view)
			if not _scene.objects_view.begin_setup(_scene.level):
				push_warning("%s: no se pudo construir la vista de objetos" % _act_name)
				_stage = Stage.HUD
			else:
				_stage = Stage.OBJECTS_STEP
		Stage.OBJECTS_STEP:
			if _scene.objects_view.step_setup(budget_usec):
				_stage = Stage.HUD
		Stage.HUD:
			_scene.hud = LevelHud.new()
			_scene.hud.name = "Hud"
			_scene.add_child(_scene.hud)
			if not _scene.hud.setup(_scene.level, _scene.player):
				push_warning("%s: no se pudo construir el HUD" % _act_name)
			_stage = Stage.TOUCH
		Stage.TOUCH:
			_scene.touch_controls = TouchControls.new()
			_scene.touch_controls.name = "TouchControls"
			_scene.add_child(_scene.touch_controls)
			_scene.touch_controls.setup(_scene.level.camera.screen_size())
			_scene.touch_controls.visibility_changed.connect(_scene.hud.sync_touch_layout)
			if _scene.act_card != null and is_instance_valid(_scene.act_card):
				_scene.touch_controls.suppressed = true
			_stage = Stage.AUDIO
		Stage.AUDIO:
			var level_audio := LevelAudio.new()
			_scene.add_child(level_audio)
			level_audio.attach(_scene.level)
			if not _scene.level.ticked.is_connected(_scene._after_level_tick):
				_scene.level.ticked.connect(_scene._after_level_tick)
			_stage = Stage.DONE
	return _stage == Stage.DONE


## Completa de una vez todos los pasos pendientes.
func flush() -> void:
	while _stage != Stage.DONE:
		if _stage == Stage.DECOR_STEP:
			_scene.decor.finish_build()
			_stage = Stage.OBJECTS_BEGIN
		elif _stage == Stage.OBJECTS_STEP:
			_scene.objects_view.finish_setup()
			_stage = Stage.HUD
		else:
			step(0)
