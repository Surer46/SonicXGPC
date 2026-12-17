class_name CheckerRibbon
extends Node2D
## Cinta diagonal de cuadros que se desliza a velocidad 88 (A82).
##
## Solo dibujo: usa una única textura (cuadros_0.png), lee los hotspots de
## port/assets/ui/menu/imagenes.json y coloca las copias necesarias a lo largo
## de la diagonal para cubrir siempre los bordes de la vista sin extremos
## visibles. La comparten MenuBackground y ActCard.

const IMAGENES_JSON_PATH := UiStyle.MENU_DIR + "imagenes.json"
const TEXTURE_PATH := UiStyle.MENU_DIR + "cuadros_0.png"
const FRAMES := UiStyle.MENU_CUADROS_FRAMES
## Velocidad de animación medida en el .mfa: cuadro = floor(t * 88 / 100) mod 8.
const SPEED := 88
const SPEED_DIVISOR := 100
## Paso entre copias consecutivas a lo largo de la diagonal (arriba-derecha).
const TILE_STEP := Vector2i(324, -134)
## Ancho útil del dibujo (x 0 a 319: 11 cuadros enteros, excluyendo el medio cuadro final).
const REGION_WIDTH := 320

## Esquina superior izquierda de la imagen 0 en coordenadas de la vista.
var origin: Vector2i = Vector2i.ZERO
## Tamaño de la vista que la cinta debe cubrir de borde a borde.
var view_size: Vector2i = UiStyle.MENU_VIEW_WIDE
## Último tick aplicado.
var tick: int = 0
## Rutas de assets faltantes o inválidos (vacío si todo cargó).
var missing_assets: Array[String] = []

var _texture: Texture2D = null
var _hotspots: Array[Vector2i] = []
var _tile_indices: Array[int] = []
var _sprites: Array[Sprite2D] = []
var _setup_done := false


static func frame_for_tick(t: int) -> int:
	if t >= 0:
		@warning_ignore("integer_division")
		return (t * SPEED / SPEED_DIVISOR) % FRAMES
	return posmod(floori(float(t * SPEED) / float(SPEED_DIVISOR)), FRAMES)


func setup(p_origin: Vector2i, p_view_size: Vector2i) -> void:
	origin = p_origin
	view_size = p_view_size
	tick = 0
	missing_assets.clear()
	_clear_sprites()
	_texture = _load_texture(TEXTURE_PATH)
	_hotspots = _load_hotspots()
	_rebuild_tiles()
	_setup_done = true
	apply_tick(0)


func configure(p_origin: Vector2i, p_view_size: Vector2i) -> void:
	if not _setup_done:
		setup(p_origin, p_view_size)
		return
	origin = p_origin
	view_size = p_view_size
	_rebuild_tiles()
	apply_tick(tick)


func apply_tick(t: int) -> void:
	tick = t
	if _sprites.is_empty():
		return
	var base_pos := _primary_local_pos()
	for i in _sprites.size():
		_sprites[i].position = Vector2(base_pos + _tile_indices[i] * TILE_STEP)


func current_frame() -> int:
	return frame_for_tick(tick)


func primary_position() -> Vector2:
	return position + Vector2(_primary_local_pos())


func primary_sprite() -> Sprite2D:
	var idx := _tile_indices.find(0)
	if idx < 0 or idx >= _sprites.size():
		return null
	return _sprites[idx]


func get_tile_sprites() -> Array[Sprite2D]:
	return _sprites.duplicate()


func tile_indices() -> Array[int]:
	return _tile_indices.duplicate()


func hotspots() -> Array[Vector2i]:
	return _hotspots.duplicate()


func ribbon_texture() -> Texture2D:
	return _texture


func tile_region() -> Rect2i:
	if _texture == null:
		return Rect2i()
	var tex_size := Vector2i(_texture.get_size())
	if tex_size.x <= 0 or tex_size.y <= 0:
		return Rect2i()
	return Rect2i(0, 0, mini(REGION_WIDTH, tex_size.x), tex_size.y)


func blend_into(dst: Image) -> void:
	if dst == null or _texture == null or _sprites.is_empty():
		return
	var src := _texture.get_image()
	if src == null:
		return
	if src.get_format() != Image.FORMAT_RGBA8:
		src.convert(Image.FORMAT_RGBA8)
	var src_rect := tile_region()
	if src_rect.size.x <= 0 or src_rect.size.y <= 0:
		return
	for sp in _sprites:
		var dst_pos := Vector2i(
			roundi(position.x + sp.position.x),
			roundi(position.y + sp.position.y)
		)
		dst.blend_rect(src, src_rect, dst_pos)


func _primary_local_pos() -> Vector2i:
	if _hotspots.is_empty():
		return origin
	return origin + _hotspots[0] - _hotspots[current_frame()]


func _clear_sprites() -> void:
	_sprites.clear()
	_tile_indices.clear()
	for child in get_children():
		remove_child(child)
		child.free()


func _rebuild_tiles() -> void:
	_clear_sprites()
	var region := tile_region()
	var tile_size := region.size
	var k_min := 0
	var k_max := 0
	if tile_size.x > 0 and tile_size.y > 0 and view_size.x > 0 and view_size.y > 0:
		var min_shift := Vector2i.ZERO
		var max_shift := Vector2i.ZERO
		if not _hotspots.is_empty():
			var hs0 := _hotspots[0]
			for hs in _hotspots:
				var d := hs0 - hs
				min_shift.x = mini(min_shift.x, d.x)
				min_shift.y = mini(min_shift.y, d.y)
				max_shift.x = maxi(max_shift.x, d.x)
				max_shift.y = maxi(max_shift.y, d.y)
		while (
			origin.x + max_shift.x + (k_min - 1) * TILE_STEP.x + tile_size.x > 0
			and origin.y + min_shift.y + (k_min - 1) * TILE_STEP.y < view_size.y
		):
			k_min -= 1
		while (
			origin.x + min_shift.x + (k_max + 1) * TILE_STEP.x < view_size.x
			and origin.y + max_shift.y + (k_max + 1) * TILE_STEP.y + tile_size.y > 0
		):
			k_max += 1
	for k in range(k_min, k_max + 1):
		_tile_indices.append(k)
		var sprite := Sprite2D.new()
		sprite.name = "Tile_%d" % _sprites.size()
		sprite.centered = false
		sprite.texture = _texture
		if tile_size.x > 0 and tile_size.y > 0:
			sprite.region_enabled = true
			sprite.region_rect = Rect2(region)
		add_child(sprite)
		_sprites.append(sprite)


func _load_hotspots() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	if not FileAccess.file_exists(IMAGENES_JSON_PATH):
		missing_assets.append(IMAGENES_JSON_PATH)
		push_error("CheckerRibbon: falta %s" % IMAGENES_JSON_PATH)
		return out
	var raw_text := FileAccess.get_file_as_string(IMAGENES_JSON_PATH)
	var parsed: Variant = JSON.parse_string(raw_text)
	if typeof(parsed) != TYPE_DICTIONARY:
		missing_assets.append(IMAGENES_JSON_PATH)
		push_error("CheckerRibbon: JSON inválido en %s" % IMAGENES_JSON_PATH)
		return out
	var data: Dictionary = parsed
	var piezas_raw: Variant = data.get("piezas", {})
	if typeof(piezas_raw) != TYPE_DICTIONARY:
		missing_assets.append(IMAGENES_JSON_PATH)
		push_error("CheckerRibbon: falta 'piezas' en %s" % IMAGENES_JSON_PATH)
		return out
	var piezas: Dictionary = piezas_raw
	for i in FRAMES:
		var key := "cuadros_%d" % i
		var entry_raw: Variant = piezas.get(key, null)
		if typeof(entry_raw) != TYPE_DICTIONARY:
			missing_assets.append(IMAGENES_JSON_PATH + ":" + key)
			push_error("CheckerRibbon: falta '%s' en %s" % [key, IMAGENES_JSON_PATH])
			return []
		var entry: Dictionary = entry_raw
		var hs_raw: Variant = entry.get("hotspot", null)
		if typeof(hs_raw) != TYPE_ARRAY or (hs_raw as Array).size() < 2:
			missing_assets.append(IMAGENES_JSON_PATH + ":" + key)
			push_error("CheckerRibbon: hotspot inválido para '%s' en %s" % [key, IMAGENES_JSON_PATH])
			return []
		var hs_arr: Array = hs_raw
		out.append(Vector2i(int(hs_arr[0]), int(hs_arr[1])))
	return out


func _load_texture(path: String) -> Texture2D:
	if path == "" or not ResourceLoader.exists(path):
		missing_assets.append(path)
		push_error("CheckerRibbon: falta la imagen %s" % path)
		return null
	return load(path) as Texture2D
