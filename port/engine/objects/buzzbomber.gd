class_name Buzzbomber
extends Badnik
## Buzzbomber de Final Fall (Badnik_Buzzbomber, eventos #1262-1283). Bloque A9.
##
## Original:
##   - Vuela horizontalmente a +-3 px/frame (C = x0) y gira al pasar C +- 320.
##   - En patrulla (A == 0), calcula D = (bx - px) - (by - py) sin valor
##     absoluto (#1270). Si el jugador más cercano está delante y debajo con
##     D < 4 (#1271-1272), se detiene a disparar (A = 1, anim6).
##   - Al terminar la pausa (BUZZ_FIRE_PAUSE) dispara una bala en (+-12, +20)
##     que avanza (+-2, +2) px/frame y pasa a A = 2 (sigue volando sin volver a
##     disparar hasta girar en C +- 320).

enum State { PATROL, FIRING, AFTER_FIRE }

var center_x := 0
var dir := -1
var state := State.PATROL
var fire_timer := 0


static func create(p_id: int, p_name: String, px: int, py: int) -> Buzzbomber:
	var b := Buzzbomber.new()
	b.setup(p_id, p_name, px, py, C.BUZZ_TOUCH_HW, C.BUZZ_TOUCH_HH)
	b.center_x = px
	b.facing_left = true
	return b


func _think(level: Node) -> void:
	if state == State.FIRING:
		fire_timer += 1
		if fire_timer >= C.BUZZ_FIRE_PAUSE:
			var shot := BadnikProjectile.create("buzzbomber_shot",
				x + dir * C.BUZZ_SHOT_DX, y + C.BUZZ_SHOT_DY,
				dir * C.BUZZ_SHOT_SPEED, C.BUZZ_SHOT_SPEED, 0,
				C.BUZZ_SHOT_HALF, C.BUZZ_SHOT_HALF)
			shot.destroy_on_hit = false
			shot.source = self
			spawn(level, shot)
			state = State.AFTER_FIRE
			fire_timer = 0
		return

	x_sub += dir * C.BUZZ_SPEED
	x = x_sub >> C.SUBPIXEL_SHIFT
	facing_left = dir < 0

	if (dir < 0 and x <= center_x - C.BUZZ_RANGE) \
			or (dir > 0 and x >= center_x + C.BUZZ_RANGE):
		dir = -dir
		facing_left = dir < 0
		state = State.PATROL
		return

	if state == State.PATROL:
		var p := nearest_player(level)
		if p != null:
			var d := (x - p.pixel_x()) - (y - p.pixel_y())
			var ahead := (p.pixel_x() - x) * dir
			var below := p.pixel_y() - y
			if ahead > 0 and below > 0 and d < C.BUZZ_FIRE_TOLERANCE:
				state = State.FIRING
				fire_timer = 0


func _reset_state() -> void:
	dir = -1
	facing_left = true
	state = State.PATROL
	fire_timer = 0
