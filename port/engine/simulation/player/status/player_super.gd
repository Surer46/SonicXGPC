class_name PlayerSuper
extends RefCounted
## Forma Super (A467; Sonic 3 & Knuckles): condiciones, transformación, gasto de
## anillos y vuelta a la normalidad. Una instancia por jugador (regla 6c). El
## resto del motor solo consulta active; las velocidades y el salto de cada
## personaje están en su ficha (CharacterMoves).

const C = preload("res://engine/physics_constants.gd")

## Avisos a la presentación.
signal transform_started
signal transform_finished
signal reverted

## En forma Super, también mientras se transforma.
var active := false
## Ticks que le quedan quieto en el aire; 0 = no se está transformando.
var transform_ticks := 0
## Ticks para gastar el anillo siguiente.
var ring_ticks := 0


## Lo que hace el botón Super en este tick: transformar o dejar la forma. En este
## orden, así una pulsación no hace las dos cosas.
func use_button(p: Player, input: InputState) -> void:
	try_start(p, input)
	try_cancel(p, input)


## A520: salir a voluntad con una pulsación nueva del botón Super, en un salto y ya
## transformado. La opción SUPER CANCEL no se conoce aquí: apagada, la escena no
## deja llegar la pulsación.
func try_cancel(p: Player, input: InputState) -> void:
	if input.super_pressed and transform_ticks == 0 and p.jumping and not p.grounded:
		revert()


## Con una pulsación nueva del botón Super, en un salto. p.super_allowed lo pone
## quien sabe de la partida (el Level).
func try_start(p: Player, input: InputState) -> void:
	if active or not input.super_pressed or not p.super_allowed:
		return
	if p.rings < C.SUPER_MIN_RINGS or not p.jumping or p.grounded or p.ysp < -C.SUPER_MAX_RISE_SPEED:
		return
	if p.hurt or p.dead or p.drowning or p.frozen or p.control_locked:
		return
	active = true
	transform_ticks = p.character.super_transform_ticks
	ring_ticks = C.SUPER_RING_TICKS
	# El escudo se conserva, pero su habilidad no sigue.
	if p.shield_move != 0:
		p.cancel_shield_move()
	transform_started.emit()


## Avanza la transformación. true si en este tick el jugador no se mueve.
func hold() -> bool:
	if transform_ticks == 0:
		return false
	transform_ticks -= 1
	if transform_ticks == 0:
		transform_finished.emit()
	return true


## Gasta un anillo por segundo; sin anillos vuelve a la normalidad.
func spend(p: Player) -> void:
	if not active:
		return
	ring_ticks -= 1
	if ring_ticks == 0:
		ring_ticks = C.SUPER_RING_TICKS
		p.rings = maxi(p.rings - 1, 0)
	if p.rings == 0:
		revert()


## Vuelve a la normalidad. Sin forma Super no hace nada.
func revert() -> void:
	if not active:
		return
	active = false
	transform_ticks = 0
	ring_ticks = 0
	reverted.emit()
