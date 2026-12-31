extends RefCounted
## A595: las piezas de `bobbing_pieces.gd` de Wood Works 1 dan el mismo estado
## cada tick que la forma vieja (que recorría todos los `zone_objects` en cada
## pieza Active 86), antes y después de tocar el agua y tras reaparecer.
##
## Además, la lista de disparadores de agua se rebusca si cambia `zone_objects`
## o si es otro nivel, y al liberar el nivel no queda ningún objeto vivo.

const C := preload("res://engine/physics_constants.gd")
const ACT_1 := "res://levels/wood_works/act_1/wood_works_1.tscn"
const BOBBING := preload("res://levels/wood_works/common/objects/bobbing_pieces.gd")
const WATER := preload("res://levels/wood_works/common/objects/water_triggers.gd")


class RefPiece:
	extends RefCounted
	var is_wall := false
	var has_wall := false
	var wall_top := 0
	var wall_bottom := 0
	var is_platform := false
	var amplitude := 0.0
	var sign := 0
	var x := 0
	var y := 0
	var spawn_y := 0
	var phase := 0
	var shown := false


static func _open() -> Node2D:
	var previous := MenuRoutes.launched_character_id
	MenuRoutes.launched_character_id = "sonic"
	var scene: Node2D = (load(ACT_1) as PackedScene).instantiate()
	var ok: bool = scene.setup(Vector2i(427, 240), false, InputSource.new())
	MenuRoutes.launched_character_id = previous
	if ok:
		scene.flush_staged_setup()
		return scene
	_close(scene)
	return null


static func _close(scene: Node2D) -> void:
	scene.free()
	AudioCatalog.set_zone("")


static func _of(level: Level, script: Script) -> Array:
	return level.zone_objects.filter(func(o: ZoneObject) -> bool:
		return o.get_script() == script)


static func _make_ref(piece: ZoneObject) -> RefPiece:
	var r := RefPiece.new()
	r.is_wall = piece.is_wall()
	r.has_wall = not piece.wall.is_empty()
	if r.has_wall:
		r.wall_top = piece.wall[0]
		r.wall_bottom = piece.wall[1]
	r.x = piece.x
	r.y = piece.y
	r.spawn_y = piece.spawn_y
	r.phase = piece.phase
	r.shown = piece.shown
	if r.is_wall:
		return r
	r.is_platform = piece.object_name in C.BOB_PLATFORMS
	r.amplitude = C.BOB_PLATFORM_AMPLITUDE if r.is_platform else C.BOB_SAW_AMPLITUDE
	r.sign = int(C.BOB_SIGNS[piece.object_name])
	return r


## Forma vieja de `step()` para una pieza, con el agua ya en el estado que vería
## al ejecutarse su paso dentro del tick.
static func _old_step(piece: ZoneObject, r: RefPiece, water_touched: Dictionary) -> void:
	if r.is_wall:
		r.shown = false
		for v: bool in water_touched.values():
			if v:
				r.shown = true
				break
		if not r.shown or not r.has_wall:
			return
		var half := floori((r.wall_bottom - r.wall_top) / 2.0)
		r.y = r.wall_top + half
		return
	r.phase = (r.phase + 1) % C.BOB_PERIOD
	r.y = r.spawn_y + roundi(cos(deg_to_rad(float(r.phase))) * r.amplitude * r.sign)


static func _ref_reset(piece: ZoneObject, r: RefPiece) -> void:
	r.x = piece.spawn_x
	r.y = piece.spawn_y
	r.phase = 0
	r.shown = false


## Un tick real del nivel y la referencia vieja en el mismo orden de ejecución.
static func _tick_and_check(level: Level, refs: Dictionary) -> String:
	var touched_before := {}
	for o: ZoneObject in level.zone_objects:
		if o.get_script() == WATER:
			touched_before[o.get_instance_id()] = o.touched
	level.tick()
	var touched_after := {}
	for o: ZoneObject in level.zone_objects:
		if o.get_script() == WATER:
			touched_after[o.get_instance_id()] = o.touched
	var state := touched_before.duplicate()
	for o: ZoneObject in level.zone_objects:
		var oid := o.get_instance_id()
		if o.get_script() == WATER:
			state[oid] = touched_after.get(oid, false)
		elif o.get_script() == BOBBING and refs.has(oid):
			_old_step(o, refs[oid], state)
	for o: ZoneObject in _of(level, BOBBING):
		var r: RefPiece = refs[o.get_instance_id()]
		if o.x != r.x or o.y != r.y or o.phase != r.phase or o.shown != r.shown:
			return "pieza %d (%s): x=%d y=%d fase=%d shown=%s; vieja: x=%d y=%d fase=%d shown=%s" % [
					o.id, o.object_name, o.x, o.y, o.phase, o.shown, r.x, r.y, r.phase, r.shown]
		var want: Array = []
		if o.near_view:
			var at := Vector2i(r.x, r.y)
			if r.is_wall:
				at = o._wall_hotspot
			elif r.is_platform:
				at -= Vector2i(C.BOB_PLATFORM_HALF_W, C.BOB_PLATFORM_HALF_H)
			want = [{"key": o.get_instance_id(), "id": o.id, "x": at.x, "y": at.y,
					"shown": r.shown if r.is_wall else o.active}]
		if o.visible_parts() != want:
			return "visible_parts() de %d (%s) difiere: %s vs %s" % [
					o.id, o.object_name, o.visible_parts(), want]
	return ""


static func _run(level: Level, refs: Dictionary, ticks: int) -> String:
	for _i in ticks:
		var errors := _tick_and_check(level, refs)
		if not errors.is_empty():
			return errors
	return ""


static func _place(p: Player, x: int, y: int) -> void:
	p.set_pixel_position(x, y)
	p.grounded = false
	p.on_object = false
	p.standing_on = null
	p.xsp = 0
	p.ysp = 0
	p.gsp = 0
	p.ground_angle = 0


func test_a595_piezas_igual_que_la_forma_vieja_antes_y_despues_del_agua() -> Variant:
	var scene := _open()
	if scene == null:
		return "no carga %s" % ACT_1
	var level: Level = scene.level
	var p: Player = scene.player
	p.invincible = true
	var pieces := _of(level, BOBBING)
	var waters := _of(level, WATER)
	if pieces.size() != 17 or waters.size() != 1:
		_close(scene)
		return "piezas=%d agua=%d" % [pieces.size(), waters.size()]
	var water: ZoneObject = waters[0]
	var refs := {}
	for o: ZoneObject in pieces:
		refs[o.get_instance_id()] = _make_ref(o)
	var start_x := p.pixel_x()
	var start_y := p.pixel_y()
	var errors := _run(level, refs, 600)
	var shown_before := false
	for o: ZoneObject in pieces:
		if o.is_wall() and o.shown:
			shown_before = true
	if errors.is_empty() and (water.touched or shown_before):
		errors = "el agua ya estaba tocada o el muro visible antes de tiempo"
	# Tocar el disparador: el jugador entra en su caja y se deja unos ticks.
	if errors.is_empty():
		_place(p, water.x, water.y + 40)
		for _i in 30:
			errors = _tick_and_check(level, refs)
			if not errors.is_empty() or water.touched:
				break
		if errors.is_empty() and not water.touched:
			errors = "el jugador no tocó el disparador del agua"
	if errors.is_empty():
		_place(p, start_x, start_y)
		errors = _run(level, refs, 600)
	var shown_after := false
	for o: ZoneObject in pieces:
		if o.is_wall() and o.shown:
			shown_after = true
	if errors.is_empty() and not shown_after:
		errors = "el muro no se mostró tras tocar el agua"
	# Reaparición: reinicia las piezas y el disparador; se vuelve a comparar.
	if errors.is_empty():
		level._respawn(p)
		if water.touched:
			errors = "el disparador sigue tocado tras reaparecer"
	if errors.is_empty():
		for o: ZoneObject in pieces:
			_ref_reset(o, refs[o.get_instance_id()])
		errors = _run(level, refs, 600)
	for o: ZoneObject in pieces:
		if o.is_wall() and o.shown and errors.is_empty():
			errors = "el muro sigue mostrado tras reaparecer"
	_close(scene)
	return true if errors == "" else errors


func test_a595_lista_de_agua_se_rebusca_si_cambia_zone_objects() -> Variant:
	var scene := _open()
	if scene == null:
		return "no carga %s" % ACT_1
	var level: Level = scene.level
	var water: ZoneObject = _of(level, WATER)[0]
	var wall: ZoneObject = _of(level, BOBBING).filter(func(o: ZoneObject) -> bool:
		return o.is_wall() and not o.wall.is_empty())[0]
	var errors := ""
	water.touched = true
	level.tick()
	if not wall.shown:
		errors = "el muro no se muestra con el agua tocada"
	# Quitar el disparador de la lista: la forma vieja ya no ve agua.
	level.zone_objects.erase(water)
	level.tick()
	if wall.shown:
		errors = "shown sigue en true con el agua fuera de zone_objects"
	# Volver a meterlo: la lista se rebusca y lo ve de nuevo.
	level.zone_objects.append(water)
	level.tick()
	if not wall.shown:
		errors = "shown no vuelve a true al reaparecer el agua en zone_objects"
	# Otro nivel con la caché caliente: su agua fresca no debe heredar touched.
	var scene2 := _open()
	if scene2 == null:
		_close(scene)
		return "no carga el segundo %s" % ACT_1
	var level2: Level = scene2.level
	var water2: ZoneObject = _of(level2, WATER)[0]
	var wall2: ZoneObject = _of(level2, BOBBING).filter(func(o: ZoneObject) -> bool:
		return o.is_wall() and not o.wall.is_empty())[0]
	level2.tick()
	if errors.is_empty() and (water2.touched or wall2.shown):
		errors = "el segundo nivel hereda el estado del primero"
	_close(scene2)
	_close(scene)
	return true if errors == "" else errors


static func _open_and_free_water() -> WeakRef:
	var scene := _open()
	if scene == null:
		return null
	var level: Level = scene.level
	var water: ZoneObject = _of(level, WATER)[0]
	water.touched = true
	level.tick()
	var ref: WeakRef = weakref(water)
	_close(scene)
	return ref


func test_a595_no_queda_objeto_agua_vivo_al_liberar_el_nivel() -> Variant:
	var ref: WeakRef = _open_and_free_water()
	if ref == null:
		return "no carga %s" % ACT_1
	if ref.get_ref() != null:
		return "el objeto de agua sigue vivo tras liberar el nivel"
	return true
