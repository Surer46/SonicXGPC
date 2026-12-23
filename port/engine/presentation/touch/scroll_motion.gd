class_name ScrollMotion
extends RefCounted
## Desplazamiento vertical de una lista táctil con inercia y topes (A206).
##
## Resuelve la inercia y el retorno a los extremos de forma analítica por delta
## para mantener el mismo recorrido a cualquier frecuencia de fotogramas. Si el
## contenido cabe en la vista, la lista no se mueve.

## Resistencia aplicada al arrastrar más allá del principio o el final.
const EDGE_RESISTANCE := 0.35
## Tasa de rozamiento exponencial para la inercia libre (1/s).
const FRICTION_RATE := 6.0
## Velocidad máxima permitida al iniciar la inercia (px/s).
const MAX_VELOCITY_PX := 1600.0
## Velocidad mínima (px/s) bajo la cual la inercia se considera detenida.
const STOP_VELOCITY_PX := 4.0
## Tasa de convergencia (1/s) al regresar desde fuera de los límites.
const OVERSCROLL_SETTLE_RATE := 20.0
## Tasa de convergencia (1/s) al desplazar hacia una fila con reveal().
const REVEAL_SETTLE_RATE := 20.0
## Distancia (px) bajo la cual la posición se pega al destino o extremo.
const SNAP_DISTANCE_PX := 0.25

var _item_count := 0
var _item_height := 0.0
var _viewport_height := 0.0
var _position := 0.0
var _velocity := 0.0
var _dragging := false
var _drag_raw_position := 0.0
var _has_reveal_target := false
var _reveal_target := 0.0


## Configura filas, alto de cada fila y alto visible de la lista en píxeles.
func configure(item_count: int, item_height: float, viewport_height: float) -> void:
	_item_count = maxi(item_count, 0)
	_item_height = maxf(item_height, 0.0)
	_viewport_height = maxf(viewport_height, 0.0)
	var limit := max_scroll()
	if limit <= 0.0:
		_position = 0.0
		_velocity = 0.0
		_dragging = false
		_drag_raw_position = 0.0
		_has_reveal_target = false
		_reveal_target = 0.0
	else:
		_position = clampf(_position, 0.0, limit)
		_drag_raw_position = _position


## Desplazamiento vertical actual en píxeles (0 = inicio de la lista).
func position() -> float:
	return _position


## Velocidad vertical actual de inercia en píxeles por segundo.
func velocity() -> float:
	return _velocity


## Desplazamiento máximo válido en píxeles (0 si el contenido cabe).
func max_scroll() -> float:
	return maxf(0.0, float(_item_count) * _item_height - _viewport_height)


## Indica si el contenido supera el alto visible y puede desplazarse.
func can_scroll() -> bool:
	return max_scroll() > 0.0


## Indica si la lista está moviéndose por inercia, arrastre, reveal o rebote.
func is_moving() -> bool:
	var limit := max_scroll()
	return (
		_dragging
		or absf(_velocity) >= STOP_VELOCITY_PX
		or _has_reveal_target
		or _position < 0.0
		or _position > limit
	)


## Notifica un toque inicial. Si la lista se está moviendo, la detiene y
## devuelve true para que ese toque no elija ningún elemento.
func press() -> bool:
	var limit := max_scroll()
	var was_moving := (
		absf(_velocity) >= STOP_VELOCITY_PX
		or _has_reveal_target
		or _position < 0.0
		or _position > limit
	)
	_velocity = 0.0
	_has_reveal_target = false
	return was_moving


## Empieza a seguir el arrastre vertical del dedo.
func begin_drag() -> void:
	if not can_scroll():
		return
	_dragging = true
	_velocity = 0.0
	_has_reveal_target = false
	var limit := max_scroll()
	if _position < 0.0:
		_drag_raw_position = _position / EDGE_RESISTANCE
	elif _position > limit:
		_drag_raw_position = limit + (_position - limit) / EDGE_RESISTANCE
	else:
		_drag_raw_position = _position


## Aplica un desplazamiento vertical del dedo en píxeles (negativo = bajar lista).
func drag(delta_y_px: float) -> void:
	if not _dragging or not can_scroll():
		return
	_drag_raw_position -= delta_y_px
	var limit := max_scroll()
	if _drag_raw_position < 0.0:
		_position = _drag_raw_position * EDGE_RESISTANCE
	elif _drag_raw_position > limit:
		_position = limit + (_drag_raw_position - limit) * EDGE_RESISTANCE
	else:
		_position = _drag_raw_position


## Termina el arrastre e inicia la inercia o el retorno desde un extremo.
func end_drag(velocity_y_px_per_sec: float = 0.0) -> void:
	if not _dragging:
		return
	_dragging = false
	if not can_scroll():
		_position = 0.0
		_velocity = 0.0
		return
	var limit := max_scroll()
	if _position < 0.0 or _position > limit:
		_velocity = 0.0
		return
	var inertia := clampf(-velocity_y_px_per_sec, -MAX_VELOCITY_PX, MAX_VELOCITY_PX)
	_velocity = 0.0 if absf(inertia) < STOP_VELOCITY_PX else inertia


## Desplaza lo mínimo necesario para que la fila indicada quede completamente visible.
func reveal(index: int) -> void:
	if not can_scroll() or _item_count <= 0:
		return
	_dragging = false
	_velocity = 0.0
	var clamped_index := clampi(index, 0, _item_count - 1)
	var item_top := float(clamped_index) * _item_height
	var item_bottom := item_top + _item_height
	var current := clampf(_position, 0.0, max_scroll())
	if item_top < current:
		_reveal_target = item_top
		_has_reveal_target = true
	elif item_bottom > current + _viewport_height:
		_reveal_target = clampf(item_bottom - _viewport_height, 0.0, max_scroll())
		_has_reveal_target = true
	else:
		_has_reveal_target = false


## Avanza la inercia, el retorno de extremo o el desplazamiento de reveal().
## Devuelve true si la posición cambió.
func advance(delta: float) -> bool:
	if _dragging or delta <= 0.0:
		return false
	if not can_scroll():
		var had_offset := _position != 0.0
		_position = 0.0
		_velocity = 0.0
		_has_reveal_target = false
		return had_offset

	var before := _position
	var limit := max_scroll()

	if _has_reveal_target:
		var factor := 1.0 - exp(-REVEAL_SETTLE_RATE * delta)
		_position += (_reveal_target - _position) * factor
		if absf(_position - _reveal_target) < SNAP_DISTANCE_PX:
			_position = _reveal_target
			_has_reveal_target = false
		return _position != before

	if _position < 0.0:
		var factor := 1.0 - exp(-OVERSCROLL_SETTLE_RATE * delta)
		_position *= 1.0 - factor
		if absf(_position) < SNAP_DISTANCE_PX:
			_position = 0.0
		return _position != before

	if _position > limit:
		var factor := 1.0 - exp(-OVERSCROLL_SETTLE_RATE * delta)
		_position = limit + (_position - limit) * (1.0 - factor)
		if absf(_position - limit) < SNAP_DISTANCE_PX:
			_position = limit
		return _position != before

	if _velocity != 0.0:
		var decay := exp(-FRICTION_RATE * delta)
		var travel := _velocity * (1.0 - decay) / FRICTION_RATE
		_position += travel
		_velocity *= decay
		if _position <= 0.0:
			_position = 0.0
			_velocity = 0.0
		elif _position >= limit:
			_position = limit
			_velocity = 0.0
		elif absf(_velocity) < STOP_VELOCITY_PX:
			_velocity = 0.0

	return _position != before
