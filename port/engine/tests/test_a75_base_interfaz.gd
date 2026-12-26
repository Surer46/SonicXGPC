extends RefCounted
## Pruebas de A75: base común de la interfaz (fuente, UiText, UiBar, MenuBackground).

const REQUIRED_GLYPHS := "ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789:<>()"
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
		var expected_frame := CheckerRibbon.frame_for_tick(t)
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


func _read_menu_cuadros_hotspots() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var path := MenuBackground.MENU_IMAGENES_JSON_PATH
	if not FileAccess.file_exists(path):
		return out
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if typeof(parsed) != TYPE_DICTIONARY:
		return out
	var piezas_raw: Variant = (parsed as Dictionary).get("piezas", {})
	if typeof(piezas_raw) != TYPE_DICTIONARY:
		return out
	var piezas: Dictionary = piezas_raw
	for i in UiStyle.MENU_CUADROS_FRAMES:
		var entry_raw: Variant = piezas.get("cuadros_%d" % i, null)
		if typeof(entry_raw) != TYPE_DICTIONARY:
			return []
		var hs_raw: Variant = (entry_raw as Dictionary).get("hotspot", null)
		if typeof(hs_raw) != TYPE_ARRAY or (hs_raw as Array).size() < 2:
			return []
		var hs_arr: Array = hs_raw
		out.append(Vector2i(int(hs_arr[0]), int(hs_arr[1])))
	return out


func test_menu_background_positions_follow_json_hotspots() -> Variant:
	var expected_hs := _read_menu_cuadros_hotspots()
	if expected_hs.size() != UiStyle.MENU_CUADROS_FRAMES:
		return "no se pudieron leer los %d hotspots desde imagenes.json" % UiStyle.MENU_CUADROS_FRAMES

	var bg := MenuBackground.new()
	bg.auto_step = false
	bg.setup(UiStyle.MENU_VIEW_WIDE)

	var err := ""
	var loaded_hs := bg.cuadros_hotspots()
	if loaded_hs != expected_hs:
		err = "hotspots cargados %s != esperados %s" % [str(loaded_hs), str(expected_hs)]

	var shared_tex := bg.cuadros_texture()
	if err == "" and shared_tex == null:
		err = "cuadros_texture() devolvió null"

	if err == "":
		for diag_idx in 2:
			for sp in bg.get_diagonal_sprites(diag_idx):
				if sp.texture != shared_tex:
					err = "diagonal %d no comparte una única textura" % diag_idx
					break
			if err != "":
				break

	var prev_frame := -1
	var prev_pos_a := Vector2(INF, INF)
	var prev_pos_b := Vector2(INF, INF)
	var seen_frames: Dictionary = {}
	if err == "":
		for t in 16:
			var f := CheckerRibbon.frame_for_tick(t)
			seen_frames[f] = true
			var sprites := bg.get_cuadros_sprites()
			var exp_a := Vector2(UiStyle.MENU_CUADROS_POS_A + expected_hs[0] - expected_hs[f])
			var exp_b := Vector2(UiStyle.MENU_CUADROS_POS_B + expected_hs[0] - expected_hs[f])
			if sprites[0].position != exp_a or sprites[1].position != exp_b:
				err = "tick %d cuadro %d: pos=(%s, %s) esperada=(%s, %s)" % [
					t, f, str(sprites[0].position), str(sprites[1].position), str(exp_a), str(exp_b)
				]
				break
			if prev_frame != -1 and f != prev_frame and (sprites[0].position == prev_pos_a or sprites[1].position == prev_pos_b):
				err = "tick %d cuadro %d: la posición no cambió respecto al cuadro anterior" % [t, f]
				break
			prev_frame = f
			prev_pos_a = sprites[0].position
			prev_pos_b = sprites[1].position
			bg.step()
	if err == "" and seen_frames.size() != UiStyle.MENU_CUADROS_FRAMES:
		err = "solo se recorrieron %d cuadros de %d" % [seen_frames.size(), UiStyle.MENU_CUADROS_FRAMES]

	bg.free()
	return true if err == "" else err


func test_menu_background_visible_image_changes_per_frame_and_loops() -> Variant:
	var bg := MenuBackground.new()
	bg.auto_step = false
	bg.setup(UiStyle.MENU_VIEW_WIDE)

	var err := ""
	var img_0 := bg.compose_image(UiStyle.MENU_VIEW_WIDE)
	if img_0 == null:
		err = "compose_image() devolvió null en tick 0"
	var data_0 := img_0.get_data() if img_0 != null else PackedByteArray()
	var prev_data := data_0
	var prev_frame := bg.current_frame()
	var changes := 0

	if err == "":
		for _step in 10:
			bg.step()
			var cur_frame := bg.current_frame()
			var cur_img := bg.compose_image(UiStyle.MENU_VIEW_WIDE)
			if cur_img == null:
				err = "compose_image() devolvió null en tick %d" % bg.tick
				break
			var cur_data := cur_img.get_data()
			if cur_frame != prev_frame:
				if cur_data == prev_data:
					err = "la imagen visible no cambió entre cuadro %d y cuadro %d (tick %d)" % [
						prev_frame, cur_frame, bg.tick
					]
					break
				changes += 1
			prev_frame = cur_frame
			prev_data = cur_data

	if err == "":
		if changes < UiStyle.MENU_CUADROS_FRAMES:
			err = "solo hubo %d cambios de imagen en 10 ticks" % changes
		elif bg.current_frame() != 0:
			err = "en tick %d se esperaba cuadro 0, obtenido %d" % [bg.tick, bg.current_frame()]
		elif prev_data != data_0:
			err = "la imagen visible al volver al cuadro 0 (tick %d) difiere del tick 0" % bg.tick

	bg.free()
	return true if err == "" else err


func test_menu_background_diagonals_reach_borders_in_both_views() -> Variant:
	var views := [UiStyle.MENU_VIEW_WIDE, UiStyle.MENU_VIEW_CLASSIC]
	for vsize in views:
		var bg := MenuBackground.new()
		bg.auto_step = false
		bg.setup(vsize)
		var err := ""
		var view_rect := Rect2i(Vector2i.ZERO, vsize)
		var tex := bg.cuadros_texture()
		var tex_size := Vector2i(tex.get_size()) if tex != null else Vector2i.ZERO

		if tex_size.x <= 0 or tex_size.y <= 0:
			err = "textura de cuadros inválida en vista %s" % str(vsize)

		if err == "":
			for t in 10:
				var f := bg.current_frame()
				for diag_idx in 2:
					var tiles := bg.get_diagonal_sprites(diag_idx)
					if tiles.is_empty():
						err = "vista %s tick %d diag %d sin tramos" % [str(vsize), t, diag_idx]
						break
					var rects: Array[Rect2i] = []
					var any_visible := false
					var tile_size := tex_size
					for sp in tiles:
						var pos := Vector2i(roundi(sp.position.x), roundi(sp.position.y))
						var sp_size := Vector2i(sp.region_rect.size) if sp.region_enabled else tex_size
						tile_size = sp_size
						var r := Rect2i(pos, sp_size)
						rects.append(r)
						if r.intersects(view_rect):
							any_visible = true
					if not any_visible:
						err = "vista %s cuadro %d diag %d no es visible" % [str(vsize), f, diag_idx]
						break
					for i in range(1, rects.size()):
						if rects[i].position - rects[i - 1].position != MenuBackground.CUADROS_TILE_STEP:
							err = "vista %s cuadro %d diag %d: paso entre copias distinto de %s" % [
								str(vsize), f, diag_idx, str(MenuBackground.CUADROS_TILE_STEP)
							]
							break
						if rects[i - 1].intersects(rects[i]):
							err = "vista %s cuadro %d diag %d: las copias se enciman" % [str(vsize), f, diag_idx]
							break
					if err != "":
						break
					var before_first := Rect2i(rects[0].position - MenuBackground.CUADROS_TILE_STEP, tile_size)
					if before_first.intersects(view_rect):
						err = "vista %s cuadro %d diag %d deja extremo inferior/izquierdo visible: %s" % [
							str(vsize), f, diag_idx, str(rects[0])
						]
						break
					var after_last := Rect2i(rects[rects.size() - 1].position + MenuBackground.CUADROS_TILE_STEP, tile_size)
					if after_last.intersects(view_rect):
						err = "vista %s cuadro %d diag %d deja extremo derecho/superior visible: %s" % [
							str(vsize), f, diag_idx, str(rects[rects.size() - 1])
						]
						break
				if err != "":
					break
				bg.step()

		bg.free()
		if err != "":
			return err
	return true
