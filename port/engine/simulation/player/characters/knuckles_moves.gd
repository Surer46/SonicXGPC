class_name KnucklesMoves
extends CharacterMoves
## Ficha de Knuckles: mide como Sonic, salta menos y planea, cae y se desliza
## (KnucklesGlide), se agarra a las paredes y trepa (KnucklesClimb). No tiene
## habilidades de escudo.

var glide := KnucklesGlide.new()
var climb := KnucklesClimb.new()


func _init() -> void:
	id = C.CHARACTER_KNUCKLES
	jump_force = C.JUMP_FORCE_KNUCKLES
	uw_jump_force = C.UW_JUMP_FORCE_KNUCKLES
	glide.climb = climb


func air_begin(p: Player, input: InputState) -> AirStep:
	if climb.state != KnucklesClimb.State.NONE:
		if climb.step(p, input) == KnucklesClimb.Result.LET_GO:
			glide.fall(p)
		return AirStep.TAKEN
	if glide.state == KnucklesGlide.State.NONE:
		return AirStep.CONTINUE
	glide.step(p, input)
	return AirStep.TAKEN


func air_action(p: Player, _input: InputState) -> void:
	glide.try_start(p)


## Aterrizaje por otro camino (objetos, daño).
func land(p: Player) -> void:
	glide.stop(p)
	climb.stop(p)


## Resortes y ahogo.
func cancel() -> void:
	glide.cancel()
	climb.cancel()


## Daño, muerte, ahogo, suelo, objeto, rampa, barra o túnel.
func cancel_lost_states(p: Player) -> void:
	glide.expire_recover(p)
	if p.dead or p.hurt or p.drowning or p.grounded or p.on_object \
			or p.ramp != null or p.hang_wheel != null or p.in_roll_tunnel:
		glide.stop(p)
		climb.stop(p)


## El planeo no depende del escudo.
func shield_changed() -> void:
	pass


func reset(p: Player) -> void:
	glide.reset(p)
	climb.reset(p)


func hits_from_below(_p: Player, _at: Vector2i) -> bool:
	return glide.attacking()


func breaks_monitors() -> bool:
	return glide.attacking()


func pose() -> Pose:
	return climb.pose() if climb.state != KnucklesClimb.State.NONE else glide.pose()


func pose_frame() -> int:
	return climb.pose_frame()


func pose_offset() -> Vector2i:
	return climb.rest_offset()


func wall_side() -> int:
	return climb.side if climb.state != KnucklesClimb.State.NONE else 0


func glide_angle() -> int:
	return glide.turn
