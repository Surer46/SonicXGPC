extends RefCounted
## Bloque A53: PlayerSensors funciona de forma independiente, sin instanciar
## ningún Player, sobre el mapa real del Acto 1 de Final Fall.

const C = preload("res://engine/physics_constants.gd")
const ACT1 := "res://assets/final_fall/collision/act1.json"

static var _act1: LevelCollisionMap = null


static func _map() -> LevelCollisionMap:
	if _act1 == null:
		_act1 = LevelCollisionMap.load_json(ACT1)
	return _act1


func test_player_sensors_sin_player_en_seis_puntos_de_act1() -> Variant:
	var m := _map()
	if m == null:
		return "no cargó %s" % ACT1
	var s := PlayerSensors.new()
	var layer := LevelCollisionMap.Layer.A
	var w := C.SONIC_WIDTH_RADIUS
	var h := C.SONIC_HEIGHT_RADIUS

	# 1. Suelo plano en (5288, 1064).
	var slots: Array[int] = [C.SENSOR_ANGLE_INIT, C.SENSOR_ANGLE_INIT]
	var floor_r := s.check_floor(m, layer, 5288, 1064, w, h, slots)
	if floor_r != Vector3i(0, 0, 0) or slots != [0, 0]:
		return "suelo: %s slots=%s, esperado (0, 0, 0) [0, 0]" % [str(floor_r), str(slots)]

	# 2. Rampa en (9176, 616): sensor derecho más cerca (-3 < 14), ángulo 16.
	slots = [C.SENSOR_ANGLE_INIT, C.SENSOR_ANGLE_INIT]
	var ramp_r := s.check_floor(m, layer, 9176, 616, w, h, slots)
	if ramp_r != Vector3i(-3, 14, 16) or slots != [16, 20]:
		return "rampa: %s slots=%s, esperado (-3, 14, 16) [16, 20]" % [str(ramp_r), str(slots)]

	# 3. Pared izquierda en (2792, 40): sensor suelto E y par izquierdo.
	slots = [C.SENSOR_ANGLE_INIT, C.SENSOR_ANGLE_INIT]
	var lwall_d := s.check_left_wall_dist(m, layer, 2792, 40, slots)
	if lwall_d != 4 or slots[PlayerSensors.SLOT_PRIMARY] != 64:
		return "pared izq: d=%d slot0=%d, esperado 4 y 64" % [lwall_d, slots[PlayerSensors.SLOT_PRIMARY]]
	slots = [C.SENSOR_ANGLE_INIT, C.SENSOR_ANGLE_INIT]
	var lwall_p := s.check_left_ceiling_dist(m, layer, 2792, 40, w, h, slots)
	if lwall_p != Vector3i(-5, -5, 64):
		return "pared izq par: %s, esperado (-5, -5, 64)" % str(lwall_p)

	# 4. Pared derecha en (3528, 40): sensor suelto F y par derecho.
	slots = [C.SENSOR_ANGLE_INIT, C.SENSOR_ANGLE_INIT]
	var rwall_d := s.check_right_wall_dist(m, layer, 3528, 40, slots)
	if rwall_d != 3 or slots[PlayerSensors.SLOT_PRIMARY] != 192:
		return "pared der: d=%d slot0=%d, esperado 3 y 192" % [rwall_d, slots[PlayerSensors.SLOT_PRIMARY]]
	slots = [C.SENSOR_ANGLE_INIT, C.SENSOR_ANGLE_INIT]
	var rwall_p := s.check_right_ceiling_dist(m, layer, 3528, 40, w, h, slots)
	if rwall_p != Vector3i(-6, -6, 192):
		return "pared der par: %s, esperado (-6, -6, 192)" % str(rwall_p)

	# 5. Techo en (9160, 712): sensor izquierdo más cerca (1 < 2), ángulo 117.
	slots = [C.SENSOR_ANGLE_INIT, C.SENSOR_ANGLE_INIT]
	var ceil_r := s.check_ceiling(m, layer, 9160, 712, w, h, slots)
	if ceil_r != Vector3i(1, 2, 117) or slots != [133, 117]:
		return "techo: %s slots=%s, esperado (1, 2, 117) [133, 117]" % [str(ceil_r), str(slots)]

	# 6. Vacío en (328, 168): sin celdas sólidas, ranuras quedan en 255 (marcado).
	slots = [C.SENSOR_ANGLE_INIT, C.SENSOR_ANGLE_INIT]
	var void_f := s.check_floor(m, layer, 328, 168, w, h, slots)
	var void_slots_f := slots.duplicate()
	slots = [C.SENSOR_ANGLE_INIT, C.SENSOR_ANGLE_INIT]
	var void_c := s.check_ceiling(m, layer, 328, 168, w, h, slots)
	slots = [C.SENSOR_ANGLE_INIT, C.SENSOR_ANGLE_INIT]
	var void_l := s.check_left_wall_dist(m, layer, 328, 168, slots)
	slots = [C.SENSOR_ANGLE_INIT, C.SENSOR_ANGLE_INIT]
	var void_r := s.check_right_wall_dist(m, layer, 328, 168, slots)
	if void_f != Vector3i(20, 20, 0) or void_slots_f != [255, 255] or void_c != Vector3i(21, 21, 128) or void_l != 30 or void_r != 29:
		return "vacío: f=%s slots=%s c=%s l=%d r=%d" % [str(void_f), str(void_slots_f), str(void_c), void_l, void_r]

	return true
