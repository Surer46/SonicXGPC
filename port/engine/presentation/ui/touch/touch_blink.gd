class_name TouchBlink
extends RefCounted
## Parpadeo de las piezas táctiles al tocarlas (A224): alternan entre su aspecto
## normal y el elegido y al acabar avisan para que se haga la acción.
##
## Lo avanza la vista con el delta de cada cuadro, así dura lo mismo a 60, 90 y
## 120 Hz. Las letras que acompañan a una pieza las repinta la vista (changed).
##
## El parpadeo solo cambia el aspecto (borde y color): ninguna posición de placa,
## letra o icono puede depender de lit_for() (A240).

const DURATION := 0.25
const FLASHES := 3
## Margen para que la suma de deltas no alargue un cuadro el parpadeo.
const EPSILON := 0.0001

var _pieces: Array = []
var _done := Callable()
var _changed := Callable()
var _clock := 0.0
var _running := false
var _lit := false


## done se llama una vez, al acabar; changed, cada vez que cambia el aspecto.
func start(pieces: Array, done: Callable, changed := Callable()) -> void:
	cancel()
	_pieces = pieces.duplicate()
	_done = done
	_changed = changed
	_clock = 0.0
	_running = true
	_set_lit(true)


func is_running() -> bool:
	return _running


## true mientras la pieza se enseña con su aspecto elegido por el parpadeo.
func lit_for(piece: TouchPiece) -> bool:
	return _running and _lit and _pieces.has(piece)


func advance(delta: float) -> void:
	if not _running:
		return
	_clock += delta
	if _clock < DURATION - EPSILON:
		var half := int((_clock + EPSILON) / (DURATION / (2 * FLASHES)))
		if (half % 2 == 0) != _lit:
			_set_lit(not _lit)
		return
	var done := _done
	cancel()
	done.call()


## Deja las piezas como estaban y no avisa.
func cancel() -> void:
	if not _running:
		return
	_running = false
	for piece: Variant in _pieces:
		if is_instance_valid(piece):
			(piece as TouchPiece).clear_blink()
	_pieces.clear()
	_done = Callable()
	_notify()


func _set_lit(value: bool) -> void:
	_lit = value
	for piece: Variant in _pieces:
		if is_instance_valid(piece):
			(piece as TouchPiece).set_blink(value)
	_notify()


func _notify() -> void:
	if _changed.is_valid():
		_changed.call()
