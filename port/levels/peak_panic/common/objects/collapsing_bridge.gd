extends ZoneObject
## Puente que se cae (`collapsebridge`) de Peak Panic (A1 #2415, #2417; A2 #2377-#2379, #2590-#2593).
## No se rompe al pisarlo: actúa como plataforma sólida superior (`top_solid`).
## Solo lo rompen un carámbano (`Spike`) o el derrumbe de la arena del jefe del Acto 2.
##
## Imagen 2930: 128 x 16, hotspot (0, 0). En LevelObject `x`, `y` guardan el
## centro del puente para `SolidObject.top_solid`; `visible_parts()` devuelve la
## esquina superior izquierda (hotspot).

const OBJECT_NAME := "collapsebridge"
const TRIGGER_TYPES: Array[String] = []
## object_handle de los trozos decorativos `d1` (img 2927) y `d2` (img 2928).
const DEBRIS_HANDLES := {"d1": 1397, "d2": 1406}
## Todas las instancias de `collapsebridge` en Acto 1 y Acto 2 están en la capa 1 del layout.
const DEBRIS_LAYER := 1

var collapsed := false
## Trozos decorativos (`d1`, `d2`) creados al romperse: [{idx, kind, key, handle, layer, x, y, y_sub, vy_sub, div, shown}].
var debris: Array[Dictionary] = []
var _base_part := {}
var _parts_cache: Array = []


func gone_is_static() -> bool:
	return true


func mark_obj_gone(camera_x: int, view_width := C_OBJ.OBJ_GONE_BASE_WIDTH) -> void:
	if collapsed:
		mark_gone_keeping_state(camera_x, view_width)
	else:
		super.mark_obj_gone(camera_x, view_width)


static func claim(inert: Array, _params: Dictionary) -> Array:
	var out: Array = []
	var keep: Array = []
	for e: Dictionary in inert:
		if str(e["object"]) == OBJECT_NAME:
			var o: ZoneObject = new()
			o.id = int(e["id"])
			o.object_name = OBJECT_NAME
			o.kind = str(e.get("kind", "platform"))
			o.spawn_x = int(e["x"]) + C.PP_BRIDGE_HALF_W
			o.spawn_y = int(e["y"]) + C.PP_BRIDGE_HALF_H
			o.x = o.spawn_x
			o.y = o.spawn_y
			o.width_pixels = C.PP_BRIDGE_HALF_W
			out.append(o)
		else:
			keep.append(e)
	inert.assign(keep)
	return out


## Esquina superior izquierda (hotspot del .mfa).
func top_left() -> Vector2i:
	return Vector2i(x - C.PP_BRIDGE_HALF_W, y - C.PP_BRIDGE_HALF_H)


## Caja en píxeles de mundo para solape con carámbanos.
func rect() -> Rect2i:
	return Rect2i(x - C.PP_BRIDGE_HALF_W, y - C.PP_BRIDGE_HALF_H,
		C.PP_BRIDGE_WIDTH, C.PP_BRIDGE_HEIGHT)


func extra_handles() -> Array:
	return DEBRIS_HANDLES.values()


func visible_parts() -> Array:
	var tl_x := x - C.PP_BRIDGE_HALF_W
	var tl_y := y - C.PP_BRIDGE_HALF_H
	if _base_part.is_empty():
		_base_part = {"key": get_instance_id(), "id": id, "x": tl_x, "y": tl_y, "shown": active}
	else:
		_base_part["x"] = tl_x
		_base_part["y"] = tl_y
		_base_part["shown"] = active
	_parts_cache.clear()
	_parts_cache.append(_base_part)
	if not debris.is_empty():
		var base_key := get_instance_id()
		for piece: Dictionary in debris:
			if not piece.has("handle"):
				var kind := str(piece["kind"])
				piece["key"] = "%d_d%d" % [base_key, int(piece["idx"])]
				piece["handle"] = int(DEBRIS_HANDLES[kind])
				piece["layer"] = DEBRIS_LAYER
				piece["shown"] = true
			_parts_cache.append(piece)
	return _parts_cache


func reset_spawn() -> void:
	super.reset_spawn()
	active = true
	collapsed = false
	debris.clear()


func step(level: Node) -> void:
	if collapsed:
		_step_debris(level)
		return
	if not loaded or not active:
		return
	for p: Player in level.players:
		SolidObject.top_solid(self, p, width_pixels, C.PP_BRIDGE_HALF_H, C.PP_BRIDGE_HALF_H)


## Derrumba el puente: suelta a los jugadores encima, lo desactiva y crea los 8 trozos.
func collapse(level: Node) -> void:
	if not active:
		return
	_release_all(level)
	active = false
	collapsed = true
	_spawn_debris(level)


## A2, jefe (#2377-#2378): derrumba los puentes cuya Y superior sea < `max_y`.
static func collapse_above(level: Node, max_y: int) -> int:
	return _collapse_matching(level, true, max_y)


## A2, jefe (#2379): derrumba todos los puentes activos.
static func collapse_all(level: Node) -> int:
	return _collapse_matching(level, false)


static func _collapse_matching(level: Node, has_max: bool, max_y := 0) -> int:
	var count := 0
	var script := load("res://levels/peak_panic/common/objects/collapsing_bridge.gd")
	for o: ZoneObject in level.zone_objects:
		if o.get_script() == script and o.active and (not has_max or o.top_left().y < max_y):
			o.collapse(level)
			count += 1
	if count > 0 and level is Level:
		(level as Level).sound_requested.emit(C.PP_BRIDGE_BREAK_SOUND)
	return count


func _spawn_debris(level: Node) -> void:
	debris.clear()
	var tl := top_left()
	var is_act2 := (level is Level and (level as Level).zone.act == 2)
	var vy_base := C.PP_BRIDGE_DEBRIS_A2_VY_BASE if is_act2 else C.PP_BRIDGE_DEBRIS_A1_VY_BASE
	var vy_rand := C.PP_BRIDGE_DEBRIS_A2_VY_RAND if is_act2 else C.PP_BRIDGE_DEBRIS_A1_VY_RAND
	var lvl := level as Level
	var base_key := get_instance_id()
	for i in C.PP_BRIDGE_DEBRIS_OFFSETS.size():
		var r_vy := lvl.next_random(vy_rand) if lvl != null else 0
		var r_div := lvl.next_random(C.PP_BRIDGE_DEBRIS_DIV_RAND) if lvl != null else 0
		var vy_sub := -((vy_base + r_vy) << C.SUBPIXEL_SHIFT)
		var px := tl.x + C.PP_BRIDGE_DEBRIS_OFFSETS[i]
		var kind: String = C.PP_BRIDGE_DEBRIS_KINDS[i]
		debris.append({
			"idx": i,
			"kind": kind,
			"key": "%d_d%d" % [base_key, i],
			"handle": int(DEBRIS_HANDLES[kind]),
			"layer": DEBRIS_LAYER,
			"x": px,
			"y": tl.y,
			"y_sub": tl.y << C.SUBPIXEL_SHIFT,
			"vy_sub": vy_sub,
			"div": r_div + 1,
			"shown": true,
		})


func _step_debris(level: Node) -> void:
	if debris.is_empty():
		return
	var is_act2 := (level is Level and (level as Level).zone.act == 2)
	var grav := C.PP_BRIDGE_DEBRIS_A2_GRAVITY if is_act2 else C.PP_BRIDGE_DEBRIS_A1_GRAVITY
	var max_y := top_left().y + C.PP_BRIDGE_DEBRIS_MAX_DROP
	var i := debris.size() - 1
	while i >= 0:
		var piece: Dictionary = debris[i]
		var vy_sub := int(piece["vy_sub"]) + grav
		var y_sub := int(piece["y_sub"]) + (vy_sub / int(piece["div"]))
		var py := y_sub >> C.SUBPIXEL_SHIFT
		if py > max_y:
			debris.remove_at(i)
		else:
			piece["vy_sub"] = vy_sub
			piece["y_sub"] = y_sub
			piece["y"] = py
		i -= 1


func _release_all(level: Node) -> void:
	for p: Player in level.players:
		if is_standing(p) and p.standing_on == self:
			p.on_object = false
			p.standing_on = null
			p.grounded = false
		if is_pushing(p):
			p.pushing = false
		set_standing(p, false)
		set_pushing(p, false)
