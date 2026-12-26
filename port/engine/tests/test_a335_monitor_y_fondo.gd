extends RefCounted
## A335: un monitor no se traspasa al subir por el aire a toda velocidad, y el
## fondo se mueve mientras se va la tarjeta de presentación.

const A12 := preload("res://engine/tests/test_a12_estados_anim.gd")
const X := 300
const Y := 600


## Lanza a Sonic en diagonal hacia arriba, con el monitor en mitad del camino.
static func _cross(xsp: int, ysp: int, rolling: bool, dir: int) -> Array:
	var lv: Level = A12.LEVEL_SCENE.instantiate()
	lv.screen_size_override = Vector2i(320, 224)
	lv.load_map(A12._tall_map())
	var m := Monitor.create(1, "Monitor_10Rings", X, Y, "10rings")
	lv.set_objects([], [], [], [], [m])
	m.loaded = true
	var p := lv.add_player(ReplayInput.new(), X - dir * xsp * 6 / 256, Y - ysp * 6 / 256)
	p.grounded = false
	if rolling:
		p.set_roll_radii()
		p.rolling = true
	p.xsp = dir * xsp
	p.ysp = ysp
	for t in 14:
		lv.tick()
	var got := [m.broken, (p.pixel_x() - X) * dir > 0, p.ysp < 0]
	lv.free()
	return got


func test_monitor_no_se_traspasa_subiendo() -> Variant:
	var bad: Array[String] = []
	for dir: int in [1, -1]:
		for xsp: int in [0x400, 0x800, 0xC00, 0x1000, 0x1800]:
			for ysp: int in [-0x100, -0x300]:
				var ball := _cross(xsp, ysp, true, dir)
				if not ball[0]:
					bad.append("rodando a %d,%d hacia %d no lo rompe" % [xsp, ysp, dir])
				var upright := _cross(xsp, ysp, false, dir)
				if upright[0] or upright[1]:
					bad.append("de pie a %d,%d hacia %d: %s" % [xsp, ysp, dir, upright])
	return true if bad.is_empty() else "; ".join(bad)


func test_fondo_se_mueve_con_la_tarjeta() -> Variant:
	var saved := MenuRoutes.launched_character_id
	var tree := Engine.get_main_loop() as SceneTree
	var bad: Array[String] = []
	for case: Array in [["final_fall/act_1/final_fall_1", "knuckles"], ["final_fall/act_1/final_fall_1", "sonic"],
			["final_fall/act_2/final_fall_2", "sonic"], ["the_doomsday/flight/the_doomsday", "sonic"]]:
		MenuRoutes.launched_character_id = case[1]
		var sc: Node = load("res://levels/%s.tscn" % case[0]).instantiate()
		tree.root.add_child(sc)
		if not sc.is_node_ready():
			sc._ready()
		sc.flush_staged_setup()
		var first := _background(sc)
		for t in 20:
			sc._physics_process(1.0 / 60.0)
		if _background(sc) == first:
			bad.append("%s con %s: fondo quieto" % case)
		if sc.level.tick_count != 0:
			bad.append("%s: el nivel avanzó" % case[0])
		tree.root.remove_child(sc)
		sc.free()
	MenuRoutes.launched_character_id = saved
	return true if bad.is_empty() else "; ".join(bad)


static func _background(sc: Node) -> Array:
	var out: Array = []
	var root: Node = sc.backdrop if "backdrop" in sc else sc.parallax
	for s: Node in root.find_children("*", "Sprite2D", true, false):
		if s.visible:
			out.append([s.position, s.texture, s.region_rect])
	return out
