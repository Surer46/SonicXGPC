class_name SonicMoves
extends CharacterMoves
## Lo exclusivo de Sonic: peel-out (SonicPeelout), chaos dash (SonicChaosDash),
## salto de pared (SonicWallJump) y habilidades de escudo (PlayerShieldMoves).

var shield_moves := PlayerShieldMoves.new()
var peelout := SonicPeelout.new()
var chaos_dash := SonicChaosDash.new()
var wall_jump := SonicWallJump.new()
## El objeto CosmicPlayer con el que este jugador cruza (CosmicSonic); null sin
## librería. No guarda estado.
var native_tick: RefCounted = null


func _init() -> void:
	id = C.CHARACTER_SONIC
	width_radius = C.SONIC_WIDTH_RADIUS
	height_radius = C.SONIC_HEIGHT_RADIUS
	roll_width_radius = C.SONIC_ROLL_WIDTH_RADIUS
	roll_height_radius = C.SONIC_ROLL_HEIGHT_RADIUS
	jump_force = C.JUMP_FORCE
	uw_jump_force = C.UW_JUMP_FORCE
	super_top_speed = C.SUPER_SONIC_TOP_SPEED
	super_accel = C.SUPER_SONIC_ACCEL
	super_decel = C.SUPER_SONIC_DECEL
	super_uw_top_speed = C.SUPER_SONIC_UW_TOP_SPEED
	super_uw_accel = C.SUPER_SONIC_UW_ACCEL
	super_uw_decel = C.SUPER_SONIC_UW_DECEL
	super_transform_ticks = C.SUPER_SONIC_TRANSFORM_TICKS


func super_jump_force() -> int:
	return C.SUPER_SONIC_JUMP_FORCE


func ground_action(p: Player, input: InputState) -> bool:
	if not (peelout.active or peelout.try_start(p, input)):
		return false
	peelout.step(p, input)
	return true


func air_begin(p: Player, input: InputState) -> AirStep:
	if wall_jump.stuck:
		if wall_jump.wall_stuck_step(p, input):
			return AirStep.TAKEN   # pegado: sin gravedad ni movimiento (M == 49)
		# Soltarse sin saltar deja jumping = false.
		return AirStep.LEAPT if p.jumping else AirStep.CONTINUE
	if wall_jump.try_wall_stick(p, input):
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


func speed_after_move(p: Player) -> void:
	chaos_dash.step(p)


## El peel-out se cancela sin velocidad si se pierde el estado que lo permite
## (daño, muerte, ahogo, perder el suelo, rodar).
func cancel_lost_states(p: Player) -> void:
	if peelout.active and (p.dead or p.hurt or p.drowning or not p.grounded or p.rolling):
		peelout.cancel()
	if wall_jump.stuck and (p.dead or p.hurt or p.drowning or p.grounded):
		wall_jump.release_wall(p)
	if p.dead or p.hurt:
		chaos_dash.reset()


func cancel_charge() -> void:
	peelout.cancel()


func cancel() -> void:
	shield_moves.cancel()


func reset(_p: Player) -> void:
	peelout.cancel()
	chaos_dash.reset()
	wall_jump.reset()
	shield_moves.reset()


func shield_move() -> int:
	return shield_moves.move


func is_boosting(p: Player) -> bool:
	return chaos_dash.is_boosting(p)


func pose() -> Pose:
	if wall_jump.stuck:
		return Pose.WALL_GRAB
	if peelout.active:
		return Pose.PEELOUT_CHARGE
	return Pose.NONE


func pose_ticks() -> int:
	return peelout.counter


func wall_side() -> int:
	return wall_jump.side


func wall_gap() -> int:
	return wall_jump.gap
