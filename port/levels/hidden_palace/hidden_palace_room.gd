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

## Teletransportador del anillo: un bache del suelo.
var teleporter: LevelObject = _create_teleporter()

## Ticks de la llegada, o -1 si ya terminó (o no se presenta).
var arrival_tick := -1

var _locked_players := {}


static func _create_teleporter() -> LevelObject:
	var obj := LevelObject.new()
	obj.object_name = "Teleporter"
	obj.x = Data.TELEPORTER_POSITION.x
	obj.y = Data.TELEPORTER_POSITION.y
	obj.width_pixels = Data.TELEPORTER_HALF_WIDTH
	return obj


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
	_step_teleporter(players)
	if arrival_tick >= 0:
		_step_arrival(players)
		return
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


## La sala empieza vacía: el jugador está en su sitio, oculto y sin control.
func begin_arrival(players: Array) -> void:
	arrival_tick = 0
	for p: Player in players:
		_lock_player(p)
		p.visible = false


## Tramo del rayo sobre el suelo: x = altura de arriba, y = altura de abajo.
## ZERO si en este tick no se ve (parpadea un tick sí y otro no).
func beam_span() -> Vector2i:
	var age := arrival_tick - Data.ARRIVAL_BEAM_TICK
	if age < 0 or age % 2 != 0:
		return Vector2i.ZERO
	var upper := Data.BEAM_HEIGHT
	if arrival_tick > Data.ARRIVAL_APPEAR_TICK:
		upper = (Data.ARRIVAL_END_TICK - arrival_tick) * Data.BEAM_SHRINK_STEP
	var lower := maxi(Data.ARRIVAL_HIT_TICK - arrival_tick, 0) * Data.BEAM_FALL_STEP
	return Vector2i(upper, lower)


func _step_arrival(players: Array) -> void:
	arrival_tick += 1
	if arrival_tick == Data.ARRIVAL_BEAM_TICK:
		sound_requested.emit(Data.ARRIVAL_SOUND)
	if arrival_tick == Data.ARRIVAL_HIT_TICK:
		shake_requested.emit(Data.ARRIVAL_SHAKE_TICKS)
	if arrival_tick == Data.ARRIVAL_APPEAR_TICK:
		_show_players(players)
	if arrival_tick >= Data.ARRIVAL_END_TICK:
		arrival_tick = -1
		for p: Player in players:
			_unlock_player(p)


func _show_players(players: Array) -> void:
	for p: Player in players:
		p.visible = true


## Bache del suelo: se sube caminando, rodando o cayendo encima, y al salir se
## sigue por el suelo sin quedar en el aire.
func _step_teleporter(players: Array) -> void:
	for p: Player in players:
		var column := p.pixel_x() - teleporter.x + Data.TELEPORTER_HALF_WIDTH
		var inside := column >= 0 and column < Data.TELEPORTER_HALF_WIDTH * 2
		if teleporter.is_standing(p):
			if p.grounded and not inside:
				_step_off_teleporter(p)
				continue
		elif inside and _touches_teleporter(p, int(Data.TELEPORTER_SLOPE[column >> 1])):
			SolidObject.ride(teleporter, p)
		if teleporter.is_standing(p):
			SolidObject.sloped_solid(teleporter, p, Data.TELEPORTER_HALF_WIDTH,
					Data.TELEPORTER_HEIGHT, Data.TELEPORTER_SLOPE, false)


func _touches_teleporter(p: Player, height: int) -> bool:
	if p.dead or (not p.grounded and p.ysp < 0):
		return false
	return p.pixel_y() + p.height_radius >= teleporter.y - height


func _step_off_teleporter(p: Player) -> void:
	teleporter.set_standing(p, false)
	if p.standing_on == teleporter:
		p.standing_on = null
		p.on_object = false
	p.set_pixel_y_keep_sub(teleporter.y - int(Data.TELEPORTER_SLOPE[0]) - p.height_radius)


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
	if arrival_tick >= 0:
		_show_players(_locked_players.keys().filter(is_instance_valid))
		arrival_tick = -1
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
