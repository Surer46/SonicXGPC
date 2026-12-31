extends ZoneObject
## Plataforma inclinable (`specialplatform`). Guía: wood-works-objetos.md §9
## (A2 #68-#89).
##
## (x, y) es el centro (hotspot). Se pisa solo por arriba; su superficie es la
## recta girada que pasa por el centro. El ángulo crece en sentido antihorario,
## como en Fusion: con A > 0 baja el lado izquierdo (ESTIMADO: es el único
## sentido en que el peso hunde el lado del jugador).

enum Mode { RETURN, SOFT_LEFT, SOFT_RIGHT, STRONG_LEFT, STRONG_RIGHT }

const TRIGGER_TYPES: Array[String] = []
const OBJECT_NAME := "specialplatform"

## A y B en veinteavos de grado.
var tilt := 0
var spin := 0
## ESTIMADO: las banderas 1-5 son excluyentes; con |dx| justo en 5 o 20 se
## conserva la anterior.
var mode := Mode.RETURN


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


func angle_degrees() -> float:
	return float(tilt) / C.TILT_UNITS_PER_DEGREE


func reset_spawn() -> void:
	super.reset_spawn()
	tilt = 0
	spin = 0
	mode = Mode.RETURN


func step(level: Node) -> void:
	if not loaded:
		return
	var stood := false
	for p: Player in level.players:
		var was := is_standing(p)
		var falling := not p.grounded and p.ysp > 0
		_contact(p)
		if not is_standing(p):
			continue
		stood = true
		var dx := x - p.pixel_x()
		if not was and falling:
			_land(dx)
		else:
			_weigh(dx)
	if not stood:
		mode = Mode.RETURN
	_update_spin()
	_update_tilt(stood)


## Plataforma de una cara a la altura que tiene la recta bajo el jugador.
func _contact(p: Player) -> void:
	var radians := deg_to_rad(angle_degrees())
	var half := roundi(C.TILT_HALF_W * absf(cos(radians)))
	var reach := roundi(C.TILT_HALF_W * absf(sin(radians)))
	var drop := 0
	if half > 0:
		drop = clampi(roundi((x - p.pixel_x()) * tan(radians)), -reach, reach)
	var center := y
	y += drop
	SolidObject.top_solid(self, p, half, C.TILT_HALF_H, C.TILT_HALF_H)
	y = center


## #68-#71; dx = plataforma - jugador.
func _land(dx: int) -> void:
	mode = Mode.SOFT_LEFT
	var far := absi(dx)
	if far >= C.TILT_IMPULSE_FAR_DX:
		spin = signi(dx) * C.TILT_IMPULSE_FAR
	elif far > C.TILT_IMPULSE_NEAR_DX:
		spin = signi(dx) * C.TILT_IMPULSE_NEAR


## #72-#76; dx = plataforma - jugador.
func _weigh(dx: int) -> void:
	if dx >= C.TILT_STRONG_DX:
		mode = Mode.STRONG_RIGHT
	elif dx <= -C.TILT_STRONG_DX:
		mode = Mode.STRONG_LEFT
	elif dx > C.TILT_SOFT_DX and dx < C.TILT_STRONG_DX:
		mode = Mode.SOFT_RIGHT
	elif dx < -C.TILT_SOFT_DX and dx > -C.TILT_STRONG_DX:
		mode = Mode.SOFT_LEFT
	elif absi(dx) < C.TILT_SOFT_DX:
		mode = Mode.RETURN


## #79-#85.
func _update_spin() -> void:
	match mode:
		Mode.RETURN:
			if tilt < -C.TILT_LEVEL_ANGLE and spin < C.TILT_MAX_SPEED:
				spin += C.TILT_RETURN_ACCEL
			elif tilt > C.TILT_LEVEL_ANGLE and spin > -C.TILT_MAX_SPEED:
				spin -= C.TILT_RETURN_ACCEL
			elif absi(tilt) < C.TILT_LEVEL_ANGLE:
				tilt = 0
				spin = 0
		Mode.STRONG_LEFT:
			if spin > -C.TILT_MAX_SPEED:
				spin -= C.TILT_STRONG_ACCEL
		Mode.STRONG_RIGHT:
			if spin < C.TILT_MAX_SPEED:
				spin += C.TILT_STRONG_ACCEL
		Mode.SOFT_LEFT:
			if spin > -C.TILT_MAX_SPEED:
				spin -= C.TILT_SOFT_ACCEL
		Mode.SOFT_RIGHT:
			if spin < C.TILT_MAX_SPEED:
				spin += C.TILT_SOFT_ACCEL


## #86, #88, #89.
func _update_tilt(stood: bool) -> void:
	if absi(tilt) < C.TILT_MAX_ANGLE:
		tilt = clampi(tilt + spin, -C.TILT_MAX_ANGLE, C.TILT_MAX_ANGLE)
	if absi(tilt) >= C.TILT_MAX_ANGLE and not stood:
		tilt -= signi(tilt) * C.TILT_UNLOCK_SPEED


func visible_parts() -> Array:
	return [{"key": get_instance_id(), "id": id, "x": x, "y": y, "shown": active,
		"angle": angle_degrees()}]
