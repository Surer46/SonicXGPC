extends RefCounted
## A412: fondo remake del Acto 2 de Peak Panic (lago arriba y caverna bajo el
## agua en Y = 5285, bajando en bloque sin saltos), sin huecos en 4:3, 16:9 y
## 21:9, y sin alterar el modo ORIGINAL.

const TEST_CONFIG := "user://test_a412_settings.cfg"
const ACT_2 := "res://levels/peak_panic/act_2/peak_panic_2.tscn"
const BG := preload("res://levels/peak_panic/common/peak_panic_background.gd")
const PP_PARALLAX := preload("res://levels/peak_panic/common/peak_panic_parallax.gd")
const WIDE := Vector2i(427, 240)
const VIEWS: Array[Vector2i] = [
	Vector2i(320, 224),
	Vector2i(427, 240),
	Vector2i(560, 240),
]

const LAKE_SPECS: Array[Array] = [
	["act1_sky", 0, 0.01, 0.0],
	["act1_aurora", 0, 0.03, 0.0],
	["act1_mountains", 62, 0.06, 0.0],
	["act1_rocks_far", 124, 0.11, 0.0],
	["act2_lake_shore", 137, 0.13, 0.0],
	["act2_lake_far", 149, 0.17, 37.0],
	["act2_lake_mid", 173, 0.23, 113.0],
	["act2_lake_near", 209, 0.31, 211.0],
]
const CAVE_SPECS: Array[Array] = [
	["act2_cave_back", 0, 0.02, 0.0],
	["act2_cave_far", 78, 0.05, 0.0],
	["act2_cave_rocks_far", 116, 0.09, 0.0],
	["act2_cave_rocks_mid", 150, 0.14, 56.0],
	["act2_cave_ceiling_far", 0, 0.17, 0.0],
	["act2_cave_columns", 0, 0.2, 0.0],
	["act2_cave_ceiling", 0, 0.26, 0.0],
	["act2_cave_floor", 192, 0.3, 0.0],
]


static func _isolate() -> Dictionary:
	var state := {
		"config": ScreenMode.config_path,
		"selected": ScreenMode.selected,
	}
	ScreenMode.config_path = TEST_CONFIG
	DirAccess.remove_absolute(TEST_CONFIG)
	var s := UserSettings.active()
	s.reset_to_defaults()
	s.apply_all(null)
	return state


static func _restore(state: Dictionary) -> void:
	DirAccess.remove_absolute(TEST_CONFIG)
	ScreenMode.config_path = str(state["config"])
	ScreenMode.selected = state["selected"]
	AudioCatalog.set_zone("")
	var s := UserSettings.active()
	s.reset_to_defaults()
	s.apply_all(null)


static func _open(character := "sonic", view := WIDE) -> Node2D:
	var prev := MenuRoutes.launched_character_id
	MenuRoutes.launched_character_id = character
	var scene: Node2D = (load(ACT_2) as PackedScene).instantiate()
	scene.with_audio = false
	var ok: bool = scene.setup(view, true, InputSource.new())
	MenuRoutes.launched_character_id = prev
	if ok:
		return scene
	scene.free()
	return null


static func _close(scene: Node2D) -> void:
	if scene != null:
		scene.free()
	AudioCatalog.set_zone("")


static func _all_remake_specs() -> Array[Array]:
	var out: Array[Array] = []
	out.append_array(LAKE_SPECS)
	out.append_array(CAVE_SPECS)
	return out


static func _all_original_names() -> Array[String]:
	var out := PP_PARALLAX.OUTSIDE_PIECES.duplicate()
	out.append_array(PP_PARALLAX.OUTSIDE_PIECES_ACT_2)
	out.append_array(PP_PARALLAX.INSIDE_PIECES)
	return out


func test_remake_16_capas_ocultas_originales_y_posiciones_clave() -> Variant:
	var st := _isolate()
	UserSettings.active().background_style = UserSettings.BackgroundStyle.REMAKE
	var sc := _open("sonic", WIDE)
	if sc == null:
		_restore(st)
		return "no cargó Acto 2"
	var px: LevelParallax = sc.parallax
	var err := ""
	var all_specs := _all_remake_specs()

	# Orden estricto de las 16 capas (8 lago detrás, 8 caverna delante).
	var last_idx := -1
	for spec in all_specs:
		var name_id := str(spec[0])
		var p := px.piece(name_id)
		if p == null:
			err += "falta capa %s; " % name_id
			continue
		var idx := px.pieces.find(p)
		if idx <= last_idx:
			err += "orden incorrecto en %s (%d <= %d); " % [name_id, idx, last_idx]
		last_idx = idx

	# Y = 4000: lago visible, caverna no se ve, originales ocultas (OUTSIDE e INSIDE).
	for bg_state: int in [BG.OUTSIDE, BG.INSIDE]:
		sc.level.triggers.resume_background(bg_state)
		sc.level.camera.cam_x = 0
		sc.level.camera.cam_y = 4000
		px.step(sc.level)
		for obj in _all_original_names():
			var p := px.piece(obj)
			if p != null and p.sprite.visible:
				err += "original %s visible con bg=%d; " % [obj, bg_state]
		for spec in LAKE_SPECS:
			var p := px.piece(str(spec[0]))
			if p == null or not p.sprite.visible:
				err += "lago %s oculto en Y=4000; " % str(spec[0])
			elif int(p.sprite.position.y) != 4000 + int(spec[1]):
				err += "lago %s y=%s != %d; " % [str(spec[0]), str(p.sprite.position.y), 4000 + int(spec[1])]
		for spec in CAVE_SPECS:
			var p := px.piece(str(spec[0]))
			if p != null and p.sprite.visible:
				err += "caverna %s visible en Y=4000; " % str(spec[0])

	# Y = 5165: la caverna empieza a 120 px (5285 - 5165 = 120).
	sc.level.camera.cam_x = 0
	sc.level.camera.cam_y = 5165
	px.step(sc.level)
	for spec in LAKE_SPECS:
		var p := px.piece(str(spec[0]))
		if not p.sprite.visible or int(p.sprite.position.y) != 5165 + int(spec[1]):
			err += "lago %s mal en Y=5165; " % str(spec[0])
	for spec in CAVE_SPECS:
		var p := px.piece(str(spec[0]))
		var want_y := 5165 + 120 + int(spec[1])
		if not p.sprite.visible or int(p.sprite.position.y) != want_y:
			err += "caverna %s en Y=5165: vis=%s y=%s != %d; " % [
				str(spec[0]), str(p.sprite.visible), str(p.sprite.position.y), want_y]
	var cave_back_img := px.piece("act2_cave_back").base_texture.get_image()
	if cave_back_img == null or cave_back_img.get_pixel(0, 0).a < 0.99:
		err += "act2_cave_back no es opaca; "

	# Y = 5500: la caverna llena la vista (desplazamiento 0) y avanza en X.
	sc.level.camera.cam_x = 1000
	sc.level.camera.cam_y = 5500
	px.step(sc.level)
	for spec in CAVE_SPECS:
		var name_id := str(spec[0])
		var speed := float(spec[2])
		var init_x := float(spec[3])
		var p := px.piece(name_id)
		var want_y := 5500 + int(spec[1])
		var want_x := int(1000.0 + fmod(-1000.0 * speed - init_x, float(p.a)))
		if not p.sprite.visible or int(p.sprite.position.y) != want_y \
				or int(p.sprite.position.x) != want_x:
			err += "caverna %s en Y=5500 X=1000: vis=%s pos=%s != (%d,%d); " % [
				name_id, str(p.sprite.visible), str(p.sprite.position), want_x, want_y]
	var back_sp := px.piece("act2_cave_back").sprite
	var floor_sp := px.piece("act2_cave_floor").sprite
	if back_sp.position.y > 5500 or back_sp.position.y + back_sp.region_rect.size.y < 5500 + WIDE.y:
		err += "act2_cave_back no llena vista en Y=5500; "
	if floor_sp.position.y + floor_sp.region_rect.size.y < 5500 + WIDE.y:
		err += "act2_cave_floor no llega al fondo en Y=5500; "

	_close(sc)
	_restore(st)
	return true if err == "" else err


func test_transicion_paso_a_paso_y_agua_fija_en_5285() -> Variant:
	var st := _isolate()
	UserSettings.active().background_style = UserSettings.BackgroundStyle.REMAKE
	var sc := _open("sonic", WIDE)
	if sc == null:
		_restore(st)
		return "no cargó Acto 2"
	var px: LevelParallax = sc.parallax
	var err := ""
	var cave_back := px.piece("act2_cave_back")
	var cave_floor := px.piece("act2_cave_floor")

	# Avanzar la vista de 1 en 1 px desde justo antes de asomar hasta pasado 5285.
	var prev_screen_y := -1
	for top: int in range(5044, 5291):
		sc.level.camera.cam_x = 14800
		sc.level.camera.cam_y = top
		px.step(sc.level)
		var want_offset := clampi(PP_PARALLAX.ACT_2_WATER_Y - top, 0, WIDE.y)
		var want_vis := want_offset < WIDE.y
		if cave_back.sprite.visible != want_vis:
			err += "top=%d vis=%s != %s; " % [top, str(cave_back.sprite.visible), str(want_vis)]
			break
		var screen_y := int(cave_back.sprite.position.y) - top
		if screen_y != want_offset:
			err += "top=%d screen_y=%d != %d; " % [top, screen_y, want_offset]
			break
		if int(cave_floor.sprite.position.y) - top != want_offset + 192:
			err += "top=%d floor no baja en bloque; " % top
			break
		if prev_screen_y >= 0:
			var expected_delta := -1 if top > 5045 and top <= 5285 else 0
			if screen_y - prev_screen_y != expected_delta:
				err += "top=%d salto=%d != %d; " % [top, screen_y - prev_screen_y, expected_delta]
				break
		prev_screen_y = screen_y

	# Cruzar x = 14600 (agua pasa de 7000 a 5285) no mueve la caverna.
	sc.level.camera.cam_y = 5165
	sc.player.set_pixel_position(14500, 5100)
	sc.level.tick()
	sc.level.camera.cam_y = 5165
	px.step(sc.level)
	var y_before := int(cave_back.sprite.position.y)
	sc.player.set_pixel_position(14700, 5100)
	sc.level.tick()
	sc.level.camera.cam_y = 5165
	px.step(sc.level)
	var y_after := int(cave_back.sprite.position.y)
	if y_before != 5285 or y_after != 5285:
		err += "salto al cruzar x=14600: antes=%d despues=%d; " % [y_before, y_after]

	_close(sc)
	_restore(st)
	return true if err == "" else err


func test_sin_huecos_en_4_3_16_9_y_21_9_y_ambos_inicios() -> Variant:
	var st := _isolate()
	UserSettings.active().background_style = UserSettings.BackgroundStyle.REMAKE
	var err := ""
	var all_specs := _all_remake_specs()

	# Inicios reales de Sonic (29, 204) y Knuckles (14894, 5096).
	for character: String in ["sonic", "knuckles"]:
		var sc_c := _open(character, WIDE)
		if sc_c == null:
			err += "no cargó con %s; " % character
			continue
		sc_c.level.tick()
		var px_c: LevelParallax = sc_c.parallax
		px_c.step(sc_c.level)
		if not px_c.piece("act1_sky").sprite.visible:
			err += "%s sin cielo visible al inicio; " % character
		for obj in _all_original_names():
			var p := px_c.piece(obj)
			if p != null and p.sprite.visible:
				err += "%s mostró original %s al inicio; " % [character, obj]
		_close(sc_c)

	# Sin huecos, píxel entero, sin estirar ni reflejar en 4:3, 16:9 y 21:9.
	var sc := _open("sonic", WIDE)
	if sc == null:
		_restore(st)
		return "no cargó Acto 2"
	var px: LevelParallax = sc.parallax
	for view in VIEWS:
		sc.resize_view(view)
		for cam_x: int in [0, 123, 1000, 14800]:
			for cam_y: int in [200, 4000, 5165, 5500]:
				sc.level.camera.cam_x = cam_x
				sc.level.camera.cam_y = cam_y
				px.step(sc.level)
				var top: int = sc.level.camera.view_y()
				var cave_off := clampi(PP_PARALLAX.ACT_2_WATER_Y - top, 0, view.y)
				for spec in all_specs:
					var name_id := str(spec[0])
					var sp := px.piece(name_id).sprite
					if not sp.visible:
						continue
					if sp.position != Vector2(int(sp.position.x), int(sp.position.y)):
						err += "%s pos no entera %s; " % [name_id, str(sp.position)]
					if sp.scale != Vector2.ONE or sp.flip_h or sp.flip_v:
						err += "%s estirado o reflejado; " % name_id
					var left_x := sp.position.x
					var right_x := left_x + sp.region_rect.size.x
					if left_x > cam_x or right_x < cam_x + view.x:
						err += "%s hueco X en %s cam_x=%d: [%.0f, %.0f]; " % [
							name_id, str(view), cam_x, left_x, right_x]
				var sky := px.piece("act1_sky").sprite
				if sky.position.y > top or sky.position.y + sky.region_rect.size.y < top + view.y:
					err += "hueco Y lago cielo en %s top=%d; " % [str(view), top]
				var near := px.piece("act2_lake_near").sprite
				if near.position.y + near.region_rect.size.y < top + view.y:
					err += "hueco Y lago cerca en %s top=%d; " % [str(view), top]
				if cave_off < view.y:
					var cb := px.piece("act2_cave_back").sprite
					if int(cb.position.y) != top + cave_off \
							or cb.position.y + cb.region_rect.size.y < top + view.y:
						err += "hueco Y caverna en %s top=%d; " % [str(view), top]
				if err != "":
					break
			if err != "":
				break
		if err != "":
			break

	_close(sc)
	_restore(st)
	return true if err == "" else err


func test_original_y_bloqueo_en_caliente() -> Variant:
	var st := _isolate()
	var s := UserSettings.active()
	var err := ""

	# Con ORIGINAL: mismas piezas y visibilidad que antes, ninguna capa remake.
	s.background_style = UserSettings.BackgroundStyle.ORIGINAL
	var sc := _open("sonic", WIDE)
	if sc == null:
		_restore(st)
		return "no cargó Acto 2 ORIGINAL"
	var px: LevelParallax = sc.parallax
	for spec in _all_remake_specs():
		if px.piece(str(spec[0])) != null:
			err += "ORIGINAL añadió %s; " % str(spec[0])
	var outdoor := PP_PARALLAX.OUTSIDE_PIECES.duplicate()
	outdoor.append_array(PP_PARALLAX.OUTSIDE_PIECES_ACT_2)

	sc.level.triggers.resume_background(BG.OUTSIDE)
	px.step(sc.level)
	for obj in outdoor:
		if not px.piece(obj).sprite.visible:
			err += "ORIGINAL ocultó %s en OUTSIDE; " % obj
	for obj in PP_PARALLAX.INSIDE_PIECES:
		if px.piece(obj).sprite.visible:
			err += "ORIGINAL mostró %s en OUTSIDE; " % obj

	sc.level.triggers.resume_background(BG.INSIDE)
	px.step(sc.level)
	for obj in outdoor:
		if px.piece(obj).sprite.visible:
			err += "ORIGINAL mostró %s en INSIDE; " % obj
	for obj in PP_PARALLAX.INSIDE_PIECES:
		if not px.piece(obj).sprite.visible:
			err += "ORIGINAL ocultó %s en INSIDE; " % obj

	# Cambiar a REMAKE con el nivel ya montado no altera el fondo.
	s.background_style = UserSettings.BackgroundStyle.REMAKE
	sc.level.triggers.resume_background(BG.OUTSIDE)
	px.step(sc.level)
	if px.piece("act1_sky") != null or not px.piece("Level_Parallax_Piece 1").sprite.visible:
		err += "cambiar ORIGINAL->REMAKE alteró Acto 2 montado; "
	_close(sc)

	# Montado en REMAKE -> pasar a ORIGINAL no cambia el fondo.
	s.background_style = UserSettings.BackgroundStyle.REMAKE
	var sc_r := _open("sonic", WIDE)
	var px_r: LevelParallax = sc_r.parallax
	sc_r.level.camera.cam_y = 5165
	px_r.step(sc_r.level)
	s.background_style = UserSettings.BackgroundStyle.ORIGINAL
	px_r.step(sc_r.level)
	if not px_r.piece("act1_sky").sprite.visible \
			or not px_r.piece("act2_cave_back").sprite.visible \
			or px_r.piece("Level_Parallax_Piece 1").sprite.visible:
		err += "cambiar REMAKE->ORIGINAL alteró Acto 2 montado; "
	_close(sc_r)

	_restore(st)
	return true if err == "" else err
