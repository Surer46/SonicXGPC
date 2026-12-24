class_name SonicMoves
extends CharacterMoves
## Lo exclusivo de Sonic: el salto de pared (SonicWallJump) y las habilidades de
## escudo (PlayerShieldMoves).

var shield_moves := PlayerShieldMoves.new()


func _init() -> void:
	id = C.CHARACTER_SONIC
	width_radius = C.SONIC_WIDTH_RADIUS
	height_radius = C.SONIC_HEIGHT_RADIUS
	roll_width_radius = C.SONIC_ROLL_WIDTH_RADIUS
	roll_height_radius = C.SONIC_ROLL_HEIGHT_RADIUS
	jump_force = C.JUMP_FORCE
	uw_jump_force = C.UW_JUMP_FORCE


func air_begin(p: Player, input: InputState) -> AirStep:
	if p.wall_stuck:
		if SonicWallJump.wall_stuck_step(p, input):
			return AirStep.TAKEN   # pegado: sin gravedad ni movimiento (M == 49)
		# Soltarse sin saltar deja jumping = false.
		return AirStep.LEAPT if p.jumping else AirStep.CONTINUE
	if SonicWallJump.try_wall_stick(p, input):
		return AirStep.TAKEN
	return AirStep.CONTINUE


func air_action(p: Player, input: InputState) -> void:
	shield_moves.try_start(p, input)


func land(_p: Player) -> void:
	shield_moves.land()


func rebound_before_move(p: Player) -> void:
	shield_moves.bounce(p)
	shield_moves.check_external_bounce(p)


func rebound_after_move(p: Player) -> void:
	shield_moves.bounce(p)


func cancel_lost_states(p: Player) -> void:
	if p.wall_stuck and (p.dead or p.hurt or p.drowning or p.grounded):
		SonicWallJump.release_wall(p)


func cancel() -> void:
	shield_moves.cancel()


func reset(p: Player) -> void:
	SonicWallJump.reset(p)
	shield_moves.reset()


func shield_move() -> int:
	return shield_moves.move
