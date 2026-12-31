class_name BonusBackground
extends Node2D
## Fondo de las fases de bonus: color del frame y capas con paralaje, repetidas
## para cubrir cualquier ancho de vista. Guía: docs/eventos/bonus-stages.md, §4.1.

## B1 #2413, #2414: con 'background' == 1 (todos los ticks) estas piezas están
## ocultas y solo se ven las 'hp'.
const HIDDEN_PREFIX := "Level_Parallax_Piece"

var view_size := Vector2i.ZERO
## Capas visibles, de atrás adelante. Una por nodo de layer_nodes().
var _layers: Array[Dictionary] = []
var _color := ColorRect.new()


## 'data' es 'background' de stages.json; 'image_of' devuelve {texture, hotspot}.
func setup(data: Dictionary, image_of: Callable, p_view_size: Vector2i) -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var rgb: Array = data["color"]
	_color.color = Color8(int(rgb[0]), int(rgb[1]), int(rgb[2]))
	add_child(_color)
	for layer: Dictionary in data["layers"]:
		if str(layer["object"]).begins_with(HIDDEN_PREFIX) or layer.get("hidden", false):
			continue
		var sprite := Sprite2D.new()
		sprite.centered = false
		sprite.texture = image_of.call(int(layer["image"]))["texture"]
		sprite.region_enabled = true
		sprite.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
		add_child(sprite)
		_layers.append({
			"sprite": sprite,
			"origin": Vector2(layer["x"], layer["y"]),
			"factor": Vector2(layer["factor_x"], layer["factor_y"]),
		})
	resize(p_view_size)


func resize(p_view_size: Vector2i) -> void:
	view_size = p_view_size
	_color.size = Vector2(view_size)


## Coloca las capas para una vista cuya esquina superior izquierda es 'camera'.
## El factor es la parte del desplazamiento de la cámara que la capa acompaña.
func sync(camera: Vector2i) -> void:
	for layer in _layers:
		var offset: Vector2 = layer["origin"] - Vector2(camera) * (Vector2.ONE - layer["factor"])
		var sprite: Sprite2D = layer["sprite"]
		sprite.region_rect = Rect2(-offset.floor(), Vector2(view_size))


func layer_nodes() -> Array[Sprite2D]:
	var out: Array[Sprite2D] = []
	for layer in _layers:
		out.append(layer["sprite"])
	return out
