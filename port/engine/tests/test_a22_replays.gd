extends RefCounted
## A22: grabar la entrada de una partida en un archivo y reproducirla.

const SCENE_1 := preload("res://levels/final_fall_1.tscn")
const MODOS := preload("res://engine/tests/test_a3_modos.gd")
const SCREEN := Vector2i(320, 224)


## Recorrido corto del Acto 1: espera, corre, salta, vuelve y carga spindash.
static func _short_input() -> ReplayInput:
	var r := ReplayInput.new()
	r.add(InputState.make(), 90)
	r.add(InputState.make(false, true), 90)
	r.add(InputState.make(false, true, false, false, true, true), 1)
	r.add(InputState.make(false, true, false, false, false, true), 20)
	r.add(InputState.make(false, true), 60)
	r.add(InputState.make(true), 60)
	r.add(InputState.make(), 60)
	r.add(InputState.make(false, false, false, true), 5)
	r.add(InputState.make(false, false, false, true, true, true), 1)
	r.add(InputState.make(false, false, false, true), 10)
	r.add(InputState.make(), 90)
	return r


## Corre ticks ticks del Acto 1 con la fuente dada: [hash, x_sub, y_sub].
static func _run_act(source: InputSource, ticks: int) -> Array:
	var sc: Node2D = SCENE_1.instantiate()
	sc.setup(SCREEN, false, source)
	var h := 0
	for i in ticks:
		sc.level.tick()
		h = MODOS._hash_step(h, sc.player)
	var out := [h, sc.player.x_sub, sc.player.y_sub]
	sc.free()
	return out


# a) El grabador no altera la partida y guarda exactamente lo que entregó.
func test_a_grabar_no_altera_la_partida() -> Variant:
	var ticks := _short_input().frames.size()
	var plain := _run_act(_short_input(), ticks)
	var rec := RecordingInput.new(_short_input())
	var recorded := _run_act(rec, ticks)
	if plain != recorded:
		return "sin grabador %s, con grabador %s" % [str(plain), str(recorded)]
	var want := _short_input().frames
	if rec.frames.size() != ticks:
		return "grabó %d estados en %d ticks" % [rec.frames.size(), ticks]
	for i in ticks:
		if not rec.frames[i].equals(want[i]):
			return "estado distinto en el índice %d" % i
	return true


# --- Formato -----------------------------------------------------------------

const REPLAY_A2 := preload("res://engine/tests/test_replay_a2.gd")
const H := preload("res://engine/tests/helpers.gd")
const TMP_DIR := "user://pruebas_a22"


static func _tmp(file_name: String) -> String:
	return TMP_DIR.path_join(file_name)


static func _sample(frames: Array[InputState]) -> ReplayFile:
	var f := ReplayFile.new()
	f.frame = 9
	f.rng_seed = -12345
	f.screen = SCREEN
	f.godot_version = ReplayFile.current_godot_version()
	f.frames = frames
	f.checks = [[60, 111], [120, 222]]
	f.final_hash = 987654321
	f.final_pos = Vector2i(97536, -234240)
	return f


## "" si b tiene los mismos datos que a.
static func _difference(a: ReplayFile, b: ReplayFile) -> String:
	var head_a := [a.frame, a.rng_seed, a.screen, a.godot_version, a.checks, a.final_hash, a.final_pos, a.frames.size()]
	var head_b := [b.frame, b.rng_seed, b.screen, b.godot_version, b.checks, b.final_hash, b.final_pos, b.frames.size()]
	if head_a != head_b:
		return "datos %s / %s" % [str(head_a), str(head_b)]
	for i in a.frames.size():
		if not a.frames[i].equals(b.frames[i]):
			return "entrada distinta en el tick %d" % (i + 1)
	return ""


static func _round_trip(frames: Array[InputState], file_name: String) -> String:
	var a := _sample(frames)
	if not a.save(_tmp(file_name)):
		return a.error_message
	var b := ReplayFile.new()
	if not b.load(_tmp(file_name)):
		return b.error_message
	var diff := _difference(a, b)
	if diff == "" and a.to_text() != b.to_text():
		diff = "el texto cambia al volver a escribirlo"
	DirAccess.remove_absolute(_tmp(file_name))
	return diff


# El hash del formato es el mismo cálculo de las pruebas de replay existentes.
func test_el_hash_es_el_de_las_pruebas_de_replay() -> Variant:
	var p := H.make_player(REPLAY_A2._map(), REPLAY_A2._input())
	p.set_pixel_position(40, 140)
	var mine := 0
	var theirs := 0
	for i in 200:
		p.step()
		mine = ReplayFile.hash_step(mine, p)
		theirs = MODOS._hash_step(theirs, p)
	p.free()
	# 173196387: literal de test_replay_a2.gd.
	if mine != 173196387 or theirs != mine:
		return "hash %d, test_a3_modos %d, esperado 173196387" % [mine, theirs]
	return true


# c) Ida y vuelta: las 64 máscaras, tramos de más de 65535 ticks, cambios en
# cada tick y un replay vacío.
func test_c_ida_y_vuelta() -> Variant:
	var long_runs: Array[InputState] = []
	for s: InputState in [InputState.make(false, true), InputState.make(), InputState.make(true)]:
		for i in 70000:
			long_runs.append(s)
	var every_tick: Array[InputState] = []
	for i in 2000:
		every_tick.append(ReplayFile.state_of(i % 64))
	var empty: Array[InputState] = []
	for i in 64:
		if ReplayFile.mask_of(ReplayFile.state_of(i)) != i:
			return "máscara %d no vuelve igual" % i
	for case: Array in [[long_runs, "largo.sxr"], [every_tick, "cambios.sxr"], [empty, "vacio.sxr"]]:
		var error := _round_trip(case[0], case[1])
		if error != "":
			return "%s: %s" % [case[1], error]
	var text := _sample(long_runs).to_text()
	if not text.contains("\nbody\n2 70000\n0 70000\n1 70000\nchecks\n"):
		return "el cuerpo no va por tramos"
	return true


# d) Versión desconocida, truncado o corrupto: load() falla con mensaje y no
# cambia el objeto.
func test_d_archivos_malos() -> Variant:
	var frames: Array[InputState] = [InputState.make(false, true), InputState.make(false, true), InputState.make()]
	var good := _sample(frames).to_text()
	var bad := {
		"versión desconocida": good.replace("SXR 1\n", "SXR 2\n"),
		"otra firma": good.replace("SXR 1\n", "XXX 1\n"),
		"vacío": "",
		"basura": "esto no es un replay\nend\n",
		"sin un tramo": good.replace("\n0 1\n", "\n"),
		"tramo de más": good.replace("\n0 1\n", "\n0 2\n"),
		"tramo enorme": good.replace("\n0 1\n", "\n0 999999999999\n"),
		"máscara fuera de rango": good.replace("\n0 1\n", "\n64 1\n"),
		"ticks enorme": good.replace("ticks 3", "ticks 999999999999"),
		"número inválido": good.replace("rng_seed -12345", "rng_seed abc"),
		"sin hash": good.replace("hash 987654321\n", ""),
	}
	# Truncado tras cada línea.
	var lines := good.trim_suffix("\n").split("\n")
	for n in range(1, lines.size()):
		bad["cortado en %d líneas" % n] = "\n".join(lines.slice(0, n)) + "\n"
	for key: String in bad:
		var f := ReplayFile.new()
		if f.from_text(bad[key]) or f.error_message == "":
			return "%s: se cargó o no dio mensaje" % key
		if f.frame != 0 or not f.frames.is_empty():
			return "%s: dejó datos a medias" % key
	var unknown := ReplayFile.new()
	unknown.from_text(bad["versión desconocida"])
	if not unknown.error_message.contains("versión"):
		return "mensaje de versión: %s" % unknown.error_message
	var missing := ReplayFile.new()
	if missing.load(_tmp("no_existe.sxr")) or missing.error_message == "":
		return "un archivo que no existe no da error"
	var crlf := ReplayFile.new()
	if not crlf.from_text(good.replace("\n", "\r\n")):
		return "con CRLF no carga: %s" % crlf.error_message
	return true
