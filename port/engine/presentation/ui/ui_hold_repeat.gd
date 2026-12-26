class_name UiHoldRepeat
extends RefCounted
## Repetición de izquierda o derecha mientras se mantiene pulsado (A342): tecla,
## mando, clic o toque. Mismo ritmo que la cruceta táctil de los menús.
##
## Quien la usa le pasa todos sus eventos con observe(), la arranca con start()
## al atender la pulsación y pregunta en cada tick con step().

var _event: InputEvent = null
var _delta := 0
var _ticks := 0
var _repeating := false


func start(delta: int, event: InputEvent) -> void:
	_event = event
	_delta = delta
	_ticks = 0
	_repeating = false


func stop() -> void:
	_event = null


## Soltar lo que la arrancó, o pulsar cualquier otra cosa, la termina.
func observe(event: InputEvent) -> void:
	if _event == null or event.is_echo():
		return
	if event.is_pressed() or _is_source(event):
		stop()


## Sentido del paso que toca en este tick, o 0.
func step() -> int:
	if _event == null:
		return 0
	_ticks += 1
	var wait := TouchLayout.MENU_REPEAT_INTERVAL_TICKS if _repeating \
			else TouchLayout.MENU_REPEAT_DELAY_TICKS
	if _ticks < wait:
		return 0
	_ticks = 0
	_repeating = true
	return _delta


func _is_source(event: InputEvent) -> bool:
	if _event is InputEventScreenTouch and event is InputEventScreenTouch:
		return (event as InputEventScreenTouch).index == (_event as InputEventScreenTouch).index
	return _event.is_match(event, false)
