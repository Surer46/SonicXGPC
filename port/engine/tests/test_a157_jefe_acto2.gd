extends RefCounted
## A157: jefe final del Acto 2. Solo llegada y música (F10 G208 #1876-#1878).

const LEVEL_SCENE := preload("res://engine/simulation/level/level.tscn")
const BOSS := preload("res://levels/final_fall/act2_boss.gd")
const C = preload("res://engine/physics_constants.gd")


static func _lv() -> Level:
	var lv: Level = LEVEL_SCENE.instantiate()
	lv.screen_size_override = Vector2i(320, 224)
	var m := LevelCollisionMap.create(128, 64)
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


# Sin cruzar el disparador no pasa nada; al cruzarlo la música se funde a razón
# de 1 por tick y en el tick 64 empieza la pelea con 'boss' y el grupo 209.
func test_llegada_funde_y_arranca() -> Variant:
	var lv := _lv()
	_add(lv)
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
	lv.free()
	if quiet and before == [false, false, 1] and after == [true, true, 0] \
			and first == ["channel_volume", "Final Fall Zone (2007)", 63] \
			and last == ["play", "boss", 70]:
		return true
	return "quieto=%s antes=%s después=%s primera=%s última=%s" % [
		quiet, before, after, first, last]


# #1878: la pelea espera a que alguien pise el suelo; vale cualquier jugador.
func test_espera_suelo_de_cualquier_jugador() -> Variant:
	var lv := _lv()
	var a := _add(lv, false)
	var b := _add(lv, false)
	var boss := _boss()
	_cross(lv)
	for i in 80:
		boss.step(lv)
	var waiting := not boss.started
	a.dead = true
	b.grounded = true
	boss.step(lv)
	var ok := waiting and boss.started
	var got := [waiting, boss.started]
	lv.free()
	return true if ok else "esperando, empezada = %s" % [got]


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


# Reinicio: con otro jugador vivo la pelea sigue; si no queda nadie, vuelve al
# estado de carga y corta 'boss'.
func test_reinicio_al_morir() -> Variant:
	var lv := _lv()
	var a := _add(lv)
	var b := _add(lv)
	var boss := _boss()
	var initial := boss.snapshot()
	var music := _record(boss)
	_cross(lv)
	for i in 64:
		boss.step(lv)
	boss.on_player_respawn(a, lv)
	var kept := boss.started
	b.dead = true
	boss.on_player_respawn(a, lv)
	var reset := boss.snapshot()
	var camera_free: bool = not lv.act_end.boss_min_active
	var last: Array = music[-1]
	lv.free()
	if kept and reset == initial and camera_free and last == ["stop", "boss", 0]:
		return true
	return "sigue=%s estado=%s cámara_libre=%s última=%s" % [kept, reset, camera_free, last]
