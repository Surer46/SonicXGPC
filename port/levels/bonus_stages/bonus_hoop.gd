class_name BonusHoop
extends RefCounted
## Aro de las fases de bonus: un sensor invisible y 10 cuentas que giran en
## elipse. Simulación pura. Guía: docs/eventos/bonus-stages.md, §5.3.
##
## Cada tick va después de BonusFlight.step() y antes de BonusLaunch.step().

## El jugador cruzó el aro; 'hoop_type' es el nombre del sensor ('CircleGet'...).
signal crossed(hoop_type: String)

const _C := preload("res://engine/physics_constants.gd")

var hoop_type := ""
var center := Vector2i.ZERO
## Caja del sensor en px, relativa al centro.
var sensor_box := Rect2i()
## D: radio largo en px. Al recogerlo encoge y acaba siendo negativo.
var radius: int = _C.BONUS_HOOP_RADIUS
## C: ángulo común de las cuentas, en grados.
var angle_deg := 0
## Transparencia de las cuentas, de 0 a BONUS_FADE_END.
var fade := 0
var collected := false
## Ya se desvaneció del todo: no queda nada que simular ni dibujar.
var gone := false
## Escala de cada cuenta; fuera del alcance del jugador conserva la última.
var bead_scales := PackedFloat32Array()

var _vertical := true
var _needs_horizontal := true
var _launches := false


## 'rules' es la entrada de 'hoop_types' del sensor en stages.json.
func _init(p_hoop_type: String, rules: Dictionary, p_center: Vector2i,
		p_sensor_box: Rect2i) -> void:
	hoop_type = p_hoop_type
	center = p_center
	sensor_box = p_sensor_box
	_vertical = rules["shape"] == "vertical"
	_needs_horizontal = rules["needs_horizontal"]
	_launches = rules["effect"] == "launch"
	bead_scales.resize(_C.BONUS_HOOP_BEADS)
	bead_scales.fill(1.0)


## Los aros de una fase de stages.json. 'sensor_boxes' da la caja (Rect2i) de
## cada sensor, sacada de su imagen.
static func from_phase(phase: Dictionary, hoop_types: Dictionary,
		sensor_boxes: Dictionary) -> Array[BonusHoop]:
	var hoops: Array[BonusHoop] = []
	for entry: Dictionary in phase["objects"]:
		if entry["kind"] != "hoop":
			continue
		var sensor: String = entry["object"]
		hoops.append(BonusHoop.new(sensor, hoop_types[sensor],
				Vector2i(int(entry["x"]), int(entry["y"])), sensor_boxes[sensor]))
	return hoops


func step(flight: BonusFlight, launch: BonusLaunch) -> void:
	if gone:
		return
	angle_deg = posmod(angle_deg + _C.BONUS_HOOP_ANGLE_STEP_DEG, 360)
	if not collected and _touches(flight):
		_collect(flight, launch)
	if collected:
		_shrink()
	_update_scales(flight.position_px())


## C + E de la cuenta 'index' (0..9), en grados. El dibujo decide con él si va
## delante o detrás del jugador.
func bead_angle_deg(index: int) -> int:
	return posmod(angle_deg + _C.BONUS_HOOP_BEAD_PHASE_DEG * index, 360)


## Posición de la cuenta respecto al centro del aro, en px.
func bead_offset(index: int) -> Vector2:
	var radians := deg_to_rad(bead_angle_deg(index))
	var narrow := float(radius) / _C.BONUS_HOOP_NARROW_DIVISOR
	var radii := Vector2(narrow, radius) if _vertical else Vector2(radius, narrow)
	return Vector2(cos(radians), sin(radians)) * radii


func _touches(flight: BonusFlight) -> bool:
	if _needs_horizontal and not flight.is_heading_horizontal():
		return false
	var at := flight.position_px()
	var player_box := Rect2i(at + _C.BONUS_PLAYER_BOX.position, _C.BONUS_PLAYER_BOX.size)
	var box := Rect2i(center + sensor_box.position, sensor_box.size)
	return player_box.intersects(box)


func _collect(flight: BonusFlight, launch: BonusLaunch) -> void:
	collected = true
	if _launches:
		launch.start(flight)
	else:
		flight.speed = mini(flight.speed + _C.BONUS_HOOP_SPEED_ADD, _C.BONUS_HOOP_SPEED_MAX)
		flight.start_boost_animation()
	crossed.emit(hoop_type)


func _shrink() -> void:
	radius -= _C.BONUS_HOOP_SHRINK_STEP
	if radius <= _C.BONUS_HOOP_FADE_RADIUS:
		fade = mini(fade + _C.BONUS_HOOP_FADE_STEP, _C.BONUS_FADE_END)
		gone = fade >= _C.BONUS_FADE_END


func _update_scales(player: Vector2i) -> void:
	var away := (player - center).abs()
	if away.x > _C.BONUS_HOOP_SCALE_RANGE_PX.x or away.y > _C.BONUS_HOOP_SCALE_RANGE_PX.y:
		return
	for i in _C.BONUS_HOOP_BEADS:
		var radians := deg_to_rad(bead_angle_deg(i))
		# La profundidad va por el eje estrecho de la elipse.
		var depth := cos(radians) if _vertical else sin(radians)
		bead_scales[i] = 1.0 + depth / _C.BONUS_HOOP_SCALE_DIVISOR
