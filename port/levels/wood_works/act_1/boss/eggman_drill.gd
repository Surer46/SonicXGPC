extends BossActor
## Eggman del Acto 1 de Wood Works (frame 13): taladro extensible, discos, cinco
## esquirlas y dos sierras laterales. Guía: wood-works-jefes.md §7; cada método
## cita su evento.
##
## x / y son el HOTSPOT de `Active 64`. Datos + step(level), sin nodos. No pide
## esperar al suelo para empezar (A270, como ActEnd). La cámara y la cápsula son
## de ActEnd.

const TRIGGER_TYPES: Array[String] = []

const ENEMY_TYPE := "eggman_wood_works"
const HANDLE_SHIP := 862
const HANDLE_WRECK_1 := 1811
const HANDLE_WRECK_3 := 1816
const HANDLE_WRECK_4 := 1807
## 'bossdisk': su plantilla está fuera del mapa, así que se dibuja por handle.
const HANDLE_DISK := 1991
## Capa Middle, detrás del jefe (code=58).
const DISK_Z := -2
## La nave que huye solo tiene la animación 1.
const ANIM_SHIP := 1
## Esquirlas en el orden de #2172.
const SHARD_NAMES: Array[String] = ["Active 93", "Active 94", "Active 95", "Active 97", "Active 96"]
## 'Fire Ball' y 'Active 65' se toman pero no existen (#2142 y ningún Create).
const DEAD_NAMES: Array[String] = ["Fire Ball", "Active 65"]

## El grupo 224 está activo (#2144).
var started := false
## Cuánto ha bajado la música del nivel (#2140: 1 por tick).
var music_fade := 0
var visible := false
## Active 64 A, B, D y H.
var base_y := 0
var base_x := 0
var descent := 0
var wait_ticks := 0
## Active 64, bandera 0: pelea (#2151).
var fight_on := false
## Active 64 C (balanceo) e I (vaivén), en grados; Q y S (#2152).
var bob := 0
var sway := 0
var disk_wait := 0
var cycle := 0
## Active 64 X: extensión del brazo (0..136 px).
var extension := 0
## Active object 3 A: taladro disparando (#2164).
var drill_out := false
var facing_left := false
## Active 64 O, N y P.
var hits_left := C.DRILL_BOSS_HITS
var invuln := 0
var defeat_ticks := 0
var shake_ticks := 0
var shake := Vector2i.ZERO
## 'bossdisk' vivos: {x_sub, y, dir, age}.
var disks: Array = []
## 'Active 93'-'Active 97' vivas: {index, x_sub, y_sub, vx, vy}.
var shards: Array = []
## 'bossexplod': {handle, x_sub, y_sub, vx, vy, angle}.
var wrecks: Array = []
## Sierras y guías laterales: {id, x, y0, y}.
var saws: Array = []
var chains: Array = []
## Active 88 / 89 B: fase común, en grados.
var saw_phase := 0
var drill_id := -1
var piston_id := -1
var shard_ids: Array[int] = [-1, -1, -1, -1, -1]


## Crea el jefe con sus piezas de `inert` y las quita de la lista; [] si no sale.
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
		if not boss._take_piece(e, params.get(int(e["id"]), {})):
			keep.append(e)
	inert.assign(keep)
	boss.reset_fight()
	return [boss]


func _take_piece(e: Dictionary, p: Dictionary) -> bool:
	var piece := int(e["id"])
	var object := str(e["object"])
	var hazard := str(p.get("hazard_type", ""))
	var behavior := str(p.get("behavior", ""))
	var at := {"id": piece, "x": int(e["x"]), "y0": int(e["y"]), "y": int(e["y"])}
	if hazard == "bobbing_saw":
		saws.append(at)
	elif behavior == "saw_chain":
		chains.append(at)
	elif hazard == "eggman_vehicle_flame":
		drill_id = piece
	elif behavior == "eggman_vehicle_part":
		piston_id = piece
	elif object in SHARD_NAMES:
		shard_ids[SHARD_NAMES.find(object)] = piece
	else:
		return piece == id or object in DEAD_NAMES
	return true


# --- Interfaz de jefe ----------------------------------------------------------

func is_defeated() -> bool:
	return started and hits_left <= 0


func restores_level_music_on_stop() -> bool:
	return true


func preload_track() -> String:
	return C.DRILL_BOSS_MUSIC


func shake_offset() -> Vector2i:
	return shake


func layout_ids() -> Array:
	var out: Array = [id, drill_id, piston_id] + shard_ids
	for piece: Dictionary in saws + chains:
		out.append(piece["id"])
	return out


## De atrás hacia delante. Las sierras y sus guías se ven desde la carga; el
## pistón lleva "scale_y" (#2210: escala vertical X + 10).
func visible_parts() -> Array:
	var out: Array = []
	for piece: Dictionary in chains + saws:
		out.append({"key": "drill_side%d" % piece["id"], "id": piece["id"], "x": piece["x"],
			"y": piece["y"]})
	if not started:
		return out
	var direction := DIR_LEFT if facing_left else DIR_RIGHT
	out.append({"key": "drill_piston", "id": piston_id, "x": x, "y": y, "shown": visible,
		"direction": direction, "scale_y": extension + C.DRILL_BOSS_PISTON_SCALE_BASE,
		"front": visible})
	out.append({"key": "drill_head", "id": drill_id, "x": x, "y": drill_y(), "shown": visible,
		"anim": drill_anim(), "direction": direction, "front": visible})
	out.append({"key": get_instance_id(), "id": id, "x": x, "y": y, "shown": visible,
		"anim": body_anim(), "direction": direction, "front": visible})
	for s: Dictionary in shards:
		out.append({"key": "drill_shard%d" % s["index"], "id": shard_ids[s["index"]],
			"x": s["x_sub"] >> C.SUBPIXEL_SHIFT, "y": s["y_sub"] >> C.SUBPIXEL_SHIFT, "front": true})
	return out


func effect_mirrors() -> Array:
	var out: Array = []
	for d: Dictionary in disks:
		out.append({"item": d, "handle": HANDLE_DISK, "direction": DIR_RIGHT,
			"x": d["x_sub"] >> C.SUBPIXEL_SHIFT, "y": d["y"], "age": d["age"], "z": DISK_Z})
	if escape_active:
		out.append({"item": self, "handle": HANDLE_SHIP, "direction": DIR_RIGHT, "x": escape_x,
			"y": escape_y, "anim": ANIM_SHIP})
	for w: Dictionary in wrecks:
		out.append({"item": w, "handle": w["handle"], "direction": DIR_RIGHT,
			"x": w["x_sub"] >> C.SUBPIXEL_SHIFT, "y": w["y_sub"] >> C.SUBPIXEL_SHIFT,
			"angle": w["angle"]})
	return out


func body_anim() -> int:
	return C.DRILL_BOSS_ANIM_HURT if invuln > 0 else C.DRILL_BOSS_ANIM_NORMAL


## #2173-#2177.
func drill_anim() -> int:
	if drill_out:
		return C.DRILL_BOSS_HEAD_ANIM_OUT_HURT if invuln > 0 else C.DRILL_BOSS_HEAD_ANIM_OUT
	return C.DRILL_BOSS_HEAD_ANIM_HURT if invuln > 0 else C.DRILL_BOSS_HEAD_ANIM_NORMAL


## #2210.
func drill_y() -> int:
	return y + C.DRILL_BOSS_HEAD_DY + extension


func body_rect() -> Rect2i:
	var hot := C.DRILL_BOSS_BODY_HOT_LEFT if facing_left else C.DRILL_BOSS_BODY_HOT_RIGHT
	return Rect2i(Vector2i(x, y) - hot, C.DRILL_BOSS_BODY_SIZE)


func drill_rect() -> Rect2i:
	var hot := C.DRILL_BOSS_HEAD_HOT_LEFT if facing_left else C.DRILL_BOSS_HEAD_HOT_RIGHT
	return Rect2i(Vector2i(x, drill_y()) - hot, C.DRILL_BOSS_HEAD_SIZE)


static func disk_rect(px: int, py: int) -> Rect2i:
	return Rect2i(Vector2i(px, py) - C.DRILL_BOSS_DISK_HOT, C.DRILL_BOSS_DISK_SIZE)


static func shard_rect(s: Dictionary) -> Rect2i:
	var index: int = s["index"]
	var at := Vector2i(s["x_sub"] >> C.SUBPIXEL_SHIFT, s["y_sub"] >> C.SUBPIXEL_SHIFT)
	return Rect2i(at - C.DRILL_BOSS_SHARD_HOTS[index], C.DRILL_BOSS_SHARD_SIZES[index])


# --- Tick ----------------------------------------------------------------------

func step(level: Node) -> void:
	_step_saws()
	_step_shake(level)
	if not started:
		_step_arrival(level)
		if not started:
			_step_saw_damage(level)
			return
	_step_escape(level)
	_step_wrecks(level)
	if hits_left > 0:
		_step_flight()
		if fight_on:
			_step_cycle(level)
	_step_disks()
	_step_shards(level)
	_step_hits(level)
	_step_damage(level)
	_step_saw_damage(level)
	if invuln > 0:
		invuln -= 1
	_step_defeat(level)


func reset_fight() -> void:
	reset_spawn()
	started = false
	music_fade = 0
	visible = false
	base_y = 0
	base_x = 0
	descent = 0
	wait_ticks = 0
	fight_on = false
	reject_wait = 0
	bob = 0
	sway = 0
	disk_wait = 0
	cycle = 0
	extension = 0
	drill_out = false
	facing_left = false
	hits_left = C.DRILL_BOSS_HITS
	invuln = 0
	defeat_ticks = 0
	shake_ticks = 0
	shake = Vector2i.ZERO
	disks.clear()
	shards.clear()
	wrecks.clear()
	saw_phase = 0
	for piece: Dictionary in saws + chains:
		piece["y"] = piece["y0"]
	flash_on = false
	escape_active = false
	escape_x = 0
	escape_y = 0
	_escape_units = 0
	_escape_speed = 0


func on_player_respawn(p: Player, level: Level) -> void:
	if not respawn_starts(p, level, started):
		return
	if started and defeat_ticks < C.DRILL_BOSS_DEFEAT_FLASH:
		music_requested.emit("stop", C.DRILL_BOSS_MUSIC, 0)
	if hits_left > 0:
		reset_fight()


func _lead(level: Level) -> Player:
	for p: Player in level.players:
		if _alive(p):
			return p
	return null


# --- Llegada (#2140, #2141, #2144) ---------------------------------------------

func _step_arrival(level: Level) -> void:
	var end := level.act_end
	if end == null or not end.boss_min_active or end.signpost != null or _lead(level) == null:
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
	base_y = y
	base_x = x
	music_requested.emit("stop", track, 0)
	music_requested.emit("play", C.DRILL_BOSS_MUSIC, C.DRILL_BOSS_MUSIC_VOLUME)


# --- Movimiento (#2147-#2151) --------------------------------------------------

func _step_flight() -> void:
	if descent < C.DRILL_BOSS_DESCENT:
		base_y += 1
		descent += 1
	if descent == C.DRILL_BOSS_DESCENT and not fight_on:
		wait_ticks += 1
		fight_on = wait_ticks > C.DRILL_BOSS_FIGHT_DELAY
	x = floori(base_x + sin(deg_to_rad(sway)) * C.DRILL_BOSS_SWAY)
	y = floori(base_y + sin(deg_to_rad(bob)) * C.DRILL_BOSS_BOB - C.DRILL_BOSS_LIFT)
	if extension < C.DRILL_BOSS_EXTENSION:
		bob = (bob + C.DRILL_BOSS_BOB_STEP) % 360


# --- Ciclo de combate (#2152-#2167, #2170, #2172) ------------------------------

func _step_cycle(level: Level) -> void:
	disk_wait += 1
	cycle += 1
	_step_facing()
	if cycle < C.DRILL_BOSS_SWAY_UNTIL:
		sway = (sway + 1) % 360
		if disk_wait > C.DRILL_BOSS_DISK_EVERY:
			disk_wait = 0
			_throw_disk(level)
	if cycle > C.DRILL_BOSS_EXTEND_FROM and cycle < C.DRILL_BOSS_EXTEND_UNTIL \
			and extension < C.DRILL_BOSS_EXTENSION:
		extension += C.DRILL_BOSS_EXTEND_STEP
		if extension >= C.DRILL_BOSS_EXTENSION:
			_impact()
	if cycle > C.DRILL_BOSS_EXTEND_UNTIL and extension > 0:
		extension -= C.DRILL_BOSS_EXTEND_STEP
		base_y += C.DRILL_BOSS_RETRACT_DROP
	if cycle > C.DRILL_BOSS_FIRE_AT and not drill_out:
		drill_out = true
		_fire_shards()
	if cycle > C.DRILL_BOSS_RISE_FROM and cycle < C.DRILL_BOSS_RISE_UNTIL:
		base_y -= C.DRILL_BOSS_RISE_STEP
	if cycle > C.DRILL_BOSS_CYCLE_END:
		cycle = 0
		drill_out = false


## #2153-#2155: en 0, 90 y 270 grados conserva la que tenía.
func _step_facing() -> void:
	if (sway > 0 and sway < 90) or sway > 270:
		facing_left = false
	elif sway > 90 and sway < 270:
		facing_left = true


## #2157-#2159.
func _throw_disk(level: Level) -> void:
	var from_left: bool = level.next_random(C.DRILL_BOSS_DISK_SIDES) == 0
	var at := C.DRILL_BOSS_DISK_LEFT if from_left else C.DRILL_BOSS_DISK_RIGHT
	disks.append({"x_sub": at.x << C.SUBPIXEL_SHIFT, "y": at.y, "dir": 1 if from_left else -1,
		"age": 0})


func _impact() -> void:
	shake_ticks = C.DRILL_BOSS_SHAKE_TICKS
	sound_requested.emit(C.DRILL_BOSS_SOUND_IMPACT)
	sound_requested.emit(C.DRILL_BOSS_SOUND_RUMBLE)


## #2172.
func _fire_shards() -> void:
	sound_requested.emit(C.DRILL_BOSS_SOUND_SHOT)
	shards.clear()
	for i in SHARD_NAMES.size():
		var offset: Vector2i = C.DRILL_BOSS_SHARD_OFFSETS[i]
		var speed: Vector2i = C.DRILL_BOSS_SHARD_SPEEDS[i]
		shards.append({"index": i, "x_sub": (x + offset.x) << C.SUBPIXEL_SHIFT,
			"y_sub": (drill_y() + offset.y) << C.SUBPIXEL_SHIFT, "vx": speed.x, "vy": speed.y})


## #2145, #2160, #2161.
func _step_disks() -> void:
	var keep: Array = []
	for d: Dictionary in disks:
		d["age"] += 1
		d["x_sub"] += d["dir"] * C.DRILL_BOSS_DISK_SPEED
		var px: int = d["x_sub"] >> C.SUBPIXEL_SHIFT
		if px <= C.DRILL_BOSS_DISK_MAX_X and px >= C.DRILL_BOSS_DISK_MIN_X:
			keep.append(d)
	disks = keep


## #2178.
func _step_shards(level: Level) -> void:
	var limit := _view(level).end.y + C.DRILL_BOSS_DESPAWN_MARGIN
	var keep: Array = []
	for s: Dictionary in shards:
		s["x_sub"] += s["vx"]
		s["y_sub"] += s["vy"]
		if (s["y_sub"] >> C.SUBPIXEL_SHIFT) <= limit:
			keep.append(s)
	shards = keep


# --- Sierras laterales (#1602, #1607, #1891) -----------------------------------

func _step_saws() -> void:
	saw_phase = (saw_phase + 1) % 360
	var offset := cos(deg_to_rad(saw_phase)) * C.DRILL_BOSS_SAW_AMPLITUDE
	for piece: Dictionary in saws + chains:
		piece["y"] = floori(piece["y0"] + offset)


## Dañan mientras el jefe tenga vida, aunque el jugador ataque.
func _step_saw_damage(level: Level) -> void:
	if hits_left <= 0:
		return
	for p: Player in level.players:
		if not _alive(p) or BossCombat.is_super(p):
			continue
		var sensor := LevelTriggers.character_sensor_box(p)
		for piece: Dictionary in saws:
			if sensor.intersects(disk_rect(piece["x"], piece["y"])):
				PlayerHealth.touch_chk_hurt(p, piece["x"], level)


# --- Golpes y daño (#2179-#2194) -----------------------------------------------

## Hasta fight_on los golpes rebotan sin quitarle vida (A439).
func _step_hits(level: Level) -> void:
	_step_reject_wait(fight_on)
	for p: Player in level.players:
		if not _takes_strikes(hits_left, invuln, fight_on):
			return
		if _alive(p) and _hit_by(p):
			_take_hit()


## Aplica el rebote y devuelve true si p golpea la nave. #2192 / #2193 (rebote
## diagonal al caer) no llegan a cumplirse: #2189 / #2190 van antes.
func _hit_by(p: Player) -> bool:
	var body := body_rect()
	if BossCombat.is_super(p):
		if not LevelTriggers.character_sensor_box(p).intersects(body):
			return false
		p.ysp = C.DRILL_BOSS_BOUNCE_UP
		return true
	if BossCombat.strike_from_below(p, body):
		return true
	if not BossCombat.is_attacking(p):
		return false
	if EggmanBoss.top_sensor(p).intersects(body):
		p.ysp = C.DRILL_BOSS_BOUNCE_DOWN
	elif BossCombat.side_sensor(p, -1).intersects(body):
		BossCombat.set_speed_x(p, C.DRILL_BOSS_BOUNCE_X)
		p.ysp = C.DRILL_BOSS_BOUNCE_SIDE_Y
	elif BossCombat.side_sensor(p, 1).intersects(body):
		BossCombat.set_speed_x(p, -C.DRILL_BOSS_BOUNCE_X)
		p.ysp = C.DRILL_BOSS_BOUNCE_SIDE_Y
	elif p.ysp > 0 and p.jumping and BossCombat.bottom_sensor(p).intersects(body):
		p.ysp = C.DRILL_BOSS_BOUNCE_UP
	else:
		return false
	return true


func _take_hit() -> void:
	if fight_on:
		invuln = C.DRILL_BOSS_HIT_INVULN
		hits_left -= 1
	else:
		reject_wait = C.DRILL_BOSS_HIT_INVULN
	sound_requested.emit(C.DRILL_BOSS_SOUND_HIT)


## #2179-#2186. #2187 es código muerto ('Active 21' A nunca vale 1).
func _step_damage(level: Level) -> void:
	if hits_left <= 0 or not fight_on:
		return
	for p: Player in level.players:
		if not _alive(p) or BossCombat.is_super(p):
			continue
		var source: Variant = _hazard_x(p)
		if source != null:
			PlayerHealth.touch_chk_hurt(p, source, level)


## X del objeto que hiere a p, o null.
func _hazard_x(p: Player) -> Variant:
	var sensor := LevelTriggers.character_sensor_box(p)
	for s: Dictionary in shards:
		if sensor.intersects(shard_rect(s)):
			return s["x_sub"] >> C.SUBPIXEL_SHIFT
	for d: Dictionary in disks:
		var px: int = d["x_sub"] >> C.SUBPIXEL_SHIFT
		if sensor.intersects(disk_rect(px, d["y"])):
			return px
	if invuln > 0:
		return null
	if not BossCombat.is_attacking(p) and sensor.intersects(body_rect()):
		return x
	if EggmanBoss.top_sensor(p).intersects(drill_rect()):
		return x
	return null


# --- Derrota (#2200-#2209, #168-#178) ------------------------------------------

## true en el tick en que vence un reloj de `ms` contado desde la derrota.
func _every(ms: int) -> bool:
	var period := ms * 60
	return defeat_ticks * 1000 / period != (defeat_ticks - 1) * 1000 / period


func _step_defeat(level: Level) -> void:
	if hits_left > 0:
		return
	defeat_ticks += 1
	disk_wait = 0
	cycle = 0
	if defeat_ticks < C.DRILL_BOSS_DEFEAT_FLASH:
		_explode(level)
	if defeat_ticks == C.DRILL_BOSS_DEFEAT_FLASH:
		sound_requested.emit(C.DRILL_BOSS_SOUND_BOOM)
		music_requested.emit("stop", C.DRILL_BOSS_MUSIC, 0)
		flash_on = true
	if defeat_ticks == C.DRILL_BOSS_DEFEAT_ESCAPE:
		_flee()
	if defeat_ticks == C.DRILL_BOSS_DEFEAT_END and level.act_end != null:
		level.act_end.boss_defeated()


func _explode(level: Level) -> void:
	if _every(C.DRILL_BOSS_TIMER_LONG_MS):
		effect_requested.emit("Effects_Explosion01", Vector2i(x, y))
	if not _every(C.DRILL_BOSS_TIMER_SHORT_MS):
		return
	sound_requested.emit(C.DRILL_BOSS_SOUND_HIT)
	var area := C.DRILL_BOSS_EXPLOSION_AREA
	var ex: int = x + level.next_random(area.x) - area.x / 2
	var ey: int = y + C.DRILL_BOSS_EXPLOSION_DY + level.next_random(area.y) - area.y / 2
	effect_requested.emit("Boss Explosion", Vector2i(ex, ey))


## #2206 y #168.
func _flee() -> void:
	flash_on = false
	visible = false
	shards.clear()
	escape_active = true
	escape_x = x
	escape_y = y
	_escape_units = x * C.EGGMAN_X_UNIT
	_escape_speed = 0
	wrecks.append(_wreck(HANDLE_WRECK_4, Vector2i(x, y), Vector2i.ZERO))


static func _wreck(handle: int, at: Vector2i, speed: Vector2i) -> Dictionary:
	return {"handle": handle, "x_sub": at.x << C.SUBPIXEL_SHIFT, "y_sub": at.y << C.SUBPIXEL_SHIFT,
		"vx": speed.x, "vy": speed.y, "angle": 0}


## #175-#178: 'bossexplod4' estalla al caer en el terreno y suelta otros dos.
func _step_wrecks(level: Level) -> void:
	var limit := _view(level).end.y + C.DRILL_BOSS_DESPAWN_MARGIN
	var keep: Array = []
	for w: Dictionary in wrecks:
		w["vy"] += C.DRILL_BOSS_WRECK_GRAVITY
		w["x_sub"] += w["vx"]
		w["y_sub"] += w["vy"]
		w["angle"] = (w["angle"] + C.DRILL_BOSS_WRECK_SPIN) % 360
		var at := Vector2i(w["x_sub"] >> C.SUBPIXEL_SHIFT, w["y_sub"] >> C.SUBPIXEL_SHIFT)
		if w["handle"] == HANDLE_WRECK_4 and w["vy"] > C.DRILL_BOSS_WRECK_BURST_VY \
				and BossCombat.in_floor(level, at.x, at.y):
			_burst(at, keep)
		elif at.y <= limit:
			keep.append(w)
	wrecks = keep


func _burst(at: Vector2i, into: Array) -> void:
	effect_requested.emit("Effects_Explosion01", at)
	sound_requested.emit(C.DRILL_BOSS_SOUND_BOOM)
	shake_ticks = C.DRILL_BOSS_BURST_SHAKE_TICKS
	var speed := C.DRILL_BOSS_WRECK_SPEED
	into.append(_wreck(HANDLE_WRECK_3, at + C.DRILL_BOSS_WRECK_3_AT, speed))
	into.append(_wreck(HANDLE_WRECK_1, at + C.DRILL_BOSS_WRECK_1_AT, Vector2i(-speed.x, speed.y)))


func _step_shake(level: Level) -> void:
	shake = Vector2i.ZERO
	if shake_ticks == 0:
		return
	shake_ticks -= 1
	shake.x = level.next_random(C.DRILL_BOSS_SHAKE_RAND) - C.DRILL_BOSS_SHAKE_RAND / 2
	shake.y = level.next_random(C.DRILL_BOSS_SHAKE_RAND) - C.DRILL_BOSS_SHAKE_RAND / 2
