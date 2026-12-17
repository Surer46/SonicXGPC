extends RefCounted
## Pruebas de A75: base común de la interfaz (fuente, UiText, UiBar, MenuBackground).

const REQUIRED_GLYPHS := "ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789:<>"
const PIECE_FILES := [
	"res://assets/ui/fuente/atlas.png",
	"res://assets/ui/fuente/fuente.json",
	"res://assets/ui/fuente/cursor.png",
	"res://assets/ui/fuente/linea_elegida.png",
	"res://assets/ui/fuente/linea.png",
	"res://assets/ui/fuente/encabezado_options.png",
]


func _color_eq(a: Color, b: Color) -> bool:
	return (
		a.r8 == b.r8
		and a.g8 == b.g8
		and a.b8 == b.b8
		and a.a8 == b.a8
	)


func test_assets_and_required_glyphs_exist() -> Variant:
	for path in PIECE_FILES:
		if not FileAccess.file_exists(path):
			return "falta el archivo %s" % path
	if not UiStyle.ensure_loaded():
		return "UiStyle.ensure_loaded() devolvió false"
	var atlas := UiStyle.atlas_image()
	if atlas == null or atlas.get_width() <= 0 or atlas.get_height() <= 0:
		return "atlas_image() inválido"
	for i in REQUIRED_GLYPHS.length():
		var ch := REQUIRED_GLYPHS.substr(i, 1)
		if not UiStyle.has_glyph(ch):
			return "falta glifo obligatorio '%s'" % ch
		var rect := UiStyle.glyph_rect(ch)
		if rect.size != Vector2i(7, 6):
			return "glifo '%s' mide %s, esperado (7, 6)" % [ch, str(rect.size)]
	return true


func test_text_widths_and_alignment() -> Variant:
	var cases := {
		"": 0,
		"A": 9,
		"AB": 17,
		"A B": 23,
		"SCREEN SIZE": 87,
		"PRESS ANY BUTTON": 125,
	}
	for label in cases.keys():
		var expected: int = cases[label]
		var actual := UiText.text_width(label)
		if actual != expected:
			return "text_width('%s')=%d, esperado %d" % [label, actual, expected]

	var node := UiText.new()
	node.text = "PRESS ANY BUTTON"
	node.align = UiText.Align.LEFT
	var off_l := node.align_offset_x()
	node.align = UiText.Align.CENTER
	var off_c := node.align_offset_x()
	node.align = UiText.Align.RIGHT
	var off_r := node.align_offset_x()
	node.free()
	if off_l != 0 or off_c != -62 or off_r != -125:
		return "offsets de alineación inválidos: L=%d C=%d R=%d" % [off_l, off_c, off_r]
	return true


func test_text_unknown_char_does_not_crash() -> Variant:
	var img_unknown := UiText.compose_image_for("A?B", false)
	var img_clean := UiText.compose_image_for("AB", false)
	if img_unknown == null or img_clean == null:
		return "compose_image_for devolvió null"
	if img_unknown.get_size() != img_clean.get_size():
		return "tamaño con carácter desconocido %s != %s" % [
			str(img_unknown.get_size()), str(img_clean.get_size())
		]
	if img_unknown.get_data() != img_clean.get_data():
		return "imagen con carácter desconocido difiere de 'AB'"
	return true


func test_text_pixels_match_font_data() -> Variant:
	var atlas := UiStyle.atlas_image()
	if atlas == null:
		return "sin atlas"
	var bg := UiStyle.color_fondo()
	var transparent := Color(0, 0, 0, 0)

	for is_selected in [false, true]:
		var node := UiText.new()
		node.text = "A 1"
		node.selected = is_selected
		var img := node.compose_image()
		node.free()
		if img == null:
			return "compose_image devolvió null (selected=%s)" % str(is_selected)
		if img.get_size() != Vector2i(23, 8):
			return "tamaño de 'A 1' = %s, esperado (23, 8)" % str(img.get_size())

		var grad := UiStyle.gradient_selected() if is_selected else UiStyle.gradient_normal()
		var rect_a := UiStyle.glyph_rect("A")
		var rect_1 := UiStyle.glyph_rect("1")

		for y in 8:
			for x in 23:
				var expected: Color
				if x >= 9 and x <= 13:
					# Espacio entre palabras: sin caja de fondo.
					expected = transparent
				elif x >= 1 and x <= 7 and y >= 1 and y <= 6:
					var lit := atlas.get_pixel(rect_a.position.x + (x - 1), rect_a.position.y + (y - 1)).a > 0.5
					expected = grad[y - 1] if lit else bg
				elif x >= 15 and x <= 21 and y >= 1 and y <= 6:
					var lit := atlas.get_pixel(rect_1.position.x + (x - 15), rect_1.position.y + (y - 1)).a > 0.5
					expected = grad[y - 1] if lit else bg
				else:
					# Borde de 1 px de la caja de fondo alrededor de cada palabra.
					expected = bg
				var actual := img.get_pixel(x, y)
				if not _color_eq(actual, expected):
					return "UiText selected=%s píxel (%d,%d) = %s, esperado %s" % [
						str(is_selected), x, y, str(actual), str(expected)
					]
	return true


func test_bar_pixels_match_style_data() -> Variant:
	if not UiStyle.ensure_loaded():
		return "UiStyle no cargó"
	var border_col := UiStyle.color_fondo()
	var empty_col := UiStyle.color_vacio_barra()

	var cases := [
		{"value": 0, "selected": false},
		{"value": 11, "selected": true},
		{"value": 16, "selected": false},
	]
	for cfg in cases:
		var bar := UiBar.new()
		bar.value = int(cfg["value"])
		bar.selected = bool(cfg["selected"])
		var img := bar.compose_image()
		var val := bar.value
		var sel := bar.selected
		bar.free()
		if img == null:
			return "UiBar.compose_image() devolvió null"
		if img.get_size() != Vector2i(112, 10):
			return "tamaño de barra = %s, esperado (112, 10)" % str(img.get_size())

		var grad := UiStyle.gradient_selected() if sel else UiStyle.gradient_normal()
		for seg in 16:
			var x0 := seg * 7
			for y in 10:
				for lx in 7:
					var expected: Color
					if lx == 0 or lx == 6 or y == 0 or y == 9:
						expected = border_col
					elif seg < val:
						var ry := y - 1
						var grad_idx := int(ry * grad.size() / 8)
						expected = grad[grad_idx]
					else:
						expected = empty_col
					var actual := img.get_pixel(x0 + lx, y)
					if not _color_eq(actual, expected):
						return "UiBar val=%d sel=%s seg=%d (%d,%d) = %s, esperado %s" % [
							val, str(sel), seg, lx, y, str(actual), str(expected)
						]
	return true


func test_menu_background_covers_both_views_and_steps_deterministically() -> Variant:
	var bg_a := MenuBackground.new()
	bg_a.auto_step = false
	bg_a.setup(UiStyle.MENU_VIEW_WIDE)
	var missing_a := bg_a.missing_assets.duplicate()
	var covers_wide := bg_a.covers_view(UiStyle.MENU_VIEW_WIDE)
	var rect_wide := bg_a.fondo_rect()

	bg_a.view_size = UiStyle.MENU_VIEW_CLASSIC
	var covers_classic := bg_a.covers_view(UiStyle.MENU_VIEW_CLASSIC)
	var rect_classic := bg_a.fondo_rect()
	var sprites := bg_a.get_cuadros_sprites()
	var sprite_count := sprites.size()
	var same_pos := sprite_count == 2 and sprites[0].position == sprites[1].position

	var bg_b := MenuBackground.new()
	bg_b.auto_step = false
	bg_b.setup(UiStyle.MENU_VIEW_CLASSIC)

	var frame_mismatch := ""
	for t in 36:
		var expected_frame := int(t / 4) % 8
		if bg_a.current_frame() != expected_frame or bg_b.current_frame() != expected_frame:
			frame_mismatch = "tick %d: frame_a=%d frame_b=%d esperado=%d" % [
				t, bg_a.current_frame(), bg_b.current_frame(), expected_frame
			]
			break
		if bg_a.get_cuadros_sprites()[0].texture != bg_b.get_cuadros_sprites()[0].texture:
			frame_mismatch = "tick %d: texturas distintas entre instancias" % t
			break
		bg_a.step()
		bg_b.step()

	bg_a.free()
	bg_b.free()

	if not missing_a.is_empty():
		return "faltan imágenes de MenuBackground: %s" % str(missing_a)
	if not covers_wide:
		return "no cubre 427x240: fondo_rect=%s" % str(rect_wide)
	if not covers_classic:
		return "no cubre 320x224: fondo_rect=%s" % str(rect_classic)
	if sprite_count != 2 or same_pos:
		return "se esperaban 2 diagonales distintas, count=%d same_pos=%s" % [
			sprite_count, str(same_pos)
		]
	if frame_mismatch != "":
		return frame_mismatch
	return true
