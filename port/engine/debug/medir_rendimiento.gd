extends SceneTree
## Herramienta de medición de rendimiento (A135, A246).
##
## Carga Final Fall (acto 1 o 2) o The Doomsday (3). Sin --cuadros corre 420
## ticks con derecha mantenida y escribe mediana, p99 y máximo en ms de cada
## fase del tick. Termina solo con quit(0).
##
## Con --cuadros (A246) monta la escena en el árbol con los controles táctiles
## visibles y el contador de FPS, y escribe por cuadro: ms de CPU del motor de
## dibujo, llamadas de dibujo, objetos dibujados y el coste de cada parte que
## trabaja por tick o por cuadro. Sin --headless abre una ventana; con
## --headless las cifras de dibujo salen a 0.
##
## Uso:
##   Godot_v4.7.2-stable_win64_console.exe --headless --path port \
##       --script res://engine/debug/medir_rendimiento.gd -- 1
##   Godot_v4.7.2-stable_win64_console.exe --path port \
##       --script res://engine/debug/medir_rendimiento.gd -- 3 --cuadros
##
## En el teléfono: exportar, jugar un acto con «FPS» activado y comprobar que
## marca 60; el consumo se lee en el perfilador de Android (ver
## docs/ARQUITECTURA.md, «Gasto por cuadro»).

const SCENES: Array[String] = [
	"res://levels/final_fall/act_1/final_fall_1.tscn",
	"res://levels/final_fall/act_2/final_fall_2.tscn",
	"res://levels/the_doomsday/flight/the_doomsday.tscn",
]
const NAMES: Array[String] = ["Final Fall Acto 1", "Final Fall Acto 2", "The Doomsday"]
const DEFAULT_TICKS := 420
const DEFAULT_SCREEN := Vector2i(427, 240)
## --cuadros: cuadros de asiento, cuadros medidos y repeticiones por parte.
const WARMUP_FRAMES := 90
const SAMPLE_FRAMES := 240
const PART_REPEATS := 400
## Tope por si la escena no avanza: la sonda siempre termina.
const MAX_FRAMES := 1200


class RightInput:
	extends InputSource

	func poll() -> InputState:
		var s := InputState.new()
		s.right = true
		return s


var _act := 1
var _frames_mode := false
var _scene: Node2D = null
var _frame := 0
var _cpu_ms: Array[float] = []
var _draw_calls: Array[float] = []
var _objects: Array[float] = []


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	_act = _parse_act(args)
	_frames_mode = args.has("--cuadros")
	if _act < 1 or _act > SCENES.size():
		printerr("medir_rendimiento: acto inválido (%d), usa 1, 2 o 3" % _act)
		quit(1)
		return
	if _frames_mode:
		TouchAvailability.force_mobile = true
		return
	if not _mount(false):
		return
	_measure_ticks()
	_scene.free()
	quit(0)


func _process(_delta: float) -> bool:
	if not _frames_mode:
		return false
	_frame += 1
	if _frame == 1:
		if not _mount(true):
			return true
		ScreenMode.apply(root, DEFAULT_SCREEN)
		RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
		var overlay := ScreenOverlay.new()
		overlay.name = "MedirOverlay"
		_scene.add_child(overlay)
		overlay.fps_enabled = true
		return false
	if _frame > WARMUP_FRAMES:
		var rid := root.get_viewport_rid()
		_cpu_ms.append(RenderingServer.viewport_get_measured_render_time_cpu(rid)
				+ RenderingServer.get_frame_setup_time_cpu())
		_draw_calls.append(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
		_objects.append(Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME))
	if _cpu_ms.size() < SAMPLE_FRAMES and _frame < MAX_FRAMES:
		return false
	print("%s, por cuadro (%d cuadros, controles táctiles visibles)" % [NAMES[_act - 1], _cpu_ms.size()])
	print("%-22s %10s %10s %10s" % ["medida", "mediana", "p99", "max"])
	_print_row("dibujo_cpu_ms", _cpu_ms, 22)
	_print_row("llamadas_de_dibujo", _draw_calls, 22)
	_print_row("objetos_dibujados", _objects, 22)
	_measure_parts()
	_scene.free()
	quit(0)
	return true


func _mount(in_tree: bool) -> bool:
	var scene: PackedScene = load(SCENES[_act - 1])
	_scene = scene.instantiate()
	if not _scene.setup(DEFAULT_SCREEN, true, RightInput.new()):
		printerr("medir_rendimiento: no se pudo montar %s" % NAMES[_act - 1])
		_scene.free()
		quit(1)
		return false
	if in_tree:
		root.add_child(_scene)
	return true


## Coste medio de cada parte, llamada a mano sobre la escena ya asentada.
func _measure_parts() -> void:
	var parts := {}
	# El nivel deja de avanzar solo mientras se mide.
	paused = true
	var level: Node = _scene.level
	if _act < 3:
		parts["nivel (tick)"] = level.tick
		parts["parallax (tick)"] = _scene.parallax.step.bind(level)
		parts["objetos (tick)"] = _scene.objects_view.tick
	else:
		parts["fondo (tick)"] = _scene.backdrop.tick
		parts["peligros (tick)"] = _scene.hazards_view.tick
	parts["hud (tick)"] = _scene.hud.tick
	var touch: TouchControls = _scene.touch_controls
	parts["controles (cuadro)"] = touch._process.bind(1.0 / 60.0)
	if touch.hd_mirror() != null:
		parts["capa HD (cuadro)"] = touch.hd_mirror().sync
	parts["contador FPS (cuadro)"] = (_scene.get_node("MedirOverlay") as ScreenOverlay)._process.bind(0.0)
	var rows: Array = []
	for label: String in parts:
		var part: Callable = parts[label]
		var from := Time.get_ticks_usec()
		for i in PART_REPEATS:
			part.call()
		rows.append([float(Time.get_ticks_usec() - from) / float(PART_REPEATS), label])
	paused = false
	rows.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	print("%-22s %10s" % ["parte", "us_por_vez"])
	for row: Array in rows:
		print("%-22s %10.1f" % [row[1], row[0]])


func _measure_ticks() -> void:
	var sc := _scene
	var level: Node = sc.level
	var phases := {}
	if _act < 3:
		# Desconecta el callback combinado para medir cada fase por separado.
		if level.ticked.is_connected(sc._after_level_tick):
			level.ticked.disconnect(sc._after_level_tick)
		phases["nivel"] = level.tick
		phases["parallax"] = sc.parallax.step.bind(level)
		phases["objetos"] = sc.objects_view.tick
	else:
		if level.ticked.is_connected(sc._after_level_tick):
			level.ticked.disconnect(sc._after_level_tick)
		phases["nivel"] = level.tick
		phases["fondo"] = sc.backdrop.tick
		phases["peligros"] = sc.hazards_view.tick
		phases["jefe"] = sc.boss_view.tick
		phases["jugador"] = sc.player_view.tick
	phases["hud"] = sc.hud.tick
	var samples := {}
	for label: String in phases:
		var list: Array[float] = []
		list.resize(DEFAULT_TICKS)
		samples[label] = list
	for i in DEFAULT_TICKS:
		for label: String in phases:
			var from := Time.get_ticks_usec()
			(phases[label] as Callable).call()
			samples[label][i] = float(Time.get_ticks_usec() - from) / 1000.0

	print("%s (%d ticks, %dx%d, derecha mantenida)" % [
		NAMES[_act - 1], DEFAULT_TICKS, DEFAULT_SCREEN.x, DEFAULT_SCREEN.y])
	print("%-10s %10s %10s %10s" % ["fase", "mediana_ms", "p99_ms", "max_ms"])
	for label: String in samples:
		_print_row(label, samples[label], 10)


static func _parse_act(args: PackedStringArray) -> int:
	for raw: String in args:
		var a := raw.strip_edges().to_lower()
		if a == "1" or a == "act1" or a == "--act=1":
			return 1
		if a == "2" or a == "act2" or a == "--act=2":
			return 2
		if a.is_valid_int():
			return int(a)
	return 1


static func _print_row(label: String, samples: Array[float], width: int) -> void:
	var s: Array[float] = []
	s.assign(samples)
	s.sort()
	var n := s.size()
	if n == 0:
		return
	var med: float = s[n / 2] if (n % 2) == 1 else (s[n / 2 - 1] + s[n / 2]) * 0.5
	var p99_idx := mini(n - 1, int(ceil(float(n) * 0.99)) - 1)
	var p99: float = s[p99_idx]
	var mx: float = s[n - 1]
	print("%s %10.3f %10.3f %10.3f" % [label.rpad(width), med, p99, mx])
