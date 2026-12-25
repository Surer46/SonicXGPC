extends RefCounted
## Simulación de la sala Hidden Palace (frame 4 del .mfa, A314).
##
## Solo simulación: gestiona el punto de cámara (#1283 con el ancla fija
## (521, -61)), el disparo del pedestal activo al pisarlo en el suelo (#1426 a
## #1434), la parada del jugador, el sonido EnterSS y la cuenta del fundido a
## blanco hasta emitir stage_chosen(fase). No conoce el dibujo ni los ajustes
## de forma (HYPER/SUPER se decide al dibujar).

signal sound_requested(sample: String)
signal effect_requested(name: String, pos: Vector2i)
signal shake_requested(ticks: int)
signal background_requested(state: int)
signal pedestal_activated(stage: int)
signal stage_chosen(stage: int)

const Data := preload("res://levels/hidden_palace/hidden_palace_data.gd")

## Margen vertical del sensor inferior del jugador sobre el bloque del pedestal.
const FEET_TOLERANCE_UP := 2
const FEET_TOLERANCE_DOWN := 3


## Entrada neutra para detener al jugador tras activar el pedestal (#1426).
class _LockedInput:
	extends InputSource
	var inner: InputSource = null

	func _init(p_inner: InputSource = null) -> void:
		inner = p_inner

	func poll() -> InputState:
		if inner != null:
			inner.poll()
		return InputState.new()


var pedestals: Array[Dictionary] = []
var target_stage: int = 1
var won_stages: Array[int] = []
var camera_target: Node2D = null

var triggered_stage: int = 0
var exit_fade_tick: int = 0
var chosen_emitted: bool = false
var camera_anchor_pos: Vector2i = Vector2i.ZERO

var _locked_players := {}


## Crea la sala y retira de `inert` los bloques invisibles y las esmeraldas
## para que LevelObjectsView no dibuje los bloques de color ni duplique las
## esmeraldas.
static func create(inert: Array, p_target_stage: int, p_won_stages: Array[int]) -> RefCounted:
	var room := new()
	room.pedestals = Data.load_pedestals()
	room.configure(p_target_stage, p_won_stages)
	var keep: Array = []
	for e: Dictionary in inert:
		var kind := str(e.get("kind", ""))
		if kind == "pedestal_block" or kind == "super_emerald":
			continue
		keep.append(e)
	inert.assign(keep)
	return room


func configure(p_target_stage: int, p_won_stages: Array) -> void:
	target_stage = p_target_stage
	won_stages = Data.normalize_won_stages(p_won_stages)


func is_stage_won(stage: int) -> bool:
	return won_stages.has(stage)


## Fase cuyo pedestal brilla y acepta entrada, o 0 si no toca ninguna.
func active_stage() -> int:
	if target_stage < Data.STAGE_MIN or target_stage > Data.STAGE_MAX:
		return 0
	if is_stage_won(target_stage):
		return 0
	return target_stage


func pedestal_for(stage: int) -> Dictionary:
	for ped: Dictionary in pedestals:
		if int(ped["stage"]) == stage:
			return ped
	return {}


func is_exiting() -> bool:
	return triggered_stage > 0


func exit_fade_progress() -> float:
	if triggered_stage <= 0:
		return 0.0
	return clampf(float(exit_fade_tick) / float(Data.EXIT_FADE_TICKS - 1), 0.0, 1.0)


## Posición del punto de cámara de #1283: X = (X(Player) + 521) / 2,
## Y = Y(Player) + bias - 30.
static func camera_point_for(p: Player) -> Vector2i:
	var x := int(floor((p.pixel_x() + Data.CAMERA_ANCHOR.x) / 2.0))
	var y := p.pixel_y() + p.camera_bias_offset + Data.CAMERA_Y_OFFSET
	return Vector2i(x, y)


func sync_camera_target(p: Player) -> void:
	if p == null:
		return
	camera_anchor_pos = camera_point_for(p)
	if camera_target != null and is_instance_valid(camera_target):
		camera_target.global_position = Vector2(camera_anchor_pos)


## Contrato de Level.zone_scenes: avanza un tick antes de camera.tick().
func step(_level: Level, players: Array, _view_rect: Rect2i) -> void:
	if not players.is_empty():
		sync_camera_target(players[0] as Player)
	if triggered_stage > 0:
		_step_exit(players)
		return
	var stage := active_stage()
	if stage <= 0:
		return
	var ped := pedestal_for(stage)
	if ped.is_empty():
		return
	var block_rect: Rect2i = ped["block_rect"]
	for p: Player in players:
		if _player_stands_on_block(p, block_rect):
			_trigger(stage, players)
			return


func _player_stands_on_block(p: Player, block_rect: Rect2i) -> bool:
	if not p.grounded:
		return false
	var feet_y := p.pixel_y() + p.height_radius
	var sensor := Rect2i(
		p.pixel_x() - p.width_radius,
		feet_y - FEET_TOLERANCE_UP,
		p.width_radius * 2,
		FEET_TOLERANCE_UP + FEET_TOLERANCE_DOWN
	)
	return sensor.intersects(block_rect)


func _trigger(stage: int, players: Array) -> void:
	triggered_stage = stage
	exit_fade_tick = 0
	chosen_emitted = false
	for p: Player in players:
		_lock_player(p)
	sound_requested.emit(SampleNames.SPECIAL_STAGE_ENTER)
	pedestal_activated.emit(stage)


func _step_exit(players: Array) -> void:
	for p: Player in players:
		_stop_player(p)
	if chosen_emitted:
		return
	exit_fade_tick += 1
	if exit_fade_tick >= Data.EXIT_FADE_TICKS:
		chosen_emitted = true
		stage_chosen.emit(triggered_stage)


func _lock_player(p: Player) -> void:
	if not _locked_players.has(p):
		_locked_players[p] = p.input_source
		p.input_source = _LockedInput.new(p.input_source)
	_stop_player(p)


func _stop_player(p: Player) -> void:
	p.gsp = 0
	p.xsp = 0
	p.ysp = 0
	p.pushing = false


func on_player_respawn(p: Player, _level: Level) -> void:
	_unlock_player(p)


func on_player_removed(p: Player) -> void:
	_locked_players.erase(p)


func _unlock_player(p: Player) -> void:
	if _locked_players.has(p):
		p.input_source = _locked_players[p]
		_locked_players.erase(p)


func reset() -> void:
	for p: Variant in _locked_players.keys():
		if is_instance_valid(p):
			(p as Player).input_source = _locked_players[p]
	_locked_players.clear()
	triggered_stage = 0
	exit_fade_tick = 0
	chosen_emitted = false


## Contrato de LevelObjectsView para zone_scenes: el dibujo de los pedestales
## vive en HiddenPalaceView para leer UserSettings.doomsday_form sin acoplar
## la simulación al dibujo.
func layout_ids() -> Array[int]:
	return []


func extra_handles() -> Array[int]:
	return []


func visible_parts() -> Array[Dictionary]:
	return []
