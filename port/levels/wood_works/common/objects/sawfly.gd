extends "res://engine/simulation/objects/badniks/zone_badnik.gd"
## Badnik `sawfly` con su sierra `tinysaw` propia (A448; A1 #1628-#1645,
## A2 #1805-#1822). Guía: docs/eventos/wood-works-jefes.md §1.
##
## Correcciones respecto al original:
## - No arranca los `flybot` del acto al activarse (defecto de A1 #1631 / A2 #1808).
## - Cada `sawfly` tiene su propia sierra `tinysaw`, destruida con ella, en lugar
##   de una instancia compartida aparcada en (-38, 1504).

const TRIGGER_TYPES: Array[String] = []
const OBJECT_NAME := "sawfly"
const SAW_NAME := "tinysaw"

## AltVal A: posición X acumulada en coma flotante.
var pos_x := 0.0
## AltVal B: Y base de oscilación.
var base_y := 0.0
## AltVal D: velocidad horizontal (px/tick).
var vel_x := 0.0
## AltVal E: fase angular de vaivén (0..359 grados).
var sway_angle := 0
## AltVal G: desplazamiento vertical de picado (px).
var dive_y := 0.0
## Bandera 0: activo/persiguiendo.
var chasing := false
var facing_left := false


static func claim(inert: Array, _params: Dictionary) -> Array:
	var out: Array = []
	for e: Dictionary in inert.duplicate():
		var oname := str(e["object"])
		if oname == SAW_NAME:
			inert.erase(e)
			continue
		if oname != OBJECT_NAME:
			continue
		var o := new()
		o.id = int(e["id"])
		o.object_name = OBJECT_NAME
		o.kind = str(e["kind"])
		o.x = int(e["x"])
		o.y = int(e["y"])
		o.spawn_x = o.x
		o.spawn_y = o.y
		o.pos_x = float(o.x)
		o.base_y = float(o.y)
		inert.erase(e)
		out.append(o)
	return out


func reset_spawn() -> void:
	super.reset_spawn()
	pos_x = float(spawn_x)
	base_y = float(spawn_y)
	vel_x = 0.0
	sway_angle = 0
	dive_y = 0.0
	chasing = false
	facing_left = false


func extra_handles() -> Array:
	return [C.SAWFLY_TINYSAW_HANDLE]


func visible_parts() -> Array:
	var base_key := get_instance_id()
	# tinysaw detrás de sawfly (code=58 en A1 #1634 / A2 #1811).
	return [
		{
			"key": "%d_saw" % base_key,
			"handle": C.SAWFLY_TINYSAW_HANDLE,
			"layer": C.SAWFLY_LAYER,
			"x": x,
			"y": y + C.SAWFLY_TINYSAW_OFFSET_Y,
			"shown": active,
		},
		{
			"key": base_key,
			"id": id,
			"x": x,
			"y": y,
			"shown": active,
			"direction": DIR_LEFT if facing_left else DIR_RIGHT,
		},
	]


func step(level: Node) -> void:
	if not loaded or dead:
		return
	var lv := level as Level
	var p := nearest_player(lv)
	# #1629: con jugador vivo se apaga bandera 0 antes de comprobar rango.
	if p != null:
		chasing = false
	# #1630: posición, avance horizontal y vaivén vertical.
	x = int(pos_x)
	y = int(base_y + cos(deg_to_rad(float(sway_angle))) * C.SAWFLY_SWAY_AMP + dive_y)
	pos_x += vel_x
	sway_angle = (sway_angle + C.SAWFLY_SWAY_STEP) % C.SAWFLY_SWAY_MOD
	# #1631-#1637: persecución, aceleración y orientación.
	if p != null and absi(x - p.pixel_x()) < C.SAWFLY_RANGE_X \
			and absi(y - p.pixel_y()) < C.SAWFLY_RANGE_Y:
		chasing = true
	if chasing and p != null:
		if x < p.pixel_x() - C.SAWFLY_DEADZONE_X and vel_x < C.SAWFLY_MAX_VEL_X:
			vel_x += C.SAWFLY_ACCEL_X
		if x > p.pixel_x() + C.SAWFLY_DEADZONE_X and vel_x > -C.SAWFLY_MAX_VEL_X:
			vel_x -= C.SAWFLY_ACCEL_X
	elif not chasing:
		vel_x = 0.0
	if vel_x < 0.0:
		facing_left = true
	elif vel_x > 0.0:
		facing_left = false
	# #1638-#1639: picado con jugador vivo debajo, repliegue si no hay vivo.
	if p == null:
		if dive_y > 0.0:
			dive_y -= C.SAWFLY_DIVE_STEP
	elif y < p.pixel_y() - C.SAWFLY_DIVE_DY and absi(x - p.pixel_x()) < C.SAWFLY_DIVE_DX:
		dive_y += C.SAWFLY_DIVE_STEP
	_check_players(lv)


func _check_players(lv: Level) -> void:
	var saw_box := Rect2i(Vector2i(x, y + C.SAWFLY_TINYSAW_OFFSET_Y) + C.SAWFLY_TINYSAW_BOX.position,
		C.SAWFLY_TINYSAW_BOX.size)
	var body_box := Rect2i(Vector2i(x, y) + C.SAWFLY_BODY_BOX.position, C.SAWFLY_BODY_BOX.size)
	for p: Player in lv.players:
		if p.dead or p.gone or p.drowning:
			continue
		var pbox := LevelTriggers.character_sensor_box(p)
		var hits_saw := pbox.intersects(saw_box)
		var hits_body := pbox.intersects(body_box)
		if not hits_saw and not hits_body:
			continue
		# #1644: invencibilidad (o Super) destruye sawfly al tocar el cuerpo.
		if p.invincible or BossCombat.is_super(p):
			if hits_body:
				kill_by(p, lv, standard_bounce_ysp(p), Vector2i(x, y))
				return
			continue
		# #1640: tinysaw daña incluso si el jugador está atacando.
		if hits_saw:
			PlayerHealth.touch_chk_hurt(p, x, lv)
			continue
		# #1645: ataque (sin tocar tinysaw) destruye; sin hélices de Tails.
		if player_attacks_body(p, Vector2i(x, y)):
			kill_by(p, lv, standard_bounce_ysp(p), Vector2i(x, y))
			return
		# #1641: cuerpo sin ataque daña.
		PlayerHealth.touch_chk_hurt(p, x, lv)
