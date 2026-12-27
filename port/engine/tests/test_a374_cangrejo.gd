extends RefCounted
## Bloque A374: cangrejo con proyectiles de fuego y de hielo
## (docs/eventos/peak-panic-objetos.md, A1 #1878-#1907, A2 #2060-#2089).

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


static func _ticks(lv: Level, n: int) -> void:
	for i in n:
		lv.tick()


## Patrulla 0..280: 1..119 camina +1 px/tick (anim 1, derecha), 121..139 quieto
## (anim 0), 141..259 camina -1 px/tick (anim 1, izquierda), 261..279 quieto
## (anim 0), 281 reinicia B = 0 y vuelve exactamente al X inicial.
func test_patrulla_ciclo_completo() -> Variant:
	var c := FireIceCrab.create(1, "Active object 4", 600, 740)
	var lv := _lv([c])
	# Jugador fuera de rango (+-130) para no disparar ataque.
	_standing(lv, 200, 780)

	lv.tick()
	var t1 := [c.patrol_count, c.x, c.facing_left, c.anim_id, c.detect_count]
	_ticks(lv, 118)
	var t119 := [c.patrol_count, c.x, c.facing_left, c.anim_id]
	lv.tick()
	var t120 := [c.patrol_count, c.x]
	lv.tick()
	var t121 := [c.patrol_count, c.x, c.anim_id]
	_ticks(lv, 19)
	var t140 := [c.patrol_count, c.x, c.anim_id]
	lv.tick()
	var t141 := [c.patrol_count, c.x, c.facing_left, c.anim_id]
	_ticks(lv, 118)
	var t259 := [c.patrol_count, c.x, c.facing_left, c.anim_id]
	_ticks(lv, 2)
	var t261 := [c.patrol_count, c.x, c.anim_id]
	_ticks(lv, 20)
	var t281 := [c.patrol_count, c.x]
	lv.tick()
	var t282 := [c.patrol_count, c.x, c.facing_left, c.anim_id]
	lv.free()

	if t1 != [1, 601, false, 1, 0]:
		return "tick 1: %s" % str(t1)
	if t119 != [119, 719, false, 1]:
		return "tick 119: %s" % str(t119)
	if t120 != [120, 719]:
		return "tick 120: %s" % str(t120)
	if t121 != [121, 719, 0]:
		return "tick 121: %s" % str(t121)
	if t140 != [140, 719, 0]:
		return "tick 140: %s" % str(t140)
	if t141 != [141, 718, true, 1]:
		return "tick 141: %s" % str(t141)
	if t259 != [259, 600, true, 1]:
		return "tick 259: %s" % str(t259)
	if t261 != [261, 600, 0]:
		return "tick 261: %s" % str(t261)
	if t281 != [0, 600]:
		return "tick 281 (reset ciclo): %s" % str(t281)
	if t282 != [1, 601, false, 1]:
		return "tick 282 (nuevo ciclo): %s" % str(t282)
	return true


## Ataque: en +-130 cuenta E hasta > 40 -> D = 1 (anim 0); D > 30 -> anim 6;
## tras 58 ticks en anim 6 (fotograma 11 a vel 19) crea 10 pares (crabice en
## +17,-12 y crabfire en -17,-12) con velocidades en rango y azar de Level;
## D > 120 vuelve a patrullar con recarga G = 80.
func test_ataque_rafaga_y_recarga() -> Variant:
	var c := FireIceCrab.create(1, "Active object 4", 600, 700)
	var lv := _lv([c])
	# Jugador dentro de +-130 en X y en Y durante toda la fase de detección.
	_standing(lv, 660, 780)

	_ticks(lv, C.FIRE_ICE_CRAB_DETECT_TICKS)
	var at_40 := [c.detect_count, c.attack_timer, lv.projectiles.size()]

	lv.tick()
	var x_stop := c.x
	var at_41 := [c.detect_count, c.attack_timer, c.anim_id]

	# D va de 2 a 30 (28 ticks): sigue en anim 0 y quieto.
	_ticks(lv, C.FIRE_ICE_CRAB_ANIM_ATTACK_TICKS - 2)
	var at_d30 := [c.attack_timer, c.anim_id, c.x == x_stop]

	# Siguiente tick: D = 31 -> anim 6 (attack_anim_ticks = 0).
	lv.tick()
	var at_d31 := [c.attack_timer, c.anim_id, c.attack_anim_ticks, lv.projectiles.size()]

	# 57 ticks después: todavía no dispara (fotograma 10).
	_ticks(lv, C.FIRE_ICE_CRAB_FIRE_DELAY_TICKS - 1)
	var before_fire := [c.attack_anim_ticks, c.burst_triggered, lv.projectiles.size()]

	# Tick 58 en anim 6 (fotograma 11): dispara el primer par.
	lv.tick()
	var on_fire1 := [c.attack_anim_ticks, c.burst_triggered, c.burst_remaining, lv.projectiles.size()]
	var first_ice: FireIceCrab.Shot = lv.projectiles[0] if lv.projectiles.size() >= 2 else null
	var first_fire: FireIceCrab.Shot = lv.projectiles[1] if lv.projectiles.size() >= 2 else null
	var ice_ok := false
	var fire_ok := false
	var min_spd := C.FIRE_ICE_CRAB_SHOT_SPEED_BASE * C.FIRE_ICE_CRAB_SHOT_SPEED_UNIT
	var max_spd := (C.FIRE_ICE_CRAB_SHOT_SPEED_BASE + C.FIRE_ICE_CRAB_SHOT_SPEED_RAND - 1) \
		* C.FIRE_ICE_CRAB_SHOT_SPEED_UNIT
	# En el mismo tick de creación, _step_projectiles ya sumó 1 vez la gravedad.
	var min_ysp := -(C.FIRE_ICE_CRAB_SHOT_VY_BASE + C.FIRE_ICE_CRAB_SHOT_VY_RAND - 1) \
		* C.FIRE_ICE_CRAB_SHOT_VY_HALF_UNIT + C.FIRE_ICE_CRAB_SHOT_GRAVITY
	var max_ysp := -C.FIRE_ICE_CRAB_SHOT_VY_BASE * C.FIRE_ICE_CRAB_SHOT_VY_HALF_UNIT \
		+ C.FIRE_ICE_CRAB_SHOT_GRAVITY
	if first_ice != null and first_fire != null:
		ice_ok = first_ice.object_name == "crabice" \
			and first_ice.spawn_x == c.x + C.FIRE_ICE_CRAB_SHOT_OFFSET_X \
			and first_ice.spawn_y == c.y + C.FIRE_ICE_CRAB_SHOT_OFFSET_Y \
			and first_ice.xsp >= min_spd and first_ice.xsp <= max_spd \
			and first_ice.ysp >= min_ysp and first_ice.ysp <= max_ysp
		fire_ok = first_fire.object_name == "crabfire" \
			and first_fire.spawn_x == c.x - C.FIRE_ICE_CRAB_SHOT_OFFSET_X \
			and first_fire.spawn_y == c.y + C.FIRE_ICE_CRAB_SHOT_OFFSET_Y \
			and first_fire.xsp <= -min_spd and first_fire.xsp >= -max_spd \
			and first_fire.ysp >= min_ysp and first_fire.ysp <= max_ysp

	# Los 9 ticks siguientes completan los 10 pares (20 proyectiles).
	_ticks(lv, C.FIRE_ICE_CRAB_BURST_COUNT - 1)
	var after_burst := [c.burst_remaining, lv.projectiles.size()]

	# Avanza hasta D == 120 y luego D > 120 -> vuelve a patrullar con G = 80.
	var ticks_to_end := C.FIRE_ICE_CRAB_ATTACK_END_TICKS - c.attack_timer
	_ticks(lv, ticks_to_end)
	var at_d120 := [c.attack_timer, c.cooldown]
	lv.tick()
	var at_end := [c.attack_timer, c.detect_count, c.cooldown]

	# Durante los 80 ticks de recarga G baja a 0 y E sigue en 0.
	_ticks(lv, C.FIRE_ICE_CRAB_COOLDOWN_TICKS)
	var after_cd := [c.cooldown, c.detect_count]
	lv.tick()
	var after_cd1 := [c.cooldown, c.detect_count]
	lv.free()

	if at_40 != [C.FIRE_ICE_CRAB_DETECT_TICKS, 0, 0]:
		return "en E=40: %s" % str(at_40)
	if at_41 != [C.FIRE_ICE_CRAB_DETECT_TICKS + 1, 2, 0]:
		return "en E=41: %s" % str(at_41)
	if at_d30 != [C.FIRE_ICE_CRAB_ANIM_ATTACK_TICKS, 0, true]:
		return "en D=30: %s" % str(at_d30)
	if at_d31 != [C.FIRE_ICE_CRAB_ANIM_ATTACK_TICKS + 1, 6, 0, 0]:
		return "en D=31: %s" % str(at_d31)
	if before_fire != [C.FIRE_ICE_CRAB_FIRE_DELAY_TICKS - 1, false, 0]:
		return "antes de disparar: %s" % str(before_fire)
	if on_fire1 != [C.FIRE_ICE_CRAB_FIRE_DELAY_TICKS, true, C.FIRE_ICE_CRAB_BURST_COUNT - 1, 2]:
		return "primer par: %s" % str(on_fire1)
	if not ice_ok or not fire_ok:
		return "proyectiles fuera de rango (ice=%s fire=%s)" % [str(ice_ok), str(fire_ok)]
	if after_burst != [0, C.FIRE_ICE_CRAB_BURST_COUNT * 2]:
		return "fin de ráfaga: %s" % str(after_burst)
	if at_d120 != [C.FIRE_ICE_CRAB_ATTACK_END_TICKS, 0]:
		return "en D=120: %s" % str(at_d120)
	if at_end != [0, 0, C.FIRE_ICE_CRAB_COOLDOWN_TICKS]:
		return "fin de ataque: %s" % str(at_end)
	if after_cd != [0, 0] or after_cd1 != [0, 1]:
		return "recarga G=80: cd=%s cd+1=%s" % [str(after_cd), str(after_cd1)]
	return true


## Proyectil: gravedad +0,25 (dy += 0,125 px/tick^2) y rebote único contra
## terreno con vy = -3 (ysp = -1,5 px/tick); tras rebotar ya no rebota otra vez.
func test_proyectil_gravedad_y_rebote_terreno() -> Variant:
	var lv := _lv([])
	_standing(lv, 100, 780)
	# El suelo empieza en y = 50 * 16 = 800; colocamos el proyectil justo encima.
	var shot := FireIceCrab.Shot.new()
	shot.setup_crab_shot("crabice", 500, 795, 0x100, 0x200,
		PlayerHealth.SHIELD_LIGHTNING,
		C.FIRE_ICE_CRAB_SHOT_DEFLECT_ICE_SPEED * C.FIRE_ICE_CRAB_SHOT_SPEED_UNIT)
	lv.add_projectile(shot)

	# Tick 1: baja a y = 797 (y + half_h = 800 toca suelo) -> rebota con ysp = -0x180.
	lv.tick()
	var after_bounce := [shot.bounced, shot.ysp, shot.x]
	# Tick 2: sube 1,5 px y suma gravedad +0x20.
	var y_sub_before := shot.y_sub
	lv.tick()
	var step2 := [shot.y_sub - y_sub_before, shot.ysp]
	# Al caer de nuevo al suelo (con bounced == true) ya no rebota y atraviesa.
	_ticks(lv, 30)
	var fell_through := shot.y > 800 and shot.ysp > 0
	lv.free()

	if after_bounce != [true, C.FIRE_ICE_CRAB_SHOT_BOUNCE_YSP, 501]:
		return "rebote en suelo: %s" % str(after_bounce)
	if step2 != [C.FIRE_ICE_CRAB_SHOT_BOUNCE_YSP, C.FIRE_ICE_CRAB_SHOT_BOUNCE_YSP + C.FIRE_ICE_CRAB_SHOT_GRAVITY]:
		return "tick tras rebote: %s" % str(step2)
	if not fell_through:
		return "debe atravesar el suelo tras el único rebote"
	return true


## Escudos: el de fuego desvía crabfire sin dañar (vy = -8, rapidez = dir + 5)
## y NO protege de crabice; el eléctrico desvía crabice sin dañar y NO protege
## de crabfire; sin escudo ambos dañan sin destruirse.
func test_escudos_desvio_y_dano() -> Variant:
	# 1. Escudo de fuego + crabfire -> desvía sin dañar.
	var lv1 := _lv([])
	var p1 := _standing(lv1, 500, 780)
	p1.shield = PlayerHealth.SHIELD_FIRE
	p1.rings = 5
	var s1 := FireIceCrab.Shot.new()
	s1.setup_crab_shot("crabfire", 500, 780, -0x100, 0x100,
		PlayerHealth.SHIELD_FIRE,
		-C.FIRE_ICE_CRAB_SHOT_DEFLECT_FIRE_SPEED * C.FIRE_ICE_CRAB_SHOT_SPEED_UNIT)
	lv1.add_projectile(s1)
	lv1.tick()
	var fire_deflect := [p1.hurt, p1.shield, s1.bounced, s1.active, s1.xsp, s1.ysp]
	lv1.free()

	# 2. Escudo eléctrico + crabice -> desvía sin dañar.
	var lv2 := _lv([])
	var p2 := _standing(lv2, 500, 780)
	p2.shield = PlayerHealth.SHIELD_LIGHTNING
	p2.rings = 5
	var s2 := FireIceCrab.Shot.new()
	s2.setup_crab_shot("crabice", 500, 780, 0x100, 0x100,
		PlayerHealth.SHIELD_LIGHTNING,
		C.FIRE_ICE_CRAB_SHOT_DEFLECT_ICE_SPEED * C.FIRE_ICE_CRAB_SHOT_SPEED_UNIT)
	lv2.add_projectile(s2)
	lv2.tick()
	var ice_deflect := [p2.hurt, p2.shield, s2.bounced, s2.active, s2.xsp, s2.ysp]
	lv2.free()

	# 3. Escudo cruzado (fuego contra crabice) -> daña y pierde escudo.
	var lv3 := _lv([])
	var p3 := _standing(lv3, 500, 780)
	p3.shield = PlayerHealth.SHIELD_FIRE
	p3.rings = 5
	var s3 := FireIceCrab.Shot.new()
	s3.setup_crab_shot("crabice", 500, 780, 0x100, 0x100,
		PlayerHealth.SHIELD_LIGHTNING,
		C.FIRE_ICE_CRAB_SHOT_DEFLECT_ICE_SPEED * C.FIRE_ICE_CRAB_SHOT_SPEED_UNIT)
	lv3.add_projectile(s3)
	lv3.tick()
	var cross_fire := [p3.hurt, p3.shield, s3.bounced, s3.active]
	lv3.free()

	# 4. Escudo cruzado (eléctrico contra crabfire) -> daña y pierde escudo.
	var lv4 := _lv([])
	var p4 := _standing(lv4, 500, 780)
	p4.shield = PlayerHealth.SHIELD_LIGHTNING
	p4.rings = 5
	var s4 := FireIceCrab.Shot.new()
	s4.setup_crab_shot("crabfire", 500, 780, -0x100, 0x100,
		PlayerHealth.SHIELD_FIRE,
		-C.FIRE_ICE_CRAB_SHOT_DEFLECT_FIRE_SPEED * C.FIRE_ICE_CRAB_SHOT_SPEED_UNIT)
	lv4.add_projectile(s4)
	lv4.tick()
	var cross_elec := [p4.hurt, p4.shield, s4.bounced, s4.active]
	lv4.free()

	var want_ysp := C.FIRE_ICE_CRAB_SHOT_DEFLECT_YSP + C.FIRE_ICE_CRAB_SHOT_GRAVITY
	if fire_deflect != [false, PlayerHealth.SHIELD_FIRE, true, true,
			-C.FIRE_ICE_CRAB_SHOT_DEFLECT_FIRE_SPEED * C.FIRE_ICE_CRAB_SHOT_SPEED_UNIT, want_ysp]:
		return "escudo fuego + crabfire: %s" % str(fire_deflect)
	if ice_deflect != [false, PlayerHealth.SHIELD_LIGHTNING, true, true,
			C.FIRE_ICE_CRAB_SHOT_DEFLECT_ICE_SPEED * C.FIRE_ICE_CRAB_SHOT_SPEED_UNIT, want_ysp]:
		return "escudo eléctrico + crabice: %s" % str(ice_deflect)
	if cross_fire != [true, PlayerHealth.SHIELD_NONE, false, true]:
		return "escudo fuego + crabice: %s" % str(cross_fire)
	if cross_elec != [true, PlayerHealth.SHIELD_NONE, false, true]:
		return "escudo eléctrico + crabfire: %s" % str(cross_elec)
	return true


## Cuerpo: tocarlo sin atacar daña; atacando lo destruye con rebote, sonido y
## cadena de puntos; animaciones y proyectiles en LevelObjectLooks.
func test_cuerpo_dano_destruccion_y_dibujo() -> Variant:
	# 1. Sin atacar -> daña al jugador.
	var c1 := FireIceCrab.create(1, "Active object 4", 600, 780)
	var lv1 := _lv([c1])
	var p1 := _standing(lv1, 600, 780)
	p1.rings = 5
	lv1.tick()
	var hurt_res := [p1.hurt, c1.dead]
	lv1.free()

	# 2. En bola -> destruye con rebote, sonido y cadena.
	var c2 := FireIceCrab.create(2, "Active object 4", 600, 740)
	var lv2 := _lv([c2])
	var sounds: Array = []
	lv2.sound_requested.connect(func(n: String) -> void: sounds.append(n))
	var p2 := _falling_ball(lv2, 600, 735, 0x200)
	lv2.tick()
	var kill_res := [c2.dead, p2.ysp <= C.BADNIK_BOUNCE_MIN_Y, p2.chain_bonus,
		ObjectSampleNames.BADNIK_DESTROY in sounds]
	lv2.free()

	# 3. LevelObjectLooks: animación del cangrejo y handles de crabice/crabfire.
	var c3 := FireIceCrab.create(3, "Active object 4", 600, 740)
	c3.anim_id = 6
	var ice_shot := FireIceCrab.Shot.new()
	ice_shot.setup_crab_shot("crabice", 0, 0, 0x100, -0x100, PlayerHealth.SHIELD_LIGHTNING, 0xA0)
	var fire_shot := FireIceCrab.Shot.new()
	fire_shot.setup_crab_shot("crabfire", 0, 0, -0x100, -0x100, PlayerHealth.SHIELD_FIRE, -0x2A0)
	var looks := [LevelObjectLooks.badnik_anim(c3, null),
		LevelObjectLooks.projectile_handle(ice_shot),
		LevelObjectLooks.projectile_handle(fire_shot)]

	if hurt_res != [true, false]:
		return "contacto sin atacar: %s" % str(hurt_res)
	if kill_res != [true, true, 1, true]:
		return "destrucción: %s" % str(kill_res)
	if looks != [6, 1539, 1562]:
		return "LevelObjectLooks: %s" % str(looks)
	return true


## Carga real de los layouts de Peak Panic Acto 1 y Acto 2: 5 cangrejos en cada acto.
func test_carga_layouts_act1_y_act2() -> Variant:
	var r1 := ObjectLoader.load_layout("res://assets/peak_panic/layout/act1.json")
	var r2 := ObjectLoader.load_layout("res://assets/peak_panic/layout/act2.json")
	if not r1.ok or not r2.ok:
		return "no cargó layout (act1=%s act2=%s)" % [str(r1.ok), str(r2.ok)]
	var a1 := 0
	for b: Badnik in r1.badniks:
		if b is FireIceCrab:
			a1 += 1
	var a2 := 0
	for b: Badnik in r2.badniks:
		if b is FireIceCrab:
			a2 += 1
	if [a1, a2] != [5, 5]:
		return "cangrejos cargados: act1=%d act2=%d (esperado 5, 5)" % [a1, a2]
	return true
