extends RefCounted
## A573: tramo final de Wood Works 2 contra el original (ascensor de agua y Eggman
## de la cinta), sobre el acto cargado de verdad.

const C := preload("res://engine/physics_constants.gd")
const ACT_2 := "res://levels/wood_works/act_2/wood_works_2.tscn"
const BLADES := preload("res://levels/wood_works/common/objects/blades.gd")
const LIFT := preload("res://levels/wood_works/act_2/objects/lift_chamber.gd")
const BOSS := preload("res://levels/wood_works/act_2/boss/eggman_conveyor.gd")
const VIEW := Vector2i(427, 240)
## boss_camera_min de la arena: la vista del original va de 13161 a 13481.
const ARENA_LEFT := 13161
const ARENA_RIGHT := 13481


static func _open() -> Node2D:
	var previous := MenuRoutes.launched_character_id
	MenuRoutes.launched_character_id = "sonic"
	var scene: Node2D = (load(ACT_2) as PackedScene).instantiate()
	var ok: bool = scene.setup(VIEW, false, InputSource.new())
	MenuRoutes.launched_character_id = previous
	if ok:
		return scene
	scene.free()
	AudioCatalog.set_zone("")
	return null


static func _close(scene: Node2D) -> void:
	scene.free()
	AudioCatalog.set_zone("")


static func _result(errors: Array[String]) -> Variant:
	return true if errors.is_empty() else "; ".join(errors)


static func _expect(errors: Array[String], what: String, got: Variant, want: Variant) -> void:
	if got != want:
		errors.append("%s: %s (se espera %s)" % [what, str(got), str(want)])


static func _find(level: Level, script: Script, object_name: String) -> ZoneObject:
	for o: ZoneObject in level.zone_objects:
		if o.get_script() == script and o.object_name == object_name:
			return o
	return null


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


## Arranca la pelea con el jugador lejos; devuelve el jefe.
static func _start(level: Level) -> BossActor:
	var boss := _boss(level)
	level.act_end.boss_min_active = true
	level.act_end.boss_b = C.BOSS_CAM_B_MAX
	level.players[0].invincible = true
	_place(level.players[0], Vector2i(12800, 1600))
	for i in 200:
		boss.step(level)
		if boss.started:
			break
	return boss


func test_el_polvo_del_ascensor_sube() -> Variant:
	var scene := _open()
	if scene == null:
		return "no carga"
	var level: Level = scene.level
	var lift := _find(level, LIFT, "liftchamber")
	var blade := _find(level, BLADES, "Active 106")
	level.water_level.level_y = lift.y + 100
	blade.x = lift.x
	blade.y = lift.y
	lift.mark_obj_gone(lift.spawn_x)
	for i in 30:
		lift.step(level)
	var errors: Array[String] = []
	_expect(errors, "hay polvo", lift.dust.is_empty(), false)
	for d: Dictionary in lift.dust:
		if int(d["vy8"]) >= 0:
			errors.append("polvo con vy8 %d" % d["vy8"])
			break
	_close(scene)
	return _result(errors)


func test_la_vista_sube_con_el_ascensor_y_vuelve() -> Variant:
	var scene := _open()
	if scene == null:
		return "no carga"
	var level: Level = scene.level
	var lift := _find(level, LIFT, "liftchamber")
	var camera: PixelCamera = level.camera
	_place(level.players[0], Vector2i(10200, 2000))
	var errors: Array[String] = []
	lift.step(level)
	_expect(errors, "sin agua subiendo", camera.object_offset_y, 0)
	level.water_level.set_target(C.LIFT_CHAMBER_WATER_Y)
	level.water_level.target_y = C.LIFT_CHAMBER_WATER_Y
	var base_y := camera.view_y()
	lift.step(level)
	_expect(errors, "primer tick", camera.object_offset_y, 2)
	_expect(errors, "vista", camera.view_y(), base_y - 2)
	for i in 50:
		lift.step(level)
	_expect(errors, "tope", camera.object_offset_y, 60)
	lift.y = C.LIFT_VIEW_TOP_Y + C.LIFT_CHAMBER_HALF_H
	lift.step(level)
	_expect(errors, "bajando", camera.object_offset_y, 58)
	for i in 40:
		lift.step(level)
	_expect(errors, "vuelve", camera.object_offset_y, 0)
	lift.y = lift.spawn_y
	for i in 10:
		lift.step(level)
	_place(level.players[0], Vector2i(C.LIFT_CHAMBER_STOP_X + 1, 700))
	lift.step(level)
	_expect(errors, "pasado el ascensor", camera.object_offset_y, 0)
	_place(level.players[0], Vector2i(10200, 2000))
	for i in 10:
		lift.step(level)
	# Alejarse a la izquierda: no se descarga, sigue subiendo y la vista vuelve.
	_place(level.players[0], Vector2i(200, 2000))
	lift.mark_obj_gone(0)
	_expect(errors, "lejos, sigue cargado", [lift.loaded, camera.object_offset_y], [true, 20])
	level.water_level.level_y = C.LIFT_CHAMBER_WATER_Y
	var ticks := 0
	while lift.y - C.LIFT_CHAMBER_HALF_H > C.LIFT_VIEW_TOP_Y and ticks < 4000:
		lift.step(level)
		lift.mark_obj_gone(0)
		ticks += 1
	for i in 30:
		lift.step(level)
	_expect(errors, "lejos, arriba", camera.object_offset_y, 0)
	# El agua deja de subir a medio camino: la vista vuelve de 2 en 2.
	lift.y = lift.spawn_y
	for i in 10:
		lift.step(level)
	level.water_level.target_y = level.water_level.initial_level_y
	lift.step(level)
	_expect(errors, "agua parada", camera.object_offset_y, 18)
	for i in 10:
		lift.step(level)
	_expect(errors, "agua parada, del todo", camera.object_offset_y, 0)
	level.water_level.target_y = C.LIFT_CHAMBER_WATER_Y
	for i in 10:
		lift.step(level)
	camera.reset_to_target()
	lift.reset_spawn()
	_expect(errors, "al reaparecer", [camera.object_offset_y, lift.get("view_rise")], [0, 0])
	_close(scene)
	return _result(errors)


func test_flotador_oculto_bajando_y_vuelve_en_los_dos_sentidos() -> Variant:
	var scene := _open()
	if scene == null:
		return "no carga"
	var level: Level = scene.level
	var boss := _start(level)
	var errors: Array[String] = []
	var shown := func() -> bool:
		return boss.visible_parts().filter(
			func(part: Dictionary) -> bool: return str(part["key"]) == "belt_egg_float")[0]["shown"]
	_expect(errors, "oculto al empezar", shown.call(), false)
	while boss.descent < C.BELT_EGG_DESCENT - 1:
		boss.step(level)
	_expect(errors, "oculto en D=189", shown.call(), false)
	boss.step(level)
	_expect(errors, "visible al llegar", shown.call(), true)
	# Con radio 40 y ángulo 0, x = A + 40. Casos: cinta, x dibujada y A resultante.
	for c: Array in [
		["derecha, en el borde", 200, ARENA_RIGHT + 80, ARENA_RIGHT + 40],
		["derecha", 200, ARENA_RIGHT + 81, ARENA_LEFT - 120],
		["izquierda, en el borde", -200, ARENA_LEFT - 80, ARENA_LEFT - 120],
		["izquierda", -200, ARENA_LEFT - 81, ARENA_RIGHT + 120],
		["a la derecha con la cinta al revés", -200, ARENA_RIGHT + 90, ARENA_RIGHT + 50],
	]:
		boss.belt_speed = c[1]
		boss.float_a100 = (int(c[2]) - 40) * 100 - int(c[1])
		boss.float_angle100 = 0
		boss._step_float(level)
		_expect(errors, c[0], boss.float_a100, int(c[3]) * 100)
	_close(scene)
	return _result(errors)


func test_la_cinta_frena_y_para_dentro_del_ciclo() -> Variant:
	var scene := _open()
	if scene == null:
		return "no carga"
	var level: Level = scene.level
	var boss := _start(level)
	var errors: Array[String] = []
	# Sin la nave encima y fuera de las condiciones de #2344 / #2345 no frena.
	boss.cycle = 950
	boss.belt_speed = 200
	boss._brake_belt(level)
	_expect(errors, "S=950", boss.belt_speed, 200)
	boss.cycle = 700
	boss.float_a100 = (ARENA_LEFT + 100) * 100
	boss._brake_belt(level)
	_expect(errors, "flotador a la izquierda", boss.belt_speed, 200)
	boss.float_a100 = (ARENA_LEFT + 121) * 100
	boss._brake_belt(level)
	_expect(errors, "frena a la derecha", boss.belt_speed, 195)
	boss.cycle = 1100
	boss.belt_speed = -200
	boss.float_a100 = (ARENA_RIGHT - 181) * 100
	boss._brake_belt(level)
	_expect(errors, "frena a la izquierda", boss.belt_speed, -195)
	boss.cycle = 0
	boss.belt_speed = 0
	boss.reset_fight()
	boss = _start(level)
	var stops := {"derecha": false, "izquierda": false}
	var last := 0
	for i in 3000:
		boss.step(level)
		if boss.belt_speed == 0 and last != 0:
			stops["derecha" if last > 0 else "izquierda"] = true
		last = boss.belt_speed
		if boss.cycle == 0 and i > 1000:
			break
	_expect(errors, "ciclo completo", boss.cycle, 0)
	_expect(errors, "para en los dos sentidos", stops, {"derecha": true, "izquierda": true})
	_close(scene)
	return _result(errors)


func test_polvo_en_abanico_tambien_en_s_950_y_burbujas() -> Variant:
	var scene := _open()
	if scene == null:
		return "no carga"
	var level: Level = scene.level
	var boss := _start(level)
	var errors: Array[String] = []
	boss.descent = C.BELT_EGG_DESCENT
	boss.y = 1830  # apoyado en la cinta
	boss.belt_speed = 0
	for c: Array in [[950, 1], [1100, -1]]:
		boss.cycle = c[0]
		boss.dust.clear()
		for i in 60:
			boss._step_belt_speed(level)
		_expect(errors, "polvo en S=%d" % c[0], boss.dust.size(), 60)
		var up := 0
		for d: Dictionary in boss.dust:
			if int(d["vx8"]) * int(c[1]) < 0 or int(d["vy8"]) > 0:
				errors.append("S=%d: polvo (%d, %d)" % [c[0], d["vx8"], d["vy8"]])
				break
			up += 1 if int(d["vy8"]) < 0 else 0
		_expect(errors, "S=%d hacia arriba" % c[0], up > 0, true)
	var angles := {}
	for i in 8:
		boss._add_bubble(level)
		var b: Dictionary = boss.bubbles.back()
		angles[b["angle"]] = true
		_expect(errors, "x de la burbuja", b["x"],
			floori(b["x0"] + cos(deg_to_rad(b["angle"])) * b["amp"]))
	_expect(errors, "ángulos al azar", angles.size() > 1, true)
	_close(scene)
	return _result(errors)


func test_el_golpe_por_debajo_exige_las_dos_cajas() -> Variant:
	var scene := _open()
	if scene == null:
		return "no carga"
	var level: Level = scene.level
	var boss := _start(level)
	var p: Player = level.players[0]
	var errors: Array[String] = []
	boss._moved_y = 0
	# Quieto: dy 51 toca nave y caja; dy 53 solo la caja de abajo.
	for c: Array in [[53, false], [51, true]]:
		_ready_to_hurt(p)
		_place(p, Vector2i(boss.x, boss.y + int(c[0])))
		boss._step_damage(level)
		_expect(errors, "dy %d" % c[0], p.hurt, c[1])
	# Saltos desde debajo: hieren todos. 8 alturas de medio píxel desde dy 52.
	var speeds: Array = range(-400, -1665, -64)
	speeds.append(-1664)
	for speed: int in speeds:
		for k in 8:
			_ready_to_hurt(p)
			_place(p, Vector2i(boss.x, boss.y + 52))
			p.y_sub += k << (C.SUBPIXEL_SHIFT - 1)
			p.ysp = speed
			while p.ysp < 0 and not p.hurt:
				p.y_sub += p.ysp
				p.ysp += C.GRAVITY
				boss._step_damage(level)
			if not p.hurt:
				errors.append("salto %d desde %d no hiere" % [speed, k])
	_close(scene)
	return _result(errors)


static func _ready_to_hurt(p: Player) -> void:
	p.invincible = false
	p.invulnerable_time = 0
	p.hurt = false
	p.rolling = true
	p.rings = 5
