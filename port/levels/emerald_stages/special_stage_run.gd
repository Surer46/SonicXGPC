class_name SpecialStageRun
extends RefCounted
## Simulación determinista a 60 ticks fijos de una fase especial (frame 6).
## Lee únicamente una InputSource intercambiable y avisa al sonido y al dibujo
## mediante señales, sin conocer ningún nodo de presentación ni audio.

signal sound_requested(sound_id: String)
signal ring_collected(x: float, y: float, track: int, total_rings: int)
signal bomb_hit(x: float, y: float, track: int, rings_lost: int, explosions: Array)
signal ring_goal_changed(goal: int, notice_anim: int)
signal ring_check_resolved(passed: bool, rings: int, goal: int)
signal road_state_changed(track: int, state: String)
signal emerald_spawned(emerald_color: String)
signal stage_finished(outcome: String, rings: int, perfect: bool)

var stage_number: int = 1
var emerald_color: String = ""
var speed_factor: float = SpecialStageConstants.SPEED_FACTOR

var runner := SpecialStageRunner.new()
var objects := SpecialStageObjects.new()
var roads := SpecialStageRoads.new()

var input_source: InputSource = null
var tick_count: int = 0
## Ticks de reloj: se para al llegar a la esmeralda o al fallar.
var clock_ticks: int = 0
var course_distance: float = 0.0
var finish_distance: float = 0.0
var intro_remaining: float = SpecialStageConstants.INTRO_WAIT_TICKS
var running: bool = false

var rings: int = 0
var ring_goal: int = 0
var ring_bonus: int = 0
var perfect_bonus: int = 0

var failing: bool = false
var fail_reason: String = ""
var fail_ticks: int = 0

var emerald_reached: bool = false
var end_ticks: int = 0
var win_fade_alpha: int = SpecialStageConstants.NOTICE_FADE_MAX

var finished: bool = false
var outcome: String = ""

var _markers: Array = []
var _next_marker_idx: int = 0
var _scanner_active: bool = true
var _rng := RandomNumberGenerator.new()


func setup(
	p_stage_number: int,
	p_input_source: InputSource,
	rng_seed: int = 1,
	p_speed_factor: float = SpecialStageConstants.SPEED_FACTOR
) -> void:
	stage_number = p_stage_number
	input_source = p_input_source
	speed_factor = p_speed_factor
	_rng.seed = rng_seed

	var stage := SpecialStageData.get_stage(stage_number)
	emerald_color = String(stage.get("emerald", ""))
	finish_distance = float(stage.get("finish_distance", 0.0))
	ring_goal = int(stage.get("initial_ring_goal", 30))
	_markers = stage.get("markers", [])
	_next_marker_idx = 0
	_scanner_active = true

	tick_count = 0
	clock_ticks = 0
	course_distance = 0.0
	intro_remaining = SpecialStageConstants.INTRO_WAIT_TICKS
	running = false
	rings = 0
	ring_bonus = 0
	perfect_bonus = 0
	failing = false
	fail_reason = ""
	fail_ticks = 0
	emerald_reached = false
	end_ticks = 0
	win_fade_alpha = SpecialStageConstants.NOTICE_FADE_MAX
	finished = false
	outcome = ""

	runner.reset()
	objects.reset()
	roads.reset(bool(stage.get("top_road_initial", false)))


func is_perfect() -> bool:
	return not runner.was_hit


func seconds_left() -> int:
	var start: int = SpecialStageConstants.TIME_START[stage_number - 1]
	return maxi(0, start - clock_ticks / Engine.physics_ticks_per_second)


func tick() -> void:
	if finished:
		return
	tick_count += 1
	if not emerald_reached and not failing:
		clock_ticks += 1
	var inp := input_source.poll() if input_source != null else InputState.new()
	var dt := speed_factor

	_step_intro(dt)
	_step_scanner(dt)
	var road_changes := roads.step(dt)
	for rc in road_changes:
		road_state_changed.emit(int(rc["track"]), String(rc["state"]))

	var runner_events := runner.step(inp, dt, running, roads.bottom_solid, roads.top_present)
	_handle_runner_events(runner_events)

	var obj_events := objects.step(dt, running, runner.hitbox(), runner.hurt_timer <= 0.0)
	_handle_object_events(obj_events)

	_step_fail_sequence()
	_step_win_sequence()


func _step_intro(dt: float) -> void:
	if intro_remaining > 0.0:
		intro_remaining = maxf(0.0, intro_remaining - dt)
		if intro_remaining <= 0.0:
			running = true


func _step_scanner(dt: float) -> void:
	if not _scanner_active:
		return
	var step_dist := SpecialStageConstants.SCANNER_STEP_PER_TICK * dt
	course_distance += step_dist
	while _next_marker_idx < _markers.size():
		var marker: Dictionary = _markers[_next_marker_idx]
		var trigger_dist := float(marker.get("first_overlap_distance", 0.0))
		if course_distance < trigger_dist:
			break
		_next_marker_idx += 1
		var overshoot_ticks := (course_distance - trigger_dist) / SpecialStageConstants.SCANNER_STEP_PER_TICK
		_trigger_marker(marker, overshoot_ticks)
		if not _scanner_active:
			break


func _trigger_marker(marker: Dictionary, overshoot_ticks: float) -> void:
	var m_type := String(marker.get("type", ""))
	var rule := SpecialStageData.get_marker_rule(m_type)
	if rule.is_empty():
		return
	var category := String(rule.get("category", ""))
	if category == "rings" or category == "bombs":
		objects.trigger_marker_spawns(rule, overshoot_ticks)
	elif category == "ring_goal":
		ring_goal = int(rule.get("goal", ring_goal))
		var anim := int(rule.get("notice_anim", 0))
		roads.show_ring_goal_notice(anim)
		ring_goal_changed.emit(ring_goal, anim)
	elif category == "ring_check":
		_resolve_ring_check()
	elif category == "road":
		_trigger_road_action(String(rule.get("action", "")))
	elif category == "finish":
		_trigger_emerald_finish()


func _resolve_ring_check() -> void:
	var passed := rings >= ring_goal
	roads.show_ring_check_notice(passed)
	ring_check_resolved.emit(passed, rings, ring_goal)
	if passed:
		sound_requested.emit("ring_check_pass")
	else:
		sound_requested.emit("ring_check_fail")
		_scanner_active = false
		_start_fail("fail_rings")


func _trigger_road_action(action: String) -> void:
	if action == "top_road_appear":
		if roads.trigger_top_appear():
			sound_requested.emit("road_appear")
			road_state_changed.emit(SpecialStageConstants.TRACK_TOP, "appearing")
	elif action == "bottom_road_destroy":
		if roads.trigger_bottom_destroy():
			sound_requested.emit("road_disappear")
			road_state_changed.emit(SpecialStageConstants.TRACK_BOTTOM, "warning")
	elif action == "bottom_road_reappear":
		if roads.trigger_bottom_reappear():
			sound_requested.emit("road_appear")
			road_state_changed.emit(SpecialStageConstants.TRACK_BOTTOM, "appearing")
	elif action == "top_road_destroy":
		if roads.trigger_top_destroy():
			road_state_changed.emit(SpecialStageConstants.TRACK_TOP, "warning")


func _trigger_emerald_finish() -> void:
	if emerald_reached:
		return
	emerald_reached = true
	_scanner_active = false
	objects.spawn_emerald(emerald_color)
	emerald_spawned.emit(emerald_color)


func _handle_runner_events(events: Dictionary) -> void:
	if bool(events["jumped"]):
		sound_requested.emit("jump")
	if bool(events["switched_track"]):
		sound_requested.emit("track_switch")
	if bool(events["fell_out"]):
		sound_requested.emit("fall_void")
		_scanner_active = false
		_start_fail("fail_fall")


func _handle_object_events(events: Dictionary) -> void:
	var collected: Array = events["collected_rings"]
	for r_var in collected:
		var r: Dictionary = r_var
		rings += 1
		sound_requested.emit("ring")
		ring_collected.emit(float(r["x"]), float(r["y"]), int(r["track"]), rings)

	var hit_bombs: Array = events["hit_bombs"]
	if not hit_bombs.is_empty():
		var b: Dictionary = hit_bombs[0]
		var lost := mini(rings, SpecialStageConstants.MAX_RINGS_LOST_PER_HIT)
		rings -= lost
		runner.apply_hit()
		sound_requested.emit("bomb_hit")
		if lost > 0:
			sound_requested.emit("lose_rings")
			objects.spawn_ring_loss(runner.x, runner.y, runner.track, lost)
		var explosions: Array[Vector2] = []
		for _i in SpecialStageConstants.EXPLOSION_COUNT:
			var jx := float(_rng.randi_range(0, SpecialStageConstants.EXPLOSION_JITTER_RANGE - 1) - SpecialStageConstants.EXPLOSION_JITTER_BIAS)
			var jy := float(_rng.randi_range(0, SpecialStageConstants.EXPLOSION_JITTER_RANGE - 1) - SpecialStageConstants.EXPLOSION_JITTER_BIAS)
			explosions.append(Vector2(runner.x + jx, runner.y + SpecialStageConstants.EXPLOSION_OFFSET_Y + jy))
		bomb_hit.emit(float(b["x"]), float(b["y"]), int(b["track"]), lost, explosions)


func _start_fail(reason: String) -> void:
	if failing or emerald_reached:
		return
	failing = true
	fail_reason = reason
	fail_ticks = 0


func _step_fail_sequence() -> void:
	if not failing:
		return
	fail_ticks += 1
	if fail_ticks == SpecialStageConstants.FAIL_FADE_TICKS:
		sound_requested.emit("fail_fade")
	if fail_ticks >= SpecialStageConstants.FAIL_EXIT_TICKS:
		finished = true
		outcome = fail_reason
		stage_finished.emit(outcome, rings, false)


func _step_win_sequence() -> void:
	if not emerald_reached:
		return
	end_ticks += 1
	if end_ticks == SpecialStageConstants.EMERALD_SOUND_TICKS:
		sound_requested.emit("emerald_spawn")
	if end_ticks == SpecialStageConstants.WIN_FADE_TICKS:
		sound_requested.emit("win_fade")
	if end_ticks > SpecialStageConstants.WIN_FADE_TICKS and win_fade_alpha > 0:
		win_fade_alpha = maxi(0, win_fade_alpha - SpecialStageConstants.WIN_FADE_STEP)
		if win_fade_alpha == 0:
			ring_bonus = rings * SpecialStageConstants.RING_BONUS_MULT
			perfect_bonus = SpecialStageConstants.PERFECT_BONUS if is_perfect() else 0
	if end_ticks == SpecialStageConstants.WIN_CLEAR_JINGLE_TICKS:
		sound_requested.emit("stage_clear")
		finished = true
		outcome = "win"
		stage_finished.emit(outcome, rings, is_perfect())
