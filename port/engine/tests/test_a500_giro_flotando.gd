extends RefCounted
## A500: las corrientes que alzan ponen la pose de giro flotando (Player.float_spin).

const C := preload("res://engine/physics_constants.gd")
const PEAK := preload("res://levels/peak_panic/common/peak_panic_rules.gd")
const BG := preload("res://levels/peak_panic/common/peak_panic_background.gd")
const WATER := "res://assets/water/water.json"
const CURRENTS := preload("res://levels/peak_panic/act_2/objects/water_currents.gd")
const UPDRAFT := preload("res://levels/wood_works/common/objects/updraft.gd")
const BOSS := preload("res://levels/peak_panic/act_1/boss/eggman_cyclone.gd")
const WOOD_ACTS: Array[String] = [
	"res://levels/wood_works/act_1/wood_works_1.tscn",
	"res://levels/wood_works/act_2/wood_works_2.tscn",
]
const AWAY_X := 300
const PERSIST_TICKS := 5
const DROP_HEIGHT := 40
const LANDING_TICKS := 120


func _level() -> Level:
	var level := Level.new()
	var rules := PEAK.new(2)
	level.zone = rules
	level.load_level(rules.collision_path(), WATER, BG.FRAME_ACT_2,
			rules.start_position, rules.layout_path())
	return level


func _current(level: Level, object_name: String) -> ZoneObject:
	for o: ZoneObject in level.zone_objects:
		if o.get_script() == CURRENTS and o.object_name == object_name:
			return o
	return null


## Deja al jugador en el aire en `at`, quieto y sin la pose.
func _place(p: Player, at: Vector2i) -> void:
	p.board.reset()
	p.set_pixel_position(at.x, at.y)
	p.grounded = false
	p.on_object = false
	p.standing_on = null
	p.xsp = 0
	p.gsp = 0
	p.ysp = 0
	p.float_spin = false


## La pose la pone la corriente real que sube.
func _float(level: Level, p: Player) -> void:
	var up := _current(level, CURRENTS.UPDRAFT)
	_place(p, Vector2i(up.x, up.y) + C.PP_UPDRAFT_BOX.get_center())
	up.step(level)


func test_las_seis_fichas_tienen_su_animacion() -> Variant:
	var want := {
		C.CHARACTER_SONIC: [31, 27],
		C.CHARACTER_TAILS: [32, 32],
		C.CHARACTER_KNUCKLES: [35, 34],
	}
	var bad: Array = []
	for cid: int in want:
		var got := [PlayerArt.skin_for(cid).body_anim(PlayerAnimator.ANIM_FLOAT_SPIN),
				SuperSkin.for_character(cid).body_anim(PlayerAnimator.ANIM_FLOAT_SPIN)]
		if got != want[cid]:
			bad.append("personaje %d: %s, esperado %s" % [cid, got, want[cid]])
	return true if bad.is_empty() else str(bad)


func test_la_corriente_que_sube_dibuja_la_pose() -> Variant:
	var level := _level()
	var p := level.add_start_player(ReplayInput.new())
	var anim := PlayerAnimator.new()
	anim.target = p
	p.add_child(anim)
	var bad: Array = []
	for cid: int in [C.CHARACTER_SONIC, C.CHARACTER_TAILS, C.CHARACTER_KNUCKLES]:
		p.character = CharacterFactory.create(cid)
		_float(level, p)
		anim.tick()
		if anim.anim != PlayerAnimator.ANIM_FLOAT_SPIN:
			bad.append("personaje %d: estado %d" % [cid, anim.anim])
		if anim.tail != null and anim.tail.visible:
			bad.append("personaje %d: cola aparte visible" % cid)
	level.free()
	return true if bad.is_empty() else str(bad)


func test_sigue_fuera_de_la_corriente() -> Variant:
	var level := _level()
	var p := level.add_start_player(ReplayInput.new())
	_float(level, p)
	p.set_pixel_position(p.pixel_x() + AWAY_X, p.pixel_y())
	for i in PERSIST_TICKS:
		p.step()
	var error := ""
	if p.grounded:
		error = "la prueba necesita al jugador en el aire"
	elif not p.float_spin:
		error = "la pose se quita al salir de la corriente"
	level.free()
	return true if error == "" else error


func test_se_quita_al_tocar_suelo() -> Variant:
	var level := _level()
	var p := level.add_start_player(ReplayInput.new())
	var start := Vector2i(p.pixel_x(), p.pixel_y())
	_float(level, p)
	var floating := p.float_spin
	p.set_pixel_position(start.x, start.y - DROP_HEIGHT)
	p.ysp = 0
	for i in LANDING_TICKS:
		p.step()
		if p.grounded:
			break
	var error := ""
	if not floating:
		error = "la corriente no pone la pose"
	elif not p.grounded:
		error = "no llega al suelo"
	elif p.float_spin:
		error = "la pose sigue en el suelo"
	level.free()
	return true if error == "" else error


func test_se_quita_con_dano() -> Variant:
	var level := _level()
	var p := level.add_start_player(ReplayInput.new())
	_float(level, p)
	var floating := p.float_spin
	p.hurt = true
	p.step()
	var error := ""
	if not floating:
		error = "la corriente no pone la pose"
	elif p.float_spin:
		error = "la pose sigue con daño"
	level.free()
	return true if error == "" else error


func test_wood_works_la_pone() -> Variant:
	var bad: Array = []
	for path in WOOD_ACTS:
		var scene := _open(path)
		if scene == null:
			bad.append("%s no monta" % path)
			continue
		var level: Level = scene.level
		var updrafts := level.zone_objects.filter(
				func(o: LevelObject) -> bool: return o.get_script() == UPDRAFT)
		if updrafts.is_empty():
			bad.append("%s sin corriente" % path)
		else:
			var up: ZoneObject = updrafts[0]
			var p := level.players[0] as Player
			_place(p, Vector2i(up.x, up.y) + C.UPDRAFT_BOX.get_center())
			up.loaded = true
			up.step(level)
			if not p.float_spin:
				bad.append("%s no pone la pose" % path)
		_close(scene)
	return true if bad.is_empty() else str(bad)


func test_el_ciclon_la_pone() -> Variant:
	var level := _level()
	var p := level.add_start_player(ReplayInput.new())
	p.float_spin = false
	p.grounded = true
	var boss := BOSS.new()
	boss.cyclone = {"x": p.pixel_x(), "y": p.pixel_y(), "a": 100, "b": C.PP_CYCLONE_CATCH_FROM + 1}
	boss._step_contact(level)
	var result: Variant = true if p.float_spin else "el ciclón no pone la pose"
	level.free()
	return result


func test_la_corriente_de_lado_no_la_pone() -> Variant:
	var level := _level()
	var p := level.add_start_player(ReplayInput.new())
	var side := _current(level, CURRENTS.SIDE)
	_place(p, Vector2i(side.x, side.y) + C.PP_SIDE_CURRENT_BOX.get_center())
	side.step(level)
	var error := ""
	if p.xsp == 0:
		error = "la corriente de lado no llega al jugador"
	elif p.float_spin:
		error = "la corriente de lado pone la pose"
	level.free()
	return true if error == "" else error


func _open(path: String) -> Node2D:
	var scene := (load(path) as PackedScene).instantiate() as Node2D
	if scene.setup(Vector2i(427, 240), false, InputSource.new()):
		return scene
	_close(scene)
	return null


func _close(scene: Node2D) -> void:
	scene.free()
	AudioCatalog.set_zone("")
