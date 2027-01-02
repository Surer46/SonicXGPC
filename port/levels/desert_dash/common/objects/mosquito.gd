extends "res://engine/simulation/objects/badniks/zone_badnik.gd"
## Badnik `moskito` (A637; A1 #1847-#1860, A2 #1671-#1684).
## Guía: docs/eventos/desert-dash-enemigos.md §1.
##
## Correcciones respecto al original:
## - Un mosquito que pica sin encontrar suelo desaparece al salir del mapa.

const TRIGGER_TYPES: Array[String] = []
const OBJECT_NAME := "moskito"

## Bandera 1: activado.
var activated := false
## Banderas 2 y 3: sentido de vuelo (-1 izquierda, +1 derecha, 0 reposo).
var dir_x := 0
## Bandera 4: en fase de giro o caída en picado.
var diving := false
## true cuando termina animation(1) (12 ticks) y entra en animation(2).
var dive_falling := false
var turn_ticks := 0
var facing_left := false


static func claim(inert: Array, _params: Dictionary, _act := 1) -> Array:
	var out: Array = []
	for e: Dictionary in inert.duplicate():
		if str(e["object"]) != OBJECT_NAME:
			continue
		var o := new()
		o.id = int(e["id"])
		o.object_name = OBJECT_NAME
		o.kind = str(e["kind"])
		o.x = int(e["x"])
		o.y = int(e["y"])
		o.spawn_x = o.x
		o.spawn_y = o.y
		inert.erase(e)
		out.append(o)
	return out


func reset_spawn() -> void:
	super.reset_spawn()
	activated = false
	dir_x = 0
	diving = false
	dive_falling = false
	turn_ticks = 0
	facing_left = false


func draw_range_x() -> Vector2i:
	return Vector2i(mini(spawn_x, x), maxi(spawn_x, x))


func current_anim() -> int:
	if dive_falling:
		return C.MOSQUITO_ANIM_DIVE
	if diving:
		return C.MOSQUITO_ANIM_TURN
	return C.MOSQUITO_ANIM_FLY


func visible_parts() -> Array:
	return [{
		"key": get_instance_id(),
		"id": id,
		"x": x,
		"y": y,
		"shown": active,
		"anim": current_anim(),
		"direction": DIR_LEFT if facing_left else DIR_RIGHT,
	}]


func step(level: Node) -> void:
	if not loaded or dead:
		return
	var lv := level as Level
	var p := nearest_player(lv)
	if not _update_motion(lv, p):
		return
	_check_players(lv)


func _update_motion(lv: Level, p: Player) -> bool:
	# #1847-#1848: activación en +-170 X y +-130 Y (estricto).
	if not activated:
		if p != null and absi(y - p.pixel_y()) < C.MOSQUITO_WAKE_Y:
			var px := p.pixel_x()
			if x > px - C.MOSQUITO_WAKE_X and x < px:
				activated = true
				dir_x = 1
				facing_left = false
			elif x > px and x < px + C.MOSQUITO_WAKE_X:
				activated = true
				dir_x = -1
				facing_left = true
		return true
	# #1849-#1851: vuelo horizontal a +-2 px/tick hasta entrar en +-20 X del jugador.
	if not diving:
		x += dir_x * C.MOSQUITO_FLY_SPEED
		facing_left = dir_x < 0
		if p != null and absi(x - p.pixel_x()) < C.MOSQUITO_DIVE_X:
			diving = true
			dive_falling = false
			turn_ticks = 0
			request_sound(lv, C.MOSQUITO_DIVE_SOUND)
		return true
	# #1852: giro de animation(1) (12 ticks con acumulador Fusion +80/tick).
	if not dive_falling:
		turn_ticks += 1
		if turn_ticks >= C.MOSQUITO_TURN_TICKS:
			dive_falling = true
		return true
	# #1853-#1854: caída en picado a +5 px/tick; explota al tocar suelo, sin puntos.
	y += C.MOSQUITO_DIVE_SPEED
	var cmap := lv.collision_map
	if cmap != null:
		if cmap.is_solid_at(x + C.MOSQUITO_DIVE_FOOT_X, y + C.MOSQUITO_DIVE_FOOT_Y) \
				or cmap.is_solid_at(x, y):
			dead = true
			active = false
			request_sound(lv, ObjectSampleNames.BADNIK_DESTROY)
			effect_requested.emit(EXPLOSION_EFFECT, Vector2i(x, y))
			return false
		if y > cmap.height_px:
			dead = true
			active = false
			return false
	return true


func _body_box() -> Rect2i:
	var rel: Rect2i
	if dive_falling:
		rel = C.MOSQUITO_BOX_DIVE
	elif facing_left:
		rel = C.MOSQUITO_BOX_LEFT
	else:
		rel = C.MOSQUITO_BOX_RIGHT
	return Rect2i(Vector2i(x, y) + rel.position, rel.size)


func _check_players(lv: Level) -> void:
	var body_box := _body_box()
	for p: Player in lv.players:
		if p.dead or p.gone or p.drowning:
			continue
		# #1855: hélices de Tails volando desde abajo destruyen y ponen vy = +3.
		if is_tails_propeller_hit(p, Vector2i(x, y)):
			var top_box := Rect2i(Vector2i(p.pixel_x(), p.pixel_y()) + C.FLYBOT_TOP_SENSOR_BOX.position,
				C.FLYBOT_TOP_SENSOR_BOX.size)
			if top_box.intersects(body_box) or LevelTriggers.character_sensor_box(p).intersects(body_box):
				kill_by(p, lv, C.FLYBOT_PROPELLER_YSP, Vector2i(x, y))
				return
		if not LevelTriggers.character_sensor_box(p).intersects(body_box):
			continue
		# #1859-#1860: ataque, invencibilidad, Super, Boost o planeo de Knuckles.
		if player_attacks_body(p, Vector2i(x, y)):
			kill_by(p, lv, standard_bounce_ysp(p, false), Vector2i(x, y))
			return
		# #1857: contacto sin ataque daña.
		PlayerHealth.touch_chk_hurt(p, x, lv)
