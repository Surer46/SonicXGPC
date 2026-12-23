extends RefCounted
## A168: menús, OPTIONS y pausa en el modo adaptativo ("auto"): fondo completo,
## textos y controles dentro del área segura, pulsaciones y modo de fábrica.

const WIDTHS: Array[int] = [384, 427, 520, 576]
const CONFIG := "user://test_a168_settings.cfg"
## Escala de la pantalla simulada respecto a la vista.
const SCALE := 4
## Márgenes simulados del área segura, en píxeles de vista.
const SAFE_SIDE := 24
const SAFE_TOP := 4
const SAFE_BOTTOM := 8

const AUTO := ScreenMode.Aspect.ASPECT_AUTO


static func _isolate(mobile := false) -> Dictionary:
	var state := {"config": ScreenMode.config_path}
	ScreenMode.config_path = CONFIG
	DirAccess.remove_absolute(CONFIG)
	TouchAvailability.reset_runtime_state()
	TouchAvailability.force_mobile = mobile
	TouchAvailability.force_touchscreen = mobile
	UiInputHints.reset_runtime_state()
	UserSettings.active().reset_to_defaults()
	return state


static func _restore(state: Dictionary) -> void:
	DirAccess.remove_absolute(CONFIG)
	ScreenMode.config_path = str(state["config"])
	ScreenMode.screen_size_override = Vector2i.ZERO
	ScreenMode.safe_area_override = Rect2i()
	TouchAvailability.reset_runtime_state()
	UiInputHints.reset_runtime_state()
	MenuRoutes.consume_main_menu_row()
	ScreenMode.select(ScreenMode.DEFAULT_ASPECT)
	UserSettings.active().reset_to_defaults()
	UserSettings.active().apply_all(null)
	ScreenMode.select(ScreenMode.DEFAULT_ASPECT)


## Modo auto en una pantalla de esa vista, con cámara y esquinas simuladas.
static func _phone(width: int) -> Vector2i:
	var view := Vector2i(width, 240)
	ScreenMode.screen_size_override = view * SCALE
	ScreenMode.safe_area_override = Rect2i(
		Vector2i(SAFE_SIDE, SAFE_TOP) * SCALE,
		Vector2i(width - 2 * SAFE_SIDE, 240 - SAFE_TOP - SAFE_BOTTOM) * SCALE
	)
	UserSettings.active().aspect = AUTO
	ScreenMode.select(AUTO)
	return view


static func _safe(width: int) -> Rect2:
	return Rect2(SAFE_SIDE, SAFE_TOP, width - 2 * SAFE_SIDE, 240 - SAFE_TOP - SAFE_BOTTOM)


static func _shown(node: Node, root: Node) -> bool:
	var at := node
	while at != null and at != root:
		if (at is CanvasItem and not (at as CanvasItem).visible) \
				or (at is CanvasLayer and not (at as CanvasLayer).visible):
			return false
		at = at.get_parent()
	return true


static func _origin(node: Node, root: Node) -> Vector2:
	var out := Vector2.ZERO
	var at := node
	while at != null and at != root:
		if at is Node2D:
			out += (at as Node2D).position
		at = at.get_parent()
	return out


## Todo lo legible o tocable que se ve bajo root: textos, guías y táctiles.
static func _rects(root: Node, node: Node = null) -> Array[Rect2]:
	var out: Array[Rect2] = []
	var at := node if node != null else root
	if at != root and not _shown(at, root):
		return out
	if at is MenuTouchControls:
		out.append_array((at as MenuTouchControls).occupied_rects())
		return out
	if at is UiText and (at as UiText).text != "":
		var t := at as UiText
		out.append(Rect2(_origin(t, root) + Vector2(t.align_offset_x(), 0),
				Vector2(UiText.text_width(t.text), UiStyle.glyph_height() + 2 * UiStyle.TEXT_BOX_PAD)))
	for child in at.get_children():
		out.append_array(_rects(root, child))
	return out


static func _check(label: String, rects: Array[Rect2], width: int) -> String:
	if rects.is_empty():
		return "%s %d: sin nada que comprobar" % [label, width]
	var safe := _safe(width)
	for i in rects.size():
		if not safe.encloses(rects[i]):
			return "%s %d: %s fuera del área segura %s" % [label, width, str(rects[i]), str(safe)]
		for j in range(i + 1, rects.size()):
			if rects[i].intersects(rects[j]):
				return "%s %d: %s pisa %s" % [label, width, str(rects[i]), str(rects[j])]
	return ""


## Primera columna de la fila y que ningún sprite visible cubre; -1 si ninguna.
static func _gap(root: Node, y: int, width: int) -> int:
	var spans: Array[Rect2] = []
	for node in root.find_children("*", "Sprite2D", true, false):
		var sprite := node as Sprite2D
		if sprite.texture == null or not _shown(sprite, root):
			continue
		var size := sprite.region_rect.size if sprite.region_enabled else sprite.texture.get_size()
		spans.append(Rect2(_origin(sprite, root) + sprite.offset, size * sprite.scale))
	for x in width:
		var covered := false
		for span in spans:
			if span.has_point(Vector2(x + 0.5, y + 0.5)):
				covered = true
				break
		if not covered:
			return x
	return -1


static func _background_error(label: String, bg: MenuBackground, width: int) -> String:
	if not bg.covers_view(Vector2i(width, 240)):
		return "%s %d: fondo %s" % [label, width, str(bg.fondo_rect())]
	for y: int in [0, 120, 239]:
		var x := _gap(bg, y, width)
		if x >= 0:
			return "%s %d: hueco en (%d, %d)" % [label, width, x, y]
	return ""


static func _click(at: Vector2) -> InputEventMouseButton:
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = true
	ev.position = at
	return ev


## Toque completo en el menú principal, con el carrusel ya asentado.
static func _tap(menu: MainMenuScreen, at: Vector2) -> void:
	for pressed: bool in [true, false]:
		var ev := InputEventScreenTouch.new()
		ev.pressed = pressed
		ev.position = at
		menu.handle_input(ev)
	menu.touch_view().advance(1.0)


static func _key(key: Key) -> InputEventKey:
	var ev := InputEventKey.new()
	ev.physical_keycode = key
	ev.keycode = key
	ev.pressed = true
	return ev


func test_a_menus_con_fondo_completo_y_area_segura() -> Variant:
	for mobile: bool in [false, true]:
		for width: int in WIDTHS:
			var state := _isolate(mobile)
			var view := _phone(width)
			var s := UserSettings.active()
			var error := ""
			var main := MainMenuScreen.new()
			main.setup(view, mobile, s)
			error += _background_error("menú", main.background(), width)
			error += _check("menú", main.all_visible_rects(), width)
			main.free()
			var act := ActSelectScreen.new()
			act.setup(view, mobile, s)
			error += _background_error("act select", act._background, width)
			error += _check("act select", _rects(act), width)
			act.free()
			var sound := SoundTestScreen.new()
			sound.setup(view, mobile, s)
			error += _background_error("sound test", sound._background, width)
			error += _check("sound test", sound.all_visible_rects(), width)
			sound.free()
			var data := DataSelectScreen.new()
			data.setup(view, mobile, s)
			error += _background_error("data select", data._background, width)
			# Las tarjetas vecinas asoman a propósito: se mira la elegida y el resto.
			var rects: Array[Rect2] = []
			for node: Node in [data.chrome_node(), data.input_hints(), data.touch_controls()]:
				rects.append_array(_rects(data, node))
			error += _check("data select", rects, width)
			var chrome = data.chrome_node()
			var bar: Rect2 = chrome.indicator_bar_rect()
			if not _safe(width).encloses(bar):
				error += "data select %d: indicador %s" % [width, str(bar)]
			for arrow: Sprite2D in [chrome._left_arrow, chrome._right_arrow]:
				if arrow.visible and not _safe(width).encloses(Rect2(arrow.position, arrow.texture.get_size())):
					error += "data select %d: flecha en %s" % [width, str(arrow.position)]
			data.free()
			_restore(state)
			if error != "":
				return "móvil=%s %s" % [str(mobile), error]
	return true


func test_b_options_y_editores() -> Variant:
	for mobile: bool in [false, true]:
		for width: int in WIDTHS:
			var state := _isolate(mobile)
			var view := _phone(width)
			var s := UserSettings.active()
			var error := ""
			var options := OptionsScreen.new()
			options.setup(view, mobile, s, CONFIG)
			for tab in 3:
				error += _background_error("options", options.background(), width)
				error += _check("options pestaña %d" % tab, options.all_visible_text_rects(), width)
				options._switch_tab(1)
			options.selected_tab = 1
			options._open_touch_page()
			error += _check("options táctil", options.all_visible_text_rects(), width)
			options.free()
			for mode: LayoutEditor.Mode in [LayoutEditor.Mode.CONTROLS, LayoutEditor.Mode.HUD]:
				var editor := LayoutEditor.new()
				editor.setup(mode, view, s, HudLayout.MOBILE)
				var texts: Array[Rect2] = []
				for node in editor._ui_layer.get_children():
					if node is UiText and (node == editor.title_node() or str(node.name).begins_with("Btn_")):
						texts.append_array(_rects(editor, node))
				error += _check("editor %d" % mode, texts, width)
				if editor._darken_rect.size != Vector2(view):
					error += "editor %d: oscurecido %s" % [width, str(editor._darken_rect.size)]
				if mode == LayoutEditor.Mode.CONTROLS:
					for id in editor.piece_ids():
						var rect := editor.piece_rect(id)
						if not _safe(width).encloses(Rect2(rect)) or rect != editor.preview_touch().piece_rect(id):
							error += "editor %d: %s en %s y se ve en %s" % [width, id, str(rect),
									str(editor.preview_touch().piece_rect(id))]
				editor.free()
			_restore(state)
			if error != "":
				return "móvil=%s %s" % [str(mobile), error]
	return true


func test_c_pausa() -> Variant:
	for mobile: bool in [false, true]:
		for width: int in WIDTHS:
			var state := _isolate(mobile)
			var view := _phone(width)
			var pause := PauseMenu.new()
			pause.options_factory = func() -> Node2D: return PauseOptionsPanel.new()
			# Montado con otra vista: al abrir toma la de la pantalla.
			pause.setup(Vector2i(427, 240), UserSettings.active(), mobile)
			pause.open()
			var error := ""
			var box := pause.get_node("Root/Box")
			# El adaptativo redondea a par: 427 da 428.
			var wanted := ScreenMode.size_of(AUTO)
			# Con la vista táctil (A211) el fondo es el suyo, no el velo.
			var shown: Vector2i = pause.touch_view().background().view_size if mobile else box.view
			if pause.view_size != wanted or shown != wanted or wanted.x - view.x > 1:
				error += "pausa %d: vista %s, fondo %s" % [width, str(pause.view_size), str(shown)]
			if mobile:
				# Vista táctil (A211): se miden sus zonas de toque y se toca, no se hace clic.
				var touch_view := pause.touch_view()
				touch_view.advance(1.0)
				var zones: Array[Rect2] = [touch_view.thumbnail_rect()]
				for id in pause.row_ids():
					zones.append(pause.row_hit_rect(id))
				zones.append_array(touch_view.place_rects())
				error += _check("pausa táctil", zones, width)
				for pressed: bool in [true, false]:
					var ev := InputEventScreenTouch.new()
					ev.pressed = pressed
					ev.position = pause.row_hit_rect("options").get_center()
					pause.handle_input(ev)
			else:
				error += _check("pausa", _rects(pause), width)
				pause.handle_input(_click(pause.row_hit_rect("options").get_center()))
			if pause.screen() != PauseMenu.Screen.OPTIONS:
				error += "pausa %d: el clic no abrió OPTIONS" % width
			else:
				var panel := pause.options_panel() as PauseOptionsPanel
				var rects := panel.text_rects()
				rects.append_array(_rects(pause, pause.input_hints()))
				rects.append_array(_rects(pause, pause.touch_controls()))
				error += _check("pausa options", rects, width)
			pause.free()
			_restore(state)
			if error != "":
				return "móvil=%s %s" % [str(mobile), error]
	return true


func test_d_presentacion_y_titulo() -> Variant:
	for width: int in WIDTHS:
		var state := _isolate(false)
		var view := _phone(width)
		var error := ""
		var title := TitleScreen.new()
		title.auto_change_scene = false
		title.setup(view, true)
		for _i in TitleScreen.FADE_IN_TICKS + 1:
			title.step()
		error += _check("título", _rects(title), width)
		# El mar corre hasta pararse: el fondo no puede quedar corto en ningún momento.
		for tick in 1700:
			title.step()
			if tick % 25 == 0:
				for y: int in [60, 180, 239]:
					var x := _gap(title.backdrop(), y, width)
					if x >= 0 and error == "":
						error += "título %d: hueco en (%d, %d), tick %d" % [width, x, y, title.tick]
		if not title.backdrop().sea_stopped:
			error += "título: el mar no llegó a pararse"
		title.free()

		var sega := IntroSega.new()
		sega.setup(view, false)
		for y: int in [0, 120, 239]:
			var x := _gap(sega, y, width)
			if x >= 0:
				error += "SEGA %d: hueco en (%d, %d)" % [width, x, y]
		for i in IntroSega.RUNNERS.size():
			var turned := sega.runner_position(i, sega.turn_tick(i)).x
			var reference := IntroSega.new()
			reference.setup(Vector2i(427, 240), false)
			var original := reference.runner_position(i, reference.turn_tick(i)).x
			reference.free()
			var wanted := original + maxi(width - 427, 0)
			if absf(turned - wanted) > 1.0:
				error += "SEGA %d: corredor %d vuelve en %s, no en %s" % [width, i, turned, wanted]
		sega.free()

		var intro := IntroScreen.new()
		intro.auto_step = false
		intro.auto_change_scene = false
		intro.setup(view, false, 1)
		var cards := [
			{"phase": IntroScreen.Phase.AUTHORS, "label": "cartel autores", "area": Rect2(147, 67, 133, 99)},
			{"phase": IntroScreen.Phase.CHARACTERS, "label": "cartel personajes", "area": Rect2(120, 57, 191, 127)},
		]
		var max_ticks := IntroScreen.SEGA_DURATION + IntroScreen.AUTHORS_DURATION + IntroScreen.CHARACTERS_DURATION
		for entry: Dictionary in cards:
			var target_phase: IntroScreen.Phase = entry["phase"]
			while intro.tick < max_ticks and (intro.phase != target_phase or not intro.card_sprite().visible):
				intro.step()
			var card := intro.card_sprite()
			if intro.phase != target_phase or not card.visible or card.texture == null:
				error += "%s %d: no se mostró en fase %d (tick %d)" % [entry["label"], width, intro.phase, intro.tick]
			else:
				var area: Rect2 = entry["area"]
				var text_rect := Rect2(card.position + area.position * card.scale, area.size * card.scale)
				error += _check(str(entry["label"]), [text_rect], width)
		intro.free()
		_restore(state)
		if error != "":
			return error
	return true


func test_e_pulsaciones() -> Variant:
	var state := _isolate(true)
	var view := _phone(576)
	var s := UserSettings.active()
	var requested: Array = []
	var main := MainMenuScreen.new()
	main.auto_change_scene = false
	main.scene_requested.connect(func(path: String) -> void: requested.append(path))
	main.setup(view, true, s)
	var carousel := main.touch_view()
	_tap(main, carousel.back_button().position)
	var back_touched := requested == [MenuRoutes.TITLE_SCENE]
	var index := main.visible_row_ids().find(MainMenuScreen.ROW_ID_OPTIONS)
	requested.clear()
	for i in range(1, index + 1):
		_tap(main, carousel.medal(i).position)
	_tap(main, carousel.medal(index).position)
	var opened := requested.duplicate()
	main.free()
	var data := DataSelectScreen.new()
	data.setup(view, true, s)
	var bar: Rect2 = data.chrome_node().indicator_bar_rect()
	data.handle_input(_click(Vector2(bar.end.x - 6, bar.get_center().y)))
	var column := data.selected_column
	data.free()
	_restore(state)
	if not back_touched:
		return "el botón BACK táctil no respondió donde se ve"
	if opened != [MenuRoutes.OPTIONS_SCENE]:
		return "toque en OPTIONS: %s" % str(opened)
	if column != DataSelectScreen.COL_DELETE:
		return "clic en el indicador: columna %d" % column
	return true


func test_f_modo_de_fabrica() -> Variant:
	var got := []
	for mobile: bool in [true, false]:
		var state := _isolate(mobile)
		var s := UserSettings.new()
		s.load_from(CONFIG)
		got.append([ScreenMode.load_config(), s.aspect])
		ScreenMode.save_config(ScreenMode.Aspect.ASPECT_4_3)
		s = UserSettings.new()
		s.load_from(CONFIG)
		got.append([ScreenMode.load_config(), s.aspect])
		_restore(state)
	var saved := [ScreenMode.Aspect.ASPECT_4_3, ScreenMode.Aspect.ASPECT_4_3]
	var factory := [ScreenMode.Aspect.ASPECT_16_9, ScreenMode.Aspect.ASPECT_16_9]
	if got != [[AUTO, AUTO], saved, factory, saved]:
		return "fábrica y guardado (móvil, PC): %s" % str(got)
	return true


func test_g_cambio_en_vivo() -> Variant:
	var state := _isolate(false)
	_phone(520)
	var s := UserSettings.active()
	s.aspect = ScreenMode.Aspect.ASPECT_16_9
	ScreenMode.select(s.aspect)
	var options := OptionsScreen.new()
	options.setup(Vector2i(427, 240), false, s, CONFIG)
	var got := []
	for key: Key in [KEY_LEFT, KEY_RIGHT, KEY_RIGHT, KEY_RIGHT, KEY_RIGHT]:
		options.handle_input(_key(key))
		got.append([options.option_row("screen_size").value_text, options.view_size.x,
				options.background().covers_view(options.view_size)])
	var saved := ScreenMode.load_config()
	options.free()
	_restore(state)
	var wanted := [["AUTO", 520, true], ["16:9", 427, true], ["16:10", 384, true],
			["4:3", 320, true], ["AUTO", 520, true]]
	if got != wanted:
		return "ciclo: %s" % str(got)
	if saved != AUTO:
		return "no se guardó AUTO: %d" % saved
	return true


## Un margen superior grande baja el encabezado de los menús.
func test_i_encabezado_bajo_el_margen_superior() -> Variant:
	var state := _isolate(false)
	var view := _phone(520)
	ScreenMode.safe_area_override = Rect2i(0, 16 * SCALE, view.x * SCALE, 224 * SCALE)
	var header := MenuHeader.new()
	header.layout(view)
	var y := header.position.y
	header.free()
	_restore(state)
	return true if y == 16.0 else "encabezado en y=%s con margen superior 16" % str(y)


## La presentación sigue a la ventana: plegar o girar con ella en marcha.
func test_j_presentacion_sigue_a_la_ventana() -> Variant:
	var state := _isolate(false)
	var intro := IntroScreen.new()
	intro.auto_step = false
	intro.auto_change_scene = false
	intro.setup(_phone(427), false, 1)
	var error := ""
	for width: int in [576, 384]:
		var view := _phone(width)
		intro.step()
		if intro.view_size != view or intro.cover_rect().size != Vector2(view):
			error += "%d: vista %s, fundido %s. " % [width, str(intro.view_size), str(intro.cover_rect().size)]
		for y: int in [0, 120, 239]:
			var x := _gap(intro.sega(), y, width)
			if x >= 0:
				error += "%d: hueco SEGA en (%d, %d). " % [width, x, y]
		if intro.title_screen().view_size != view:
			error += "%d: título en %s. " % [width, str(intro.title_screen().view_size)]
	intro.free()
	_restore(state)
	return true if error == "" else error


func test_h_modos_fijos_como_antes() -> Variant:
	var state := _isolate(true)
	ScreenMode.screen_size_override = Vector2i(2304, 960)
	ScreenMode.safe_area_override = Rect2i(96, 16, 2112, 912)
	var error := ""
	for view: Vector2i in [Vector2i(427, 240), Vector2i(384, 240), Vector2i(320, 224)]:
		ScreenMode.select(ScreenMode.aspect_for_screen(view))
		var controls := MenuTouchControls.new()
		controls.setup(view, UserSettings.active())
		var wanted := TouchLayout.base_rect_for(TouchLayout.STICK_ID, view,
				UserSettings.active().effective_touch_size(ScreenMode.aspect_for_width(view.x), TouchLayout.STICK_ID))
		if controls.piece_rect(TouchLayout.STICK_ID) != wanted:
			error += "%s: palanca en %s" % [str(view), str(controls.piece_rect(TouchLayout.STICK_ID))]
		controls.free()
	_restore(state)
	return true if error == "" else error


## A173/A192: en vistas más anchas que el fondo (520, 576), el fondo vuelve a
## estar centrado: el hueco izquierdo repite las dos primeras columnas y el
## derecho la última, sin espejo; en 427/384/320 no cambia.
func test_k_fondo_centrado_sin_espejo() -> Variant:
	var src_tex := load(UiStyle.MENU_FONDO_PATH) as Texture2D
	if src_tex == null:
		return "falta %s" % UiStyle.MENU_FONDO_PATH
	var src_img := src_tex.get_image()
	if src_img.get_format() != Image.FORMAT_RGBA8:
		src_img.convert(Image.FORMAT_RGBA8)
	var tex_w := src_img.get_width()
	var tex_h := src_img.get_height()

	var bg_ref := MenuBackground.new()
	bg_ref.auto_step = false
	bg_ref.setup(Vector2i(tex_w, tex_h))
	for r in bg_ref.get_ribbons():
		r.visible = false
	var img_ref := bg_ref.compose_image(Vector2i(tex_w, tex_h))
	bg_ref.free()

	var error := ""
	# Vistas más anchas: los 427 px centrales idénticos, izquierda con las dos
	# primeras columnas alternadas, derecha con la última columna, sin flip_h.
	for width: int in [520, 576]:
		var vsize := Vector2i(width, tex_h)
		var bg := MenuBackground.new()
		bg.auto_step = false
		bg.setup(vsize)
		@warning_ignore("integer_division")
		var offset := (width - tex_w) / 2
		if not bg.covers_view(vsize):
			error += "ancho %d: covers_view() false, rect=%s. " % [width, str(bg.fondo_rect())]
		if bg.fondo_rect() != Rect2i(0, 0, width, tex_h):
			error += "ancho %d: fondo_rect=%s. " % [width, str(bg.fondo_rect())]
		for node in bg.find_children("*", "Sprite2D", true, false):
			if (node as Sprite2D).flip_h:
				error += "ancho %d: sprite %s tiene flip_h=true. " % [width, node.name]
		for r in bg.get_ribbons():
			r.visible = false
		var img := bg.compose_image(vsize)
		bg.free()
		for y in tex_h:
			for x in tex_w:
				if img.get_pixel(offset + x, y) != img_ref.get_pixel(x, y):
					error += "ancho %d: centro (%d,%d) distinto al de 427. " % [width, offset + x, y]
					break
			if error != "":
				break
			for x in offset:
				if img.get_pixel(x, y) != src_img.get_pixel(posmod(x - offset, 2), y):
					error += "ancho %d: relleno izquierdo (%d,%d) no repite las dos primeras columnas. " % [
						width, x, y
					]
					break
			if error != "":
				break
			var edge_col := src_img.get_pixel(tex_w - 1, y)
			for x in range(offset + tex_w, width):
				if img.get_pixel(x, y) != edge_col:
					error += "ancho %d: relleno derecho (%d,%d)=%s distinto a columna de borde %s. " % [
						width, x, y, str(img.get_pixel(x, y)), str(edge_col)
					]
					break
			if error != "":
				break
		if error != "":
			return error

	# Vistas 427, 384 y 320: imagen idéntica al fondo original alineado en x=0, centrado en Y.
	for vsize: Vector2i in [Vector2i(427, 240), Vector2i(384, 240), Vector2i(320, 224)]:
		var bg := MenuBackground.new()
		bg.auto_step = false
		bg.setup(vsize)
		if not bg.covers_view(vsize):
			error += "%s: covers_view() false. " % str(vsize)
		var ext := bg.get_node_or_null("FondoExt") as Sprite2D
		if ext != null and ext.visible:
			error += "%s: FondoExt no debería estar visible. " % str(vsize)
		for r in bg.get_ribbons():
			r.visible = false
		var img := bg.compose_image(vsize)
		bg.free()
		@warning_ignore("integer_division")
		var src_y0 := (tex_h - vsize.y) / 2
		for y in vsize.y:
			for x in vsize.x:
				if img.get_pixel(x, y) != src_img.get_pixel(x, src_y0 + y):
					error += "%s: píxel (%d,%d) difiere del fondo original. " % [str(vsize), x, y]
					break
			if error != "":
				break
		if error != "":
			return error
	return true
