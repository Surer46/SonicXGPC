class_name SpecialStageBackdrop
extends Node2D
## Capa 0 de las fases especiales: espacio, estrellas en tres planos y borde del
## planeta (#542-#544). Rellena cualquier relación de aspecto sin cortes ni huecos.

var view_size: Vector2i = Vector2i(
	int(SpecialStageConstants.BASE_VIEW_WIDTH),
	int(SpecialStageConstants.BASE_VIEW_HEIGHT)
)
var origin: Vector2 = Vector2.ZERO

var _space_tex: Texture2D = null
var _planet_tex: Texture2D = null
var _star_textures: Array[Texture2D] = []
var _star_offsets: Array[float] = [0.0, 0.0, 0.0]
var _left_fill_color: Color = Color.BLACK
var _right_fill_color: Color = Color.BLACK


func setup(p_view_size: Vector2i) -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_space_tex = SpecialStageAssets.get_texture(SpecialStageConstants.BACKDROP_SPACE_HANDLE)
	_planet_tex = SpecialStageAssets.get_texture(SpecialStageConstants.BACKDROP_PLANET_HANDLE)
	_star_textures = [
		SpecialStageAssets.get_texture(SpecialStageConstants.STARS_FAR_HANDLE),
		SpecialStageAssets.get_texture(SpecialStageConstants.STARS_MID_HANDLE),
		SpecialStageAssets.get_texture(SpecialStageConstants.STARS_BIG_HANDLE),
	]
	_sample_edge_colors()
	set_view_size(p_view_size)


func set_view_size(p_view_size: Vector2i) -> void:
	view_size = p_view_size
	origin = Vector2(
		floorf((float(view_size.x) - SpecialStageConstants.BASE_VIEW_WIDTH) * 0.5),
		floorf((float(view_size.y) - SpecialStageConstants.BASE_VIEW_HEIGHT) * 0.5)
	)
	queue_redraw()


func reset_scroll() -> void:
	_star_offsets = [0.0, 0.0, 0.0]
	queue_redraw()


func step_visual(dt: float) -> void:
	var speeds := [
		SpecialStageConstants.STARS_FAR_SPEED,
		SpecialStageConstants.STARS_MID_SPEED,
		SpecialStageConstants.STARS_BIG_SPEED,
	]
	var tile_h := SpecialStageConstants.STARS_TILE_H
	for i in 3:
		_star_offsets[i] = fposmod(_star_offsets[i] + float(speeds[i]) * dt, tile_h)
	queue_redraw()


func coverage_report() -> Dictionary:
	var vw := float(view_size.x)
	var vh := float(view_size.y)
	var planet_x := origin.x + SpecialStageConstants.BACKDROP_PLANET_X
	var planet_w := float(_planet_tex.get_width()) if _planet_tex != null else 0.0
	return {
		"full_view_rect": Rect2(Vector2.ZERO, Vector2(vw, vh)),
		"space_covers_left": origin.x <= 0.0 or _left_fill_color.a >= 0.99,
		"planet_covers_right": (planet_x + planet_w >= vw) or _right_fill_color.a >= 0.99,
		"stars_tiled_width": ceili(vw / SpecialStageConstants.STARS_TILE_W) + 1,
		"star_offsets": _star_offsets.duplicate(),
	}


func _sample_edge_colors() -> void:
	if _space_tex != null:
		var img := _space_tex.get_image()
		if img != null and img.get_width() > 0 and img.get_height() > 0:
			_left_fill_color = img.get_pixel(0, 0)
	if _planet_tex != null:
		var pimg := _planet_tex.get_image()
		if pimg != null and pimg.get_width() > 0 and pimg.get_height() > 0:
			_right_fill_color = pimg.get_pixel(pimg.get_width() - 1, pimg.get_height() / 2)


func _draw() -> void:
	var vw := float(view_size.x)
	var vh := float(view_size.y)
	draw_rect(Rect2(Vector2.ZERO, Vector2(vw, vh)), _left_fill_color, true)

	if _space_tex != null:
		var sw := float(_space_tex.get_width())
		draw_texture_rect(_space_tex, Rect2(origin.x, 0.0, sw, vh), false)

	_draw_star_layers(vw, vh)

	if _planet_tex != null:
		var px := origin.x + SpecialStageConstants.BACKDROP_PLANET_X
		var py := origin.y + SpecialStageConstants.BACKDROP_PLANET_Y
		var pw := float(_planet_tex.get_width())
		var ph := float(_planet_tex.get_height())
		draw_texture_rect(_planet_tex, Rect2(px, py, pw, ph), false)
		var right_edge := px + pw
		if right_edge < vw:
			draw_rect(Rect2(right_edge, 0.0, vw - right_edge, vh), _right_fill_color, true)


func _draw_star_layers(vw: float, vh: float) -> void:
	var tw := SpecialStageConstants.STARS_TILE_W
	var th := SpecialStageConstants.STARS_TILE_H
	var start_x := fposmod(origin.x, tw) - tw
	for i in _star_textures.size():
		var tex: Texture2D = _star_textures[i]
		if tex == null:
			continue
		var y0 := floorf(_star_offsets[i]) - th
		var x := start_x
		while x < vw:
			var y := y0
			while y < vh:
				draw_texture(tex, Vector2(x, y))
				y += th
			x += tw
