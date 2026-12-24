class_name MenuScreenSetup
extends RefCounted
## Lo que hacen igual las pantallas de menú al montarse y al recibir entrada.
## Cada pantalla tiene view_size, _is_mobile, missing_assets y handle_input().


## p_size vacío = vista ancha; p_mobile sin bool = lo que diga el dispositivo.
static func begin(screen: Node2D, p_size: Vector2i, p_mobile: Variant) -> void:
	DebugLevelReturn.disarm()
	screen.view_size = p_size if p_size.x > 0 and p_size.y > 0 else UiStyle.MENU_VIEW_WIDE
	screen._is_mobile = bool(p_mobile) if typeof(p_mobile) == TYPE_BOOL else TouchAvailability.is_mobile()
	screen.missing_assets.clear()


static func route_input(screen: Node2D, event: InputEvent) -> void:
	if screen.handle_input(event):
		var vp := screen.get_viewport()
		if vp != null:
			vp.set_input_as_handled()
