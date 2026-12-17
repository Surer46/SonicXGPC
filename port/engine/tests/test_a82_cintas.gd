extends RefCounted
## A82: cintas de cuadros compartidas (CheckerRibbon) a velocidad 88 en tarjeta y menús,
## sin extremos visibles, y tira roja a velocidad 100 (cambia en cada tick).

const TITULO := [
	{"imagen": "res://assets/ui/tarjeta/titulo/final_fall_1.png", "posicion": Vector2(101, 43)},
	{"imagen": "res://assets/ui/tarjeta/titulo/final_fall_2.png", "posicion": Vector2(101, 43)},
]
const ZONA_1 := "res://assets/ui/tarjeta/zona_1.png"
const VISTAS: Array[Vector2i] = [
	Vector2i(320, 224),
	Vector2i(320, 240),
	Vector2i(427, 240),
]


static func _leer_hotspots() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var path := "res://assets/ui/menu/imagenes.json"
	if not FileAccess.file_exists(path):
		return out
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if typeof(parsed) != TYPE_DICTIONARY:
		return out
	var piezas_raw: Variant = (parsed as Dictionary).get("piezas", {})
	if typeof(piezas_raw) != TYPE_DICTIONARY:
		return out
	var piezas: Dictionary = piezas_raw
	for i in 8:
		var entry_raw: Variant = piezas.get("cuadros_%d" % i, null)
		if typeof(entry_raw) != TYPE_DICTIONARY:
			return []
		var hs_raw: Variant = (entry_raw as Dictionary).get("hotspot", null)
		if typeof(hs_raw) != TYPE_ARRAY or (hs_raw as Array).size() < 2:
			return []
		var hs_arr: Array = hs_raw
		out.append(Vector2i(int(hs_arr[0]), int(hs_arr[1])))
	return out


static func _expected_frame(t: int) -> int:
	@warning_ignore("integer_division")
	return (t * 88 / 100) % 8


static func _make_card(screen: Vector2i) -> ActCard:
	var card := ActCard.new()
	card.auto_step = false
	card.setup(TITULO, ZONA_1, screen)
	return card


# 1) Posición de la cinta en 16 ticks seguidos contra la fórmula floor(t * 88 / 100) mod 8,
#    tanto en CheckerRibbon como en ActCard (incluyendo salida) y MenuBackground.
func test_posicion_cinta_16_ticks_contra_formula() -> Variant:
	var hs := _leer_hotspots()
	if hs.size() != 8:
		return "no se pudieron leer los 8 hotspots desde menu/imagenes.json"

	var card := _make_card(Vector2i(320, 240))
	var bg := MenuBackground.new()
	bg.auto_step = false
	bg.setup(UiStyle.MENU_VIEW_WIDE)

	var err := ""
	var card_ribbons := card.get_ribbons()
	var menu_ribbons := bg.get_ribbons()
	if card_ribbons.size() != 2 or menu_ribbons.size() != 2:
		err = "cantidad de cintas inesperada: tarjeta=%d menu=%d" % [
			card_ribbons.size(), menu_ribbons.size()
		]

	if err == "":
		for t in 16:
			var f := _expected_frame(t)
			var delta := Vector2(hs[0] - hs[f])
			var exp_arriba := ActCard.CUADROS_ARRIBA_POS + delta
			var exp_abajo := ActCard.CUADROS_ABAJO_POS + delta
			var exp_menu_a := Vector2(UiStyle.MENU_CUADROS_POS_A) + delta
			var exp_menu_b := Vector2(UiStyle.MENU_CUADROS_POS_B) + delta
			if card_ribbons[0].primary_position() != exp_arriba:
				err = "tarjeta arriba tick %d (cuadro %d): %s, esperado %s" % [
					t, f, str(card_ribbons[0].primary_position()), str(exp_arriba)
				]
				break
			if card_ribbons[1].primary_position() != exp_abajo:
				err = "tarjeta abajo tick %d (cuadro %d): %s, esperado %s" % [
					t, f, str(card_ribbons[1].primary_position()), str(exp_abajo)
				]
				break
			if menu_ribbons[0].primary_position() != exp_menu_a:
				err = "menu A tick %d (cuadro %d): %s, esperado %s" % [
					t, f, str(menu_ribbons[0].primary_position()), str(exp_menu_a)
				]
				break
			if menu_ribbons[1].primary_position() != exp_menu_b:
				err = "menu B tick %d (cuadro %d): %s, esperado %s" % [
					t, f, str(menu_ribbons[1].primary_position()), str(exp_menu_b)
				]
				break
			card.step()
			bg.step()

	# En la salida de la tarjeta (t > 155) el deslizamiento sigue activo encima del desplazamiento de salida.
	if err == "":
		while card.tick < 160:
			card.step()
		for t in range(160, 166):
			var f := _expected_frame(t)
			var delta := Vector2(hs[0] - hs[f])
			var exit_arriba := ActCard.CUADROS_ARRIBA_EXIT * float(t - ActCard.DRIFT_END)
			var exp_arriba := ActCard.CUADROS_ARRIBA_POS + delta + Vector2(roundi(exit_arriba.x), roundi(exit_arriba.y))
			if card_ribbons[0].primary_position() != exp_arriba:
				err = "salida tarjeta arriba tick %d: %s, esperado %s" % [
					t, str(card_ribbons[0].primary_position()), str(exp_arriba)
				]
				break
			card.step()

	card.free()
	bg.free()
	return true if err == "" else err


# 2) La cinta nunca permanece quieta más de dos ticks seguidos.
func test_cinta_nunca_quieta_mas_de_dos_ticks_seguidos() -> Variant:
	var ribbon := CheckerRibbon.new()
	ribbon.setup(Vector2i(-197, -8), Vector2i(320, 240))
	var err := ""
	var prev_pos := Vector2(INF, INF)
	var same_streak := 0
	for t in 100:
		ribbon.apply_tick(t)
		var pos := ribbon.primary_position()
		if pos == prev_pos:
			same_streak += 1
			if same_streak > 2:
				err = "cinta quieta %d ticks seguidos hasta el tick %d en %s" % [
					same_streak, t, str(pos)
				]
				break
		else:
			same_streak = 1
			prev_pos = pos
	ribbon.free()
	return true if err == "" else err


# 3) Sin extremos visibles en todos los ticks de 0 a 155 y en las tres vistas
#    (320x224, 320x240 y 427x240): la composición de cada cinta coincide píxel a
#    píxel con la cinta infinita a lo largo de la diagonal.
func test_sin_extremos_visibles_ticks_0_a_155_en_tres_vistas() -> Variant:
	var tex := load(CheckerRibbon.TEXTURE_PATH) as Texture2D
	if tex == null:
		return "falta %s" % CheckerRibbon.TEXTURE_PATH
	var src := tex.get_image()
	if src == null:
		return "no se pudo leer la Image de %s" % CheckerRibbon.TEXTURE_PATH
	if src.get_format() != Image.FORMAT_RGBA8:
		src.convert(Image.FORMAT_RGBA8)
	var src_rect := Rect2i(0, 0, mini(CheckerRibbon.REGION_WIDTH, src.get_width()), src.get_height())

	for vsize in VISTAS:
		var card := _make_card(vsize)
		var ribbons := card.get_ribbons()
		var err := ""
		if ribbons.size() != 2:
			err = "vista %s: esperadas 2 cintas, hay %d" % [str(vsize), ribbons.size()]

		if err == "":
			var actual_img := Image.create(vsize.x, vsize.y, false, Image.FORMAT_RGBA8)
			var ref_img := Image.create(vsize.x, vsize.y, false, Image.FORMAT_RGBA8)
			var empty_data := actual_img.get_data()
			for t in 156:
				for r_idx in 2:
					var ribbon := ribbons[r_idx]
					actual_img.fill(Color(0, 0, 0, 0))
					ribbon.blend_into(actual_img)
					var actual_data := actual_img.get_data()
					if actual_data == empty_data:
						err = "vista %s tick %d cinta %d sin píxeles visibles" % [
							str(vsize), t, r_idx
						]
						break
					ref_img.fill(Color(0, 0, 0, 0))
					var base := Vector2i(
						roundi(ribbon.primary_position().x),
						roundi(ribbon.primary_position().y)
					)
					for k in range(-3, 4):
						ref_img.blend_rect(src, src_rect, base + k * CheckerRibbon.TILE_STEP)
					if actual_data != ref_img.get_data():
						err = "vista %s tick %d cinta %d muestra extremo visible" % [
							str(vsize), t, r_idx
						]
						break
				if err != "":
					break
				if t < 155:
					card.step()
		card.free()
		if err != "":
			return err
	return true


# 4) La tira roja con zigzag cambia en cada tick (velocidad 100: t mod 8).
func test_tira_cambia_en_cada_tick() -> Variant:
	var card := _make_card(Vector2i(320, 240))
	var tira := card.get_node("Art/Tira") as Sprite2D
	var err := ""
	var prev_tex: Texture2D = null
	for t in 16:
		var exp_tex := load(ActCard.TIRA % (t % 8)) as Texture2D
		if tira.texture != exp_tex:
			err = "tick %d: textura de Tira no coincide con tira_%d.png" % [t, t % 8]
			break
		if prev_tex != null and tira.texture == prev_tex:
			err = "tick %d: Tira no cambió respecto al tick anterior" % t
			break
		prev_tex = tira.texture
		card.step()
	card.free()
	return true if err == "" else err


# 5) MenuBackground y ActCard usan la misma clase CheckerRibbon y el mismo juego de cuadros en menu/.
func test_menu_y_tarjeta_usan_misma_clase() -> Variant:
	var card := _make_card(Vector2i(320, 240))
	var bg := MenuBackground.new()
	bg.auto_step = false
	bg.setup(UiStyle.MENU_VIEW_WIDE)

	var card_ribbons := card.get_ribbons()
	var menu_ribbons := bg.get_ribbons()
	var err := ""
	if card_ribbons.size() != 2 or menu_ribbons.size() != 2:
		err = "esperadas 2 cintas en cada uno: tarjeta=%d menu=%d" % [
			card_ribbons.size(), menu_ribbons.size()
		]
	if err == "":
		for r in card_ribbons + menu_ribbons:
			if not (r is CheckerRibbon) or r.get_script() != CheckerRibbon:
				err = "cinta %s no es instancia de CheckerRibbon" % str(r.name)
				break
			if r.ribbon_texture() == null or r.ribbon_texture().resource_path != CheckerRibbon.TEXTURE_PATH:
				err = "cinta %s no usa %s" % [str(r.name), CheckerRibbon.TEXTURE_PATH]
				break
	if err == "":
		if FileAccess.file_exists("res://assets/ui/tarjeta/cuadros_0.png"):
			err = "sigue existiendo res://assets/ui/tarjeta/cuadros_0.png"

	card.free()
	bg.free()
	return true if err == "" else err


static func _componentes_cuadros(img: Image) -> Array[Dictionary]:
	var w := img.get_width()
	var h := img.get_height()
	var data := img.get_data()
	var visited := PackedByteArray()
	visited.resize(w * h)
	var comps: Array[Dictionary] = []
	var dirs: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
	for y in h:
		for x in w:
			var start_idx := y * w + x
			if visited[start_idx] != 0 or data[start_idx * 4 + 3] == 0:
				continue
			var q: Array[Vector2i] = [Vector2i(x, y)]
			visited[start_idx] = 1
			var head := 0
			var count := 0
			var min_x := x
			var max_x := x
			var min_y := y
			var max_y := y
			var sum_x := 0
			while head < q.size():
				var p := q[head]
				head += 1
				count += 1
				sum_x += p.x
				if p.x < min_x:
					min_x = p.x
				if p.x > max_x:
					max_x = p.x
				if p.y < min_y:
					min_y = p.y
				if p.y > max_y:
					max_y = p.y
				for d in dirs:
					var nx := p.x + d.x
					var ny := p.y + d.y
					if nx >= 0 and nx < w and ny >= 0 and ny < h:
						var nidx := ny * w + nx
						if visited[nidx] == 0 and data[nidx * 4 + 3] != 0:
							visited[nidx] = 1
							q.append(Vector2i(nx, ny))
			var touches_edge := (min_x == 0 or max_x == w - 1 or min_y == 0 or max_y == h - 1)
			comps.append({
				"count": count,
				"min_x": min_x,
				"max_x": max_x,
				"min_y": min_y,
				"max_y": max_y,
				"cx": float(sum_x) / float(count),
				"touches_edge": touches_edge,
			})
	comps.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return float(a["cx"]) < float(b["cx"])
	)
	return comps


static func _verificar_union_cinta(
	ribbon: CheckerRibbon, vsize: Vector2i, label: String, phase: int
) -> String:
	var img := Image.create(vsize.x, vsize.y, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	ribbon.blend_into(img)
	var comps := _componentes_cuadros(img)
	var interior_count := 0
	for i in comps.size():
		var c := comps[i]
		if bool(c["touches_edge"]):
			continue
		interior_count += 1
		var px := int(c["count"])
		if px < 285 or px > 306:
			return "%s vista %s fase %d cuadro %d mide %d px (esperado 285..306, x=%d..%d)" % [
				label, str(vsize), phase, i, px, int(c["min_x"]), int(c["max_x"])
			]
		if i > 0 and not bool(comps[i - 1]["touches_edge"]):
			var dx := float(c["cx"]) - float(comps[i - 1]["cx"])
			if dx < 28.0 or dx > 31.0:
				return "%s vista %s fase %d separación x=%.2f px entre cuadros %d y %d (esperado 28..31)" % [
					label, str(vsize), phase, dx, i - 1, i
				]
	if interior_count < 1:
		return "%s vista %s fase %d no tiene cuadros interiores" % [
			label, str(vsize), phase
		]
	return ""


# 6) Unión de copias: sin medio cuadro suelto; todos los cuadros que no tocan
#    el borde miden entre 285 y 306 px y se separan 28 a 31 px en x, en las
#    tres vistas y en las 8 fases.
func test_union_copias_cuadros_uniformes_en_tres_vistas_y_ocho_fases() -> Variant:
	var phase_ticks: Array[int] = [0, 2, 3, 4, 5, 6, 7, 8]
	for p_idx in phase_ticks.size():
		if CheckerRibbon.frame_for_tick(phase_ticks[p_idx]) != p_idx:
			return "tick %d no corresponde a fase %d" % [phase_ticks[p_idx], p_idx]

	for vsize in VISTAS:
		var card := _make_card(vsize)
		var bg := MenuBackground.new()
		bg.auto_step = false
		bg.setup(vsize)
		var card_ribbons := card.get_ribbons()
		var menu_ribbons := bg.get_ribbons()
		var err := ""
		for p_idx in phase_ticks.size():
			var t := phase_ticks[p_idx]
			for r_idx in card_ribbons.size():
				card_ribbons[r_idx].apply_tick(t)
				err = _verificar_union_cinta(
					card_ribbons[r_idx], vsize, "tarjeta[%d]" % r_idx, p_idx
				)
				if err != "":
					break
			if err != "":
				break
			for r_idx in menu_ribbons.size():
				menu_ribbons[r_idx].apply_tick(t)
				err = _verificar_union_cinta(
					menu_ribbons[r_idx], vsize, "menu[%d]" % r_idx, p_idx
				)
				if err != "":
					break
			if err != "":
				break
		card.free()
		bg.free()
		if err != "":
			return err
	return true
