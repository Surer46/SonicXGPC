class_name BouncyRabbitBaby
extends BouncyRabbitBase
## Conejo pequeño (bounceyrabbitbaby; A1 #1661-#1679, A2 #1895-#1913) y su
## variante de espera fija (bounceyrabbitbabyggg; A2 #321-#335). Bloque A372.


static func create(p_id: int, p_name: String, px: int, py: int) -> BouncyRabbitBaby:
	var r := BouncyRabbitBaby.new()
	r.setup(p_id, p_name, px, py, C.RABBIT_BABY_TOUCH_HW, C.RABBIT_BABY_TOUCH_HH)
	r._y_radius = C.RABBIT_BABY_Y_RADIUS
	return r


## Variante de espera fija > 30 ticks sin azar (A2 #321-#335; imagen 3456).
static func create_ground(p_id: int, p_name: String, px: int, py: int) -> BouncyRabbitBaby:
	var r := BouncyRabbitBaby.new()
	r.setup(p_id, p_name, px, py, C.RABBIT_TOUCH_HW, C.RABBIT_TOUCH_HH)
	r._y_radius = C.RABBIT_Y_RADIUS
	r.fixed_wait = true
	return r
