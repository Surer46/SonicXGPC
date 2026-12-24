class_name CharacterMoves
extends RefCounted
## Puntos del tick donde interviene el personaje del jugador (A282) y sus datos
## de medidas, salto e identidad (A283). La base no añade habilidades: con ella
## solo quedan los movimientos comunes. Cada jugador tiene su propia instancia
## (regla 6c).

const C = preload("res://engine/physics_constants.gd")

## Identificador del personaje (C.CHARACTER_*).
var id := C.CHARACTER_SONIC
## Radios de colisión de pie.
var width_radius := C.SONIC_WIDTH_RADIUS
var height_radius := C.SONIC_HEIGHT_RADIUS
## Radios de colisión rodando.
var roll_width_radius := C.SONIC_ROLL_WIDTH_RADIUS
var roll_height_radius := C.SONIC_ROLL_HEIGHT_RADIUS
## Fuerza de salto fuera y dentro del agua.
var jump_force := C.JUMP_FORCE
var uw_jump_force := C.UW_JUMP_FORCE

## Resultado de air_begin(): TAKEN se queda con el tick; LEAPT sigue con el aire
## normal, pero sin acción del personaje en este tick.
enum AirStep { CONTINUE, TAKEN, LEAPT }

## Estado propio en el que está el personaje, para quien lo dibuja: pose().
enum Pose { NONE, WALL_GRAB, PEELOUT_CHARGE }


## Al empezar el paso en el suelo. true si el personaje se queda con el tick.
func ground_action(_p: Player, _input: InputState) -> bool:
	return false


## Al empezar el paso en el aire, antes de la altura del salto.
func air_begin(_p: Player, _input: InputState) -> AirStep:
	return AirStep.CONTINUE


## Pulsación nueva de la acción en el aire, tras la altura del salto.
func air_action(_p: Player, _input: InputState) -> void:
	pass


## Sonic_ResetOnFloor: el jugador aterriza.
func land(_p: Player) -> void:
	pass


## Antes de moverse: rebote pendiente desde fuera del step() anterior.
func rebound_before_move(_p: Player) -> void:
	pass


## Tras moverse: rebote sobre el terreno en el mismo tick.
func rebound_after_move(_p: Player) -> void:
	pass


## Último paso del movimiento: cambios de velocidad propios.
func speed_after_move(_p: Player) -> void:
	pass


## Antes de cualquier movimiento: cancela lo que el estado ya no permite.
func cancel_lost_states(_p: Player) -> void:
	pass


## Corta la carga en el suelo en curso (túneles).
func cancel_charge() -> void:
	pass


## Termina la habilidad en curso (resortes, cambio de escudo).
func cancel() -> void:
	pass


## Como un personaje recién creado (recarga del nivel y reaparición).
func reset(_p: Player) -> void:
	pass


## Habilidad de escudo en curso (PlayerShieldMoves.Move); 0 = ninguna.
func shield_move() -> int:
	return 0


## true mientras un impulso propio destruye badniks por contacto y deja estela.
func is_boosting(_p: Player) -> bool:
	return false


func pose() -> Pose:
	return Pose.NONE


## Ticks que lleva la pose (carga del peel-out).
func pose_ticks() -> int:
	return 0


## Pared agarrada: -1 izquierda, 1 derecha, 0 ninguna.
func wall_side() -> int:
	return 0


## Distancia en px del sensor lateral a la pared agarrada.
func wall_gap() -> int:
	return 0
