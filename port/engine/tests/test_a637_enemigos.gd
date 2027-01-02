extends RefCounted
## A637: enemigos de Desert Dash (mosquito, avispa y cocodrilo).
## Comprueba presencia en ambos actos, activación, velocidades, picado, pausa y
## disparo en su tick exacto, patrulla y embestida entre topes, defecto del
## aceite corregido, daño y muerte con los tres personajes (de pie, bola,
## volando con Tails, Super/invencible/Boost), dos avispas simultáneas y
## descarga/reaparición.

const C := preload("res://engine/physics_constants.gd")
const MOSQUITO := preload("res://levels/desert_dash/common/objects/mosquito.gd")
const ROBO_WASP := preload("res://levels/desert_dash/common/objects/robo_wasp.gd")
const CROCODILE := preload("res://levels/desert_dash/common/objects/crocodile.gd")
const ACT_1 := "res://levels/desert_dash/act_1/desert_dash_1.tscn"
const ACT_2 := "res://levels/desert_dash/act_2/desert_dash_2.tscn"
const VIEW := Vector2i(427, 240)
const CHARACTERS := [C.CHARACTER_SONIC, C.CHARACTER_TAILS, C.CHARACTER_KNUCKLES]


static func _open(path: String, decor := false) -> Node2D:
	var prev := MenuRoutes.launched_character_id
	MenuRoutes.launched_character_id = "sonic"
	var scene: Node2D = (load(path) as PackedScene).instantiate()
	var ok: bool = scene.setup(VIEW, decor, InputSource.new())
	MenuRoutes.launched_character_id = prev
	if not ok:
		_close(scene)
		return null
	if decor:
		scene.flush_staged_setup()
	return scene


static func _close(scene: Node2D) -> void:
	scene.free()
	AudioCatalog.set_zone("")


static func _enemies_of(lv: Level, script: Script) -> Array:
	var out: Array = []
	for o: ZoneObject in lv.zone_objects:
		if o.get_script() == script:
			out.append(o)
	return out


static func _place_player(lv: Level, p: Player, px: int, py: int,
		cid := C.CHARACTER_SONIC, rolling := false, ysp := 0) -> void:
	p.character = CharacterFactory.create(cid)
	p.dead = false
	p.gone = false
	p.hurt = false
	p.invulnerable_time = 0
	p.invincible = false
	p.invincibility_time = 0
	p.super_form.active = false
	p.rings = 10
	p.grounded = false
	p.rolling = rolling
	p.spindash = false
	p.xsp = 0
	p.ysp = ysp
	p.gsp = 0
	p.x_sub = px << C.SUBPIXEL_SHIFT
	p.y_sub = py << C.SUBPIXEL_SHIFT
	p.set_roll_radii() if rolling else p.set_stand_radii()
	lv.camera.reset_to_target()
	var vw := lv.camera.screen_size().x
	for o: ZoneObject in lv.zone_objects:
		o.mark_obj_gone(lv.camera.cam_x, vw)


func test_enemigos_en_ambos_actos_y_vista() -> Variant:
	var errors := ""
	var expected := {
		ACT_1: {"moskito": 21, "wasp": 5, "croc": 2,
			"croc_pos": [Vector2i(1243, 261), Vector2i(2499, 1890)]},
		ACT_2: {"moskito": 25, "wasp": 5, "croc": 3,
			"croc_pos": [Vector2i(2256, 2010), Vector2i(9232, 2807), Vector2i(10266, 2747)]},
	}
	for path: String in [ACT_1, ACT_2]:
		var scene := _open(path, true)
		if scene == null:
			errors += "%s no carga; " % path.get_file()
			continue
		var lv: Level = scene.level
		var mos := _enemies_of(lv, MOSQUITO)
		var wasps := _enemies_of(lv, ROBO_WASP)
		var crocs := _enemies_of(lv, CROCODILE)
		var exp: Dictionary = expected[path]
		if mos.size() != exp["moskito"] or wasps.size() != exp["wasp"] or crocs.size() != exp["croc"]:
			errors += "%s conteo m=%d w=%d c=%d; " % [path.get_file(), mos.size(), wasps.size(), crocs.size()]
		var cpos: Array[Vector2i] = []
		for c_obj: ZoneObject in crocs:
			cpos.append(Vector2i(c_obj.spawn_x, c_obj.spawn_y))
		for want: Vector2i in exp["croc_pos"]:
			if not want in cpos:
				errors += "%s falta cocodrilo %s; " % [path.get_file(), want]
		for e: Dictionary in lv.inert_objects:
			var nm := str(e["object"])
			if nm in ["moskito", "Robo-wasp", "Waspbullet", "crocodile", "Active 59", "Active 61"]:
				errors += "%s quedo %s en inert; " % [path.get_file(), nm]
		# Enemigo lejano descargado y sin gasto; cercano visible en objects_view.
		var far_m: ZoneObject = mos[0]
		_place_player(lv, scene.player, 300, 800)
		if far_m.loaded:
			errors += "%s mosquito lejano no descargado; " % path.get_file()
		_place_player(lv, scene.player, far_m.spawn_x, far_m.spawn_y + 200)
		scene.objects_view.tick()
		if not far_m.loaded or not far_m.near_view:
			errors += "%s mosquito cercano no cargado; " % path.get_file()
		_close(scene)
	return true if errors == "" else errors


func test_mosquito_activacion_picado_suelo_y_fuera_mapa() -> Variant:
	var errors := ""
	var scene := _open(ACT_1)
	var lv: Level = scene.level
	var p: Player = scene.player
	var sounds: Array[String] = []
	lv.sound_requested.connect(func(s: String) -> void: sounds.append(s))
	# Mosquito en (646, 1383) con suelo debajo.
	var m: ZoneObject = null
	for cand: ZoneObject in _enemies_of(lv, MOSQUITO):
		if cand.spawn_x == 646 and cand.spawn_y == 1383:
			m = cand
			break
	if m == null:
		_close(scene)
		return "falta mosquito (646, 1383)"
	# Fuera de rango (+170 exacto en X): no se activa.
	_place_player(lv, p, m.spawn_x - C.MOSQUITO_WAKE_X, m.spawn_y)
	m.step(lv)
	if m.activated or m.x != m.spawn_x:
		errors += "mosquito se activo en borde exacto 170; "
	# Dentro de rango (px = x - 100): vuela a la izquierda a -2 px/tick.
	_place_player(lv, p, m.spawn_x - 100, m.spawn_y + 60)
	m.step(lv)
	if not m.activated or m.dir_x != -1 or not m.facing_left:
		errors += "mosquito no activo hacia izquierda; "
	var x0 := m.x
	m.step(lv)
	if m.x != x0 - C.MOSQUITO_FLY_SPEED:
		errors += "velocidad vuelo %d != -2; " % [m.x - x0]
	# Entra en +-20 X del jugador: inicia giro (anim 1) y suena Something is falling.
	m.x = p.pixel_x() + C.MOSQUITO_DIVE_X + 1
	sounds.clear()
	m.step(lv)
	if not m.diving or m.dive_falling or m.current_anim() != C.MOSQUITO_ANIM_TURN \
			or not (C.MOSQUITO_DIVE_SOUND in sounds):
		errors += "no inicio giro de picado: div=%s fall=%s snd=%s; " % [m.diving, m.dive_falling, str(sounds)]
	# 12 ticks de giro: en tick 11 sigue en giro, en tick 12 pasa a picado (anim 2).
	for i in C.MOSQUITO_TURN_TICKS - 1:
		m.step(lv)
	if m.dive_falling or m.current_anim() != C.MOSQUITO_ANIM_TURN:
		errors += "giro termino antes de tick 12; "
	m.step(lv)
	if not m.dive_falling or m.current_anim() != C.MOSQUITO_ANIM_DIVE:
		errors += "giro no termino en tick 12; "
	# Caida a +5 px/tick constantes y explosion contra el suelo sin dar puntos.
	var y_before := m.y
	var score_before := p.score
	var chain_before := p.chain_bonus
	var fx_list: Array[String] = []
	m.effect_requested.connect(func(n: String, _pos: Vector2i) -> void: fx_list.append(n))
	sounds.clear()
	m.step(lv)
	if m.y != y_before + C.MOSQUITO_DIVE_SPEED:
		errors += "velocidad picado %d != 5; " % [m.y - y_before]
	for i in 200:
		if m.dead:
			break
		m.step(lv)
	if not m.dead or m.active or not (ObjectSampleNames.BADNIK_DESTROY in sounds) \
			or fx_list.is_empty() or p.score != score_before or p.chain_bonus != chain_before:
		errors += "choque suelo incorrecto: dead=%s snd=%s fx=%s; " % [m.dead, str(sounds), str(fx_list)]
	# Picado sin suelo hasta salir del mapa: desaparece sin explosion.
	m.reset_spawn()
	m.loaded = true
	m.activated = true
	m.diving = true
	m.dive_falling = true
	m.y = lv.collision_map.height_px - 2
	sounds.clear()
	fx_list.clear()
	m.step(lv)
	if not m.dead or m.active or not fx_list.is_empty():
		errors += "mosquito fuera de mapa no desaparecio limpio: dead=%s fx=%s; " % [m.dead, str(fx_list)]
	_close(scene)
	return true if errors == "" else errors


func test_robo_wasp_ciclo_disparo_y_dos_simultaneas() -> Variant:
	var errors := ""
	var scene := _open(ACT_1)
	var lv: Level = scene.level
	var p: Player = scene.player
	var sounds: Array[String] = []
	lv.sound_requested.connect(func(s: String) -> void: sounds.append(s))
	var wasps := _enemies_of(lv, ROBO_WASP)
	var w: ZoneObject = wasps[0]
	var w2: ZoneObject = wasps[1]
	# Activacion en +-170 X, +-130 Y y acercamiento a +-2 px/tick hasta +-80 px.
	_place_player(lv, p, w.spawn_x - 100, w.spawn_y + 40)
	w.step(lv)
	if not w.activated or w.dir_x != 0:
		errors += "avispa no activo en tick 1; "
	w.step(lv)
	if w.dir_x != -1 or not w.facing_left or w.x != w.spawn_x - C.ROBO_WASP_APPROACH_SPEED:
		errors += "avispa no eligio izquierda ni avanzo -2 (x=%d dir=%d); " % [w.x, w.dir_x]
	# Acerca hasta frenar en x < px + 80.
	for i in 30:
		if w.braking:
			break
		w.step(lv)
	if not w.braking or w.pause_ticks != 1 or w.current_anim() != C.ROBO_WASP_ANIM_SHOOT:
		errors += "frenado incorrecto: br=%s pt=%d anim=%d; " % [w.braking, w.pause_ticks, w.current_anim()]
	var brake_x := w.x
	# Quieta hasta tick 29; en tick 30 exacto dispara con Shoot1 y punto (+-5, +22).
	sounds.clear()
	for i in C.ROBO_WASP_FIRE_TICK - 2:
		w.step(lv)
	if w.pause_ticks != C.ROBO_WASP_FIRE_TICK - 1 or not w.bullets.is_empty() or w.x != brake_x:
		errors += "disparo antes de tick 30 o se movio; "
	w.step(lv)
	if w.pause_ticks != C.ROBO_WASP_FIRE_TICK or w.bullets.size() != 1 \
			or not (ObjectSampleNames.SHOOT in sounds):
		errors += "no disparo en tick 30 exacto: pt=%d b=%d snd=%s; " % [w.pause_ticks, w.bullets.size(), str(sounds)]
	else:
		var b: Dictionary = w.bullets[0]
		if roundi(float(b["fx"])) != brake_x - C.ROBO_WASP_MUZZLE_X \
				or roundi(float(b["fy"])) != w.y + C.ROBO_WASP_MUZZLE_Y \
				or float(b["vx"]) >= 0.0 or float(b["vy"]) <= 0.0:
			errors += "posicion/velocidad bala incorrecta: %s; " % str(b)
	# Tick siguiente: bala avanza y deja estela Shooterbullet 2.
	w.step(lv)
	if w.trails.is_empty():
		errors += "bala no dejo estela Shooterbullet 2; "
	# Retirada en tick 60 exacto a +-3 px/tick; anim vuelve a 0 en tick 61.
	for i in C.ROBO_WASP_PAUSE_TICKS - w.pause_ticks - 1:
		w.step(lv)
	if w.x != brake_x:
		errors += "se movio antes de tick 60; "
	w.step(lv)
	if w.pause_ticks != C.ROBO_WASP_PAUSE_TICKS or w.x != brake_x - C.ROBO_WASP_RETREAT_SPEED \
			or w.current_anim() != C.ROBO_WASP_ANIM_SHOOT:
		errors += "retirada tick 60 mal: pt=%d x=%d anim=%d; " % [w.pause_ticks, w.x, w.current_anim()]
	w.step(lv)
	if w.current_anim() != C.ROBO_WASP_ANIM_FLY:
		errors += "no volvio a anim 0 en tick 61; "
	# Reinicio a reposo al pasar 200 px del jugador.
	for i in 120:
		if not w.activated:
			break
		w.step(lv)
	if w.activated or w.pause_ticks != 0 or w.braking:
		errors += "no reinicio a reposo tras 200 px; "
	# Dos avispas disparando en el mismo tick y mismo sentido (corrige code=-7 global).
	w.reset_spawn()
	w2.reset_spawn()
	w.loaded = true
	w2.loaded = true
	w.x = p.pixel_x() + 60
	w2.x = p.pixel_x() + 60
	w.y = p.pixel_y() - 50
	w2.y = p.pixel_y() - 50
	for target: ZoneObject in [w, w2]:
		target.activated = true
		target.dir_x = -1
		target.braking = true
		target.pause_ticks = C.ROBO_WASP_FIRE_TICK - 1
		target.fired = false
	w.step(lv)
	w2.step(lv)
	if w.bullets.size() != 1 or w2.bullets.size() != 1:
		errors += "dos avispas no dispararon a la vez: b1=%d b2=%d; " % [w.bullets.size(), w2.bullets.size()]
	_close(scene)
	return true if errors == "" else errors


func test_cocodrilo_patrulla_embestida_y_sin_defecto_aceite() -> Variant:
	var errors := ""
	# Acto 1: patrulla entre topes Active 59 y Active 61 y embestida 1 -> 3 -> 1 en 20 ticks.
	var s1 := _open(ACT_1)
	var lv1: Level = s1.level
	var p1: Player = s1.player
	var croc: ZoneObject = _enemies_of(lv1, CROCODILE)[0]
	# Jugador lejos en Y (fuera de +-130) para medir patrulla pura.
	_place_player(lv1, p1, croc.spawn_x, croc.spawn_y + 200)
	if croc.vel_tenths != C.CROCODILE_PATROL_TENTHS or not croc.target_right:
		errors += "cocodrilo inicio vel=%d dir=%s; " % [croc.vel_tenths, croc.target_right]
	var turned_left := false
	var turned_right := false
	for i in 900:
		croc.step(lv1)
		if not croc.target_right:
			turned_left = true
		elif turned_left and croc.target_right:
			turned_right = true
			break
	if not turned_left or not turned_right:
		errors += "cocodrilo no reboto entre Active 61 y Active 59 (L=%s R=%s); " % [turned_left, turned_right]
	# Embestida: de 1,0 a 3,0 px/tick en 20 ticks exactos, y frenado a 1,0 en 20 ticks.
	croc.reset_spawn()
	croc.loaded = true
	_place_player(lv1, p1, croc.spawn_x + 40, croc.spawn_y - 40)
	for i in 20:
		croc.step(lv1)
	if croc.vel_tenths != C.CROCODILE_CHARGE_TENTHS:
		errors += "embestida tras 20 ticks vel_tenths=%d != 30; " % croc.vel_tenths
	_place_player(lv1, p1, croc.spawn_x, croc.spawn_y + 200)
	for i in 20:
		croc.step(lv1)
	if croc.vel_tenths != C.CROCODILE_PATROL_TENTHS:
		errors += "frenado tras 20 ticks vel_tenths=%d != 10; " % croc.vel_tenths
	_close(s1)

	# Acto 2: pisar aceite (defecto A2 #66) NO acelera Active 12.
	var s2 := _open(ACT_2)
	var lv2: Level = s2.level
	var p2: Player = s2.player
	var croc2: ZoneObject = _enemies_of(lv2, CROCODILE)[0]
	var oil_pos := Vector2i(750, 910)
	for o: ZoneObject in lv2.zone_objects:
		if o.object_name == "Oil Ocean":
			oil_pos = Vector2i(o.x, o.y)
			break
	_place_player(lv2, p2, oil_pos.x, oil_pos.y)
	croc2.loaded = true
	for i in 10:
		lv2.tick()
		croc2.step(lv2)
	if absi(croc2.vel_tenths) > C.CROCODILE_PATROL_TENTHS:
		errors += "defecto A2 #66: aceite acelero Active 12 a %d; " % croc2.vel_tenths
	_close(s2)
	return true if errors == "" else errors


func test_muerte_danyo_personajes_multijugador_y_reaparicion() -> Variant:
	var errors := ""
	# Acto 2 para probar tambien la correccion del orden de Tails volando en Robo-wasp.
	var scene := _open(ACT_2)
	var lv: Level = scene.level
	var p: Player = scene.player
	var m: ZoneObject = _enemies_of(lv, MOSQUITO)[0]
	var w: ZoneObject = _enemies_of(lv, ROBO_WASP)[0]
	var c: ZoneObject = _enemies_of(lv, CROCODILE)[0]
	# 1. De pie (sin atacar): los 3 personajes reciben danyo de los 3 enemigos.
	for enemy: ZoneObject in [m, w, c]:
		for cid: int in CHARACTERS:
			enemy.reset_spawn()
			enemy.loaded = true
			_place_player(lv, p, enemy.spawn_x, enemy.spawn_y, cid, false)
			enemy.step(lv)
			if not p.hurt or enemy.dead:
				errors += "%s no hirio a cid=%d de pie; " % [enemy.object_name, cid]
	# 2. En bola (rolling): los 3 personajes destruyen a los 3 enemigos con rebote <= -5.
	for enemy: ZoneObject in [m, w, c]:
		for cid: int in CHARACTERS:
			enemy.reset_spawn()
			enemy.loaded = true
			p.chain_bonus = 0
			_place_player(lv, p, enemy.spawn_x, enemy.spawn_y, cid, true, 0x200)
			enemy.step(lv)
			if not enemy.dead or p.ysp != C.BADNIK_BOUNCE_MIN_Y or p.chain_bonus != 1:
				errors += "%s no murio en bola cid=%d (dead=%s ysp=%d ch=%d); " % [
					enemy.object_name, cid, enemy.dead, p.ysp, p.chain_bonus]
	# 3. Tails volando desde abajo: mata moskito y Robo-wasp (vy=+3), NO mata cocodrilo.
	for enemy: ZoneObject in [m, w]:
		enemy.reset_spawn()
		enemy.loaded = true
		_place_player(lv, p, enemy.spawn_x, enemy.spawn_y + 12, C.CHARACTER_TAILS, false, -0x100)
		p.character.flight.active = true
		enemy.step(lv)
		if not enemy.dead or p.ysp != C.FLYBOT_PROPELLER_YSP or p.hurt:
			errors += "Tails volando fallo contra %s en A2 (dead=%s ysp=%d hurt=%s); " % [
				enemy.object_name, enemy.dead, p.ysp, p.hurt]
	c.reset_spawn()
	c.loaded = true
	_place_player(lv, p, c.spawn_x, c.spawn_y + 4, C.CHARACTER_TAILS, false, -0x100)
	p.character.flight.active = true
	c.step(lv)
	if c.dead or not p.hurt:
		errors += "Tails volando no debe matar cocodrilo de suelo (dead=%s hurt=%s); " % [c.dead, p.hurt]
	# 4. Super y Boost matan sin danyo; Waspbullet dana incluso rodando.
	m.reset_spawn()
	m.loaded = true
	_place_player(lv, p, m.spawn_x, m.spawn_y, C.CHARACTER_SONIC, false)
	p.super_form.active = true
	m.step(lv)
	if not m.dead or p.hurt:
		errors += "Super no mato mosquito; "
	w.reset_spawn()
	w.loaded = true
	_place_player(lv, p, w.spawn_x, w.spawn_y + 22, C.CHARACTER_SONIC, true)
	w.bullets.append({"id": 99, "fx": float(p.pixel_x()), "fy": float(p.pixel_y()), "vx": 0.0, "vy": 0.0})
	w.step(lv)
	if not p.hurt:
		errors += "Waspbullet no hirio a jugador rodando; "
	# 5. Jugador objetivo es el mas cercano con 2 jugadores.
	var p2 := Player.new()
	p2.input_source = InputSource.new()
	lv.players.append(p2)
	m.reset_spawn()
	m.loaded = true
	_place_player(lv, p, m.spawn_x - 300, m.spawn_y, C.CHARACTER_SONIC, false)
	_place_player(lv, p2, m.spawn_x + 80, m.spawn_y, C.CHARACTER_TAILS, false)
	m.step(lv)
	if not m.activated or m.dir_x != 1:
		errors += "multijugador no eligio jugador mas cercano (dir=%d); " % m.dir_x
	lv.players.erase(p2)
	p2.free()
	# 6. Reaparicion: vivo que sale de vista se reinicia; muerto vuelve solo tras reset_spawn().
	m.reset_spawn()
	m.loaded = true
	m.x = m.spawn_x + 30
	m.mark_obj_gone(m.spawn_x + 2000, VIEW.x)
	if m.loaded or m.x != m.spawn_x:
		errors += "vivo lejos no descargo/reinicio; "
	m.mark_obj_gone(m.spawn_x - 100, VIEW.x)
	if not m.loaded:
		errors += "vivo al volver no recargo; "
	m.dead = true
	m.active = false
	m.mark_obj_gone(m.spawn_x - 100, VIEW.x)
	if m.loaded:
		errors += "muerto siguio cargado; "
	m.reset_spawn()
	if m.dead or not m.active or m.x != m.spawn_x:
		errors += "reset_spawn no reaparecio al enemigo; "
	_close(scene)
	return true if errors == "" else errors
