extends RefCounted
## A444: corrientes, chorros, subida de agua y ascensor de agua de Wood Works
## (docs/eventos/wood-works-objetos.md §7, §8, §10 y §12), con los actos reales.
## Las corrientes siguen la decisión A470, que sustituye a §7.

const ACT_1 := "res://levels/wood_works/act_1/wood_works_1.tscn"
const ACT_2 := "res://levels/wood_works/act_2/wood_works_2.tscn"
const SLIDE := preload("res://levels/wood_works/common/objects/water_slide.gd")
const UPDRAFT := preload("res://levels/wood_works/common/objects/updraft.gd")
const WATER := preload("res://levels/wood_works/common/objects/water_triggers.gd")
const LIFT := preload("res://levels/wood_works/act_2/objects/lift_chamber.gd")
const CHARACTERS: Array[String] = ["sonic", "tails", "knuckles"]

## Puntos de prueba (hotspots del layout del Acto 1).
const RIGHT_WATER := Vector2i(7529, 763)
const RIGHT_EXIT := Vector2i(8586, 879)
const LEFT_WATER := Vector2i(8831, 978)
const LEFT_EXIT := Vector2i(8753, 1021)
const DRY := Vector2i(3000, 300)


static func _open(path: String, character := "sonic") -> Node2D:
	var previous := MenuRoutes.launched_character_id
	MenuRoutes.launched_character_id = character
	var scene: Node2D = (load(path) as PackedScene).instantiate()
	var ok: bool = scene.setup(Vector2i(427, 240), false, InputSource.new())
	MenuRoutes.launched_character_id = previous
	if ok:
		return scene
	_close(scene)
	return null


static func _close(scene: Node2D) -> void:
	scene.free()
	AudioCatalog.set_zone("")


static func _of(level: Level, script: Script) -> Array:
	return level.zone_objects.filter(func(o: LevelObject) -> bool: return o.get_script() == script)


static func _step(level: Level, script: Script) -> void:
	for o: LevelObject in _of(level, script):
		o.step(level)


## Deja al jugador en el aire en `at`, con esa velocidad.
static func _place(p: Player, at: Vector2i, xsp: int, ysp := 0) -> void:
	p.set_pixel_position(at.x, at.y)
	p.grounded = false
	p.on_object = false
	p.standing_on = null
	p.xsp = xsp
	p.gsp = xsp
	p.ysp = ysp


func test_cada_archivo_toma_sus_objetos() -> Variant:
	var errors := ""
	var want := {
		ACT_1: {SLIDE: 19, UPDRAFT: 9, WATER: 1, LIFT: 0},
		ACT_2: {SLIDE: 39, UPDRAFT: 3, WATER: 1, LIFT: 2},
	}
	for path: String in want:
		var scene := _open(path)
		if scene == null:
			return "%s no carga" % path
		for script: Script in want[path]:
			var got := _of(scene.level, script).size()
			if got != want[path][script]:
				errors += "%s %s: %d (se esperan %d); " % [path.get_file(),
						script.resource_path.get_file(), got, want[path][script]]
		for e: Dictionary in scene.level.inert_objects:
			if SLIDE.PIECES.has(e["object"]) or e["object"] in ["Active 55", "waterrise", "liftchamber"]:
				errors += "%s: %s sigue inerte; " % [path.get_file(), e["object"]]
		_close(scene)
	return true if errors == "" else errors


## De pie en `at`, sobre suelo plano.
static func _ground(p: Player, at: Vector2i, gsp: int) -> void:
	_place(p, at, gsp)
	p.grounded = true
	p.ground_angle = 0


func test_la_corriente_lleva_a_8_px_solo_en_el_suelo() -> Variant:
	var scene := _open(ACT_1)
	var level: Level = scene.level
	var p: Player = scene.player
	var errors := ""
	for side: int in [1, -1]:
		var at := RIGHT_WATER if side > 0 else LEFT_WATER
		var speeds: Array = []
		_ground(p, at, 0)
		for i in 3:
			_step(level, SLIDE)
			speeds.append(p.gsp * side)
		if speeds != [108, 216, 324] or p.facing_left != (side < 0) or p.xsp != p.gsp:
			errors += "lado %d: %s; " % [side, speeds]
		# [antes, después]: en contra se para; a favor y más rápido no frena.
		for case: Array in [[2000, 2048], [2048, 2048], [3000, 3000], [-1000, 0]]:
			_ground(p, at, case[0] * side)
			_step(level, SLIDE)
			if p.gsp * side != case[1]:
				errors += "lado %d desde %d: %d; " % [side, case[0], p.gsp * side]
		_step(level, SLIDE)
		if p.gsp * side != 108 or p.move_lock != 5:
			errors += "lado %d tras pararse: %d, lock %d; " % [side, p.gsp, p.move_lock]
		# Desde el aire no empuja, ni subiendo ni cayendo.
		for ysp: int in [-300, 300]:
			_place(p, at, 100, ysp)
			_step(level, SLIDE)
			if p.xsp != 100 or p.ysp != ysp or _of(level, SLIDE)[0].is_sliding(p):
				errors += "lado %d en el aire (%d): %d; " % [side, ysp, p.xsp]
	_close(scene)
	return true if errors == "" else errors


func test_las_salidas_no_lanzan() -> Variant:
	var errors := ""
	for character: String in CHARACTERS:
		var scene := _open(ACT_1, character)
		var level: Level = scene.level
		var p: Player = scene.player
		for side: int in [1, -1]:
			_ground(p, RIGHT_WATER if side > 0 else LEFT_WATER, 2048 * side)
			_step(level, SLIDE)
			_ground(p, RIGHT_EXIT if side > 0 else LEFT_EXIT, 2048 * side)
			_step(level, SLIDE)
			if [p.gsp, p.ysp, p.grounded] != [2048 * side, 0, true]:
				errors += "%s lado %d: %s; " % [character, side, [p.gsp, p.ysp, p.grounded]]
		_close(scene)
	return true if errors == "" else errors


func test_entrar_rodando_pone_de_pie_sin_mover_los_pies() -> Variant:
	var errors := ""
	for character: String in CHARACTERS:
		var scene := _open(ACT_1, character)
		var level: Level = scene.level
		var p: Player = scene.player
		var slide: LevelObject = _of(level, SLIDE)[0]
		_ground(p, RIGHT_WATER, 1000)
		p.rolling = true
		p.set_roll_radii()
		var feet := p.pixel_y() + p.height_radius
		_step(level, SLIDE)
		if p.rolling or p.height_radius != p.character.height_radius \
				or p.pixel_y() + p.height_radius != feet or not slide.is_sliding(p):
			errors += "%s: %s; " % [character, [p.rolling, p.pixel_y() + p.height_radius, feet]]
		_ground(p, DRY, 1000)
		_step(level, SLIDE)
		if slide.is_sliding(p) or p.rolling or p.input_source is SLIDE.SlideInput:
			errors += "%s: no sale de pie; " % character
		_close(scene)
	return true if errors == "" else errors


func test_el_chorro_alza_con_los_tres() -> Variant:
	var errors := ""
	for character: String in CHARACTERS:
		var scene := _open(ACT_1, character)
		var level: Level = scene.level
		var p: Player = scene.player
		var jet: LevelObject = _of(level, UPDRAFT)[0]
		var center := Vector2i(jet.x + 15, jet.y + 16)
		_place(p, center, 300, 500)
		p.grounded = true
		p.rolling = true
		p.set_roll_radii()
		jet.step(level)
		if [p.xsp, p.ysp, p.grounded, p.rolling, p.height_radius] \
				!= [300, -1280, false, false, p.character.height_radius]:
			errors += "%s: %s; " % [character, [p.xsp, p.ysp, p.grounded, p.rolling]]
		_place(p, center + Vector2i(80, 0), 300, 500)
		jet.step(level)
		if p.ysp != 500:
			errors += "%s: alza fuera de la caja; " % character
		_close(scene)
	return true if errors == "" else errors


func test_tocar_waterrise_sube_el_agua_del_acto_1() -> Variant:
	var scene := _open(ACT_1)
	var level: Level = scene.level
	var p: Player = scene.player
	var rise: LevelObject = _of(level, WATER)[0]
	var errors := ""
	p.invincible = true
	level.tick()
	_place(p, Vector2i(rise.x, rise.y + 40), 0)
	var seen: Array = []
	for i in 4:
		level.tick()
		seen.append(level.water_level.level_y)
	if seen != [1907, 1906, 1905, 1904]:
		errors += "subida %s; " % [seen]
	level.water_level.level_y = 1202
	for i in 4:
		level.tick()
	if level.water_level.level_y != 1200:
		errors += "tope %d; " % level.water_level.level_y
	# Reaparecer (sin Lamp Post) devuelve el agua y deja de nuevo el disparador.
	level._respawn(p)
	level.tick()
	level.tick()
	if level.water_level.level_y != 1907 or rise.touched:
		errors += "tras reaparecer: %d, tocado=%s; " % [level.water_level.level_y, rise.touched]
	_close(scene)
	return true if errors == "" else errors


func test_el_ascensor_sube_con_el_agua_y_lleva_al_jugador() -> Variant:
	var scene := _open(ACT_2)
	var level: Level = scene.level
	var p: Player = scene.player
	var lift: LevelObject = _of(level, LIFT)[1]
	var errors := ""
	p.invincible = true
	_place(p, Vector2i(lift.x, lift.spawn_y - 11 - p.height_radius - 4), 0)
	level.camera.snap_to_target()
	for i in 30:
		level.tick()
	var y0 := lift.y
	var w0 := level.water_level.level_y
	for i in 60:
		level.tick()
	var on := p.standing_on == lift and p.pixel_y() == lift.y - 12 - p.height_radius
	if y0 - lift.y != 60 or w0 - level.water_level.level_y != 60 \
			or lift.spawn_y - lift.y != 2455 - level.water_level.level_y or not on:
		errors += "sube %d con el agua %d, encima=%s; " % [y0 - lift.y,
				w0 - level.water_level.level_y, on]
	var parts: Array = lift.visible_parts()
	if [parts[0]["x"], parts[0]["y"]] != [lift.x - 58, lift.y - 11]:
		errors += "dibujo %s; " % [parts]
	# Tope: nivel 739.
	level.water_level.level_y = 741
	lift.y = lift.spawn_y - 1713
	_place(p, Vector2i(lift.x, lift.y - 80), 0)
	for i in 6:
		level.tick()
	if lift.spawn_y - lift.y != 1716:
		errors += "tope %d; " % (lift.spawn_y - lift.y)
	# Con x >= 10800 se queda donde está.
	lift.y = lift.spawn_y - 100
	p.set_pixel_position(10800, p.pixel_y())
	lift.step(level)
	if lift.spawn_y - lift.y != 100:
		errors += "sube con el jugador pasado de 10800; "
	lift.reset_spawn()
	_of(level, WATER)[0].reset_spawn()
	_place(p, DRY, 0)
	_step(level, WATER)
	lift.step(level)
	if lift.y != lift.spawn_y or level.water_level.level_y != 2455:
		errors += "reinicio: y %d, agua %d; " % [lift.y, level.water_level.level_y]
	_close(scene)
	return true if errors == "" else errors


func test_el_ascensor_aplasta_contra_el_techo() -> Variant:
	var errors := ""
	for character: String in CHARACTERS:
		var scene := _open(ACT_2, character)
		var level: Level = scene.level
		var p: Player = scene.player
		var lift: LevelObject = _of(level, LIFT)[0]
		var head := Vector2i(-1, -1)
		for y in range(100, 2400, 8):
			if PlayerTerrain.solid_at(p, lift.x, y):
				head = Vector2i(lift.x, y)
				break
		for free: bool in [true, false]:
			# Con la cabeza en `head` (o en aire libre) y de pie en el ascensor.
			lift.y = (lift.spawn_y if free else head.y + 12 + p.height_radius * 2)
			_place(p, Vector2i(lift.x, lift.y - 12 - p.height_radius), 0)
			SolidObject.ride(lift, p)
			lift.step(level)
			if head.x < 0 or p.dead == free:
				errors += "%s libre=%s: muerto=%s, techo %s; " % [character, free, p.dead, head]
		_close(scene)
	return true if errors == "" else errors
