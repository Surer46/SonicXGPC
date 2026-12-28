extends RefCounted
## A477: guardia de coste de dibujo por tick para todos los actos existentes.
## Descubre `res://levels/*/act_*/*.tscn` dinámicamente, monta cada escena real,
## coloca al jugador en 5 puntos repartidos a lo ancho y mide por CONTEO (nunca
## por tiempo):
## 1. piezas devueltas por `visible_parts()` en todos los zone_objects y bosses
##    (detecta regresiones como icer antes de T468, que devolvía 17 * 33 piezas
##    incluso descargado y vacío);
## 2. de los objetos cargados (zone_objects con loaded=true y bosses), cuántas
##    piezas pertenecen a objetos lejos de la cámara (fuera de la vista ampliada
##    con OBJ_GONE_BASE_WIDTH);
## 3. sprites repasados por LevelObjectsView en un tick (`e.seen == view._pass`).

const VIEW := Vector2i(427, 240)
const FRACTIONS := [0.1, 0.3, 0.5, 0.7, 0.9]
const TICKS_PER_POS := 3

## Topes elegidos con holgura sobre los actos sanos (Final Fall 1 y 2):
## - Final Fall 1: all_parts=0, far_parts=0, view_seen=73.
## - Final Fall 2: all_parts=0, far_parts=0, view_seen=93.
##
## MAX_ALL_PARTS: 200. Los actos actuales dan <=183 (Wood Works 1 tiene 181
## zone_objects que devuelven ~1 pieza base cada uno al consultarlos directo).
## Antes de T468, Peak Panic 1 daba >600 por los 17 emisores de icer (32 slots
## de soplos muertos cada uno).
const MAX_ALL_PARTS := 200

## MAX_FAR_PARTS: 20. Final Fall 1 y 2 dan 0; Peak Panic 1 da 5 y Peak Panic 2
## da 15. Wood Works 1 y 2 superan este tope y quedan registrados en
## FAR_PARTS_EXCEPTIONS hasta que se optimicen sus objetos persistentes.
const MAX_FAR_PARTS := 20

## MAX_VIEW_SEEN: 160. Máximo sano medido en Final Fall 2 = 93; ~70% de holgura
## cubre variaciones de cámara y nuevos actos sin ocultar regresiones.
const MAX_VIEW_SEEN := 160

## Excepciones conocidas que hoy ya superan MAX_FAR_PARTS (anotadas como
## RENDIMIENTO en PENDIENTE). No se sube el tope global para no ocultar
## regresiones en otros actos.
const FAR_PARTS_EXCEPTIONS := {
	"wood_works_1.tscn": 36,
	"wood_works_2.tscn": 49,
}


static func _discover_acts() -> Array[String]:
	var out: Array[String] = []
	var root := DirAccess.open("res://levels")
	if root == null:
		return out
	root.list_dir_begin()
	var zone := root.get_next()
	while zone != "":
		if root.current_is_dir() and not zone.begins_with("."):
			_scan_zone_acts("res://levels/" + zone, out)
		zone = root.get_next()
	root.list_dir_end()
	out.sort()
	return out


static func _scan_zone_acts(zone_dir: String, out: Array[String]) -> void:
	var zdir := DirAccess.open(zone_dir)
	if zdir == null:
		return
	zdir.list_dir_begin()
	var sub := zdir.get_next()
	while sub != "":
		if zdir.current_is_dir() and sub.begins_with("act_"):
			_scan_act_scenes(zone_dir + "/" + sub, out)
		sub = zdir.get_next()
	zdir.list_dir_end()


static func _scan_act_scenes(act_dir: String, out: Array[String]) -> void:
	var adir := DirAccess.open(act_dir)
	if adir == null:
		return
	adir.list_dir_begin()
	var fname := adir.get_next()
	while fname != "":
		if not adir.current_is_dir() and fname.ends_with(".tscn"):
			out.append(act_dir + "/" + fname)
		fname = adir.get_next()
	adir.list_dir_end()


static func _open(path: String) -> Node2D:
	var prev_char := MenuRoutes.launched_character_id
	MenuRoutes.launched_character_id = "sonic"
	var scene: Node2D = (load(path) as PackedScene).instantiate()
	var ok: bool = scene.setup(VIEW, true, InputSource.new())
	MenuRoutes.launched_character_id = prev_char
	if ok:
		scene.flush_staged_setup()
		return scene
	_close(scene)
	return null


static func _close(scene: Node2D) -> void:
	scene.free()
	AudioCatalog.set_zone("")


static func _measure_tick(lv: Level, view: LevelObjectsView) -> Dictionary:
	var cam := lv.camera
	var near := Rect2i(
		Vector2i(cam.cam_x, cam.view_y()),
		cam.screen_size()
	).grow(PhysicsConstants.OBJ_GONE_BASE_WIDTH)

	var all_parts := 0
	var loaded_parts := 0
	var unloaded_parts := 0
	var far_parts := 0
	for zo: ZoneObject in lv.zone_objects:
		var parts: Array = zo.visible_parts()
		var cnt := parts.size()
		all_parts += cnt
		if not zo.loaded:
			unloaded_parts += cnt
		else:
			loaded_parts += cnt
			if cnt > 0 and not near.has_point(Vector2i(zo.x, zo.y)):
				far_parts += cnt
	for b: BossActor in lv.bosses:
		var parts: Array = b.visible_parts()
		var cnt := parts.size()
		all_parts += cnt
		loaded_parts += cnt
		if cnt > 0 and not near.has_point(Vector2i(b.x, b.y)):
			far_parts += cnt

	var view_seen := 0
	var vp: int = view._pass
	for e in view._entries.values():
		if e.seen == vp:
			view_seen += 1

	return {
		"all_parts": all_parts,
		"loaded_parts": loaded_parts,
		"unloaded_parts": unloaded_parts,
		"far_parts": far_parts,
		"view_seen": view_seen,
	}


static func _measure_act(path: String) -> Dictionary:
	var scene := _open(path)
	if scene == null:
		return {"ok": false, "error": "%s no carga" % path.get_file()}
	var lv: Level = scene.level
	var p: Player = scene.player
	var view: LevelObjectsView = scene.objects_view
	if view == null:
		_close(scene)
		return {"ok": false, "error": "%s sin objects_view" % path.get_file()}

	var pass_before: int = view._pass
	lv.tick()
	var auto_view: bool = (view._pass != pass_before)

	var width_px: int = lv.collision_map.width_px
	var start_y: int = lv.zone.start_position.y if lv.zone != null else p.y
	var max_all := 0
	var max_loaded := 0
	var max_unloaded := 0
	var max_far := 0
	var max_seen := 0

	# La primera entrega de visible_parts() es única (fija el orden de dibujo
	# de piezas ocultas) y no representa gasto por tick.
	for zo: ZoneObject in lv.zone_objects:
		zo.visible_parts()
	for b: BossActor in lv.bosses:
		b.visible_parts()

	for frac: float in FRACTIONS:
		p.set_pixel_position(int(round(width_px * frac)), start_y)
		lv.camera.reset_to_target()
		for _i in TICKS_PER_POS:
			lv.tick()
			if not auto_view:
				view.tick()
			var m := _measure_tick(lv, view)
			max_all = maxi(max_all, int(m["all_parts"]))
			max_loaded = maxi(max_loaded, int(m["loaded_parts"]))
			max_unloaded = maxi(max_unloaded, int(m["unloaded_parts"]))
			max_far = maxi(max_far, int(m["far_parts"]))
			max_seen = maxi(max_seen, int(m["view_seen"]))

	var res := {
		"ok": true,
		"act": path.get_file(),
		"all_parts": max_all,
		"loaded_parts": max_loaded,
		"unloaded_parts": max_unloaded,
		"far_parts": max_far,
		"view_seen": max_seen,
	}
	_close(scene)
	return res


func test_coste_por_tick_por_acto() -> Variant:
	var acts := _discover_acts()
	if acts.is_empty():
		return "no se encontraron actos en res://levels/*/act_*/*.tscn"

	var errors: Array[String] = []
	for path: String in acts:
		var m := _measure_act(path)
		if not bool(m["ok"]):
			errors.append(str(m["error"]))
			continue
		var act: String = m["act"]
		var all_p: int = m["all_parts"]
		var loaded_p: int = m["loaded_parts"]
		var unloaded_p: int = m["unloaded_parts"]
		var far_p: int = m["far_parts"]
		var seen: int = m["view_seen"]
		print("A477 %s: all=%d loaded=%d unloaded=%d far=%d seen=%d" % [
			act, all_p, loaded_p, unloaded_p, far_p, seen
		])
		if all_p > MAX_ALL_PARTS:
			errors.append("%s all_parts=%d > %d" % [act, all_p, MAX_ALL_PARTS])
		var far_limit: int = int(FAR_PARTS_EXCEPTIONS.get(act, MAX_FAR_PARTS))
		if far_p > far_limit:
			errors.append("%s far_parts=%d > %d" % [act, far_p, far_limit])
		if seen > MAX_VIEW_SEEN:
			errors.append("%s view_seen=%d > %d" % [act, seen, MAX_VIEW_SEEN])

	return true if errors.is_empty() else "; ".join(errors)
