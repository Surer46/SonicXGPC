extends RefCounted
## A450: Eggman del Acto 1 de Wood Works sobre la escena real (guía §7).

const ACT_1 := "res://levels/wood_works/act_1/wood_works_1.tscn"
const VIEW := Vector2i(427, 240)
const CHARACTERS := ["sonic", "tails", "knuckles"]
## Lejos de todo lo que hiere.
const AWAY := Vector2i(14000, 300)


static func _open(character := "sonic") -> Node2D:
	var previous := MenuRoutes.launched_character_id
	MenuRoutes.launched_character_id = character
	var scene: Node2D = (load(ACT_1) as PackedScene).instantiate()
	var ok: bool = scene.setup(VIEW, false, InputSource.new())
	MenuRoutes.launched_character_id = previous
	if ok:
		return scene
	_close(scene)
	return null


static func _close(scene: Node2D) -> void:
	scene.free()
	AudioCatalog.set_zone("")


static func _boss(level: Level) -> BossActor:
	for b: BossActor in level.bosses:
		if (b.get_script() as Script).resource_path.ends_with("eggman_drill.gd"):
			return b
	return null


static func _place(p: Player, at: Vector2i) -> void:
	p.set_pixel_position(at.x, at.y)
	p.grounded = false
	p.jumping = false
	p.rolling = false
	p.hurt = false
	p.invulnerable_time = 0
	p.invincible = false
	p.rings = 5
	p.xsp = 0
	p.ysp = 0
	p.gsp = 0


## Avanza el jefe hasta que empieza, con la cámara de la arena cruzada.
static func _start(level: Level, boss: BossActor) -> int:
	level.act_end.boss_min_active = true
	level.act_end.boss_b = 100
	for i in 200:
		boss.step(level)
		if boss.get("started"):
			return i + 1
	return -1


static func _fight(level: Level, boss: BossActor) -> void:
	_place(level.players[0], AWAY)
	level.players[0].invincible = true
	_start(level, boss)
	for i in 300:
		if boss.get("fight_on"):
			return
		boss.step(level)


func test_toma_sus_piezas_y_fija_la_camara() -> Variant:
	var scene := _open()
	if scene == null:
		return "no carga"
	var level: Level = scene.level
	var boss := _boss(level)
	var errors := ""
	if boss == null:
		errors = "sin jefe"
	else:
		var saws: Array = boss.get("saws")
		var chains: Array = boss.get("chains")
		var shard_ids: Array = boss.get("shard_ids")
		if [boss.x, boss.y, boss.get("hits_left")] != [14227, 398, 6]:
			errors += "cuerpo %s; " % [[boss.x, boss.y, boss.get("hits_left")]]
		if saws.size() != 2 or chains.size() != 2:
			errors += "sierras %d guías %d; " % [saws.size(), chains.size()]
		if shard_ids.has(-1) or [boss.get("drill_id"), boss.get("piston_id")].has(-1):
			errors += "faltan piezas; "
		for e: Dictionary in level.inert_objects:
			if e["object"] in ["Active 64", "Active object 3", "Active 88", "bossdisk", "Active 93"]:
				errors += "%s sigue inerte; " % e["object"]
		if level.act_end.boss_min_x != 14225:
			errors += "cámara en %d; " % level.act_end.boss_min_x
	_close(scene)
	return true if errors == "" else errors


func test_entrada_y_ciclo_tick_a_tick() -> Variant:
	var scene := _open()
	if scene == null:
		return "no carga"
	var level: Level = scene.level
	var boss := _boss(level)
	var p: Player = level.players[0]
	_place(p, AWAY)
	p.invincible = true
	var errors := ""
	var sounds: Array = []
	boss.sound_requested.connect(func(n: String) -> void: sounds.append(n))
	var ticks := _start(level, boss)
	if ticks != 70:
		errors += "empieza en el tick %d; " % ticks
	# El tick del arranque ya baja 1 px y suma 2 grados.
	for t in range(2, 181):
		boss.step(level)
		var bob := ((t - 1) * 2) % 360
		var want := floori(398 + mini(t, 120) + sin(deg_to_rad(bob)) * 3 - 20)
		if boss.y != want or boss.x != 14227:
			errors += "tick %d en (%d, %d), se espera y %d; " % [t, boss.x, boss.y, want]
			break
		if boss.get("fight_on") != (t >= 180):
			errors += "pelea en el tick %d; " % t
			break
	var rest: int = boss.get("base_y")
	var disk_x := -1
	var top := 0
	var low := 0
	# El tick que abre la pelea ya cuenta el primero del ciclo.
	for s in range(2, 1242):
		boss.step(level)
		var disks: Array = boss.get("disks")
		var ext: int = boss.get("extension")
		# #2148 coloca antes de que #2156 avance I.
		if s == 30 and boss.x != floori(14227 + sin(deg_to_rad(29)) * 30):
			errors += "vaivén %d; " % boss.x
		if s == 201:
			if disks.size() != 1 or disks[0]["y"] != 639:
				errors += "disco %s; " % str(disks)
			else:
				disk_x = disks[0]["x_sub"]
		if s == 203 and (disks.is_empty() or absi(disks[0]["x_sub"] - disk_x) != 2 * 640):
			errors += "velocidad del disco; "
		if (s == 760 and ext != 0) or (s == 761 and ext != 4) or (s == 794 and ext != 136):
			errors += "brazo %d en S %d; " % [ext, s]
		if s == 794 and not (sounds.has("Impact1") and sounds.has("Rumbling")
				and boss.get("shake_ticks") == 30):
			errors += "sin impacto %s; " % str(sounds)
		if s == 994:
			low = boss.get("base_y")
			if ext != 0 or low != rest + 102:
				errors += "retracción %d, base %d; " % [ext, low - rest]
		if (s == 1060 and boss.get("drill_out")) or (s == 1061 and (not boss.get("drill_out")
				or (boss.get("shards") as Array).size() != 5 or not sounds.has("Shoot1"))):
			errors += "disparo en S %d; " % s
		if s == 1210:
			top = boss.get("base_y")
			if top != low - 98:
				errors += "subida %d; " % (low - top)
		if s == 1241 and (boss.get("cycle") != 0 or boss.get("drill_out")):
			errors += "no repite; "
	_close(scene)
	return true if errors == "" else errors


func test_golpes_con_los_tres_y_rechazo_al_presentarse() -> Variant:
	var errors := ""
	for character: String in CHARACTERS:
		var scene := _open(character)
		if scene == null:
			return "no carga"
		var level: Level = scene.level
		var boss := _boss(level)
		var p: Player = level.players[0]
		var sounds: Array = []
		boss.sound_requested.connect(func(n: String) -> void: sounds.append(n))
		_place(p, AWAY)
		_start(level, boss)
		# Durante la presentación rebota y suena, sin quitar vida ni herir al jefe.
		_drop_on(p, boss)
		boss.step(level)
		if p.ysp != -0x500 or boss.get("hits_left") != 6 or boss.get("invuln") != 0 \
				or sounds != ["2c"]:
			errors += "%s presentación: ysp %d vida %d %s; " % [character, p.ysp,
					boss.get("hits_left"), sounds]
		_fight(level, boss)
		_drop_on(p, boss)
		boss.step(level)
		# El golpe pone N = 40 y el mismo tick ya descuenta 1.
		if p.ysp != -0x500 or boss.get("hits_left") != 5 or boss.get("invuln") != 39 \
				or boss.call("body_anim") != 1:
			errors += "%s desde arriba: ysp %d vida %d; " % [character, p.ysp, boss.get("hits_left")]
		boss.set("invuln", 0)
		var body: Rect2i = boss.call("body_rect")
		_place(p, Vector2i(body.position.x - 12, boss.y))
		p.rolling = true
		boss.step(level)
		if [p.xsp, p.ysp, boss.get("hits_left")] != [-0x300, -0x200, 4]:
			errors += "%s de lado: %s; " % [character, [p.xsp, p.ysp, boss.get("hits_left")]]
		_close(scene)
	return true if errors == "" else errors


static func _drop_on(p: Player, boss: BossActor) -> void:
	var body: Rect2i = boss.call("body_rect")
	_place(p, Vector2i(boss.x, 0))
	p.rolling = true
	p.jumping = true
	p.set_pixel_position(boss.x, body.position.y - p.height_radius)
	p.ysp = 0x200


func test_lo_que_hiere() -> Variant:
	var scene := _open()
	if scene == null:
		return "no carga"
	var level: Level = scene.level
	var boss := _boss(level)
	var p: Player = level.players[0]
	var errors := ""
	_place(p, AWAY)
	boss.step(level)
	var saw: Dictionary = (boss.get("saws") as Array)[0]
	if saw["y"] != floori(saw["y0"] + cos(deg_to_rad(1)) * 50):
		errors += "sierra en %d; " % saw["y"]
	_place(p, Vector2i(saw["x"], saw["y"]))
	p.rolling = true
	boss.step(level)
	if not p.hurt:
		errors += "la sierra no hiere; "
	_place(p, AWAY)
	_start(level, boss)
	_place(p, Vector2i(boss.x, boss.y))
	boss.step(level)
	if p.hurt:
		errors += "el cuerpo hiere en la presentación; "
	_fight(level, boss)
	_place(p, Vector2i(boss.x, boss.y))
	boss.step(level)
	if not p.hurt:
		errors += "el cuerpo no hiere; "
	var drill: Rect2i = boss.call("drill_rect")
	_place(p, Vector2i(boss.x, drill.end.y + 13 + 3))
	p.rolling = true
	boss.step(level)
	if not p.hurt:
		errors += "el taladro no hiere desde abajo; "
	(boss.get("disks") as Array).append({"x_sub": 14100 << 8, "y": 639, "dir": 1, "age": 0})
	_place(p, Vector2i(14102, 639))
	boss.step(level)
	if not p.hurt:
		errors += "el disco no hiere; "
	(boss.get("shards") as Array).append({"index": 0, "x_sub": 14300 << 8, "y_sub": 600 << 8,
		"vx": 0, "vy": 0})
	_place(p, Vector2i(14300, 605))
	boss.step(level)
	if not p.hurt:
		errors += "la esquirla no hiere; "
	_close(scene)
	return true if errors == "" else errors


func test_derrota_y_reaparicion() -> Variant:
	var scene := _open()
	if scene == null:
		return "no carga"
	var level: Level = scene.level
	var boss := _boss(level)
	var p: Player = level.players[0]
	var errors := ""
	_fight(level, boss)
	boss.on_player_respawn(p, level)
	if boss.get("started") or boss.get("hits_left") != 6 or boss.y != 398 \
			or level.act_end.boss_min_active:
		errors += "no reinicia; "
	_fight(level, boss)
	var effects: Array = []
	var sounds: Array = []
	boss.effect_requested.connect(func(n: String, _at: Vector2i) -> void: effects.append(n))
	boss.sound_requested.connect(func(n: String) -> void: sounds.append(n))
	boss.set("hits_left", 0)
	level.camera.cam_x = 14000
	for t in range(1, 161):
		boss.step(level)
		if boss.flash_on != (t >= 80 and t < 120):
			errors += "destello en P %d; " % t
			break
		if boss.escape_active != (t >= 120):
			errors += "huida en P %d; " % t
			break
		if (level.act_end.boss_is_defeated == 1) != (t >= 160):
			errors += "fin en P %d; " % t
			break
	if effects.count("Boss Explosion") != 11 or not sounds.has("39lo"):
		errors += "explosiones %d %s; " % [effects.count("Boss Explosion"), sounds.has("39lo")]
	if not boss.is_defeated():
		errors += "no consta vencido; "
	_close(scene)
	return true if errors == "" else errors
