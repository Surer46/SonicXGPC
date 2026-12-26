extends Node2D
## Rayo del teletransportador de Hidden Palace: columna blanca de 32 px con
## bordes naranja y rojo y las puntas redondeadas. Solo dibuja el tramo que le
## piden; cuándo y cuánto se ve lo decide la sala.

const COLORS := {
	"r": Color8(224, 16, 0), "o": Color8(232, 148, 0),
	"l": Color8(196, 190, 216), "w": Color8(240, 240, 240),
}
## Mitad izquierda; la derecha es su reflejo. La punta va de fuera a dentro.
const BODY := "roolwwwwwwwwwwww"
const TIP := [
	"...........rrrrr",
	"......rrrrrooooo",
	"...rrroooooooooo",
	".rrooooooollllww",
	"rooolllwwwwwwwww",
]

var _top := 0
var _bottom := 0


## Tramo visible en píxeles, relativo al nodo (x = 0 es el centro del rayo).
func show_span(top: int, bottom: int) -> void:
	visible = bottom > top
	if top == _top and bottom == _bottom:
		return
	_top = top
	_bottom = bottom
	queue_redraw()


func _draw() -> void:
	# El extremo que toca el suelo (y = 0) es recto; los demás, redondeados.
	var floor_rows := TIP.size() if _bottom < 0 else 0
	var body_top := mini(_top + TIP.size(), _bottom)
	var body_bottom := maxi(_bottom - floor_rows, body_top)
	_draw_row(BODY, body_top, body_bottom - body_top)
	for i in TIP.size():
		if _top + i < body_top:
			_draw_row(TIP[i], _top + i, 1)
		if i < floor_rows and _bottom - 1 - i >= body_bottom:
			_draw_row(TIP[i], _bottom - 1 - i, 1)


func _draw_row(half: String, y: int, height: int) -> void:
	if height <= 0:
		return
	for i in half.length():
		if COLORS.has(half[i]):
			draw_rect(Rect2(i - half.length(), y, 1, height), COLORS[half[i]])
			draw_rect(Rect2(half.length() - 1 - i, y, 1, height), COLORS[half[i]])
