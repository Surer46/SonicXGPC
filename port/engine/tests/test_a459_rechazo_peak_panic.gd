extends RefCounted
## A459: los jefes de Peak Panic rechazan los golpes durante su presentación (regla
## de A439): rebote y sonido, sin quitarles vida. En la pelea sí cuentan.

const C := preload("res://engine/physics_constants.gd")
const VIEW := Vector2i(427, 240)


static func _open(act: int, character: String) -> Node2D:
	var previous := MenuRoutes.launched_character_id
	MenuRoutes.launched_character_id = character
	var path := "res://levels/peak_panic/act_%d/peak_panic_%d.tscn" % [act, act]
	var scene: Node2D = (load(path) as PackedScene).instantiate()
	scene.setup(VIEW, false, InputSource.new())
	MenuRoutes.launched_character_id = previous
	return scene


static func _close(scene: Node2D) -> void:
	scene.free()
	AudioCatalog.set_zone("")


static func _boss(level: Level, file: String) -> BossActor:
	for b: BossActor in level.bosses:
		if (b.get_script() as GDScript).resource_path.get_file() == file:
			return b
	return null


## El jugador, en bola y cayendo sobre el cuerpo del jefe.
static func _drop_on(p: Player, body: Rect2i) -> void:
	p.set_pixel_position(body.get_center().x, body.position.y - p.height_radius + 6)
	p.grounded = false
	p.on_object = false
	p.standing_on = null
	p.rolling = true
	p.jumping = true
	p.hurt = false
	p.invulnerable_time = 0
	p.xsp = 0
	p.gsp = 0
	p.ysp = 0x300


func test_eggman_del_acto_1() -> Variant:
	var scene := _open(1, "sonic")
	var level: Level = scene.level
	var p: Player = level.players[0]
	var boss := _boss(level, "eggman_cyclone.gd")
	var sounds: Array[String] = []
	boss.sound_requested.connect(func(s: String) -> void: sounds.append(s))
	level.act_end.boss_min_active = true
	level.act_end.boss_b = C.BOSS_CAM_B_MAX
	p.set_pixel_position(level.act_end.boss_min_x, level.act_end.arena_stand_y(level))
	for i in 400:
		if boss.get("started"):
			break
		p.invulnerable_time = 2
		boss.step(level)
	var error := "" if boss.get("started") and not boss.get("fight_on") else "sin presentación; "
	sounds.clear()
	_drop_on(p, boss.call("body_rect"))
	boss.call("_step_hits", level)
	if boss.get("hits_left") != C.PP_EGG_HITS or boss.get("invuln") != 0:
		error += "el golpe de la presentación cuenta; "
	if p.ysp >= 0 or sounds != [C.PP_EGG_SOUND_HIT]:
		error += "sin rebote o sonido: ysp %d %s; " % [p.ysp, sounds]
	boss.set("fight_on", true)
	_drop_on(p, boss.call("body_rect"))
	boss.call("_step_hits", level)
	if boss.get("hits_left") != C.PP_EGG_HITS - 1:
		error += "el primer golpe de la pelea no cuenta; "
	_close(scene)
	return true if error == "" else error


func test_fang_del_acto_1() -> Variant:
	var scene := _open(1, "knuckles")
	var level: Level = scene.level
	var p: Player = level.players[0]
	var boss := _boss(level, "fang_arena.gd")
	boss.set("visible", true)
	var error := "ya pelea; " if boss.is_vulnerable() else ""
	_drop_on(p, boss.call("body_rect"))
	boss.call("_step_rejections", level)
	if boss.get("hits_left") != C.FANG_ARENA_HITS or p.ysp >= 0:
		error += "vida %s ysp %d; " % [boss.get("hits_left"), p.ysp]
	_close(scene)
	return true if error == "" else error


## El FangBoss interno del vehículo no se ve: nadie rebota contra él.
func test_fang_del_acto_2_no_rebota_en_el_aire() -> Variant:
	var scene := _open(2, "knuckles")
	var level: Level = scene.level
	var p: Player = level.players[0]
	var boss := _boss(level, "fang_vehicle.gd")
	if boss == null:
		_close(scene)
		return "sin vehículo"
	var arena: BossActor = boss.get("arena")
	arena.set("visible", true)
	_drop_on(p, arena.call("body_rect"))
	boss.step(level)
	var ok := p.ysp == 0x300 and arena.reject_wait == 0
	_close(scene)
	return true if ok else "rebota contra el Fang interno"
