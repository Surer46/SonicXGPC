class_name ActLoader
extends RefCounted
## Montaje repartido en fotogramas del dibujo y audio de un acto detrás de la
## tarjeta de acto (A137).
##
## Solo presentación: lee la simulación (level, player) ya cargada en el primer
## fotograma y nunca la modifica. Si la tarjeta está por descubrir el nivel o
## termina antes (pruebas), flush() completa lo pendiente de una vez.
##
## A174: la música se monta en la primera etapa (suena desde la tarjeta) y los
## efectos al final, donde antes se montaba todo el audio.
##
## La escena aporta decor, level, player, act_card y _after_level_tick(); aquí
## se le crean objects_view, water_view, hud y touch_controls.

const OBJECTS_SCRIPT := preload("res://engine/presentation/level/level_objects_view.gd")
const PLAIN_PARALLAX := preload("res://engine/presentation/level/plain_parallax.gd")

## Presupuesto por fotograma en microsegundos para pasos incrementales.
const STEP_BUDGET_USEC := 5000
## Fotogramas que la etapa de música espera, como mucho, a las cargas en hilo.
const MUSIC_WAIT_FRAMES := 30

enum Stage {
	AUDIO_REQUEST,
	MUSIC,
	PARALLAX,
	DECOR_BEGIN,
	DECOR_STEP,
	OBJECTS_BEGIN,
	OBJECTS_STEP,
	EFFECTS_PRELOAD_BEGIN,
	EFFECTS_PRELOAD_STEP,
	HUD,
	TOUCH,
	EFFECTS,
	DONE,
}

var _scene: Node2D = null
## A244: montaje por lista de pasos (escenas sin terreno, como el vuelo).
var _steps: Array[Callable] = []
var _step_names: PackedStringArray = []
var _act_name := ""
var _layout_path := ""
var _stage: int = Stage.DONE
var _music_wait := 0
## Nodo de audio: la música se monta en la primera etapa y los efectos al final.
var _level_audio: LevelAudio = null


func start(scene: Node2D, act_name: String, layout_path: String) -> void:
	_scene = scene
	_act_name = act_name
	_layout_path = layout_path
	_stage = Stage.AUDIO_REQUEST
	_music_wait = 0


## A244: el mismo reparto para una escena que entrega sus propios pasos,
## {nombre: Callable}, que se ejecutan en ese orden, uno por fotograma.
func start_steps(steps: Dictionary) -> void:
	_steps.assign(steps.values())
	_step_names = PackedStringArray(steps.keys())
	_stage = Stage.DONE


func is_done() -> bool:
	return _stage == Stage.DONE and _steps.is_empty()


## Nombre de la etapa pendiente (medidas).
func stage_name() -> String:
	if not _steps.is_empty():
		return _step_names[0]
	return str(Stage.find_key(_stage))


## Ejecuta un paso del montaje repartido. Devuelve true cuando ya terminó.
func step(budget_usec: int = STEP_BUDGET_USEC) -> bool:
	if not _steps.is_empty():
		var next: Callable = _steps.pop_front()
		_step_names.remove_at(0)
		next.call()
		return _steps.is_empty()
	if _stage == Stage.DONE:
		return true
	if _scene == null or not is_instance_valid(_scene) or _scene.level == null:
		_stage = Stage.DONE
		return true
	match _stage:
		Stage.AUDIO_REQUEST:
			_request_audio()
		Stage.MUSIC:
			_start_music(budget_usec > 0)
		Stage.PARALLAX:
			_build_parallax()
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
			_scene.objects_view.decor = _scene.decor
			_scene.add_child(_scene.objects_view)
			if not _scene.objects_view.begin_setup(_scene.level):
				push_warning("%s: no se pudo construir la vista de objetos" % _act_name)
				_stage = Stage.HUD
			else:
				_stage = Stage.OBJECTS_STEP
		Stage.OBJECTS_STEP:
			if _scene.objects_view.step_setup(budget_usec):
				_stage = Stage.EFFECTS_PRELOAD_BEGIN
		Stage.EFFECTS_PRELOAD_BEGIN:
			if _scene.objects_view != null and _scene.objects_view.begin_effects_preload():
				_stage = Stage.EFFECTS_PRELOAD_STEP
			else:
				_stage = Stage.HUD
		Stage.EFFECTS_PRELOAD_STEP:
			if _scene.objects_view == null or _scene.objects_view.step_effects_preload(budget_usec):
				_stage = Stage.HUD
		Stage.HUD:
			_build_hud()
			_stage = Stage.TOUCH
		Stage.TOUCH:
			_build_touch()
			_stage = Stage.EFFECTS
		Stage.EFFECTS:
			if not _scene.with_audio:
				pass
			elif _level_audio == null or not is_instance_valid(_level_audio):
				_level_audio = LevelAudio.new()
				_scene.add_child(_level_audio)
				_level_audio.attach(_scene.level)
			else:
				_level_audio.attach_effects(_scene.level)
			if not _scene.level.ticked.is_connected(_scene._after_level_tick):
				_scene.level.ticked.connect(_scene._after_level_tick)
			_stage = Stage.DONE
	return _stage == Stage.DONE


func _request_audio() -> void:
	if not _scene.with_audio:
		_stage = Stage.PARALLAX
		return
	# Los efectos se piden ya en hilo: llegan cargados a su etapa.
	LevelAudio.request_effects(_scene.level.frame_index)
	# A174: la pista se lee en hilo para que la etapa de música no se pare a
	# leer el archivo.
	LevelMusic.preload_level_tracks(_scene.level)
	_stage = Stage.MUSIC


## may_wait: repartido entre fotogramas; flush() (false) no espera.
func _start_music(may_wait: bool) -> void:
	# A244: pedir la pista mientras se lee en hilo pararía el fotograma.
	AudioCatalog.poll_preloads()
	if may_wait and _music_wait < MUSIC_WAIT_FRAMES and AudioCatalog.pending_preload_count() > 0:
		_music_wait += 1
		return
	# A174: la música del nivel arranca ya, con la tarjeta en pantalla.
	_level_audio = LevelAudio.new()
	_scene.add_child(_level_audio)
	_level_audio.attach_music(_scene.level)
	_level_audio.set_presentation(_scene.is_presenting())
	_stage = Stage.PARALLAX


func _build_parallax() -> void:
	var profile: RefCounted = PLAIN_PARALLAX.new() if _scene.level.zone.plain_parallax else null
	if not _scene.parallax.build(_layout_path, _scene.level.frame_index, profile):
		push_warning("%s: no se pudo construir el parallax (%s)" % [_act_name, _layout_path])
	_scene.parallax.step(_scene.level)
	_stage = Stage.DECOR_BEGIN


func _build_hud() -> void:
	_build_water()
	if _scene.level.zone.has_hud:
		_scene.hud = LevelHud.new()
		_scene.hud.name = "Hud"
		_scene.add_child(_scene.hud)
		if not _scene.hud.setup(_scene.level, _scene.player):
			push_warning("%s: no se pudo construir el HUD" % _act_name)


func _build_touch() -> void:
	_scene.touch_controls = TouchControls.new()
	_scene.touch_controls.name = "TouchControls"
	_scene.add_child(_scene.touch_controls)
	_scene.touch_controls.setup(_scene.level.camera.screen_size())
	if _scene.hud != null:
		_scene.touch_controls.visibility_changed.connect(_scene.hud.sync_touch_layout)
	if _scene.act_card != null and is_instance_valid(_scene.act_card):
		_scene.touch_controls.suppressed = true


## A479: tras el decorado y los objetos, que el tinte cubre. Un acto sin agua se
## queda sin vista.
func _build_water() -> void:
	if _scene.level.water_level == null:
		return
	var view := LevelWaterView.new()
	view.name = "Water"
	if not view.setup(_scene.level):
		view.free()
		return
	_scene.water_view = view
	_scene.add_child(view)


## A174: la escena avisa que la presentación terminó (o sigue); el audio deja
## de tratar el nivel parado como el menú de pausa.
func set_presentation(active: bool) -> void:
	if is_instance_valid(_level_audio):
		_level_audio.set_presentation(active)


## Completa de una vez todos los pasos pendientes.
func flush() -> void:
	while not _steps.is_empty():
		step()
	while _stage != Stage.DONE:
		if _stage == Stage.DECOR_STEP:
			_scene.decor.finish_build()
			_stage = Stage.OBJECTS_BEGIN
		elif _stage == Stage.OBJECTS_STEP:
			_scene.objects_view.finish_setup()
			_stage = Stage.EFFECTS_PRELOAD_BEGIN
		elif _stage == Stage.EFFECTS_PRELOAD_STEP:
			_scene.objects_view.finish_effects_preload()
			_stage = Stage.HUD
		else:
			step(0)
