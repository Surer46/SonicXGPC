extends ZoneObject
## Badnik `worm` con sus topes invisibles (`wheelbotR 2`/`3`) y chispas
## `wormglownew` (A448; A1 #1663-#1692, A2 #1825-#1854).
## Guía: docs/eventos/wood-works-jefes.md §3.
##
## No migra el residuo `Active object 5` (oculto siempre por A1 #1699 / A2 #1861).

const TRIGGER_TYPES: Array[String] = []
const OBJECT_NAME := "worm"
const STOP_RIGHT_NAME := "wheelbotR 2"
const STOP_LEFT_NAME := "wheelbotR 3"
const GLOW_NAME := "wormglownew"

var dead := false
## AltVal A: posición X en coma flotante.
var pos_x := 0.0
## AltVal B: 0 = derecha, 1 = izquierda.
var dir_b := 0
## AltVal C: carga de cercanía del jugador.
var charge_c := 0
## AltVal D: contador del ataque de chispas.
var attack_d := 0
## AltVal E: pasada de chispas (0 = primera, 1 = segunda).
var pass_e := 0
## Bandera 0: emitiendo chispas.
var sparking := false
var anim := C.WORM_ANIM_CRAWL
## Seguimiento del fotograma de animación 0 (18 fotogramas a velocidad 37).
var anim_frame := 0
var anim_acc := 0
var glow_timer := 0
## Cajas de los topes izquierdo (`wheelbotR 3`) y derecho (`wheelbotR 2`).
var left_stop := Rect2i()
var right_stop := Rect2i()
var has_left_stop := false
var has_right_stop := false
## Chispas activas: {"key", "x", "y", "frame", "acc"}.
var glows: Array = []
var _glow_seq := 0


static func claim(inert: Array, _params: Dictionary) -> Array:
	var worms: Array = []
	var left_stops: Array = []
	var right_stops: Array = []
	for e: Dictionary in inert.duplicate():
		var oname := str(e["object"])
		if oname == OBJECT_NAME:
			worms.append(e)
			inert.erase(e)
		elif oname == STOP_LEFT_NAME:
			left_stops.append(e)
			inert.erase(e)
		elif oname == STOP_RIGHT_NAME:
			right_stops.append(e)
			inert.erase(e)
		elif oname == GLOW_NAME:
			inert.erase(e)
	var out: Array = []
	for e: Dictionary in worms:
		var o := new()
		o.id = int(e["id"])
		o.object_name = OBJECT_NAME
		o.kind = str(e["kind"])
		o.x = int(e["x"])
		o.y = int(e["y"])
		o.spawn_x = o.x
		o.spawn_y = o.y
		o.pos_x = float(o.x)
		_bind_stops(o, left_stops, right_stops)
		out.append(o)
	return out


static func _bind_stops(o: Variant, left_stops: Array, right_stops: Array) -> void:
	var best_l: Variant = _nearest_stop(o.x, o.y, left_stops, -1)
	if best_l != null:
		o.left_stop = Rect2i(Vector2i(int(best_l["x"]), int(best_l["y"])) + C.WORM_STOP_BOX.position,
			C.WORM_STOP_BOX.size)
		o.has_left_stop = true
	var best_r: Variant = _nearest_stop(o.x, o.y, right_stops, 1)
	if best_r != null:
		o.right_stop = Rect2i(Vector2i(int(best_r["x"]), int(best_r["y"])) + C.WORM_STOP_BOX.position,
			C.WORM_STOP_BOX.size)
		o.has_right_stop = true


static func _nearest_stop(wx: int, wy: int, stops: Array, side: int) -> Variant:
	var best: Variant = null
	var best_d := 0
	for s: Dictionary in stops:
		var dx := int(s["x"]) - wx
		if side < 0 and dx >= 0:
			continue
		if side > 0 and dx <= 0:
			continue
		var d := absi(dx) + absi(int(s["y"]) - wy) * 4
		if best == null or d < best_d:
			best = s
			best_d = d
	return best


func mark_obj_gone(camera_x: int, view_width := C_OBJ.OBJ_GONE_BASE_WIDTH) -> void:
	if dead:
		if glows.is_empty():
			loaded = false
		return
	super.mark_obj_gone(camera_x, view_width)


func reset_spawn() -> void:
	super.reset_spawn()
	dead = false
	active = true
	pos_x = float(spawn_x)
	dir_b = 0
	charge_c = 0
	attack_d = 0
	pass_e = 0
	sparking = false
	anim = C.WORM_ANIM_CRAWL
	anim_frame = 0
	anim_acc = 0
	glow_timer = 0
	glows.clear()


func extra_handles() -> Array:
	return [C.WORM_GLOW_HANDLE]


func visible_parts() -> Array:
	var out: Array = [{
		"key": get_instance_id(),
		"id": id,
		"x": x,
		"y": y,
		"shown": active,
		"anim": anim,
		"direction": DIR_LEFT if dir_b == 1 else DIR_RIGHT,
	}]
	for g: Dictionary in glows:
		out.append({
			"key": g["key"],
			"handle": C.WORM_GLOW_HANDLE,
			"layer": C.WORM_LAYER,
			"x": int(g["x"]),
			"y": int(g["y"]),
			"shown": true,
			"anim": C.WORM_GLOW_ANIM,
		})
	return out


func step(level: Node) -> void:
	if not loaded and glows.is_empty():
		return
	var lv := level as Level
	_step_glows()
	if dead:
		_check_glow_hits(lv)
		return
	# #1664: sincroniza X con A.
	x = int(pos_x)
	_advance_crawl_anim()
	# #1665-#1668: giro en topes y avance a impulsos cuando frame > 10.
	var wbox := _worm_box()
	if dir_b == 0 and has_right_stop and wbox.intersects(right_stop):
		dir_b = 1
	elif dir_b == 1 and has_left_stop and wbox.intersects(left_stop):
		dir_b = 0
	if not sparking and anim_frame > C.WORM_MOVE_MIN_FRAME:
		pos_x += C.WORM_SPEED if dir_b == 0 else -C.WORM_SPEED
	# #1669-#1685: carga y ataque de chispas.
	_step_spark_attack(lv)
	_check_players(lv)


func _advance_crawl_anim() -> void:
	if anim != C.WORM_ANIM_CRAWL:
		return
	anim_acc += C.WORM_ANIM_SPEED
	var steps := anim_acc / PlayerAnimator.FRAME_STEP
	anim_acc %= PlayerAnimator.FRAME_STEP
	if steps > 0:
		anim_frame = (anim_frame + steps) % C.WORM_ANIM_FRAMES


func _step_spark_attack(lv: Level) -> void:
	var p := _nearest_player(lv)
	if p != null and absi(x - p.pixel_x()) < C.WORM_CHARGE_RANGE_X \
			and absi(y - p.pixel_y()) < C.WORM_CHARGE_RANGE_Y:
		charge_c += 1
	if not sparking and charge_c > C.WORM_CHARGE_THRESHOLD \
			and anim_frame >= C.WORM_SPARK_MIN_FRAME:
		sparking = true
		glow_timer = 0
	if not sparking:
		return
	if attack_d < C.WORM_ATTACK_MAX_D:
		anim = C.WORM_ANIM_SPARK
		attack_d += 1
	glow_timer += 1
	if glow_timer >= C.WORM_GLOW_PERIOD:
		glow_timer = 0
		_maybe_spawn_glow(lv)
	if pass_e == 1 and attack_d >= C.WORM_SECOND_PASS_END:
		attack_d = 0
		pass_e = 0
		charge_c = 0
		anim = C.WORM_ANIM_CRAWL
		anim_frame = 0
		anim_acc = 0
		sparking = false
	elif pass_e == 0 and attack_d > C.WORM_FIRST_PASS_END:
		attack_d = C.WORM_SECOND_PASS_START
		pass_e = 1


func _maybe_spawn_glow(lv: Level) -> void:
	var sign_x := 1 if dir_b == 0 else -1
	var bands: Array = C.WORM_GLOW_BAND_DX
	for i in bands.size():
		var lo := C.WORM_GLOW_BAND_START + i * C.WORM_GLOW_BAND_STEP
		var hi := lo + C.WORM_GLOW_BAND_STEP
		if attack_d > lo and attack_d < hi:
			_glow_seq += 1
			var jx := lv.next_random(C.WORM_GLOW_JITTER_RANGE) - C.WORM_GLOW_JITTER_HALF
			var jy := lv.next_random(C.WORM_GLOW_JITTER_RANGE) - C.WORM_GLOW_JITTER_HALF
			glows.append({
				"key": "%d_g%d" % [get_instance_id(), _glow_seq],
				"x": x + sign_x * int(bands[i]) + jx,
				"y": y + jy,
				"frame": 0,
				"acc": 0,
			})
			return


func _step_glows() -> void:
	var i := glows.size() - 1
	while i >= 0:
		var g: Dictionary = glows[i]
		g["y"] = int(g["y"]) - C.WORM_GLOW_RISE_Y
		var acc := int(g["acc"]) + C.WORM_GLOW_ANIM_SPEED
		var steps := acc / PlayerAnimator.FRAME_STEP
		g["acc"] = acc % PlayerAnimator.FRAME_STEP
		g["frame"] = int(g["frame"]) + steps
		if int(g["frame"]) >= C.WORM_GLOW_DESTROY_FRAME:
			glows.remove_at(i)
		i -= 1


func _check_players(lv: Level) -> void:
	var wbox := _worm_box()
	for p: Player in lv.players:
		if p.dead or p.gone or p.drowning:
			continue
		var pbox := LevelTriggers.character_sensor_box(p)
		_check_glow_hit_for(p, pbox, lv)
		if p.hurt or p.dead or not pbox.intersects(wbox):
			continue
		# #1690-#1691: ataque o invencibilidad (sin ajuste bajo el agua ni hélices de Tails).
		if _attacks_body(p):
			_kill_by(p, lv)
			return
		# #1687: cuerpo sin ataque daña.
		PlayerHealth.touch_chk_hurt(p, x, lv)


func _check_glow_hits(lv: Level) -> void:
	for p: Player in lv.players:
		if p.dead or p.gone or p.drowning:
			continue
		_check_glow_hit_for(p, LevelTriggers.character_sensor_box(p), lv)


func _check_glow_hit_for(p: Player, pbox: Rect2i, lv: Level) -> void:
	# #1688: wormglownew daña aunque el jugador ataque (salvo invencibilidad/ya herido).
	for g: Dictionary in glows:
		var gbox := Rect2i(Vector2i(int(g["x"]), int(g["y"])) + C.WORM_GLOW_BOX.position,
			C.WORM_GLOW_BOX.size)
		if pbox.intersects(gbox):
			PlayerHealth.touch_chk_hurt(p, int(g["x"]), lv)
			return


func _attacks_body(p: Player) -> bool:
	if Badnik.player_attacks(p) or BossCombat.is_super(p):
		return true
	return p.character_id == C.CHARACTER_KNUCKLES and p.character.hits_from_below(p, Vector2i(x, y))


func _kill_by(p: Player, lv: Level) -> void:
	p.ysp = mini(-p.ysp, C.BADNIK_BOUNCE_MIN_Y)
	p.chain_bonus += 1
	var table: Array = C.BADNIK_CHAIN_POINTS
	var points: int = table[mini(p.chain_bonus - 1, table.size() - 1)]
	lv.add_pending_score(p, points, C.BADNIK_SCORE_DELAY)
	dead = true
	active = false
	request_sound(lv, ObjectSampleNames.BADNIK_DESTROY)
	effect_requested.emit("Effects_Explosion01", Vector2i(x, y))


func _worm_box() -> Rect2i:
	var rel: Rect2i = C.WORM_BOX_LEFT if dir_b == 1 else C.WORM_BOX_RIGHT
	return Rect2i(Vector2i(x, y) + rel.position, rel.size)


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
