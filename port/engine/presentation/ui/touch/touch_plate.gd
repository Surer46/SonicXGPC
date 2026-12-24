class_name TouchPlate
extends TouchPiece
## Placa inclinada de cualquier ancho múltiplo de 4 (A207).
##
## position es la esquina superior izquierda. El texto lo pone la pantalla.

enum State { NORMAL, SELECTED, RED, LOCKED }

const MIN_WIDTH := 32
const LOCKED_MODULATE := Color(0.55, 0.55, 0.55)
## Segundos entre dos pasadas del reflejo y lo que tarda cada una.
const GLINT_PERIOD := 3.0
const GLINT_TIME := 0.6
## Margen derecho que el reflejo no pisa (corte y borde de la placa).
const GLINT_RIGHT := 25
## Primera columna donde puede empezar un texto sin rozar la franja a cuadros de
## la placa elegida, y margen derecho que respeta.
const LABEL_MIN_LEFT := 19
const LABEL_MIN_RIGHT := 6

var _width := MIN_WIDTH
var _height := 34
var _state := State.NORMAL
var _clock := 0.0


## El ancho se ajusta al múltiplo de 4 más cercano y el alto a uno disponible.
func set_size(width: int, height: int) -> void:
	_width = maxi(MIN_WIDTH, roundi(width / 4.0) * 4)
	_height = TouchAssets.nearest(height, TouchAssets.sizes_of("placa_reflejo_", ""))
	queue_redraw()


func set_state(value: State) -> void:
	if _state == value:
		return
	_state = value
	_clock = 0.0
	queue_redraw()


func state() -> State:
	return _state


func logical_rect() -> Rect2:
	return Rect2(0, 0, _width, _height)


## Columna del centro de un texto: el de la placa, o lo justo a la derecha para
## librar la franja. No depende del estado: el texto no se mueve al elegirla.
static func label_center_x(plate_width: int, text_width: int) -> int:
	@warning_ignore("integer_division")
	return maxi(plate_width / 2, LABEL_MIN_LEFT + text_width / 2)


## Columna izquierda del reflejo, o -1 si ahora no se ve.
func glint_x() -> int:
	if _state != State.SELECTED or _pressed:
		return -1
	var t := _clock - (GLINT_PERIOD - GLINT_TIME)
	if t < 0.0:
		return -1
	return roundi((_width - GLINT_RIGHT) * minf(1.0, t / GLINT_TIME))


func advance(delta: float) -> void:
	if _state != State.SELECTED:
		return
	var before := glint_x()
	_clock = fmod(_clock + delta, GLINT_PERIOD)
	if glint_x() != before:
		queue_redraw()


func _piece_state() -> String:
	if _state == State.LOCKED:
		return "normal"
	# La roja no tiene pieza elegida: parpadea con la pulsada.
	if _state == State.RED:
		return "pulsada" if shows_chosen(_pressed) else "roja"
	if _pressed:
		return "pulsada"
	return "elegida" if shows_chosen(_state == State.SELECTED) else "normal"


func blits() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var base := "placa_%d_%s_" % [_height, _piece_state()]
	var mod := LOCKED_MODULATE if _state == State.LOCKED else Color.WHITE
	# Anchos lógicos de los tres trozos: {izq, centro, der}.
	var parts := TouchAssets.plate_parts()
	var right := int(parts["der"])
	add_piece(out, base + "izq", Vector2.ZERO, mod)
	for x in range(int(parts["izq"]), _width - right, int(parts["centro"])):
		add_piece(out, base + "centro", Vector2(x, 0), mod)
	add_piece(out, base + "der", Vector2(_width - right, 0), mod)
	var gx := glint_x()
	if gx >= 0:
		add_piece(out, "placa_reflejo_%d" % _height, Vector2(gx, 0))
	return out
