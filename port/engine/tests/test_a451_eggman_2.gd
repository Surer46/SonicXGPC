extends RefCounted
## A451: Eggman del Acto 2 de Wood Works (agua, cinta y flotador; guía
## wood-works-jefes.md §9), sobre el acto cargado de verdad.

const C := preload("res://engine/physics_constants.gd")
const BOSS := preload("res://levels/wood_works/act_2/boss/eggman_conveyor.gd")
const ACT_2 := "res://levels/wood_works/act_2/wood_works_2.tscn"
const LAYOUT := "res://assets/wood_works/layout/act2.json"
const VIEW := Vector2i(427, 240)
## Hotspot de 'Active 64' en el layout.
const AT := Vector2i(13410, 1560)
const ARENA_X := 13321
const BELT_TOP := 1851


static func _open(character := "sonic") -> Node2D:
	var previous := MenuRoutes.launched_character_id
	MenuRoutes.launched_character_id = character
	var scene: Node2D = (load(ACT_2) as PackedScene).instantiate()
	var ok: bool = scene.setup(VIEW, false, InputSource.new())
	MenuRoutes.launched_character_id = previous
	if ok:
		return scene
	scene.free()
	return null


static func _close(scene: Node2D) -> void:
	scene.free()
	AudioCatalog.set_zone("")


static func _boss(level: Level) -> BossActor:
	for b: BossActor in level.bosses:
		if b.get_script() == BOSS:
			return b
	return null


static func _place(p: Player, at: Vector2i) -> void:
	p.x_sub = at.x << C.SUBPIXEL_SHIFT
	p.y_sub = at.y << C.SUBPIXEL_SHIFT
	p.xsp = 0
	p.ysp = 0
	p.gsp = 0
	p.grounded = false


## Cruza el disparador de la arena y avanza solo el jefe hasta que empieza.
static func _start(level: Level, boss: BossActor) -> bool:
	level.act_end.boss_min_active = true
	level.act_end.boss_b = C.BOSS_CAM_B_MAX
	_park(level)
	for i in 200:
		boss.step(level)
		if boss.started:
			return true
	return false


## El jugador, lejos de la nave, la cinta y el flotador.
static func _park(level: Level) -> void:
	level.players[0].invincible = true
	_place(level.players[0], Vector2i(12800, 1600))


static func _steps(level: Level, boss: BossActor, n: int) -> void:
	for i in n:
		boss.step(level)


static func _expect(errors: Array[String], what: String, got: Variant, want: Variant) -> void:
	if got != want:
		errors.append("%s: %s (se espera %s)" % [what, str(got), str(want)])


static func _result(errors: Array[String]) -> Variant:
	return true if errors.is_empty() else "; ".join(errors)


func test_claim_toma_sus_seis_objetos() -> Variant:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(LAYOUT))
	var inert: Array = []
	var params: Dictionary = {}
	for o: Dictionary in data["objects"]:
		var id := int(o["id"])
		inert.append({"id": id, "object": o["object"], "kind": o["kind"], "x": int(o["x"]),
			"y": int(o["y"])})
		params[id] = o.get("params", {})
	var before := inert.size()
	var bosses: Array = BOSS.claim(inert, params, C.CHARACTER_SONIC)
	var errors: Array[String] = []
	_expect(errors, "jefes", bosses.size(), 1)
	_expect(errors, "objetos tomados", before - inert.size(), 6)
	if bosses.size() == 1:
		var boss: BossActor = bosses[0]
		_expect(errors, "nave", Vector2i(boss.x, boss.y), AT)
		_expect(errors, "cinta", boss.belt_rect(), Rect2i(13128, BELT_TOP, 384, 32))
		_expect(errors, "flotador", Vector2i(boss.float_x, boss.float_y), Vector2i(13077, 1841))
	_expect(errors, "sin su objeto", BOSS.claim([], {}, C.CHARACTER_SONIC).size(), 0)
	return _result(errors)


func test_llega_baja_y_manda_en_el_agua() -> Variant:
	var scene := _open()
	if scene == null:
		return "no carga"
	var level: Level = scene.level
	var boss := _boss(level)
	var errors: Array[String] = []
	_expect(errors, "boss_camera_min", level.act_end.boss_min_x, ARENA_X)
	if not _start(level, boss):
		errors.append("no empieza")
	_expect(errors, "agua al empezar", level.water_level.level_y, 1920)
	_expect(errors, "tick 1", Vector2i(boss.x, boss.y), Vector2i(13440, 1541))
	_steps(level, boss, 188)
	_expect(errors, "tick 189", [boss.y, boss.cycle], [1729, 0])
	boss.step(level)
	_expect(errors, "tick 190", [boss.y, boss.cycle, boss.facing_left], [1730, 0, true])
	boss.step(level)
	_expect(errors, "tick 191", [boss.y, boss.cycle], [1730, 1])
	# El cambio por posición (x >= 11450: 2455) no puede pisar el agua de la pelea.
	_place(level.players[0], Vector2i(13200, 1700))
	level.tick()
	# Lo que ven los jugadores: el agua recién avanzada, antes del jefe.
	level.water_level.update(level.players)
	if level.water_level.level_y > 1920:
		errors.append("el agua vuelve a %d" % level.water_level.level_y)
	_close(scene)
	return _result(errors)


func test_ciclo_completo_tick_a_tick() -> Variant:
	var scene := _open()
	if scene == null:
		return "no carga"
	var level: Level = scene.level
	var boss := _boss(level)
	var errors: Array[String] = []
	if not _start(level, boss):
		errors.append("no empieza")
	_steps(level, boss, 188)
	# S = tick de la pelea; cada paso desde aquí suma 1.
	var seen := {}
	var landings: Array[int] = []
	var was_landed := false
	for i in 2600:
		boss.step(level)
		var s: int = boss.cycle
		if not seen.has(s):
			seen[s] = {"x": boss.x, "y": boss.y, "water": boss.water_y, "belt": boss.belt_speed,
				"landed": boss.landed, "whirl": boss.whirling, "float_y": boss.float_y,
				"spin": boss.float_spin100}
		if boss.landed and not was_landed:
			landings.append(s)
		was_landed = boss.landed
		if s == 0 and seen.has(1):
			break
	_expect(errors, "agua en S=10", seen[10]["water"], 1910)
	_expect(errors, "agua en S=100", seen[100]["water"], 1876)
	_expect(errors, "caídas", landings.size(), 2)
	_expect(errors, "antes de caer", [seen[120]["y"], seen[120]["landed"]], [1730, false])
	_expect(errors, "x antes de moverse", seen[600]["x"], 13440)
	_expect(errors, "cinta a la derecha", seen[200]["belt"], 200)
	_expect(errors, "subida en S=750", seen[750]["y"] < seen[600]["y"], true)
	_expect(errors, "tope de subida", seen[850]["y"], 1659)
	_expect(errors, "agua alta", seen[1300]["water"], 1700)
	_expect(errors, "remolino", [seen[1300]["whirl"], seen[1300]["spin"]], [true, 800])
	_expect(errors, "flotador sube 30", seen[1300]["float_y"] < 1841 - 14, true)
	_expect(errors, "agua al vaciar", [seen[1401]["water"] > 1700, seen[1401]["whirl"]], [true, false])
	_expect(errors, "agua abajo", seen[1700]["water"], 1876)
	_expect(errors, "borde izquierdo", seen[1750]["x"], ARENA_X - 160 + 15 + 30)
	_expect(errors, "cinta a la izquierda", seen[2000]["belt"], -200)
	_expect(errors, "segunda caída", landings.size() == 2 and landings[1] > 1800, true)
	_expect(errors, "vuelta", [seen.has(2430), boss.cycle], [true, 0])
	_expect(errors, "x al volver", boss.base_x >= ARENA_X + 160 - 70, true)
	_close(scene)
	return _result(errors)


## Nave quieta tras la entrada, mirando a la izquierda, con el jugador debajo y
## atacando hacia abajo.
static func _strike(level: Level, boss: BossActor) -> void:
	var p: Player = level.players[0]
	_place(p, Vector2i(boss.x, boss.y - 20))
	p.rolling = true
	p.ysp = 0x300
	boss.step(level)


func test_golpes_rechazo_y_derrota_con_los_tres() -> Variant:
	var errors: Array[String] = []
	for character: String in ["sonic", "tails", "knuckles"]:
		var scene := _open(character)
		if scene == null:
			return "no carga %s" % character
		var level: Level = scene.level
		var boss := _boss(level)
		var p: Player = level.players[0]
		var sounds: Array[String] = []
		boss.sound_requested.connect(func(n: String) -> void: sounds.append(n))
		if not _start(level, boss):
			errors.append("no empieza")
		_strike(level, boss)
		_expect(errors, character + " presentación", [boss.hits_left, boss.invuln, p.ysp < 0],
			[8, 0, true])
		_expect(errors, character + " suena", sounds, ["2c"] as Array[String])
		_park(level)
		_steps(level, boss, 190)
		_strike(level, boss)
		_expect(errors, character + " golpe", [boss.hits_left, boss.anim, p.ysp], [7, 1, -0x500])
		_strike(level, boss)
		_expect(errors, character + " invulnerable", boss.hits_left, 7)
		boss.hits_left = 1
		boss.invuln = 0
		_strike(level, boss)
		_expect(errors, character + " vencido", [boss.hits_left, boss.is_defeated()], [0, true])
		_park(level)
		_steps(level, boss, 118)
		_expect(errors, character + " P=119", [boss.visible, boss.escape_active], [true, false])
		boss.step(level)
		_expect(errors, character + " P=120", [boss.visible, boss.escape_active, boss.debris.size()],
			[false, true, 3])
		var split := false
		for i in 200:
			boss.step(level)
			split = split or boss.debris.any(
				func(d: Dictionary) -> bool: return d["handle"] == BOSS.HULL_PART_A)
		_expect(errors, character + " restos partidos", split, true)
		_expect(errors, character + " letrero", level.act_end.boss_is_defeated, 1)
		_expect(errors, character + " cinta parada", boss.belt_speed, 0)
		_close(scene)
	return _result(errors)


## Por el camino real: de pie en la cinta, la cámara llega a la arena y la pelea
## se ve.
func test_la_camara_no_pierde_la_arena() -> Variant:
	var scene := _open()
	if scene == null:
		return "no carga"
	var level: Level = scene.level
	var boss := _boss(level)
	var p: Player = level.players[0]
	p.invincible = true
	_place(p, Vector2i(13350, BELT_TOP - p.height_radius - 1))
	p.ysp = 0x100
	level.camera.reset_to_target()
	for i in 300:
		level.tick()
	var errors: Array[String] = []
	_expect(errors, "empieza", boss.started, true)
	var top: int = level.camera.view_y()
	_expect(errors, "cinta a la vista (vista en %d)" % top,
		BELT_TOP > top and BELT_TOP < top + level.camera.screen_size().y, true)
	_close(scene)
	return _result(errors)


func test_vencido_la_capsula_termina_el_acto() -> Variant:
	var scene := _open()
	if scene == null:
		return "no carga"
	var level: Level = scene.level
	var end: ActEnd = level.act_end
	var p: Player = level.players[0]
	end.boss_is_defeated = 1
	p.set_pixel_position(end.capsule.knob.x,
		end.capsule.knob.y - C.CAPSULE_KNOB_HALF_HEIGHT - p.height_radius - 8)
	p.grounded = false
	level.camera.snap_to_target()
	for i in 900:
		level.tick()
		if end.finished == 1:
			break
	var result: Variant = true if end.finished == 1 else "no termina, jugador en (%d, %d)" \
		% [p.pixel_x(), p.pixel_y()]
	_close(scene)
	return result


func test_dano_cinta_y_reaparecer() -> Variant:
	var scene := _open()
	if scene == null:
		return "no carga"
	var level: Level = scene.level
	var boss := _boss(level)
	var p: Player = level.players[0]
	var errors: Array[String] = []
	var changes: int = level.water_level.changes.size()
	if not _start(level, boss):
		errors.append("no empieza")
	_steps(level, boss, 400)
	# De pie sobre la cinta, que empuja 2 px por tick.
	_place(p, Vector2i(13200, BELT_TOP - p.height_radius - 1))
	p.ysp = 0x100
	boss.step(level)
	var from := p.pixel_x()
	_steps(level, boss, 10)
	_expect(errors, "la cinta arrastra", [p.standing_on == boss.belt, p.pixel_x() - from], [true, 20])
	for hit: Array in [["cuerpo", boss.body_rect()], ["flotador", boss.float_rect()]]:
		p.invincible = false
		p.invulnerable_time = 0
		p.hurt = false
		p.rolling = false
		p.rings = 5
		var box: Rect2i = hit[1]
		_place(p, box.get_center())
		boss._step_damage(level)
		_expect(errors, "daña %s" % hit[0], [p.hurt, p.rings], [true, 0])
	boss.hits_left = 2
	boss.on_player_respawn(p, level)
	_expect(errors, "reinicia", [boss.started, boss.hits_left, boss.cycle, boss.belt_speed,
		Vector2i(boss.x, boss.y)], [false, 8, 0, 0, AT])
	_expect(errors, "agua del acto", [level.water_level.changes.size(), level.water_level.level_y],
		[changes, level.water_level.initial_level_y])
	_expect(errors, "sin burbujas", boss.effect_mirrors().size(), 0)
	_close(scene)
	return _result(errors)
