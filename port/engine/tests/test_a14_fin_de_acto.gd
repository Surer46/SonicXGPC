extends RefCounted
## Bloque A14: fin de acto de Final Fall (G213, G215, G216, G217, G226, #572/#573, #2088).
## Eventos en docs/eventos/final-fall-fin-de-acto.txt.

const C := preload("res://engine/physics_constants.gd")


const LEVEL_SCENE := preload("res://engine/simulation/level/level.tscn")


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
	# #1769: la vista ya sube entre los dos disparadores; B / 2 truncado (B = 30 y 31 dan 15).
	var up := [lv.act_end.boss_b, lv.camera.boss_offset_y]
	_hold(lv, p, 600, 1)
	up.append_array([lv.act_end.boss_b, lv.camera.boss_offset_y])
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
	if up != [30, 15, 31, 15]:
		return "subida entre disparadores (B, offset): %s" % str(up)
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
	var p := _standing(lv, 600)
	# El jugador avanza 1 px por tick: la cámara cruza el disparador min siguiéndolo.
	for x in range(600, 761):
		_hold(lv, p, x, 1)
	var start := lv.camera.cam_x + 160
	lv.act_end.capsule_ready = 1
	_hold(lv, p, 1100, 1)
	var after1 := lv.camera.cam_x + 160
	_hold(lv, p, 1100, 9)
	var after10 := lv.camera.cam_x + 160
	_hold(lv, p, 1100, 400)
	var end_x := lv.camera.cam_x + 160
	var b := lv.act_end.boss_b
	lv.free()
	# El centro de la vista (160 px a la derecha de cam_x) se congela al cruzar el disparador min
	# (700) y desde ahí suma 2 por tick: sin salto.
	if start != 701 or [after1, after10] != [702, 720]:
		return "avance: %d, %d (partía de %d)" % [after1, after10, start]
	if end_x != 1000 or b != 0:
		return "final: centro %d, B %d" % [end_x, b]
	return true


## G226: el layout real da las plataformas 391 y 392 (imagen 61 x 50, hotspot (30, 32)).
func test_plataformas_del_jefe_en_el_layout() -> Variant:
	var res := ObjectLoader.load_layout("res://assets/final_fall/layout/act1.json")
	var got := []
	for b: Dictionary in res.boss_platforms:
		got.append([b["id"], b["x"], b["y"]])
	if got != [[391, 11218, 1256], [392, 11480, 1256]]:
		return "plataformas: %s" % str(got)
	if res.boss_lock_x != 11076 or res.boss_min_x != 11345:
		return "disparadores: %d, %d" % [res.boss_lock_x, res.boss_min_x]
	return true


## #2218-#2223: el jugador de pie la hunde 3 px en 15 ticks (0,2 por tick); al irse vuelve a su sitio,
## también si se va sin saltar (#2218 es una condición negada).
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
	# Se va sin saltar (sigue en el suelo): #2218 negado la hace subir.
	p.set_pixel_position(100, 770)
	for i in 3:
		lv.tick()
	var mid := [bp.steps, bp.y]
	for i in 20:
		lv.tick()
	var off := [bp.steps, bp.y]
	lv.free()
	if on != [true, true, 15, 703] or not top_ok:
		return "encima: %s, tope %s" % [str(on), str(top_ok)]
	# El primer tick fuera todavía figura encima (SolidObject corre después): baja 2 en 3 ticks.
	if mid != [13, 702] or off != [0, 700]:
		return "al irse: %s, %s" % [str(mid), str(off)]
	return true


## #2219: al saltar, en el primer tick el jugador todavía figura encima pero ya está en el aire:
## la plataforma empieza a subir en ese mismo tick.
func test_plataforma_del_jefe_sube_al_saltar() -> Variant:
	var lv := _lv()
	var bp := BossPlatform.create(391, "bossplatform", 400, 700)
	lv.boss_platforms = [bp]
	var source := ReplayInput.new().add(InputState.new(), 40)
	source.add(InputState.make(false, false, false, false, true, true), 1)
	var p := lv.add_player(source, 400, 640)
	p.grounded = false
	for i in 40:
		lv.tick()
	var before := [bp.is_standing(p), p.grounded, bp.steps]
	lv.tick()
	var after := [p.grounded, bp.steps]
	lv.free()
	if before != [true, true, 15] or after != [false, 14]:
		return "antes %s, al saltar %s" % [str(before), str(after)]
	return true


## Regla 6c: con dos jugadores se hunde si cualquiera está de pie encima (aunque el primero esté en
## el aire o en otro sitio) y sube cuando ninguno lo está.
func test_plataforma_del_jefe_dos_jugadores() -> Variant:
	var lv := _lv()
	var bp := BossPlatform.create(391, "bossplatform", 400, 700)
	lv.boss_platforms = [bp]
	var first := lv.add_player(ReplayInput.new(), 100, 300)
	var second := lv.add_player(ReplayInput.new(), 400, 640)
	first.grounded = false
	second.grounded = false
	for i in 40:
		# El primer jugador se queda en el aire, lejos.
		first.set_pixel_position(100, 300)
		first.grounded = false
		first.ysp = 0
		lv.tick()
	var sunk := [bp.is_standing(first), bp.is_standing(second), bp.steps]
	# El primero en el suelo en otro punto y el segundo se va: sube.
	for i in 20:
		first.set_pixel_position(100, 780)
		first.grounded = true
		second.set_pixel_position(700, 770)
		lv.tick()
	var up := bp.steps
	lv.free()
	if sunk != [false, true, 15] or up != 0:
		return "hundida %s, al irse %d" % [str(sunk), up]
	return true


## #2048 se ejecuta una sola vez: si algo vuelve a poner D = 0, el letrero quieto no lo repite.
func test_letrero_pone_d_una_sola_vez() -> Variant:
	var lv := _lv()
	var sp := Signpost.create(1000, 799)
	sp.airborne = false
	for i in C.SIGNPOST_REST_TICKS + 1:
		sp.step(lv)
	var first := lv.act_end.finished
	lv.act_end.finished = 0
	sp.step(lv)
	var again := lv.act_end.finished
	lv.free()
	if [first, again] != [1, 0]:
		return "D: %d y después %d" % [first, again]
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
	if r[8] != ["twinkie star", "zoneend"] or r[9].is_empty():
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
		# ysp por debajo de -$400: sin arrastre de aire, xsp se conserva en el tick.
		p.ysp = -0x500
		p.xsp = 6 << 8
		p.gsp = 0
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


static func _capsule_parts() -> Array:
	var parts := [
		{"id": 148, "object": "Active object 18", "part": "capsule", "x": 1000, "y": 876},
		{"id": 106, "object": "Active 44", "part": "capsule_button", "x": 990, "y": 796},
		{"id": 134, "object": "Active 43", "part": "capsule_base", "x": 980, "y": 790},
	]
	for i in 10:
		parts.append({"id": 123 + i, "object": "Active 47", "part": "capsule_animal", "x": 985 + i * 3, "y": 770})
	return parts


## G216: con J == 1 el botón pisado da D == 1 a los 120 ticks (A == 120 y L == 0); nacen las
## puertas, se destruyen bajo la vista y los 10 animales salen y se destruyen. Misma semilla,
## mismo resultado.
func test_capsula_boton_animales_y_fin() -> Variant:
	var runs := []
	for run in 2:
		var lv := _lv(10)
		lv.act_end.set_goal_parts(_capsule_parts())
		var sounds := []
		lv.act_end.sound_requested.connect(func(n: String) -> void: sounds.append(n))
		var p := _standing(lv, 1100)
		_hold(lv, p, 1100, 3)
		var cap := lv.act_end.capsule
		var before := [lv.act_end.capsule_ready, cap.pressed]
		lv.act_end.boss_defeated()
		var deaths := []
		var finished_at := -1
		var door_ticks := 0
		for t in 700:
			_hold(lv, p, 1000, 1)
			if t == 0:
				door_ticks = cap.doors.size()
			if finished_at < 0 and lv.act_end.finished == 1:
				finished_at = t
			deaths.append(cap.animals_alive())
		var first_free := deaths.find(9)
		runs.append([before, lv.act_end.capsule_ready, cap.anim, sounds.slice(0, 2), door_ticks, cap.doors_destroyed,
			finished_at, cap.button_a, cap.animals_alive(), first_free, deaths.find(0)])
		lv.free()
	var r: Array = runs[0]
	if r[0] != [0, false] or r[1] != 1 or r[2] != C.CAPSULE_OPEN_ANIM or r[3] != ["Sound_Destroy", "zoneend"]:
		return "botón: %s" % str(r.slice(0, 4))
	if r[4] != 2 or r[5] != true:
		return "puertas: %s" % str(r.slice(4, 6))
	# El botón se pisa en el tick 0 (A = 1): A == 120 en el tick 119.
	if r[6] != C.CAPSULE_BUTTON_TICKS - 1:
		return "D == 1 en el tick %d" % r[6]
	if r[8] != 0 or r[10] < 0:
		return "animales vivos %d, todos fuera en %d" % [r[8], r[10]]
	if runs[0] != runs[1]:
		return "no determinista: %s vs %s" % [str(runs[0]), str(runs[1])]
	return true


## G217 #2093-#2097: TimeBonus por el reloj del acto (ticks).
func test_bono_de_tiempo_por_tramos() -> Variant:
	var cases := [[0, 50000], [2400, 50000], [2401, 10000], [3600, 10000], [3601, 5000], [5400, 5000],
		[5401, 1000], [7200, 1000], [7201, 500], [30000, 500]]
	var got := []
	for c: Array in cases:
		var lv := _lv()
		var p := _standing(lv, 600)
		p.act_time = c[0]
		lv.act_end.finished = 1
		_hold(lv, p, 600, 1)
		got.append([c[0], lv.act_end.time_bonus])
		lv.free()
	if got != cases:
		return "tramos: %s" % str(got)
	return true


## G217 #2088-#2112: 37 anillos y 3000 ticks de reloj: RingBonus 3700, TimeBonus 10000; paneles
## dentro en F 145 / 190 / 205 / 220; la transferencia (100 por tick, primero tiempo y luego anillos)
## acaba en F == 436 (tiempo 301..400, anillos 400..436); G == 2 ese tick, Ring Flash con G == 120
## (tick 554), fin con G == 150 (tick 584), una sola vez. El puntaje sube 13700 y el reloj se detiene.
func test_cuenta_de_bonos() -> Variant:
	var lv := _lv()
	var a := lv.act_end
	var p := _standing(lv, 600)
	p.rings = 37
	p.act_time = 3000
	var sounds := []
	var next_frames := []
	var flashes := []
	a.sound_requested.connect(func(n: String) -> void: sounds.append(n))
	a.act_finished.connect(func(f: int) -> void: next_frames.append(f))
	a.ring_flash_requested.connect(func(v: Vector2i) -> void: flashes.append(v))
	var score0 := p.score
	lv.lamp_posts = [LampPost.create(1, "Lamp Post", 1900, 700)]
	a.finished = 1
	var seen := {}
	var offsets_at := {}
	for i in 700:
		_hold(lv, p, 600, 1)
		var f := a.tally_frames
		if f == 1:
			seen["start"] = [a.time_bonus, a.ring_bonus, a.total_bonus, a.panel_offsets.duplicate()]
		if f == 229 or f == 230:
			seen["t%d" % f] = a.time_bonus_shown
		if f == 245 or f == 260:
			seen["s%d" % f] = [a.ring_bonus_shown, a.total_bonus_shown]
		if f == 221:
			offsets_at["panels"] = a.panel_offsets.duplicate()
		if a.final_frames == 2 and not seen.has("jingle"):
			seen["jingle"] = [f, a.time_bonus, a.ring_bonus, a.total_bonus, p.score - score0]
		if a.final_frames == C.BONUS_FLASH_G and not seen.has("flash"):
			seen["flash"] = f
		if next_frames.size() == 1 and not seen.has("end"):
			seen["end"] = [f, a.final_frames, p.rings, a.global_i]
	var r := [seen.get("start"), seen.get("t229"), seen.get("t230"), seen.get("s245"), seen.get("s260"),
		offsets_at.get("panels"), seen.get("jingle"), seen.get("end"), next_frames, p.act_time,
		p.score - score0, flashes.size()]
	# #2111, sonidos (#2089, #2105 / #2107 cada 2 ticks, #2109), #2112 (Lamp Posts) y #2113.
	# Blip: 50 en F 301..400 (tiempo) y 18 en F 401..436 (anillos), en los F impares.
	var extra := [seen.get("flash"), sounds.size(), sounds.count("zoneend"), sounds.count("Blip"),
		sounds.count("Jingle"), sounds.slice(0, 1), sounds.slice(-1), lv.lamp_posts.size(), a.act_text_anim]
	lv.free()
	if extra != [554, 70, 1, 68, 1, ["zoneend"], ["Jingle"], 0, 0]:
		return "destello, sonidos, postes, texto: %s" % str(extra)
	if r[0] != [10000, 3700, 0, [-300, 300, 300, 300, 300]]:
		return "inicio: %s" % str(r[0])
	if r[1] != false or r[2] != true or r[3] != [true, false] or r[4] != [true, true]:
		return "contadores visibles: %s" % str(r.slice(1, 5))
	if r[5] != [0, 0, 0, 0, 0]:
		return "paneles: %s" % str(r[5])
	if r[6] != [436, 0, 0, 13700, 13700]:
		return "fin de la transferencia: %s" % str(r[6])
	if r[7] != [584, 150, 0, 1] or r[8] != [6]:
		return "fin: %s %s" % [str(r[7]), str(r[8])]
	if r[9] != 3000 or r[10] != 13700 or r[11] != 1:
		return "reloj, puntaje, destellos: %s" % str(r.slice(9, 12))
	return true


## #572 / #573 / #2088: con D == 1 todos los jugadores dejan de recibir entrada, frenan solos y,
## en el suelo y quietos, toman la pose de victoria (anim 26); con D == 0 vuelve la pose normal.
func test_pose_de_victoria_y_jugadores_detenidos() -> Variant:
	var lv := _lv()
	var runner := lv.add_player(ReplayInput.new().add(InputState.make(false, true), 1000), 300, 780)
	var idle := lv.add_player(ReplayInput.new(), 700, 780)
	for p in [runner, idle]:
		p.grounded = true
		p.ground_angle = 0
	for i in 60:
		lv.tick()
	var moving := absi(runner.gsp) >> 8
	var before := [runner.victory_pose, idle.victory_pose, runner.control_locked, idle.control_locked]
	var sources := [runner.input_source, idle.input_source]
	lv.act_end.finished = 1
	lv.tick()
	# Cada jugador posa por su cuenta: el quieto ya, el que frena todavía no (regla 6c).
	var split := [runner.victory_pose, idle.victory_pose]
	for i in 199:
		lv.tick()
	# El bloqueo de control no cambia la fuente de entrada (regla 6d).
	var same_sources: bool = runner.input_source == sources[0] and idle.input_source == sources[1]
	var x_stop := runner.pixel_x()
	var locked := [runner.victory_pose, idle.victory_pose, runner.control_locked, idle.control_locked,
		runner.gsp, idle.gsp, PlayerAnimator.anim_for(runner), PlayerAnimator.anim_for(idle)]
	for i in 30:
		lv.tick()
	var still := runner.pixel_x() == x_stop
	lv.act_end.finished = 0
	lv.tick()
	var after := [runner.victory_pose, PlayerAnimator.anim_for(runner)]
	lv.free()
	if moving < 2 or before != [false, false, false, false]:
		return "antes: velocidad %d, %s" % [moving, str(before)]
	if split != [false, true] or not same_sources:
		return "por separado: %s, mismas fuentes %s" % [str(split), str(same_sources)]
	if locked != [true, true, true, true, 0, 0, 26, 26] or not still:
		return "detenidos: %s, quieto %s" % [str(locked), str(still)]
	if after[0] != false or after[1] == 26:
		return "D == 0: %s" % str(after)
	return true


## En el acto 1 (H == 1) la cápsula del layout no se carga (contenido muerto); en el acto 2 sí.
func test_capsula_solo_en_el_acto_2() -> Variant:
	var r1 := ObjectLoader.load_layout("res://assets/final_fall/layout/act1.json")
	var r2 := ObjectLoader.load_layout("res://assets/final_fall/layout/act2.json")
	var a1 := ActEnd.create(9)
	a1.set_goal_parts(r1.goal_parts)
	var a2 := ActEnd.create(10)
	a2.set_goal_parts(r2.goal_parts)
	var got := [a1.capsule == null, a1.unused_capsule_parts, a2.capsule != null,
		a2.capsule.animals.size() if a2.capsule != null else -1]
	if got != [true, 15, true, 10]:
		return "cápsula por acto: %s" % str(got)
	return true


## #2044 - #2046: en el aire, el letrero rebota en los bordes de la vista y pierde 1 de velocidad
## cada 100 ms (6 ticks).
func test_letrero_rebota_y_frena() -> Variant:
	var lv := _lv()
	var cam_left := lv.camera.cam_x
	var sp := Signpost.create(cam_left - 5, 300)
	sp.speed = 60
	sp.step(lv)
	var dir_left := sp.direction
	sp.x = cam_left + lv.camera.screen_size().x + 5
	sp.step(lv)
	var dir_right := sp.direction
	sp.speed = 60
	for t in 60:
		lv.tick_count = t
		sp.a = 0.0
		sp.step(lv)
	var r := [dir_left, dir_right, sp.airborne, sp.speed]
	lv.free()
	if r != [1, -1, true, 50]:
		return "bordes y freno: %s" % str(r)
	return true


## #1959: con B == 100 entre los dos disparadores, F = 1. #1772: con J == 1 y el jugador a la
## izquierda del disparador min, M vuelve a su X.
func test_camara_de_jefe_f_y_retorno() -> Variant:
	var lv := _lv()
	lv.act_end.set_boss_camera(500, 900)
	var p := _standing(lv, 600)
	_hold(lv, p, 600, 99)
	var r := [lv.act_end.boss_b, lv.act_end.tally_frames]
	_hold(lv, p, 600, 1)
	r.append_array([lv.act_end.boss_b, lv.act_end.tally_frames])
	lv.act_end.capsule_ready = 1
	lv.act_end.capsule_x = 1200
	lv.act_end.camera_m = 950
	_hold(lv, p, 600, 1)
	r.append(lv.act_end.camera_m)
	lv.free()
	if r != [99, 0, 100, 1, 900]:
		return "B, F, B, F, M: %s" % str(r)
	return true


## #2064: con L != 0 el botón pisado no termina el acto.
func test_capsula_con_l_distinto_de_cero() -> Variant:
	var lv := _lv(10)
	lv.act_end.set_goal_parts(_capsule_parts())
	var cap := lv.act_end.capsule
	cap.animal_l = 1
	var p := _standing(lv, 1000)
	_hold(lv, p, 1000, 200)
	var r := [cap.pressed, cap.button_a > C.CAPSULE_BUTTON_TICKS, lv.act_end.finished]
	lv.free()
	if r != [true, true, 0]:
		return "pisado, contador, D: %s" % str(r)
	return true


## #2113 / #2114: la animación de "Act N" es H - 1.
func test_texto_de_acto_2() -> Variant:
	var lv := _lv(10)
	lv.tick()
	var anim := lv.act_end.act_text_anim
	lv.free()
	if anim != 1:
		return "act_text_anim en el acto 2: %d" % anim
	return true


## Al poner los límites de otro mapa, la cámara pierde el desplazamiento de la cámara de jefe.
func test_limites_nuevos_quitan_el_desplazamiento() -> Variant:
	var lv := _lv()
	lv.camera.boss_offset_y = 50
	lv.camera.set_limits_from_map(2048, 1024)
	var offset := lv.camera.boss_offset_y
	lv.free()
	if offset != 0:
		return "boss_offset_y: %d" % offset
	return true


## Frame 10: la Y es fija hasta la cápsula (A270), M sigue a la cámara antes de la cápsula
## (#1870) y la cuenta termina en el frame 51.
func test_camara_de_jefe_del_acto_2() -> Variant:
	var lv := _lv(10)
	lv.act_end.set_boss_camera(500, 700)
	lv.act_end.capsule_x = 1000
	var p := _standing(lv, 600)
	for x in range(600, 761):
		_hold(lv, p, x, 1)
	_hold(lv, p, 760, 120)
	var r := [lv.act_end.camera_m, lv.act_end.boss_z, lv.camera.boss_offset_y]
	lv.act_end.capsule_ready = 1
	_hold(lv, p, 1100, 25)
	r.append_array([lv.camera.boss_offset_y, lv.camera.cam_x + 160])
	r.append_array([ActEnd.create(9).next_frame, lv.act_end.next_frame])
	lv.free()
	# M = 699 (último centro < 700); 25 ticks de +2 desde ahí: 749.
	if r != [699, true, 50, 0, 749, 6, 51]:
		return "M, Z, offset, offset con J, centro, frames: %s" % str(r)
	return true


## Acto 2 con el mapa real: pisar el botón de la cápsula suelta los 10 animales y ninguno arranca
## dentro del terreno.
func test_capsula_del_acto_2_en_el_mapa_real() -> Variant:
	var lv: Level = LEVEL_SCENE.instantiate()
	lv.screen_size_override = Vector2i(320, 224)
	lv.load_level("res://assets/final_fall/collision/act2.json", "res://assets/water/water.json", 10,
		Vector2i.ZERO, "res://assets/final_fall/layout/act2.json")
	var cap: Capsule = lv.act_end.capsule if lv.act_end != null else null
	if cap == null:
		lv.free()
		return "el acto 2 no cargó la cápsula"
	var p := lv.add_player(ReplayInput.new(), cap.button_x + 13, cap.button_y - 40)
	p.set_pixel_position(cap.button_x + 13, cap.button_y - p.height_radius)
	p.grounded = true
	var pressed_before := cap.pressed
	var in_terrain := 0
	for an: Dictionary in cap.animals:
		for dy: int in [0, C.CAPSULE_ANIMAL_FOOT]:
			if Signpost.solid_at(lv.collision_map, int(an["x"]), int(an["y"]) + dy):
				in_terrain += 1
				break
	lv.tick()
	var released := 0
	for an: Dictionary in cap.animals:
		if an["alive"] and an["released"]:
			released += 1
	var r := [pressed_before, cap.pressed, cap.animals.size(), released, in_terrain]
	lv.free()
	if r != [false, true, 10, 10, 0]:
		return "pisado antes, pisado, animales, sueltos, dentro del terreno: %s" % str(r)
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
