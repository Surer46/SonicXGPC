class_name ReplayFile
extends RefCounted
## Archivo de replay (A22), sin nodos: la entrada de una partida, tick a tick,
## más lo necesario para repetirla y comprobar que salió igual. Extensión .sxr.
##
## FORMATO, versión 1. Texto UTF-8, una línea por dato, campos separados por un
## espacio, en este orden:
##
##   SXR 1                    firma y versión del formato
##   frame 9                  acto: frame del original (9 = FF1, 10 = FF2)
##   rng_seed 12345           semilla de Level.rng_seed
##   screen 320 224           pantalla de la simulación (afecta a la cámara)
##   godot 4.7.2-stable (official)    Engine.get_version_info()["string"]
##   ticks 1200               número de ticks grabados
##   body                     tramos "<máscara> <repeticiones>", uno por línea
##   2 90
##   34 1
##   checks                   hash acumulado intermedio: "<tick> <hash>"
##   60 123456789
##   hash 987654321           hash acumulado del último tick
##   pos 97536 -234240        x_sub, y_sub del jugador en el último tick
##   end
##
## Máscara: 1 left, 2 right, 4 up, 8 down, 16 jump_pressed, 32 jump_held,
## 64 swap_pressed (A316), 256 super_pressed (A467); los archivos sin ellos se
## leen igual. El 128 no se usa y se rechaza.
## Las repeticiones son >= 1, sin tope por tramo, y suman "ticks".
##
## El hash es el de las pruebas de replay (ver hash_step()), acumulado desde 0
## tras cada tick en el que el jugador leyó la entrada. Los "checks" (cada
## CHECK_EVERY ticks) solo sirven para decir dónde empezó una divergencia.
##
## Rangos que exige from_text(): frame > 0; ticks entre 0 y MAX_TICKS; pantalla
## positiva; cada hash en [0, HASH_MODULUS); el tick de cada check entre 1 y
## "ticks", estrictamente creciente. Solo rng_seed y pos admiten negativos.
##
## Un archivo sin "end" está truncado y no se carga. load() no deja el objeto a
## medias: si falla, no cambia ningún dato y error_message dice por qué.

const FORMAT_VERSION := 1
const MAGIC := "SXR"
const CHECK_EVERY := 60
## Tope de ticks (24 h a 60 Hz): un número mayor es un archivo corrupto.
const MAX_TICKS := 5184000
const HASH_MODULUS := 1000000007

const BIT_LEFT := 1
const BIT_RIGHT := 2
const BIT_UP := 4
const BIT_DOWN := 8
const BIT_JUMP_PRESSED := 16
const BIT_JUMP_HELD := 32
const BIT_SWAP_PRESSED := 64
## Todos los bits seguidos (hasta A316); el de Super va aparte.
const MASK_MAX := 127
const BIT_SUPER_PRESSED := 256

var frame := 0
var rng_seed := 0
var screen := Vector2i.ZERO
var godot_version := ""
## Un InputState por tick.
var frames: Array[InputState] = []
## Cada elemento: [tick, hash].
var checks: Array = []
var final_hash := 0
## x_sub, y_sub del jugador en el último tick.
var final_pos := Vector2i.ZERO
## Motivo del último fallo de save() o load() ("" = sin fallo).
var error_message := ""


## Un paso del hash de estado: el mismo cálculo que test_replay_a2.gd y
## test_a3_modos.gd (test_a22_replays.gd comprueba que siguen coincidiendo).
static func hash_step(h: int, p: Player) -> int:
	for v in [p.x_sub, p.y_sub, p.gsp, p.xsp, p.ysp, p.ground_angle, 1 if p.grounded else 0]:
		h = (h * 31 + ((v % HASH_MODULUS) + HASH_MODULUS) % HASH_MODULUS) % HASH_MODULUS
	return h


static func current_godot_version() -> String:
	return str(Engine.get_version_info()["string"])


static func mask_of(s: InputState) -> int:
	return ((BIT_LEFT if s.left else 0) | (BIT_RIGHT if s.right else 0)
		| (BIT_UP if s.up else 0) | (BIT_DOWN if s.down else 0)
		| (BIT_JUMP_PRESSED if s.jump_pressed else 0) | (BIT_JUMP_HELD if s.jump_held else 0)
		| (BIT_SWAP_PRESSED if s.swap_pressed else 0)
		| (BIT_SUPER_PRESSED if s.super_pressed else 0))


static func state_of(mask: int) -> InputState:
	return InputState.make(mask & BIT_LEFT != 0, mask & BIT_RIGHT != 0, mask & BIT_UP != 0,
		mask & BIT_DOWN != 0, mask & BIT_JUMP_PRESSED != 0, mask & BIT_JUMP_HELD != 0,
		mask & BIT_SWAP_PRESSED != 0, mask & BIT_SUPER_PRESSED != 0)


func to_text() -> String:
	var lines := PackedStringArray([
		"%s %d" % [MAGIC, FORMAT_VERSION],
		"frame %d" % frame,
		"rng_seed %d" % rng_seed,
		"screen %d %d" % [screen.x, screen.y],
		"godot %s" % godot_version,
		"ticks %d" % frames.size(),
		"body",
	])
	var run_mask := -1
	var run := 0
	for s in frames:
		var m := mask_of(s)
		if m == run_mask:
			run += 1
			continue
		if run > 0:
			lines.append("%d %d" % [run_mask, run])
		run_mask = m
		run = 1
	if run > 0:
		lines.append("%d %d" % [run_mask, run])
	lines.append("checks")
	for c: Array in checks:
		lines.append("%d %d" % [c[0], c[1]])
	lines.append("hash %d" % final_hash)
	lines.append("pos %d %d" % [final_pos.x, final_pos.y])
	lines.append("end")
	return "\n".join(lines) + "\n"


## Guarda en path (crea la carpeta). Escribe primero "<path>.tmp" y luego lo
## renombra, para no dejar a medias un guardado anterior.
func save(path: String) -> bool:
	error_message = ""
	var dir := path.get_base_dir()
	if dir != "" and not DirAccess.dir_exists_absolute(dir):
		var made := DirAccess.make_dir_recursive_absolute(dir)
		if made != OK:
			return _fail("no se pudo crear la carpeta %s (%s)" % [dir, error_string(made)])
	var tmp := path + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return _fail("no se pudo escribir %s (%s)" % [tmp, error_string(FileAccess.get_open_error())])
	f.store_string(to_text())
	var write_error := f.get_error()
	f.close()
	if write_error != OK:
		return _fail("error al escribir %s (%s)" % [tmp, error_string(write_error)])
	var renamed := DirAccess.rename_absolute(tmp, path)
	if renamed != OK:
		return _fail("no se pudo renombrar %s a %s (%s)" % [tmp, path, error_string(renamed)])
	return true


func load(path: String) -> bool:
	error_message = ""
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return _fail("no se pudo abrir %s (%s)" % [path, error_string(FileAccess.get_open_error())])
	var text := f.get_as_text()
	f.close()
	return from_text(text)


func from_text(text: String) -> bool:
	error_message = ""
	var lines := text.split("\n")
	for i in lines.size():
		lines[i] = lines[i].trim_suffix("\r")
	while not lines.is_empty() and lines[lines.size() - 1] == "":
		lines.remove_at(lines.size() - 1)
	if lines.is_empty():
		return _fail("archivo vacío")
	var head := lines[0].split(" ")
	if head.size() != 2 or head[0] != MAGIC or not head[1].is_valid_int():
		return _fail("no es un replay: la primera línea no es \"%s <versión>\"" % MAGIC)
	if head[1].to_int() != FORMAT_VERSION:
		return _fail("versión de formato desconocida: %s (se esperaba %d)" % [head[1], FORMAT_VERSION])
	if lines[lines.size() - 1] != "end":
		return _fail("archivo truncado: falta la línea \"end\"")
	if lines.size() < 11:
		return _fail("archivo corrupto: faltan líneas")

	var p_frame: Variant = _numbers(lines[1], "frame", 1)
	var p_seed: Variant = _numbers(lines[2], "rng_seed", 1)
	var p_screen: Variant = _numbers(lines[3], "screen", 2)
	var p_ticks: Variant = _numbers(lines[5], "ticks", 1)
	if p_frame == null or p_seed == null or p_screen == null or p_ticks == null \
			or not lines[4].begins_with("godot ") or lines[6] != "body":
		return _fail("archivo corrupto: cabecera mal formada")
	if p_frame[0] <= 0:
		return _fail("archivo corrupto: frame fuera de rango")
	var ticks: int = p_ticks[0]
	if ticks < 0 or ticks > MAX_TICKS or p_screen[0] <= 0 or p_screen[1] <= 0:
		return _fail("archivo corrupto: ticks o pantalla fuera de rango")

	var new_frames: Array[InputState] = []
	var i := 7
	while i < lines.size() and lines[i] != "checks":
		var run: Variant = _numbers(lines[i], "", 2)
		if run == null or run[0] < 0 or run[0] & ~(MASK_MAX | BIT_SUPER_PRESSED) != 0 or run[1] < 1 \
				or run[1] > ticks - new_frames.size():
			return _fail("archivo corrupto: tramo mal formado en la línea %d" % (i + 1))
		var state := state_of(run[0])
		for n: int in run[1]:
			# El mismo objeto en todo el tramo: ReplayInput entrega copias.
			new_frames.append(state)
		i += 1
	if i >= lines.size():
		return _fail("archivo corrupto: falta la sección \"checks\"")
	if new_frames.size() != ticks:
		return _fail("archivo corrupto: el cuerpo tiene %d ticks y la cabecera %d" % [new_frames.size(), ticks])

	var new_checks: Array = []
	var prev_tick := 0
	i += 1
	while i < lines.size() and not lines[i].begins_with("hash "):
		var check: Variant = _numbers(lines[i], "", 2)
		if check == null:
			return _fail("archivo corrupto: check mal formado en la línea %d" % (i + 1))
		# La sesión los recorre en orden: uno fuera de sitio taparía los siguientes.
		if check[0] <= prev_tick or check[0] > ticks or not _is_hash(check[1]):
			return _fail("archivo corrupto: check fuera de rango o de orden en la línea %d" % (i + 1))
		prev_tick = check[0]
		new_checks.append([check[0], check[1]])
		i += 1
	if i != lines.size() - 3:
		return _fail("archivo corrupto: final mal formado")
	var p_hash: Variant = _numbers(lines[i], "hash", 1)
	var p_pos: Variant = _numbers(lines[i + 1], "pos", 2)
	if p_hash == null or p_pos == null:
		return _fail("archivo corrupto: hash o posición mal formados")
	if not _is_hash(p_hash[0]):
		return _fail("archivo corrupto: hash final fuera de rango")

	frame = p_frame[0]
	rng_seed = p_seed[0]
	screen = Vector2i(p_screen[0], p_screen[1])
	godot_version = lines[4].trim_prefix("godot ")
	frames = new_frames
	checks = new_checks
	final_hash = p_hash[0]
	final_pos = Vector2i(p_pos[0], p_pos[1])
	return true


static func _is_hash(value: int) -> bool:
	return value >= 0 and value < HASH_MODULUS


## Los count enteros de la línea, precedidos por key ("" = sin clave); null si
## la línea no tiene esa forma.
static func _numbers(line: String, key: String, count: int) -> Variant:
	var parts := line.split(" ")
	var first := 0
	if key != "":
		if parts.is_empty() or parts[0] != key:
			return null
		first = 1
	if parts.size() != first + count:
		return null
	var out: Array[int] = []
	for i in range(first, parts.size()):
		if not parts[i].is_valid_int():
			return null
		out.append(parts[i].to_int())
	return out


func _fail(why: String) -> bool:
	error_message = why
	return false
