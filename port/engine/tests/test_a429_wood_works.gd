extends RefCounted
## A429: los dos actos de Wood Works cargan con los tres personajes, empiezan de
## pie y andan desde el primer tick, con su agua, su fondo y su cápsula.

const Helpers := preload("res://engine/tests/helpers.gd")
const ACT_1 := "res://levels/wood_works/act_1/wood_works_1.tscn"
const ACT_2 := "res://levels/wood_works/act_2/wood_works_2.tscn"
const RULES := preload("res://levels/wood_works/common/wood_works_rules.gd")
const CARD := preload("res://levels/wood_works/common/wood_works_act_card.gd")
const VIEW := Vector2i(427, 240)
const VIEW_4_3 := Vector2i(320, 240)
const WALK_TICKS := 30
const CAPSULE_TICKS := 600

const STARTS := {
	ACT_1: {"sonic": Vector2i(294, 1560), "tails": Vector2i(294, 1560),
			"knuckles": Vector2i(324, 1560)},
	ACT_2: {"sonic": Vector2i(129, 1712), "tails": Vector2i(129, 1712),
			"knuckles": Vector2i(109, 1712)},
}


## La escena armada, o null si no carga o su layout no trae los objetos.
static func _open(path: String, character := "sonic", view := VIEW,
		input: InputSource = null) -> Node2D:
	var previous := MenuRoutes.launched_character_id
	MenuRoutes.launched_character_id = character
	var scene: Node2D = (load(path) as PackedScene).instantiate()
	var ok: bool = scene.setup(view, false, input if input != null else InputSource.new())
	MenuRoutes.launched_character_id = previous
	if ok and scene.level.act_end != null:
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
			var input := Helpers.hold(true, false, WALK_TICKS)
			var scene := _open(path, character, VIEW, input)
			if scene == null:
				errors += "%s no carga con %s; " % [path.get_file(), character]
				continue
			var p: Player = scene.player
			# Los más bajos que Sonic pisan el mismo suelo.
			var want: Vector2i = STARTS[path][character] \
					+ Vector2i(0, PhysicsConstants.SONIC_HEIGHT_RADIUS - p.height_radius)
			var start := Vector2i(p.pixel_x(), p.pixel_y())
			var advanced := true
			for i in WALK_TICKS:
				scene.level.tick()
				advanced = advanced and p.gsp > 0
			advanced = advanced and p.pixel_x() > start.x
			if start != want or not advanced or not p.grounded or p.dead:
				errors += "%s %s: inicio %s (se espera %s) anda=%s suelo=%s; " % [
						path.get_file(), character, start, want, advanced, p.grounded]
			_close(scene)
	return true if errors == "" else errors


func test_el_agua_empieza_en_su_nivel() -> Variant:
	var errors := ""
	for entry: Array in [[ACT_1, 1907], [ACT_2, 2455]]:
		var scene := _open(entry[0])
		if scene == null:
			errors += "%s no carga; " % str(entry[0]).get_file()
			continue
		scene.level.tick()
		var got: int = scene.level.water_level.level_y
		if got != entry[1]:
			errors += "%s: agua %d; " % [str(entry[0]).get_file(), got]
		_close(scene)
	return true if errors == "" else errors


## El fondo se mira con los layouts: no depende de que carguen los objetos.
func test_el_fondo_es_el_exterior_en_los_dos_anchos() -> Variant:
	var errors := ""
	for act: int in [1, 2]:
		var rules := RULES.new(act)
		for view: Vector2i in [VIEW, VIEW_4_3]:
			var level := Level.new()
			level.camera = PixelCamera.new()
			level.camera.resize(view)
			var px := LevelParallax.new()
			if not px.build(rules.layout_path(), 12 + act):
				errors += "acto %d sin parallax; " % act
			else:
				px.step(level)
				var narrow := view == VIEW_4_3
				var want := {"hp1.1": false, "Level_Parallax_Piece 1": true}
				if act == 2:
					want["Level_Parallax_Piece0"] = narrow
					want["Level_Parallax_Piece 6"] = not narrow
				for object: String in want:
					var piece := px.piece(object)
					if piece == null or piece.sprite.visible != want[object]:
						errors += "acto %d %s: %s debe verse=%s; " % [act, view, object, want[object]]
			px.free()
			level.free()
	return true if errors == "" else errors


func test_conserva_lo_de_fuera_del_mapa_que_cuenta() -> Variant:
	var errors := ""
	for path: String in [ACT_1, ACT_2]:
		var scene := _open(path)
		if scene == null:
			errors += "%s no carga; " % path.get_file()
			continue
		var act := 1 if path == ACT_1 else 2
		var outside: Array = []
		var height_px: int = scene.level.collision_map.height_px
		for e: Dictionary in scene.level.inert_objects:
			if e["x"] < 0 or e["y"] < 0 or e["y"] >= height_px:
				outside.append(e["object"])
		for o: ZoneObject in scene.level.zone_objects:
			if o.spawn_x < 0 or o.spawn_y < 0 or o.spawn_y >= height_px:
				outside.append(o.object_name)
		for object: String in RULES.KEEP_OUTSIDE_MAP[act]:
			if not object in outside:
				errors += "acto %d sin %s; " % [act, object]
		_close(scene)
	return true if errors == "" else errors


## Sin jefe todavía, el botón de la cápsula termina el acto.
func test_la_capsula_termina_cada_acto() -> Variant:
	var errors := ""
	for path: String in [ACT_1, ACT_2]:
		var scene := _open(path)
		if scene == null:
			errors += "%s no carga; " % path.get_file()
			continue
		var end: ActEnd = scene.level.act_end
		if end.capsule == null or end.boss_min_x >= 0:
			errors += "%s: cápsula=%s cámara de jefe en %d; " % [path.get_file(),
					end.capsule != null, end.boss_min_x]
		else:
			var p: Player = scene.player
			p.set_pixel_position(end.capsule.knob.x,
					end.capsule.knob.y - PhysicsConstants.CAPSULE_KNOB_HALF_HEIGHT
					- p.height_radius - 8)
			p.grounded = false
			scene.level.camera.snap_to_target()
			for i in CAPSULE_TICKS:
				scene.level.tick()
				if end.finished == 1:
					break
			if end.finished != 1:
				errors += "%s: no termina, jugador en (%d, %d); " % [path.get_file(),
						p.pixel_x(), p.pixel_y()]
			# El panel dice el número del acto, no el del tipo de fin.
			var want_anim := 0 if path == ACT_1 else 1
			if end.act_text_anim != want_anim:
				errors += "%s: panel Act %d; " % [path.get_file(), end.act_text_anim + 1]
		_close(scene)
	return true if errors == "" else errors


func test_musica_tarjeta_y_catalogo() -> Variant:
	var errors := ""
	for act: int in [1, 2]:
		var rules := RULES.new(act)
		if rules.music_track != "Wood Works Act %d" % act:
			errors += "música del acto %d: %s; " % [act, rules.music_track]
	for part: Dictionary in CARD.TITLE:
		if not ResourceLoader.exists(part["imagen"]):
			errors += "falta %s; " % part["imagen"]
	for zone in ActCatalog.ZONES:
		if zone["id"] != "wood_works":
			continue
		var scenes: Array = zone["actos"].map(func(a: Dictionary) -> String: return a["escena"])
		if not bool(zone.get("en_desarrollo", false)) or scenes != [ACT_1, ACT_2]:
			errors += "catálogo: %s; " % str(zone)
	return true if errors == "" else errors
