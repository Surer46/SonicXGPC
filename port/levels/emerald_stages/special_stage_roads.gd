class_name SpecialStageRoads
extends RefCounted
## Estado de las pistas (aparición, aviso y desaparición) y de los avisos/fundidos
## de texto (#26-#32, #39-#42, #50-#57, #78-#82, #555-#571).
## Los temporizadores de desaparición de pista van en tiempo de recorrido (dt);
## los avisos de texto y fundidos van en tiempo real (1 tick por tick).

var bottom_solid: bool = true
var bottom_destroying: bool = false
var bottom_destroy_timer: float = 0.0
var bottom_fade: float = 0.0

var top_present: bool = false
var top_destroying: bool = false
var top_destroy_timer: float = 0.0
var top_fade: float = SpecialStageConstants.ROAD_FADE_MAX

var start_fade_ticks: int = 0
var start_fade_alpha: int = 0

var ring_goal_notice_active: bool = false
var ring_goal_notice_anim: int = 0
var ring_goal_notice_ticks: int = 0
var ring_goal_notice_alpha: int = 0

var ring_check_notice_active: bool = false
var ring_check_notice_passed: bool = true
var ring_check_notice_ticks: int = 0
var ring_check_notice_alpha: int = 0

var top_appear_notice_active: bool = false
var top_appear_notice_ticks: int = 0
var top_appear_notice_alpha: int = 0


func reset(top_road_initial: bool) -> void:
	bottom_solid = true
	bottom_destroying = false
	bottom_destroy_timer = 0.0
	bottom_fade = 0.0

	top_present = top_road_initial
	top_destroying = false
	top_destroy_timer = 0.0
	top_fade = 0.0 if top_road_initial else SpecialStageConstants.ROAD_FADE_MAX

	start_fade_ticks = 0
	start_fade_alpha = 0
	ring_goal_notice_active = false
	ring_goal_notice_anim = 0
	ring_goal_notice_ticks = 0
	ring_goal_notice_alpha = 0
	ring_check_notice_active = false
	ring_check_notice_passed = true
	ring_check_notice_ticks = 0
	ring_check_notice_alpha = 0
	top_appear_notice_active = false
	top_appear_notice_ticks = 0
	top_appear_notice_alpha = 0


func trigger_top_appear() -> bool:
	top_present = true
	top_destroying = false
	top_destroy_timer = 0.0
	top_appear_notice_active = true
	top_appear_notice_ticks = 0
	top_appear_notice_alpha = 0
	return true


func trigger_bottom_destroy() -> bool:
	if bottom_destroying:
		return false
	bottom_destroying = true
	bottom_destroy_timer = 0.0
	return true


func trigger_bottom_reappear() -> bool:
	if not bottom_destroying:
		return false
	bottom_destroying = false
	bottom_destroy_timer = 0.0
	return true


func trigger_top_destroy() -> bool:
	if top_destroying:
		return false
	top_destroying = true
	top_destroy_timer = 0.0
	return true


func show_ring_goal_notice(anim_index: int) -> void:
	ring_goal_notice_active = true
	ring_goal_notice_anim = anim_index
	ring_goal_notice_ticks = 0
	ring_goal_notice_alpha = 0


func show_ring_check_notice(passed: bool) -> void:
	ring_check_notice_active = true
	ring_check_notice_passed = passed
	ring_check_notice_ticks = 0
	ring_check_notice_alpha = 0


func step(dt: float) -> Array[Dictionary]:
	var changes: Array[Dictionary] = []
	_step_bottom_road(dt, changes)
	_step_top_road(dt, changes)
	_step_notices_realtime()
	return changes


func _step_bottom_road(dt: float, changes: Array[Dictionary]) -> void:
	if bottom_destroying:
		bottom_destroy_timer += dt
		if bottom_destroy_timer > SpecialStageConstants.ROAD_DESTROY_WARNING_TICKS and bottom_fade < SpecialStageConstants.ROAD_FADE_MAX:
			bottom_fade = minf(
				SpecialStageConstants.ROAD_FADE_MAX,
				bottom_fade + SpecialStageConstants.ROAD_FADE_STEP * dt
			)
		if bottom_solid and bottom_fade >= SpecialStageConstants.ROAD_FADE_MAX:
			bottom_solid = false
			changes.append({"track": SpecialStageConstants.TRACK_BOTTOM, "state": "absent"})
	else:
		if bottom_fade > 0.0:
			bottom_fade = maxf(0.0, bottom_fade - SpecialStageConstants.ROAD_FADE_STEP * dt)
		if not bottom_solid and bottom_fade <= 0.0:
			bottom_solid = true
			changes.append({"track": SpecialStageConstants.TRACK_BOTTOM, "state": "present"})


func _step_top_road(dt: float, changes: Array[Dictionary]) -> void:
	if top_destroying:
		top_destroy_timer += dt
		if top_destroy_timer > SpecialStageConstants.ROAD_DESTROY_WARNING_TICKS and top_fade < SpecialStageConstants.ROAD_FADE_MAX:
			top_fade = minf(
				SpecialStageConstants.ROAD_FADE_MAX,
				top_fade + SpecialStageConstants.ROAD_FADE_STEP * dt
			)
		if top_present and top_fade >= SpecialStageConstants.ROAD_FADE_MAX:
			top_present = false
			top_destroying = false
			changes.append({"track": SpecialStageConstants.TRACK_TOP, "state": "absent"})
		return
	if top_present and top_fade > 0.0:
		top_fade = maxf(0.0, top_fade - SpecialStageConstants.ROAD_FADE_STEP * dt)
	elif not top_present and top_fade < SpecialStageConstants.ROAD_FADE_MAX:
		top_fade = minf(
			SpecialStageConstants.ROAD_FADE_MAX,
			top_fade + SpecialStageConstants.ROAD_FADE_STEP * dt
		)


func _step_notices_realtime() -> void:
	if start_fade_ticks < SpecialStageConstants.START_FADE_TOTAL_TICKS:
		start_fade_ticks += 1
		if start_fade_ticks > SpecialStageConstants.START_FADE_DELAY_TICKS and start_fade_alpha < SpecialStageConstants.NOTICE_FADE_MAX:
			start_fade_alpha = mini(
				SpecialStageConstants.NOTICE_FADE_MAX,
				start_fade_alpha + SpecialStageConstants.NOTICE_FADE_STEP
			)

	if ring_goal_notice_active:
		ring_goal_notice_ticks += 1
		if ring_goal_notice_ticks < SpecialStageConstants.NOTICE_RING_GOAL_TICKS:
			ring_goal_notice_alpha = mini(
				SpecialStageConstants.NOTICE_FADE_MAX,
				ring_goal_notice_alpha + SpecialStageConstants.NOTICE_FADE_STEP
			)
		else:
			ring_goal_notice_alpha = maxi(0, ring_goal_notice_alpha - SpecialStageConstants.NOTICE_FADE_STEP)
			if ring_goal_notice_alpha == 0:
				ring_goal_notice_active = false
				ring_goal_notice_ticks = 0

	if ring_check_notice_active:
		if ring_check_notice_ticks < SpecialStageConstants.NOTICE_RING_CHECK_TICKS:
			ring_check_notice_ticks += 1
			ring_check_notice_alpha = mini(
				SpecialStageConstants.NOTICE_FADE_MAX,
				ring_check_notice_alpha + SpecialStageConstants.NOTICE_FADE_STEP
			)
		else:
			ring_check_notice_alpha = maxi(0, ring_check_notice_alpha - SpecialStageConstants.NOTICE_FADE_STEP)
			if ring_check_notice_alpha <= SpecialStageConstants.NOTICE_FADE_STEP:
				ring_check_notice_alpha = 0
				ring_check_notice_ticks = 0
				ring_check_notice_active = false

	if top_appear_notice_active:
		top_appear_notice_ticks += 1
		if top_appear_notice_ticks > SpecialStageConstants.NOTICE_TOP_APPEAR_DELAY and top_appear_notice_ticks < SpecialStageConstants.NOTICE_TOP_APPEAR_TICKS:
			top_appear_notice_alpha = mini(
				SpecialStageConstants.NOTICE_FADE_MAX,
				top_appear_notice_alpha + SpecialStageConstants.NOTICE_FADE_STEP
			)
		elif top_appear_notice_ticks >= SpecialStageConstants.NOTICE_TOP_APPEAR_TICKS:
			top_appear_notice_alpha = maxi(0, top_appear_notice_alpha - SpecialStageConstants.NOTICE_FADE_STEP)
			if top_appear_notice_alpha == 0:
				top_appear_notice_active = false
				top_appear_notice_ticks = 0
