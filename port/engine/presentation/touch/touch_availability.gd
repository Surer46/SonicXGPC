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
## - Las pruebas pueden forzar plataforma/disponibilidad y restaurarla al salir.

const JOY_AXIS_HIDE_THRESHOLD := 0.5

## Sobrescrituras para pruebas (bool o null para usar la detección real).
static var force_mobile: Variant = null
static var force_touchscreen: Variant = null

static var _real_touch_seen: bool = false
static var _touch_active_on_pc: bool = false


static func reset_runtime_state() -> void:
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


## Observa una entrada del usuario. Devuelve true si cambió la disponibilidad
## táctil o la visibilidad de los controles en PC.
static func observe_input(event: InputEvent) -> bool:
	if event == null:
		return false
	var prev_avail := is_available()
	var prev_show := should_show_controls()

	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.device != InputEvent.DEVICE_ID_EMULATION and touch.pressed:
			_real_touch_seen = true
			_touch_active_on_pc = true
	elif event is InputEventKey:
		var k := event as InputEventKey
		if k.pressed and not k.echo:
			_touch_active_on_pc = false
	elif event is InputEventJoypadButton:
		var jb := event as InputEventJoypadButton
		if jb.pressed:
			_touch_active_on_pc = false
	elif event is InputEventJoypadMotion:
		var jm := event as InputEventJoypadMotion
		if absf(jm.axis_value) >= JOY_AXIS_HIDE_THRESHOLD:
			_touch_active_on_pc = false

	return prev_avail != is_available() or prev_show != should_show_controls()
