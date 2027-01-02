extends ZoneObject
## Pilar aplastante (`Active 63`; A1 #312-#313, #1497-#1503; A2 #114-#115, #1321-#1327).
##
## Ciclo de 251 ticks (AltVal A = 0..250):
## - A < 121: sube 0,5 px/tick (60,5 px en 121 ticks).
## - 121..180: pausa arriba (60 ticks).
## - 181..195: cae 4 px/tick (60 px en 15 ticks).
## - A == 195 tras incrementar: suena `45` si algún jugador está a < 250 px en X e Y.
## - A >= 196: fija Y en `spawn_y` (pausa abajo hasta A > 250 -> A = 0).
##
## Sólido (`SolidObject.solid_always`). Si la cara inferior alcanza la cabeza de
## un jugador apoyado (`grounded`), lo aplasta y mata (también a Super e
## invencible); si está en el aire, le hace daño normal.

const TRIGGER_TYPES: Array[String] = []
const OBJECT_NAME := "Active 63"

## Alterable A: contador del ciclo (0..251).
var phase := 0
## Alterable B en subpíxeles (1/256 px).
var y_sub := 0


static func claim(inert: Array, _params: Dictionary, _p_act := 1) -> Array:
	var out: Array = []
	for e: Dictionary in inert.duplicate():
		if str(e["object"]) != OBJECT_NAME:
			continue
		var o := new()
		o.id = int(e["id"])
		o.object_name = OBJECT_NAME
		o.kind = str(e.get("kind", "platform"))
		o.spawn_x = int(e["x"]) + C.CRUSHING_PILLAR_HOTSPOT_OFFSET.x
		o.spawn_y = int(e["y"]) + C.CRUSHING_PILLAR_HOTSPOT_OFFSET.y
		o.width_pixels = C.CRUSHING_PILLAR_HALF_W
		o.reset_spawn()
		inert.erase(e)
		out.append(o)
	return out


func gone_is_static() -> bool:
	return true


func draw_range_x() -> Vector2i:
	return Vector2i(spawn_x - C.CRUSHING_PILLAR_HALF_W, spawn_x + C.CRUSHING_PILLAR_HALF_W)


func reset_spawn() -> void:
	super.reset_spawn()
	phase = 0
	y_sub = spawn_y << C.SUBPIXEL_SHIFT


func visible_parts() -> Array:
	if not near_view:
		return []
	return [{
		"key": get_instance_id(),
		"id": id,
		"x": x - C.CRUSHING_PILLAR_HOTSPOT_OFFSET.x,
		"y": y - C.CRUSHING_PILLAR_HOTSPOT_OFFSET.y,
		"shown": active,
	}]


func step(level: Node) -> void:
	if not loaded or not active:
		return
	var lv := level as Level
	_step_cycle(lv)
	_step_players(lv)


func _step_cycle(lv: Level) -> void:
	if phase < C.CRUSHING_PILLAR_RISE_END:
		y_sub -= C.CRUSHING_PILLAR_RISE_SUB
	elif phase > C.CRUSHING_PILLAR_FALL_START and phase < C.CRUSHING_PILLAR_FALL_END:
		y_sub += C.CRUSHING_PILLAR_FALL_SUB
	elif phase >= C.CRUSHING_PILLAR_FALL_END:
		y_sub = spawn_y << C.SUBPIXEL_SHIFT
	if phase > C.CRUSHING_PILLAR_CYCLE_END:
		phase = 0
	y = y_sub >> C.SUBPIXEL_SHIFT
	phase += 1
	if phase == C.CRUSHING_PILLAR_SLAM_TICK:
		var hx := x - C.CRUSHING_PILLAR_HOTSPOT_OFFSET.x
		var hy := y - C.CRUSHING_PILLAR_HOTSPOT_OFFSET.y
		for p: Player in lv.players:
			if absi(hx - p.pixel_x()) < C.CRUSHING_PILLAR_SOUND_RANGE \
					and absi(hy - p.pixel_y()) < C.CRUSHING_PILLAR_SOUND_RANGE:
				request_sound(lv, C.CRUSHING_PILLAR_SOUND)
				break


func _step_players(lv: Level) -> void:
	var d1 := C.CRUSHING_PILLAR_HALF_W + C.PLATFORM_SOLID_EXTRA_W
	for p: Player in lv.players:
		if _hits_underside(p):
			if p.grounded:
				PlayerHealth.kill(p)
				continue
			PlayerHealth.touch_chk_hurt(p, x, lv)
			if p.hurt or p.dead:
				continue
		SolidObject.solid_always(
			self, p, d1, C.CRUSHING_PILLAR_HALF_H,
			C.CRUSHING_PILLAR_HALF_H + C.PLATFORM_SOLID_EXTRA_D3
		)


## A1 #312-#313 / A2 #114-#115: `Player_SensorTopBig` tocando la cara inferior.
func _hits_underside(p: Player) -> bool:
	if p.dead or p.drowning or is_standing(p) or p.pixel_y() <= y:
		return false
	var dist_x := (C.CRUSHING_PILLAR_HALF_W + p.width_radius) - absi(p.pixel_x() - x)
	if dist_x <= 0:
		return false
	var head := p.pixel_y() - p.height_radius
	var bottom := y + C.CRUSHING_PILLAR_HALF_H
	if head > bottom or head < y - C.CRUSHING_PILLAR_HALF_H:
		return false
	var dist_y := bottom - head
	return dist_x > dist_y
