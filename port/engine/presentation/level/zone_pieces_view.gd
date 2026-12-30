extends RefCounted
## Dibujo de los objetos de zona (`ZoneObject`) para LevelObjectsView (A475, A486, A530).
##
## Solo lectura de la simulación. Una pieza dinámica (`order < 0`) fuera de la
## vista (con CULL_MARGIN y el alcance de su dibujo) no crea su Sprite2D ni
## actualiza sus propiedades, y al retirarse se guarda en un pool para
## reutilizarla sin liberar ni recrear nodos Sprite2D cada tick.
## Las piezas con id del layout (`order >= 0`) conservan su Sprite2D oculto
## para mantener el orden de dibujo dentro de su capa (A475).


## Estado de dibujo por ZoneObject (A475).
class ZoneState:
	extends RefCounted
	var active := {}
	var scratch := {}
	var sleeping := false


## instance_id de ZoneObject -> ZoneState.
var states := {}
## Sprites dinámicos (`order < 0`) retirados y listos para reutilizar.
var _pool: Array[LevelSpriteLayer.Entry] = []
## instance_id de Sprite2D -> true si se le cambió modulate/rotation/scale.
var _dirty_visual := {}
## Direction -> true si no avanza de cuadro (1 cuadro o velocidad 0).
var _static_dirs := {}
## Piezas del objeto actual en orden de dibujo (reutilizado sin reservas).
var _order_buf: Array[LevelSpriteLayer.Entry] = []
## Piezas dinámicas recién creadas o sacadas del pool en el objeto actual.
var _fresh_entries := {}
## Último Sprite2D de referencia por z_index al reordenar hacia atrás.
var _anchor_by_z := {}


func clear() -> void:
	states.clear()
	_pool.clear()
	_dirty_visual.clear()
	_static_dirs.clear()
	_order_buf.clear()
	_fresh_entries.clear()
	_anchor_by_z.clear()


func put_all(host: LevelObjectsView, zone_objects: Array) -> void:
	var near := host._near_rect
	var n_x0 := near.position.x
	var n_x1 := near.end.x
	var n_y0 := near.position.y
	var n_y1 := near.end.y
	var do_cull := host.culling
	var cur_pass := host._pass
	var entries := host._entries
	var layout := host._layout
	var layer_z := host._layer_z
	var reach_map := host._reach
	for o: ZoneObject in zone_objects:
		var oid := o.get_instance_id()
		var st: ZoneState = states.get(oid)
		if not o.loaded or not o.near_view:
			if st != null and not st.sleeping:
				for k: Variant in st.active:
					_retire_entry(host, k, st.active[k])
				st.active.clear()
				st.scratch.clear()
				st.sleeping = true
			continue
		if st == null:
			st = ZoneState.new()
			states[oid] = st
		st.sleeping = false
		var prev := st.active
		var curr := st.scratch
		curr.clear()
		st.active = curr
		st.scratch = prev
		_order_buf.clear()
		if not _fresh_entries.is_empty():
			_fresh_entries.clear()
		var has_dyn := false
		var has_id := false
		for part: Dictionary in o.visible_parts():
			var key: Variant = part["key"]
			var drawn := _put_one(host, part, key, n_x0, n_x1, n_y0, n_y1,
				do_cull, cur_pass, entries, layout, layer_z, reach_map)
			if drawn != null:
				curr[key] = drawn
				if drawn.order < 0:
					if not part.get("front", false):
						has_dyn = true
						_order_buf.append(drawn)
				else:
					has_id = true
					_order_buf.append(drawn)
		if has_dyn and has_id:
			_order_dynamic_before_anchor(host)
		if not prev.is_empty():
			for k: Variant in prev:
				if not curr.has(k):
					_retire_entry(host, k, prev[k])


func _put_one(host: LevelObjectsView, part: Dictionary, key: Variant,
		n_x0: int, n_x1: int, n_y0: int, n_y1: int, do_cull: bool, cur_pass: int,
		entries: Dictionary, layout: Dictionary, layer_z: Dictionary,
		reach_map: Dictionary) -> LevelSpriteLayer.Entry:
	var order := -1
	var handle := -1
	var layer := -1
	if part.has("handle"):
		handle = part["handle"]
		layer = part["layer"]
	elif part.has("id"):
		var id: int = part["id"]
		var le: Variant = layout.get(id)
		if le == null:
			return null
		order = id
		handle = (le as Dictionary)["object_handle"]
		layer = (le as Dictionary)["layer"]
	else:
		return host._put_part(part, true, true)

	var show: bool = part["shown"] if part.has("shown") else true
	var reach: int = reach_map[handle] if reach_map.has(handle) else _ensure_reach(host, handle, reach_map)
	var px: int = part["x"]
	var py: int = part["y"]
	var culled := do_cull and (px < n_x0 - reach or px >= n_x1 + reach or py < n_y0 - reach or py >= n_y1 + reach)
	var e: LevelSpriteLayer.Entry = entries.get(key)
	if not show or culled:
		return _put_hidden(host, part, key, order, handle, layer, show, cur_pass, entries, layer_z, e)

	var z: int = LevelSpriteLayer.CORKSCREW_FRONT_Z if handle == LevelSpriteLayer.HANDLE_CORKSCREW_FRONT \
		else (layer_z[layer] if layer_z.has(layer) else LevelSpriteLayer.DEFAULT_Z)
	if e == null:
		e = _create_or_reuse(host, key, order, handle, z, entries)
		if order < 0:
			_fresh_entries[e] = true
	elif handle != e.handle:
		host._set_entry_handle(e, handle, z)
	return _draw_visible(host, part, e, px, py, z, layer, cur_pass)


func _put_hidden(host: LevelObjectsView, part: Dictionary, key: Variant, order: int,
		handle: int, layer: int, show: bool, cur_pass: int, entries: Dictionary,
		layer_z: Dictionary, e: LevelSpriteLayer.Entry) -> LevelSpriteLayer.Entry:
	# Piezas dinámicas (order < 0) ocultas o fuera de vista no crean ni retienen Sprite2D.
	if order < 0 and e == null:
		return null
	if e == null:
		var z: int = LevelSpriteLayer.CORKSCREW_FRONT_Z if handle == LevelSpriteLayer.HANDLE_CORKSCREW_FRONT \
			else (layer_z[layer] if layer_z.has(layer) else LevelSpriteLayer.DEFAULT_Z)
		e = host._ensure_entry(key, order, handle, z, true)
	e.seen = cur_pass
	if e.vis:
		e.sprite.visible = false
		e.vis = false
	if not show:
		e.shown = false
		e.anim = -1
		if part.has("alpha"):
			var a := clampf(float(part["alpha"]), 0.0, 1.0)
			if e.sprite.modulate.a != a:
				e.sprite.modulate.a = a
				_dirty_visual[e.sprite.get_instance_id()] = true
		return e if e.order >= 0 else null
	e.shown = e.data != null
	if e.order >= 0:
		var far_anim: int = part["anim"] if part.has("anim") else LevelSpriteLayer.ANIM_BASE
		if far_anim != e.anim:
			host._start(e, far_anim)
		return e
	return null


func _draw_visible(host: LevelObjectsView, part: Dictionary, e: LevelSpriteLayer.Entry,
		px: int, py: int, z: int, layer: int, cur_pass: int) -> LevelSpriteLayer.Entry:
	e.seen = cur_pass
	e.shown = e.data != null
	if not e.shown:
		if e.vis:
			e.sprite.visible = false
			e.vis = false
		e.anim = -1
		return e
	var anim: int = part["anim"] if part.has("anim") else LevelSpriteLayer.ANIM_BASE
	var direction: int = part["direction"] if part.has("direction") else LevelSpriteLayer.DIR_RIGHT
	var sp := e.sprite
	if z != e.z:
		e.z = z
		sp.z_index = z
	if not e.vis:
		e.vis = true
		sp.visible = true
	var d := e.dir_data
	if d != null and anim == e.req_anim and direction == e.req_dir and anim == e.anim \
			and not e.finished and _static_dirs.get(d, false):
		e.advanced_at = cur_pass
	else:
		host._animate(e, anim, direction)
		if e.dir_data != null and not _static_dirs.has(e.dir_data):
			_static_dirs[e.dir_data] = (e.dir_data.frame_count() <= 1 or e.dir_data.speed <= 0)
	if not e.pos_set or px != e.pos_x or py != e.pos_y:
		e.pos_x = px
		e.pos_y = py
		e.pos_set = true
		sp.position = Vector2(px, py)
	if part.size() > 4:
		_apply_extras(host, part, e, sp, layer)
	return e


func _apply_extras(host: LevelObjectsView, part: Dictionary, e: LevelSpriteLayer.Entry,
		sp: Sprite2D, layer: int) -> void:
	if part.has("front") and part["front"]:
		host.move_child(sp, -1)
	if part.has("behind_cover"):
		host._tuck_behind_cover(e, layer, part["behind_cover"])
	if part.has("alpha"):
		var a := clampf(float(part["alpha"]), 0.0, 1.0)
		if sp.modulate.a != a:
			sp.modulate.a = a
			_dirty_visual[sp.get_instance_id()] = true
	if part.has("angle"):
		var rot := -deg_to_rad(float(part["angle"]))
		if sp.rotation != rot:
			sp.rotation = rot
			_dirty_visual[sp.get_instance_id()] = true
	if part.has("scale_y"):
		var sy := float(part["scale_y"])
		if sp.scale.y != sy:
			sp.scale.y = sy
			_dirty_visual[sp.get_instance_id()] = true


func _order_dynamic_before_anchor(host: LevelObjectsView) -> void:
	_anchor_by_z.clear()
	var i := _order_buf.size() - 1
	while i >= 0:
		var e := _order_buf[i]
		i -= 1
		var z := e.z
		if e.order >= 0:
			_anchor_by_z[z] = e.sprite
			continue
		if not _anchor_by_z.has(z):
			continue
		var ref_sp: Sprite2D = _anchor_by_z[z]
		var ref_idx := ref_sp.get_index()
		var dyn_sp := e.sprite
		var dyn_idx := dyn_sp.get_index()
		if dyn_idx > ref_idx:
			host.move_child(dyn_sp, ref_idx)
		elif _fresh_entries.has(e) and dyn_idx != ref_idx - 1:
			host.move_child(dyn_sp, ref_idx - 1)
		_anchor_by_z[z] = dyn_sp


func _ensure_reach(host: LevelObjectsView, handle: int, reach_map: Dictionary) -> int:
	host._data_for(handle)
	return int(reach_map.get(handle, 0))


func _create_or_reuse(host: LevelObjectsView, key: Variant, order: int, handle: int,
		z: int, entries: Dictionary) -> LevelSpriteLayer.Entry:
	if order < 0 and not _pool.is_empty():
		var e: LevelSpriteLayer.Entry = _pool.pop_back()
		e.order = order
		e.persistent = true
		e.vis = false
		e.pos_set = false
		e.cover_checked = false
		e.anim = -1
		var sp := e.sprite
		if z != e.z:
			e.z = z
			sp.z_index = z
		if _dirty_visual.erase(sp.get_instance_id()):
			sp.rotation = 0.0
			sp.scale = Vector2.ONE
			sp.modulate = Color.WHITE
			BlendTable.apply_blend(sp, handle)
		if handle != e.handle:
			host._set_entry_handle(e, handle, z)
		entries[key] = e
		return e
	return host._ensure_entry(key, order, handle, z, true)


func _retire_entry(host: LevelObjectsView, key: Variant, e: LevelSpriteLayer.Entry) -> void:
	if e.order >= 0:
		host._hide_entry(e)
		return
	if e.sprite.get_parent() != host:
		host._free_entry(key, e)
		return
	e.shown = false
	e.anim = -1
	e.pos_set = false
	if e.vis:
		e.sprite.visible = false
		e.vis = false
	host._entries.erase(key)
	_pool.append(e)
