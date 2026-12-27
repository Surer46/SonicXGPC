extends RefCounted
## A270 (decisiones de Zuy): cámara de jefe fija en vertical, jefes sin daño mientras
## se presentan (A439: los ataques rebotan sin quitar vida) y jefe final que dispara
## aunque se salte sin parar.

const C := preload("res://engine/physics_constants.gd")
const H := preload("res://engine/tests/helpers.gd")
const LEVEL_SCENE :=preload("res://engine/simulation/level/level.tscn")
const BOSS := preload("res://levels/final_fall/act_2/boss/act2_boss.gd")
const WATER := "res://assets/water/water.json"
const ACTS := [
	["res://assets/final_fall/collision/act1.json", "res://assets/final_fall/layout/act1.json", 9],
	["res://assets/final_fall/collision/act2.json", "res://assets/final_fall/layout/act2.json", 10],
]
const SCREENS: Array[Vector2i] = [Vector2i(320, 224), Vector2i(427, 240)]
## Suelo del mapa de laboratorio y Sonic de pie sobre él.
const FLOOR_Y := 800
const STAND_Y := 780
## Ticks que se sigue mirando la vista después de llegar.
const HOLD_TICKS := 200


## Acto real con Sonic caminando desde antes del disparador min, saltando o no.
## Devuelve {error, views (Y dibujada tick a tick desde min), stand}.
static func _walk_in(act: Array, screen: Vector2i, jumping: bool) -> Dictionary:
	var lv: Level = LEVEL_SCENE.instantiate()
	lv.screen_size_override = screen
	if act[2] == C.FRAME_FINAL_FALL_1:
		H.apply_ff_zone(lv, 1)
	lv.load_level(act[0], WATER, act[2], Vector2i.ZERO, act[1])
	var stand := lv.act_end.arena_stand_y(lv)
	var min_x := lv.act_end.boss_min_x
	var inp := ReplayInput.new()
	var p := lv.add_player(inp, min_x - 120, stand)
	p.grounded = true
	lv.camera.set_target(p)
	lv.camera.reset_to_target()
	var views: Array = []
	var airborne := 0
	var early := false
	for i in 600:
		p.invulnerable_time = 100
		p.rings = 20
		var right := p.pixel_x() < min_x + 30
		inp.add(InputState.make(false, right, false, false, jumping and p.grounded, jumping), 1)
		lv.tick()
		early = early or (i == 0 and lv.act_end.boss_min_active)
		if lv.act_end.boss_min_active:
			views.append(lv.camera.view_y())
			if not p.grounded:
				airborne += 1
		if views.size() > HOLD_TICKS:
			break
	var error := ""
	if early or views.size() <= HOLD_TICKS:
		error = "no cruzó min caminando (%d ticks)" % views.size()
	elif jumping and airborne < 50:
		error = "no saltó (%d ticks en el aire)" % airborne
	lv.free()
	return {"error": error, "views": views, "stand": stand}


## Vista quieta: monótona hasta llegar y después sin moverse ni un píxel; la misma Y
## final entrando de pie y saltando, la de Sonic de pie con B al máximo.
func test_vista_fija_en_los_dos_actos() -> Variant:
	for act: Array in ACTS:
		for screen: Vector2i in SCREENS:
			for jumping: bool in [false, true]:
				var r := _walk_in(act, screen, jumping)
				var name := "frame %d %s saltando=%s" % [act[2], screen, jumping]
				if r["error"] != "":
					return "%s: %s" % [name, r["error"]]
				var goal: int = r["stand"] - (screen.y / 2 - C.CAMERA_Y_BIAS_OFFSET) \
					- C.BOSS_CAM_B_MAX / C.BOSS_CAM_Y_DIVISOR
				var views: Array = r["views"]
				var arrived := views.find(goal)
				if arrived < 0:
					return "%s: no llegó a %d (última %d)" % [name, goal, views[-1]]
				for i in range(1, views.size()):
					var step: int = views[i] - views[i - 1]
					if i > arrived and step != 0:
						return "%s: se movió tras llegar (tick %d)" % [name, i]
					if absi(step) > C.BOSS_CAM_VIEW_SPEED \
							or (i <= arrived and signi(step) * signi(goal - views[0]) < 0):
						return "%s: salto o retroceso %d en el tick %d" % [name, step, i]
	return true


static func _lab(frame := 9) -> Level:
	var lv: Level = H.BossLevel.new()
	lv.screen_size_override = Vector2i(320, 224)
	var m := LevelCollisionMap.create(128, 64)
	m.fill_rect(0, FLOOR_Y / 16, 128, 14, m.add_tile(TileCollision.make_full()))
	lv.load_map(m, null, frame)
	lv.set_objects([], [], [], [], [], [], [])
	lv.act_end = ActEnd.create(frame)
	lv.act_end.set_boss_camera(500, 700)
	return lv


static func _air(p: Player, x: int, y: int) -> void:
	p.set_pixel_position(x, y)
	p.grounded = false
	p.rolling = true
	p.hurt = false
	p.invulnerable_time = 0
	p.rings = 20
	p.xsp = 0
	p.ysp = 0x200


## La arena es la superficie más baja de la columna, aunque haya techo encima.
func test_suelo_de_arena_bajo_un_techo() -> Variant:
	var lv := _lab()
	lv.collision_map.fill_rect(0, 10, 128, 4, 0)
	var stand := lv.act_end.arena_stand_y(lv)
	lv.free()
	var want := FLOOR_Y - 1 - C.SONIC_HEIGHT_RADIUS
	return true if stand == want else "de pie en %d (esperada %d)" % [stand, want]


## Acto 2: con la cápsula lista la vista vuelve a seguir al jugador y B baja.
func test_capsula_lista_libera_la_vertical() -> Variant:
	var lv := _lab(10)
	var p := lv.add_player(ReplayInput.new(), 760, STAND_Y)
	p.grounded = true
	for i in 200:
		lv.tick()
	var held := lv.camera.min_y == lv.camera.max_y
	lv.act_end.capsule_ready = 1
	var before := lv.camera.cam_y
	for i in 30:
		_air(p, 760, 300)
		lv.tick()
	var got := [held, lv.camera.max_y > lv.camera.min_y, lv.camera.cam_y < before,
		lv.act_end.boss_b]
	lv.free()
	return true if got == [true, true, true, 0] else "fija, libre, sube, B: %s" % [got]


## La pelea no espera a que Sonic pise el suelo: ni la petición de ActEnd, ni Eggman,
## ni el jefe final.
func test_la_pelea_empieza_en_el_aire() -> Variant:
	var lv := _lab()
	var p := lv.add_player(ReplayInput.new(), 760, 600)
	lv.eggman = EggmanBoss.create(84, "Active 64", 900, 591)
	var fights := []
	lv.act_end.boss_fight_requested.connect(func() -> void: fights.append(1))
	for i in 120:
		_air(p, 760, 600)
		lv.tick()
	var boss: FinalFallAct2Boss = BOSS.create(243, "Active 64", 13711, 1313)
	lv.act_end.boss_min_active = true
	for i in 70:
		_air(p, 760, 600)
		boss.step(lv)
	var got := [fights.size(), lv.eggman.started, boss.started]
	lv.free()
	return true if got == [1, true, true] else "petición, Eggman, final: %s" % [got]


## Eggman: pisotones, Super y cañones no quitan vida ni hieren hasta fight_on (A439);
## después sí.
func test_eggman_inmune_al_presentarse() -> Variant:
	var lv := _lab()
	var p := lv.add_player(ReplayInput.new(), 760, STAND_Y)
	lv.eggman = EggmanBoss.create(84, "Active 64", 900, 591)
	var e: EggmanBoss = lv.eggman
	var ticks := 0
	var presented := 0
	var error := ""
	while not e.fight_on and ticks < 600 and error == "":
		var mode := ticks % 3
		var at := Vector2i(760, STAND_Y)
		if e.started:
			presented += 1
			var body := e.body_rect()
			at = Vector2i(e.x, body.position.y - p.height_radius)
			if mode == 2:
				at = Vector2i(e.cannon_r.x, e.cannon_r.y + 20)
		p.set_meta("super", mode == 1)
		p.invincible = mode == 1
		_air(p, at.x, at.y)
		lv.tick()
		ticks += 1
		# El tick en que empieza la pelea ya cuenta.
		if not e.fight_on and (e.hits_left != C.EGGMAN_HITS or e.invuln != 0 or p.hurt):
			error = "tick %d modo %d: golpes=%d invuln=%d herido=%s" % [
				ticks, mode, e.hits_left, e.invuln, p.hurt]
	p.set_meta("super", false)
	p.invincible = false
	e.invuln = 0
	var before := e.hits_left
	_air(p, e.x, e.body_rect().position.y - p.height_radius)
	lv.tick()
	var after := e.hits_left
	var fighting := e.fight_on
	lv.free()
	if error != "":
		return error
	if presented < 100 or not fighting:
		return "presentación de %d ticks, pelea=%s" % [presented, fighting]
	return true if after == before - 1 else "en pelea: golpes %d -> %d" % [before, after]


## cam_y: la vista de la arena (el jefe nace en y = 1313).
static func _final_boss(lv: Level, cam_y: int) -> FinalFallAct2Boss:
	var boss: FinalFallAct2Boss = BOSS.create(243, "Active 64", 13711, 1313)
	lv.camera.cam_x = 13676
	lv.camera.cam_y = cam_y
	lv.act_end.boss_min_active = true
	lv.act_end.boss_b = 1
	return boss


## Jefe final: sin pérdida de vida ni daño de cañón hasta que acaba la primera pasada
## (A439: los ataques rebotan).
func test_jefe_final_inmune_al_presentarse() -> Variant:
	var lv := _lab(10)
	var p := lv.add_player(ReplayInput.new(), 100, STAND_Y)
	var boss := _final_boss(lv, 1150)
	for i in 64:
		boss.step(lv)
	boss.meteor_wait = 100000
	var error := ""
	var ticks := 0
	while not boss.armed and ticks < 1000 and error == "":
		var mode := ticks % 3
		var at := Vector2i(boss.x, boss.y - p.height_radius)
		if mode == 2:
			at = boss.cannon_rect().get_center()
		p.set_meta("super", mode == 1)
		p.invincible = mode == 1
		_air(p, at.x, at.y)
		boss.step(lv)
		ticks += 1
		# El tick que arma al jefe ya cuenta.
		if not boss.armed and (boss.hits_left != C.FF2_BOSS_HITS or boss.invuln != 0 or p.hurt):
			error = "tick %d modo %d: golpes=%d invuln=%d herido=%s" % [
				ticks, mode, boss.hits_left, boss.invuln, p.hurt]
	var armed := boss.armed
	p.set_meta("super", false)
	p.invincible = false
	boss.invuln = 0
	# El tick que arma sortea la entrada siguiente: recolocarse antes de atacar.
	_air(p, 100, STAND_Y)
	boss.step(lv)
	var before := boss.hits_left
	_air(p, boss.x, boss.y - p.height_radius)
	boss.step(lv)
	var after := boss.hits_left
	lv.free()
	if error != "":
		return error
	if not armed or ticks < 100:
		return "armado=%s en %d ticks" % [armed, ticks]
	return true if after == before - 1 else "armado: golpes %d -> %d" % [before, after]


## Fang: ni golpes ni daño por contacto antes de fight_on.
func test_fang_inmune_antes_de_la_pelea() -> Variant:
	var got: Array = []
	for fighting: bool in [false, true]:
		for mode: String in ["bola", "invencible", "de pie"]:
			var lv := _lab()
			var p := lv.add_player(ReplayInput.new(), 400, STAND_Y)
			var f := FangBoss.create(1, "Active 8", 400, STAND_Y)
			f.fight_on = fighting
			var at := f.body_rect().get_center()
			_air(p, at.x, f.body_rect().position.y - p.height_radius + 4)
			p.rolling = mode != "de pie"
			p.invincible = mode == "invencible"
			f._step_contacts(lv)
			got.append([f.hits_left < C.FANG_HITS, p.hurt, p.ysp != 0x200])
			lv.free()
	var none := [false, false, false]
	if got.slice(0, 3) != [none, none, none]:
		return "antes de la pelea: %s" % [got.slice(0, 3)]
	if not (got[3][0] and got[4][0] and got[5][1]):
		return "en la pelea: %s" % [got.slice(3)]
	return true


## Fang fija X e Y al empezar la pelea: saltar no mueve la vista.
func test_fang_vista_quieta_en_la_pelea() -> Variant:
	var lv := _lab()
	var p := lv.add_player(ReplayInput.new(), 300, STAND_Y)
	lv.camera.set_target(p)
	lv.camera.reset_to_target()
	var f := FangBoss.create(1, "Active 8", 400, STAND_Y)
	f.entry_started = true
	f.fight_on = true
	f._step_camera(lv)
	var view := lv.camera.view_y()
	for i in 40:
		_air(p, 300, 400)
		f._step_camera(lv)
		lv.camera.tick()
	var got := lv.camera.view_y()
	lv.free()
	return true if got == view else "la vista de Fang se movió: %d -> %d" % [view, got]


## Jefe final con Sonic siempre en el aire y lejos del sensor: un disparo por pasada.
func test_jefe_final_dispara_en_cada_pasada_saltando() -> Variant:
	var lv := _lab(10)
	var p := lv.add_player(ReplayInput.new(), 100, 400)
	# Vista con el suelo del mapa abajo, como la fija la cámara de la arena.
	var boss := _final_boss(lv, FLOOR_Y - 224)
	var charges: Array = []
	boss.sound_requested.connect(func(n: String) -> void:
		if n == C.FF2_BOSS_SOUND_CHARGE:
			charges.append(1))
	var passes: Array = []
	var seen := 0
	var was_armed := false
	for i in 6000:
		_air(p, 100, 400 + i % 100)
		boss.meteor_wait = 100000
		var relocating := boss.relocate
		boss.step(lv)
		# Una pasada acaba cuando se sortea la siguiente (relocate pasa a true).
		if boss.relocate and not relocating:
			if was_armed:
				passes.append(charges.size() - seen)
			seen = charges.size()
			was_armed = boss.armed
	lv.free()
	if passes.size() < 5:
		return "solo %d pasadas" % passes.size()
	for n: int in passes:
		if n != 1:
			return "cargas por pasada: %s" % [passes]
	return true
