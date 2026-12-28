extends RefCounted
## A412: fondo remake del Acto 2 de Peak Panic sigue los cambios de fondo,
## sin huecos en 4:3, 16:9 y 21:9, y sin alterar el modo ORIGINAL.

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

	# El fondo remake sigue el estado original, independientemente de Y.
	for bg_state: int in [BG.OUTSIDE, BG.INSIDE]:
		sc.level.triggers.resume_background(bg_state)
		sc.level.camera.cam_x = 0
		sc.level.camera.cam_y = 4000
		px.step(sc.level)
		for obj in _all_original_names():
			var p := px.piece(obj)
			if p != null and p.sprite.visible:
				err += "original %s visible con bg=%d; " % [obj, bg_state]
		for top: int in [4000, 5096, 5596]:
			sc.level.camera.cam_y = top
			px.step(sc.level)
			for spec in LAKE_SPECS:
				var p := px.piece(str(spec[0]))
				if p == null or p.sprite.visible != (bg_state == BG.OUTSIDE):
					err += "lago %s vis incorrecta bg=%d top=%d; " % [str(spec[0]), bg_state, top]
				elif bg_state == BG.OUTSIDE and int(p.sprite.position.y) != top + int(spec[1]):
					err += "lago %s y incorrecta top=%d; " % [str(spec[0]), top]
			for spec in CAVE_SPECS:
				var p := px.piece(str(spec[0]))
				if p == null or p.sprite.visible != (bg_state != BG.OUTSIDE):
					err += "caverna %s vis incorrecta bg=%d top=%d; " % [str(spec[0]), bg_state, top]
				elif bg_state != BG.OUTSIDE and int(p.sprite.position.y) != top + int(spec[1]):
					err += "caverna %s y incorrecta top=%d; " % [str(spec[0]), top]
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


func test_transicion_reales_cambia_fondo_original_y_remake_mismo_tick() -> Variant:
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

	for target: Array in [[BG.INSIDE, 654], [BG.OUTSIDE, 628]]:
		var trigger: LevelTriggers.Trigger = null
		for candidate: LevelTriggers.Trigger in sc.level.triggers.triggers:
			if candidate.id == int(target[1]):
				trigger = candidate
				break
		if trigger == null:
			err += "falta trigger id=%d; " % int(target[1])
			continue
		var center := trigger.rect.get_center()
		sc.player.set_pixel_position(center.x, center.y)
		sc.level.tick()
		px.step(sc.level)
		var want_cave := int(target[0]) != BG.OUTSIDE
		if sc.level.triggers.background_state != int(target[0]) \
				or cave_back.sprite.visible != want_cave or cave_floor.sprite.visible != want_cave:
			err += "transición trigger=%d bg=%d no cambió en tick; " % [
				int(target[1]), int(target[0])]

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
			for cam_y: int in [200, 4000, 5096, 5596]:
				sc.level.camera.cam_x = cam_x
				sc.level.camera.cam_y = cam_y
				var top: int = sc.level.camera.view_y()
				for state: int in [BG.OUTSIDE, BG.INSIDE]:
					sc.level.triggers.resume_background(state)
					px.step(sc.level)
					var outside := state == BG.OUTSIDE
					for spec in all_specs:
						var name_id := str(spec[0])
						var sp := px.piece(name_id).sprite
						var expected_visible := outside if spec in LAKE_SPECS else not outside
						if sp.visible != expected_visible:
							err += "%s vis incorrecta bg=%d; " % [name_id, state]
							break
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
					if outside:
						var sky := px.piece("act1_sky").sprite
						var near := px.piece("act2_lake_near").sprite
						if sky.position.y > top or sky.position.y + sky.region_rect.size.y < top + view.y:
							err += "hueco Y lago cielo en %s top=%d; " % [str(view), top]
						if near.position.y + near.region_rect.size.y < top + view.y:
							err += "hueco Y lago cerca en %s top=%d; " % [str(view), top]
					else:
						var cb := px.piece("act2_cave_back").sprite
						if int(cb.position.y) != top \
								or cb.position.y + cb.region_rect.size.y < top + view.y:
							err += "hueco Y caverna en %s top=%d; " % [str(view), top]
					if err != "":
						break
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
			or px_r.piece("act2_cave_back").sprite.visible \
			or not px_r.piece("act2_lake_shore").sprite.visible \
			or px_r.piece("Level_Parallax_Piece 1").sprite.visible:
		err += "cambiar REMAKE->ORIGINAL alteró Acto 2 montado; "
	_close(sc_r)

	_restore(st)
	return true if err == "" else err
