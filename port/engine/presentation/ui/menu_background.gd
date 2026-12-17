class_name MenuBackground
extends Node2D
## Fondo común de menús: fondo y dos diagonales de cuadros cada 4 ticks (A75).
##
## Solo dibujo: avanza un tick por step(), sin Tween, determinista. Cubre todo
## el ancho y el alto tanto en 427x240 como en 320x224.

var view_size: Vector2i = UiStyle.MENU_VIEW_WIDE:
	set(v):
		view_size = v
		_update_layout()

var tick: int = 0
var auto_step: bool = true
var missing_assets: Array[String] = []

var _fondo: Sprite2D = null
var _cuadros_a: Sprite2D = null
var _cuadros_b: Sprite2D = null
var _cuadros_frames: Array[Texture2D] = []
var _setup_done := false


func setup(size: Vector2i = UiStyle.MENU_VIEW_WIDE) -> void:
	view_size = size
	tick = 0
	missing_assets.clear()
	_cuadros_frames.clear()
	for child in get_children():
		remove_child(child)
		child.free()
	_fondo = null
	_cuadros_a = null
	_cuadros_b = null

	var fondo_tex := _load_texture(UiStyle.MENU_FONDO_PATH)
	_fondo = _make_sprite("Fondo", fondo_tex)

	for i in UiStyle.MENU_CUADROS_FRAMES:
		_cuadros_frames.append(_load_texture(UiStyle.MENU_CUADROS_FMT % i))

	var first_frame: Texture2D = _cuadros_frames[0] if not _cuadros_frames.is_empty() else null
	_cuadros_a = _make_sprite("CuadrosA", first_frame)
	_cuadros_b = _make_sprite("CuadrosB", first_frame)

	_setup_done = true
	_update_layout()
	_apply_frame()


func _ready() -> void:
	if not _setup_done:
		setup(view_size)


func _physics_process(_delta: float) -> void:
	if auto_step:
		step()


func step() -> void:
	tick += 1
	_apply_frame()


func current_frame() -> int:
	return int(tick / UiStyle.MENU_CUADROS_TICKS_PER_FRAME) % UiStyle.MENU_CUADROS_FRAMES


func fondo_rect() -> Rect2i:
	if _fondo == null or _fondo.texture == null:
		return Rect2i()
	var tex_size := Vector2i(_fondo.texture.get_size())
	var pos := Vector2i(roundi(_fondo.position.x), roundi(_fondo.position.y))
	return Rect2i(pos, tex_size)


func covers_view(size: Vector2i = view_size) -> bool:
	var rect := fondo_rect()
	if rect.size.x <= 0 or rect.size.y <= 0:
		return false
	return rect.encloses(Rect2i(Vector2i.ZERO, size))


func get_cuadros_sprites() -> Array[Sprite2D]:
	var out: Array[Sprite2D] = []
	if _cuadros_a != null:
		out.append(_cuadros_a)
	if _cuadros_b != null:
		out.append(_cuadros_b)
	return out


func _update_layout() -> void:
	if not _setup_done:
		return
	if _fondo != null and _fondo.texture != null:
		var tex_size := Vector2i(_fondo.texture.get_size())
		var fx := 0 if view_size.x <= tex_size.x else int((view_size.x - tex_size.x) / 2)
		var fy := int((view_size.y - tex_size.y) / 2)
		_fondo.position = Vector2(fx, fy)

	var dx := int((view_size.x - UiStyle.MENU_VIEW_WIDE.x) / 2)
	var dy := int((view_size.y - UiStyle.MENU_VIEW_WIDE.y) / 2)
	if _cuadros_a != null:
		_cuadros_a.position = Vector2(UiStyle.MENU_CUADROS_POS_A + Vector2i(dx, dy))
	if _cuadros_b != null:
		_cuadros_b.position = Vector2(UiStyle.MENU_CUADROS_POS_B + Vector2i(dx, dy))


func _apply_frame() -> void:
	if _cuadros_frames.is_empty():
		return
	var tex := _cuadros_frames[current_frame()]
	if _cuadros_a != null:
		_cuadros_a.texture = tex
	if _cuadros_b != null:
		_cuadros_b.texture = tex


func _make_sprite(node_name: String, tex: Texture2D) -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.name = node_name
	sprite.centered = false
	sprite.texture = tex
	add_child(sprite)
	return sprite


func _load_texture(path: String) -> Texture2D:
	if path == "" or not ResourceLoader.exists(path):
		missing_assets.append(path)
		push_error("MenuBackground: falta la imagen %s" % path)
		return null
	return load(path) as Texture2D
