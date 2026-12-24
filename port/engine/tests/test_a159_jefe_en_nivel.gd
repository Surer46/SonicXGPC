extends RefCounted
## A159: jefe final del Acto 2 en la escena real (nivel, dibujo, sonido, fin de acto).

const SCENE_2 := preload("res://levels/final_fall/act_2/final_fall_2.tscn")
const H := preload("res://engine/tests/helpers.gd")
const LEVEL_SCENE :=preload("res://engine/simulation/level/level.tscn")
const C = preload("res://engine/physics_constants.gd")
const SCREEN := Vector2i(426, 240)


## Escena armada con Sonic de pie justo pasado el disparador de la arena.
static func _scene() -> Node:
	var s: Node = SCENE_2.instantiate()
	s.setup(SCREEN, true, ReplayInput.new())
	_enter_arena(s)
	return s


static func _floor_y(lv: Level, x: int) -> int:
	for y in range(1220, lv.collision_map.height_px):
		if Signpost.solid_at(lv.collision_map, x, y):
			return y
	return -1


static func _stand(p: Player, x: int, floor_y: int) -> void:
	p.set_pixel_position(x, floor_y - p.height_radius - 1)
	p.xsp = 0
	p.ysp = 0
	p.gsp = 0
	p.rolling = false
	p.jumping = false


static func _enter_arena(s: Node) -> void:
	var lv: Level = s.level
	var x := lv.act_end.boss_min_x + 16
	_stand(s.player, x, _floor_y(lv, x))
	lv.camera.reset_to_target()


static func _tick(s: Node, n := 1) -> void:
	for i in n:
		# Sin daño: la prueba no esquiva las balas.
		s.player.invulnerable_time = 100
		s.level.tick()


static func _start_fight(s: Node) -> bool:
	for i in 600:
		_tick(s)
		if H.zone_boss(s.level).started:
			return true
	return false


## Espera a que el jefe se pueda golpear desde arriba y deja caer a Sonic.
static func _hit(s: Node) -> bool:
	var lv: Level = s.level
	var boss: FinalFallAct2Boss = H.zone_boss(lv)
	var p: Player = s.player
	var x := lv.act_end.boss_min_x + 16
	var floor_y := _floor_y(lv, x)
	var before := boss.hits_left
	for i in 2000:
		if boss.invuln == 0 and not boss.relocate and boss.y > lv.camera.view_y() + 40 \
				and boss.y < floor_y - 90:
			p.rolling = true
			p.jumping = true
			p.grounded = false
			p.set_pixel_position(boss.x, boss.y - p.height_radius - 6)
			p.xsp = 0
			p.ysp = 0x200
			_tick(s)
			if boss.hits_left < before:
				_stand(p, x, floor_y)
				return true
		else:
			_stand(p, x, floor_y)
			_tick(s)
	return false


static func _press_button(s: Node) -> void:
	var cap: Capsule = s.level.act_end.capsule
	var p: Player = s.player
	_stand(p, cap.button_x + C.CAPSULE_BUTTON_WIDTH / 2, cap.button_y)


func test_jefe_creado_por_la_zona() -> Variant:
	var s: Node = SCENE_2.instantiate()
	s.setup(SCREEN, true, ReplayInput.new())
	var boss: Variant = H.zone_boss(s.level)
	var inert: Array = s.level.inert_objects.map(func(e: Dictionary) -> String: return str(e["object"]))
	var left: Array = inert.filter(func(n: String) -> bool:
		return n == FinalFallAct2Boss.BODY_NAME or n in FinalFallAct2Boss.PART_NAMES)
	var got := [boss is FinalFallAct2Boss, left, s.level.act_end.boss_required,
		boss.part_ids.size() if boss != null else 0]
	s.free()
	var one: Node = load("res://levels/final_fall/act_1/final_fall_1.tscn").instantiate()
	one.setup(SCREEN, true, ReplayInput.new())
	got.append(H.zone_boss(one.level) == null and H.eggman(one.level) != null)
	one.free()
	var want := [true, [], true, FinalFallAct2Boss.PART_NAMES.size(), true]
	return true if got == want else "zona %s" % [got]


func test_pelea_completa_hasta_el_recuento() -> Variant:
	var s := _scene()
	var lv: Level = s.level
	var boss: FinalFallAct2Boss = H.zone_boss(lv)
	var view: LevelObjectsView = s.objects_view
	var audio := GameAudio.shared()
	var sounds: Array = []
	lv.sound_requested.connect(func(n: String) -> void: sounds.append([lv.tick_count, n]))
	var finished: Array = []
	lv.act_end.act_finished.connect(func(f: int) -> void: finished.append(f))
	var errors: Array = []
	var level_music := audio.current_music_id()

	if not _start_fight(s):
		errors.append("la pelea no empezó")
	var fight_music := audio.current_music_id()
	if fight_music == level_music or not fight_music.begins_with("boss") or not audio.is_music_looping():
		errors.append("música de pelea '%s' (nivel '%s')" % [fight_music, level_music])
	for i in 600:
		_tick(s)
		if boss.y > lv.camera.view_y() + 40:
			break
	var body := view.sprite_of("zboss_body")
	if body == null or not body.visible or body.texture == null \
			or body.position != Vector2(boss.x, boss.y):
		errors.append("el cuerpo no se dibuja")
	# Los dos 'Boss Cannon' son sensores (rectángulos lisos): ni se ven ni se cargan.
	for part: String in FinalFallAct2Boss.SENSOR_NAMES:
		if boss.part_ids[part] in boss.layout_ids():
			errors.append("se pide la imagen de %s" % part)
	for child: Node in view.get_children():
		var sprite := child as Sprite2D
		if sprite != null and sprite.visible and sprite.texture != null \
				and sprite.texture.resource_path.get_file() in ["2815.png", "2822.png"]:
			errors.append("se ve un sensor del cañón")
	if not s.parallax.ff2_group_209_active:
		errors.append("el fondo no se inclina")

	# #1931: el botón no hace nada antes de derrotar al jefe.
	# La arena no deja llegar hasta la cápsula: se trae el botón a los pies.
	var cap := lv.act_end.capsule
	var button := Vector2i(cap.button_x, cap.button_y)
	var floor_x := lv.act_end.boss_min_x + 16
	_stand(s.player, floor_x, _floor_y(lv, floor_x))
	cap.button_x = floor_x - C.CAPSULE_BUTTON_WIDTH / 2
	cap.button_y = _floor_y(lv, floor_x)
	_tick(s, C.CAPSULE_BUTTON_TICKS + 2)
	if cap.pressed or lv.act_end.finished != 0:
		errors.append("la cápsula funcionó antes de derrotar al jefe")
	cap.button_x = button.x
	cap.button_y = button.y

	for hit in 8:
		if errors.is_empty() and not _hit(s):
			errors.append("golpe %d sin efecto" % (hit + 1))
		if hit == 0 and errors.is_empty():
			var texture := view.sprite_of("zboss_body").texture
			var changed := false
			for i in 10:
				_tick(s)
				changed = changed or view.sprite_of("zboss_body").texture != texture
			if boss.anim != C.EGGMAN_ANIM_HURT or not changed:
				errors.append("sin parpadeo al recibir el golpe")

	var shots_seen := false
	var rocks_seen := false
	var flash_seen := false
	var escape_seen := false
	var x := lv.act_end.boss_min_x + 16
	var shake_drawn := false
	var shake_wrong := false
	for i in 700:
		# Derrotado el jefe, la cámara avanza hacia la cápsula si Sonic va delante.
		var ahead := x
		if lv.act_end.boss_is_defeated == 1:
			ahead = mini(lv.camera.cam_x + lv.camera.screen_size().x / 2 + 8, lv.act_end.capsule.button_x - 40)
		_stand(s.player, ahead, _floor_y(lv, x))
		_tick(s)
		for part: Dictionary in boss.visible_parts():
			var sprite := view.sprite_of(part["key"])
			if sprite != null and sprite.visible and str(part["id"]) == str(boss.part_ids["Meteor Debri 2"]):
				rocks_seen = true
		escape_seen = escape_seen or (view.sprite_of("zboss_escape") != null
			and view.sprite_of("zboss_escape").visible)
		var flash_rect := view.effects.boss_flash_rect()
		flash_seen = flash_seen or (flash_rect != null and flash_rect.visible and flash_rect.color.a > 0.0)
		shots_seen = shots_seen or not boss.shots.is_empty()
		# #1887: la roca que cae sacude solo la cámara dibujada.
		shake_drawn = shake_drawn or lv.camera.offset != Vector2.ZERO
		shake_wrong = shake_wrong or lv.camera.offset != Vector2(boss.shake)
	if errors.is_empty() and (not shake_drawn or shake_wrong or lv.camera.offset != Vector2.ZERO):
		errors.append("sacudida: vista=%s distinta=%s final=%s" % [shake_drawn, shake_wrong, lv.camera.offset])
	if errors.is_empty():
		if not (rocks_seen and escape_seen and flash_seen):
			errors.append("sin dibujar: roca=%s huida=%s destello=%s" % [rocks_seen, escape_seen, flash_seen])
		if lv.act_end.boss_is_defeated != 1 or view.sprite_of("zboss_body") != null:
			errors.append("derrota=%d" % lv.act_end.boss_is_defeated)
		if audio.current_music_id() == fight_music and audio.is_music_playing():
			errors.append("la música 'boss' sigue tras la derrota")

	# La cámara ya llegó a la cápsula.
	_press_button(s)
	for i in 1500:
		if not finished.is_empty():
			break
		_tick(s)
	if errors.is_empty() and (finished.size() != 1 or lv.act_end.finished != 1):
		errors.append("sin recuento: botón=%s D=%d fin=%s" % [
			lv.act_end.capsule.pressed, lv.act_end.finished, finished])
	var names: Array = sounds.map(func(e: Array) -> String: return e[1])
	if errors.is_empty():
		for n: String in [C.EGGMAN_SOUND_HIT, C.EGGMAN_SOUND_BOOM, C.FF2_METEOR_SOUND, "zoneend"]:
			if not n in names:
				errors.append("falta el sonido %s" % n)
		var last := {}
		for e: Array in sounds:
			if e[1] != "Blip" and last.get(e[1], -10) == e[0] - 1 and last.get("prev " + e[1], -10) == e[0] - 2:
				errors.append("'%s' se repite cada tick" % e[1])
				break
			last["prev " + e[1]] = last.get(e[1], -10)
			last[e[1]] = e[0]
	s.free()
	return true if errors.is_empty() else "; ".join(errors)


func test_morir_en_la_pelea_y_repetirla() -> Variant:
	var s := _scene()
	var lv: Level = s.level
	var boss: FinalFallAct2Boss = H.zone_boss(lv)
	var audio := GameAudio.shared()
	var level_music := audio.current_music_id()
	var level_volume := audio.music_volume()
	var errors: Array = []
	if not _start_fight(s) or not _hit(s):
		errors.append("la primera pelea no empezó")
	_tick(s, 2)
	PlayerHealth.kill(s.player)
	for i in 900:
		lv.tick()
		if not s.player.dead and not s.player.gone:
			break
	_tick(s, 2)
	if s.player.dead or s.player.gone or boss.started or boss.hits_left != C.FF2_BOSS_HITS:
		errors.append("no se reinició: empezada=%s golpes=%d" % [boss.started, boss.hits_left])
	if audio.current_music_id() != level_music or audio.music_volume() != level_volume:
		errors.append("música '%s' %d (antes '%s' %d)" % [
			audio.current_music_id(), audio.music_volume(), level_music, level_volume])
	if s.parallax.ff2_group_209_active or s.parallax.piece("ff2. 6").alt_y != 0.0:
		errors.append("el fondo sigue inclinado")
	if s.objects_view.sprite_of("zboss_body") != null:
		errors.append("el cuerpo sigue dibujado")
	_enter_arena(s)
	if not _start_fight(s) or not _hit(s):
		errors.append("la pelea no se repite")
	if not audio.current_music_id().begins_with("boss"):
		errors.append("repetida sin 'boss': %s" % audio.current_music_id())
	s.free()
	return true if errors.is_empty() else "; ".join(errors)


## Un acto sin jefe sigue terminando con el botón; con jefe, solo tras derrotarlo.
func test_capsula_segun_jefe() -> Variant:
	var got: Array = []
	for required: bool in [false, true]:
		var lv: Level = LEVEL_SCENE.instantiate()
		lv.screen_size_override = SCREEN
		var m := LevelCollisionMap.create(64, 16)
		m.fill_rect(0, 10, 64, 6, m.add_tile(TileCollision.make_full()))
		lv.load_map(m, null, C.FRAME_FINAL_FALL_2)
		lv.set_objects([], [], [])
		lv.act_end = ActEnd.create(C.FRAME_FINAL_FALL_2)
		lv.act_end.boss_required = required
		lv.act_end.set_goal_parts([
			{"id": 1, "object": "capsule", "part": "capsule", "x": 200, "y": 230},
			{"id": 2, "object": "button", "part": "capsule_button", "x": 190, "y": 150}])
		var p := lv.add_player(ReplayInput.new(), 200, 130)
		p.set_pixel_position(200, 150 - p.height_radius)
		for i in C.CAPSULE_BUTTON_TICKS + 2:
			lv.act_end.step(lv)
		got.append(lv.act_end.finished)
		lv.act_end.boss_defeated()
		for i in C.CAPSULE_BUTTON_TICKS + 2:
			lv.act_end.step(lv)
		got.append(lv.act_end.finished)
		lv.free()
	return true if got == [1, 1, 0, 1] else "D = %s" % [got]
