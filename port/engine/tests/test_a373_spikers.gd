extends RefCounted
## Bloque A373: Spiker A y Spiker B con sus proyectiles
## (docs/eventos/peak-panic-objetos.md, defectos 6, 7 y 8 de peak-panic.md).

const C := preload("res://engine/physics_constants.gd")
const LEVEL_SCENE := preload("res://engine/simulation/level/level.tscn")


static func _lv(badniks: Array, water: WaterLevel = null) -> Level:
	var lv: Level = LEVEL_SCENE.instantiate()
	lv.screen_size_override = Vector2i(320, 224)
	var m := LevelCollisionMap.create(128, 64)
	var full := m.add_tile(TileCollision.make_full())
	m.fill_rect(0, 50, 128, 14, full)
	lv.load_map(m, water)
	lv.set_objects([], [], [], [], [], badniks)
	return lv


static func _standing(lv: Level, x: int, y := 780) -> Player:
	var p := lv.add_player(ReplayInput.new(), x, y)
	p.grounded = true
	p.ground_angle = 0
	p.xsp = 0
	p.ysp = 0
	p.gsp = 0
	return p


static func _falling_ball(lv: Level, x: int, y: int, ysp: int) -> Player:
	var p := lv.add_player(ReplayInput.new(), x, y)
	p.grounded = false
	p.jumping = true
	p.rolling = true
	p.xsp = 0
	p.ysp = ysp
	p.gsp = 0
	return p


static func _move_player(p: Player, x: int, y: int) -> void:
	p.x_sub = x << C.SUBPIXEL_SHIFT
	p.y_sub = y << C.SUBPIXEL_SHIFT


static func _ticks(lv: Level, n: int) -> void:
	for i in n:
		lv.tick()


## Spiker A: sin activar no persigue ni cuenta; activado persigue (+-0,4 X, +-0,6 Y
## con banda muerta +-15 Y); en +-30 Y cuenta C; C > 30 anim 1; C > 50 dispara
## dos pinchos horizontales (+-3 px/tick, sonido Shoot1, anim 2), espejados por lado.
func test_spiker_a_persecucion_banda_muerta_y_disparo() -> Variant:
	var s := SpikerA.create(1, "spikerA", 600, 700)
	var lv := _lv([s])
	var sounds: Array = []
	lv.sound_requested.connect(func(n: String) -> void: sounds.append(n))
	# Fuera de rango (|dx| = 200 >= 170): quieto y sin contar.
	var p := _standing(lv, 400, 780)
	_ticks(lv, 5)
	var out_state := [s.x, s.y, s.charge_count, s.fired, s.anim_id]

	# Dentro de rango (+-170 x / +-130 y) pero |dy| = 80 >= 30: persigue sin contar C.
	_move_player(p, 700, 780)
	var xsub0 := s.x_sub
	var ysub0 := s.y_sub
	lv.tick()
	var chase1 := [s.x_sub - xsub0, s.y_sub - ysub0, s.facing_left, s.charge_count]

	# Dentro de banda muerta Y (|dy| = 10 <= 15) y dentro de +-30 Y: Y no se mueve y cuenta C.
	s.y = 770
	s.y_sub = 770 << C.SUBPIXEL_SHIFT
	var ysub_dead := s.y_sub
	_ticks(lv, C.SPIKER_A_WARN_TICKS)
	var at_30 := [s.y_sub - ysub_dead, s.charge_count, s.anim_id, s.fired]
	lv.tick()
	var at_31 := [s.charge_count, s.anim_id, s.fired]
	_ticks(lv, C.SPIKER_A_FIRE_TICKS - C.SPIKER_A_WARN_TICKS - 1)
	var at_50 := [s.charge_count, s.anim_id, s.fired, lv.projectiles.size()]
	var fx_before := s.x
	lv.tick()
	var at_51 := [s.charge_count, s.anim_id, s.fired, lv.projectiles.size(),
		ObjectSampleNames.SHOOT in sounds]
	# Los proyectiles nacen en _think y en el mismo tick _step_projectiles los mueve 1 vez (+-3).
	var p0: BadnikProjectile = lv.projectiles[0] if lv.projectiles.size() >= 2 else null
	var p1: BadnikProjectile = lv.projectiles[1] if lv.projectiles.size() >= 2 else null
	var shots_r := []
	if p0 != null and p1 != null:
		shots_r = [p0.object_name, p0.x - s.x, p0.xsp, p1.object_name, p1.x - s.x, p1.xsp]
	# Un tick más: avanzan otro +-3 px y Spiker A no dispara de nuevo.
	var p0_x0 := p0.x if p0 != null else 0
	var p1_x0 := p1.x if p1 != null else 0
	lv.tick()
	var shots_step := [p0.x - p0_x0, p1.x - p1_x0, lv.projectiles.size()] if p0 != null and p1 != null else []
	lv.free()

	# Mirando a la izquierda: desfases espejados (-9 y +12).
	var s2 := SpikerA.create(2, "spikerA", 600, 780)
	var lv2 := _lv([s2])
	_standing(lv2, 500, 780)
	_ticks(lv2, C.SPIKER_A_FIRE_TICKS + 1)
	var shots_l := []
	if lv2.projectiles.size() == 2:
		var q0: BadnikProjectile = lv2.projectiles[0]
		var q1: BadnikProjectile = lv2.projectiles[1]
		shots_l = [s2.facing_left, q0.object_name, q0.x - s2.x, q0.xsp,
			q1.object_name, q1.x - s2.x, q1.xsp]
	lv2.free()

	if out_state != [600, 700, 0, false, 0]:
		return "fuera de rango: %s" % str(out_state)
	if chase1 != [C.SPIKER_A_SPEED_X, C.SPIKER_A_SPEED_Y, false, 0]:
		return "persecución tick 1: %s" % str(chase1)
	if at_30 != [0, C.SPIKER_A_WARN_TICKS, 0, false]:
		return "en C=30 y banda muerta Y: %s" % str(at_30)
	if at_31 != [C.SPIKER_A_WARN_TICKS + 1, 1, false]:
		return "en C=31: %s" % str(at_31)
	if at_50 != [C.SPIKER_A_FIRE_TICKS, 1, false, 0]:
		return "en C=50: %s" % str(at_50)
	if at_51 != [C.SPIKER_A_FIRE_TICKS + 1, 2, true, 2, true]:
		return "en C=51 (disparo; x_antes=%d): %s" % [fx_before, str(at_51)]
	if shots_r != ["spikeleftfireA", -C.SPIKER_A_SHOT_BACK_DX - 3, -C.SPIKER_A_SHOT_SPEED,
			"spikerightfireA", C.SPIKER_A_SHOT_FRONT_DX + 3, C.SPIKER_A_SHOT_SPEED]:
		return "proyectiles derecha: %s" % str(shots_r)
	if shots_step != [-3, 3, 2]:
		return "paso de proyectiles: %s" % str(shots_step)
	if shots_l != [true, "spikerightfireB", -C.SPIKER_A_SHOT_FRONT_DX - 3, -C.SPIKER_A_SHOT_SPEED,
			"spikeleftfireB", C.SPIKER_A_SHOT_BACK_DX + 3, C.SPIKER_A_SHOT_SPEED]:
		return "proyectiles izquierda: %s" % str(shots_l)
	return true


## Pinchos laterales de Spiker A dañan al atacar antes de disparar; el centro se
## destruye con rebote y cadena; tras disparar también se destruye por los lados;
## los proyectiles dañan sin desaparecer.
func test_spiker_a_pinchos_laterales_dano_y_destruccion() -> Variant:
	# 1. Rodando contra el pincho lateral (+21 px) antes de disparar -> daño.
	var s1 := SpikerA.create(1, "spikerA", 600, 740)
	var lv1 := _lv([s1])
	var p1 := _falling_ball(lv1, 622, 740, 0x100)
	p1.rings = 5
	lv1.tick()
	var side_hit := [p1.hurt, s1.dead]
	lv1.free()

	# 2. Cayendo en bola sobre el centro (x = 600, sin tocar +-21 px) -> destruye con rebote.
	var s2 := SpikerA.create(2, "spikerA", 600, 740)
	var lv2 := _lv([s2])
	var sounds: Array = []
	lv2.sound_requested.connect(func(n: String) -> void: sounds.append(n))
	var p2 := _falling_ball(lv2, 600, 730, 0x200)
	lv2.tick()
	var center_kill := [s2.dead, p2.ysp, p2.chain_bonus, ObjectSampleNames.BADNIK_DESTROY in sounds]
	lv2.free()

	# 3. Tras disparar, rodar por el lateral (+22 px) ya destruye a Spiker A.
	var s3 := SpikerA.create(3, "spikerA", 600, 740)
	s3.fired = true
	var lv3 := _lv([s3])
	var p3 := _falling_ball(lv3, 622, 740, 0x100)
	p3.rings = 5
	lv3.tick()
	var after_fire_kill := [p3.hurt, s3.dead]
	lv3.free()

	# 4. Proyectil disparado daña al jugador y sigue activo.
	var s4 := SpikerA.create(4, "spikerA", 600, 780)
	var lv4 := _lv([s4])
	var p4 := _standing(lv4, 650, 780)
	p4.rings = 5
	var sp := SpikerA.Spike.new()
	sp.setup("spikerightfireA", 647, 780, C.SPIKER_A_SHOT_SPEED, 0, 0,
		C.SPIKER_A_SHOT_HW, C.SPIKER_A_SHOT_HH)
	sp.destroy_on_hit = false
	lv4.add_projectile(sp)
	lv4.tick()
	var proj_hit := [p4.hurt, sp.active]
	lv4.free()

	if side_hit != [true, false]:
		return "pincho lateral antes de disparar: %s" % str(side_hit)
	if center_kill != [true, C.BADNIK_BOUNCE_MIN_Y, 1, true]:
		return "golpe en centro: %s" % str(center_kill)
	if after_fire_kill != [false, true]:
		return "lateral tras disparar: %s" % str(after_fire_kill)
	if proj_hit != [true, true]:
		return "proyectil daña sin borrarse: %s" % str(proj_hit)
	return true


## Defecto 6 (docs/eventos/peak-panic.md): los pinchos de Spiker A se borran al
## salir de la vista por cualquier lado (+40 px) y no borran al otro pincho.
func test_defecto_6_pinchos_borrado_cuatro_lados() -> Variant:
	var lv := _lv([])
	_standing(lv, 600, 780)
	lv.tick()
	var cam := lv.camera
	var sz := cam.screen_size()
	var m := C.SPIKER_A_SHOT_OFFSCREEN_MARGIN
	var left_sp := SpikerA.Spike.new()
	left_sp.setup("spikeleftfireA", cam.cam_x - m + 1, cam.view_y() + 100,
		-C.SPIKER_A_SHOT_SPEED, 0, 0, C.SPIKER_A_SHOT_HW, C.SPIKER_A_SHOT_HH)
	var right_sp := SpikerA.Spike.new()
	right_sp.setup("spikerightfireA", cam.cam_x + sz.x + m - 1, cam.view_y() + 100,
		C.SPIKER_A_SHOT_SPEED, 0, 0, C.SPIKER_A_SHOT_HW, C.SPIKER_A_SHOT_HH)
	var stay_sp := SpikerA.Spike.new()
	stay_sp.setup("spikeleftfireB", cam.cam_x + 100, cam.view_y() + 100,
		C.SPIKER_A_SHOT_SPEED, 0, 0, C.SPIKER_A_SHOT_HW, C.SPIKER_A_SHOT_HH)
	var top_sp := SpikerA.Spike.new()
	top_sp.setup("spikerightfireB", cam.cam_x + 100, cam.view_y() - m - 1,
		0, 0, 0, C.SPIKER_A_SHOT_HW, C.SPIKER_A_SHOT_HH)
	var bot_sp := SpikerA.Spike.new()
	bot_sp.setup("spikerightfireB", cam.cam_x + 100, cam.view_y() + sz.y + m + 1,
		0, 0, 0, C.SPIKER_A_SHOT_HW, C.SPIKER_A_SHOT_HH)
	for sp: BadnikProjectile in [left_sp, right_sp, stay_sp, top_sp, bot_sp]:
		lv.add_projectile(sp)
	lv.tick()
	var states := [left_sp.active, right_sp.active, stay_sp.active, top_sp.active, bot_sp.active]
	lv.free()
	if states != [false, false, true, false, false]:
		return "borrado 4 lados (izq, der, dentro, arriba, abajo): %s" % str(states)
	return true


## Defecto 7 (docs/eventos/peak-panic.md): destruir Spiker A no destruye a Butterfly.
func test_defecto_7_destruir_spiker_a_no_toca_butterfly() -> Variant:
	var s := SpikerA.create(1, "spikerA", 600, 780)
	var bf := Butterfly.create(2, "Butterfly", 660, 740)
	var lv := _lv([s, bf])
	_falling_ball(lv, 600, 770, 0x200)
	lv.tick()
	var res := [s.dead, bf.dead, bf.active]
	lv.free()
	if res != [true, false, true]:
		return "destruir Spiker A afectó a Butterfly: %s" % str(res)
	return true


## Spiker B: quieto fuera de rango; activa hacia el jugador (+-1 X, -0,25 Y);
## a < 50 px en X pasa a anim 1 y cuenta C; con C > 30 suelta proyectil (Shoot1,
## anim 2); proyectil cae +3 en aire y +2 bajo el agua y se borra a +100 bajo la
## vista; Spiker B se borra a -100 sobre la vista.
func test_spiker_b_vuelo_proyectil_agua_y_borrado() -> Variant:
	var water := WaterLevel.create(760)
	var sb := SpikerB.create(1, "spikerB", 700, 720)
	var lv := _lv([sb], water)
	var sounds: Array = []
	lv.sound_requested.connect(func(n: String) -> void: sounds.append(n))
	# Fuera de rango (|dx| = 200 >= 170): quieto.
	var p := _standing(lv, 500, 780)
	_ticks(lv, 5)
	var idle_state := [sb.x, sb.y, sb.active_dir, sb.countdown_started]

	# Jugador a la izquierda dentro de rango (dx = 100 < 170): vuela a izquierda (-1, -0,25).
	_move_player(p, 600, 780)
	var xsub0 := sb.x_sub
	var ysub0 := sb.y_sub
	lv.tick()
	var fly1 := [sb.active_dir, sb.facing_left, sb.x_sub - xsub0, sb.y_sub - ysub0, sb.countdown_started]

	# Avanza hasta entrar en |dx| < 50 (desde x=699 a x=649 son 50 ticks).
	_ticks(lv, 49)
	var before_50 := [sb.x, sb.countdown_started, sb.anim_id, sb.drop_count]
	lv.tick()
	var on_50 := [sb.x, sb.countdown_started, sb.anim_id, sb.drop_count]
	# Avanza hasta drop_count == 30 (29 ticks más) y luego 31 (suelta el proyectil).
	_ticks(lv, C.SPIKER_B_DROP_TICKS - 1)
	var at_30 := [sb.drop_count, sb.dropped, sb.anim_id, lv.projectiles.size()]
	lv.tick()
	var at_31 := [sb.drop_count, sb.dropped, sb.anim_id, lv.projectiles.size(),
		ObjectSampleNames.SHOOT in sounds]

	# Mide caída del proyectil en aire (+3) y bajo el agua (y >= 760 -> +2).
	var shot: BadnikProjectile = lv.projectiles[0] if lv.projectiles.size() >= 1 else null
	var air_dy := 0
	var water_dy := 0
	var shot_dead_at_bottom := false
	if shot != null:
		var y_air0 := shot.y
		lv.tick()
		air_dy = shot.y - y_air0
		for i in 40:
			if shot.y >= water.level_y:
				break
			lv.tick()
		var y_wat0 := shot.y
		lv.tick()
		water_dy = shot.y - y_wat0
		# Baja hasta pasar 100 px bajo la vista.
		for i in 200:
			lv.tick()
			if not shot.active:
				shot_dead_at_bottom = true
				break
	# Sube Spiker B hasta pasar 100 px sobre la vista -> se borra sin puntos.
	sb.y_sub = (lv.camera.view_y() - C.SPIKER_B_OFFSCREEN_MARGIN) << C.SUBPIXEL_SHIFT
	sb.y = sb.y_sub >> C.SUBPIXEL_SHIFT
	lv.tick()
	var top_removed := [sb.dead, sb.active]
	lv.free()

	# Activación con jugador a la derecha (x <= px): vuela a la derecha (+1, -0,25).
	var sb_r := SpikerB.create(2, "spikerB", 600, 720)
	var lv_r := _lv([sb_r])
	_standing(lv_r, 600, 780)
	lv_r.tick()
	var right_dir := [sb_r.active_dir, sb_r.facing_left, sb_r.x]
	lv_r.free()

	if idle_state != [700, 720, 0, false]:
		return "Spiker B fuera de rango: %s" % str(idle_state)
	if fly1 != [-1, true, -C.SPIKER_B_SPEED_X, -C.SPIKER_B_SPEED_Y, false]:
		return "Spiker B vuelo tick 1: %s" % str(fly1)
	if before_50 != [650, false, 0, 0]:
		return "Spiker B justo en |dx|=50: %s" % str(before_50)
	if on_50 != [649, true, 1, 1]:
		return "Spiker B al entrar en |dx|<50: %s" % str(on_50)
	if at_30 != [C.SPIKER_B_DROP_TICKS, false, 1, 0]:
		return "Spiker B en C=30: %s" % str(at_30)
	if at_31 != [C.SPIKER_B_DROP_TICKS + 1, true, 2, 1, true]:
		return "Spiker B en C=31: %s" % str(at_31)
	if [air_dy, water_dy, shot_dead_at_bottom] != [3, 2, true]:
		return "proyectil Spiker B (aire=%d agua=%d borrado=%s)" % [air_dy, water_dy, str(shot_dead_at_bottom)]
	if top_removed != [true, false]:
		return "Spiker B borrado sobre vista: %s" % str(top_removed)
	if right_dir != [1, false, 601]:
		return "Spiker B hacia derecha con x==px: %s" % str(right_dir)
	return true


## Spiker B: ataque desde abajo de Tails solo funciona tras soltar el proyectil
## (#1747), y defecto 8: Spiker B no activa ni destruye a Spiker A.
func test_spiker_b_ataque_tails_y_defecto_8() -> Variant:
	# 1. Tails volando debajo antes de soltar -> herido, Spiker B vivo.
	var sb1 := SpikerB.create(1, "spikerB", 600, 740)
	var lv1 := _lv([sb1])
	var t1 := lv1.add_player(ReplayInput.new(), 600, 755, C.CHARACTER_TAILS)
	t1.grounded = false
	t1.rings = 5
	(t1.character as TailsMoves).flight.active = true
	lv1.tick()
	var before_drop := [t1.hurt, sb1.dead]
	lv1.free()

	# 2. Tails volando debajo tras soltar -> destruye Spiker B.
	var sb2 := SpikerB.create(2, "spikerB", 600, 740)
	sb2.dropped = true
	var lv2 := _lv([sb2])
	var t2 := lv2.add_player(ReplayInput.new(), 600, 755, C.CHARACTER_TAILS)
	t2.grounded = false
	(t2.character as TailsMoves).flight.active = true
	lv2.tick()
	var after_drop := [t2.hurt, sb2.dead]
	lv2.free()

	# 3. Defecto 8: activar y destruir Spiker B no afecta a Spiker A.
	var sa := SpikerA.create(3, "spikerA", 900, 740)
	var sb3 := SpikerB.create(4, "spikerB", 600, 740)
	var lv3 := _lv([sa, sb3])
	_falling_ball(lv3, 600, 730, 0x200)
	lv3.tick()
	var def8 := [sb3.dead, sa.dead, sa.active, sa.x, sa.y]
	lv3.free()

	if before_drop != [true, false]:
		return "Tails antes de soltar: %s" % str(before_drop)
	if after_drop != [false, true]:
		return "Tails tras soltar: %s" % str(after_drop)
	if def8 != [true, false, true, 900, 740]:
		return "defecto 8 (Spiker B afectó a Spiker A): %s" % str(def8)
	return true


## Carga real de los layouts de Peak Panic Acto 1 y Acto 2.
func test_carga_layouts_act1_y_act2() -> Variant:
	var r1 := ObjectLoader.load_layout("res://assets/peak_panic/layout/act1.json")
	var r2 := ObjectLoader.load_layout("res://assets/peak_panic/layout/act2.json")
	if not r1.ok or not r2.ok:
		return "no cargó layout (act1=%s act2=%s)" % [str(r1.ok), str(r2.ok)]
	var a1_a := 0
	var a1_b := 0
	for b: Badnik in r1.badniks:
		if b is SpikerA:
			a1_a += 1
		elif b is SpikerB:
			a1_b += 1
	var a2_a := 0
	var a2_b := 0
	for b: Badnik in r2.badniks:
		if b is SpikerA:
			a2_a += 1
		elif b is SpikerB:
			a2_b += 1
	if [a1_a, a1_b] != [6, 5]:
		return "Acto 1: spikerA=%d spikerB=%d" % [a1_a, a1_b]
	if [a2_a, a2_b] != [6, 7]:
		return "Acto 2: spikerA=%d spikerB=%d" % [a2_a, a2_b]
	return true
