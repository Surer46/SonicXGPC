class_name Crabmeat
extends Badnik
## Crabmeat de Final Fall (Badnik_Crabmeat, eventos #1295-1321). Bloque A9.
##
## Original:
##   - Camina horizontalmente a B = +-1 px/frame (C += B, empieza con B = 1).
##   - Al pasar sus límites (D/E de Limiter) o perder el suelo (TileSensor),
##     invierte B y entra en pausa (A = 1, anim6).
##   - Durante la pausa (#1308-1311), si el jugador más cercano está a menos de
##     220 px en x, pone G = 70 (una vez por pausa); G baja 1 por tick y
##     dispara un par de bolas en (+-13, -5) cada frame mientras G va de 9 a 1
##     (9 pares seguidos, trayectoria de misil de Crabmeat de S1).
##   - Al terminar la pausa (CRAB_PAUSE_TICKS) vuelve a caminar.

var dir := 1
var limit_left := -1
var limit_right := -1
var pause_timer := 0
var armed_this_pause := false
var fire_counter := 0


static func create(p_id: int, p_name: String, px: int, py: int,
		p_limit_left := -1, p_limit_right := -1) -> Crabmeat:
	var c := Crabmeat.new()
	c.setup(p_id, p_name, px, py, C.CRAB_TOUCH_HW, C.CRAB_TOUCH_HH)
	c.limit_left = p_limit_left
	c.limit_right = p_limit_right
	c.facing_left = false
	return c


func paused() -> bool:
	return pause_timer > 0


func _think(level: Node) -> void:
	if pause_timer > 0:
		pause_timer += 1
		if pause_timer > C.CRAB_PAUSE_TICKS:
			pause_timer = 0
			armed_this_pause = false
	if pause_timer == 0:
		var prev_x_sub := x_sub
		var prev_x := x
		x_sub += dir * C.CRAB_SPEED
		x = x_sub >> C.SUBPIXEL_SHIFT
		facing_left = dir < 0

		var hit_limit := (limit_left >= 0 and dir < 0 and x <= limit_left) \
			or (limit_right >= 0 and dir > 0 and x >= limit_right)
		var on_floor := stick_to_floor(level, C.CRAB_Y_RADIUS)
		if hit_limit or not on_floor:
			if not on_floor:
				x_sub = prev_x_sub
				x = prev_x
			dir = -dir
			facing_left = dir < 0
			pause_timer = 1
			armed_this_pause = false

	# #1308: una vez por pausa, con jugador a < 220 px en x -> G = 70.
	if pause_timer > 0 and not armed_this_pause:
		var p := nearest_player(level)
		if p != null and absi(x - p.pixel_x()) < C.CRAB_FIRE_RANGE_X:
			fire_counter = C.CRAB_FIRE_COUNTDOWN
			armed_this_pause = true

	# #1310-1311: G baja 1 por tick; mientras 0 < G < 10 dispara un par por frame.
	if fire_counter > 0:
		fire_counter -= 1
		if fire_counter > 0 and fire_counter < C.CRAB_FIRE_BURST_END:
			_fire(level)


func _fire(level: Node) -> void:
	var left_shot := BadnikProjectile.create("crabmeat_shot",
		x - C.CRAB_SHOT_DX, y + C.CRAB_SHOT_DY,
		-C.CRAB_SHOT_XSP, C.CRAB_SHOT_YSP, C.CRAB_SHOT_GRAVITY,
		C.CRAB_SHOT_HALF, C.CRAB_SHOT_HALF)
	left_shot.source = self
	spawn(level, left_shot)
	var right_shot := BadnikProjectile.create("crabmeat_shot",
		x + C.CRAB_SHOT_DX, y + C.CRAB_SHOT_DY,
		C.CRAB_SHOT_XSP, C.CRAB_SHOT_YSP, C.CRAB_SHOT_GRAVITY,
		C.CRAB_SHOT_HALF, C.CRAB_SHOT_HALF)
	right_shot.source = self
	spawn(level, right_shot)


func _reset_state() -> void:
	dir = 1
	facing_left = false
	pause_timer = 0
	armed_this_pause = false
	fire_counter = 0
