class_name Asteron
extends Badnik
## Asteron de Final Fall (Asteron 2, eventos #2191-2200). Bloque A9.
##
## Original:
##   - Duerme (flag0 off) hasta que el jugador más cercano entra en +-70 x /
##     +-60 y: activa flag0, apunta hacia el jugador y avanza a velocidad 2
##     ($40 subpíxeles/frame = 0,25 px/frame).
##   - Cada tick con flag0 on suma A += 1; al pasar A > 100 se autodestruye y
##     crea 5 flechas a velocidad 12 ($180 = 1,5 px/frame): arriba, izquierda,
##     derecha, abajo-izquierda (225°) y abajo-derecha (315°).
##   - Contacto (#2194): daña incluso si el jugador rueda, salvo invencibilidad.
##     No se destruye por contacto del jugador (solo explota cuando A > 100).

var armed := false
var fuse := 0
var xsp := 0
var ysp := 0


static func create(p_id: int, p_name: String, px: int, py: int) -> Asteron:
	var a := Asteron.new()
	a.setup(p_id, p_name, px, py, C.ASTERON_TOUCH_HW, C.ASTERON_TOUCH_HH)
	return a


## #2194: daña aunque el jugador ruede, salvo invencibilidad; nunca se destruye
## por contacto.
func touch(p: Player, level: Node) -> bool:
	if not p.invincible:
		PlayerHealth.touch_chk_hurt(p, x, level as Level)
	return false


func _think(level: Node) -> void:
	if not armed:
		var p := nearest_player(level)
		if in_range(p, C.ASTERON_RANGE_X, C.ASTERON_RANGE_Y):
			armed = true
			fuse = 0
			var dx := p.pixel_x() - x
			var dy := p.pixel_y() - y
			if dx != 0:
				facing_left = dx < 0
			if dx != 0 or dy != 0:
				var ang := MdTrig.calc_angle(dx, dy)
				xsp = (C.ASTERON_SPEED * MdTrig.cos_md(ang)) >> 8
				ysp = (C.ASTERON_SPEED * MdTrig.sin_md(ang)) >> 8
			else:
				xsp = 0
				ysp = 0
		return

	x_sub += xsp
	y_sub += ysp
	_sync_pixels()
	fuse += 1
	if fuse > C.ASTERON_FUSE:
		_explode(level)
		destroy()


func _explode(level: Node) -> void:
	var dirs := [
		Vector2i(0, -C.ASTERON_SHOT_SPEED),
		Vector2i(-C.ASTERON_SHOT_SPEED, 0),
		Vector2i(C.ASTERON_SHOT_SPEED, 0),
		Vector2i(-C.ASTERON_SHOT_DIAG, C.ASTERON_SHOT_DIAG),
		Vector2i(C.ASTERON_SHOT_DIAG, C.ASTERON_SHOT_DIAG),
	]
	for d: Vector2i in dirs:
		var arrow := BadnikProjectile.create("asteron_arrow",
			x, y, d.x, d.y, 0, C.ASTERON_SHOT_HALF, C.ASTERON_SHOT_HALF)
		arrow.source = self
		spawn(level, arrow)


func _reset_state() -> void:
	armed = false
	fuse = 0
	xsp = 0
	ysp = 0
