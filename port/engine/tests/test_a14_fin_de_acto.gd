extends RefCounted
## Bloque A14: fin de acto de Final Fall (G213, G215, G216, G217, G226, #572/#573, #2088).
## Eventos en docs/eventos/final-fall-fin-de-acto.txt.

const C := preload("res://engine/physics_constants.gd")


const LEVEL_SCENE := preload("res://engine/level/level.tscn")


## Mapa 128 x 64 celdas (2048 x 1024), suelo desde y = 800. Pantalla 320 x 224.
static func _lv(frame := 9) -> Level:
	var lv: Level = LEVEL_SCENE.instantiate()
	lv.screen_size_override = Vector2i(320, 224)
	var m := LevelCollisionMap.create(128, 64)
	var full := m.add_tile(TileCollision.make_full())
	m.fill_rect(0, 50, 128, 14, full)
	lv.load_map(m, null, frame)
	lv.set_objects([], [], [], [], [], [], [])
	lv.act_end = ActEnd.create(frame)
	return lv


static func _standing(lv: Level, x: int) -> Player:
	var p := lv.add_player(ReplayInput.new(), x, 780)
	p.grounded = true
	p.ground_angle = 0
	return p


## Deja al jugador quieto en x durante n ticks.
static func _hold(lv: Level, p: Player, x: int, n: int) -> void:
	for i in n:
		p.set_pixel_position(x, 780)
		p.grounded = true
		p.xsp = 0
		p.ysp = 0
		p.gsp = 0
		lv.tick()


## G213 / G189: al cruzar "Activate boss camera min" la X de la cámara se congela y no vuelve
## atrás; la vista sube B / 2 (B de 0 a 100 en 100 ticks: 50 px) y se congela con el jugador en
## el suelo (#1964). Con el combate pedido una vez (sonido 'boss', señal boss_fight_requested).
func test_camara_de_jefe() -> Variant:
	var lv := _lv()
	lv.act_end.set_boss_camera(500, 700)
	var sounds := []
	var fights := []
	lv.act_end.sound_requested.connect(func(n: String) -> void: sounds.append(n))
	lv.act_end.boss_fight_requested.connect(func() -> void: fights.append(1))
	var p := _standing(lv, 600)
	_hold(lv, p, 600, 30)
	var r1 := [lv.act_end.boss_lock_active, lv.act_end.boss_min_active, fights.size()]
	_hold(lv, p, 760, 60)
	var cam_x := lv.camera.cam_x
	var r2 := [lv.act_end.boss_lock_active, lv.act_end.boss_min_active]
	_hold(lv, p, 1000, 120)
	var r3 := [lv.camera.cam_x == cam_x, lv.camera.min_x == lv.camera.max_x, lv.camera.boss_offset_y,
		lv.act_end.boss_z, lv.act_end.boss_b, sounds, fights.size()]
	_hold(lv, p, 300, 5)
	var back := lv.camera.cam_x
	lv.free()
	if r1 != [true, false, 0]:
		return "entre disparadores: %s" % str(r1)
	if r2 != [false, true]:
		return "tras el min: %s" % str(r2)
	if r3 != [true, true, 50, true, 100, ["boss"], 1]:
		return "congelada: %s" % str(r3)
	if back != cam_x:
		return "la cámara retrocedió: %d -> %d" % [cam_x, back]
	return true


## #1770 - #1772: con J == 1 la vista avanza 2 px por tick hasta la X de la cápsula; B baja 5 por tick.
func test_camara_avanza_a_la_capsula() -> Variant:
	var lv := _lv()
	lv.act_end.set_boss_camera(500, 700)
	lv.act_end.capsule_x = 1000
	var p := _standing(lv, 760)
	_hold(lv, p, 760, 60)
	var start := lv.camera.cam_x
	lv.act_end.capsule_ready = 1
	_hold(lv, p, 1100, 1)
	var after1 := lv.camera.cam_x
	_hold(lv, p, 1100, 9)
	var after10 := lv.camera.cam_x
	_hold(lv, p, 1100, 400)
	var end_x := lv.camera.cam_x
	var b := lv.act_end.boss_b
	lv.free()
	# La vista parte del disparador min (700) y suma 2 por tick.
	if [after1, after10] != [702, 720]:
		return "avance: %d, %d (partía de %d)" % [after1, after10, start]
	if end_x != 1000 or b != 0:
		return "final: x %d, B %d" % [end_x, b]
	return true


## G226: el layout real da las plataformas 391 y 392 (imagen 61 x 50, hotspot (30, 32)).
func test_plataformas_del_jefe_en_el_layout() -> Variant:
	var res := ObjectLoader.load_layout("res://assets/final_fall/layout/act1.json")
	var got := []
	for b: BossPlatform in res.boss_platforms:
		got.append([b.id, b.x, b.y])
	if got != [[391, 11218, 1256], [392, 11480, 1256]]:
		return "plataformas: %s" % str(got)
	if res.boss_lock_x != 11076 or res.boss_min_x != 11345:
		return "disparadores: %d, %d" % [res.boss_lock_x, res.boss_min_x]
	return true


## #2218-#2223: el jugador de pie la hunde 3 px en 15 ticks (0,2 por tick); al irse vuelve a su sitio.
func test_plataforma_del_jefe_se_hunde() -> Variant:
	var lv := _lv()
	var bp := BossPlatform.create(391, "bossplatform", 400, 700)
	lv.boss_platforms = [bp]
	var p := lv.add_player(ReplayInput.new(), 400, 640)
	p.grounded = false
	p.jumping = false
	for i in 40:
		lv.tick()
	var on := [bp.is_standing(p), p.grounded, bp.steps, bp.y]
	var top_ok: bool = p.pixel_y() + p.height_radius == bp.y - C.BOSS_PLATFORM_HALF_HEIGHT
	# Salta fuera (L == 0, #2219): si se fuera caminando, el flag 2 se queda apagado y la plataforma
	# sigue hundida hasta el siguiente salto.
	p.set_pixel_position(100, 770)
	p.grounded = false
	for i in 3:
		lv.tick()
	var mid := [bp.steps, bp.y]
	for i in 20:
		lv.tick()
	var off := [bp.steps, bp.y]
	lv.free()
	if on != [true, true, 15, 703] or not top_ok:
		return "encima: %s, tope %s" % [str(on), str(top_ok)]
	if mid != [12, 702] or off != [0, 700]:
		return "al irse: %s, %s" % [str(mid), str(off)]
	return true


## G215 #2030-#2048: el letrero nace al derrotar al jefe (I == 1, H == 1), cae, aterriza y 60 ticks
## después de aterrizar (C > 60) pone D = 1. Mismo resultado con la misma semilla.
func test_letrero_cae_y_termina_el_acto() -> Variant:
	var runs := []
	for run in 2:
		var lv := _lv()
		var p := _standing(lv, 1000)
		_hold(lv, p, 1000, 3)
		var sounds := []
		lv.act_end.sound_requested.connect(func(n: String) -> void: sounds.append(n))
		var before := lv.act_end.signpost == null
		lv.act_end.boss_defeated()
		var land := -1
		var done := -1
		var first_y := 0
		var spark_at_40 := []
		for t in 600:
			_hold(lv, p, 1000, 1)
			var sp := lv.act_end.signpost
			if t == 0:
				first_y = sp.y
			if t == 40:
				spark_at_40 = sp.sparkles.duplicate(true)
			if land < 0 and not sp.airborne:
				land = t
			if done < 0 and lv.act_end.finished == 1:
				done = t
				break
		var sp2 := lv.act_end.signpost
		runs.append([before, first_y, land, done, sp2.y, sp2.x, sp2.rest, sp2.anim, sounds, spark_at_40])
		lv.free()
	var r: Array = runs[0]
	if r[0] != true or r[1] < 600 or r[1] > 660:
		return "creación: %s" % str(r.slice(0, 2))
	if r[2] < 0 or r[3] - r[2] != C.SIGNPOST_REST_TICKS or r[4] != 799 or r[6] != 61 or r[7] != 1:
		return "aterrizaje: %s" % str(r.slice(2, 8))
	if r[8] != ["twinkie star"] or r[9].is_empty():
		return "sonido o destellos: %s %s" % [str(r[8]), str(r[9])]
	if runs[0] != runs[1]:
		return "no determinista: %s vs %s" % [str(runs[0]), str(runs[1])]
	return true


## #2042 / #2043: cada golpe desde abajo da Min(100 * D, 1000) puntos, con D creciente.
func test_letrero_gira_con_puntos_crecientes() -> Variant:
	var lv := _lv()
	var p := _standing(lv, 1000)
	_hold(lv, p, 1000, 3)
	lv.act_end.boss_defeated()
	_hold(lv, p, 1000, 1)
	var sp := lv.act_end.signpost
	var deltas := []
	var info := []
	for i in 12:
		sp.y = 500
		sp.a = 1.0
		p.set_pixel_position(sp.x, sp.y - 20)
		p.grounded = false
		p.ysp = -0x100
		p.gsp = 6 << 8
		p.facing_left = (i == 0)
		var s0 := p.score
		lv.tick()
		deltas.append(p.score - s0)
		if i < 2:
			info.append([sp.a, sp.direction, sp.speed, sp.hits])
	lv.free()
	if deltas != [100, 200, 300, 400, 500, 600, 700, 800, 900, 1000, 1000, 1000]:
		return "puntos: %s" % str(deltas)
	if info != [[-3.0, -1, 60, 2], [-3.0, 1, 60, 3]]:
		return "giro: %s" % str(info)
	return true


## H inicial por frame (frame 9 -> 1, frame 10 -> 2) y boss_defeated() solo cambia I.
func test_estado_inicial_por_acto() -> Variant:
	var a1 := ActEnd.create(9)
	var a2 := ActEnd.create(10)
	var other := ActEnd.create(-1)
	var r := [a1.end_kind, a2.end_kind, other.end_kind]
	if r != [1, 2, 1]:
		return "H por frame: %s" % str(r)
	var before := [a1.finished, a1.tally_frames, a1.final_frames, a1.end_kind, a1.capsule_ready]
	a1.boss_defeated()
	var after := [a1.finished, a1.tally_frames, a1.final_frames, a1.end_kind, a1.capsule_ready]
	if before != after or a1.boss_is_defeated != 1 or a2.boss_is_defeated != 0:
		return "boss_defeated(): %s -> %s, I = %d" % [str(before), str(after), a1.boss_is_defeated]
	return true
