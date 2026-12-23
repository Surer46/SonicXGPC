class_name StickMotion
extends RefCounted
## Movimiento dibujado de la perilla de la palanca táctil (A194, A223).
##
## Separa el destino (lo que manda la lógica de la palanca) de la posición
## dibujada, y es la única regla de cómo llega una a la otra:
## - FREE: cada fotograma la perilla recorre el 25 % de lo que le falta, como en
##   los ports móviles de Sonic 1 y 2 (2013). El factor se corrige por delta para
##   que el recorrido sea el mismo a 60, 90 y 120 Hz.
## - DIRECTIONAL: la perilla salta a su sitio al instante; nunca se dibuja un
##   ángulo ni una distancia intermedios.
##
## Es solo dibujo: las direcciones se envían al instante desde la lógica de la
## palanca, sin esperar a que la perilla llegue.

var _target := Vector2.ZERO
var _drawn := Vector2.ZERO
## Sitio de la perilla en cada modo para la posición actual del dedo, para poder
## cambiar de modo con la palanca pulsada sin recalcular las direcciones.
var _free := Vector2.ZERO
var _snapped := Vector2.ZERO
var _directional := false


## Sitio de la perilla en la dirección `sector` de `sectors` (0 = derecha, en
## sentido horario); el centro si no hay dirección (sector negativo).
static func snapped_offset(sector: int, sectors: int) -> Vector2:
	if sector < 0:
		return Vector2.ZERO
	return Vector2.from_angle(float(sector) * TAU / float(sectors)) * TouchLayout.STICK_MAX_TRAVEL


## Destino actual de la perilla.
func target() -> Vector2:
	return _target


## Posición dibujada, con decimales; se redondea solo al dibujar.
func drawn() -> Vector2:
	return _drawn


## Nueva posición del dedo: `free` es el sitio en FREE y `snapped` en DIRECTIONAL.
func aim(free: Vector2, snapped: Vector2, directional: bool) -> void:
	_free = free
	_snapped = snapped
	_directional = directional
	_retarget()


## El dedo se levantó: la perilla vuelve al centro según el modo actual.
func release() -> void:
	aim(Vector2.ZERO, Vector2.ZERO, _directional)


## Cambió la disposición o los ajustes. Con un modo nuevo, la perilla pasa al
## momento a su sitio en ese modo; si no, al centro. Nunca queda animación.
func relayout(directional: bool) -> void:
	if directional == _directional:
		reset()
		return
	_directional = directional
	_retarget()
	_drawn = _target


## Destino y dibujo al centro, sin animación pendiente.
func reset() -> void:
	_free = Vector2.ZERO
	_snapped = Vector2.ZERO
	_target = Vector2.ZERO
	_drawn = Vector2.ZERO


func _retarget() -> void:
	_target = _snapped if _directional else _free
	if _directional:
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
