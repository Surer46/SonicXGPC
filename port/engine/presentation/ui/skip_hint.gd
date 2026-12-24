class_name SkipHint
extends Node2D
## Aviso SKIP de las cinemáticas (A249): parpadea en ventanas de 32 ticks y se
## adapta al táctil. No nombra zonas ni cinemáticas: recibe los ticks de inicio
## y fin de su ventana visible.

const BLINK_TICKS := 32
const SKIP_LABEL := "SKIP"

var _show_tick: int = 0
var _hide_tick: int = 0
var _view_size: Vector2i = UiStyle.MENU_VIEW_WIDE
var _hints: UiInputHints = null


func _init() -> void:
	_hints = UiInputHints.new()
	_hints.name = "InputHints"
	_hints.set_accept_only(SKIP_LABEL)
	add_child(_hints)
	visible = false
	_hints.visible = false


## Fija la ventana [show_tick, hide_tick) en ticks de 60 Hz.
func setup(show_tick: int, hide_tick: int) -> void:
	_show_tick = show_tick
	_hide_tick = hide_tick
	_set_shown(false)


func layout(view_size: Vector2i) -> void:
	_view_size = view_size
	if _hints != null:
		_hints.layout(view_size)


## Decide si se ve en este tick: visible los primeros 32 ticks de cada racha de
## 64, empezando visible en show_tick.
func step(tick: int) -> void:
	var elapsed := tick - _show_tick
	@warning_ignore("integer_division")
	var shown := elapsed >= 0 and tick < _hide_tick \
			and (elapsed / BLINK_TICKS) % 2 == 0
	_set_shown(shown)


## Anota la entrada para elegir entre teclado, mando y TOUCH en móvil.
func observe_input(event: InputEvent) -> bool:
	if event == null or UiInput.is_system_button(event) or UiInput.is_emulated_mouse(event):
		return false
	var touch_changed := TouchAvailability.observe_input(event)
	var hints_changed := UiInputHints.observe_input(event)
	if touch_changed or hints_changed:
		_hints.layout(_view_size)
		return true
	return false


func input_hints() -> UiInputHints:
	return _hints


func _set_shown(shown: bool) -> void:
	visible = shown
	if _hints != null:
		_hints.visible = shown
