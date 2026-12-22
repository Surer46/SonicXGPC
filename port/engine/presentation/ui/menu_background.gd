class_name MenuBackground
extends Node2D
## Fondo común de menús: fondo y dos cintas diagonales de cuadros a velocidad 88 (A75/A82).
##
## Solo dibujo: avanza un tick por step(), sin Tween, determinista. Cubre todo
## el ancho y el alto tanto en 427x240 como en 320x224.

const MENU_IMAGENES_JSON_PATH := CheckerRibbon.IMAGENES_JSON_PATH
const CUADROS_TILE_STEP := CheckerRibbon.TILE_STEP

var view_size: Vector2i = UiStyle.MENU_VIEW_WIDE:
	set(v):
		view_size = v
		_update_layout()

var tick: int = 0
var auto_step: bool = true
var missing_assets: Array[String] = []

var _fondo: Sprite2D = null
## Relleno del hueco izquierdo con las dos primeras columnas del fondo.
var _fondo_left: Sprite2D = null
## Prolongación horizontal de la última columna del fondo para vistas más anchas.
var _fondo_ext: Sprite2D = null
## Ancho del hueco izquierdo ya generado en _fondo_left (-1 si no hay).
var _left_gap_width := -1
var _ribbon_a: CheckerRibbon = null
var _ribbon_b: CheckerRibbon = null
var _setup_done := false


func setup(size: Vector2i = UiStyle.MENU_VIEW_WIDE) -> void:
	view_size = size
	tick = 0
	missing_assets.clear()
	for child in get_children():
		remove_child(child)
		child.free()
	_fondo = null
	_fondo_left = null
	_fondo_ext = null
	_left_gap_width = -1
	_ribbon_a = null
	_ribbon_b = null

	var fondo_tex := _load_texture(UiStyle.MENU_FONDO_PATH)
	_fondo = _make_sprite("Fondo", fondo_tex)
	_fondo_left = _make_sprite("FondoIzq", fondo_tex)
	_fondo_left.visible = false
	_fondo_ext = _make_sprite("FondoExt", fondo_tex)
	_fondo_ext.region_enabled = true
	_fondo_ext.visible = false

	_ribbon_a = _make_ribbon("CuadrosA", _origin_a())
	_ribbon_b = _make_ribbon("CuadrosB", _origin_b())

	_setup_done = true
	_update_layout()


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
	return CheckerRibbon.frame_for_tick(tick)


func fondo_rect() -> Rect2i:
	if _fondo == null or _fondo.texture == null:
		return Rect2i()
	var rect := _sprite_rect(_fondo)
	if _fondo_left != null and _fondo_left.visible:
		rect = rect.merge(_sprite_rect(_fondo_left))
	if _fondo_ext != null and _fondo_ext.visible:
		rect = rect.merge(_sprite_rect(_fondo_ext))
	return rect


func covers_view(size: Vector2i = view_size) -> bool:
	var rect := fondo_rect()
	if rect.size.x <= 0 or rect.size.y <= 0:
		return false
	return rect.encloses(Rect2i(Vector2i.ZERO, size))


func get_ribbons() -> Array[CheckerRibbon]:
	var out: Array[CheckerRibbon] = []
	if _ribbon_a != null:
		out.append(_ribbon_a)
	if _ribbon_b != null:
		out.append(_ribbon_b)
	return out


func get_cuadros_sprites() -> Array[Sprite2D]:
	var out: Array[Sprite2D] = []
	if _ribbon_a != null and _ribbon_a.primary_sprite() != null:
		out.append(_ribbon_a.primary_sprite())
	if _ribbon_b != null and _ribbon_b.primary_sprite() != null:
		out.append(_ribbon_b.primary_sprite())
	return out


func get_diagonal_sprites(diagonal_index: int) -> Array[Sprite2D]:
	if diagonal_index == 0 and _ribbon_a != null:
		return _ribbon_a.get_tile_sprites()
	if diagonal_index == 1 and _ribbon_b != null:
		return _ribbon_b.get_tile_sprites()
	return []


func cuadros_hotspots() -> Array[Vector2i]:
	if _ribbon_a == null:
		return []
	return _ribbon_a.hotspots()


func cuadros_texture() -> Texture2D:
	if _ribbon_a == null:
		return null
	return _ribbon_a.ribbon_texture()


func compose_image(size: Vector2i = view_size) -> Image:
	if size.x <= 0 or size.y <= 0:
		return null
	var img := Image.create(size.x, size.y, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 1))
	if _fondo_left != null and _fondo_left.visible:
		_blend_sprite(img, _fondo_left)
	_blend_sprite(img, _fondo)
	if _fondo_ext != null and _fondo_ext.visible:
		_blend_edge_column(img, _fondo_ext)
	if _ribbon_a != null and _ribbon_a.visible:
		_ribbon_a.blend_into(img)
	if _ribbon_b != null and _ribbon_b.visible:
		_ribbon_b.blend_into(img)
	return img


func _view_offset() -> Vector2i:
	@warning_ignore("integer_division")
	var dx := (view_size.x - UiStyle.MENU_VIEW_WIDE.x) / 2
	@warning_ignore("integer_division")
	var dy := (view_size.y - UiStyle.MENU_VIEW_WIDE.y) / 2
	return Vector2i(dx, dy)


func _origin_a() -> Vector2i:
	return UiStyle.MENU_CUADROS_POS_A + _view_offset()


func _origin_b() -> Vector2i:
	return UiStyle.MENU_CUADROS_POS_B + _view_offset()


func _update_layout() -> void:
	if not _setup_done:
		return
	if _fondo != null and _fondo.texture != null:
		var tex_size := Vector2i(_fondo.texture.get_size())
		@warning_ignore("integer_division")
		var fy := (view_size.y - tex_size.y) / 2
		@warning_ignore("integer_division")
		var fx := maxi(0, (view_size.x - tex_size.x) / 2)
		_fondo.position = Vector2(fx, fy)
		if _fondo_left != null:
			_fondo_left.visible = fx > 0
			if fx > 0:
				_fondo_left.position = Vector2(0, fy)
				if _left_gap_width != fx:
					_fondo_left.texture = _left_gap_texture(_fondo.texture, fx)
					_left_gap_width = fx
		if _fondo_ext != null:
			var extra_w := view_size.x - tex_size.x - fx
			_fondo_ext.visible = extra_w > 0
			if extra_w > 0:
				_fondo_ext.position = Vector2(fx + tex_size.x, fy)
				_fondo_ext.region_rect = Rect2(tex_size.x - 1, 0, 1, tex_size.y)
				_fondo_ext.scale = Vector2(extra_w, 1)

	if _ribbon_a != null:
		_ribbon_a.configure(_origin_a(), view_size)
	if _ribbon_b != null:
		_ribbon_b.configure(_origin_b(), view_size)
	_apply_frame()


func _apply_frame() -> void:
	if _ribbon_a != null:
		_ribbon_a.apply_tick(tick)
	if _ribbon_b != null:
		_ribbon_b.apply_tick(tick)


func _sprite_rect(sprite: Sprite2D) -> Rect2i:
	var raw_size := sprite.region_rect.size if sprite.region_enabled else sprite.texture.get_size()
	var size := Vector2i(roundi(raw_size.x * sprite.scale.x), roundi(raw_size.y * sprite.scale.y))
	return Rect2i(Vector2i(sprite.position.round()), size)


func _make_sprite(node_name: String, tex: Texture2D) -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.name = node_name
	sprite.centered = false
	sprite.texture = tex
	add_child(sprite)
	return sprite


func _make_ribbon(node_name: String, ribbon_origin: Vector2i) -> CheckerRibbon:
	var ribbon := CheckerRibbon.new()
	ribbon.name = node_name
	add_child(ribbon)
	ribbon.setup(ribbon_origin, view_size)
	for path in ribbon.missing_assets:
		if not missing_assets.has(path):
			missing_assets.append(path)
	return ribbon


func _blend_sprite(dst: Image, sprite: Sprite2D) -> void:
	if sprite == null or sprite.texture == null:
		return
	var src := sprite.texture.get_image()
	if src == null:
		return
	if src.get_format() != Image.FORMAT_RGBA8:
		src.convert(Image.FORMAT_RGBA8)
	var dst_pos := Vector2i(roundi(sprite.position.x), roundi(sprite.position.y))
	dst.blend_rect(src, Rect2i(Vector2i.ZERO, src.get_size()), dst_pos)


## Imagen del hueco izquierdo: alterna las dos primeras columnas del fondo de
## modo que la columna 1 quede junto a la columna 0 del fondo (el tramado no se
## corta en la unión).
func _left_gap_texture(tex: Texture2D, gap: int) -> Texture2D:
	var src := tex.get_image()
	if src == null:
		return null
	if src.get_format() != Image.FORMAT_RGBA8:
		src.convert(Image.FORMAT_RGBA8)
	var h := src.get_height()
	var out := Image.create(gap, h, false, Image.FORMAT_RGBA8)
	for x in gap:
		var col := posmod(x - gap, 2)
		out.blit_rect(src, Rect2i(col, 0, 1, h), Vector2i(x, 0))
	return ImageTexture.create_from_image(out)


func _blend_edge_column(dst: Image, sprite: Sprite2D) -> void:
	if sprite == null or sprite.texture == null:
		return
	var src := sprite.texture.get_image()
	if src == null:
		return
	if src.get_format() != Image.FORMAT_RGBA8:
		src.convert(Image.FORMAT_RGBA8)
	var col_x := clampi(int(sprite.region_rect.position.x), 0, src.get_width() - 1)
	var col_rect := Rect2i(col_x, int(sprite.region_rect.position.y), 1, int(sprite.region_rect.size.y))
	var dst_x := roundi(sprite.position.x)
	var dst_y := roundi(sprite.position.y)
	var ext_w := roundi(sprite.scale.x)
	for dx in ext_w:
		dst.blend_rect(src, col_rect, Vector2i(dst_x + dx, dst_y))


func _load_texture(path: String) -> Texture2D:
	if path == "" or not ResourceLoader.exists(path):
		missing_assets.append(path)
		push_error("MenuBackground: falta la imagen %s" % path)
		return null
	return load(path) as Texture2D
