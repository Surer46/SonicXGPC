extends ZoneObject
## Interruptor con puerta vertical (`switch 2` + `switchdoor 2`, Acto 1;
## A1 #325-#326, #330-#332, #339-#340). Guía: docs/eventos/desert-dash-objetos.md §6.
##
## - Al pisar `switch 2` apoyado (`grounded`), pasa a animación 1 y suena `Blip`
##   una sola vez; la puerta sube 2 px/tick hasta 120 px (60 ticks).
## - Al soltarlo (salir o saltar: corrige el defecto de A1 #326), vuelve a
##   animación 0 y la puerta baja 2 px/tick hasta su posición inicial.
## - La puerta es sólida (`SolidObject.solid_always`), pero al bajar no aplasta:
##   se detiene sobre cualquier jugador que esté debajo.
## - Los `switch 2` del Acto 2 pertenecen a las luces y no se reclaman aquí.

const TRIGGER_TYPES: Array[String] = []
const SWITCH_NAME := "switch 2"
const DOOR_NAME := "switchdoor 2"

var switch_id := -1
var switch_x := 0
var switch_y := 0
## Plataforma superior sólida de `switch 2` (32x16, hotspot 16,15).
var _sw_solid: LevelObject = null
## Bandera 1 del interruptor (pulsado).
var pressed := false
## Alterable A de `switchdoor 2` (0 = cerrada, 60 = abierta 120 px).
var open_ticks := 0


static func claim(inert: Array, _params: Dictionary, p_act := 1) -> Array:
	if p_act != 1:
		return []
	var switches: Array = []
	var doors: Array = []
	for e: Dictionary in inert.duplicate():
		var oname := str(e["object"])
		if oname == SWITCH_NAME:
			switches.append(e)
			inert.erase(e)
		elif oname == DOOR_NAME:
			doors.append(e)
			inert.erase(e)
	var out: Array = []
	for i in doors.size():
		var door: Dictionary = doors[i]
		var o := new()
		o.id = int(door["id"])
		o.object_name = DOOR_NAME
		o.kind = str(door.get("kind", "platform"))
		o.spawn_x = int(door["x"]) + C.SWITCH_DOOR_HALF_W
		o.spawn_y = int(door["y"]) + C.SWITCH_DOOR_HALF_H
		o.width_pixels = C.SWITCH_DOOR_HALF_W
		if i < switches.size():
			var sw: Dictionary = switches[i]
			o.switch_id = int(sw["id"])
			o.switch_x = int(sw["x"])
			o.switch_y = int(sw["y"])
			o._sw_solid = LevelObject.new()
			o._sw_solid.spawn_x = o.switch_x
			o._sw_solid.spawn_y = o.switch_y + C.SWITCH_DOOR_SW_CENTER_DY
			o._sw_solid.width_pixels = C.SWITCH_DOOR_SW_HALF_W
		o.reset_spawn()
		out.append(o)
	return out


func gone_is_static() -> bool:
	return true


func draw_range_x() -> Vector2i:
	var left := spawn_x - C.SWITCH_DOOR_HALF_W
	var right := spawn_x + C.SWITCH_DOOR_HALF_W
	if switch_id >= 0:
		left = mini(left, switch_x + C.SWITCH_DOOR_PRESS_BOX.position.x)
		right = maxi(right, switch_x + C.SWITCH_DOOR_PRESS_BOX.end.x)
	return Vector2i(left, right)


func reset_spawn() -> void:
	super.reset_spawn()
	active = true
	pressed = false
	open_ticks = 0
	if _sw_solid != null:
		_sw_solid.reset_spawn()


func layout_ids() -> Array:
	if switch_id >= 0:
		return [id, switch_id]
	return [id]


func visible_parts() -> Array:
	if not near_view:
		return []
	var parts: Array = [{
		"key": get_instance_id(),
		"id": id,
		"x": x - C.SWITCH_DOOR_HALF_W,
		"y": y - C.SWITCH_DOOR_HALF_H,
		"shown": active,
	}]
	if switch_id >= 0:
		parts.append({
			"key": "sw_%d" % get_instance_id(),
			"id": switch_id,
			"x": switch_x,
			"y": switch_y,
			"anim": 1 if pressed else 0,
			"shown": active,
		})
	return parts


func step(level: Node) -> void:
	if not loaded or not active:
		return
	var lv := level as Level
	_step_switch(lv)
	_step_door(lv)
	_step_solid(lv)


func _step_switch(lv: Level) -> void:
	var now_pressed := false
	if switch_id >= 0:
		if _sw_solid != null:
			var sw_d1 := C.SWITCH_DOOR_SW_HALF_W + C.PLATFORM_SOLID_EXTRA_W
			for p: Player in lv.players:
				SolidObject.top_solid(
					_sw_solid, p, sw_d1, C.SWITCH_DOOR_SW_HALF_H,
					C.SWITCH_DOOR_SW_HALF_H + C.PLATFORM_SOLID_EXTRA_D3
				)
		var sw_rect := Rect2i(
			Vector2i(switch_x, switch_y) + C.SWITCH_DOOR_PRESS_BOX.position,
			C.SWITCH_DOOR_PRESS_BOX.size
		)
		for p: Player in lv.players:
			if p.dead or p.drowning or not p.grounded:
				continue
			if _sw_solid != null and _sw_solid.is_standing(p):
				now_pressed = true
				break
			var pbox := Rect2i(
				p.pixel_x() - p.width_radius,
				p.pixel_y() - p.height_radius,
				p.width_radius * 2,
				p.height_radius * 2 + C.SWITCH_DOOR_FEET_MARGIN
			)
			if pbox.intersects(sw_rect):
				now_pressed = true
				break
	if now_pressed and not pressed:
		request_sound(lv, C.SWITCH_DOOR_SOUND)
	pressed = now_pressed


func _step_door(lv: Level) -> void:
	if pressed:
		if open_ticks < C.SWITCH_DOOR_OPEN_TICKS:
			open_ticks += 1
			y = spawn_y - open_ticks * C.SWITCH_DOOR_STEP
	elif open_ticks > 0:
		var next_y := spawn_y - (open_ticks - 1) * C.SWITCH_DOOR_STEP
		if not _blocked_below(lv, next_y):
			open_ticks -= 1
			y = next_y


func _blocked_below(lv: Level, next_y: int) -> bool:
	var next_bottom := next_y + C.SWITCH_DOOR_HALF_H
	var door_top := y - C.SWITCH_DOOR_HALF_H
	var d1 := C.SWITCH_DOOR_HALF_W + C.PLATFORM_SOLID_EXTRA_W
	for p: Player in lv.players:
		if p.dead or p.drowning or is_standing(p):
			continue
		if absi(p.pixel_x() - x) > d1:
			continue
		var p_head := p.pixel_y() - p.height_radius
		var p_feet := p.pixel_y() + p.height_radius
		if p.pixel_y() > y and next_bottom > p_head and door_top < p_feet:
			return true
	return false


func _step_solid(lv: Level) -> void:
	var d1 := C.SWITCH_DOOR_HALF_W + C.PLATFORM_SOLID_EXTRA_W
	for p: Player in lv.players:
		if _would_squash_under(p, d1):
			continue
		SolidObject.solid_always(
			self, p, d1, C.SWITCH_DOOR_HALF_H,
			C.SWITCH_DOOR_HALF_H + C.PLATFORM_SOLID_EXTRA_D3
		)


func _would_squash_under(p: Player, d1: int) -> bool:
	if not p.grounded or is_standing(p) or p.pixel_y() <= y:
		return false
	if absi(p.pixel_x() - x) > d1:
		return false
	return (y + C.SWITCH_DOOR_HALF_H) > (p.pixel_y() - p.height_radius)
