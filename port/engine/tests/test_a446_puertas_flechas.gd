extends RefCounted
## A446: puertas (`door`, `door 2`) y emisores de flechas (`arrow*`) de Wood Works.
## Comprueba conteo en los dos actos reales, movimiento tick a tick, solidez,
## daño, plataforma Q15, sonidos, vista y reinicio.

const Helpers := preload("res://engine/tests/helpers.gd")
const C := preload("res://engine/physics_constants.gd")
const DOOR_SCRIPT := preload("res://levels/wood_works/common/objects/door.gd")
const ARROW_SCRIPT := preload("res://levels/wood_works/common/objects/arrow_launcher.gd")
const ACT_1 := "res://levels/wood_works/act_1/wood_works_1.tscn"
const ACT_2 := "res://levels/wood_works/act_2/wood_works_2.tscn"
const VIEW := Vector2i(427, 240)


static func _open(path: String, character := "sonic", input: InputSource = null) -> Node2D:
	var previous := MenuRoutes.launched_character_id
	MenuRoutes.launched_character_id = character
	var scene: Node2D = (load(path) as PackedScene).instantiate()
	var ok: bool = scene.setup(VIEW, false, input if input != null else InputSource.new())
	MenuRoutes.launched_character_id = previous
	if ok:
		return scene
	_close(scene)
	return null


static func _close(scene: Node2D) -> void:
	scene.free()
	AudioCatalog.set_zone("")


static func _find_by_id(level: Level, script: Script, obj_id: int) -> ZoneObject:
	for o: ZoneObject in level.zone_objects:
		if o.get_script() == script and o.id == obj_id:
			return o
	return null


static func _count_script(level: Level, script: Script) -> int:
	var n := 0
	for o: ZoneObject in level.zone_objects:
		if o.get_script() == script:
			n += 1
	return n


func test_cuantos_objetos_toma_en_cada_acto() -> Variant:
	var errors := ""
	var expected := [
		[ACT_1, 10, 5, 3, 2],
		[ACT_2, 3, 4, 2, 2],
	]
	for row: Array in expected:
		var path: String = row[0]
		var scene := _open(path)
		if scene == null:
			errors += "%s no carga; " % path.get_file()
			continue
		var lv: Level = scene.level
		var doors := _count_script(lv, DOOR_SCRIPT)
		var launchers := _count_script(lv, ARROW_SCRIPT)
		var right_n := 0
		var left_n := 0
		var paired := 0
		for o: ZoneObject in lv.zone_objects:
			if o.get_script() == ARROW_SCRIPT:
				if o.dir > 0:
					right_n += 1
				else:
					left_n += 1
				if o.mask_id >= 0:
					paired += 1
		if doors != row[1] or launchers != row[2] or right_n != row[3] or left_n != row[4] or paired != launchers:
			errors += "%s: doors=%d launchers=%d (r=%d l=%d paired=%d); " % [
				path.get_file(), doors, launchers, right_n, left_n, paired]
		for e: Dictionary in lv.inert_objects:
			var obj := str(e["object"])
			if obj == "door" or obj == "door 2" or obj.begins_with("arrow"):
				errors += "%s: %s quedó inerte; " % [path.get_file(), obj]
		scene.flush_staged_setup()
		_close(scene)
	return true if errors == "" else errors


func test_door_abre_al_inicio_cierra_tick_a_tick_es_solida_y_reinicia() -> Variant:
	var errors := ""
	var scene := _open(ACT_1)
	if scene == null:
		return "Acto 1 no carga"
	var lv: Level = scene.level
	var p: Player = scene.player
	var door := _find_by_id(lv, DOOR_SCRIPT, 272)
	if door == null:
		_close(scene)
		return "Falta door id 272 en Acto 1"
	var closed_y := 588 + C.VERTICAL_DOOR_HALF_H
	var open_y := closed_y - C.VERTICAL_DOOR_OPEN_OFFSET
	if door.x != 7100 or door.y != open_y or door.closing:
		errors += "estado inicial door: (%d, %d) closing=%s; " % [door.x, door.y, door.closing]
	# Jugador en x + 50, debajo de las puertas abiertas para no chocar con door 273: no debe cerrar.
	p.set_pixel_position(door.x + C.VERTICAL_DOOR_TRIGGER_DX, open_y + 120)
	p.grounded = false
	lv.camera.reset_to_target()
	door.mark_obj_gone(lv.camera.cam_x, lv.camera.screen_size().x)
	door.step(lv)
	if door.closing or door.y != open_y:
		errors += "cerró demasiado pronto en x+50: y=%d; " % door.y
	# Jugador en x + 51: cierra 5 px/tick durante 20 ticks exactos.
	p.set_pixel_position(door.x + C.VERTICAL_DOOR_TRIGGER_DX + 1, open_y + 120)
	for t in range(1, C.VERTICAL_DOOR_CLOSE_TICKS + 1):
		door.step(lv)
		var want_y := open_y + t * C.VERTICAL_DOOR_STEP
		if door.y != want_y:
			errors += "tick %d: y=%d (esperado %d); " % [t, door.y, want_y]
			break
	door.step(lv)
	if door.y != closed_y:
		errors += "se pasó tras 20 ticks: y=%d; " % door.y
	# Solidez lateral: caminar contra la puerta cerrada frena al jugador.
	p.input_source = Helpers.hold(true, false, 30)
	p.set_pixel_position(door.x - C.VERTICAL_DOOR_HALF_W - p.width_radius - 6, door.y)
	p.grounded = true
	p.xsp = 0x200
	p.gsp = 0x200
	for _i in 15:
		lv.tick()
	if p.pixel_x() >= door.x:
		errors += "atravesó la puerta cerrada: px=%d door.x=%d; " % [p.pixel_x(), door.x]
	# Reinicio al reaparecer.
	door.reset_spawn()
	if door.y != open_y or door.closing or door.elapsed != 0:
		errors += "reset_spawn falló: y=%d closing=%s elapsed=%d; " % [
			door.y, door.closing, door.elapsed]
	_close(scene)
	return true if errors == "" else errors


func test_door_two_open_close_y_solidez() -> Variant:
	var errors := ""
	var scene := _open(ACT_2)
	if scene == null:
		return "Acto 2 no carga"
	var lv: Level = scene.level
	var p: Player = scene.player
	var inert := [{"id": 9999, "object": "door 2", "kind": "active", "x": 1000, "y": 500}]
	var claimed := DOOR_SCRIPT.claim(inert, {})
	if claimed.size() != 1 or not inert.is_empty():
		_close(scene)
		return "claim de door 2 falló"
	var d2: ZoneObject = claimed[0]
	d2.loaded = true
	var closed_y := 500 + C.VERTICAL_DOOR_HALF_H
	var open_y := closed_y - C.VERTICAL_DOOR_TWO_OPEN_OFFSET
	if not d2.is_door_two or d2.y != closed_y:
		errors += "inicio door 2: is_two=%s y=%d (esperado %d); " % [d2.is_door_two, d2.y, closed_y]
	d2.open()
	for t in range(1, C.VERTICAL_DOOR_TWO_OPEN_TICKS + 1):
		d2.step(lv)
		var want := closed_y - t * C.VERTICAL_DOOR_STEP
		if d2.y != want:
			errors += "open tick %d: y=%d (esperado %d); " % [t, d2.y, want]
			break
	d2.step(lv)
	if d2.y != open_y:
		errors += "open se pasó: y=%d; " % d2.y
	d2.close()
	for t in range(1, C.VERTICAL_DOOR_TWO_OPEN_TICKS + 1):
		d2.step(lv)
		var want := open_y + t * C.VERTICAL_DOOR_STEP
		if d2.y != want:
			errors += "close tick %d: y=%d (esperado %d); " % [t, d2.y, want]
			break
	d2.step(lv)
	if d2.y != closed_y:
		errors += "close se pasó: y=%d; " % d2.y
	# Solidez cerrada: bloquea al jugador.
	p.set_pixel_position(d2.x - C.VERTICAL_DOOR_HALF_W - p.width_radius + 2, d2.y)
	p.grounded = true
	p.xsp = 0x200
	p.gsp = 0x200
	d2.step(lv)
	if p.xsp != 0 or p.pixel_x() >= d2.x - C.VERTICAL_DOOR_HALF_W:
		errors += "door 2 no fue sólida: px=%d xsp=%d; " % [p.pixel_x(), p.xsp]
	d2.open()
	d2.step(lv)
	d2.reset_spawn()
	if d2.y != closed_y:
		errors += "reset_spawn door 2: y=%d; " % d2.y
	_close(scene)
	return true if errors == "" else errors


func test_flecha_ciclo_aire_agua_dano_plataforma_y_reinicio() -> Variant:
	var errors := ""
	var scene := _open(ACT_1)
	if scene == null:
		return "Acto 1 no carga"
	var lv: Level = scene.level
	var p: Player = scene.player
	var sounds: Array[String] = []
	lv.sound_requested.connect(func(s: String) -> void: sounds.append(s))
	# Emisor derecho 505:(5732, 1209), pared en x ~ 5936.
	var launcher := _find_by_id(lv, ARROW_SCRIPT, 505)
	if launcher == null:
		_close(scene)
		return "Falta arrowrightspawn 505"
	if launcher.counter != C.ARROW_SPAWN_INIT:
		errors += "contador inicial=%d; " % launcher.counter
	# Fuera de rango: el contador no sube.
	p.set_pixel_position(launcher.x + 300, launcher.y)
	lv.camera.reset_to_target()
	launcher.loaded = true
	for _i in 5:
		launcher.step(lv)
	if launcher.counter != C.ARROW_SPAWN_INIT:
		errors += "subió fuera de rango: %d; " % launcher.counter
	# Dentro de rango, por debajo de la trayectoria para no estorbar el vuelo.
	p.set_pixel_position(launcher.x + 120, launcher.y + 80)
	lv.camera.reset_to_target()
	for _i in 100:
		launcher.step(lv)
	if launcher.counter != C.ARROW_SPAWN_PERIOD or not launcher.arrows.is_empty():
		errors += "disparó antes de 101 ticks: counter=%d arrows=%d; " % [
			launcher.counter, launcher.arrows.size()]
	# Tick 101: dispara + primer tick de asomar.
	launcher.step(lv)
	if launcher.arrows.size() != 1 or not (C.ARROW_SOUND_LAUNCH in sounds):
		_close(scene)
		return "no disparó en tick 101: arrows=%d sounds=%s" % [launcher.arrows.size(), str(sounds)]
	var arrow: LevelObject = launcher.arrows[0]
	var x_after_1: int = arrow.hotspot_x()
	if x_after_1 != launcher.x - C.ARROW_SPAWN_OFFSET_X + 1:
		errors += "x tras tick 1=%d (esperado %d); " % [x_after_1, launcher.x - C.ARROW_SPAWN_OFFSET_X + 1]
	# Ticks 2..11: asoma 10 px más (total 11 px) y marca emerged.
	for _i in 10:
		launcher.step(lv)
	if not arrow.emerged or arrow.hotspot_x() != launcher.x - C.ARROW_SPAWN_OFFSET_X + 11:
		errors += "fin asomar: emerged=%s hx=%d; " % [arrow.emerged, arrow.hotspot_x()]
	# Ticks 12..50 (39 ticks más): pausa de aviso (wait_ticks = 40, aún no vuela).
	var x_wait: int = arrow.hotspot_x()
	for _i in 39:
		launcher.step(lv)
	if arrow.flying or arrow.hotspot_x() != x_wait:
		errors += "voló durante pausa: flying=%s hx=%d; " % [arrow.flying, arrow.hotspot_x()]
	# Tick 51: empieza vuelo en aire (+4 px/tick).
	launcher.step(lv)
	if not arrow.flying or arrow.hotspot_x() != x_wait + C.ARROW_SPEED_AIR:
		errors += "velocidad aire: flying=%s dx=%d; " % [arrow.flying, arrow.hotspot_x() - x_wait]
	# Bajo agua: +2 px/tick.
	var saved_water := lv.water_level.level_y
	lv.water_level.level_y = arrow.hotspot_y() - 20
	var x_uw: int = arrow.hotspot_x()
	launcher.step(lv)
	if arrow.hotspot_x() != x_uw + C.ARROW_SPEED_WATER:
		errors += "velocidad agua: dx=%d; " % [arrow.hotspot_x() - x_uw]
	lv.water_level.level_y = saved_water
	# Mientras solapa la máscara no daña (#153).
	p.rings = 5
	p.invulnerable_time = 0
	p.hurt = false
	p.set_pixel_position(arrow.x, arrow.y)
	launcher.step(lv)
	if p.hurt or p.rings != 5:
		errors += "la flecha dañó mientras solapaba la máscara; "
	# Avanza hasta salir de la máscara y comprueba daño en vuelo.
	p.set_pixel_position(launcher.x + 120, launcher.y + 80)
	var mrect: Rect2i = launcher.mask_rect()
	for _i in 20:
		if not arrow.rect().intersects(mrect):
			break
		launcher.step(lv)
	p.set_pixel_position(arrow.x, arrow.y)
	launcher.step(lv)
	if not p.hurt and p.rings == 5:
		errors += "la flecha en vuelo fuera de máscara no dañó al jugador; "
	# Retira al jugador y deja que la flecha se clave en la pared.
	p.hurt = false
	p.set_pixel_position(launcher.x + 120, launcher.y + 80)
	for _i in 80:
		if arrow.stuck:
			break
		launcher.step(lv)
	if not arrow.stuck or not (C.ARROW_SOUND_LAND in sounds):
		errors += "no se clavó en la pared: stuck=%s hx=%d; " % [arrow.stuck, arrow.hotspot_x()]
	else:
		# Clavada no daña y funciona como plataforma Q15.
		p.rings = 5
		p.invulnerable_time = 0
		p.set_pixel_position(arrow.x, arrow.y - C.ARROW_HALF_H - p.height_radius + 2)
		p.grounded = false
		p.ysp = 0x100
		launcher.step(lv)
		if not p.grounded or p.standing_on != arrow or p.hurt:
			errors += "plataforma Q15 clavada falló: grounded=%s on=%s hurt=%s; " % [
				p.grounded, p.standing_on == arrow, p.hurt]
		# Tras 60 ticks clavada, empieza a caer con E += 0.2 hasta 6 px/tick.
		var stuck_y: int = arrow.hotspot_y()
		while arrow.stuck_ticks <= C.ARROW_STUCK_TICKS:
			launcher.step(lv)
		var fall_steps := 0
		while (arrow in launcher.arrows) and fall_steps < 200:
			launcher.step(lv)
			fall_steps += 1
		if arrow.hotspot_y() <= stuck_y or (arrow in launcher.arrows):
			errors += "caída/despawn falló: y=%d->%d sigue=%s; " % [
				stuck_y, arrow.hotspot_y(), arrow in launcher.arrows]
	# Emisor izquierdo 480:(5894, 1159): dispara hacia la izquierda y se clava.
	var left_l := _find_by_id(lv, ARROW_SCRIPT, 480)
	if left_l == null:
		errors += "falta arrowrightspawn 2 id 480; "
	else:
		left_l.loaded = true
		p.set_pixel_position(left_l.x - 100, left_l.y + 80)
		lv.camera.reset_to_target()
		for _i in 101:
			left_l.step(lv)
		if left_l.arrows.size() != 1 or left_l.arrows[0].dir != -1 or left_l.arrows[0].handle() != C.ARROW_HANDLE_LEFT:
			errors += "emisor izq no disparó arrowleft; "
		else:
			var la: LevelObject = left_l.arrows[0]
			for _i in 120:
				if la.stuck:
					break
				left_l.step(lv)
			if not la.stuck:
				errors += "arrowleft no se clavó; "
		left_l.reset_spawn()
		if not left_l.arrows.is_empty() or left_l.counter != C.ARROW_SPAWN_INIT:
			errors += "reset_spawn emisor falló; "
	_close(scene)
	return true if errors == "" else errors
