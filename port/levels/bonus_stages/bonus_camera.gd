class_name BonusCamera
extends RefCounted
## Cámara de las fases de bonus: sigue a un 'target' asignable (un Node2D o
## cualquier objeto con position_px()). Con un BonusFlight como target añade el
## adelanto horizontal y el desplazamiento vertical del original.
## Guía: docs/eventos/bonus-stages.md, §3.1.

const _C := preload("res://engine/physics_constants.gd")

var target: Object
var view_size := Vector2i.ZERO
var stage_size := Vector2i.ZERO
## Adelanto horizontal actual en px (SpecialValues.M).
var lead := 0


func _init(p_target: Object, p_view_size: Vector2i, p_stage_size: Vector2i) -> void:
	target = p_target
	view_size = p_view_size
	stage_size = p_stage_size


## Un tick del adelanto (B1 #56-#61).
func step() -> void:
	var flight := target as BonusFlight
	if flight == null:
		return
	var heading := flight.is_heading_horizontal()
	var fast := flight.speed > _C.BONUS_CAMERA_LEAD_MIN_SPEED
	var toward := flight.horizontal_sign()
	if heading and fast and toward != 0:
		lead = clampi(lead + toward * _C.BONUS_CAMERA_LEAD_STEP_PX,
				-_C.BONUS_CAMERA_LEAD_MAX_PX, _C.BONUS_CAMERA_LEAD_MAX_PX)
	if not fast:
		lead = int(move_toward(lead, 0, _C.BONUS_CAMERA_LEAD_STEP_PX))
	if not heading:
		lead = int(move_toward(lead, 0, _C.BONUS_CAMERA_LEAD_STEP_PX))


## Esquina superior izquierda de la vista, en px de la fase y dentro de ella.
func top_left() -> Vector2i:
	var at := _target_px()
	var flight := target as BonusFlight
	if flight != null:
		at += Vector2i(lead, roundi(sin(deg_to_rad(flight.angle_degrees()))
				* _C.BONUS_CAMERA_VERTICAL_PX))
	var corner := at - view_size / 2
	return corner.clamp(Vector2i.ZERO, (stage_size - view_size).max(Vector2i.ZERO))


func _target_px() -> Vector2i:
	var node := target as Node2D
	if node != null:
		return Vector2i(node.position.floor())
	return target.position_px()
