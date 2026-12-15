class_name Butterfly
extends Badnik
## Butterfly de Final Fall (eventos #1666-1688). Bloque A9.
##
## Original:
##   - Duerme hasta que el jugador más cercano entra en +-170 x / +-130 y.
##   - Al despertar persigue al jugador más cercano con velocidad inicial 1
##     ($20 subpíxeles/frame = 0,125 px/frame), subiendo +1 cada 3 frames
##     (50 ms a 60 Hz, #1680) hasta el tope 10 ($140 subpíxeles/frame = 1,25 px/frame).
##   - Si el jugador más cercano sale de +-180 x / +-150 y, vuelve a dormir
##     (velocidad 0).
##   - Dirección entera con MdTrig.calc_angle / cos_md / sin_md (determinista).

var chasing := false
## A57: #1678, animación 6 (vertical, aguijón abajo). Se enciende persiguiendo
## con el jugador dentro de BUTTERFLY_ATTACK_X/Y y se apaga al dormirse.
var attacking := false
var speed_level := 0
var speed_timer := 0


static func create(p_id: int, p_name: String, px: int, py: int) -> Butterfly:
	var b := Butterfly.new()
	b.setup(p_id, p_name, px, py, C.BUTTERFLY_TOUCH_HW, C.BUTTERFLY_TOUCH_HH)
	return b


func _think(level: Node) -> void:
	var p := nearest_player(level)
	if not chasing:
		if in_range(p, C.BUTTERFLY_WAKE_X, C.BUTTERFLY_WAKE_Y):
			chasing = true
			speed_level = C.BUTTERFLY_SPEED_START
			speed_timer = 0
		else:
			return
	else:
		if p == null or not in_range(p, C.BUTTERFLY_SLEEP_X, C.BUTTERFLY_SLEEP_Y):
			chasing = false
			attacking = false
			speed_level = 0
			speed_timer = 0
			return
		speed_timer += 1
		if speed_timer >= C.BUTTERFLY_SPEED_PERIOD:
			speed_timer = 0
			if speed_level < C.BUTTERFLY_SPEED_MAX:
				speed_level += 1

	if p != null and in_range(p, C.BUTTERFLY_ATTACK_X, C.BUTTERFLY_ATTACK_Y):
		attacking = true
	var dx := p.pixel_x() - x
	var dy := p.pixel_y() - y
	if dx != 0:
		facing_left = dx < 0
	if dx == 0 and dy == 0:
		return
	var ang := MdTrig.calc_angle(dx, dy)
	var spd := speed_level * C.BUTTERFLY_SPEED_UNIT
	x_sub += (spd * MdTrig.cos_md(ang)) >> C.SUBPIXEL_SHIFT
	y_sub += (spd * MdTrig.sin_md(ang)) >> C.SUBPIXEL_SHIFT
	_sync_pixels()


func _reset_state() -> void:
	chasing = false
	attacking = false
	speed_level = 0
	speed_timer = 0
