extends RefCounted
## A395: Eggman del Acto 1 de Peak Panic con su escudo de esferas y el ciclón
## (A1 #2146-#2227), sobre el acto cargado de verdad.

const C := preload("res://engine/physics_constants.gd")
const BOSS := preload("res://levels/peak_panic/act_1/boss/eggman_cyclone.gd")
const ACT_1 := "res://levels/peak_panic/act_1/peak_panic_1.tscn"
const LAYOUT := "res://assets/peak_panic/layout/act1.json"
const VIEW := Vector2i(427, 240)
## Hotspot de 'Active 64' en el layout.
const AT := Vector2i(13982, 1140)


static func _open() -> Node2D:
	var previous := MenuRoutes.launched_character_id
	MenuRoutes.launched_character_id = "sonic"
	var scene: Node2D = (load(ACT_1) as PackedScene).instantiate()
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


## Cruza el disparador de la arena y avanza solo el jefe hasta que empieza.
## Devuelve los ticks que tardó; el jugador queda lejos, a la izquierda.
static func _start(level: Level, boss: BossActor) -> int:
	level.act_end.boss_min_active = true
	level.act_end.boss_b = C.BOSS_CAM_B_MAX
	# Invencible: en los pasos largos las esferas pasan por encima.
	level.players[0].invincible = true
	_place(level.players[0], AT + Vector2i(-600, 220))
	for i in 200:
		boss.step(level)
		if boss.started:
			return i + 1
	return -1


static func _steps(level: Level, boss: BossActor, n: int) -> void:
	for i in n:
		boss.step(level)


## Pasos hasta que cond sea true (con tope).
static func _until(level: Level, boss: BossActor, cond: Callable, limit: int) -> int:
	for i in limit:
		boss.step(level)
		if cond.call():
			return i + 1
	return -1


func test_claim_toma_sus_nueve_objetos() -> Variant:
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
	var taken := before - inert.size()
	if bosses.size() != 1 or taken != 9:
		return "jefes %d, objetos %d (se esperan 1 y 9)" % [bosses.size(), taken]
	var boss: BossActor = bosses[0]
	if Vector2i(boss.x, boss.y) != AT or boss.orbs.size() != 4 or boss.escape_id < 0:
		return "nave %s, esferas %d" % [Vector2i(boss.x, boss.y), boss.orbs.size()]
	if not BOSS.claim([], {}, C.CHARACTER_SONIC).is_empty():
		return "sale sin su objeto"
	return true


func test_llega_baja_y_persigue() -> Variant:
	var scene := _open()
	if scene == null:
		return "no carga"
	var level: Level = scene.level
	var boss := _boss(level)
	var errors := "" if boss != null else "el acto no tiene el jefe"
	if boss != null:
		var played: Array = []
		boss.music_requested.connect(func(a: String, n: String, v: int) -> void:
			if a == "play":
				played.append([n, v]))
		var waited := _start(level, boss)
		if waited != 70 or played != [["boss", 70]]:
			errors += "empieza en %d con %s; " % [waited, played]
		# Primer tick: baja 1 px y el balanceo resta 20.
		if Vector2i(boss.x, boss.y) != Vector2i(AT.x, 1121) or boss.base_y != 1141:
			errors += "tick 1: %d,%d base %d; " % [boss.x, boss.y, boss.base_y]
		var orb_at: Array = boss.orbs.map(func(o: Dictionary) -> Array:
			return [o["start"], o["x"], o["y"], o["angle"]])
		for want: Array in [[0, 14032, 1140, 20], [900, 13982, 1182, 920],
				[1800, 13932, 1140, 1820], [2700, 13982, 1098, 2720]]:
			if not orb_at.has(want):
				errors += "falta esfera %s en %s; " % [want, orb_at]
		_steps(level, boss, 139)
		if boss.base_y != 1280 or boss.descent != 140 or boss.speed_x != 0:
			errors += "bajada %d/%d vx %d; " % [boss.base_y, boss.descent, boss.speed_x]
		_steps(level, boss, 59)
		if boss.fight_on:
			errors += "pelea antes de 60; "
		boss.step(level)
		if not boss.fight_on or boss.speed_x != -1 or boss.cycle != 1:
			errors += "pelea %s vx %d Q %d; " % [boss.fight_on, boss.speed_x, boss.cycle]
		_steps(level, boss, 60)
		if boss.speed_x != -C.PP_EGG_X_MAX:
			errors += "tope vx %d; " % boss.speed_x
	_close(scene)
	return true if errors == "" else errors


func test_el_ciclo_crea_el_ciclon_con_nieve() -> Variant:
	var scene := _open()
	if scene == null:
		return "no carga"
	var level: Level = scene.level
	var boss := _boss(level)
	_start(level, boss)
	var errors := ""
	if _until(level, boss, func() -> bool: return boss.summoning, 700) < 0:
		errors += "no llega a K = 180; "
	if boss.swing != 180 or boss.cycle != 400 or boss.orbit_radius != 0 or boss.orbit_speed != 60 \
			or boss.drop_halves != 66:
		errors += "K %d Q %d C %d D %d R %d; " % [boss.swing, boss.cycle, boss.orbit_radius,
			boss.orbit_speed, boss.drop_halves]
	_steps(level, boss, 138)
	if not boss.cyclone.is_empty():
		errors += "ciclón antes de W = 140; "
	boss.step(level)
	if boss.cyclone.is_empty() or Vector2i(boss.cyclone["x"], boss.cyclone["y"]) \
			!= Vector2i(boss.x, boss.y + 100):
		errors += "ciclón %s nave %d,%d; " % [boss.cyclone, boss.x, boss.y]
	else:
		if boss.orbit_speed != 100 or boss.drop_halves != 168 or boss.orbit_width_halves != 64:
			errors += "D %d R %d G %d; " % [boss.orbit_speed, boss.drop_halves, boss.orbit_width_halves]
		var x0: int = boss.cyclone["x"]
		# Lejos a la izquierda, para que no lo alcance antes de B = 160.
		_place(level.players[0], Vector2i(x0 - 600, AT.y + 220))
		_steps(level, boss, 30)
		if boss.cyclone["a"] != 60 or boss.cyclone["b"] != 30 or boss.snow.size() != 30 \
				or boss.cyclone["x"] != x0:
			errors += "crece %s con %d copos; " % [boss.cyclone, boss.snow.size()]
		if boss.effect_mirrors().filter(func(m: Dictionary) -> bool: return m["handle"] == 1433).size() != 30:
			errors += "la nieve no se dibuja; "
		_steps(level, boss, 20)
		if boss.cyclone["x"] != x0 or boss.summoning:
			errors += "se mueve en B <= 50 (%d); " % [boss.cyclone["x"] - x0]
		_steps(level, boss, 10)
		if boss.cyclone["x"] != x0 - 10:
			errors += "persigue %d px en 10 ticks; " % [x0 - boss.cyclone["x"]]
		_steps(level, boss, 200)
		if boss.cyclone["b"] != 160 or boss.cyclone["x"] != x0 - 109 or not boss.snow.is_empty():
			errors += "fin %s (%d) copos %d; " % [boss.cyclone, x0 - boss.cyclone["x"], boss.snow.size()]
	_close(scene)
	return true if errors == "" else errors


func test_el_ciclon_atrapa_y_se_deshace() -> Variant:
	var scene := _open()
	if scene == null:
		return "no carga"
	var level: Level = scene.level
	var boss := _boss(level)
	_start(level, boss)
	var p: Player = level.players[0]
	var at := AT + Vector2i(-300, 220)
	var errors := ""
	# [B antes del tick, en el suelo, rodando, vy esperada, B esperada]
	for c: Array in [[19, true, false, 0, 20], [20, true, false, -0x400, 21],
			[158, true, false, -0x400, 159], [159, true, false, 0, 160],
			[30, false, false, 0, 31], [30, true, true, 0, 91]]:
		_place(p, at)
		p.grounded = c[1]
		p.rolling = c[2]
		p.jumping = false
		boss.cyclone = {"x": at.x, "y": at.y, "a": 60, "b": c[0]}
		boss.step(level)
		if p.ysp != c[3] or boss.cyclone["b"] != c[4]:
			errors += "%s: vy %d B %d; " % [c, p.ysp, boss.cyclone["b"]]
		if c[3] != 0 and p.grounded:
			errors += "%s: sigue en el suelo; " % [c]
	_close(scene)
	return true if errors == "" else errors


func test_golpes_rebotes_y_derrota() -> Variant:
	var scene := _open()
	if scene == null:
		return "no carga"
	var level: Level = scene.level
	var boss := _boss(level)
	_start(level, boss)
	var p: Player = level.players[0]
	var errors := ""
	var sounds: Array = []
	boss.sound_requested.connect(func(n: String) -> void: sounds.append(n))
	# [desde la nave, vx, vy] con vy de entrada +0x100 y rodando en el aire.
	for c: Array in [[Vector2i(-40, 0), -0x400, -0x200], [Vector2i(36, 0), 0x400, -0x200],
			[Vector2i(0, -43), 0, -0x500], [Vector2i(0, 39), 0, 0x400],
			# Defecto #2202 corregido: izquierda y abajo, sale despedido hacia fuera.
			[Vector2i(32, -28), 0x400, -0x500]]:
		boss.fight_on = true  # en la presentación no cuentan (A459)
		boss.invuln = 0
		boss.cycle = 121
		boss.facing_left = false
		_place(p, Vector2i(boss.x, boss.y) + c[0])
		p.grounded = false
		p.rolling = true
		p.ysp = 0x100
		boss._check_hit(p)
		if p.xsp != c[1] or p.ysp != c[2] or boss.invuln != 40:
			errors += "golpe %s: %d,%d N %d; " % [c[0], p.xsp, p.ysp, boss.invuln]
	if boss.hits_left != 1 or sounds != ["2c", "2c", "2c", "2c", "2c"]:
		errors += "quedan %d, sonidos %s; " % [boss.hits_left, sounds]
	_place(p, AT + Vector2i(-600, 220))
	p.rolling = false
	_steps(level, boss, 39)
	if boss.invuln != 1 or boss.anim != 1:
		errors += "N %d anim %d a los 39; " % [boss.invuln, boss.anim]
	boss.step(level)
	if boss.invuln != 0 or boss.anim != 0:
		errors += "N %d anim %d a los 40; " % [boss.invuln, boss.anim]
	boss.hits_left = 0
	boss.cyclone = {"x": 0, "y": 0, "a": 60, "b": 10}
	_steps(level, boss, 79)
	if boss.flash_on or not boss.cyclone.is_empty() or not boss.is_defeated():
		errors += "P 79: destello %s ciclón %s; " % [boss.flash_on, boss.cyclone]
	boss.step(level)
	if not boss.flash_on or sounds.back() != "39lo":
		errors += "P 80 sin destello; "
	_steps(level, boss, 39)
	if boss.escape_active or not boss.visible:
		errors += "huye antes de 120; "
	boss.step(level)
	if not boss.escape_active or boss.visible or boss.flash_on or boss.escape_x != boss.x:
		errors += "P 120: huida %s visible %s; " % [boss.escape_active, boss.visible]
	_steps(level, boss, 39)
	if level.act_end.boss_is_defeated != 0:
		errors += "acaba antes de 160; "
	boss.step(level)
	if level.act_end.boss_is_defeated != 1:
		errors += "P 160 no suelta el letrero; "
	_close(scene)
	return true if errors == "" else errors


func test_las_esferas_danan_y_reaparecer_reinicia() -> Variant:
	var scene := _open()
	if scene == null:
		return "no carga"
	var level: Level = scene.level
	var boss := _boss(level)
	var p: Player = level.players[0]
	var errors := ""
	# Por el camino real: la cámara cruza el disparador y el nivel avanza el jefe.
	_place(p, Vector2i(14040, 1340))
	level.camera.reset_to_target()
	for i in 600:
		level.tick()
		if boss.started:
			break
	if not boss.started:
		errors += "no empieza al cruzar el disparador; "
	else:
		p.invulnerable_time = 0
		p.rings = 5
		p.hurt = false
		var orb: Dictionary = boss.orbs[0]
		_place(p, Vector2i(orb["x"], orb["y"]))
		boss._step_orb_damage(level)
		if p.hurt:
			errors += "la esfera daña en la presentación; "
		boss.fight_on = true
		boss._step_orb_damage(level)
		if not p.hurt or p.rings != 0:
			errors += "la esfera no daña; "
		boss.hits_left = 2
		boss.cyclone = {"x": 0, "y": 0, "a": 0, "b": 0}
		boss.on_player_respawn(p, level)
		if boss.started or boss.hits_left != 6 or not boss.cyclone.is_empty() or boss.cycle != 0 \
				or Vector2i(boss.x, boss.y) != AT or not boss.visible_parts().is_empty():
			errors += "no reinicia: golpes %d en %d,%d; " % [boss.hits_left, boss.x, boss.y]
	_close(scene)
	return true if errors == "" else errors
