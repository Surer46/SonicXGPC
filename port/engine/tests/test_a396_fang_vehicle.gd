extends RefCounted
## A396: Fang con vehículo del Acto 2 de Peak Panic (#144-#236, #244-#261).

const C := preload("res://engine/physics_constants.gd")
const FANG := preload("res://levels/peak_panic/act_2/boss/fang_vehicle.gd")
const ACT_2 := "res://levels/peak_panic/act_2/peak_panic_2.tscn"
const LAYOUT := "res://assets/peak_panic/layout/act2.json"
const VIEW := Vector2i(427, 240)
## 'Active 21' y 'clawL' en el layout.
const HOME := Vector2i(21114, 4826)
const CLAW_L := Vector2i(21012, 4800)
const CLAW_R := Vector2i(21211, 4800)


static func _open() -> Node2D:
	var previous := MenuRoutes.launched_character_id
	MenuRoutes.launched_character_id = "knuckles"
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
		if b.get_script() == FANG:
			return b
	return null


## Pelea ya empezada, con la cámara sobre la arena y el jugador lejos.
static func _fighting(level: Level) -> BossActor:
	var boss := _boss(level)
	level.camera.lock_x(HOME.x - VIEW.x / 2)
	level.camera.lock_y(4600)
	boss.arena.entry_started = true
	boss.arena.stop_reached = true
	boss.arena.fight_on = true
	boss.arena.lead = level.players[0]
	return boss


func test_claim_toma_sus_diez_objetos() -> Variant:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(LAYOUT))
	var inert: Array = (data["objects"] as Array).duplicate()
	var before := inert.size()
	var made: Array = FANG.claim(inert, {}, C.CHARACTER_KNUCKLES)
	if made.size() != 1 or before - inert.size() != 10:
		return "jefes=%d tomados=%d" % [made.size(), before - inert.size()]
	var scene := _open()
	if scene == null:
		return "no carga"
	var boss := _boss(scene.level)
	var got := "sin jefe" if boss == null else ""
	if boss != null and (Vector2i(boss.x, boss.y) != HOME or boss.hits_left != 6):
		got = "jefe en %d,%d golpes %d" % [boss.x, boss.y, boss.hits_left]
	for e: Dictionary in scene.level.inert_objects:
		if str(e["object"]) in ["Active 21", "fangvehicle", "clawL", "LclawL", "crab bullet"]:
			got += " queda inerte %s" % e["object"]
	_close(scene)
	return true if got == "" else got


func test_entrar_en_la_arena_empieza_la_pelea() -> Variant:
	var scene := _open()
	if scene == null:
		return "no carga"
	var level: Level = scene.level
	var p: Player = level.players[0]
	var boss := _boss(level)
	p.set_pixel_position(20924, 4782 - p.height_radius - 1)
	level.camera.reset_to_target()
	var ticks := 0
	while ticks < 600 and not boss.arena.fight_on:
		level.tick()
		ticks += 1
	var got := ""
	if not boss.arena.fight_on or not boss.confines_players():
		got = "sin pelea tras %d ticks, jugador en %d,%d" % [ticks, p.pixel_x(), p.pixel_y()]
	elif boss.level_volume >= boss.entry_volume:
		got = "la música del nivel no se funde: %d" % boss.level_volume
	_close(scene)
	return true if got == "" else got


func test_balanceo_salto_y_golpe_tick_a_tick() -> Variant:
	var scene := _open()
	if scene == null:
		return "no carga"
	var level: Level = scene.level
	var boss := _fighting(level)
	var sounds: Array[String] = []
	boss.sound_requested.connect(func(s: String) -> void: sounds.append(s))
	var seen := {}
	for t in range(1, 251):
		boss.step(level)
		seen[t] = [boss.y, boss.claws[0].x, boss.claws[0].y, boss.emerged, boss.shake_ticks,
			boss.claws[0].base5 / 5]
		if t == 1 and (boss._period < 120 or boss._period > 299):
			boss._period = -1
	var got := ""
	if seen[1][1] != CLAW_L.x + 10 or seen[1][2] != CLAW_L.y:
		got += "pinza tick 1: %s; " % [seen[1]]
	if seen[46][1] != CLAW_L.x:
		got += "pinza tick 46: %s; " % [seen[46]]
	if seen[60][0] != HOME.y or seen[60][3]:
		got += "salta antes de 60: %s; " % [seen[60]]
	if seen[61][0] != HOME.y - 4 or not seen[61][3]:
		got += "tick 61: %s; " % [seen[61]]
	if seen[89][0] != HOME.y - 41 or seen[89][5] != CLAW_L.y - 58:
		got += "cima: %s; " % [seen[89]]
	if seen[90][4] != 30 - 1 or sounds.count("Impact1") != 1:
		got += "golpe: %s %s; " % [seen[90], sounds]
	if seen[209][0] != HOME.y - 41 or seen[210][0] != HOME.y - 40 or seen[250][0] != HOME.y:
		got += "bajada: %d %d %d; " % [seen[209][0], seen[210][0], seen[250][0]]
	if boss._period < 0:
		got += "primera espera fuera de rango"
	_close(scene)
	return true if got == "" else got


func test_las_pinzas_disparan_y_la_bala_vuelve_a_caer() -> Variant:
	var scene := _open()
	if scene == null:
		return "no carga"
	var level: Level = scene.level
	var boss := _fighting(level)
	var sounds: Array[String] = []
	boss.sound_requested.connect(func(s: String) -> void: sounds.append(s))
	var born := Vector2i.ZERO
	var drop_x := 0
	var waves := 0
	for t in 2000:
		var before: int = boss.shots.size()
		boss.step(level)
		if born == Vector2i.ZERO and boss.shots.size() > before:
			var s: Dictionary = boss.shots[0]
			var c: Variant = boss.claws[0] if s["side"] > 0 else boss.claws[1]
			born = Vector2i(s["x"] - c.x, s["y"] - c.y)
		for s: Dictionary in boss.shots:
			if s["falling"] and drop_x == 0:
				drop_x = s["x"]
		waves = maxi(waves, boss.waves.size())
		if "39lo" in sounds:
			break
	var got := ""
	if not "Shoot1" in sounds or born.x != 0 or born.y > -20:
		got += "disparo %s en %s; " % [sounds.count("Shoot1"), born]
	if not drop_x in [HOME.x - 100, HOME.x, HOME.x + 100]:
		got += "cae en x=%d; " % drop_x
	if not "39lo" in sounds or waves < 3 or boss.sparks.is_empty():
		got += "sin explosión: ondas=%d chispas=%d" % [waves, boss.sparks.size()]
	_close(scene)
	return true if got == "" else got


func test_contacto_golpe_dano_y_chispas() -> Variant:
	var scene := _open()
	if scene == null:
		return "no carga"
	var level: Level = scene.level
	var boss := _fighting(level)
	boss.emerged = true
	var p: Player = level.players[0]
	p.set_pixel_position(HOME.x, HOME.y - 40)
	p.grounded = false
	p.rolling = true
	p.ysp = 0x400
	p.xsp = 0
	boss._step_contacts(level)
	var got := ""
	if boss.hits_left != 5 or boss.invuln != 40 or p.ysp != -0x600 or p.hurt:
		got += "golpe: %d %d ysp=%d; " % [boss.hits_left, boss.invuln, p.ysp]
	boss._step_contacts(level)
	if boss.hits_left != 5:
		got += "golpea durante la invulnerabilidad; "
	p.rolling = false
	p.rings = 5
	boss._step_contacts(level)
	if not p.hurt:
		got += "el cuerpo no daña; "
	p.hurt = false
	p.invulnerable_time = 0
	p.rings = 5
	p.set_pixel_position(HOME.x - 300, 4700)
	boss.sparks = [{"kind": "wave", "x": p.pixel_x(), "y": p.pixel_y(), "age": 0}]
	boss._step_contacts(level)
	if not p.hurt:
		got += "la onda no daña"
	_close(scene)
	return true if got == "" else got


## Los brazos y las chispas no están en el layout: van por handle, en visible_parts
## (effect_mirrors solo lee las animaciones de Final Fall).
func test_dibuja_brazos_por_handle() -> Variant:
	var scene := _open()
	if scene == null:
		return "no carga"
	var level: Level = scene.level
	var boss := _boss(level)
	boss.arena.entry_started = true
	var handles: Array = []
	for part: Dictionary in boss.visible_parts():
		if part.has("handle"):
			handles.append(part["handle"])
	var mirrors: Array = boss.effect_mirrors()
	_close(scene)
	return true if handles == [1585, 1640, 1572, 1689, 1614, 1619] and mirrors.is_empty() \
			else "bolas y brazos %s, espejos %d" % [handles, mirrors.size()]


func test_derrota_restos_y_reaparicion() -> Variant:
	var scene := _open()
	if scene == null:
		return "no carga"
	var level: Level = scene.level
	var boss := _fighting(level)
	var music: Array = []
	boss.music_requested.connect(func(a: String, s: String, _v: int) -> void: music.append([a, s]))
	boss.step(level)
	boss.hits_left = 0
	var got := ""
	for q in range(1, 121):
		boss.step(level)
		if q == 79 and boss.flash_on or q == 80 and not boss.flash_on:
			got += "destello en Q=%d; " % q
		if q == 119 and boss.wrecked:
			got += "restos antes de tiempo; "
	if not boss.wrecked or boss.flash_on or boss.chunks.size() != 6 or not boss.is_defeated():
		got += "fin: restos=%d; " % boss.chunks.size()
	if boss.arena.fight_on or not boss.arena.returning or not boss.arena.consumed:
		got += "la arena no se suelta; "
	if not ["stop", "Fang Boss 2"] in music:
		got += "no corta la música; "
	# Pelea terminada: reaparecer no la repite.
	boss.on_player_respawn(level.players[0], level)
	if boss.hits_left != 0:
		got += "repite la pelea ganada; "
	boss.arena.consumed = false
	boss.arena.returning = false
	boss.on_player_respawn(level.players[0], level)
	if boss.hits_left != 6 or boss.defeat_ticks != 0 or boss.y != HOME.y or boss.wrecked \
			or boss.emerged or not boss.chunks.is_empty() or boss.claws[1].x != CLAW_R.x:
		got += "no reinicia: %d %d %d" % [boss.hits_left, boss.defeat_ticks, boss.y]
	_close(scene)
	return true if got == "" else got
