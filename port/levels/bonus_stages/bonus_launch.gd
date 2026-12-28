class_name BonusLaunch
extends RefCounted
## Vuelta del aro de lanzamiento de las fases de bonus: simulación pura.
## Guía: docs/eventos/bonus-stages.md, §5.4.
##
## Cada tick va después de los aros. Mientras 'active', el peligro no daña y el
## temporizador del combo no gasta: eso lo leen sus dueños.

signal started
signal finished

const _C := preload("res://engine/physics_constants.gd")

var active := false
## I: ángulo de la vuelta en grados.
var turn_deg := 0
## Escala del personaje y del escudo; mayor que 1 pasa delante de todo.
var scale := 1.0

var _heading_units := 0


func start(flight: BonusFlight) -> void:
	if active:
		return
	active = true
	turn_deg = 0
	_heading_units = flight.angle_units_for(180 if flight.horizontal_sign() < 0 else 0)
	flight.launching = true
	flight.start_boost_animation()
	started.emit()


func step(flight: BonusFlight) -> void:
	if not active:
		return
	# Rumbo y velocidad se sostienen: el rozamiento del vuelo no los gasta.
	flight.angle_units = _heading_units
	flight.speed = _C.BONUS_LAUNCH_SPEED
	turn_deg += _C.BONUS_LAUNCH_ANGLE_STEP
	var lift := sin(deg_to_rad(_C.BONUS_LAUNCH_LIFT_FREQUENCY * turn_deg))
	flight.y_sub -= roundi(lift * _C.BONUS_LAUNCH_LIFT_PX * _C.SUBPIXELS_PER_PIXEL)
	scale = 1.0 + sin(deg_to_rad(turn_deg)) / _C.BONUS_LAUNCH_SCALE_DIVISOR
	if turn_deg >= _C.BONUS_LAUNCH_ANGLE_END:
		active = false
		scale = 1.0
		flight.launching = false
		finished.emit()
