extends RefCounted
## Pruebas de A192: EXIT en el menú principal en PC y móvil, y fondo de los
## menús otra vez centrado en vistas más anchas que 427 px.

const MAIN_MENU_SCENE := preload("res://menus/main_menu/main_menu_screen.tscn")

const VIEW_16_9 := Vector2i(427, 240)
const VIEW_16_10 := Vector2i(384, 240)
const VIEW_4_3 := Vector2i(320, 224)
const ALL_VIEWS := [VIEW_16_9, VIEW_16_10, VIEW_4_3]
const TEST_CONFIG := "user://test_a192_settings.cfg"


static func _isolate() -> Dictionary:
	var prev_cfg := ScreenMode.config_path
	var prev_chars := UserSettings.playable_character_count
	ScreenMode.config_path = TEST_CONFIG
	DirAccess.remove_absolute(TEST_CONFIG)
	UserSettings.playable_character_count = UserSettings.PLAYABLE_CHARACTER_COUNT
	TouchAvailability.reset_runtime_state()
	TouchAvailability.force_mobile = false
	TouchAvailability.force_touchscreen = false
	UiInputHints.reset_runtime_state()
	GameProgress.reset_overrides()
	MenuRoutes.consume_main_menu_row()
	var s := UserSettings.active()
	s.reset_to_defaults()
	s.apply_all(null)
	return {"config_path": prev_cfg, "chars": prev_chars}


static func _restore(state: Dictionary) -> void:
	DirAccess.remove_absolute(TEST_CONFIG)
	ScreenMode.config_path = str(state["config_path"])
	UserSettings.playable_character_count = int(state["chars"])
	TouchAvailability.reset_runtime_state()
	UiInputHints.reset_runtime_state()
	GameProgress.reset_overrides()
	MenuRoutes.consume_main_menu_row()
	var s := UserSettings.active()
	s.reset_to_defaults()
	s.apply_all(null)


static func _key(keycode: Key, pressed := true) -> InputEventKey:
	var ev := InputEventKey.new()
	ev.physical_keycode = keycode
	ev.pressed = pressed
	return ev


static func _joy(btn: JoyButton, pressed := true) -> InputEventJoypadButton:
	var ev := InputEventJoypadButton.new()
	ev.button_index = btn
	ev.pressed = pressed
	return ev


static func _touch(pos: Vector2, pressed := true, index := 0, device := 0) -> InputEventScreenTouch:
	var ev := InputEventScreenTouch.new()
	ev.position = pos
	ev.pressed = pressed
	ev.index = index
	ev.device = device
	return ev


static func _make_menu(size: Vector2i = VIEW_16_9, mobile: Variant = false, settings: UserSettings = null) -> MainMenuScreen:
	var mm: MainMenuScreen = MAIN_MENU_SCENE.instantiate()
	mm.auto_step = false
	mm.auto_change_scene = false
	mm.auto_quit = false
	mm.setup(size, mobile, settings)
	return mm


static func _rects_overlap(rects: Array[Rect2]) -> String:
	for i in rects.size():
		for j in range(i + 1, rects.size()):
			if rects[i].intersects(rects[j]):
				return "solape entre %s y %s" % [str(rects[i]), str(rects[j])]
	return ""


static func _text_rect(t: UiText) -> Rect2:
	if t == null or not t.visible or t.text == "":
		return Rect2()
	var w := UiText.text_width(t.text)
	var h := UiStyle.glyph_height() + 2 * UiStyle.TEXT_BOX_PAD
	return Rect2(t.position.x + t.align_offset_x(), t.position.y, w, h)


## Pulsa EXIT con `mode` ("key", "pad" o "touch") y comprueba que emite
## quit_requested una sola vez. Devuelve "" si todo fue bien.
static func _probe_exit(size: Vector2i, mobile: bool, mode: String) -> String:
	TouchAvailability.force_mobile = mobile
	TouchAvailability.force_touchscreen = mobile
	UiInputHints.reset_runtime_state()
	var mm := _make_menu(size, mobile)
	var row_id := MainMenuScreen.ROW_ID_QUIT
	var ids := mm.visible_row_ids()
	var row_vis := ids.has(row_id)
	var label_node := mm.row_text_node(row_id)
	var label := label_node.text if label_node != null else ""
	var quit_calls: Array[int] = []
	mm.quit_requested.connect(func() -> void: quit_calls.append(1))

	var target := ids.find(row_id)
	var reached := false
	if mode == "touch":
		var hit := Rect2()
		if target >= 0:
			hit = mm.row_hit_rect(target)
		reached = hit.size != Vector2.ZERO
		if reached:
			mm.handle_input(_touch(hit.get_center(), true, 0, 0))
			mm.handle_input(_touch(hit.get_center(), false, 0, 0))
	else:
		var down: InputEvent = null
		var accept: InputEvent = null
		if mode == "key":
			down = _key(KEY_DOWN)
			accept = _key(KEY_ENTER)
		else:
			down = _joy(JOY_BUTTON_DPAD_DOWN)
			accept = _joy(JOY_BUTTON_A)
		for _i in ids.size():
			if mm.selected_row_id() == row_id:
				break
			mm.handle_input(down)
		reached = mm.selected_row_id() == row_id
		if reached:
			mm.handle_input(accept)

	mm.free()
	if not row_vis:
		return "%s/%s: EXIT no está en las filas visibles (%s)" % [str(size), mode, str(ids)]
	if label != "EXIT":
		return "%s/%s: la etiqueta es '%s', no EXIT" % [str(size), mode, label]
	if not reached:
		return "%s/%s: no se llegó a EXIT" % [str(size), mode]
	if quit_calls.size() != 1:
		return "%s/%s: quit_requested=%d, esperado 1" % [str(size), mode, quit_calls.size()]
	return ""


func test_exit_visible_y_activable_en_pc_y_movil() -> Variant:
	var st := _isolate()
	GameProgress.force_has_save = false
	GameProgress.force_completed_acts = 0
	GameProgress.force_debug_build = false
	var err := _probe_exit(VIEW_16_9, false, "key")
	if err == "":
		err = _probe_exit(VIEW_16_9, false, "pad")
	if err == "":
		err = _probe_exit(VIEW_16_9, true, "touch")
	if err == "":
		err = _probe_exit(VIEW_16_9, true, "pad")
	if err == "":
		err = _probe_exit(VIEW_16_9, true, "key")
	_restore(st)
	return true if err == "" else err


func test_exit_cabe_en_las_cuatro_vistas_con_tactil() -> Variant:
	var st := _isolate()
	UserSettings.playable_character_count = 2
	# Peor caso: CONTINUE, SOUND TEST (debug) y EXIT -> siete filas.
	GameProgress.force_has_save = true
	GameProgress.force_completed_acts = 0
	GameProgress.force_debug_build = true
	var s := UserSettings.active()
	TouchAvailability.force_mobile = true
	TouchAvailability.force_touchscreen = true
	UiInputHints.reset_runtime_state()
	var err := ""
	for view: Vector2i in [Vector2i(520, 240), VIEW_16_9, VIEW_16_10, VIEW_4_3]:
		var mm := _make_menu(view, true, s)
		var ids := mm.visible_row_ids()
		if not ids.has(MainMenuScreen.ROW_ID_QUIT):
			err = "%s: EXIT no visible con controles táctiles" % str(view)
			mm.free()
			break
		if ids.size() < 6:
			err = "%s: solo %d filas visibles" % [str(view), ids.size()]
			mm.free()
			break
		var bounds := Rect2(Vector2.ZERO, Vector2(view))
		var all_rects := mm.all_visible_rects()
		for r in all_rects:
			if not bounds.encloses(r):
				err = "%s: rect %s fuera de la vista" % [str(view), str(r)]
				break
		if err == "":
			var overlap := _rects_overlap(all_rects)
			if overlap != "":
				err = "%s: %s" % [str(view), overlap]
		if err == "":
			var header_r := mm.header().rect()
			for row_id in ids:
				var tr := _text_rect(mm.row_text_node(row_id))
				if tr.intersects(header_r):
					err = "%s: la fila %s toca el título" % [str(view), row_id]
					break
		if err == "":
			var exit_r := _text_rect(mm.row_text_node(MainMenuScreen.ROW_ID_QUIT))
			for touched in mm.touch_controls().occupied_rects():
				if exit_r.intersects(touched):
					err = "%s: EXIT queda bajo el control táctil %s" % [str(view), str(touched)]
					break
		if err == "":
			var first_y := mm.row_text_node(ids[0]).position.y
			if first_y < float(mm.header().bottom_y()) + 8.0:
				err = "%s: primera fila muy cerca del título (y=%s)" % [str(view), str(first_y)]
		mm.free()
		if err != "":
			break
	_restore(st)
	return true if err == "" else err


## Comprueba que la cinta no deja ver un extremo (hueco) dentro de la vista:
## la copia anterior a la primera y la siguiente a la última quedan fuera.
static func _ribbon_cover_error(r: CheckerRibbon, view: Vector2i) -> String:
	var tiles := r.get_tile_sprites()
	if tiles.is_empty():
		return "cinta sin tramos"
	var view_rect := Rect2i(Vector2i.ZERO, view)
	var size := r.tile_region().size
	var first := Rect2i(Vector2i(roundi(r.position.x + tiles[0].position.x), roundi(r.position.y + tiles[0].position.y)), size)
	var last := Rect2i(Vector2i(roundi(r.position.x + tiles[tiles.size() - 1].position.x), roundi(r.position.y + tiles[tiles.size() - 1].position.y)), size)
	if Rect2i(first.position - CheckerRibbon.TILE_STEP, size).intersects(view_rect):
		return "deja ver el extremo inferior/izquierdo (%s)" % str(first)
	if Rect2i(last.position + CheckerRibbon.TILE_STEP, size).intersects(view_rect):
		return "deja ver el extremo derecho/superior (%s)" % str(last)
	return ""


func test_fondo_y_cintas_centrados_en_520_y_576() -> Variant:
	var tex := load(UiStyle.MENU_FONDO_PATH) as Texture2D
	if tex == null:
		return "falta %s" % UiStyle.MENU_FONDO_PATH
	var src := tex.get_image()
	if src.get_format() != Image.FORMAT_RGBA8:
		src.convert(Image.FORMAT_RGBA8)
	var tex_w := src.get_width()
	var tex_h := src.get_height()

	var ref := MenuBackground.new()
	ref.auto_step = false
	ref.setup(Vector2i(tex_w, tex_h))
	var img_ref := ref.compose_image(Vector2i(tex_w, tex_h))
	var ref_primary: Array[Vector2] = []
	for r in ref.get_ribbons():
		ref_primary.append(r.primary_position())
	ref.free()

	var err := ""
	for width: int in [520, 576]:
		var vsize := Vector2i(width, tex_h)
		var bg := MenuBackground.new()
		bg.auto_step = false
		bg.setup(vsize)
		@warning_ignore("integer_division")
		var offset := (width - tex_w) / 2
		if not bg.covers_view(vsize):
			err = "ancho %d: covers_view() false (%s)" % [width, str(bg.fondo_rect())]
		if err == "" and bg.fondo_rect() != Rect2i(0, 0, width, tex_h):
			err = "ancho %d: fondo_rect=%s" % [width, str(bg.fondo_rect())]
		if err == "":
			var ribbons := bg.get_ribbons()
			for i in ribbons.size():
				var rel := ribbons[i].primary_position() - Vector2(offset, 0)
				if rel != ref_primary[i]:
					err = "ancho %d: cinta %d en %s, relativa %s (en 427 %s)" % [
						width, i, str(ribbons[i].primary_position()), str(rel), str(ref_primary[i])
					]
					break
				var cover := _ribbon_cover_error(ribbons[i], vsize)
				if cover != "":
					err = "ancho %d: cinta %d %s" % [width, i, cover]
					break
		if err == "":
			var img := bg.compose_image(vsize)
			for y in tex_h:
				for x in tex_w:
					if img.get_pixel(offset + x, y) != img_ref.get_pixel(x, y):
						err = "ancho %d: centro (%d,%d) distinto al de 427" % [width, offset + x, y]
						break
				if err != "":
					break
		if err == "":
			for r in bg.get_ribbons():
				r.visible = false
			var img_bg := bg.compose_image(vsize)
			for y in tex_h:
				for x in offset:
					if img_bg.get_pixel(x, y) != src.get_pixel(posmod(x - offset, 2), y):
						err = "ancho %d: hueco izquierdo (%d,%d) no repite las dos primeras columnas" % [
							width, x, y
						]
						break
				if err != "":
					break
				for x in range(offset + tex_w, width):
					if img_bg.get_pixel(x, y) != src.get_pixel(tex_w - 1, y):
						err = "ancho %d: hueco derecho (%d,%d) no repite la última columna" % [
							width, x, y
						]
						break
				if err != "":
					break
		bg.free()
		if err != "":
			return err
	return true


func test_vistas_de_427_384_y_320_sin_cambio() -> Variant:
	var tex := load(UiStyle.MENU_FONDO_PATH) as Texture2D
	if tex == null:
		return "falta %s" % UiStyle.MENU_FONDO_PATH
	var src := tex.get_image()
	if src.get_format() != Image.FORMAT_RGBA8:
		src.convert(Image.FORMAT_RGBA8)
	var err := ""
	for vsize: Vector2i in [VIEW_16_9, VIEW_16_10, VIEW_4_3]:
		var bg := MenuBackground.new()
		bg.auto_step = false
		bg.setup(vsize)
		var left := bg.get_node_or_null("FondoIzq") as Sprite2D
		var ext := bg.get_node_or_null("FondoExt") as Sprite2D
		if left != null and left.visible:
			err = "%s: FondoIzq no debería estar visible" % str(vsize)
		if err == "" and ext != null and ext.visible:
			err = "%s: FondoExt no debería estar visible" % str(vsize)
		for r in bg.get_ribbons():
			r.visible = false
		var img := bg.compose_image(vsize)
		bg.free()
		@warning_ignore("integer_division")
		var src_y0 := (src.get_height() - vsize.y) / 2
		if err == "":
			for y in vsize.y:
				for x in vsize.x:
					if img.get_pixel(x, y) != src.get_pixel(x, src_y0 + y):
						err = "%s: píxel (%d,%d) difiere del fondo original" % [str(vsize), x, y]
						break
				if err != "":
					break
		if err != "":
			return err
	return true
