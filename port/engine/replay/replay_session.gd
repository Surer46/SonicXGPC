extends Node
## Sesión de juego con grabación y reproducción de la entrada (A22).
##
## Uso (los argumentos de usuario van después de "--"):
##   godot --path port res://engine/replay/replay_session.tscn -- [opciones]
##     --acto 1|2         acto a jugar (por defecto 1)
##     --grabar [ruta]    juega con teclado y graba; sin ruta usa
##                        user://replays/acto<n>-<fecha-hora>.sxr
##     --replay <ruta>    reproduce un archivo (ver replay_file.gd)
##     --aspect 16:9|4:3  modo de pantalla (ScreenMode); un replay usa la del
##                        archivo
##     --hud pc|movil     fuerza la disposición del HUD (HudLayout)
##     sin opciones       juega normal, sin grabar
## Con --path, una ruta relativa es relativa a la carpeta port/.
##
## Capturas (--write-movie): MovieWriter fija el tamaño de los cuadros al arrancar,
## con el inicial de project.godot (el de 16:9), y el cambio de vista posterior no
## lo cambia. Hay que pasar siempre --resolution (opción de Godot, antes de "--")
## con la pantalla de la línea "screen" del archivo. La carpeta de salida debe
## existir. --quit-after: ticks del archivo + 10.
##   16:9 (replay con "screen 427 240"):
##     godot --path port --resolution 427x240 --write-movie <carpeta>/f.png --fixed-fps 60 --quit-after <n> res://engine/replay/replay_session.tscn -- --replay <ruta>
##   4:3 (replay con "screen 320 224", como tests/replays/ff1-ejemplo.sxr):
##     godot --path port --resolution 320x224 --write-movie <carpeta>/f.png --fixed-fps 60 --quit-after <n> res://engine/replay/replay_session.tscn -- --replay <ruta>
##   Un replay de 16:9 anterior a A24b ("screen 427 224") usa --resolution 427x224.
##
## Instancia el acto y llama a setup() con la fuente de entrada ANTES de
## añadirlo al árbol (su _ready ya no hace nada: setup es idempotente). La
## pantalla de la simulación se pasa fija (la del modo, o la del archivo),
## porque la cámara decide qué objetos están cargados.
##
## Grabando, guarda cada SAVE_EVERY ticks y al cerrar la ventana. Reproduciendo,
## al acabar los ticks imprime "REPLAY OK" o "REPLAY DIVERGE en tick <n>" y el
## juego sigue con entrada neutra. <n> es el primer check que no coincide
## (precisión: ReplayFile.CHECK_EVERY ticks) o, si no hay, el último tick.
## No toca la física: usa InputSource, Level.ticked y Level.rng_seed.

const ACTS := {
	1: preload("res://levels/final_fall/act_1/final_fall_1.tscn"),
	2: preload("res://levels/final_fall/act_2/final_fall_2.tscn"),
}
## Frame del original de cada acto (cabecera del archivo).
const ACT_FRAMES := {1: 9, 2: 10}
const SAVE_EVERY := 600
const DEFAULT_DIR := "replays"

const MODE_PLAY := "jugar"
const MODE_RECORD := "grabar"
const MODE_REPLAY := "replay"

var mode := MODE_PLAY
var act := 1
## Escena del acto (final_fall_N), su nivel y su jugador.
var scene: Node2D = null
var level: Level = null
var player: Player = null
## Ruta del archivo que se graba o se reproduce ("" jugando normal).
var path := ""
## El archivo que se reproduce o se va llenando al grabar.
var file: ReplayFile = null
## "" hasta que el replay termina.
var result := ""
## Aviso de versión de Godot distinta (regla 8b); "" si coincide.
var version_warning := ""
## Pantalla de la simulación.
var screen := Vector2i.ZERO
## Motivo por el que start() falló.
var error_message := ""

var _recording: RecordingInput = null
var _replay: ReplayInput = null
var _hash := 0
## Ticks de entrada ya sumados al hash.
var _done := 0
var _next_check := 0
var _first_bad_tick := -1


func _ready() -> void:
	if scene != null:
		return
	if not start(OS.get_cmdline_user_args()):
		push_error("replay_session: %s" % error_message)
		print("ERROR: %s" % error_message)
		get_tree().quit(1)
		return
	ScreenMode.apply(get_window(), screen)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and mode == MODE_RECORD and scene != null:
		save_recording()


## Arma la sesión según args. p_decor = false omite el dibujo y p_source cambia
## la fuente que se graba o se juega (por defecto HumanInput); los dos son para
## las pruebas. false (con error_message) si los argumentos o el archivo fallan.
func start(args: PackedStringArray, p_decor := true, p_source: InputSource = null) -> bool:
	if scene != null:
		return true
	if not _parse(args):
		return false
	screen = ScreenMode.size_of(ScreenMode.current(args))
	var source: InputSource = p_source if p_source != null else HumanInput.new()
	if mode == MODE_REPLAY:
		if args.has(ScreenMode.ARGUMENT):
			push_warning("replay_session: se usa la pantalla del archivo; se ignora --aspect")
		screen = file.screen
		_replay = ReplayInput.new(file.frames)
		source = _replay
	elif mode == MODE_RECORD:
		_recording = RecordingInput.new(source)
		source = _recording

	var node: Node2D = ACTS[act].instantiate()
	if not node.setup(screen, p_decor, source):
		node.free()
		return _fail("no se pudo cargar el acto %d" % act)
	if node.hud != null:
		node.hud.set_layout(HudLayout.choose(args, OS.has_feature("mobile")))
	scene = node
	level = node.level
	player = node.player
	if mode == MODE_REPLAY:
		level.rng_seed = file.rng_seed
	elif mode == MODE_RECORD:
		file = ReplayFile.new()
		file.frame = ACT_FRAMES[act]
		file.rng_seed = level.rng_seed
		file.screen = screen
		file.godot_version = ReplayFile.current_godot_version()
	if mode != MODE_PLAY:
		level.ticked.connect(_after_tick)
	add_child(scene)

	if mode == MODE_RECORD:
		print("Grabando en %s" % ProjectSettings.globalize_path(path))
	elif mode == MODE_REPLAY:
		print("Reproduciendo %s (%d ticks)" % [path, file.frames.size()])
		if file.frames.is_empty():
			# Sin ticks, save_recording() deja hash 0 y posición (0, 0).
			if file.final_hash != 0 or file.final_pos != Vector2i.ZERO:
				_mark_bad(0)
			_finish()
	return true


## Escribe lo grabado hasta ahora. false si no se está grabando o si falla.
func save_recording() -> bool:
	if mode != MODE_RECORD or file == null:
		return false
	file.frames = _recording.frames
	file.final_hash = _hash
	if not file.save(path):
		push_error("replay_session: %s" % file.error_message)
		return false
	return true


func _parse(args: PackedStringArray) -> bool:
	var wanted_act := 0
	var record := false
	var replay := false
	var record_path := ""
	var replay_path := ""
	var i := 0
	while i < args.size():
		var key := args[i]
		var value := ""
		if i + 1 < args.size() and not args[i + 1].begins_with("--"):
			value = args[i + 1]
		match key:
			"--acto":
				if not (value.is_valid_int() and ACTS.has(value.to_int())):
					return _fail("--acto necesita 1 o 2")
				wanted_act = value.to_int()
			"--grabar":
				record = true
				record_path = value
			ScreenMode.ARGUMENT:
				if not ScreenMode.NAMES.has(value):
					return _fail("--aspect necesita 16:9 o 4:3")
			HudLayout.ARGUMENT:
				if not HudLayout.NAMES.has(value):
					return _fail("--hud necesita pc o movil")
			"--replay":
				if value == "":
					return _fail("--replay necesita la ruta del archivo")
				replay = true
				replay_path = value
			_:
				return _fail("argumento desconocido: %s" % key)
		i += 2 if value != "" else 1
	if record and replay:
		return _fail("--grabar y --replay no se pueden usar juntos")
	act = wanted_act if wanted_act != 0 else 1
	if record:
		mode = MODE_RECORD
		path = record_path if record_path != "" else _default_path()
	elif replay:
		mode = MODE_REPLAY
		path = replay_path
		return _load_replay(wanted_act)
	return true


## Carga el archivo; el acto lo manda su cabecera.
func _load_replay(wanted_act: int) -> bool:
	file = ReplayFile.new()
	if not file.load(path):
		return _fail(file.error_message)
	var file_act: Variant = ACT_FRAMES.find_key(file.frame)
	if file_act == null:
		return _fail("el archivo es del frame %d, que no tiene escena" % file.frame)
	act = file_act
	if wanted_act != 0 and wanted_act != act:
		push_warning("replay_session: el archivo es del acto %d; se ignora --acto %d" % [act, wanted_act])
	var current := ReplayFile.current_godot_version()
	if file.godot_version != current:
		version_warning = "el replay se grabó con Godot %s y esta es %s: puede divergir (regla 8b)" % [
			file.godot_version, current]
		push_warning("replay_session: %s" % version_warning)
		print("AVISO: %s" % version_warning)
	return true


func _default_path() -> String:
	var stamp := Time.get_datetime_string_from_system().replace(":", "-").replace("T", "_")
	return UserFiles.path(DEFAULT_DIR).path_join("acto%d-%s.sxr" % [act, stamp])


## Tras cada tick del nivel. Solo cuenta los ticks en los que el jugador leyó la
## entrada (capturado en un anillo gigante no la lee).
func _after_tick() -> void:
	var polled := _recording.frames.size() if mode == MODE_RECORD else _replay.cursor
	if mode == MODE_REPLAY and result != "":
		return
	if polled == _done:
		# Capturado antes de acabar la entrada: la grabación no pasó por aquí.
		if mode == MODE_REPLAY and level.is_captured(player):
			_mark_bad(_done + 1)
			_finish()
		return
	_done = polled
	_hash = ReplayFile.hash_step(_hash, player)
	if mode == MODE_RECORD:
		file.final_pos = Vector2i(player.x_sub, player.y_sub)
		if _done % ReplayFile.CHECK_EVERY == 0:
			file.checks.append([_done, _hash])
		if _done % SAVE_EVERY == 0:
			save_recording()
		return
	if _next_check < file.checks.size() and file.checks[_next_check][0] == _done:
		if file.checks[_next_check][1] != _hash:
			_mark_bad(_done)
		_next_check += 1
	if _done >= file.frames.size():
		if _hash != file.final_hash or Vector2i(player.x_sub, player.y_sub) != file.final_pos:
			_mark_bad(_done)
		_finish()


func _mark_bad(tick: int) -> void:
	if _first_bad_tick < 0:
		_first_bad_tick = tick


func _finish() -> void:
	result = "REPLAY OK" if _first_bad_tick < 0 else "REPLAY DIVERGE en tick %d" % _first_bad_tick
	print(result)


func _fail(why: String) -> bool:
	error_message = why
	return false
