extends RefCounted
## A475: los objetos de zona descargados y los soplos muertos de icer no gastan
## dibujo ni rompen el orden de sprites dentro de una capa.

const PEAK_PANIC := preload("res://levels/peak_panic/common/peak_panic_rules.gd")
const ICER := preload("res://levels/peak_panic/common/objects/icer.gd")
const BG := preload("res://levels/peak_panic/common/peak_panic_background.gd")
const VIEW := preload("res://engine/presentation/level/level_objects_view.gd")
const WATER := "res://assets/water/water.json"


class SpyZoneObject:
	extends ZoneObject
	var calls := 0

	func visible_parts() -> Array:
		calls += 1
		return super.visible_parts()


class StickyZoneObject:
	extends ZoneObject
	var calls := 0

	func mark_obj_gone(_camera_x: int, _view_width := C.OBJ_GONE_BASE_WIDTH) -> void:
		pass

	func visible_parts() -> Array:
		calls += 1
		return super.visible_parts()


func _level() -> Level:
	var level := Level.new()
	var rules := PEAK_PANIC.new(1)
	level.zone = rules
	level.load_level(rules.collision_path(), WATER, BG.FRAME_ACT_1, rules.start_position, rules.layout_path())
	return level


func _emitters(level: Level) -> Array:
	return level.zone_objects.filter(func(o: ZoneObject) -> bool: return o is ICER.Emitter)


func _puff_parts(e: ICER.Emitter) -> int:
	var n := 0
	for part: Dictionary in e.visible_parts():
		var p := str(part.get("part", ""))
		if p == ICER.PART_UP or p == ICER.PART_DOWN:
			n += 1
	return n


func _visible_icer_sprites(view: LevelObjectsView, e: ICER.Emitter) -> int:
	var n := 0
	var base := view.sprite_of(e.get_instance_id())
	if base != null and base.visible:
		n += 1
	var oid := e.get_instance_id()
	for part: String in [ICER.PART_UP, ICER.PART_DOWN]:
		for i in PhysicsConstants.ICER_PUFF_SLOTS:
			var sp := view.sprite_of("%s_%d_%d" % [part, oid, i])
			if sp != null and sp.visible:
				n += 1
	return n


## Lejos de todo emisor, los icer no aportan piezas de soplo; al acercarse sí;
## al alejarse no queda ningún sprite visible del emisor ni de sus soplos.
func test_icer_soplos_lejos_cerca_y_al_irse() -> Variant:
	var level := _level()
	var p := level.add_start_player(ReplayInput.new())
	var view: LevelObjectsView = VIEW.new()
	view.setup(level)
	var emitters := _emitters(level)
	var target: ICER.Emitter = emitters[0]
	var bad: Array = []

	# Lejos de todos los emisores: ningún emisor cargado ni con piezas de soplo.
	p.set_pixel_position(0, target.y)
	level.camera.reset_to_target()
	for i in 30:
		level.tick()
		view.tick()
	var far_puffs := 0
	for e: ICER.Emitter in emitters:
		if not e.loaded:
			far_puffs += _puff_parts(e)
	if far_puffs != 0:
		bad.append("lejos aporta %d piezas de soplo" % far_puffs)

	# Al acercarse al emisor, sopla y aporta piezas visibles.
	p.set_pixel_position(target.x, target.y)
	level.camera.reset_to_target()
	var saw_puffs := 0
	var saw_vis := 0
	for i in 40:
		level.tick()
		view.tick()
		saw_puffs = maxi(saw_puffs, _puff_parts(target))
		saw_vis = maxi(saw_vis, _visible_icer_sprites(view, target))
	if saw_puffs == 0 or saw_vis < 2:
		bad.append("cerca: piezas=%d sprites_visibles=%d" % [saw_puffs, saw_vis])

	# Al alejarse, se descarga y no queda ningún sprite visible.
	p.set_pixel_position(target.x + 3000, target.y)
	level.camera.reset_to_target()
	level.tick()
	view.tick()
	var left_vis := _visible_icer_sprites(view, target)
	if target.loaded or left_vis != 0:
		bad.append("al irse: loaded=%s visibles=%d" % [target.loaded, left_vis])

	var msg := str(bad)
	view.free()
	level.free()
	return true if bad.is_empty() else msg


## Un soplo muerto aparece una sola vez con shown=false y deja de emitirse.
func test_icer_soplo_muerto_se_oculta_una_vez() -> Variant:
	var level := _level()
	var e: ICER.Emitter = _emitters(level)[0]
	var bad: Array = []
	# La primera vez salen todos, ocultos, para fijar su orden; después, ninguno.
	var first := _puff_parts(e)
	if first != PhysicsConstants.ICER_PUFF_SLOTS:
		bad.append("primera=%d" % first)
	var idle := _puff_parts(e)
	if idle != 0:
		bad.append("inicial=%d" % idle)
	var part := ICER.PART_UP if e.blows_up else ICER.PART_DOWN
	var puff := ICER.Puff.new()
	puff.x_sub = e.x << PhysicsConstants.SUBPIXEL_SHIFT
	puff.y_sub = e.y << PhysicsConstants.SUBPIXEL_SHIFT
	e.slots[0] = puff
	var alive := e.visible_parts().filter(func(d: Dictionary) -> bool: return d.get("part", "") == part)
	if alive.size() != 1 or not bool(alive[0]["shown"]):
		bad.append("vivo=%s" % [alive])
	e.slots[0] = null
	var dying := e.visible_parts().filter(func(d: Dictionary) -> bool: return d.get("part", "") == part)
	if dying.size() != 1 or bool(dying[0]["shown"]):
		bad.append("al morir=%s" % [dying])
	var after := e.visible_parts().filter(func(d: Dictionary) -> bool: return d.get("part", "") == part)
	if not after.is_empty():
		bad.append("tras morir=%s" % [after])
	var msg := str(bad)
	level.free()
	return true if bad.is_empty() else msg


## Un objeto de zona descargado cuyas piezas ya están ocultas no vuelve a pedir
## visible_parts() hasta cargarse de nuevo; uno que nunca se descarga sí.
func test_objeto_descargado_no_pide_visible_parts() -> Variant:
	var level := _level()
	var sample: ZoneObject = _emitters(level)[0]
	var spy := SpyZoneObject.new()
	spy.id = sample.id
	spy.x = sample.x
	spy.y = sample.y
	spy.spawn_x = sample.spawn_x
	spy.spawn_y = sample.spawn_y
	var sticky := StickyZoneObject.new()
	sticky.id = sample.id
	sticky.x = sample.x
	sticky.y = sample.y
	sticky.spawn_x = sample.spawn_x
	sticky.spawn_y = sample.spawn_y
	level.zone_objects.append(spy)
	level.zone_objects.append(sticky)

	var view: LevelObjectsView = VIEW.new()
	view.setup(level)
	var bad: Array = []

	spy.loaded = false
	view.tick()
	var calls_when_unloaded := spy.calls
	var sticky_before := sticky.calls
	for i in 10:
		view.tick()
	if spy.calls != calls_when_unloaded:
		bad.append("descargado llamó %d veces extra" % (spy.calls - calls_when_unloaded))
	if sticky.calls != sticky_before + 10:
		bad.append("sin descarga llamó %d y no 10" % (sticky.calls - sticky_before))
	var sp := view.sprite_of(spy.get_instance_id())
	if sp == null or sp.visible:
		bad.append("sprite descargado visible=%s" % [sp != null and sp.visible])

	spy.loaded = true
	view.tick()
	if spy.calls != calls_when_unloaded + 1:
		bad.append("al recargar llamó %d veces" % (spy.calls - calls_when_unloaded))

	var msg := str(bad)
	view.free()
	level.free()
	return true if bad.is_empty() else msg


## El orden entre sprites de la misma capa no cambia tras descargarse y volver.
func test_orden_en_capa_igual_tras_salir_y_volver() -> Variant:
	var level := _level()
	var p := level.add_start_player(ReplayInput.new())
	var view: LevelObjectsView = VIEW.new()
	view.culling = false
	view.setup(level)
	var target: ICER.Emitter = _emitters(level)[0]
	var sp := view.sprite_of(target.get_instance_id())
	if sp == null:
		view.free()
		level.free()
		return "emisor sin sprite tras setup"

	var z := sp.z_index
	var before_order := _same_layer_order(view, z)
	var before_idx := sp.get_index()

	# Alejarse para descargar y ocultar, luego volver para recargar.
	p.set_pixel_position(target.x + 3000, target.y)
	level.camera.reset_to_target()
	level.tick()
	view.tick()
	var sp_gone := view.sprite_of(target.get_instance_id())
	var while_gone_vis := sp_gone != null and sp_gone.visible
	p.set_pixel_position(target.x, target.y)
	level.camera.reset_to_target()
	level.tick()
	view.tick()

	var sp_after := view.sprite_of(target.get_instance_id())
	var after_order := _same_layer_order(view, z)
	var after_idx := -1 if sp_after == null else sp_after.get_index()
	var after_vis := sp_after != null and sp_after.visible
	var bad: Array = []
	if while_gone_vis:
		bad.append("sigue visible descargado")
	if not after_vis:
		bad.append("no vuelve a verse al recargar")
	if after_idx != before_idx:
		bad.append("índice cambió: %d -> %d" % [before_idx, after_idx])
	if after_order != before_order:
		bad.append("orden de capa cambió (%d -> %d)" % [before_order.size(), after_order.size()])

	var msg := str(bad)
	view.free()
	level.free()
	return true if bad.is_empty() else msg


func _same_layer_order(view: LevelObjectsView, z: int) -> Array[int]:
	var out: Array[int] = []
	for child: Node in view.get_children():
		if child is Sprite2D and (child as Sprite2D).z_index == z:
			out.append(child.get_instance_id())
	return out
