extends BossActor
## Eggman del Acto 2 (`Active 64`, agua, cinta `ConveyerRight 2` y flotador
## `Active object 6`). Guía: wood-works-jefes.md §9 (A2 #2318-#2411, #326, #354).
##
## x / y son el hotspot de `Active 64`. La cámara de la arena y la cápsula son de
## ActEnd (level.act_end). Los bordes de la vista del original (320 px) se miden
## desde `boss_camera_min`, así la pelea no depende del ancho de pantalla.
##
## Corregido respecto al original: `Active 102` (el suelo que parte los restos)
## vale con los tres personajes (#197 lo quitaba sin Knuckles).

## Disparadores del layout que necesita (ZoneRules.trigger_types).
const TRIGGER_TYPES: Array[String] = []

const ENEMY_TYPE := "eggman_wood_works"
const BELT_OBJECT := "ConveyerRight 2"
const FLOAT_OBJECT := "Active object 6"
## #2323 los destruye al cargar y nada los vuelve a crear.
const DEAD_OBJECTS: Array[String] = ["bossdisk", "Fire Ball", "Active 65"]

## Handles de Fusion de lo que se crea en la pelea.
const DUST := 462  # 'Effects_Dust01'
const BUBBLE := 2048  # 'bossbubble'
const ESCAPE_POD := 862  # 'Active object 12'
const HULL := 2246  # 'bossmash1'
const PLATE := 2242  # 'bossmash2'
const HULL_PART_A := 2020  # 'bossmash3'
const HULL_PART_B := 2177  # 'bossmash4'
const ANIM_DUST := 4


## Cinta como sólido: x / y son el centro de su caja.
class Belt extends LevelObject:
	pass


var belt := Belt.new()
var belt_id := -1
var float_id := -1

var started := false
var visible := false
## Active 64 A (en décimas), B, D y T (décimas de px por tick).
## _moved_y: px que la nave bajó en este tick.
var _moved_y := 0
var base_y10 := 0
var base_x := 0
var descent := 0
var fall10 := 0
## Active 64 S, O, N y P.
var cycle := 0
var hits_left := C.BELT_EGG_HITS
var invuln := 0
var defeat_ticks := 0
var anim := 0
var facing_left := true
## Banderas 11 (posado en la cinta) y 12 (el flotador daña); second_drop marca la
## caída de #2371, una por ciclo.
var landed := false
var float_armed := false
var second_drop := false
## ConveyerRight 2 C, en centésimas de px por tick.
var belt_speed := 0
## Active object 6: A (centésimas de px), D (centésimas de grado), E (décimas), F
## (centésimas de grado por tick), G (medios px), H, I y su bandera 5.
var float_a100 := 0
var float_angle100 := 0
var float_radius10 := C.BELT_EGG_FLOAT_RADIUS_MIN
var float_spin100 := 0
var float_g2 := 0
var float_lift := 0
var float_tilt := 0
var whirling := false
var float_x := 0
var float_y := 0
var _float_home := Vector2i.ZERO
## Master_Level B, la Y del agua mientras manda la pelea.
var water_y := 0
## Burbujas: {x, y, x0, y8, speed, angle, step, amp}.
var bubbles: Array[Dictionary] = []
## Polvo de la cinta: {x, y, x8, y8, vx8, vy8, age}.
var dust: Array[Dictionary] = []
## Restos: {handle, x, y, x10, y10, vx10, vy10, angle}.
var debris: Array[Dictionary] = []
var shake_ticks := 0
var shake := Vector2i.ZERO
var music_fade := 0
var _escape_item := {}
## Cambios del agua apartados mientras manda la pelea (#2325 anula #4).
var _water_changes: Array[Dictionary] = []
var _water_taken := false


static func claim(inert: Array, params: Dictionary, _character: int) -> Array:
	var boss: BossActor = null
	for e: Dictionary in inert:
		if str(params.get(int(e["id"]), {}).get("enemy_type", "")) == ENEMY_TYPE:
			boss = new()
			boss.id = int(e["id"])
			boss.object_name = str(e["object"])
			boss.kind = "enemy"
			boss.x = int(e["x"])
			boss.y = int(e["y"])
			boss.spawn_x = boss.x
			boss.spawn_y = boss.y
	if boss == null:
		return []
	var keep: Array = []
	for e: Dictionary in inert:
		if not boss._take_piece(e):
			keep.append(e)
	inert.assign(keep)
	return [boss]


func _take_piece(e: Dictionary) -> bool:
	var object := str(e["object"])
	var at := Vector2i(int(e["x"]), int(e["y"]))
	if object == BELT_OBJECT:
		belt_id = int(e["id"])
		belt.id = belt_id
		belt.width_pixels = C.BELT_EGG_BELT_SIZE.x / 2
		belt.spawn_x = at.x + belt.width_pixels
		belt.spawn_y = at.y + C.BELT_EGG_BELT_SIZE.y / 2
		belt.reset_spawn()
	elif object == FLOAT_OBJECT:
		float_id = int(e["id"])
		_home_float(at)
	elif int(e["id"]) != id and object not in DEAD_OBJECTS:
		return false
	return true


## #2323: A = x0 - 280, G = y0.
func _home_float(at: Vector2i) -> void:
	float_a100 = (at.x - C.BELT_EGG_FLOAT_BACK) * 100
	float_g2 = at.y * 2
	float_x = floori(float_a100 / 100.0) + C.BELT_EGG_FLOAT_RADIUS_MIN / 10
	float_y = at.y
	_float_home = at


# --- Interfaz de jefe ---------------------------------------------------------

func is_defeated() -> bool:
	return started and hits_left <= 0


func confines_players() -> bool:
	return started and hits_left > 0


## El suelo de la arena es la cinta, no tiles: la vista de altura fija (A270)
## buscaría el terreno mucho más arriba. Sigue al jugador en vertical.
func camera_follows_player() -> bool:
	return true


func restores_level_music_on_stop() -> bool:
	return true


func preload_track() -> String:
	return C.BELT_EGG_MUSIC_BOSS


func shake_offset() -> Vector2i:
	return shake


func on_player_removed(p: Player) -> void:
	belt.set_standing(p, false)


func layout_ids() -> Array:
	return [id, belt_id, float_id]


func visible_parts() -> Array:
	# #2323 lo oculta y solo #2333, ya abajo, lo muestra.
	var shown := started and descent >= C.BELT_EGG_DESCENT \
		and defeat_ticks < C.BELT_EGG_DEFEAT_ESCAPE
	var belt_anim_speed := absi(belt_speed) / 10
	return [
		{"key": "belt_egg_belt", "id": belt_id, "x": belt.x - C.BELT_EGG_BELT_SIZE.x / 2,
			"y": belt.y - C.BELT_EGG_BELT_SIZE.y / 2,
			"direction": DIR_LEFT if belt_speed < 0 else DIR_RIGHT,
			"speed": belt_anim_speed},
		{"key": get_instance_id(), "id": id, "x": x, "y": y, "shown": visible, "anim": anim,
			"direction": DIR_LEFT if facing_left else DIR_RIGHT, "front": visible},
		{"key": "belt_egg_float", "id": float_id, "x": float_x, "y": float_y, "shown": shown,
			"angle": (360 - float_tilt) % 360, "front": shown},
	]


func effect_mirrors() -> Array:
	var out: Array = []
	for d: Dictionary in dust:
		out.append({"item": d, "handle": DUST, "direction": DIR_RIGHT, "x": d["x"], "y": d["y"],
			"anim": ANIM_DUST, "age": d["age"]})
	for b: Dictionary in bubbles:
		out.append({"item": b, "handle": BUBBLE, "direction": DIR_RIGHT, "x": b["x"], "y": b["y"]})
	for d: Dictionary in debris:
		out.append({"item": d, "handle": d["handle"], "direction": DIR_RIGHT, "x": d["x"],
			"y": d["y"], "angle": d["angle"]})
	if escape_active:
		out.append({"item": _escape_item, "handle": ESCAPE_POD, "direction": DIR_RIGHT,
			"x": escape_x, "y": escape_y, "anim": 1})
	return out


# --- Tick ---------------------------------------------------------------------

func step(level: Node) -> void:
	_step_belt_solid(level)
	if not started:
		_step_arrival(level)
		if not started:
			return
	var fighting := descent >= C.BELT_EGG_DESCENT
	_step_reject_wait(fighting)
	_step_escape(level)
	_step_debris(level)
	_step_entry()
	if fighting and hits_left > 0:
		_step_cycle(level)
	_step_belt_speed(level)
	_step_float(level)
	_step_position(level)
	_step_water(level)
	_step_bubbles(level)
	_step_dust()
	_step_hits(level, fighting)
	_step_damage(level)
	_step_anim()
	_step_defeat(level)
	_step_shake(level)


func reset_fight() -> void:
	reset_spawn()
	belt.reset_spawn()
	_home_float(_float_home)
	started = false
	visible = false
	_moved_y = 0
	base_y10 = 0
	base_x = 0
	descent = 0
	fall10 = 0
	cycle = 0
	hits_left = C.BELT_EGG_HITS
	invuln = 0
	reject_wait = 0
	defeat_ticks = 0
	anim = 0
	facing_left = true
	landed = false
	float_armed = false
	second_drop = false
	belt_speed = 0
	float_angle100 = 0
	float_radius10 = C.BELT_EGG_FLOAT_RADIUS_MIN
	float_spin100 = 0
	float_lift = 0
	float_tilt = 0
	whirling = false
	bubbles.clear()
	dust.clear()
	debris.clear()
	shake_ticks = 0
	shake = Vector2i.ZERO
	music_fade = 0
	flash_on = false
	escape_active = false
	escape_x = 0
	escape_y = 0
	_escape_units = 0
	_escape_speed = 0


func on_player_respawn(p: Player, level: Level) -> void:
	if not respawn_starts(p, level, started):
		return
	if started and defeat_ticks < C.BELT_EGG_DEFEAT_FLASH:
		music_requested.emit("stop", C.BELT_EGG_MUSIC_BOSS, 0)
	if hits_left > 0:
		_release_water(level)
		reset_fight()


# --- Llegada (#2318-#2325) ----------------------------------------------------

## A2 #2322 no exige que el jugador pise el suelo.
func _step_arrival(level: Level) -> void:
	var end := level.act_end
	if end == null or not end.boss_min_active or end.signpost != null \
			or not level.players.any(_alive):
		return
	var track := level.zone.music_track
	var full := level.zone.music_volume
	if music_fade < full and end.boss_b > 0:
		music_fade += 1
		music_requested.emit("channel_volume", track, full - music_fade)
	if music_fade < full:
		return
	started = true
	visible = true
	base_y10 = y * 10
	base_x = x
	_take_water(level)
	music_requested.emit("stop", track, 0)
	music_requested.emit("play", C.BELT_EGG_MUSIC_BOSS, C.BELT_EGG_MUSIC_BOSS_VOLUME)


## #2325 / #2326: agua en 1920; los cambios por posición dejan de contar.
func _take_water(level: Level) -> void:
	water_y = C.BELT_EGG_WATER_START
	var water := level.water_level
	if water == null:
		return
	_water_changes.assign(water.changes)
	_water_taken = true
	water.changes.clear()
	water.level_y = water_y
	water.set_target(water_y)


func _release_water(level: Level) -> void:
	var water := level.water_level
	if water == null or not _water_taken:
		return
	_water_taken = false
	water.changes.assign(_water_changes)
	water.level_y = water.initial_level_y
	water.set_target(water.initial_level_y)


# --- Entrada y ciclo (#2330-#2333, #2339-#2341, #2366-#2374) ------------------

func _step_entry() -> void:
	if descent < C.BELT_EGG_DESCENT:
		base_y10 += 10
		descent += 1


## Bordes de la vista del original en la arena.
static func _left(level: Level) -> int:
	return level.act_end.boss_min_x - C.BELT_EGG_VIEW_HALF_W


static func _right(level: Level) -> int:
	return level.act_end.boss_min_x + C.BELT_EGG_VIEW_HALF_W


func _step_cycle(level: Level) -> void:
	cycle += 1
	base_y10 += fall10
	_step_fall()
	var left := _left(level)
	if cycle > C.BELT_EGG_RISE_AT and cycle < C.BELT_EGG_RISE_END \
			and base_y10 > C.BELT_EGG_RISE_Y * 10:
		base_y10 -= 10
	if cycle > C.BELT_EGG_LEFT_AT and cycle < C.BELT_EGG_LEFT_END \
			and base_x > left + C.BELT_EGG_LEFT_STOP:
		base_x -= C.BELT_EGG_SLIDE
	if cycle > C.BELT_EGG_DRAIN_AT and cycle < C.BELT_EGG_RETURN_AT \
			and water_y >= C.BELT_EGG_WATER_LOW and base_x > left + C.BELT_EGG_EDGE_STOP:
		base_x -= C.BELT_EGG_SLIDE
	if not second_drop and cycle > C.BELT_EGG_DROP_AT and base_x <= left + C.BELT_EGG_EDGE_STOP:
		second_drop = true
		landed = false
		fall10 = 0
	_step_return(level)


## #2339 / #2340: cae sobre la cinta.
func _step_fall() -> void:
	if landed or cycle <= C.BELT_EGG_FALL_AT:
		return
	fall10 = mini(fall10 + C.BELT_EGG_FALL_ACCEL, C.BELT_EGG_FALL_MAX)
	if touches_belt():
		landed = true
		float_armed = true
		fall10 = 0
		sound_requested.emit(C.BELT_EGG_SOUND_LAND)


## #2372-#2374.
func _step_return(level: Level) -> void:
	var target := _right(level) - C.BELT_EGG_RIGHT_STOP
	if cycle > C.BELT_EGG_CLIMB_AT and base_y10 > C.BELT_EGG_CLIMB_Y * 10:
		base_y10 -= 10
	if cycle > C.BELT_EGG_RETURN_AT and base_x < target:
		base_x += C.BELT_EGG_SLIDE
	if cycle > C.BELT_EGG_RESET_AT and base_x >= target:
		cycle = 0
		fall10 = 0
		landed = false
		second_drop = false


func _step_position(level: Level) -> void:
	if hits_left <= 0:
		return
	x = base_x + C.BELT_EGG_SWAY
	var old_y := y
	y = floori(base_y10 / 10.0) - C.BELT_EGG_LIFT
	_moved_y = y - old_y
	var middle := _left(level) + C.BELT_EGG_VIEW_HALF_W
	if base_x > middle:
		facing_left = true
	elif base_x < middle:
		facing_left = false


func body_rect() -> Rect2i:
	var hot := C.BELT_EGG_HOT_LEFT if facing_left else C.BELT_EGG_HOT_RIGHT
	return Rect2i(Vector2i(x, y) - hot, C.BELT_EGG_BODY_SIZE)


func belt_rect() -> Rect2i:
	return Rect2i(Vector2i(belt.x, belt.y) - C.BELT_EGG_BELT_SIZE / 2, C.BELT_EGG_BELT_SIZE)


## Con la posición del tick anterior, como la colisión de Fusion.
func touches_belt() -> bool:
	var body := body_rect()
	var top := belt_rect()
	return body.end.y >= top.position.y and body.position.x < top.end.x \
		and body.end.x > top.position.x


# --- Cinta (#2341-#2347, #2375, #2378, #2379) ---------------------------------

## La cinta es sólida siempre y arrastra a quien esté encima.
func _step_belt_solid(level: Level) -> void:
	var half := C.BELT_EGG_BELT_SIZE.y / 2
	for p: Player in level.players:
		SolidObject.solid_always(belt, p, belt.width_pixels + C.PLATFORM_SOLID_EXTRA_W,
			half, half + C.PLATFORM_SOLID_EXTRA_D3)
		if belt.is_standing(p) and _alive(p) and not p.drowning and belt_speed != 0:
			_push(p, signi(belt_speed), absi(belt_speed) * (1 << C.SUBPIXEL_SHIFT) / 100)


## Mueve a p `amount` subpíxeles hacia dir sin meterlo en una pared.
static func _push(p: Player, dir: int, amount: int) -> void:
	var room := maxi(p.wall_room(dir), 0) << C.SUBPIXEL_SHIFT
	p.x_sub += dir * mini(amount, room)


func _step_belt_speed(level: Level) -> void:
	if hits_left <= 0:
		belt_speed = 0
		return
	if started and descent >= C.BELT_EGG_DESCENT and touches_belt():
		# #2341 / #2342.
		if cycle < C.BELT_EGG_PUSH_RIGHT_END:
			belt_speed = mini(belt_speed + C.BELT_EGG_BELT_ACCEL, C.BELT_EGG_BELT_MAX)
		elif cycle > C.BELT_EGG_PUSH_LEFT_AT:
			belt_speed = maxi(belt_speed - C.BELT_EGG_BELT_ACCEL, -C.BELT_EGG_BELT_MAX)
		# #2378 / #2379: en abanico hacia el lado del empuje.
		if cycle < C.BELT_EGG_PUSH_LEFT_AT:
			_add_dust(level, 0)
		elif cycle > C.BELT_EGG_PUSH_LEFT_AT:
			_add_dust(level, C.BELT_EGG_DUST_DIR_LEFT)
	else:
		_brake_belt(level)


## #2343-#2345: sin la nave encima solo frena según S y dónde esté el flotador.
func _brake_belt(level: Level) -> void:
	if absi(belt_speed) < C.BELT_EGG_BELT_STOP:
		belt_speed = 0
	elif cycle > C.BELT_EGG_PUSH_LEFT_AT and belt_speed < 0 \
			and float_a100 < (_right(level) - C.BELT_EGG_BRAKE_LEFTWARD_X) * 100:
		belt_speed += C.BELT_EGG_BELT_BRAKE
	elif cycle < C.BELT_EGG_PUSH_RIGHT_END and belt_speed > 0 \
			and float_a100 > (_left(level) + C.BELT_EGG_BRAKE_RIGHTWARD_X) * 100:
		belt_speed -= C.BELT_EGG_BELT_BRAKE


func _add_dust(level: Level, first_dir: int) -> void:
	var dir := first_dir + level.next_random(C.BELT_EGG_DUST_DIR_COUNT)
	var angle := deg_to_rad(dir * C.FUSION_DIR_STEP_DEG)
	var speed := C.BELT_EGG_DUST_SPEED + level.next_random(C.BELT_EGG_DUST_SPEED_RAND)
	var at := Vector2i(x, y) + C.BELT_EGG_DUST_OFFSET
	dust.append({"x": at.x, "y": at.y, "x8": at.x * 8, "y8": at.y * 8,
		"vx8": roundi(cos(angle) * speed), "vy8": -roundi(sin(angle) * speed), "age": 0})


func _step_dust() -> void:
	for d: Dictionary in dust:
		d["age"] += 1
		d["x8"] += d["vx8"]
		d["y8"] += d["vy8"]
		d["x"] = floori(d["x8"] / 8.0)
		d["y"] = floori(d["y8"] / 8.0)
	dust.assign(dust.filter(func(d: Dictionary) -> bool: return d["age"] < C.BELT_EGG_DUST_TICKS))


# --- Flotador (#2333, #2353-#2364, #2376, #2377) ------------------------------

func _step_float(level: Level) -> void:
	if descent < C.BELT_EGG_DESCENT or defeat_ticks >= C.BELT_EGG_DEFEAT_ESCAPE:
		return
	if whirling:
		_step_whirl_up()
		_pull_players(level)
	else:
		_step_whirl_down()
	float_angle100 = (float_angle100 + float_spin100) % 36000
	float_a100 += belt_speed
	var radius := float_radius10 / 10.0
	float_x = floori(float_a100 / 100.0 + cos(deg_to_rad(float_angle100 / 100.0)) * radius)
	float_y = floori(float_g2 / 2.0 - sin(deg_to_rad(float_tilt)) * C.BELT_EGG_FLOAT_BOB)
	_wrap_float(level)


## #2376 / #2377: según el sentido de la cinta y la x dibujada.
func _wrap_float(level: Level) -> void:
	if belt_speed > 0 and float_x > _right(level) + C.BELT_EGG_FLOAT_WRAP:
		float_a100 = (_left(level) - C.BELT_EGG_FLOAT_REENTRY) * 100
	elif belt_speed < 0 and float_x < _left(level) - C.BELT_EGG_FLOAT_WRAP:
		float_a100 = (_right(level) + C.BELT_EGG_FLOAT_REENTRY) * 100


func _step_whirl_up() -> void:
	float_spin100 = mini(float_spin100 + C.BELT_EGG_SPIN_ACCEL, C.BELT_EGG_SPIN_MAX)
	if float_lift < C.BELT_EGG_LIFT_TICKS:
		float_lift += 1
		float_g2 -= 1
		return
	float_tilt = (float_tilt + C.BELT_EGG_TILT_STEP) % 360
	float_radius10 = mini(float_radius10 + C.BELT_EGG_RADIUS_STEP, C.BELT_EGG_FLOAT_RADIUS_MAX)


func _step_whirl_down() -> void:
	float_spin100 = maxi(float_spin100 - C.BELT_EGG_SPIN_BRAKE, 0)
	if float_lift > 0:
		float_lift -= 1
		float_g2 += 1
	float_radius10 = maxi(float_radius10 - C.BELT_EGG_RADIUS_STEP, C.BELT_EGG_FLOAT_RADIUS_MIN)


## #2363 / #2364: la corriente atrae hacia la nave.
func _pull_players(level: Level) -> void:
	for p: Player in level.players:
		if _alive(p) and p.pixel_x() != x:
			_push(p, signi(x - p.pixel_x()), C.BELT_EGG_PULL)


# --- Agua y burbujas (#2335-#2338, #2349-#2353) -------------------------------

func _water_target(level: Level) -> int:
	if hits_left <= 0 or cycle < C.BELT_EGG_FALL_AT or cycle > C.BELT_EGG_DRAIN_AT:
		return C.BELT_EGG_WATER_LOW
	if base_x < _left(level) + C.BELT_EGG_FLOOD_X \
			and cycle > C.BELT_EGG_FALL_AT and cycle < C.BELT_EGG_DRAIN_AT:
		return C.BELT_EGG_WATER_HIGH
	return water_y


func _step_water(level: Level) -> void:
	if hits_left <= 0 or cycle > C.BELT_EGG_DRAIN_AT:
		whirling = false
	if cycle == 0:
		return
	water_y +=signi(_water_target(level) - water_y)
	if level.water_level != null and _water_taken:
		level.water_level.level_y = water_y
		level.water_level.set_target(water_y)


func _step_bubbles(level: Level) -> void:
	for b: Dictionary in bubbles:
		b["y8"] -= b["speed"]
		b["y"] = floori(b["y8"] / 8.0)
		b["angle"] = (b["angle"] + b["step"]) % 360
		b["x"] = floori(b["x0"] + cos(deg_to_rad(b["angle"])) * b["amp"])
	bubbles.assign(bubbles.filter(func(b: Dictionary) -> bool: return b["y"] >= water_y))
	if hits_left <= 0:
		bubbles.clear()
		return
	if water_y > C.BELT_EGG_WATER_HIGH or cycle > C.BELT_EGG_DRAIN_AT:
		return
	_add_bubble(level)
	if bubbles.size() > C.BELT_EGG_BUBBLES_TO_WHIRL:
		whirling = true


func _add_bubble(level: Level) -> void:
	var spread := C.BELT_EGG_BUBBLE_SPREAD
	var bx: int = x + level.next_random(spread) - spread / 2
	var by: int = _view(level).end.y + C.BELT_EGG_BUBBLE_DY \
		+ level.next_random(C.BELT_EGG_BUBBLE_DY_RAND)
	var speed := C.BELT_EGG_BUBBLE_SPEED + level.next_random(C.BELT_EGG_BUBBLE_SPEED_RAND)
	var amp := C.BELT_EGG_BUBBLE_AMP + level.next_random(C.BELT_EGG_BUBBLE_AMP_RAND)
	var turn := C.BELT_EGG_BUBBLE_TURN + level.next_random(C.BELT_EGG_BUBBLE_TURN_RAND)
	var angle: int = level.next_random(C.BELT_EGG_BUBBLE_ANGLE_RAND)
	bubbles.append({"x": floori(bx + cos(deg_to_rad(angle)) * amp), "y": by, "x0": bx,
		"y8": by * 8, "speed": speed, "angle": angle, "step": turn, "amp": amp})


# --- Golpes y daño (#2388-#2396) ----------------------------------------------

func _step_hits(level: Level, fighting: bool) -> void:
	for p: Player in level.players:
		if not _takes_strikes(hits_left, invuln, fighting):
			return
		if not _alive(p) or not _hit_by(p):
			continue
		sound_requested.emit(C.BELT_EGG_SOUND_HIT)
		if fighting:
			invuln = C.BELT_EGG_HIT_INVULN
			hits_left -= 1
		else:
			reject_wait = C.BELT_EGG_HIT_INVULN


## Aplica el rebote y devuelve true si p golpea la nave.
func _hit_by(p: Player) -> bool:
	var body := body_rect()
	if BossCombat.is_super(p):
		if not LevelTriggers.character_sensor_box(p).intersects(body):
			return false
		p.ysp = C.BELT_EGG_BOUNCE_UP_Y
		return true
	if BossCombat.strike_from_below(p, body):
		return true
	if not BossCombat.is_attacking(p) or p.ysp <= 0:
		return false
	var bottom := BossCombat.bottom_sensor(p).intersects(body)
	var left := BossCombat.side_sensor(p, -1).intersects(body)
	var right := BossCombat.side_sensor(p, 1).intersects(body)
	if not (bottom or left or right):
		return false
	var up := mini(-p.ysp, C.BELT_EGG_BOUNCE_UP_Y)
	if bottom:
		if left or right:
			BossCombat.set_speed_x(p, C.BELT_EGG_BOUNCE_LOW_X * (1 if left else -1))
		p.ysp = up
	else:
		BossCombat.set_speed_x(p, C.BELT_EGG_BOUNCE_SIDE_X * (1 if left else -1))
		p.ysp = C.BELT_EGG_BOUNCE_SIDE_Y
	return true


## 'Activate boss camera min 2', pegada bajo la nave por el lado contrario al
## jugador (#2327 / #2328).
func underside_rect(p: Player) -> Rect2i:
	var offset := C.BELT_EGG_UNDER_OFFSET
	if p.pixel_x() > x:
		offset.x = -offset.x
	return Rect2i(Vector2i(x, y) + offset - C.BELT_EGG_UNDER_HOT, C.BELT_EGG_UNDER_SIZE)


func float_rect() -> Rect2i:
	return Rect2i(Vector2i(float_x, float_y) - C.BELT_EGG_FLOAT_HOT, C.BELT_EGG_FLOAT_SIZE)


## #2388: el sensor de arriba toca la nave y la caja de abajo. Corregido
## respecto al original, donde exigirlo en un solo tick deja una franja de 1 px
## que un salto se salta: cuenta todo el recorrido del sensor respecto a la nave
## desde el tick anterior, así subir contra la panza hiere a cualquier velocidad.
func _hits_belly(p: Player) -> bool:
	var top := EggmanBoss.top_sensor(p)
	var back := Vector2i(0, _moved_y - (p.ysp >> C.SUBPIXEL_SHIFT))
	var swept := top.merge(Rect2i(top.position + back, top.size))
	return swept.intersects(body_rect()) and swept.intersects(underside_rect(p))


func _step_damage(level: Level) -> void:
	if hits_left <= 0 or invuln != 0:
		return
	for p: Player in level.players:
		if not _alive(p):
			continue
		var sensor := LevelTriggers.character_sensor_box(p)
		if _hits_belly(p):
			PlayerHealth.touch_chk_hurt(p, x, level)
		elif float_armed and sensor.intersects(float_rect()):
			PlayerHealth.touch_chk_hurt(p, float_x, level)
		elif reject_wait == 0 and not BossCombat.is_attacking(p) and sensor.intersects(body_rect()):
			PlayerHealth.touch_chk_hurt(p, x, level)


func _step_anim() -> void:
	anim = 0
	if invuln > 0:
		invuln -= 1
		anim = 1


# --- Derrota y restos (#2402-#2411, #326, #354) -------------------------------

func _step_defeat(level: Level) -> void:
	if hits_left > 0:
		return
	defeat_ticks += 1
	if defeat_ticks < C.BELT_EGG_DEFEAT_FLASH:
		_step_explosions(level)
	if defeat_ticks == C.BELT_EGG_DEFEAT_FLASH:
		sound_requested.emit(C.BELT_EGG_SOUND_BOOM)
		music_requested.emit("stop", C.BELT_EGG_MUSIC_BOSS, 0)
		flash_on = true
	if defeat_ticks == C.BELT_EGG_DEFEAT_ESCAPE:
		_leave(level)


func _step_explosions(level: Level) -> void:
	if defeat_ticks % C.BELT_EGG_TIMER_LONG == 0:
		effect_requested.emit("Effects_Explosion01", Vector2i(x, y))
	if defeat_ticks % C.BELT_EGG_TIMER_SHORT != 0:
		return
	sound_requested.emit(C.BELT_EGG_SOUND_HIT)
	var spread := C.BELT_EGG_EXPLOSION_RAND
	var ex: int = x + level.next_random(spread.x) - spread.x / 2
	var ey: int = y + C.BELT_EGG_EXPLOSION_DY + level.next_random(spread.y) - spread.y / 2
	effect_requested.emit("Boss Explosion", Vector2i(ex, ey))


## P == 120: la nave se rompe, Eggman huye y ActEnd sigue hacia la cápsula.
func _leave(level: Level) -> void:
	flash_on = false
	visible = false
	escape_active = true
	escape_x = x
	escape_y = y
	_escape_units = x * C.EGGMAN_X_UNIT
	_escape_speed = 0
	_throw(level, PLATE, Vector2i(x, y) + C.BELT_EGG_PLATE_OFFSET)
	for offset: Vector2i in C.BELT_EGG_HULL_OFFSETS:
		_throw(level, HULL, Vector2i(x, y) + offset)
	if level.act_end != null:
		level.act_end.boss_defeated()


func _throw(level: Level, handle: int, at: Vector2i) -> void:
	var up := C.BELT_EGG_DEBRIS_VY + level.next_random(C.BELT_EGG_DEBRIS_VY_RAND)
	var side := C.BELT_EGG_DEBRIS_VX + level.next_random(C.BELT_EGG_DEBRIS_VX_RAND)
	if level.next_random(2) == 0:
		side = -side
	debris.append({"handle": handle, "x": at.x, "y": at.y, "x10": at.x * 10, "y10": at.y * 10,
		"vx10": side, "vy10": -up, "angle": 0})


func _step_debris(level: Level) -> void:
	var falling: Array[Dictionary] = debris
	debris = []
	var limit := _view(level).end.y + C.BELT_EGG_DEBRIS_GONE
	for d: Dictionary in falling:
		d["vy10"] += C.BELT_EGG_DEBRIS_GRAVITY
		d["x10"] += d["vx10"]
		d["y10"] += d["vy10"]
		d["x"] = floori(d["x10"] / 10.0)
		d["y"] = floori(d["y10"] / 10.0)
		d["angle"] = (d["angle"] + C.BELT_EGG_DEBRIS_SPIN) % 360
		if _breaks(d):
			_shatter(level, Vector2i(d["x"], d["y"]))
		elif d["y"] <= limit:
			debris.append(d)


## #354: 'bossmash1' se parte al caer sobre 'Active 102'.
static func _breaks(d: Dictionary) -> bool:
	return d["handle"] == HULL and d["vy10"] > C.BELT_EGG_DEBRIS_BREAK_VY \
		and C.BELT_EGG_FLOOR.has_point(Vector2i(d["x"], d["y"]))


func _shatter(level: Level, at: Vector2i) -> void:
	effect_requested.emit("Effects_Explosion01", at)
	sound_requested.emit(C.BELT_EGG_SOUND_BOOM)
	shake_ticks = C.BELT_EGG_SHAKE_TICKS
	_throw(level, HULL_PART_A, at)
	_throw(level, HULL_PART_B, at)


func _step_shake(level: Level) -> void:
	shake = Vector2i.ZERO
	if shake_ticks == 0:
		return
	shake_ticks -= 1
	shake.x = level.next_random(C.BELT_EGG_SHAKE_RAND) - C.BELT_EGG_SHAKE_RAND / 2
	shake.y = level.next_random(C.BELT_EGG_SHAKE_RAND) - C.BELT_EGG_SHAKE_RAND / 2
