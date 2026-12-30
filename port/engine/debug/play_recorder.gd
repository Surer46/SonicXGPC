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
## daño y sin morir, o cuando el vector (xsp, ysp) cambia más de IMPULSO_UMBRAL
## sin salto, daño, muerte, resorte, colgado ni aterrizaje, ni carga (o venía de
## cargar en el suelo) Spin Dash o Peel Out, ni recibe move_lock con velocidad
## horizontal,
## ni queda quieto en el suelo, se arma una escritura del anillo 60 ticks
## después del suceso, como mucho una cada 600 ticks. El archivo queda en
## user://registro/<escena>_<número>.csv y se conservan los 10 últimos. El
## motivo se anota en la cabecera: "rodar" o "impulso".

const NODE_NAME := "PlayRecorder"
const TICK_CAPACITY := 600
const FIELDS_PER_PLAYER := 14
const WRITE_DELAY_TICKS := 60
const COOLDOWN_TICKS := 600
const MAX_FILES := 10
const REGISTRO_VERSION := "1"
const REGISTRO_DIR := "user://registro"
## Subpíxeles por tick que debe cambiar (xsp, ysp) para considerarlo impulso
## sin motivo (4 px por tick). Es de depuración, no de física.
const IMPULSO_UMBRAL := 0x400

const MOTIVO_RODAR := "rodar"
const MOTIVO_IMPULSO := "impulso"

## Bits de prev_estado[index].
const EST_JUMPING := 1
const EST_HURT := 2
const EST_DEAD := 4
const EST_SPRING := 8
const EST_HANGING := 16
const EST_GROUNDED := 32
const EST_VALID := 64
const EST_CHARGING := 128
const EST_MOVE_LOCK := 256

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
var prev_xsp: PackedInt64Array = PackedInt64Array()
var prev_ysp: PackedInt64Array = PackedInt64Array()
var prev_estado: PackedByteArray = PackedByteArray()
var pending_reason: String = ""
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
	pending_reason = ""
	prev_rolling.resize(player_count)
	for i in player_count:
		prev_rolling[i] = false
	prev_xsp = PackedInt64Array()
	prev_ysp = PackedInt64Array()
	prev_estado = PackedByteArray()
	if player_count > 0:
		prev_xsp.resize(player_count)
		prev_ysp.resize(player_count)
		prev_estado.resize(player_count)
		prev_estado.fill(0)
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
		else:
			prev_rolling[i] = false
			if i < prev_estado.size():
				prev_estado[i] = 0
	write_pos = (write_pos + stride) % ring.size()
	recorded_ticks += 1
	if pending_write_tick >= 0 and tick >= pending_write_tick:
		_flush()
		pending_write_tick = -1
		pending_reason = ""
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

## Indica si el jugador está cargando Spin Dash o Peel Out en este tick.
func _is_charging(p: Player) -> bool:
	if p.spindash:
		return true
	var moves := p.character as SonicMoves
	return moves != null and moves.peelout.active

## Detecta que un jugador pasó de rodar a no rodar en este tick o que su
## vector (xsp, ysp) cambió más de IMPULSO_UMBRAL sin motivo; si se cumplen
## las condiciones, arma la escritura 60 ticks después.
func _detect(index: int, p: Player, tick: int) -> void:
	var was_rolling := prev_rolling[index]
	var prev := prev_estado[index] if index < prev_estado.size() else 0
	var prev_valid := (prev & EST_VALID) != 0
	var prev_grounded := (prev & EST_GROUNDED) != 0
	var prev_excluido := (prev & (EST_JUMPING | EST_HURT | EST_DEAD | EST_SPRING | EST_HANGING)) != 0
	var prev_charging := (prev & EST_CHARGING) != 0
	var prev_move_lock := (prev & EST_MOVE_LOCK) != 0
	var was_hanging := p.is_hanging()
	var charging := _is_charging(p)

	if was_rolling and not p.rolling and abs(p.gsp) > 256 \
			and not p.jumping and not p.hurt and not p.dead and p.grounded \
			and not was_hanging and not prev_excluido:
		if pending_write_tick < 0 and tick - last_save_tick >= COOLDOWN_TICKS:
			pending_write_tick = tick + WRITE_DELAY_TICKS
			pending_reason = MOTIVO_RODAR
	prev_rolling[index] = p.rolling

	var excluido := p.jumping or p.hurt or p.dead or p.spring_launched or was_hanging \
			or charging or (prev_charging and p.grounded)
	var aterrizando := prev_valid and not prev_grounded and p.grounded
	var recibio_move_lock := not prev_move_lock and p.move_lock > 0 and p.ysp == 0
	var quedo_quieto := p.grounded and p.xsp == 0 and p.ysp == 0
	if prev_valid and not excluido and not prev_excluido and not aterrizando \
			and not recibio_move_lock and not quedo_quieto \
			and pending_write_tick < 0 and tick - last_save_tick >= COOLDOWN_TICKS:
		var dx: int = p.xsp - prev_xsp[index]
		var dy: int = p.ysp - prev_ysp[index]
		if dx * dx + dy * dy > IMPULSO_UMBRAL * IMPULSO_UMBRAL:
			pending_write_tick = tick + WRITE_DELAY_TICKS
			pending_reason = MOTIVO_IMPULSO

	if index < prev_xsp.size():
		prev_xsp[index] = p.xsp
		prev_ysp[index] = p.ysp
		var flags := EST_VALID | EST_GROUNDED
		if p.jumping:
			flags |= EST_JUMPING
		if p.hurt:
			flags |= EST_HURT
		if p.dead:
			flags |= EST_DEAD
		if p.spring_launched:
			flags |= EST_SPRING
		if was_hanging:
			flags |= EST_HANGING
		if charging:
			flags |= EST_CHARGING
		if p.move_lock > 0:
			flags |= EST_MOVE_LOCK
		if not p.grounded:
			flags &= ~EST_GROUNDED
		prev_estado[index] = flags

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
	file.store_line("escena,personaje,tamaño_de_vista,versión,motivo")
	file.store_line("%s,%d,%s,%s,%s" % [scene_name, recorded_character, view_text, REGISTRO_VERSION, pending_reason])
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
