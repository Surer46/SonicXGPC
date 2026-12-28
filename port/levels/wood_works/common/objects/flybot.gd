extends ZoneObject
## Badnik `flybot` (A448; A1 #1763-#1784, A2 #1944-#1965).
## Guía: docs/eventos/wood-works-jefes.md §2.
##
## No migra el duplicado de sacudida de A2 #1994 ni el borrado erróneo de A1 #2377;
## la plantilla fuera del frame en A2 (id 25) ya la descarta ObjectLoader.

const TRIGGER_TYPES: Array[String] = []
const OBJECT_NAME := "flybot"

var dead := false
var moving := false
## Velocidad de Fusion (0..13; 1 = 1/8 px/tick, ESTIMADO).
var speed_level := 0
var speed_timer := 0
## AltVal K y L: contador y margen aleatorio (0..29) de reapuntado.
var retarget_k := 0
var retarget_l := -1
## Ángulo entero de MdTrig (0..255) y subpíxeles de posición.
var angle := 0
var x_sub := 0
var y_sub := 0
var facing_left := false
## Capa de dibujo (índice del layout): 2 por defecto (capa 3 de Fusion), 1 cerca del jugador.
var layer := C.FLYBOT_LAYER_FRONT
var _handle := -1


static func claim(inert: Array, _params: Dictionary) -> Array:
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
		o._sync_sub()
		inert.erase(e)
		out.append(o)
	return out


func mark_obj_gone(camera_x: int, view_width := C_OBJ.OBJ_GONE_BASE_WIDTH) -> void:
	if dead:
		loaded = false
		return
	super.mark_obj_gone(camera_x, view_width)


func reset_spawn() -> void:
	super.reset_spawn()
	dead = false
	active = true
	moving = false
	speed_level = 0
	speed_timer = 0
	retarget_k = 0
	retarget_l = -1
	angle = 0
	facing_left = false
	layer = C.FLYBOT_LAYER_FRONT
	_sync_sub()


func extra_handles() -> Array:
	return [C.FLYBOT_HANDLE_ACT_1, C.FLYBOT_HANDLE_ACT_2]


func visible_parts() -> Array:
	var dir := DIR_LEFT if facing_left else DIR_RIGHT
	if _handle < 0:
		return [{"key": get_instance_id(), "id": id, "x": x, "y": y,
			"shown": active, "direction": dir}]
	return [{"key": get_instance_id(), "handle": _handle, "layer": layer,
		"x": x, "y": y, "shown": active, "direction": dir}]


func step(level: Node) -> void:
	if not loaded or dead:
		return
	var lv := level as Level
	if _handle < 0:
		_handle = C.FLYBOT_HANDLE_ACT_1 if lv.frame_index == C.FLYBOT_FRAME_ACT_1 \
			else C.FLYBOT_HANDLE_ACT_2
	if retarget_l < 0:
		retarget_l = lv.next_random(C.FLYBOT_RETARGET_RAND)
	var p := _nearest_player(lv)
	_update_layer(p)
	_update_motion(lv, p)
	_check_players(lv)


func _update_layer(p: Player) -> void:
	# #1764-#1768: capa 2 de Fusion (índice 1) dentro de +-32 X/Y; capa 3 (índice 2) fuera.
	if p != null and absi(x - p.pixel_x()) < C.FLYBOT_LAYER_RANGE \
			and absi(y - p.pixel_y()) < C.FLYBOT_LAYER_RANGE:
		layer = C.FLYBOT_LAYER_NEAR
	else:
		layer = C.FLYBOT_LAYER_FRONT


func _update_motion(lv: Level, p: Player) -> void:
	# #1769-#1772: se detiene fuera de +-180 X o +-150 Y.
	if p == null or absi(x - p.pixel_x()) >= C.FLYBOT_SLEEP_X \
			or absi(y - p.pixel_y()) >= C.FLYBOT_SLEEP_Y:
		moving = false
		speed_level = 0
		speed_timer = 0
	# #1773: parado, arranca en +-170 X / +-130 Y con speed = 1.
	elif not moving and absi(x - p.pixel_x()) < C.FLYBOT_WAKE_X \
			and absi(y - p.pixel_y()) < C.FLYBOT_WAKE_Y:
		moving = true
		speed_level = C.FLYBOT_SPEED_START
		speed_timer = 0
	# #1775: acelera +1 cada 30 ms (~2 ticks) mientras 1 <= speed < 13.
	if moving and speed_level >= C.FLYBOT_SPEED_START and speed_level < C.FLYBOT_SPEED_MAX:
		speed_timer += 1
		if speed_timer >= C.FLYBOT_ACCEL_PERIOD:
			speed_timer = 0
			speed_level += 1
	# #1774: bajo el agua, tope de velocidad 6.
	var water: WaterLevel = lv.water_level
	if water != null and y >= water.level_y and speed_level > C.FLYBOT_UW_SPEED_MAX:
		speed_level = C.FLYBOT_UW_SPEED_MAX
	# #1777-#1778: reapuntado cada K > 40 + L con jugador vivo.
	if p != null:
		retarget_k += 1
		if retarget_k > C.FLYBOT_RETARGET_BASE + retarget_l:
			retarget_k = 0
			retarget_l = lv.next_random(C.FLYBOT_RETARGET_RAND)
			var dx := p.pixel_x() - x
			var dy := p.pixel_y() - y
			if dx != 0 or dy != 0:
				angle = MdTrig.calc_angle(dx, dy)
			if dx != 0:
				facing_left = dx < 0
	if moving and speed_level > 0:
		var spd := speed_level * C.FLYBOT_SPEED_UNIT
		x_sub += (spd * MdTrig.cos_md(angle)) >> C.SUBPIXEL_SHIFT
		y_sub += (spd * MdTrig.sin_md(angle)) >> C.SUBPIXEL_SHIFT
		x = x_sub >> C.SUBPIXEL_SHIFT
		y = y_sub >> C.SUBPIXEL_SHIFT


func _check_players(lv: Level) -> void:
	var box_rel: Rect2i = C.FLYBOT_BOX_LEFT if facing_left else C.FLYBOT_BOX_RIGHT
	var body_box := Rect2i(Vector2i(x, y) + box_rel.position, box_rel.size)
	for p: Player in lv.players:
		if p.dead or p.gone or p.drowning:
			continue
		# #1779: hélices de Tails volando (Y == 20, SensorTopBig) destruyen y ponen vy = 3.
		if p.character_id == C.CHARACTER_TAILS and p.character.hits_from_below(p, Vector2i(x, y)):
			var top_box := Rect2i(Vector2i(p.pixel_x(), p.pixel_y()) + C.FLYBOT_TOP_SENSOR_BOX.position,
				C.FLYBOT_TOP_SENSOR_BOX.size)
			if top_box.intersects(body_box) or LevelTriggers.character_sensor_box(p).intersects(body_box):
				_kill_by(p, lv, C.FLYBOT_PROPELLER_YSP)
				return
		if not LevelTriggers.character_sensor_box(p).intersects(body_box):
			continue
		# #1783-#1784: ataque o invencibilidad (o planeo de Knuckles).
		if _attacks_body(p):
			var bounce := mini(-p.ysp, C.BADNIK_BOUNCE_MIN_Y)
			if p.underwater:
				bounce += C.BADNIK_UW_BOUNCE_ADD
			_kill_by(p, lv, bounce)
			return
		# #1780: contacto sin ataque daña.
		PlayerHealth.touch_chk_hurt(p, x, lv)


func _attacks_body(p: Player) -> bool:
	if Badnik.player_attacks(p) or BossCombat.is_super(p):
		return true
	return p.character_id == C.CHARACTER_KNUCKLES and p.character.hits_from_below(p, Vector2i(x, y))


func _kill_by(p: Player, lv: Level, new_ysp: int) -> void:
	p.ysp = new_ysp
	p.chain_bonus += 1
	var table: Array = C.BADNIK_CHAIN_POINTS
	var points: int = table[mini(p.chain_bonus - 1, table.size() - 1)]
	lv.add_pending_score(p, points, C.BADNIK_SCORE_DELAY)
	dead = true
	active = false
	request_sound(lv, ObjectSampleNames.BADNIK_DESTROY)
	effect_requested.emit("Effects_Explosion01", Vector2i(x, y))


func _sync_sub() -> void:
	x_sub = x << C.SUBPIXEL_SHIFT
	y_sub = y << C.SUBPIXEL_SHIFT


func _nearest_player(lv: Level) -> Player:
	var best: Player = null
	var best_d := 0
	for p: Player in lv.players:
		if p.dead or p.gone:
			continue
		var d := absi(p.pixel_x() - x) + absi(p.pixel_y() - y)
		if best == null or d < best_d:
			best = p
			best_d = d
	return best
