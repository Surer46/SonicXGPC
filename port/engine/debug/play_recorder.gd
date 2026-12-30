extends Node
class_name PlayRecorder
## Registra los últimos segundos de juego de cada jugador para depurar fallos
## que no se repiten (A561).
##
## En cada tick del nivel guarda una fila por jugador en un anillo de 600 ticks
## (PackedInt64Array; nada de diccionarios ni textos por tick). Solo lee la
## simulación, nunca la modifica. Solo se monta en compilaciones de depuración
## (DebugLevelReturn); en una versión publicada no existe.
##
## Cuando un jugador deja de rodar en el suelo con |gsp| > 256, sin salto, sin
## daño y sin morir, se arma una escritura del anillo 60 ticks después del
## suceso, como mucho una cada 600 ticks. El archivo queda en
## user://registro/<escena>_<número>.csv y se conservan los 10 últimos.

const NODE_NAME := "PlayRecorder"
const TICK_CAPACITY := 600
const FIELDS_PER_PLAYER := 14
const WRITE_DELAY_TICKS := 60
const COOLDOWN_TICKS := 600
const MAX_FILES := 10
const REGISTRO_VERSION := "1"
const REGISTRO_DIR := "user://registro"

const F_TICK := 0
const F_X_SUB := 1
const F_Y_SUB := 2
const F_GSP := 3
const F_XSP := 4
const F_YSP := 5
const F_GROUND_ANGLE := 6
const F_COLLISION_LAYER := 7
const F_GROUNDED := 8
const F_ROLLING := 9
const F_JUMPING := 10
const F_HURT := 11
const F_MOVE_LOCK := 12
const F_INPUT := 13

const IN_LEFT := 1
const IN_RIGHT := 2
const IN_UP := 4
const IN_DOWN := 8
const IN_JUMP := 16

var registro_dir: String = REGISTRO_DIR
var ring: PackedInt64Array = PackedInt64Array()
var player_count: int = 0
var scene_name: String = ""
var view_size: Vector2i = Vector2i.ZERO
var write_pos: int = 0
var recorded_ticks: int = 0
var last_save_tick: int = -COOLDOWN_TICKS
var pending_write_tick: int = -1
var prev_rolling: Array[bool] = []
var file_counter: int = 0
var recorded_character: int = -1

var _level_ref: WeakRef = null

## Reserva el anillo y prepara el nombre de archivo. Se llama al montar.
func begin(scene_name: String, view_size: Vector2i, player_count: int) -> void:
	self.scene_name = scene_name
	self.view_size = view_size
	self.player_count = player_count
	var stride := player_count * FIELDS_PER_PLAYER
	ring = PackedInt64Array()
	if stride > 0:
		ring.resize(TICK_CAPACITY * stride)
	write_pos = 0
	recorded_ticks = 0
	last_save_tick = -COOLDOWN_TICKS
	pending_write_tick = -1
	prev_rolling.resize(player_count)
	for i in player_count:
		prev_rolling[i] = false
	file_counter = _next_file_counter()

## Se engancha al final de cada tick del nivel y empieza a grabar.
func attach_level(level: Level, p_scene_name: String, p_view_size: Vector2i) -> void:
	_level_ref = weakref(level)
	begin(p_scene_name, p_view_size, level.players.size())
	if not level.ticked.is_connected(_on_level_ticked):
		level.ticked.connect(_on_level_ticked)

func _on_level_ticked() -> void:
	if _level_ref == null:
		return
	var level := _level_ref.get_ref() as Level
	if level == null:
		return
	tick(level.players, level.tick_count)

## Guarda una fila por jugador y detecta el flanco de parada de rodadura.
## Debe llamarse una vez por tick del nivel (tras aplicar ese tick).
func tick(players: Array[Player], tick: int) -> void:
	if player_count == 0 or ring.size() == 0:
		return
	if player_count > 0 and players[0] != null:
		recorded_character = int(players[0].character_id)
	var stride := player_count * FIELDS_PER_PLAYER
	var base := write_pos
	for i in player_count:
		var p := players[i]
		if p != null:
			_write_row(base + i * FIELDS_PER_PLAYER, p, tick)
			_detect(i, p, tick)
	write_pos = (write_pos + stride) % ring.size()
	recorded_ticks += 1
	if pending_write_tick >= 0 and tick >= pending_write_tick:
		_flush()
		pending_write_tick = -1
		last_save_tick = tick

func _write_row(offset: int, p: Player, tick: int) -> void:
	var input_bits := 0
	var input: InputState = p.last_input
	if input != null:
		if input.left:
			input_bits |= IN_LEFT
		if input.right:
			input_bits |= IN_RIGHT
		if input.up:
			input_bits |= IN_UP
		if input.down:
			input_bits |= IN_DOWN
		if input.jump_held:
			input_bits |= IN_JUMP
	ring[offset + F_TICK] = tick
	ring[offset + F_X_SUB] = p.x_sub
	ring[offset + F_Y_SUB] = p.y_sub
	ring[offset + F_GSP] = p.gsp
	ring[offset + F_XSP] = p.xsp
	ring[offset + F_YSP] = p.ysp
	ring[offset + F_GROUND_ANGLE] = p.ground_angle
	ring[offset + F_COLLISION_LAYER] = p.collision_layer_index
	ring[offset + F_GROUNDED] = int(p.grounded)
	ring[offset + F_ROLLING] = int(p.rolling)
	ring[offset + F_JUMPING] = int(p.jumping)
	ring[offset + F_HURT] = int(p.hurt)
	ring[offset + F_MOVE_LOCK] = int(p.move_lock)
	ring[offset + F_INPUT] = input_bits

## Detecta que un jugador pasó de rodar a no rodar en este tick y, si se
## cumplen las condiciones, arma la escritura 60 ticks después.
func _detect(index: int, p: Player, tick: int) -> void:
	var was_rolling := prev_rolling[index]
	if not (was_rolling and not p.rolling):
		prev_rolling[index] = p.rolling
		return
	if abs(p.gsp) <= 256:
		prev_rolling[index] = false
		return
	if p.jumping or p.hurt or p.dead or not p.grounded:
		prev_rolling[index] = false
		return
	if pending_write_tick >= 0 or tick - last_save_tick < COOLDOWN_TICKS:
		prev_rolling[index] = false
		return
	pending_write_tick = tick + WRITE_DELAY_TICKS
	prev_rolling[index] = false

func _flush() -> void:
	if player_count == 0 or ring.size() == 0:
		return
	var stride := player_count * FIELDS_PER_PLAYER
	var valid_ticks: int = min(recorded_ticks, TICK_CAPACITY)
	if valid_ticks == 0:
		return
	if not DirAccess.dir_exists_absolute(registro_dir):
		DirAccess.make_dir_recursive_absolute(registro_dir)
	var path := registro_dir.path_join(scene_name + "_" + str(file_counter) + ".csv")
	file_counter += 1
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		push_error("PlayRecorder: no se pudo crear %s" % path)
		return
	var view_text := "%dx%d" % [view_size.x, view_size.y]
	file.store_line("escena,personaje,tamaño_de_vista,versión")
	file.store_line("%s,%d,%s,%s" % [scene_name, recorded_character, view_text, REGISTRO_VERSION])
	var start := 0 if recorded_ticks <= TICK_CAPACITY else write_pos
	for t in range(valid_ticks):
		var tick_base := (start + t * stride) % ring.size()
		for i in range(player_count):
			var off := tick_base + i * FIELDS_PER_PLAYER
			var line := ""
			for f in range(FIELDS_PER_PLAYER):
				if f > 0:
					line += ","
				line += str(ring[off + f])
			file.store_line(line)
	file.close()
	_rotate_files()

func _rotate_files() -> void:
	var dir := DirAccess.open(registro_dir)
	if dir == null:
		return
	var prefix := scene_name + "_"
	var nums: Array[int] = []
	for f in dir.get_files():
		if f.begins_with(prefix) and f.ends_with(".csv"):
			var s := f.trim_prefix(prefix).trim_suffix(".csv")
			nums.push_back(int(s))
	nums.sort()
	while nums.size() > MAX_FILES:
		var old: int = nums.pop_front()
		DirAccess.remove_absolute(registro_dir.path_join(prefix + str(old) + ".csv"))

func _next_file_counter() -> int:
	var dir := DirAccess.open(registro_dir)
	if dir == null:
		return 0
	var prefix := scene_name + "_"
	var best := -1
	for f in dir.get_files():
		if f.begins_with(prefix) and f.ends_with(".csv"):
			var s := f.trim_prefix(prefix).trim_suffix(".csv")
			var n := int(s)
			if n > best:
				best = n
	return best + 1
