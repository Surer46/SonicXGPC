extends RefCounted
## A331: quien cae herido en un resorte con una pared detrás recupera el control.

const H := preload("res://engine/tests/helpers.gd")
const LEVEL_SCENE := preload("res://engine/simulation/level/level.tscn")


func test_resorte_devuelve_el_control() -> Variant:
	for direction: String in ["up", "diagonal_up_right"]:
		var lv: Level = LEVEL_SCENE.instantiate()
		lv.screen_size_override = Vector2i(320, 224)
		lv.load_map(H.flat_floor_map())
		lv.set_objects([], [], [Spring.create(1, "Spring", 200, 152, "yellow", direction)])
		var p := lv.add_player(ReplayInput.new(), 200, 60)
		p.rings = 5
		PlayerHealth.hurt(p, 200, lv)
		# La pared detrás deja al jugador sin velocidad horizontal.
		p.xsp = 0
		var fired := false
		for i in 120:
			lv.tick()
			if p.ysp < -1000:
				fired = true
				break
		var free := not p.hurt
		lv.free()
		if not fired or not free:
			return "%s: disparó %s, control %s" % [direction, fired, free]
	return true
