extends SceneTree
## Herramienta de medición de la entrada a un nivel (A137, A244).
##
## Entra como el juego (LevelGate) y mide la duración real de cada fotograma
## desde que se elige el acto hasta que la tarjeta lo ha descubierto. Cada
## proceso mide una escena y un modo; con ventana (sin --headless) incluye el
## dibujo.
##
## Uso:
##   Godot_v4.7.2-stable_win64_console.exe --headless --path port \
##       --script res://engine/debug/medir_carga.gd -- --escena=ff1 --modo=frio
## --escena: ff1, ff2 o dd (The Doomsday).
## --modo: frio (nada precargado), precarga (ScenePreloader terminado) o
## segunda (se entra, se sale a Act Select y se vuelve a entrar).
## --partes: en vez de entrar, desglosa en ms los componentes de Final Fall.

const SCENES := {
	"ff1": "res://levels/final_fall/final_fall_1.tscn",
	"ff2": "res://levels/final_fall/final_fall_2.tscn",
	"dd": "res://levels/the_doomsday/the_doomsday.tscn",
}
const MENU := "res://menus/act_select/act_select_screen.tscn"
const SLOW_MS := 50.0
const TARGET_FPS := 60
## Fotogramas medidos tras la tarjeta, para ver el primer juego.
const TAIL_FRAMES := 30
const MAX_FRAMES := 6000

enum Phase { PREPARE, ENTER, MEASURE, LEAVE }

var _scene_key := "ff1"
var _mode := "frio"
var _phase: int = Phase.PREPARE
var _frames := 0
var _last_usec := 0
var _times: Array[float] = []
var _marks: PackedStringArray = []
var _entry_usec := 0
var _playable_ms := 0.0
var _tail := 0
var _fade := 0
var _round := 0
var _memory_before := 0
var _preload_ms := 0.0
var _preload_usec := 0
var _preload_worst := 0.0


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--escena="):
			_scene_key = arg.trim_prefix("--escena=")
		elif arg.begins_with("--modo="):
			_mode = arg.trim_prefix("--modo=")
	Engine.max_fps = TARGET_FPS
	_memory_before = OS.get_static_memory_usage()


func _process(_delta: float) -> bool:
	if OS.get_cmdline_user_args().has("--partes"):
		_measure_parts()
		quit(0)
		return true
	var now := Time.get_ticks_usec()
	var elapsed := (now - _last_usec) / 1000.0 if _last_usec > 0 else 0.0
	_last_usec = now
	_frames += 1
	if _frames > MAX_FRAMES or not SCENES.has(_scene_key):
		print("medir_carga: sin terminar (fase %d) o escena desconocida" % _phase)
		quit(1)
		return true
	match _phase:
		Phase.PREPARE:
			_prepare(elapsed)
		Phase.ENTER:
			# Unos fotogramas de margen para que el arranque no cuente.
			if _frames > 10:
				_entry_usec = now
				_times.clear()
				_marks.clear()
				_tail = 0
				_playable_ms = 0.0
				# Como un menú: se prepara al empezar su fundido y entra al acabarlo.
				LevelGate.prepare(SCENES[_scene_key])
				_fade = 0
				_phase = Phase.MEASURE
		Phase.MEASURE:
			if _measure(elapsed, now):
				quit(0)
				return true
		Phase.LEAVE:
			if _frames > 30:
				_frames = 10
				_phase = Phase.ENTER
	return false


func _prepare(elapsed: float) -> void:
	if _preload_usec > 0:
		_preload_worst = maxf(_preload_worst, elapsed)
	if _mode != "precarga":
		_phase = Phase.ENTER
		return
	if not ScenePreloader.is_started():
		_preload_usec = Time.get_ticks_usec()
		ScenePreloader.start([], true)
	if ScenePreloader.is_finished():
		_preload_ms = (Time.get_ticks_usec() - _preload_usec) / 1000.0
		print("precarga completa ms=%.0f peor_cuadro=%.0f ms retenido=%.1f MB texturas=%.1f MB" % [
				_preload_ms, _preload_worst, _retained_mb(), _texture_mb()])
		_frames = 0
		_phase = Phase.ENTER


func _measure(elapsed: float, now: int) -> bool:
	_times.append(elapsed)
	_fade += 1
	if _fade == ActSelectScreen.FADE_OUT_TICKS:
		LevelGate.go(self, SCENES[_scene_key])
	var scene := current_scene
	var entered: bool = scene != null and scene.scene_file_path == SCENES[_scene_key]
	var mark := "puerta"
	if entered:
		var card: Variant = scene.get("act_card")
		mark = str(scene.call("staged_stage_name"))
		if not is_instance_valid(card) or (card as ActCard).tick >= ActCard.END_TICK:
			if _playable_ms == 0.0:
				_playable_ms = (now - _entry_usec) / 1000.0
			_tail += 1
	_marks.append(mark)
	if _tail < TAIL_FRAMES:
		return false
	_report()
	if _mode == "segunda" and _round == 0:
		_round = 1
		change_scene_to_file(MENU)
		_frames = 0
		_phase = Phase.LEAVE
		return false
	return true


func _report() -> void:
	var worst := 0.0
	var blocked := 0.0
	var slow: PackedStringArray = []
	var budget := 1000.0 / TARGET_FPS
	for i in _times.size():
		worst = maxf(worst, _times[i])
		blocked += maxf(0.0, _times[i] - budget)
		if _times[i] > SLOW_MS:
			slow.append("#%d(%s)=%.0f" % [i, _marks[i], _times[i]])
	print("escena=%s modo=%s vuelta=%d peor=%.0f ms bloqueado=%.0f ms hasta_jugar=%.0f ms cuadros_lentos=%s" % [
			_scene_key, _mode, _round, worst, blocked, _playable_ms, str(slow)])
	print("memoria retenida=%.1f MB texturas=%.1f MB" % [_retained_mb(), _texture_mb()])


func _retained_mb() -> float:
	return (OS.get_static_memory_usage() - _memory_before) / 1048576.0


func _texture_mb() -> float:
	return Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1048576.0


## Desglose por componente de Final Fall (A137).
func _measure_parts() -> void:
	for act: int in [1, 2]:
		var collision := "res://assets/final_fall/collision/act%d.json" % act
		var layout := "res://assets/final_fall/layout/act%d.json" % act
		var frame := 9 if act == 1 else 10
		print("=== Final Fall Acto %d ===" % act)
		var t0 := Time.get_ticks_usec()
		LevelDataCache.get_collision_map(collision)
		_print_ms("mapa_de_colision", t0)
		var decor := LevelDecor.new()
		t0 = Time.get_ticks_usec()
		decor.build(layout)
		_print_ms("decorado", t0)
		var parallax := LevelParallax.new()
		t0 = Time.get_ticks_usec()
		parallax.build(layout, frame)
		_print_ms("parallax", t0)
		var level: Level = (load("res://engine/simulation/level/level.tscn") as PackedScene).instantiate()
		level.zone = FinalFallRules.create(act)
		level.screen_size_override = Vector2i(427, 240)
		t0 = Time.get_ticks_usec()
		level.load_level(collision, "res://assets/water/water.json", frame, level.zone.start_position, layout)
		_print_ms("nivel", t0)
		t0 = Time.get_ticks_usec()
		var player := level.add_start_player(HumanInput.new())
		_print_ms("jugador", t0)
		var objects := LevelObjectsView.new()
		t0 = Time.get_ticks_usec()
		objects.setup(level)
		_print_ms("vista_de_objetos", t0)
		var hud := LevelHud.new()
		t0 = Time.get_ticks_usec()
		hud.setup(level, player)
		_print_ms("hud", t0)
		for node: Node in [objects, hud, level, parallax, decor]:
			node.free()


static func _print_ms(label: String, t0: int) -> void:
	print("%-20s %10.2f ms" % [label, (Time.get_ticks_usec() - t0) / 1000.0])
