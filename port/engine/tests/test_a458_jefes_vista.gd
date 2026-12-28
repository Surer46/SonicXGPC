extends RefCounted
## A458: lo que se ve en las peleas de Peak Panic: las zonas de daño de la bomba de
## Fang no se dibujan y la nave de Eggman cabe entera en la vista.

const C := preload("res://engine/physics_constants.gd")
const VIEW := Vector2i(427, 240)
## De pie en el puente de arriba, donde empieza la pelea.
const ARENA_Y := 4420
const HIDDEN: Array[int] = [1394, 1407, 1437]  # fangbomb, leftattack, rightattack


static func _open(act: int, character: String) -> Node2D:
	var previous := MenuRoutes.launched_character_id
	MenuRoutes.launched_character_id = character
	var path := "res://levels/peak_panic/act_%d/peak_panic_%d.tscn" % [act, act]
	var scene: Node2D = (load(path) as PackedScene).instantiate()
	scene.setup(VIEW, false, InputSource.new())
	MenuRoutes.launched_character_id = previous
	return scene


static func _boss(level: Level, file: String) -> BossActor:
	for b: BossActor in level.bosses:
		if (b.get_script() as GDScript).resource_path.get_file() == file:
			return b
	return null


func test_las_zonas_de_dano_de_la_bomba_no_se_dibujan() -> Variant:
	var scene := _open(1, "knuckles")
	var boss := _boss(scene.level, "fang_arena.gd")
	(boss.get("blasts") as Array).append({"x": 0, "y": 0, "age": 0})
	(boss.get("waves") as Array).append({"x": 0, "y": 0, "dir": 1})
	var bad: Array = boss.effect_mirrors().filter(
		func(m: Dictionary) -> bool: return int(m["handle"]) in HIDDEN)
	scene.free()
	AudioCatalog.set_zone("")
	return true if bad.is_empty() else "se dibujan %s" % [bad]


func test_la_nave_del_acto_2_cabe_en_la_vista() -> Variant:
	var scene := _open(2, "sonic")
	var level: Level = scene.level
	var boss := _boss(level, "eggman_pendulum.gd")
	var p: Player = level.players[0]
	p.set_pixel_position(level.act_end.boss_min_x + 20, ARENA_Y)
	level.camera.reset_to_target()
	for i in 700:
		p.invulnerable_time = 2
		level.tick()
	var top: int = boss.call("body_rect").position.y
	var error := ""
	if not boss.get("started"):
		error += "la pelea no empieza; "
	if top < level.camera.view_y():
		error += "nave en %d y vista desde %d; " % [top, level.camera.view_y()]
	if p.pixel_y() + p.height_radius > level.camera.view_y() + VIEW.y:
		error += "el jugador se sale por abajo; "
	boss.set("hits_left", 0)
	for i in C.PP_PEND_VIEW_RISE + 2:
		p.invulnerable_time = 2
		level.tick()
	if level.camera.arena_offset_y != 0:
		error += "la vista no vuelve: %d; " % level.camera.arena_offset_y
	scene.free()
	AudioCatalog.set_zone("")
	return true if error == "" else error
