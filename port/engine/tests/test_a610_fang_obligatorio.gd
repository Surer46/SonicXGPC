extends RefCounted
## A610: el Fang del Acto 2 de Peak Panic es solo de Knuckles, no se ve antes de la
## entrada y cierra la ruta hasta vencerlo.

const C := preload("res://engine/physics_constants.gd")
const FANG := preload("res://levels/peak_panic/act_2/boss/fang_vehicle.gd")
const ROUTE := preload("res://levels/peak_panic/act_2/boss/fang_route.gd")
const ACT_2 := "res://levels/peak_panic/act_2/peak_panic_2.tscn"
const VIEW := Vector2i(427, 240)
const WIDTHS: Array[int] = [320, 427, 533, 570]
const WALL_X := 21344
## Centro del resorte rojo de la arena (en el layout, su hotspot está en y 4690).
const ARENA_SPRING := Vector2i(21323, 4684)


class Pad:
	extends InputSource
	var state := InputState.new()

	func poll() -> InputState:
		var s := state.duplicate_state()
		state.jump_pressed = false
		return s


static func _open(character: String, view := VIEW) -> Node2D:
	var previous := MenuRoutes.launched_character_id
	MenuRoutes.launched_character_id = character
	var scene: Node2D = (load(ACT_2) as PackedScene).instantiate()
	scene.setup(view, false, Pad.new())
	MenuRoutes.launched_character_id = previous
	return scene


static func _close(scene: Node2D) -> void:
	scene.free()
	AudioCatalog.set_zone("")


static func _boss(level: Level) -> BossActor:
	for b: BossActor in level.bosses:
		if b.get_script() == FANG:
			return b
	return null


static func _route(level: Level) -> ZoneObject:
	for o: ZoneObject in level.zone_objects:
		if o.get_script() == ROUTE:
			return o
	return null


static func _place(level: Level, at: Vector2i) -> Player:
	var p: Player = level.players[0]
	p.set_pixel_position(at.x, at.y)
	p.grounded = false
	p.on_object = false
	p.standing_on = null
	p.xsp = 0
	p.ysp = 0
	p.gsp = 0
	level.camera.reset_to_target()
	return p


static func _run(level: Level, ticks: int) -> void:
	for i in ticks:
		level.players[0].invulnerable_time = 2
		level.tick()


## Piezas del jefe que se verían.
static func _shown(boss: BossActor) -> Array:
	return boss.visible_parts().filter(
		func(d: Dictionary) -> bool: return d.get("shown", true))


static func _fight_from_right(level: Level) -> BossActor:
	var boss := _boss(level)
	_place(level, Vector2i(21310, 4650))
	for i in 600:
		_run(level, 1)
		if boss.arena.fight_on:
			break
	return boss


func test_sonic_y_tails_sin_jefe_ni_ruta() -> Variant:
	var got := ""
	for character: String in ["sonic", "tails"]:
		var scene := _open(character)
		var level: Level = scene.level
		var bridges := level.zone_objects.filter(
			func(o: ZoneObject) -> bool: return o.object_name in ["Active 70", "Active 71"])
		if _boss(level) != null or _route(level) != null or bridges.size() != 2:
			got += "%s: jefe, ruta o puente (%d); " % [character, bridges.size()]
		for e: Dictionary in level.inert_objects:
			if str(e["object"]) in ["Active 21", "fangvehicle", "clawL", "clawR", "LclawL",
					"LclawR", "RclawL", "RclawR", "crab bullet", "crab bullet 2"]:
				got += "%s: pieza suelta %s; " % [character, e["object"]]
		var p := _place(level, Vector2i(20880, 4750))
		(p.input_source as Pad).state.right = true
		var locked := false
		for i in 200:
			_run(level, 1)
			locked = locked or p.control_locked
		if locked or p.pixel_x() < 21200:
			got += "%s: la arena lo retiene en %d; " % [character, p.pixel_x()]
		_close(scene)
	return true if got == "" else got


func test_no_se_ve_nada_antes_de_la_entrada() -> Variant:
	var got := ""
	var spots: Array[Vector2i] = [Vector2i(20780, 4760), Vector2i(20880, 4760),
		Vector2i(20650, 4690), Vector2i(21150, 4260), Vector2i(21300, 4330),
		Vector2i(21000, 3880), Vector2i(21300, 5255)]
	for width: int in WIDTHS:
		var scene := _open("knuckles", Vector2i(width, 240))
		var level: Level = scene.level
		var boss := _boss(level)
		for at: Vector2i in spots:
			_place(level, at)
			_run(level, 3)
			if boss.arena.entry_started or not _shown(boss).is_empty():
				got += "%d px en %s: entrada=%s %d piezas; " % [width, at,
					boss.arena.entry_started, _shown(boss).size()]
		_close(scene)
	return true if got == "" else got


func test_la_entrada_sale_de_fuera_de_la_vista() -> Variant:
	var got := ""
	for width: int in WIDTHS:
		var scene := _open("knuckles", Vector2i(width, 240))
		var level: Level = scene.level
		var boss := _boss(level)
		var p := _place(level, Vector2i(20915, 4761))
		p.grounded = true
		p.gsp = 0x300
		for i in 60:
			_run(level, 1)
			if boss.arena.entry_started:
				break
		var view_top: int = level.camera.view_y()
		var view_end: int = view_top + level.camera.screen_size().y
		var claws := 0
		for d: Dictionary in _shown(boss):
			if d.has("handle"):
				claws += 1
				if int(d["y"]) - 40 < view_end:
					got += "%d px: pinza asoma en y=%d (vista hasta %d); " % [width, d["y"], view_end]
			elif d["key"] == "pp_fang2_pilot" and int(d["y"]) + 40 > view_top:
				got += "%d px: Fang asoma en y=%d (vista desde %d); " % [width, d["y"], view_top]
		# Las cuatro piezas de tenaza y sus dos bolas.
		if claws != 6:
			got += "%d px: %d piezas de tenaza al empezar; " % [width, claws]
		for i in 400:
			_run(level, 1)
			if boss.arena.fight_on:
				break
		for d: Dictionary in _shown(boss):
			if d.get("key") == "pp_fang2_lclaw_r" and int(d["y"]) != boss.claws[0].y:
				got += "%d px: la pinza no llegó a su sitio; " % width
		_close(scene)
	return true if got == "" else got


func test_entrar_por_la_derecha_y_reaparecer() -> Variant:
	var scene := _open("knuckles")
	var level: Level = scene.level
	var boss := _fight_from_right(level)
	var p: Player = level.players[0]
	var got := ""
	if not boss.arena.fight_on or not boss.confines_players() or p.control_locked \
			or p.pixel_x() < 21095 or p.pixel_x() > 21140:
		got += "pelea=%s en %d,%d; " % [boss.arena.fight_on, p.pixel_x(), p.pixel_y()]
	boss.on_player_respawn(p, level)
	if boss.arena.entry_started or not _shown(boss).is_empty():
		got += "al reaparecer sigue a la vista; "
	_close(scene)
	return true if got == "" else got


## Hasta dónde llega a la derecha quien va hacia la pared por la altura y.
static func _reach(level: Level, y: int, speed := 0x1000) -> int:
	var p := _place(level, Vector2i(21300, y))
	p.xsp = speed
	(p.input_source as Pad).state.right = true
	var best := p.pixel_x()
	for i in 20:
		_run(level, 1)
		best = maxi(best, p.pixel_x())
	(p.input_source as Pad).state.right = false
	return best


func test_los_tres_pasos_cerrados_y_luego_abiertos() -> Variant:
	var scene := _open("knuckles")
	var level: Level = scene.level
	var boss := _boss(level)
	var got := ""
	_run(level, 1)
	var spring := _arena_spring(level)
	var heights: Array[int] = [40, 1000, 3900, 4150, 4255, 5120, 5230]
	for y: int in heights:
		var far := _reach(level, y)
		if far >= WALL_X:
			got += "cerrado: en y=%d llega a %d; " % [y, far]
	# Planeando (segundo salto en el aire).
	var p := _place(level, Vector2i(21250, 4120))
	p.jumping = true
	p.rolling = true
	var pad := p.input_source as Pad
	pad.state.right = true
	pad.state.jump_pressed = true
	pad.state.jump_held = true
	var best := 0
	for i in 40:
		_run(level, 1)
		best = maxi(best, p.pixel_x())
	pad.state = InputState.new()
	if best >= WALL_X or best < 21300:
		got += "planeando llega a %d; " % best
	if spring.active:
		got += "el resorte de la arena sigue; "
	var blasts: Array = []
	_route(level).effect_requested.connect(
		func(n: String, _at: Vector2i) -> void: blasts.append(n))
	_fight_from_right(level)
	boss.hits_left = 0
	_run(level, C.PP_FANG2_DEFEAT_END + 2)
	if not boss.wrecked or _route(level).closed or not spring.active \
			or blasts.is_empty() or _route(level).return_spring.active:
		got += "vencido: restos=%s cerrado=%s resorte=%s estallidos=%d; " % [boss.wrecked,
			_route(level).closed, spring.active, blasts.size()]
	# Suelta la cámara de la pelea antes de medir.
	boss.release(level.camera)
	boss.arena.returning = false
	# A la derecha de la pared el túnel tiene el suelo en y 5195: la 5230 es pared.
	heights.erase(5230)
	for y: int in heights:
		var far := _reach(level, y)
		if far <= WALL_X + 48:
			got += "abierto: en y=%d solo %d; " % [y, far]
	var on_bridge := _place(level, Vector2i(21290, 4250))
	_run(level, 30)
	if not on_bridge.grounded or on_bridge.pixel_y() > 4287:
		got += "sin puentecito: y=%d; " % on_bridge.pixel_y()
	_close(scene)
	return true if got == "" else got


static func _arena_spring(level: Level) -> Spring:
	return level.springs.filter(
		func(s: Spring) -> bool: return s.x == ARENA_SPRING.x and s.y == ARENA_SPRING.y)[0]


static func _drawn_at(scene: Node2D, spring: Spring) -> bool:
	var sprite: Sprite2D = scene.objects_view.sprite_of(spring.get_instance_id())
	return sprite != null and sprite.visible \
		and sprite.position.distance_to(Vector2(spring.x, spring.y)) < 24.0


## Con la vista montada: el resorte de vuelta se ve mientras está cerrado, y el de
## la arena vuelve a verse en su sitio al vencer y sube a Knuckles al camino.
func test_los_resortes_se_dibujan_y_el_de_la_arena_sube() -> Variant:
	var previous := MenuRoutes.launched_character_id
	MenuRoutes.launched_character_id = "knuckles"
	var scene: Node2D = (load(ACT_2) as PackedScene).instantiate()
	scene.setup(VIEW, true, Pad.new())
	MenuRoutes.launched_character_id = previous
	scene.flush_staged_setup()
	var level: Level = scene.level
	var boss := _boss(level)
	var got := ""
	_place(level, Vector2i(20800, 5360))
	_run(level, 3)
	scene.objects_view.tick()
	var back: Spring = _route(level).return_spring
	if not _drawn_at(scene, back):
		got += "no se ve el resorte de vuelta; "
	# Desde arriba: la vista está sobre el resorte de la arena con Fang vencido.
	boss.mark_beaten()
	var p := _place(level, Vector2i(ARENA_SPRING.x, ARENA_SPRING.y - 60))
	_run(level, 1)
	scene.objects_view.tick()
	var spring := _arena_spring(level)
	if not _drawn_at(scene, spring):
		got += "no se ve el resorte de la arena; "
	if _drawn_at(scene, back):
		got += "el de vuelta sigue a la vista; "
	var top := p.pixel_y()
	var pad := p.input_source as Pad
	for i in 200:
		_run(level, 1)
		top = mini(top, p.pixel_y())
		pad.state.right = p.pixel_y() < 4270
		if p.grounded and p.pixel_y() <= 4287:
			break
	if not p.grounded or p.pixel_y() > 4287:
		got += "no sube al camino: %d,%d (máximo %d); " % [p.pixel_x(), p.pixel_y(), top]
	_close(scene)
	return true if got == "" else got


## El camino principal, sin puentecito, cae a la arena y empieza la pelea.
func test_el_camino_principal_lleva_a_la_arena() -> Variant:
	var scene := _open("knuckles")
	var level: Level = scene.level
	var boss := _boss(level)
	var p := _place(level, Vector2i(21200, 4240))
	_run(level, 20)
	var pad := p.input_source as Pad
	pad.state.right = true
	for i in 600:
		_run(level, 1)
		if p.pixel_y() > 4400:
			pad.state.right = false
		if boss.arena.fight_on:
			break
	var ok: bool = boss.arena.fight_on
	var at := Vector2i(p.pixel_x(), p.pixel_y())
	_close(scene)
	return true if ok else "no llega a la pelea: %s" % at


## Desde el túnel cerrado se vuelve: a la izquierda, el resorte sube a la arena.
func test_desde_el_tunel_se_vuelve_a_la_arena() -> Variant:
	var scene := _open("knuckles")
	var level: Level = scene.level
	var boss := _boss(level)
	var p := _place(level, Vector2i(21300, 5255))
	var pad := p.input_source as Pad
	pad.state.left = true
	var launched := false
	for i in 900:
		_run(level, 1)
		launched = launched or (p.spring_launched and p.ysp < -0x800)
		if launched:
			pad.state.left = false
			pad.state.right = p.pixel_y() < 4800
		if boss.arena.fight_on:
			break
	var ok: bool = boss.arena.fight_on
	var at := Vector2i(p.pixel_x(), p.pixel_y())
	_close(scene)
	return true if ok else "no vuelve: lanzado=%s en %s" % [launched, at]


func test_vencido_antes_y_sin_knuckles_queda_abierto() -> Variant:
	var scene := _open("knuckles")
	var level: Level = scene.level
	var boss := _boss(level)
	var got := ""
	_run(level, 1)
	if not _route(level).closed:
		got += "no cierra; "
	level.players[0].character = CharacterFactory.create(C.CHARACTER_SONIC)
	_run(level, 1)
	if _route(level).closed:
		got += "cierra sin ningún Knuckles; "
	level.players[0].character = CharacterFactory.create(C.CHARACTER_KNUCKLES)
	# Lo que hace el nivel al volver de un Lamp Post o un anillo gigante.
	boss.mark_beaten()
	_run(level, 1)
	if _route(level).closed or not _shown(boss).is_empty() or _reach(level, 4150) <= WALL_X + 48:
		got += "vencido y sigue cerrado o a la vista; "
	_close(scene)
	return true if got == "" else got
