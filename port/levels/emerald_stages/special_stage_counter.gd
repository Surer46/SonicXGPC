class_name SpecialStageCounter
extends Node2D
## Número con las cifras del original (contadores de Fusion «finalmaskrings»,
## «Ring Bonus», «Perfect» y «Total»). Como en Fusion, position es la esquina
## inferior derecha: el número crece hacia la izquierda.

var text := "0":
	set(v):
		if v != text:
			text = v
			queue_redraw()


func _init() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func text_size() -> Vector2:
	var out := Vector2.ZERO
	for tex in _textures():
		out = Vector2(out.x + tex.get_width(), maxf(out.y, tex.get_height()))
	return out


func _draw() -> void:
	var x := -text_size().x
	for tex in _textures():
		draw_texture(tex, Vector2(x, -tex.get_height()))
		x += tex.get_width()


func _textures() -> Array[Texture2D]:
	var out: Array[Texture2D] = []
	for digit in text:
		out.append(SpecialStageAssets.get_texture(SpecialStageConstants.DIGIT_HANDLES[digit.to_int()]))
	return out
