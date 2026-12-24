class_name FlightHazards
extends FlightModule
## Simulación de asteroides, ciclo de anillos y colisiones en vuelo (A94).
##
## No conoce el dibujo ni el nombre de la zona: emite señales para que la
## presentación cree sprites, trozos y destellos. Todo el azar sale de
## FlightLevel.next_random().

signal asteroid_spawned(id: int, size: int, x_px: float, y_px: float)
signal asteroid_broken(id: int, size: int, x_px: float, y_px: float, debris_count: int)
signal asteroid_broken_by(id: int, size: int, x_px: float, y_px: float, debris_count: int, cause: int)
signal asteroid_removed(id: int)
signal ring_spawned(id: int, x_px: float, y_px: float)
signal ring_collected(id: int, player: FlightPlayer, x_px: float, y_px: float)
signal ring_removed(id: int)

enum AsteroidSize { SMALL = 0, MEDIUM = 1, LARGE = 2 }
enum BreakCause { PLAYER = 0, LASER = 1 }

## Tabla del ciclo de anillos (marcador x de 0 a 427 a 1/8 px/tick, 3416 ticks).
## Cada entrada define su posición de marcador, las alturas Y y los retardos.
const RING_GROUPS := [
	{"x": 22, "ys": [120, 120, 120], "delays": [10, 15, 20]},
	{"x": 48, "ys": [180, 180, 180], "delays": [10, 15, 20]},
	{"x": 49, "ys": [60, 60, 60], "delays": [10, 15, 20]},
	{"x": 72, "ys": [180, 180, 180], "delays": [10, 15, 20]},
	{"x": 101, "ys": [60, 60, 60], "delays": [10, 15, 20]},
	{"x": 126, "ys": [120, 120, 120], "delays": [10, 15, 20]},
	{"x": 153, "ys": [130, 110, 130, 110, 130, 110], "delays": [10, 13, 16, 19, 22, 25]},
	{"x": 180, "ys": [180, 180, 180], "delays": [10, 15, 20]},
	{"x": 209, "ys": [60, 60, 60], "delays": [10, 15, 20]},
	{"x": 236, "ys": [120, 120, 120], "delays": [10, 15, 20]},
	{"x": 267, "ys": [120, 120, 120], "delays": [10, 15, 20]},
	{"x": 299, "ys": [180, 180, 180], "delays": [10, 15, 20]},
	{"x": 300, "ys": [60, 60, 60], "delays": [10, 15, 20]},
]

var spawning_enabled: bool = true
var asteroids: Array[Dictionary] = []
var rings: Array[Dictionary] = []

var small_timer: int = 0
var medium_timer: int = 0
var large_timer: int = 0
var ring_cycle_tick: int = 0

var total_asteroids_spawned: int = 0
var total_rings_spawned: int = 0

var _pending_rings: Array[Dictionary] = []
var _next_id: int = 1
var _group_by_x: Dictionary = {}


func _init() -> void:
	for grp in RING_GROUPS:
		_group_by_x[int(grp["x"])] = grp
	ring_collected.connect(_on_ring_collected_sound)
	asteroid_broken_by.connect(_on_asteroid_broken_by_sound)


func _on_ring_collected_sound(_id: int, _player: FlightPlayer, _x_px: float, _y_px: float) -> void:
	sound_requested.emit(SampleNames.RING)


func _on_asteroid_broken_by_sound(_id: int, _size: int, _x_px: float, _y_px: float,
		_debris_count: int, cause: int) -> void:
	if cause == BreakCause.PLAYER:
		sound_requested.emit(SampleNames.FLIGHT_EXPLOSION_SHORT)
	else:
		sound_requested.emit(SampleNames.FLIGHT_EXPLOSION)


func reset(level: FlightLevel, _view_size: Vector2i = Vector2i.ZERO) -> void:
	asteroids.clear()
	rings.clear()
	_pending_rings.clear()
	ring_cycle_tick = 0
	total_asteroids_spawned = 0
	total_rings_spawned = 0
	_next_id = 1
	small_timer = _rand_inclusive(
		level,
		PhysicsConstants.FLIGHT_ASTEROID_SMALL_MIN_TICKS,
		PhysicsConstants.FLIGHT_ASTEROID_SMALL_MAX_TICKS
	)
	medium_timer = _rand_inclusive(
		level,
		PhysicsConstants.FLIGHT_ASTEROID_MEDIUM_FIRST_MIN_TICKS,
		PhysicsConstants.FLIGHT_ASTEROID_MEDIUM_FIRST_MAX_TICKS
	)
	large_timer = _rand_inclusive(
		level,
		PhysicsConstants.FLIGHT_ASTEROID_LARGE_FIRST_MIN_TICKS,
		PhysicsConstants.FLIGHT_ASTEROID_LARGE_FIRST_MAX_TICKS
	)


func set_spawning_enabled(enabled: bool) -> void:
	spawning_enabled = enabled
	if not enabled:
		_pending_rings.clear()


## Inserta un asteroide en coordenadas concretas (útil para pruebas deterministas).
func spawn_asteroid_at(size: int, x_px: float, y_px: float) -> Dictionary:
	var cfg := _asteroid_spec(size)
	var id := _next_id
	_next_id += 1
	var entry := {
		"id": id,
		"size": size,
		"x_sub": roundi(x_px * float(PhysicsConstants.SUBPIXELS_PER_PIXEL)),
		"y_sub": roundi(y_px * float(PhysicsConstants.SUBPIXELS_PER_PIXEL)),
		"speed_sub": int(cfg["speed_sub"]),
		"radius_px": int(cfg["radius_px"]),
		"debris_count": int(cfg["debris_count"]),
	}
	asteroids.append(entry)
	total_asteroids_spawned += 1
	asteroid_spawned.emit(id, size, x_px, y_px)
	return entry


## Inserta un anillo en coordenadas concretas (útil para pruebas).
func spawn_ring_at(x_px: float, y_px: float) -> Dictionary:
	var id := _next_id
	_next_id += 1
	var entry := {
		"id": id,
		"x_sub": roundi(x_px * float(PhysicsConstants.SUBPIXELS_PER_PIXEL)),
		"y_sub": roundi(y_px * float(PhysicsConstants.SUBPIXELS_PER_PIXEL)),
	}
	rings.append(entry)
	total_rings_spawned += 1
	ring_spawned.emit(id, x_px, y_px)
	return entry


## Rompe los asteroides que tocan la banda horizontal [y_top, y_bottom] dentro
## de [x_left, x_right] (usado por el láser opaco del jefe).
func break_asteroids_in_band(y_top: float, y_bottom: float, x_left: float, x_right: float) -> int:
	if asteroids.is_empty():
		return 0
	var sub_f := float(PhysicsConstants.SUBPIXELS_PER_PIXEL)
	var broken := 0
	var keep: Array[Dictionary] = []
	for a in asteroids:
		var ax := float(int(a["x_sub"])) / sub_f
		var ay := float(int(a["y_sub"])) / sub_f
		var r := float(int(a["radius_px"]))
		if ax + r >= x_left and ax - r <= x_right and ay + r >= y_top and ay - r <= y_bottom:
			broken += 1
			asteroid_broken.emit(int(a["id"]), int(a["size"]), ax, ay, int(a["debris_count"]))
			asteroid_broken_by.emit(int(a["id"]), int(a["size"]), ax, ay, int(a["debris_count"]), BreakCause.LASER)
			continue
		keep.append(a)
	asteroids = keep
	return broken


## Avanza un tick (60 Hz) de movimiento, nacimientos y colisiones.
func tick(level: FlightLevel, view_size: Vector2i, players: Array[FlightPlayer]) -> void:
	_step_asteroids_movement()
	_step_rings_movement()
	if spawning_enabled:
		_step_asteroid_spawners(level, view_size)
		_step_ring_spawner(view_size)
	_check_collisions(players)


func _step_asteroids_movement() -> void:
	if asteroids.is_empty():
		return
	var keep: Array[Dictionary] = []
	for a in asteroids:
		var nx := int(a["x_sub"]) - int(a["speed_sub"])
		a["x_sub"] = nx
		if nx < PhysicsConstants.FLIGHT_ASTEROID_DESPAWN_X_SUB:
			asteroid_removed.emit(int(a["id"]))
			continue
		keep.append(a)
	asteroids = keep


func _step_rings_movement() -> void:
	if rings.is_empty():
		return
	var keep: Array[Dictionary] = []
	for r in rings:
		var nx := int(r["x_sub"]) - PhysicsConstants.FLIGHT_RING_SPEED_SUB
		r["x_sub"] = nx
		if nx < PhysicsConstants.FLIGHT_RING_DESPAWN_X_SUB:
			ring_removed.emit(int(r["id"]))
			continue
		keep.append(r)
	rings = keep


func _step_asteroid_spawners(level: FlightLevel, view_size: Vector2i) -> void:
	small_timer -= 1
	if small_timer <= 0:
		_spawn_random_asteroid(level, view_size, AsteroidSize.SMALL)
		small_timer = _rand_inclusive(
			level,
			PhysicsConstants.FLIGHT_ASTEROID_SMALL_MIN_TICKS,
			PhysicsConstants.FLIGHT_ASTEROID_SMALL_MAX_TICKS
		)

	medium_timer -= 1
	if medium_timer <= 0:
		_spawn_random_asteroid(level, view_size, AsteroidSize.MEDIUM)
		medium_timer = _rand_inclusive(
			level,
			PhysicsConstants.FLIGHT_ASTEROID_MEDIUM_MIN_TICKS,
			PhysicsConstants.FLIGHT_ASTEROID_MEDIUM_MAX_TICKS
		)

	large_timer -= 1
	if large_timer <= 0:
		_spawn_random_asteroid(level, view_size, AsteroidSize.LARGE)
		large_timer = _rand_inclusive(
			level,
			PhysicsConstants.FLIGHT_ASTEROID_LARGE_MIN_TICKS,
			PhysicsConstants.FLIGHT_ASTEROID_LARGE_MAX_TICKS
		)


func _spawn_random_asteroid(level: FlightLevel, view_size: Vector2i, size: int) -> void:
	var cfg := _asteroid_spec(size)
	# y = 120 + azar(240) - 120 recortada a la altura de la vista.
	var raw_y := 120 + level.next_random(PhysicsConstants.FLIGHT_ASTEROID_Y_RANGE) - 120
	var y_px := clampi(raw_y, 0, maxi(0, view_size.y - 1))
	var x_px := view_size.x + int(cfg["spawn_offset_x"])
	spawn_asteroid_at(size, float(x_px), float(y_px))


func _step_ring_spawner(view_size: Vector2i) -> void:
	# 1. Procesar anillos ya encolados antes de encolar el tick actual para que
	#    los retardos (10, 15, 20 o 10..25) sean exactos tras alcanzar la x.
	if not _pending_rings.is_empty():
		var keep_pending: Array[Dictionary] = []
		var spawn_x := float(view_size.x + PhysicsConstants.FLIGHT_RING_SPAWN_OFFSET_X_PX)
		for item in _pending_rings:
			var d := int(item["delay"]) - 1
			if d <= 0:
				spawn_ring_at(spawn_x, float(item["y_px"]))
			else:
				item["delay"] = d
				keep_pending.append(item)
		_pending_rings = keep_pending

	# 2. Comprobar si el marcador (0..427 a 1/8 px/tick) llega a un grupo.
	if ring_cycle_tick % PhysicsConstants.FLIGHT_RING_MARKER_STEP_TICKS == 0:
		var marker_x := ring_cycle_tick / PhysicsConstants.FLIGHT_RING_MARKER_STEP_TICKS
		if _group_by_x.has(marker_x):
			var grp: Dictionary = _group_by_x[marker_x]
			var ys: Array = grp["ys"]
			var delays: Array = grp["delays"]
			for i in delays.size():
				_pending_rings.append({
					"delay": int(delays[i]),
					"y_px": int(ys[i]),
				})

	ring_cycle_tick = (ring_cycle_tick + 1) % PhysicsConstants.FLIGHT_RING_CYCLE_TICKS


func _check_collisions(players: Array[FlightPlayer]) -> void:
	var sub_f := float(PhysicsConstants.SUBPIXELS_PER_PIXEL)
	var player_r := float(PhysicsConstants.FLIGHT_PLAYER_RADIUS_PX)

	# 1. Choques con asteroides: rompen en trozos y empujan; no quitan anillos.
	if not asteroids.is_empty():
		var keep_ast: Array[Dictionary] = []
		for a in asteroids:
			var ax := float(int(a["x_sub"])) / sub_f
			var ay := float(int(a["y_sub"])) / sub_f
			var hit_r := player_r + float(int(a["radius_px"]))
			var hit_r2 := hit_r * hit_r
			var hit_player: FlightPlayer = null
			for p in players:
				if not is_instance_valid(p) or not p.touches_hazards():
					continue
				var dx := p.x_px() - ax
				var dy := p.collision_y_px() - ay
				if dx * dx + dy * dy <= hit_r2:
					hit_player = p
					break
			if hit_player != null:
				var sz := int(a["size"])
				if sz == AsteroidSize.MEDIUM:
					hit_player.start_push(FlightPlayer.PushKind.MEDIUM, false)
				elif sz == AsteroidSize.LARGE:
					hit_player.start_push(FlightPlayer.PushKind.LARGE, false)
				asteroid_broken.emit(int(a["id"]), sz, ax, ay, int(a["debris_count"]))
				asteroid_broken_by.emit(int(a["id"]), sz, ax, ay, int(a["debris_count"]), BreakCause.PLAYER)
				continue
			keep_ast.append(a)
		asteroids = keep_ast

	# 2. Recogida de anillos: +1 anillo y señal de destello.
	if not rings.is_empty():
		var ring_hit_r := player_r + float(PhysicsConstants.FLIGHT_RING_RADIUS_PX)
		var ring_hit_r2 := ring_hit_r * ring_hit_r
		var keep_rings: Array[Dictionary] = []
		for r in rings:
			var rx := float(int(r["x_sub"])) / sub_f
			var ry := float(int(r["y_sub"])) / sub_f
			var collector: FlightPlayer = null
			for p in players:
				if not is_instance_valid(p) or not p.touches_hazards():
					continue
				var dx := p.x_px() - rx
				var dy := p.collision_y_px() - ry
				if dx * dx + dy * dy <= ring_hit_r2:
					collector = p
					break
			if collector != null:
				collector.add_rings(1)
				ring_collected.emit(int(r["id"]), collector, rx, ry)
				continue
			keep_rings.append(r)
		rings = keep_rings


static func _asteroid_spec(size: int) -> Dictionary:
	match size:
		AsteroidSize.MEDIUM:
			return {
				"radius_px": PhysicsConstants.FLIGHT_ASTEROID_MEDIUM_RADIUS_PX,
				"speed_sub": PhysicsConstants.FLIGHT_ASTEROID_MEDIUM_SPEED_SUB,
				"spawn_offset_x": PhysicsConstants.FLIGHT_ASTEROID_MEDIUM_SPAWN_OFFSET_X_PX,
				"debris_count": PhysicsConstants.FLIGHT_ASTEROID_MEDIUM_DEBRIS,
			}
		AsteroidSize.LARGE:
			return {
				"radius_px": PhysicsConstants.FLIGHT_ASTEROID_LARGE_RADIUS_PX,
				"speed_sub": PhysicsConstants.FLIGHT_ASTEROID_LARGE_SPEED_SUB,
				"spawn_offset_x": PhysicsConstants.FLIGHT_ASTEROID_LARGE_SPAWN_OFFSET_X_PX,
				"debris_count": PhysicsConstants.FLIGHT_ASTEROID_LARGE_DEBRIS,
			}
		_:
			return {
				"radius_px": PhysicsConstants.FLIGHT_ASTEROID_SMALL_RADIUS_PX,
				"speed_sub": PhysicsConstants.FLIGHT_ASTEROID_SMALL_SPEED_SUB,
				"spawn_offset_x": PhysicsConstants.FLIGHT_ASTEROID_SMALL_SPAWN_OFFSET_X_PX,
				"debris_count": PhysicsConstants.FLIGHT_ASTEROID_SMALL_DEBRIS,
			}


static func _rand_inclusive(level: FlightLevel, min_v: int, max_v: int) -> int:
	if max_v <= min_v:
		return min_v
	return min_v + level.next_random(max_v - min_v + 1)
