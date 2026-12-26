class_name FlightBoss
extends FlightModule
## Simulación del robot jefe, cohetes, láser y colisiones en vuelo (A95).
##
## No conoce el dibujo ni el nombre de la zona: emite señales para que la
## presentación dibuje el robot (728), cohetes (749), humo (743), explosiones
## (765), láser (762), piezas de derrota (742/757/774/794) y Master Emerald (740).
## Todo el azar sale de FlightLevel.next_random().

signal boss_hit(hp_remaining: int, x_px: float, y_px: float)
signal boss_defeated(x_px: float, y_px: float)
signal rocket_spawned(id: int, x_px: float, y_px: float, angle_deg: int)
signal rocket_exploded(id: int, x_px: float, y_px: float, explosion_count: int)
signal rocket_removed(id: int)
signal laser_started(id: int, y_px: float)
signal laser_phase_changed(id: int, phase: int, y_px: float)
signal laser_ended(id: int)

enum State {
	ENTRY_ADVANCE = 0,
	ENTRY_WAIT_HIT = 1,
	RETREATING = 2,
	OFFSCREEN_WAIT = 3,
	APPROACHING = 4,
	WAITING_HIT = 5,
	DEFEATED = 6,
}

enum LaserPhase { TRACKING = 0, WARNING = 1, ACTIVE = 2 }

var state: int = State.ENTRY_ADVANCE
var hp: int = PhysicsConstants.FLIGHT_BOSS_MAX_HP
var hazards: FlightHazards = null

## Posición base en subpíxeles (1/256 de píxel). El balanceo no modifica y_sub.
var x_sub: int = 0
var y_sub: int = PhysicsConstants.FLIGHT_BOSS_BASE_Y_PX * PhysicsConstants.SUBPIXELS_PER_PIXEL
## Ángulo de balanceo en grados [0..359], avanza +2 por tick.
var bob_angle_deg: int = 0

var entry_ticks: int = 0
var retreat_counter: int = 0
var offscreen_wait_ticks: int = 0
var attack_tick: int = 0
var hit_anim_timer: int = 0

var rockets: Array[Dictionary] = []
var lasers: Array[Dictionary] = []

var total_rockets_spawned: int = 0
var total_lasers_spawned: int = 0

var _next_id: int = 1
var _charging_lasers := {}


func _init() -> void:
	boss_hit.connect(_on_boss_hit_sound)
	boss_defeated.connect(_on_boss_defeated_signal)
	rocket_spawned.connect(_on_rocket_spawned_sound)
	rocket_exploded.connect(_on_rocket_exploded_sound)
	laser_started.connect(_on_laser_started_sound)
	laser_phase_changed.connect(_on_laser_phase_sound)
	laser_ended.connect(_on_laser_ended_sound)


func _on_boss_hit_sound(_hp_remaining: int, _x_px: float, _y_px: float) -> void:
	sound_requested.emit(SampleNames.FLIGHT_HIT)


func _on_boss_defeated_signal(p_x_px: float, p_y_px: float) -> void:
	sound_requested.emit(SampleNames.FLIGHT_BOSS_DEFEAT)
	victory_triggered.emit(p_x_px, p_y_px)


func _on_rocket_spawned_sound(_id: int, _x_px: float, _y_px: float, _angle_deg: int) -> void:
	sound_requested.emit(SampleNames.DASH)


func _on_rocket_exploded_sound(_id: int, _x_px: float, _y_px: float, _explosion_count: int) -> void:
	sound_requested.emit(SampleNames.FLIGHT_HIT)


func _on_laser_started_sound(id: int, _y_px: float) -> void:
	if _charging_lasers.has(id):
		return
	_charging_lasers[id] = true
	sound_requested.emit(SampleNames.FLIGHT_LASER_CHARGE)


## A364: el disparo suena en el tick en que el rayo empieza a hacer daño.
func _on_laser_phase_sound(id: int, phase: int, _y_px: float) -> void:
	if phase == LaserPhase.ACTIVE and _stop_charge_sound(id):
		sound_requested.emit(SampleNames.FLIGHT_LASER_SHOT)


## Un rayo cancelado mientras carga solo calla su carga.
func _on_laser_ended_sound(id: int) -> void:
	_stop_charge_sound(id)


## Calla la carga si no queda otro rayo cargando. false si este ya no cargaba.
func _stop_charge_sound(id: int) -> bool:
	if not _charging_lasers.erase(id):
		return false
	if _charging_lasers.is_empty():
		sound_stopped.emit(SampleNames.FLIGHT_LASER_CHARGE)
	return true


func blocks_player_entry() -> bool:
	return enabled


func resize(old_view_size: Vector2i, new_view_size: Vector2i) -> void:
	x_sub += (new_view_size.x - old_view_size.x) * PhysicsConstants.SUBPIXELS_PER_PIXEL


func reset(_level: FlightLevel, view_size: Vector2i) -> void:
	state = State.ENTRY_ADVANCE
	hp = PhysicsConstants.FLIGHT_BOSS_MAX_HP
	x_sub = rest_x_sub(view_size)
	y_sub = PhysicsConstants.FLIGHT_BOSS_BASE_Y_PX * PhysicsConstants.SUBPIXELS_PER_PIXEL
	bob_angle_deg = 0
	entry_ticks = 0
	retreat_counter = 0
	offscreen_wait_ticks = 0
	attack_tick = 0
	hit_anim_timer = 0
	rockets.clear()
	lasers.clear()
	_charging_lasers.clear()
	total_rockets_spawned = 0
	total_lasers_spawned = 0
	_next_id = 1


func x_px() -> float:
	return float(x_sub) / float(PhysicsConstants.SUBPIXELS_PER_PIXEL)


func y_px() -> float:
	return float(y_sub) / float(PhysicsConstants.SUBPIXELS_PER_PIXEL)


## Desplazamiento vertical de balanceo en píxeles: 5 * sin(a).
func bob_offset_px() -> float:
	if state == State.DEFEATED:
		return 0.0
	return float(PhysicsConstants.FLIGHT_BOSS_BOB_AMPLITUDE_PX) * sin(deg_to_rad(float(bob_angle_deg)))


func collision_y_px() -> float:
	return y_px() + bob_offset_px()


static func rest_x_sub(view_size: Vector2i) -> int:
	return (view_size.x + PhysicsConstants.FLIGHT_BOSS_REST_OFFSET_X_PX) * PhysicsConstants.SUBPIXELS_PER_PIXEL


static func fight_x_sub(view_size: Vector2i) -> int:
	return (view_size.x - PhysicsConstants.FLIGHT_BOSS_FIGHT_RIGHT_MARGIN_PX) * PhysicsConstants.SUBPIXELS_PER_PIXEL


static func wait_ticks_for_hp(p_hp: int) -> int:
	return PhysicsConstants.FLIGHT_BOSS_WAIT_BASE_TICKS + (
		PhysicsConstants.FLIGHT_BOSS_MAX_HP - p_hp
	) * PhysicsConstants.FLIGHT_BOSS_WAIT_PER_HIT_TICKS


## Tabla de ataques por golpes restantes y ticks desde que el robot salió de vista.
static func attacks_for(p_hp: int, p_tick: int) -> Dictionary:
	var rocket := false
	var laser := false
	if p_tick <= 0:
		return {"rocket": false, "laser": false}
	match p_hp:
		5, 4:
			rocket = (p_tick % 60 == 0)
		3:
			rocket = (p_tick == 60 or p_tick == 120)
			laser = (p_tick == 180)
		2:
			rocket = (p_tick == 60 or p_tick == 120 or p_tick == 350 or p_tick == 410)
			laser = (p_tick == 180)
		1:
			rocket = (p_tick == 60 or (p_tick >= 120 and p_tick <= 480 and p_tick % 60 == 0))
			laser = (p_tick == 120 or p_tick == 320)
	return {"rocket": rocket, "laser": laser}


## El robot solo recibe golpes cuando no está retrocediendo, fuera de vista,
## en avance inicial antes de entrar Sonic o ya derrotado.
func can_take_hit() -> bool:
	return enabled and state != State.RETREATING and state != State.OFFSCREEN_WAIT \
		and state != State.DEFEATED and state != State.ENTRY_ADVANCE


## Inserta un cohete con posición y ángulo exactos (útil para pruebas deterministas).
func spawn_rocket_at(p_x_px: float, p_y_px: float, p_angle_deg: int) -> Dictionary:
	var id := _next_id
	_next_id += 1
	var turn_dir := -1 if p_angle_deg > 0 else (1 if p_angle_deg < 0 else 0)
	var entry := {
		"id": id,
		"x_sub": roundi(p_x_px * float(PhysicsConstants.SUBPIXELS_PER_PIXEL)),
		"y_sub": roundi(p_y_px * float(PhysicsConstants.SUBPIXELS_PER_PIXEL)),
		"angle_deg": p_angle_deg,
		"turn_dir": turn_dir,
		"speed_px": PhysicsConstants.FLIGHT_ROCKET_START_SPEED_PX,
	}
	rockets.append(entry)
	total_rockets_spawned += 1
	rocket_spawned.emit(id, p_x_px, p_y_px, p_angle_deg)
	return entry


## Inicia un láser (siguiendo al primer jugador activo si no se indica initial_y_px).
func spawn_laser(players: Array[FlightPlayer], initial_y_px: float = -10000.0) -> Dictionary:
	var id := _next_id
	_next_id += 1
	var y_start := initial_y_px
	if y_start < -9000.0:
		var target := _first_active_player(players)
		if target != null:
			y_start = target.collision_y_px() + float(PhysicsConstants.FLIGHT_LASER_PLAYER_Y_OFFSET_PX)
		else:
			y_start = 100.0
	var entry := {
		"id": id,
		"y_px": y_start,
		"age": 0,
		"phase": LaserPhase.TRACKING,
		"hit_players": [],
	}
	lasers.append(entry)
	total_lasers_spawned += 1
	laser_started.emit(id, y_start)
	return entry


func tick(
	level: FlightLevel,
	view_size: Vector2i,
	players: Array[FlightPlayer],
	p_hazards: FlightHazards = null
) -> void:
	if not enabled:
		return
	var active_hazards: FlightHazards = p_hazards if p_hazards != null else hazards

	if state != State.DEFEATED:
		bob_angle_deg = (bob_angle_deg + PhysicsConstants.FLIGHT_BOSS_BOB_DEG_PER_TICK) % 360
	if hit_anim_timer > 0:
		hit_anim_timer -= 1

	match state:
		State.ENTRY_ADVANCE:
			x_sub -= PhysicsConstants.FLIGHT_BOSS_APPROACH_SPEED_SUB
			entry_ticks += 1
			if entry_ticks >= PhysicsConstants.FLIGHT_BOSS_ENTRY_TICKS:
				state = State.ENTRY_WAIT_HIT
				for p in players:
					if is_instance_valid(p) and p.state == FlightPlayer.State.ENTERING:
						p.begin_entry_fly_in()
		State.ENTRY_WAIT_HIT:
			_check_entry_collision(players)
		State.RETREATING:
			var step_sub := (retreat_counter * PhysicsConstants.SUBPIXELS_PER_PIXEL) / PhysicsConstants.FLIGHT_BOSS_RETREAT_DIVISOR
			x_sub += step_sub
			retreat_counter += 1
			var rest := rest_x_sub(view_size)
			if x_sub >= rest:
				x_sub = rest
				state = State.OFFSCREEN_WAIT
				offscreen_wait_ticks = wait_ticks_for_hp(hp)
				attack_tick = 0
		State.OFFSCREEN_WAIT:
			attack_tick += 1
			var atk := attacks_for(hp, attack_tick)
			if bool(atk["rocket"]):
				_spawn_random_rocket(level, view_size)
			if bool(atk["laser"]):
				spawn_laser(players)
			if attack_tick >= offscreen_wait_ticks:
				state = State.APPROACHING
		State.APPROACHING:
			x_sub -= PhysicsConstants.FLIGHT_BOSS_APPROACH_SPEED_SUB
			if x_px() <= float(view_size.x + PhysicsConstants.FLIGHT_BOSS_ENTER_VIEW_MARGIN_PX):
				attack_tick = 0
			var fight_x := fight_x_sub(view_size)
			if x_sub <= fight_x:
				x_sub = fight_x
				state = State.WAITING_HIT
		State.WAITING_HIT:
			attack_tick = 0
		State.DEFEATED:
			pass

	_step_rockets(view_size, players)
	_step_lasers(view_size, players, active_hazards)

	if can_take_hit() and state != State.ENTRY_WAIT_HIT:
		_check_fight_collision(players)


func _spawn_random_rocket(level: FlightLevel, view_size: Vector2i) -> void:
	var span := PhysicsConstants.FLIGHT_ROCKET_ANGLE_MAX_DEG - PhysicsConstants.FLIGHT_ROCKET_ANGLE_MIN_DEG + 1
	var angle_deg := PhysicsConstants.FLIGHT_ROCKET_ANGLE_MIN_DEG + level.next_random(span)
	var rx := float(view_size.x + PhysicsConstants.FLIGHT_ROCKET_SPAWN_OFFSET_X_PX)
	var ry := float(PhysicsConstants.FLIGHT_ROCKET_SPAWN_Y_PX)
	spawn_rocket_at(rx, ry, angle_deg)


func _check_entry_collision(players: Array[FlightPlayer]) -> void:
	var hit_r := float(PhysicsConstants.FLIGHT_PLAYER_RADIUS_PX + PhysicsConstants.FLIGHT_BOSS_RADIUS_PX)
	var hit_r2 := hit_r * hit_r
	var bx := x_px()
	var by := collision_y_px()
	var collided := false
	for p in players:
		if not is_instance_valid(p) or p.state != FlightPlayer.State.ENTERING:
			continue
		var dx := p.x_px() - bx
		var dy := p.collision_y_px() - by
		if dx * dx + dy * dy <= hit_r2:
			collided = true
			break
	if not collided:
		return
	hp = maxi(0, hp - 1)
	hit_anim_timer = PhysicsConstants.FLIGHT_BOSS_HIT_ANIM_TICKS
	state = State.RETREATING
	retreat_counter = PhysicsConstants.FLIGHT_BOSS_RETREAT_COUNTER_START
	for p in players:
		if is_instance_valid(p) and p.state == FlightPlayer.State.ENTERING:
			p.begin_entry_rebound()
	boss_hit.emit(hp, bx, by)


func _check_fight_collision(players: Array[FlightPlayer]) -> void:
	var hit_r := float(PhysicsConstants.FLIGHT_PLAYER_RADIUS_PX + PhysicsConstants.FLIGHT_BOSS_RADIUS_PX)
	var hit_r2 := hit_r * hit_r
	var bx := x_px()
	var by := collision_y_px()
	var hitter: FlightPlayer = null
	for p in players:
		if not is_instance_valid(p) or p.state != FlightPlayer.State.ACTIVE:
			continue
		var dx := p.x_px() - bx
		var dy := p.collision_y_px() - by
		if dx * dx + dy * dy <= hit_r2:
			hitter = p
			break
	if hitter == null:
		return
	hp = maxi(0, hp - 1)
	hit_anim_timer = PhysicsConstants.FLIGHT_BOSS_HIT_ANIM_TICKS
	boss_hit.emit(hp, bx, by)
	if hp <= 0:
		state = State.DEFEATED
		_clear_projectiles()
		boss_defeated.emit(bx, by)
	else:
		state = State.RETREATING
		retreat_counter = PhysicsConstants.FLIGHT_BOSS_RETREAT_COUNTER_START
		hitter.start_push(FlightPlayer.PushKind.MEDIUM)


func _clear_projectiles() -> void:
	for r in rockets:
		rocket_removed.emit(int(r["id"]))
	rockets.clear()
	for l in lasers:
		laser_ended.emit(int(l["id"]))
	lasers.clear()


func _step_rockets(view_size: Vector2i, players: Array[FlightPlayer]) -> void:
	if rockets.is_empty():
		return
	var sub_f := float(PhysicsConstants.SUBPIXELS_PER_PIXEL)
	var hit_r := float(PhysicsConstants.FLIGHT_PLAYER_RADIUS_PX + PhysicsConstants.FLIGHT_ROCKET_RADIUS_PX)
	var hit_r2 := hit_r * hit_r
	var margin := float(PhysicsConstants.FLIGHT_ROCKET_DESPAWN_MARGIN_PX)
	var keep: Array[Dictionary] = []

	for r in rockets:
		var ang_deg := int(r["angle_deg"])
		var spd := float(r["speed_px"])
		var rad := deg_to_rad(float(ang_deg))
		var vx := -spd * cos(rad)
		var vy := spd * sin(rad)
		var nx := int(r["x_sub"]) + roundi(vx * sub_f)
		var ny := int(r["y_sub"]) + roundi(vy * sub_f)
		r["x_sub"] = nx
		r["y_sub"] = ny
		r["speed_px"] = spd * PhysicsConstants.FLIGHT_ROCKET_SPEED_GROWTH
		r["angle_deg"] = ang_deg + int(r["turn_dir"]) * PhysicsConstants.FLIGHT_ROCKET_TURN_DEG_PER_TICK

		var rx := float(nx) / sub_f
		var ry := float(ny) / sub_f

		var exploded := false
		for p in players:
			if not is_instance_valid(p) or p.state != FlightPlayer.State.ACTIVE:
				continue
			if p.is_hit_invulnerable():
				continue
			var dx := p.x_px() - rx
			var dy := p.collision_y_px() - ry
			if dx * dx + dy * dy <= hit_r2:
				if p.apply_projectile_hit():
					exploded = true
					rocket_exploded.emit(int(r["id"]), rx, ry, PhysicsConstants.FLIGHT_ROCKET_EXPLOSION_COUNT)
					break
		if exploded:
			continue

		if rx < -margin or ry < -margin or ry > float(view_size.y) + margin or rx > float(view_size.x) + margin * 2.0:
			rocket_removed.emit(int(r["id"]))
			continue

		keep.append(r)
	rockets = keep


func _step_lasers(view_size: Vector2i, players: Array[FlightPlayer], hazards: FlightHazards) -> void:
	if lasers.is_empty():
		return
	var laser_h := float(PhysicsConstants.FLIGHT_LASER_HEIGHT_PX)
	var player_r := float(PhysicsConstants.FLIGHT_PLAYER_RADIUS_PX)
	var keep: Array[Dictionary] = []

	for l in lasers:
		var age := int(l["age"])
		var prev_phase := int(l["phase"])
		var phase: int
		if age < PhysicsConstants.FLIGHT_LASER_TRACK_END_TICK:
			phase = LaserPhase.TRACKING
			var target := _first_active_player(players)
			if target != null:
				l["y_px"] = target.collision_y_px() + float(PhysicsConstants.FLIGHT_LASER_PLAYER_Y_OFFSET_PX)
		elif age < PhysicsConstants.FLIGHT_LASER_WARN_END_TICK:
			phase = LaserPhase.WARNING
		else:
			phase = LaserPhase.ACTIVE

		l["phase"] = phase
		var y_top := float(l["y_px"])
		var y_bot := y_top + laser_h
		if phase != prev_phase:
			laser_phase_changed.emit(int(l["id"]), phase, y_top)

		if phase == LaserPhase.ACTIVE:
			var hit_players: Array = l["hit_players"]
			for p in players:
				if not is_instance_valid(p) or p.state != FlightPlayer.State.ACTIVE:
					continue
				if hit_players.has(p) or p.is_hit_invulnerable():
					continue
				var py := p.collision_y_px()
				if py + player_r >= y_top and py - player_r <= y_bot:
					hit_players.append(p)
					p.apply_projectile_hit()
					p.lose_rings(PhysicsConstants.FLIGHT_LASER_RING_LOSS)
			if hazards != null:
				hazards.break_asteroids_in_band(y_top, y_bot, 0.0, float(view_size.x))

		age += 1
		l["age"] = age
		if age >= PhysicsConstants.FLIGHT_LASER_DURATION_TICKS:
			laser_ended.emit(int(l["id"]))
			continue
		keep.append(l)
	lasers = keep


static func _first_active_player(players: Array[FlightPlayer]) -> FlightPlayer:
	for p in players:
		if is_instance_valid(p) and p.state == FlightPlayer.State.ACTIVE:
			return p
	return null
