extends Node2D
## Rectángulo único de selección en Data Select.

var frame_size: Vector2 = Vector2(104, 177)
var outer_px: int = 1
var main_px: int = 3
var inner_px: int = 1
var dark_color: Color = Color(0.03, 0.03, 0.05, 1.0)
var frame_color: Color = Color(0.97, 0.85, 0.0, 1.0):
	set(value):
		if frame_color.is_equal_approx(value):
			return
		frame_color = value
		queue_redraw()


func _draw() -> void:
	var outer := Rect2(Vector2.ZERO, frame_size)
	_draw_outline(outer, dark_color, float(outer_px))
	var mid := outer.grow(-float(outer_px))
	_draw_outline(mid, frame_color, float(main_px))
	var inner := mid.grow(-float(main_px))
	_draw_outline(inner, dark_color, float(inner_px))


func _draw_outline(rect: Rect2, color: Color, thickness: float) -> void:
	draw_rect(Rect2(rect.position.x, rect.position.y, rect.size.x, thickness), color, true)
	draw_rect(Rect2(rect.position.x, rect.end.y - thickness, rect.size.x, thickness), color, true)
	draw_rect(Rect2(rect.position.x, rect.position.y + thickness, thickness, maxf(rect.size.y - 2.0 * thickness, 0.0)), color, true)
	draw_rect(Rect2(rect.end.x - thickness, rect.position.y + thickness, thickness, maxf(rect.size.y - 2.0 * thickness, 0.0)), color, true)
