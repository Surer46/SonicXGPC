class_name FinalFallAct2Boss
extends BossActor
## Jefe final del Acto 2 de Final Fall (bloque A157, frame 10): llegada (G208),
## meteoritos (G210), pelea y derrota (G209). Cada método cita su evento.
##
## x / y son el HOTSPOT de `Active 64`. Misma forma que EggmanBoss: datos +
## step(level), sin nodos. No reproduce audio: lo pide por señales. La cámara de
## la arena es de ActEnd. El fondo (#1899) es de LevelParallax.

## Nombres en el layout del cuerpo y de las plantillas que los eventos crean.
const BODY_NAME := "Active 64"
const CANNON_NAME := "Boss Cannon L 3"  # Caja de daño; el cañón va en el cuerpo.
const BEAM_NAME := "Boss Cannon L 2"  # Sensor de puntería.
## Rectángulos lisos que solo miden: no se dibujan ni se pide su imagen.
const SENSOR_NAMES: Array[String] = [CANNON_NAME, BEAM_NAME]
const SHOT_RIGHT_NAME := "Active object 10"
const SHOT_LEFT_NAME := "Active object 11"
const ROCK_NAME := "Meteor Debri 2"
const ROCK_CORE_NAME := "Meteor Debri 4"  # La roca se ve como 'Meteor Debri 2'.
const CHUNK_NAME := "Meteor Debri 3"
const DUST_NAME := "Active 73"
const ESCAPE_NAME := "Active object 12"
const PART_NAMES: Array[String] = [CANNON_NAME, BEAM_NAME, SHOT_RIGHT_NAME, SHOT_LEFT_NAME,
	ROCK_NAME, ROCK_CORE_NAME, CHUNK_NAME, DUST_NAME, ESCAPE_NAME]

## Empezó la pelea (#1878).
var started := false
## El grupo 209 está activo (#1878). El fondo lo necesita (#1899).
var group_209_active := false
## Canal 32 (música del nivel) mientras se funde (#1876 / #1877).
var level_volume := C.FF2_BOSS_LEVEL_MUSIC_VOLUME
var visible := false
## Active 64 A y B: altura sin el desfase del cuerpo y X de la entrada.
var alt_y := 0
var alt_x := 0
## Active 64 Z (entrada: 0 y 1 bajan, 2 y 3 suben; pares a la derecha salvo 0)
## e Y (hay que recolocar).
var entry := 0
var relocate := false
## Active 64 X (ya puede apuntar) y H (ticks desde que puede).
var armed := false
var aim_ticks := 0
## Active 64 V (ya disparó en esta pasada: va al doble) y W (cuenta del disparo).
var fired := false
var shot_wait := 0
## Active 64 N: ticks sin recibir golpes. O: golpes que le quedan.
var invuln := 0
var hits_left := C.FF2_BOSS_HITS
var defeated := false
## Active 64 P: cuenta de la derrota.
var defeat_ticks := 0
var anim := C.EGGMAN_ANIM_NORMAL
var facing_left := false
## Nombre de plantilla (PART_NAMES) -> id del layout.
var part_ids := {}
## Pista de la pelea, para precargarla.
var music_track := C.FF2_BOSS_MUSIC
## Los elementos de las listas llevan "n", un número propio dentro de la pelea.
## 'Active object 10' y '11': {x, y, x_sub, dir, n} con dir = 1 o -1.
var shots: Array = []
## 'Meteor Debri 4' (se dibuja como 'Meteor Debri 2'): {x, y, x_sub, y_sub, vx,
## vy, dir, n} con dir = dirección de Fusion.
var rocks: Array = []
## 'Meteor Debri 3': {x, y, x_sub, vx, y_5, vy_5, n}.
var chunks: Array = []
## 'Active 73' (estela): {x, y, age, n}.
var dust: Array = []
var _serial := 0
## Active 64 J y L: reparto de meteoritos.
var meteor_ticks := 0
var meteor_wait := 0
## Temblor de pantalla (Player_Others M, N y O; solo se expone).
var shake_ticks := 0
var shake := Vector2i.ZERO


static func create(p_id: int, p_name: String, px: int, py: int) -> FinalFallAct2Boss:
	var e := FinalFallAct2Boss.new()
	e.id = p_id
	e.object_name = p_name
	e.kind = "enemy"
	e.x = px
	e.y = py
	e.spawn_x = px
	e.spawn_y = py
	return e


## Un tick, después de los jugadores y antes de ActEnd (como EggmanBoss).
func step(level: Node) -> void:
	if not started:
		_step_arrival(level)
		if not started:
			return
	_step_shake(level)
	_step_meteors(level)
	_step_escape(level)
	_step_shots(level)
	_step_flight(level)
	_step_attack(level)
	_step_hits(level)
	_step_damage(level)
	_step_hurt_timer()
	_step_defeat(level)


## Estado de la pelea, para comparar corridas tick a tick.
func snapshot() -> Array:
	return [started, group_209_active, level_volume, x, y, visible, alt_y, alt_x, entry, relocate,
		armed, aim_ticks, fired, shot_wait, invuln, hits_left, defeated, defeat_ticks, anim,
		facing_left, str(shots), str(rocks), str(chunks), str(dust), meteor_ticks, meteor_wait,
		shake_ticks, shake, flash_on, escape_active, escape_x, escape_y, _escape_units, _escape_speed,
		_serial]


func is_defeated() -> bool:
	return defeated


func preload_track() -> String:
	return music_track


func shake_offset() -> Vector2i:
	return shake


## Ids del layout de todo lo que puede llegar a verse.
func layout_ids() -> Array:
	var out: Array = [id]
	for part: String in part_ids:
		if not part in SENSOR_NAMES:
			out.append(part_ids[part])
	return out


## Lo que está en pantalla ahora, de atrás hacia delante.
func visible_parts() -> Array:
	var out: Array = []
	if visible:
		out.append({"key": "zboss_body", "id": id, "x": x, "y": y, "anim": anim,
			"direction": DIR_LEFT if facing_left else DIR_RIGHT, "front": true})
	if escape_active:
		_add_part(out, "escape", ESCAPE_NAME, Vector2i(escape_x, escape_y))
	for d: Dictionary in dust:
		_add_part(out, d["n"], DUST_NAME, Vector2i(d["x"], d["y"]))
	for r: Dictionary in rocks:
		_add_part(out, r["n"], ROCK_NAME, Vector2i(r["x"], r["y"]), r["dir"])
	for c: Dictionary in chunks:
		_add_part(out, c["n"], CHUNK_NAME, Vector2i(c["x"], c["y"]))
	for s: Dictionary in shots:
		_add_part(out, s["n"], SHOT_RIGHT_NAME if s["dir"] > 0 else SHOT_LEFT_NAME,
			Vector2i(s["x"], s["y"]))
	return out


func _add_part(out: Array, key: Variant, part: String, at: Vector2i, direction := 0) -> void:
	if part_ids.has(part):
		out.append({"key": "zboss_%s" % key, "id": part_ids[part], "x": at.x, "y": at.y, "anim": 0,
			"direction": direction, "front": true})


func _next_serial() -> int:
	_serial += 1
	return _serial


## Estado recién cargado del layout (#1879).
func reset_fight() -> void:
	reset_spawn()
	started = false
	group_209_active = false
	level_volume = C.FF2_BOSS_LEVEL_MUSIC_VOLUME
	visible = false
	alt_y = 0
	alt_x = 0
	entry = 0
	relocate = false
	armed = false
	aim_ticks = 0
	fired = false
	shot_wait = 0
	invuln = 0
	reject_wait = 0
	hits_left = C.FF2_BOSS_HITS
	defeated = false
	defeat_ticks = 0
	anim = C.EGGMAN_ANIM_NORMAL
	facing_left = false
	shots = []
	rocks = []
	chunks = []
	dust = []
	meteor_ticks = 0
	meteor_wait = 0
	shake_ticks = 0
	shake = Vector2i.ZERO
	flash_on = false
	escape_active = false
	escape_x = 0
	escape_y = 0
	_escape_units = 0
	_escape_speed = 0
	_serial = 0


## Reaparición de p: si no queda otro jugador vivo, se libera la cámara de la
## arena y la pelea, si el jefe no estaba derrotado, vuelve al estado de carga.
func on_player_respawn(p: Player, level: Level) -> void:
	if not respawn_starts(p, level, started):
		return
	if hits_left <= 0:
		if started and defeat_ticks < C.FF2_BOSS_DEFEAT_FLASH:
			music_requested.emit("stop", C.FF2_BOSS_MUSIC, 0)
		return
	if started:
		music_requested.emit("stop", C.FF2_BOSS_MUSIC, 0)
	music_requested.emit("restore", "", 0)
	reset_fight()


# --- Llegada (G208 #1876-#1878) -----------------------------------------------

func _step_arrival(level: Level) -> void:
	var end := level.act_end
	# #1878: cruzó el disparador min y no hay letrero ('Active 41' == 0).
	if end == null or not end.boss_min_active or end.signpost != null:
		return
	var alive: Array = level.players.filter(_alive)
	if alive.is_empty():
		return
	# #1876 / #1877: se funde la música del nivel; con Super suena otra.
	if level_volume > 0 and end.boss_b > 0:
		level_volume -= C.FF2_BOSS_MUSIC_FADE_STEP
		var theme := C.FF2_BOSS_MUSIC_LEVEL
		if alive.any(BossCombat.is_super):
			theme = C.FF2_BOSS_MUSIC_SUPER
		music_requested.emit("channel_volume", theme, level_volume)
	# #1878: empieza al terminar el fundido. Decisión de Zuy (A270): no espera a que el
	# jugador pise el suelo.
	if level_volume <= 0:
		_start(level, alive.any(BossCombat.is_super))


## #1878 y #1900.
func _start(level: Level, super_theme: bool) -> void:
	started = true
	group_209_active = true
	visible = true
	alt_y = y
	alt_x = x
	entry = 0
	meteor_wait = level.next_random(C.FF2_METEOR_WAIT_RAND) + C.FF2_METEOR_WAIT_MIN
	var theme := C.FF2_BOSS_MUSIC_SUPER if super_theme else C.FF2_BOSS_MUSIC_LEVEL
	music_requested.emit("stop", theme, 0)
	music_requested.emit("play", C.FF2_BOSS_MUSIC, C.FF2_BOSS_MUSIC_VOLUME)


# --- Meteoritos (G210 #1882-#1897) --------------------------------------------

func _step_meteors(level: Level) -> void:
	# Movimiento integrado de Fusion de las rocas que ya existían.
	for r: Dictionary in rocks:
		r["x_sub"] += r["vx"]
		r["y_sub"] += r["vy"]
		r["x"] = r["x_sub"] >> C.SUBPIXEL_SHIFT
		r["y"] = r["y_sub"] >> C.SUBPIXEL_SHIFT
	# #1882-#1885.
	if meteor_ticks < meteor_wait:
		meteor_ticks += 1
	else:
		meteor_ticks = 0
		meteor_wait = level.next_random(C.FF2_METEOR_WAIT_RAND) + C.FF2_METEOR_WAIT_MIN
		_spawn_rock(level)
	_break_rocks(level)
	_step_chunks(level)
	_step_dust(level)


func _spawn_rock(level: Level) -> void:
	var view := _view(level)
	var arena_x: int = view.position.x + level.camera.inset_x()
	var px: int = arena_x + level.next_random(C.FF2_METEOR_SPAWN_RAND_X)
	var py: int = view.position.y + C.FF2_METEOR_SPAWN_DY
	var dirs := C.FF2_METEOR_DIRS_RIGHT if px < arena_x + C.FF2_METEOR_SPLIT_X \
		else C.FF2_METEOR_DIRS_LEFT
	var dir: int = dirs[level.next_random(dirs.size())]
	var speed: int = C.FF2_METEOR_SPEED_MIN + level.next_random(C.FF2_METEOR_SPEED_RAND)
	var v: Vector2i = C.FF2_METEOR_VECTORS[dir]
	rocks.append({"x": px, "y": py, "x_sub": px << C.SUBPIXEL_SHIFT, "y_sub": py << C.SUBPIXEL_SHIFT,
		"vx": v.x * speed / C.FF2_METEOR_SPEED_DIV, "vy": v.y * speed / C.FF2_METEOR_SPEED_DIV,
		"dir": dir, "n": _next_serial()})


## #1887: al tocar el suelo la roca se parte en tres.
func _break_rocks(level: Level) -> void:
	var keep: Array = []
	for r: Dictionary in rocks:
		if not BossCombat.in_floor(level, r["x"], r["y"] + C.FF2_METEOR_FOOT):
			if r["y"] < level.collision_map.height_px:
				keep.append(r)
			continue
		for offset: Vector2i in C.FF2_CHUNK_OFFSETS:
			_spawn_chunk(level, r["x"] + offset.x, r["y"] + offset.y)
		sound_requested.emit(C.FF2_METEOR_SOUND)
		shake_ticks = C.FF2_METEOR_SHAKE_TICKS
	rocks = keep


## #1890.
func _spawn_chunk(level: Level, px: int, py: int) -> void:
	var speed: int = level.next_random(C.FF2_CHUNK_SPEED_RAND)
	var side := 1 if level.next_random(2) == 0 else -1
	var up: int = C.FF2_CHUNK_VY_BASE + level.next_random(C.FF2_CHUNK_VY_RAND)
	chunks.append({"x": px, "y": py, "x_sub": px << C.SUBPIXEL_SHIFT,
		"vx": side * ((speed << C.SUBPIXEL_SHIFT) / C.FF2_METEOR_SPEED_DIV),
		"y_5": py * C.FF2_CHUNK_FIFTHS, "vy_5": -up * C.FF2_CHUNK_FIFTHS, "n": _next_serial()})


## #1891 / #1892.
func _step_chunks(level: Level) -> void:
	var limit := _view(level).end.y + C.FF2_CHUNK_KILL_MARGIN
	var keep: Array = []
	for c: Dictionary in chunks:
		c["x_sub"] += c["vx"]
		c["x"] = c["x_sub"] >> C.SUBPIXEL_SHIFT
		c["y"] = floori(float(c["y_5"]) / C.FF2_CHUNK_FIFTHS)
		c["y_5"] += c["vy_5"]
		c["vy_5"] += C.FF2_CHUNK_GRAVITY_5
		if c["y"] <= limit:
			keep.append(c)
	chunks = keep


## #1893-#1897: con trozos en el aire la estela sale de ellos; si no, de la roca.
func _step_dust(level: Level) -> void:
	var keep: Array = []
	for d: Dictionary in dust:
		d["age"] += 1
		if d["age"] < C.FF2_DUST_LIFE:
			keep.append(d)
	dust = keep
	var count := int(not rocks.is_empty()) + int(not chunks.is_empty())
	for i in count:
		var source: Dictionary
		var spread := C.FF2_DUST_RAND_ROCK
		if chunks.is_empty():
			source = rocks[0]
		else:
			source = chunks[level.next_random(chunks.size())]
			spread = C.FF2_DUST_RAND_CHUNK
		var px: int = source["x"] + level.next_random(spread) - spread / 2
		var py: int = source["y"] + level.next_random(spread) - spread / 2
		dust.append({"x": px, "y": py, "age": 0, "n": _next_serial()})


## Player_Others M = 20 (#1887).
func _step_shake(level: Level) -> void:
	if shake_ticks == 0:
		shake = Vector2i.ZERO
		return
	shake_ticks -= 1
	var n: int = level.next_random(C.FANG_SHAKE_RAND) - C.FANG_SHAKE_OFFSET
	var o: int = level.next_random(C.FANG_SHAKE_RAND) - C.FANG_SHAKE_OFFSET
	shake = Vector2i(n, o)


# --- Vuelo (#1905-#1924) ------------------------------------------------------

func _step_flight(level: Level) -> void:
	var view := _view(level)
	var top := view.position.y - C.FF2_BOSS_ENTRY_MARGIN
	var bottom := view.end.y + C.FF2_BOSS_ENTRY_MARGIN
	# #1905-#1908 (las dos de abajo, corregidas: piden Z, no Y).
	if relocate:
		relocate = false
		alt_x = C.FF2_BOSS_RIGHT_X if entry % 2 == 0 else C.FF2_BOSS_LEFT_X
		alt_y = top if entry < 2 else bottom
	var rising := entry >= 2
	# #1909-#1916.
	if shot_wait == 0:
		var dir := -1 if rising else 1
		alt_y += dir * 2 if fired else dir
	# #1917: derrotado (bandera 2) se queda quieto.
	if not defeated:
		x = alt_x
		y = alt_y + C.FF2_BOSS_BODY_DY
	# #1918-#1922: salió de la vista.
	if (rising and alt_y < top) or (not rising and alt_y > bottom):
		entry = level.next_random(4)
		relocate = true
		aim_ticks = 0
		fired = false
		if not rising:
			armed = true
	# #1923.
	if armed:
		aim_ticks += 1
	var lead := _lead(level)
	if lead != null:
		facing_left = lead.pixel_x() < x
	# #1924.
	if invuln == 0 and aim_ticks > 0:
		anim = C.FF2_BOSS_ANIM_AIM


func _lead(level: Level) -> Player:
	for p: Player in level.players:
		if _alive(p):
			return p
	return null


# --- Cañón y proyectiles (#1903, #1904, #1925-#1928) --------------------------

## Sensor de puntería. Va hacia el centro de la arena.
func beam_rect() -> Rect2i:
	var left := x - C.FF2_BOSS_BEAM_SIZE.x if x > C.FF2_BOSS_MID_X else x
	return Rect2i(Vector2i(left, y + C.FF2_BOSS_BEAM_DY - C.FF2_BOSS_BEAM_HOT_Y), C.FF2_BOSS_BEAM_SIZE)


## true si el sensor cruza a un jugador. Decisión de Zuy (A270), manda sobre #1925:
## también si pasa por la altura de un jugador de pie en el suelo de la arena, esté donde
## esté, para que dispare aunque se salte sin parar.
func _aim_found(level: Level) -> bool:
	var beam := beam_rect()
	var stand := -1 if level.act_end == null else level.act_end.arena_stand_y(level)
	for p: Player in level.players:
		if not _alive(p):
			continue
		var box := LevelTriggers.character_sensor_box(p)
		if box.intersects(beam):
			return true
		box.position.y += stand - p.pixel_y()
		if stand >= 0 and box.position.y < beam.end.y and box.end.y > beam.position.y:
			return true
	return false


func _step_attack(level: Level) -> void:
	# #1925.
	if hits_left > 0 and not fired and shot_wait == 0 and invuln == 0 and aim_ticks > 0 \
			and _aim_found(level):
		shot_wait = C.FF2_BOSS_AIM_WAIT
		aim_ticks = 0
		anim = C.EGGMAN_ANIM_NORMAL
		fired = true
		sound_requested.emit(C.FF2_BOSS_SOUND_CHARGE)
	# #1926 / #1927: desde la derecha dispara a la izquierda y al revés.
	if hits_left > 0 and shot_wait == 1:
		shot_wait = 0
		var dir := -1 if x > C.FF2_BOSS_MID_X else 1
		var offsets := C.FF2_BOSS_SHOT_OFFSETS_LEFT if dir < 0 else C.FF2_BOSS_SHOT_OFFSETS_RIGHT
		for offset: Vector2i in offsets:
			shots.append({"x": x + offset.x, "y": y + offset.y,
				"x_sub": (x + offset.x) << C.SUBPIXEL_SHIFT, "dir": dir, "n": _next_serial()})
		sound_stopped.emit(C.FF2_BOSS_SOUND_CHARGE)
		sound_requested.emit(C.FF2_BOSS_SOUND_SHOT)
	# #1928.
	if shot_wait > 0:
		shot_wait -= 1


func _step_shots(level: Level) -> void:
	var view := _view(level)
	var keep: Array = []
	for s: Dictionary in shots:
		s["x_sub"] += s["dir"] * C.FF2_BOSS_SHOT_SPEED
		s["x"] = s["x_sub"] >> C.SUBPIXEL_SHIFT
		if s["x"] >= view.position.x - C.FF2_BOSS_SHOT_MARGIN \
				and s["x"] <= view.end.x + C.FF2_BOSS_SHOT_MARGIN:
			keep.append(s)
	shots = keep


# --- Golpes y daño (#1929-#1936) ----------------------------------------------

func body_rect() -> Rect2i:
	return Rect2i(Vector2i(x, y) - C.FF2_BOSS_BODY_HOT, C.FF2_BOSS_BODY_SIZE)


static func shot_rect(s: Dictionary) -> Rect2i:
	var hot := C.FF2_BOSS_SHOT_HOT_RIGHT if s["dir"] > 0 else C.FF2_BOSS_SHOT_HOT_LEFT
	return Rect2i(Vector2i(s["x"], s["y"]) - hot, C.FF2_BOSS_SHOT_SIZE)


func cannon_rect() -> Rect2i:
	return Rect2i(Vector2i(x, y) + C.FF2_BOSS_CANNON_OFFSET - C.FF2_BOSS_CANNON_HOT,
		C.FF2_BOSS_CANNON_SIZE)


## Decisión de Zuy (A439), manda sobre G209: hasta que acaba la primera pasada de
## entrada (armed) los golpes rebotan sin quitarle vida y tocarlo sin atacar no hace
## nada.
func is_vulnerable() -> bool:
	return armed


## El primer golpe del tick pone N = 40 (reject_wait antes de armed) y los demás ya
## no cuentan.
func _step_hits(level: Level) -> void:
	var fighting := is_vulnerable()
	_step_reject_wait(fighting)
	if not (fighting or visible):
		return
	for p: Player in level.players:
		if not _takes_strikes(hits_left, invuln, fighting):
			return
		if not _alive(p):
			continue
		if BossCombat.is_super(p):
			# #1929.
			if not LevelTriggers.character_sensor_box(p).intersects(body_rect()):
				continue
			p.ysp = -p.ysp
		elif not BossCombat.strike_from_below(p, body_rect()):
			# #1930: cayendo, en bola.
			if p.ysp <= 0 or not BossCombat.is_attacking(p) \
					or not BossCombat.bottom_sensor(p).intersects(body_rect()):
				continue
			BossCombat.set_speed_x(p,
				BossCombat.speed_x(p) * C.FF2_BOSS_BOUNCE_X_NUM / C.FF2_BOSS_BOUNCE_X_DEN)
			p.ysp = -p.ysp
		_take_hit()


## El golpe en sí: solo cuenta en la pelea (A439).
func _take_hit() -> void:
	if is_vulnerable():
		invuln = C.EGGMAN_HIT_INVULN
		hits_left -= 1
	else:
		reject_wait = C.EGGMAN_HIT_INVULN
	sound_requested.emit(C.EGGMAN_SOUND_HIT)


## #1931-#1933. El escudo de fuego (Player_Others B == 2) protege de las tres.
func _step_damage(level: Level) -> void:
	if hits_left <= 0 or not is_vulnerable():
		return
	for p: Player in level.players:
		if not _alive(p) or p.shield == PlayerHealth.SHIELD_FIRE:
			continue
		var sensor := LevelTriggers.character_sensor_box(p)
		# El cañón tapa la parte baja del cuerpo: quien acaba de golpear desde abajo
		# sale por él sin daño mientras dura la invulnerabilidad del jefe (A301).
		var struck := invuln != 0 and p.character.hits_from_below(p, body_rect().get_center())
		if sensor.intersects(cannon_rect()) and not struck:
			PlayerHealth.touch_chk_hurt(p, x, level)
			continue
		for s: Dictionary in shots:
			if sensor.intersects(shot_rect(s)):
				PlayerHealth.touch_chk_hurt(p, s["x"], level)
				break


## #1935 / #1936.
func _step_hurt_timer() -> void:
	if invuln == 0:
		return
	invuln -= 1
	anim = C.EGGMAN_ANIM_HURT if invuln > 0 else C.EGGMAN_ANIM_NORMAL


# --- Derrota y huida (#1901, #1902, #1937-#1946) ------------------------------

func _step_defeat(level: Level) -> void:
	if hits_left > 0:
		return
	# #1937 / #1938.
	defeated = true
	defeat_ticks += 1
	if defeat_ticks < C.FF2_BOSS_DEFEAT_EXPLOSIONS_END:
		# #1939-#1941, #1945.
		if _timer_fired(C.FF2_BOSS_TIMER_SOUND_MS):
			sound_requested.emit(C.EGGMAN_SOUND_HIT)
			var ex: int = x + level.next_random(C.EGGMAN_EXPLOSION_RAND_X) - C.EGGMAN_EXPLOSION_RAND_X / 2
			var ey: int = y + C.EGGMAN_EXPLOSION_DY + level.next_random(C.EGGMAN_EXPLOSION_RAND_Y) \
				- C.EGGMAN_EXPLOSION_RAND_Y / 2
			effect_requested.emit("Boss Explosion", Vector2i(ex, ey))
		if _timer_fired(C.FF2_BOSS_TIMER_EXPLOSION_MS):
			effect_requested.emit("Effects_Explosion01", Vector2i(x, y))
	# #1942.
	if defeat_ticks == C.FF2_BOSS_DEFEAT_FLASH:
		sound_requested.emit(C.EGGMAN_SOUND_BOOM)
		music_requested.emit("stop", C.FF2_BOSS_MUSIC, 0)
		flash_on = true
	# #1943.
	if defeat_ticks == C.FF2_BOSS_DEFEAT_ESCAPE:
		flash_on = false
		visible = false
		escape_active = true
		escape_x = x + C.FF2_BOSS_ESCAPE_OFFSET.x
		escape_y = y + C.FF2_BOSS_ESCAPE_OFFSET.y
		_escape_units = escape_x * C.EGGMAN_X_UNIT
		_escape_speed = 0
	# #1944.
	if defeat_ticks == C.FF2_BOSS_DEFEAT_SIGN and level.act_end != null:
		level.act_end.boss_defeated()


## Temporizador "cada ms" de Fusion contado desde el golpe final.
func _timer_fired(ms: int) -> bool:
	var period := ms * C.EGGMAN_TICKS_PER_SECOND
	return defeat_ticks * C.EGGMAN_TIMER_PER_TICK / period \
		> (defeat_ticks - 1) * C.EGGMAN_TIMER_PER_TICK / period
