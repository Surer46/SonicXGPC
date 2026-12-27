extends RefCounted
## Bloque A372: conejos adulto y pequeño (docs/eventos/peak-panic-objetos.md).
##
## Mapa común: 128 x 64 celdas, superficie y = 800.
## Adulto (y_radius 15) apoyado en suelo: y = 784 (799 - 15).
## Pequeño (y_radius 11) apoyado en suelo: y = 788 (799 - 11).

const C := preload("res://engine/physics_constants.gd")
const LEVEL_SCENE := preload("res://engine/simulation/level/level.tscn")


static func _lv(badniks: Array, flat_floor := true) -> Level:
	var lv: Level = LEVEL_SCENE.instantiate()
	lv.screen_size_override = Vector2i(320, 224)
	var m := LevelCollisionMap.create(128, 64)
	if flat_floor:
		var full := m.add_tile(TileCollision.make_full())
		m.fill_rect(0, 50, 128, 14, full)
	lv.load_map(m)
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


## Espera en suelo (C > 20 + F), pausa fuera de rango, salto (-5, +-1, anim 1),
## gravedad +0,15 (~38/256) hasta 4, vuelta a anim 0 con vy > 3 y aterrizaje.
func test_conejo_adulto_espera_salto_y_gravedad_tick_a_tick() -> Variant:
	var r := BouncyRabbit.create(1, "bounceyrabbit", 600, 784)
	var lv := _lv([r])
	# Jugador fuera de rango (|dx| = 200 >= 170): sortea F pero no avanza wait_count.
	var p := _standing(lv, 400)
	_ticks(lv, 5)
	var out_state := [r.wait_count, r.airborne, r.wait_random]
	var f0 := r.wait_random
	# Acerca el jugador a la derecha dentro de rango (|dx| = 100 < 170).
	_move_player(p, 700, 780)
	var wait_ticks := C.RABBIT_WAIT_BASE + f0
	_ticks(lv, wait_ticks)
	var before_jump := [r.wait_count, r.airborne, r.jump_anim, r.x, r.y]
	# Tick siguiente (21 + F): dispara el salto hacia la derecha.
	lv.tick()
	var on_jump := [r.wait_count, r.airborne, r.jump_anim, r.ysp, r.xsp, r.facing_left]
	# Primer tick en el aire: y sube 5 px (784 -> 779), ysp suma 38 (-1280 -> -1242), x += 1.
	lv.tick()
	var air1 := [r.x, r.y, r.ysp, r.jump_anim]
	# Avanza hasta justo antes y justo después de superar vy > 3 (0x300 = 768).
	var anim_off_ysp := -1
	var max_ysp_seen := -9999
	var landed_tick := -1
	for i in 120:
		var was_anim := r.jump_anim
		lv.tick()
		if r.airborne and r.ysp > max_ysp_seen:
			max_ysp_seen = r.ysp
		if was_anim and not r.jump_anim and r.airborne and anim_off_ysp == -1:
			anim_off_ysp = r.ysp
		if not r.airborne:
			landed_tick = i + 2
			break
	var after_land := [r.airborne, r.ysp, r.xsp, r.jump_anim, r.y]
	lv.free()
	if out_state[0] != 0 or out_state[1] != false:
		return "fuera de rango no debe contar ni saltar: %s" % str(out_state)
	if f0 < 0 or f0 >= C.RABBIT_WAIT_RANDOM:
		return "wait_random fuera de [0, 20): %d" % f0
	if before_jump != [wait_ticks, false, false, 600, 784]:
		return "justo antes de saltar: %s" % str(before_jump)
	if on_jump != [0, true, true, C.RABBIT_JUMP_YSP, C.RABBIT_JUMP_XSP, false]:
		return "en tick de salto: %s" % str(on_jump)
	if air1 != [601, 779, C.RABBIT_JUMP_YSP + C.RABBIT_GRAVITY, true]:
		return "primer tick en aire: %s" % str(air1)
	if anim_off_ysp <= C.RABBIT_FALL_ANIM_YSP:
		return "anim 0 debe volver con ysp > 3 px/tick: %d" % anim_off_ysp
	if max_ysp_seen > C.RABBIT_MAX_FALL_YSP:
		return "ysp superó tope 4 px/tick: %d" % max_ysp_seen
	if landed_tick < 0:
		return "no aterrizó en 120 ticks"
	if after_land != [false, 0, 0, false, 784]:
		return "tras aterrizar: %s" % str(after_land)
	return true


## Tope de caída exacto en 4 px/tick (sin suelo debajo del conejo).
func test_conejo_tope_velocidad_caida() -> Variant:
	var r := BouncyRabbit.create(1, "bounceyrabbit", 600, 384)
	var lv: Level = LEVEL_SCENE.instantiate()
	lv.screen_size_override = Vector2i(320, 224)
	var m := LevelCollisionMap.create(128, 64)
	var full := m.add_tile(TileCollision.make_full())
	# Plataforma solo bajo el jugador (x = 704..767, y = 400); vacío bajo el conejo.
	m.fill_rect(44, 25, 4, 2, full)
	lv.load_map(m)
	lv.set_objects([], [], [], [], [], [r])
	_standing(lv, 720, 380)
	# Espera a que salte y caiga en vacío hasta alcanzar el tope de 4 px/tick.
	_ticks(lv, 110)
	var state := [r.airborne, r.ysp, r.jump_anim, r.facing_left]
	lv.free()
	if state != [true, C.RABBIT_MAX_FALL_YSP, false, false]:
		return "caída libre sin suelo: %s" % str(state)
	return true


## Conejo pequeño (caja 7x11, suelo en y = 788) y variante fija (C > 30 sin azar).
func test_conejo_pequeno_y_variante_fija() -> Variant:
	var baby := BouncyRabbitBaby.create(2, "bounceyrabbitbaby", 600, 788)
	var ggg := BouncyRabbitBaby.create_ground(3, "bounceyrabbitbabyggg", 640, 784)
	var lv := _lv([baby, ggg])
	_standing(lv, 500)
	# En tick 30 ggg todavía espera (C = 30 no es > 30); en tick 31 salta.
	_ticks(lv, C.RABBIT_GROUND_WAIT)
	var ggg_t30 := [ggg.wait_count, ggg.airborne]
	lv.tick()
	var ggg_t31 := [ggg.wait_count, ggg.airborne, ggg.ysp, ggg.xsp, ggg.facing_left]
	var sizes := [baby.touch_hw, baby.touch_hh, ggg.touch_hw, ggg.touch_hh]
	lv.free()
	if sizes != [C.RABBIT_BABY_TOUCH_HW, C.RABBIT_BABY_TOUCH_HH, C.RABBIT_TOUCH_HW, C.RABBIT_TOUCH_HH]:
		return "cajas de contacto: %s" % str(sizes)
	if ggg_t30 != [C.RABBIT_GROUND_WAIT, false]:
		return "variante fija tick 30: %s" % str(ggg_t30)
	if ggg_t31 != [0, true, C.RABBIT_JUMP_YSP, -C.RABBIT_JUMP_XSP, true]:
		return "variante fija tick 31: %s" % str(ggg_t31)
	return true


## Topes rabbitright (fuerza izquierda) y rabbitleft (fuerza derecha) y bucle de
## suelo hundido (sube 1 px hasta 10 veces).
func test_topes_direccion_y_suelo_hundido() -> Variant:
	# Conejo sobre tope rabbit_turn_left con jugador a la derecha -> salta a la izquierda.
	var r_left := BouncyRabbit.create(1, "bounceyrabbit", 600, 785)
	r_left.set_turn_zones([Rect2i(580, 760, 40, 50)], [])
	var lv1 := _lv([r_left])
	_standing(lv1, 700)
	_ticks(lv1, C.RABBIT_WAIT_BASE + C.RABBIT_WAIT_RANDOM + 2)
	var left_dir := [r_left.airborne, r_left.xsp, r_left.facing_left]
	lv1.free()

	# Conejo sobre tope rabbit_turn_right con jugador a la izquierda -> salta a la derecha.
	var r_right := BouncyRabbit.create(2, "bounceyrabbit", 600, 785)
	r_right.set_turn_zones([], [Rect2i(580, 760, 40, 50)])
	var lv2 := _lv([r_right])
	_standing(lv2, 500)
	_ticks(lv2, C.RABBIT_WAIT_BASE + C.RABBIT_WAIT_RANDOM + 2)
	var right_dir := [r_right.airborne, r_right.xsp, r_right.facing_left]
	lv2.free()

	# Hundido 4 px (y = 788 en vez de 784) -> sube a 784 en 1 tick.
	# Hundido 15 px (y = 799) -> sube solo 10 px (tope RABBIT_FLOOR_PUSH_MAX) a 789.
	var sunk4 := BouncyRabbit.create(3, "bounceyrabbit", 600, 788)
	var sunk15 := BouncyRabbit.create(4, "bounceyrabbit", 640, 799)
	var lv3 := _lv([sunk4, sunk15])
	_standing(lv3, 300)
	lv3.tick()
	var ys := [sunk4.y, sunk15.y]
	lv3.free()

	if left_dir != [true, -C.RABBIT_JUMP_XSP, true]:
		return "tope rabbit_turn_left: %s" % str(left_dir)
	if right_dir != [true, C.RABBIT_JUMP_XSP, false]:
		return "tope rabbit_turn_right: %s" % str(right_dir)
	if ys != [784, 789]:
		return "subida por suelo hundido: %s" % str(ys)
	return true


## Defecto 9 (docs/eventos/peak-panic.md): el conejo adulto usa su propio azar,
## no el del conejo pequeño.
func test_defecto_9_azar_propio_por_conejo() -> Variant:
	var baby := BouncyRabbitBaby.create(1, "bounceyrabbitbaby", 560, 788)
	var adult := BouncyRabbit.create(2, "bounceyrabbit", 640, 784)
	var lv := _lv([baby, adult])
	# Jugador fuera de rango del adulto (en 450: |450-560|=110 < 170, |450-640|=190 >= 170).
	_standing(lv, 450)
	lv.tick()
	var adult_f0 := adult.wait_random
	var baby_f0 := baby.wait_random
	# Hace saltar y aterrizar al pequeño (sortea un nuevo wait_random para el pequeño).
	for i in 160:
		lv.tick()
		if baby.airborne:
			break
	for i in 160:
		lv.tick()
		if not baby.airborne:
			break
	var adult_f1 := adult.wait_random
	# Cambia manualmente el del pequeño y comprueba que el adulto salta con el suyo propio.
	baby.wait_random = 999
	var p: Player = lv.players[0]
	_move_player(p, 700, 780)
	_ticks(lv, C.RABBIT_WAIT_BASE + adult_f0)
	var adult_before := adult.airborne
	lv.tick()
	var adult_after := adult.airborne
	lv.free()
	if adult_f0 != adult_f1:
		return "aterrizar el pequeño alteró el azar del adulto (%d -> %d)" % [adult_f0, adult_f1]
	if adult_before or not adult_after:
		return "el adulto no saltó con su propio wait_random=%d (antes=%s después=%s, baby_f0=%d)" % [
			adult_f0, str(adult_before), str(adult_after), baby_f0]
	return true


## Daño sin atacar, destrucción atacando con rebote, sonido y cadena de puntos.
func test_dano_destruccion_y_cadena() -> Variant:
	# 1. Tocar sin atacar daña al jugador.
	var r1 := BouncyRabbit.create(1, "bounceyrabbit", 600, 785)
	var lv1 := _lv([r1])
	var p1 := _standing(lv1, 600)
	p1.rings = 5
	lv1.tick()
	var hurt_state := [p1.hurt, r1.dead]
	lv1.free()

	# 2. Tocar atacando (saltando hecho bola) destruye, rebota y suma cadena tras 32 ticks.
	var r2 := BouncyRabbitBaby.create(2, "bounceyrabbitbaby", 600, 788)
	var lv2 := _lv([r2])
	var sounds: Array = []
	lv2.sound_requested.connect(func(n: String) -> void: sounds.append(n))
	var kills: Array = []
	r2.destroyed.connect(func(_b: Badnik, pts: int, _by: Player) -> void: kills.append(pts))
	var p2 := _falling_ball(lv2, 600, 770, 0x200)
	lv2.tick()
	var kill_state := [r2.dead, p2.ysp, p2.chain_bonus, p2.score, kills,
		ObjectSampleNames.BADNIK_DESTROY in sounds]
	_ticks(lv2, C.BADNIK_SCORE_DELAY - 2)
	var before_score := p2.score
	lv2.tick()
	var after_score := p2.score
	lv2.free()

	if hurt_state != [true, false]:
		return "daño sin atacar: %s" % str(hurt_state)
	if kill_state != [true, C.BADNIK_BOUNCE_MIN_Y, 1, 0, [100], true]:
		return "destrucción atacando: %s" % str(kill_state)
	if before_score != 0 or after_score != 100:
		return "cadena diferida 32 ticks: antes=%d después=%d" % [before_score, after_score]
	return true


## Carga real de los layouts de Peak Panic Acto 1 y Acto 2.
func test_carga_layouts_act1_y_act2() -> Variant:
	var r1 := ObjectLoader.load_layout("res://assets/peak_panic/layout/act1.json")
	var r2 := ObjectLoader.load_layout("res://assets/peak_panic/layout/act2.json")
	if not r1.ok or not r2.ok:
		return "no cargó layout (act1=%s act2=%s)" % [str(r1.ok), str(r2.ok)]
	var a1_adult := 0
	var a1_baby := 0
	var a1_zones := Vector2i.ZERO
	for b: Badnik in r1.badniks:
		if b is BouncyRabbit:
			a1_adult += 1
			a1_zones = Vector2i((b as BouncyRabbitBase)._turn_left_zones.size(),
				(b as BouncyRabbitBase)._turn_right_zones.size())
		elif b is BouncyRabbitBaby:
			a1_baby += 1
	var a2_adult := 0
	var a2_baby := 0
	var a2_ggg := 0
	var a2_zones := Vector2i.ZERO
	for b: Badnik in r2.badniks:
		if b is BouncyRabbit:
			a2_adult += 1
			a2_zones = Vector2i((b as BouncyRabbitBase)._turn_left_zones.size(),
				(b as BouncyRabbitBase)._turn_right_zones.size())
		elif b is BouncyRabbitBaby:
			if (b as BouncyRabbitBaby).fixed_wait:
				a2_ggg += 1
			else:
				a2_baby += 1
	if [a1_adult, a1_baby, a1_zones] != [8, 9, Vector2i(5, 5)]:
		return "Acto 1: adulto=%d pequeño=%d topes=%s" % [a1_adult, a1_baby, str(a1_zones)]
	if [a2_adult, a2_baby, a2_ggg, a2_zones] != [6, 7, 1, Vector2i(7, 7)]:
		return "Acto 2: adulto=%d pequeño=%d ggg=%d topes=%s" % [a2_adult, a2_baby, a2_ggg, str(a2_zones)]
	return true
