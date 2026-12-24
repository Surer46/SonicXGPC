class_name RotateWheel
extends RefCounted
## Rueda de Rotate Block (A30): cuatro barras que giran alrededor de una
## 'Rotate Hang Position' y de las que el jugador se cuelga.
##   F9 G208 #1908-#1910  los brazos giran 1 grado por tick;
##   G167 #1398           agarre: Player_SensorTopBig toca una barra
##                        (Qualifier:46 = 'Active 4'), cayendo y sin "abajo";
##   G163 #1337           colgado, el jugador sigue a la barra, 28 px debajo;
##   G96 #801-#808        soltarse (PlayerAbilities.hang_step).
## En el original hay una sola rueda que #1910 lleva al ancla cercana al
## jugador; aquí hay una por ancla (docs/DECISIONES.md, A28). Una barra admite a
## varios jugadores: el estado es de cada jugador (Player.hang_wheel), regla 6c.

const C = preload("res://engine/physics_constants.gd")

## id del ancla en el layout.
var id := 0
## Centro de la rueda (posición del ancla).
var center := Vector2i.ZERO
## Ángulo del brazo 0 en grados (sentido horario en pantalla).
var angle_deg := 0


static func create(p_id: int, p_center: Vector2i) -> RotateWheel:
	var w := RotateWheel.new()
	w.id = p_id
	w.center = p_center
	return w


## Un tick: el ángulo sale del reloj del nivel, así que todas las ruedas van en
## fase y giran haya o no jugadores.
func step(tick_count: int) -> void:
	angle_deg = (tick_count * C.ROTATE_STEP_DEG) % C.ROTATE_ANGLE_MOD


## Posición del elemento del brazo arm a radius px del centro. ESTIMADO: Fusion
## trunca a entero.
func arm_point(arm: int, radius: int) -> Vector2i:
	var a := deg_to_rad(angle_deg + arm * C.ROTATE_ARM_SPREAD_DEG)
	return Vector2i(int(center.x + cos(a) * radius), int(center.y + sin(a) * radius))


## Barra de la que se cuelga en el brazo arm.
func bar_position(arm: int) -> Vector2i:
	return arm_point(arm, C.ROTATE_HANG_RADIUS)


## Brazo cuya barra toca el sensor superior de p, o -1.
func touching_arm(p: Player) -> int:
	var sensor := Rect2i(Vector2i(p.pixel_x(), p.pixel_y() + C.ROTATE_SENSOR_OFFSET_Y) - C.ROTATE_SENSOR_HOT,
		C.ROTATE_SENSOR_SIZE)
	for arm in C.ROTATE_ARMS:
		if Rect2i(bar_position(arm) - C.ROTATE_BAR_HOT, C.ROTATE_BAR_SIZE).intersects(sensor):
			return arm
	return -1


## Coloca bajo su barra a un jugador colgado de esta rueda sin reiniciar pos_record.
func carry(p: Player) -> void:
	var bar := bar_position(p.hang_arm)
	p.x_sub = bar.x << C.SUBPIXEL_SHIFT
	p.y_sub = (bar.y + C.ROTATE_HANG_OFFSET_Y) << C.SUBPIXEL_SHIFT
	p.sync_position()


## Para el jugador p después de su paso: lo lleva si ya cuelga; si no, lo
## agarra cuando toca (#1398).
static func update_player(p: Player, wheels: Array) -> void:
	if p.dead or p.hurt or p.drowning or p.control_locked:
		return
	if p.hang_wheel != null:
		(p.hang_wheel as RotateWheel).carry(p)
		return
	# #1398: G > 0 y Player_Input.B (abajo) == 0. ESTIMADO: solo en el aire.
	if p.grounded or p.ysp <= 0 or p.last_input.down:
		return
	for w: RotateWheel in wheels:
		var arm := w.touching_arm(p)
		if arm >= 0:
			p.grab_hang(w, arm)
			w.carry(p)
			return
