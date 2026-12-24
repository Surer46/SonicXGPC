class_name PlayerHang
extends RefCounted
## Colgado de un Rotate Block (A30; G96 #801-#808). Común a todos los personajes.
##
## Funciones estáticas sobre un Player: el estado permanece en el jugador
## (regla 6c).

const C = preload("res://engine/physics_constants.gd")


## #1398: queda colgado del brazo arm de wheel.
static func grab_hang(p: Player, wheel: RotateWheel, arm: int) -> void:
	p.reset_abilities()
	p.hang_wheel = wheel
	p.hang_arm = arm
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
	p.width_radius = C.SONIC_WIDTH_RADIUS
	p.height_radius = C.SONIC_HEIGHT_RADIUS
	p.sound_requested.emit(C.ROTATE_GRAB_SOUND)


## Deja la barra sin tocar las velocidades.
static func release_hang(p: Player) -> void:
	p.hang_wheel = null
	p.hang_arm = -1


## #804, #807, #808: xsp sigue a la dirección pulsada (izquierda gana). #805:
## saltar suelta en bola con ysp = -6 px/tick; el movimiento empieza en el tick
## siguiente.
static func hang_step(p: Player, input: InputState) -> void:
	p.xsp = 0
	if input.right:
		p.xsp = C.ROTATE_JUMP_XSP
		p.facing_left = false
	if input.left:
		p.xsp = -C.ROTATE_JUMP_XSP
		p.facing_left = true
	if not input.jump_pressed:
		return
	release_hang(p)
	p.grounded = false
	p.on_object = false
	p.standing_on = null
	p.spring_launched = false
	p.ysp = C.ROTATE_JUMP_YSP
	p.sound_requested.emit(SampleNames.JUMP)
	p.jumping = true
	p.rolling = true
	p.width_radius = C.SONIC_ROLL_WIDTH_RADIUS
	p.height_radius = C.SONIC_ROLL_HEIGHT_RADIUS
