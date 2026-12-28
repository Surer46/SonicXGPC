extends RefCounted
## A503: explosiones de la bomba de Metal Sonic (Acto 2) y transparencia inicial
## de la estela de nieve de las bombas de Fang (Acto 1).

const C := preload("res://engine/physics_constants.gd")
const PEAK_PANIC := preload("res://levels/peak_panic/common/peak_panic_rules.gd")
const BG := preload("res://levels/peak_panic/common/peak_panic_background.gd")
const METAL := preload("res://levels/peak_panic/act_2/boss/metal_sonic.gd")
const FANG_ARENA := preload("res://levels/peak_panic/act_1/boss/fang_arena.gd")
const WATER := "res://assets/water/water.json"
const ACT_1 := "res://levels/peak_panic/act_1/peak_panic_1.tscn"
const VIEW := Vector2i(428, 240)


static func _level_act2(seed_val: int) -> Level:
	var lv := Level.new()
	var rules := PEAK_PANIC.new(2)
	lv.zone = rules
	lv.load_level(rules.collision_path(), WATER, BG.FRAME_ACT_2, rules.start_position, rules.layout_path())
	lv.camera.resize(VIEW)
	lv.rng_seed = seed_val
	return lv


static func _find_metal(lv: Level) -> BossActor:
	for b: BossActor in lv.bosses:
		if b.get_script() == METAL:
			return b
	return null


static func _solid_spot(lv: Level) -> Vector2i:
	var start := Vector2i(lv.camera.cam_x + VIEW.x / 2, lv.camera.view_y() + 80)
	for dy in 140:
		var y := start.y + dy
		if lv.collision_map.is_solid_at(start.x, y + C.METAL_BOMB_FOOT):
			return Vector2i(start.x, y)
	return Vector2i(start.x, lv.camera.view_y() + 180)


static func _detonate_at(lv: Level, metal: BossActor, at: Vector2i) -> void:
	metal.bomb = {"dropped": true, "rel_x": at.x - lv.camera.cam_x,
		"rel_y": at.y - lv.camera.view_y(), "x": at.x, "y": at.y,
		"vy_5": 0, "spin_5": 0, "angle_5": 0, "angle": 0}
	var view := Rect2i(Vector2i(lv.camera.cam_x, lv.camera.view_y()), lv.camera.screen_size())
	metal._explode(lv, view)


## #126: 1 Effects_Explosion01 en el centro de la bomba y 5 bossmash 11 en (0, 20),
## con animación Random(3) y giro de 3 grados/tick desde ángulo al azar (#252/#256).
func test_impacto_bomba_metal_pide_explosion_y_restos_con_giro() -> Variant:
	var lv := _level_act2(42)
	var metal := _find_metal(lv)
	if metal == null:
		lv.free()
		return "no sale Metal Sonic"
	var events: Array = []
	metal.effect_requested.connect(func(n: String, p: Vector2i) -> void: events.append([n, p]))
	var at := Vector2i(lv.camera.cam_x + 200, lv.camera.view_y() + 120)
	_detonate_at(lv, metal, at)
	var big_count := 0
	var big_pos := Vector2i.ZERO
	for ev: Array in events:
		if ev[0] == "Effects_Explosion01":
			big_count += 1
			big_pos = ev[1]
	var debris: Array = metal.debris
	var bad: Array[String] = []
	if big_count != 1 or big_pos != at:
		bad.append("impacto big=%d pos=%s esp=%s" % [big_count, str(big_pos), str(at)])
	if debris.size() != C.METAL_DEBRIS_COUNT:
		bad.append("restos=%d esp=%d" % [debris.size(), C.METAL_DEBRIS_COUNT])
	var angles0: Array[int] = []
	var anims: Array[int] = []
	for d: Dictionary in debris:
		if int(d["y"]) != at.y + C.METAL_DEBRIS_SPAWN_DY:
			bad.append("resto y=%d esp=%d" % [d["y"], at.y + C.METAL_DEBRIS_SPAWN_DY])
		var a := int(d["anim"])
		if a < 0 or a >= C.METAL_DEBRIS_ANIMS:
			bad.append("anim fuera de rango: %d" % a)
		anims.append(a)
		angles0.append(int(d["angle"]))
	var view := Rect2i(Vector2i(lv.camera.cam_x, lv.camera.view_y()), lv.camera.screen_size())
	metal._step_debris(lv, view)
	for i in debris.size():
		var want_angle := (angles0[i] + C.METAL_DEBRIS_SPIN) % C.METAL_DEBRIS_ANGLE_MOD
		if int(debris[i]["angle"]) != want_angle:
			bad.append("resto %d angulo=%d esp=%d" % [i, debris[i]["angle"], want_angle])
	var mirror_debris := metal.effect_mirrors().filter(
		func(m: Dictionary) -> bool: return m["handle"] == C.METAL_DEBRIS_HANDLE)
	if mirror_debris.size() != debris.size():
		bad.append("mirror_debris=%d" % mirror_debris.size())
	else:
		for i in mirror_debris.size():
			var m: Dictionary = mirror_debris[i]
			if not m.has("anim") or not m.has("angle"):
				bad.append("mirror %d sin anim/angle" % i)
			elif int(m["anim"]) != anims[i] or int(m["angle"]) != int(debris[i]["angle"]):
				bad.append("mirror %d distinto de resto" % i)
	lv.free()
	return true if bad.is_empty() else "; ".join(bad)


## #129 (cada 9 ticks) y #130-#134 (cada 4 ticks, 4 crabexplode 2 repartidas en +-20 px).
func test_explosiones_de_restos_cadencia_y_margen() -> Variant:
	var lv := _level_act2(7)
	var metal := _find_metal(lv)
	if metal == null:
		lv.free()
		return "no sale Metal Sonic"
	var view := Rect2i(Vector2i(lv.camera.cam_x, lv.camera.view_y()), lv.camera.screen_size())
	var d0 := {"x": view.position.x + 80, "y": view.position.y + 80, "y_5": (view.position.y + 80) * 5,
		"vx": 0, "vy_5": 0, "anim": 0, "angle": 0}
	var d1 := {"x": view.position.x + 300, "y": view.position.y + 100, "y_5": (view.position.y + 100) * 5,
		"vx": 0, "vy_5": 0, "anim": 1, "angle": 10}
	var d_out := {"x": view.end.x + 40, "y": view.position.y + 80, "y_5": (view.position.y + 80) * 5,
		"vx": 0, "vy_5": 0, "anim": 2, "angle": 20}
	metal.debris.assign([d0, d1, d_out])
	var log: Array = []
	metal.effect_requested.connect(func(n: String, p: Vector2i) -> void: log.append([n, p]))
	var bad: Array[String] = []
	for t in range(1, 19):
		log.clear()
		metal._step_debris(lv, view)
		var bigs := log.filter(func(e: Array) -> bool: return e[0] == "Effects_Explosion01_no_debris")
		var smalls := log.filter(func(e: Array) -> bool: return e[0] == "crabexplode 2")
		var exp_big := 2 if t % C.METAL_DEBRIS_BIG_TICKS == 0 else 0
		var exp_small := C.METAL_DEBRIS_SMALL_COUNT if t % C.METAL_DEBRIS_SMALL_TICKS == 0 else 0
		if bigs.size() != exp_big:
			bad.append("t=%d bigs=%d esp=%d" % [t, bigs.size(), exp_big])
		elif exp_big == 2:
			if bigs[0][1] != Vector2i(d0["x"], d0["y"]) or bigs[1][1] != Vector2i(d1["x"], d1["y"]):
				bad.append("t=%d pos bigs=%s" % [t, str(bigs)])
		if smalls.size() != exp_small:
			bad.append("t=%d smalls=%d esp=%d" % [t, smalls.size(), exp_small])
		elif exp_small == 4:
			var vis := [d0, d1]
			for i in 4:
				var ref: Dictionary = vis[i % vis.size()]
				var p: Vector2i = smalls[i][1]
				var dx := p.x - int(ref["x"])
				var dy := p.y - int(ref["y"])
				if dx < -20 or dx > 19 or dy < -20 or dy > 19:
					bad.append("t=%d small[%d] fuera de +-20: (%d,%d)" % [t, i, dx, dy])
	lv.free()
	return true if bad.is_empty() else "; ".join(bad)


## Ninguna explosión se pide cuando todos los restos están fuera de pantalla.
func test_restos_fuera_de_pantalla_no_crean_explosiones() -> Variant:
	var lv := _level_act2(99)
	var metal := _find_metal(lv)
	if metal == null:
		lv.free()
		return "no sale Metal Sonic"
	var view := Rect2i(Vector2i(lv.camera.cam_x, lv.camera.view_y()), lv.camera.screen_size())
	metal.debris.assign([
		{"x": view.position.x - 100, "y": view.position.y + 80, "y_5": (view.position.y + 80) * 5,
			"vx": 0, "vy_5": 0, "anim": 0, "angle": 0},
		{"x": view.end.x + 100, "y": view.position.y + 80, "y_5": (view.position.y + 80) * 5,
			"vx": 0, "vy_5": 0, "anim": 1, "angle": 0},
	])
	var count := [0]
	metal.effect_requested.connect(func(_n: String, _p: Vector2i) -> void: count[0] += 1)
	for _t in 20:
		metal._step_debris(lv, view)
	lv.free()
	return true if count[0] == 0 else "pidió %d explosiones fuera de pantalla" % count[0]


static func _record_bomb_run(seed_val: int) -> Array:
	var lv := _level_act2(seed_val)
	var metal := _find_metal(lv)
	var out: Array = []
	metal.effect_requested.connect(func(n: String, p: Vector2i) -> void: out.append([n, p]))
	var view := Rect2i(Vector2i(lv.camera.cam_x, lv.camera.view_y()), lv.camera.screen_size())
	_detonate_at(lv, metal, Vector2i(view.position.x + 200, view.position.y + 120))
	for _t in 30:
		metal._step_debris(lv, view)
	lv.free()
	return out


## Misma semilla -> misma secuencia exacta de efectos; reset_fight limpia todo.
func test_misma_semilla_y_reinicio_limpio() -> Variant:
	var a := _record_bomb_run(12345)
	var b := _record_bomb_run(12345)
	if a != b or a.is_empty():
		return "secuencias distintas o vacías: %d vs %d" % [a.size(), b.size()]
	var lv := _level_act2(12345)
	var metal := _find_metal(lv)
	var view := Rect2i(Vector2i(lv.camera.cam_x, lv.camera.view_y()), lv.camera.screen_size())
	_detonate_at(lv, metal, Vector2i(view.position.x + 200, view.position.y + 120))
	for _t in 5:
		metal._step_debris(lv, view)
	metal.reset_fight()
	var after_reset := [metal.debris.size(), metal.debris_big_ticks, metal.debris_small_ticks,
		metal.bomb.is_empty(), metal.blast.is_empty()]
	var count := [0]
	metal.effect_requested.connect(func(_n: String, _p: Vector2i) -> void: count[0] += 1)
	for _t in 20:
		metal._step_debris(lv, view)
	lv.free()
	if after_reset != [0, 0, 0, true, true] or count[0] != 0:
		return "tras reset_fight: %s emitted=%d" % [str(after_reset), count[0]]
	return true


## Parte 2: la estela de nieve de Fang (Acto 1) empieza en 50 (+4 -> 54/128),
## vive 19 ticks y solo hiere con alpha < 64.
func test_ola_fang_transparencia_vida_y_dano() -> Variant:
	if C.FANG_ARENA_TRAIL_START != 50:
		return "FANG_ARENA_TRAIL_START=%d (esp 50)" % C.FANG_ARENA_TRAIL_START
	var prev := MenuRoutes.launched_character_id
	MenuRoutes.launched_character_id = "knuckles"
	var scene: Node2D = (load(ACT_1) as PackedScene).instantiate()
	var ok: bool = scene.setup(VIEW, false, InputSource.new())
	MenuRoutes.launched_character_id = prev
	if not ok:
		scene.free()
		AudioCatalog.set_zone("")
		return "no cargó peak_panic_1.tscn"
	var lv: Level = scene.level
	var p: Player = scene.player
	var fang: BossActor = null
	for b: BossActor in lv.bosses:
		if b.get_script() == FANG_ARENA:
			fang = b
			break
	fang.hits_left = C.FANG_ARENA_HITS
	fang.waves = [{"x_sub": 1000 << C.SUBPIXEL_SHIFT, "x": 1000, "y": 300, "dir": 1}]
	fang.trails = []
	lv.camera.lock_x(800)
	lv.camera.lock_y(200)
	p.set_pixel_position(500, 300)
	fang._step_waves(lv)
	if fang.trails.size() != 1 or int(fang.trails[0]["alpha"]) != 50:
		var msg := "alpha inicial=%s (esp 50)" % str(fang.trails)
		scene.free()
		AudioCatalog.set_zone("")
		return msg
	var t: Dictionary = fang.trails[0]
	fang.waves = []
	var alive_ticks := 0
	var first_alpha := -1
	var hurt_ticks: Array[int] = []
	for tick in range(1, 25):
		p.hurt = false
		p.invulnerable_time = 0
		p.rings = 10
		p.set_pixel_position(int(t["x"]), int(t["y"]) - 8)
		fang._step_trails(lv)
		if fang.trails.is_empty():
			break
		alive_ticks += 1
		if first_alpha < 0:
			first_alpha = int(fang.trails[0]["alpha"])
		if p.hurt:
			hurt_ticks.append(tick)
	scene.free()
	AudioCatalog.set_zone("")
	if first_alpha != 54 or alive_ticks != 19 or hurt_ticks != [1, 2, 3]:
		return "estela: first_alpha=%d (esp 54) alive=%d (esp 19) hurt_ticks=%s (esp [1, 2, 3])" % [
			first_alpha, alive_ticks, str(hurt_ticks)]
	return true


## Durante toda la bomba con LevelEffects conectado: un solo grupo de
## 3 Explosion 2 (922) + 3 starl 3 (1047), solo del impacto (#126), y muy por
## debajo de los 411 anteriores (con los 5 restos visibles el pico es 65:
## 25x424 + 28x1643 + 3x922 + 3x1047 + 1x1729 + 5x1734).
func test_bomba_metal_tope_efectos_y_un_solo_grupo_de_pedazos() -> Variant:
	var lv := _level_act2(42)
	var metal := _find_metal(lv)
	if metal == null:
		lv.free()
		return "no sale Metal Sonic"
	var fx_node := preload("res://engine/presentation/level/level_effects.gd").new()
	fx_node.setup(lv, func(_o: Object) -> Vector2i: return Vector2i.ZERO, func(_i: int) -> int: return -1)
	var view := Rect2i(Vector2i(lv.camera.cam_x, lv.camera.view_y()), lv.camera.screen_size())
	_detonate_at(lv, metal, Vector2i(view.position.x + 200, view.position.y + 120))
	var max_alive := 0
	var max_debris := 0
	var max_emitters := 0
	for _t in 180:
		metal._step_debris(lv, view)
		fx_node.tick(view, true)
		var alive: Array = fx_node.get_alive()
		max_alive = maxi(max_alive, alive.size())
		var n_debris := 0
		var n_emitters := 0
		for fx: Variant in alive:
			if fx.handle == fx_node.HANDLE_DEBRIS:
				n_debris += 1
			elif fx.handle == fx_node.HANDLE_DEBRIS_EMITTER:
				n_emitters += 1
		max_debris = maxi(max_debris, n_debris)
		max_emitters = maxi(max_emitters, n_emitters)
		if metal.debris.is_empty() and fx_node.count() == 0:
			break
	fx_node.free()
	lv.free()
	var bad: Array[String] = []
	if max_alive > 70:
		bad.append("max_alive=%d (> 70)" % max_alive)
	if max_debris != 3:
		bad.append("max_debris=%d (esp 3)" % max_debris)
	if max_emitters != 3:
		bad.append("max_emitters=%d (esp 3)" % max_emitters)
	return true if bad.is_empty() else "; ".join(bad)
