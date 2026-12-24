class_name UiImageNode
extends Node2D
## Base de las piezas de interfaz que se pintan desde una imagen propia.
##
## La textura se recompone solo cuando cambia algo. Cada pieza dice qué imagen
## compone (compose_image) y dónde se dibuja (_draw_offset).

var selected: bool = false:
	set(value):
		if selected == value:
			return
		selected = value
		_invalidate()

var _dirty := true
var _image: Image = null
var _texture: ImageTexture = null


func compose_image() -> Image:
	return null


func _draw_offset() -> Vector2:
	return Vector2.ZERO


func _invalidate() -> void:
	_dirty = true
	queue_redraw()


func _rebuild() -> void:
	_dirty = false
	_image = compose_image()
	if _image == null:
		_texture = null
	else:
		_texture = ImageTexture.create_from_image(_image)


func _draw() -> void:
	if _dirty:
		_rebuild()
	if _texture == null:
		return
	draw_texture(_texture, _draw_offset())
