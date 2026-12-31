class_name PlayerBoard
extends RefCounted
## Montado en una tabla (A393): avanza solo hacia delante, sin frenar ni mandar;
## puede saltar y hacer un truco, pero no rodar, spindash ni peel-out. Una
## instancia por jugador (regla 6c). Quién lo monta y contra qué choca lo decide
## el objeto de la zona; aquí solo están el estado y lo que cambia en el jugador.

const C = preload("res://engine/physics_constants.gd")

## Poses de la tabla: animaciones 33-37 del original; 9 es su estado de caída (Y).
const POSE_NONE := 0
const POSE_FALL := 9
const POSE_FLAT := 33
const POSE_DOWN := 34
const POSE_STEEP := 35
const POSE_UP := 36
const POSE_TRICK := 37

var riding := false
## Ya se cayó en esta vida: no vuelve a montar.
var fell := false
## Acaba de caerse y la tabla aún no ha salido despedida: lo consume su dueño.
var dropped := false
## Ticks que le quedan al truco; 0 = sin truco.
var trick_ticks := 0
## POSE_*, para quien lo dibuje.
var pose := POSE_NONE


func reset() -> void:
	riding = false
	fell = false
	dropped = false
	trick_ticks = 0
	pose = POSE_NONE


## Monta: corta las cargas en curso y se pone de pie mirando a la derecha, en la
## pose de llano (el nivel puede estar aún parado tras la tarjeta).
func mount(p: Player) -> void:
	pose = POSE_FLAT
	if CosmicOrders.run(p, CosmicOrders.Kind.MONTA) != CosmicOrders.NONE:
		return
	riding = true
	p.character.cancel_charge()
	p.spindash = false
	p.spindash_counter = 0
	p.ducking = false
	p.skidding = false
	p.facing_left = false
	if p.grounded and p.rolling and PlayerTerrain.can_stand(p):
		p.stand_up()


## Entrada que le llega al jugador montado: solo el salto.
func filter(input: InputState) -> InputState:
	return InputState.make(false, false, false, false, input.jump_pressed,
			input.jump_held, input.swap_pressed)


## Velocidad hacia delante: gsp en el suelo, xsp en el aire.
static func speed_of(p: Player) -> int:
	return p.gsp if p.grounded else p.xsp


static func set_speed(p: Player, value: int) -> void:
	if p.grounded:
		p.gsp = value
	else:
		p.xsp = value


## Antes de moverse: mínimo, tope y freno extra cuesta arriba.
func ride(p: Player) -> void:
	var speed := speed_of(p)
	if speed < C.PP_SNOW_MIN_SPEED:
		speed += C.PP_SNOW_PUSH
	if speed > C.PP_SNOW_MAX_SPEED:
		speed = C.PP_SNOW_RESET_SPEED
	var degrees := slope_degrees(p)
	if speed > 0 and degrees > 0 and degrees < C.PP_SNOW_UPHILL_END_DEG:
		speed -= C.PP_SNOW_UPHILL_DRAG
	set_speed(p, speed)


## Ángulo del suelo en grados de Fusion (antihorario); en el aire, 0.
static func slope_degrees(p: Player) -> int:
	if not p.grounded:
		return 0
	return ((0x100 - p.ground_angle) & 0xFF) * 360 / 0x100


## Truco sobre una rampa: un solo impulso por truco.
func start_trick(p: Player) -> void:
	var before := trick_ticks
	if CosmicOrders.run(p, CosmicOrders.Kind.TRUCO) != CosmicOrders.NONE:
		if trick_ticks != before:
			pose = POSE_TRICK
		return
	if not riding or trick_ticks > 0 or speed_of(p) <= C.PP_SNOW_TRICK_MIN_SPEED:
		return
	trick_ticks = C.PP_SNOW_TRICK_TICKS
	pose = POSE_TRICK
	set_speed(p, speed_of(p) * C.PP_SNOW_TRICK_BOOST_PERCENT / 100)


## Choque o ataque: sale despedido y pierde la tabla. No quita anillos.
func fall(p: Player, sample: String) -> bool:
	var crossed := CosmicOrders.run(p, CosmicOrders.Kind.CAE_TABLA)
	if crossed != CosmicOrders.NONE:
		if crossed != 0:
			pose = POSE_FALL
			p.sound_requested.emit(sample)
		return crossed != 0
	if not riding or p.dead or speed_of(p) <= 0:
		return false
	riding = false
	fell = true
	dropped = true
	trick_ticks = 0
	pose = POSE_FALL
	p.reset_on_floor()
	p.grounded = false
	p.gsp = 0
	p.xsp = C.PP_SNOW_FALL_XSP
	p.ysp = C.PP_SNOW_FALL_YSP
	p.sound_requested.emit(sample)
	return true


## Al final del tick: avanza el truco y elige la pose.
func update_pose(p: Player) -> void:
	if riding and trick_ticks > 0:
		trick_ticks -= 1
		if p.grounded and p.ysp >= 0:
			trick_ticks = 0
	choose_pose(p)


## La pose de este tick, con el truco ya avanzado (en Cosmic Engine, por el tick).
func choose_pose(p: Player) -> void:
	if not riding:
		if pose == POSE_FALL and p.grounded:
			pose = POSE_NONE
		return
	if trick_ticks > 0:
		pose = POSE_TRICK
	elif p.grounded:
		pose = _ground_pose(slope_degrees(p))
	elif p.ysp < C.PP_SNOW_AIR_UP_YSP:
		pose = POSE_UP
	else:
		pose = POSE_DOWN if p.ysp >= C.PP_SNOW_AIR_DOWN_YSP else POSE_FLAT


## Entre los tramos con pose propia se conserva la anterior.
func _ground_pose(degrees: int) -> int:
	if degrees == 0:
		return POSE_FLAT
	if degrees > C.PP_SNOW_GENTLE_DOWN_DEG:
		return POSE_DOWN
	if degrees > C.PP_SNOW_STEEP_DOWN_DEG and degrees < C.PP_SNOW_GENTLE_DOWN_DEG:
		return POSE_STEEP
	if degrees < C.PP_SNOW_UP_END_DEG:
		return POSE_UP
	return pose
