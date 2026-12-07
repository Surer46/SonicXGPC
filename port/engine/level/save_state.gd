class_name SaveState
extends RefCounted
## Estado de la partida en memoria (A19b): lo que el original guarda en
## variables globales y en la sección 'stats' + GlobalVal(W) de Ini.
##
## Sin singleton ni autoload ni E/S de disco: quien lleva la partida crea uno y
## se lo asigna a cada Level (Level.save_state) antes del primer tick, así el
## estado pasa de un nivel a otro. Un Level sin partida usa uno vacío.

const C = preload("res://engine/physics_constants.gd")

## GlobalVal(7:H): esmeraldas, de 0 a EMERALD_COUNT.
var emeralds := 0:
	set(v):
		emeralds = clampi(v, 0, C.EMERALD_COUNT)
## GlobalVal(23:X) (#1932): al volver, quitar el anillo gigante junto al jugador.
var seventh_emerald_return := false
## Vuelta de la Special Stage (#1938): GlobalVal K (frame, -1 = no hay vuelta),
## T (reloj del acto en ticks), U y V (posición del anillo).
var return_frame := -1
var return_time := 0
var return_x := 0
var return_y := 0

## Anillos gigantes usados: Vector2i(acto, identificador) -> true.
var _used_rings := {}


func has_all_emeralds() -> bool:
	return emeralds >= C.EMERALD_COUNT


## Marca el anillo gigante (acto 1 o 2, identificador 0 a 2) como usado.
func use_ring(act: int, ring_id: int) -> void:
	_used_rings[Vector2i(act, ring_id)] = true


func is_ring_used(act: int, ring_id: int) -> bool:
	return _used_rings.has(Vector2i(act, ring_id))


func store_return(frame: int, time: int, x: int, y: int) -> void:
	return_frame = frame
	return_time = time
	return_x = x
	return_y = y


func has_return() -> bool:
	return return_frame >= 0


## #1947: la vuelta se consume (K = 0, T = 0).
func clear_return() -> void:
	return_frame = -1
	return_time = 0
	return_x = 0
	return_y = 0
