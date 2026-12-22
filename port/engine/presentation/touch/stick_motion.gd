class_name StickMotion
extends RefCounted
## Suavizado de la perilla de la palanca táctil (A194).
##
## Separa el destino (lo que manda la lógica de la palanca) de la posición
## dibujada: cada fotograma la perilla recorre el 25 % de lo que le falta, como
## en los ports móviles de Sonic 1 y 2 (2013). El factor se corrige por delta
## para que el recorrido sea el mismo a 60, 90 y 120 Hz.
##
## Es solo dibujo: las direcciones se envían al instante desde la lógica de la
## palanca, sin esperar a que la perilla llegue.

var _target := Vector2.ZERO
var _drawn := Vector2.ZERO


## Destino actual de la perilla.
func target() -> Vector2:
	return _target


## Posición dibujada, con decimales; se redondea solo al dibujar.
func drawn() -> Vector2:
	return _drawn


func set_target(value: Vector2) -> void:
	_target = value


## Destino y dibujo al centro, sin animación pendiente.
func reset() -> void:
	_target = Vector2.ZERO
	_drawn = Vector2.ZERO


## Lleva el dibujo al destino de golpe (cambio de disposición, pausa...).
func snap() -> void:
	_drawn = _target


## Fracción de la distancia restante recorrida en un delta dado, normalizada a
## los 60 fotogramas por segundo de referencia.
static func follow_factor(delta: float) -> float:
	return 1.0 - pow(1.0 - TouchLayout.STICK_FOLLOW_PER_FRAME, maxf(delta, 0.0) * 60.0)


## Avanza la perilla dibujada hacia el destino. Devuelve true si cambió de
## posición en este paso (sigue animando o acaba de pegarse al destino).
func advance(delta: float) -> bool:
	if _drawn == _target:
		return false
	var before := _drawn
	if delta > 0.0:
		_drawn += (_target - _drawn) * follow_factor(delta)
	if _drawn.distance_to(_target) < TouchLayout.STICK_SNAP_DISTANCE:
		_drawn = _target
	return _drawn != before
