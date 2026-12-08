class_name HudPlate
extends Node2D
## Marcador por código para el arte que falta del HUD (A29): un rectángulo
## redondeado con borde y, para el botón de pausa, dos barras. Para sustituirlo
## por un PNG basta cambiar el StyleBoxFlat por un StyleBoxTexture en set_style.

## Rectángulo que se dibuja, en píxeles de la vista.
var rect := Rect2i():
	set(value):
		if value != rect:
			rect = value
			queue_redraw()

var _box: StyleBox = null
## Color de las barras de pausa; transparente = sin barras.
var _bars := Color.TRANSPARENT


## spec: entrada de "estilos" de hud_layouts.json.
func set_style(spec: Dictionary) -> void:
	var box := StyleBoxFlat.new()
	box.bg_color = Color.html(spec["fondo"])
	box.border_color = Color.html(spec["borde"])
	box.set_border_width_all(int(spec["grosor"]))
	box.set_corner_radius_all(int(spec["radio"]))
	box.anti_aliasing = false
	_box = box
	_bars = Color.html(spec["barras"]) if spec.has("barras") else Color.TRANSPARENT
	queue_redraw()


func _draw() -> void:
	if _box == null:
		return
	draw_style_box(_box, Rect2(rect))
	if _bars.a == 0.0:
		return
	var width := rect.size.x / 5
	var height := rect.size.y - 6
	for i in [1, 3]:
		draw_rect(Rect2(rect.position.x + i * width + 1, rect.position.y + 3, width, height), _bars)
