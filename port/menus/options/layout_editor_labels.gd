class_name LayoutEditorLabels
extends Node2D
## Textos de LayoutEditor junto a la pieza elegida: el número de tamaño y
## «WHEN AVAILABLE», colocados sin pisarse entre sí ni con el tirador.

const WHEN_AVAILABLE_TEXT := "WHEN AVAILABLE"
const LABEL_GAP := 2

var size_label := UiText.new()
var availability_label := UiText.new()


func _init() -> void:
	size_label.name = "SizeLabel"
	size_label.align = UiText.Align.CENTER
	size_label.selected = true
	size_label.visible = false
	add_child(size_label)

	availability_label.name = "AvailabilityLabel"
	availability_label.text = WHEN_AVAILABLE_TEXT
	availability_label.align = UiText.Align.CENTER
	availability_label.visible = false
	add_child(availability_label)


func texts() -> Array[UiText]:
	return [size_label, availability_label]


## piece_id vacío = sin textos. piece: rectángulo de la elegida; handle: el del
## tirador; bounds: lo que no se puede pasar.
func place(piece_id: String, piece: Rect2i, size_percent: int, handle: Rect2i, bounds: Rect2i) -> void:
	var shown := piece_id != ""
	var text_h := UiStyle.glyph_height() + 2 * UiStyle.TEXT_BOX_PAD
	size_label.visible = shown
	if shown:
		size_label.text = str(size_percent)
		var cx := _centered_x(piece, UiText.text_width(size_label.text), bounds)
		var ly := piece.position.y - text_h - LABEL_GAP
		if ly < bounds.position.y:
			ly = piece.end.y + LABEL_GAP
		ly = clampi(ly, bounds.position.y, bounds.end.y - text_h)
		size_label.position = Vector2(cx, ly)

	var show_availability := false
	if shown and piece_id != TouchLayout.STICK_ID:
		var def := TouchLayout.button_def(piece_id)
		show_availability = (not def.is_empty()) and (TouchLayout.is_situational(def) or not TouchLayout.is_button_enabled(def))
	availability_label.visible = show_availability
	if show_availability:
		var width := UiText.text_width(WHEN_AVAILABLE_TEXT)
		var cx := _centered_x(piece, width, bounds)
		@warning_ignore("integer_division")
		var left_x := cx - width / 2
		var y := _y_beside(piece, left_x, width, text_h, UiText.visible_rect(size_label), Rect2(handle), bounds)
		availability_label.position = Vector2(cx, y)


## Centro de un texto de `width` sobre la pieza, sin salirse de bounds.
static func _centered_x(piece: Rect2i, width: int, bounds: Rect2i) -> int:
	@warning_ignore("integer_division")
	var left := width / 2
	return clampi(roundi(float(piece.position.x) + float(piece.size.x) * 0.5),
			bounds.position.x + left, bounds.end.x - (width - left))


## Altura de un texto de `aw` x `ah` junto a la pieza: debajo si cabe y, si no,
## encima, sin pisar el número de tamaño (`size_r`) ni el tirador (`handle_r`).
static func _y_beside(
	piece_r: Rect2i, left_x: int, aw: int, ah: int, size_r: Rect2, handle_r: Rect2, bounds: Rect2i
) -> int:
	var max_y := bounds.end.y
	var min_y := bounds.position.y
	# Preferir debajo de la pieza.
	var below_y := piece_r.end.y + LABEL_GAP
	for _i in 3:
		var cand := Rect2(left_x, below_y, aw, ah)
		var next_y := below_y
		if size_r.size.x > 0.0 and cand.intersects(size_r):
			next_y = maxi(next_y, ceili(size_r.end.y) + LABEL_GAP)
		if handle_r.size.x > 0.0 and cand.intersects(handle_r):
			next_y = maxi(next_y, ceili(handle_r.end.y) + LABEL_GAP)
		if next_y == below_y:
			break
		below_y = next_y
	if below_y + ah <= max_y:
		return below_y

	# Si no cabe debajo, colocar encima.
	var above_y := piece_r.position.y - ah - LABEL_GAP
	for _i in 3:
		var cand := Rect2(left_x, above_y, aw, ah)
		var next_y := above_y
		if size_r.size.x > 0.0 and cand.intersects(size_r):
			next_y = mini(next_y, floori(size_r.position.y) - ah - LABEL_GAP)
		if handle_r.size.x > 0.0 and cand.intersects(handle_r):
			next_y = mini(next_y, floori(handle_r.position.y) - ah - LABEL_GAP)
		if next_y == above_y:
			break
		above_y = next_y
	if above_y >= min_y:
		return above_y

	return clampi(above_y, min_y, max_y - ah)
