extends ZoneObject
## Chorro invisible que alza al jugador (`Active 55`; A1 #87, A2 #92): cada tick
## que lo toca, vy = -5 y estado normal. Guía: wood-works-objetos.md §8.

const WATER_SLIDE := preload("res://levels/wood_works/common/objects/water_slide.gd")
const TRIGGER_TYPES: Array[String] = []
const OBJECT_NAME := "Active 55"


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


func step(level: Node) -> void:
	if not loaded:
		return
	var box := Rect2i(Vector2i(x, y) + C.UPDRAFT_BOX.position, C.UPDRAFT_BOX.size)
	for p: Player in level.players:
		if p.dead or p.hurt or p.drowning:
			continue
		if LevelTriggers.character_sensor_box(p).intersects(box):
			_lift(p)


func _lift(p: Player) -> void:
	if p.rolling:
		p.stand_up()
	WATER_SLIDE.leave_ground(p)
	p.ysp = C.UPDRAFT_YSP


func layout_ids() -> Array:
	return []


func visible_parts() -> Array:
	return []
