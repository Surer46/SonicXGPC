class_name BouncyRabbit
extends BouncyRabbitBase
## Conejo adulto (bounceyrabbit; A1 #1682-#1700, A2 #1916-#1934). Bloque A372.
##
## Comparte el movimiento con BouncyRabbitBase con su propia caja de contacto
## (imagen 3456: 21 x 31, hotspot 12, 30) y su propio azar (defecto 9).


static func create(p_id: int, p_name: String, px: int, py: int) -> BouncyRabbit:
	var r := BouncyRabbit.new()
	r.setup(p_id, p_name, px, py, C.RABBIT_TOUCH_HW, C.RABBIT_TOUCH_HH)
	r._y_radius = C.RABBIT_Y_RADIUS
	return r
