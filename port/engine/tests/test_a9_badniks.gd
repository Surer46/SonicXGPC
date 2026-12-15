extends RefCounted
## Bloque A9: badniks de Final Fall (regla común de Badnik y cada tipo).
##
## Mapa común (el de test_a7_objetos): 128 x 64 celdas, superficie y = 800.
## De pie el jugador queda en y = 780. El Motobug (y_radius 12) apoyado en el
## suelo tiene centro y = 787 (último píxel libre 799 - 12).

const C := preload("res://engine/physics_constants.gd")
const LEVEL_SCENE := preload("res://engine/simulation/level/level.tscn")


static func _lv(badniks: Array) -> Level:
	var lv: Level = LEVEL_SCENE.instantiate()
	lv.screen_size_override = Vector2i(320, 224)
	var m := LevelCollisionMap.create(128, 64)
	var full := m.add_tile(TileCollision.make_full())
	m.fill_rect(0, 50, 128, 14, full)
	lv.load_map(m)
	lv.set_objects([], [], [], [], [], badniks)
	return lv


## Jugador de pie y quieto en (x, 780).
static func _standing(lv: Level, x: int) -> Player:
	var p := lv.add_player(ReplayInput.new(), x, 780)
	p.grounded = true
	p.ground_angle = 0
	p.xsp = 0
	p.ysp = 0
	p.gsp = 0
	return p


## Jugador en el aire, hecho bola y cayendo a ysp.
static func _falling_ball(lv: Level, x: int, y: int, ysp: int) -> Player:
	var p := lv.add_player(ReplayInput.new(), x, y)
	p.grounded = false
	p.jumping = true
	p.rolling = true
	p.xsp = 0
	p.ysp = ysp
	p.gsp = 0
	return p


static func _ticks(lv: Level, n: int) -> void:
	for i in n:
		lv.tick()


# --- Motobug -----------------------------------------------------------------

## x = 600 + MOTOBUG_SWAY_OFFSETS[D / 2], D += 2 por tick: tick 1 -> D 2 -> 629;
## tick 45 -> D 90 -> 600; tick 60 -> D 120 -> 585; tick 90 -> D 180 -> 570;
## tick 120 -> D 240 -> 585; tick 180 -> D 0 -> 630. Jugador en x = 300: fuera
## de rango (|dx| >= 270), no se para nunca. y queda en 787 (TileSensor, suelo plano).
func test_motobug_movimiento() -> Variant:
	var mb := Motobug.create(1, "HazardEnemy_Test 2", 600, 787)
	var lv := _lv([mb])
	_standing(lv, 300)
	lv.tick()
	var t1 := [mb.x, mb.y, mb.facing_left]
	_ticks(lv, 44)
	var t45 := [mb.x, mb.facing_left]
	_ticks(lv, 15)
	var t60 := [mb.x, mb.phase * 2]
	_ticks(lv, 30)
	var t90 := [mb.x, mb.y]
	_ticks(lv, 30)
	var t120 := [mb.x, mb.phase * 2]
	_ticks(lv, 60)
	var t180 := [mb.x, mb.facing_left, mb.stopped(), mb.dead]
	lv.free()
	if t1 != [629, 787, false]:
		return "tick 1: %s" % str(t1)
	if t45 != [600, true]:
		return "tick 45: %s" % str(t45)
	if t60 != [585, 120]:
		return "tick 60: %s" % str(t60)
	if t90 != [570, 787]:
		return "tick 90: %s" % str(t90)
	if t120 != [585, 240]:
		return "tick 120: %s" % str(t120)
	if t180 != [630, false, false, false]:
		return "tick 180: %s" % str(t180)
	return true


## Jugador más cercano en x = 540 (el otro en 300): |dx| entre 30 y 90 < 100,
## |dy| = 8 < 60, sin tocarlo (dx de choque mínimo 570 - 21 - 532 = 17 > 16).
## E llega a 40 en el tick 40 (D = 80 -> int(5.209) = 5 -> x 605) y se para:
## x no cambia en los 30 ticks siguientes.
func test_motobug_se_para_con_el_mas_cercano() -> Variant:
	var mb := Motobug.create(1, "HazardEnemy_Test 2", 600, 788)
	var lv := _lv([mb])
	var far := _standing(lv, 300)
	var near := _standing(lv, 540)
	var nearest := mb.nearest_player(lv)
	_ticks(lv, 39)
	var t39 := [mb.stopped(), mb.near_count]
	lv.tick()
	var t40 := [mb.stopped(), mb.x]
	_ticks(lv, 30)
	var t70 := [mb.stopped(), mb.x, near.hurt, far.hurt]
	lv.free()
	if nearest != near:
		return "nearest_player no es el de x = 540"
	if t39 != [false, 39]:
		return "tick 39: %s" % str(t39)
	if t40 != [true, 605]:
		return "tick 40: %s" % str(t40)
	if t70 != [true, 605, false, false]:
		return "tick 70: %s" % str(t70)
	return true


## #2184-2187: Motobug parado suma +1 a far_count por cada eje fuera de rango
## (60 ticks si falla 1 eje, 30 ticks si fallan X e Y a la vez).
func test_motobug_reanuda_por_ejes_fuera() -> Variant:
	# 1 eje fuera (|dx| = 200 >= 100, |dy| = 7 < 60) -> reanuda en tick 60.
	var mb1 := Motobug.create(1, "HazardEnemy_Test 2", 600, 787)
	mb1.near_count = C.MOTOBUG_STOP_COUNT
	var lv1 := _lv([mb1])
	_standing(lv1, 400)
	_ticks(lv1, 59)
	var one_59 := [mb1.stopped(), mb1.far_count]
	lv1.tick()
	var one_60 := [mb1.stopped(), mb1.far_count]
	lv1.free()

	# 2 ejes fuera (|dx| = 200 >= 100, |dy| = 287 >= 60) -> +2/tick -> tick 30.
	var mb2 := Motobug.create(2, "HazardEnemy_Test 2", 600, 787)
	mb2.near_count = C.MOTOBUG_STOP_COUNT
	var lv2 := _lv([mb2])
	var p2 := _falling_ball(lv2, 400, 500, 0)
	p2.grounded = true
	_ticks(lv2, 29)
	var two_29 := [mb2.stopped(), mb2.far_count]
	lv2.tick()
	var two_30 := [mb2.stopped(), mb2.far_count]
	lv2.free()

	if one_59 != [true, 59] or one_60 != [false, 0]:
		return "1 eje: %s -> %s" % [str(one_59), str(one_60)]
	if two_29 != [true, 58] or two_30 != [false, 0]:
		return "2 ejes: %s -> %s" % [str(two_29), str(two_30)]
	return true


## Bola cayendo (ysp $200) sobre el Motobug en movimiento (!animation(1), #2174 negada)
## en (600, 788). Rebote del original: ysp = min(-$500, -ysp) -> -$500. Motobug da
## 100 fijos inmediatos y no entra en la cadena (chain_bonus = 0).
func test_motobug_destruido_al_saltar() -> Variant:
	var mb := Motobug.create(1, "HazardEnemy_Test 2", 600, 788)
	var got := []
	mb.destroyed.connect(func(b: Badnik, pts: int, by: Player) -> void: got.append([b, pts, by]))
	var lv := _lv([mb])
	var p := _falling_ball(lv, 600, 770, 0x200)
	lv.tick()
	var r := [mb.dead, mb.touchable(), p.score, p.chain_bonus, p.ysp, p.hurt]
	var sig_ok: bool = got.size() == 1 and got[0][0] == mb and got[0][1] == 100 and got[0][2] == p
	var sig_str := str(got)
	# Rompe el ciclo RefCounted: mb -> señal -> closure -> got -> mb.
	got.clear()
	lv.free()
	if r != [true, false, 100, 0, C.BADNIK_BOUNCE_MIN_Y, false]:
		return "tras el choque: %s" % str(r)
	if not sig_ok:
		return "señal destroyed: %s" % sig_str
	return true


## Reglas de contacto del Motobug (#2170-2174, #2174 negada):
## - En movimiento (!anim1): muere al atacar con +100 y rebote (#2174 negada);
##   sin atacar en el aire no daña ni muere; invencible lo mata (#2171).
## - Parado (anim1): nunca muere salvo invencible (#2171). Con G >= 0 hace de
##   bumper (G = -4, #2173); rodando en suelo invierte B (#2172) sin morir;
##   en suelo sin rodar daña (#2170).
func test_motobug_contacto_original() -> Variant:
	# 1) En movimiento, jugador cayendo sin rodar: ni daña ni muere.
	var mb1 := Motobug.create(1, "HazardEnemy_Test 2", 600, 788)
	var lv1 := _lv([mb1])
	var p1 := _falling_ball(lv1, 600, 770, 0x200)
	p1.rolling = false
	p1.rings = 5
	lv1.tick()
	var air_moving := [p1.hurt, mb1.dead, p1.ysp > 0]
	lv1.free()

	# 2) En movimiento, jugador rodando cayendo: muere con +100 y rebote (#2174 negada).
	var mb2 := Motobug.create(2, "HazardEnemy_Test 2", 600, 788)
	var lv2 := _lv([mb2])
	var p2 := _falling_ball(lv2, 600, 770, 0x200)
	lv2.tick()
	var roll_moving := [p2.hurt, mb2.dead, p2.score, p2.ysp]
	lv2.free()

	# 3) Parado, jugador en el aire sin rodar cayendo: bumper G = -4 (#2173).
	var mb3 := Motobug.create(3, "HazardEnemy_Test 2", 600, 788)
	mb3.near_count = C.MOTOBUG_STOP_COUNT
	var lv3 := _lv([mb3])
	var p3 := _falling_ball(lv3, 600, 770, 0x200)
	p3.rolling = false
	p3.rings = 5
	lv3.tick()
	var bumper := [p3.hurt, mb3.dead, p3.ysp]
	lv3.free()

	# 4) Invencible: muere con +100 tanto en movimiento como parado (#2171).
	var mb4 := Motobug.create(4, "HazardEnemy_Test 2", 600, 788)
	var lv4 := _lv([mb4])
	var p4 := _standing(lv4, 625)
	p4.invincible = true
	lv4.tick()
	var inv_moving := [mb4.dead, p4.score, p4.chain_bonus, p4.hurt]
	lv4.free()

	var mb4b := Motobug.create(40, "HazardEnemy_Test 2", 600, 788)
	mb4b.near_count = C.MOTOBUG_STOP_COUNT
	var lv4b := _lv([mb4b])
	var p4b := _standing(lv4b, 625)
	p4b.invincible = true
	lv4b.tick()
	var inv_stopped := [mb4b.dead, p4b.score, p4b.chain_bonus, p4b.hurt]
	lv4b.free()

	# 5) Parado, rodando en suelo: invierte xsp/gsp (#2172), bumper (#2173) y NO muere.
	var mb5 := Motobug.create(5, "HazardEnemy_Test 2", 600, 788)
	mb5.near_count = C.MOTOBUG_STOP_COUNT
	var lv5 := _lv([mb5])
	var p5 := _standing(lv5, 575)
	p5.rolling = true
	p5.gsp = 0x400
	p5.xsp = 0x400
	lv5.tick()
	var ground_roll := [mb5.dead, p5.score, p5.xsp < 0, p5.gsp < 0, p5.ysp]
	lv5.free()

	# 6) Parado, en suelo sin rodar: daña por #2170 (no bumper #2173).
	var mb6 := Motobug.create(6, "HazardEnemy_Test 2", 600, 788)
	mb6.near_count = C.MOTOBUG_STOP_COUNT
	var lv6 := _lv([mb6])
	var p6 := _standing(lv6, 625)
	p6.rings = 5
	lv6.tick()
	var stopped_ground_hurt := [p6.hurt, mb6.dead, p6.score]
	lv6.free()

	# 7) En movimiento, rodando en suelo: muere con +100 (#2174 negada), sin invertir xsp/gsp.
	var mb7 := Motobug.create(7, "HazardEnemy_Test 2", 600, 788)
	var lv7 := _lv([mb7])
	var p7 := _standing(lv7, 575)
	p7.rolling = true
	p7.gsp = 0x400
	p7.xsp = 0x400
	lv7.tick()
	var moving_ground_roll := [mb7.dead, p7.score, p7.hurt, p7.xsp > 0, p7.gsp > 0]
	lv7.free()

	# 8) Parado, en el aire sin rodar y subiendo (ysp < 0): sin bumper (#2173).
	var mb8 := Motobug.create(8, "HazardEnemy_Test 2", 600, 788)
	mb8.near_count = C.MOTOBUG_STOP_COUNT
	var lv8 := _lv([mb8])
	var p8 := _falling_ball(lv8, 600, 770, -0x200)
	p8.rolling = false
	p8.rings = 5
	lv8.tick()
	var stopped_air_rising := [p8.hurt, mb8.dead, p8.ysp]
	lv8.free()

	# 9) Parado, jugador rodando cayendo: bumper G = -4 (#2173) y NO muere (#2174 negada).
	var mb9 := Motobug.create(9, "HazardEnemy_Test 2", 600, 788)
	mb9.near_count = C.MOTOBUG_STOP_COUNT
	var lv9 := _lv([mb9])
	var p9 := _falling_ball(lv9, 600, 770, 0x200)
	lv9.tick()
	var stopped_air_roll := [p9.hurt, mb9.dead, p9.score, p9.ysp]
	lv9.free()

	if air_moving != [false, false, true]:
		return "aire moviendo: %s" % str(air_moving)
	if roll_moving != [false, true, 100, C.BADNIK_BOUNCE_MIN_Y]:
		return "rodando moviendo: %s" % str(roll_moving)
	if bumper != [false, false, C.MOTOBUG_BUMPER_Y]:
		return "bumper: %s" % str(bumper)
	if inv_moving != [true, 100, 0, false]:
		return "invencible moviendo: %s" % str(inv_moving)
	if inv_stopped != [true, 100, 0, false]:
		return "invencible parado: %s" % str(inv_stopped)
	if ground_roll != [false, 0, true, true, C.MOTOBUG_BUMPER_Y]:
		return "parado rodando en suelo: %s" % str(ground_roll)
	if stopped_ground_hurt != [true, false, 0]:
		return "parado suelo sin rodar: %s" % str(stopped_ground_hurt)
	if moving_ground_roll != [true, 100, false, true, true]:
		return "moviendo rodando en suelo: %s" % str(moving_ground_roll)
	if stopped_air_rising != [false, false, -0x200 + C.GRAVITY]:
		return "parado aire subiendo: %s" % str(stopped_air_rising)
	if stopped_air_roll != [false, false, 0, C.MOTOBUG_BUMPER_Y]:
		return "parado rodando cayendo: %s" % str(stopped_air_roll)
	return true


## Rebote del original: G = min(-5, -G) en subpíxeles.
## $200 -> -$500; $700 -> -$700; -$200 -> -$500.
func test_rebote_badnik_original() -> Variant:
	var lv := _lv([])
	var p := _falling_ball(lv, 600, 500, 0x200)
	var b1 := Crabmeat.create(1, "Badnik_Crabmeat", 600, 520)
	b1.kill_by(p)
	var y1 := p.ysp
	p.ysp = 0x700
	var b2 := Crabmeat.create(2, "Badnik_Crabmeat", 600, 520)
	b2.kill_by(p)
	var y2 := p.ysp
	p.ysp = -0x200
	var b3 := Crabmeat.create(3, "Badnik_Crabmeat", 600, 520)
	b3.kill_by(p)
	var y3 := p.ysp
	lv.free()
	if [y1, y2, y3] != [-0x500, -0x700, -0x500]:
		return "rebotes: %s" % str([y1, y2, y3])
	return true


## De pie en x = 625 sin rodar y con 5 anillos: en el tick 1 el Motobug sigue en
## 600 (TouchResponse va antes de su paso), hay choque (dx = 600 - 21 - 617 =
## -38 >= -42) y HurtCharacter lo empuja a la derecha (x_vel $200, y_vel
## -$400). El Motobug no se destruye.
func test_motobug_dano_de_lado() -> Variant:
	var mb := Motobug.create(1, "HazardEnemy_Test 2", 600, 788)
	var lv := _lv([mb])
	var p := _standing(lv, 625)
	p.rings = 5
	lv.tick()
	var r := [p.hurt, p.dead, p.xsp, p.ysp, mb.dead, p.score]
	lv.free()
	if r != [true, false, 0x200, -0x400, false, 0]:
		return "tras el choque: %s" % str(r)
	return true


## Cadena completa: 6 badniks en el aire -> 100, 200, 500, 1000, 10000 y tope
## 10000 (total 21800) que llegan en el tick 32; Motobug da 100 fijos inmediatos
## y no altera chain_bonus. Al aterrizar chain_bonus vuelve a 0 y el siguiente
## badnik vuelve a dar 100.
func test_cadena_de_puntos() -> Variant:
	var lv := _lv([])
	var p := _falling_ball(lv, 600, 500, 0x200)
	var chain_badniks: Array[Badnik] = [
		Frog.create(1, "Mantis Badnik", 600, 520),
		Butterfly.create(2, "Butterfly", 600, 520),
		Crabmeat.create(3, "Badnik_Crabmeat", 600, 520),
		Buzzbomber.create(4, "Badnik_Buzzbomber", 600, 520),
		ShooterBot.create(5, "Shooter_Bot", 600, 520),
		Crabmeat.create(6, "Badnik_Crabmeat", 600, 520),
	]
	for b: Badnik in chain_badniks:
		b.kill_by(p, lv)
	var queued_pts: Array[int] = []
	for e: Dictionary in lv.pending_scores:
		queued_pts.append(int(e["points"]))
	var before_mb := [p.score, p.chain_bonus]
	var mb := Motobug.create(7, "HazardEnemy_Test 2", 600, 520)
	mb.kill_by(p, lv)
	var after_mb := [p.score, p.chain_bonus]
	_ticks(lv, 31)
	var at_t31 := p.score
	lv.tick()
	var at_t32 := p.score
	p.ysp = 0x400
	_ticks(lv, 60)
	var landed := [p.grounded, p.chain_bonus]
	var after_land := Crabmeat.create(8, "Badnik_Crabmeat", 600, 520)
	after_land.kill_by(p, lv)
	_ticks(lv, 32)
	var reset_chain := [p.chain_bonus, p.score]
	lv.free()
	if queued_pts != [100, 200, 500, 1000, 10000, 10000]:
		return "escalones cadena: %s" % str(queued_pts)
	if before_mb != [0, 6]:
		return "antes motobug: %s" % str(before_mb)
	if after_mb != [100, 6]:
		return "tras motobug: %s" % str(after_mb)
	if at_t31 != 100:
		return "tick 31: %d" % at_t31
	if at_t32 != 21900:
		return "tick 32: %d" % at_t32
	if landed != [true, 0]:
		return "al aterrizar: %s" % str(landed)
	if reset_chain != [1, 22000]:
		return "tras aterrizar (vuelve a 100): %s" % str(reset_chain)
	return true


## Carga real del acto 1: los Motobug del mapa van en badniks y son Motobug.
func test_carga_motobugs_ff1() -> Variant:
	var res := ObjectLoader.load_layout("res://assets/final_fall/layout/act1.json")
	if not res.ok:
		return "no cargó act1"
	var n := 0
	for b: Badnik in res.badniks:
		if b == null:
			return "make_badnik devolvió null"
		if b is Motobug:
			n += 1
	if n != 6:
		return "motobugs: %d" % n
	return true


# --- Crabmeat ----------------------------------------------------------------

## Camina a +1 px/tick hasta limit_right (620), se detiene en pausa y arma
## G = 70 (#1308) con jugador a < 220 px en x (baja a 69 en el mismo tick 20).
## En los 59 ticks siguientes G llega a 10 (0 proyectiles); en los 9 ticks
## siguientes (G de 9 a 1) suelta 9 pares (18 proyectiles), uno por frame; luego
## G llega a 0 y no suelta más. y_radius 15 -> suelo 800 -> y = 784.
func test_crabmeat_movimiento_y_disparo() -> Variant:
	var cm := Crabmeat.create(2, "Badnik_Crabmeat", 600, 784, 580, 620)
	var lv := _lv([cm])
	_standing(lv, 500)
	_ticks(lv, 19)
	var t19 := [cm.x, cm.y, cm.paused(), cm.dir]
	lv.tick()
	var t20 := [cm.x, cm.paused(), cm.dir, cm.fire_counter]
	_ticks(lv, 59)
	var before_burst := [cm.fire_counter, lv.projectiles.size()]
	var counts: Array = []
	for i in 9:
		lv.tick()
		counts.append(lv.projectiles.size())
	lv.tick()
	var after_burst := [cm.fire_counter, lv.projectiles.size(), cm.paused(), cm.dir]
	_ticks(lv, 30)
	var end_pause := [cm.paused(), cm.x]
	lv.tick()
	var after_pause := [cm.paused(), cm.x]
	lv.free()
	if t19 != [619, 784, false, 1]:
		return "tick 19: %s" % str(t19)
	if t20 != [620, true, -1, 69]:
		return "tick 20: %s" % str(t20)
	if before_burst != [10, 0]:
		return "antes ráfaga: %s" % str(before_burst)
	if counts != [2, 4, 6, 8, 10, 12, 14, 16, 18]:
		return "9 pares: %s" % str(counts)
	if after_burst != [0, 18, true, -1]:
		return "tras ráfaga: %s" % str(after_burst)
	if end_pause != [true, 620]:
		return "fin pausa (tick 100 de pausa): %s" % str(end_pause)
	if after_pause != [false, 619]:
		return "tras pausa (tick 101): %s" % str(after_pause)
	return true


## Jugador rodando cayendo sobre el Crabmeat lo destruye; los 100 puntos llegan
## en el tick 32 (#2252-2263).
func test_crabmeat_destruido_al_rodar() -> Variant:
	var cm := Crabmeat.create(2, "Badnik_Crabmeat", 600, 784)
	var lv := _lv([cm])
	var p := _falling_ball(lv, 600, 766, 0x200)
	lv.tick()
	var t1 := [cm.dead, p.score, p.ysp, p.hurt]
	_ticks(lv, 30)
	var t31 := p.score
	lv.tick()
	var t32 := p.score
	lv.free()
	if t1 != [true, 0, C.BADNIK_BOUNCE_MIN_Y, false]:
		return "tick 1: %s" % str(t1)
	if t31 != 0 or t32 != 100:
		return "puntos t31/t32: %s" % str([t31, t32])
	return true


## Jugador de pie sin rodar tocándolo de lado recibe daño.
func test_crabmeat_dano_de_lado() -> Variant:
	var cm := Crabmeat.create(2, "Badnik_Crabmeat", 600, 784)
	var lv := _lv([cm])
	var p := _standing(lv, 625)
	p.rings = 5
	lv.tick()
	var r := [p.hurt, cm.dead, p.score]
	lv.free()
	if r != [true, false, 0]:
		return "daño: %s" % str(r)
	return true


# --- Buzzbomber --------------------------------------------------------------

## #1270-1272: condición asimétrica D = (bx - px) - (by - py) < 4 sin valor
## absoluto.
## - Yendo a la izquierda (dir -1) desde (600, 700) con jugador en (490, 780):
##   D = (x - 490) + 80 >= 80 mientras esté delante -> no dispara nunca.
## - Yendo a la derecha (dir +1) desde (600, 700) con jugador en (685, 780):
##   tick 1 x = 603, D = (603 - 685) - (700 - 780) = -2 < 4 -> FIRING; tras
##   57 ticks dispara bala en (603 + 12, 700 + 20) que avanza (+2, +2) a
##   (617, 722) y sigue volando en AFTER_FIRE.
func test_buzzbomber_movimiento_y_disparo() -> Variant:
	# Asimetría yendo a la izquierda: D siempre >= 80 mientras x > 490.
	var bb_l := Buzzbomber.create(3, "Badnik_Buzzbomber", 600, 700)
	var lv_l := _lv([bb_l])
	_standing(lv_l, 490)
	_ticks(lv_l, 35)
	var left_res := [bb_l.x, bb_l.state, lv_l.projectiles.size()]
	lv_l.free()

	# Yendo a la derecha: entra en FIRING en tick 1.
	var bb := Buzzbomber.create(4, "Badnik_Buzzbomber", 600, 700)
	bb.dir = 1
	bb.facing_left = false
	var lv := _lv([bb])
	_standing(lv, 685)
	lv.tick()
	var t1 := [bb.x, bb.state]
	_ticks(lv, 56)
	var before_fire := [bb.x, bb.state, lv.projectiles.size()]
	lv.tick()
	var at_fire := [bb.x, bb.state, lv.projectiles.size()]
	var shot_pos := [lv.projectiles[0].x, lv.projectiles[0].y] if lv.projectiles.size() > 0 else []
	_ticks(lv, 5)
	var after_fire := [bb.x, bb.y]
	lv.free()

	if left_res != [495, Buzzbomber.State.PATROL, 0]:
		return "izquierda no dispara: %s" % str(left_res)
	if t1 != [603, Buzzbomber.State.FIRING]:
		return "tick 1: %s" % str(t1)
	if before_fire != [603, Buzzbomber.State.FIRING, 0]:
		return "antes disparo: %s" % str(before_fire)
	if at_fire != [603, Buzzbomber.State.AFTER_FIRE, 1]:
		return "al disparar: %s" % str(at_fire)
	if shot_pos != [617, 722]:
		return "bala: %s" % str(shot_pos)
	if after_fire != [618, 700]:
		return "tras disparo: %s" % str(after_fire)
	return true


## Jugador rodando cayendo sobre el Buzzbomber lo destruye.
func test_buzzbomber_destruido_al_rodar() -> Variant:
	var bb := Buzzbomber.create(3, "Badnik_Buzzbomber", 600, 700)
	var lv := _lv([bb])
	var p := _falling_ball(lv, 600, 675, 0x200)
	lv.tick()
	var r := [bb.dead, p.score, p.ysp < 0, p.hurt]
	_ticks(lv, 31)
	var s32 := p.score
	lv.free()
	if r != [true, 0, true, false] or s32 != 100:
		return "destruido: %s s32=%d" % [str(r), s32]
	return true


## Jugador sin rodar tocándolo de lado recibe daño.
func test_buzzbomber_dano_de_lado() -> Variant:
	var bb := Buzzbomber.create(3, "Badnik_Buzzbomber", 600, 780)
	var lv := _lv([bb])
	var p := _standing(lv, 635)
	p.rings = 5
	lv.tick()
	var r := [p.hurt, bb.dead, p.score]
	lv.free()
	if r != [true, false, 0]:
		return "daño: %s" % str(r)
	return true


# --- ShooterBot --------------------------------------------------------------

## Fijo en (600, 780). Con jugador en (500, 780) (dx = 100 < 120): tras 120
## ticks entra en firing; a los 9 ticks (entrada a frame 2) dispara la 1ª bala
## (xsp -1, ysp -5 -> queda en (599, 775) tras el paso del mismo tick). Tras los
## 5 ciclos (80 ticks) vuelve a firing = false con wake_count = -60.
func test_shooter_bot_rafaga() -> Variant:
	var sb := ShooterBot.create(4, "Shooter_Bot", 600, 780)
	var lv := _lv([sb])
	_standing(lv, 500)
	_ticks(lv, 119)
	var t119 := [sb.x, sb.y, sb.firing, sb.wake_count]
	lv.tick()
	var t120 := [sb.firing, lv.projectiles.size()]
	_ticks(lv, 8)
	var before_shot1 := lv.projectiles.size()
	lv.tick()
	var shot1 := [lv.projectiles.size(), lv.projectiles[0].x, lv.projectiles[0].y] if lv.projectiles.size() > 0 else []
	_ticks(lv, 71)
	var after_burst := [sb.x, sb.y, sb.firing, sb.wake_count, lv.projectiles.size()]
	lv.free()
	if t119 != [600, 780, false, 119]:
		return "tick 119: %s" % str(t119)
	if t120 != [true, 0]:
		return "tick 120: %s" % str(t120)
	if before_shot1 != 0:
		return "tick 8 no debe disparar: %d" % before_shot1
	if shot1 != [1, 599, 775]:
		return "bala 1: %s" % str(shot1)
	if after_burst != [600, 780, false, C.SHOOTER_COOLDOWN, 4]:
		return "fin ráfaga: %s" % str(after_burst)
	return true


## Jugador rodando cayendo sobre el ShooterBot lo destruye.
func test_shooter_bot_destruido_al_rodar() -> Variant:
	var sb := ShooterBot.create(4, "Shooter_Bot", 600, 780)
	var lv := _lv([sb])
	var p := _falling_ball(lv, 600, 760, 0x200)
	lv.tick()
	var r := [sb.dead, p.score, p.ysp < 0, p.hurt]
	_ticks(lv, 31)
	var s32 := p.score
	lv.free()
	if r != [true, 0, true, false] or s32 != 100:
		return "destruido: %s s32=%d" % [str(r), s32]
	return true


## Jugador de pie sin rodar tocándolo de lado recibe daño (#1714: L == 1).
func test_shooter_bot_dano_de_lado() -> Variant:
	var sb := ShooterBot.create(4, "Shooter_Bot", 600, 780)
	var lv := _lv([sb])
	var p := _standing(lv, 630)
	p.rings = 5
	lv.tick()
	var r := [p.hurt, sb.dead, p.score]
	lv.free()
	if r != [true, false, 0]:
		return "daño: %s" % str(r)
	return true


## Jugador en el aire sin rodar tocando el ShooterBot no recibe daño (#1714).
func test_shooter_bot_no_dana_en_el_aire() -> Variant:
	var sb := ShooterBot.create(4, "Shooter_Bot", 600, 780)
	var lv := _lv([sb])
	var p := _falling_ball(lv, 600, 760, 0x200)
	p.rolling = false
	p.rings = 5
	lv.tick()
	var r := [p.hurt, sb.dead, p.score]
	lv.free()
	if r != [false, false, 0]:
		return "aire: %s" % str(r)
	return true


## ShooterBot muere al tocarlo con invencibilidad (#1715) y su bala daña (#1716).
func test_shooter_bot_invencible_y_bala_dana() -> Variant:
	var sb := ShooterBot.create(4, "Shooter_Bot", 600, 780)
	var lv := _lv([sb])
	var p := _standing(lv, 630)
	p.invincible = true
	lv.tick()
	var inv_hit := [sb.dead, p.hurt, p.score]
	_ticks(lv, 31)
	var inv_score := p.score
	lv.free()

	var lv2 := _lv([])
	var p2 := _standing(lv2, 600)
	p2.rings = 5
	var shot := BadnikProjectile.create("shooter_bullet",
		600, 780, 0, 0, 0, C.SHOOTER_SHOT_HALF, C.SHOOTER_SHOT_HALF)
	lv2.add_projectile(shot)
	lv2.tick()
	var bullet_hit := [p2.hurt, shot.active]
	lv2.free()

	if inv_hit != [true, false, 0] or inv_score != 100:
		return "invencible: %s score32=%d" % [str(inv_hit), inv_score]
	if bullet_hit != [true, false]:
		return "bala daña: %s" % str(bullet_hit)
	return true


# --- Frog (Mantis Badnik) ----------------------------------------------------

## En suelo plano (y_radius 14 -> y = 785). Jugador en x = 540 (60 px delante
## a la izquierda): tick 1 activa salto (ysp = -$400); tick 2 sube 4 px a 781;
## tras caer y aterrizar vuelve a y = 785. Luego cuenta attack_count hasta >120
## (61 ticks) y en el tick 11 de ataque saca la lengua en x = 573.
func test_frog_salto_y_lengua() -> Variant:
	var fg := Frog.create(5, "Mantis Badnik", 600, 785)
	var lv := _lv([fg])
	_standing(lv, 540)
	lv.tick()
	var t1 := [fg.x, fg.y, fg.jumped, fg.landed]
	lv.tick()
	var t2 := [fg.x, fg.y]
	_ticks(lv, 65)
	var landed_state := [fg.x, fg.y, fg.landed]
	# Esperar hasta que saque la lengua (como máximo 80 ticks).
	var got_tongue := []
	for i in 80:
		lv.tick()
		if lv.projectiles.size() > 0:
			got_tongue = [lv.projectiles[0].x, lv.projectiles[0].y, fg.attacking]
			break
	lv.free()
	if t1 != [600, 785, true, false]:
		return "tick 1: %s" % str(t1)
	if t2 != [600, 781]:
		return "tick 2: %s" % str(t2)
	if landed_state != [600, 785, true]:
		return "aterrizaje: %s" % str(landed_state)
	if got_tongue != [573, 785, true]:
		return "lengua: %s" % str(got_tongue)
	return true


## #1638/#1641: Frog.Tongue.touch() atrae al jugador hacia la rana sin dañarlo
## y pone ysp a 0 incluso con el jugador en el aire.
func test_frog_lengua_atrae_sin_dano() -> Variant:
	var lv := _lv([])
	var p := _standing(lv, 573)
	p.rings = 5
	var t := Frog.Tongue.new()
	t.setup("frog_tongue", 573, 785, 0, 0, 0, C.FROG_TONGUE_HW, C.FROG_TONGUE_HH)
	t.life = C.FROG_TONGUE_LIFE
	t.pull_xsp = C.FROG_TONGUE_PULL
	lv.add_projectile(t)
	lv.tick()
	var r := [p.hurt, p.rings, p.xsp, p.gsp, p.ysp, t.active]
	lv.free()

	var lv_air := _lv([])
	var p_air := _falling_ball(lv_air, 573, 760, -0x300)
	p_air.rolling = false
	p_air.jumping = false
	p_air.rings = 5
	var t_air := Frog.Tongue.new()
	t_air.setup("frog_tongue", 573, 757, 0, 0, 0, C.FROG_TONGUE_HW, C.FROG_TONGUE_HH)
	t_air.life = C.FROG_TONGUE_LIFE
	t_air.pull_xsp = C.FROG_TONGUE_PULL
	lv_air.add_projectile(t_air)
	lv_air.tick()
	var r_air := [p_air.hurt, p_air.rings, p_air.grounded, p_air.xsp, p_air.ysp, t_air.active]
	lv_air.free()

	if r != [false, 5, C.FROG_TONGUE_PULL, C.FROG_TONGUE_PULL, 0, false]:
		return "lengua touch suelo: %s" % str(r)
	if r_air != [false, 5, false, C.FROG_TONGUE_PULL, 0, false]:
		return "lengua touch aire: %s" % str(r_air)
	return true


## Fidelidad Frog (#1625/#1626 negadas, #1627-1628, #1637/#1640):
## - Gira hacia el jugador más cercano si flag 3 está apagado y !animation(5)
##   (reposo previo y suelo sin atacar), salvo si X == jugador.
## - No gira durante el salto (animation 5) ni durante el ataque (flag 3).
## - Solo reinicia attack_count por |dx| >= 100 (no por Y), y al morir borra su
##   lengua activa.
func test_frog_fidelidad_facing_y_lengua_al_morir() -> Variant:
	# 1) Reposo antes de saltar (anim 0, flag 3 apagado): gira hacia el jugador; si X == x no cambia.
	var fg_idle := Frog.create(1, "Mantis Badnik", 600, 785)
	var lv_idle := _lv([fg_idle])
	var p_idle := _standing(lv_idle, 750)
	lv_idle.tick()
	var idle_turn := [fg_idle.facing_left, fg_idle.jumped]
	p_idle.set_pixel_position(600, 780)
	lv_idle.tick()
	var idle_same_x := [fg_idle.facing_left, fg_idle.jumped]
	lv_idle.free()

	# 2) Salto (animation 5): no gira aunque el jugador esté al otro lado.
	var fg_jump := Frog.create(2, "Mantis Badnik", 600, 785)
	fg_jump.jumped = true
	fg_jump.landed = false
	fg_jump.ysp = C.FROG_JUMP_YSP
	fg_jump.facing_left = true
	var lv_jump := _lv([fg_jump])
	_standing(lv_jump, 650)
	lv_jump.tick()
	var jump_no_turn := [fg_jump.facing_left, fg_jump.landed]
	lv_jump.free()

	# 3) Suelo sin atacar (anim 1, flag 3 apagado) y ataque (flag 3 encendido).
	var fg := Frog.create(5, "Mantis Badnik", 600, 785)
	fg.jumped = true
	fg.landed = true
	fg.facing_left = true
	fg.attack_count = 40
	var lv := _lv([fg])
	# Jugador a la derecha (x = 650) pero fuera en Y (y = 600, |dy| = 185 >= 130):
	# sí gira a la derecha (#1626 negada), pero no reinicia attack_count (#1627-1628).
	var p := _falling_ball(lv, 650, 600, 0)
	p.grounded = true
	lv.tick()
	var out_y := [fg.facing_left, fg.attack_count]
	# Ahora a la izquierda y fuera en X (x = 450, |dx| = 150 >= 100):
	# gira a la izquierda (#1625 negada) y reinicia attack_count a 0.
	p.set_pixel_position(450, 780)
	lv.tick()
	var out_x := [fg.facing_left, fg.attack_count]
	# Atacando (flag 3 encendido): no gira aunque el jugador pase a la derecha,
	# saca la lengua a la izquierda y al morir la lengua queda inactiva (#1637/#1640).
	p.set_pixel_position(650, 780)
	fg.attacking = true
	fg.attack_timer = C.FROG_TONGUE_TICK
	fg.tongue_spawned = false
	lv.tick()
	var attack_facing := fg.facing_left
	var tongue_ref: BadnikProjectile = lv.projectiles[0] if lv.projectiles.size() > 0 else null
	var tongue_alive := tongue_ref != null and tongue_ref.active
	var tongue_dx := tongue_ref.x if tongue_ref != null else -1
	fg.kill_by(p, lv)
	var tongue_after_death := tongue_ref != null and tongue_ref.active
	lv.free()

	if idle_turn != [false, false]:
		return "reposo gira: %s" % str(idle_turn)
	if idle_same_x != [false, false]:
		return "reposo X igual: %s" % str(idle_same_x)
	if jump_no_turn != [true, false]:
		return "salto no gira: %s" % str(jump_no_turn)
	if out_y != [false, 40]:
		return "fuera en Y: %s" % str(out_y)
	if out_x != [true, 0]:
		return "fuera en X: %s" % str(out_x)
	if not attack_facing:
		return "atacando no debe girar"
	if not tongue_alive or tongue_dx != 573 or tongue_after_death:
		return "lengua al morir: alive=%s x=%d after=%s" % [str(tongue_alive), tongue_dx, str(tongue_after_death)]
	return true


## Jugador rodando cayendo sobre el Frog lo destruye.
func test_frog_destruido_al_rodar() -> Variant:
	var fg := Frog.create(5, "Mantis Badnik", 600, 785)
	var lv := _lv([fg])
	var p := _falling_ball(lv, 600, 768, 0x200)
	lv.tick()
	var r := [fg.dead, p.score, p.ysp < 0, p.hurt]
	_ticks(lv, 31)
	var s32 := p.score
	lv.free()
	if r != [true, 0, true, false] or s32 != 100:
		return "destruido: %s s32=%d" % [str(r), s32]
	return true


## Jugador de pie sin rodar tocándolo de lado recibe daño.
func test_frog_dano_de_lado() -> Variant:
	var fg := Frog.create(5, "Mantis Badnik", 600, 785)
	var lv := _lv([fg])
	var p := _standing(lv, 620)
	p.rings = 5
	lv.tick()
	var r := [p.hurt, fg.dead, p.score]
	lv.free()
	if r != [true, false, 0]:
		return "daño: %s" % str(r)
	return true


## #1631: attack_count = -Random(40) usando el PRNG con semilla fija de Level.
## Dos niveles con la misma semilla producen exactamente la misma secuencia de
## attack_count; una semilla distinta produce otra secuencia.
func test_frog_random_determinista_por_semilla() -> Variant:
	var run_seq := func(seed_val: int) -> Array:
		var fg := Frog.create(5, "Mantis Badnik", 600, 785)
		fg.jumped = true
		fg.landed = true
		var lv := _lv([fg])
		lv.rng_seed = seed_val
		_standing(lv, 515)
		var seq: Array = []
		var was_attacking := false
		for i in 1200:
			lv.tick()
			if fg.attacking and not was_attacking:
				seq.append(fg.attack_count)
				if seq.size() == 5:
					break
			was_attacking = fg.attacking
		lv.free()
		return seq

	var s1: Array = run_seq.call(42)
	var s2: Array = run_seq.call(42)
	var s3: Array = run_seq.call(999)
	if s1.size() != 5:
		return "pocos ataques: %s" % str(s1)
	if s1 != s2:
		return "misma semilla difiere: %s vs %s" % [str(s1), str(s2)]
	if s1 == s3:
		return "semilla distinta igual: %s" % str(s1)
	for v: int in s1:
		if v > 0 or v <= -C.FROG_ATTACK_RANDOM:
			return "fuera de rango (-39..0): %s" % str(s1)
	return true


## Recargar el mismo Level con load_map() o set_objects() reinicia el PRNG,
## pending_scores y (en load_map) tick_count.
func test_level_reinicia_prng_al_recargar() -> Variant:
	var lv: Level = LEVEL_SCENE.instantiate()
	lv.screen_size_override = Vector2i(320, 224)
	lv.rng_seed = 42
	var m := LevelCollisionMap.create(128, 64)
	var full := m.add_tile(TileCollision.make_full())
	m.fill_rect(0, 50, 128, 14, full)
	lv.load_map(m)
	var s1: Array[int] = []
	for i in 6:
		s1.append(lv.next_random(40))
	var p := _standing(lv, 200)
	lv.add_pending_score(p, 100, 32)
	_ticks(lv, 5)
	lv.load_map(m)
	var after_load := [lv.tick_count, lv.pending_scores.size()]
	var s2: Array[int] = []
	for i in 6:
		s2.append(lv.next_random(40))
	lv.add_pending_score(p, 100, 32)
	lv.set_objects([], [], [], [], [], [])
	var after_set := lv.pending_scores.size()
	var s3: Array[int] = []
	for i in 6:
		s3.append(lv.next_random(40))
	lv.free()
	if after_load != [0, 0]:
		return "tras load_map: %s" % str(after_load)
	if after_set != 0:
		return "pending_scores tras set_objects: %d" % after_set
	if s1 != s2:
		return "load_map no reinició RNG: %s vs %s" % [str(s1), str(s2)]
	if s1 != s3:
		return "set_objects no reinició RNG: %s vs %s" % [str(s1), str(s3)]
	return true


# --- Butterfly ---------------------------------------------------------------

## En (600, 780) con jugador más cercano en (500, 780) (dx = -100 < 170, dy = 0;
## otro jugador lejos en x = 200): despierta en tick 1 con speed_level 1
## (-$20/tick) y sube +1 cada 3 ticks (50 ms a 60 Hz, #1680) hasta tope 10.
## Tick 3: -96 subpx (x = 599, speed 1). Tick 6: -288 subpx (x = 598, speed 2).
## Tick 30: -3*32*(1+2+...+10) = -5280 subpx (x = 579, tope speed 10).
func test_butterfly_persecucion() -> Variant:
	var bf := Butterfly.create(6, "Butterfly", 600, 780)
	var lv := _lv([bf])
	_standing(lv, 200)
	_standing(lv, 500)
	_ticks(lv, 3)
	var t3 := [bf.x, bf.y, bf.chasing, bf.speed_level]
	_ticks(lv, 3)
	var t6 := [bf.x, bf.y, bf.speed_level]
	_ticks(lv, 24)
	var t30 := [bf.x, bf.y, bf.speed_level]
	lv.free()
	if t3 != [599, 780, true, 1]:
		return "tick 3: %s" % str(t3)
	if t6 != [598, 780, 2]:
		return "tick 6: %s" % str(t6)
	if t30 != [579, 780, 10]:
		return "tick 30: %s" % str(t30)
	return true


## Jugador rodando cayendo sobre la Butterfly la destruye.
func test_butterfly_destruido_al_rodar() -> Variant:
	var bf := Butterfly.create(6, "Butterfly", 600, 700)
	var lv := _lv([bf])
	var p := _falling_ball(lv, 600, 682, 0x200)
	lv.tick()
	var r := [bf.dead, p.score, p.ysp < 0, p.hurt]
	_ticks(lv, 31)
	var s32 := p.score
	lv.free()
	if r != [true, 0, true, false] or s32 != 100:
		return "destruido: %s s32=%d" % [str(r), s32]
	return true


## Jugador de pie sin rodar tocándola de lado recibe daño.
func test_butterfly_dano_de_lado() -> Variant:
	var bf := Butterfly.create(6, "Butterfly", 600, 780)
	var lv := _lv([bf])
	var p := _standing(lv, 620)
	p.rings = 5
	lv.tick()
	var r := [p.hurt, bf.dead, p.score]
	lv.free()
	if r != [true, false, 0]:
		return "daño: %s" % str(r)
	return true


# --- Asteron -----------------------------------------------------------------

## En (600, 740) con jugador en (540, 780) (dx = -60, dy = 40; dentro de +-70 x
## +-60 y): tick 1 se arma hacia el jugador con fuse = 1 (#2191/#2192); en el
## tick 100 fuse = 100 (aún vivo) y en el tick 101 (fuse = 101 > 100) explota
## lanzando 5 flechas con cajas por dirección (7x6 -> 3x3, 7x4 -> 3x2, 5x5 -> 2x2).
func test_asteron_persecucion_y_explosion() -> Variant:
	var ast := Asteron.create(7, "Asteron 2", 600, 740)
	var lv := _lv([ast])
	_standing(lv, 540)
	lv.tick()
	var t1 := [ast.armed, ast.x, ast.y, ast.fuse]
	_ticks(lv, 40)
	var t41 := [ast.x, ast.y, ast.dead, lv.projectiles.size()]
	_ticks(lv, 59)
	var t100 := [ast.dead, ast.fuse, lv.projectiles.size()]
	lv.tick()
	var t101 := [ast.dead, lv.projectiles.size()]
	var boxes: Array = []
	for pr: BadnikProjectile in lv.projectiles:
		boxes.append([pr.half_w, pr.half_h])
	lv.free()
	if t1 != [true, 600, 740, 1]:
		return "tick 1: %s" % str(t1)
	if t41 != [591, 745, false, 0]:
		return "tick 41: %s" % str(t41)
	if t100 != [false, 100, 0]:
		return "tick 100: %s" % str(t100)
	if t101 != [true, 5]:
		return "tick 101: %s" % str(t101)
	if boxes != [[3, 3], [3, 2], [3, 2], [2, 2], [2, 2]]:
		return "cajas stararrow: %s" % str(boxes)
	return true


## Fidelidad proyectiles: Shooterbullet (#1716) se destruye al tocar incluso
## con jugador invencible o con invulnerabilidad post-golpe; bala de Buzzbomber
## (#1286) no se destruye al herir. Las balas salen de un ShooterBot y un
## Buzzbomber reales sin tocar flags.
func test_proyectiles_fidelidad_shooter_y_buzzbomber() -> Variant:
	var sb := ShooterBot.create(4, "Shooter_Bot", 600, 780)
	var lv1 := _lv([sb])
	var p1 := _standing(lv1, 559)
	p1.invincible = true
	_ticks(lv1, 129)
	if lv1.projectiles.is_empty():
		lv1.free()
		return "shooter no disparó"
	var sb_shot: BadnikProjectile = lv1.projectiles[0]
	_ticks(lv1, 40)
	var shooter_inv := [p1.hurt, sb_shot.active]
	lv1.free()

	var sb_i := ShooterBot.create(4, "Shooter_Bot", 600, 780)
	var lv_i := _lv([sb_i])
	var p_i := _standing(lv_i, 559)
	_ticks(lv_i, 129)
	if lv_i.projectiles.is_empty():
		lv_i.free()
		return "shooter (invuln) no disparó"
	var sb_shot_i: BadnikProjectile = lv_i.projectiles[0]
	p_i.invulnerable_time = 60
	_ticks(lv_i, 40)
	var shooter_invuln := [p_i.hurt, sb_shot_i.active, p_i.invulnerable_time > 0]
	lv_i.free()

	var bb := Buzzbomber.create(4, "Badnik_Buzzbomber", 600, 700)
	bb.dir = 1
	bb.facing_left = false
	var lv2 := _lv([bb])
	var p2 := _standing(lv2, 685)
	p2.rings = 5
	_ticks(lv2, 58)
	if lv2.projectiles.is_empty():
		lv2.free()
		return "buzzbomber no disparó"
	var bb_shot: BadnikProjectile = lv2.projectiles[0]
	_ticks(lv2, 30)
	var buzz_hit := [p2.hurt, bb_shot.active]
	lv2.free()

	if shooter_inv != [false, false]:
		return "shooter invencible: %s" % str(shooter_inv)
	if shooter_invuln != [false, false, true]:
		return "shooter invulnerable: %s" % str(shooter_invuln)
	if buzz_hit != [true, true]:
		return "buzzbomber al herir: %s" % str(buzz_hit)
	return true


## #2194: Asteron daña aunque el jugador ruede; con invencibilidad no daña y
## tampoco se destruye por contacto.
func test_asteron_dana_al_rodar_y_no_con_invencibilidad() -> Variant:
	var ast := Asteron.create(7, "Asteron 2", 600, 740)
	var lv := _lv([ast])
	var p := _falling_ball(lv, 600, 724, 0x200)
	p.rings = 5
	lv.tick()
	var r_roll := [p.hurt, ast.dead, p.score]
	lv.free()

	var ast2 := Asteron.create(8, "Asteron 2", 600, 740)
	var lv2 := _lv([ast2])
	var p2 := _falling_ball(lv2, 600, 724, 0x200)
	p2.invincible = true
	p2.rings = 5
	lv2.tick()
	var r_inv := [p2.hurt, ast2.dead, p2.score]
	lv2.free()

	if r_roll != [true, false, 0]:
		return "rodando: %s" % str(r_roll)
	if r_inv != [false, false, 0]:
		return "invencible: %s" % str(r_inv)
	return true


## Jugador de pie sin rodar tocándolo de lado recibe daño.
func test_asteron_dano_de_lado() -> Variant:
	var ast := Asteron.create(7, "Asteron 2", 600, 780)
	var lv := _lv([ast])
	var p := _standing(lv, 620)
	p.rings = 5
	lv.tick()
	var r := [p.hurt, ast.dead, p.score]
	lv.free()
	if r != [true, false, 0]:
		return "daño: %s" % str(r)
	return true
