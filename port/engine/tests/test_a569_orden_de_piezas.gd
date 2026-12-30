extends RefCounted
## A569: dentro de un mismo objeto de zona, las piezas dinámicas ("handle")
## que van antes en visible_parts() que una pieza con "id" del mismo z_index
## quedan justo debajo de ella, sin repetir move_child cada tick.

const VIEW_SIZE := Vector2i(427, 240)
const SAWFLY := preload("res://levels/wood_works/common/objects/sawfly.gd")
const ACTS := [
	"res://levels/wood_works/act_1/wood_works_1.tscn",
	"res://levels/wood_works/act_2/wood_works_2.tscn",
]


static func _open(path: String) -> Node2D:
	var prev_char := MenuRoutes.launched_character_id
	MenuRoutes.launched_character_id = "sonic"
	var scene: Node2D = (load(path) as PackedScene).instantiate()
	var ok: bool = scene.setup(VIEW_SIZE, true, InputSource.new())
	MenuRoutes.launched_character_id = prev_char
	if ok:
		scene.flush_staged_setup()
		return scene
	_close(scene)
	return null


static func _close(scene: Node2D) -> void:
	scene.free()
	AudioCatalog.set_zone("")


static func _sawflies(lv: Level) -> Array:
	return lv.zone_objects.filter(func(o: ZoneObject) -> bool:
		return o.get_script() == SAWFLY)


static func _check_sawfly_order(view: LevelObjectsView, sf: ZoneObject, label: String) -> String:
	var parts: Array = sf.visible_parts()
	if parts.size() != 2:
		return "%s: esperaba 2 piezas, hay %d" % [label, parts.size()]
	var saw_sp := view.sprite_of(parts[0]["key"])
	var body_sp := view.sprite_of(parts[1]["key"])
	if saw_sp == null or body_sp == null:
		return "%s: falta sprite (saw=%s body=%s)" % [label, saw_sp != null, body_sp != null]
	if saw_sp.z_index != body_sp.z_index:
		return "%s: z_index distinto saw=%d body=%d" % [label, saw_sp.z_index, body_sp.z_index]
	var saw_idx := saw_sp.get_index()
	var body_idx := body_sp.get_index()
	if saw_idx >= body_idx:
		return "%s: sierra delante (%d >= %d, z=%d)" % [label, saw_idx, body_idx, saw_sp.z_index]
	if saw_idx != body_idx - 1:
		return "%s: sierra no está justo debajo (%d != %d - 1)" % [label, saw_idx, body_idx]
	return ""


func test_sawfly_sierra_detras_en_ww1_y_ww2_y_tras_recargar() -> Variant:
	var errors: Array[String] = []
	for path: String in ACTS:
		var scene := _open(path)
		if scene == null:
			errors.append("no carga %s" % path.get_file())
			continue
		var lv: Level = scene.level
		var view: LevelObjectsView = scene.objects_view
		var p: Player = scene.player
		var list := _sawflies(lv)
		if list.is_empty():
			_close(scene)
			errors.append("%s: sin sawfly" % path.get_file())
			continue
		var sf: ZoneObject = list[0]
		p.invulnerable_time = 100

		# 1. Acercarse al sawfly y comprobar el orden.
		p.set_pixel_position(sf.spawn_x - 100, sf.spawn_y)
		lv.camera.reset_to_target()
		lv.tick()
		view.tick()
		var err := _check_sawfly_order(view, sf, "%s primera" % path.get_file())
		if not err.is_empty():
			errors.append(err)

		# 2. Alejarse hasta descargarlo.
		var far_x := sf.spawn_x + 3000
		if far_x > lv.collision_map.width_px - 100:
			far_x = maxi(0, sf.spawn_x - 3000)
		p.set_pixel_position(far_x, sf.spawn_y)
		lv.camera.reset_to_target()
		for _i in 10:
			lv.tick()
		view.tick()
		if sf.loaded:
			errors.append("%s: sawfly no se descargó al alejarse" % path.get_file())

		# 3. Volver y comprobar que el orden sigue siendo correcto (pieza reutilizada del pool).
		p.set_pixel_position(sf.spawn_x - 100, sf.spawn_y)
		lv.camera.reset_to_target()
		lv.tick()
		view.tick()
		err = _check_sawfly_order(view, sf, "%s recarga" % path.get_file())
		if not err.is_empty():
			errors.append(err)

		_close(scene)
	return true if errors.is_empty() else "; ".join(errors)


func test_dos_sawfly_y_pool_cada_sierra_detras_de_su_cuerpo() -> Variant:
	var scene := _open(ACTS[0])
	if scene == null:
		return "no carga %s" % ACTS[0]
	var lv: Level = scene.level
	var view: LevelObjectsView = scene.objects_view
	var p: Player = scene.player
	var list := _sawflies(lv)
	if list.size() < 2:
		_close(scene)
		return "menos de 2 sawfly en wood_works_1 (%d)" % list.size()
	var sf1: ZoneObject = list[0]
	var sf2: ZoneObject = list[1]
	# Colocar ambos a la vista a la vez (solo en la escena de prueba).
	sf2.spawn_x = sf1.spawn_x + 60
	sf2.spawn_y = sf1.spawn_y
	sf2.reset_spawn()
	p.invulnerable_time = 100

	var errors: Array[String] = []
	# Primero mostrar ambos cerca y comprobar el orden.
	p.set_pixel_position(sf1.spawn_x - 100, sf1.spawn_y)
	lv.camera.reset_to_target()
	lv.tick()
	view.tick()
	var e1 := _check_sawfly_order(view, sf1, "sf1")
	var e2 := _check_sawfly_order(view, sf2, "sf2")
	if not e1.is_empty():
		errors.append(e1)
	if not e2.is_empty():
		errors.append(e2)

	# Alejarse y devolver ambos con el pool lleno; las sierras reutilizadas deben quedar detrás.
	p.set_pixel_position(sf1.spawn_x + 3000, sf1.spawn_y)
	lv.camera.reset_to_target()
	for _i in 6:
		lv.tick()
	view.tick()
	p.set_pixel_position(sf1.spawn_x - 100, sf1.spawn_y)
	lv.camera.reset_to_target()
	lv.tick()
	view.tick()
	e1 = _check_sawfly_order(view, sf1, "sf1 tras pool")
	e2 = _check_sawfly_order(view, sf2, "sf2 tras pool")
	if not e1.is_empty():
		errors.append(e1)
	if not e2.is_empty():
		errors.append(e2)

	# Asegurar que una sierra del pool colocada en un índice bajo también se mueve junto a su nuevo dueño.
	var saw2_sp := view.sprite_of(sf2.visible_parts()[0]["key"])
	var body2_sp := view.sprite_of(sf2.visible_parts()[1]["key"])
	if saw2_sp != null and body2_sp != null:
		p.set_pixel_position(sf1.spawn_x + 3000, sf1.spawn_y)
		lv.camera.reset_to_target()
		for _i in 6:
			lv.tick()
		view.tick()
		# Dejar la sierra reutilizable al principio de view (índice 0).
		if not view._zone_pieces._pool.is_empty():
			var pooled: LevelSpriteLayer.Entry = view._zone_pieces._pool[-1]
			view.move_child(pooled.sprite, 0)
		p.set_pixel_position(sf1.spawn_x - 100, sf1.spawn_y)
		lv.camera.reset_to_target()
		lv.tick()
		view.tick()
		e1 = _check_sawfly_order(view, sf1, "sf1 tras pool idx 0")
		e2 = _check_sawfly_order(view, sf2, "sf2 tras pool idx 0")
		if not e1.is_empty():
			errors.append(e1)
		if not e2.is_empty():
			errors.append(e2)

	_close(scene)
	return true if errors.is_empty() else "; ".join(errors)


func test_120_ticks_quieto_no_reordena_tras_el_primero() -> Variant:
	var scene := _open(ACTS[0])
	if scene == null:
		return "no carga %s" % ACTS[0]
	var lv: Level = scene.level
	var view: LevelObjectsView = scene.objects_view
	var p: Player = scene.player
	var list := _sawflies(lv)
	if list.is_empty():
		_close(scene)
		return "sin sawfly en wood_works_1"
	var sf: ZoneObject = list[0]
	p.invulnerable_time = 100

	p.set_pixel_position(sf.spawn_x - 100, sf.spawn_y)
	lv.camera.reset_to_target()
	lv.tick()
	view.tick()
	var err := _check_sawfly_order(view, sf, "antes de 120 ticks")
	if not err.is_empty():
		_close(scene)
		return err

	var order_changes := [0]
	var on_change := func() -> void: order_changes[0] += 1
	view.child_order_changed.connect(on_change)
	for _i in 120:
		p.set_pixel_position(sf.spawn_x - 100, sf.spawn_y)
		p.invulnerable_time = 100
		p.xsp = 0
		p.ysp = 0
		lv.tick()
		view.tick()
	view.child_order_changed.disconnect(on_change)

	var after_err := _check_sawfly_order(view, sf, "tras 120 ticks")
	_close(scene)
	if not after_err.is_empty():
		return after_err
	if order_changes[0] != 0:
		return "120 ticks quieto cambiaron orden %d veces" % order_changes[0]
	return true
