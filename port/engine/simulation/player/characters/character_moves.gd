class_name CharacterMoves
extends RefCounted
## Puntos del tick donde interviene el personaje del jugador (A282). La base no
## hace nada: con ella solo quedan los movimientos comunes. Cada jugador tiene su
## propia instancia (regla 6c).

## Resultado de air_begin(): TAKEN se queda con el tick; LEAPT sigue con el aire
## normal, pero sin acción del personaje en este tick.
enum AirStep { CONTINUE, TAKEN, LEAPT }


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


## Antes de cualquier movimiento: cancela lo que el estado ya no permite.
func cancel_lost_states(_p: Player) -> void:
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
