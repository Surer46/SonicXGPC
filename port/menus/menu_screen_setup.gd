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


## Zonas ocupadas de una pantalla montada y a la vista: all_visible_rects().
static func occupied_rects(screen: Node2D) -> Array[Rect2]:
	var shown := screen.is_visible_in_tree() if screen.is_inside_tree() else screen.visible
	if not screen._setup_done or not shown:
		return []
	return screen.all_visible_rects()


## Fundido a blanco de salida: opacidad según el tick, o escondido.
static func show_fade(rect: ColorRect, fading: bool, tick: int, total: int) -> void:
	if rect == null:
		return
	var alpha := clampf(float(tick) / float(total), 0.0, 1.0) if fading else 0.0
	rect.visible = fading
	rect.color = Color(1.0, 1.0, 1.0, alpha)


static func route_input(screen: Node2D, event: InputEvent) -> void:
	if screen.handle_input(event):
		var vp := screen.get_viewport()
		if vp != null:
			vp.set_input_as_handled()
