class_name PlayerHang
extends RefCounted
## Colgado de un Rotate Block (A30; G96 #801-#808) o de una barra (A480; G97
## #857-#864, HangBar). Común a todos los personajes.
##
## Funciones estáticas sobre un Player: el estado permanece en el jugador
## (regla 6c).

const C = preload("res://engine/physics_constants.gd")


## #1398: queda colgado del brazo arm de wheel.
static func grab_hang(p: Player, wheel: RotateWheel, arm: int) -> void:
	p.hang_wheel = wheel
	p.hang_arm = arm
	_hang(p)


## #1430: queda colgado de bar. Agarrarse no quita la forma Super.
static func grab_bar(p: Player, bar: HangBar) -> void:
	p.hang_bar = bar
	_hang(p)


## Estado común al agarrarse: en el aire, quieto y de pie.
static func _hang(p: Player) -> void:
	if CosmicOrders.run(p, CosmicOrders.Kind.AGARRA) != CosmicOrders.NONE:
		p.board.pose = PlayerBoard.POSE_NONE
		return
	p.board.reset()
	p.character.reset(p)
	p.grounded = false
	p.on_object = false
	p.standing_on = null
	p.pushing = false
	p.jumping = false
	p.rolling = false
	p.rolljumping = false
	p.ducking = false
	p.spindash = false
	p.spring_launched = false
	p.gsp = 0
	p.xsp = 0
	p.ysp = 0
	p.ground_angle = 0
	p.set_stand_radii()
	p.sound_requested.emit(C.ROTATE_GRAB_SOUND)


## Deja la barra sin tocar las velocidades.
static func release_hang(p: Player) -> void:
	p.hang_wheel = null
	p.hang_arm = -1
	p.hang_bar = null


## #804, #807, #808: xsp sigue a la dirección pulsada (izquierda gana). #805:
## saltar suelta en bola con ysp = -6 px/tick (-3,6 bajo el agua); el movimiento
## empieza en el tick siguiente.
static func hang_step(p: Player, input: InputState) -> void:
	p.xsp = 0
	if input.right:
		p.facing_left = false
	if input.left:
		p.facing_left = true
	if not input.jump_pressed:
		return
	release_hang(p)
	p.grounded = false
	p.on_object = false
	p.standing_on = null
	p.spring_launched = false
	if input.left:
		p.xsp = -C.ROTATE_JUMP_XSP
	elif input.right:
		p.xsp = C.ROTATE_JUMP_XSP
	p.ysp = C.ROTATE_JUMP_YSP_UNDERWATER if p.underwater else C.ROTATE_JUMP_YSP
	p.sound_requested.emit(SampleNames.JUMP)
	p.jumping = true
	p.rolling = true
	p.set_roll_radii()
