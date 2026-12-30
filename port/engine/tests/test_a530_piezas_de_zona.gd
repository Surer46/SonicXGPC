extends RefCounted
## A530: culling vertical, reutilización de sprites y paridad de dibujo de las
## piezas de zona (ZonePiecesView / collapsing_bridge / snowfall).

const VIEW_SIZE := Vector2i(428, 240)
const BRIDGE := preload("res://levels/peak_panic/common/objects/collapsing_bridge.gd")
const EFFECTS := preload("res://engine/presentation/level/level_effects.gd")
const ACTS := [
	"res://levels/peak_panic/act_1/peak_panic_1.tscn",
	"res://levels/peak_panic/act_2/peak_panic_2.tscn",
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


static func _first_bridge(lv: Level) -> ZoneObject:
	for o: ZoneObject in lv.zone_objects:
		if o.get_script() == BRIDGE:
			return o
	return null


func test_puente_fuera_de_vista_vertical_sin_sprites_y_al_bajar_aparece() -> Variant:
	var scene := _open(ACTS[1])
	if scene == null:
		return "no carga %s" % ACTS[1]
	var lv: Level = scene.level
	var view: LevelObjectsView = scene.objects_view
	var p: Player = scene.player
	var br := _first_bridge(lv)
	if br == null:
		_close(scene)
		return "sin collapsing_bridge en peak_panic_2"

	p.invincible = true
	var tl: Vector2i = br.top_left()
	# Misma X que el puente (near_view en horizontal), pero muy por encima en vertical.
	p.set_pixel_position(tl.x + 64, tl.y - 600)
	lv.camera.reset_to_target()
	lv.tick()
	view.tick()
	var sprites_before := view.sprite_count

	br.collapse(lv)
	br.step(lv)
	br.step(lv)
	view.tick()
	var errors: Array[String] = []
	if br.debris.size() != 8:
		errors.append("debris=%d (esp 8)" % br.debris.size())
	if view.sprite_count != sprites_before:
		errors.append("creó sprites fuera de vista: %d -> %d" % [sprites_before, view.sprite_count])
	var base_key := br.get_instance_id()
	for i in 8:
		var sp := view.sprite_of("%d_d%d" % [base_key, i])
		if sp != null and sp.visible:
			errors.append("pedazo %d visible fuera de vista" % i)
	var base_sp := view.sprite_of(base_key)
	if base_sp != null and base_sp.visible:
		errors.append("puente base visible tras romperse")

	# Al bajar la cámara, los pedazos aparecen donde indica la simulación.
	var target_y := int(br.debris[0]["y"])
	p.set_pixel_position(tl.x + 64, target_y)
	lv.camera.reset_to_target()
	lv.tick()
	view.tick()
	var shown := 0
	for piece: Dictionary in br.debris:
		var key := "%d_d%d" % [base_key, int(piece["idx"])]
		var sp := view.sprite_of(key)
		if sp == null or not sp.visible:
			errors.append("al bajar falta sprite %s" % key)
			continue
		var want := Vector2(int(piece["x"]), int(piece["y"]))
		if sp.position != want:
			errors.append("pedazo %s pos=%s esp=%s" % [key, sp.position, want])
		shown += 1
	if shown == 0:
		errors.append("ningún pedazo visible al bajar")

	_close(scene)
	return true if errors.is_empty() else "; ".join(errors)


func test_derrumbar_dos_veces_reutiliza_sprites() -> Variant:
	var scene := _open(ACTS[0])
	if scene == null:
		return "no carga %s" % ACTS[0]
	var lv: Level = scene.level
	var view: LevelObjectsView = scene.objects_view
	var p: Player = scene.player
	var br := _first_bridge(lv)
	if br == null:
		_close(scene)
		return "sin collapsing_bridge en peak_panic_1"

	p.invincible = true
	var tl: Vector2i = br.top_left()
	p.set_pixel_position(tl.x + 64, tl.y)
	lv.camera.reset_to_target()
	lv.tick()
	view.tick()

	br.collapse(lv)
	view.tick()
	var count_first := view.sprite_count
	var base_key := br.get_instance_id()
	var errors: Array[String] = []
	for i in 8:
		var sp := view.sprite_of("%d_d%d" % [base_key, i])
		if sp == null or not sp.visible:
			errors.append("1er derrumbe: falta pedazo %d" % i)

	for _t in 360:
		br.step(lv)
		if br.debris.is_empty():
			break
	view.tick()
	for i in 8:
		if view.sprite_of("%d_d%d" % [base_key, i]) != null:
			errors.append("tras caer sigue registrado pedazo %d" % i)
	if view._zone_pieces._pool.size() < 8:
		errors.append("pool=%d (esp >= 8)" % view._zone_pieces._pool.size())

	br.reset_spawn()
	p.set_pixel_position(tl.x + 64, tl.y)
	lv.camera.reset_to_target()
	lv.tick()
	view.tick()
	br.collapse(lv)
	view.tick()
	if view.sprite_count != count_first:
		errors.append("2do derrumbe creó sprites: %d -> %d" % [count_first, view.sprite_count])
	for i in 8:
		var sp := view.sprite_of("%d_d%d" % [base_key, i])
		if sp == null or not sp.visible:
			errors.append("2do derrumbe: falta pedazo %d" % i)

	_close(scene)
	return true if errors.is_empty() else "; ".join(errors)


func test_vista_completa_igual_en_peak_panic_y_wood_works() -> Variant:
	var errors: Array[String] = []
	for path: String in ACTS:
		var scene := _open(path)
		if scene == null:
			errors.append("no carga %s" % path.get_file())
			continue
		var lv: Level = scene.level
		var view: LevelObjectsView = scene.objects_view
		var p: Player = scene.player
		p.invincible = true
		view.culling = false
		# Posicionar cerca del primer ZoneObject con piezas para comprobar las 4 escenas.
		var target: ZoneObject = null
		for o: ZoneObject in lv.zone_objects:
			var prev_l := o.loaded
			var prev_n := o.near_view
			o.loaded = true
			o.near_view = true
			var has_parts := not o.visible_parts().is_empty()
			o.loaded = prev_l
			o.near_view = prev_n
			if has_parts and o.spawn_x > 0:
				target = o
				break
		if target != null:
			p.set_pixel_position(target.spawn_x, target.spawn_y)
			lv.camera.reset_to_target()
		for _t in 15:
			lv.tick()
		view.tick()

		var checked := 0
		for o: ZoneObject in lv.zone_objects:
			if not o.loaded or not o.near_view:
				continue
			for part: Dictionary in o.visible_parts():
				var show: bool = part["shown"] if part.has("shown") else true
				if not show:
					continue
				var key: Variant = part["key"]
				var sp := view.sprite_of(key)
				if sp == null:
					continue
				checked += 1
				var want_pos := Vector2(int(part["x"]), int(part["y"]))
				if sp.position != want_pos:
					errors.append("%s %s pos=%s esp=%s" % [path.get_file(), str(key), sp.position, want_pos])
				if not sp.visible:
					errors.append("%s %s oculto con vista completa" % [path.get_file(), str(key)])
				if sp.texture == null:
					errors.append("%s %s sin textura" % [path.get_file(), str(key)])
				var want_rot := -deg_to_rad(float(part["angle"])) if part.has("angle") else 0.0
				if not is_equal_approx(sp.rotation, want_rot):
					errors.append("%s %s rot=%.3f esp=%.3f" % [path.get_file(), str(key), sp.rotation, want_rot])
				var want_sy := float(part["scale_y"]) if part.has("scale_y") else 1.0
				if not is_equal_approx(sp.scale.y, want_sy):
					errors.append("%s %s scale_y=%.3f esp=%.3f" % [path.get_file(), str(key), sp.scale.y, want_sy])
				var handle := -1
				if part.has("handle"):
					handle = int(part["handle"])
				elif part.has("id"):
					var le: Variant = view._layout.get(int(part["id"]))
					if le != null:
						handle = int((le as Dictionary)["object_handle"])
				if handle >= 0:
					var want_a := clampf(float(part["alpha"]), 0.0, 1.0) if part.has("alpha") \
						else BlendTable.alpha_for(handle)
					if not is_equal_approx(sp.modulate.a, want_a):
						errors.append("%s %s alpha=%.3f esp=%.3f" % [path.get_file(), str(key), sp.modulate.a, want_a])
				if errors.size() >= 12:
					break
			if errors.size() >= 12:
				break
		if checked == 0:
			errors.append("%s sin piezas comprobadas" % path.get_file())
		_close(scene)
	return true if errors.is_empty() else "; ".join(errors)


func test_efecto_fuera_de_vista_no_queda_visible() -> Variant:
	var scene := _open(ACTS[1])
	if scene == null:
		return "no carga %s" % ACTS[1]
	var lv: Level = scene.level
	var view: LevelObjectsView = scene.objects_view
	var effects: EFFECTS = view.effects
	var errors: Array[String] = []

	var cam := lv.camera
	var near_rect := Rect2i(
		Vector2i(cam.cam_x, cam.view_y()),
		cam.screen_size()
	).grow(LevelObjectsView.CULL_MARGIN)

	# 1. Un efecto reflejado que nace fuera de la vista debe quedar invisible tras _cull.
	var far_x := near_rect.end.x + 28000
	var far_y := near_rect.end.y + 28000
	var far_fx: Variant = effects._mirror("a530_far", EFFECTS.HANDLE_EXPLOSION, 0, far_x, far_y, EFFECTS.ANIM_EXPLOSION)
	if far_fx == null:
		_close(scene)
		return "no pudo crear efecto reflejado de prueba"
	if far_fx.sprite.visible:
		errors.append("efecto reflejado nació con sprite.visible=true")
	effects._cull(far_fx, near_rect, true)
	if far_fx.sprite.visible:
		errors.append("efecto reflejado fuera de vista quedó visible tras _cull")
	effects._drop_mirrors()

	# 2. En la escena real tras avanzar ticks, ningún efecto fuera de near_rect queda visible.
	lv.tick()
	view.tick()
	near_rect = Rect2i(
		Vector2i(cam.cam_x, cam.view_y()),
		cam.screen_size()
	).grow(LevelObjectsView.CULL_MARGIN)
	for fx in effects.get_alive():
		if not fx.sprite.visible:
			continue
		var size: Vector2 = fx.sprite.texture.get_size() if fx.sprite.texture != null else Vector2.ZERO
		var reach := int(maxf(size.x, size.y))
		if fx.sprite.rotation != 0.0:
			reach *= 2
		var pos := Vector2i(fx.sprite.position)
		var inside := pos.x >= near_rect.position.x - reach and pos.x < near_rect.end.x + reach \
			and pos.y >= near_rect.position.y - reach and pos.y < near_rect.end.y + reach
		if not inside:
			errors.append("efecto handle=%d visible fuera de vista en %s" % [fx.handle, pos])

	_close(scene)
	return true if errors.is_empty() else "; ".join(errors)
