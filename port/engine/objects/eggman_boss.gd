class_name EggmanBoss
extends LevelObject
## Minijefe de Eggman del final del Acto 1 de Final Fall (bloque A39, frame 9).
## Eventos: G213 (llegada y música), G214 (combate y derrota) y G8 (estela y
## llamas). Cada método cita su evento.
##
## x / y son el HOTSPOT de `Active 64` (la posición de Fusion), no el centro.
## Datos + step(level), sin nodos ni física de Godot (regla 6). No guarda
## referencias al nivel. No reproduce audio: lo pide por señales, como FangBoss.
## La cámara de la arena y el letrero son de ActEnd (level.act_end).

const C = preload("res://engine/physics_constants.gd")

## Sample de Fusion que hay que reproducir una vez.
signal sound_requested(sample_name: String)
## Música: action es "channel_volume", "play" o "stop"; value es el volumen
## cuando aplica.
signal music_requested(action: String, sample_name: String, value: int)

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


## Un tick, después de los jugadores y antes de ActEnd (Level.tick): G213 y
## G214 van antes que G215.
func step(level: Node) -> void:
	if not started:
		_step_arrival(level)
		if not started:
			return
	var lead := _lead(level)
	_step_flight(lead)


## Estado de la pelea, para comparar corridas tick a tick.
func snapshot() -> Array:
	return [started, x, y, base_y, descent, fight_on, bob, spin_angle, spin_speed, speed_x,
		attack_wait, attacking, defeated, hits_left, cannon_r, cannon_l, facing_left]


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


## Reaparición de p (Level._respawn). El original reinicia el frame: si el jefe
## no está derrotado y no queda otro jugador vivo, vuelven el jefe y la cámara
## de la arena (DECISIONES.md, A39).
func on_player_respawn(p: Player, level: Level) -> void:
	var end := level.act_end
	if hits_left <= 0 or end == null or not (started or end.boss_min_active or end.boss_lock_active):
		return
	for q: Player in level.players:
		if q != p and _alive(q):
			return
	if started:
		music_requested.emit("stop", C.EGGMAN_MUSIC_BOSS, 0)
	reset_fight()
	end.reset_boss_camera(level.camera)


# --- Llegada (G213 #1960-#1962) -----------------------------------------------

## G213 y G214 no miran el personaje; Zuy (2026-12-08) reparte Fang a Knuckles y
## Eggman a Sonic y Tails (DECISIONES.md, A39).
static func fights_character(p: Player) -> bool:
	return not KnuxRock.is_knuckles(p)


static func _alive(p: Player) -> bool:
	return p != null and is_instance_valid(p) and not p.dead and not p.gone


## Jugador al que sigue el jefe: el primero vivo que lucha contra él.
func _lead(level: Level) -> Player:
	for p: Player in level.players:
		if _alive(p) and fights_character(p):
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
	if level_volume > 0:
		return
	# #1961 / #1962: con el jugador en el suelo.
	for p: Player in level.players:
		if _alive(p) and fights_character(p) and p.grounded:
			_start()
			return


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
		bob = (bob + C.EGGMAN_BOB_STEP) % 360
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
	var turn := sin(deg_to_rad(spin_angle / 10.0)) * C.EGGMAN_CANNON_RADIUS
	cannon_r = Vector2i(floori(x + turn), y + C.EGGMAN_CANNON_DY + recoil_r)
	cannon_l = Vector2i(floori(x - turn), y + C.EGGMAN_CANNON_DY + recoil_l)
	x = floori(float(x_units) / C.EGGMAN_X_UNIT)
	x_units += speed_x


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
