class_name TouchAvailability
extends RefCounted
## Único lugar que decide si hay pantalla táctil disponible y si los controles
## táctiles deben mostrarse en pantalla (A78).
##
## Reglas:
## - En móvil: siempre disponible y visible.
## - En PC: disponible si DisplayServer.is_touchscreen_available() o si llega un
##   InputEventScreenTouch real (no emulado con el ratón).
## - En PC con táctil: los controles aparecen con el primer toque real y se
##   ocultan al usar teclado o mando.
## - En los menús, use_touch_view() dice si toca la vista táctil: lo último
##   usado manda, también en móvil (A219).
## - Los botones del aparato (UiInput.is_system_button) no cuentan.
## - Si hay mando (has_gamepad) se decide solo aquí. En móvil no basta con que
##   el sistema declare un joypad (Android llama así a dispositivos internos como
##   el lector de huellas): tiene que seguir conectado y haber mandado una entrada
##   de mando desde que se abrió el juego (A242).
## - Ajuste INTERFACE (A221): solo en móvil y con un mando que cuente, TOUCH o
##   CLASSIC imponen la vista; si no, rige AUTO (lo anterior).
## - Las pruebas pueden forzar plataforma/disponibilidad y restaurarla al salir.

const JOY_AXIS_HIDE_THRESHOLD := 0.5

## Sobrescrituras para pruebas (bool o null para usar la detección real).
static var force_mobile: Variant = null
static var force_touchscreen: Variant = null
static var force_gamepad: Variant = null
## Dispositivos conectados (Array de int) en lugar de los de Input.
static var force_joypads: Variant = null

## Dispositivos que han mandado una entrada de mando y siguen conectados.
static var _used_joypads: Dictionary = {}
static var _real_touch_seen: bool = false
static var _touch_active_on_pc: bool = false
## Lo último usado fue mando o teclado.
static var _buttons_in_use: bool = false
## Igual, pero forget_buttons() no lo olvida: decide si se ve el cursor.
static var _pad_in_hand: bool = false


static func reset_runtime_state() -> void:
	_buttons_in_use = false
	_pad_in_hand = false
	force_gamepad = null
	force_joypads = null
	_used_joypads.clear()
	force_mobile = null
	force_touchscreen = null
	_real_touch_seen = false
	_touch_active_on_pc = false


static func is_mobile() -> bool:
	if typeof(force_mobile) == TYPE_BOOL:
		return bool(force_mobile)
	return OS.has_feature("mobile")


static func is_real_touch_event(event: InputEvent) -> bool:
	if event == null:
		return false
	if not (event is InputEventScreenTouch or event is InputEventScreenDrag):
		return false
	return event.device != InputEvent.DEVICE_ID_EMULATION


## Con CLASSIC impuesta, el dedo usa las filas y botones como si fuera el ratón.
## Cualquier otra entrada vuelve tal cual.
static func as_pointer(event: InputEvent) -> InputEvent:
	if not is_classic_forced() or not is_real_touch_event(event):
		return event
	if event is InputEventScreenTouch:
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = (event as InputEventScreenTouch).pressed
		click.position = (event as InputEventScreenTouch).position
		return click
	var motion := InputEventMouseMotion.new()
	motion.position = (event as InputEventScreenDrag).position
	return motion


static func is_available() -> bool:
	if is_mobile():
		return true
	if typeof(force_touchscreen) == TYPE_BOOL:
		return bool(force_touchscreen) or _real_touch_seen
	return DisplayServer.is_touchscreen_available() or _real_touch_seen


static func should_show_controls() -> bool:
	if is_mobile():
		return true
	if not is_available():
		return false
	return _touch_active_on_pc


## Olvida que se venía usando mando o teclado: el menú principal, al entrar,
## vuelve a la vista que corresponde a la plataforma.
static func forget_buttons() -> void:
	_buttons_in_use = false


static func has_gamepad() -> bool:
	if typeof(force_gamepad) == TYPE_BOOL:
		return bool(force_gamepad)
	return not gamepads().is_empty()


## Dispositivos que cuentan como mando: en PC, los conectados; en móvil, solo
## los que además han mandado alguna entrada.
static func gamepads() -> Array:
	var connected: Array = force_joypads if typeof(force_joypads) == TYPE_ARRAY \
			else Array(Input.get_connected_joypads())
	if not is_mobile():
		return connected
	return connected.filter(func(device: int) -> bool: return _used_joypads.has(device))


static func _note_joypad(device: int) -> void:
	if not Input.joy_connection_changed.is_connected(_on_joy_connection_changed):
		Input.joy_connection_changed.connect(_on_joy_connection_changed)
	_used_joypads[device] = true


## Al desconectarse deja de contar, también si luego vuelve.
static func _on_joy_connection_changed(device: int, connected: bool) -> void:
	if not connected:
		_used_joypads.erase(device)


## Si el ajuste INTERFACE se enseña y manda: móvil con un mando que cuente.
static func has_interface_option() -> bool:
	return is_mobile() and has_gamepad()


static func is_touch_forced() -> bool:
	return has_interface_option() \
			and UserSettings.active().interface_mode == UserSettings.InterfaceMode.TOUCH


static func is_classic_forced() -> bool:
	return has_interface_option() \
			and UserSettings.active().interface_mode == UserSettings.InterfaceMode.CLASSIC


## Si la vista táctil enseña el cursor: se está manejando con el mando.
static func show_cursor() -> bool:
	return _pad_in_hand and is_touch_forced()


## Si un menú debe enseñar su vista táctil o la clásica (filas).
static func use_touch_view() -> bool:
	if is_touch_forced():
		return true
	if is_classic_forced():
		return false
	return should_show_controls() and not _buttons_in_use


## Lo que cambia la vista de un menú sin que llegue ninguna entrada (mando que se
## conecta o se quita): las pantallas lo comparan en cada paso.
static func view_state() -> Array:
	return [use_touch_view(), has_interface_option(), is_classic_forced(), show_cursor()]


## Observa una entrada del usuario. Devuelve true si cambió la disponibilidad
## táctil, la visibilidad de los controles, la vista que toca o si hay mando.
static func observe_input(event: InputEvent) -> bool:
	if event == null or UiInput.is_system_button(event):
		return false
	var prev_avail := is_available()
	var prev_show := should_show_controls()
	var prev_view := use_touch_view()
	var prev_cursor := show_cursor()
	var prev_pad := has_gamepad()

	# Sueltas, repeticiones y ejes a medias no cuentan como uso.
	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.device != InputEvent.DEVICE_ID_EMULATION and touch.pressed:
			_real_touch_seen = true
			_touch_active_on_pc = true
			_buttons_in_use = false
			_pad_in_hand = false
	elif event is InputEventKey or event is InputEventJoypadButton:
		if event.is_pressed() and not event.is_echo():
			if event is InputEventJoypadButton:
				_note_joypad(event.device)
			_touch_active_on_pc = false
			_buttons_in_use = true
			_pad_in_hand = true
	elif event is InputEventJoypadMotion:
		var jm := event as InputEventJoypadMotion
		if absf(jm.axis_value) >= JOY_AXIS_HIDE_THRESHOLD:
			_note_joypad(jm.device)
			_touch_active_on_pc = false
			_buttons_in_use = true
			_pad_in_hand = true

	return prev_avail != is_available() or prev_show != should_show_controls() \
			or prev_view != use_touch_view() or prev_cursor != show_cursor() \
			or prev_pad != has_gamepad()
