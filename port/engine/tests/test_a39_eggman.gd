extends RefCounted
## A39: minijefe de Eggman del Acto 1 de Final Fall (F9 G213, G214 y G8).
## Los valores esperados son literales sacados de los eventos y del layout.

const C := preload("res://engine/physics_constants.gd")
const H := preload("res://engine/tests/helpers.gd")
const FF1 := "res://assets/final_fall/collision/act1.json"
const WATER := "res://assets/water/water.json"
const LAYOUT := "res://assets/final_fall/layout/act1.json"

## Nivel mínimo: suelo en y = 800 y el jefe 209 px encima, como en el Acto 1
## (suelo 1328, Active 64 en y = 1119).
const BOSS_X := 900
const BOSS_Y := 591
const STAND_Y := 780


static func _lv() -> Level:
	var lv: Level = H.BossLevel.new()
	lv.screen_size_override = Vector2i(320, 224)
	var m := LevelCollisionMap.create(128, 64)
	var full := m.add_tile(TileCollision.make_full())
	m.fill_rect(0, 50, 128, 14, full)
	lv.load_map(m, null, 9)
	lv.set_objects([], [], [], [], [], [], [])
	lv.act_end = ActEnd.create(9)
	lv.act_end.set_boss_camera(500, 700)
	lv.eggman = EggmanBoss.create(84, "Active 64", BOSS_X, BOSS_Y)
	return lv


static func _add(lv: Level, x: int, y := STAND_Y) -> Player:
	var p := lv.add_player(ReplayInput.new(), x, y)
	p.grounded = true
	p.ground_angle = 0
	p.rings = 20
	return p


## n ticks con el jugador quieto de pie en x y sin heridas.
static func _hold(lv: Level, p: Player, x: int, n: int) -> void:
	for i in n:
		_place(p, x, STAND_Y)
		lv.tick()


static func _place(p: Player, x: int, y: int) -> void:
	p.set_pixel_position(x, y)
	p.grounded = true
	p.rolling = false
	p.hurt = false
	p.invulnerable_time = 0
	p.rings = 20
	p.xsp = 0
	p.ysp = 0
	p.gsp = 0


## Nivel con el jefe ya peleando (80 ticks de música + 140 de bajada + 61 de espera);
## hasta entonces es inmune (A270).
static func _fighting() -> Array:
	var lv := _lv()
	var p := _add(lv, 800)
	_hold(lv, p, 800, 290)
	return [lv, p]


## El jugador cae en bola sobre la cabeza del jefe y avanza un tick.
static func _stomp(lv: Level, p: Player) -> void:
	var body: Rect2i = lv.eggman.body_rect()
	p.set_pixel_position(lv.eggman.x, body.position.y - p.height_radius)
	p.grounded = false
	p.rolling = true
	p.hurt = false
	p.invulnerable_time = 0
	p.xsp = 0
	p.ysp = 0x200
	lv.tick()


## Espera a que haya una bola en el aire (jugador a la izquierda, a salvo).
static func _wait_ball(lv: Level, p: Player) -> bool:
	for i in 900:
		_hold(lv, p, 760, 1)
		if not lv.eggman.balls.is_empty():
			return true
	return false


func test_layout_un_eggman_en_el_acto_1() -> Variant:
	var res := ObjectLoader.load_layout(LAYOUT)
	var bosses := H.ff_rules(1).create_bosses(res.inert, res.inert_params)
	if not res.ok or bosses.is_empty() or not bosses[-1] is EggmanBoss:
		return "act1.json no cargó o no trae a Eggman"
	var e: EggmanBoss = bosses[-1]
	var got := [e.id, e.object_name, e.x, e.y, e.hits_left, e.started, e.visible]
	if got != [84, "Active 64", 11349, 1119, 6, false, false]:
		return "Eggman: %s" % str(got)
	var res2 := ObjectLoader.load_layout("res://assets/final_fall/layout/act2.json")
	var bosses2 := H.ff_rules(2).create_bosses(res2.inert, res2.inert_params)
	return true if res2.ok and not bosses2.any(func(b: BossActor) -> bool: return b is EggmanBoss) \
			else "el acto 2 no debe traerlo"


# --- a) Aparición -------------------------------------------------------------

## En el nivel real: al entrar en la arena la música se funde 80 ticks (#1826),
## aparece, baja 140 px y queda a y = 1219 (balanceo de 3). La vista lo dibuja.
func test_a_aparece_al_entrar_en_la_arena() -> Variant:
	var lv: Level = H.BossLevel.new()
	lv.screen_size_override = Vector2i(427, 240)
	lv.load_level(FF1, WATER, 9, H.apply_ff_zone(lv, 1), LAYOUT)
	var p := lv.add_player(ReplayInput.new(), 11420, 1300)
	var music: Array = []
	lv.eggman.music_requested.connect(func(a: String, n: String, v: int) -> void:
		if a == "play":
			music.append([n, v]))
	var view := LevelObjectsView.new()
	view.setup(lv)
	var started_at := -1
	for i in 300:
		lv.tick()
		view.tick()
		if started_at < 0 and lv.eggman.started:
			started_at = i + 1
	var e: EggmanBoss = lv.eggman
	var body := view.sprite_of(e.get_instance_id())
	var cannon := view.sprite_of("cannon_r")
	var got := [e.visible, e.descent, e.hits_left, p.dead, music, body != null and body.visible,
		cannon != null and cannon.visible]
	var y := e.y
	var x := e.x
	view.free()
	lv.free()
	if started_at < 80 or started_at > 120:
		return "empezó en el tick %d" % started_at
	if got != [true, 140, 6, false, [["boss", 70]], true, true]:
		return "estado: %s" % str(got)
	if y < 1216 or y > 1222:
		return "altura de reposo: %d" % y
	return true if absi(x - 11420) < 200 else "x: %d" % x


## Antes del disparador "min" no pasa nada.
func test_a_no_aparece_antes_de_la_arena() -> Variant:
	var lv := _lv()
	var p := _add(lv, 600)
	_hold(lv, p, 600, 300)
	var got := [lv.eggman.started, lv.eggman.visible]
	lv.free()
	return true if got == [false, false] else str(got)


## Pelea: persigue al jugador y a los 300 ticks se detiene y dispara 6 bolas
## alternando cañones (#1983-#1997).
func test_a_persigue_y_dispara_seis_bolas() -> Variant:
	var lv := _lv()
	var p := _add(lv, 800)
	var shots: Array = []
	lv.eggman.sound_requested.connect(func(n: String) -> void:
		if n == "Shoot1":
			shots.append([lv.eggman.attack_ticks, lv.eggman.recoil_r < 0, lv.eggman.recoil_l < 0, lv.eggman.speed_x]))
	var min_x := BOSS_X
	var ended := false
	for i in 1500:
		_hold(lv, p, 800, 1)
		min_x = mini(min_x, lv.eggman.x)
		if shots.size() == 6 and not lv.eggman.attacking:
			ended = true
			break
	lv.free()
	if not ended:
		return "disparos: %s" % str(shots)
	var ticks := shots.map(func(s: Array) -> int: return s[0])
	if ticks != [40, 80, 120, 160, 200, 240]:
		return "ritmo: %s" % str(ticks)
	var right_shots := shots.map(func(s: Array) -> bool: return s[1])
	var left_shots := shots.map(func(s: Array) -> bool: return s[2])
	if right_shots != [true, false, true, false, true, false] or left_shots != [false, true, false, true, false, true]:
		return "cañones R=%s L=%s" % [str(right_shots), str(left_shots)]
	if shots[5][3] != 0:
		return "no se detuvo: %s" % str(shots[5])
	return true if min_x < 820 else "no persiguió: x mínima %d" % min_x


## Arena cerrada: corriendo hacia cada borde a 6 y a 12 px/tick, en el suelo y
## saltando, Sonic no sale de la vista bloqueada; al liberarse, sí puede salir.
func test_a_arena_cerrada_contiene_y_libera() -> Variant:
	var s := _fighting()
	var lv: Level = s[0]
	var p: Player = s[1]
	var cam_x := lv.camera.cam_x
	var w := lv.camera.screen_size().x
	var center := cam_x + w / 2
	for dir: int in [-1, 1]:
		for speed_px: int in [6, 12]:
			for air: bool in [false, true]:
				var inp := ReplayInput.new().add(InputState.make(dir < 0, dir > 0), 120)
				p.input_source = inp
				_place(p, center, STAND_Y)
				p.grounded = not air
				p.ysp = -C.JUMP_FORCE if air else 0
				p.gsp = dir * speed_px * C.SUBPIXELS_PER_PIXEL
				p.xsp = dir * speed_px * C.SUBPIXELS_PER_PIXEL
				for i in 80:
					p.hurt = false
					p.invulnerable_time = 0
					lv.tick()
					if p.pixel_x() < cam_x or p.pixel_x() > cam_x + w:
						var msg := "salió de [%d, %d]: x=%d (dir=%d v=%d air=%s tick=%d)" % [
							cam_x, cam_x + w, p.pixel_x(), dir, speed_px, str(air), i]
						lv.free()
						return msg
	# Al liberar la cámara (sin el disparador que volvería a bloquearla), puede salir por ambos bordes.
	lv.act_end.boss_min_x = -1
	lv.act_end.reset_boss_camera(lv.camera)
	lv.eggman.reset_fight()
	var exited_left := false
	p.input_source = ReplayInput.new().add(InputState.make(true, false), 120)
	_place(p, center, STAND_Y)
	p.gsp = -6 * C.SUBPIXELS_PER_PIXEL
	p.xsp = -6 * C.SUBPIXELS_PER_PIXEL
	for i in 80:
		lv.tick()
		if p.pixel_x() < cam_x:
			exited_left = true
			break
	var exited_right := false
	p.input_source = ReplayInput.new().add(InputState.make(false, true), 120)
	_place(p, center, STAND_Y)
	p.gsp = 6 * C.SUBPIXELS_PER_PIXEL
	p.xsp = 6 * C.SUBPIXELS_PER_PIXEL
	for i in 80:
		lv.tick()
		if p.pixel_x() > cam_x + w:
			exited_right = true
			break
	lv.free()
	return true if exited_left and exited_right else "tras liberar: izq=%s der=%s" % [exited_left, exited_right]


## Dos jugadores: persigue y apunta a J1 aunque J2 esté más cerca. Si J1 muere
## y J2 sigue vivo, la pelea no se reinicia.
func test_a_dos_jugadores_sigue_a_j1_y_no_reinicia() -> Variant:
	var s := _fighting()
	var lv: Level = s[0]
	var p1: Player = s[1]
	var p2 := _add(lv, 820)
	var e: EggmanBoss = lv.eggman
	# Esperar a que fight_on esté activo.
	for i in 80:
		_place(p1, 760, STAND_Y)
		_place(p2, 820, STAND_Y)
		lv.tick()
	# Colocar a J1 a la izquierda del jefe y a J2 muy cerca a la derecha.
	var boss_x := e.x
	e.speed_x = 0
	e.x_units = boss_x * C.EGGMAN_X_UNIT
	for i in 30:
		_place(p1, boss_x - 140, STAND_Y)
		_place(p2, boss_x + 20, STAND_Y)
		lv.tick()
	var followed_j1 := e.facing_left and e.speed_x < 0 and e.x < boss_x
	# Si J1 muere y reaparece con J2 vivo, la pelea no se reinicia.
	e.hits_left = 4
	lv._respawn(p1)
	var kept := [e.started, e.hits_left, lv.act_end.boss_min_active]
	lv.free()
	if not followed_j1:
		return "no siguió a J1"
	return true if kept == [true, 4, true] else "reinició con J2 vivo: %s" % str(kept)


# --- b) Golpes ----------------------------------------------------------------

func test_b_golpe_resta_vida_y_da_invulnerabilidad() -> Variant:
	var s := _fighting()
	var lv: Level = s[0]
	var p: Player = s[1]
	_stomp(lv, p)
	var first := [lv.eggman.hits_left, lv.eggman.invuln, lv.eggman.anim, p.ysp <= -0x500, p.hurt]
	_stomp(lv, p)
	var second := [lv.eggman.hits_left, lv.eggman.invuln]
	_hold(lv, p, 700, 40)
	var later := [lv.eggman.invuln, lv.eggman.anim]
	lv.free()
	if first != [5, 39, 1, true, false]:
		return "primer golpe: %s" % str(first)
	if second != [5, 38]:
		return "golpe durante la invulnerabilidad: %s" % str(second)
	return true if later == [0, 0] else "tras 40 ticks: %s" % str(later)


## Sin atacar, tocar el cuerpo no hace nada; tocar un cañón daña.
func test_b_cuerpo_inofensivo_y_canon_que_dania() -> Variant:
	var s := _fighting()
	var lv: Level = s[0]
	var p: Player = s[1]
	var e: EggmanBoss = lv.eggman
	# Cañones abiertos a ±38 px para probar contacto solo con el cuerpo.
	e.spin_angle = 900
	_place(p, e.x, e.y)
	p.grounded = false
	lv.tick()
	var on_body := [e.hits_left, p.hurt]
	p.set_pixel_position(e.cannon_r.x, e.cannon_r.y + 20)
	p.grounded = false
	p.rolling = false
	p.hurt = false
	p.invulnerable_time = 0
	p.ysp = 0
	lv.tick()
	var on_cannon := p.hurt
	lv.free()
	if on_body != [6, false]:
		return "cuerpo: %s" % str(on_body)
	return true if on_cannon else "el cañón no dañó"


# --- c) Fuego -----------------------------------------------------------------

func test_c_el_fuego_dania_y_el_escudo_de_fuego_protege() -> Variant:
	var s := _fighting()
	var lv: Level = s[0]
	var p: Player = s[1]
	if not _wait_ball(lv, p):
		lv.free()
		return "no hubo bolas"
	var bx: int = lv.eggman.balls[0]["x"]
	_place(p, bx, STAND_Y)
	var hurt_by_ball := false
	for i in 40:
		lv.tick()
		if p.hurt:
			hurt_by_ball = true
			break
	# Las chispas siguen dejando llamas en el suelo.
	for i in 40:
		if not lv.eggman.flames.is_empty():
			break
		_hold(lv, p, 700, 1)
	if lv.eggman.flames.is_empty():
		lv.free()
		return "sin llamas"
	var f: Dictionary = lv.eggman.flames[-1].duplicate()
	var results: Array = []
	for shield: int in [PlayerHealth.SHIELD_FIRE, PlayerHealth.SHIELD_NONE]:
		_place(p, 700, STAND_Y)
		p.shield = shield
		lv.eggman.balls = []
		lv.eggman.sparks = []
		lv.eggman.flames = [{"x": 700, "y": STAND_Y, "age": 0}]
		lv.tick()
		results.append(p.hurt)
	# #2013: el escudo de fuego protege de las bolas.
	var ball_results: Array = []
	for shield: int in [PlayerHealth.SHIELD_FIRE, PlayerHealth.SHIELD_NONE]:
		_place(p, 700, STAND_Y)
		p.shield = shield
		lv.eggman.flames = []
		lv.eggman.sparks = []
		lv.eggman.balls = [{"x": 700, "y": STAND_Y}]
		lv.tick()
		ball_results.append(p.hurt)
	# #2010 / #2011: el escudo de fuego NO protege de los cañones R ni L.
	var cannon_results: Array = []
	lv.eggman.balls = []
	lv.eggman.flames = []
	lv.eggman.sparks = []
	lv.eggman.invuln = 0
	for at: Vector2i in [lv.eggman.cannon_r, lv.eggman.cannon_l]:
		_place(p, at.x, at.y + 20)
		p.grounded = false
		p.shield = PlayerHealth.SHIELD_FIRE
		lv.tick()
		cannon_results.append(p.hurt)
	lv.free()
	if not hurt_by_ball:
		return "la bola no dañó"
	if absi(int(f["y"]) - 800) > 100:
		return "llama lejos del suelo: %s" % str(f)
	if results != [false, true]:
		return "llamas escudo / sin escudo: %s" % str(results)
	if ball_results != [false, true]:
		return "bolas escudo / sin escudo: %s" % str(ball_results)
	return true if cannon_results == [true, true] else "cañones con escudo de fuego: %s" % str(cannon_results)


## #2015: la división horizontal de las chispas es entera truncada hacia 0.
func test_c_chispas_division_entera_truncada() -> Variant:
	var s := _fighting()
	var lv: Level = s[0]
	var p: Player = s[1]
	lv.eggman.balls = []
	lv.eggman.sparks = []
	for vx: int in [-3, -2, -1, 0, 1, 2]:
		lv.eggman.sparks.append({"x": 800, "y": 700, "vy10": -50, "vx": vx})
	_hold(lv, p, 700, 1)
	var xs: Array = lv.eggman.sparks.map(func(sp: Dictionary) -> int: return int(sp["x"]))
	lv.free()
	return true if xs == [799, 799, 800, 800, 800, 801] else "x tras 1 tick: %s" % str(xs)


# --- d) Derrota ---------------------------------------------------------------

func test_d_derrota_huida_y_letrero() -> Variant:
	var s := _fighting()
	var lv: Level = s[0]
	var p: Player = s[1]
	var e: EggmanBoss = lv.eggman
	var sounds: Array = []
	var effects: Array = []
	e.sound_requested.connect(func(n: String) -> void: sounds.append(n))
	e.effect_requested.connect(func(n: String, _pos: Vector2i) -> void: effects.append(n))
	e.hits_left = 1
	e.balls = [{"x": 100, "y": 100}]
	_stomp(lv, p)
	var at_hit := [e.hits_left, e.defeated, e.defeat_ticks, e.balls.size()]
	var marks: Array = []
	for i in 159:
		_hold(lv, p, 700, 1)
		if e.defeat_ticks in [79, 80, 119, 120, 159, 160]:
			marks.append([e.defeat_ticks, e.flash_on, e.visible, e.escape_active, lv.act_end.boss_is_defeated])
	var ex := e.escape_x
	var ey := e.escape_y
	_hold(lv, p, 700, 30)
	var fled := e.escape_x > ex and e.escape_y < ey
	var sign_made := lv.act_end.signpost != null
	_hold(lv, p, 700, 200)
	var gone := not e.escape_active
	lv.free()
	if at_hit != [0, true, 1, 0]:
		return "golpe final: %s" % str(at_hit)
	var want := [[79, false, true, false, 0], [80, true, true, false, 0], [119, true, true, false, 0],
		[120, false, false, true, 0], [159, false, false, true, 0], [160, false, false, true, 1]]
	if marks != want:
		return "fases: %s" % str(marks)
	if not ("Boss Explosion" in effects and "Effects_Explosion01" in effects and "39lo" in sounds):
		return "efectos %d, sonidos %d" % [effects.size(), sounds.size()]
	return true if fled and sign_made and gone else "huida %s, letrero %s, borrado %s" % [fled, sign_made, gone]


static func _set_checkpoint(lv: Level, p: Player, x: int, y: int, time := 120) -> void:
	var cp := LampPost.Checkpoint.new()
	cp.lamp_id = 1
	cp.x = x
	cp.y = y
	cp.time = time
	lv.checkpoints[p.get_instance_id()] = cp


## Morir en la arena sin otro jugador vivo conserva el Lamp Post y libera la
## cámara, tanto con hits_left > 0 como con hits_left <= 0 (muerte por tiempo).
func test_d_reaparicion_reinicia_jefe_y_camara() -> Variant:
	# Caso 1: hits_left > 0 con Lamp Post.
	var s := _fighting()
	var lv: Level = s[0]
	var p: Player = s[1]
	_set_checkpoint(lv, p, 300, STAND_Y)
	_stomp(lv, p)
	lv._respawn(p)
	var got_alive := [lv.eggman.started, lv.eggman.visible, lv.eggman.hits_left, lv.eggman.x, lv.eggman.y,
		lv.act_end.boss_min_active, lv.act_end.boss_b, lv.camera.boss_offset_y,
		lv.camera.max_x > lv.camera.min_x, lv.checkpoints.has(p.get_instance_id()), p.pixel_x()]
	for i in 10:
		lv.tick()
	var stayed_alive := p.pixel_x() == 300
	lv.free()
	if got_alive != [false, false, 6, BOSS_X, BOSS_Y, false, 0, 0, true, true, 300] or not stayed_alive:
		return "hits_left > 0: %s, quieto=%s" % [str(got_alive), str(stayed_alive)]
	# Caso 2: hits_left <= 0 (muerte por tiempo durante la derrota).
	var s2 := _fighting()
	var lv2: Level = s2[0]
	var p2: Player = s2[1]
	_set_checkpoint(lv2, p2, 300, STAND_Y)
	lv2.eggman.hits_left = 1
	_stomp(lv2, p2)
	p2.time_over = true
	lv2._respawn(p2)
	var got_defeated := [lv2.eggman.hits_left, lv2.act_end.boss_min_active, lv2.act_end.boss_b,
		lv2.camera.boss_offset_y, lv2.camera.max_x > lv2.camera.min_x,
		lv2.checkpoints.has(p2.get_instance_id()), p2.pixel_x(), p2.level_left]
	for i in 10:
		lv2.tick()
	var stayed_defeated := p2.pixel_x() == 300
	lv2.free()
	if got_defeated != [0, false, 0, 0, true, true, 300, 0] or not stayed_defeated:
		return "hits_left <= 0: %s, quieto=%s" % [str(got_defeated), str(stayed_defeated)]
	return true


# --- e) Personaje -------------------------------------------------------------

func test_e_aparece_y_cae_letrero_con_knuckles() -> Variant:
	var started: Array = []
	for who: int in [C.CHARACTER_SONIC, C.CHARACTER_TAILS, C.CHARACTER_KNUCKLES]:
		var lv := _lv()
		var p := _add(lv, 800)
		var cm := CharacterMoves.new()
		cm.id = who
		p.character = cm
		_hold(lv, p, 800, 200)
		started.append(lv.eggman.started)
		lv.free()
	if started != [true, true, true]:
		return "Sonic, Tails, Knuckles: %s" % str(started)
	var lv := _lv()
	var p := _add(lv, 800)
	var cm := CharacterMoves.new()
	cm.id = C.CHARACTER_KNUCKLES
	p.character = cm
	_hold(lv, p, 800, 290)
	for hit in C.EGGMAN_HITS:
		_stomp(lv, p)
		_hold(lv, p, 700, C.EGGMAN_HIT_INVULN)
	_hold(lv, p, 700, 170)
	var got := [lv.eggman.hits_left, lv.eggman.defeated, lv.act_end.boss_is_defeated, lv.act_end.signpost != null]
	lv.free()
	return true if got == [0, true, 1, true] else "Knuckles derrota: %s" % str(got)


# --- f) Sin efecto fuera de la arena ------------------------------------------

## Lejos de la arena el jefe no cambia ni gasta números aleatorios: por eso los
## hashes de replay no se mueven.
func test_f_fuera_de_la_arena_no_toca_nada() -> Variant:
	var lv := _lv()
	var p := _add(lv, 100)
	var before: Array = lv.eggman.snapshot()
	_hold(lv, p, 100, 600)
	var same: bool = lv.eggman.snapshot() == before
	var next := lv.next_random(1000000)
	lv.free()
	var other := _lv()
	var fresh := other.next_random(1000000)
	other.free()
	return true if same and next == fresh else "igual %s, azar %d / %d" % [same, next, fresh]


## Dos corridas idénticas dan el mismo estado (aleatoriedad por next_random).
func test_f_determinista() -> Variant:
	var runs: Array = []
	for n in 2:
		var lv := _lv()
		var p := _add(lv, 800)
		_hold(lv, p, 800, 900)
		runs.append(lv.eggman.snapshot())
		lv.free()
	return true if runs[0] == runs[1] else "las corridas difieren"
