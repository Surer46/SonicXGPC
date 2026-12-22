extends RefCounted
## A157: jefe final del Acto 2 (F10 G208-G210).

const LEVEL_SCENE := preload("res://engine/simulation/level/level.tscn")
const BOSS := preload("res://levels/final_fall/act2_boss.gd")
const C = preload("res://engine/physics_constants.gd")

## Vista de la arena: arriba 1150, abajo 1374.
const CAM := Vector2i(13676, 1150)


static func _lv() -> Level:
	var lv: Level = LEVEL_SCENE.instantiate()
	lv.screen_size_override = Vector2i(320, 224)
	var m := LevelCollisionMap.create(128, 64)
	m.fill_rect(0, 50, 128, 14, m.add_tile(TileCollision.make_full()))
	lv.load_map(m, null, C.FRAME_FINAL_FALL_2)
	lv.set_objects([], [], [], [], [], [], [])
	lv.act_end = ActEnd.create(C.FRAME_FINAL_FALL_2)
	return lv


static func _add(lv: Level, grounded := true) -> Player:
	var p := lv.add_player(ReplayInput.new(), 13800, 780)
	p.grounded = grounded
	return p


static func _boss() -> FinalFallAct2Boss:
	return BOSS.create(243, "Active 64", 13711, 1313)


static func _cross(lv: Level) -> void:
	lv.act_end.boss_min_active = true
	lv.act_end.boss_b = 1


static func _record(boss: FinalFallAct2Boss) -> Array:
	var out: Array = []
	boss.music_requested.connect(func(a: String, s: String, v: int) -> void:
		out.append([a, s, v]))
	return out


static func _camera(lv: Level, at: Vector2i) -> void:
	lv.camera.cam_x = at.x
	lv.camera.cam_y = at.y


static func _put(p: Player, x: int, y: int) -> void:
	p.x_sub = x << C.SUBPIXEL_SHIFT
	p.y_sub = y << C.SUBPIXEL_SHIFT


static func _away(p: Player) -> void:
	_put(p, 13800, 780)
	p.ysp = 0
	p.xsp = 0


## Pelea recién empezada: [nivel, jugador, jefe]. Los meteoritos quedan lejos.
static func _fight() -> Array:
	var lv := _lv()
	var p := _add(lv)
	var boss := _boss()
	_camera(lv, CAM)
	_cross(lv)
	for i in 64:
		boss.step(lv)
	boss.meteor_wait = 100000
	return [lv, p, boss]


## Coloca a p cayendo en bola sobre el jefe y avanza un tick.
static func _jump_on(lv: Level, p: Player, boss: FinalFallAct2Boss) -> void:
	p.rolling = true
	p.grounded = false
	_put(p, boss.x, boss.y - p.height_radius)
	p.ysp = 0x200
	p.xsp = 0x400
	boss.step(lv)


# Sin cruzar el disparador no pasa nada; al cruzarlo la música se funde a razón
# de 1 por tick y en el tick 64 empieza la pelea con 'boss' y el grupo 209.
func test_llegada_funde_y_arranca() -> Variant:
	var lv := _lv()
	_add(lv)
	_camera(lv, CAM)
	var boss := _boss()
	var music := _record(boss)
	boss.step(lv)
	var quiet := music.is_empty()
	_cross(lv)
	for i in 63:
		boss.step(lv)
	var before := [boss.started, boss.group_209_active, boss.level_volume]
	boss.step(lv)
	var after := [boss.started, boss.group_209_active, boss.level_volume]
	var first: Array = music[0]
	var last: Array = music[-1]
	var body := [boss.visible, boss.x, boss.y, boss.entry, boss.hits_left]
	var wait := boss.meteor_wait
	lv.free()
	if quiet and before == [false, false, 1] and after == [true, true, 0] \
			and first == ["channel_volume", "Final Fall Zone (2007)", 63] \
			and last == ["play", "boss", 70] and body == [true, 13711, 1274, 0, 8] \
			and wait >= 120 and wait < 360:
		return true
	return "quieto=%s antes=%s después=%s primera=%s última=%s cuerpo=%s espera=%d" % [
		quiet, before, after, first, last, body, wait]


# #1878: la pelea espera a que alguien pise el suelo; vale cualquier jugador.
func test_espera_suelo_de_cualquier_jugador() -> Variant:
	var lv := _lv()
	var a := _add(lv, false)
	var b := _add(lv, false)
	_camera(lv, CAM)
	var boss := _boss()
	_cross(lv)
	for i in 80:
		boss.step(lv)
	var waiting := not boss.started
	a.dead = true
	b.grounded = true
	boss.step(lv)
	var got := [waiting, boss.started]
	lv.free()
	return true if got == [true, true] else "esperando, empezada = %s" % [got]


# #1877: con Super se funde 'Preview 4'.
func test_super_funde_su_tema() -> Variant:
	var lv := _lv()
	_add(lv).set_meta("super", true)
	var boss := _boss()
	var music := _record(boss)
	_cross(lv)
	boss.step(lv)
	var got: Array = music.duplicate()
	lv.free()
	return true if got == [["channel_volume", "Preview 4", 63]] else "música %s" % [got]


# #1905-#1916: Z = 0 y 1 caen desde 100 px sobre la vista, 2 y 3 suben desde
# 100 px bajo ella; las pares a la derecha.
func test_cuatro_entradas() -> Variant:
	var f := _fight()
	var lv: Level = f[0]
	var boss: FinalFallAct2Boss = f[2]
	var got: Array = []
	for e in 4:
		boss.entry = e
		boss.relocate = true
		boss.step(lv)
		got.append([boss.x, boss.y])
	lv.free()
	var want := [[13961, 1011], [13711, 1011], [13961, 1433], [13711, 1433]]
	return true if got == want else "entradas %s" % [got]


# #1918-#1923: al salir por abajo se sortea otra entrada y desde entonces
# apunta; por arriba solo se sortea.
func test_salida_de_la_vista() -> Variant:
	var f := _fight()
	var lv: Level = f[0]
	var boss: FinalFallAct2Boss = f[2]
	boss.entry = 2
	boss.alt_y = 1050
	boss.step(lv)
	var up := [boss.relocate, boss.armed, boss.aim_ticks]
	boss.relocate = false
	boss.entry = 0
	boss.alt_y = 1474
	boss.step(lv)
	var down := [boss.relocate, boss.armed, boss.aim_ticks]
	lv.free()
	if up == [true, false, 0] and down == [true, true, 1]:
		return true
	return "arriba=%s abajo=%s" % [up, down]


# #1925-#1928: con el jugador a su altura carga 99 ticks y suelta dos balas
# hacia el centro, desde cualquiera de los dos lados.
func test_un_disparo_por_cada_lado() -> Variant:
	for side: Array in [[13961, -1], [13711, 1]]:
		var f := _fight()
		var lv: Level = f[0]
		var p: Player = f[1]
		var boss: FinalFallAct2Boss = f[2]
		var dir: int = side[1]
		boss.alt_x = side[0]
		boss.armed = true
		boss.alt_y = 1300
		_put(p, side[0] + dir * 150, 1301 + C.FF2_BOSS_BODY_DY + C.FF2_BOSS_BEAM_DY)
		boss.step(lv)
		var charged := boss.shot_wait == 99 and boss.fired
		_away(p)
		var y := boss.y
		var ticks := 0
		while boss.shots.is_empty() and ticks < 200:
			boss.step(lv)
			ticks += 1
		var got: Array = boss.shots.duplicate(true)
		var still := boss.y == y
		boss.step(lv)
		var moved: int = boss.shots[0]["x"] - got[0]["x"]
		var far := 38 if dir > 0 else -38
		var want := [[side[0] + far, y + 28, dir], [side[0] + 12, y + 30, dir]]
		got = got.map(func(s: Dictionary) -> Array: return [s["x"], s["y"], s["dir"]])
		# 6,25 px por tick: en 4 ticks, 25 px exactos.
		for i in 3:
			boss.step(lv)
		var four: int = boss.shots[0]["x"] - got[0][0]
		lv.free()
		if not (charged and ticks == 99 and still and got == want and absi(moved) in [6, 7] \
				and four == dir * 25):
			return "lado %d: carga=%s ticks=%d quieto=%s balas=%s avance=%d" % [
				side[0], charged, ticks, still, got, moved]
	return true


# #1930: en bola y cayendo rebota (Y invertida, X * -0.9) e invulnerable 40.
func test_golpe_y_rebote() -> Variant:
	var f := _fight()
	var lv: Level = f[0]
	var p: Player = f[1]
	var boss: FinalFallAct2Boss = f[2]
	_jump_on(lv, p, boss)
	var got := [boss.hits_left, p.ysp, p.xsp, boss.invuln, boss.anim]
	for i in 38:
		_away(p)
		boss.step(lv)
	_jump_on(lv, p, boss)
	var early := boss.hits_left
	_jump_on(lv, p, boss)
	var late := boss.hits_left
	lv.free()
	if got == [7, -0x200, -921, 39, 1] and early == 7 and late == 6:
		return true
	return "golpe=%s a39=%d a40=%d" % [got, early, late]


# #1929: Super golpea también subiendo y solo invierte la Y.
func test_golpe_super() -> Variant:
	var f := _fight()
	var lv: Level = f[0]
	var p: Player = f[1]
	var boss: FinalFallAct2Boss = f[2]
	p.set_meta("super", true)
	p.invincible = true
	p.grounded = false
	_put(p, boss.x, boss.y)
	p.ysp = -0x100
	p.xsp = 0x300
	boss.step(lv)
	var got := [boss.hits_left, p.ysp, p.xsp]
	lv.free()
	return true if got == [7, 0x100, 0x300] else "super %s" % [got]


# #1932 / #1933: las balas dañan; el escudo de fuego protege.
func test_dano_de_las_balas() -> Variant:
	var got: Array = []
	for shield: int in [PlayerHealth.SHIELD_NONE, PlayerHealth.SHIELD_FIRE]:
		var f := _fight()
		var lv: Level = f[0]
		var p: Player = f[1]
		var boss: FinalFallAct2Boss = f[2]
		p.rings = 5
		p.shield = shield
		boss.shots = [{"x": 13800, "x_sub": 13800 << C.SUBPIXEL_SHIFT, "y": 780, "dir": 1}]
		_camera(lv, Vector2i(13676, 700))
		boss.step(lv)
		got.append(p.hurt)
		lv.free()
	return true if got == [true, false] else "herido = %s" % [got]


# Ocho golpes y derrota: destello en 80, huida en 120 y letrero en 160.
func test_ocho_golpes_y_derrota() -> Variant:
	var f := _fight()
	var lv: Level = f[0]
	var p: Player = f[1]
	var boss: FinalFallAct2Boss = f[2]
	var music := _record(boss)
	var effects: Array = []
	boss.effect_requested.connect(func(n: String, _at: Vector2i) -> void:
		effects.append(n))
	for hit in 8:
		for i in 40:
			_away(p)
			boss.step(lv)
		_jump_on(lv, p, boss)
	_away(p)
	var start := [boss.hits_left, boss.defeated, boss.defeat_ticks]
	var at := Vector2i(boss.x, boss.y)
	var marks: Array = []
	for t in range(2, 161):
		boss.step(lv)
		if t in [79, 80, 119, 120, 159, 160]:
			marks.append([boss.flash_on, boss.escape_active, lv.act_end.boss_is_defeated])
	var frozen := Vector2i(boss.x, boss.y) == at
	var booms := effects.count("Boss Explosion")
	var flashes := effects.count("Effects_Explosion01")
	var stopped := music.has(["stop", "boss", 0])
	lv.free()
	var want := [[false, false, 0], [true, false, 0], [true, false, 0], [false, true, 0],
		[false, true, 0], [false, true, 1]]
	if start == [0, true, 1] and marks == want and frozen and booms == 11 and flashes == 6 \
			and stopped:
		return true
	return "inicio=%s marcas=%s quieto=%s explosiones=%d/%d música=%s" % [
		start, marks, frozen, booms, flashes, stopped]


# #1883-#1892: cae por encima de la vista hacia el centro, se rompe en tres al
# tocar el suelo, tiembla y deja estela.
func test_meteoritos() -> Variant:
	var f := _fight()
	var lv: Level = f[0]
	var boss: FinalFallAct2Boss = f[2]
	_camera(lv, Vector2i(0, 600))
	var sounds: Array = []
	boss.sound_requested.connect(func(s: String) -> void:
		if s == "39lo":
			sounds.append(s))
	for i in 20:
		boss.meteor_wait = 0
		boss.rocks = []
		boss.step(lv)
		var r: Dictionary = boss.rocks[0]
		var dirs := [25, 26, 27, 28] if r["x"] < 160 else [20, 21, 22, 23]
		if r["y"] != 560 or r["x"] < 0 or r["x"] >= 320 or r["dir"] not in dirs \
				or boss.meteor_wait < 120 or boss.meteor_wait >= 360:
			var bad := "roca %s espera %d" % [r, boss.meteor_wait]
			lv.free()
			return bad
	boss.meteor_wait = 100000
	var ticks := 0
	while not boss.rocks.is_empty() and ticks < 100:
		boss.step(lv)
		ticks += 1
	var got := [boss.chunks.size(), sounds, boss.shake_ticks, boss.dust.is_empty()]
	for i in 200:
		boss.step(lv)
	var end := [boss.chunks.size(), boss.dust.size(), boss.shake]
	lv.free()
	if got == [3, ["39lo"], 20, false] and end == [0, 0, Vector2i.ZERO]:
		return true
	return "al romper=%s al final=%s" % [got, end]


# Reinicio: con otro jugador vivo la pelea sigue; si no queda nadie, vuelve al
# estado de carga y corta 'boss'.
func test_reinicio_al_morir() -> Variant:
	var lv := _lv()
	var a := _add(lv)
	var b := _add(lv)
	_camera(lv, CAM)
	var boss := _boss()
	var initial := boss.snapshot()
	var music := _record(boss)
	_cross(lv)
	for i in 500:
		boss.step(lv)
	boss.on_player_respawn(a, lv)
	var kept := boss.started
	b.dead = true
	boss.on_player_respawn(a, lv)
	var reset := boss.snapshot()
	var camera_free: bool = not lv.act_end.boss_min_active
	var last: Array = music[-1]
	lv.free()
	if kept and reset == initial and camera_free and last == ["restore", "", 0] \
			and music[-2] == ["stop", "boss", 0]:
		return true
	return "sigue=%s estado=%s cámara_libre=%s última=%s" % [kept, reset, camera_free, last]


# Misma semilla, mismos estados tick a tick.
func test_dos_corridas_iguales() -> Variant:
	var runs: Array = []
	for run in 2:
		var lv := _lv()
		lv.rng_seed = 7
		var p := _add(lv)
		_camera(lv, CAM)
		var boss := _boss()
		_cross(lv)
		var states: Array = []
		for i in 1500:
			_put(p, 13836, boss.y + C.FF2_BOSS_BEAM_DY)
			boss.step(lv)
			states.append(boss.snapshot())
		runs.append(states)
		lv.free()
	return true if runs[0] == runs[1] else "las corridas difieren"
