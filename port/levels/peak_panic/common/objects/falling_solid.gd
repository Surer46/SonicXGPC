extends ZoneObject
## Bloques que solo aguantan al caer: `Active 16` (A1 #1655-#1657; A2
## #1835-#1837) y `Active 70` / `Active 71` (A2 #235-#236). Sólidos con el
## jugador en el suelo o bajando; subiendo en el aire se atraviesan.
##
## En LevelObject `x`, `y` guardan el centro de la caja; `visible_parts()`
## devuelve el hotspot.

## Disparadores del layout que necesita (ZoneRules.trigger_types).
const TRIGGER_TYPES: Array[String] = []
const BEHAVIOR := "solid_while_falling"

## Centro de la caja respecto al hotspot.
var offset := Vector2i.ZERO
var half := Vector2i.ZERO


static func claim(inert: Array, params: Dictionary) -> Array:
	var out: Array = []
	var keep: Array = []
	for e: Dictionary in inert:
		var object := str(e["object"])
		if str(params.get(int(e["id"]), {}).get("behavior", "")) != BEHAVIOR \
				or not C.FALLING_SOLID_BOXES.has(object):
			keep.append(e)
			continue
		var box: Rect2i = C.FALLING_SOLID_BOXES[object]
		var o: ZoneObject = new()
		o.id = int(e["id"])
		o.object_name = object
		o.kind = str(e.get("kind", "platform"))
		o.half = box.size / 2
		o.offset = box.position + o.half
		o.width_pixels = o.half.x
		o.spawn_x = int(e["x"]) + o.offset.x
		o.spawn_y = int(e["y"]) + o.offset.y
		o.x = o.spawn_x
		o.y = o.spawn_y
		out.append(o)
	inert.assign(keep)
	return out


func gone_is_static() -> bool:
	return true


func step(level: Node) -> void:
	if not loaded:
		return
	for p: Player in (level as Level).players:
		# Quien ya está encima pasa también al saltar, para que la rutina lo suelte.
		if is_standing(p) or p.grounded or p.ysp >= 0:
			SolidObject.solid_always(self, p, half.x + C.PLATFORM_SOLID_EXTRA_W, half.y,
				half.y + C.PLATFORM_SOLID_EXTRA_D3)
		elif is_pushing(p):
			set_pushing(p, false)
			p.pushing = false


func visible_parts() -> Array:
	return [{"key": get_instance_id(), "id": id, "x": x - offset.x, "y": y - offset.y,
		"shown": active}]
