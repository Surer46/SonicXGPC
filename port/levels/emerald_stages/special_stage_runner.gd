class_name SpecialStageRunner
extends RefCounted
## Simulación del personaje en la pista de fase especial (#399-#456).
## No lee teclado ni dibuja nada; solo actualiza su estado con dt continuo.

var x: float = SpecialStageConstants.PLAYER_START_X
var y: float = SpecialStageConstants.BOTTOM_GROUND_Y
var vx: float = 0.0
var vy: float = 0.0
var track: int = SpecialStageConstants.TRACK_BOTTOM
var grounded: bool = true
var flip_angle: float = SpecialStageConstants.FLIP_ANGLE_BOTTOM

var double_tap_right: float = 0.0
var double_tap_left: float = 0.0
var switch_shadow_timer: float = 0.0

var hurt_timer: float = 0.0
var hurt_spin_angle: float = 0.0
var was_hit: bool = false
var fell_out: bool = false

var _prev_left: bool = false
var _prev_right: bool = false
var _prev_up: bool = false
var _prev_down: bool = false


func reset() -> void:
	x = SpecialStageConstants.PLAYER_START_X
	y = SpecialStageConstants.BOTTOM_GROUND_Y
	vx = 0.0
	vy = 0.0
	track = SpecialStageConstants.TRACK_BOTTOM
	grounded = true
	flip_angle = SpecialStageConstants.FLIP_ANGLE_BOTTOM
	double_tap_right = 0.0
	double_tap_left = 0.0
	switch_shadow_timer = 0.0
	hurt_timer = 0.0
	hurt_spin_angle = 0.0
	was_hit = false
	fell_out = false
	_prev_left = false
	_prev_right = false
	_prev_up = false
	_prev_down = false


func hitbox() -> Rect2:
	var half_w := SpecialStageConstants.PLAYER_HITBOX_HALF_W
	var top_h := SpecialStageConstants.PLAYER_HITBOX_TOP
	var bot_h := SpecialStageConstants.PLAYER_HITBOX_BOTTOM
	return Rect2(x - half_w, y - top_h, half_w * 2.0, top_h + bot_h)


func apply_hit() -> void:
	hurt_timer = SpecialStageConstants.HURT_TICKS
	grounded = false
	vy = SpecialStageConstants.HURT_BOUNCE_VY
	was_hit = true


func step(
	inp: InputState,
	dt: float,
	running: bool,
	bottom_road_solid: bool,
	top_road_solid: bool
) -> Dictionary:
	var left_pressed := inp.left and not _prev_left
	var right_pressed := inp.right and not _prev_right
	var up_pressed := inp.up and not _prev_up
	var down_pressed := inp.down and not _prev_down
	_prev_left = inp.left
	_prev_right = inp.right
	_prev_up = inp.up
	_prev_down = inp.down

	var events := {"jumped": false, "switched_track": false, "fell_out": false}
	_step_hurt(dt)
	_step_double_tap(left_pressed, right_pressed, dt, running)
	_step_lateral(inp, dt, running)
	_step_vertical(inp, up_pressed, down_pressed, dt, running, bottom_road_solid, top_road_solid, events)
	_step_flip_and_fall(dt, events)
	return events


func _step_hurt(dt: float) -> void:
	if hurt_timer > 0.0:
		hurt_timer = maxf(0.0, hurt_timer - dt)
		if hurt_spin_angle < SpecialStageConstants.HURT_SPIN_MAX:
			hurt_spin_angle = minf(
				SpecialStageConstants.HURT_SPIN_MAX,
				hurt_spin_angle + SpecialStageConstants.HURT_SPIN_STEP * dt
			)
	else:
		hurt_spin_angle = 0.0


func _step_double_tap(left_pressed: bool, right_pressed: bool, dt: float, running: bool) -> void:
	var max_ready := SpecialStageConstants.DOUBLE_TAP_WINDOW - SpecialStageConstants.DOUBLE_TAP_MIN_GAP
	if running and grounded:
		if right_pressed:
			if double_tap_right == 0.0:
				double_tap_right = SpecialStageConstants.DOUBLE_TAP_WINDOW
			elif double_tap_right > 0.0 and double_tap_right < max_ready:
				double_tap_right = 0.0
				vx = SpecialStageConstants.DOUBLE_TAP_DASH_VX
			if double_tap_left > 0.0 and double_tap_left < max_ready:
				double_tap_left = 0.0
		if left_pressed:
			if double_tap_left == 0.0:
				double_tap_left = SpecialStageConstants.DOUBLE_TAP_WINDOW
			elif double_tap_left > 0.0 and double_tap_left < max_ready:
				double_tap_left = 0.0
				vx = -SpecialStageConstants.DOUBLE_TAP_DASH_VX
			if double_tap_right > 0.0 and double_tap_right < max_ready:
				double_tap_right = 0.0
	if double_tap_left > 0.0:
		double_tap_left = maxf(0.0, double_tap_left - dt)
	if double_tap_right > 0.0:
		double_tap_right = maxf(0.0, double_tap_right - dt)


func _step_lateral(inp: InputState, dt: float, running: bool) -> void:
	var vx_before := vx
	if running:
		if inp.right and vx < SpecialStageConstants.PLAYER_MAX_VX and x < SpecialStageConstants.PLAYER_MAX_X:
			vx = minf(SpecialStageConstants.PLAYER_MAX_VX, vx + SpecialStageConstants.PLAYER_ACCEL * dt)
		if inp.left and vx > -SpecialStageConstants.PLAYER_MAX_VX and x > SpecialStageConstants.PLAYER_MIN_X:
			vx = maxf(-SpecialStageConstants.PLAYER_MAX_VX, vx - SpecialStageConstants.PLAYER_ACCEL * dt)

	var decel := (
		SpecialStageConstants.PLAYER_GROUND_DECEL
		if grounded
		else SpecialStageConstants.PLAYER_AIR_DECEL
	)
	if not inp.right and vx > 0.0:
		vx = maxf(0.0, vx - decel * dt)
	if not inp.left and vx < 0.0:
		vx = minf(0.0, vx + decel * dt)
	if not inp.left and not inp.right and absf(vx) < SpecialStageConstants.PLAYER_STOP_VX:
		vx = 0.0

	if x >= SpecialStageConstants.PLAYER_MAX_X and vx > 0.0:
		vx = 0.0
	if x <= SpecialStageConstants.PLAYER_MIN_X and vx < 0.0:
		vx = 0.0

	x = clampf(
		x + (vx_before + vx) * 0.5 * dt,
		SpecialStageConstants.PLAYER_MIN_X,
		SpecialStageConstants.PLAYER_MAX_X
	)


func _step_vertical(
	inp: InputState,
	up_pressed: bool,
	down_pressed: bool,
	dt: float,
	running: bool,
	bottom_road_solid: bool,
	top_road_solid: bool,
	events: Dictionary
) -> void:
	if running and grounded:
		if track == SpecialStageConstants.TRACK_BOTTOM and not bottom_road_solid:
			grounded = false
		elif track == SpecialStageConstants.TRACK_TOP and not top_road_solid:
			grounded = false

	if running and grounded and inp.jump_pressed:
		grounded = false
		vy = -SpecialStageConstants.JUMP_FORCE
		events["jumped"] = true
	elif running and grounded and top_road_solid:
		if track == SpecialStageConstants.TRACK_BOTTOM and up_pressed:
			track = SpecialStageConstants.TRACK_TOP
			grounded = false
			switch_shadow_timer = SpecialStageConstants.SWITCH_SHADOW_TICKS
			events["switched_track"] = true
		elif track == SpecialStageConstants.TRACK_TOP and down_pressed:
			track = SpecialStageConstants.TRACK_BOTTOM
			grounded = false
			switch_shadow_timer = SpecialStageConstants.SWITCH_SHADOW_TICKS
			events["switched_track"] = true

	if grounded:
		vy = 0.0
		return

	var vy_before := vy
	if vy < SpecialStageConstants.MAX_FALL_VY:
		var grav := (
			SpecialStageConstants.GRAVITY_HOLD
			if inp.jump_held
			else SpecialStageConstants.GRAVITY_RELEASE
		)
		vy = minf(SpecialStageConstants.MAX_FALL_VY, vy + grav * dt)

	var dy := (vy_before + vy) * 0.5 * dt
	if track == SpecialStageConstants.TRACK_TOP:
		y -= dy
		if top_road_solid and vy > 0.0 and y <= SpecialStageConstants.TOP_GROUND_Y:
			y = SpecialStageConstants.TOP_GROUND_Y
			grounded = true
			vy = 0.0
	else:
		y += dy
		if bottom_road_solid and vy > 0.0 and y >= SpecialStageConstants.BOTTOM_GROUND_Y:
			y = SpecialStageConstants.BOTTOM_GROUND_Y
			grounded = true
			vy = 0.0


func _step_flip_and_fall(dt: float, events: Dictionary) -> void:
	if switch_shadow_timer > 0.0:
		switch_shadow_timer = maxf(0.0, switch_shadow_timer - dt)
	flip_angle = (
		SpecialStageConstants.FLIP_ANGLE_TOP
		if track == SpecialStageConstants.TRACK_TOP
		else SpecialStageConstants.FLIP_ANGLE_BOTTOM
	)
	if not fell_out and (
		y > SpecialStageConstants.FALL_OUT_BOTTOM_Y
		or y < SpecialStageConstants.FALL_OUT_TOP_Y
	):
		fell_out = true
		events["fell_out"] = true
