extends RefCounted
## A22: grabar la entrada de una partida en un archivo y reproducirla.

const SCENE_1 := preload("res://levels/final_fall/act_1/final_fall_1.tscn")
const MODOS := preload("res://engine/tests/test_a3_modos.gd")
const SCREEN := Vector2i(320, 224)


## El recorrido del replay de ejemplo (20 s del Acto 1): cae hasta el suelo,
## corre, salta a por los primeros anillos, frena, vuelve y carga un spindash.
static func _example_input() -> ReplayInput:
	var r := ReplayInput.new()
	var run := InputState.make(false, true)
	var back := InputState.make(true)
	var duck := InputState.make(false, false, false, true)
	var rev := InputState.make(false, false, false, true, true, true)
	r.add(InputState.make(), 240)
	r.add(run, 55)
	r.add(InputState.make(false, true, false, false, true, true), 1)
	r.add(InputState.make(false, true, false, false, false, true), 4)
	r.add(run, 36)
	r.add(back, 100)
	r.add(InputState.make(), 120)
	# Mirar a la derecha y cargar el spindash.
	r.add(run, 3)
	r.add(InputState.make(), 60)
	r.add(duck, 10)
	for i in 3:
		r.add(rev, 1)
		r.add(duck, 8)
	r.add(InputState.make(), 40)
	r.add(back, 90)
	r.add(InputState.make(), 60)
	# Salto y carrera por la segunda fila de anillos.
	r.add(InputState.make(false, true, false, false, true, true), 1)
	r.add(InputState.make(false, true, false, false, false, true), 25)
	r.add(run, 44)
	r.add(InputState.make(), 284)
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
	var ticks := _example_input().frames.size()
	var plain := _run_act(_example_input(), ticks)
	var rec := RecordingInput.new(_example_input())
	var recorded := _run_act(rec, ticks)
	if plain != recorded:
		return "sin grabador %s, con grabador %s" % [str(plain), str(recorded)]
	var want := _example_input().frames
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


## Carpeta propia por proceso: user:// es el mismo para todos los worktrees y
## dos suites a la vez se pisaban los archivos (fallo intermitente de g, 2026-12-07).
static func _tmp(file_name: String) -> String:
	return ("%s_%d" % [TMP_DIR, OS.get_process_id()]).path_join(file_name)


static func _sample(frames: Array[InputState]) -> ReplayFile:
	var f := ReplayFile.new()
	f.frame = 9
	f.rng_seed = -12345
	f.screen = SCREEN
	f.godot_version = ReplayFile.current_godot_version()
	f.frames = frames
	f.checks = [[60, 111], [120, 222]].filter(func(c: Array) -> bool: return c[0] <= frames.size())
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
	# 120 ticks, para que haya dos checks válidos (60 y 120, el último tick).
	var frames: Array[InputState] = []
	for i in 119:
		frames.append(InputState.make(false, true))
	frames.append(InputState.make())
	var good := _sample(frames).to_text()
	var control := ReplayFile.new()
	if not control.from_text(good) or control.checks.size() != 2:
		return "el archivo bueno no carga: %s" % control.error_message
	var limits := good.replace("60 111\n", "60 0\n").replace("hash 987654321\n", "hash 1000000006\n")
	if not control.from_text(limits):
		return "los hashes 0 y HASH_MODULUS - 1 son válidos: %s" % control.error_message
	var bad := {
		"versión desconocida": good.replace("SXR 1\n", "SXR 2\n"),
		"otra firma": good.replace("SXR 1\n", "XXX 1\n"),
		"vacío": "",
		"basura": "esto no es un replay\nend\n",
		"sin un tramo": good.replace("\n0 1\n", "\n"),
		"tramo de más": good.replace("\n0 1\n", "\n0 2\n"),
		"tramo enorme": good.replace("\n0 1\n", "\n0 999999999999\n"),
		"máscara fuera de rango": good.replace("\n0 1\n", "\n128 1\n"),
		"ticks enorme": good.replace("ticks 120", "ticks 999999999999"),
		"frame cero": good.replace("frame 9\n", "frame 0\n"),
		"frame negativo": good.replace("frame 9\n", "frame -1\n"),
		"ticks negativo": good.replace("ticks 120\n", "ticks -1\n"),
		"ancho de pantalla negativo": good.replace("screen 320 224\n", "screen -320 224\n"),
		"alto de pantalla negativo": good.replace("screen 320 224\n", "screen 320 -224\n"),
		"máscara negativa": good.replace("\n0 1\n", "\n-1 1\n"),
		"repeticiones negativas": good.replace("\n0 1\n", "\n0 -1\n"),
		"hash final negativo": good.replace("hash 987654321\n", "hash -1\n"),
		"hash final = módulo": good.replace("hash 987654321\n", "hash 1000000007\n"),
		"check con tick negativo": good.replace("60 111\n", "-60 111\n"),
		"check con tick cero": good.replace("60 111\n", "0 111\n"),
		"check pasado el final": good.replace("120 222\n", "121 222\n"),
		"checks desordenados": good.replace("60 111\n120 222\n", "120 222\n60 111\n"),
		"check repetido": good.replace("120 222\n", "60 222\n"),
		"check con hash negativo": good.replace("60 111\n", "60 -1\n"),
		"check con hash = módulo": good.replace("60 111\n", "60 1000000007\n"),
		"número inválido": good.replace("rng_seed -12345", "rng_seed abc"),
		"sin hash": good.replace("hash 987654321\n", ""),
	}
	# Truncado tras cada línea.
	var lines := good.trim_suffix("\n").split("\n")
	for n in range(1, lines.size()):
		bad["cortado en %d líneas" % n] = "\n".join(lines.slice(0, n)) + "\n"
	for key: String in bad:
		var f := ReplayFile.new()
		if bad[key] == good:
			return "%s: el caso no cambia el archivo" % key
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


# --- Sesión ------------------------------------------------------------------

const SESSION := preload("res://engine/replay/replay_session.tscn")


static func _args(list: Array) -> PackedStringArray:
	return PackedStringArray(list)


## Graba ticks ticks del Acto 1 en path con la fuente dada y cierra la ventana.
## Devuelve [hash calculado aquí, posición final].
static func _record(path: String, source: InputSource, ticks: int) -> Array:
	var s: Node = SESSION.instantiate()
	# A24: el defecto pasó a 16:9; estas pruebas graban y comparan en 320 x 224.
	s.start(_args(["--grabar", path, "--aspect", "4:3"]), false, source)
	var h := 0
	for i in ticks:
		s.level.tick()
		h = MODOS._hash_step(h, s.player)
	s.notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	var out := [h, Vector2i(s.player.x_sub, s.player.y_sub)]
	s.free()
	return out


## Reproduce path hasta que haya resultado: [resultado, ticks, posición, aviso].
static func _play(path: String, decor := false) -> Array:
	var s: Node = SESSION.instantiate()
	if not s.start(_args(["--replay", path]), decor):
		var error: String = s.error_message
		s.free()
		return [error, 0, Vector2i.ZERO, ""]
	var limit: int = s.file.frames.size() + 10
	var ticks := 0
	while s.result == "" and ticks < limit:
		s.level.tick()
		ticks += 1
	var out := [s.result, ticks, Vector2i(s.player.x_sub, s.player.y_sub), s.version_warning]
	s.free()
	return out


# b) Grabar, guardar, cargar y reproducir en un nivel nuevo: mismo hash y misma
# posición final.
func test_b_grabar_y_reproducir() -> Variant:
	var path := _tmp("b.sxr")
	var ticks := _example_input().frames.size()
	var recorded := _record(path, _example_input(), ticks)
	var f := ReplayFile.new()
	if not f.load(path):
		return f.error_message
	var got := [f.frame, f.rng_seed, f.screen, f.frames.size(), f.final_hash, f.final_pos, f.checks.size()]
	var want := [9, int(preload("res://engine/physics_constants.gd").LEVEL_DEFAULT_RNG_SEED), SCREEN, ticks,
		recorded[0], recorded[1], ticks / ReplayFile.CHECK_EVERY]
	if got != want:
		return "archivo %s, esperado %s" % [str(got), str(want)]
	var plain := _run_act(_example_input(), ticks)
	if plain != [recorded[0], recorded[1].x, recorded[1].y]:
		return "la sesión grabando difiere del acto sin sesión: %s / %s" % [str(recorded), str(plain)]
	var played := _play(path)
	DirAccess.remove_absolute(path)
	if played != ["REPLAY OK", ticks, recorded[1], ""]:
		return "reproducción: %s, esperado OK en %d ticks y %s" % [str(played), ticks, str(recorded[1])]
	return true


# El resultado delata una divergencia (tick del primer check distinto o el
# último) y una versión de Godot distinta solo avisa.
func test_divergencia_y_version_distinta() -> Variant:
	var path := _tmp("div.sxr")
	var ticks := _example_input().frames.size()
	_record(path, _example_input(), ticks)
	var f := ReplayFile.new()
	f.load(path)
	var good_hash := f.final_hash
	f.final_hash = good_hash + 1
	f.save(path)
	var at_end := _play(path)
	# Desde el tercer check todo está mal, hasta el hash final: se informa el
	# primer tick que diverge, no el último.
	var good_checks := f.checks.duplicate(true)
	for i in range(2, f.checks.size()):
		f.checks[i][1] += 1
	f.save(path)
	var at_check := _play(path)
	f.final_hash = good_hash
	f.checks = good_checks
	f.godot_version = "0.0-otra"
	f.save(path)
	var other := _play(path)
	DirAccess.remove_absolute(path)
	if at_end[0] != "REPLAY DIVERGE en tick %d" % ticks:
		return "hash final malo: %s" % at_end[0]
	if at_check[0] != "REPLAY DIVERGE en tick %d" % (3 * ReplayFile.CHECK_EVERY):
		return "check malo: %s" % at_check[0]
	if other[0] != "REPLAY OK" or not str(other[3]).contains("0.0-otra"):
		return "otra versión: %s" % str(other)
	return true


# Un replay de 0 ticks también se comprueba: vale lo que escribe save_recording()
# sin haber jugado ningún tick, y otro hash u otra posición divergen.
func test_replay_de_cero_ticks() -> Variant:
	var path := _tmp("cero.sxr")
	DirAccess.remove_absolute(path)
	_record(path, ReplayInput.new(), 0)
	var f := ReplayFile.new()
	if not f.load(path) or not f.frames.is_empty():
		return "grabación de 0 ticks: %d ticks %s" % [f.frames.size(), f.error_message]
	var got: Array = [_play(path)[0]]
	var good_pos := f.final_pos
	f.final_hash += 1
	f.save(path)
	got.append(_play(path)[0])
	f.final_hash -= 1
	for offset: Vector2i in [Vector2i(1, 0), Vector2i(0, 1)]:
		f.final_pos = good_pos + offset
		f.save(path)
		got.append(_play(path)[0])
	DirAccess.remove_absolute(path)
	var diverges := "REPLAY DIVERGE en tick 0"
	if got != ["REPLAY OK", diverges, diverges, diverges]:
		return "bueno, otro hash, otra x, otra y: %s" % str(got)
	return true


# El acto lo manda el frame del archivo, aunque se pida otro con --acto; un
# frame sin escena da un error claro y no se reproduce nada.
func test_el_frame_del_archivo_manda() -> Variant:
	var path := _tmp("acto2.sxr")
	var input := ReplayInput.new()
	input.add(InputState.make(), 60)
	input.add(InputState.make(true), 60)
	var rec: Node = SESSION.instantiate()
	rec.start(_args(["--acto", "2", "--grabar", path]), false, input)
	for i in 120:
		rec.level.tick()
	rec.save_recording()
	rec.free()
	var f := ReplayFile.new()
	if not f.load(path) or f.frame != 10:
		return "grabación del Acto 2: frame %d %s" % [f.frame, f.error_message]

	var s: Node = SESSION.instantiate()
	if not s.start(_args(["--acto", "1", "--replay", path]), false):
		var why: String = s.error_message
		s.free()
		return why
	var got := [s.act, s.level.frame_index]
	for i in 130:
		if s.result == "":
			s.level.tick()
	got.append(s.result)
	s.free()
	if got != [2, 10, "REPLAY OK"]:
		DirAccess.remove_absolute(path)
		return "--acto 1 con un archivo del Acto 2: %s" % str(got)

	f.frame = 99
	f.save(path)
	var bad: Node = SESSION.instantiate()
	var ok: bool = bad.start(_args(["--replay", path]), false)
	var error: String = bad.error_message
	var idle: bool = bad.scene == null and bad.level == null and bad.result == ""
	bad.free()
	DirAccess.remove_absolute(path)
	if ok or not idle or not error.contains("frame 99"):
		return "frame 99: ok %s, sin reproducir %s, error \"%s\"" % [str(ok), str(idle), error]
	return true


## Reproduce un archivo de entrada neutra con la semilla dada, deja al jugador
## junto a la primera Frog del acto y devuelve [rng_seed del nivel, recuentos
## de la rana al empezar cada ataque].
static func _frog_attacks(rng_seed: int) -> Array:
	var neutral: Array[InputState] = []
	for i in 2000:
		neutral.append(InputState.make())
	var f := _sample(neutral)
	f.rng_seed = rng_seed
	f.checks = []
	var path := _tmp("frog.sxr")
	f.save(path)
	var s: Node = SESSION.instantiate()
	s.start(_args(["--replay", path]), false)
	var lv: Level = s.level
	var p: Player = s.player
	var frog: Frog = null
	for b: Badnik in lv.badniks:
		if b is Frog and frog == null:
			frog = b
	var counts: Array = []
	var was := false
	var x := frog.x - 60
	var y := frog.y
	for i in 2000:
		p.set_pixel_position(x, y)
		p.xsp = 0
		p.ysp = 0
		p.gsp = 0
		p.invulnerable_time = 60
		if i == 0:
			lv.camera.reset_to_target()
		lv.tick()
		if frog.attacking and not was:
			counts.append(frog.attack_count)
		was = frog.attacking
	var out := [lv.rng_seed, counts]
	s.free()
	DirAccess.remove_absolute(path)
	return out


# e) La sesión usa la rng_seed del archivo y con otra cambia el azar (Frog).
func test_e_la_semilla_del_archivo() -> Variant:
	var a := _frog_attacks(111)
	var again := _frog_attacks(111)
	var b := _frog_attacks(222)
	if a[0] != 111 or b[0] != 222:
		return "semillas del nivel: %s y %s" % [str(a[0]), str(b[0])]
	if a[1].size() < 4 or a != again:
		return "misma semilla: %s / %s" % [str(a[1]), str(again[1])]
	if a[1] == b[1]:
		return "otra semilla da el mismo azar: %s" % str(a[1])
	return true


# g) Grabando, se escribe el archivo cada 600 ticks sin esperar al cierre.
func test_g_guardado_periodico() -> Variant:
	var path := _tmp("g.sxr")
	DirAccess.remove_absolute(path)
	var s: Node = SESSION.instantiate()
	s.start(_args(["--grabar", path]), false, ReplayInput.new())
	var seen: Array = []
	for i in range(1, 1201):
		s.level.tick()
		if i in [599, 600, 1199, 1200]:
			var f := ReplayFile.new()
			seen.append(f.frames.size() if f.load(path) else -1)
	s.free()
	DirAccess.remove_absolute(path)
	if seen != [-1, 600, 600, 1200]:
		return "ticks guardados en 599, 600, 1199 y 1200: %s" % str(seen)
	return true


# --- Replay de ejemplo ---------------------------------------------------------

## tests/replays/ queda fuera del proyecto de Godot (port/).
static func _example_path() -> String:
	return ProjectSettings.globalize_path("res://").path_join("../tests/replays/ff1-ejemplo.sxr").simplify_path()


# Regenera el ejemplo SOLO si se pide (al cambiar la física o la versión de
# Godot), desde la raíz del repo:
#   godot --headless --path port --script res://tests/runner.gd -- --generar-replay-ejemplo
# No es una prueba: va en _init(), que se ejecuta cuando el runner instancia este
# script, antes de las pruebas. En la suite normal no escribe nada.
func _init() -> void:
	if not OS.get_cmdline_user_args().has("--generar-replay-ejemplo"):
		return
	_record(_example_path(), _example_input(), _example_input().frames.size())
	print("Generado %s" % _example_path())


# El ejemplo guardado es el recorrido de arriba y en él hay carrera, saltos,
# spindash y anillos recogidos, sin muerte ni daño.
func test_el_ejemplo_es_el_recorrido() -> Variant:
	var f := ReplayFile.new()
	if not f.load(_example_path()):
		return f.error_message
	var want := _example_input().frames
	if f.frame != 9 or f.frames.size() != want.size():
		return "frame %d, %d ticks (esperado 9 y %d)" % [f.frame, f.frames.size(), want.size()]
	for i in want.size():
		if not f.frames[i].equals(want[i]):
			return "el archivo difiere del recorrido en el tick %d" % (i + 1)
	var sc: Node2D = SCENE_1.instantiate()
	sc.setup(f.screen, false, ReplayInput.new(f.frames))
	sc.level.rng_seed = f.rng_seed
	var p: Player = sc.player
	var jumps := 0
	var was_jumping := false
	var spindash := false
	var top_speed := 0
	var harmed := false
	for i in f.frames.size():
		sc.level.tick()
		if p.jumping and not was_jumping:
			jumps += 1
		was_jumping = p.jumping
		spindash = spindash or p.spindash
		if p.grounded:
			top_speed = maxi(top_speed, absi(p.gsp))
		harmed = harmed or p.dead or p.hurt
	var rings := p.rings
	sc.free()
	if jumps < 2 or not spindash or rings < 2 or top_speed < 1536 or harmed:
		return "saltos %d, spindash %s, anillos %d, gsp máx %d, daño %s" % [
			jumps, str(spindash), rings, top_speed, str(harmed)]
	return true


# f) La sesión en --replay, sin ventana y con su dibujo, llega a "REPLAY OK".
func test_f_replay_del_ejemplo_ok() -> Variant:
	var f := ReplayFile.new()
	if not f.load(_example_path()):
		return f.error_message
	var played := _play(_example_path(), true)
	if played[0] != "REPLAY OK" or played[1] != f.frames.size() or played[2] != f.final_pos:
		return "ejemplo: %s, esperado OK en %d ticks y %s" % [str(played), f.frames.size(), str(f.final_pos)]
	return true


# Argumentos: acto, rutas por defecto y errores claros.
func test_argumentos() -> Variant:
	var plain: Node = SESSION.instantiate()
	plain.start(_args([]), false)
	var got := [plain.mode, plain.act, plain.path, plain.level.frame_index,
		plain.player.input_source is HumanInput, plain.level.ticked.get_connections().size()]
	plain.free()
	if got != ["jugar", 1, "", 9, true, 0]:
		return "sin argumentos: %s" % str(got)
	var rec: Node = SESSION.instantiate()
	rec.start(_args(["--acto", "2", "--grabar"]), false)
	var rec_got := [rec.mode, rec.act, rec.level.frame_index, rec.file.frame,
		rec.path.begins_with("user://replays/acto2-"), rec.path.ends_with(".sxr"),
		rec.player.input_source is RecordingInput, rec.player.input_source.source is HumanInput,
		rec.player.facing_left]
	rec.free()
	if rec_got != ["grabar", 2, 10, 10, true, true, true, true, true]:
		return "--acto 2 --grabar: %s" % str(rec_got)
	for bad: Array in [["--acto", "3"], ["--acto"], ["--replay"], ["--otra"], ["--replay", _tmp("no.sxr")],
			["--grabar", "x.sxr", "--replay", "y.sxr"]]:
		var s: Node = SESSION.instantiate()
		var ok: bool = s.start(_args(bad), false)
		var clear: bool = s.error_message != "" and s.scene == null
		s.free()
		if ok or not clear:
			return "%s no falló con mensaje" % str(bad)
	return true
