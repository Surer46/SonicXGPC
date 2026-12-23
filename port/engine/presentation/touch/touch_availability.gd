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
## - Las pruebas pueden forzar plataforma/disponibilidad y restaurarla al salir.

const JOY_AXIS_HIDE_THRESHOLD := 0.5

## Sobrescrituras para pruebas (bool o null para usar la detección real).
static var force_mobile: Variant = null
static var force_touchscreen: Variant = null

static var _real_touch_seen: bool = false
static var _touch_active_on_pc: bool = false
## Lo último usado fue mando o teclado.
static var _buttons_in_use: bool = false


static func reset_runtime_state() -> void:
	_buttons_in_use = false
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


## Si un menú debe enseñar su vista táctil o la clásica (filas).
static func use_touch_view() -> bool:
	return should_show_controls() and not _buttons_in_use


## Observa una entrada del usuario. Devuelve true si cambió la disponibilidad
## táctil, la visibilidad de los controles o la vista que toca.
static func observe_input(event: InputEvent) -> bool:
	if event == null or UiInput.is_system_button(event):
		return false
	var prev_avail := is_available()
	var prev_show := should_show_controls()
	var prev_view := use_touch_view()

	# Sueltas, repeticiones y ejes a medias no cuentan como uso.
	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.device != InputEvent.DEVICE_ID_EMULATION and touch.pressed:
			_real_touch_seen = true
			_touch_active_on_pc = true
			_buttons_in_use = false
	elif event is InputEventKey or event is InputEventJoypadButton:
		if event.is_pressed() and not event.is_echo():
			_touch_active_on_pc = false
			_buttons_in_use = true
	elif event is InputEventJoypadMotion:
		var jm := event as InputEventJoypadMotion
		if absf(jm.axis_value) >= JOY_AXIS_HIDE_THRESHOLD:
			_touch_active_on_pc = false
			_buttons_in_use = true

	return prev_avail != is_available() or prev_show != should_show_controls() \
			or prev_view != use_touch_view()
