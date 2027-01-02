extends FangBoss
## Minijefe Fang del Acto 1 de Peak Panic (bloque A394, frame 11, Active 25).
## Reutiliza la entrada, la cámara, el bloqueo de control, la sacudida y los
## rebotes de FangBoss (Final Fall) por herencia, sin duplicar código.
## Eventos: G9 (#109-#147; #127-#144 repetido del original no se duplica),
## G10 (#148-#203) y G11 (#205-#225).

const BODY_TYPE := "fang_on_foot"
const SHOCKWAVE_TYPE := "fang_shockwave"
const BLAST_TYPE := "fang_bomb_blast"
const LEVEL_MUSIC := "Peak Panic Act 1"

## object_handle del frame 11 para los elementos que refleja la vista.
const HANDLE_BOMB := 1346
const BOMB_LAYER := 1
const HANDLE_TRAIL_LEFT := 1495
const HANDLE_TRAIL_RIGHT := 1412
const ARENA_DEBRIS_HANDLES := {
	76: 1389, 77: 1381, 78: 1444, 79: 1395, 80: 1402, 81: 1421,
}

## Active 25 B: altura base del vaivén (#149 / #150).
var base_y := 0
## Active 25 A: ángulo de órbita horizontal (grados, #150 / #155).
var orbit_angle := 0
## Active 25 C: ángulo del vaivén vertical (grados, #150).
var bob_angle := 0
## Bandera 0 de Active 25 (#151): vuelo y bombas activos.
var flying_on := false
## Active 25 D: contador de inicio de pelea (#151).
var fight_ticks := 0
## Active 25 E y F: cuenta y espera hasta la siguiente bomba (#149, #152, #153).
var bomb_timer := 0
var bomb_delay := 0
## Active 25 G: pausa tras soltar bomba (#153 / #154).
var pause_ticks := 0
## Bombas activas (Active 26): {x, y, x_10, y_10, vx_10, vy_10, grounded, fuse, age}.
var bombs: Array = []
## Explosiones activas (fangbomb): {x, y, age}.
var blasts: Array = []
## Olas activas (leftattack / rightattack): {x_sub, x, y, dir}.
var waves: Array = []
## Estelas de nieve (snowtrailleft / snowtrailright): {x, y, dir, alpha}.
var trails: Array = []

var _initialized := false
var _bomb_seq := 0


## Crea el jefe con sus piezas de `inert` y las quita de la lista; [] si no sale.
static func claim(inert: Array, params: Dictionary, _character: int) -> Array:
	var boss: RefCounted = null
	var keep: Array = []
	for e: Dictionary in inert:
		var p: Dictionary = params.get(int(e["id"]), {})
		var enemy := str(p.get("enemy_type", ""))
		var hazard := str(p.get("hazard_type", ""))
		if enemy == BODY_TYPE:
			if boss == null:
				boss = _build(int(e["id"]), str(e["object"]), int(e["x"]), int(e["y"]))
			continue
		if enemy == ESCAPE_TYPE or hazard == SHOCKWAVE_TYPE or hazard == BLAST_TYPE:
			continue
		keep.append(e)
	inert.assign(keep)
	return [boss] if boss != null else []


static func _build(p_id: int, p_name: String, px: int, py: int) -> RefCounted:
	var script: GDScript = load("res://levels/peak_panic/act_1/boss/fang_arena.gd")
	var f = script.new()
	f.hits_left = C.FANG_ARENA_HITS
	f._initial_hits = C.FANG_ARENA_HITS
	f.id = p_id
	f.object_name = p_name
	f.kind = "enemy"
	f.x = px
	f.y = py
	f.spawn_x = px
	f.spawn_y = py
	f.base_y = py
	return f


# --- Interfaz de jefe ---------------------------------------------------------

func is_defeated() -> bool:
	return hits_left <= 0


func layout_ids() -> Array:
	return [id]


func layout_parts() -> Array:
	return [ESCAPE_TYPE]


func extra_handles() -> Array[int]:
	var handles: Array[int] = [HANDLE_BOMB, HANDLE_TRAIL_LEFT, HANDLE_TRAIL_RIGHT]
	for h: int in ARENA_DEBRIS_HANDLES.values():
		handles.append(h)
	return handles


func visible_parts() -> Array:
	var out: Array = []
	# Las bombas van delante del decorado de la capa 1 (Backdrop object 18
	# las taparía en el fondo real) y justo detrás de Fang (código 57).
	for i in bombs.size():
		var b: Dictionary = bombs[i]
		out.append({"key": "fang_bomb_%d" % int(b.get("seq", i)), "handle": HANDLE_BOMB,
			"layer": BOMB_LAYER, "direction": DIR_RIGHT, "x": int(b["x"]), "y": int(b["y"]),
			"shown": true})
	out.append({"key": get_instance_id(), "id": id, "x": x, "y": y, "shown": active and visible,
		"anim": anim, "direction": DIR_LEFT if facing_left else DIR_RIGHT, "front": true})
	out.append({"key": "fang_escape", "part": ESCAPE_TYPE, "x": escape_x, "y": escape_y,
		"shown": escape_active})
	return out


## La explosión (`fangbomb`) y las olas (`leftattack` / `rightattack`) no salen: el
## original las oculta, solo hieren.
func effect_mirrors() -> Array:
	var out: Array = []
	for t: Dictionary in trails:
		var th := HANDLE_TRAIL_LEFT if int(t["dir"]) < 0 else HANDLE_TRAIL_RIGHT
		out.append({"item": t, "handle": th, "direction": DIR_RIGHT,
			"x": int(t["x"]), "y": int(t["y"]),
			"alpha": 1.0 - float(t["alpha"]) / C.FANG_ARENA_TRAIL_MAX_ALPHA})
	for d: Dictionary in debris:
		var handle: int = ARENA_DEBRIS_HANDLES.get(d["object"], -1)
		if handle < 0:
			continue
		out.append({"item": d, "handle": handle,
			"direction": DIR_LEFT if int(d["vx"]) < 0 else DIR_RIGHT,
			"x": int(d["x"]), "y": int(d["y"]), "angle": int(d["angle"])})
	return out


# --- Tick y reinicio ----------------------------------------------------------

func step(level: Node) -> void:
	var lv := level as Level
	if not _initialized:
		_init_fight(lv)
	_pick_lead(level)
	_step_entry(level)
	_step_camera(level)
	_step_music()
	_step_hover(lv)
	_step_bombs(lv)
	_step_blasts(lv)
	_step_waves(lv)
	_step_trails(lv)
	_step_contacts(level)
	_step_hit_timer()
	_step_defeat(level)
	_step_debris(level)
	_step_shake(level)


func reset_fight(camera: PixelCamera) -> void:
	super.reset_fight(camera)
	base_y = spawn_y
	orbit_angle = 0
	bob_angle = 0
	flying_on = false
	fight_ticks = 0
	bomb_timer = 0
	bomb_delay = 0
	pause_ticks = 0
	bombs = []
	blasts = []
	waves = []
	trails = []
	_initialized = false
	_bomb_seq = 0


func _init_fight(level: Level) -> void:
	_initialized = true
	base_y = spawn_y
	bomb_delay = C.FANG_ARENA_BOMB_BASE + level.next_random(C.FANG_ARENA_BOMB_RAND)


# --- Música (G9 #145-#147) ----------------------------------------------------

func _step_music() -> void:
	# #145: fundido de la música del nivel.
	if entry_started and defeat_ticks < C.FANG_MUSIC_RETURN_E and level_volume > 0:
		_set_arena_level_volume(level_volume - C.FANG_MUSIC_FADE_STEP)
	# #146 (una vez): 'Fang Boss 1' en canal 20 a volumen 64.
	if entry_started and not _boss_music_started and level_volume == 0:
		_boss_music_started = true
		music_requested.emit("play", C.FANG_MUSIC_BOSS, C.FANG_ARENA_MUSIC_BOSS_VOLUME)
		if BossCombat.is_super(lead):
			music_requested.emit("pause", C.FANG_MUSIC_SUPER, 0)
	# #147: al huir vuelve la música del nivel al volumen original.
	if defeat_ticks > C.FANG_MUSIC_RETURN_E and level_volume < entry_volume:
		_set_arena_level_volume(level_volume + C.FANG_MUSIC_FADE_STEP)


func _set_arena_level_volume(v: int) -> void:
	level_volume = v
	music_requested.emit("channel_volume", LEVEL_MUSIC, v)


# --- Cajas --------------------------------------------------------------------

func body_rect() -> Rect2i:
	var hot := C.FANG_ARENA_BODY_HOT_X_LEFT if facing_left else C.FANG_ARENA_BODY_HOT_X_RIGHT
	return Rect2i(x - hot, y - C.FANG_ARENA_BODY_HOT_Y, C.FANG_ARENA_BODY_W, C.FANG_ARENA_BODY_H)


## rightattack 2 en (0, 30) de Active 25 (#172 / #184).
func flame_rect() -> Rect2i:
	return Rect2i(x - C.FANG_ARENA_FLAME_HOT_X,
		y + C.FANG_ARENA_FLAME_DY - C.FANG_ARENA_FLAME_HOT_Y,
		C.FANG_ARENA_FLAME_W, C.FANG_ARENA_FLAME_H)


static func _bomb_rect(b: Dictionary) -> Rect2i:
	return Rect2i(int(b["x"]) - C.FANG_ARENA_BOMB_HOT_X, int(b["y"]) - C.FANG_ARENA_BOMB_HOT_Y,
		C.FANG_ARENA_BOMB_W, C.FANG_ARENA_BOMB_H)


static func _blast_rect(bl: Dictionary) -> Rect2i:
	return Rect2i(int(bl["x"]) - C.FANG_ARENA_BLAST_HOT_X, int(bl["y"]) - C.FANG_ARENA_BLAST_HOT_Y,
		C.FANG_ARENA_BLAST_W, C.FANG_ARENA_BLAST_H)


static func _trail_rect(t: Dictionary) -> Rect2i:
	return Rect2i(int(t["x"]) - C.FANG_ARENA_TRAIL_HOT_X, int(t["y"]) - C.FANG_ARENA_TRAIL_HOT_Y,
		C.FANG_ARENA_TRAIL_W, C.FANG_ARENA_TRAIL_H)


# --- Vuelo y bombas (G10 #150-#167) -------------------------------------------

func _step_hover(level: Level) -> void:
	var stop: Rect2i = level.triggers.rect_of(C.FANG_TRIGGER_STOP)
	var anchor_x := stop.position.x if stop.has_area() else spawn_x
	# #150.
	x = anchor_x + int(cos(deg_to_rad(float(orbit_angle))) * C.FANG_ARENA_ORBIT_RADIUS)
	bob_angle = (bob_angle + C.FANG_ARENA_BOB_STEP) % C.FANG_ARENA_ANGLE_MOD
	y = base_y + int(sin(deg_to_rad(float(bob_angle))) * C.FANG_ARENA_BOB_AMP)
	for bl: Dictionary in blasts:
		bl["age"] = int(bl["age"]) + 1
	# #151.
	if fight_on and fight_ticks < C.FANG_ARENA_START_LIMIT:
		fight_ticks += 1
		flying_on = true
	# #152 / #153.
	if hits_left > 0 and flying_on:
		bomb_timer += 1
		if bomb_timer > bomb_delay:
			bomb_timer = 0
			bomb_delay = C.FANG_ARENA_BOMB_BASE + level.next_random(C.FANG_ARENA_BOMB_RAND)
			pause_ticks = C.FANG_ARENA_BOMB_PAUSE
			_spawn_bomb(x, y + C.FANG_ARENA_BOMB_SPAWN_DY)
	# #154 / #155.
	if pause_ticks > 0:
		pause_ticks -= 1
	if hits_left > 0 and pause_ticks == 0 and flying_on:
		orbit_angle = (orbit_angle + C.FANG_ARENA_ORBIT_STEP) % C.FANG_ARENA_ANGLE_MOD
	# #156 / #157.
	if hits_left > 0 and orbit_angle > C.FANG_ARENA_HALF_TURN:
		facing_left = false
	elif hits_left > 0 and orbit_angle > 0 and orbit_angle < C.FANG_ARENA_HALF_TURN:
		facing_left = true


func _spawn_bomb(px: int, py: int) -> void:
	_bomb_seq += 1
	bombs.append({
		"seq": _bomb_seq,
		"x": px, "y": py,
		"x_10": px * C.FANG_ARENA_TENTHS, "y_10": py * C.FANG_ARENA_TENTHS,
		"vx_10": 0, "vy_10": 0,
		"grounded": false, "fuse": 0, "age": 0,
	})


func _step_bombs(level: Level) -> void:
	if bombs.is_empty():
		return
	var keep: Array = []
	for b: Dictionary in bombs:
		b["age"] = int(b["age"]) + 1
		_step_bomb_vertical(level, b)
		# #166.
		b["x"] = floori(float(b["x_10"]) / C.FANG_ARENA_TENTHS)
		b["x_10"] = int(b["x_10"]) + int(b["vx_10"])
		_step_bomb_kick(level, b)
		_step_bomb_friction(b)
		# #167.
		if int(b["fuse"]) == C.FANG_ARENA_BOMB_FUSE:
			_detonate_bomb(int(b["x"]), int(b["y"]))
		else:
			keep.append(b)
	bombs = keep


func _step_bomb_vertical(level: Level, b: Dictionary) -> void:
	if not b["grounded"]:
		# #159.
		b["y"] = floori(float(b["y_10"]) / C.FANG_ARENA_TENTHS)
		b["y_10"] = int(b["y_10"]) + int(b["vy_10"])
		var on_floor := BossCombat.in_floor(level, int(b["x"]),
			int(b["y"]) + C.FANG_ARENA_BOMB_BOTTOM_DY)
		if not on_floor:
			# #160.
			b["vy_10"] = int(b["vy_10"]) + C.FANG_ARENA_BOMB_GRAVITY_10
		else:
			# #161.
			b["vy_10"] = 0
			b["grounded"] = true
			sound_requested.emit(C.FANG_ARENA_SOUND_IMPACT)
	if b["grounded"]:
		# #162-#164: fastloop 'bombground' hasta 5 veces.
		for _i in C.FANG_ARENA_BOMB_GROUND_LOOPS:
			if not BossCombat.in_floor(level, int(b["x"]),
					int(b["y"]) + C.FANG_ARENA_BOMB_BOTTOM_DY):
				break
			b["y"] = int(b["y"]) - 1
			b["y_10"] = int(b["y"]) * C.FANG_ARENA_TENTHS
		# #165.
		b["fuse"] = int(b["fuse"]) + 1


## #179 / #180: rodar contra la bomba la hace rodar a +-4 y rebota al jugador * -0.8.
func _step_bomb_kick(level: Level, b: Dictionary) -> void:
	var rect := _bomb_rect(b)
	for p: Player in level.players:
		if not _alive(p) or not p.rolling:
			continue
		var vx := BossCombat.speed_x(p)
		if BossCombat.side_sensor(p, -1).intersects(rect) and vx < C.FANG_ARENA_BOMB_KICK_MIN_XSP:
			BossCombat.set_speed_x(p,
				int(vx * C.FANG_ARENA_BOMB_KICK_REBOUND_NUM / C.FANG_ARENA_BOMB_KICK_REBOUND_DEN))
			b["vx_10"] = -C.FANG_ARENA_BOMB_ROLL_SPEED_10
		elif BossCombat.side_sensor(p, 1).intersects(rect) and vx > C.FANG_ARENA_BOMB_KICK_MIN_XSP:
			BossCombat.set_speed_x(p,
				int(vx * C.FANG_ARENA_BOMB_KICK_REBOUND_NUM / C.FANG_ARENA_BOMB_KICK_REBOUND_DEN))
			b["vx_10"] = C.FANG_ARENA_BOMB_ROLL_SPEED_10


## #181-#183: rozamiento 0.1/tick y parada en (-0.2, 0.2).
static func _step_bomb_friction(b: Dictionary) -> void:
	var vx: int = b["vx_10"]
	if vx > -C.FANG_ARENA_BOMB_STOP_10 and vx < C.FANG_ARENA_BOMB_STOP_10:
		b["vx_10"] = 0
	elif vx < 0:
		b["vx_10"] = vx + C.FANG_ARENA_BOMB_FRICTION_10
	else:
		b["vx_10"] = vx - C.FANG_ARENA_BOMB_FRICTION_10


func _detonate_bomb(bx: int, by: int) -> void:
	for off: Vector2i in C.FANG_ARENA_BOMB_EXPLOSIONS:
		effect_requested.emit("Effects_Explosion01", Vector2i(bx, by) + off)
	blasts.append({"x": bx, "y": by + C.FANG_ARENA_BLAST_DY, "age": 0})
	waves.append({"x_sub": bx << C.SUBPIXEL_SHIFT, "x": bx, "y": by + C.FANG_ARENA_WAVE_DY, "dir": 1})
	waves.append({"x_sub": bx << C.SUBPIXEL_SHIFT, "x": bx, "y": by + C.FANG_ARENA_WAVE_DY, "dir": -1})
	shake_ticks = C.FANG_ARENA_BOMB_SHAKE
	sound_requested.emit(C.FANG_ARENA_SOUND_BOMB)


# --- Explosión, olas y estela (G10 #168-#178, #188) ---------------------------

func _step_blasts(level: Level) -> void:
	if blasts.is_empty():
		return
	var keep: Array = []
	var body := body_rect()
	for bl: Dictionary in blasts:
		# #168.
		if int(bl["age"]) > C.FANG_ARENA_BLAST_LIFE:
			continue
		keep.append(bl)
		var rect := _blast_rect(bl)
		# #169.
		for p: Player in level.players:
			if _alive(p) and LevelTriggers.character_sensor_box(p).intersects(rect):
				PlayerHealth.touch_chk_hurt(p, int(bl["x"]), level)
		# #188: la propia explosión puede golpear a Fang.
		if hits_left > 0 and invuln == 0 and body.intersects(rect):
			invuln = C.FANG_HIT_INVULN
			hits_left -= 1
			sound_requested.emit(C.FANG_SOUND_HIT)
	blasts = keep


func _step_waves(level: Level) -> void:
	if waves.is_empty():
		return
	var cam := level.camera
	var left_limit := (cam.cam_x if cam != null else 0) - C.FANG_ARENA_WAVE_MARGIN
	var right_limit := (cam.cam_x + cam.screen_size().x if cam != null
		else level.collision_map.width_px) + C.FANG_ARENA_WAVE_MARGIN
	var keep: Array = []
	for w: Dictionary in waves:
		var dir: int = w["dir"]
		var x_sub: int = int(w.get("x_sub", int(w["x"]) << C.SUBPIXEL_SHIFT)) + dir * C.FANG_ARENA_WAVE_SPEED
		w["x_sub"] = x_sub
		var wx: int = x_sub >> C.SUBPIXEL_SHIFT
		w["x"] = wx
		# #170 / #171.
		if (dir < 0 and wx < left_limit) or (dir > 0 and wx > right_limit):
			continue
		keep.append(w)
		# #175 / #176.
		trails.append({"x": wx, "y": int(w["y"]) + C.FANG_ARENA_TRAIL_DY, "dir": dir,
			"alpha": C.FANG_ARENA_TRAIL_START})
	waves = keep


func _step_trails(level: Level) -> void:
	if trails.is_empty():
		return
	var keep: Array = []
	for t: Dictionary in trails:
		# #172.
		var a: int = int(t["alpha"]) + C.FANG_ARENA_TRAIL_ALPHA_STEP
		t["alpha"] = a
		# #173 / #174.
		if a >= C.FANG_ARENA_TRAIL_MAX_ALPHA:
			continue
		keep.append(t)
		# #177 / #178: daña mientras alfa < 64 y Fang siga vivo.
		if hits_left > 0 and a < C.FANG_ARENA_TRAIL_HURT_LIMIT:
			var rect := _trail_rect(t)
			for p: Player in level.players:
				if _alive(p) and LevelTriggers.character_sensor_box(p).intersects(rect):
					PlayerHealth.touch_chk_hurt(p, int(t["x"]), level)
	trails = keep


# --- Contactos, daño y derrota (G10 #184-#202; G11 #207-#225) -----------------

func _step_contacts(level: Node) -> void:
	var body := body_rect()
	var flame := flame_rect()
	for p: Player in level.players:
		if not _alive(p):
			continue
		var sensor := LevelTriggers.character_sensor_box(p)
		var touching := is_vulnerable() and sensor.intersects(body)
		# #184: llama inferior (rightattack 2) + cuerpo.
		var hurt := is_vulnerable() and hits_left > 0 and touching and sensor.intersects(flame)
		if is_vulnerable() and invuln == 0 and hits_left > 0:
			_check_hit(p, body, touching)
		if hurt:
			PlayerHealth.touch_chk_hurt(p, body.get_center().x, level as Level)


## #190 / #191.
func _step_hit_timer() -> void:
	if invuln > 0:
		invuln -= 1
		anim = C.FANG_ARENA_ANIM_HURT
	else:
		anim = C.FANG_ARENA_ANIM_NORMAL


func _step_defeat(level: Node) -> void:
	_timer_short += C.FANG_TIMER_PER_TICK
	_timer_long += C.FANG_TIMER_PER_TICK
	var short_limit := C.FANG_TIMER_SHORT_MS * C.FANG_TICKS_PER_SECOND
	var long_limit := C.FANG_TIMER_LONG_MS * C.FANG_TICKS_PER_SECOND
	var short_fired := _timer_short >= short_limit
	var long_fired := _timer_long >= long_limit
	if short_fired:
		_timer_short -= short_limit
	if long_fired:
		_timer_long -= long_limit
	if hits_left > 0:
		return
	# #192.
	defeat_ticks += 1
	var exploding := defeat_ticks < C.FANG_DEFEAT_EXPLOSIONS_END
	if exploding and short_fired:
		# #193 / #195 / #196.
		sound_requested.emit(C.FANG_SOUND_HIT)
		_lock(lead)
		var ex: int = x + level.next_random(C.FANG_ARENA_EXPLOSION_RAND_X) \
			- C.FANG_ARENA_EXPLOSION_RAND_X / 2
		var ey: int = y + level.next_random(C.FANG_ARENA_EXPLOSION_RAND_Y) \
			- C.FANG_ARENA_EXPLOSION_RAND_Y / 2
		effect_requested.emit("crabexplode1", Vector2i(ex, ey))
	if exploding and long_fired:
		# #194.
		effect_requested.emit("Effects_Explosion01", Vector2i(x, y))
	if defeat_ticks == C.FANG_DEFEAT_FLASH_E:
		# #198.
		sound_requested.emit(C.FANG_SOUND_BOOM)
		flash_on = true
		if BossCombat.is_super(lead):
			music_requested.emit("resume", C.FANG_MUSIC_SUPER, 0)
		music_requested.emit("stop", C.FANG_MUSIC_BOSS, 0)
	if defeat_ticks == C.FANG_DEFEAT_ESCAPE_E:
		# #199 y #207.
		flash_on = false
		visible = false
		escape_active = true
		escape_x = x
		escape_y = y
		_escape_x_5 = escape_x * C.FANG_FIFTHS
		_escape_speed_5 = 0
		for d: Array in C.FANG_ARENA_DEBRIS:
			debris.append(_make_debris(d[0], x + int(d[1]), y + int(d[2])))
		_init_debris(level, debris)
	_step_arena_escape(level)


## #200-#202: huida de fangescape (acelera 0.2 hasta 3 px/tick).
func _step_arena_escape(level: Node) -> void:
	if defeat_ticks <= C.FANG_DEFEAT_ESCAPE_E or not escape_active:
		return
	escape_x = _escape_x_5 / C.FANG_FIFTHS
	_escape_x_5 += _escape_speed_5
	if _escape_speed_5 < C.FANG_ESCAPE_MAX_SPEED_5:
		_escape_speed_5 += C.FANG_ESCAPE_ACCEL_5
	if escape_x > _view_right(level) + C.FANG_OFFSCREEN_MARGIN:
		escape_active = false
		if fight_on and not returning and not consumed:
			fight_on = false
			returning = true
			consumed = true


## G11 #216-#225: los dos restos grandes (Active 76 y 80) se parten al tocar fangboss 2.
func _step_debris(level: Node) -> void:
	if debris.is_empty():
		return
	var cam: PixelCamera = level.camera
	var bottom := cam.view_y() + cam.screen_size().y + C.FANG_DEBRIS_BOTTOM_MARGIN
	var floor_rect: Rect2i = level.triggers.rect_of(C.FANG_TRIGGER_FLOOR)
	var keep: Array = []
	var split: Array = []
	for d: Dictionary in debris:
		d["x_sub"] += d["vx"]
		d["x"] = d["x_sub"] >> C.SUBPIXEL_SHIFT
		d["vy_5"] += C.FANG_DEBRIS_GRAVITY_5
		d["y"] = floori(float(d["y_5"]) / C.FANG_FIFTHS)
		d["y_5"] += d["vy_5"]
		if d["y"] > bottom:
			continue
		d["angle"] = (d["angle"] + C.FANG_DEBRIS_SPIN) % C.FANG_DEBRIS_ANGLE_MOD
		if _try_split_debris(d, floor_rect, split):
			continue
		keep.append(d)
	_init_debris(level, split)
	debris = keep + split


func _try_split_debris(d: Dictionary, floor_rect: Rect2i, split: Array) -> bool:
	if d["vy_5"] <= C.FANG_DEBRIS_IMPACT_VY_5 or not floor_rect.has_area():
		return false
	var obj := int(d["object"])
	var rect: Rect2i
	var explode_off := Vector2i.ZERO
	var pieces: Array = []
	if obj == 76:
		rect = Rect2i(d["x"] - C.FANG_ARENA_DEBRIS_76_HOT_X, d["y"] - C.FANG_ARENA_DEBRIS_76_HOT_Y,
			C.FANG_ARENA_DEBRIS_76_W, C.FANG_ARENA_DEBRIS_76_H)
		pieces = C.FANG_DEBRIS_SPLIT
	elif obj == 80:
		rect = Rect2i(d["x"] - C.FANG_ARENA_DEBRIS_80_HOT_X, d["y"] - C.FANG_ARENA_DEBRIS_80_HOT_Y,
			C.FANG_ARENA_DEBRIS_80_W, C.FANG_ARENA_DEBRIS_80_H)
		explode_off = C.FANG_ARENA_DEBRIS_80_EXPLODE
		pieces = C.FANG_ARENA_DEBRIS_80_SPLIT
	else:
		return false
	if not floor_rect.intersects(rect):
		return false
	effect_requested.emit("Effects_Explosion01", Vector2i(d["x"], d["y"]) + explode_off)
	for s: Array in pieces:
		split.append(_make_debris(s[0], d["x"] + int(s[1]), d["y"] + int(s[2])))
	shake_ticks = C.FANG_SHAKE_TICKS
	sound_requested.emit(C.FANG_SOUND_BOOM)
	return true
