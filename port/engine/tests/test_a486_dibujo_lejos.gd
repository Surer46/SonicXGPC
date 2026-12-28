extends RefCounted
## A486: los objetos persistentes de Wood Works no gastan dibujo lejos de la
## cámara, conservan sitio/fase/orden al volver y no aparecen dentro de una
## vista de 533 px.

const VIEW_NARROW := Vector2i(427, 240)
const VIEW_WIDE := Vector2i(533, 240)
const ACT_1 := "res://levels/wood_works/act_1/wood_works_1.tscn"
const ACT_2 := "res://levels/wood_works/act_2/wood_works_2.tscn"
const WATER_SLIDE := preload("res://levels/wood_works/common/objects/water_slide.gd")
const BOBBING := preload("res://levels/wood_works/common/objects/bobbing_pieces.gd")
const CONVEYOR := preload("res://levels/wood_works/common/objects/conveyor.gd")
const BLADES := preload("res://levels/wood_works/common/objects/blades.gd")
const LIFT := preload("res://levels/wood_works/act_2/objects/lift_chamber.gd")


class SpyPersistent:
	extends ZoneObject
	var calls := 0

	func mark_obj_gone(camera_x: int, view_width := C_OBJ.OBJ_GONE_BASE_WIDTH) -> void:
		update_near_view(camera_x, view_width)

	func visible_parts() -> Array:
		calls += 1
		return super.visible_parts()


static func _open(path: String, view_size := VIEW_NARROW) -> Node2D:
	var prev_char := MenuRoutes.launched_character_id
	MenuRoutes.launched_character_id = "sonic"
	var scene: Node2D = (load(path) as PackedScene).instantiate()
	var ok: bool = scene.setup(view_size, true, InputSource.new())
	MenuRoutes.launched_character_id = prev_char
	if ok:
		scene.flush_staged_setup()
		return scene
	_close(scene)
	return null


static func _close(scene: Node2D) -> void:
	scene.free()
	AudioCatalog.set_zone("")


static func _of_script(lv: Level, script: Script) -> Array:
	return lv.zone_objects.filter(func(o: ZoneObject) -> bool:
		return o.get_script() == script)


static func _same_layer_order(view: LevelObjectsView, z: int) -> Array[int]:
	var out: Array[int] = []
	for child: Node in view.get_children():
		if child is Sprite2D and (child as Sprite2D).z_index == z:
			out.append(child.get_instance_id())
	return out


func test_persistente_lejos_no_pide_visible_parts_y_conserva_orden() -> Variant:
	var scene := _open(ACT_2)
	if scene == null:
		return "no carga %s" % ACT_2
	var lv: Level = scene.level
	var view: LevelObjectsView = scene.objects_view
	var p: Player = scene.player
	var errors: Array[String] = []

	var targets: Array = _of_script(lv, BOBBING)
	if targets.is_empty():
		_close(scene)
		return "sin bobbing_pieces en acto 2"
	var sample: ZoneObject = targets[0]
	var spy := SpyPersistent.new()
	spy.id = sample.id
	spy.x = sample.x
	spy.y = sample.y
	spy.spawn_x = sample.spawn_x
	spy.spawn_y = sample.spawn_y
	lv.zone_objects.append(spy)

	p.set_pixel_position(spy.spawn_x, spy.spawn_y)
	lv.camera.reset_to_target()
	lv.tick()
	var sp := view.sprite_of(spy.get_instance_id())
	if sp == null or not sp.visible or not spy.near_view:
		errors.append("cerca no visible: sp=%s near=%s" % [sp != null, spy.near_view])
	var sp_id := sp.get_instance_id() if sp != null else 0
	var z := sp.z_index if sp != null else 0
	var order_before := _same_layer_order(view, z)

	p.set_pixel_position(spy.spawn_x + 4000, spy.spawn_y)
	lv.camera.reset_to_target()
	lv.tick()
	if not spy.loaded or spy.near_view:
		errors.append("lejos: loaded=%s near=%s" % [spy.loaded, spy.near_view])
	if sp != null and sp.visible:
		errors.append("lejos: sprite sigue visible")
	var calls_far := spy.calls
	for _i in 10:
		lv.tick()
	if spy.calls != calls_far:
		errors.append("lejos llamó visible_parts() %d veces extra" % (spy.calls - calls_far))

	p.set_pixel_position(spy.spawn_x, spy.spawn_y)
	lv.camera.reset_to_target()
	lv.tick()
	var sp_after := view.sprite_of(spy.get_instance_id())
	if not spy.near_view or sp_after == null or not sp_after.visible:
		errors.append("al volver no se ve")
	if spy.calls != calls_far + 1:
		errors.append("al volver llamó %d veces" % (spy.calls - calls_far))
	if sp_after == null or sp_after.get_instance_id() != sp_id:
		errors.append("sprite fue recreado al volver")
	var order_after := _same_layer_order(view, z)
	var kept_before := order_before.filter(func(id: int) -> bool: return id in order_after)
	var kept_after := order_after.filter(func(id: int) -> bool: return id in order_before)
	if kept_before != kept_after:
		errors.append("orden de capa cambió")

	_close(scene)
	return true if errors.is_empty() else "; ".join(errors)


func test_cada_tipo_duerme_lejos_y_no_pide_piezas() -> Variant:
	var errors: Array[String] = []
	for act_case: Array in [
		[ACT_1, [WATER_SLIDE, BOBBING]],
		[ACT_2, [WATER_SLIDE, BOBBING, CONVEYOR, BLADES, LIFT]],
	]:
		var path: String = act_case[0]
		var scene := _open(path)
		if scene == null:
			errors.append("no carga %s" % path.get_file())
			continue
		var lv: Level = scene.level
		var view: LevelObjectsView = scene.objects_view
		var p: Player = scene.player
		p.set_pixel_position(0, lv.zone.start_position.y)
		lv.camera.reset_to_target()
		lv.tick()
		view.tick()
		for script: Script in act_case[1]:
			var found_far := false
			for o: ZoneObject in _of_script(lv, script):
				if script == WATER_SLIDE and o.call("_is_exit"):
					if not o.visible_parts().is_empty():
						errors.append("%s salida entrega piezas" % path.get_file())
					continue
				if o.near_view:
					continue
				found_far = true
				if script != LIFT and not o.visible_parts().is_empty():
					errors.append("%s %s lejos entrega piezas" % [
						path.get_file(), script.resource_path.get_file()
					])
				var st = view._zone_states.get(o.get_instance_id())
				if st != null and not st.sleeping:
					errors.append("%s %s lejos no duerme en vista" % [
						path.get_file(), script.resource_path.get_file()
					])
			if not found_far:
				errors.append("%s sin instancia lejos de %s" % [
					path.get_file(), script.resource_path.get_file()
				])
		_close(scene)
	return true if errors.is_empty() else "; ".join(errors)


func test_al_volver_mismo_sitio_y_fase() -> Variant:
	var errors: Array[String] = []
	for script: Script in [WATER_SLIDE, BOBBING, CONVEYOR, BLADES, LIFT]:
		var stay := _open(ACT_2)
		var away := _open(ACT_2)
		if stay == null or away == null:
			if stay != null:
				_close(stay)
			if away != null:
				_close(away)
			errors.append("no abre acto 2 para %s" % script.resource_path.get_file())
			continue
		var picked: ZoneObject = null
		for o: ZoneObject in _of_script(stay.level, script):
			if script == WATER_SLIDE and o.call("_is_exit"):
				continue
			picked = o
			break
		if picked == null:
			errors.append("sin objeto para %s" % script.resource_path.get_file())
			_close(stay)
			_close(away)
			continue
		var away_o: ZoneObject = null
		for o: ZoneObject in _of_script(away.level, script):
			if o.id == picked.id:
				away_o = o
				break
		var span: Vector2i = picked.draw_range_x()
		var tx: int = (span.x + span.y) / 2
		var ty: int = picked.y
		stay.player.invincible = true
		away.player.invincible = true
		stay.player.set_pixel_position(tx, ty)
		stay.level.camera.reset_to_target()
		var far_x := 0 if tx > 4000 else tx + 5000
		away.player.set_pixel_position(far_x, ty)
		away.level.camera.reset_to_target()
		for _i in 60:
			stay.level.tick()
			away.level.tick()
		var name := script.resource_path.get_file()
		if away_o.near_view:
			errors.append("%s no quedó lejos" % name)
		away.player.set_pixel_position(tx, ty)
		away.level.camera.reset_to_target()
		away.level.tick()
		stay.level.tick()
		var sp_stay: Sprite2D = stay.objects_view.sprite_of(picked.get_instance_id())
		var sp_away: Sprite2D = away.objects_view.sprite_of(away_o.get_instance_id())
		if sp_stay == null or sp_away == null:
			errors.append("%s sin sprite tras volver" % name)
		elif sp_stay.visible != sp_away.visible \
				or sp_stay.position != sp_away.position:
			errors.append("%s difiere: vis %s/%s pos %s/%s" % [
				name, sp_stay.visible, sp_away.visible, sp_stay.position, sp_away.position
			])
		if picked.x != away_o.x or picked.y != away_o.y:
			errors.append("%s pos sim difiere (%d,%d)/(%d,%d)" % [
				name, picked.x, picked.y, away_o.x, away_o.y
			])
		if script == BOBBING and picked.phase != away_o.phase:
			errors.append("bobbing phase difiere %d/%d" % [picked.phase, away_o.phase])
		if script == BLADES and picked.angle_deg != away_o.angle_deg:
			errors.append("blades angle difiere %d/%d" % [picked.angle_deg, away_o.angle_deg])
		_close(stay)
		_close(away)
	return true if errors.is_empty() else "; ".join(errors)


func test_no_se_enciende_dentro_de_vista_533() -> Variant:
	var errors: Array[String] = []
	for act_case: Array in [
		[ACT_1, [WATER_SLIDE, BOBBING]],
		[ACT_2, [WATER_SLIDE, BOBBING, CONVEYOR, BLADES, LIFT]],
	]:
		var path: String = act_case[0]
		var scene := _open(path, VIEW_WIDE)
		if scene == null:
			errors.append("no carga %s" % path.get_file())
			continue
		var lv: Level = scene.level
		var view: LevelObjectsView = scene.objects_view
		var p: Player = scene.player
		p.invincible = true
		var tracked: Array[ZoneObject] = []
		for script: Script in act_case[1]:
			for o: ZoneObject in _of_script(lv, script):
				if script == WATER_SLIDE and o.call("_is_exit"):
					continue
				tracked.append(o)
		var width_px: int = lv.collision_map.width_px
		p.set_pixel_position(0, lv.zone.start_position.y)
		lv.camera.reset_to_target()
		lv.tick()
		var was_far := {}
		for o: ZoneObject in tracked:
			was_far[o.get_instance_id()] = not o.near_view
		var cam_x := 0
		while cam_x < width_px:
			p.set_pixel_position(cam_x, lv.zone.start_position.y)
			lv.camera.reset_to_target()
			lv.tick()
			var screen_left := lv.camera.cam_x
			var screen_right := screen_left + VIEW_WIDE.x
			for o: ZoneObject in tracked:
				var oid := o.get_instance_id()
				if not bool(was_far.get(oid, false)):
					continue
				if o.near_view:
					was_far[oid] = false
					var span := o.draw_range_x()
					if span.y > screen_left and span.x < screen_right:
						errors.append("%s %s (id %d) se encendió dentro de vista [%d,%d) con tramo [%d,%d]" % [
							path.get_file(), o.object_name, o.id, screen_left, screen_right, span.x, span.y
						])
			cam_x += 32
		_close(scene)
	return true if errors.is_empty() else "; ".join(errors)


func test_piezas_anchas_no_desaparecen_en_pantalla() -> Variant:
	var errors: Array[String] = []
	for path: String in [ACT_1, ACT_2]:
		for view_size: Vector2i in [VIEW_NARROW, Vector2i(854, 240)]:
			var scene := _open(path, view_size)
			if scene == null:
				errors.append("no carga %s (%d)" % [path.get_file(), view_size.x])
				continue
			var lv: Level = scene.level
			var view: LevelObjectsView = scene.objects_view
			var checked := 0
			for o: ZoneObject in lv.zone_objects:
				var prev_near := o.near_view
				var prev_loaded := o.loaded
				o.near_view = true
				o.loaded = true
				var parts: Array = o.visible_parts()
				o.near_view = prev_near
				o.loaded = prev_loaded
				var wide_left := 1 << 30
				var wide_right := -(1 << 30)
				var max_w := 0
				for part: Dictionary in parts:
					var le: Variant = view._layout.get(int(part.get("id", -1)))
					if le == null:
						continue
					var img_info: Variant = view._images.get(str(int((le as Dictionary).get("image", -1))))
					if typeof(img_info) != TYPE_DICTIONARY:
						continue
					var d: Dictionary = img_info
					var w := int(d.get("width", 0))
					var hx := int((d.get("hotspot", [0, 0]) as Array)[0])
					if w > max_w:
						max_w = w
					var left := int(part["x"]) - hx
					wide_left = mini(wide_left, left)
					wide_right = maxi(wide_right, left + w)
				if max_w <= 128:
					continue
				checked += 1
				var start_cam := maxi(0, wide_left - view_size.x - 160)
				var end_cam := wide_right + 160
				var cam_x := start_cam
				while cam_x <= end_cam:
					o.mark_obj_gone(cam_x, view_size.x)
					var touches := wide_right > cam_x and wide_left < cam_x + view_size.x
					if touches:
						if not o.loaded or not o.near_view or o.visible_parts().is_empty():
							errors.append("%s vista %d: %s id=%d [%d,%d] cam=%d loaded=%s near=%s" % [
								path.get_file(), view_size.x, o.object_name, o.id,
								wide_left, wide_right, cam_x, o.loaded, o.near_view
							])
							break
					cam_x += 32
			if checked == 0:
				errors.append("%s vista %d: sin piezas >128 px" % [path.get_file(), view_size.x])
			_close(scene)
	return true if errors.is_empty() else "; ".join(errors)
