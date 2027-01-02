extends RefCounted
## Bloque A9: Lamp Post de Final Fall (#13, #1924-1928).
##
## Mapa común: 128 x 64 celdas, superficie y = 800, borde inferior 1024. El
## poste (30 x 64, hotspot [15, 63]) apoyado en y_layout = 800 tiene centro
## y = 769 (ObjectLoader: y_layout - 31) y pie 800 (foot_y = y + 31).

const C := preload("res://engine/physics_constants.gd")
const LEVEL_SCENE := preload("res://engine/simulation/level/level.tscn")


static func _lv(lamps: Array) -> Level:
	var lv: Level = LEVEL_SCENE.instantiate()
	lv.screen_size_override = Vector2i(320, 224)
	var m := LevelCollisionMap.create(128, 64)
	var full := m.add_tile(TileCollision.make_full())
	m.fill_rect(0, 50, 128, 14, full)
	lv.load_map(m)
	lv.set_objects([], [], [], [], [], [], lamps)
	return lv


static func _standing(lv: Level, x: int) -> Player:
	var p := lv.add_player(ReplayInput.new(), x, 780)
	p.grounded = true
	p.ground_angle = 0
	p.xsp = 0
	p.ysp = 0
	p.gsp = 0
	return p


static func _ticks(lv: Level, n: int) -> void:
	for i in n:
		lv.tick()


## Tope de ticks de una muerte con su cuenta de reaparición.
const RESPAWN_LIMIT := 400


## Avanza hasta que p reaparece (o hasta el tope) y devuelve los ticks gastados.
static func _until_respawn(lv: Level, p: Player) -> int:
	var n := 0
	while p.dead and n < RESPAWN_LIMIT:
		lv.tick()
		n += 1
	return n


## De pie sobre el poste en (400, 769): dx 0, dy 11 (< $28). Tick 1: guarda
## x 400, y = pie 800 - 16 = 784, tiempo 0 (tick_count antes del incremento al
## final de tick) y 10 anillos. Con menos de 25 anillos no hay estrella. Lejos
## del poste (x 300) no se enciende.
func test_lamp_post_guarda_checkpoint() -> Variant:
	var lp := LampPost.create(5, "Lamp Post", 400, 769)
	var lit := []
	var stars := []
	lp.activated.connect(func(_l: LampPost, q: Player) -> void: lit.append(q))
	lp.bonus_star.connect(func(_l: LampPost, _q: Player, pos: Vector2i) -> void: stars.append(pos))
	var lv := _lv([lp])
	var other := _standing(lv, 300)
	var p := _standing(lv, 400)
	p.rings = 10
	lv.tick()
	_ticks(lv, 5)
	var cp: LampPost.Checkpoint = lv.checkpoints.get(p.get_instance_id())
	var r := [lit.size(), stars.size(), lp.is_lit(p), lp.is_lit(other),
		lv.checkpoints.has(other.get_instance_id())]
	var data := [] if cp == null else [cp.lamp_id, cp.x, cp.y, cp.time, cp.rings]
	lv.free()
	if r != [1, 0, true, false, false]:
		return "encendido: %s" % str(r)
	if data != [5, 400, 784, 1, 10]:
		return "checkpoint: %s" % str(data)
	return true


## #13: con 25 anillos o más y Timer > 3000 ms (> 180 ticks a 60 Hz) la señal
## bonus_star sale en (400, 800 - 77); con tick_count <= 180 o rings < 25 no sale.
func test_lamp_post_estrella_bonus() -> Variant:
	var lp_early := LampPost.create(5, "Lamp Post", 400, 769)
	var early_stars := []
	lp_early.bonus_star.connect(func(_l: LampPost, _q: Player, pos: Vector2i) -> void: early_stars.append(pos))
	var lv_early := _lv([lp_early])
	lv_early.save_state.emeralds = 1
	lv_early.tick_count = 180
	var p_early := _standing(lv_early, 400)
	p_early.rings = 25
	lv_early.tick()
	lv_early.free()

	var lp_low := LampPost.create(7, "Lamp Post", 400, 769)
	var low_stars := []
	lp_low.bonus_star.connect(func(_l: LampPost, _q: Player, pos: Vector2i) -> void: low_stars.append(pos))
	var lv_low := _lv([lp_low])
	lv_low.save_state.emeralds = 1
	lv_low.tick_count = 181
	var p_low := _standing(lv_low, 400)
	p_low.rings = 24
	lv_low.tick()
	lv_low.free()

	var lp := LampPost.create(6, "Lamp Post", 400, 769)
	var stars := []
	lp.bonus_star.connect(func(_l: LampPost, _q: Player, pos: Vector2i) -> void: stars.append(pos))
	var lv := _lv([lp])
	lv.save_state.emeralds = 1
	lv.tick_count = 181
	var p := _standing(lv, 400)
	p.rings = 25
	lv.tick()
	lv.free()
	if not early_stars.is_empty():
		return "no debía emitir con tick_count 180: %s" % str(early_stars)
	if not low_stars.is_empty():
		return "no debía emitir con 24 anillos: %s" % str(low_stars)
	if stars != [Vector2i(400, 723)]:
		return "estrella: %s" % str(stars)
	return true


## Carga real de FF1 (id 82, y_layout = 1083): foot_y() = 1083 y cp.y = 1067
## (Y('Lamp Post') - 16 en #1926/#1927).
func test_lamp_post_ff1_id_82() -> Variant:
	var res := ObjectLoader.load_layout("res://assets/final_fall/layout/act1.json")
	if not res.ok:
		return "no cargó act1"
	var lp82: LampPost = null
	for lp: LampPost in res.lamp_posts:
		if lp.id == 82:
			lp82 = lp
			break
	if lp82 == null:
		return "no se encontró Lamp Post id 82 en act1"
	var lv := _lv([lp82])
	var p := _standing(lv, 400)
	lp82.activate(p, lv)
	var cp: LampPost.Checkpoint = lv.checkpoints.get(p.get_instance_id())
	var fy := lp82.foot_y()
	var cp_y := -1 if cp == null else cp.y
	lv.free()
	if fy != 1083 or cp_y != 1067:
		return "FF1 id 82: foot_y=%d cp.y=%d (esperado 1083, 1067)" % [fy, cp_y]
	return true


## Muere después de encender el poste (KillCharacter). Reaparece en el checkpoint
## con 0 anillos, no en start_position, y el poste no se vuelve a encender.
func test_lamp_post_reaparicion() -> Variant:
	var lp := LampPost.create(5, "Lamp Post", 400, 769)
	var lit := []
	lp.activated.connect(func(_l: LampPost, q: Player) -> void: lit.append(q))
	var lv := _lv([lp])
	lv.start_position = Vector2i(100, 780)
	var p := _standing(lv, 400)
	p.rings = 10
	lv.tick()
	p.rings = 0
	PlayerHealth.kill(p)
	var before := []
	var waited := 0
	while p.dead and waited < RESPAWN_LIMIT:
		before = [p.gone]
		lv.tick()
		waited += 1
	var after := [p.dead, p.gone, p.pixel_x(), p.rings, lit.size()]
	_ticks(lv, 10)
	var settled := [p.grounded, p.pixel_y(), lit.size()]
	lv.free()
	if before != [true]:
		return "antes de reaparecer: %s" % str(before)
	if after != [false, false, 400, 0, 1]:
		return "al reaparecer: %s" % str(after)
	if settled[0] != true or settled[1] != 780 or settled[2] != 1:
		return "después: %s" % str(settled)
	return true


## Tocar un segundo Lamp Post sobrescribe el checkpoint del jugador.
func test_lamp_post_segundo_sobrescribe_checkpoint() -> Variant:
	var lp1 := LampPost.create(5, "Lamp Post", 400, 769)
	var lp2 := LampPost.create(6, "Lamp Post", 600, 769)
	var lv := _lv([lp1, lp2])
	lv.start_position = Vector2i(100, 780)
	var p := _standing(lv, 400)
	lv.tick()
	var cp1: LampPost.Checkpoint = lv.checkpoints.get(p.get_instance_id())
	var first := [] if cp1 == null else [cp1.lamp_id, cp1.x]
	p.set_pixel_position(600, 780)
	lv.tick()
	var cp2: LampPost.Checkpoint = lv.checkpoints.get(p.get_instance_id())
	var second := [] if cp2 == null else [cp2.lamp_id, cp2.x]
	PlayerHealth.kill(p)
	_ticks(lv, 154)
	var respawn_x := p.pixel_x()
	lv.free()
	if first != [5, 400]:
		return "primer poste: %s" % str(first)
	if second != [6, 600]:
		return "segundo poste: %s" % str(second)
	if respawn_x != 600:
		return "reaparición en segundo poste: x=%d" % respawn_x
	return true


## Dos jugadores activan postes distintos y cada uno reaparece en el suyo.
func test_lamp_post_dos_jugadores_reaparecen_en_su_poste() -> Variant:
	var lp1 := LampPost.create(5, "Lamp Post", 400, 769)
	var lp2 := LampPost.create(6, "Lamp Post", 600, 769)
	var lv := _lv([lp1, lp2])
	lv.start_position = Vector2i(100, 780)
	var p1 := _standing(lv, 400)
	var p2 := _standing(lv, 600)
	lv.tick()
	PlayerHealth.kill(p1)
	PlayerHealth.kill(p2)
	_ticks(lv, 154)
	var r := [p1.dead, p1.gone, p1.pixel_x(), p2.dead, p2.gone, p2.pixel_x()]
	lv.free()
	if r != [false, false, 400, false, false, 600]:
		return "dos jugadores: %s" % str(r)
	return true


## A9e (a): el reloj del acto sube 1 por tick, no sube con el jugador muerto
## y se reinicia a 0 en set_objects().
func test_reloj_sube_y_para_al_morir() -> Variant:
	var lv := _lv([])
	var p := _standing(lv, 300)
	var t0 := p.act_time
	_ticks(lv, 10)
	var t_alive := [p.act_time, lv.tick_count]
	PlayerHealth.kill(p)
	_ticks(lv, 50)
	var t_dead := [p.act_time, lv.tick_count]
	lv.set_objects([], [], [])
	var t_reset := p.act_time
	lv.free()
	if t0 != 0:
		return "inicio: %d" % t0
	if t_alive != [10, 10]:
		return "vivo: %s" % str(t_alive)
	if t_dead != [10, 60]:
		return "muerto: %s" % str(t_dead)
	if t_reset != 0:
		return "tras set_objects: %d" % t_reset
	return true


## A9e (b): muerte normal tras tocar un poste en el tick 601 (act_time == 601)
## reaparece con act_time == 601 y sigue contando en el tick siguiente.
func test_reloj_muerte_normal_restaura_checkpoint() -> Variant:
	var lp := LampPost.create(5, "Lamp Post", 400, 769)
	var lv := _lv([lp])
	lv.start_position = Vector2i(100, 780)
	var p := _standing(lv, 200)
	_ticks(lv, 600)
	var before_touch := p.act_time
	p.set_pixel_position(400, 780)
	lv.tick()
	var cp: LampPost.Checkpoint = lv.checkpoints.get(p.get_instance_id())
	var saved_time := -1 if cp == null else cp.time
	_ticks(lv, 20)
	var before_kill := p.act_time
	PlayerHealth.kill(p)
	_until_respawn(lv, p)
	var at_respawn := [p.dead, p.pixel_x(), p.act_time, p.time_over]
	lv.tick()
	var after_one := p.act_time
	lv.free()
	if before_touch != 600 or saved_time != 601 or before_kill != 621:
		return "antes de morir: touch=%d cp=%d kill=%d" % [before_touch, saved_time, before_kill]
	if at_respawn != [false, 400, 601, false]:
		return "al reaparecer: %s" % str(at_respawn)
	if after_one != 602:
		return "tick siguiente: %d" % after_one
	return true


## A9e (c): muerte normal sin poste reaparece en start_position con act_time == 0.
func test_reloj_muerte_normal_sin_poste_reinicia() -> Variant:
	var lv := _lv([])
	lv.start_position = Vector2i(100, 780)
	var p := _standing(lv, 300)
	_ticks(lv, 250)
	PlayerHealth.kill(p)
	_until_respawn(lv, p)
	var r := [p.dead, p.pixel_x(), p.act_time, p.time_over]
	lv.free()
	if r != [false, 100, 0, false]:
		return "sin poste: %s" % str(r)
	return true


## A9e (d): Time Over con poste tocado muere en el tick exacto TIME_OVER_TICKS
## (sin derramar anillos) y reaparece en el poste con act_time == 0.
func test_reloj_time_over_con_poste_reinicia_a_cero() -> Variant:
	var lp := LampPost.create(5, "Lamp Post", 400, 769)
	var lv := _lv([lp])
	lv.start_position = Vector2i(100, 780)
	var p := _standing(lv, 200)
	_ticks(lv, 600)
	p.set_pixel_position(400, 780)
	p.rings = 15
	lv.tick()
	p.act_time = C.TIME_OVER_TICKS - 2
	lv.tick()
	var before_limit := [p.act_time, p.dead, p.time_over]
	lv.tick()
	var at_limit := [p.act_time, p.dead, p.time_over, lv.lost_rings.is_empty(), p.ysp]
	_until_respawn(lv, p)
	var at_respawn := [p.dead, p.pixel_x(), p.act_time, p.time_over]
	lv.free()
	if before_limit != [C.TIME_OVER_TICKS - 1, false, false]:
		return "antes del límite: %s" % str(before_limit)
	if at_limit != [C.TIME_OVER_TICKS, true, true, true, C.DEATH_Y_VEL]:
		return "en TIME_OVER_TICKS: %s" % str(at_limit)
	if at_respawn != [false, 400, 0, false]:
		return "al reaparecer tras Time Over: %s" % str(at_respawn)
	return true


## A9e (e): dos jugadores tienen relojes independientes; Time Over o muerte de
## uno no altera el act_time del otro.
func test_reloj_dos_jugadores_independientes() -> Variant:
	var lv := _lv([])
	lv.start_position = Vector2i(100, 780)
	var p1 := _standing(lv, 300)
	var p2 := _standing(lv, 500)
	_ticks(lv, 100)
	p1.act_time = C.TIME_OVER_TICKS - 1
	lv.tick()
	var at_to := [p1.dead, p1.time_over, p1.act_time, p2.dead, p2.time_over, p2.act_time]
	var waited := _until_respawn(lv, p1)
	var after_p1 := [p1.dead, p1.act_time, p2.dead, p2.act_time]
	# p2 cuenta los 101 ticks de antes y todos los de la muerte de p1.
	var p2_time := 101 + waited
	PlayerHealth.kill(p2)
	_ticks(lv, 10)
	var after_p2_kill := [p1.act_time, p2.dead, p2.act_time]
	lv.free()
	if at_to != [true, true, C.TIME_OVER_TICKS, false, false, 101]:
		return "en Time Over de p1: %s" % str(at_to)
	if after_p1 != [false, 0, false, p2_time]:
		return "tras reaparición de p1: %s" % str(after_p1)
	if after_p2_kill != [10, true, p2_time]:
		return "tras muerte de p2: %s" % str(after_p2_kill)
	return true


## A9e (f): Level.tick_count sigue subiendo 1 por tick de simulación aunque el
## jugador muera o reaparezca.
func test_reloj_no_altera_tick_count() -> Variant:
	var lv := _lv([])
	lv.start_position = Vector2i(100, 780)
	var p := _standing(lv, 300)
	_ticks(lv, 50)
	PlayerHealth.kill(p)
	var waited := _until_respawn(lv, p)
	var r := [lv.tick_count, p.act_time]
	lv.free()
	if r != [50 + waited, 0]:
		return "tick_count vs act_time: %s" % str(r)
	return true


## A9h (1): mientras el jugador se ahoga (p.drowning), el reloj se detiene,
## no dispara Time Over y el ahogo termina en muerte normal restaurando cp.time.
func test_reloj_se_detiene_al_ahogarse() -> Variant:
	var lp := LampPost.create(5, "Lamp Post", 400, 769)
	var lv := _lv([lp])
	lv.start_position = Vector2i(100, 780)
	var p := _standing(lv, 200)
	_ticks(lv, 200)
	p.set_pixel_position(400, 780)
	lv.tick()
	var cp: LampPost.Checkpoint = lv.checkpoints.get(p.get_instance_id())
	if cp == null or cp.time <= 0:
		lv.free()
		return "poste no guardó tiempo: %s" % str(cp)
	var saved_time := cp.time
	PlayerWater.drown(p)
	p.act_time = C.TIME_OVER_TICKS - 1
	lv.tick()
	var after_one := [p.act_time, p.time_over, p.dead, p.drowning]
	var saw_dead := false
	var saw_time_over := false
	var respawned := false
	for _i in 400:
		lv.tick()
		if p.time_over:
			saw_time_over = true
		if p.dead:
			saw_dead = true
		elif saw_dead and not p.gone and not p.drowning:
			respawned = true
			break
	var at_respawn := [respawned, saw_dead, saw_time_over, p.pixel_x(), p.act_time, p.time_over]
	lv.free()
	if after_one != [C.TIME_OVER_TICKS - 1, false, false, true]:
		return "tras 1 tick de ahogo: %s" % str(after_one)
	if at_respawn != [true, true, false, 400, saved_time, false]:
		return "al reaparecer tras ahogo: %s (esperado cp.time=%d)" % [str(at_respawn), saved_time]
	return true


## A9h (3): Time Over mata ignorando escudo, invincible, invulnerable_time y
## hurt, sin derramar anillos (lost_rings == 0) y con time_over == true.
func test_reloj_time_over_mata_con_protecciones() -> Variant:
	var cases := ["shield", "invincible", "invulnerable", "hurt"]
	for kind: String in cases:
		var lv := _lv([])
		lv.start_position = Vector2i(100, 780)
		var p := _standing(lv, 300)
		p.rings = 15
		match kind:
			"shield":
				p.shield = PlayerHealth.SHIELD_NORMAL
			"invincible":
				PlayerHealth.give_invincibility(p)
			"invulnerable":
				p.invulnerable_time = 60
			"hurt":
				p.hurt = true
				p.grounded = false
				p.ysp = -512
		p.act_time = C.TIME_OVER_TICKS - 1
		lv.tick()
		var r := [p.dead, p.time_over, lv.lost_rings.size(), p.ysp]
		lv.free()
		if r != [true, true, 0, C.DEATH_Y_VEL]:
			return "caso %s: %s" % [kind, str(r)]
	return true
