class_name EggmanBoss
extends BossActor
## Minijefe de Eggman del final del Acto 1 de Final Fall (bloque A39, frame 9).
## Eventos: G213 (llegada y música), G214 (combate y derrota) y G8 (estela y
## llamas). Cada método cita su evento.
##
## x / y son el HOTSPOT de `Active 64` (la posición de Fusion), no el centro.
## Datos + step(level), sin nodos ni física de Godot (regla 6). No guarda
## referencias al nivel. No reproduce audio: lo pide por señales, como FangBoss.
## La cámara de la arena y el letrero son de ActEnd (level.act_end).

## 'Active 81' (fuego de la bola, #153) y 'Active 82' (llamas de las chispas,
## #158): solo tienen la animación 4. 'Fire Ball' (#153) y 'Active 65' (#158)
## se ocultan en cada tick (code=26), así que no se dibujan.
const HANDLE_TRAIL := 1040
const HANDLE_FLAME := 1048
const ANIM_PARTICLE := 4
## Capa Middle (z -2) para 'Active 81' (1040) y 'Active 82' (1048): en el
## layout ambos están en la capa 1 (Middle), igual que Eggman y sus cañones,
## y #1991-#1996 envía 'Fire Ball' al fondo de la capa 2 (Middle, code=58).
## El nodo de efectos queda antes que los sprites del jefe en la vista de objetos
## (las piezas con "front" pasan al final), así que con z = -2 el fuego se
## dibuja detrás del cuerpo y los cañones y delante del decorado Middle.
const FIRE_Z := -2

## El grupo 214 está activo (#1961 / #1962).
var started := false
## Canal 32 (música del nivel) mientras se funde (#1960).
var level_volume := C.EGGMAN_LEVEL_MUSIC_VOLUME
## false hasta que empieza el grupo 214 (#1965 / #1967).
var visible := false
## Active 64 A y D: altura base y píxeles bajados (#1967, #1970).
var base_y := 0
var descent := 0
## Active 64 H y bandera 0: espera y pelea (#1976, #1977).
var wait_ticks := 0
var fight_on := false
## Active 64 C: fase del balanceo, en grados (#1972).
var bob := 0
## Active 64 E y F: ángulo y velocidad de giro de los cañones, en décimas.
var spin_angle := 0
var spin_speed := C.EGGMAN_SPIN_START
## Active 64 B (X en veinteavos) e I (velocidad).
var x_units := 0
var speed_x := 0
## Active 64 L: ticks de pelea desde el último ataque (#1982).
var attack_wait := 0
## Bandera 1 de Active 64: atacando (#1983).
var attacking := false
## Bandera 2 de Active 64: derrotado, ya no se mueve (#2019).
var defeated := false
## Active 64 O: golpes que le quedan.
var hits_left := C.EGGMAN_HITS
## Posición (hotspot) de los cañones y su retroceso (Boss Cannon A).
var cannon_r := Vector2i.ZERO
var cannon_l := Vector2i.ZERO
var recoil_r := 0
var recoil_l := 0
## Dirección de Active 64 (#2015: mira al jugador).
var facing_left := false
## Active 64 M y disparos hechos en este ataque (#1988-#1997).
var attack_ticks := 0
var shots := 0
## Active 64 N: ticks sin recibir golpes.
var invuln := 0
## 'Fire Ball' vivas: {x, y} (hotspot).
var balls: Array = []
## 'Active 65': {x, y, vx, vy10}.
var sparks: Array = []
## 'Active 82' (llamas, hacen daño) y 'Active 81' (estela): {x, y, age}.
var flames: Array = []
var trail: Array = []
## Animación del cuerpo y los cañones (#2017 / #2018).
var anim := C.EGGMAN_ANIM_NORMAL
## Active 64 P: cuenta de la derrota (#2020).
var defeat_ticks := 0
var _timer_short := 0
var _timer_long := 0


static func create(p_id: int, p_name: String, px: int, py: int) -> EggmanBoss:
	var e := EggmanBoss.new()
	e.id = p_id
	e.object_name = p_name
	e.kind = "enemy"
	e.x = px
	e.y = py
	e.spawn_x = px
	e.spawn_y = py
	return e


# --- Interfaz de jefe ----------------------------------------------------------

func is_defeated() -> bool:
	return defeated


func restores_level_music_on_stop() -> bool:
	return true


func preload_track() -> String:
	return C.EGGMAN_MUSIC_BOSS


func layout_ids() -> Array:
	return [id] if started else []


func layout_parts() -> Array:
	return ["cannon_right", "cannon_left", "eggman_body"] if started else []


## Cuerpo, cañones y huida. #1989 / #1990: con E en (90, 270] el cañón R va
## delante del cuerpo y el L detrás; en el resto, al revés. Visibles, pasan
## delante en ese orden.
func visible_parts() -> Array:
	if not started:
		return []
	var out: Array = [
		{"key": "cannon_l", "part": "cannon_left", "x": cannon_l.x, "y": cannon_l.y,
			"shown": visible, "anim": anim, "front": visible},
		{"key": get_instance_id(), "id": id, "x": x, "y": y, "shown": visible, "anim": anim,
			"direction": DIR_LEFT if facing_left else DIR_RIGHT, "front": visible},
		{"key": "cannon_r", "part": "cannon_right", "x": cannon_r.x, "y": cannon_r.y,
			"shown": visible, "anim": anim, "front": visible},
	]
	if not (spin_angle > 900 and spin_angle <= 2700):
		out.reverse()
	# 'Active object 12' (#2025): su única animación mira a la derecha.
	out.append({"key": "eggman_escape", "part": "eggman_body", "x": escape_x, "y": escape_y,
		"shown": escape_active})
	return out


## Estela de la bola ('Active 81') y llamas ('Active 82').
func effect_mirrors() -> Array:
	var out: Array = []
	for list: Array in [[trail, HANDLE_TRAIL], [flames, HANDLE_FLAME]]:
		for d: Dictionary in list[0]:
			out.append({"item": d, "handle": list[1], "direction": DIR_RIGHT, "x": int(d["x"]),
				"y": int(d["y"]), "anim": ANIM_PARTICLE, "age": int(d["age"]), "z": FIRE_Z})
	return out


# --- Tick -----------------------------------------------------------------------

## Un tick, después de los jugadores y antes de ActEnd (Level.tick): G213 y
## G214 van antes que G215.
func step(level: Node) -> void:
	if not started:
		_step_arrival(level)
		if not started:
			return
	var lead := _lead(level)
	_step_particles(level)
	_step_escape(level)
	_step_flight(lead)
	_step_attack()
	_step_hits(level)
	_step_damage(level)
	_step_fire(level)
	_step_hit_timer()
	_step_defeat(level)


## Estado de la pelea, para comparar corridas tick a tick.
func snapshot() -> Array:
	return [started, x, y, base_y, descent, fight_on, bob, spin_angle, spin_speed, speed_x,
		attack_wait, attacking, defeated, hits_left, cannon_r, cannon_l, facing_left,
		attack_ticks, shots, invuln, str(balls), str(sparks), str(flames), str(trail),
		anim, defeat_ticks, flash_on, visible, escape_active, escape_x, escape_y]


## Estado recién cargado del layout.
func reset_fight() -> void:
	reset_spawn()
	started = false
	level_volume = C.EGGMAN_LEVEL_MUSIC_VOLUME
	visible = false
	base_y = 0
	descent = 0
	wait_ticks = 0
	fight_on = false
	bob = 0
	spin_angle = 0
	spin_speed = C.EGGMAN_SPIN_START
	x_units = 0
	speed_x = 0
	attack_wait = 0
	attacking = false
	defeated = false
	hits_left = C.EGGMAN_HITS
	cannon_r = Vector2i.ZERO
	cannon_l = Vector2i.ZERO
	recoil_r = 0
	recoil_l = 0
	facing_left = false
	attack_ticks = 0
	shots = 0
	invuln = 0
	reject_wait = 0
	balls = []
	sparks = []
	flames = []
	trail = []
	anim = C.EGGMAN_ANIM_NORMAL
	defeat_ticks = 0
	flash_on = false
	escape_active = false
	escape_x = 0
	escape_y = 0
	_escape_units = 0
	_escape_speed = 0
	_timer_short = 0
	_timer_long = 0


## Reaparición de p (Level._respawn). El original reinicia el frame: si no queda
## otro jugador vivo, se libera la cámara de la arena; si el jefe aún no estaba
## derrotado, también vuelve al estado de carga (DECISIONES.md, A39).
func on_player_respawn(p: Player, level: Level) -> void:
	if not respawn_starts(p, level, started):
		return
	if hits_left <= 0:
		if started and defeat_ticks < C.EGGMAN_DEFEAT_FLASH:
			music_requested.emit("stop", C.EGGMAN_MUSIC_BOSS, 0)
		return
	if started:
		music_requested.emit("stop", C.EGGMAN_MUSIC_BOSS, 0)
	reset_fight()


# --- Llegada (G213 #1960-#1962) -----------------------------------------------

## Jugador al que sigue el jefe: siempre el primero vivo de level.players (J1
## mientras viva; no cambia por cercanía).
func _lead(level: Level) -> Player:
	for p: Player in level.players:
		if _alive(p):
			return p
	return null


func _step_arrival(level: Level) -> void:
	var end := level.act_end
	# #1961: cruzó el disparador min, sin letrero ('Active 41' == 0).
	if end == null or not end.boss_min_active or end.signpost != null or _lead(level) == null:
		return
	# #1960: la música del nivel se funde.
	if level_volume > 0 and end.boss_b > 0:
		level_volume -= C.EGGMAN_MUSIC_FADE_STEP
		music_requested.emit("channel_volume", C.EGGMAN_MUSIC_LEVEL, level_volume)
	# #1961 / #1962: empieza al terminar el fundido. Decisión de Zuy (A270): no espera a
	# que el jugador pise el suelo.
	if level_volume <= 0:
		_start()


## #1967: A = Y, B = X y reaparece.
func _start() -> void:
	started = true
	visible = true
	base_y = y
	x_units = x * C.EGGMAN_X_UNIT
	cannon_r = Vector2i(x, y + C.EGGMAN_CANNON_DY)
	cannon_l = cannon_r
	music_requested.emit("stop", C.EGGMAN_MUSIC_LEVEL, 0)
	music_requested.emit("play", C.EGGMAN_MUSIC_BOSS, C.EGGMAN_MUSIC_BOSS_VOLUME)


# --- Vuelo (G214 #1970-#1982, #2015) ------------------------------------------

func _step_flight(lead: Player) -> void:
	# #1970.
	if descent < C.EGGMAN_DESCENT:
		base_y += 1
		descent += 1
	if not defeated:
		_step_move()
	# #1972.
	if not attacking:
		bob = (bob + C.EGGMAN_BOB_STEP) % C.EGGMAN_BOB_CIRCLE
	_step_spin(lead)
	# #1976 / #1977.
	if descent == C.EGGMAN_DESCENT:
		wait_ticks += 1
	if wait_ticks > C.EGGMAN_FIGHT_DELAY:
		fight_on = true
	# #1980 / #1981.
	if fight_on and not attacking and lead != null:
		if speed_x > -C.EGGMAN_X_MAX and x > lead.pixel_x():
			speed_x -= C.EGGMAN_X_ACCEL
		if speed_x < C.EGGMAN_X_MAX and x < lead.pixel_x():
			speed_x += C.EGGMAN_X_ACCEL
	# #1982.
	if fight_on:
		attack_wait += 1
	# #2015.
	if lead != null:
		facing_left = lead.pixel_x() < x


## #1971. Los cañones usan la X de antes de mover el cuerpo, como en el orden de
## las acciones del evento.
func _step_move() -> void:
	y = floori(base_y + sin(deg_to_rad(bob)) * C.EGGMAN_BOB + C.EGGMAN_BASE_DY)
	spin_angle = (spin_angle + spin_speed) % C.EGGMAN_CIRCLE_TENTHS
	var turn := sin(deg_to_rad(float(spin_angle) / C.EGGMAN_SPIN_TENTHS)) * C.EGGMAN_CANNON_RADIUS
	cannon_r = Vector2i(floori(x + turn), y + C.EGGMAN_CANNON_DY + recoil_r)
	cannon_l = Vector2i(floori(x - turn), y + C.EGGMAN_CANNON_DY + recoil_l)
	x = floori(float(x_units) / C.EGGMAN_X_UNIT)
	x_units += speed_x
	for b: Dictionary in balls:
		b["y"] += C.EGGMAN_BALL_SPEED


## #1973-#1975.
func _step_spin(lead: Player) -> void:
	if attacking:
		return
	var grounded := lead == null or lead.grounded
	if spin_speed < C.EGGMAN_SPIN_CRUISE:
		spin_speed += C.EGGMAN_SPIN_STEP
	if spin_speed > C.EGGMAN_SPIN_CRUISE and grounded:
		spin_speed -= C.EGGMAN_SPIN_STEP
	if spin_speed < C.EGGMAN_SPIN_AIR_MAX and not grounded:
		spin_speed += C.EGGMAN_SPIN_AIR_STEP


# --- Ataque de fuego (G214 #1983-#1999) ---------------------------------------

func _step_attack() -> void:
	# #1983.
	if attack_wait > C.EGGMAN_ATTACK_WAIT and spin_angle >= C.EGGMAN_ATTACK_ANGLE_FROM \
			and spin_angle < C.EGGMAN_ATTACK_ANGLE_TO:
		attacking = true
	if attacking:
		# #1984-#1986.
		if absi(speed_x) < C.EGGMAN_X_STOP:
			speed_x = 0
		else:
			speed_x -= signi(speed_x) * C.EGGMAN_X_ACCEL
		# #1987.
		if spin_speed > 0:
			spin_speed -= C.EGGMAN_SPIN_STEP
		# #1988.
		attack_ticks += 1
		# #1991-#1996.
		if hits_left > 0 and shots < C.EGGMAN_SHOTS and attack_ticks >= C.EGGMAN_SHOT_EVERY * (shots + 1):
			_shoot()
		# #1997.
		if attack_ticks >= C.EGGMAN_ATTACK_TICKS:
			attack_wait = 0
			attack_ticks = 0
			shots = 0
			attacking = false
	# #1998 / #1999.
	if recoil_r < 0:
		recoil_r += 1
	if recoil_l < 0:
		recoil_l += 1


## Disparos impares por el cañón R (#1991, #1993, #1995), pares por el L.
func _shoot() -> void:
	var from := cannon_r
	if shots % 2 == 0:
		recoil_r = C.EGGMAN_RECOIL
	else:
		recoil_l = C.EGGMAN_RECOIL
		from = cannon_l
	shots += 1
	balls.append({"x": from.x, "y": from.y + C.EGGMAN_BALL_DY})
	sound_requested.emit(C.EGGMAN_SOUND_SHOT)


# --- Estela y llamas (G8 #153-#158) -------------------------------------------

func _step_particles(level: Level) -> void:
	trail = _aged(trail)
	flames = _aged(flames)
	# #153 / #154.
	if not balls.is_empty():
		var b: Dictionary = balls[0]
		trail.append({"x": b["x"] + level.next_random(C.EGGMAN_TRAIL_RAND) - C.EGGMAN_TRAIL_OFFSET,
			"y": b["y"], "age": 0})
	# #156 / #158.
	if not sparks.is_empty():
		var s: Dictionary = sparks[level.next_random(sparks.size())]
		for i in C.EGGMAN_FLAMES_PER_TICK:
			var fx: int = s["x"] + level.next_random(C.EGGMAN_FLAME_RAND) - C.EGGMAN_FLAME_OFFSET
			var fy: int = s["y"] + level.next_random(C.EGGMAN_FLAME_RAND) - C.EGGMAN_FLAME_OFFSET
			flames.append({"x": fx, "y": fy, "age": 0})


## #155 / #157.
static func _aged(list: Array) -> Array:
	var keep: Array = []
	for d: Dictionary in list:
		d["age"] += 1
		if d["age"] < C.EGGMAN_PARTICLE_LIFE:
			keep.append(d)
	return keep


# --- Bolas y chispas (G214 #2014-#2016) ---------------------------------------

func _step_fire(level: Level) -> void:
	var falling: Array = []
	var height: int = level.collision_map.height_px
	for b: Dictionary in balls:
		# #2014.
		if BossCombat.in_floor(level, b["x"], b["y"] + C.EGGMAN_BALL_FOOT):
			for i in C.EGGMAN_SPARKS:
				var up: int = level.next_random(C.EGGMAN_SPARK_RAND) + C.EGGMAN_SPARK_VY_BASE
				sparks.append({"x": b["x"], "y": b["y"], "vy10": -up * C.EGGMAN_SPARK_TENTHS,
					"vx": level.next_random(C.EGGMAN_SPARK_RAND) - C.EGGMAN_SPARK_VX_OFFSET})
		elif b["y"] < height + C.EGGMAN_BALL_SIZE.y:
			falling.append(b)
	balls = falling
	var alive: Array = []
	var half := C.EGGMAN_SPARK_SPEED_DIV * C.EGGMAN_SPARK_TENTHS
	for s: Dictionary in sparks:
		# #2015: la mitad de la velocidad, con división entera truncada hacia 0 en X.
		s["vy10"] += C.EGGMAN_SPARK_GRAVITY
		var vx: int = s["vx"]
		s["x"] += vx / C.EGGMAN_SPARK_SPEED_DIV
		s["y"] = floori((half * s["y"] + s["vy10"]) / float(half))
		# #2016: al caer en el suelo desaparece.
		var landed: bool = s["vy10"] > 0 and BossCombat.in_floor(level, s["x"], s["y"] + C.EGGMAN_SPARK_FOOT)
		if not landed and s["y"] < height:
			alive.append(s)
	sparks = alive


# --- Golpes (G214 #2000-#2009, #2017, #2018) -----------------------------------

func body_rect() -> Rect2i:
	var hot := C.EGGMAN_BODY_HOT_LEFT if facing_left else C.EGGMAN_BODY_HOT_RIGHT
	return Rect2i(Vector2i(x, y) - hot, C.EGGMAN_BODY_SIZE)


## Player_SensorTopBig (la misma caja que usa la rueda, A30).
static func top_sensor(p: Player) -> Rect2i:
	return Rect2i(Vector2i(p.pixel_x(), p.pixel_y() + C.ROTATE_SENSOR_OFFSET_Y) - C.ROTATE_SENSOR_HOT,
		C.ROTATE_SENSOR_SIZE)


## Decisión de Zuy (A439), manda sobre G214: mientras baja y se presenta (hasta
## fight_on) los golpes rebotan sin quitarle vida, y tocarlo sin atacar, cañones
## incluidos, no hace nada.
func is_vulnerable() -> bool:
	return fight_on


## Cada jugador por separado, en el orden de level.players. El primer golpe del
## tick pone N = 40 y los demás ya no cuentan. #2001 (vuelo de Tails) va como en
## Sonic 3: BossCombat.strike_from_below (A301).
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
		_check_hit(p)


func _check_hit(p: Player) -> void:
	var body := body_rect()
	# #2000: forma Super.
	if BossCombat.is_super(p) and LevelTriggers.character_sensor_box(p).intersects(body):
		p.ysp = -p.ysp
		_take_hit()
		return
	if BossCombat.strike_from_below(p, body):
		_take_hit()
		return
	# Player_MovementValues Z == 1.
	if not BossCombat.is_attacking(p):
		return
	var top := top_sensor(p).intersects(body)
	var left := BossCombat.side_sensor(p, -1).intersects(body)
	var right := BossCombat.side_sensor(p, 1).intersects(body)
	# #2002-#2004.
	if top:
		p.ysp = C.EGGMAN_BOUNCE_DOWN
		if right:
			BossCombat.set_speed_x(p, -C.EGGMAN_BOUNCE_DOWN_X)
		elif left:
			BossCombat.set_speed_x(p, C.EGGMAN_BOUNCE_DOWN_X)
		_take_hit()
		return
	# #2005-#2009 exigen G > 0 (cayendo).
	if p.ysp <= 0:
		return
	var bottom := BossCombat.bottom_sensor(p).intersects(body)
	if bottom and (left or right):
		# #2005 / #2006.
		p.ysp = mini(C.EGGMAN_BOUNCE_UP, -p.ysp)
		BossCombat.set_speed_x(p, C.EGGMAN_BOUNCE_UP_X if left else -C.EGGMAN_BOUNCE_UP_X)
	elif left or right:
		# #2007 / #2008.
		p.ysp = C.EGGMAN_BOUNCE_SIDE_Y
		BossCombat.set_speed_x(p, C.EGGMAN_BOUNCE_SIDE_LEFT_X if left else C.EGGMAN_BOUNCE_SIDE_RIGHT_X)
	elif bottom:
		# #2009.
		p.ysp = mini(C.EGGMAN_BOUNCE_UP, -p.ysp)
	else:
		return
	_take_hit()


## El golpe en sí: solo cuenta en la pelea (A439).
func _take_hit() -> void:
	if is_vulnerable():
		invuln = C.EGGMAN_HIT_INVULN
		hits_left -= 1
	else:
		reject_wait = C.EGGMAN_HIT_INVULN
	sound_requested.emit(C.EGGMAN_SOUND_HIT)


## #2017 / #2018.
func _step_hit_timer() -> void:
	if invuln > 0:
		invuln -= 1
		anim = C.EGGMAN_ANIM_HURT
	else:
		anim = C.EGGMAN_ANIM_NORMAL


# --- Derrota y huida (G214 #1968, #1969, #2019-#2027) --------------------------

func _step_defeat(level: Level) -> void:
	_timer_short += C.EGGMAN_TIMER_PER_TICK
	_timer_long += C.EGGMAN_TIMER_PER_TICK
	var short_limit := C.EGGMAN_TIMER_SHORT_MS * C.EGGMAN_TICKS_PER_SECOND
	var long_limit := C.EGGMAN_TIMER_LONG_MS * C.EGGMAN_TICKS_PER_SECOND
	var short_fired := _timer_short >= short_limit
	var long_fired := _timer_long >= long_limit
	if short_fired:
		_timer_short -= short_limit
	if long_fired:
		_timer_long -= long_limit
	if hits_left > 0:
		return
	# #2019 / #2020.
	defeated = true
	attacking = false
	balls = []
	sparks = []
	defeat_ticks += 1
	var exploding := defeat_ticks < C.EGGMAN_DEFEAT_EXPLOSIONS_END
	# #2021-#2023 y #2027.
	if exploding and long_fired:
		effect_requested.emit("Effects_Explosion01", Vector2i(x, y))
	if exploding and short_fired:
		sound_requested.emit(C.EGGMAN_SOUND_HIT)
		var ex: int = x + level.next_random(C.EGGMAN_EXPLOSION_RAND_X) - C.EGGMAN_EXPLOSION_RAND_X / 2
		var ey: int = y + C.EGGMAN_EXPLOSION_DY + level.next_random(C.EGGMAN_EXPLOSION_RAND_Y) \
			- C.EGGMAN_EXPLOSION_RAND_Y / 2
		effect_requested.emit("Boss Explosion", Vector2i(ex, ey))
	# #2024.
	if defeat_ticks == C.EGGMAN_DEFEAT_FLASH:
		sound_requested.emit(C.EGGMAN_SOUND_BOOM)
		music_requested.emit("stop", C.EGGMAN_MUSIC_BOSS, 0)
		flash_on = true
	# #2025.
	if defeat_ticks == C.EGGMAN_DEFEAT_ESCAPE:
		flash_on = false
		visible = false
		escape_active = true
		escape_x = x
		escape_y = y
		_escape_units = x * C.EGGMAN_X_UNIT
		_escape_speed = 0
	# #2026: ActEnd suelta el letrero (#2030).
	if defeat_ticks == C.EGGMAN_DEFEAT_SIGN and level.act_end != null:
		level.act_end.boss_defeated()


# --- Daño (G214 #2010-#2013) --------------------------------------------------

static func ball_rect(b: Dictionary) -> Rect2i:
	return Rect2i(Vector2i(b["x"], b["y"]) - C.EGGMAN_BALL_HOT, C.EGGMAN_BALL_SIZE)


static func flame_rect(f: Dictionary) -> Rect2i:
	return Rect2i(Vector2i(f["x"], f["y"]) - C.EGGMAN_FLAME_HOT, C.EGGMAN_FLAME_SIZE)


static func cannon_rect(at: Vector2i) -> Rect2i:
	return Rect2i(at - C.EGGMAN_CANNON_HOT, C.EGGMAN_CANNON_SIZE)


## Cañones (aunque el jugador ataque), bolas y llamas. El escudo de fuego
## (Player_Others B == 2) protege de las dos últimas. El cuerpo no daña.
func _step_damage(level: Level) -> void:
	if hits_left <= 0 or not is_vulnerable():
		return
	for p: Player in level.players:
		if not _alive(p):
			continue
		var sensor := LevelTriggers.character_sensor_box(p)
		var source: Variant = null
		# #2010 / #2011.
		if invuln == 0:
			for at: Vector2i in [cannon_r, cannon_l]:
				if source == null and sensor.intersects(cannon_rect(at)):
					source = at.x
		# #2012 / #2013.
		if source == null and p.shield != PlayerHealth.SHIELD_FIRE:
			for f: Dictionary in flames:
				if sensor.intersects(flame_rect(f)):
					source = f["x"]
					break
			for b: Dictionary in balls:
				if source == null and sensor.intersects(ball_rect(b)):
					source = b["x"]
		if source != null:
			PlayerHealth.touch_chk_hurt(p, source, level)
