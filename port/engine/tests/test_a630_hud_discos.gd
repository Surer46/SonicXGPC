extends RefCounted
## A630: HUD de los Bonus Stages al estilo de la demo (discos), anclaje en
## 4:3, 16:9 y 21:9, tiempo de dos cifras, LINK solo con cadena, púa por
## personaje, sin cargas tras setup() y compatibilidad exacta con &"classic".

const SCENE := "res://levels/bonus_stages/bonus_stage.tscn"
const ASPECT_VIEWS: Array[Vector2i] = [
	Vector2i(320, 240), # 4:3
	Vector2i(427, 240), # 16:9
	Vector2i(560, 240), # 21:9
]
## Pares de piezas que NO deben solaparse entre sí (el disco/placa contiene sus
## cifras/iconos, así que se comparan los grupos y sus elementos internos).
const DISJOINT_GROUPS: Array[Array] = [
	["orbs_disc", "time_disc"],
	["orbs_disc", "rings_plate"],
	["time_disc", "score_plate"],
	["rings_plate", "score_plate"],
	["orbs_disc", "chain_plate"],
	["time_disc", "chain_plate"],
	["rings_plate", "chain_plate"],
	["score_plate", "chain_plate"],
	["ring_icon", "rings"],
	["score_label", "score"],
	["chain_label", "chain"],
	["chain", "chain_spike"],
	["chain_label", "chain_spike"],
]


static func _stage(view := Vector2i(427, 240),
		character := PhysicsConstants.CHARACTER_SONIC) -> BonusStage:
	var stage: BonusStage = (load(SCENE) as PackedScene).instantiate()
	stage.setup(1, character, view, InputSource.new())
	return stage


static func _close(stage: BonusStage) -> void:
	stage.audio.stop()
	stage.free()


static func _find_all(blits: Array[Dictionary], id: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for blit in blits:
		if blit["id"] == id:
			out.append(blit)
	return out


static func _bounds(blits: Array[Dictionary], id: String) -> Rect2:
	var found := _find_all(blits, id)
	if found.is_empty():
		return Rect2()
	var rect: Rect2 = found[0]["rect"]
	for i in range(1, found.size()):
		rect = rect.merge(found[i]["rect"])
	return rect


static func _clock_text(blits: Array[Dictionary]) -> String:
	var found := _find_all(blits, "clock")
	found.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return a["rect"].position.x < b["rect"].position.x)
	var out := ""
	for blit in found:
		var file := (blit["tex"] as Texture2D).resource_path.get_file()
		out += file.trim_prefix("big_").trim_suffix(".png")
	return out


static func _classic_reference_blits(stage: BonusStage) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var data: Dictionary = JSON.parse_string(
			FileAccess.get_file_as_string(BonusRun.STAGES_PATH))["hud"]
	var digits := BonusHud.digit_images(data, stage.image)
	var safe := ScreenMode.safe_rect(stage.view_size)
	var left := Vector2(safe.position.x, 0)
	var at_of := func(obj_name: String) -> Vector2:
		var p := BonusHud.position_of(data, obj_name)
		if p.x < BonusHud.LEFT_GROUP_X:
			p.x += safe.position.x
		elif p.x > BonusHud.RIGHT_GROUP_X:
			p.x += safe.end.x - BonusHud.BASE_WIDTH
		else:
			p.x += floorf((stage.view_size.x - BonusHud.BASE_WIDTH) / 2.0)
		return p
	BonusHud.add_image(out, "orb_icon", stage.image(BonusHud.ORB_ICON_IMAGE),
			Vector2(21, 44) + left)
	BonusHud.add_number(out, "orbs", digits, stage.run.blue_orbs, at_of.call("blueorbs"))
	BonusHud.add_number(out, "quota", digits, stage.run.quota,
			at_of.call("finalmaskbonustime 2"))
	BonusHud.add_image(out, "ring_icon", stage.image(BonusHud.RING_ICON_IMAGE),
			Vector2(21, 22) + left)
	BonusHud.add_number(out, "rings", digits, stage.run.rings, Vector2(60, 29) + left)
	BonusHud.add_image(out, "score_label",
			stage.image(int(data["Active 76"]["images"][0])), at_of.call("Active 76"))
	BonusHud.add_number(out, "score", digits, stage.run.score, at_of.call("bonusscore"))
	BonusHud.add_image(out, "hourglass",
			stage.image(int(data["Active 68"]["images"][0])), at_of.call("Active 68"))
	BonusHud.add_number(out, "clock", digits, stage.run.time_left,
			at_of.call("finalmaskmilli 2"))
	if stage.run.time_left < PhysicsConstants.BONUS_CLOCK_PADDED_BELOW_S:
		BonusHud.add_number(out, "clock_zero", digits, 0,
				at_of.call("finalmaskseconds 2"))
	if stage.run.combo.link_chain() > 0:
		BonusHud.add_image(out, "chain_label",
				stage.image(int(data["Active 10"]["images"][0])), at_of.call("Active 10"))
		BonusHud.add_number(out, "chain", digits, stage.run.combo.link_chain(),
				at_of.call("linkchain"))
	return out


func test_nada_se_encima_ni_se_sale_en_4_3_16_9_y_21_9() -> Variant:
	for view in ASPECT_VIEWS:
		var stage := _stage(view)
		stage.run.blue_orbs = 128
		stage.run.rings = 999
		stage.run.score = 1234560
		stage.run.time_left = 9
		stage.run.combo.count = 6
		stage.run.combo.timer = 60
		var blits := stage.hud.blits()
		var screen := Rect2(Vector2.ZERO, view)
		var problem := ""
		for blit in blits:
			if not screen.encloses(blit["rect"]):
				problem = "%s fuera de %s: %s" % [blit["id"], view, blit["rect"]]
				break
		if problem == "":
			for pair in DISJOINT_GROUPS:
				var a := _bounds(blits, pair[0])
				var b := _bounds(blits, pair[1])
				if a.has_area() and b.has_area() and a.intersects(b):
					problem = "%s %s pisa a %s %s en %s" % [pair[0], a, pair[1], b, view]
					break
		# La placa de puntos crece hacia la izquierda para alojar 7 cifras + rótulo.
		var score_plate := _bounds(blits, "score_plate")
		var score_label := _bounds(blits, "score_label")
		var score_digits := _bounds(blits, "score")
		if problem == "" and (not score_plate.encloses(Rect2(score_label.position.x,
				score_plate.position.y, score_label.size.x, score_plate.size.y))
				or not score_plate.encloses(Rect2(score_digits.position.x,
				score_plate.position.y, score_digits.size.x, score_plate.size.y))):
			problem = "placa de puntos corta en %s: %s vs %s / %s" % [
					view, score_plate, score_label, score_digits]
		# En pantallas más anchas, izquierda y derecha se anclan a sus bordes.
		var orbs_disc := _bounds(blits, "orbs_disc")
		var time_disc := _bounds(blits, "time_disc")
		if problem == "" and (orbs_disc.position.x > 16.0
				or time_disc.end.x < view.x - 16.0):
			problem = "discos sin anclar en %s: %s / %s" % [view, orbs_disc, time_disc]
		_close(stage)
		if problem != "":
			return problem
	return true


func test_tiempo_siempre_dos_cifras_sin_reloj_de_arena() -> Variant:
	var stage := _stage()
	var seen := {}
	for t in [0, 9, 10, 45]:
		stage.run.time_left = t
		var blits := stage.hud.blits()
		seen[t] = _clock_text(blits)
		if not _find_all(blits, "hourglass").is_empty():
			_close(stage)
			return "se dibujó el reloj de arena en demo"
	_close(stage)
	if seen != {0: "00", 9: "09", 10: "10", 45: "45"}:
		return "reloj inesperado: %s" % seen
	return true


func test_link_solo_con_cadena_y_sube_con_tactil() -> Variant:
	var prev_mobile: Variant = TouchAvailability.force_mobile
	var prev_touch: Variant = TouchAvailability.force_touchscreen
	TouchAvailability.force_mobile = false
	TouchAvailability.force_touchscreen = false
	var stage := _stage()
	stage.run.combo.count = 0
	var none_at_0 := _find_all(stage.hud.blits(), "chain_plate").is_empty()
	stage.run.combo.count = 1
	var none_at_1 := _find_all(stage.hud.blits(), "chain_plate").is_empty()
	stage.run.combo.count = 6
	stage.run.combo.timer = 60
	var y_pc := _bounds(stage.hud.blits(), "chain_plate").position.y
	TouchAvailability.force_mobile = true
	TouchAvailability.force_touchscreen = true
	var y_touch := _bounds(stage.hud.blits(), "chain_plate").position.y
	_close(stage)
	TouchAvailability.reset_runtime_state()
	TouchAvailability.force_mobile = prev_mobile
	TouchAvailability.force_touchscreen = prev_touch
	if not none_at_0 or not none_at_1:
		return "LINK apareció sin cadena: 0=%s 1=%s" % [none_at_0, none_at_1]
	if y_pc != 214.0 or y_touch != 196.0:
		return "Y de LINK: PC=%s táctil=%s (esperado 214 / 196)" % [y_pc, y_touch]
	return true


func test_pua_por_personaje_y_hud_style() -> Variant:
	var settings := UserSettings.active()
	var prev_style := settings.hud_style
	settings.hud_style = UserSettings.HudStyle.PLUS
	var images := {}
	for cid in [PhysicsConstants.CHARACTER_SONIC, PhysicsConstants.CHARACTER_TAILS,
			PhysicsConstants.CHARACTER_KNUCKLES]:
		var stage := _stage(Vector2i(427, 240), cid)
		stage.run.combo.count = 4
		stage.run.combo.timer = 60
		var spike := _find_all(stage.hud.blits(), "chain_spike")[0]["tex"] as Texture2D
		images[cid] = spike.get_image().get_data()
		_close(stage)
	settings.hud_style = UserSettings.HudStyle.CLASSIC
	var tails_stage := _stage(Vector2i(427, 240), PhysicsConstants.CHARACTER_TAILS)
	tails_stage.run.combo.count = 4
	tails_stage.run.combo.timer = 60
	var tails_classic := (_find_all(tails_stage.hud.blits(), "chain_spike")[0]["tex"]
			as Texture2D).get_image().get_data()
	_close(tails_stage)
	settings.hud_style = prev_style
	var st_diff: bool = images[PhysicsConstants.CHARACTER_SONIC] != images[PhysicsConstants.CHARACTER_TAILS]
	var sk_diff: bool = images[PhysicsConstants.CHARACTER_SONIC] != images[PhysicsConstants.CHARACTER_KNUCKLES]
	var tk_diff: bool = images[PhysicsConstants.CHARACTER_TAILS] != images[PhysicsConstants.CHARACTER_KNUCKLES]
	var classic_blue: bool = tails_classic == images[PhysicsConstants.CHARACTER_SONIC]
	if not st_diff or not sk_diff or not tk_diff:
		return "púas repetidas: ST=%s SK=%s TK=%s" % [st_diff, sk_diff, tk_diff]
	if not classic_blue:
		return "con HUD STYLE CLASSIC la púa de Tails no es azul"
	return true


func test_sin_cargas_tras_setup_y_placas_de_aviso() -> Variant:
	var stage := _stage()
	var loaded := stage.images_loaded
	stage.run.combo.count = 5
	stage.run.combo.timer = 60
	stage.hud.style = &"classic"
	stage.hud.blits()
	stage.hud.style = &"demo"
	stage.hud.blits()
	for i in 180:
		stage.step()
	var after := stage.images_loaded
	var blits := stage.hud.blits()
	var has_start := not _find_all(blits, "start").is_empty()
	var has_start_plate := not _find_all(blits, "start_plate").is_empty()
	stage.hud.style = &"classic"
	var classic_blits := stage.hud.blits()
	var classic_has_plate := not _find_all(classic_blits, "start_plate").is_empty()
	_close(stage)
	if after != loaded:
		return "imágenes cargadas tras setup(): %d -> %d" % [loaded, after]
	if not has_start or not has_start_plate:
		return "aviso de inicio en demo: start=%s plate=%s" % [has_start, has_start_plate]
	if classic_has_plate:
		return "classic no debe dibujar placa detrás de los avisos"
	return true


func test_classic_conserva_los_mismos_recortes() -> Variant:
	var stage := _stage()
	stage.hud.style = &"classic"
	stage.run.blue_orbs = 37
	stage.run.rings = 105
	stage.run.score = 2480
	stage.run.time_left = 9
	stage.run.combo.count = 6
	stage.run.combo.timer = 60
	var actual := stage.hud.blits()
	var expected := _classic_reference_blits(stage)
	_close(stage)
	if actual.size() != expected.size():
		return "cantidad distinta: %d vs %d" % [actual.size(), expected.size()]
	for i in actual.size():
		var a := actual[i]
		var e := expected[i]
		if a["id"] != e["id"] or a["tex"] != e["tex"] \
				or a["rect"] != e["rect"] or a["mod"] != e["mod"]:
			return "recorte %d distinto: %s vs %s" % [i, a, e]
	return true


func test_score_columnas_fijas_1_5_y_7_cifras() -> Variant:
	for view: Vector2i in [Vector2i(320, 240), Vector2i(427, 240)]:
		var stage := _stage(view)
		var shift := view.x - 427
		var want_label_x := float(308 + shift)
		var want_plate_x := want_label_x - 4.0
		var want_right_x := float(413 + shift)
		var problem := ""
		var first_plate := Rect2()
		for score: int in [5, 12345, 1234560]:
			stage.run.score = score
			var blits := stage.hud.blits()
			var label := _bounds(blits, "score_label")
			var digits := _bounds(blits, "score")
			var plate := _bounds(blits, "score_plate")
			var time_disc := _bounds(blits, "time_disc")
			var orbs_disc := _bounds(blits, "orbs_disc")
			if first_plate.size == Vector2.ZERO:
				first_plate = plate
			if label.position.x != want_label_x:
				problem = "%s score=%d label.x=%s != %s" % [view, score, label.position.x, want_label_x]
			elif digits.end.x != want_right_x:
				problem = "%s score=%d digits.end.x=%s != %s" % [view, score, digits.end.x, want_right_x]
			elif plate != first_plate or plate.position.x != want_plate_x:
				problem = "%s score=%d plate=%s (esperado fijo en x=%s)" % [view, score, plate, want_plate_x]
			elif digits.position.x <= label.end.x:
				problem = "%s score=%d SCORE pegado a cifras: %s vs %s" % [view, score, label, digits]
			elif plate.intersects(time_disc) or plate.intersects(orbs_disc):
				problem = "%s score=%d placa toca disco: %s" % [view, score, plate]
			if problem != "":
				break
		_close(stage)
		if problem != "":
			return problem
	return true
