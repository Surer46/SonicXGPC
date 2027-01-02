extends RefCounted
## A622: base jugable de Desert Dash (Actos 1 y 2). Comprueba carga con los tres
## personajes, inicio de pie, carrera de 600 ticks a la derecha, postes, cámara,
## ausencia de agua, parallax exterior/interior, imágenes, música, tarjeta y catálogo.

const Helpers := preload("res://engine/tests/helpers.gd")
const ACT_1 := "res://levels/desert_dash/act_1/desert_dash_1.tscn"
const ACT_2 := "res://levels/desert_dash/act_2/desert_dash_2.tscn"
const RULES := preload("res://levels/desert_dash/common/desert_dash_rules.gd")
const CARD := preload("res://levels/desert_dash/common/desert_dash_act_card.gd")
const BG := preload("res://levels/desert_dash/common/desert_dash_background.gd")
const VIEW := Vector2i(427, 240)
const RUN_TICKS := 600

const STARTS := {
	ACT_1: {
		"sonic": Vector2i(319, 801),
		"tails": Vector2i(319, 801),
		"knuckles": Vector2i(289, 801),
	},
	ACT_2: {
		"sonic": Vector2i(269, 801),
		"tails": Vector2i(269, 801),
		"knuckles": Vector2i(299, 801),
	},
}

const LAMP_POSTS := {
	ACT_1: [Vector2i(1466, 1900), Vector2i(9539, 1520), Vector2i(14875, 1417)],
	ACT_2: [
		Vector2i(6372, 3007), Vector2i(7462, 1671),
		Vector2i(10824, 2657), Vector2i(14875, 1417),
	],
}

const BOSS_CAMERA := {
	ACT_1: Vector2i(9604, 9873),
	ACT_2: Vector2i(11415, 11684),
}


static func _open(path: String, character := "sonic", view := VIEW,
		input: InputSource = null) -> Node2D:
	var previous := MenuRoutes.launched_character_id
	MenuRoutes.launched_character_id = character
	var scene: Node2D = (load(path) as PackedScene).instantiate()
	var ok: bool = scene.setup(view, false, input if input != null else InputSource.new())
	MenuRoutes.launched_character_id = previous
	if ok and scene.level != null and scene.level.act_end != null:
		return scene
	_close(scene)
	return null


static func _close(scene: Node2D) -> void:
	scene.free()
	AudioCatalog.set_zone("")


func test_cada_acto_empieza_de_pie_y_anda_con_los_tres() -> Variant:
	var errors := ""
	for path: String in STARTS:
		for character: String in STARTS[path]:
			var input := Helpers.hold(true, false, 30)
			var scene := _open(path, character, VIEW, input)
			if scene == null:
				errors += "%s no carga con %s; " % [path.get_file(), character]
				continue
			var p: Player = scene.player
			var want: Vector2i = STARTS[path][character] \
					+ Vector2i(0, PhysicsConstants.SONIC_HEIGHT_RADIUS - p.height_radius)
			var start := Vector2i(p.pixel_x(), p.pixel_y())
			var grounded_first := true
			for i in 30:
				scene.level.tick()
				if i == 0 and not p.grounded:
					grounded_first = false
			var advanced := p.pixel_x() > start.x
			if start != want or not grounded_first or not advanced or p.dead:
				errors += "%s %s: inicio %s (esperado %s) suelo1=%s avanzo=%s muerto=%s; " % [
						path.get_file(), character, start, want, grounded_first, advanced, p.dead]
			_close(scene)
	return true if errors == "" else errors


func test_600_ticks_corriendo_a_la_derecha_sin_error() -> Variant:
	var errors := ""
	for path: String in [ACT_1, ACT_2]:
		var input := Helpers.hold(true, false, RUN_TICKS)
		var scene := _open(path, "sonic", VIEW, input)
		if scene == null:
			errors += "%s no carga; " % path.get_file()
			continue
		var p: Player = scene.player
		var start_x := p.pixel_x()
		for i in RUN_TICKS:
			scene.level.tick()
		if p.pixel_x() <= start_x:
			errors += "%s: no avanzó en %d ticks (x=%d -> %d); " % [
					path.get_file(), RUN_TICKS, start_x, p.pixel_x()]
		if scene.level.water_level != null:
			errors += "%s: debe cargar sin agua; " % path.get_file()
		_close(scene)
	return true if errors == "" else errors


func test_postes_camara_y_fin_de_acto_segun_guia() -> Variant:
	var errors := ""
	for path: String in [ACT_1, ACT_2]:
		var scene := _open(path)
		if scene == null:
			errors += "%s no carga; " % path.get_file()
			continue
		var lv: Level = scene.level
		var cam := lv.camera
		if cam.min_x != 0 or cam.min_y != 0 \
				or cam.max_x != 15000 - VIEW.x or cam.max_y != 4000 - VIEW.y:
			errors += "%s: límites cámara (%d,%d,%d,%d); " % [
					path.get_file(), cam.min_x, cam.min_y, cam.max_x, cam.max_y]
		var want_boss: Vector2i = BOSS_CAMERA[path]
		if lv.act_end.boss_lock_x != want_boss.x or lv.act_end.boss_min_x != want_boss.y:
			errors += "%s: cámara jefe (%d, %d) != %s; " % [
					path.get_file(), lv.act_end.boss_lock_x, lv.act_end.boss_min_x, want_boss]
		var got_posts: Array[Vector2i] = []
		for lamp: LampPost in lv.lamp_posts:
			got_posts.append(Vector2i(lamp.x, lamp.y + 31))
		var want_posts: Array = LAMP_POSTS[path]
		if got_posts.size() != want_posts.size():
			errors += "%s: %d postes != %d; " % [path.get_file(), got_posts.size(), want_posts.size()]
		else:
			for pos: Vector2i in want_posts:
				if not pos in got_posts:
					errors += "%s: falta poste %s (hay %s); " % [path.get_file(), pos, got_posts]
		if path == ACT_1:
			if lv.act_end.end_kind != PhysicsConstants.ACT_END_KIND_SIGNPOST \
					or lv.act_end.capsule != null:
				errors += "act1: fin debe ser letrero sin cápsula; "
		else:
			if lv.act_end.end_kind != PhysicsConstants.ACT_END_KIND_CAPSULE \
					or lv.act_end.capsule == null:
				errors += "act2: fin debe ser cápsula; "
		_close(scene)
	return true if errors == "" else errors


func test_parallax_exterior_e_interior() -> Variant:
	var errors := ""
	# Acto 1: alterna piezas 0-3/15/16 (exterior) y 6-11 (interior).
	var rules1 := RULES.new(1)
	var lv1 := Level.new()
	lv1.camera = PixelCamera.new()
	lv1.camera.resize(VIEW)
	var px1 := LevelParallax.new()
	if not px1.build(rules1.layout_path(), BG.FRAME_ACT_1):
		errors += "acto 1 sin parallax; "
	else:
		lv1.triggers = LevelTriggers.new()
		lv1.triggers.background_state = BG.OUTSIDE
		px1.step(lv1)
		var out_p := px1.piece("Level_Parallax_Piece 1")
		var in_p := px1.piece("Level_Parallax_Piece 6")
		if out_p == null or in_p == null or not out_p.sprite.visible or in_p.sprite.visible:
			errors += "acto 1 exterior incorrecto; "
		lv1.triggers.background_state = BG.INSIDE
		px1.step(lv1)
		if out_p.sprite.visible or not in_p.sprite.visible:
			errors += "acto 1 interior incorrecto; "
	px1.free()
	lv1.camera.free()
	lv1.free()

	# Acto 2: solo exterior (hp1.1..hp1.4 ocultas).
	var rules2 := RULES.new(2)
	var lv2 := Level.new()
	lv2.camera = PixelCamera.new()
	lv2.camera.resize(VIEW)
	var px2 := LevelParallax.new()
	if not px2.build(rules2.layout_path(), BG.FRAME_ACT_2):
		errors += "acto 2 sin parallax; "
	else:
		px2.step(lv2)
		var hp := px2.piece("hp1.1")
		var ext := px2.piece("Level_Parallax_Piece 1")
		if hp == null or ext == null or hp.sprite.visible or not ext.sprite.visible:
			errors += "acto 2 debe quedar en exterior; "
	px2.free()
	lv2.camera.free()
	lv2.free()
	return true if errors == "" else errors


func test_ningun_objeto_con_imagen_faltante() -> Variant:
	var errors := ""
	var manifest_text := FileAccess.get_file_as_string(
			RULES.ASSETS_DIR + "/images/manifest.json")
	var manifest: Dictionary = (JSON.parse_string(manifest_text) as Dictionary).get("images", {})
	for act: int in [1, 2]:
		var rules := RULES.new(act)
		var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(rules.layout_path()))
		for bucket: String in ["decor", "objects", "parallax"]:
			for entry: Dictionary in data.get(bucket, []):
				var img: Variant = entry.get("image", null)
				if img == null:
					continue
				var key := str(int(img))
				if not manifest.has(key):
					errors += "act%d %s id/obj %s: imagen %s fuera de manifest; " % [
							act, bucket, str(entry.get("object", "")), key]
				var png := "%s/images/%s.png" % [RULES.ASSETS_DIR, key]
				if not FileAccess.file_exists(png):
					errors += "act%d: falta %s; " % [act, png]
	return true if errors == "" else errors


func test_musica_tarjeta_y_catalogo() -> Variant:
	var errors := ""
	var r1 := RULES.new(1)
	var r2 := RULES.new(2)
	if r1.music_track != "Desert Dash Act 1" or r1.music_volume != 90:
		errors += "música acto 1: %s vol %d; " % [r1.music_track, r1.music_volume]
	if r2.music_track != "Desert Dash Act 2" or r2.music_volume != 60:
		errors += "música acto 2: %s vol %d; " % [r2.music_track, r2.music_volume]
	for part: Dictionary in CARD.TITLE:
		if not ResourceLoader.exists(part["imagen"]):
			errors += "falta %s; " % part["imagen"]
	var found := false
	for zone: Dictionary in ActCatalog.ZONES:
		if zone["id"] != "desert_dash":
			continue
		found = true
		var scenes: Array = zone["actos"].map(func(a: Dictionary) -> String: return a["escena"])
		if not bool(zone.get("en_desarrollo", false)) or scenes != [ACT_1, ACT_2]:
			errors += "catálogo: %s; " % str(zone)
	if not found:
		errors += "falta desert_dash en ActCatalog.ZONES; "
	# En versión publicada (include_in_development = false) no debe aparecer.
	for z: Dictionary in ActCatalog.available_zones(ActCatalog.ZONES, true, false):
		if z["id"] == "desert_dash":
			errors += "desert_dash no debe entrar en available_zones publicadas; "
	return true if errors == "" else errors
