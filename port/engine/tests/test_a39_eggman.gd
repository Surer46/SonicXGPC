extends RefCounted
## A39: minijefe de Eggman del Acto 1 de Final Fall (F9 G213, G214 y G8).
## Los valores esperados son literales sacados de los eventos y del layout.

const C := preload("res://engine/physics_constants.gd")
const LEVEL_SCENE := preload("res://engine/level/level.tscn")
const FF1 := "res://assets/final_fall/collision/act1.json"
const WATER := "res://assets/water/water.json"
const LAYOUT := "res://assets/final_fall/layout/act1.json"

## Nivel mínimo: suelo en y = 800 y el jefe 209 px encima, como en el Acto 1
## (suelo 1328, Active 64 en y = 1119).
const BOSS_X := 900
const BOSS_Y := 591
const STAND_Y := 780


static func _lv() -> Level:
	var lv: Level = LEVEL_SCENE.instantiate()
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


## Nivel con el jefe ya abajo (100 ticks de música + 140 de bajada).
static func _fighting() -> Array:
	var lv := _lv()
	var p := _add(lv, 800)
	_hold(lv, p, 800, 260)
	return [lv, p]


## El jugador cae en bola sobre la cabeza del jefe y avanza un tick.
static func _stomp(lv: Level, p: Player) -> void:
	var body := lv.eggman.body_rect()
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
	if not res.ok or res.eggman == null:
		return "act1.json no cargó o no trae a Eggman"
	var e := res.eggman
	var got := [e.id, e.object_name, e.x, e.y, e.hits_left, e.started, e.visible]
	if got != [84, "Active 64", 11349, 1119, 6, false, false]:
		return "Eggman: %s" % str(got)
	var res2 := ObjectLoader.load_layout("res://assets/final_fall/layout/act2.json")
	return true if res2.ok and res2.eggman == null else "el acto 2 no debe traerlo"


# --- a) Aparición -------------------------------------------------------------

## En el nivel real: al entrar en la arena la música se funde 100 ticks, aparece,
## baja 140 px y queda a y = 1219 (balanceo de 3). La vista lo dibuja.
func test_a_aparece_al_entrar_en_la_arena() -> Variant:
	var lv: Level = LEVEL_SCENE.instantiate()
	lv.screen_size_override = Vector2i(427, 240)
	lv.load_level(FF1, WATER, 9, Level.FINAL_FALL_1_START, LAYOUT)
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
	var e := lv.eggman
	var body := view.sprite_of(e.get_instance_id())
	var cannon := view.sprite_of("cannon_r")
	var got := [e.visible, e.descent, e.hits_left, p.dead, music, body != null and body.visible,
		cannon != null and cannon.visible]
	var y := e.y
	var x := e.x
	view.free()
	lv.free()
	if started_at < 100 or started_at > 140:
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
			shots.append([lv.eggman.attack_ticks, lv.eggman.recoil_r < 0, lv.eggman.speed_x]))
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
	var sides := shots.map(func(s: Array) -> bool: return s[1])
	if sides[0] != true or sides[2] != true or sides[4] != true:
		return "cañones: %s" % str(sides)
	if shots[5][2] != 0:
		return "no se detuvo: %s" % str(shots[5])
	return true if min_x < 820 else "no persiguió: x mínima %d" % min_x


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
	var e := lv.eggman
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
		_hold(lv, p, 600, 1)
	if lv.eggman.flames.is_empty():
		lv.free()
		return "sin llamas"
	var f: Dictionary = lv.eggman.flames[-1].duplicate()
	var results: Array = []
	for shield: int in [PlayerHealth.SHIELD_FIRE, PlayerHealth.SHIELD_NONE]:
		_place(p, 600, STAND_Y)
		p.shield = shield
		lv.eggman.balls = []
		lv.eggman.sparks = []
		lv.eggman.flames = [{"x": 600, "y": STAND_Y, "age": 0}]
		lv.tick()
		results.append(p.hurt)
	lv.free()
	if not hurt_by_ball:
		return "la bola no dañó"
	if absi(int(f["y"]) - 800) > 100:
		return "llama lejos del suelo: %s" % str(f)
	return true if results == [false, true] else "escudo / sin escudo: %s" % str(results)


# --- d) Derrota ---------------------------------------------------------------

func test_d_derrota_huida_y_letrero() -> Variant:
	var s := _fighting()
	var lv: Level = s[0]
	var p: Player = s[1]
	var e := lv.eggman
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


## Morir en la arena sin otro jugador vivo: vuelven el jefe y la cámara.
func test_d_reaparicion_reinicia_jefe_y_camara() -> Variant:
	var s := _fighting()
	var lv: Level = s[0]
	var p: Player = s[1]
	_stomp(lv, p)
	lv._respawn(p)
	var got := [lv.eggman.started, lv.eggman.visible, lv.eggman.hits_left, lv.eggman.x, lv.eggman.y,
		lv.act_end.boss_min_active, lv.act_end.boss_b, lv.camera.boss_offset_y,
		lv.camera.max_x > lv.camera.min_x]
	lv.free()
	return true if got == [false, false, 6, BOSS_X, BOSS_Y, false, 0, 0, true] else str(got)


# --- e) Personaje -------------------------------------------------------------

func test_e_no_aparece_para_knuckles() -> Variant:
	var started: Array = []
	for who: int in [C.CHARACTER_SONIC, C.CHARACTER_TAILS, C.CHARACTER_KNUCKLES]:
		var lv := _lv()
		var p := _add(lv, 800)
		p.set_meta("character_id", who)
		_hold(lv, p, 800, 200)
		started.append(lv.eggman.started)
		lv.free()
	return true if started == [true, true, false] else "Sonic, Tails, Knuckles: %s" % str(started)


# --- f) Sin efecto fuera de la arena ------------------------------------------

## Lejos de la arena el jefe no cambia ni gasta números aleatorios: por eso los
## hashes de replay no se mueven.
func test_f_fuera_de_la_arena_no_toca_nada() -> Variant:
	var lv := _lv()
	var p := _add(lv, 100)
	var before := lv.eggman.snapshot()
	_hold(lv, p, 100, 600)
	var same := lv.eggman.snapshot() == before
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
