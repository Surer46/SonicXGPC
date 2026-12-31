extends RefCounted
## A574: estela `snowtrailright 2` al correr hacia la derecha sobre el agua en
## el tramo de `Active 118` (Wood Works Acto 1, id 820, A1 #45-#48).

const ACT_1 := "res://levels/wood_works/act_1/wood_works_1.tscn"
const WATER_TRAIL := preload("res://levels/wood_works/act_1/objects/water_trail.gd")
const SCREEN := Vector2i(427, 240)
const ZONE_X := 9961
const ZONE_Y := 2151
const TRAIL_HANDLE := 1921


static func _open() -> Node2D:
	var scene: Node2D = (load(ACT_1) as PackedScene).instantiate()
	scene.setup(SCREEN, false)
	return scene


static func _close(scene: Node2D) -> void:
	scene.free()
	AudioCatalog.set_zone("")


static func _find_trail(level: Level) -> ZoneObject:
	for o: ZoneObject in level.zone_objects:
		if o.get_script() == WATER_TRAIL:
			return o
	return null


static func _place_player(lv: Level, px: int, py: int, vx_sub: int) -> void:
	var p: Player = lv.players[0]
	p.x_sub = px << 8
	p.y_sub = py << 8
	p.xsp = vx_sub
	p.ysp = 0
	p.gsp = vx_sub
	p.grounded = true
	p.dead = false
	lv.camera.reset_to_target()


func test_estela_en_acto_1() -> Variant:
	var scene := _open()
	var lv: Level = scene.level
	var trail := _find_trail(lv)
	var bad := ""
	if trail == null:
		bad = "Active 118 no reclamado por water_trail.gd"
		_close(scene)
		return bad
	for e: Dictionary in lv.inert_objects:
		if str(e.get("object", "")) == "Active 118":
			bad += "Active 118 sigue en inert_objects; "
	if not trail.layout_ids().is_empty():
		bad += "layout_ids debe ser [] (trigger oculto); "
	if not trail.extra_handles().has(TRAIL_HANDLE):
		bad += "extra_handles debe incluir %d; " % TRAIL_HANDLE

	var p: Player = lv.players[0]
	var feet_y := ZONE_Y - p.height_radius
	var water_y_a := 2145
	var water_y_b := 2130
	lv.water_level.level_y = water_y_a

	# Fuera del tramo con vx = 8 px/tick: no nace.
	_place_player(lv, 9700, feet_y, 8 * 256)
	trail.mark_obj_gone(lv.camera.cam_x, SCREEN.x)
	trail.step(lv)
	if not trail.trails.is_empty():
		bad += "fuera del tramo no debe nacer estela; "

	# En el tramo con vx = 7,9 px/tick: no nace.
	_place_player(lv, ZONE_X, feet_y, int(round(7.9 * 256)))
	trail.mark_obj_gone(lv.camera.cam_x, SCREEN.x)
	trail.step(lv)
	if not trail.trails.is_empty():
		bad += "con vx=7,9 no debe nacer estela; "

	# En el tramo hacia la izquierda (vx = -8): no nace.
	_place_player(lv, ZONE_X, feet_y, -8 * 256)
	trail.step(lv)
	if not trail.trails.is_empty():
		bad += "con vx=-8 no debe nacer estela; "

	# En el tramo con vx = 8 px/tick: nace a la altura del agua.
	_place_player(lv, ZONE_X, feet_y, 8 * 256)
	trail.step(lv)
	if trail.trails.size() != 1:
		bad += "con vx=8 deben nacer 1 estela, nacieron %d; " % trail.trails.size()
	else:
		var parts := trail.visible_parts()
		if parts.size() != 1:
			bad += "visible_parts debe tener 1 pieza, tiene %d; " % parts.size()
		else:
			var part: Dictionary = parts[0]
			if int(part["handle"]) != TRAIL_HANDLE:
				bad += "handle inesperado: %s; " % str(part["handle"])
			if int(part["y"]) != water_y_a:
				bad += "y inicial debe ser agua (%d), fue %d; " % [water_y_a, int(part["y"])]
			if absf(float(part["alpha"]) - 1.0) > 0.001:
				bad += "alpha inicial debe ser 1.0, fue %s; " % str(part["alpha"])

	# Sacar al jugador y avanzar 31 ticks: sigue viva y sigue el nivel del agua.
	_place_player(lv, ZONE_X + 400, feet_y, 0)
	lv.water_level.level_y = water_y_b
	for i in 31:
		trail.step(lv)
	if trail.trails.size() != 1:
		bad += "en el tick 31 la estela debe seguir viva (hay %d); " % trail.trails.size()
	else:
		var parts31 := trail.visible_parts()
		if int(parts31[0]["y"]) != water_y_b:
			bad += "la estela no siguió al agua (%d != %d); " % [int(parts31[0]["y"]), water_y_b]
		var want_a := 4.0 / 128.0
		if absf(float(parts31[0]["alpha"]) - want_a) > 0.001:
			bad += "alpha en tick 31 debe ser %s, fue %s; " % [str(want_a), str(parts31[0]["alpha"])]

	# Tick 32: desaparece.
	trail.step(lv)
	if not trail.trails.is_empty() or not trail.visible_parts().is_empty():
		bad += "en el tick 32 la estela debe desaparecer; "

	# Lejos de la vista: visible_parts no devuelve nada.
	_place_player(lv, ZONE_X, feet_y, 8 * 256)
	trail.mark_obj_gone(lv.camera.cam_x, SCREEN.x)
	trail.step(lv)
	trail.mark_obj_gone(0, SCREEN.x)
	if not trail.visible_parts().is_empty():
		bad += "lejos de la vista visible_parts debe estar vacío; "

	_close(scene)
	return true if bad.is_empty() else bad
