extends ZoneObject
## Bloques que caen del Acto 2 (`Active 13` y `Active 17`) hasta su tope
## `Active 15` (y disparador `Trigger` para `Active 17`; A2 #136-#139, #143-#149).
## Guía: docs/eventos/desert-dash-objetos.md §8.
##
## - `Active 13` (7 instancias): cae a +1 px/tick cuando `player.x > left_x`
##   hasta tocar su `Active 15`.
## - `Active 17` (1 instancia): cae a +1 px/tick cuando `player.x < left_x + 15`
##   y `player.y > top_y` (A2 #147), o al tocar `Trigger` (A2 #149, se consume),
##   hasta tocar su `Active 15`.
## - Sólidos (`SolidObject.solid_always`). Si la cara inferior alcanza la cabeza
##   de un jugador apoyado (`grounded`), lo aplasta y mata (también a Super e
##   invencible); si está en el aire, le hace daño normal.

const TRIGGER_TYPES: Array[String] = []
const BLOCK_NAME := "Active 13"
const ALT_BLOCK_NAME := "Active 17"
const STOP_NAME := "Active 15"
const TRIGGER_NAME := "Trigger"

## true para `Active 17`, false para `Active 13`.
var is_alt := false
var falling := false
var stopped := false
var has_stop := false
var stop_rect := Rect2i()
var has_trigger := false
var trigger_rect := Rect2i()
var trigger_used := false


static func claim(inert: Array, _params: Dictionary, p_act := 1) -> Array:
	if p_act != 2:
		return []
	var stops: Array[Rect2i] = []
	var triggers: Array[Rect2i] = []
	var blocks: Array = []
	for e: Dictionary in inert.duplicate():
		var oname := str(e["object"])
		if oname == STOP_NAME:
			stops.append(Rect2i(
				Vector2i(int(e["x"]), int(e["y"])) + C.FALLING_BLOCK_STOP_BOX.position,
				C.FALLING_BLOCK_STOP_BOX.size
			))
			inert.erase(e)
		elif oname == TRIGGER_NAME:
			triggers.append(Rect2i(
				Vector2i(int(e["x"]), int(e["y"])) + C.FALLING_BLOCK_TRIGGER_BOX.position,
				C.FALLING_BLOCK_TRIGGER_BOX.size
			))
			inert.erase(e)
		elif oname == BLOCK_NAME or oname == ALT_BLOCK_NAME:
			blocks.append(e)
			inert.erase(e)
	var out: Array = []
	for e: Dictionary in blocks:
		var o := new()
		o.id = int(e["id"])
		o.object_name = str(e["object"])
		o.kind = str(e.get("kind", "platform"))
		o.is_alt = o.object_name == ALT_BLOCK_NAME
		var raw_x := int(e["x"])
		var raw_y := int(e["y"])
		o.spawn_x = raw_x + C.FALLING_BLOCK_HALF_W
		o.spawn_y = raw_y + C.FALLING_BLOCK_HALF_H
		o.width_pixels = C.FALLING_BLOCK_HALF_W
		o._pair_stop(stops, raw_x, raw_y)
		if o.is_alt and not triggers.is_empty():
			o.has_trigger = true
			o.trigger_rect = triggers[0]
		o.reset_spawn()
		out.append(o)
	return out


func _pair_stop(stops: Array[Rect2i], raw_x: int, raw_y: int) -> void:
	var best_dy := 1 << 30
	var bx0 := raw_x
	var bx1 := raw_x + C.FALLING_BLOCK_HALF_W * 2
	for r: Rect2i in stops:
		if r.end.x <= bx0 or r.position.x >= bx1:
			continue
		var dy := r.position.y - raw_y
		if dy > 0 and dy < best_dy:
			best_dy = dy
			stop_rect = r
			has_stop = true


func gone_is_static() -> bool:
	return true


func mark_obj_gone(camera_x: int, view_width := C_OBJ.OBJ_GONE_BASE_WIDTH) -> void:
	mark_gone_keeping_state(camera_x, view_width)


func draw_range_x() -> Vector2i:
	return Vector2i(spawn_x - C.FALLING_BLOCK_HALF_W, spawn_x + C.FALLING_BLOCK_HALF_W)


func reset_spawn() -> void:
	super.reset_spawn()
	falling = false
	stopped = false
	trigger_used = false


func visible_parts() -> Array:
	if not near_view:
		return []
	return [{
		"key": get_instance_id(),
		"id": id,
		"x": x - C.FALLING_BLOCK_HALF_W,
		"y": y - C.FALLING_BLOCK_HALF_H,
		"shown": active,
	}]


func step(level: Node) -> void:
	if not loaded or not active:
		return
	var lv := level as Level
	_check_activation(lv)
	_step_fall()
	_step_players(lv)


func _check_activation(lv: Level) -> void:
	var left_x := x - C.FALLING_BLOCK_HALF_W
	var top_y := y - C.FALLING_BLOCK_HALF_H
	if is_alt:
		for p: Player in lv.players:
			if p.dead:
				continue
			if has_trigger and not trigger_used \
					and LevelTriggers.player_box(p).intersects(trigger_rect):
				trigger_used = true
				if not stopped:
					falling = true
			if not stopped and not falling \
					and p.pixel_x() < left_x + C.FALLING_BLOCK_ALT_TRIGGER_DX \
					and p.pixel_y() > top_y:
				falling = true
	elif not stopped and not falling:
		for p: Player in lv.players:
			if not p.dead and p.pixel_x() > left_x:
				falling = true
				break


func _step_fall() -> void:
	if not falling or stopped:
		return
	if _touches_stop():
		falling = false
		stopped = true
		return
	y += C.FALLING_BLOCK_STEP
	if _touches_stop():
		falling = false
		stopped = true


func _touches_stop() -> bool:
	if not has_stop:
		return false
	var rect := Rect2i(
		x - C.FALLING_BLOCK_HALF_W, y - C.FALLING_BLOCK_HALF_H,
		C.FALLING_BLOCK_HALF_W * 2, C.FALLING_BLOCK_HALF_H * 2
	)
	return rect.intersects(stop_rect)


func _step_players(lv: Level) -> void:
	var d1 := C.FALLING_BLOCK_HALF_W + C.PLATFORM_SOLID_EXTRA_W
	for p: Player in lv.players:
		if _hits_underside(p):
			if p.grounded:
				PlayerHealth.kill(p)
				continue
			PlayerHealth.touch_chk_hurt(p, x, lv)
			if p.hurt or p.dead:
				continue
		SolidObject.solid_always(
			self, p, d1, C.FALLING_BLOCK_HALF_H,
			C.FALLING_BLOCK_HALF_H + C.PLATFORM_SOLID_EXTRA_D3
		)


## A2 #136-#139: `Player_SensorTopBig` tocando la cara inferior del bloque.
func _hits_underside(p: Player) -> bool:
	if p.dead or p.drowning or is_standing(p) or p.pixel_y() <= y:
		return false
	var dist_x := (C.FALLING_BLOCK_HALF_W + p.width_radius) - absi(p.pixel_x() - x)
	if dist_x <= 0:
		return false
	var head := p.pixel_y() - p.height_radius
	var bottom := y + C.FALLING_BLOCK_HALF_H
	if head > bottom or head < y - C.FALLING_BLOCK_HALF_H:
		return false
	var dist_y := bottom - head
	return dist_x > dist_y
