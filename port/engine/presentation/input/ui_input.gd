class_name UiInput
extends RefCounted
## Utilidades comunes de entrada para menús (A77).
##
## Centraliza el filtrado de eventos de ratón emulados desde toques y la
## lectura de navegación de menús. Flechas, Enter y Esc funcionan siempre
## aunque el usuario haya reasignado todas las acciones del juego.


static func is_emulated_mouse(event: InputEvent) -> bool:
	return event is InputEventMouse and event.device == InputEvent.DEVICE_ID_EMULATION


## Teclas que Android (o un teclado) entrega como InputEventKey pero son del
## aparato: no cuentan como uso de un teclado de juego (A219).
const SYSTEM_KEYS: Array[Key] = [
	KEY_VOLUMEDOWN, KEY_VOLUMEMUTE, KEY_VOLUMEUP,
	KEY_MEDIAPLAY, KEY_MEDIASTOP, KEY_MEDIAPREVIOUS, KEY_MEDIANEXT, KEY_MEDIARECORD,
	KEY_STANDBY, KEY_BACK, KEY_FORWARD, KEY_HOMEPAGE, KEY_SEARCH, KEY_REFRESH,
	KEY_STOP, KEY_FAVORITES, KEY_OPENURL, KEY_MENU, KEY_HYPER,
	KEY_LAUNCHMAIL, KEY_LAUNCHMEDIA,
	KEY_LAUNCH0, KEY_LAUNCH1, KEY_LAUNCH2, KEY_LAUNCH3, KEY_LAUNCH4,
	KEY_LAUNCH5, KEY_LAUNCH6, KEY_LAUNCH7, KEY_LAUNCH8, KEY_LAUNCH9,
	KEY_LAUNCHA, KEY_LAUNCHB, KEY_LAUNCHC, KEY_LAUNCHD, KEY_LAUNCHE, KEY_LAUNCHF,
]


## Volumen, multimedia, encendido y similares. El que llama no consume el
## evento, para que el teléfono siga atendiéndolo.
static func is_system_button(event: InputEvent) -> bool:
	if not (event is InputEventKey):
		return false
	var k := event as InputEventKey
	if k.keycode in SYSTEM_KEYS or k.physical_keycode in SYSTEM_KEYS:
		return true
	# Encendido, huella y gestos pueden llegar sin código reconocible.
	var no_code := [KEY_NONE, KEY_UNKNOWN]
	return k.keycode in no_code and k.physical_keycode in no_code and k.unicode == 0


## La tecla acaba de pulsarse (sin repetición).
static func is_key_pressed(event: InputEvent, key: Key) -> bool:
	if not (event is InputEventKey):
		return false
	var k := event as InputEventKey
	if not k.pressed or k.echo:
		return false
	return k.physical_keycode == key or k.keycode == key


## El botón del mando acaba de pulsarse.
static func is_joy_pressed(event: InputEvent, btn: JoyButton) -> bool:
	if not (event is InputEventJoypadButton):
		return false
	var jb := event as InputEventJoypadButton
	return jb.pressed and jb.button_index == btn


static func is_up(event: InputEvent) -> bool:
	return (
		is_key_pressed(event, KEY_UP)
		or is_joy_pressed(event, JOY_BUTTON_DPAD_UP)
		or event.is_action_pressed("move_up", false)
	)


static func is_down(event: InputEvent) -> bool:
	return (
		is_key_pressed(event, KEY_DOWN)
		or is_joy_pressed(event, JOY_BUTTON_DPAD_DOWN)
		or event.is_action_pressed("move_down", false)
	)


static func is_left(event: InputEvent) -> bool:
	return (
		is_key_pressed(event, KEY_LEFT)
		or is_joy_pressed(event, JOY_BUTTON_DPAD_LEFT)
		or event.is_action_pressed("move_left", false)
	)


static func is_right(event: InputEvent) -> bool:
	return (
		is_key_pressed(event, KEY_RIGHT)
		or is_joy_pressed(event, JOY_BUTTON_DPAD_RIGHT)
		or event.is_action_pressed("move_right", false)
	)


static func is_back(event: InputEvent) -> bool:
	return (
		is_key_pressed(event, KEY_ESCAPE)
		or is_joy_pressed(event, JOY_BUTTON_B)
		or event.is_action_pressed("menu_back", false)
	)


static func is_accept(event: InputEvent) -> bool:
	if is_back(event):
		return false
	return (
		is_key_pressed(event, KEY_ENTER)
		or is_key_pressed(event, KEY_KP_ENTER)
		or is_joy_pressed(event, JOY_BUTTON_A)
		or event.is_action_pressed("menu_accept", false)
		or event.is_action_pressed("jump", false)
	)


static func is_tab_prev(event: InputEvent) -> bool:
	return is_joy_pressed(event, JOY_BUTTON_LEFT_SHOULDER)


static func is_tab_next(event: InputEvent) -> bool:
	return is_joy_pressed(event, JOY_BUTTON_RIGHT_SHOULDER)


static func is_char_prev(event: InputEvent) -> bool:
	return is_key_pressed(event, KEY_Q) or is_joy_pressed(event, JOY_BUTTON_LEFT_SHOULDER)


static func is_char_next(event: InputEvent) -> bool:
	return is_key_pressed(event, KEY_E) or is_joy_pressed(event, JOY_BUTTON_RIGHT_SHOULDER)


static func is_start(event: InputEvent) -> bool:
	return is_joy_pressed(event, JOY_BUTTON_START)


## Posición del toque o del clic izquierdo que empieza en el evento, o null.
static func pointer_press(event: InputEvent) -> Variant:
	if is_emulated_mouse(event):
		return null
	if event is InputEventScreenTouch and (event as InputEventScreenTouch).pressed:
		return (event as InputEventScreenTouch).position
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			return mb.position
	return null
