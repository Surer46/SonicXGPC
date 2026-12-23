extends Node2D
## Marco de retrato de personaje en Act Select.

var box_size: Vector2 = Vector2.ZERO
var fill_color: Color = Color(0.0, 0.0, 0.03, 0.72)
var border_color: Color = Color(0.18, 0.18, 0.24, 1.0)
var border_width: float = 1.0


func configure(p_size: Vector2, p_border_color: Color, p_border_width: float) -> void:
	box_size = p_size
	border_color = p_border_color
	border_width = p_border_width
	queue_redraw()


func _draw() -> void:
	if box_size.x <= 0.0 or box_size.y <= 0.0:
		return
	draw_rect(Rect2(Vector2.ZERO, box_size), fill_color, true)
	var bw := border_width
	if bw <= 0.0:
		return
	draw_rect(Rect2(0.0, 0.0, box_size.x, bw), border_color, true)
	draw_rect(Rect2(0.0, box_size.y - bw, box_size.x, bw), border_color, true)
	draw_rect(Rect2(0.0, bw, bw, maxf(box_size.y - 2.0 * bw, 0.0)), border_color, true)
	draw_rect(Rect2(box_size.x - bw, bw, bw, maxf(box_size.y - 2.0 * bw, 0.0)), border_color, true)
