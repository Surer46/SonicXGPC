extends ZoneObject
## Badnik `monkeypos` con cuerpo (`monkeytits`) y dos brazos de 3 eslabones.
## Guía: wood-works-jefes.md, enemigo 4. A1 #1740-#1760; A2 #1863-#1883.
##
## Cada `monkeypos` instancia su propio cuerpo, brazos y restos en lugar de
## compartir una plantilla global como el original.

const TRIGGER_TYPES: Array[String] = []
const OBJECT_NAME := "monkeypos"
const LAYER := 1

const HANDLE_BODY := 1840
const ARM_LEFT_HANDLES := [1790, 1992, 1794]
const ARM_RIGHT_HANDLES := [1866, 1873, 1876]
const HANDLE_DEBRIS := 1887
const EXPLOSION_EFFECT := "Effects_Explosion01"

## Estado del péndulo (A, B, C, bandera 0).
var dead := false
var phase_deg := 0
var stretch := C.MONKEY_STRETCH_MIN
var near_ticks := 0
var body_x := 0
var body_y := 0
var facing := DIR_RIGHT
var in_range := false
## Eslabones: cada entrada es [handle, x, y].
var _arms: Array = []
## Restos `bossexplod 3`: cada entrada es {fx, fy, vx, vy, angle}.
var _debris: Array = []


static func claim(inert: Array, _params: Dictionary) -> Array:
	var out: Array = []
	var keep: Array = []
	for e: Dictionary in inert:
		if str(e["object"]) != OBJECT_NAME:
			keep.append(e)
			continue
		var o: ZoneObject = new()
		o.id = int(e["id"])
		o.object_name = OBJECT_NAME
		o.kind = str(e.get("kind", "enemy"))
		o.spawn_x = int(e["x"])
		o.spawn_y = int(e["y"])
		o.x = o.spawn_x
		o.y = o.spawn_y
		o.body_x = o.spawn_x
		o.body_y = o.spawn_y
		out.append(o)
	inert.assign(keep)
	return out


func extra_handles() -> Array:
	return [HANDLE_BODY, ARM_LEFT_HANDLES[0], ARM_LEFT_HANDLES[1], ARM_LEFT_HANDLES[2],
		ARM_RIGHT_HANDLES[0], ARM_RIGHT_HANDLES[1], ARM_RIGHT_HANDLES[2], HANDLE_DEBRIS]


func reset_spawn() -> void:
	super.reset_spawn()
	dead = false
	phase_deg = 0
	stretch = C.MONKEY_STRETCH_MIN
	near_ticks = 0
	body_x = spawn_x
	body_y = spawn_y
	facing = DIR_RIGHT
	in_range = false
	_arms.clear()
	_debris.clear()


func body_box() -> Rect2i:
	var hx := C.MONKEY_BODY_HOT_X_LEFT if facing == DIR_LEFT else C.MONKEY_BODY_HOT_X_RIGHT
	return Rect2i(body_x - hx, body_y - C.MONKEY_BODY_HOT_Y, C.MONKEY_BODY_W, C.MONKEY_BODY_H)


func visible_parts() -> Array:
	var base := get_instance_id()
	var parts: Array = [{"key": base, "id": id, "x": x, "y": y, "shown": active}]
	var show_monkey := active and not dead and in_range
	for i in _arms.size():
		var a: Array = _arms[i]
		parts.append({"key": "mk_arm_%d_%d" % [base, i], "handle": int(a[0]),
			"layer": LAYER, "x": int(a[1]), "y": int(a[2]),
			"direction": DIR_RIGHT, "shown": show_monkey})
	parts.append({"key": "mk_body_%d" % base, "handle": HANDLE_BODY,
		"layer": LAYER, "x": body_x, "y": body_y,
		"direction": facing, "shown": show_monkey})
	for i in _debris.size():
		var d: Dictionary = _debris[i]
		parts.append({"key": "mk_deb_%d_%d" % [base, i], "handle": HANDLE_DEBRIS,
			"layer": LAYER, "x": roundi(float(d["fx"])), "y": roundi(float(d["fy"])),
			"direction": DIR_RIGHT, "angle": float(d["angle"]), "shown": active})
	return parts


func step(level: Node) -> void:
	if not loaded:
		return
	_step_debris(level)
	var underwater: bool = level.water_level != null and y > level.water_level.level_y
	var step_deg := C.MONKEY_PHASE_STEP_WATER if underwater else C.MONKEY_PHASE_STEP_AIR
	phase_deg = (phase_deg + step_deg) % 360
	if dead:
		return
	var target := _nearest_player(level)
	if target == null:
		in_range = false
		return
	var dx := absi(x - target.pixel_x())
	var dy := absi(y - target.pixel_y())
	in_range = dx < C.MONKEY_RANGE_X and dy < C.MONKEY_RANGE_Y
	_update_stretch(dx, dy, underwater)
	if in_range:
		_place_parts()
		_check_players(level)


func _update_stretch(dx: int, dy: int, underwater: bool) -> void:
	var step_s := C.MONKEY_STRETCH_STEP_WATER if underwater else C.MONKEY_STRETCH_STEP_AIR
	if dx < C.MONKEY_STRETCH_RANGE_X and dy < C.MONKEY_STRETCH_RANGE_Y:
		near_ticks += 1
	else:
		near_ticks = 0
	if near_ticks > C.MONKEY_STRETCH_DELAY and stretch < C.MONKEY_STRETCH_MAX:
		stretch = minf(stretch + step_s, C.MONKEY_STRETCH_MAX)
	elif near_ticks == 0 and stretch > C.MONKEY_STRETCH_MIN:
		stretch = maxf(stretch - step_s, C.MONKEY_STRETCH_MIN)


func _place_parts() -> void:
	var theta := cos(deg_to_rad(float(phase_deg))) * C.MONKEY_SWING_MAX_DEG
	var sin_t := sin(deg_to_rad(theta))
	var cos_t := cos(deg_to_rad(theta))
	body_x = roundi(float(x) + sin_t * C.MONKEY_BODY_RADIUS)
	body_y = roundi(float(y) + cos_t * (C.MONKEY_BODY_RADIUS * stretch))
	if phase_deg > 0 and phase_deg < 180:
		facing = DIR_LEFT
	elif phase_deg > 180:
		facing = DIR_RIGHT
	_arms.clear()
	for i in C.MONKEY_ARM_RADII.size():
		var r := float(C.MONKEY_ARM_RADII[i])
		var lx := roundi((float(x) - C.MONKEY_ARM_OFFSET_X) + sin_t * r)
		var ly := roundi(float(y) + cos_t * (r * stretch))
		_arms.append([ARM_LEFT_HANDLES[i], lx, ly])
	for i in C.MONKEY_ARM_RADII.size():
		var r := float(C.MONKEY_ARM_RADII[i])
		var rx := roundi((float(x) + C.MONKEY_ARM_OFFSET_X) + sin_t * r)
		var ry := roundi(float(y) + cos_t * (r * stretch))
		_arms.append([ARM_RIGHT_HANDLES[i], rx, ry])


func _check_players(level: Node) -> void:
	var box := body_box()
	for p: Player in level.players:
		if p.dead or p.gone:
			continue
		if absi(x - p.pixel_x()) >= C.MONKEY_RANGE_X or absi(y - p.pixel_y()) >= C.MONKEY_RANGE_Y:
			continue
		if not LevelTriggers.character_sensor_box(p).intersects(box):
			continue
		if p.character.hits_from_below(p, Vector2i(body_x, body_y)):
			p.ysp = C.BADNIK_TAILS_BOUNCE_Y
			_kill(level, p)
			return
		if p.invincible or p.is_boosting() or p.spindash or p.rolling:
			p.ysp = mini(C.BADNIK_BOUNCE_MIN_Y, -p.ysp)
			if p.underwater:
				p.ysp += C.BADNIK_WATER_BOUNCE_ADD
			_kill(level, p)
			return
		PlayerHealth.touch_chk_hurt(p, body_x, level as Level)


func _kill(level: Node, p: Player) -> void:
	dead = true
	in_range = false
	p.chain_bonus += 1
	var table: Array = C.BADNIK_CHAIN_POINTS
	var points: int = table[mini(p.chain_bonus - 1, table.size() - 1)]
	level.add_pending_score(p, points, C.BADNIK_SCORE_DELAY)
	request_sound(level, ObjectSampleNames.BADNIK_DESTROY)
	effect_requested.emit(EXPLOSION_EFFECT, Vector2i(body_x, body_y))
	_spawn_debris(level)


func _spawn_debris(level: Node) -> void:
	_debris.clear()
	for _i in C.MONKEY_DEBRIS_COUNT:
		var dir := -1.0 if level.next_random(2) == 0 else 1.0
		var vx := dir * (C.MONKEY_DEBRIS_VX_MIN + float(level.next_random(C.MONKEY_DEBRIS_VX_RAND)))
		var vy := C.MONKEY_DEBRIS_VY_MIN - float(level.next_random(C.MONKEY_DEBRIS_VY_RAND))
		_debris.append({"fx": float(body_x), "fy": float(body_y), "vx": vx, "vy": vy, "angle": 0.0})


func _step_debris(level: Node) -> void:
	if _debris.is_empty():
		return
	var bottom := INF
	if level.camera != null:
		bottom = float(level.camera.cam_y + level.camera.screen_size().y + C.MONKEY_DEBRIS_DESPAWN_MARGIN)
	var alive: Array = []
	for d: Dictionary in _debris:
		d["vy"] = float(d["vy"]) + C.MONKEY_DEBRIS_GRAVITY
		d["fx"] = float(d["fx"]) + float(d["vx"])
		d["fy"] = float(d["fy"]) + float(d["vy"])
		d["angle"] = fmod(float(d["angle"]) + C.MONKEY_DEBRIS_SPIN_DEG, 360.0)
		if float(d["fy"]) <= bottom:
			alive.append(d)
	_debris = alive


func _nearest_player(level: Node) -> Player:
	var best: Player = null
	var best_d := 0
	for p: Player in level.players:
		if p.dead or p.gone:
			continue
		var d := absi(p.pixel_x() - x) + absi(p.pixel_y() - y)
		if best == null or d < best_d:
			best = p
			best_d = d
	return best
