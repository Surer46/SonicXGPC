class_name MenuBackground
extends Node2D
## Fondo común de menús: fondo y dos diagonales de cuadros cada 4 ticks (A75).
##
## Solo dibujo: avanza un tick por step(), sin Tween, determinista. Cubre todo
## el ancho y el alto tanto en 427x240 como en 320x224.

const MENU_IMAGENES_JSON_PATH := UiStyle.MENU_DIR + "imagenes.json"
const CUADROS_TILE_STEP := Vector2i(354, -147)
const CUADROS_TILE_OFFSETS: Array[Vector2i] = [
	-CUADROS_TILE_STEP,
	Vector2i.ZERO,
	CUADROS_TILE_STEP,
]

var view_size: Vector2i = UiStyle.MENU_VIEW_WIDE:
	set(v):
		view_size = v
		_update_layout()

var tick: int = 0
var auto_step: bool = true
var missing_assets: Array[String] = []

var _fondo: Sprite2D = null
var _cuadros_tex: Texture2D = null
var _cuadros_a: Array[Sprite2D] = []
var _cuadros_b: Array[Sprite2D] = []
var _cuadros_hotspots: Array[Vector2i] = []
var _anchor_a: Vector2i = Vector2i.ZERO
var _anchor_b: Vector2i = Vector2i.ZERO
var _setup_done := false


func setup(size: Vector2i = UiStyle.MENU_VIEW_WIDE) -> void:
	view_size = size
	tick = 0
	missing_assets.clear()
	_cuadros_a.clear()
	_cuadros_b.clear()
	_cuadros_hotspots.clear()
	for child in get_children():
		remove_child(child)
		child.free()
	_fondo = null
	_cuadros_tex = null

	var fondo_tex := _load_texture(UiStyle.MENU_FONDO_PATH)
	_fondo = _make_sprite("Fondo", fondo_tex)

	_cuadros_tex = _load_texture(UiStyle.MENU_CUADROS_FMT % 0)
	_cuadros_hotspots = _load_cuadros_hotspots()

	for i in CUADROS_TILE_OFFSETS.size():
		_cuadros_a.append(_make_sprite("CuadrosA_%d" % i, _cuadros_tex))
	for i in CUADROS_TILE_OFFSETS.size():
		_cuadros_b.append(_make_sprite("CuadrosB_%d" % i, _cuadros_tex))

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
	if _cuadros_a.size() >= 2:
		out.append(_cuadros_a[1])
	if _cuadros_b.size() >= 2:
		out.append(_cuadros_b[1])
	return out


func get_diagonal_sprites(diagonal_index: int) -> Array[Sprite2D]:
	if diagonal_index == 0:
		return _cuadros_a.duplicate()
	if diagonal_index == 1:
		return _cuadros_b.duplicate()
	return []


func cuadros_hotspots() -> Array[Vector2i]:
	return _cuadros_hotspots.duplicate()


func cuadros_texture() -> Texture2D:
	return _cuadros_tex


func compose_image(size: Vector2i = view_size) -> Image:
	if size.x <= 0 or size.y <= 0:
		return null
	var img := Image.create(size.x, size.y, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 1))
	_blend_sprite(img, _fondo)
	for sp in _cuadros_a:
		_blend_sprite(img, sp)
	for sp in _cuadros_b:
		_blend_sprite(img, sp)
	return img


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
	var hs0 := _cuadros_hotspots[0] if not _cuadros_hotspots.is_empty() else Vector2i.ZERO
	_anchor_a = UiStyle.MENU_CUADROS_POS_A + Vector2i(dx, dy) + hs0
	_anchor_b = UiStyle.MENU_CUADROS_POS_B + Vector2i(dx, dy) + hs0
	_apply_frame()


func _apply_frame() -> void:
	if _cuadros_hotspots.is_empty():
		return
	var hs := _cuadros_hotspots[current_frame()]
	var pos_a := _anchor_a - hs
	var pos_b := _anchor_b - hs
	for i in CUADROS_TILE_OFFSETS.size():
		var off := CUADROS_TILE_OFFSETS[i]
		if i < _cuadros_a.size():
			_cuadros_a[i].position = Vector2(pos_a + off)
		if i < _cuadros_b.size():
			_cuadros_b[i].position = Vector2(pos_b + off)


func _make_sprite(node_name: String, tex: Texture2D) -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.name = node_name
	sprite.centered = false
	sprite.texture = tex
	add_child(sprite)
	return sprite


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


func _load_cuadros_hotspots() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	if not FileAccess.file_exists(MENU_IMAGENES_JSON_PATH):
		missing_assets.append(MENU_IMAGENES_JSON_PATH)
		push_error("MenuBackground: falta %s" % MENU_IMAGENES_JSON_PATH)
		return out
	var raw_text := FileAccess.get_file_as_string(MENU_IMAGENES_JSON_PATH)
	var parsed: Variant = JSON.parse_string(raw_text)
	if typeof(parsed) != TYPE_DICTIONARY:
		missing_assets.append(MENU_IMAGENES_JSON_PATH)
		push_error("MenuBackground: JSON inválido en %s" % MENU_IMAGENES_JSON_PATH)
		return out
	var data: Dictionary = parsed
	var piezas_raw: Variant = data.get("piezas", {})
	if typeof(piezas_raw) != TYPE_DICTIONARY:
		missing_assets.append(MENU_IMAGENES_JSON_PATH)
		push_error("MenuBackground: falta 'piezas' en %s" % MENU_IMAGENES_JSON_PATH)
		return out
	var piezas: Dictionary = piezas_raw
	for i in UiStyle.MENU_CUADROS_FRAMES:
		var key := "cuadros_%d" % i
		var entry_raw: Variant = piezas.get(key, null)
		if typeof(entry_raw) != TYPE_DICTIONARY:
			missing_assets.append(MENU_IMAGENES_JSON_PATH + ":" + key)
			push_error("MenuBackground: falta '%s' en %s" % [key, MENU_IMAGENES_JSON_PATH])
			return []
		var entry: Dictionary = entry_raw
		var hs_raw: Variant = entry.get("hotspot", null)
		if typeof(hs_raw) != TYPE_ARRAY or (hs_raw as Array).size() < 2:
			missing_assets.append(MENU_IMAGENES_JSON_PATH + ":" + key)
			push_error("MenuBackground: hotspot inválido para '%s' en %s" % [key, MENU_IMAGENES_JSON_PATH])
			return []
		var hs_arr: Array = hs_raw
		out.append(Vector2i(int(hs_arr[0]), int(hs_arr[1])))
	return out


func _load_texture(path: String) -> Texture2D:
	if path == "" or not ResourceLoader.exists(path):
		missing_assets.append(path)
		push_error("MenuBackground: falta la imagen %s" % path)
		return null
	return load(path) as Texture2D
