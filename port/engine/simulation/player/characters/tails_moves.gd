class_name TailsMoves
extends CharacterMoves
## Ficha de Tails: sus medidas (Sonic 3) y el vuelo y nado (TailsFlight). El
## salto es el de Sonic y no tiene habilidades de escudo.

var flight := TailsFlight.new()


func _init() -> void:
	id = C.CHARACTER_TAILS
	width_radius = C.TAILS_WIDTH_RADIUS
	height_radius = C.TAILS_HEIGHT_RADIUS
	roll_width_radius = C.TAILS_ROLL_WIDTH_RADIUS
	roll_height_radius = C.TAILS_ROLL_HEIGHT_RADIUS


func air_begin(p: Player, input: InputState) -> AirStep:
	if not flight.active:
		return AirStep.CONTINUE
	flight.step(p, input)
	return AirStep.POWERED


func air_action(p: Player, _input: InputState) -> void:
	flight.try_start(p)


func has_swap_use() -> bool:
	return true


func swap_use() -> SwapUse:
	return SwapUse.FLIGHT_CANCEL if flight.active else SwapUse.NONE


func swap_action(p: Player) -> void:
	if flight.active:
		flight.drop_into_ball(p)


func land(_p: Player) -> void:
	flight.stop()
	flight.launched = false


## Resortes y ahogo.
func cancel() -> void:
	flight.stop()
	flight.launched = true


## Daño, muerte, ahogo, suelo, objeto, rampa, barra o túnel.
func cancel_lost_states(p: Player) -> void:
	if p.dead or p.hurt or p.drowning or p.grounded or p.on_object \
			or p.ramp != null or p.hang_wheel != null or p.in_roll_tunnel:
		flight.stop()


## El vuelo no depende del escudo.
func shield_changed() -> void:
	pass


func reset(_p: Player) -> void:
	flight.stop()
	flight.launched = false


## Touch_Enemy de S3: volando (también cansado), fuera del agua y con el enemigo
## en el sector superior.
func hits_from_below(p: Player, at: Vector2i) -> bool:
	if not flight.active or p.underwater:
		return false
	var angle := MdTrig.calc_angle(p.pixel_x() - at.x, p.pixel_y() - at.y)
	return (angle - C.TAILS_HIT_SECTOR_START) & 0xFF < C.TAILS_HIT_SECTOR_WIDTH


func pose() -> Pose:
	return flight.pose()


func rising() -> bool:
	return flight.rising()
