extends RefCounted
## Pruebas de A594: índice por x para anillos (NearIndex) y omisión de
## mark_obj_gone en objetos estáticos cuando no cambia el escalón de cámara ni
## view_width. Compara tick a tick contra una pasada completa de referencia en
## los seis actos.

const C = preload("res://engine/physics_constants.gd")

const ACTS := [
	["FF1", "res://levels/final_fall/act_1/final_fall_1.tscn"],
	["FF2", "res://levels/final_fall/act_2/final_fall_2.tscn"],
	["PP1", "res://levels/peak_panic/act_1/peak_panic_1.tscn"],
	["PP2", "res://levels/peak_panic/act_2/peak_panic_2.tscn"],
	["WW1", "res://levels/wood_works/act_1/wood_works_1.tscn"],
	["WW2", "res://levels/wood_works/act_2/wood_works_2.tscn"],
]

const TICKS_PER_ACT := 3000


class FixedInput extends InputSource:
	var state: InputState = InputState.new()
	func poll() -> InputState:
		return state


static func _make_input(rng: RandomNumberGenerator) -> InputState:
	var left := rng.randf() < 0.35
	var right := (not left) and rng.randf() < 0.75
	var down := rng.randf() < 0.1
	var jump_p := rng.randf() < 0.08
	var jump_h := jump_p or rng.randf() < 0.12
	return InputState.make(left, right, false, down, jump_p, jump_h)


static func _clear_standing_bits(lv: Level, p: Player) -> void:
	for list: Array in [lv.platforms, lv.zone_objects, lv.spiked_rams, lv.knux_rocks, lv.boss_platforms]:
		for o: LevelObject in list:
			o.set_standing(p, false)
			o.set_pushing(p, false)
	p.on_object = false
	p.standing_on = null
	p.pushing = false


static func _teleport(lv: Level, p: Player, tx: int, ty: int) -> void:
	_clear_standing_bits(lv, p)
	p.release_hang()
	p.set_pixel_position(tx, ty)
	p.xsp = 0
	p.ysp = 0
	lv.camera.reset_to_target()


static func _ref_lists(lv: Level) -> Array:
	return [lv.spikes, lv.spiked_rams, lv.knux_rocks, lv.monitors, lv.platforms, lv.zone_objects, lv.badniks]


static func _compare_state(label: String, tick_i: int, lv_opt: Level, lv_ref: Level, p_opt: Player, p_ref: Player) -> String:
	if p_opt.rings != p_ref.rings:
		return "%s t=%d: p.rings opt=%d ref=%d" % [label, tick_i, p_opt.rings, p_ref.rings]
	var rings_opt := lv_opt.rings
	var rings_ref := lv_ref.rings
	for i in rings_opt.size():
		if (rings_opt[i] as Ring).active != (rings_ref[i] as Ring).active:
			return "%s t=%d: ring[%d] active opt=%s ref=%s" % [
				label, tick_i, i,
				str((rings_opt[i] as Ring).active),
				str((rings_ref[i] as Ring).active),
			]
	var lists_opt := _ref_lists(lv_opt)
	var lists_ref := _ref_lists(lv_ref)
	for li in lists_opt.size():
		var a: Array = lists_opt[li]
		var b: Array = lists_ref[li]
		for oi in a.size():
			var oa: LevelObject = a[oi]
			var ob: LevelObject = b[oi]
			if oa.loaded != ob.loaded:
				return "%s t=%d: list=%d obj[%d] %s loaded opt=%s ref=%s" % [
					label, tick_i, li, oi, oa.object_name, str(oa.loaded), str(ob.loaded)
				]
			if oa.x != ob.x or oa.y != ob.y:
				return "%s t=%d: list=%d obj[%d] %s pos opt=(%d,%d) ref=(%d,%d)" % [
					label, tick_i, li, oi, oa.object_name, oa.x, oa.y, ob.x, ob.y
				]
			if oa is ZoneObject and (oa as ZoneObject).near_view != (ob as ZoneObject).near_view:
				return "%s t=%d: list=%d obj[%d] %s near_view opt=%s ref=%s" % [
					label, tick_i, li, oi, oa.object_name,
					str((oa as ZoneObject).near_view), str((ob as ZoneObject).near_view)
				]
	return ""


## Prueba unitaria de NearIndex: orden original preservado, duplicados y bordes
## exactos de TouchResponse.hits.
func test_near_index_orden_y_bordes() -> Variant:
	var idx := NearIndex.new()
	var items: Array = [
		Ring.create(0, "ring", 500, 100),
		Ring.create(1, "ring", 100, 100),
		Ring.create(2, "ring", 200, 100),
		Ring.create(3, "ring", 100, 120),
		Ring.create(4, "ring", 106, 100),
		Ring.create(5, "ring", 94, 100),
	]
	idx.build(items)
	if idx.size() != items.size():
		return "size=%d != %d" % [idx.size(), items.size()]
	var hits := idx.query(94, 106)
	var ids: Array[int] = []
	for r: Ring in hits:
		ids.append(r.id)
	if ids != [1, 3, 4, 5]:
		return "orden original incorrecto: %s" % str(ids)
	if not idx.query(600, 700).is_empty():
		return "rango vacío debería devolver []"
	# Borde exacto con Ring.touch_rings_indexed vs Ring.touch_rings
	var p := Player.new()
	p.character = CharacterFactory.create(C.CHARACTER_SONIC)
	p.set_pixel_position(100, 100)
	var box := TouchResponse.player_box(p)
	var left_edge := box.position.x - C.RING_TOUCH_OFFSET
	var right_edge := box.end.x + C.RING_TOUCH_OFFSET
	var edge_rings_a: Array = [
		Ring.create(10, "ring", left_edge - 1, 100),
		Ring.create(11, "ring", left_edge, 100),
		Ring.create(12, "ring", right_edge, 100),
		Ring.create(13, "ring", right_edge + 1, 100),
	]
	var edge_rings_b: Array = [
		Ring.create(10, "ring", left_edge - 1, 100),
		Ring.create(11, "ring", left_edge, 100),
		Ring.create(12, "ring", right_edge, 100),
		Ring.create(13, "ring", right_edge + 1, 100),
	]
	var idx_edge := NearIndex.new()
	idx_edge.build(edge_rings_a)
	var got_a := Ring.touch_rings_indexed(p, idx_edge)
	var got_b := Ring.touch_rings(p, edge_rings_b)
	if got_a != got_b:
		return "borde exacto distinto: indexed=%d ref=%d" % [got_a, got_b]
	for i in edge_rings_a.size():
		if (edge_rings_a[i] as Ring).active != (edge_rings_b[i] as Ring).active:
			return "anillo de borde[%d] active distinto" % i
	return true


class StaticDummy extends ZoneObject:
	func gone_is_static() -> bool:
		return true


class MovingRangeDummy extends ZoneObject:
	var step_dx := 0

	func step(_level: Node) -> void:
		x += step_dx

	func draw_range_x() -> Vector2i:
		return Vector2i(x, x)


## Cambia view_width sin cambiar el escalón de cámara (cam_x fijo): los objetos
## estáticos de ZoneObject tienen que refrescar loaded y near_view.
func test_view_width_refresh() -> Variant:
	var lv := Level.new()
	lv.loaded = true
	lv.has_layout = true
	lv.collision_map = LevelCollisionMap.new()
	lv.collision_map.width_px = 4096
	lv.collision_map.height_px = 512
	lv.camera = PixelCamera.new()
	lv.camera.screen_size_override = Vector2i(320, 240)
	var p := Player.new()
	p.character = CharacterFactory.create(C.CHARACTER_SONIC)
	p.driven_by_level = true
	p.collision_map = lv.collision_map
	p.input_source = InputSource.new()
	lv.players = [p]
	lv.camera.set_target(p)
	lv.camera.cam_x = 0
	var z := StaticDummy.new()
	z.id = 1
	z.object_name = "test_static"
	z.spawn_x = 0x300
	z.spawn_y = 100
	z.x = z.spawn_x
	z.y = z.spawn_y
	lv.zone_objects = [z]
	lv._gone_dirty = true
	lv.tick()
	var loaded_narrow := z.loaded
	var near_narrow := z.near_view
	# Ampliar la vista sin mover cam_x: 0x300 pasa a estar en rango.
	lv.camera.screen_size_override = Vector2i(640, 240)
	lv.tick()
	var loaded_wide := z.loaded
	var near_wide := z.near_view
	lv.camera.free()
	lv.free()
	p.free()
	if loaded_narrow or near_narrow:
		return "esperado fuera de rango con 320px: loaded=%s near=%s" % [str(loaded_narrow), str(near_narrow)]
	if not loaded_wide or not near_wide:
		return "no refrescó al cambiar view_width a 640px: loaded=%s near=%s" % [str(loaded_wide), str(near_wide)]
	return true


## Un ZoneObject cuyo draw_range_x() se mueve y que NO declara gone_is_static()
## se revisa en cada tick por defecto: near_view sigue a la referencia con la
## cámara quieta.
func test_dynamic_draw_range_default() -> Variant:
	var lv := Level.new()
	lv.loaded = true
	lv.has_layout = true
	lv.collision_map = LevelCollisionMap.new()
	lv.collision_map.width_px = 4096
	lv.collision_map.height_px = 512
	lv.camera = PixelCamera.new()
	lv.camera.screen_size_override = Vector2i(320, 240)
	var p := Player.new()
	p.character = CharacterFactory.create(C.CHARACTER_SONIC)
	p.driven_by_level = true
	p.collision_map = lv.collision_map
	p.input_source = InputSource.new()
	lv.players = [p]
	lv.camera.set_target(p)
	lv.camera.cam_x = 0
	var z := MovingRangeDummy.new()
	z.id = 1
	z.object_name = "test_moving"
	z.spawn_x = 0x100
	z.spawn_y = 100
	z.x = 0x100
	z.y = 100
	z.step_dx = 32
	var ref := MovingRangeDummy.new()
	ref.id = 1
	ref.object_name = "test_moving_ref"
	ref.spawn_x = 0x100
	ref.spawn_y = 100
	ref.x = 0x100
	ref.y = 100
	ref.step_dx = 32
	lv.zone_objects = [z]
	lv._gone_dirty = true
	var err := ""
	var saw_true := false
	var saw_false := false
	for t in 30:
		lv.tick()
		ref.step(lv)
		ref.mark_obj_gone(lv.camera.cam_x, lv.camera.screen_size().x)
		if z.near_view:
			saw_true = true
		else:
			saw_false = true
		if z.near_view != ref.near_view:
			err = "t=%d x=%d: near_view=%s ref=%s" % [t, z.x, str(z.near_view), str(ref.near_view)]
			break
	lv.camera.free()
	lv.free()
	p.free()
	if err != "":
		return err
	if not saw_true or not saw_false:
		return "la prueba no cruzó el borde: saw_true=%s saw_false=%s" % [str(saw_true), str(saw_false)]
	return true


## Los seis actos, 3000 ticks cada uno: entrada al azar, teletransportes
## adelante/atrás, cambio de view_width y reaparición. Compara tick a tick
## contra referencia (pasada completa forzada con _gone_dirty = true cada tick
## y verificación de Ring.touch_rings).
func test_seis_actos_3000_ticks() -> Variant:
	var err := ""
	for entry in ACTS:
		var label: String = entry[0]
		var path: String = entry[1]
		var packed: PackedScene = load(path)
		var sc_opt: Node2D = packed.instantiate()
		var sc_ref: Node2D = packed.instantiate()
		sc_opt.with_audio = false
		sc_ref.with_audio = false
		var inp_opt := FixedInput.new()
		var inp_ref := FixedInput.new()
		sc_opt.setup(Vector2i(427, 240), false, inp_opt)
		sc_ref.setup(Vector2i(427, 240), false, inp_ref)
		var lv_opt: Level = sc_opt.level
		var lv_ref: Level = sc_ref.level
		var p_opt: Player = sc_opt.player
		var p_ref: Player = sc_ref.player
		lv_opt.rng_seed = 12345
		lv_ref.rng_seed = 12345
		var rng := RandomNumberGenerator.new()
		rng.seed = 9000 + label.hash()
		var map_w := lv_opt.collision_map.width_px
		var map_h := lv_opt.collision_map.height_px
		for t in TICKS_PER_ACT:
			var st := _make_input(rng)
			inp_opt.state = st
			inp_ref.state = st
			# Saltos por todo el mapa (también hacia atrás).
			if t == 400 or t == 900 or t == 1400 or t == 1900 or t == 2400:
				var tx := rng.randi_range(64, maxi(map_w - 64, 65))
				var ty := rng.randi_range(64, maxi(map_h - 128, 65))
				_teleport(lv_opt, p_opt, tx, ty)
				_teleport(lv_ref, p_ref, tx, ty)
			# Cambio de view_width sin cambiar el escalón de cámara.
			if t == 1000:
				lv_opt.camera.screen_size_override = Vector2i(320, 240)
				lv_ref.camera.screen_size_override = Vector2i(320, 240)
			elif t == 1200:
				lv_opt.camera.screen_size_override = Vector2i(640, 240)
				lv_ref.camera.screen_size_override = Vector2i(640, 240)
			elif t == 1600:
				lv_opt.camera.screen_size_override = Vector2i(427, 240)
				lv_ref.camera.screen_size_override = Vector2i(427, 240)
			# Reaparición.
			if t == 2100:
				lv_opt._respawn(p_opt)
				lv_ref._respawn(p_ref)
			# Referencia: fuerza pasada completa de mark_obj_gone y compara
			# también Ring.touch_rings lineal contra el índice.
			lv_ref._gone_dirty = true
			lv_opt.tick()
			lv_ref.tick()
			var diff := _compare_state(label, t, lv_opt, lv_ref, p_opt, p_ref)
			if diff != "":
				err = diff
				break
		sc_opt.free()
		sc_ref.free()
		if err != "":
			break
	AudioCatalog.set_zone("")
	return true if err == "" else err
