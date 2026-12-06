extends RefCounted
## Bloque A9: Lamp Post de Final Fall (#13, #1924-1928).
##
## Mapa común: 128 x 64 celdas, superficie y = 800, borde inferior 1024. El
## poste (30 x 64, hotspot [15, 63]) apoyado en y_layout = 800 tiene centro
## y = 769 (ObjectLoader: y_layout - 31) y pie 800 (foot_y = y + 31).

const C := preload("res://engine/physics_constants.gd")
const LEVEL_SCENE := preload("res://engine/level/level.tscn")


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
	if data != [5, 400, 784, 0, 10]:
		return "checkpoint: %s" % str(data)
	return true


## #13: con 25 anillos o más y Timer > 3000 ms (> 180 ticks a 60 Hz) la señal
## bonus_star sale en (400, 800 - 77); con tick_count <= 180 o rings < 25 no sale.
func test_lamp_post_estrella_bonus() -> Variant:
	var lp_early := LampPost.create(5, "Lamp Post", 400, 769)
	var early_stars := []
	lp_early.bonus_star.connect(func(_l: LampPost, _q: Player, pos: Vector2i) -> void: early_stars.append(pos))
	var lv_early := _lv([lp_early])
	lv_early.tick_count = 180
	var p_early := _standing(lv_early, 400)
	p_early.rings = 25
	lv_early.tick()
	lv_early.free()

	var lp_low := LampPost.create(7, "Lamp Post", 400, 769)
	var low_stars := []
	lp_low.bonus_star.connect(func(_l: LampPost, _q: Player, pos: Vector2i) -> void: low_stars.append(pos))
	var lv_low := _lv([lp_low])
	lv_low.tick_count = 181
	var p_low := _standing(lv_low, 400)
	p_low.rings = 24
	lv_low.tick()
	lv_low.free()

	var lp := LampPost.create(6, "Lamp Post", 400, 769)
	var stars := []
	lp.bonus_star.connect(func(_l: LampPost, _q: Player, pos: Vector2i) -> void: stars.append(pos))
	var lv := _lv([lp])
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


## Muere después de encender el poste (KillCharacter, mismo recorrido que
## test_a7_dano: reaparece en el tick 154). Reaparece en el checkpoint con 0
## anillos, no en start_position, y el poste no se vuelve a encender.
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
	_ticks(lv, 153)
	var before := [p.gone]
	lv.tick()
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
