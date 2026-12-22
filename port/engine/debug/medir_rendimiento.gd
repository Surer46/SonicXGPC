extends SceneTree
## Herramienta de medición de rendimiento por tick (A135).
##
## Carga Final Fall (acto 1 o 2), corre 420 ticks con derecha mantenida y
## escribe mediana, p99 y máximo en ms de nivel, parallax, objetos y HUD por
## separado. Termina solo con quit(0).
##
## Uso:
##   Godot_v4.7.2-stable_win64_console.exe --headless --path port \
##       --script res://engine/debug/medir_rendimiento.gd -- 1

const SCENE_1 := preload("res://levels/final_fall/final_fall_1.tscn")
const SCENE_2 := preload("res://levels/final_fall/final_fall_2.tscn")
const DEFAULT_TICKS := 420
const DEFAULT_SCREEN := Vector2i(427, 240)


class RightInput:
	extends InputSource

	func poll() -> InputState:
		var s := InputState.new()
		s.right = true
		return s


func _initialize() -> void:
	var act := _parse_act(OS.get_cmdline_user_args())
	if act != 1 and act != 2:
		printerr("medir_rendimiento: acto inválido (%d), usa 1 o 2" % act)
		quit(1)
		return
	var scene: PackedScene = SCENE_1 if act == 1 else SCENE_2
	var sc: Node2D = scene.instantiate()
	var inp := RightInput.new()
	if not sc.setup(DEFAULT_SCREEN, true, inp):
		printerr("medir_rendimiento: no se pudo montar Final Fall acto %d" % act)
		sc.free()
		quit(1)
		return
	var level: Level = sc.level
	var parallax: Node2D = sc.parallax
	var objects_view: LevelObjectsView = sc.objects_view
	var hud: LevelHud = sc.hud
	# Desconecta el callback combinado para medir cada fase por separado.
	if level.ticked.is_connected(sc._after_level_tick):
		level.ticked.disconnect(sc._after_level_tick)

	var t_nivel: Array[float] = []
	var t_parallax: Array[float] = []
	var t_objetos: Array[float] = []
	var t_hud: Array[float] = []
	t_nivel.resize(DEFAULT_TICKS)
	t_parallax.resize(DEFAULT_TICKS)
	t_objetos.resize(DEFAULT_TICKS)
	t_hud.resize(DEFAULT_TICKS)

	for i in DEFAULT_TICKS:
		var a := Time.get_ticks_usec()
		level.tick()
		var b := Time.get_ticks_usec()
		parallax.step(level)
		var c := Time.get_ticks_usec()
		objects_view.tick()
		var d := Time.get_ticks_usec()
		hud.tick()
		var e := Time.get_ticks_usec()
		t_nivel[i] = float(b - a) / 1000.0
		t_parallax[i] = float(c - b) / 1000.0
		t_objetos[i] = float(d - c) / 1000.0
		t_hud[i] = float(e - d) / 1000.0

	print("Final Fall Acto %d (%d ticks, %dx%d, derecha mantenida)" % [
		act, DEFAULT_TICKS, DEFAULT_SCREEN.x, DEFAULT_SCREEN.y])
	print("%-10s %10s %10s %10s" % ["fase", "mediana_ms", "p99_ms", "max_ms"])
	_print_row("nivel", t_nivel)
	_print_row("parallax", t_parallax)
	_print_row("objetos", t_objetos)
	_print_row("hud", t_hud)

	sc.free()
	quit(0)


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


static func _print_row(label: String, samples: Array[float]) -> void:
	var s: Array[float] = []
	s.assign(samples)
	s.sort()
	var n := s.size()
	var med: float = s[n / 2] if (n % 2) == 1 else (s[n / 2 - 1] + s[n / 2]) * 0.5
	var p99_idx := mini(n - 1, int(ceil(float(n) * 0.99)) - 1)
	var p99: float = s[p99_idx]
	var mx: float = s[n - 1]
	print("%-10s %10.3f %10.3f %10.3f" % [label, med, p99, mx])
