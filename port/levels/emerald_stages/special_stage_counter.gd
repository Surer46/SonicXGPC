class_name SpecialStageCounter
extends Node2D
## Número con las cifras del original (contadores de Fusion «finalmaskrings»,
## «Ring Bonus», «Perfect» y «Total») o, con big, las del TIME de la demo de
## 2007. Como en Fusion, position es la esquina
## inferior derecha: el número crece hacia la izquierda.

var text := "0":
	set(v):
		if v != text:
			text = v
			queue_redraw()

var big := false:
	set(v):
		big = v
		_load_digits()

## Cifras 0 a 9, cargadas mientras viva el número.
var _digits: Array[Texture2D] = []


func _init() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_load_digits()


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
		out.append(_digits[digit.to_int()])
	return out


func _load_digits() -> void:
	_digits.clear()
	for n in 10:
		_digits.append(
			load(SpecialStageConstants.HUD_ASSETS + "big_%d.png" % n) if big
			else SpecialStageAssets.get_texture(SpecialStageConstants.DIGIT_HANDLES[n])
		)
