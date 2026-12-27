extends ZoneObject
## Puertas verticales (`door`, `door 2`). Guía: wood-works-objetos.md §4.

const TRIGGER_TYPES: Array[String] = []

var _kind_door_two := false
var _elapsed := 0
var _opened := false


static func claim(inert: Array, _params: Dictionary) -> Array:
	var out: Array = []
	var keep: Array = []
	for e: Dictionary in inert:
		var name := str(e["object"])
		if name == "door" or name == "door 2":
			var o: DoorObject = DoorObject.new()
			o.id = int(e["id"])
			o.object_name = name
			o.kind = str(e.get("kind", "active"))
			o.spawn_x = int(e["x"]) + C.WW_DOOR_HALF_W
			o.spawn_y = int(e["y"]) + C.WW_DOOR_HALF_H
			o.x = o.spawn_x
			o.y = o.spawn_y - C.WW_DOOR_OPEN_OFFSET if name == "door" else o.spawn_y
			o.width_pixels = C.WW_DOOR_HALF_W
			o.kind_door_two = name == "door 2"
			out.append(o)
		else:
			keep.append(e)
	inert.assign(keep)
	return out


class DoorObject extends ZoneObject:
	var kind_door_two := false


func visible_parts() -> Array:
	return [{"key": get_instance_id(), "id": id, "x": x - C.WW_DOOR_HALF_W,
		"y": y - C.WW_DOOR_HALF_H, "shown": active}]


func reset_spawn() -> void:
	super.reset_spawn()
	_elapsed = 0
	_opened = false
	if not _kind_door_two:
		y -= C.WW_DOOR_OPEN_OFFSET


func step(level: Node) -> void:
	if not loaded or not active:
		return
	if kind_door_two:
		return
	if not _opened:
		for p: Player in level.players:
			if x < p.pixel_x() - C.WW_DOOR_PLAYER_CLEARANCE:
				_opened = true
				break
	if _opened and _elapsed < C.WW_DOOR_CLOSE_TICKS:
		_elapsed += 1
		y += C.WW_DOOR_STEP
