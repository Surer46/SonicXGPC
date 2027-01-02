extends "res://engine/simulation/objects/badniks/zone_badnik.gd"
## Badnik `Robo-wasp` con proyectil `Waspbullet` y estela `Shooterbullet 2`
## (A637; A1 #1863-#1891, A2 #1687-#1715). Guía: docs/eventos/desert-dash-enemigos.md §2.
##
## Correcciones respecto al original:
## - Orden de daño en A2: prevalece el ataque desde abajo de Tails volando (como A1).
## - Disparo por instancia: dos avispas en ventana `pause_ticks == 30` disparan a la vez.
## - La plantilla `(0, 0)` o fuera del mapa de `Waspbullet` no se instancia como proyectil.

const TRIGGER_TYPES: Array[String] = []
const OBJECT_NAME := "Robo-wasp"
const BULLET_NAME := "Waspbullet"
const DIAG_FACTOR := 0.7071067811865476

## Bandera 1: activada.
var activated := false
## Banderas 2 y 3: sentido (-1 izquierda, +1 derecha, 0 sin elegir).
var dir_x := 0
## Bandera 4: fase de pausa, disparo y retirada.
var braking := false
## AltVal A: ticks transcurridos desde el frenado.
var pause_ticks := 0
## Guardia de disparo por instancia (en el original `code=-7` era global).
var fired := false
var facing_left := false
## Proyectiles activos: {id, fx, fy, vx, vy}.
var bullets: Array = []
## Estelas `Shooterbullet 2`: {id, x, y, age}.
var trails: Array = []
var _next_part_id := 1


static func claim(inert: Array, _params: Dictionary, _act := 1) -> Array:
	var out: Array = []
	for e: Dictionary in inert.duplicate():
		var oname := str(e["object"])
		if oname == BULLET_NAME:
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
		inert.erase(e)
		out.append(o)
	return out


func _has_active_parts() -> bool:
	return not bullets.is_empty() or not trails.is_empty()


func reset_spawn() -> void:
	super.reset_spawn()
	activated = false
	dir_x = 0
	braking = false
	pause_ticks = 0
	fired = false
	facing_left = false
	bullets.clear()
	trails.clear()


func extra_handles() -> Array:
	return [C.ROBO_WASP_BULLET_HANDLE, C.ROBO_WASP_TRAIL_HANDLE]


func draw_range_x() -> Vector2i:
	var lo := mini(spawn_x, x)
	var hi := maxi(spawn_x, x)
	for b: Dictionary in bullets:
		var bx := roundi(float(b["fx"]))
		lo = mini(lo, bx)
		hi = maxi(hi, bx)
	for t: Dictionary in trails:
		var tx := int(t["x"])
		lo = mini(lo, tx)
		hi = maxi(hi, tx)
	return Vector2i(lo, hi)


func current_anim() -> int:
	if braking and pause_ticks > 0 and pause_ticks <= C.ROBO_WASP_PAUSE_TICKS:
		return C.ROBO_WASP_ANIM_SHOOT
	return C.ROBO_WASP_ANIM_FLY


func visible_parts() -> Array:
	var base := get_instance_id()
	var parts: Array = []
	for t: Dictionary in trails:
		parts.append({
			"key": "wt_%d_%d" % [base, int(t["id"])],
			"handle": C.ROBO_WASP_TRAIL_HANDLE,
			"layer": C.ROBO_WASP_LAYER,
			"x": int(t["x"]),
			"y": int(t["y"]),
			"shown": true,
		})
	for b: Dictionary in bullets:
		parts.append({
			"key": "wb_%d_%d" % [base, int(b["id"])],
			"handle": C.ROBO_WASP_BULLET_HANDLE,
			"layer": C.ROBO_WASP_LAYER,
			"x": roundi(float(b["fx"])),
			"y": roundi(float(b["fy"])),
			"shown": true,
		})
	parts.append({
		"key": base,
		"id": id,
		"x": x,
		"y": y,
		"shown": active,
		"anim": current_anim(),
		"direction": DIR_LEFT if facing_left else DIR_RIGHT,
	})
	return parts


func step(level: Node) -> void:
	if not loaded:
		return
	var lv := level as Level
	_step_trails()
	_step_bullets(lv)
	if dead:
		return
	var p := nearest_player(lv)
	_update_motion(lv, p)
	_check_players(lv)


func _update_motion(lv: Level, p: Player) -> void:
	# #1863: activación en +-170 X y +-130 Y (estricto).
	if not activated:
		if p != null and absi(x - p.pixel_x()) < C.ROBO_WASP_WAKE_X \
				and absi(y - p.pixel_y()) < C.ROBO_WASP_WAKE_Y:
			activated = true
		return
	# #1864-#1865: elección de sentido si aún no tiene.
	if dir_x == 0 and p != null:
		if x < p.pixel_x():
			dir_x = 1
			facing_left = false
		elif x > p.pixel_x():
			dir_x = -1
			facing_left = true
	if dir_x == 0:
		return
	# #1866-#1867, #1870-#1871: acercamiento a +-2 px/tick hasta +-80 px de px.
	if not braking:
		x += dir_x * C.ROBO_WASP_APPROACH_SPEED
		facing_left = dir_x < 0
		if p != null:
			var px := p.pixel_x()
			if (dir_x > 0 and x > px - C.ROBO_WASP_BRAKE_DIST) \
					or (dir_x < 0 and x < px + C.ROBO_WASP_BRAKE_DIST):
				braking = true
				pause_ticks = 0
				fired = false
	# #1868-#1869, #1872-#1874, #1885-#1886: pausa, disparo en A == 30 y retirada en A >= 60.
	if braking:
		pause_ticks += 1
		if pause_ticks >= C.ROBO_WASP_FIRE_TICK and not fired:
			_fire_bullet(lv)
		if pause_ticks >= C.ROBO_WASP_PAUSE_TICKS:
			x += dir_x * C.ROBO_WASP_RETREAT_SPEED
		if p != null:
			var px := p.pixel_x()
			if (dir_x > 0 and x > px + C.ROBO_WASP_RESET_DIST) \
					or (dir_x < 0 and x < px - C.ROBO_WASP_RESET_DIST):
				activated = false
				dir_x = 0
				braking = false
				pause_ticks = 0
				fired = false


func _fire_bullet(lv: Level) -> void:
	fired = true
	var sign_x := -1 if dir_x < 0 else 1
	var bx := x + sign_x * C.ROBO_WASP_MUZZLE_X
	var by := y + C.ROBO_WASP_MUZZLE_Y
	var comp := C.WASP_BULLET_SPEED * DIAG_FACTOR
	bullets.append({
		"id": _next_part_id,
		"fx": float(bx),
		"fy": float(by),
		"vx": float(sign_x) * comp,
		"vy": comp,
	})
	_next_part_id += 1
	request_sound(lv, ObjectSampleNames.SHOOT)


func _step_trails() -> void:
	var keep: Array = []
	for t: Dictionary in trails:
		var age := int(t["age"]) + 1
		if age < C.ROBO_WASP_TRAIL_TICKS:
			t["age"] = age
			keep.append(t)
	trails = keep


func _step_bullets(lv: Level) -> void:
	var keep: Array = []
	var cam := lv.camera
	for b: Dictionary in bullets:
		var fx := float(b["fx"]) + float(b["vx"])
		var fy := float(b["fy"]) + float(b["vy"])
		b["fx"] = fx
		b["fy"] = fy
		var bx := roundi(fx)
		var by := roundi(fy)
		if cam != null:
			var sz := cam.screen_size()
			var left := cam.cam_x - C.WASP_BULLET_MARGIN_X
			var right := cam.cam_x + sz.x + C.WASP_BULLET_MARGIN_X
			var top := cam.view_y() - C.WASP_BULLET_MARGIN_Y
			var bottom := cam.view_y() + sz.y + C.WASP_BULLET_MARGIN_Y
			if bx < left or bx > right or by < top or by > bottom:
				continue
		trails.append({"id": _next_part_id, "x": bx, "y": by, "age": 0})
		_next_part_id += 1
		# #1875: Waspbullet daña incluso si el jugador está atacando (Super/invencible lo filtra touch_chk_hurt).
		var bbox := Rect2i(Vector2i(bx, by) + C.WASP_BULLET_BOX.position, C.WASP_BULLET_BOX.size)
		for p: Player in lv.players:
			if p.dead or p.gone or p.drowning:
				continue
			if LevelTriggers.character_sensor_box(p).intersects(bbox):
				PlayerHealth.touch_chk_hurt(p, bx, lv)
		keep.append(b)
	bullets = keep


func _body_box() -> Rect2i:
	var rel: Rect2i
	if current_anim() == C.ROBO_WASP_ANIM_SHOOT:
		rel = C.ROBO_WASP_BOX_SHOOT_LEFT if facing_left else C.ROBO_WASP_BOX_SHOOT_RIGHT
	else:
		rel = C.ROBO_WASP_BOX_FLY_LEFT if facing_left else C.ROBO_WASP_BOX_FLY_RIGHT
	return Rect2i(Vector2i(x, y) + rel.position, rel.size)


func _check_players(lv: Level) -> void:
	var body_box := _body_box()
	for p: Player in lv.players:
		if p.dead or p.gone or p.drowning:
			continue
		# #1876 (orden de A1): hélices de Tails volando desde abajo antes que daño.
		if is_tails_propeller_hit(p, Vector2i(x, y)):
			var top_box := Rect2i(Vector2i(p.pixel_x(), p.pixel_y()) + C.FLYBOT_TOP_SENSOR_BOX.position,
				C.FLYBOT_TOP_SENSOR_BOX.size)
			if top_box.intersects(body_box) or LevelTriggers.character_sensor_box(p).intersects(body_box):
				kill_by(p, lv, C.FLYBOT_PROPELLER_YSP, Vector2i(x, y))
				return
		if not LevelTriggers.character_sensor_box(p).intersects(body_box):
			continue
		# #1880-#1881: ataque, invencibilidad, Super, Boost o planeo de Knuckles.
		if player_attacks_body(p, Vector2i(x, y)):
			kill_by(p, lv, standard_bounce_ysp(p, false), Vector2i(x, y))
			return
		# #1878: contacto sin ataque daña.
		PlayerHealth.touch_chk_hurt(p, x, lv)
