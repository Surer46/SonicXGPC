class_name TouchSwitch
extends TouchPiece
## Interruptor ON/OFF con la perilla que se desliza (A207).
##
## position es la esquina superior izquierda de la pista.

const KNOB_RADIUS := 10
const KNOB_Y := 9
## Centro de la perilla en los extremos, medido desde su borde de la pista.
const KNOB_INSET := 10
## Segundos que tarda la perilla en cruzar la pista.
const SLIDE_TIME := 0.12
const ON_LABEL_X := 20
const OFF_LABEL_X := 36
const LABEL_Y := 7

var _on := false
var _slide := 0.0
var _label: UiText = null


func _init() -> void:
	super()
	_label = UiText.new()
	_label.align = UiText.Align.CENTER
	add_child(_label)
	_update_label()


## Con instant la perilla salta a su sitio (al abrir una pantalla).
func set_on(value: bool, instant := false) -> void:
	_on = value
	if instant:
		_slide = 1.0 if _on else 0.0
	_update_label()
	queue_redraw()


func is_on() -> bool:
	return _on


func advance(delta: float) -> void:
	var target := 1.0 if _on else 0.0
	if _slide == target:
		return
	_slide = move_toward(_slide, target, delta / SLIDE_TIME)
	queue_redraw()


func knob_x() -> int:
	var width := int(TouchAssets.size("interruptor_apagado").x)
	# El extremo derecho es simétrico: ancho - 1 - KNOB_INSET.
	return roundi(lerpf(KNOB_INSET, width - 1 - KNOB_INSET, _slide))


func logical_rect() -> Rect2:
	return Rect2(Vector2.ZERO, TouchAssets.size("interruptor_apagado"))


func blits() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	add_piece(out, "interruptor_encendido" if _on else "interruptor_apagado", Vector2.ZERO)
	var suffix := "pulsado" if _pressed else "normal"
	add_piece(out, "boton_%d_%s" % [KNOB_RADIUS, suffix], Vector2(knob_x(), KNOB_Y))
	return out


func _update_label() -> void:
	_label.text = "ON" if _on else "OFF"
	_label.selected = _on
	_label.position = Vector2(ON_LABEL_X if _on else OFF_LABEL_X, LABEL_Y)
