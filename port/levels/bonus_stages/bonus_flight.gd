class_name BonusFlight
extends RefCounted
## Vuelo libre del jugador en las fases de bonus: simulación pura, un
## InputState por tick (regla 6d). No usa la física de los actos.
## Guía: docs/eventos/bonus-stages.md, §1.3, §1.4 y §3.
##
## Posición en subpíxeles (y crece hacia abajo). Velocidad en centésimas de
## px/tick. Ángulo en 1/300 de grado, para que el giro 2 + v/3 sea exacto
## (0 = derecha, 90 = abajo).

## Se pulsó el acelerón este tick (sonido y combo los decide quien escuche).
signal boosted

const ANIM_FLY := 0
const ANIM_BOOST := 1

const _C := preload("res://engine/physics_constants.gd")
const _ANGLE_UNITS_PER_DEG := (
		_C.BONUS_FLIGHT_TURN_SPEED_DIVISOR * _C.BONUS_FLIGHT_SPEED_UNIT)
const _FULL_TURN := 360 * _ANGLE_UNITS_PER_DEG

## Rectángulo jugable en px: sus bordes son los cuatro 'Boundary' de la fase.
var area := Rect2i()
var x_sub := 0
var y_sub := 0
var speed: int = _C.BONUS_FLIGHT_START_SPEED
var angle_units: int = _C.BONUS_FLIGHT_START_ANGLE_DEG * _ANGLE_UNITS_PER_DEG
var anim := ANIM_FLY
## Ticks que lleva la animación actual de acelerón.
var anim_ticks := 0
var ticks := 0
## Quita el control fuera de la intro (victoria).
var controls_locked := false
## En la vuelta del aro de lanzamiento (BonusLaunch), también sin control.
var launching := false
## Fuera del rectángulo jugable tras el último tick.
var outside_area := false
## Se alejó demasiado: la fase está perdida. No se vuelve a false.
var too_far := false

var _boost_anim_length := 0


## 'start_px' es el inicio del personaje según stages.json, en px.
## 'boost_anim_length' son los ticks que dura la animación de acelerón.
func _init(p_area: Rect2i, start_px: Vector2i, boost_anim_length: int) -> void:
	area = p_area
	x_sub = start_px.x * _C.SUBPIXELS_PER_PIXEL
	y_sub = start_px.y * _C.SUBPIXELS_PER_PIXEL
	_boost_anim_length = boost_anim_length


## Orden de los eventos del original: avanzar con el rumbo y la velocidad del
## tick anterior (#23), girar (#174), acelerar (#177), frenar (#183), rozar
## (#184) y animar (#185).
func step(input: InputState) -> void:
	ticks += 1
	_move()
	if has_control():
		_turn(input)
		if input.jump_pressed:
			_boost()
		if input.down and speed > _C.BONUS_FLIGHT_BRAKE_MIN_SPEED:
			speed -= _C.BONUS_FLIGHT_BRAKE
	if speed > _C.BONUS_FLIGHT_FRICTION_MIN_SPEED:
		speed -= _C.BONUS_FLIGHT_FRICTION
	_advance_animation()
	_check_area()


func has_control() -> bool:
	return ticks > _C.BONUS_FLIGHT_INTRO_TICKS and not controls_locked and not launching


## Un ángulo en grados en las unidades de 'angle_units'.
func angle_units_for(degrees: int) -> int:
	return degrees * _ANGLE_UNITS_PER_DEG


func position_px() -> Vector2i:
	return Vector2i(x_sub >> _C.SUBPIXEL_SHIFT, y_sub >> _C.SUBPIXEL_SHIFT)


## Grados en [0, 360). El dibujo rota el sprite -a.
func angle_degrees() -> float:
	return float(angle_units) / _ANGLE_UNITS_PER_DEG


func start_boost_animation() -> void:
	anim = ANIM_BOOST
	anim_ticks = 0


## Rumbo «horizontal» de los aros; si no, es «vertical».
func is_heading_horizontal() -> bool:
	var a := angle_degrees()
	return (a < _C.BONUS_FLIGHT_HEADING_LOW_DEG or a > _C.BONUS_FLIGHT_HEADING_HIGH_DEG
			or (a > _C.BONUS_FLIGHT_HEADING_BACK_MIN_DEG
					and a < _C.BONUS_FLIGHT_HEADING_BACK_MAX_DEG))


## +1 hacia la derecha, -1 hacia la izquierda, 0 en la vertical exacta.
func horizontal_sign() -> int:
	var a := angle_degrees()
	if a < _C.BONUS_FLIGHT_SIGN_RIGHT_DEG or a > _C.BONUS_FLIGHT_SIGN_LEFT_DEG:
		return 1
	if a > _C.BONUS_FLIGHT_SIGN_RIGHT_DEG and a < _C.BONUS_FLIGHT_SIGN_LEFT_DEG:
		return -1
	return 0


func _move() -> void:
	var radians := deg_to_rad(angle_degrees())
	var distance := float(speed * _C.SUBPIXELS_PER_PIXEL) / _C.BONUS_FLIGHT_SPEED_UNIT
	x_sub += roundi(cos(radians) * distance)
	y_sub += roundi(sin(radians) * distance)


func _turn(input: InputState) -> void:
	var turn := _C.BONUS_FLIGHT_TURN_BASE_DEG * _ANGLE_UNITS_PER_DEG + speed
	var direction := int(input.right) - int(input.left)
	angle_units = posmod(angle_units + direction * turn, _FULL_TURN)


func _boost() -> void:
	if speed >= _C.BONUS_FLIGHT_BOOST_THRESHOLD:
		speed = _C.BONUS_FLIGHT_BOOST_SPEED
	else:
		speed += _C.BONUS_FLIGHT_BOOST_ADD
	start_boost_animation()
	boosted.emit()


func _advance_animation() -> void:
	if anim != ANIM_BOOST:
		return
	if anim_ticks >= _boost_anim_length:
		anim = ANIM_FLY
		anim_ticks = 0
	else:
		anim_ticks += 1


func _check_area() -> void:
	var at := position_px()
	outside_area = (at.x < area.position.x or at.x > area.end.x
			or at.y < area.position.y or at.y > area.end.y)
	if ticks <= _C.BONUS_AREA_WARNING_TICKS:
		return
	var margin_x := _C.BONUS_AREA_FAIL_MARGIN_X_PX
	var margin_y := _C.BONUS_AREA_FAIL_MARGIN_Y_PX
	if (at.x < area.position.x - margin_x or at.x > area.end.x + margin_x
			or at.y < area.position.y - margin_y or at.y > area.end.y + margin_y):
		too_far = true
