class_name PlayerSpeeds
extends RefCounted
## Velocidades del momento del jugador, para el suelo y el aire.
##
## Valores de Sonic_Move y Sonic_ChgJumpDir según el bit underwater. En S2 son
## RAM (Sonic_top_speed / Sonic_acceleration / Sonic_deceleration) que
## Obj01_InWater y Obj01_OutWater reescriben; aquí son por jugador.
## Con zapatillas (A7, speed_shoes) fuera del agua: los valores de Obj2E
## (ver SHOES_* en physics_constants.gd). Bajo el agua mandan los del agua.
## En forma Super (A467) mandan los de la ficha del personaje, también sobre las
## zapatillas: fricción y freno del aire siguen su aceleración (Sonic 3 & Knuckles),
## pero la de rodar es ROLL_FRICTION (6), nunca la mitad de la aceleración.

const C = preload("res://engine/physics_constants.gd")


static func top_speed(p: Player) -> int:
	if p.super_form.active:
		return p.character.super_uw_top_speed if p.underwater else p.character.super_top_speed
	return C.UW_TOP_SPEED if p.underwater else (C.SHOES_TOP_SPEED if p.speed_shoes else C.TOP_SPEED)


static func accel(p: Player) -> int:
	if p.super_form.active:
		return p.character.super_uw_accel if p.underwater else p.character.super_accel
	return C.UW_ACCEL if p.underwater else (C.SHOES_ACCEL if p.speed_shoes else C.ACCEL)


static func decel(p: Player) -> int:
	if p.super_form.active:
		return p.character.super_uw_decel if p.underwater else p.character.super_decel
	return C.UW_DECEL if p.underwater else (C.SHOES_DECEL if p.speed_shoes else C.DECEL)


## Sonic_Move frena con d5 (= aceleración) cuando no se pulsa izquierda/derecha.
static func friction_value(p: Player) -> int:
	if p.super_form.active:
		return accel(p)
	return C.UW_FRICTION if p.underwater else (C.SHOES_FRICTION if p.speed_shoes else C.FRICTION)


## Sonic_ChgJumpDir: la aceleración asl 1.
static func air_accel(p: Player) -> int:
	if p.super_form.active:
		return accel(p) * 2
	return C.UW_AIR_ACCEL if p.underwater else (C.SHOES_AIR_ACCEL if p.speed_shoes else C.AIR_ACCEL)


## Sonic 3 & Knuckles: la fricción de rodar es ROLL_FRICTION (6) tanto en forma
## normal como en Super; bajo el agua es UW_ROLL_FRICTION (3).
static func roll_friction(p: Player) -> int:
	if p.super_form.active:
		return C.UW_ROLL_FRICTION if p.underwater else C.ROLL_FRICTION
	return C.UW_ROLL_FRICTION if p.underwater else (C.SHOES_ROLL_FRICTION if p.speed_shoes else C.ROLL_FRICTION)
