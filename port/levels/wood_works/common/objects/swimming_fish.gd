extends ZoneObject
## Pez nadador perseguidor (`Active object 29`).
## Guía: wood-works-jefes.md, enemigo 5B. A1 #2373, #2387-#2403; A2 #2573, #2586-#2602.
##
## Corrección del original: en las burbujas se usa la regla de A1 #2392-#2393
## (tope de burbujas y rango ±130 X / ±120 Y), omitida en A2 #2591-#2592.

const TRIGGER_TYPES: Array[String] = []
const OBJECT_NAME := "Active object 29"
const LAYER := 1

const HANDLE_BUBBLE := 1146
const EXPLOSION_EFFECT := "Effects_Explosion01"

var dead := false
var base_x := 0.0
var base_y := 0.0
var bob_deg := 0.0
var orbit_deg := 0.0
var amp_x := C.SWIMMING_FISH_AMP_INIT
var speed_deg := C.SWIMMING_FISH_SPEED_INIT
var alert := false
var facing := DIR_RIGHT
var _bubble_tick := 0
var _next_bubble_key := 0
## Burbujas activas: {id, x, y}.
var bubbles: Array = []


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
		o.base_x = float(o.spawn_x)
		o.base_y = float(o.spawn_y)
		out.append(o)
	inert.assign(keep)
	return out


func extra_handles() -> Array:
	return [HANDLE_BUBBLE]


func reset_spawn() -> void:
	super.reset_spawn()
	dead = false
	base_x = float(spawn_x)
	base_y = float(spawn_y)
	bob_deg = 0.0
	orbit_deg = 0.0
	amp_x = C.SWIMMING_FISH_AMP_INIT
	speed_deg = C.SWIMMING_FISH_SPEED_INIT
	alert = false
	facing = DIR_RIGHT
	_bubble_tick = 0
	bubbles.clear()


func body_box() -> Rect2i:
	var hx := C.SWIMMING_FISH_HOT_X_LEFT if facing == DIR_LEFT else C.SWIMMING_FISH_HOT_X_RIGHT
	return Rect2i(x - hx, y - C.SWIMMING_FISH_HOT_Y, C.SWIMMING_FISH_W, C.SWIMMING_FISH_H)


func visible_parts() -> Array:
	var base := get_instance_id()
	var parts: Array = [{"key": base, "id": id, "x": x, "y": y,
		"direction": facing, "shown": active and not dead}]
	for b: Dictionary in bubbles:
		parts.append({"key": "sf_bub_%d_%d" % [base, int(b["id"])], "handle": HANDLE_BUBBLE,
			"layer": LAYER, "x": int(b["x"]), "y": int(b["y"]),
			"direction": DIR_RIGHT, "shown": active})
	return parts


func step(level: Node) -> void:
	if not loaded:
		return
	_step_bubbles(level)
	if dead:
		return
	_patrol(level)
	var target := _nearest_player(level)
	if target != null:
		if not alert and absi(x - target.pixel_x()) < C.SWIMMING_FISH_ALERT_X \
				and absi(y - target.pixel_y()) < C.SWIMMING_FISH_ALERT_Y:
			alert = true
		if alert:
			_chase(target)
	_check_players(level)


func _patrol(level: Node) -> void:
	bob_deg = fmod(bob_deg + C.SWIMMING_FISH_BOB_STEP_DEG, 360.0)
	var py := base_y + sin(deg_to_rad(bob_deg)) * C.SWIMMING_FISH_BOB_AMP
	if level.water_level != null:
		py = maxf(py, float(level.water_level.level_y))
	y = roundi(py)
	orbit_deg = fmod(orbit_deg + speed_deg, 360.0)
	x = roundi(base_x + cos(deg_to_rad(orbit_deg)) * amp_x)
	if orbit_deg >= 180.0:
		facing = DIR_RIGHT
	elif orbit_deg > 0.0:
		facing = DIR_LEFT


func _chase(target: Player) -> void:
	if amp_x < C.SWIMMING_FISH_AMP_MAX:
		amp_x = minf(amp_x + C.SWIMMING_FISH_AMP_STEP, C.SWIMMING_FISH_AMP_MAX)
	if speed_deg < C.SWIMMING_FISH_SPEED_MAX:
		speed_deg = minf(speed_deg + C.SWIMMING_FISH_SPEED_STEP, C.SWIMMING_FISH_SPEED_MAX)
	var ty := float(target.pixel_y())
	if base_y < ty:
		base_y += C.SWIMMING_FISH_CHASE_Y_STEP
	elif base_y > ty:
		base_y -= C.SWIMMING_FISH_CHASE_Y_STEP
	_bubble_tick += 1
	if _bubble_tick >= C.SWIMMING_FISH_BUBBLE_PERIOD:
		_bubble_tick = 0
		if bubbles.size() < C.SWIMMING_FISH_BUBBLE_LIMIT \
				and absi(x - target.pixel_x()) < C.SWIMMING_FISH_BUBBLE_RANGE_X \
				and absi(y - target.pixel_y()) < C.SWIMMING_FISH_BUBBLE_RANGE_Y:
			var off := C.SWIMMING_FISH_BUBBLE_LEFT_OFF if facing == DIR_LEFT \
				else C.SWIMMING_FISH_BUBBLE_RIGHT_OFF
			_next_bubble_key += 1
			bubbles.append({"id": _next_bubble_key, "x": x + off.x, "y": y + off.y})


func _step_bubbles(level: Node) -> void:
	if bubbles.is_empty():
		return
	var top := -INF
	if level.water_level != null:
		top = float(level.water_level.level_y)
	elif level.camera != null:
		top = float(level.camera.cam_y)
	var alive: Array = []
	for b: Dictionary in bubbles:
		var by := int(b["y"]) - C.SWIMMING_FISH_BUBBLE_RISE
		if float(by) >= top:
			b["y"] = by
			alive.append(b)
	bubbles = alive


func _check_players(level: Node) -> void:
	var box := body_box()
	for p: Player in level.players:
		if p.dead or p.gone:
			continue
		if not LevelTriggers.character_sensor_box(p).intersects(box):
			continue
		if p.character.hits_from_below(p, Vector2i(x, y)):
			p.ysp = C.BADNIK_TAILS_BOUNCE_Y
			_kill(level, p)
			return
		if p.invincible or p.is_boosting() or p.spindash or p.rolling:
			p.ysp = mini(C.BADNIK_BOUNCE_MIN_Y, -p.ysp)
			if p.underwater:
				p.ysp += C.BADNIK_WATER_BOUNCE_ADD
			_kill(level, p)
			return
		PlayerHealth.touch_chk_hurt(p, x, level as Level)


func _kill(level: Node, p: Player) -> void:
	dead = true
	p.chain_bonus += 1
	var table: Array = C.BADNIK_CHAIN_POINTS
	var points: int = table[mini(p.chain_bonus - 1, table.size() - 1)]
	level.add_pending_score(p, points, C.BADNIK_SCORE_DELAY)
	request_sound(level, ObjectSampleNames.BADNIK_DESTROY)
	effect_requested.emit(EXPLOSION_EFFECT, Vector2i(x, y))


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
