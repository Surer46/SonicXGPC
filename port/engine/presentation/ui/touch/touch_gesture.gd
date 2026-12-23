class_name TouchGesture
extends RefCounted
## Reconocimiento de gestos táctiles de un solo dedo (A206).
##
## Distingue toque de arrastre con un umbral en píxeles de la vista del juego,
## ignora dedos adicionales y eventos emulados, y calcula la velocidad de
## liberación usando una ventana móvil de tiempo. No lee entradas globales ni
## depende de nodos ni de autoloads.

signal pressed(pos: Vector2)
signal tapped(pos: Vector2)
signal drag_started(pos: Vector2)
signal dragged(delta: Vector2)
signal drag_ended(velocity: Vector2)
signal cancelled()

## Distancia mínima desde el punto inicial para pasar de toque a arrastre.
const DRAG_THRESHOLD_PX := 8.0
## Ventana reciente de tiempo usada para medir la velocidad al soltar.
const VELOCITY_WINDOW_SEC := 0.08
## Lapso mínimo entre la muestra más antigua y la más reciente para evitar picos.
const MIN_VELOCITY_SPAN_SEC := 0.001

var _active := false
var _finger_index := -1
var _start_pos := Vector2.ZERO
var _last_pos := Vector2.ZERO
var _dragging := false
var _elapsed := 0.0
var _samples: Array[Dictionary] = []


## Indica si hay un dedo siendo seguido actualmente.
func is_active() -> bool:
	return _active


## Indica si el gesto actual ya cruzó el umbral y se trata como arrastre.
func is_dragging() -> bool:
	return _dragging


## Índice del dedo seguido actualmente, o -1 si no hay ninguno.
func active_finger_index() -> int:
	return _finger_index


## Avanza el reloj interno en segundos para medir la ventana de velocidad.
func advance(delta: float) -> void:
	if delta > 0.0:
		_elapsed += delta
		_prune_samples()


## Procesa un evento táctil. Devuelve true si pertenece al gesto seguido.
func handle_event(event: InputEvent) -> bool:
	if not TouchAvailability.is_real_touch_event(event):
		return false
	if event is InputEventScreenTouch:
		return _handle_touch(event as InputEventScreenTouch)
	if event is InputEventScreenDrag:
		return _handle_drag(event as InputEventScreenDrag)
	return false


## Cancela el gesto en curso (por ejemplo al pausar o perder foco) sin emitir toque.
func cancel() -> void:
	if not _active:
		return
	_reset_state()
	cancelled.emit()


func _handle_touch(ev: InputEventScreenTouch) -> bool:
	if ev.pressed:
		if _active:
			return false
		_active = true
		_finger_index = ev.index
		_start_pos = ev.position
		_last_pos = ev.position
		_dragging = false
		_samples.clear()
		_record_sample(ev.position)
		pressed.emit(ev.position)
		return true

	if not _active or ev.index != _finger_index:
		return false

	if ev.canceled:
		_reset_state()
		cancelled.emit()
		return true

	_record_sample(ev.position)
	if _dragging:
		var step := ev.position - _last_pos
		_last_pos = ev.position
		if step != Vector2.ZERO:
			dragged.emit(step)
		var velocity := _compute_velocity()
		_reset_state()
		drag_ended.emit(velocity)
	else:
		_reset_state()
		tapped.emit(ev.position)
	return true


func _handle_drag(ev: InputEventScreenDrag) -> bool:
	if not _active or ev.index != _finger_index:
		return false

	_record_sample(ev.position)
	if not _dragging:
		if _start_pos.distance_to(ev.position) < DRAG_THRESHOLD_PX:
			return true
		_dragging = true
		drag_started.emit(ev.position)

	var step := ev.position - _last_pos
	_last_pos = ev.position
	if step != Vector2.ZERO:
		dragged.emit(step)
	return true


func _record_sample(pos: Vector2) -> void:
	_samples.append({"time": _elapsed, "pos": pos})
	_prune_samples()


func _prune_samples() -> void:
	var cutoff := _elapsed - VELOCITY_WINDOW_SEC
	while _samples.size() > 1 and float(_samples[0]["time"]) < cutoff:
		_samples.remove_at(0)


func _compute_velocity() -> Vector2:
	_prune_samples()
	if _samples.size() < 2:
		return Vector2.ZERO
	var first := _samples[0]
	var last := _samples[_samples.size() - 1]
	var dt := float(last["time"]) - float(first["time"])
	if dt < MIN_VELOCITY_SPAN_SEC:
		return Vector2.ZERO
	var first_pos: Vector2 = first["pos"]
	var last_pos: Vector2 = last["pos"]
	return (last_pos - first_pos) / dt


func _reset_state() -> void:
	_active = false
	_finger_index = -1
	_start_pos = Vector2.ZERO
	_last_pos = Vector2.ZERO
	_dragging = false
	_samples.clear()
