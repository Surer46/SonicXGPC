extends BossActor
## Eggman del Acto 1 de Peak Panic (frame 11): nave con escudo de esferas y
## ciclón. Eventos G219 (#2146-#2148, llegada), G220 (#2150-#2167, esferas y
## ciclón) y G221 (#2171-#2227, combate y derrota). Cada método cita su evento.
##
## x / y son el HOTSPOT de `Active 64`. Datos + step(level), sin nodos. No pide
## esperar al suelo para empezar (A270, como ActEnd).
##
## 'Fire Ball' y 'Active 65' se toman pero no existen: #2148 destruye la única
## 'Fire Ball' al cargar el acto y ningún evento crea otra (#2213 no se cumple).

## Disparadores del layout que necesita (ZoneRules.trigger_types): la cámara de
## la arena (boss_camera_min) ya la lee el motor.
const TRIGGER_TYPES: Array[String] = []

const ENEMY_TYPE := "eggman_cyclone"
const ESCAPE_TYPE := "eggman_body"
const ORB_TYPE := "eggman_shield_orb"
## Objetos que se toman sin dibujarse: {parámetro: valor}.
const UNDRAWN := {"hazard_type": ["boss_cyclone", "boss_fireball"], "behavior": ["fireball_debris"]}
## #2150: ángulo inicial de cada esfera, en décimas de grado.
const ORB_ANGLES := {"Active 21": 0, "Active 18": 900, "Active 19": 1800, "Active 20": 2700}
const HANDLE_SNOW := 1433
const HANDLE_DUST := 462
const ANIM_DUST := 4

var orb_type_id := 0
var escape_id := -1

## El grupo 221 está activo (#2147).
var started := false
## Canal 32 (música del nivel) mientras se funde (#2146).
var level_volume := C.PP_EGG_LEVEL_MUSIC_VOLUME
var visible := false
## Active 64 A, D y H.
var base_y := 0
var descent := 0
var wait_ticks := 0
## Active 64, bandera 0: pelea (#2178).
var fight_on := false
## Active 64 C (balanceo, grados), K (fase del ciclo, grados), Q (contador del
## ciclo), W (ticks de ataque) y R (bajada del escudo, en medios píxeles).
var bob := 0
var swing := 0
var cycle := 0
var summon_ticks := 0
var drop_halves := 0
## Active 64, bandera 9: lanzando el ciclón (#2194).
var summoning := false
var _swing_was_half := false
## Active 64 B e I, en veinteavos de píxel.
var x_units := 0
var speed_x := 0
## Active 64 O, N y P.
var hits_left := C.PP_EGG_HITS
var invuln := 0
var defeat_ticks := 0
var defeated := false
var facing_left := false
var anim := C.PP_EGG_ANIM_NORMAL
## 'Qualifier 82': {id, start, angle, x, y, front}; angle en décimas de grado.
var orbs: Array = []
## Qualifier 82 C (radio Y), D (velocidad, décimas) y G (radio X, medios píxeles).
var orbit_radius := C.PP_EGG_ORB_RADIUS_Y
var orbit_speed := C.PP_EGG_ORB_SPEED_START
var orbit_width_halves := C.PP_EGG_ORB_RADIUS_X * 2
## 'cyclone': {x, y, a, b}; vacío = no hay.
var cyclone: Dictionary = {}
## 'Snow 2': {x, y, cx, height2, size10, reach, phase, turn, life, anim}.
var snow: Array = []
## 'Effects_Dust01' del ciclón: {x, y, direction, age}.
var dust: Array = []
var _dust_timer := 0
var _timer_short := 0
var _timer_long := 0


## Crea el jefe con sus piezas de `inert` y las quita de la lista; [] si no sale.
static func claim(inert: Array, params: Dictionary, _character: int) -> Array:
	var body: Dictionary = {}
	for e: Dictionary in inert:
		if _param(params, e, "enemy_type") == ENEMY_TYPE:
			body = e
			break
	if body.is_empty():
		return []
	var boss := new()
	boss.id = body["id"]
	boss.object_name = body["object"]
	boss.kind = "enemy"
	boss.x = body["x"]
	boss.y = body["y"]
	boss.spawn_x = body["x"]
	boss.spawn_y = body["y"]
	inert.erase(body)
	for e: Dictionary in inert.duplicate():
		if boss._take(e, params):
			inert.erase(e)
	boss.reset_fight()
	return [boss]


static func _param(params: Dictionary, entry: Dictionary, key: String) -> String:
	return str(params.get(entry["id"], {}).get(key, ""))


func _take(entry: Dictionary, params: Dictionary) -> bool:
	if _param(params, entry, "hazard_type") == ORB_TYPE:
		orbs.append({"id": entry["id"], "start": int(ORB_ANGLES.get(entry["object"], 0))})
		return true
	if _param(params, entry, "enemy_type") == ESCAPE_TYPE and entry["object"] == "Active object 12":
		escape_id = entry["id"]
		return true
	for key: String in UNDRAWN:
		if _param(params, entry, key) in UNDRAWN[key]:
			return true
	return false


# --- Interfaz de jefe ----------------------------------------------------------

func is_defeated() -> bool:
	return defeated


func restores_level_music_on_stop() -> bool:
	return true


func preload_track() -> String:
	return C.PP_EGG_MUSIC_BOSS


func layout_ids() -> Array:
	if not started:
		return []
	return [id, escape_id] + orbs.map(func(o: Dictionary) -> int: return o["id"])


func layout_parts() -> Array:
	return [ENEMY_TYPE, ESCAPE_TYPE, ORB_TYPE] if started else []


## Esferas de detrás, nave, esferas de delante (#2152 / #2153) y nave que huye.
## El ciclón no se ve (#2151 lo oculta): lo dibuja su nieve.
func visible_parts() -> Array:
	if not started:
		return []
	var back: Array = []
	var front: Array = []
	var shield := defeat_ticks < C.PP_EGG_DEFEAT_ESCAPE
	for o: Dictionary in orbs:
		var part := {"key": "pp_egg_orb%d" % o["id"], "id": o["id"], "x": o["x"], "y": o["y"],
			"shown": shield, "front": o["front"] and shield}
		(front if o["front"] else back).append(part)
	var body := {"key": get_instance_id(), "id": id, "x": x, "y": y, "shown": visible, "anim": anim,
		"direction": DIR_LEFT if facing_left else DIR_RIGHT, "front": visible}
	var escape := {"key": "pp_egg_escape", "id": escape_id, "x": escape_x, "y": escape_y,
		"shown": escape_active}
	return back + [body] + front + [escape]


func effect_mirrors() -> Array:
	var out: Array = []
	for s: Dictionary in snow:
		out.append({"item": s, "handle": HANDLE_SNOW, "direction": DIR_RIGHT, "x": s["x"],
			"y": s["y"], "anim": s["anim"]})
	for d: Dictionary in dust:
		out.append({"item": d, "handle": HANDLE_DUST, "direction": d["direction"], "x": d["x"],
			"y": d["y"], "anim": ANIM_DUST, "age": d["age"]})
	return out


# --- Tick -----------------------------------------------------------------------

func step(level: Node) -> void:
	if not started:
		_step_arrival(level)
		if not started:
			return
	var lead := _lead(level)
	# G220 va antes que G221.
	_step_orbit()
	_step_cyclone(level, lead)
	_step_escape(level)
	_step_flight(lead)
	_step_shield()
	_step_cycle()
	_step_summon()
	_step_hits(level)
	_step_orb_damage(level)
	_step_hit_timer()
	_step_defeat(level)


func reset_fight() -> void:
	reset_spawn()
	started = false
	level_volume = C.PP_EGG_LEVEL_MUSIC_VOLUME
	visible = false
	base_y = 0
	descent = 0
	wait_ticks = 0
	fight_on = false
	reject_wait = 0
	bob = 0
	swing = 0
	cycle = 0
	summon_ticks = 0
	drop_halves = 0
	summoning = false
	_swing_was_half = false
	x_units = 0
	speed_x = 0
	hits_left = C.PP_EGG_HITS
	invuln = 0
	defeat_ticks = 0
	defeated = false
	facing_left = false
	anim = C.PP_EGG_ANIM_NORMAL
	orbit_radius = C.PP_EGG_ORB_RADIUS_Y
	orbit_speed = C.PP_EGG_ORB_SPEED_START
	orbit_width_halves = C.PP_EGG_ORB_RADIUS_X * 2
	for o: Dictionary in orbs:
		o.merge({"angle": o["start"], "x": x, "y": y, "front": false}, true)
	cyclone = {}
	snow = []
	dust = []
	_dust_timer = 0
	_timer_short = 0
	_timer_long = 0
	flash_on = false
	escape_active = false
	escape_x = 0
	escape_y = 0
	_escape_units = 0
	_escape_speed = 0


## Como los demás jefes: si no queda otro jugador vivo se libera la cámara y, si
## no estaba vencido, vuelve al estado de carga.
func on_player_respawn(p: Player, level: Level) -> void:
	if not respawn_starts(p, level, started):
		return
	if hits_left <= 0:
		if started and defeat_ticks < C.PP_EGG_DEFEAT_FLASH:
			music_requested.emit("stop", C.PP_EGG_MUSIC_BOSS, 0)
		return
	if started:
		music_requested.emit("stop", C.PP_EGG_MUSIC_BOSS, 0)
	reset_fight()


## Jugador al que sigue: el primero vivo de level.players.
func _lead(level: Level) -> Player:
	for p: Player in level.players:
		if _alive(p):
			return p
	return null


# --- Llegada (#2146, #2147, #2171) --------------------------------------------

func _step_arrival(level: Level) -> void:
	var end := level.act_end
	if end == null or not end.boss_min_active or end.signpost != null or _lead(level) == null:
		return
	if level_volume > 0 and end.boss_b > 0:
		level_volume -= C.PP_EGG_MUSIC_FADE_STEP
		music_requested.emit("channel_volume", level.zone.music_track, level_volume)
	if level_volume > 0:
		return
	started = true
	visible = true
	base_y = y
	x_units = x * C.PP_EGG_X_UNIT
	music_requested.emit("stop", level.zone.music_track, 0)
	music_requested.emit("play", C.PP_EGG_MUSIC_BOSS, C.PP_EGG_MUSIC_BOSS_VOLUME)


# --- Esferas (#2151-#2153) ----------------------------------------------------

func _step_orbit() -> void:
	if defeat_ticks >= C.PP_EGG_DEFEAT_ESCAPE:
		return
	for o: Dictionary in orbs:
		var angle: int = o["angle"]
		var rad := deg_to_rad(angle / float(C.PP_EGG_ANGLE_TENTHS))
		o["x"] = floori(x + cos(rad) * orbit_width_halves / 2.0)
		o["y"] = floori(y + drop_halves / 2.0 + sin(rad) * orbit_radius)
		o["angle"] = (angle + orbit_speed) % (360 * C.PP_EGG_ANGLE_TENTHS)
		if orbit_radius == 0:
			o["front"] = o["angle"] >= 180 * C.PP_EGG_ANGLE_TENTHS


# --- Ciclón (#2154-#2167) -----------------------------------------------------

func _step_cyclone(level: Level, lead: Player) -> void:
	_step_dust_age()
	# #2167.
	if defeat_ticks > 0:
		cyclone = {}
		snow = []
		return
	# #2154.
	if not cyclone.is_empty() and cyclone["a"] < C.PP_CYCLONE_GROW_END:
		cyclone["a"] += C.PP_CYCLONE_GROW_STEP
		snow.append({"life": -1})
	_step_snow(level)
	if cyclone.is_empty() or cyclone["b"] >= C.PP_CYCLONE_LIFE:
		return
	# #2160.
	cyclone["b"] += 1
	_step_dust(level)
	_step_chase(lead)
	_step_contact(level)


## #2155-#2159.
func _step_snow(level: Level) -> void:
	var keep: Array = []
	for s: Dictionary in snow:
		if s["life"] < 0:
			if cyclone.is_empty():
				continue
			_start_flake(level, s)
		var rad := deg_to_rad(s["phase"])
		s["x"] = floori(s["cx"] + cos(rad) * s["reach"])
		s["y"] = floori(s["height2"] / 2.0)
		s["phase"] = (s["phase"] + s["turn"]) % 360
		if s["size10"] > 0:
			s["height2"] -= C.PP_SNOW_RISE_HALVES
			s["size10"] -= C.PP_SNOW_SHRINK_TENTHS
		if s["life"] > 0:
			s["life"] -= 1
		if s["life"] > 0:
			keep.append(s)
	snow = keep


## #2155: los azares, en el orden de las acciones del evento.
func _start_flake(level: Level, s: Dictionary) -> void:
	var size: int = level.next_random(C.PP_SNOW_SIZE_RAND) + C.PP_SNOW_SIZE_BASE
	s["cx"] = cyclone["x"]
	s["height2"] = cyclone["y"] * 2
	s["size10"] = size * 10
	s["reach"] = (size + level.next_random(C.PP_SNOW_REACH_RAND)) * C.PP_SNOW_REACH_SCALE
	s["phase"] = level.next_random(360)
	s["turn"] = C.PP_SNOW_TURN_BASE + level.next_random(size / C.PP_SNOW_TURN_DIV)
	s["life"] = C.PP_SNOW_LIFE_BASE + level.next_random(C.PP_SNOW_LIFE_RAND)
	s["anim"] = level.next_random(C.PP_SNOW_ANIMS)


## #2161: decoración.
func _step_dust(level: Level) -> void:
	if cyclone["b"] <= C.PP_CYCLONE_DUST_FROM or cyclone["b"] >= C.PP_CYCLONE_LIFE:
		return
	_dust_timer += C.PP_EGG_TIMER_PER_TICK
	var limit := C.PP_CYCLONE_DUST_MS * C.PP_EGG_TICKS_PER_SECOND
	if _dust_timer < limit:
		return
	_dust_timer -= limit
	dust.append({"x": cyclone["x"], "y": cyclone["y"], "age": 0,
		"direction": C.PP_CYCLONE_DUST_DIR_MIN + level.next_random(C.PP_CYCLONE_DUST_DIRS)})


func _step_dust_age() -> void:
	var keep: Array = []
	for d: Dictionary in dust:
		d["age"] += 1
		if d["age"] < C.PP_CYCLONE_DUST_LIFE:
			keep.append(d)
	dust = keep


## #2162 / #2163: persigue cuando la nave ya no lo está lanzando.
func _step_chase(lead: Player) -> void:
	if lead == null or summoning or cyclone["b"] <= C.PP_CYCLONE_CHASE_FROM \
			or cyclone["b"] >= C.PP_CYCLONE_LIFE:
		return
	var move := signi(lead.pixel_x() - int(cyclone["x"])) * C.PP_CYCLONE_SPEED
	cyclone["x"] += move
	for s: Dictionary in snow:
		s["cx"] += move


func cyclone_rect() -> Rect2i:
	return Rect2i(Vector2i(cyclone["x"], cyclone["y"]) - C.PP_EGG_ORB_HOT, C.PP_EGG_ORB_SIZE)


## #2164-#2166: atrapa al que está en el suelo; rodando o con Spin Dash (M 6 / 5)
## lo deshace.
func _step_contact(level: Level) -> void:
	for p: Player in level.players:
		if cyclone["b"] >= C.PP_CYCLONE_LIFE:
			return
		if not _alive(p) or p.hurt or not LevelTriggers.character_sensor_box(p).intersects(cyclone_rect()):
			continue
		if p.spindash or (p.rolling and not p.jumping):
			cyclone["a"] += C.PP_CYCLONE_BREAK_A
			cyclone["b"] += C.PP_CYCLONE_BREAK_B
			for s: Dictionary in snow:
				s["life"] -= C.PP_CYCLONE_BREAK_SNOW
		elif p.grounded and cyclone["b"] > C.PP_CYCLONE_CATCH_FROM:
			p.ysp = C.PP_CYCLONE_LAUNCH
			p.grounded = false
			p.on_object = false
			p.jumping = false
			# ESTIMADO: el original pone su animación 112; la de resorte es la
			# de lanzado que tiene el jugador (solo dibujo).
			p.spring_launched = true


# --- Vuelo (#2174-#2182) ------------------------------------------------------

func _step_flight(lead: Player) -> void:
	if descent < C.PP_EGG_DESCENT:
		base_y += 1
		descent += 1
	# #2175: bandera 2 (derrotado) detiene el movimiento.
	if not defeated:
		y = floori(base_y + sin(deg_to_rad(bob)) * C.PP_EGG_BOB - cos(deg_to_rad(swing)) * C.PP_EGG_SWING)
		x = floori(float(x_units) / C.PP_EGG_X_UNIT)
		x_units += speed_x
	bob = (bob + C.PP_EGG_BOB_STEP) % 360
	if descent == C.PP_EGG_DESCENT:
		wait_ticks += 1
	if wait_ticks > C.PP_EGG_FIGHT_DELAY:
		fight_on = true
	if lead == null:
		return
	facing_left = lead.pixel_x() < x
	# #2179 / #2180: se frena mientras lanza el ciclón.
	if summoning:
		speed_x -= signi(speed_x) * C.PP_EGG_X_ACCEL
	elif fight_on:
		# #2181 / #2182.
		if speed_x > -C.PP_EGG_X_MAX and x > lead.pixel_x():
			speed_x -= C.PP_EGG_X_ACCEL
		if speed_x < C.PP_EGG_X_MAX and x < lead.pixel_x():
			speed_x += C.PP_EGG_X_ACCEL


# --- Escudo y ciclo (#2183-#2201) ---------------------------------------------

## #2183-#2187: el escudo se cierra y se abre según el contador del ciclo.
func _step_shield() -> void:
	if summoning and orbit_speed < C.PP_EGG_ORB_SPEED_MAX:
		orbit_speed += 1
	if not fight_on or cycle <= C.PP_EGG_CYCLE_SHIELD_FROM:
		return
	if cycle < C.PP_EGG_CYCLE_OPEN:
		if orbit_speed < C.PP_EGG_ORB_SPEED_CRUISE:
			orbit_speed += 1
		if orbit_radius > 0:
			orbit_radius -= 1
	else:
		if orbit_speed > C.PP_EGG_ORB_SPEED_START:
			orbit_speed -= 1
		if orbit_radius < C.PP_EGG_ORB_RADIUS_Y:
			orbit_radius += 1


## #2188-#2194.
func _step_cycle() -> void:
	if fight_on and not summoning:
		cycle += 1
	if fight_on and cycle > C.PP_EGG_CYCLE_DROP_FROM:
		if cycle >= C.PP_EGG_CYCLE_OPEN and drop_halves > 0:
			drop_halves -= 1
		if cycle < C.PP_EGG_CYCLE_OPEN and drop_halves < C.PP_EGG_DROP * 2:
			drop_halves += 1
	if fight_on and not summoning:
		if swing < 180 and cycle > C.PP_EGG_CYCLE_SWING_FROM:
			swing += 1
		if swing < 360 and cycle > C.PP_EGG_CYCLE_OPEN:
			swing += 1
	if fight_on and swing >= 360 and cycle > C.PP_EGG_CYCLE_END:
		cycle = 0
		swing = 0
	# #2194: una sola vez mientras la condición siga cumpliéndose.
	var half := fight_on and swing == 180
	if half and not _swing_was_half:
		summoning = true
	_swing_was_half = half


## #2195-#2201.
func _step_summon() -> void:
	if not summoning:
		if orbit_width_halves < C.PP_EGG_ORB_RADIUS_X * 2:
			orbit_width_halves += 1
		if drop_halves > C.PP_EGG_DROP * 2:
			drop_halves -= 2
		return
	summon_ticks += 1
	if summon_ticks < C.PP_EGG_SUMMON_END:
		if drop_halves < C.PP_EGG_SUMMON_DROP * 2:
			drop_halves += 2
		if drop_halves > C.PP_EGG_DROP * 2 and orbit_width_halves > C.PP_EGG_ORB_RADIUS_X_MIN * 2:
			orbit_width_halves -= 1
	# #2200.
	if hits_left > 0 and defeat_ticks == 0 and summon_ticks == C.PP_EGG_SUMMON_CYCLONE:
		cyclone = {"x": x, "y": y + C.PP_CYCLONE_DY, "a": 0, "b": 0}
		_dust_timer = 0
	if summon_ticks > C.PP_EGG_SUMMON_END:
		summoning = false
		summon_ticks = 0


# --- Golpes (#2202-#2211) -----------------------------------------------------

func body_rect() -> Rect2i:
	var hot := C.EGGMAN_BODY_HOT_LEFT if facing_left else C.EGGMAN_BODY_HOT_RIGHT
	return Rect2i(Vector2i(x, y) - hot, C.EGGMAN_BODY_SIZE)


## Hasta fight_on los golpes rebotan sin quitarle vida y las esferas no hieren (A439).
func _step_hits(level: Level) -> void:
	_step_reject_wait(fight_on)
	for p: Player in level.players:
		if not _takes_strikes(hits_left, invuln, fight_on):
			return
		if _alive(p):
			_check_hit(p)


func _check_hit(p: Player) -> void:
	var body := body_rect()
	if not BossCombat.is_super(p) and BossCombat.strike_from_below(p, body):
		_take_hit()
		return
	if not BossCombat.is_attacking(p):
		return
	var left := BossCombat.side_sensor(p, -1).intersects(body)
	var right := BossCombat.side_sensor(p, 1).intersects(body)
	var bottom := BossCombat.bottom_sensor(p).intersects(body)
	var top := Rect2i(Vector2i(p.pixel_x(), p.pixel_y() + C.ROTATE_SENSOR_OFFSET_Y) - C.ROTATE_SENSOR_HOT,
		C.ROTATE_SENSOR_SIZE).intersects(body)
	if BossCombat.is_super(p):
		_super_hit(p, left, right, bottom, top)
	else:
		_ball_hit(p, left, right, bottom, top)


## #2202-#2206 y #2209. Defecto corregido: #2202 (izquierda) empuja hacia el jefe
## (-4); va hacia fuera, como #2206 y #2208.
func _ball_hit(p: Player, left: bool, right: bool, bottom: bool, top: bool) -> void:
	var away := C.PP_EGG_BOUNCE_X if left else -C.PP_EGG_BOUNCE_X
	if p.ysp > 0 and bottom:
		if left or right:
			BossCombat.set_speed_x(p, away)
		p.ysp = C.PP_EGG_BOUNCE_UP
	elif left or right:
		BossCombat.set_speed_x(p, -C.PP_EGG_BOUNCE_X if right else C.PP_EGG_BOUNCE_X)
		p.ysp = C.PP_EGG_BOUNCE_SIDE_Y
	elif top and cycle > C.PP_EGG_CYCLE_SHIELD_FROM and not p.hurt:
		p.ysp = C.PP_EGG_BOUNCE_DOWN
	else:
		return
	_take_hit()


## #2207, #2208, #2210 y #2211.
func _super_hit(p: Player, left: bool, right: bool, bottom: bool, top: bool) -> void:
	if right:
		BossCombat.set_speed_x(p, -C.PP_EGG_BOUNCE_X)
	elif left:
		BossCombat.set_speed_x(p, C.PP_EGG_BOUNCE_X)
	elif bottom:
		p.ysp = C.PP_EGG_BOUNCE_UP
	elif top:
		p.ysp = C.PP_EGG_BOUNCE_DOWN
	else:
		return
	_take_hit()


func _take_hit() -> void:
	if fight_on:
		invuln = C.PP_EGG_HIT_INVULN
		hits_left -= 1
	else:
		reject_wait = C.PP_EGG_HIT_INVULN
	sound_requested.emit(C.PP_EGG_SOUND_HIT)


## #2212: las esferas dañan.
func _step_orb_damage(level: Level) -> void:
	if hits_left <= 0 or not fight_on:
		return
	for p: Player in level.players:
		if not _alive(p):
			continue
		var sensor := LevelTriggers.character_sensor_box(p)
		for o: Dictionary in orbs:
			if sensor.intersects(Rect2i(Vector2i(o["x"], o["y"]) - C.PP_EGG_ORB_HOT, C.PP_EGG_ORB_SIZE)):
				PlayerHealth.touch_chk_hurt(p, o["x"], level)
				break


## #2216 / #2217.
func _step_hit_timer() -> void:
	if invuln > 0:
		invuln -= 1
		anim = C.PP_EGG_ANIM_HURT
	if invuln == 0:
		anim = C.PP_EGG_ANIM_NORMAL


# --- Derrota (#2218-#2227) ----------------------------------------------------

func _step_defeat(level: Level) -> void:
	_timer_short += C.PP_EGG_TIMER_PER_TICK
	_timer_long += C.PP_EGG_TIMER_PER_TICK
	var short_limit := C.PP_EGG_TIMER_SHORT_MS * C.PP_EGG_TICKS_PER_SECOND
	var long_limit := C.PP_EGG_TIMER_LONG_MS * C.PP_EGG_TICKS_PER_SECOND
	var short_fired := _timer_short >= short_limit
	var long_fired := _timer_long >= long_limit
	if short_fired:
		_timer_short -= short_limit
	if long_fired:
		_timer_long -= long_limit
	if hits_left > 0:
		return
	defeated = true
	defeat_ticks += 1
	var exploding := defeat_ticks < C.PP_EGG_DEFEAT_FLASH
	if exploding and long_fired:
		effect_requested.emit("Effects_Explosion01", Vector2i(x, y))
	if exploding and short_fired:
		sound_requested.emit(C.PP_EGG_SOUND_HIT)
		var area := C.PP_EGG_EXPLOSION_AREA
		var ex: int = x + level.next_random(area.x) - area.x / 2
		var ey: int = y + C.PP_EGG_EXPLOSION_DY + level.next_random(area.y) - area.y / 2
		effect_requested.emit("Boss Explosion", Vector2i(ex, ey))
	if defeat_ticks == C.PP_EGG_DEFEAT_FLASH:
		sound_requested.emit(C.PP_EGG_SOUND_BOOM)
		music_requested.emit("stop", C.PP_EGG_MUSIC_BOSS, 0)
		flash_on = true
	if defeat_ticks == C.PP_EGG_DEFEAT_ESCAPE:
		flash_on = false
		visible = false
		escape_active = true
		escape_x = x
		escape_y = y
		_escape_units = x * C.PP_EGG_X_UNIT
		_escape_speed = 0
		cyclone = {}
		snow = []
	if defeat_ticks == C.PP_EGG_DEFEAT_SIGN and level.act_end != null:
		level.act_end.boss_defeated()
