class_name FlightPlayer
extends Node
## Simulación de jugador en nivel de vuelo sin terreno (A93).
##
## No hereda de Player ni conoce el dibujo ni el nombre de la zona. Trabaja a
## 60 ticks fijos con posiciones en subpíxeles (1/256 de px) y lee su entrada
## de una InputSource con un único poll() por tick (regla 6d). Todas las
## constantes físicas viven en PhysicsConstants.

signal control_gained
signal boost_started

enum State { ENTERING, ACTIVE }

var input_source: InputSource = null
var state: int = State.ENTERING

## Posición base en subpíxeles (1/256 de píxel). El balanceo no modifica y_sub.
var x_sub: int = PhysicsConstants.FLIGHT_ENTRY_START_X_PX * PhysicsConstants.SUBPIXELS_PER_PIXEL
var y_sub: int = PhysicsConstants.FLIGHT_ENTRY_Y_PX * PhysicsConstants.SUBPIXELS_PER_PIXEL
## Velocidades en subpíxeles por tick.
var xsp_sub: int = 0
var ysp_sub: int = 0
## Empuje externo en X (subpíxeles/tick) para peligros y jefe (A94/A95).
## Suma a la velocidad horizontal y el límite izquierdo (x = 20) lo pone a 0.
var external_push_x_sub: int = 0

## Contador de impulso (30 -> 0). Mientras sea > 0 no hay control horizontal.
var boost_timer: int = 0
## Ángulo entero de balanceo en grados [0..359], avanza +3 por tick.
var bob_angle_deg: int = 0
## Dirección vertical pedida en el último tick (-1 arriba, 0 nada, +1 abajo),
## leída por la presentación para inclinar el sprite sin duplicar la entrada.
var vertical_input: int = 0
## Temporizador de golpe (para A94; > 0 muestra animación 1 en presentación).
var hurt_timer: int = 0

## Estado de HUD (interfaz mínima compartida con LevelHud).
var score: int = 0
var act_time: int = 0
var rings: int = PhysicsConstants.FLIGHT_START_RINGS
var lives: int = PhysicsConstants.FLIGHT_START_LIVES
var is_super: bool = true

## Último InputState leído (útil para diagnóstico y pruebas).
var last_input: InputState = InputState.new()


func reset_entry() -> void:
	state = State.ENTERING
	x_sub = PhysicsConstants.FLIGHT_ENTRY_START_X_PX * PhysicsConstants.SUBPIXELS_PER_PIXEL
	y_sub = PhysicsConstants.FLIGHT_ENTRY_Y_PX * PhysicsConstants.SUBPIXELS_PER_PIXEL
	xsp_sub = 0
	ysp_sub = 0
	external_push_x_sub = 0
	boost_timer = 0
	bob_angle_deg = 0
	vertical_input = 0
	hurt_timer = 0
	score = 0
	act_time = 0
	rings = PhysicsConstants.FLIGHT_START_RINGS
	lives = PhysicsConstants.FLIGHT_START_LIVES
	last_input = InputState.new()


## Posición X en píxeles (punto flotante desde subpíxeles).
func x_px() -> float:
	return float(x_sub) / float(PhysicsConstants.SUBPIXELS_PER_PIXEL)


## Posición Y base en píxeles (sin balanceo).
func y_px() -> float:
	return float(y_sub) / float(PhysicsConstants.SUBPIXELS_PER_PIXEL)


## Desplazamiento vertical de balanceo en píxeles: 4 * sin(a).
func bob_offset_px() -> float:
	return float(PhysicsConstants.FLIGHT_BOB_AMPLITUDE_PX) * sin(deg_to_rad(float(bob_angle_deg)))


## Posición Y para dibujo y colisión (base + balanceo).
func collision_y_px() -> float:
	return y_px() + bob_offset_px()


## Interfaz mínima de efectos activos para LevelHud.
func hud_active_effects() -> Array[String]:
	var out: Array[String] = []
	if is_super:
		out.append("super")
	return out


## Avanza un tick de física (60 Hz) dentro de los límites de view_size.
func tick(view_size: Vector2i) -> void:
	var inp := input_source.poll() if input_source != null else InputState.new()
	last_input = inp
	bob_angle_deg = (bob_angle_deg + PhysicsConstants.FLIGHT_BOB_DEG_PER_TICK) % 360
	if hurt_timer > 0:
		hurt_timer -= 1

	if state == State.ENTERING:
		vertical_input = 0
		_step_entry()
		return

	act_time += 1
	_step_active(inp, view_size)


func _step_entry() -> void:
	var target_x := PhysicsConstants.FLIGHT_ENTRY_TARGET_X_SUB
	var remaining := target_x - x_sub
	if remaining <= 0:
		x_sub = target_x
		xsp_sub = 0
		state = State.ACTIVE
		control_gained.emit()
		return

	var decel := PhysicsConstants.FLIGHT_ENTRY_DECEL_SUB
	var stop_dist := 0
	if xsp_sub > 0:
		stop_dist = int((xsp_sub * (xsp_sub + decel)) / (2 * decel))
	if xsp_sub > 0 and remaining <= stop_dist:
		xsp_sub = maxi(decel, xsp_sub - decel)
	else:
		xsp_sub = PhysicsConstants.FLIGHT_ENTRY_SPEED_SUB

	x_sub += mini(xsp_sub, remaining)
	if x_sub >= target_x:
		x_sub = target_x
		xsp_sub = 0
		state = State.ACTIVE
		control_gained.emit()


func _step_active(inp: InputState, view_size: Vector2i) -> void:
	# 1. Vertical: arriba -2, abajo +2, nada o ambas 0; aceleración 0,1875/tick.
	var target_y := PhysicsConstants.FLIGHT_TARGET_Y_IDLE
	if inp.up and not inp.down:
		target_y = PhysicsConstants.FLIGHT_TARGET_Y_UP
		vertical_input = -1
	elif inp.down and not inp.up:
		target_y = PhysicsConstants.FLIGHT_TARGET_Y_DOWN
		vertical_input = 1
	else:
		vertical_input = 0
	ysp_sub = _approach(ysp_sub, target_y, PhysicsConstants.FLIGHT_ACCEL_Y)

	# 2. Impulso: salto recién pulsado con x < 160 inicia 30 ticks sin control X.
	if boost_timer == 0 and inp.jump_pressed and x_sub < PhysicsConstants.FLIGHT_BOOST_MAX_X_SUB:
		boost_timer = PhysicsConstants.FLIGHT_BOOST_DURATION
		xsp_sub = 0
		boost_started.emit()

	var move_x := 0
	if boost_timer > 0:
		boost_timer -= 1
		move_x = _boost_step_speed(boost_timer)
		if boost_timer == 0:
			xsp_sub = 0
	else:
		var target_x := PhysicsConstants.FLIGHT_TARGET_X_IDLE
		if inp.right and not inp.left:
			target_x = PhysicsConstants.FLIGHT_TARGET_X_RIGHT
		elif inp.left and not inp.right:
			target_x = PhysicsConstants.FLIGHT_TARGET_X_LEFT
		xsp_sub = _approach(xsp_sub, target_x, PhysicsConstants.FLIGHT_ACCEL_X)
		move_x = xsp_sub

	x_sub += move_x + external_push_x_sub
	y_sub += ysp_sub

	# 3. Límites de pantalla: al llegar, la velocidad de ese eje pasa a 0.
	# El límite izquierdo (x = 20) también pone fin al empuje externo.
	var min_x := PhysicsConstants.FLIGHT_BOUND_LEFT_PX * PhysicsConstants.SUBPIXELS_PER_PIXEL
	var max_x := (view_size.x - PhysicsConstants.FLIGHT_BOUND_RIGHT_MARGIN_PX) * PhysicsConstants.SUBPIXELS_PER_PIXEL
	var min_y := PhysicsConstants.FLIGHT_BOUND_TOP_PX * PhysicsConstants.SUBPIXELS_PER_PIXEL
	var max_y := (view_size.y - PhysicsConstants.FLIGHT_BOUND_BOTTOM_MARGIN_PX) * PhysicsConstants.SUBPIXELS_PER_PIXEL

	if x_sub <= min_x:
		x_sub = min_x
		xsp_sub = 0
		external_push_x_sub = 0
	elif x_sub >= max_x:
		x_sub = max_x
		xsp_sub = 0

	if y_sub <= min_y:
		y_sub = min_y
		ysp_sub = 0
	elif y_sub >= max_y:
		y_sub = max_y
		ysp_sub = 0


static func _approach(current: int, target: int, step: int) -> int:
	if current < target:
		return mini(current + step, target)
	if current > target:
		return maxi(current - step, target)
	return current


static func _boost_step_speed(remaining: int) -> int:
	if remaining > PhysicsConstants.FLIGHT_BOOST_T1:
		return PhysicsConstants.FLIGHT_BOOST_SPEED_1
	if remaining > PhysicsConstants.FLIGHT_BOOST_T2:
		return PhysicsConstants.FLIGHT_BOOST_SPEED_2
	if remaining > PhysicsConstants.FLIGHT_BOOST_T3:
		return PhysicsConstants.FLIGHT_BOOST_SPEED_3
	if remaining > PhysicsConstants.FLIGHT_BOOST_T4:
		return PhysicsConstants.FLIGHT_BOOST_SPEED_4
	if remaining > PhysicsConstants.FLIGHT_BOOST_T5:
		return PhysicsConstants.FLIGHT_BOOST_SPEED_5
	return 0
