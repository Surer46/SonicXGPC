extends RefCounted
## A19a: minijefe Fang del Acto 1. Eventos de G5, G6, G7, G10 y G189 (frame 9).
## Los valores esperados son literales sacados de los eventos y del layout.

const H := preload("res://engine/tests/helpers.gd")
const C = preload("res://engine/physics_constants.gd")
const FF1 := "res://assets/final_fall/collision/act1.json"
const WATER := "res://assets/water/water.json"
const LAYOUT := "res://assets/final_fall/layout/act1.json"


## Nivel mínimo: suelo plano en y = 160, fangstart en x 300 y fangboss en x 500.
## Fang en (fx, fy) con sus límites en x = lim_l y lim_r (16 px de ancho).
static func _mini(fx := 800, fy := 119, lim_l := 0, lim_r := 1900) -> Level:
	var lv: Level = H.BossLevel.new()
	lv.screen_size_override = Vector2i(320, 224)
	lv.load_map(H.flat_floor_map())
	var tr := [
		LevelTriggers.Trigger.create(1, "fangstart", "fang_boss_start", Rect2i(300, 0, 16, 208)),
		LevelTriggers.Trigger.create(2, "fangboss", "fang_boss_stop", Rect2i(500, 0, 16, 208)),
		LevelTriggers.Trigger.create(3, "Fang limit [Left]", "fang_limit_left", Rect2i(lim_l, 0, 16, 208)),
		LevelTriggers.Trigger.create(4, "Fang limit [Right]", "fang_limit_right", Rect2i(lim_r, 0, 16, 208)),
		LevelTriggers.Trigger.create(5, "fangboss 2", "fang_boss_floor", Rect2i(0, 160, 2048, 38)),
	]
	lv.set_objects([], [], [], [], [], [], [], [], [], [], tr)
	lv.fang = FangBoss.create(10, "Active 8", fx, fy)
	return lv


static func _log_sounds(f: FangBoss, log: Array) -> void:
	f.sound_requested.connect(func(n: String) -> void: log.append(["sound", n]))


static func _log_audio(f: FangBoss, log: Array) -> void:
	f.sound_requested.connect(func(n: String) -> void: log.append(["sound", n]))
	f.music_requested.connect(func(a: String, n: String, v: int) -> void: log.append([a, n, v]))


# --- a) Layout ----------------------------------------------------------------

func test_a_layout_un_fang_con_ocho_golpes_y_limites() -> Variant:
	var res := ObjectLoader.load_layout(LAYOUT, C.CHARACTER_SONIC, FangBoss.TRIGGER_TYPES)
	var rules := H.ff_rules(1)
	var bosses := rules.create_bosses(res.inert, res.inert_params, C.CHARACTER_KNUCKLES)
	if not res.ok or bosses.is_empty() or not bosses[0] is FangBoss:
		return "act1.json no cargó o no trae Fang"
	var f: FangBoss = bosses[0]
	if [f.id, f.object_name, f.x, f.y, f.hits_left] != [359, "Active 8", 6357, 2560, 8]:
		return "Fang: %s" % str([f.id, f.object_name, f.x, f.y, f.hits_left])
	var lt := LevelTriggers.new()
	lt.setup(res.triggers, H.ff_rules(1))
	var r := [lt.rect_of("fang_limit_left"), lt.rect_of("fang_limit_right"),
		lt.rect_of("fang_boss_start"), lt.rect_of("fang_boss_stop"), lt.rect_of("fang_boss_floor")]
	var want := [Rect2i(5856, 2450, 16, 208), Rect2i(6623, 2450, 16, 208),
		Rect2i(6046, 2444, 16, 208), Rect2i(6236, 2451, 16, 208), Rect2i(5856, 2599, 784, 38)]
	if r != want:
		return "disparadores: %s" % str(r)
	for e: Dictionary in res.inert:
		if str(e["object"]) in ["Active 8", "Active 9", "Active object 3", "Active object 14"]:
			return "%s sigue inerte" % e["object"]
	var lv: Level = H.BossLevel.new()
	lv.screen_size_override = Vector2i(320, 224)
	var start := H.apply_ff_zone(lv, 1)
	H.allow_fang_for_sonic(lv.zone)
	lv.load_level(FF1, WATER, 9, start, LAYOUT)
	var ok: bool = lv.fang != null and lv.fang.id == 359
	for b: Badnik in lv.badniks:
		if b.object_name == "Active 8":
			ok = false
	lv.free()
	return true if ok else "el nivel no instancia Fang una sola vez"


# --- b) Entrada y música ------------------------------------------------------

## Con la entrada sostenida a la izquierda: al tocar fangstart pierde el control,
## camina a la derecha, frena en fangboss y lo recupera con B <= 0.2 (51).
func test_b_entrada_bloquea_camina_frena_y_devuelve() -> Variant:
	var lv := _mini()
	var inp := H.hold(false, true, 2000)
	var p := lv.add_player(inp, 290, 141)
	lv.tick()
	# Tick 1: el jugador aún obedece (gsp = -12) y luego #78 suma 26.
	if not (p.control_locked and lv.fang.entry_started and p.gsp == 14):
		var msg := "tick 1: locked=%s gsp=%d" % [p.control_locked, p.gsp]
		lv.free()
		return msg
	var max_v := 0
	var n := 1
	while not lv.fang.fight_on and n < 400:
		lv.tick()
		n += 1
		max_v = maxi(max_v, p.gsp)
	var r := [lv.fang.stop_reached, lv.fang.fight_on, p.control_locked, p.gsp, p.input_source == inp]
	var px := p.pixel_x()
	var cam := [lv.camera.cam_x, lv.camera.cam_y]
	for i in 60:
		lv.tick()
	var moved_left := p.pixel_x() < px
	var cam2 := [lv.camera.cam_x, lv.camera.cam_y]
	var rise := [lv.fang.camera_rise, lv.camera.cam_y - lv.camera.view_y()]
	lv.free()
	if r != [true, true, false, 0, true]:
		return "al empezar la pelea: %s tras %d ticks" % [str(r), n]
	# #78 suma 26 mientras B < 512: el pico queda entre 512 y 537.
	if max_v < 0x200 or max_v >= 0x200 + 26:
		return "velocidad máxima de la caminata: %d" % max_v
	if not moved_left:
		return "tras devolver el control no obedece la entrada"
	if cam != cam2:
		return "la cámara se movió en la pelea: %s -> %s" % [str(cam), str(cam2)]
	if rise != [50, 50]:
		return "subida de la vista: %s" % str(rise)
	return true


## #94 funde la música del nivel de 100 a 0 (1 por tick) y #95 pide 'Fang Boss 1'
## a volumen 90 una sola vez.
func test_b_musica_en_orden() -> Variant:
	var lv := _mini()
	var log := []
	_log_audio(lv.fang, log)
	lv.add_player(ReplayInput.new(), 290, 141)
	for i in 300:
		lv.tick()
	lv.free()
	if log.size() != 101:
		return "peticiones: %d" % log.size()
	for i in 100:
		if log[i] != ["channel_volume", "Final Fall Act 1", 99 - i]:
			return "petición %d: %s" % [i, str(log[i])]
	if log[100] != ["play", "Fang Boss 1", 90]:
		return "última petición: %s" % str(log[100])
	return true


## Super (#96): además pausa 'Preview 4' y acelera 0,2 (#79).
func test_b_entrada_super() -> Variant:
	var lv := _mini()
	var log := []
	_log_audio(lv.fang, log)
	var p := lv.add_player(ReplayInput.new(), 290, 141)
	p.set_meta("super", true)
	lv.tick()
	var v := p.gsp
	for i in 150:
		lv.tick()
	lv.free()
	if v != 51:
		return "aceleración Super: %d" % v
	var tail := log.slice(100)
	if tail != [["play", "Fang Boss 1", 90], ["pause", "Preview 4", 0]]:
		return "música Super: %s" % str(tail)
	return true


## La entrada también funciona en el nivel real.
func test_b_entrada_en_act1() -> Variant:
	var lv: Level = H.BossLevel.new()
	lv.screen_size_override = Vector2i(320, 224)
	var start := H.apply_ff_zone(lv, 1)
	H.allow_fang_for_sonic(lv.zone)
	lv.load_level(FF1, WATER, 9, start, LAYOUT)
	var p := lv.add_player(ReplayInput.new(), 6050, 2560)
	var locked_seen := false
	var n := 0
	while not lv.fang.fight_on and n < 600:
		lv.tick()
		n += 1
		locked_seen = locked_seen or p.control_locked
	var r := [locked_seen, lv.fang.fight_on, p.control_locked, p.hurt, p.dead]
	var pos := [p.pixel_x(), p.pixel_y()]
	lv.free()
	if r != [true, true, false, false, false] or pos[0] < 6222 or pos[0] > 6330:
		return "entrada real: %s en %s tras %d ticks" % [str(r), str(pos), n]
	return true


## #76 corregido: tocar fangboss sin haber tocado fangstart no frena a nadie.
func test_b_fangboss_sin_fangstart_no_frena() -> Variant:
	var lv := _mini()
	var p := lv.add_player(ReplayInput.new(), 508, 141)
	p.gsp = 0x400
	lv.tick()
	var r := [lv.fang.stop_reached, p.gsp > 0x3E0, p.control_locked]
	lv.free()
	return true if r == [false, true, false] else "sin fangstart: %s" % str(r)


## #75 (corrección del port): un salto que pasa por encima de fangstart sin
## tocar su caja arranca la pelea. Caja en y [100, 160).
func test_b_salto_por_encima_de_fangstart() -> Variant:
	var lv := _mini()
	var start := Rect2i(300, 100, 16, 60)
	lv.triggers.triggers[0].rect = start
	var p := lv.add_player(ReplayInput.new(), 270, 70)
	p.grounded = false
	p.xsp = 0x400
	p.ysp = -0x300
	var touched := false
	var n := 0
	while not lv.fang.entry_started and n < 30:
		lv.tick()
		n += 1
		touched = touched or start.intersects(LevelTriggers.player_box(p))
	var r := [lv.fang.entry_started, touched, p.control_locked, p.pixel_y() < 86]
	while not lv.fang.fight_on and n < 400:
		lv.tick()
		n += 1
	r.append_array([lv.fang.fight_on, p.control_locked])
	lv.free()
	if r != [true, false, true, true, true, false]:
		return "salto por encima: %s tras %d" % [str(r), n]
	return true


## #76 con la misma regla que #75 (corrección del orquestador): si el jugador
## sin control cruza fangboss por encima de su caja, también se frena. Sin esto
## seguiría empujado a la derecha y sin control (bloqueo).
func test_b_por_encima_de_fangboss_tambien_frena() -> Variant:
	var lv := _mini()
	lv.triggers.triggers[1].rect = Rect2i(500, 170, 16, 10)
	var p := lv.add_player(ReplayInput.new(), 200, 141)
	lv.tick()
	if not (LevelTriggers.player_box(p).end.y <= 170):
		lv.free()
		return "el jugador ya solapa la caja de fangboss"
	p.gsp = 0x600
	var n := 0
	while not lv.fang.stop_reached and n < 200:
		lv.tick()
		n += 1
	var r := [lv.fang.entry_started, lv.fang.stop_reached]
	while not lv.fang.fight_on and n < 600:
		lv.tick()
		n += 1
	r.append_array([lv.fang.fight_on, p.control_locked])
	lv.free()
	if r != [true, true, true, false]:
		return "por encima de fangboss: %s tras %d" % [str(r), n]
	return true


## Por debajo del borde inferior no: con el borde en la parte alta de la caja del
## jugador (o más arriba) pasa de largo; 1 px más abajo ya la solapa.
func test_b_por_debajo_de_fangstart_no() -> Variant:
	var got := []
	# Borde inferior respecto a la parte alta de la caja del jugador en el suelo.
	for offset: int in [-27, 0, 1]:
		var lv := _mini()
		var p := lv.add_player(ReplayInput.new(), 200, 141)
		lv.tick()
		var top := LevelTriggers.player_box(p).position.y
		lv.triggers.triggers[0].rect = Rect2i(300, 0, 16, top + offset)
		p.gsp = 0x600
		var n := 0
		while p.pixel_x() <= 330 and not lv.fang.entry_started and n < 60:
			lv.tick()
			n += 1
		got.append([lv.fang.entry_started, p.pixel_x() > 330])
		lv.free()
	if got != [[false, true], [false, true], [true, false]]:
		return "por debajo: %s" % str(got)
	return true


# --- c) Patrulla --------------------------------------------------------------

## Pelea ya empezada, con el jugador p quieto fuera del alcance de Fang. Con
## airborne se le mantiene en el aire (L == 0) antes de cada tick.
static func _arena(fx := 800, lim_l := 0, lim_r := 1900) -> Array:
	var lv := _mini(fx, 119, lim_l, lim_r)
	var p := lv.add_player(ReplayInput.new(), 100, 141)
	var f: FangBoss = lv.fang
	f.entry_started = true
	f.stop_reached = true
	f.fight_on = true
	f.lead = p
	return [lv, p, f]


static func _tick_air(lv: Level, p: Player, airborne: bool) -> void:
	if airborne:
		p.set_pixel_position(100, 20)
		p.grounded = false
		p.ysp = 0
	lv.tick()


## Posición, dirección y B en ticks elegidos. A > 80 en el tick 81 (B = 1). Con
## jugador en el suelo (2 px): B 1..179 izquierda, 201..459 derecha, 481..739
## izquierda y 761 -> 200.
func test_c_patrulla_con_las_dos_velocidades() -> Variant:
	for air: bool in [false, true]:
		var v := 5 if air else 2
		var a := _arena(2000, 0, 3000)
		var lv: Level = a[0]
		var f: FangBoss = a[2]
		# Sin límites manda el tiempo del original; con ellos, A344.
		lv.triggers.clear()
		var got := []
		var want := [
			[80, 0, 2000, false],
			[81, 1, 2000 - v, true],
			[259, 179, 2000 - 179 * v, true],
			[260, 180, 2000 - 179 * v, true],
			[281, 201, 2000 - 178 * v, false],
			[539, 459, 2000 + 80 * v, false],
			[561, 481, 2000 + 79 * v, true],
			[819, 739, 2000 - 179 * v, true],
			[841, 200, 2000 - 179 * v, true],
			[842, 201, 2000 - 178 * v, false],
		]
		var t := 0
		for w: Array in want:
			while t < int(w[0]):
				_tick_air(lv, a[1], air)
				t += 1
			got.append([t, f.patrol, f.x, f.facing_left])
		lv.free()
		if got != want:
			return "patrulla (aire=%s): %s" % [air, str(got)]
	return true


## #115 / #116: el límite izquierdo pone B = 740 y mira a la derecha; el derecho
## B = 480 y mira a la izquierda. Solo al empezar el solape.
func test_c_limites() -> Variant:
	# Límite izquierdo en [600, 616): el cuerpo mirando a la izquierda empieza
	# en x - 70, así que solapa cuando x - 70 < 616 (x < 686).
	var a := _arena(700, 600, 1900)
	var lv: Level = a[0]
	var f: FangBoss = a[2]
	# La vista queda a la derecha del límite: se usa el del acto, sin alejarlo.
	(a[1] as Player).set_pixel_position(1000, 141)
	lv.camera.reset_to_target()
	while f.patrol != 740 and lv.tick_count < 200:
		lv.tick()
	var r := [lv.tick_count, f.x, f.facing_left]
	lv.tick()
	r.append(f.patrol)
	lv.free()
	if r != [88, 684, false, 741]:
		return "límite izquierdo: %s" % str(r)
	# Límite derecho en [900, 916): mirando a la derecha el cuerpo acaba en
	# x + 71, así que solapa cuando x + 71 > 900 (x > 829).
	a = _arena(800, 0, 900)
	lv = a[0]
	f = a[2]
	f.patrol_on = true
	f.wait_ticks = 81
	f.patrol = 200
	while f.patrol != 480 and lv.tick_count < 200:
		lv.tick()
	r = [lv.tick_count, f.x, f.facing_left]
	lv.tick()
	r.append_array([f.patrol, f.x])
	lv.free()
	if r != [15, 830, true, 481, 828]:
		return "límite derecho: %s" % str(r)
	return true


## #123 / #124: Active 9 delante según la dirección.
func test_c_hitbox_segun_direccion() -> Variant:
	var f := FangBoss.create(1, "Active 8", 1000, 100)
	var right := f.hitbox_rect()
	f.facing_left = true
	var left := f.hitbox_rect()
	if right != Rect2i(1034, 105, 46, 32) or left != Rect2i(920, 105, 46, 32):
		return "hitbox: %s / %s" % [str(right), str(left)]
	return true


## #101-#103 / #118: una frase por salto, solo en un tramo de la patrulla.
func test_c_frase_una_por_salto() -> Variant:
	var a := _arena(1000)
	var lv: Level = a[0]
	var p: Player = a[1]
	var f: FangBoss = a[2]
	var log := []
	_log_sounds(f, log)
	for i in 10:
		_tick_air(lv, p, true)
	var before := log.size()
	f.patrol_on = true
	f.wait_ticks = 81
	for i in 20:
		_tick_air(lv, p, true)
	var one := log.duplicate()
	p.set_pixel_position(100, 141)
	p.grounded = true
	lv.tick()
	for i in 20:
		_tick_air(lv, p, true)
	lv.free()
	if before != 0 or one != [["sound", "A cheap trick"]] or log.size() != 2:
		return "frase: antes=%d primera=%s total=%s" % [before, str(one), str(log)]
	return true


## #121 / #122 / #125 / #126: con C <= 1 cambia de animación y dispara una sola
## bala a (±38, 19) que avanza 6 px por tick y se borra fuera de la vista.
func test_c_disparo_unico() -> Variant:
	var a := _arena(800)
	var lv: Level = a[0]
	var f: FangBoss = a[2]
	var log := []
	_log_sounds(f, log)
	lv.tick()
	var r := [f.anim, f.bullet_active]
	f.hits_left = 1
	lv.tick()
	r.append_array([f.anim, f.bullet_active, f.bullet_x, f.bullet_y, f.bullet_left])
	lv.tick()
	r.append(f.bullet_x)
	for i in 200:
		lv.tick()
	r.append_array([f.bullet_active, log])
	lv.free()
	if r != [0, false, 1, true, 838, 138, false, 844, false, [["sound", "Sound_Release"]]]:
		return "disparo: %s" % str(r)
	return true


# --- d) y e) Golpes y daño ----------------------------------------------------
# Fang quieto en (800, 119) mirando a la derecha: cuerpo Rect2i(756, 88, 115, 72)
# y Active 9 Rect2i(834, 124, 46, 32). Se llama a la fase de contactos.

## Deja al jugador en (px, py), sano, con un anillo y las velocidades dadas.
static func _place(p: Player, px: int, py: int, attack: bool, grounded: bool, xsp := 0, ysp := 0) -> void:
	p.hurt = false
	p.invulnerable_time = 0
	p.invincible = false
	p.rings = 1
	p.rolling = attack
	p.jumping = attack and not grounded
	p.width_radius = 7 if attack else 9
	p.height_radius = 14 if attack else 19
	p.grounded = grounded
	p.xsp = xsp
	p.gsp = xsp if grounded else 0
	p.ysp = ysp
	p.set_pixel_position(px, py)


static func _contact(lv: Level, f: FangBoss) -> void:
	f._step_contacts(lv)
	f._step_hit_timer()


## Ocho golpes mezclados. Cada fila: [x, y, xsp, ysp, invencible, ysp esperada,
## xsp esperada].
func test_d_ocho_golpes() -> Variant:
	var a := _arena()
	var lv: Level = a[0]
	var p: Player = a[1]
	var f: FangBoss = a[2]
	var log := []
	_log_sounds(f, log)
	var rows := [
		[800, 76, 0x100, 0x400, false, -0x500, 0x100],    # desde arriba (#134)
		[800, 76, 0, 0x700, false, -0x700, 0],            # Min(-5, -G) con G = 7
		[876, 100, -0x400, 0x200, false, -0x500, 0x400],  # #132: sale a la derecha
		[751, 100, 0x100, 0x200, false, -0x500, -0x300],  # #133: sale a la izquierda
		[800, 76, 0, -0x200, false, -0x500, 0],           # subiendo
		[800, 76, 0x80, 0x100, true, -0x600, 0x80],       # #131: invencible
		[876, 100, -0x100, 0x100, false, -0x500, 0x300],  # Max(3, -B)
		[800, 76, 0, 0x580, false, -0x580, 0],
	]
	for i in rows.size():
		var w: Array = rows[i]
		_place(p, w[0], w[1], true, false, w[2], w[3])
		p.invincible = w[4]
		_contact(lv, f)
		var got := [f.hits_left, f.invuln, p.ysp, p.xsp, p.hurt]
		if got != [7 - i, 39, w[5], w[6], false]:
			lv.free()
			return "golpe %d: %s" % [i + 1, str(got)]
		var want_anim := 3 if f.hits_left <= 1 else 2
		if f.anim != want_anim:
			lv.free()
			return "golpe %d: animación %d" % [i + 1, f.anim]
		# Sin golpes mientras D > 0 (40 ticks contando el del golpe).
		for k in 39:
			_place(p, 800, 76, true, false, 0, 0x400)
			_contact(lv, f)
			if f.hits_left != 7 - i or p.ysp != 0x400:
				lv.free()
				return "golpe %d: contó con D > 0 (k = %d)" % [i + 1, k]
		if f.invuln != 0:
			lv.free()
			return "D no llegó a 0: %d" % f.invuln
	_place(p, 800, 76, true, false, 0, 0x400)
	_contact(lv, f)
	var end := [f.hits_left, p.ysp, log.count(["sound", "2c"])]
	lv.free()
	return true if end == [0, 0x400, 8] else "final: %s" % str(end)


## #131: invencible y SIN atacar (en el aire y en el suelo) golpea a Fang,
## rebota con -0x600 y no recibe daño.
func test_d_invencible_sin_atacar() -> Variant:
	for grounded: bool in [false, true]:
		var a := _arena()
		var lv: Level = a[0]
		var p: Player = a[1]
		var f: FangBoss = a[2]
		_place(p, 800, 141 if grounded else 100, false, grounded, 0, 0 if grounded else 0x100)
		p.invincible = true
		var attacking := BossCombat.is_attacking(p)
		f._step_contacts(lv)
		var got := [attacking, f.hits_left, f.invuln, p.ysp, p.hurt, p.rings]
		lv.free()
		if got != [false, 7, 40, -0x600, false, 1]:
			return "suelo=%s: %s" % [grounded, str(got)]
	return true


## Un salto real sobre Fang le quita un golpe y rebota al jugador.
func test_d_golpe_con_tick_real() -> Variant:
	var a := _arena()
	var lv: Level = a[0]
	var p: Player = a[1]
	var f: FangBoss = a[2]
	_place(p, 800, 70, true, false, 0, 0x400)
	var n := 0
	while f.hits_left == 8 and n < 10:
		lv.tick()
		n += 1
	var r := [f.hits_left, p.ysp, p.hurt]
	lv.free()
	return true if r == [7, -0x500, false] else "salto real: %s tras %d" % [str(r), n]


## Cada caso: [nombre, x, y, ataca, en suelo, C, D, herido, golpes que quita].
func test_e_dano_del_cuerpo_y_la_hitbox() -> Variant:
	var cases := [
		["#127 sin atacar en el aire", 800, 100, false, false, 8, 0, true, 0],
		["atacando en el aire", 800, 76, true, false, 8, 0, false, 1],
		["#130 rodando en el suelo", 800, 141, true, true, 8, 0, true, 1],
		["#128 hitbox atacando", 840, 130, true, false, 8, 0, true, 1],
		["#128 con C = 1", 840, 130, true, false, 1, 0, false, 1],
		["con D > 0", 800, 100, false, false, 8, 5, false, 0],
		["hitbox con D > 0", 840, 130, true, false, 8, 5, false, 0],
		["con C = 0", 800, 141, false, true, 0, 0, false, 0],
		["solo Active 9, sin el cuerpo", 885, 130, false, false, 8, 0, false, 0],
		["lejos", 600, 141, false, true, 8, 0, false, 0],
	]
	for c: Array in cases:
		var a := _arena()
		var lv: Level = a[0]
		var p: Player = a[1]
		var f: FangBoss = a[2]
		f.hits_left = c[5]
		f.invuln = c[6]
		_place(p, c[1], c[2], c[3], c[4])
		f._step_contacts(lv)
		var got := [p.hurt, int(c[5]) - f.hits_left]
		lv.free()
		if got != [c[7], c[8]]:
			return "%s: %s" % [c[0], str(got)]
	return true


## #129: la bala daña solo en el suelo, aun con D > 0, y no desaparece.
func test_e_bala() -> Variant:
	var r := []
	for grounded: bool in [true, false]:
		var a := _arena()
		var lv: Level = a[0]
		var p: Player = a[1]
		var f: FangBoss = a[2]
		f.invuln = 10
		f.bullet_active = true
		f.bullet_x = 190
		f.bullet_y = 141
		_place(p, 200, 141, false, grounded)
		f._step_contacts(lv)
		r.append_array([p.hurt, f.bullet_active])
		lv.free()
	return true if r == [true, true, false, true] else "bala: %s" % str(r)


## Dos jugadores: el primer golpe del tick pone D = 40 y el segundo no cuenta.
func test_e_dos_jugadores() -> Variant:
	var a := _arena()
	var lv: Level = a[0]
	var p: Player = a[1]
	var f: FangBoss = a[2]
	var q := lv.add_player(ReplayInput.new(), 100, 141)
	_place(p, 800, 76, true, false, 0, 0x400)
	_place(q, 800, 100, false, false)
	f._step_contacts(lv)
	var r := [f.hits_left, p.ysp, q.hurt]
	lv.free()
	return true if r == [7, -0x500, false] else "dos jugadores: %s" % str(r)


# --- f) Derrota ---------------------------------------------------------------

## Pelea con Fang en (800, 119), cámara congelada en (0, 0) y el jugador lejos.
## Deja a Fang sin golpes: el primer tick pone E = 1.
static func _defeated() -> Array:
	var a := _arena()
	var f: FangBoss = a[2]
	f.camera_rise = 50
	(a[0] as Level).tick()
	f.hits_left = 0
	return a


## E == 1 en el tick del último golpe, 80 y 120 con 'Boss Destroy' y la huida,
## flags 2 -> 3/4 y la cámara de vuelta en el jugador con el control devuelto.
func test_f_derrota_huida_y_camara() -> Variant:
	var a := _defeated()
	var lv: Level = a[0]
	var p: Player = a[1]
	var f: FangBoss = a[2]
	var log := []
	_log_audio(f, log)
	var effects := []
	f.effect_requested.connect(func(n: String, _pos: Vector2i) -> void: effects.append(n))
	# El jugador (x = 100) queda junto al borde de la vista, sin salirse (A360),
	# para que haya paneo.
	lv.camera.lock_x(80)
	var t0 := lv.tick_count
	var marks := {}
	var seen := {}
	var locked_during := false
	for i in 400:
		lv.tick()
		var t := lv.tick_count - t0
		if f.flash_on and not seen.has("flash"):
			seen["flash"] = true
			marks["flash"] = [t, f.defeat_ticks]
		if f.escape_active and not seen.has("escape"):
			seen["escape"] = true
			marks["escape"] = [t, f.defeat_ticks, f.escape_x, f.escape_y, f.visible, f.flash_on, f.debris.size()]
			# #167: los cuatro 'Active 77' se mueven y ninguno gira (#179-#184).
			var small: Array = f.debris.filter(func(d: Dictionary) -> bool: return d["object"] == 77)
			marks["small"] = [small.size(), small.all(func(d: Dictionary) -> bool:
				return d["angle"] == 0 and d["vx"] != 0 and d["vy_5"] < 0)]
		if f.consumed and not seen.has("gone"):
			seen["gone"] = true
			marks["gone"] = [f.fight_on, f.returning, f.escape_active, f.escape_x > lv.camera.cam_x + 380,
				p.control_locked, lv.camera.cam_x]
		locked_during = locked_during or p.control_locked
		if seen.has("gone") and not f.returning and not seen.has("back"):
			seen["back"] = true
			marks["back"] = [p.control_locked, f.camera_rise, lv.camera.cam_x,
				lv.camera.max_x > 0, lv.camera.cam_y - lv.camera.view_y()]
	var booms := log.count(["sound", "39lo"])
	var stops := log.count(["stop", "Fang Boss 1", 0])
	var capped := log.count(["sample_volume", "Final Fall Act 1", 64])
	var volume := f.level_volume
	var short := effects.count("crabexplode1")
	lv.free()
	if marks.get("flash") != [80, 80]:
		return "destello: %s" % str(marks.get("flash"))
	if marks.get("escape") != [120, 120, 804, 112, false, false, 6]:
		return "huida: %s" % str(marks.get("escape"))
	if marks.get("small") != [4, true]:
		return "restos pequeños: %s" % str(marks.get("small"))
	if not marks.has("gone") or marks["gone"] != [false, true, false, true, true, 80]:
		return "salida: %s" % str(marks.get("gone"))
	if not locked_during or marks.get("back") != [false, 0, 0, true, 0]:
		return "vuelta: %s (bloqueado=%s)" % [str(marks.get("back")), locked_during]
	# 'Fang Boss 1' se para una vez; 39lo: E == 80, E == 120 y el resto que choca.
	if stops != 1 or booms < 2 or capped != 1 or volume != 100:
		return "audio: stop=%d boom=%d cap=%d volumen=%d" % [stops, booms, capped, volume]
	# Every 110 ms durante 79 ticks (1319 ms): 11 o 12 disparos.
	if short < 11 or short > 12:
		return "explosiones cortas: %d" % short
	return true


## #92 se evalúa antes que #93: con la cámara ya en rango y B = 1, el primer
## tick solo baja B; el control se devuelve en el segundo.
func test_f_control_un_tick_despues_de_b_cero() -> Variant:
	var a := _arena()
	var lv: Level = a[0]
	var p: Player = a[1]
	var f: FangBoss = a[2]
	lv.tick()
	lv.camera.reset_to_target()
	f.fight_on = false
	f.returning = true
	f.consumed = true
	f.camera_rise = 1
	f._lock(p)
	var got := []
	for i in 2:
		lv.tick()
		got.append([f.camera_rise, f.returning, p.control_locked, lv.camera.cam_y - lv.camera.view_y()])
	lv.free()
	if got != [[0, true, true, 0], [0, false, false, 0]]:
		return "fin del paneo: %s" % str(got)
	return true


## 110 ms = 6,6 ticks y 200 ms = 12 ticks, contados desde la carga.
func test_f_temporizadores() -> Variant:
	var a := _arena()
	var lv: Level = a[0]
	var f: FangBoss = a[2]
	f.hits_left = 0
	var short := []
	var long := []
	f.effect_requested.connect(func(n: String, _pos: Vector2i) -> void:
		(short if n == "crabexplode1" else long).append(lv.tick_count + 1))
	for i in 40:
		lv.tick()
	lv.free()
	if short != [7, 14, 20, 27, 33, 40] or long != [12, 24, 36]:
		return "110 ms: %s; 200 ms: %s" % [str(short), str(long)]
	return true


## #185: el resto grande explota contra fangboss 2, se parte y tiembla 15 ticks.
func test_f_resto_contra_el_suelo() -> Variant:
	var a := _arena()
	var lv: Level = a[0]
	var f: FangBoss = a[2]
	var log := []
	_log_sounds(f, log)
	f.debris = [FangBoss._make_debris(76, 600, 130)]
	f.debris[0]["vy_5"] = 14
	var n := 0
	while f.shake_ticks == 0 and n < 40:
		lv.tick()
		n += 1
	var objs := f.debris.map(func(d: Dictionary) -> int: return d["object"])
	var r := [objs, f.shake_ticks, log]
	for i in 20:
		lv.tick()
	var after := [f.shake_ticks, f.shake]
	lv.free()
	if r != [[78, 79], 14, [["sound", "39lo"]]] or after != [0, Vector2i.ZERO]:
		return "impacto: %s / %s tras %d" % [str(r), str(after), n]
	return true


# --- g) y h) Determinismo y fugas ---------------------------------------------

static func _run_fight(seed_value: int) -> Array:
	var lv := _mini(800, 119, 400, 1200)
	lv.rng_seed = seed_value
	var p := lv.add_player(H.jump_input(20, 900, true), 290, 141)
	var out := []
	for i in 900:
		if i == 500:
			lv.fang.hits_left = 0
		lv.tick()
		out.append([p.pixel_x(), p.pixel_y(), lv.fang.snapshot()])
	lv.free()
	return out


func test_g_determinismo() -> Variant:
	var a := _run_fight(7)
	var b := _run_fight(7)
	for i in a.size():
		if str(a[i]) != str(b[i]):
			return "difiere en el tick %d" % (i + 1)
	var c := _run_fight(8)
	if str(a) == str(c):
		return "la semilla del nivel no cambia nada (los restos no usan el RNG)"
	return true


## Liberar el nivel a mitad de la pelea (con restos y bala) no deja nada vivo.
func test_h_sin_fugas() -> Variant:
	var nodes := int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
	var a := _defeated()
	var lv: Level = a[0]
	var p: Player = a[1]
	var f: FangBoss = a[2]
	f.effect_requested.connect(func(_n: String, _pos: Vector2i) -> void: pass)
	f.bullet_active = true
	for i in 125:
		lv.tick()
	var mid := [f.debris.size() > 0, p.control_locked]
	var weak: WeakRef = weakref(f)
	lv.free()
	a.clear()
	f = null
	var left := int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)) - nodes
	if mid != [true, true]:
		return "no estaba a mitad de la pelea: %s" % str(mid)
	if left != 0 or weak.get_ref() != null:
		return "nodos de más: %d; Fang vivo: %s" % [left, weak.get_ref() != null]
	return true


# --- Reaparición --------------------------------------------------------------

static func _kill_and_respawn(lv: Level, p: Player) -> void:
	PlayerHealth.kill(p)
	var n := 0
	while (n == 0 or p.dead or p.gone) and n < 600:
		lv.tick()
		n += 1


## Morir a mitad de la pelea sin otro jugador vivo la reinicia entera.
func test_reaparicion_reinicia_la_pelea() -> Variant:
	var lv := _mini(1000)
	lv.start_position = Vector2i(100, 141)
	var log := []
	_log_audio(lv.fang, log)
	var p := lv.add_player(ReplayInput.new(), 290, 141)
	var f: FangBoss = lv.fang
	var fresh := f.snapshot()
	for i in 300:
		lv.tick()
	f.hits_left = 3
	var mid := [f.fight_on, f.x != 1000, lv.camera.min_x == lv.camera.max_x]
	_kill_and_respawn(lv, p)
	var r := [f.snapshot() == fresh, p.control_locked, p.dead, lv.camera.min_x, lv.camera.max_x,
		lv.camera.arena_offset_y, p.level_right]
	var tail := log.slice(log.size() - 2)
	var cx := lv.camera.cam_x
	lv.free()
	if mid != [true, true, true]:
		return "no estaba peleando: %s" % str(mid)
	if r != [true, false, false, 0, 1728, 0, 2048] or cx != 0:
		return "reinicio: %s cam=%d" % [str(r), cx]
	if tail != [["stop", "Fang Boss 1", 0], ["channel_volume", "Final Fall Act 1", 100]]:
		return "música al reiniciar: %s" % str(tail)
	return true


## Con otro jugador vivo la pelea sigue; terminada, no se repite.
func test_reaparicion_con_otro_jugador_y_tras_ganar() -> Variant:
	var a := _arena(1000)
	var lv: Level = a[0]
	var p: Player = a[1]
	var f: FangBoss = a[2]
	lv.start_position = Vector2i(100, 141)
	var q := lv.add_player(ReplayInput.new(), 150, 141)
	lv.tick()
	f.hits_left = 3
	_kill_and_respawn(lv, p)
	var r := [f.fight_on, f.hits_left, f.lead == q]
	f.fight_on = false
	f.consumed = true
	f.hits_left = 0
	lv.remove_player(q)
	_kill_and_respawn(lv, p)
	r.append_array([f.consumed, f.hits_left])
	lv.free()
	return true if r == [true, 3, true, true, 0] else "reaparición: %s" % str(r)
