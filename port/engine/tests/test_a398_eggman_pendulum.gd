extends RefCounted
## A398: Eggman con péndulo de Peak Panic (Acto 2).

const C := preload("res://engine/physics_constants.gd")
const PEAK_PANIC := preload("res://levels/peak_panic/common/peak_panic_rules.gd")
const BG := preload("res://levels/peak_panic/common/peak_panic_background.gd")
const PENDULUM := preload("res://levels/peak_panic/act_2/boss/eggman_pendulum.gd")
const BRIDGE := preload("res://levels/peak_panic/common/objects/collapsing_bridge.gd")
const WATER := "res://assets/water/water.json"
## Lejos de la nave y de la roca, para que el jugador solo sirva de guía.
const AWAY := Vector2i(27000, 4400)


func _level() -> Level:
	var level := Level.new()
	var rules := PEAK_PANIC.new(2)
	level.zone = rules
	level.load_level(rules.collision_path(), WATER, BG.FRAME_ACT_2, rules.start_position, rules.layout_path())
	return level


func _boss(level: Level) -> BossActor:
	for b: BossActor in level.bosses:
		if b.get_script() == PENDULUM:
			return b
	return null


func _done(level: Level, bad: Array) -> Variant:
	var msg := str(bad.slice(0, 8))
	level.free()
	return true if bad.is_empty() else msg


func _expect(bad: Array, what: String, got: Variant, want: Variant) -> void:
	if got != want:
		bad.append("%s: %s y no %s" % [what, got, want])


func _place(p: Player, x: int, y: int, ysp := 0, rolling := false) -> void:
	p.set_pixel_position(x, y)
	p.grounded = false
	p.on_object = false
	p.standing_on = null
	p.rolling = rolling
	p.spindash = false
	p.xsp = 0
	p.gsp = 0
	p.ysp = ysp
	p.invulnerable_time = 0


## Nivel con un jugador apartado y la pelea recién empezada.
func _fight() -> Array:
	var level := _level()
	var p := level.add_start_player(ReplayInput.new())
	var boss := _boss(level)
	level.act_end.boss_min_active = true
	level.act_end.boss_b = C.BOSS_CAM_B_MAX
	_place(p, AWAY.x, AWAY.y)
	return [level, p, boss]


func _start(level: Level, boss: BossActor) -> int:
	for k in range(1, 200):
		boss.step(level)
		if boss.started:
			return k
	return -1


func test_claim_toma_la_nave_y_sus_piezas() -> Variant:
	var level := _level()
	var bad: Array = []
	var boss := _boss(level)
	if boss == null:
		return _done(level, ["sin jefe"])
	_expect(bad, "jefe", [boss.id, boss.x, boss.y], [285, 28198, 4158])
	_expect(bad, "piezas", [boss.rock_id, boss.chain_ids, boss.escape_id], [151, [164, 166], 150])
	for e: Dictionary in level.inert_objects:
		if int(e["id"]) in [285, 151, 164, 166, 150, 167]:
			bad.append("queda inerte %d" % e["id"])
	_expect(bad, "nada antes de empezar", boss.visible_parts(), [])
	return _done(level, bad)


func test_vuelo_y_roca_tick_a_tick() -> Variant:
	var f := _fight()
	var level: Level = f[0]
	var boss: BossActor = f[2]
	var bad: Array = []
	# La música del nivel se funde de 1 en 1 desde 70; en el último ya pelea.
	_expect(bad, "arranque", _start(level, boss), 70)
	_expect(bad, "tick 1", [boss.x, boss.y, boss.base_y, boss.swing], [28199, 4139, 4159, 1])
	_expect(bad, "roca tick 1", [boss.rock, boss.chains], [Vector2i(28267, 4158),
		[Vector2i(28215, 4158), Vector2i(28229, 4158)]])
	for k in range(2, 500):
		var from := Vector2i(boss.x, boss.y)
		boss.step(level)
		var base := 4158 + mini(k, 180)
		var want := Vector2i(floori(28198 + sin(deg_to_rad(k * 0.5)) * 200.0),
			floori(base + sin(deg_to_rad((k - 1) * 2 % 360)) * 3.0 - 20))
		var angle := deg_to_rad(cos(deg_to_rad(k % 360)) * 90.0)
		var rock := Vector2i(floori(from.x + sin(angle) * 70), floori(from.y + 20 + cos(angle) * 70))
		if Vector2i(boss.x, boss.y) != want or boss.rock != rock:
			bad.append("tick %d: nave %d,%d roca %s y no %s %s" % [k, boss.x, boss.y, boss.rock, want, rock])
	return _done(level, bad)


## Cada golpe con la postura que lo da: [rebote vx, vy].
func _strike(level: Level, p: Player, boss: BossActor, from: String) -> Array:
	while boss.invuln > 0:
		_place(p, AWAY.x, AWAY.y)
		boss.step(level)
	# La nave mira al jugador (cambia su caja) y se mueve unos px antes del golpe.
	boss.facing_left = from == "izquierda"
	var body: Rect2i = boss.body_rect()
	var mid := body.get_center()
	match from:
		"arriba":
			_place(p, mid.x, body.position.y - p.height_radius + 4, 0x300, true)
		"izquierda":
			_place(p, body.position.x - C.FANG_SENSOR_SIDE_DX + 4, mid.y, 0, true)
		"derecha":
			_place(p, body.end.x + C.FANG_SENSOR_SIDE_DX - 4, mid.y, 0, true)
		"cabeza":
			_place(p, mid.x, body.end.y - C.ROTATE_SENSOR_OFFSET_Y + 2, -0x300, true)
	boss.step(level)
	var out := [p.xsp, p.ysp]
	_place(p, AWAY.x, AWAY.y)
	return out


func test_golpes_fases_y_bajada() -> Variant:
	var f := _fight()
	var level: Level = f[0]
	var p: Player = f[1]
	var boss: BossActor = f[2]
	var bad: Array = []
	_start(level, boss)
	for i in 200:
		boss.step(level)
	_expect(bad, "desde arriba", _strike(level, p, boss, "arriba"), [0, -0x500])
	_expect(bad, "golpe 1", [boss.hits_left, boss.invuln, boss.anim], [7, 39, 1])
	_expect(bad, "por la izquierda", _strike(level, p, boss, "izquierda"), [-0x400, -0x200])
	_expect(bad, "por la derecha", _strike(level, p, boss, "derecha"), [0x400, -0x200])
	_expect(bad, "fase 0", [boss.hits_left, boss.phase, boss.sway_radius], [5, 1, 1998])
	_expect(bad, "una chapa", boss.debris.size() >= 1, true)
	var last: int = boss.base_y
	for i in 400:
		boss.step(level)
		if boss.base_y - last > 1:
			bad.append("baja %d px en un tick" % (boss.base_y - last))
		last = boss.base_y
	_expect(bad, "fase 1", [boss.base_y, boss.sway_radius], [4650, 1300])
	_expect(bad, "con la cabeza", _strike(level, p, boss, "cabeza"), [0, 0x400])
	_strike(level, p, boss, "arriba")
	_strike(level, p, boss, "arriba")
	_expect(bad, "fase 2", [boss.hits_left, boss.phase], [2, 2])
	for i in 400:
		boss.step(level)
		if boss.base_y - last > 1 and i > 0:
			bad.append("fase 2 baja %d px" % (boss.base_y - last))
		last = boss.base_y
	_expect(bad, "fondo de fase 2", boss.base_y, 4920)
	_expect(bad, "anim fase 2", boss.anim, 4)
	return _done(level, bad)


func test_la_roca_dana_aunque_ataque() -> Variant:
	var f := _fight()
	var level: Level = f[0]
	var p: Player = f[1]
	var boss: BossActor = f[2]
	var bad: Array = []
	_start(level, boss)
	p.rings = 10
	_place(p, boss.rock.x, boss.rock.y, 0, true)
	boss.step(level)
	_expect(bad, "anillos", p.rings, 0)
	_expect(bad, "herido", p.invulnerable_time > 0 or p.hurt, true)
	_expect(bad, "la nave sin golpe", boss.hits_left, 8)
	return _done(level, bad)


func _bridges(level: Level) -> Dictionary:
	var out := {}
	for o: ZoneObject in level.zone_objects:
		if o.get_script() == BRIDGE and o.x > 27800:
			var top: int = o.call("top_left").y
			out[top] = o.active or out.get(top, false)
	return out


func test_los_restos_derrumban_los_puentes_por_pisos() -> Variant:
	var f := _fight()
	var level: Level = f[0]
	var p: Player = f[1]
	var boss: BossActor = f[2]
	var bad: Array = []
	_start(level, boss)
	for i in 200:
		boss.step(level)
	level.camera.cam_y = 4700
	_expect(bad, "puentes enteros", _bridges(level), {4442: true, 4758: true, 5023: true})
	for i in 3:
		_strike(level, p, boss, "arriba")
	for i in 400:
		boss.step(level)
	_expect(bad, "piso 1", _bridges(level), {4442: false, 4758: true, 5023: true})
	for i in 3:
		_strike(level, p, boss, "arriba")
	for i in 500:
		boss.step(level)
	_expect(bad, "piso 2", _bridges(level), {4442: false, 4758: false, 5023: true})
	for i in 2:
		_strike(level, p, boss, "arriba")
	for i in 900:
		boss.step(level)
	_expect(bad, "piso 3", _bridges(level), {4442: false, 4758: false, 5023: false})
	_expect(bad, "banderas", boss.floors_broken, [true, true, true])
	return _done(level, bad)


func test_derrota_huida_y_letrero() -> Variant:
	var f := _fight()
	var level: Level = f[0]
	var p: Player = f[1]
	var boss: BossActor = f[2]
	var bad: Array = []
	var seen: Array = []
	_start(level, boss)
	for i in 200:
		boss.step(level)
	for i in 7:
		_strike(level, p, boss, "arriba")
	boss.effect_requested.connect(func(n: String, _at: Vector2i) -> void: seen.append(n))
	_strike(level, p, boss, "arriba")
	_expect(bad, "vencido", [boss.is_defeated(), boss.defeat_ticks], [true, 1])
	seen.clear()
	for k in range(2, 121):
		boss.step(level)
		if k == 79:
			_expect(bad, "antes del destello", boss.flash_on, false)
		if k == 80:
			_expect(bad, "destello", boss.flash_on, true)
		if k == 119:
			_expect(bad, "antes de huir", [boss.escape_active, level.act_end.boss_is_defeated], [false, 0])
	# 79 ticks: relojes de 110 ms (11 veces) y de 200 ms (6 veces).
	_expect(bad, "explosiones", [seen.count("Boss Explosion"), seen.count("Effects_Explosion01")], [11, 6])
	_expect(bad, "huida", [boss.escape_active, boss.visible, boss.rock_shown, level.act_end.boss_is_defeated],
		[true, false, false, 1])
	return _done(level, bad)


func test_reaparecer_reinicia_la_pelea() -> Variant:
	var f := _fight()
	var level: Level = f[0]
	var p: Player = f[1]
	var boss: BossActor = f[2]
	var bad: Array = []
	_start(level, boss)
	for i in 200:
		boss.step(level)
	for i in 3:
		_strike(level, p, boss, "arriba")
	boss.on_player_respawn(p, level)
	_expect(bad, "estado", [boss.started, boss.x, boss.y, boss.hits_left, boss.phase, boss.base_y,
		boss.sway_radius, boss.debris.size(), boss.floors_broken],
		[false, 28198, 4158, 8, 0, 0, 2000, 0, [false, false, false]])
	_expect(bad, "cámara libre", level.act_end.boss_min_active, false)
	return _done(level, bad)
