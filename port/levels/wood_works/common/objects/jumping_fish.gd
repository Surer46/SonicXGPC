extends ZoneObject
## Generador `FishSpawn` y pez saltarín `Active object 28`.
## Guía: wood-works-jefes.md, enemigo 5A. A1 #2372-#2388; A2 #2572-#2587.
##
## Correcciones del original:
## - Las hélices de Tails también destruyen el pez en el Acto 2 y detienen al
##   generador dueño (A1 #2374 lo olvidaba y A2 lo omitía).
## - `tailsbird` no destruye todos los `flybot` (bug de A1 #2377).

const TRIGGER_TYPES: Array[String] = []
const OBJECT_NAME := "FishSpawn"
const LAYER := 1

const HANDLE_FISH := 1766
const EXPLOSION_EFFECT := "Effects_Explosion01"

## Estado del generador (bandera 0 invertida: true = sigue generando).
var spawner_alive := true
var spawn_timer := 0
## Peces activos: {id, x, y, fy, vy, angle}.
var fishes: Array = []
var _next_fish_key := 0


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
		o.kind = str(e.get("kind", "trigger"))
		o.spawn_x = int(e["x"])
		o.spawn_y = int(e["y"])
		o.x = o.spawn_x
		o.y = o.spawn_y
		out.append(o)
	inert.assign(keep)
	return out


func extra_handles() -> Array:
	return [HANDLE_FISH]


func reset_spawn() -> void:
	super.reset_spawn()
	spawner_alive = true
	spawn_timer = 0
	fishes.clear()


func visible_parts() -> Array:
	var base := get_instance_id()
	var parts: Array = [{"key": base, "id": id, "x": x, "y": y, "shown": false}]
	for f: Dictionary in fishes:
		parts.append({"key": "jf_%d_%d" % [base, int(f["id"])], "handle": HANDLE_FISH,
			"layer": LAYER, "x": int(f["x"]), "y": int(f["y"]),
			"direction": DIR_RIGHT, "angle": float(f["angle"]), "shown": active})
	return parts


func step(level: Node) -> void:
	if not loaded:
		return
	if spawner_alive and _player_in_spawn_range(level):
		spawn_timer += 1
		if spawn_timer == C.FISH_SPAWN_TICK:
			_spawn_fish()
		if spawn_timer > C.FISH_SPAWN_PERIOD_END:
			spawn_timer = 0
	_step_fishes(level)


func _player_in_spawn_range(level: Node) -> bool:
	for p: Player in level.players:
		if p.dead or p.gone:
			continue
		if absi(x - p.pixel_x()) < C.FISH_SPAWN_RANGE_X \
				and absi(y - p.pixel_y()) < C.FISH_SPAWN_RANGE_Y:
			return true
	return false


func _spawn_fish() -> void:
	_next_fish_key += 1
	fishes.append({
		"id": _next_fish_key,
		"x": x,
		"y": y,
		"fy": float(y),
		"vy": C.JUMPING_FISH_INIT_VY,
		"angle": 0.0,
	})


func _step_fishes(level: Node) -> void:
	if fishes.is_empty():
		return
	var bottom := INF
	if level.camera != null:
		bottom = float(level.camera.cam_y + level.camera.screen_size().y + C.JUMPING_FISH_DESPAWN_MARGIN)
	var alive: Array = []
	for f: Dictionary in fishes:
		f["vy"] = float(f["vy"]) + C.JUMPING_FISH_GRAVITY
		f["y"] = roundi(float(f["fy"]))
		f["fy"] = float(f["fy"]) + float(f["vy"])
		if float(f["angle"]) > C.JUMPING_FISH_SPIN_MIN_DEG \
				and float(f["vy"]) >= C.JUMPING_FISH_SPIN_VY:
			f["angle"] = float(f["angle"]) + C.JUMPING_FISH_SPIN_STEP_DEG
		if float(f["vy"]) >= 0.0 and float(f["fy"]) > bottom:
			continue
		if _check_fish(level, f):
			continue
		alive.append(f)
	fishes = alive


## Devuelve true si el pez murió al chocar con un jugador.
func _check_fish(level: Node, f: Dictionary) -> bool:
	var fx := int(f["x"])
	var fy := int(f["y"])
	var box := Rect2i(fx - C.JUMPING_FISH_HOT_X, fy - C.JUMPING_FISH_HOT_Y,
		C.JUMPING_FISH_W, C.JUMPING_FISH_H)
	for p: Player in level.players:
		if p.dead or p.gone:
			continue
		if not LevelTriggers.character_sensor_box(p).intersects(box):
			continue
		if p.character.hits_from_below(p, Vector2i(fx, fy)):
			p.ysp = C.BADNIK_TAILS_BOUNCE_Y
			_kill_fish(level, p, fx, fy)
			return true
		if p.invincible or p.is_boosting() or p.spindash or p.rolling:
			p.ysp = mini(C.BADNIK_BOUNCE_MIN_Y, -p.ysp)
			if p.underwater:
				p.ysp += C.BADNIK_WATER_BOUNCE_ADD
			_kill_fish(level, p, fx, fy)
			return true
		PlayerHealth.touch_chk_hurt(p, fx, level as Level)
	return false


func _kill_fish(level: Node, p: Player, fx: int, fy: int) -> void:
	spawner_alive = false
	p.chain_bonus += 1
	var table: Array = C.BADNIK_CHAIN_POINTS
	var points: int = table[mini(p.chain_bonus - 1, table.size() - 1)]
	level.add_pending_score(p, points, C.BADNIK_SCORE_DELAY)
	request_sound(level, ObjectSampleNames.BADNIK_DESTROY)
	effect_requested.emit(EXPLOSION_EFFECT, Vector2i(fx, fy))
