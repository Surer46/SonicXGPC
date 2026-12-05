class_name ShooterBot
extends Badnik
## Shooter bot de Final Fall (eventos #1699-1723). Bloque A9.
##
## Original:
##   - Fijo en su posición. Con flag0 apagado y el jugador más cercano en
##     +-120 x / +-130 y, incrementa A cada frame; fuera de rango reinicia A y B.
##   - Al llegar a A >= 120 activa flag0 y dispara una ráfaga de 5 balas en
##     abanico (x_vel -1, -0,5, 0, +0,5, +1 px/frame; y_vel -5 px/frame;
##     gravedad +0,25 px/frame^2), una cada SHOOTER_FIRE_PERIOD ticks en el
##     tick SHOOTER_FIRE_TICK.
##   - Tras la 5ª bala apaga flag0 y pone A = -60 (cooldown de 180 frames).
##   - Daño: regla común de Badnik (en el original #1714 solo daña en suelo;
##     diferencia anotada en la entrega A9).

var firing := false
var wake_count := 0
var shot_index := 0
var fire_timer := 0


static func create(p_id: int, p_name: String, px: int, py: int) -> ShooterBot:
	var s := ShooterBot.new()
	s.setup(p_id, p_name, px, py, C.SHOOTER_TOUCH_HW, C.SHOOTER_TOUCH_HH)
	return s


func _think(level: Node) -> void:
	if not firing:
		var p := nearest_player(level)
		if in_range(p, C.SHOOTER_RANGE_X, C.SHOOTER_RANGE_Y):
			wake_count += 1
			if wake_count >= C.SHOOTER_WAKE_COUNT:
				firing = true
				shot_index = 0
				fire_timer = 0
		else:
			wake_count = 0
			shot_index = 0
		return

	fire_timer += 1
	if fire_timer == C.SHOOTER_FIRE_TICK:
		var xsp: int = C.SHOOTER_SHOT_XSP[shot_index]
		var shot := BadnikProjectile.create("shooter_bullet",
			x, y, xsp, C.SHOOTER_SHOT_YSP, C.SHOOTER_SHOT_GRAVITY,
			C.SHOOTER_SHOT_HALF, C.SHOOTER_SHOT_HALF)
		shot.source = self
		spawn(level, shot)
	if fire_timer >= C.SHOOTER_FIRE_PERIOD:
		fire_timer = 0
		shot_index += 1
		if shot_index >= C.SHOOTER_SHOT_XSP.size():
			firing = false
			wake_count = C.SHOOTER_COOLDOWN
			shot_index = 0


func _reset_state() -> void:
	firing = false
	wake_count = 0
	shot_index = 0
	fire_timer = 0
