extends RefCounted
## Pruebas de A207: componentes dibujados de los menús táctiles.
##
## Miden lo que se pinta (la lista de recortes de cada componente). compose()
## monta esos recortes en una imagen, también para la hoja de revisión.

const VIEWS := [320, 427, 520]
const VIEW_HEIGHT := 240
const PLATE_STATES := ["normal", "elegida", "roja", "normal"]
const SAMPLE_IMAGE := "res://assets/ui/tarjeta/zona_1.png"


# --- Utilidades ---------------------------------------------------------------

static func _blit_image(dst: Image, b: Dictionary, offset: Vector2) -> void:
	var src: Image = (b["tex"] as Texture2D).get_image()
	if src.is_compressed():
		src.decompress()
	src.convert(Image.FORMAT_RGBA8)
	var part := src.get_region(Rect2i(b["src"]))
	var mod: Color = b["mod"]
	if mod != Color.WHITE:
		for y in part.get_height():
			for x in part.get_width():
				part.set_pixel(x, y, part.get_pixel(x, y) * mod)
	var at := Vector2i((b["rect"] as Rect2).position + offset)
	dst.blend_rect(part, Rect2i(Vector2i.ZERO, part.get_size()), at)


static func compose(dst: Image, node: Node2D, origin := Vector2.ZERO) -> void:
	var at := origin + node.position
	if node is TouchPiece:
		for b in (node as TouchPiece).blits():
			_blit_image(dst, b, at)
	elif node is UiText:
		var label := node as UiText
		var img := label.compose_image()
		if img != null:
			var pos := Vector2i(at) + Vector2i(label.align_offset_x(), 0)
			dst.blend_rect(img, Rect2i(Vector2i.ZERO, img.get_size()), pos)
	for child in node.get_children():
		compose(dst, child as Node2D, at)


static func _plate(at: Vector2, width: int, state: TouchPlate.State) -> TouchPlate:
	var p := TouchPlate.new()
	p.position = at
	p.set_size(width, 31)
	p.set_state(state)
	return p


static func _medal(at: Vector2, radius: int) -> TouchMedal:
	var m := TouchMedal.new()
	m.position = at
	m.set_radius(radius)
	return m


static func _button(at: Vector2, radius: int, icon: String) -> TouchRoundButton:
	var b := TouchRoundButton.new()
	b.position = at
	b.set_radius(radius)
	b.set_icon(icon)
	return b


static func _title(at: Vector2, text: String, silver: bool) -> TouchTitle:
	var t := TouchTitle.new()
	t.position = at
	t.set_align(UiText.Align.CENTER)
	t.set_silver(silver)
	t.set_text(text)
	return t


## Todos los componentes en sus estados, dentro de una vista de ese ancho.
static func showcase(width: int) -> Node2D:
	var root := Node2D.new()
	var middle := width / 2.0
	var ribbon := TouchRibbon.new()
	ribbon.set_points(PackedVector2Array([
		Vector2(0, 160), Vector2(middle, 116), Vector2(width, 130)
	]))
	root.add_child(ribbon)
	root.add_child(_title(Vector2(middle, 4), "MAIN MENU", false))
	root.add_child(_title(Vector2(middle, 20), "ROBOTIC RESORT", true))

	root.add_child(_plate(Vector2(6, 40), 100, TouchPlate.State.NORMAL))
	root.add_child(_plate(Vector2(110, 40), 100, TouchPlate.State.SELECTED))
	root.add_child(_plate(Vector2(214, 40), 100, TouchPlate.State.RED))
	root.add_child(_plate(Vector2(6, 76), 100, TouchPlate.State.LOCKED))
	var pressed := _plate(Vector2(110, 76), 100, TouchPlate.State.NORMAL)
	pressed.set_pressed(true)
	root.add_child(pressed)
	var glinting := _plate(Vector2(214, 76), 100, TouchPlate.State.SELECTED)
	glinting.advance(TouchPlate.GLINT_PERIOD - TouchPlate.GLINT_TIME / 2.0)
	root.add_child(glinting)

	var image := load(SAMPLE_IMAGE) as Texture2D
	for i in 3:
		var medal := _medal(Vector2(42 + i * 82, 148), 34)
		medal.set_image(image)
		medal.set_selected(i == 1)
		medal.set_locked(i == 2)
		root.add_child(medal)
	root.add_child(_medal(Vector2(282, 148), 25))

	root.add_child(_button(Vector2(24, 204), 19, "volver"))
	root.add_child(_button(Vector2(58, 204), 12, "flecha_izquierda"))
	root.add_child(_button(Vector2(88, 204), 12, "flecha_derecha"))
	var down := _button(Vector2(118, 204), 12, "flecha_derecha")
	down.set_pressed(true)
	root.add_child(down)
	root.add_child(_button(Vector2(154, 204), 19, ""))
	for i in 2:
		var switch := TouchSwitch.new()
		switch.position = Vector2(184 + i * 66, 194)
		switch.set_on(i == 1, true)
		root.add_child(switch)
	var dots := TouchDots.new()
	dots.position = Vector2(middle, 230)
	dots.set_dots(5, 0)
	root.add_child(dots)
	return root


static func _names(piece: TouchPiece) -> Array[String]:
	var out: Array[String] = []
	for b in piece.blits():
		out.append((b["tex"] as Texture2D).resource_path.get_file().get_basename())
	return out


static func _render(piece: TouchPiece, size: Vector2i, origin: Vector2) -> Image:
	var img := Image.create(size.x, size.y, false, Image.FORMAT_RGBA8)
	compose(img, piece, origin - piece.position)
	return img


# --- Pruebas ------------------------------------------------------------------

func test_medidas() -> Variant:
	var plate := TouchPlate.new()
	plate.set_size(106, 33)
	var medal := TouchMedal.new()
	var button := TouchRoundButton.new()
	var switch := TouchSwitch.new()
	var dots := TouchDots.new()
	dots.set_dots(5, 1)
	var error := ""
	if plate.logical_rect() != Rect2(0, 0, 108, 34):
		error = "placa %s" % plate.logical_rect()
	for pair in [[40, 38], [100, 64], [1, 25], [55, 54]]:
		medal.set_radius(pair[0])
		if medal.radius() != pair[1]:
			error = "medallón %d -> %d" % [pair[0], medal.radius()]
	button.set_radius(17)
	if button.radius() != 19:
		error = "botón %d" % button.radius()
	if switch.logical_rect() != Rect2(0, 0, 56, 20):
		error = "interruptor %s" % switch.logical_rect()
	if dots.logical_rect() != Rect2(-27, -3, 55, 7):
		error = "puntos %s" % dots.logical_rect()
	if TouchTitle.text_width("AB") != 30 or TouchTitle.text_width("A B") != 42:
		error = "ancho de título %d %d" % [TouchTitle.text_width("AB"), TouchTitle.text_width("A B")]
	for node in [plate, medal, button, switch, dots]:
		node.free()
	return true if error == "" else error


func test_zonas_de_toque() -> Variant:
	var root := showcase(320)
	var small_button := _button(Vector2(50, 60), 8, "")
	var one_dot := TouchDots.new()
	one_dot.set_dots(1, 0)
	var letter := _title(Vector2(80, 30), "I", false)
	for node in [small_button, one_dot, letter, TouchRibbon.new()]:
		root.add_child(node)
	var error := ""
	for child in root.get_children():
		var piece := child as TouchPiece
		var hit := piece.hit_rect()
		var logical := piece.logical_rect()
		logical.position += piece.position
		if hit.size.x < 28.0 or hit.size.y < 28.0:
			error = "zona pequeña %s en %s" % [hit, piece.get_script().resource_path]
		elif logical.has_area() and (not hit.encloses(logical) or hit.get_center() != logical.get_center()):
			error = "zona %s no centra la pieza %s" % [hit, logical]
	root.free()
	return true if error == "" else error


func test_estados_placa() -> Variant:
	var plate := _plate(Vector2.ZERO, 100, TouchPlate.State.NORMAL)
	var error := ""
	var states := [TouchPlate.State.NORMAL, TouchPlate.State.SELECTED, TouchPlate.State.RED, TouchPlate.State.LOCKED]
	for i in states.size():
		plate.set_state(states[i])
		if _names(plate)[0] != "placa_31_%s_izq" % PLATE_STATES[i]:
			error = "estado %d pinta %s" % [i, _names(plate)[0]]
		var mod: Color = plate.blits()[0]["mod"]
		if (mod != Color.WHITE) != (states[i] == TouchPlate.State.LOCKED):
			error = "tinte del estado %d: %s" % [i, mod]
		plate.set_pressed(true)
		var expected: String = "normal" if states[i] == TouchPlate.State.LOCKED else "pulsada"
		if _names(plate)[0] != "placa_31_%s_izq" % expected:
			error = "pulsada en estado %d pinta %s" % [i, _names(plate)[0]]
		plate.set_pressed(false)
	plate.free()
	return true if error == "" else error


func test_reflejo() -> Variant:
	var plate := _plate(Vector2.ZERO, 200, TouchPlate.State.SELECTED)
	var seen: Array[int] = []
	var passes := 0
	var visible := false
	for i in 600:
		plate.advance(1.0 / 60.0)
		var shown := _names(plate).has("placa_reflejo_31")
		if shown:
			seen.append(plate.glint_x())
			if not visible:
				passes += 1
		visible = shown
	var error := ""
	if passes != 3:
		error = "%d pasadas en 10 s" % passes
	elif seen.min() < 0 or seen.max() != 200 - TouchPlate.GLINT_RIGHT or seen.min() > 10:
		error = "recorrido %s..%s" % [seen.min(), seen.max()]
	plate.set_state(TouchPlate.State.NORMAL)
	for i in 180:
		plate.advance(1.0 / 60.0)
		if _names(plate).has("placa_reflejo_31"):
			error = "reflejo en placa sin elegir"
	plate.free()
	return true if error == "" else error


func test_placas_sin_costura() -> Variant:
	var error := ""
	for height in [26, 31, 46]:
		for state in [TouchPlate.State.NORMAL, TouchPlate.State.SELECTED, TouchPlate.State.RED]:
			for width in [32, 36, 108, 300]:
				var plate := TouchPlate.new()
				plate.set_size(width, height)
				plate.set_state(state)
				var end := -2.0
				for b in plate.blits():
					var rect: Rect2 = b["rect"]
					if rect.position.x != end:
						error = "hueco o solape en x=%s (ancho %d)" % [rect.position.x, width]
					end = rect.end.x
				if end != width + 2.0:
					error = "ancho %d termina en %s" % [width, end]
				var img := _render(plate, Vector2i(width + 4, height + 5), Vector2(2, 2))
				for y in height:
					for x in range(20, width - 14):
						if img.get_pixel(x + 2, y + 2) != img.get_pixel(x + 6, y + 2):
							error = "costura en (%d,%d) ancho %d alto %d" % [x, y, width, height]
					for x in range(8, width - 8):
						if img.get_pixel(x + 2, y + 2).a < 1.0:
							error = "transparente en (%d,%d) ancho %d" % [x, y, width]
				plate.free()
				if error != "":
					return error
	return true


func test_medallon() -> Variant:
	var medal := _medal(Vector2.ZERO, 34)
	var source := Image.create(10, 16, false, Image.FORMAT_RGBA8)
	source.fill(Color.RED)
	medal.set_image(ImageTexture.create_from_image(source))
	var error := ""
	var circle: Image = null
	for b in medal.blits():
		if (b["tex"] as Texture2D).resource_path == "":
			circle = (b["tex"] as Texture2D).get_image()
			if (b["rect"] as Rect2).size != Vector2(circle.get_size()):
				error = "imagen escalada al dibujar"
	var side := 2 * medal.hole_radius() + 1
	if circle == null or circle.get_width() != side:
		error = "imagen sin recortar al hueco"
	elif circle.get_pixel(0, 0).a != 0.0 or circle.get_pixel(side / 2, side / 2) != Color.RED \
			or circle.get_pixel(side / 2, 0) != Color.RED:
		error = "recorte no circular"
	medal.set_image(null)
	var empty := _render(medal, Vector2i(80, 80), Vector2(40, 40))
	if empty.get_pixel(40, 40).a < 1.0:
		error = "hueco sin imagen deja ver lo de atrás"
	if _names(medal).has("medallon_halo_34") or not _names(medal).has("medallon_aro_34_normal"):
		error = "sin elegir: %s" % str(_names(medal))
	medal.set_selected(true)
	if not _names(medal).has("medallon_halo_34") or not _names(medal).has("medallon_aro_34_elegido"):
		error = "elegido: %s" % str(_names(medal))
	medal.set_locked(true)
	for b in medal.blits():
		if (b["tex"] as Texture2D).resource_path == "" and (b["mod"] as Color).r >= 1.0:
			error = "bloqueado sin oscurecer"
	var before: Rect2 = medal.blits()[-1]["rect"]
	medal.set_pressed(true)
	if (medal.blits()[-1]["rect"] as Rect2).position.y <= before.position.y:
		error = "medallón no baja al pulsar"
	medal.free()
	return true if error == "" else error


func test_medallon_figura() -> Variant:
	var medal := _medal(Vector2.ZERO, 64)
	var source := Image.create(10, 16, false, Image.FORMAT_RGBA8)
	source.fill(Color.RED)
	var image_tex := ImageTexture.create_from_image(source)
	medal.set_image(image_tex)
	medal.set_selected(true)
	var baseline := medal.blits()
	var circle_tex: Texture2D = null
	for b in baseline:
		if (b["tex"] as Texture2D).resource_path == "":
			circle_tex = b["tex"]
	var figure_img := Image.create(25, 41, false, Image.FORMAT_RGBA8)
	figure_img.fill(Color.GREEN)
	var figure_tex := ImageTexture.create_from_image(figure_img)
	medal.set_figure(figure_tex, Vector2(-23, -15), 2.0)
	var error := ""
	var blits := medal.blits()
	var circle_idx := -1
	var figure_idx := -1
	var shadow_idx := -1
	var ring_idx := -1
	for i in blits.size():
		var tex := blits[i]["tex"] as Texture2D
		if tex == circle_tex:
			circle_idx = i
		elif tex.resource_path == "":
			figure_idx = i
		if _names(medal)[i].begins_with("medallon_sombra_"):
			shadow_idx = i
		if _names(medal)[i].begins_with("medallon_aro_"):
			ring_idx = i
	if circle_idx < 0 or figure_idx < 0 or shadow_idx < 0 or ring_idx < 0:
		error = "faltan blits: imagen %d figura %d sombra %d aro %d" % [
			circle_idx, figure_idx, shadow_idx, ring_idx
		]
	elif not (circle_idx < figure_idx and figure_idx < shadow_idx and figure_idx < ring_idx):
		error = "orden imagen %d figura %d sombra %d aro %d" % [
			circle_idx, figure_idx, shadow_idx, ring_idx
		]
	else:
		var hole := medal.hole_radius()
		var side := 2 * hole + 1
		var cut := (blits[figure_idx]["tex"] as Texture2D).get_image()
		var green := 0
		if cut.get_width() != side or cut.get_height() != side:
			error = "figura sin recortar al hueco: %dx%d" % [cut.get_width(), cut.get_height()]
		else:
			for y in side:
				for x in side:
					var color := cut.get_pixel(x, y)
					if Vector2(x - hole, y - hole).length() > hole:
						if color.a != 0.0:
							error = "píxel fuera del hueco en (%d,%d)" % [x, y]
					elif color.g > 0.5:
						green += 1
			if green == 0:
				error = "la figura no se pinta dentro del hueco"
		var rect_before: Rect2 = blits[figure_idx]["rect"]
		medal.set_pressed(true)
		var pressed_rect: Rect2 = medal.blits()[figure_idx]["rect"]
		if pressed_rect.position.y != rect_before.position.y + TouchMedal.PRESS_SINK:
			error = "la figura no se hunde al pulsar"
		medal.set_pressed(false)
		medal.set_locked(true)
		if (medal.blits()[figure_idx]["mod"] as Color) != TouchMedal.LOCKED_IMAGE:
			error = "la figura no usa image_mod"
		medal.set_locked(false)
	medal.set_figure(null, Vector2.ZERO, 1.0)
	var plain := medal.blits()
	if plain.size() != baseline.size():
		if error == "":
			error = "sin figura cambia el número de blits: %d de %d" % [plain.size(), baseline.size()]
	else:
		for i in baseline.size():
			if plain[i]["tex"] != baseline[i]["tex"] or plain[i]["rect"] != baseline[i]["rect"] \
					or plain[i]["src"] != baseline[i]["src"] or plain[i]["mod"] != baseline[i]["mod"]:
				if error == "":
					error = "sin figura cambia el blit %d" % i
				break
	medal.free()
	return true if error == "" else error


func test_boton_interruptor_y_puntos() -> Variant:
	var button := _button(Vector2.ZERO, 19, "volver")
	var up: Rect2 = button.blits()[1]["rect"]
	button.set_pressed(true)
	var error := ""
	if _names(button) != ["boton_19_pulsado", "icono_volver"]:
		error = "botón pulsado: %s" % str(_names(button))
	if (button.blits()[1]["rect"] as Rect2).position.y != up.position.y + 2.0:
		error = "el icono no se hunde"
	button.set_pressed(false)
	if _names(button)[0] != "boton_19_normal":
		error = "botón no vuelve"

	var switch := TouchSwitch.new()
	var label := switch.get_child(0) as UiText
	if switch.knob_x() != 10 or label.text != "OFF" or _names(switch)[0] != "interruptor_apagado":
		error = "apagado: perilla %d" % switch.knob_x()
	switch.set_on(true)
	if switch.knob_x() != 10 or label.text != "ON" or _names(switch)[0] != "interruptor_encendido":
		error = "encendido: perilla salta o etiqueta mal"
	switch.advance(TouchSwitch.SLIDE_TIME / 2.0)
	if switch.knob_x() <= 10 or switch.knob_x() >= 45:
		error = "perilla a medio camino: %d" % switch.knob_x()
	switch.advance(1.0)
	if switch.knob_x() != 45:
		error = "perilla al final: %d" % switch.knob_x()
	switch.set_on(false, true)
	if switch.knob_x() != 10:
		error = "instant: %d" % switch.knob_x()

	var dots := TouchDots.new()
	dots.set_dots(3, 2)
	if _names(dots) != ["punto", "punto", "punto_activo"]:
		error = "puntos: %s" % str(_names(dots))
	if button.blits()[0]["tex"] != TouchAssets.texture("boton_19_normal"):
		error = "textura no compartida"
	for node in [button, switch, dots]:
		node.free()
	return true if error == "" else error


func test_titulo_con_todo_el_atlas() -> Variant:
	var chars := "".join(PackedStringArray(TouchAssets.big_font()["glifos"].keys()))
	var title := TouchTitle.new()
	title.set_text(chars)
	var error := ""
	for silver in [false, true]:
		title.set_silver(silver)
		var blits := title.blits()
		if blits.size() != chars.length():
			error = "%d glifos de %d" % [blits.size(), chars.length()]
		var atlas := "letras_plata" if silver else "letras_oro"
		for i in blits.size():
			var tex := blits[i]["tex"] as Texture2D
			if tex != TouchAssets.texture(atlas):
				error = "atlas equivocado"
			var glyph := tex.get_image()
			if glyph.get_region(Rect2i(blits[i]["src"])).get_used_rect().size == Vector2i.ZERO:
				error = "glifo vacío %s" % chars[i]
			if (blits[i]["rect"] as Rect2).position.x != i * 16 - 1:
				error = "glifo %d descolocado" % i
	title.set_text("AB")
	for pair in [[UiText.Align.LEFT, 0], [UiText.Align.CENTER, -15], [UiText.Align.RIGHT, -30]]:
		title.set_align(pair[0])
		if title.logical_rect() != Rect2(pair[1], 0, 30, 12) \
				or (title.blits()[0]["rect"] as Rect2).position.x != pair[1] - 1:
			error = "alineación %d: %s" % [pair[0], title.logical_rect()]
	title.free()
	return true if error == "" else error


func test_cinta() -> Variant:
	var ribbon := TouchRibbon.new()
	ribbon.set_points(PackedVector2Array([Vector2(0, 100), Vector2(50, 80), Vector2(120, 80)]))
	var error := ""
	var columns := ribbon.blits()
	if columns.size() != 120:
		error = "%d columnas" % columns.size()
	else:
		for x in 120:
			var rect: Rect2 = columns[x]["rect"]
			var line := floorf(100.0 - 0.4 * x) if x < 50 else 80.0
			if rect != Rect2(x, line - 5.0, 1, 11):
				error = "columna %d en %s" % [x, rect]
	var first: Rect2 = columns[0]["src"]
	ribbon.advance(0.5)
	if ribbon.offset() != 4 or ribbon.blits()[4]["src"] != first:
		error = "no avanza despacio: %d" % ribbon.offset()
	ribbon.free()
	return true if error == "" else error


func test_dentro_de_la_vista() -> Variant:
	var error := ""
	for width: int in VIEWS:
		var root := showcase(width)
		var view := Rect2(0, 0, width, VIEW_HEIGHT)
		for child in root.get_children():
			var piece := child as TouchPiece
			for b in piece.blits():
				var rect: Rect2 = b["rect"]
				rect.position += piece.position
				if not view.encloses(rect):
					error = "vista %d: %s fuera (%s)" % [width, rect, piece.get_script().resource_path]
		root.free()
	# Los títulos de pantallas y zonas caben en la vista más estrecha.
	for text in ["MAIN MENU", "DATA SELECT", "ACT SELECT", "SOUND TEST", "START GAME", "ROBOTIC RESORT"]:
		if TouchTitle.text_width(text) > VIEWS[0]:
			error = "título demasiado ancho: %s" % text
	TouchAssets.reset_runtime_state()
	return true if error == "" else error
