extends RefCounted
## A29: disposiciones del HUD como datos, placas, emblema y barra de efectos.
## Solo dibujo. Las posiciones esperadas de "pc" se leen aquí de gui.json, sin
## pasar por HudLayout.

const SCENE := preload("res://levels/final_fall/act_1/final_fall_1.tscn")
const SESSION := preload("res://engine/replay/replay_session.tscn")
const GUI := "res://assets/final_fall/layout/gui.json"
const SCREEN_16_9 := Vector2i(427, 240)
const SCREEN_4_3 := Vector2i(320, 224)
## Alto de la vista del original, del que salen las posiciones de gui.json.
const GUI_HEIGHT := 224
const DIGIT := Vector2i(9, 13)
const EFFECTS := ["escudo", "escudo_fuego", "escudo_agua", "escudo_rayo", "invencible",
	"zapatillas", "pluma"]


static func _scene(view: Vector2i, layout: String) -> Node2D:
	var sc: Node2D = SCENE.instantiate()
	sc.setup(view, true, ReplayInput.new())
	sc.hud.set_layout(layout)
	return sc


## Rectángulo de los glifos visibles de un campo, en píxeles de la vista.
static func _field_rect(field: Node2D) -> Rect2i:
	var out := Rect2i()
	for sprite: Sprite2D in field.get_children():
		if not sprite.visible:
			continue
		var rect := Rect2i(Vector2i(sprite.position + field.position), Vector2i(sprite.texture.get_size()))
		out = rect if out.size == Vector2i.ZERO else out.merge(rect)
	return out


static func _sprite_rect(sprite: Sprite2D) -> Rect2i:
	return Rect2i(Vector2i(sprite.position), Vector2i(sprite.texture.get_size()))


static func _gui_object(object_name: String) -> Dictionary:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(GUI))
	for instance: Dictionary in data["frames"]["9"]["instances"]:
		if instance["object"] == object_name:
			return instance
	return {}


static func _at(object_name: String) -> Vector2i:
	var o := _gui_object(object_name)
	return Vector2i(int(o["x"]), int(o["y"]))


# b) "pc" coloca SCORE, TIME, RINGS y vidas donde dice gui.json, con las vidas
# ancladas abajo, y usa los dígitos de su lista "digits".
func test_b_pc_segun_gui_json() -> Variant:
	for view: Vector2i in [SCREEN_16_9, SCREEN_4_3]:
		var sc := _scene(view, "pc")
		var hud: LevelHud = sc.hud
		var p: Player = sc.player
		p.score = 12300
		p.rings = 36
		p.lives = 4
		hud.tick()
		var bottom := view.y - GUI_HEIGHT
		var score := _field_rect(hud.score_node)
		var time := _field_rect(hud.time_node)
		var rings := _field_rect(hud.rings_node)
		var lives := _field_rect(hud.lives_node)
		var icon_hotspot := Vector2i(hud.icon.position) + Vector2i(0, 37)
		var got := [Vector2i(hud.panel.position), Vector2i(score.end.x, score.position.y),
			time.position, Vector2i(rings.end.x, rings.position.y), icon_hotspot, lives.end,
			hud.pause_button.visible]
		var want := [_at("GUI_ScoreTimeRings"),
			_at("finalmaskscore") - Vector2i(0, DIGIT.y),
			_at("finalmaskminutes") - DIGIT,
			_at("finalmaskrings") - Vector2i(0, DIGIT.y),
			_at("GUI_Icon") + Vector2i(0, bottom),
			_at("livesmaskfinal") + Vector2i(0, bottom),
			false]
		var digits: Array = _gui_object("finalmaskscore")["digits"]
		var shown: Array[String] = []
		for sprite: Sprite2D in hud.score_node.get_children():
			shown.append(sprite.texture.resource_path.get_file())
		var files: Array[String] = []
		for n in [1, 2, 3, 0, 0]:
			files.append("%d.png" % int(digits[n]))
		sc.free()
		if got != want:
			return "%s: %s, esperado %s" % [str(view), str(got), str(want)]
		if shown != files:
			return "dígitos de SCORE %s, esperado %s" % [str(shown), str(files)]
	return true


# c) "movil" pone vidas y pausa arriba a la derecha, dentro de la vista, con la
# pausa a la izquierda de las vidas y la barra debajo.
func test_c_movil_arriba_a_la_derecha() -> Variant:
	for view: Vector2i in [SCREEN_16_9, SCREEN_4_3]:
		var sc := _scene(view, "movil")
		var hud: LevelHud = sc.hud
		sc.player.lives = 99
		hud.tick()
		var corner := Rect2i(view.x / 2, 0, view.x - view.x / 2, view.y / 4)
		var icon := _sprite_rect(hud.icon)
		var lives := _field_rect(hud.lives_node)
		var pause := hud.pause_button.rect
		var bar := hud.effect_bar.rect
		var plate: HudPlate = hud.plates["score"]
		var ok: bool = hud.pause_button.visible and corner.encloses(icon) and corner.encloses(lives) \
				and corner.encloses(pause) and pause.end.x <= icon.position.x \
				and bar.position.y >= icon.end.y and bar.position.y >= lives.end.y \
				and Rect2i(Vector2i.ZERO, view).encloses(bar) and bar.position.x > view.x / 2 \
				and plate.rect.position.x < view.x / 4 and plate.rect.position.y < view.y / 4
		var detail := "icono %s, vidas %s, pausa %s, barra %s" % [str(icon), str(lives), str(pause), str(bar)]
		sc.free()
		if not ok:
			return "%s: %s" % [str(view), detail]
	return true


# En las dos disposiciones hay una placa bajo cada fila, que encierra su número
# y crece cuando el número no cabe.
func test_placas_crecen_con_el_texto() -> Variant:
	for layout: String in ["pc", "movil"]:
		var sc := _scene(SCREEN_16_9, layout)
		var hud: LevelHud = sc.hud
		var p: Player = sc.player
		var fields := {"score": hud.score_node, "tiempo": hud.time_node, "anillos": hud.rings_node}
		var before: Rect2i = hud.plates["anillos"].rect
		var error := ""
		# 12 cifras (108 px): ya no caben entre el borde de la placa y x = 93.
		p.rings = 123456789012
		p.score = 123456789012
		p.act_time = 35999
		hud.tick()
		for row: String in fields:
			var plate: HudPlate = hud.plates[row]
			if not plate.rect.encloses(_field_rect(fields[row])):
				error = "%s: placa %s, número %s" % [row, str(plate.rect), str(_field_rect(fields[row]))]
			if plate.get_index() > hud.panel.get_index():
				error = "%s: la placa se dibuja encima del rótulo" % row
		var grown: Rect2i = hud.plates["anillos"].rect
		p.rings = 1
		hud.tick()
		if error == "" and (grown.size.x <= before.size.x or hud.plates["anillos"].rect != before):
			error = "RINGS: antes %s, con 12 cifras %s, después %s" % [
				str(before), str(grown), str(hud.plates["anillos"].rect)]
		sc.free()
		if error != "":
			return "%s: %s" % [layout, error]
	return true


# d) --hud fuerza la disposición, por encima de la configuración y la plataforma.
func test_d_hud_fuerza_la_disposicion() -> Variant:
	var previous := ScreenMode.config_path
	ScreenMode.config_path = "user://a29_hud.cfg"
	DirAccess.remove_absolute(ScreenMode.config_path)
	var none := PackedStringArray()
	var pc_args := PackedStringArray(["--hud", "pc"])
	var mobile_args := PackedStringArray(["--hud", "movil"])
	var got := [HudLayout.choose(none, false), HudLayout.choose(none, true),
		HudLayout.choose(mobile_args, false), HudLayout.choose(pc_args, true)]
	var cfg := ConfigFile.new()
	cfg.set_value(HudLayout.CONFIG_SECTION, HudLayout.CONFIG_KEY, "movil")
	cfg.save(ScreenMode.config_path)
	got.append_array([HudLayout.choose(none, false), HudLayout.choose(pc_args, false)])
	DirAccess.remove_absolute(ScreenMode.config_path)
	ScreenMode.config_path = previous
	var want := ["pc", "movil", "movil", "pc", "movil", "pc"]
	if got != want:
		return "choose: %s, esperado %s" % [str(got), str(want)]

	for layout: String in ["movil", "pc"]:
		var s: Node = SESSION.instantiate()
		var ok: bool = s.start(PackedStringArray(["--hud", layout]), true, ReplayInput.new())
		var used: String = s.scene.hud.layout_name if ok else s.error_message
		s.free()
		if used != layout:
			return "sesión con --hud %s: %s" % [layout, used]
	var bad: Node = SESSION.instantiate()
	var accepted: bool = bad.start(PackedStringArray(["--hud", "tablet"]), false)
	bad.free()
	return true if not accepted else "la sesión aceptó --hud tablet"


## A29b. Medidas de la referencia, escritas aparte de hud_layouts.json: margen
## exterior de cada una de las 14 filas de una placa y principio del relleno
## (-1 = fila toda de contorno).
const PLATE_OUTER := [5, 3, 2, 1, 1, 0, 0, 0, 0, 1, 1, 2, 3, 5]
const PLATE_FILL := [-1, -1, 5, 3, 3, 2, 2, 2, 2, 3, 3, 5, -1, -1]
const OUTLINE := "000008"
const GRAY := "404040"
const BACKGROUND := "ff00ff"


## La imagen de un fondo "malla" puesta sobre un color liso, como en pantalla.
static func _over_background(plate: HudPlate) -> Image:
	var image := plate.texture.get_image()
	var out := Image.create(image.get_width(), image.get_height(), false, Image.FORMAT_RGBA8)
	out.fill(Color.html(BACKGROUND))
	out.blend_rect(image, Rect2i(Vector2i.ZERO, image.get_size()), Vector2i.ZERO)
	return out


## "" si la placa tiene el contorno, los extremos y el damero medidos.
static func _check_plate(plate: HudPlate) -> String:
	if plate.texture == null:
		return "sin imagen"
	var rect := plate.rect
	var image := _over_background(plate)
	if image.get_size() != rect.size or rect.size.y != PLATE_OUTER.size():
		return "imagen %s, rectángulo %s" % [str(image.get_size()), str(rect)]
	for y in rect.size.y:
		var outer: int = PLATE_OUTER[y]
		var fill: int = PLATE_FILL[y]
		for x in rect.size.x:
			var side := mini(x, rect.size.x - 1 - x)
			var want := BACKGROUND
			if side >= outer:
				want = OUTLINE
				if fill >= 0 and side >= fill:
					# Damero fijo a la pantalla: gris donde X + Y es impar.
					want = GRAY if (rect.position.x + x + rect.position.y + y) % 2 == 1 else BACKGROUND
			var got := image.get_pixel(x, y).to_html(false)
			if got != want:
				return "píxel (%d, %d): %s, esperado %s" % [x, y, got, want]
	return ""


# A29b: las placas de las filas son un damero de 1 px (gris y fondo visible) con
# contorno, alineado a la rejilla de la pantalla aunque la placa crezca.
func test_g_placas_en_damero() -> Variant:
	for layout: String in ["pc", "movil"]:
		var sc := _scene(SCREEN_16_9, layout)
		var hud: LevelHud = sc.hud
		var error := ""
		# Segunda vuelta: la placa crece por la izquierda y cambia su origen.
		for rings: int in [36, 123456789012]:
			sc.player.rings = rings
			hud.tick()
			for row: String in hud.plates:
				var why := _check_plate(hud.plates[row])
				if why != "" and error == "":
					error = "%s, anillos %d: %s" % [row, rings, why]
		sc.free()
		if error != "":
			return "%s: %s" % [layout, error]
	# Un píxel de la pantalla no cambia de color porque la placa se desplace.
	var plate := HudPlate.new()
	var layouts := HudLayout.load_default()
	plate.set_style(layouts.style("placa"))
	var colors: Array[String] = []
	for left: int in [4, 3]:
		plate.rect = Rect2i(left, 9, 60, 14)
		colors.append(_over_background(plate).get_pixel(30 - left, 5).to_html(false)
				+ _over_background(plate).get_pixel(31 - left, 5).to_html(false))
	plate.free()
	if colors[0] != colors[1]:
		return "el damero se mueve con la placa: %s y %s" % [colors[0], colors[1]]
	return true


# A29b: SCORE, TIME y RINGS van apiladas como en la referencia: paso de 16 px,
# 14 de alto (2 px de fondo entre ellas), desde x = 4 y detrás del rótulo, a
# 4 px de su borde superior.
func test_h_placas_apiladas_como_la_referencia() -> Variant:
	for view: Vector2i in [SCREEN_16_9, SCREEN_4_3]:
		for layout: String in ["pc", "movil"]:
			var sc := _scene(view, layout)
			var hud: LevelHud = sc.hud
			var panel := Vector2i(hud.panel.position)
			var score: Rect2i = hud.plates["score"].rect
			var time: Rect2i = hud.plates["tiempo"].rect
			var rings: Rect2i = hud.plates["anillos"].rect
			var got := [score.position, time.position, rings.position,
				score.size.y, time.size.y, rings.size.y, score.end.x, rings.end.x]
			var want := [Vector2i(4, panel.y + 4), Vector2i(4, panel.y + 20), Vector2i(4, panel.y + 36),
				14, 14, 14, panel.x + 130, panel.x + 110]
			# TIME crece para encerrar sus centésimas.
			var grows: bool = time.end.x >= score.end.x
			sc.free()
			if got != want or not grows:
				return "%s %s: %s, esperado %s; TIME %s" % [layout, str(view), str(got), str(want), str(time)]
	return true


# A330: las púas de SCORE y TIME quedan igual de separadas de su número y de la
# punta de su placa; la de TIME ya no se mete entre las cifras.
func test_h2_pua_de_time_al_final() -> Variant:
	for layout: String in ["pc", "movil"]:
		var sc := _scene(SCREEN_16_9, layout)
		var hud: LevelHud = sc.hud
		var image := hud.panel.texture.get_image()
		var left := int(hud.panel.position.x)
		var gaps: Array = []
		for row: Array in [[hud.score_node, "score", 10], [hud.time_node, "tiempo", 26]]:
			var number_end := 0
			for glyph: Sprite2D in (row[0] as Node2D).get_children():
				if glyph.visible:
					number_end = maxi(number_end, int(glyph.position.x + glyph.texture.get_size().x))
			var used := image.get_region(Rect2i(60, row[2], image.get_width() - 60, 6)).get_used_rect()
			var first := left + 60 + used.position.x
			var plate: Rect2i = hud.plates[row[1]].rect
			gaps.append([first - number_end, plate.end.x - (first + used.size.x)])
		sc.free()
		if gaps[0][0] != gaps[1][0] or absi(gaps[0][1] - gaps[1][1]) > 1:
			return "%s: [al número, a la punta] SCORE %s, TIME %s" % [layout, gaps[0], gaps[1]]
	return true


# A29b: la barra de efectos usa el mismo damero, con la fase contraria.
func test_i_barra_en_damero() -> Variant:
	for layout: String in ["pc", "movil"]:
		var sc := _scene(SCREEN_16_9, layout)
		var bar: HudPlate = sc.hud.effect_bar
		var rect := bar.rect
		var image := _over_background(bar)
		var error := ""
		if rect.size != Vector2i(24, 152):
			error = "tamaño %s" % str(rect.size)
		# Filas rectas (9 a 142): 2 px de contorno a cada lado y damero dentro.
		for y in range(9, rect.size.y - 9):
			for x in rect.size.x:
				var want := OUTLINE
				if mini(x, rect.size.x - 1 - x) >= 2:
					want = GRAY if (rect.position.x + x + rect.position.y + y) % 2 == 0 else BACKGROUND
				var got := image.get_pixel(x, y).to_html(false)
				if got != want and error == "":
					error = "píxel (%d, %d): %s, esperado %s" % [x, y, got, want]
		# Extremos: esquinas libres y punta del redondeo.
		var ends := [image.get_pixel(8, 0).to_html(false), image.get_pixel(9, 0).to_html(false),
			image.get_pixel(14, 151).to_html(false), image.get_pixel(15, 151).to_html(false)]
		if error == "" and ends != [BACKGROUND, OUTLINE, OUTLINE, BACKGROUND]:
			error = "extremos %s" % str(ends)
		sc.free()
		if error != "":
			return "%s: %s" % [layout, error]
	return true


## Ids de los iconos encendidos (opacos), según su textura y modulate (A69);
## "?" si alguno no lleva su imagen esperada o tiene un modulate inesperado.
static func _lit(hud: LevelHud) -> Array:
	var out := []
	for id: String in hud.effect_icons:
		var sprite: Sprite2D = hud.effect_icons[id]
		var expected_path := "res://assets/ui/efectos/%s.png" % id
		var path := sprite.texture.resource_path if sprite.texture != null else ""
		var c := sprite.modulate
		var rgb_white := is_equal_approx(c.r, 1.0) and is_equal_approx(c.g, 1.0) and is_equal_approx(c.b, 1.0)
		if path == expected_path and rgb_white and is_equal_approx(c.a, 1.0):
			out.append(id)
		elif not (path == expected_path and rgb_white and is_equal_approx(c.a, LevelHud.EFFECT_OFF_ALPHA)):
			out.append("?")
	return out


# A40 / A78: la pausa usa la textura de Refined MTC (tactil/pausa.png) solo en
# movil (en pc sigue oculta), y el apóstrofo usa el PNG de B9 y avanza el cursor
# lo que mide su imagen (5 px), no el recorte del divisor.
func test_j_pausa_y_apostrofo_en_png() -> Variant:
	var sc := _scene(SCREEN_16_9, "movil")
	var hud: LevelHud = sc.hud
	hud.tick()
	var pause_path := hud.pause_button.texture.resource_path \
			if hud.pause_button.texture != null else ""
	var pause_visible_movil := hud.pause_button.visible
	var glyphs := hud.time_node.get_children()
	var file := ""
	var size := Vector2i.ZERO
	var xs: Array[int] = []
	if glyphs.size() == 7:
		var apostrophe := glyphs[1] as Sprite2D
		file = apostrophe.texture.resource_path.get_file()
		size = Vector2i(apostrophe.texture.get_size())
		var base := int((glyphs[0] as Sprite2D).position.x)
		for i in [1, 2, 4]:
			xs.append(int((glyphs[i] as Sprite2D).position.x) - base)
	sc.free()
	var sc_pc := _scene(SCREEN_16_9, "pc")
	var hud_pc: LevelHud = sc_pc.hud
	hud_pc.tick()
	var pause_visible_pc := hud_pc.pause_button.visible
	sc_pc.free()
	if pause_path != "res://assets/ui/tactil/pausa.png":
		return "pausa: %s, esperado res://assets/ui/tactil/pausa.png" % pause_path
	if not pause_visible_movil or pause_visible_pc:
		return "visibilidad pausa: movil=%s pc=%s" % [str(pause_visible_movil), str(pause_visible_pc)]
	if file != "glyph_apostrophe.png" or size != Vector2i(5, 6):
		return "apóstrofo: %s %s" % [file, str(size)]
	if xs != [9, 14, 32]:
		return "cursor: ' en %s, siguiente dígito en %s, \" en %s" % [xs[0], xs[1], xs[2]]
	return true


# e) La barra enciende solo el icono del efecto activo.
func test_e_la_barra_enciende_solo_el_activo() -> Variant:
	var cases := [
		["sin efectos", {}, []],
		["escudo normal", {"shield": PlayerHealth.SHIELD_NORMAL}, ["escudo"]],
		["escudo de fuego", {"shield": PlayerHealth.SHIELD_FIRE}, ["escudo_fuego"]],
		["escudo de agua", {"shield": PlayerHealth.SHIELD_AQUA}, ["escudo_agua"]],
		["escudo eléctrico", {"shield": PlayerHealth.SHIELD_LIGHTNING}, ["escudo_rayo"]],
		["invencibilidad", {"invincible": true}, ["invencible"]],
		["zapatillas", {"speed_shoes": true}, ["zapatillas"]],
		["pluma", {"feather": true}, ["pluma"]],
	]
	var sc := _scene(SCREEN_16_9, "pc")
	var hud: LevelHud = sc.hud
	var p: Player = sc.player
	var error := ""
	if hud.effect_icons.keys() != EFFECTS:
		error = "iconos %s" % str(hud.effect_icons.keys())
	for c: Array in cases:
		p.shield = PlayerHealth.SHIELD_NONE
		p.invincible = false
		p.speed_shoes = false
		p.feather = false
		for key: String in c[1]:
			p.set(key, c[1][key])
		hud.tick()
		if error == "" and _lit(hud) != c[2]:
			error = "%s: encendidos %s, esperado %s" % [c[0], str(_lit(hud)), str(c[2])]
	p.speed_shoes = false
	p.feather = false
	p.set_meta("super", true)
	hud.tick()
	if error == "" and not _lit(hud).is_empty():
		error = "súper no debe encender iconos: %s" % str(_lit(hud))
	# PC: a la derecha, a media altura.
	var bar := hud.effect_bar.rect
	if error == "" and (bar.position.x <= SCREEN_16_9.x / 2 or bar.end.x > SCREEN_16_9.x \
			or absi(bar.get_center().y - SCREEN_16_9.y / 2) > 1):
		error = "barra en %s" % str(bar)
	sc.free()
	return true if error == "" else error


## Colores opacos del icono de vidas -> número de píxeles.
static func _icon_colors(hud: LevelHud, character: int) -> Dictionary:
	hud.character = character
	hud.tick()
	var image := hud.icon.texture.get_image()
	var out := {}
	for y in image.get_height():
		for x in image.get_width():
			var c := image.get_pixel(x, y)
			if c.a > 0.5:
				out[c.to_html(false)] = int(out.get(c.to_html(false), 0)) + 1
	return out


# 3b) El emblema cambia de color con el personaje; «Sonic y Tails» usa el de
# Sonic. 4030a8 es el azul principal del emblema en los tres iconos.
func test_emblema_por_personaje() -> Variant:
	var sc := _scene(SCREEN_16_9, "movil")
	var hud: LevelHud = sc.hud
	var sonic := _icon_colors(hud, 0)
	var tails := _icon_colors(hud, 1)
	var knuckles := _icon_colors(hud, 2)
	var both := _icon_colors(hud, 3)
	sc.free()
	if not sonic.has("4030a8") or both != sonic:
		return "Sonic %s y «Sonic y Tails» %s" % [str(sonic.has("4030a8")), str(both == sonic)]
	var blue: int = sonic["4030a8"]
	# AUD-A29 hallazgo 2: ninguno de los 5 colores del emblema queda en Tails ni en Knuckles.
	for c: String in ["8080d0", "4030a8", "080068", "080058", "080040"]:
		if tails.has(c) or knuckles.has(c):
			return "queda el color %s del emblema (Tails %s, Knuckles %s)" % [c, str(tails.has(c)), str(knuckles.has(c))]
	if tails.has("4030a8") or int(tails.get("e08000", 0)) <= 74:
		return "emblema de Tails: azul %s, naranja %d" % [str(tails.has("4030a8")), int(tails.get("e08000", 0))]
	if knuckles.has("4030a8") or int(knuckles.get("d01050", 0)) <= 74 or blue <= 0:
		return "emblema de Knuckles: azul %s, rojo %d" % [str(knuckles.has("4030a8")), int(knuckles.get("d01050", 0))]
	return true


# f) Con el HUD de cualquiera de las dos disposiciones, el replay de ejemplo
# acaba en su hash de siempre.
func test_f_el_hash_del_replay_no_cambia() -> Variant:
	var path := ProjectSettings.globalize_path("res://").path_join("../tests/replays/ff1-ejemplo.sxr")
	for layout: String in ["pc", "movil"]:
		var s: Node = SESSION.instantiate()
		if not s.start(PackedStringArray(["--replay", path, "--hud", layout]), true):
			var why: String = s.error_message
			s.free()
			return why
		var hash := 0
		for i in s.file.frames.size():
			s.level.tick()
			hash = ReplayFile.hash_step(hash, s.player)
		var got := [s.scene.hud.layout_name, s.result, hash, s.file.final_hash]
		s.free()
		if got != [layout, "REPLAY OK", 134400618, 134400618]:
			return "disposición, resultado, hash y hash del archivo: %s" % str(got)
	return true


# a) El decorado sale en orden draw_order dentro de cada capa.
func test_a_decorado_por_draw_order() -> Variant:
	for act in [1, 2]:
		var decor := LevelDecor.new()
		# AUD-A29 hallazgo 3: si build falla, la prueba no puede pasar en vacío.
		if not decor.build("res://assets/final_fall/layout/act%d.json" % act) or decor.layer_nodes.is_empty():
			decor.free()
			return "build del acto %d falló" % act
		var error := ""
		for layer: Node2D in decor.layer_nodes.values():
			var previous := -1
			for sprite: Sprite2D in layer.get_children():
				var order: int = sprite.get_meta("draw_order")
				if order <= previous and error == "":
					error = "acto %d, capa %s: %d después de %d" % [act, layer.name, order, previous]
				previous = order
		decor.free()
		if error != "":
			return error
	return true
