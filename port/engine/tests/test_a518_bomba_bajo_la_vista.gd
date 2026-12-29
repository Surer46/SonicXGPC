extends RefCounted
## A518: la bomba de Metal Sonic y sus restos sobreviven bajo la vista al explotar.

const C := preload("res://engine/physics_constants.gd")
const A503 := preload("res://engine/tests/test_a503_bombas.gd")


func test_bomba_bajo_vista_pide_explosion_y_conserva_restos() -> Variant:
	var lv: Level = A503._level_act2(518)
	var metal: BossActor = A503._find_metal(lv)
	if metal == null:
		lv.free()
		return "no sale Metal Sonic"
	var view := Rect2i(Vector2i(lv.camera.cam_x, lv.camera.view_y()), lv.camera.screen_size())
	var at := Vector2i(view.position.x + 200, view.end.y + 12)
	var events: Array = []
	metal.effect_requested.connect(func(n: String, p: Vector2i) -> void: events.append([n, p]))
	metal.bomb = {"dropped": true, "rel_x": at.x - view.position.x,
		"rel_y": at.y - view.position.y, "x": at.x, "y": at.y,
		"vy_5": 0, "spin_5": 0, "angle_5": 0, "angle": 0}
	metal._explode(lv)
	var bigs: Array = events.filter(func(e: Array) -> bool: return e[0] == "Effects_Explosion01")
	var bad: Array[String] = []
	if bigs.size() != 1 or bigs[0][1] != at:
		bad.append("explosiones=%d punto=%s" % [bigs.size(), str(at)])
	for _t in 5:
		metal._step_debris(lv, view)
	if metal.debris.size() != C.METAL_DEBRIS_COUNT:
		bad.append("restos=%d esp=%d" % [metal.debris.size(), C.METAL_DEBRIS_COUNT])
	lv.free()
	return true if bad.is_empty() else "; ".join(bad)


func test_resto_que_cae_bajo_margen_se_borra() -> Variant:
	var lv: Level = A503._level_act2(519)
	var metal: BossActor = A503._find_metal(lv)
	if metal == null:
		lv.free()
		return "no sale Metal Sonic"
	var view := Rect2i(Vector2i(lv.camera.cam_x, lv.camera.view_y()), lv.camera.screen_size())
	var y := view.end.y + C.METAL_DEBRIS_MARGIN + 1
	metal.debris.assign([{"x": view.position.x + 100, "y": y, "y_5": y * C.METAL_DEBRIS_FIFTHS,
		"vx": 0, "vy_5": 1, "anim": 0, "angle": 0}])
	metal._step_debris(lv, view)
	var count: int = metal.debris.size()
	lv.free()
	return true if count == 0 else "restos=%d, esp 0" % count


func test_bomba_dentro_vista_pide_una_explosion() -> Variant:
	var lv: Level = A503._level_act2(520)
	var metal: BossActor = A503._find_metal(lv)
	if metal == null:
		lv.free()
		return "no sale Metal Sonic"
	var view := Rect2i(Vector2i(lv.camera.cam_x, lv.camera.view_y()), lv.camera.screen_size())
	var at := Vector2i(view.position.x + 200, view.position.y + 120)
	var events: Array = []
	metal.effect_requested.connect(func(n: String, p: Vector2i) -> void: events.append([n, p]))
	metal.bomb = {"dropped": true, "rel_x": at.x - view.position.x,
		"rel_y": at.y - view.position.y, "x": at.x, "y": at.y,
		"vy_5": 0, "spin_5": 0, "angle_5": 0, "angle": 0}
	metal._explode(lv)
	var bigs: Array = events.filter(func(e: Array) -> bool: return e[0] == "Effects_Explosion01")
	lv.free()
	return true if bigs.size() == 1 else "explosiones=%d, esp 1" % bigs.size()
