class_name PlayerSubsteps
extends RefCounted
## Reparto del desplazamiento de un tick en subpasos, para el suelo y el aire.

const C = preload("res://engine/physics_constants.gd")


## Número de subpasos para un desplazamiento (vx, vy) en subpíxeles (A47).
## Por debajo o igual a SUBSTEP_MAX_SUB devuelve 1 (sin cambios).
static func substep_count(vx: int, vy: int) -> int:
	var max_v := maxi(absi(vx), absi(vy))
	if max_v <= C.SUBSTEP_MAX_SUB:
		return 1
	return (max_v + C.SUBSTEP_MAX_SUB - 1) / C.SUBSTEP_MAX_SUB


## Reparto entero exacto de total en steps subpasos (la suma es siempre total).
static func substep_delta(total: int, i: int, steps: int) -> int:
	return (total * (i + 1)) / steps - (total * i) / steps
