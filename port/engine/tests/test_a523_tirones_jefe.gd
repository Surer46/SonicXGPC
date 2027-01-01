extends RefCounted
## A523: calentamiento de materiales compartidos tras la tarjeta y precarga de
## todos los handles de los jefes de Peak Panic antes de empezar la pelea.

const PP1 := "res://levels/peak_panic/act_1/peak_panic_1.tscn"
const PP2 := "res://levels/peak_panic/act_2/peak_panic_2.tscn"
const VIEW := Vector2i(320, 180)
const EGGMAN_PENDULUM_HANDLES: Array[int] = [
	1589, 1680, 1582, 1600, 862, 1690, 1650, 1728, 1608, 1719, 1726,
]
const FANG_VEHICLE_HANDLES: Array[int] = [
	1585, 1640, 1646, 1655, 1681, 1685, 1688, 1612, 1616,
]
const EGGMAN_CYCLONE_HANDLES: Array[int] = [1433, 462]


static func _open(path: String, character := "sonic") -> Node2D:
	var prev := MenuRoutes.launched_character_id
	MenuRoutes.launched_character_id = character
	var scene: Node2D = (load(path) as PackedScene).instantiate()
	scene.setup(VIEW, true, InputSource.new())
	MenuRoutes.launched_character_id = prev
	return scene


static func _close(scene: Node2D) -> void:
	if is_instance_valid(scene):
		scene.free()
	AudioCatalog.set_zone("")


static func _cached_handles() -> Dictionary:
	var out := {}
	for k: Variant in PlayerAnimationData._cache.keys():
		var s := str(k)
		var sep := s.rfind("|")
		if sep >= 0:
			out[int(s.substr(sep + 1))] = true
	return out


static func _layout_handles(layout_path: String) -> Dictionary:
	var out := {}
	var data: Variant = LevelDataCache.get_json(layout_path)
	if typeof(data) == TYPE_DICTIONARY:
		for e: Dictionary in (data as Dictionary).get("objects", []):
			out[int(e["id"])] = int(e["object_handle"])
	return out


func test_material_warmup_y_agua() -> Variant:
	var scene := _open(PP2)
	var errors := ""
	var add_mat := BlendTable.shared_add_material()
	var sub_mat := BlendTable.shared_sub_material()
	if BlendTable._shared_add_mat == null or BlendTable._shared_sub_mat == null:
		errors += "materiales compartidos no creados; "
	var warmup := scene.get_node_or_null("MaterialWarmup") as MaterialWarmup
	if warmup == null:
		_close(scene)
		return "falta el nodo MaterialWarmup al cargar PP2"
	if warmup.layer >= ActCard.CARD_LAYER:
		errors += "warmup.layer %d >= CARD_LAYER %d; " % [warmup.layer, ActCard.CARD_LAYER]
	var view_rect := Rect2(Vector2.ZERO, Vector2(VIEW))
	var saw_add := false
	var saw_sub := false
	for sp: Sprite2D in warmup.sprites:
		if not sp.visible or sp.modulate.a <= 0.0 or sp.texture == null:
			errors += "sprite de warmup no dibujable; "
		if not view_rect.has_point(sp.position):
			errors += "sprite de warmup fuera de vista: %s; " % sp.position
		if sp.material == add_mat:
			saw_add = true
		if sp.material == sub_mat:
			saw_sub = true
	if not saw_add or not saw_sub:
		errors += "warmup sin materiales compartidos add=%s sub=%s; " % [saw_add, saw_sub]
	for _i in MaterialWarmup.WAIT_FRAMES:
		warmup._process(1.0 / 60.0)
	if not warmup.done or not warmup.is_queued_for_deletion():
		errors += "warmup no se retiro tras dibujarse (done=%s queued=%s); " % [
			warmup.done, warmup.is_queued_for_deletion()]
	if BlendTable._shared_add_mat != add_mat or BlendTable._shared_sub_mat != sub_mat:
		errors += "BlendTable perdio los materiales compartidos; "
	if scene.water_view == null:
		errors += "PP2 sin water_view; "
	elif scene.water_view.tint.material != sub_mat or scene.water_view.surface.material != add_mat:
		errors += "water_view no usa los materiales compartidos; "
	_close(scene)
	return true if errors == "" else errors


func test_handles_jefes_peak_panic_precargados() -> Variant:
	var errors := ""
	for spec: Array in [
		[PP1, EGGMAN_CYCLONE_HANDLES],
		[PP2, EGGMAN_PENDULUM_HANDLES + FANG_VEHICLE_HANDLES],
	]:
		var path: String = spec[0]
		var required: Array = spec[1]
		var act := path.get_file().get_basename()
		# Fang solo sale con Knuckles: Peak Panic 2 se abre con él.
		var scene := _open(path, "knuckles" if path == PP2 else "sonic")
		var lv: Level = scene.level
		var cached := _cached_handles()
		var by_id := _layout_handles(lv.layout_path)
		var missing: Array[int] = []
		for h: int in required:
			if not cached.has(h) and not missing.has(h):
				missing.append(h)
		for boss: BossActor in lv.bosses:
			for id_val: Variant in boss.layout_ids():
				var h: int = int(by_id.get(int(id_val), -1))
				if h >= 0 and not cached.has(h) and not missing.has(h):
					missing.append(h)
			if boss.has_method("extra_handles"):
				for h: int in boss.call("extra_handles"):
					if h >= 0 and not cached.has(h) and not missing.has(h):
						missing.append(h)
		if not missing.is_empty():
			errors += "%s sin precargar %s; " % [act, str(missing)]
		_close(scene)
	return true if errors == "" else errors
