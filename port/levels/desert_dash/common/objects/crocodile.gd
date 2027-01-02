extends "res://engine/simulation/objects/badniks/zone_badnik.gd"
## Badnik `crocodile` (Acto 1) / `Active 12` (Acto 2) con topes invisibles
## `Active 59` (izquierda) y `Active 61` (derecha) (A637; A1 #1827-#1844,
## A2 #1651-#1668). Guía: docs/eventos/desert-dash-enemigos.md §3.
##
## Correcciones respecto al original:
## - No reproduce el defecto de A2 #66 (pisar aceite no altera su velocidad).

const TRIGGER_TYPES: Array[String] = []
const NAME_ACT_1 := "crocodile"
const NAME_ACT_2 := "Active 12"
const STOP_LEFT_NAME := "Active 59"
const STOP_RIGHT_NAME := "Active 61"

## Velocidad horizontal en décimas de px/tick (AltVal A; 10 = 1,0 px/tick).
var vel_tenths := C.CROCODILE_PATROL_TENTHS
## Posición X acumulada en décimas de px (AltVal B).
var pos_tenths := 0
## Bandera 1: jugador en rango de embestida (±80 X, ±130 Y).
var charging := false
## Bandera 2: sentido objetivo de patrulla (true = derecha, false = izquierda).
var target_right := true
var facing_left := false
## Topes invisibles del acto (`Active 59` izquierda, `Active 61` derecha).
var left_stops: Array[Rect2i] = []
var right_stops: Array[Rect2i] = []
var _patrol_min_x := 0
var _patrol_max_x := 0


static func claim(inert: Array, _params: Dictionary, p_act := 1) -> Array:
	var l_stops: Array[Rect2i] = []
	var r_stops: Array[Rect2i] = []
	var out: Array = []
	for e: Dictionary in inert.duplicate():
		var oname := str(e["object"])
		if oname == STOP_LEFT_NAME:
			l_stops.append(Rect2i(Vector2i(int(e["x"]), int(e["y"])) + C.CROCODILE_STOP_BOX.position,
				C.CROCODILE_STOP_BOX.size))
			inert.erase(e)
		elif oname == STOP_RIGHT_NAME:
			r_stops.append(Rect2i(Vector2i(int(e["x"]), int(e["y"])) + C.CROCODILE_STOP_BOX.position,
				C.CROCODILE_STOP_BOX.size))
			inert.erase(e)
	var target_name := NAME_ACT_2 if p_act == 2 else NAME_ACT_1
	for e: Dictionary in inert.duplicate():
		if str(e["object"]) != target_name:
			continue
		var o := new()
		o.id = int(e["id"])
		o.object_name = target_name
		o.kind = str(e["kind"])
		o.x = int(e["x"])
		o.y = int(e["y"])
		o.spawn_x = o.x
		o.spawn_y = o.y
		o.pos_tenths = o.x * 10
		o.left_stops = l_stops
		o.right_stops = r_stops
		o._compute_patrol_span()
		inert.erase(e)
		out.append(o)
	return out


func _compute_patrol_span() -> void:
	_patrol_min_x = spawn_x
	_patrol_max_x = spawn_x
	for r: Rect2i in left_stops:
		if absi(r.get_center().y - spawn_y) <= 32 and r.position.x <= spawn_x:
			_patrol_min_x = mini(_patrol_min_x, r.position.x)
	for r: Rect2i in right_stops:
		if absi(r.get_center().y - spawn_y) <= 32 and r.end.x >= spawn_x:
			_patrol_max_x = maxi(_patrol_max_x, r.end.x)


func speed_px() -> float:
	return float(vel_tenths) / 10.0


func reset_spawn() -> void:
	super.reset_spawn()
	vel_tenths = C.CROCODILE_PATROL_TENTHS
	pos_tenths = spawn_x * 10
	charging = false
	target_right = true
	facing_left = false


func draw_range_x() -> Vector2i:
	return Vector2i(mini(_patrol_min_x, x), maxi(_patrol_max_x, x))


func visible_parts() -> Array:
	return [{
		"key": get_instance_id(),
		"id": id,
		"x": x,
		"y": y,
		"shown": active,
		"direction": DIR_LEFT if facing_left else DIR_RIGHT,
	}]


func step(level: Node) -> void:
	if not loaded or dead:
		return
	var lv := level as Level
	var p := nearest_player(lv)
	# #1828: limpieza de bandera 1 y avance B += A, X = B.
	charging = false
	pos_tenths += vel_tenths
	x = floori(float(pos_tenths) / 10.0)
	# #1829: detección de embestida en +-80 X, +-130 Y (estricto).
	if p != null and absi(x - p.pixel_x()) < C.CROCODILE_CHARGE_X \
			and absi(y - p.pixel_y()) < C.CROCODILE_CHARGE_Y:
		charging = true
	# #1830-#1835: aceleración/frenado +-0,1 px/tick² hacia +-3 o +-1 px/tick.
	_update_velocity()
	# #1836-#1837: rebote en topes invisibles Active 61 (derecha) y Active 59 (izquierda).
	var body_box := _body_box()
	for r: Rect2i in right_stops:
		if body_box.intersects(r):
			target_right = false
			break
	for r: Rect2i in left_stops:
		if body_box.intersects(r):
			target_right = true
			break
	# #1838-#1839: orientación visual según signo de velocidad.
	if vel_tenths > 0:
		facing_left = false
	elif vel_tenths < 0:
		facing_left = true
	_check_players(lv, body_box)


func _update_velocity() -> void:
	if target_right:
		if charging and vel_tenths < C.CROCODILE_CHARGE_TENTHS:
			vel_tenths += C.CROCODILE_ACCEL_TENTHS
		elif not charging and vel_tenths > C.CROCODILE_PATROL_TENTHS:
			vel_tenths -= C.CROCODILE_ACCEL_TENTHS
		elif not charging and vel_tenths < C.CROCODILE_PATROL_TENTHS:
			vel_tenths += C.CROCODILE_ACCEL_TENTHS
	else:
		if charging and vel_tenths > -C.CROCODILE_CHARGE_TENTHS:
			vel_tenths -= C.CROCODILE_ACCEL_TENTHS
		elif not charging and vel_tenths > -C.CROCODILE_PATROL_TENTHS:
			vel_tenths -= C.CROCODILE_ACCEL_TENTHS
		elif not charging and vel_tenths < -C.CROCODILE_PATROL_TENTHS:
			vel_tenths += C.CROCODILE_ACCEL_TENTHS


func _body_box() -> Rect2i:
	var rel: Rect2i = C.CROCODILE_BOX_LEFT if facing_left else C.CROCODILE_BOX_RIGHT
	return Rect2i(Vector2i(x, y) + rel.position, rel.size)


func _check_players(lv: Level, body_box: Rect2i) -> void:
	# Enemigo de suelo: sin evento de hélices de Tails desde abajo.
	for p: Player in lv.players:
		if p.dead or p.gone or p.drowning:
			continue
		if not LevelTriggers.character_sensor_box(p).intersects(body_box):
			continue
		if player_attacks_body(p, Vector2i(x, y)):
			kill_by(p, lv, standard_bounce_ysp(p, false), Vector2i(x, y))
			return
		PlayerHealth.touch_chk_hurt(p, x, lv)
