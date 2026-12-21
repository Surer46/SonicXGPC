extends RefCounted
## Bloque A11: plataformas de la ruta de Sonic en Final Fall Act 1
## (PlatformFall, MovingBlock1 / MovingBlock 2 y Active 74 / CrumblingBlock).

const C := preload("res://engine/physics_constants.gd")
const H := preload("res://engine/tests/helpers.gd")
const LEVEL_SCENE := preload("res://engine/simulation/level/level.tscn")
const COLLISION := "res://assets/final_fall/collision/act1.json"
const WATER := "res://assets/water/water.json"
const LAYOUT := "res://assets/final_fall/layout/act1.json"


static func _load_ff1() -> Level:
	var lv: Level = LEVEL_SCENE.instantiate()
	lv.screen_size_override = Vector2i(320, 224)
	lv.load_level(COLLISION, WATER, 9, H.apply_ff_zone(lv, 1), LAYOUT)
	return lv


static func _find_platform(lv: Level, id: int) -> LevelObject:
	for o: LevelObject in lv.platforms:
		if o.id == id:
			return o
	return null


static func _lv(platforms: Array, lamps: Array = [], water: WaterLevel = null) -> Level:
	var lv: Level = LEVEL_SCENE.instantiate()
	lv.screen_size_override = Vector2i(320, 224)
	var m := LevelCollisionMap.create(128, 64)
	var full := m.add_tile(TileCollision.make_full())
	# Suelo sólido en y = 800..1023.
	m.fill_rect(0, 50, 128, 14, full)
	lv.load_map(m, water)
	lv.set_objects([], [], [], [], [], [], lamps, platforms)
	return lv


static func _player_on(lv: Level, px: int, py: int) -> Player:
	var p := lv.add_player(ReplayInput.new(), px, py)
	p.grounded = true
	p.ground_angle = 0
	p.xsp = 0
	p.ysp = 0
	p.gsp = 0
	return p


static func _ticks(lv: Level, n: int) -> void:
	for i in n:
		lv.tick()


## a) El cargador instancia las 20 plataformas de la ruta de Sonic en FF1
## (7 PlatformFall, 2 MovingBlock1, 2 MovingBlock 2, 9 Active 74) y deja
## inertes las 15 restantes dentro del mapa (1 descartada fuera del mapa).
## La barrera de personaje ("Great! A WALL!") no queda inerte con Sonic (A129).
func test_carga_plataformas_acto1() -> Variant:
	var res := ObjectLoader.load_layout(LAYOUT)
	if not res.ok:
		return "no cargó %s" % LAYOUT
	var pf_count := 0
	var mb1_count := 0
	var mb2_count := 0
	var cb_count := 0
	for o: LevelObject in res.platforms:
		if o is PlatformFall:
			pf_count += 1
		elif o is MovingBlock:
			if (o as MovingBlock).phase_sign == 1:
				mb1_count += 1
			else:
				mb2_count += 1
		elif o is CrumblingBlock:
			cb_count += 1
	if [pf_count, mb1_count, mb2_count, cb_count, res.platforms.size()] != [7, 2, 2, 9, 20]:
		return "cuentas de plataformas: %s" % str([pf_count, mb1_count, mb2_count, cb_count, res.platforms.size()])
	var inert_plat := {}
	for e: Dictionary in res.inert:
		if str(e["kind"]) == "platform":
			var nm := str(e["object"])
			inert_plat[nm] = int(inert_plat.get(nm, 0)) + 1
	var want_inert_plat := {
		"Rotate Hang Position": 6,
		# A14: las 2 bossplatform ya no son inertes (van en boss_platforms).
		"Active 23": 1,
		"Active 54": 1,
	}
	if inert_plat != want_inert_plat:
		return "plataformas inertes: %s" % str(inert_plat)
	if int(res.discarded_by_kind.get("platform", 0)) != 1:
		return "descartes platform: %s" % str(res.discarded_by_kind)
	return true


## b) PlatformFall: el jugador se mantiene encima, la plataforma acelera y cae
## al pisarla y se detiene al tocar terreno sólido (#1899/#1900) o agua (#1902).
func test_platform_fall_cae_y_se_detiene_en_limite() -> Variant:
	# Mapa de prueba sin Platform End: suelo sólido en y = 432 (fila 27).
	var pf := PlatformFall.create(1, "PlatformFall", 400, 400)
	var lv: Level = LEVEL_SCENE.instantiate()
	lv.screen_size_override = Vector2i(320, 224)
	var m := LevelCollisionMap.create(128, 64)
	var full := m.add_tile(TileCollision.make_full())
	m.fill_rect(0, 27, 128, 37, full)
	lv.load_map(m)
	lv.set_objects([], [], [], [], [], [], [], [pf])
	# Cara superior de apoyo: y - d3 - height_radius = 400 - 7 - 19 = 374.
	var p := _player_on(lv, 400, 374)
	p.grounded = false
	p.ysp = 0x100
	lv.tick()
	if not pf.is_standing(p) or not pf.triggered:
		var st := [pf.is_standing(p), pf.triggered, p.pixel_y(), pf.y]
		lv.free()
		return "no aterrizó/activó en tick 1: %s" % str(st)
	_ticks(lv, 25)
	if pf.y <= 400 or p.standing_on != pf or p.pixel_y() != pf.y - (C.PLATFORM_FALL_Y_RADIUS + C.PLATFORM_SOLID_EXTRA_D3) - p.height_radius:
		var mid := [pf.y, p.pixel_y(), p.standing_on == pf]
		lv.free()
		return "no cayó/arrastró tras 25 ticks: %s" % str(mid)
	_ticks(lv, 120)
	var floor_dist := TileSensor.object_floor_dist(lv.collision_map, LevelCollisionMap.Layer.A, pf.x, pf.y, C.PLATFORM_FALL_Y_RADIUS)
	var stopped_y := pf.y
	_ticks(lv, 20)
	var stayed := pf.y == stopped_y
	var end_state := [floor_dist <= 0, stayed, pf.active, p.standing_on == pf,
		p.pixel_y() == pf.y - (C.PLATFORM_FALL_Y_RADIUS + C.PLATFORM_SOLID_EXTRA_D3) - p.height_radius]
	lv.free()
	if end_state != [true, true, true, true, true]:
		return "parada en terreno (mapa prueba): %s (y=%d d=%d)" % [str(end_state), stopped_y, floor_dist]

	# Acto 1 real: id=157 se detiene con su borde inferior sobre el suelo real (y=1495).
	var lv1 := _load_ff1()
	var pf157 := _find_platform(lv1, 157) as PlatformFall
	var p157 := lv1.add_player(ReplayInput.new(), pf157.x, pf157.y - (C.PLATFORM_FALL_Y_RADIUS + C.PLATFORM_SOLID_EXTRA_D3) - C.SONIC_HEIGHT_RADIUS)
	p157.grounded = false
	p157.ysp = 0x100
	_ticks(lv1, 200)
	var d157 := TileSensor.object_floor_dist(lv1.collision_map, LevelCollisionMap.Layer.A, pf157.x, pf157.y, C.PLATFORM_FALL_Y_RADIUS)
	var bot157 := pf157.y + C.PLATFORM_FALL_Y_RADIUS
	var y157 := pf157.y
	_ticks(lv1, 20)
	var stayed157 := pf157.y == y157
	lv1.free()
	if d157 > 0 or bot157 != 1495 or (bot157 + d157) != 1494 or not stayed157:
		return "parada terreno id=157: y=%d bot=%d d=%d stayed=%s (suelo real y=1495)" % [y157, bot157, d157, str(stayed157)]

	# Límite por nivel del agua (#1902/#1903: hotspot en water_y - 10 -> centro en water_y - 10 + 13 = 433).
	var w := WaterLevel.create(430)
	var pfw := PlatformFall.create(2, "PlatformFall", 400, 400)
	var lvw := _lv([pfw], [], w)
	var pw := _player_on(lvw, 400, 374)
	pw.grounded = false
	pw.ysp = 0x100
	_ticks(lvw, 150)
	var water_state := [pfw.y, pfw.at_water, pfw.ysp_sub]
	lvw.free()
	if water_state != [433, true, 0]:
		return "límite agua: %s" % str(water_state)
	return true


## c) MovingBlock1 y MovingBlock 2: pausa 59 ticks, luego oscilan en fase opuesta
## con Cos(C)*27; el jugador parado encima se desplaza lo mismo en píxeles enteros.
func test_moving_block_posicion_y_arrastre() -> Variant:
	var mb1 := MovingBlock.create(10, "MovingBlock1", 400, 500, 1)
	var mb2 := MovingBlock.create(11, "MovingBlock 2", 520, 500, -1)
	if mb1.y != 527 or mb2.y != 473:
		return "y inicial: %s" % str([mb1.y, mb2.y])
	var lv := _lv([mb1, mb2])
	var d3 := C.MOVING_BLOCK_Y_RADIUS + C.PLATFORM_SOLID_EXTRA_D3
	var start_py := 527 - d3 - C.SONIC_HEIGHT_RADIUS
	var p := _player_on(lv, 400, start_py)
	p.grounded = false
	p.ysp = 0x100
	# 59 ticks de pausa: C sigue en 0, mb1 sigue en 527.
	_ticks(lv, 59)
	if [mb1.y, mb2.y, mb1.angle_deg, p.pixel_y(), p.standing_on == mb1] != [527, 473, 0, start_py, true]:
		var s59 := [mb1.y, mb2.y, mb1.angle_deg, p.pixel_y(), p.standing_on == mb1]
		lv.free()
		return "tras pausa 59 ticks: %s" % str(s59)
	# 121 ticks más -> angle_deg = 121, cos(121°)*27 = -13.906 (negativo no entero):
	# floor(-13.906) = -14 -> 486; floor(+13.906) = +13 -> 513 (igual que Fusion #1731).
	_ticks(lv, 121)
	var delta_player := p.pixel_y() - start_py
	if [mb1.y, mb2.y, delta_player] != [486, 513, -41]:
		var s180 := [mb1.y, mb2.y, delta_player]
		lv.free()
		return "tick 180: %s (esperado [486, 513, -41])" % str(s180)
	if MovingBlock.cos_offset(91, 1) != -1 or MovingBlock.cos_offset(91, -1) != 0:
		lv.free()
		return "suelo en 91 grados: +1=%d -1=%d (esperado -1, 0)" % [MovingBlock.cos_offset(91, 1), MovingBlock.cos_offset(91, -1)]
	# 59 ticks más -> angle_deg = 180, extremo opuesto (473 / 527).
	_ticks(lv, 59)
	var at_180 := [mb1.y, mb2.y, mb1.angle_deg, p.pixel_y() - start_py]
	if at_180 != [473, 527, 180, -54]:
		lv.free()
		return "extremo 180 grados: %s" % str(at_180)
	# #1730: segunda pausa de 59 ticks en 180°; en el tick 60 reanuda (angle_deg = 181).
	_ticks(lv, 59)
	var after_pause2 := [mb1.angle_deg, mb1.pause_timer, mb1.y, mb2.y]
	lv.tick()
	var after_resume := mb1.angle_deg
	lv.free()
	if after_pause2 != [180, 59, 473, 527] or after_resume != 181:
		return "segunda pausa 180 grados (#1730): pause=%s resume=%d" % [str(after_pause2), after_resume]
	return true


## d) Active 74 (CrumblingBlock): al pisarlo aguanta 60 ticks sólido; al tick 61
## pierde solidez (suelta al jugador) y cae (A - 60) / 4 px/tick hasta tocar el
## suelo y destruirse (#2152-#2156).
func test_crumbling_block_retardo_caida_y_destruccion() -> Variant:
	var cb := CrumblingBlock.create(20, "Active 74", 400, 400)
	var lv := _lv([cb])
	var d3 := C.CRUMBLING_BLOCK_Y_RADIUS + C.PLATFORM_SOLID_EXTRA_D3
	var start_py := 400 - d3 - C.SONIC_HEIGHT_RADIUS
	var p := _player_on(lv, 400, start_py)
	p.grounded = false
	p.ysp = 0x100
	# Tick 1: aterriza, dispara triggered = true y timer pasa a 1 en el mismo tick (#2152/#2154).
	lv.tick()
	if not cb.triggered or cb.timer != 1 or not cb.solid or cb.y != 400 or not cb.is_standing(p):
		var s1 := [cb.triggered, cb.timer, cb.solid, cb.y, cb.is_standing(p)]
		lv.free()
		return "tick 1 Active 74: %s" % str(s1)
	# 59 ticks más (total 60 ticks sólido): timer llega a 60 -> sigue sólido en y = 400.
	_ticks(lv, 59)
	if [cb.timer, cb.solid, cb.y, cb.is_standing(p)] != [60, true, 400, true]:
		var s60 := [cb.timer, cb.solid, cb.y, cb.is_standing(p)]
		lv.free()
		return "tick 60 Active 74: %s" % str(s60)
	# Tick 61 (timer = 61 > 60): pierde solidez y suelta al jugador.
	lv.tick()
	if cb.solid or p.on_object or p.standing_on != null:
		var s61 := [cb.solid, p.on_object, p.standing_on]
		lv.free()
		return "tick 61 Active 74 no soltó: %s" % str(s61)
	# 8 ticks más (timer = 69): suma de (A - 60) / 4 para A = 61..69 es exactamente 8 -> y == 408.
	_ticks(lv, 8)
	var y_after_8 := cb.y
	# Al llegar al suelo en y = 800 se destruye (active = false).
	_ticks(lv, 120)
	var destroyed := not cb.active
	lv.free()
	if y_after_8 != 408 or not destroyed:
		return "caída / destrucción Active 74: y_after_8=%d (esperado 408) destroyed=%s" % [y_after_8, str(destroyed)]
	return true


## e) Dos jugadores en la misma plataforma: los dos son llevados por el bloque
## sin interferirse (regla 6c).
func test_dos_jugadores_en_misma_plataforma() -> Variant:
	var mb := MovingBlock.create(30, "MovingBlock1", 400, 500, 1)
	var lv := _lv([mb])
	var d3 := C.MOVING_BLOCK_Y_RADIUS + C.PLATFORM_SOLID_EXTRA_D3
	var start_py := 527 - d3 - C.SONIC_HEIGHT_RADIUS
	var p1 := _player_on(lv, 390, start_py)
	var p2 := _player_on(lv, 410, start_py)
	p1.grounded = false
	p1.ysp = 0x100
	p2.grounded = false
	p2.ysp = 0x100
	_ticks(lv, 180)
	var want_py := mb.y - d3 - C.SONIC_HEIGHT_RADIUS
	var r := [p1.standing_on == mb, p2.standing_on == mb, p1.pixel_y() == want_py, p2.pixel_y() == want_py, mb.y < 527]
	lv.free()
	if r != [true, true, true, true, true]:
		return "dos jugadores en plataforma: %s" % str(r)
	return true


## f) Respawn desde un Lamp Post: todas las plataformas vuelven a su estado
## inicial mediante reset_spawn().
func test_respawn_lamp_post_reinicia_plataformas() -> Variant:
	var lp := LampPost.create(1, "Lamp Post", 300, 769)
	var pf := PlatformFall.create(2, "PlatformFall", 400, 400)
	var mb := MovingBlock.create(3, "MovingBlock1", 500, 500, 1)
	var cb := CrumblingBlock.create(4, "Active 74", 600, 400)
	var pf_far := PlatformFall.create(5, "PlatformFall", 1800, 400)
	var lv := _lv([pf, mb, cb, pf_far], [lp])
	var p := _player_on(lv, 300, 780)
	# Activa el Lamp Post en x = 300.
	lv.tick()
	if not lv.checkpoints.has(p.get_instance_id()):
		lv.free()
		return "no activó Lamp Post"
	# Altera el estado de las tres plataformas (cae pf, avanza mb, destruye cb).
	pf.triggered = true
	pf.ysp_sub = 0x100
	pf.y = 420
	pf.y_sub = 420 << C.SUBPIXEL_SHIFT
	_ticks(lv, 90)
	cb.triggered = true
	cb.solid = false
	cb.timer = 90
	cb.y = 550
	cb.active = false
	if mb.angle_deg == 0 or pf.y == 400 or cb.active:
		lv.free()
		return "las plataformas no se alteraron antes del respawn"
	# Mata al jugador y avanza hasta que reaparezca en el Lamp Post.
	PlayerHealth.kill(p)
	var respawned := false
	for i in 240:
		lv.tick()
		if not p.dead and not p.gone:
			respawned = true
			break
	var state := [
		respawned,
		p.pixel_x() == 300,
		pf.y == 400 and not pf.triggered and pf.ysp_sub == 0 and pf.loaded,
		mb.y == 527 and mb.angle_deg == 0 and mb.pause_timer == 0 and mb.loaded,
		cb.y == 400 and cb.active and cb.solid and not cb.triggered and cb.timer == 0 and cb.loaded,
		not pf_far.loaded,
	]
	lv.free()
	if state != [true, true, true, true, true, true]:
		return "estado tras respawn en Lamp Post: %s" % str(state)
	return true


## g) MovingBlock aplasta contra el techo (#1732/#1734) y contra el suelo (#1733/#1735)
## en Final Fall Act 1 real (ids 329 y 330).
func test_moving_block_aplastamiento_techo_y_suelo() -> Variant:
	# Techo (#1734): MovingBlock1 id=329 en (6821, 2384), techo real en y=2324.
	var lv1 := _load_ff1()
	var mb329 := _find_platform(lv1, 329) as MovingBlock
	var d3 := C.MOVING_BLOCK_Y_RADIUS + C.PLATFORM_SOLID_EXTRA_D3
	var start_py := mb329.y - d3 - C.SONIC_HEIGHT_RADIUS
	var p1 := lv1.add_player(ReplayInput.new(), mb329.x, start_py)
	p1.grounded = false
	p1.ysp = 0x100
	var dead_tick_ceil := -1
	var head_at_death := 0
	var on_obj_at_death := true
	for i in 260:
		lv1.tick()
		if p1.dead and dead_tick_ceil == -1:
			dead_tick_ceil = i + 1
			head_at_death = p1.pixel_y() - p1.height_radius
			on_obj_at_death = p1.on_object
			break
	lv1.free()
	if dead_tick_ceil == -1 or head_at_death < 2324 or on_obj_at_death:
		return "aplastamiento techo id=329: dead_tick=%d head=%d on_obj=%s" % [dead_tick_ceil, head_at_death, str(on_obj_at_death)]

	# Suelo (#1733): MovingBlock 2 id=330 en (6943, 2384), suelo real en y=2442.
	var lv2 := _load_ff1()
	var mb330 := _find_platform(lv2, 330) as MovingBlock
	var p2 := lv2.add_player(ReplayInput.new(), mb330.x, 2442 - C.SONIC_HEIGHT_RADIUS)
	p2.grounded = true
	var dead_tick_floor := -1
	for i in 260:
		lv2.tick()
		if p2.dead and dead_tick_floor == -1:
			dead_tick_floor = i + 1
			break
	lv2.free()
	if dead_tick_floor == -1:
		return "aplastamiento suelo id=330 no mató al jugador"
	return true


## h) MovingBlock mantiene el mismo angle_deg y fase opuesta aunque bloques
## separados >128 px entren en cámara en ticks distintos (#1728-#1731).
func test_moving_block_sincronizado_fuera_de_camara() -> Variant:
	# Mapa de prueba: dos bloques separados 256 px (distintos tramos de mark_obj_gone).
	var mb1 := MovingBlock.create(40, "MovingBlock1", 800, 500, 1)
	var mb2 := MovingBlock.create(41, "MovingBlock 2", 1056, 500, -1)
	var lv := _lv([mb1, mb2])
	var p := _player_on(lv, 100, 780)
	lv.tick()
	# Acerca la cámara para cargar solo mb1 durante 100 ticks y luego ambos.
	p.set_pixel_position(450, 780)
	lv.camera.reset_to_target()
	_ticks(lv, 100)
	var mid_ok := mb1.loaded and not mb2.loaded and mb1.angle_deg == mb2.angle_deg and mb1.pause_timer == mb2.pause_timer
	p.set_pixel_position(900, 780)
	lv.camera.reset_to_target()
	_ticks(lv, 60)
	var end_ok := (mb1.loaded and mb2.loaded and mb1.angle_deg == mb2.angle_deg
		and mb1.y == 500 + MovingBlock.cos_offset(mb1.angle_deg, 1)
		and mb2.y == 500 + MovingBlock.cos_offset(mb2.angle_deg, -1))
	lv.free()
	if not mid_ok or not end_ok:
		return "desincronización en mapa de prueba: mid=%s end=%s" % [str(mid_ok), str(end_ok)]

	# Acto 1 real (CHECK3_DESYNC): ids 329, 330 y 331 mantienen idéntico angle_deg.
	var lv1 := _load_ff1()
	var mb329 := _find_platform(lv1, 329) as MovingBlock
	var mb330 := _find_platform(lv1, 330) as MovingBlock
	var mb331 := _find_platform(lv1, 331) as MovingBlock
	var p1 := lv1.add_player(ReplayInput.new(), 5800, 2400)
	p1.grounded = true
	lv1.tick()
	p1.set_pixel_position(6450, 2400)
	lv1.camera.reset_to_target()
	_ticks(lv1, 120)
	p1.set_pixel_position(6850, 2400)
	lv1.camera.reset_to_target()
	_ticks(lv1, 60)
	var angles := [mb329.angle_deg, mb330.angle_deg, mb331.angle_deg]
	var loaded_all := mb329.loaded and mb330.loaded and mb331.loaded
	var opp_phase := (mb329.y == mb329.spawn_y + MovingBlock.cos_offset(mb329.angle_deg, 1)
		and mb330.y == mb330.spawn_y + MovingBlock.cos_offset(mb330.angle_deg, -1)
		and mb329.y == mb331.y)
	lv1.free()
	if not loaded_all or angles[0] != angles[1] or angles[1] != angles[2] or not opp_phase:
		return "desincronización Act 1 ids 329/330/331: angles=%s loaded=%s opp=%s" % [str(angles), str(loaded_all), str(opp_phase)]
	return true


## i) Al desplomarse CrumblingBlock, un jugador que solo empujaba su costado
## desde el suelo mantiene grounded == true y pierde pushing (CHECK4_CRUMBLE_PUSH).
func test_crumbling_block_empujando_mantiene_grounded() -> Variant:
	var cb := CrumblingBlock.create(42, "Active 74", 400, 760)
	var lv := _lv([cb])
	var inp1 := ReplayInput.new().add(InputState.make(false, true), 80)
	var p1 := lv.add_player(inp1, 355, 781)
	p1.grounded = true
	var d3 := C.CRUMBLING_BLOCK_Y_RADIUS + C.PLATFORM_SOLID_EXTRA_D3
	var p2 := _player_on(lv, 400, 760 - d3 - C.SONIC_HEIGHT_RADIUS)
	p2.grounded = false
	p2.ysp = 0x100
	var p1_was_pushing := false
	var p1_grounded_after := false
	var p1_pushing_after := true
	for i in 65:
		lv.tick()
		if cb.is_pushing(p1):
			p1_was_pushing = true
		if not cb.solid:
			p1_grounded_after = p1.grounded
			p1_pushing_after = p1.pushing
			break
	var cb_solid := cb.solid
	lv.free()
	if not p1_was_pushing or cb_solid or not p1_grounded_after or p1_pushing_after:
		return "crumble push: was_push=%s solid=%s grounded=%s pushing=%s" % [
			str(p1_was_pushing), str(cb_solid), str(p1_grounded_after), str(p1_pushing_after)]
	return true


## j) PlatformFall con velocidad 16.16: frena desde el tope (98304) hasta 0
## en 150 +- 1 ticks como Fusion (#1901).
func test_platform_fall_frenado_desde_tope() -> Variant:
	var pf := PlatformFall.create(43, "PlatformFall", 400, 200)
	var lv := _lv([pf])
	var p := _player_on(lv, 400, 200 - (C.PLATFORM_FALL_Y_RADIUS + C.PLATFORM_SOLID_EXTRA_D3) - C.SONIC_HEIGHT_RADIUS)
	p.grounded = false
	p.ysp = 0x100
	# Acelera hasta el tope 1,5 px/tick (98304 en 16.16) y verifica que no lo supera.
	for i in 100:
		lv.tick()
		if pf.ysp_sub >= C.PLATFORM_FALL_MAX_SPEED:
			break
	_ticks(lv, 20)
	if pf.ysp_sub != C.PLATFORM_FALL_MAX_SPEED:
		var sp := pf.ysp_sub
		lv.free()
		return "tope 16.16 incorrecto: ysp_sub=%d (esperado %d)" % [sp, C.PLATFORM_FALL_MAX_SPEED]
	# Al aterrizar en otro suelo (grounded == true fuera de la plataforma), #1901 NO frena.
	pf.set_standing(p, false)
	p.set_pixel_position(100, 780)
	p.grounded = true
	p.on_object = false
	p.standing_on = null
	p.ysp = 0
	var sp_before_ground := pf.ysp_sub
	_ticks(lv, 10)
	var sp_after_ground := pf.ysp_sub
	var p_grounded := p.grounded
	if not p_grounded or sp_after_ground != sp_before_ground:
		lv.free()
		return "#1901 frenó con jugador en suelo: grounded=%s antes=%d después=%d" % [str(p_grounded), sp_before_ground, sp_after_ground]
	# Separa al jugador en el aire fuera de la plataforma y cuenta ticks hasta ysp_sub == 0.
	var decel_ticks := 0
	for i in 200:
		p.set_pixel_position(100, 100)
		p.grounded = false
		p.on_object = false
		p.standing_on = null
		p.ysp = 0
		lv.tick()
		decel_ticks += 1
		if pf.ysp_sub == 0:
			break
	var final_sp := pf.ysp_sub
	lv.free()
	if final_sp != 0 or absi(decel_ticks - 150) > 1:
		return "frenado 16.16: ticks=%d (esperado 150+-1) ysp_sub=%d" % [decel_ticks, final_sp]
	return true


## k) MovingBlock congela su Y cuando el jugador está muerto (#1731).
func test_moving_block_congelado_con_jugador_muerto() -> Variant:
	var mb := MovingBlock.create(44, "MovingBlock1", 400, 500, 1)
	var lv := _lv([mb])
	var p := _player_on(lv, 300, 780)
	_ticks(lv, 80)
	PlayerHealth.kill(p)
	var y_frozen := mb.y
	var angle_before := mb.angle_deg
	_ticks(lv, 30)
	var y_after := mb.y
	var angle_after := mb.angle_deg
	lv.free()
	if y_after != y_frozen or angle_after <= angle_before:
		return "congelado con jugador muerto (#1731): y %d->%d angle %d->%d" % [y_frozen, y_after, angle_before, angle_after]
	return true


## l) CrumblingBlock se destruye al pasar el borde inferior de cámara + 150 sin suelo (#2156).
func test_crumbling_block_destruccion_fuera_de_camara() -> Variant:
	var lv: Level = LEVEL_SCENE.instantiate()
	lv.screen_size_override = Vector2i(320, 224)
	var m := LevelCollisionMap.create(128, 64) # Sin suelo sólido.
	lv.load_map(m)
	var cb := CrumblingBlock.create(45, "Active 74", 400, 300)
	lv.set_objects([], [], [], [], [], [], [], [cb])
	var d3 := C.CRUMBLING_BLOCK_Y_RADIUS + C.PLATFORM_SOLID_EXTRA_D3
	var p := _player_on(lv, 400, 300 - d3 - C.SONIC_HEIGHT_RADIUS)
	p.grounded = false
	p.ysp = 0x100
	lv.tick()
	if not cb.triggered:
		lv.free()
		return "Active 74 no se activó en mapa sin suelo"
	# Mantiene la cámara fija arriba mientras el bloque cae sin suelo debajo.
	for i in 120:
		p.set_pixel_position(300, 100)
		p.grounded = false
		p.ysp = 0
		lv.camera.reset_to_target()
		lv.tick()
		if not cb.active:
			break
	var bottom: int = lv.camera.cam_y + lv.camera.screen_size().y + C.CRUMBLING_BLOCK_DESTROY_MARGIN
	var still_active := cb.active
	var final_y := cb.y
	lv.free()
	if still_active or final_y <= bottom:
		return "destrucción #2156 sin suelo: active=%s y=%d bottom=%d" % [str(still_active), final_y, bottom]
	return true


## m) Al reaparecer P1 (Level._respawn), un segundo jugador P2 que empujaba
## el costado de una plataforma desde el suelo mantiene grounded == true y
## limpia pushing == false (separación standing/pushing en level.gd:394-399).
func test_respawn_empujando_plataforma_mantiene_grounded() -> Variant:
	var lp := LampPost.create(46, "Lamp Post", 300, 769)
	var cb := CrumblingBlock.create(47, "Active 74", 400, 760)
	var lv := _lv([cb], [lp])
	var p1 := _player_on(lv, 300, 780)
	var inp2 := ReplayInput.new().add(InputState.make(false, true), 300)
	var p2 := lv.add_player(inp2, 355, 781)
	p2.grounded = true
	var p2_was_pushing := false
	for i in 30:
		lv.tick()
		if cb.is_pushing(p2) and p2.pushing and p2.grounded:
			p2_was_pushing = true
			break
	if not p2_was_pushing:
		var st := [cb.is_pushing(p2), p2.pushing, p2.grounded]
		lv.free()
		return "P2 no llegó a empujar la plataforma antes de morir P1: %s" % str(st)
	PlayerHealth.kill(p1)
	var respawned := false
	var p2_grounded := false
	var p2_pushing := true
	for i in 240:
		lv.tick()
		if not p1.dead and not p1.gone:
			respawned = true
			p2_grounded = p2.grounded
			p2_pushing = p2.pushing
			break
	lv.free()
	if not respawned or not p2_grounded or p2_pushing:
		return "respawn empujando plataforma: respawned=%s grounded=%s pushing=%s" % [
			str(respawned), str(p2_grounded), str(p2_pushing)]
	return true
