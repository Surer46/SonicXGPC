class_name GameProgress
extends RefCounted
## Estado de progreso de partida consultado por los menús (A85).
##
## Hoy contesta sin partida guardada y cero actos terminados; el guardado real
## llegará con Data Select. Las pruebas pueden fijar sobrescrituras y
## restaurarlas con reset_overrides().

## Sobrescrituras para pruebas (null = usar valor real).
static var force_has_save: Variant = null
static var force_completed_acts: Variant = null
static var force_debug_build: Variant = null


static func reset_overrides() -> void:
	force_has_save = null
	force_completed_acts = null
	force_debug_build = null


static func has_save() -> bool:
	if typeof(force_has_save) == TYPE_BOOL:
		return bool(force_has_save)
	return false


static func completed_acts() -> int:
	if typeof(force_completed_acts) == TYPE_INT:
		return maxi(int(force_completed_acts), 0)
	return 0


static func is_debug_build() -> bool:
	if typeof(force_debug_build) == TYPE_BOOL:
		return bool(force_debug_build)
	return OS.is_debug_build()


static func is_time_attack_unlocked() -> bool:
	return completed_acts() > 0


## Única función que decide si ACT SELECT está desbloqueado:
## desbloqueado si hay al menos un acto terminado o en compilación de depuración.
static func is_act_select_unlocked() -> bool:
	return completed_acts() > 0 or is_debug_build()
