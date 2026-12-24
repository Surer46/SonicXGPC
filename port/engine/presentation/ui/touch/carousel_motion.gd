class_name CarouselMotion
extends RefCounted
## Movimiento continuo de un carrusel de elementos en píxeles de la vista (A206).
##
## No da la vuelta en los extremos: ofrece resistencia al arrastrar fuera del
## rango y regresa suavemente. El avance hacia el elemento destino usa caída
## exponencial por delta para llegar en unos 0,2 s sin pasarse y con el mismo
## recorrido a cualquier frecuencia de fotogramas.

## Velocidad horizontal mínima (px/s) para considerar un lanzamiento rápido.
const FLICK_VELOCITY_PX := 200.0
## Factor de resistencia al arrastrar más allá del primer o último elemento.
const EDGE_RESISTANCE := 0.35
## Tasa de convergencia exponencial (1/s): exp(-20 * 0.2) ~= 1.8 % restante.
const SETTLE_RATE := 20.0
## Distancia (px) bajo la cual la posición se pega exactamente al destino.
const SNAP_DISTANCE_PX := 0.25
## A esta distancia del centro, en elementos, deja de dibujarse.
const VISIBLE_DISTANCE := 1.5

var _count := 0
var _spacing := 1.0
var _position := 0.0
var _target_index := 0
var _dragging := false
var _drag_raw_position := 0.0
var _drag_start_index := 0


## Configura la cantidad de elementos y la separación en píxeles entre centros.
func configure(count: int, spacing: float, initial_index: int = 0) -> void:
	_count = maxi(count, 0)
	_spacing = maxf(spacing, 1.0)
	_dragging = false
	if _count <= 0:
		_target_index = 0
		_position = 0.0
		_drag_raw_position = 0.0
		_drag_start_index = 0
		return
	_target_index = clampi(initial_index, 0, _count - 1)
	_position = float(_target_index) * _spacing
	_drag_raw_position = _position
	_drag_start_index = _target_index


## Cantidad de elementos configurados.
func count() -> int:
	return _count


## Separación en píxeles entre elementos contiguos.
func spacing() -> float:
	return _spacing


## Posición continua actual en píxeles (0 para el índice 0).
func position() -> float:
	return _position


## Posición continua expresada en unidades de índice.
func position_index() -> float:
	if _spacing <= 0.0:
		return 0.0
	return _position / _spacing


## Índice del elemento destino actual.
func target_index() -> int:
	return _target_index


## Posición máxima válida en píxeles.
func max_position() -> float:
	if _count <= 1:
		return 0.0
	return float(_count - 1) * _spacing


## Indica si el carrusel está en reposo exacto en su destino y sin arrastre.
func is_settled() -> bool:
	if _dragging:
		return false
	return absf(_position - _target_position()) <= 0.0


## Hueco del elemento `index` respecto al centro, sobre la onda de la cinta: el
## vecino izquierdo baja `left_drop` px y el derecho `right_drop`.
func wave_offset(index: int, spacing_px: float, left_drop: float, right_drop: float) -> Vector2:
	var t := float(index) - position_index()
	var drop := minf(-t, 1.0) * left_drop if t < 0.0 else minf(t, 1.0) * right_drop
	return Vector2(t * spacing_px, drop)


## Si el elemento está lo bastante cerca del centro para dibujarse.
func is_in_view(index: int) -> bool:
	return absf(float(index) - position_index()) < VISIBLE_DISTANCE


## Cercanía al centro para un elemento dado: 1.0 centrado, 0.0 a >= 1 espacio.
func proximity(index: int) -> float:
	if _count <= 0 or index < 0 or index >= _count:
		return 0.0
	var dist := absf(_position - float(index) * _spacing)
	return clampf(1.0 - dist / _spacing, 0.0, 1.0)


## Empieza a seguir el arrastre del dedo.
func begin_drag() -> void:
	if _count <= 0:
		return
	_dragging = true
	var limit := max_position()
	if _position < 0.0:
		_drag_raw_position = _position / EDGE_RESISTANCE
	elif _position > limit:
		_drag_raw_position = limit + (_position - limit) / EDGE_RESISTANCE
	else:
		_drag_raw_position = _position
	_drag_start_index = _nearest_index(_position)


## Aplica un desplazamiento horizontal del dedo en píxeles (negativo = avanzar).
func drag(delta_x_px: float) -> void:
	if not _dragging or _count <= 0:
		return
	_drag_raw_position -= delta_x_px
	var limit := max_position()
	if _drag_raw_position < 0.0:
		_position = _drag_raw_position * EDGE_RESISTANCE
	elif _drag_raw_position > limit:
		_position = limit + (_drag_raw_position - limit) * EDGE_RESISTANCE
	else:
		_position = _drag_raw_position


## Termina el arrastre y fija el elemento destino (con a lo sumo +1/-1 por gesto).
func end_drag(velocity_x_px_per_sec: float = 0.0) -> void:
	if not _dragging:
		return
	_dragging = false
	if _count <= 1:
		_target_index = 0
		return
	var target := _nearest_index(_position)
	if absf(velocity_x_px_per_sec) >= FLICK_VELOCITY_PX:
		var dir := 1 if velocity_x_px_per_sec < 0.0 else -1
		var flick_target := _drag_start_index + dir
		if (dir > 0 and target < flick_target) or (dir < 0 and target > flick_target):
			target = flick_target
	_target_index = clampi(target, 0, _count - 1)


## Cancela el arrastre actual y vuelve al destino más cercano sin lanzamiento.
func cancel_drag() -> void:
	end_drag(0.0)


## Fija el destino al índice indicado, acotado a los extremos.
func go_to(index: int) -> void:
	if _count <= 0:
		_target_index = 0
		return
	_dragging = false
	_target_index = clampi(index, 0, _count - 1)


## Avanza al siguiente elemento (sin dar la vuelta en el extremo).
func next() -> void:
	go_to(_target_index + 1)


## Retrocede al elemento anterior (sin dar la vuelta en el extremo).
func prev() -> void:
	go_to(_target_index - 1)


## Avanza la animación hacia el destino. Devuelve true si cambió la posición.
func advance(delta: float) -> bool:
	if _dragging or _count <= 0:
		return false
	var target_pos := _target_position()
	if _position == target_pos:
		return false
	var before := _position
	if delta > 0.0:
		var factor := 1.0 - exp(-SETTLE_RATE * delta)
		_position += (target_pos - _position) * factor
	if absf(_position - target_pos) < SNAP_DISTANCE_PX:
		_position = target_pos
	return _position != before


func _target_position() -> float:
	if _count <= 0:
		return 0.0
	return float(_target_index) * _spacing


func _nearest_index(pos: float) -> int:
	if _count <= 1:
		return 0
	var clamped := clampf(pos, 0.0, max_position())
	return clampi(roundi(clamped / _spacing), 0, _count - 1)
