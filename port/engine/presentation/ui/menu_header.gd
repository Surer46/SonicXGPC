class_name MenuHeader
extends Sprite2D
## Encabezado de título común para pantallas de menú (A91).
##
## Carga la textura del título y se posiciona centrado horizontalmente con el
## borde superior en TOP_Y (y = 6), o más abajo si el área segura lo pide.

const TOP_Y := 6
const DEFAULT_HEIGHT := 14

var missing_assets: Array[String] = []


func _init() -> void:
	centered = false
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func setup(texture_path: String, view_size: Vector2i) -> void:
	missing_assets.clear()
	texture = _load_texture(texture_path)
	layout(view_size)


func layout(view_size: Vector2i) -> void:
	var top := maxi(TOP_Y, ScreenMode.safe_rect(view_size).position.y)
	if texture != null:
		@warning_ignore("integer_division")
		var hx := int((view_size.x - int(texture.get_width())) / 2)
		position = Vector2(hx, top)
	else:
		position = Vector2(0, top)


func rect() -> Rect2:
	if not visible or texture == null:
		return Rect2()
	return Rect2(position, texture.get_size())


func bottom_y() -> int:
	var h := int(texture.get_height()) if texture != null else DEFAULT_HEIGHT
	return int(position.y) + h


func _load_texture(path: String) -> Texture2D:
	if path == "" or not ResourceLoader.exists(path):
		missing_assets.append(path)
		push_error("MenuHeader: falta la imagen %s" % path)
		return null
	return load(path) as Texture2D
