extends ZoneObject
## `waterrise`: en el Acto 1, tocarla hace subir el agua (A1 #5, #1604). En los
## dos actos devuelve el agua a su nivel inicial al reaparecer el jugador (el
## original reinicia el acto). Guía: wood-works-objetos.md §12.
##
## Los cambios por la posición del jugador (`waterlower` y el `waterrise` del
## Acto 2) ya están en water.json.

const TRIGGER_TYPES: Array[String] = []
const OBJECT_NAME := "waterrise"

## Flag 1 de `waterrise`.
var touched := false
var _restore := false


static func claim(inert: Array, _params: Dictionary) -> Array:
	var out: Array = []
	for e: Dictionary in inert.duplicate():
		if str(e["object"]) != OBJECT_NAME:
			continue
		var o := new()
		o.id = int(e["id"])
		o.object_name = OBJECT_NAME
		o.kind = str(e["kind"])
		o.x = int(e["x"])
		o.y = int(e["y"])
		o.spawn_x = o.x
		o.spawn_y = o.y
		inert.erase(e)
		out.append(o)
	return out


func gone_is_static() -> bool:
	return true


func mark_obj_gone(_camera_x: int, _view_width := C_OBJ.OBJ_GONE_BASE_WIDTH) -> void:
	pass


func reset_spawn() -> void:
	super.reset_spawn()
	touched = false
	_restore = true


func step(level: Node) -> void:
	var water: WaterLevel = level.water_level
	if water == null:
		return
	if _restore:
		_restore = false
		water.level_y = water.initial_level_y
		water.set_target(water.initial_level_y)
	if touched or water.frame_index != C.TOUCH_WATER_FRAME:
		return
	var box := Rect2i(Vector2i(x, y) + C.TOUCH_WATER_BOX.position, C.TOUCH_WATER_BOX.size)
	for p: Player in level.players:
		if not p.dead and LevelTriggers.player_box(p).intersects(box):
			touched = true
			water.set_target(C.TOUCH_WATER_Y, C.TOUCH_WATER_SPEED)
			return


func layout_ids() -> Array:
	return []


func visible_parts() -> Array:
	return []
