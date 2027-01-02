class_name BonusStage
extends Node2D
## Escena instanciable de una fase de bonus (bonus_stage.tscn): une la partida
## (BonusRun) con la cámara, el fondo, la vista, el marcador, los resultados, los
## controles táctiles y el sonido. No cambia de escena: avisa con 'finished'.
## Guía: docs/eventos/bonus-stages.md.

## El mismo 'result' de BonusRun.finished.
signal finished(result: Dictionary)
## Se eligió EXIT en el menú de pausa; la fase no cambia de escena por su cuenta.
signal exit_requested

## Piezas táctiles que aquí no sirven: se gira y frena con la palanca y se
## acelera con el salto.
const TOUCH_HIDDEN_PIECES: Array[String] = ["super", "cambio"]
## La pausa va arriba al centro, bajo el reloj: a la derecha está la puntuación.
const TOUCH_PAUSE_MARGIN := Vector2i(0, 30)

## Imágenes que la fase toma de Final Fall (la explosión del peligro).
const _SHARED_IMAGE_PATH := "res://assets/final_fall/images/%d.png"
const _SHARED_MANIFEST_PATH := "res://assets/final_fall/images/manifest.json"

@export var auto_step := true

var run: BonusRun
var camera: BonusCamera
var background: BonusBackground
var view: BonusView
var audio: BonusAudio
var hud: BonusHud
var results_view: BonusResultsView
var touch_controls: TouchControls
var pause_controller: StagePause
var view_size := Vector2i.ZERO
## Imágenes pedidas al disco; no debe crecer después de setup().
var images_loaded := 0

var _images: Dictionary = {}
var _manifest: Dictionary = {}
var _shared_manifest: Dictionary = {}
var _follows_window := false


## Antes de entrar al árbol. 'phase_number' va de 1 a 7.
func setup(phase_number: int, character: int, p_view_size: Vector2i,
		input_source: InputSource, entry_rings := 0,
		entry_shield := BonusItems.SHIELD_NONE, p_audio: GameAudio = null) -> void:
	view_size = p_view_size
	run = BonusRun.create(phase_number, character, input_source, entry_rings, entry_shield)
	run.view_width = view_size.x
	run.finished.connect(_on_finished)
	var stages := _read_json(BonusRun.STAGES_PATH)
	var phase: Dictionary
	for entry: Dictionary in stages["phases"]:
		if int(entry["phase"]) == phase_number:
			phase = entry
	_manifest = _read_json(BonusRun.MANIFEST_PATH)["images"]
	_shared_manifest = _read_json(_SHARED_MANIFEST_PATH)["images"]
	camera = BonusCamera.new(run.flight, view_size,
			Vector2i(int(phase["width"]), int(phase["height"])))
	background = BonusBackground.new()
	add_child(background)
	background.setup(phase["background"], image, view_size)
	view = BonusView.new()
	add_child(view)
	view.setup(run, camera, phase, stages["hoop_types"],
			_read_json(BonusRun.ANIMATIONS_PATH)["objects"], character, image)
	hud = BonusHud.new()
	add_child(hud)
	hud.setup(run, stages["hud"], image, view_size, character)
	results_view = BonusResultsView.new()
	add_child(results_view)
	results_view.setup(run, stages["hud"], character, image, view_size)
	_add_touch_controls()
	audio = BonusAudio.new()
	audio.setup(run, p_audio)
	pause_controller = StagePause.new()
	pause_controller.name = "StagePause"
	add_child(pause_controller)
	pause_controller.setup(view_size, {
		"zone_label": "BONUS STAGE",
		"act_label": "STAGE %d" % run.phase_number,
		"can_open": _can_open_pause,
		"touch_controls": touch_controls,
		"set_audio_paused": audio.set_paused,
		"stop_audio": audio.stop_all,
		"resize_view": resize_view,
	})
	pause_controller.exit_requested.connect(_on_pause_exit)
	sync()


func _ready() -> void:
	if run != null:
		return
	# La del viaje desde un acto; sin él (abierta sola), fase 1. Jugador humano.
	var size := ScreenMode.size_of(ScreenMode.current(OS.get_cmdline_user_args()))
	if not BonusTrip.enter_stage(self, size, HumanInput.new()):
		setup(1, PhysicsConstants.CHARACTER_SONIC, size, HumanInput.new())
	ScreenMode.apply(get_window(), view_size)
	_follows_window = true


## Un tick fijo.
func step() -> void:
	if run == null or run.done:
		return
	if pause_controller != null and pause_controller.is_paused:
		return
	run.step()
	camera.step()
	view.step()
	hud.step()
	sync()


## Coloca el dibujo según la simulación.
func sync() -> void:
	background.sync(camera.top_left())
	view.sync()
	hud.sync()
	results_view.sync()
	# Sin control (entrada y final) o en pausa los botones no están.
	touch_controls.suppressed = ((pause_controller != null and pause_controller.is_paused)
			or run.done or run.flight.controls_locked
			or run.flight.ticks <= PhysicsConstants.BONUS_FLIGHT_INTRO_TICKS)


func resize_view(p_size: Vector2i) -> void:
	view_size = p_size
	run.view_width = p_size.x
	camera.view_size = p_size
	background.resize(p_size)
	hud.resize(p_size)
	results_view.resize(p_size)
	touch_controls.view_size = p_size
	if pause_controller != null:
		pause_controller.set_view_size(p_size)
	sync()


## {texture, hotspot} de una imagen; cada una se carga una sola vez.
func image(id: int) -> Dictionary:
	if _images.has(id):
		return _images[id]
	var key := str(id)
	var info: Dictionary
	var path: String
	if _manifest.has(key):
		info = _manifest[key]
		path = "res://" + str(info["path"]).trim_prefix("port/")
	else:
		info = _shared_manifest[key]
		path = _SHARED_IMAGE_PATH % id
	var hotspot: Array = info["hotspot"]
	_images[id] = {
		"texture": load(path),
		"hotspot": Vector2(hotspot[0], hotspot[1]),
	}
	images_loaded += 1
	return _images[id]


func _physics_process(_delta: float) -> void:
	if auto_step:
		step()


func _process(_delta: float) -> void:
	if not _follows_window:
		return
	var next_view := ScreenMode.follow_window(get_window(), view_size)
	if next_view != Vector2i.ZERO:
		resize_view(next_view)


func _on_finished(result: Dictionary) -> void:
	audio.stop()
	finished.emit(result)


func _add_touch_controls() -> void:
	touch_controls = TouchControls.new()
	touch_controls.name = "TouchControls"
	add_child(touch_controls)
	touch_controls.setup(view_size, UserSettings.active(), false)
	touch_controls.set_piece_anchor("pause", TouchLayout.ANCHOR_TOP_CENTER, TOUCH_PAUSE_MARGIN)
	touch_controls.set_hidden_pieces(TOUCH_HIDDEN_PIECES)


func _can_open_pause() -> bool:
	if run == null or run.done:
		return false
	if run.flight.ticks <= PhysicsConstants.BONUS_FLIGHT_INTRO_TICKS:
		return false
	if run.ending != BonusRun.END_NONE or run.results != null:
		return false
	return true


func _on_pause_exit() -> void:
	exit_requested.emit()


static func _read_json(path: String) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(path))
