extends RefCounted
## A432: Peak Panic — velocidades de olas/balas de Fang y restos bossmash 9 y 10.

const C := preload("res://engine/physics_constants.gd")
const FANG_ARENA := preload("res://levels/peak_panic/act_1/boss/fang_arena.gd")
const FANG_VEHICLE := preload("res://levels/peak_panic/act_2/boss/fang_vehicle.gd")
const ACT_1 := "res://levels/peak_panic/act_1/peak_panic_1.tscn"
const ACT_2 := "res://levels/peak_panic/act_2/peak_panic_2.tscn"
const VIEW := Vector2i(427, 240)
const HOME_2 := Vector2i(21114, 4826)


static func _open(scene_path: String, character: String) -> Node2D:
	var prev := MenuRoutes.launched_character_id
	MenuRoutes.launched_character_id = character
	var scene: Node2D = (load(scene_path) as PackedScene).instantiate()
	var ok: bool = scene.setup(VIEW, false, InputSource.new())
	MenuRoutes.launched_character_id = prev
	if ok:
		return scene
	scene.free()
	AudioCatalog.set_zone("")
	return null


static func _close(scene: Node2D) -> void:
	scene.free()
	AudioCatalog.set_zone("")


static func _boss_by_script(lv: Level, script: GDScript) -> BossActor:
	for b: BossActor in lv.bosses:
		if b.get_script() == script:
			return b
	return null


static func _fighting_act2(lv: Level) -> BossActor:
	var boss := _boss_by_script(lv, FANG_VEHICLE)
	lv.camera.lock_x(HOME_2.x - VIEW.x / 2)
	lv.camera.lock_y(4600)
	boss.arena.entry_started = true
	boss.arena.stop_reached = true
	boss.arena.fight_on = true
	boss.arena.lead = lv.players[0]
	return boss


## A1 #167 / #170 / #171: leftattack / rightattack con velocidad Ball 30 (30/8 = 3,75 px/tick).
func test_ola_fang_acto1_avanza_segun_constante() -> Variant:
	if C.FANG_ARENA_WAVE_SPEED != 0x3c0:
		return "FANG_ARENA_WAVE_SPEED=%d (esp 960 = 30/8 px/tick)" % C.FANG_ARENA_WAVE_SPEED
	var scene := _open(ACT_1, "knuckles")
	if scene == null:
		return "no cargó peak_panic_1.tscn"
	var lv: Level = scene.level
	var p: Player = scene.player
	var fang := _boss_by_script(lv, FANG_ARENA) as FangBoss
	var start: Rect2i = lv.triggers.rect_of(C.FANG_TRIGGER_START)
	p.set_pixel_position(start.position.x + 2, start.end.y - 24)
	p.grounded = true
	p.gsp = 0x200
	for _i in 300:
		lv.tick()
		if fang.fight_on:
			break
	if not fang.fight_on:
		_close(scene)
		return "Acto 1 no entró en fight_on"
	p.set_pixel_position(start.position.x + 2, start.end.y - 24)
	fang.set("bomb_delay", 1)
	fang.set("bomb_timer", 1)
	lv.tick()
	var bombs: Array = fang.get("bombs")
	if bombs.is_empty():
		_close(scene)
		return "no soltó bomba"
	bombs[0]["grounded"] = true
	bombs[0]["fuse"] = C.FANG_ARENA_BOMB_FUSE - 1
	lv.tick()
	var waves: Array = fang.get("waves")
	if waves.size() != 2:
		var msg := "waves=%d al detonar (esp 2)" % waves.size()
		_close(scene)
		return msg
	var r0: int = waves[0]["x"]
	var l0: int = waves[1]["x"]
	for _i in 4:
		lv.tick()
	var r4: int = waves[0]["x"]
	var l4: int = waves[1]["x"]
	_close(scene)
	var want_dx := (4 * C.FANG_ARENA_WAVE_SPEED) >> C.SUBPIXEL_SHIFT
	if r4 - r0 != want_dx or l0 - l4 != want_dx:
		return "delta 4 ticks: der=%d izq=%d (esp %d)" % [r4 - r0, l0 - l4, want_dx]
	return true


## A2 #185 / #194 / #201 / #202: crab bullet con velocidad Ball 60 (60/8 = 7,5 px/tick).
func test_bala_fang_acto2_sube_y_baja_segun_constante() -> Variant:
	if C.PP_FANG2_SHOT_SPEED != 0x780:
		return "PP_FANG2_SHOT_SPEED=%d (esp 1920 = 60/8 px/tick)" % C.PP_FANG2_SHOT_SPEED
	var scene := _open(ACT_2, "knuckles")
	if scene == null:
		return "no cargó peak_panic_2.tscn"
	var lv: Level = scene.level
	var boss := _fighting_act2(lv)
	var up_dy := 0
	var down_dy := 0
	var saw_up := false
	var saw_down := false
	for _t in 1500:
		boss.step(lv)
		if boss.shots.is_empty():
			continue
		var s: Dictionary = boss.shots[0]
		if not saw_up and not s["falling"]:
			var y0: int = s["y"]
			boss.step(lv)
			boss.step(lv)
			if not boss.shots.is_empty() and not boss.shots[0]["falling"]:
				up_dy = y0 - int(boss.shots[0]["y"])
				saw_up = true
		elif not saw_down and s["falling"]:
			var y1: int = s["y"]
			boss.step(lv)
			boss.step(lv)
			if not boss.shots.is_empty() and boss.shots[0]["falling"]:
				down_dy = int(boss.shots[0]["y"]) - y1
				saw_down = true
				break
	_close(scene)
	var want_dy := (2 * C.PP_FANG2_SHOT_SPEED) >> C.SUBPIXEL_SHIFT
	if not saw_up or not saw_down or up_dy != want_dy or down_dy != want_dy:
		return "bala 2 ticks: up=%s(%d) down=%s(%d) esp=%d" % [
			saw_up, up_dy, saw_down, down_dy, want_dy]
	return true


## A2 #228 y #269: 6 restos iniciales y los 2 'bossmash 7' se parten en 'bossmash 9' y '10'.
func test_restos_bossmash_9_y_10_al_vencer_a_fang_acto2() -> Variant:
	var scene := _open(ACT_2, "knuckles")
	if scene == null:
		return "no cargó peak_panic_2.tscn"
	var lv: Level = scene.level
	var boss := _fighting_act2(lv)
	var sounds: Array[String] = []
	var effects: Array[String] = []
	boss.sound_requested.connect(func(s: String) -> void: sounds.append(s))
	boss.effect_requested.connect(func(n: String, _p: Vector2i) -> void: effects.append(n))
	boss.step(lv)
	boss.hits_left = 0
	for _q in 120:
		boss.step(lv)
	var initial_count: int = boss.chunks.size()
	sounds.clear()
	effects.clear()
	var seen_9 := {}
	var seen_10 := {}
	var max_chunks := initial_count
	var saw_visible_9 := false
	var saw_visible_10 := false
	var saw_split_shake := false
	for _t in 240:
		boss.step(lv)
		max_chunks = maxi(max_chunks, boss.chunks.size())
		for d: Dictionary in boss.chunks:
			var h: int = d["handle"]
			if h == 1612:
				seen_9[int(d["n"])] = true
			elif h == 1616:
				seen_10[int(d["n"])] = true
		if not saw_visible_9 or not saw_visible_10:
			for part: Dictionary in boss.visible_parts():
				var ph: int = int(part.get("handle", 0))
				if ph == 1612:
					saw_visible_9 = true
				elif ph == 1616:
					saw_visible_10 = true
		if boss.shake_ticks == C.PP_FANG2_CHUNK_SPLIT_SHAKE - 1:
			saw_split_shake = true
		if seen_9.size() == 2 and seen_10.size() == 2:
			break
	var boom_count := sounds.count(C.PP_FANG2_SOUND_BOOM)
	var exp_count := effects.count("Effects_Explosion01")
	_close(scene)
	if initial_count != 6:
		return "restos iniciales=%d (esp 6)" % initial_count
	if seen_9.size() != 2 or seen_10.size() != 2:
		return "bossmash 9=%d, bossmash 10=%d (esp 2 y 2; max_chunks=%d)" % [
			seen_9.size(), seen_10.size(), max_chunks]
	if boom_count != 2 or exp_count != 2 or not saw_split_shake:
		return "efectos split: 39lo=%d exp=%d shake=%s" % [boom_count, exp_count, saw_split_shake]
	if not saw_visible_9 or not saw_visible_10:
		return "visible_parts: 9=%s 10=%s" % [saw_visible_9, saw_visible_10]
	return true
