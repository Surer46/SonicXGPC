class_name BonusStar
extends RefCounted
## Estrella de entrada a los Bonus Stages sobre un Lamp Post (A617; PP1 #14-#26,
## docs/eventos/bonus-stages.md, §1.1). Solo reglas: avanza el giro y el radio y
## dice si un jugador la toca. Las partículas las coloca el dibujo con
## particle_offset(). Solo hay una (Level.bonus_star); la crea y la avanza su
## LampPost.

const C = preload("res://engine/physics_constants.gd")

## id del LampPost del que salió.
var lamp_id := 0
var center := Vector2i.ZERO
## Ticks que lleva viva ('S').
var age := 0
## Ángulo de giro ('U'), en veinteavos de grado.
var angle := 0
## Giro por tick ('V') y radio ('T'), en veinteavos.
var spin := C.BONUS_STAR_SPIN_MIN
var radius := 0


func _init(p_center := Vector2i.ZERO, p_lamp_id := 0) -> void:
	center = p_center
	lamp_id = p_lamp_id


## Un tick. false cuando se ha apagado sola.
func advance() -> bool:
	age += 1
	if age < C.BONUS_STAR_GROW_UNTIL:
		spin = mini(spin + C.BONUS_STAR_SPIN_STEP, C.BONUS_STAR_SPIN_MAX)
		radius = mini(radius + C.BONUS_STAR_RADIUS_GROW, C.BONUS_STAR_RADIUS_MAX)
	elif age > C.BONUS_STAR_SHRINK_AFTER:
		spin = maxi(spin - C.BONUS_STAR_SPIN_STEP, C.BONUS_STAR_SPIN_MIN)
		radius -= C.BONUS_STAR_RADIUS_SHRINK
	angle = (angle + spin) % (360 * C.BONUS_STAR_UNIT)
	return not (age > C.BONUS_STAR_SHRINK_AFTER and radius <= 0
			and spin <= C.BONUS_STAR_SPIN_MIN)


## true si p, cayendo dentro de la ventana, queda captado. En forma Super no.
func catches(p: Player) -> bool:
	if age <= C.BONUS_STAR_CATCH_AFTER or age >= C.BONUS_STAR_CATCH_BEFORE:
		return false
	if p.dead or p.gone or p.drowning or p.super_form.active or p.grounded or p.ysp <= 0:
		return false
	var dy := p.pixel_y() - center.y
	return absi(p.pixel_x() - center.x) < C.BONUS_STAR_CATCH_HALF_WIDTH \
			and dy >= -C.BONUS_STAR_CATCH_ABOVE and dy <= C.BONUS_STAR_CATCH_BELOW


## Posición de la partícula 'index' respecto al centro.
func particle_offset(index: int) -> Vector2i:
	var turn := deg_to_rad(float(angle) / C.BONUS_STAR_UNIT
			+ C.BONUS_STAR_PHASE_DEGREES * index)
	var reach := float(radius) / C.BONUS_STAR_UNIT
	return Vector2i(roundi(cos(turn) * reach), roundi(sin(turn) * reach / C.BONUS_STAR_FLATTEN))
