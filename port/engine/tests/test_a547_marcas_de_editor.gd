extends RefCounted
## A547: Wood Works: máscaras y marcas del editor ocultas (F1-F3) y el mono
## visible por cercanía a la vista en lugar de distancia al jugador (F4).

const ACT_1 := "res://levels/wood_works/act_1/wood_works_1.tscn"
const ACT_2 := "res://levels/wood_works/act_2/wood_works_2.tscn"
const MONKEY := preload("res://levels/wood_works/common/objects/monkey.gd")
const ARROW := preload("res://levels/wood_works/common/objects/arrow_launcher.gd")
const C = preload("res://engine/physics_constants.gd")

const HIDDEN_TUBE_IMAGES: Array[int] = [1979, 1980, 1981]
const HIDDEN_TUBE_EXPECTED_COUNT := 5
const KEPT_RAMP_IMAGES: Array[int] = [1913, 1963]
const HIDDEN_MARKER_IMAGES: Array[int] = [6563, 6547, 6542]


static func _open(path: String, view := Vector2i(427, 240), p_decor := true) -> Node2D:
	var prev := MenuRoutes.launched_character_id
	MenuRoutes.launched_character_id = "sonic"
	var scene: Node2D = (load(path) as PackedScene).instantiate()
	var ok: bool = scene.setup(view, p_decor, InputSource.new())
	MenuRoutes.launched_character_id = prev
	if ok:
		scene.flush_staged_setup()
		return scene
	_close(scene)
	return null


static func _close(scene: Node2D) -> void:
	scene.free()
	AudioCatalog.set_zone("")


static func _of(level: Level, script: Script) -> Array:
	return level.zone_objects.filter(func(o: LevelObject) -> bool: return o.get_script() == script)


static func _layout_image_by_id(level: Level) -> Dictionary:
	var out := {}
	var data: Variant = LevelDataCache.get_json(level.zone.layout_path())
	if typeof(data) != TYPE_DICTIONARY:
		return out
	for e: Dictionary in data.get("objects", []):
		out[int(e["id"])] = int(e.get("image", -1))
	return out


## F1: Active 63 (1979), Active 71 (1980) y Active 72 (1981) no crean sprite
## en Acto 2 (visible_at_start=false en layout/act2.json), conservan su
## colisión (in_collision=true), y las rampas Active 59 (1913) y Active 70 (1963)
## siguen visibles.
static func test_f1_mascaras_tobogan_ocultas() -> Variant:
	var s2 := _open(ACT_2, Vector2i(427, 240), true)
	if s2 == null:
		return "no abrió Acto 2"
	var lv: Level = s2.level
	var decor: LevelDecor = s2.decor as LevelDecor
	var bad: Array[String] = []
	var seen_kept := {}
	var data: Variant = LevelDataCache.get_json(lv.zone.layout_path())
	var mask_entries := 0
	if typeof(data) == TYPE_DICTIONARY:
		for e: Dictionary in data.get("decor", []):
			if e.get("image") == null:
				continue
			var img := int(e["image"])
			if img in HIDDEN_TUBE_IMAGES:
				mask_entries += 1
				if bool(e.get("visible_at_start", true)):
					bad.append("layout img=%d h=%d sin visible_at_start=false" % [img, int(e["object_handle"])])
				if not bool(e.get("in_collision", false)):
					bad.append("layout img=%d h=%d perdió in_collision=true" % [img, int(e["object_handle"])])
	else:
		bad.append("no se pudo leer layout de Acto 2")
	if mask_entries != HIDDEN_TUBE_EXPECTED_COUNT:
		bad.append("entradas de máscara en Acto 2=%d (esperado %d)" % [mask_entries, HIDDEN_TUBE_EXPECTED_COUNT])
	for layer_node: Node in decor.layer_nodes.values():
		for child: Node in layer_node.get_children():
			if not (child is Sprite2D and child.has_meta("image")):
				continue
			var img := int(child.get_meta("image"))
			var vis := (child as Sprite2D).visible
			if img in HIDDEN_TUBE_IMAGES:
				bad.append("imagen %d creó sprite en decorado de Acto 2" % img)
			elif img in KEPT_RAMP_IMAGES:
				seen_kept[img] = seen_kept.get(img, false) or vis
	_close(s2)
	for img: int in KEPT_RAMP_IMAGES:
		if not bool(seen_kept.get(img, false)):
			bad.append("rampa %d dejó de verse en Acto 2" % img)
	return true if bad.is_empty() else "; ".join(bad)


## F2 y F3: ni monkeypos (6563) ni arrowrightspawn / 2 (6547, 6542) aparecen en
## visible_parts() en ninguno de los dos actos; las máscaras de flecha sí.
static func test_f2_f3_marcas_sp_ocultas() -> Variant:
	var bad: Array[String] = []
	for path: String in [ACT_1, ACT_2]:
		var s := _open(path, Vector2i(427, 240), false)
		if s == null:
			return "no abrió %s" % path
		var lv: Level = s.level
		var imgs := _layout_image_by_id(lv)
		var monkeys := _of(lv, MONKEY)
		var arrows := _of(lv, ARROW)
		for mk: ZoneObject in monkeys:
			mk.loaded = true
			mk.near_view = true
			mk.step(lv)
			for pt: Dictionary in mk.visible_parts():
				if pt.has("id") and int(imgs.get(int(pt["id"]), -1)) in HIDDEN_MARKER_IMAGES:
					bad.append("%s mono expuso id=%d img=%d" % [path, int(pt["id"]), int(imgs[int(pt["id"])])])
			mk.mark_obj_gone(mk.spawn_x + C.OBJ_GONE_RANGE + 1024, 427)
			if mk.loaded:
				bad.append("%s mono no descargó lejos" % path)
			mk.mark_obj_gone(mk.spawn_x - 100, 427)
			if not mk.loaded:
				bad.append("%s mono no recargó cerca" % path)
		for ar: ZoneObject in arrows:
			ar.loaded = true
			ar.near_view = true
			var saw_mask := false
			for pt: Dictionary in ar.visible_parts():
				if not pt.has("id"):
					continue
				var pid := int(pt["id"])
				var img := int(imgs.get(pid, -1))
				if img in HIDDEN_MARKER_IMAGES:
					bad.append("%s flecha expuso id=%d img=%d" % [path, pid, img])
				if pid == ar.mask_id and bool(pt.get("shown", false)) and bool(pt.get("front", false)):
					saw_mask = true
			if ar.mask_id >= 0 and not saw_mask:
				bad.append("%s emisor id=%d perdió su máscara frontal" % [path, ar.id])
			ar.mark_obj_gone(ar.spawn_x + C.OBJ_GONE_RANGE + 1024, 427)
			if ar.loaded:
				bad.append("%s flecha no descargó lejos" % path)
			ar.mark_obj_gone(ar.spawn_x - 100, 427)
			if not ar.loaded:
				bad.append("%s flecha no recargó cerca" % path)
		_close(s)
	return true if bad.is_empty() else "; ".join(bad)


## F4: el mono ya está colocado y visible un tick antes de que su caja entre
## por el borde derecho de vistas de 320, 427 y 576 px (A486 near_view).
static func test_f4_mono_visible_antes_de_entrar() -> Variant:
	var bad: Array[String] = []
	for width: int in [320, 427, 576]:
		var s := _open(ACT_1, Vector2i(width, 240), false)
		if s == null:
			return "no abrió Acto 1 (%d)" % width
		var lv: Level = s.level
		var p: Player = lv.players[0]
		var mk: ZoneObject = _of(lv, MONKEY)[0]
		mk.reset_spawn()
		# Cámara justo a la izquierda de la caja máxima del mono (spawn_x - 60 - 13).
		var cam_x := mk.spawn_x - int(C.MONKEY_BODY_RADIUS) - C.MONKEY_BODY_W - width - 2
		p.set_pixel_position(cam_x + width / 2, mk.y)
		lv.camera.cam_x = cam_x
		lv.camera.cam_y = mk.y - 120
		mk.mark_obj_gone(cam_x, width)
		mk.step(lv)
		if not mk.loaded or not mk.near_view:
			bad.append("w=%d: cargado=%s near_view=%s antes de entrar" % [width, mk.loaded, mk.near_view])
		var body_parts := mk.visible_parts().filter(func(pt: Dictionary) -> bool:
			return str(pt["key"]).begins_with("mk_body_") and bool(pt.get("shown", false)))
		var arm_parts := mk.visible_parts().filter(func(pt: Dictionary) -> bool:
			return str(pt["key"]).begins_with("mk_arm_") and bool(pt.get("shown", false)))
		if body_parts.size() != 1 or arm_parts.size() != 6:
			bad.append("w=%d: body=%d arms=%d antes de entrar" % [width, body_parts.size(), arm_parts.size()])
		if not is_equal_approx(mk.stretch, C.MONKEY_STRETCH_MIN):
			bad.append("w=%d: stretch=%f debe seguir en mínimo lejos del jugador" % [width, mk.stretch])
		_close(s)
	return true if bad.is_empty() else "; ".join(bad)


## F4: el estirado sigue exigiendo +-90 x +-180 respecto al jugador.
static func test_f4_mono_estirado_sigue_en_90x180() -> Variant:
	var s := _open(ACT_1, Vector2i(576, 240), false)
	if s == null:
		return "no abrió Acto 1"
	var lv: Level = s.level
	var p: Player = lv.players[0]
	var mk: ZoneObject = _of(lv, MONKEY)[0]
	mk.reset_spawn()
	mk.loaded = true
	mk.near_view = true
	p.set_pixel_position(mk.x + C.MONKEY_STRETCH_RANGE_X + 20, mk.y)
	for _i in C.MONKEY_STRETCH_DELAY + 10:
		mk.step(lv)
	var err := ""
	if not is_equal_approx(mk.stretch, C.MONKEY_STRETCH_MIN):
		err = "estiró fuera de 90 px: %f" % mk.stretch
	p.set_pixel_position(mk.x + 10, mk.y)
	for _i in C.MONKEY_STRETCH_DELAY + 2:
		mk.step(lv)
	if err == "" and mk.stretch <= C.MONKEY_STRETCH_MIN:
		err = "no estiró dentro de 90x180 px: %f" % mk.stretch
	_close(s)
	return true if err == "" else err
