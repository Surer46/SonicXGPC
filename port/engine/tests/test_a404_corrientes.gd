extends RefCounted
## A404: Peak Panic: las cuatro corrientes ascendentes bajo el mapa, burbujas
## dibujadas por handle, trozos de hielo al romperse el bloque y transparencia
## del soplo según la edad.

const C := preload("res://engine/physics_constants.gd")
const PEAK_PANIC := preload("res://levels/peak_panic/common/peak_panic_rules.gd")
const FINAL_FALL := preload("res://levels/final_fall/common/final_fall_rules.gd")
const BG := preload("res://levels/peak_panic/common/peak_panic_background.gd")
const CURRENTS := preload("res://levels/peak_panic/act_2/objects/water_currents.gd")
const ICER := preload("res://levels/peak_panic/common/objects/icer.gd")
const EFFECTS := preload("res://engine/presentation/level/level_effects.gd")
const WATER := "res://assets/water/water.json"
const NEW_UPDRAFT_IDS: Array[int] = [797, 799, 800, 801]
const ICE_CHUNK_HANDLES: Array[int] = [1513, 1455, 1484, 1522]


func _pp_level(act: int) -> Level:
	var level := Level.new()
	var rules := PEAK_PANIC.new(act)
	level.zone = rules
	var frame := BG.FRAME_ACT_1 if act == 1 else BG.FRAME_ACT_2
	level.load_level(rules.collision_path(), WATER, frame, rules.start_position, rules.layout_path())
	return level


func _place(p: Player, x: int, y: int) -> void:
	p.set_pixel_position(x, y)
	p.grounded = false
	p.on_object = false
	p.standing_on = null
	p.jumping = false
	p.xsp = 0
	p.gsp = 0
	p.ysp = 0


func _done(level: Level, bad: Array, view: LevelObjectsView = null) -> Variant:
	var msg := str(bad)
	if view != null:
		view.free()
	level.free()
	return true if bad.is_empty() else msg


func test_siete_corrientes_ascendentes_y_empuje_en_una_nueva() -> Variant:
	var level := _pp_level(2)
	var p := level.add_start_player(ReplayInput.new())
	var bad: Array = []
	var updrafts: Array = level.zone_objects.filter(func(o: ZoneObject) -> bool:
		return o.get_script() == CURRENTS and o.object_name == CURRENTS.UPDRAFT)
	if updrafts.size() != 7:
		bad.append("ascendentes: %d y no 7" % updrafts.size())
	var by_id := {}
	for o: ZoneObject in updrafts:
		by_id[o.id] = o
	for nid: int in NEW_UPDRAFT_IDS:
		if not by_id.has(nid):
			bad.append("falta corriente %d" % nid)
	if by_id.has(797):
		var c797: ZoneObject = by_id[797]
		var inside_y := level.collision_map.height_px - 200
		_place(p, c797.x, inside_y)
		c797.step(level)
		if p.ysp != -C.PP_UPDRAFT_ACCEL:
			bad.append("corriente 797 no empuja dentro del mapa: ysp=%d" % p.ysp)
	return _done(level, bad)


func test_corriente_dibuja_burbujas() -> Variant:
	var level := _pp_level(2)
	level.water_level = null
	var p := level.add_start_player(ReplayInput.new())
	var view := LevelObjectsView.new()
	view.culling = false
	view.setup(level)
	var bad: Array = []
	var currents: Array = level.zone_objects.filter(func(o: ZoneObject) -> bool:
		return o.get_script() == CURRENTS)
	var owner: ZoneObject = currents[0]
	var up: ZoneObject = null
	var side: ZoneObject = null
	for o: ZoneObject in currents:
		if up == null and o.object_name == CURRENTS.UPDRAFT:
			up = o
		elif side == null and o.object_name == CURRENTS.SIDE:
			side = o
	_place(p, up.x, up.y - 200)
	level.camera.cam_x = up.x - 200
	level.camera.cam_y = up.y - 600
	up.step(level)
	owner.step(level)
	view.tick()
	var sp_up := view.sprite_of("pp_bubble_%d_0" % CURRENTS.BUBBLE_UP_HANDLE)
	if sp_up == null or not sp_up.visible or sp_up.texture == null:
		bad.append("no se dibuja burbuja ascendente")
	_place(p, side.x + 100, side.y)
	level.camera.cam_x = side.x - 100
	level.camera.cam_y = side.y - 100
	side.step(level)
	owner.step(level)
	view.tick()
	var sp_side := view.sprite_of("pp_bubble_%d_0" % CURRENTS.BUBBLE_SIDE_HANDLE)
	if sp_side == null or not sp_side.visible or sp_side.texture == null:
		bad.append("no se dibuja burbuja lateral")
	return _done(level, bad, view)


func test_hielo_roto_dibuja_cuatro_trozos() -> Variant:
	var level := _pp_level(1)
	var p := level.add_start_player(ReplayInput.new())
	var view := LevelObjectsView.new()
	view.culling = false
	view.setup(level)
	var bad: Array = []
	var emitter: ICER.Emitter = null
	var block: ICER.Block = null
	for o: ZoneObject in level.zone_objects:
		if emitter == null and o is ICER.Emitter:
			emitter = o
		elif block == null and o is ICER.Block:
			block = o
	var puff := ICER.Puff.new()
	puff.x_sub = p.pixel_x() << C.SUBPIXEL_SHIFT
	puff.y_sub = p.pixel_y() << C.SUBPIXEL_SHIFT
	emitter.slots[0] = puff
	block.step(level)
	emitter.slots[0] = null
	for i in C.ICE_FREEZE_TICKS:
		block.step(level)
	view.tick()
	for h: int in ICE_CHUNK_HANDLES:
		var list: Array = view.effects.of_handle(h)
		if list.size() != 1 or not list[0].sprite.visible or list[0].sprite.texture == null:
			bad.append("trozo %d no se dibuja (%d)" % [h, list.size()])
	for i in 4:
		view.tick()
	for h: int in ICE_CHUNK_HANDLES:
		var list: Array = view.effects.of_handle(h)
		if list.size() != 1 or not list[0].sprite.visible:
			bad.append("trozo %d no sigue vivo tras 4 ticks (%d)" % [h, list.size()])
	for i in EFFECTS.DEBRIS_MAX_LIFE + 2:
		view.tick()
		var all_gone := true
		for h: int in ICE_CHUNK_HANDLES:
			if not view.effects.of_handle(h).is_empty():
				all_gone = false
				break
		if all_gone:
			break
	for h: int in ICE_CHUNK_HANDLES:
		if not view.effects.of_handle(h).is_empty():
			bad.append("trozo %d no se libera" % h)
	return _done(level, bad, view)


func test_soplo_viejo_mas_transparente_que_el_nuevo() -> Variant:
	var level := _pp_level(1)
	var view := LevelObjectsView.new()
	view.culling = false
	view.setup(level)
	var bad: Array = []
	var emitter: ICER.Emitter = null
	for o: ZoneObject in level.zone_objects:
		if o is ICER.Emitter and (o as ICER.Emitter).blows_up:
			emitter = o
			break
	var fresh := ICER.Puff.new()
	fresh.x_sub = emitter.x << C.SUBPIXEL_SHIFT
	fresh.y_sub = emitter.y << C.SUBPIXEL_SHIFT
	fresh.age = 0
	var old := ICER.Puff.new()
	old.x_sub = emitter.x << C.SUBPIXEL_SHIFT
	old.y_sub = (emitter.y - 16) << C.SUBPIXEL_SHIFT
	old.age = 96
	emitter.slots[0] = fresh
	emitter.slots[1] = old
	view.tick()
	var sp_fresh := view.sprite_of("ice_blast_up_%d_0" % emitter.get_instance_id())
	var sp_old := view.sprite_of("ice_blast_up_%d_1" % emitter.get_instance_id())
	if sp_fresh == null or sp_old == null or not sp_fresh.visible or not sp_old.visible:
		bad.append("soplos no visibles")
	elif not is_equal_approx(sp_fresh.modulate.a, 1.0) \
			or not is_equal_approx(sp_old.modulate.a, 0.25) \
			or not (sp_old.modulate.a < sp_fresh.modulate.a):
		bad.append("alfa nuevo=%.3f viejo=%.3f" % [sp_fresh.modulate.a, sp_old.modulate.a])
	return _done(level, bad, view)


func test_final_fall_descarta_lo_mismo() -> Variant:
	var bad: Array = []
	for act: int in [1, 2]:
		var rules := FINAL_FALL.create(act)
		if not rules.keep_outside_map.is_empty():
			bad.append("FF%d keep_outside_map no vacío" % act)
		var base := ObjectLoader.load_layout(rules.layout_path(), C.CHARACTER_SONIC, rules.trigger_types)
		var with_rules := ObjectLoader.load_layout(rules.layout_path(), C.CHARACTER_SONIC,
			rules.trigger_types, rules.keep_outside_map)
		if not base.ok or not with_rules.ok:
			bad.append("FF%d no cargó" % act)
		elif with_rules.discarded != base.discarded \
				or with_rules.discarded_by_kind != base.discarded_by_kind:
			bad.append("FF%d descartes distintos: %s vs %s" % [act,
				with_rules.discarded_by_kind, base.discarded_by_kind])
	return true if bad.is_empty() else str(bad)
