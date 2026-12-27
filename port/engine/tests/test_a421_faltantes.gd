extends RefCounted
## A437: lo que faltaba en Peak Panic, sobre los actos reales: bloques que
## aguantan al caer, paredes de la arena de Eggman, final del Acto 2 por la
## cápsula y objetos mal puestos en el original.

const C := preload("res://engine/physics_constants.gd")
const ACT_1 := "res://levels/peak_panic/act_1/peak_panic_1.tscn"
const ACT_2 := "res://levels/peak_panic/act_2/peak_panic_2.tscn"
const FALLING := preload("res://levels/peak_panic/common/objects/falling_solid.gd")
const WALLS := preload("res://levels/peak_panic/act_2/boss/arena_walls.gd")
const EGGMAN := preload("res://levels/peak_panic/act_2/boss/eggman_pendulum.gd")
const BRIDGE := preload("res://levels/peak_panic/common/objects/collapsing_bridge.gd")
const VIEW := Vector2i(427, 240)
const CHARACTERS: Array[String] = ["sonic", "tails", "knuckles"]
## id -> esquina de la caja respecto al hotspot, por acto.
const FALLING_IDS := {ACT_1: [259, 563, 583, 608], ACT_2: [312, 313, 383]}


class Bot:
	extends InputSource
	var state := InputState.new()

	func poll() -> InputState:
		return state.duplicate_state()


static func _open(path: String, character := "sonic", input: InputSource = null) -> Node2D:
	var previous := MenuRoutes.launched_character_id
	MenuRoutes.launched_character_id = character
	var scene: Node2D = (load(path) as PackedScene).instantiate()
	var ok: bool = scene.setup(VIEW, false, input if input != null else InputSource.new())
	MenuRoutes.launched_character_id = previous
	if ok:
		return scene
	scene.free()
	AudioCatalog.set_zone("")
	return null


static func _close(scene: Node2D) -> void:
	scene.free()
	AudioCatalog.set_zone("")


static func _objects(level: Level, script: Script) -> Array:
	return level.zone_objects.filter(func(o: ZoneObject) -> bool: return o.get_script() == script)


static func _place(p: Player, x: int, y: int, ysp: int, grounded: bool) -> void:
	p.set_pixel_position(x, y)
	p.xsp = 0
	p.ysp = ysp
	p.gsp = 0
	p.grounded = grounded
	p.on_object = false
	p.standing_on = null


## Errores del bloque `o`: al caer aguanta, subiendo en el aire se atraviesa y
## de lado con el jugador en el suelo para.
static func _check_solid(level: Level, o: ZoneObject) -> String:
	var p: Player = level.players[0]
	var errors := ""
	o.loaded = true
	var top: int = o.y - o.half.y
	_place(p, o.x, top - p.height_radius + 2, 0x100, false)
	o.step(level)
	if not o.is_standing(p) or p.pixel_y() != top - p.height_radius - 1:
		errors += "%d: al caer no aguanta (y %d, techo %d); " % [o.id, p.pixel_y(), top]
	o.set_standing(p, false)
	var under: int = o.y + o.half.y + p.height_radius - 10
	_place(p, o.x, under, -0x400, false)
	o.step(level)
	if o.is_standing(p) or p.pixel_y() != under or p.ysp != -0x400:
		errors += "%d: subiendo choca (y %d, ysp %d); " % [o.id, p.pixel_y(), p.ysp]
	var side: int = o.x - o.half.x - C.PLATFORM_SOLID_EXTRA_W + 3
	_place(p, side, o.y, 0, true)
	o.step(level)
	if p.pixel_x() >= side:
		errors += "%d: de lado en el suelo no para; " % o.id
	o.set_pushing(p, false)
	return errors


func test_los_bloques_aguantan_al_caer_y_se_atraviesan_al_subir() -> Variant:
	var errors := ""
	for path: String in FALLING_IDS:
		var scene := _open(path)
		if scene == null:
			return "no carga " + path
		var level: Level = scene.level
		var blocks := _objects(level, FALLING)
		var ids: Array = blocks.map(func(o: ZoneObject) -> int: return o.id)
		ids.sort()
		if ids != FALLING_IDS[path]:
			errors += "bloques %s; " % [ids]
		for o: ZoneObject in blocks:
			errors += _check_solid(level, o)
		# Con el nivel entero: quien cae encima se queda.
		if not blocks.is_empty():
			var o: ZoneObject = blocks[0]
			var p: Player = level.players[0]
			_place(p, o.x, o.y - o.half.y - p.height_radius - 4, 0, false)
			level.camera.reset_to_target()
			# Pocos ticks: en el 259 algo del nivel arrastra al jugador después.
			for i in 6:
				level.tick()
			if p.standing_on != o:
				errors += "%d: con el nivel no queda de pie (%d,%d); " % [o.id, p.pixel_x(), p.pixel_y()]
		_close(scene)
	return true if errors == "" else errors


func test_las_paredes_salen_y_se_van_con_los_golpes() -> Variant:
	var scene := _open(ACT_2)
	if scene == null:
		return "no carga"
	var level: Level = scene.level
	var p: Player = level.players[0]
	var boss: BossActor = null
	for b: BossActor in level.bosses:
		if b.get_script() == EGGMAN:
			boss = b
	var walls := _objects(level, WALLS)
	var ids: Array = walls.map(func(o: ZoneObject) -> int: return o.id)
	ids.sort()
	var errors := ""
	if ids != [202, 211]:
		errors += "paredes %s; " % [ids]
	boss.started = true
	for o: ZoneObject in walls:
		o.loaded = true
		# Golpes restantes -> encendida.
		for case: Array in [[C.PP_PEND_HITS, false], [3, false], [2, true], [1, true], [0, false]]:
			boss.hits_left = case[0]
			var side: int = o.x - o.width_pixels - C.PLATFORM_SOLID_EXTRA_W + 3
			_place(p, side, o.y, 0, true)
			o.step(level)
			var solid := p.pixel_x() < side
			var shown: bool = o.visible_parts()[0]["shown"]
			if solid != case[1] or shown != case[1]:
				errors += "pared %d con %d golpes: sólida=%s visible=%s; " % [o.id, case[0], solid, shown]
			o.set_pushing(p, false)
	_close(scene)
	return true if errors == "" else errors


## Vence a Eggman, derrumba los puentes y va andando hasta la cápsula.
static func _walk_to_capsule(character: String) -> String:
	var bot := Bot.new()
	var scene := _open(ACT_2, character, bot)
	if scene == null:
		return "no carga"
	var level: Level = scene.level
	var p: Player = level.players[0]
	var end := level.act_end
	var boss: BossActor = null
	for b: BossActor in level.bosses:
		if b.get_script() == EGGMAN:
			boss = b
	if end.capsule == null:
		_close(scene)
		return "sin cápsula"
	var finished: Array = []
	level.act_end.act_finished.connect(func(f: int) -> void: finished.append(f))
	p.invincible = true
	p.set_pixel_position(end.boss_min_x + 300, end.arena_stand_y(level))
	level.camera.reset_to_target()
	for i in 600:
		level.tick()
		if boss.started:
			break
	p.rings = 12
	boss.hits_left = 0
	for i in 1500:
		level.tick()
		if end.boss_is_defeated == 1:
			break
	BRIDGE.collapse_all(level)
	var target: int = end.capsule.x
	var last := 0
	var stuck := 0
	for i in 2400:
		var s := InputState.new()
		s.right = p.pixel_x() < target - 4
		s.left = p.pixel_x() > target + 4
		stuck = stuck + 1 if p.pixel_x() == last else 0
		last = p.pixel_x()
		if p.grounded and (absi(p.pixel_x() - target) < 80 or stuck > 20) and i % 4 == 0:
			s.jump_pressed = true
		s.jump_held = s.jump_pressed or (not p.grounded and p.ysp < 0)
		bot.state = s
		level.tick()
		if not finished.is_empty():
			break
	var error := ""
	if finished.size() != 1 or end.signpost != null or end.total_bonus < 12 * C.BONUS_RING_VALUE \
			or p.score < end.total_bonus:
		error = "abierta=%s fin=%d letrero=%s total %d jugador %d,%d" % [end.capsule.pressed,
				finished.size(), end.signpost != null, end.total_bonus, p.pixel_x(), p.pixel_y()]
	_close(scene)
	return error


func test_el_acto_2_termina_por_la_capsula_con_los_tres() -> Variant:
	var errors := ""
	for character: String in CHARACTERS:
		var error := _walk_to_capsule(character)
		if error != "":
			errors += "%s: %s; " % [character, error]
	return true if errors == "" else errors


## El secreto `id` se descubre con el jugador de pie o volando en `at`.
static func _secret(level: Level, id: int, at: Vector2i) -> String:
	var found: Array = []
	var record := func(_p: Player, trigger_id: int) -> void: found.append(trigger_id)
	level.triggers.zone_secret_found.connect(record)
	level.triggers.secret_discovered = false
	var p: Player = level.players[0]
	p.invincible = true
	_place(p, at.x, at.y, 0, false)
	level.camera.reset_to_target()
	level.tick()
	level.triggers.zone_secret_found.disconnect(record)
	var alive := not p.dead and not Signpost.solid_at(level.collision_map, p.pixel_x(), p.pixel_y())
	return "" if found == [id] and alive else "secreto %d en %s: %s vivo=%s; " % [id, at, found, alive]


func test_los_mal_puestos_se_quitan_o_se_tocan_en_su_sitio() -> Variant:
	var errors := ""
	var scene := _open(ACT_1)
	if scene == null:
		return "no carga el acto 1"
	var level: Level = scene.level
	if level.lamp_posts.any(func(l: LampPost) -> bool: return l.id == 576):
		errors += "sigue el poste 576; "
	errors += _secret(level, 1, Vector2i(1778, 59))
	_close(scene)
	scene = _open(ACT_2)
	if scene == null:
		return "no carga el acto 2"
	level = scene.level
	if level.lamp_posts.any(func(l: LampPost) -> bool: return l.id == 148):
		errors += "sigue el poste 148; "
	# De pie sobre el suelo de cada uno.
	errors += _secret(level, 3, Vector2i(7079, 2764))
	errors += _secret(level, 10, Vector2i(14220, 5662 - C.SONIC_HEIGHT_RADIUS - 1))
	var rings: Array = level.giant_rings.filter(func(r: GiantRing) -> bool: return r.id == 23)
	if rings.size() != 1 or Vector2i(rings[0].x, rings[0].y) != Vector2i(13346, 5450):
		errors += "anillo 23 mal puesto; "
	else:
		var p: Player = level.players[0]
		level.tick_count = C.GIANT_RING_TOUCH_AFTER_TICKS + 1
		_place(p, 13346, 5507 - p.height_radius - 1, 0, true)
		level.camera.reset_to_target()
		var before := p.rings
		level.tick()
		if rings[0].active or p.rings < before + C.GIANT_RING_BONUS_RINGS or p.dead:
			# Sin fase libre el anillo da anillos; con ella, captura al jugador.
			if not level.has_captured_players():
				errors += "anillo 23 no se coge; "
		level.release_captured_players()
	_close(scene)
	return true if errors == "" else errors
