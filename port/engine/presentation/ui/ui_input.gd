class_name UiInput
extends RefCounted
## Utilidades comunes de entrada para menús (A77).
##
## Centraliza el filtrado de eventos de ratón emulados desde toques y la
## lectura de navegación de menús. Flechas, Enter y Esc funcionan siempre
## aunque el usuario haya reasignado todas las acciones del juego.


static func is_emulated_mouse(event: InputEvent) -> bool:
	return event is InputEventMouse and event.device == InputEvent.DEVICE_ID_EMULATION


static func _is_key_pressed(event: InputEvent, key: Key) -> bool:
	if not (event is InputEventKey):
		return false
	var k := event as InputEventKey
	if not k.pressed or k.echo:
		return false
	return k.physical_keycode == key or k.keycode == key


static func _is_joy_pressed(event: InputEvent, btn: JoyButton) -> bool:
	if not (event is InputEventJoypadButton):
		return false
	var jb := event as InputEventJoypadButton
	return jb.pressed and jb.button_index == btn


static func is_up(event: InputEvent) -> bool:
	return (
		_is_key_pressed(event, KEY_UP)
		or _is_joy_pressed(event, JOY_BUTTON_DPAD_UP)
		or event.is_action_pressed("move_up", false)
	)


static func is_down(event: InputEvent) -> bool:
	return (
		_is_key_pressed(event, KEY_DOWN)
		or _is_joy_pressed(event, JOY_BUTTON_DPAD_DOWN)
		or event.is_action_pressed("move_down", false)
	)


static func is_left(event: InputEvent) -> bool:
	return (
		_is_key_pressed(event, KEY_LEFT)
		or _is_joy_pressed(event, JOY_BUTTON_DPAD_LEFT)
		or event.is_action_pressed("move_left", false)
	)


static func is_right(event: InputEvent) -> bool:
	return (
		_is_key_pressed(event, KEY_RIGHT)
		or _is_joy_pressed(event, JOY_BUTTON_DPAD_RIGHT)
		or event.is_action_pressed("move_right", false)
	)


static func is_back(event: InputEvent) -> bool:
	return (
		_is_key_pressed(event, KEY_ESCAPE)
		or _is_joy_pressed(event, JOY_BUTTON_B)
		or event.is_action_pressed("menu_back", false)
	)


static func is_accept(event: InputEvent) -> bool:
	if is_back(event):
		return false
	return (
		_is_key_pressed(event, KEY_ENTER)
		or _is_key_pressed(event, KEY_KP_ENTER)
		or _is_joy_pressed(event, JOY_BUTTON_A)
		or event.is_action_pressed("menu_accept", false)
		or event.is_action_pressed("jump", false)
	)


static func is_tab_prev(event: InputEvent) -> bool:
	return _is_joy_pressed(event, JOY_BUTTON_LEFT_SHOULDER)


static func is_tab_next(event: InputEvent) -> bool:
	return _is_joy_pressed(event, JOY_BUTTON_RIGHT_SHOULDER)


static func is_char_prev(event: InputEvent) -> bool:
	return _is_key_pressed(event, KEY_Q) or _is_joy_pressed(event, JOY_BUTTON_LEFT_SHOULDER)


static func is_char_next(event: InputEvent) -> bool:
	return _is_key_pressed(event, KEY_E) or _is_joy_pressed(event, JOY_BUTTON_RIGHT_SHOULDER)
