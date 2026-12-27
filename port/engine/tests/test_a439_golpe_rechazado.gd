extends RefCounted
## A439 (decisión de Zuy): mientras un jefe se presenta, atacarlo rebota y suena,
## pero no le quita vida; tocarlo sin atacar no hace nada.

const C := preload("res://engine/physics_constants.gd")
const H := preload("res://engine/tests/helpers.gd")
const A270 := preload("res://engine/tests/test_a270_jefes.gd")
const A394 := preload("res://engine/tests/test_a394_fang_arena.gd")
const A299 := preload("res://engine/tests/test_a299_vuelo_tails.gd")
const FANG_ARENA := preload("res://levels/peak_panic/act_1/boss/fang_arena.gd")
const FF1 := "res://levels/final_fall/act_1/final_fall_1.tscn"

const CASES: Array[String] = ["fang", "arena", "eggman", "final"]
const INVULN := {"fang": C.FANG_HIT_INVULN, "arena": C.FANG_HIT_INVULN,
	"eggman": C.EGGMAN_HIT_INVULN, "final": C.EGGMAN_HIT_INVULN}


## Jefe `kind` presentándose en un mapa de laboratorio: {lv, boss, p, sounds}.
static func _setup(kind: String) -> Dictionary:
	var lv: Level = A270._lab(10 if kind == "final" else 9)
	var p := lv.add_player(ReplayInput.new(), 100, A270.STAND_Y)
	var boss: BossActor
	match kind:
		"fang":
			boss = FangBoss.create(1, "Active 8", 400, A270.STAND_Y)
		"arena":
			boss = FANG_ARENA._build(1, "Active 25", 400, A270.STAND_Y)
		"eggman":
			boss = EggmanBoss.create(84, "Active 64", 900, 591)
			boss.level_volume = 0
			lv.act_end.boss_min_active = true
		"final":
			boss = A270._final_boss(lv, 1400)
	var sounds: Array = []
	boss.sound_requested.connect(func(n: String) -> void: sounds.append(n))
	# Hasta que el jefe está a la vista.
	for i in 80:
		boss.step(lv)
		if kind == "final":
			boss.meteor_wait = 100000
	sounds.clear()
	return {"lv": lv, "boss": boss, "p": p, "sounds": sounds}


static func _fighting(boss: BossActor) -> bool:
	return boss.is_vulnerable()


## Sobre la cabeza del jefe.
static func _top(boss: BossActor, p: Player) -> Vector2i:
	var body: Rect2i = boss.body_rect()
	return Vector2i(boss.x if boss is FinalFallAct2Boss else body.get_center().x,
		body.position.y - p.height_radius + 4)


static func _fall_on(s: Dictionary) -> void:
	var p: Player = s["p"]
	var at := _top(s["boss"], p)
	A270._air(p, at.x, at.y)
	s["boss"].step(s["lv"])


func test_rebota_suena_una_vez_y_no_quita_vida() -> Variant:
	for kind in CASES:
		var s := _setup(kind)
		var boss: BossActor = s["boss"]
		var p: Player = s["p"]
		var sounds: Array = s["sounds"]
		var hits: int = boss.get("hits_left")
		var anim: int = boss.get("anim")
		var wait: int = INVULN[kind]
		var got: Array = []
		var quiet := true
		for i in wait + 1:
			_fall_on(s)
			if i == 0 or i == wait:
				got.append([p.ysp < 0, sounds.size()])
			else:
				quiet = quiet and p.ysp == 0x200 and sounds.size() == 1
		var state := [boss.get("hits_left") == hits, boss.get("invuln"), boss.get("anim") == anim,
			_fighting(boss), p.hurt, p.rings]
		(s["lv"] as Level).free()
		if got != [[true, 1], [true, 2]] or not quiet:
			return "%s: rebotes %s, espera respetada=%s" % [kind, got, quiet]
		if state != [true, 0, true, false, false, 20]:
			return "%s: vida, invuln, anim, pelea, herido, anillos = %s" % [kind, state]
	return true


func test_sin_atacar_no_pasa_nada() -> Variant:
	for kind in CASES:
		var s := _setup(kind)
		var boss: BossActor = s["boss"]
		var p: Player = s["p"]
		var error := ""
		for i in 60:
			var at := _top(boss, p)
			if i % 3 == 1:
				at = boss.body_rect().get_center()
			elif i % 3 == 2 and boss is EggmanBoss:
				at = Vector2i(boss.cannon_r.x, boss.cannon_r.y + 20)
			elif i % 3 == 2 and boss is FinalFallAct2Boss:
				at = boss.cannon_rect().get_center()
			A270._air(p, at.x, at.y)
			p.rolling = false
			boss.step(s["lv"])
			if p.ysp != 0x200 or p.xsp != 0 or p.hurt or p.rings != 20 or not s["sounds"].is_empty():
				error = "%s tick %d: ysp=%d xsp=%d herido=%s anillos=%d sonidos=%s" % [
					kind, i, p.ysp, p.xsp, p.hurt, p.rings, s["sounds"]]
				break
		(s["lv"] as Level).free()
		if error != "":
			return error
	return true


## La invencibilidad y Super rebotan como en la pelea de cada jefe.
func test_invencible_y_super() -> Variant:
	for c: Array in [["fang", "invencible"], ["arena", "invencible"], ["eggman", "super"],
			["final", "super"]]:
		var s := _setup(c[0])
		var boss: BossActor = s["boss"]
		var p: Player = s["p"]
		var hits: int = boss.get("hits_left")
		var at := _top(boss, p)
		A270._air(p, at.x, at.y)
		p.rolling = false
		p.invincible = c[1] == "invencible"
		p.set_meta("super", c[1] == "super")
		boss.step(s["lv"])
		var got := [p.ysp < 0, s["sounds"].size(), boss.get("hits_left") == hits, p.hurt]
		(s["lv"] as Level).free()
		if got != [true, 1, true, false]:
			return "%s %s: rebote, sonidos, vida igual, herido = %s" % [c[0], c[1], got]
	return true


## El golpe desde abajo de Tails (A301) en los jefes que lo tienen en la pelea.
func test_colas_desde_abajo() -> Variant:
	for kind: String in ["eggman", "final"]:
		var s := _setup(kind)
		var boss: BossActor = s["boss"]
		var lv: Level = s["lv"]
		var p: Player = A299._flying()
		lv.players.clear()
		lv.players.append(p)
		var hits: int = boss.get("hits_left")
		var body: Rect2i = boss.body_rect()
		p.set_pixel_position(body.get_center().x, body.end.y)
		p.ysp = -0x200
		boss.step(lv)
		var got := [p.ysp > 0, s["sounds"].size(), boss.get("hits_left") == hits, p.hurt]
		lv.players.clear()
		p.free()
		lv.free()
		if got != [true, 1, true, false]:
			return "%s: rebote, sonidos, vida igual, herido = %s" % [kind, got]
	return true


## La espera del rechazo no llega a la pelea: el primer golpe quita vida.
func test_el_primer_golpe_de_la_pelea_cuenta() -> Variant:
	for kind in CASES:
		var s := _setup(kind)
		var boss: BossActor = s["boss"]
		var max_hits: int = boss.get("hits_left")
		_fall_on(s)
		var waiting := boss.reject_wait > 0
		boss.set("armed" if kind == "final" else "fight_on", true)
		_fall_on(s)
		var got := [waiting, boss.get("hits_left") - max_hits, boss.reject_wait]
		(s["lv"] as Level).free()
		if got != [true, -1, 0]:
			return "%s: esperaba, vida, espera = %s" % [kind, got]
	return true


## Ticks hasta que empieza la pelea de Eggman o del jefe final, con y sin golpes.
static func _ticks_to_fight(kind: String, striking: bool) -> Array:
	var s := _setup(kind)
	var boss: BossActor = s["boss"]
	var p: Player = s["p"]
	var max_hits: int = boss.get("hits_left")
	var ticks := 0
	var rejected := 0
	while not _fighting(boss) and ticks < 1000:
		if striking:
			_fall_on(s)
		else:
			A270._air(p, 100, A270.STAND_Y)
			boss.step(s["lv"])
		if not _fighting(boss):
			rejected = s["sounds"].size()
		ticks += 1
	var out := [ticks, rejected > 0, max_hits - int(boss.get("hits_left")) if not striking else 0]
	(s["lv"] as Level).free()
	return out


func test_la_pelea_empieza_en_el_mismo_tick() -> Variant:
	for kind: String in ["eggman", "final"]:
		var quiet := _ticks_to_fight(kind, false)
		var struck := _ticks_to_fight(kind, true)
		if quiet[0] >= 1000 or quiet[0] != struck[0] or quiet[1] or not struck[1]:
			return "%s: sin golpes %s, con golpes %s" % [kind, quiet, struck]
	return true


## Acto real con Fang: el que lleva la entrada camina y un segundo jugador lo golpea
## o no. Devuelve [ticks hasta fight_on, golpes rechazados, vida perdida].
static func _fang_entry(arena: bool, striking: bool) -> Array:
	var scene: Node2D
	if arena:
		scene = A394._open_act1()
	else:
		var prev := MenuRoutes.launched_character_id
		MenuRoutes.launched_character_id = "knuckles"
		scene = (load(FF1) as PackedScene).instantiate()
		scene.setup(Vector2i(427, 240), false, InputSource.new())
		MenuRoutes.launched_character_id = prev
	var lv: Level = scene.level
	var fang: FangBoss = null
	for b: BossActor in lv.bosses:
		if b is FangBoss:
			fang = b
	var lead: Player = scene.player
	var other := lv.add_player(ReplayInput.new(), 100, 100)
	var sounds: Array = []
	fang.sound_requested.connect(func(n: String) -> void:
		if n == C.FANG_SOUND_HIT:
			sounds.append(n))
	var start: Rect2i = lv.triggers.rect_of(C.FANG_TRIGGER_START)
	lead.set_pixel_position(start.position.x + 2, start.end.y - 24 if arena else fang.y - 20)
	lead.grounded = arena
	lead.gsp = 0x200
	lead.xsp = 0x200
	var max_hits := fang.hits_left
	var ticks := 0
	while not fang.fight_on and ticks < 300:
		var at := _top(fang, other) if striking else Vector2i(start.position.x - 200, start.position.y)
		A270._air(other, at.x, at.y)
		lv.tick()
		ticks += 1
	var out := [ticks, sounds.size(), max_hits - fang.hits_left, lead.control_locked]
	A394._close(scene)
	return out


func test_fang_la_entrada_no_cambia_con_golpes() -> Variant:
	for arena: bool in [false, true]:
		var quiet := _fang_entry(arena, false)
		var struck := _fang_entry(arena, true)
		# El tick que arranca la pelea ya puede dar un golpe de verdad.
		if quiet[0] >= 300 or quiet[0] != struck[0] or quiet[1] != 0 or struck[1] < 2 \
				or struck[2] > 1 or quiet[3] or struck[3]:
			return "arena=%s: sin golpes %s, con golpes %s" % [arena, quiet, struck]
	return true


## En el suelo: rodando hacia Fang sale hacia atrás; cargando el Spin Dash, nada.
func test_fang_en_el_suelo() -> Variant:
	for kind: String in ["fang", "arena"]:
		for side: int in [-1, 1]:
			for mode: String in ["rueda", "se aleja", "carga", "de pie"]:
				var s := _setup(kind)
				var boss: BossActor = s["boss"]
				var p: Player = s["p"]
				var body: Rect2i = boss.body_rect()
				var at := Vector2i(body.get_center().x + side * 20, body.get_center().y)
				A270._air(p, at.x, at.y)
				p.grounded = true
				p.ysp = 0
				p.rolling = mode != "de pie"
				p.spindash = mode == "carga"
				var speed := 0 if mode == "carga" else (side if mode == "se aleja" else -side) * 0x400
				p.gsp = speed
				boss.step(s["lv"])
				var rolled := mode == "rueda"
				var want := [side * C.FANG_BOUNCE_SIDE_X if rolled else speed, int(rolled), false, 20]
				var got := [p.gsp, s["sounds"].count(C.FANG_SOUND_HIT), p.hurt, p.rings]
				(s["lv"] as Level).free()
				if got != want:
					return "%s lado %d %s: gsp, sonidos, herido, anillos = %s (%s)" % [
						kind, side, mode, got, want]
	return true
