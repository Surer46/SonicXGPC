class_name BindingCapture
extends RefCounted
## Reasignación de un control (A77), común a las dos vistas de OPTIONS: espera una
## tecla o un botón para una casilla, se cancela con Esc, con un toque fuera de la
## celda o a los 8 s, y guarda la asignación.

## Se asignó una tecla o un botón: hay que guardar y aplicar.
signal rebound

const TIMEOUT_TICKS := 8 * 60
const COL_KEYBOARD := 0
const COL_GAMEPAD := 1

var capturing := false
var ticks := 0

var _slot := ""
var _column := COL_KEYBOARD


## RESET de la tabla del mando: las teclas guardadas no cambian.
static func reset_gamepad(settings: UserSettings) -> void:
	var keys := settings.key_bindings.duplicate()
	settings.reset_controls()
	settings.key_bindings = keys


func start(slot_id: String, column: int) -> void:
	_slot = slot_id
	_column = column
	capturing = true
	ticks = 0


func cancel() -> void:
	capturing = false
	ticks = 0


func step() -> void:
	if not capturing:
		return
	ticks += 1
	if ticks >= TIMEOUT_TICKS:
		cancel()


## cell: celda que espera en la vista (vacía si no se ve ninguna): tocar fuera
## cancela. Devuelve si el evento era de la captura.
func handle_input(event: InputEvent, settings: UserSettings, cell: Rect2) -> bool:
	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.pressed and touch.device != InputEvent.DEVICE_ID_EMULATION:
			_cancel_outside(touch.position, cell)
			return true
		return false

	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT and not UiInput.is_emulated_mouse(event):
			_cancel_outside(mb.position, cell)
			return true
		return false

	if event is InputEventKey:
		var k := event as InputEventKey
		# Un botón del aparato no se asigna: la captura sigue esperando.
		if not k.pressed or k.echo or UiInput.is_system_button(k):
			return false
		var code := int(k.physical_keycode if k.physical_keycode != KEY_NONE else k.keycode)
		if code == KEY_ESCAPE:
			cancel()
		elif _column == COL_KEYBOARD and code > 0 and settings.rebind_key(_slot, code):
			_finish()
		return true

	if event is InputEventJoypadButton:
		var jb := event as InputEventJoypadButton
		if not jb.pressed:
			return false
		if _column == COL_GAMEPAD and settings.rebind_joy(_slot, int(jb.button_index)):
			_finish()
		return true

	return false


func _cancel_outside(pos: Vector2, cell: Rect2) -> void:
	if not cell.has_point(pos):
		cancel()


func _finish() -> void:
	cancel()
	rebound.emit()
