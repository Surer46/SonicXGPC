class_name PlayerShieldMoves
extends RefCounted
## Habilidades de los escudos de fuego, rayo y burbuja (A170), según
## Sonic_ShieldMoves y BubbleShield_Bounce de Sonic 3 & Knuckles. Una instancia
## por jugador (regla 6c): aquí están su estado y su lógica.

const C = preload("res://engine/physics_constants.gd")

enum Move { NONE, FIRE, LIGHTNING, BUBBLE }

## Avisos a la presentación (Player.effect_requested).
const FIRE_EFFECT := "shield_fire_dash"
const LIGHTNING_EFFECT := "shield_lightning_jump"
const BUBBLE_EFFECT := "shield_bubble_bounce"
const EXTINGUISH_EFFECT := PlayerWater.EXTINGUISH_EFFECT

## Habilidad en curso. BUBBLE = cayendo, antes de rebotar.
var move := Move.NONE
## Ya se usó en este salto.
var used := false
## La burbuja tocó suelo: falta aplicar el rebote (ver land()).
var bounce_pending := false


## Termina la habilidad en curso sin devolver el uso de este salto.
func cancel() -> void:
	move = Move.NONE
	bounce_pending = false


func reset() -> void:
	cancel()
	used = false


## En el aire y en salto, con una pulsación nueva. Quien llama ya descartó el
## salto de pared y el agarre.
func try_start(p: Player, input: InputState) -> void:
	if used or not p.jumping or not input.jump_pressed or p.invincible or KnuxRock.is_knuckles(p):
		return
	match p.shield:
		PlayerHealth.SHIELD_FIRE:
			move = Move.FIRE
			p.xsp = -C.SHIELD_FIRE_SPEED if p.facing_left else C.SHIELD_FIRE_SPEED
			p.ysp = 0
			p.gsp = p.xsp
			# reset_pos_record pone el retraso a 0: va antes.
			p.reset_pos_record()
			p.horiz_scroll_delay = C.SHIELD_FIRE_CAMERA_DELAY
			_notify(p, SampleNames.SHIELD_FIRE_DASH, FIRE_EFFECT)
		PlayerHealth.SHIELD_LIGHTNING:
			move = Move.LIGHTNING
			p.ysp = C.SHIELD_LIGHTNING_Y_VEL
			p.jumping = false
			_notify(p, SampleNames.SHIELD_LIGHTNING_JUMP, LIGHTNING_EFFECT)
		PlayerHealth.SHIELD_AQUA:
			move = Move.BUBBLE
			p.xsp = 0
			p.gsp = 0
			p.ysp = C.SHIELD_BUBBLE_DIVE_Y_VEL
		_:
			return
	used = true
	p.rolljumping = false


## Sonic_ResetOnFloor. La burbuja no rebota aquí: quien aterriza escribe después
## las velocidades y grounded; el rebote lo aplica bounce() cuando ha terminado.
func land() -> void:
	used = false
	if move == Move.BUBBLE:
		bounce_pending = true
	else:
		move = Move.NONE


## Un badnik o un monitor hizo rebotar la caída: manda su rebote.
func check_external_bounce(p: Player) -> void:
	if move == Move.BUBBLE and not bounce_pending and p.ysp < 0:
		move = Move.NONE


## BubbleShield_Bounce: velocidad perpendicular al suelo, sumada como en
## Sonic_Jump; vuelve al aire, en bola y en salto.
func bounce(p: Player) -> void:
	if not bounce_pending:
		return
	cancel()
	var a := (p.ground_angle - C.ANGLE_RIGHT_ANGLE) & 0xFF
	var force := C.SHIELD_BUBBLE_BOUNCE_UW if p.underwater else C.SHIELD_BUBBLE_BOUNCE
	p.xsp += (MdTrig.cos_md(a) * force) >> C.SUBPIXEL_SHIFT
	p.ysp += (MdTrig.sin_md(a) * force) >> C.SUBPIXEL_SHIFT
	p.grounded = false
	p.on_object = false
	p.standing_on = null
	p.pushing = false
	p.jumping = true
	if not p.rolling:
		p.rolling = true
		p.width_radius = C.SONIC_ROLL_WIDTH_RADIUS
		p.height_radius = C.SONIC_ROLL_HEIGHT_RADIUS
		p.y_sub += C.ROLL_Y_SHIFT << C.SUBPIXEL_SHIFT
	_notify(p, SampleNames.SHIELD_BUBBLE_BOUNCE, BUBBLE_EFFECT)


static func _notify(p: Player, sample: String, effect: String) -> void:
	p.sound_requested.emit(sample)
	p.effect_requested.emit(effect, Vector2i.ZERO, p.facing_left)
