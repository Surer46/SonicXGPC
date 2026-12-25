class_name SpecialStageObjects
extends RefCounted
## Simulación de objetos que se acercan por la pista: anillos, bombas,
## anillos dispersos al recibir daño y la esmeralda final (#88, #103-#372, #469-#479).

const _LANE_MAP := {
	"center": SpecialStageConstants.LANE_CENTER,
	"right": SpecialStageConstants.LANE_RIGHT,
	"left": SpecialStageConstants.LANE_LEFT,
}

const _ROW_LANE_MAP := {
	"far_left": SpecialStageConstants.ROW_LANE_FAR_LEFT,
	"mid_left": SpecialStageConstants.ROW_LANE_MID_LEFT,
	"center": SpecialStageConstants.ROW_LANE_CENTER,
	"mid_right": SpecialStageConstants.ROW_LANE_MID_RIGHT,
	"far_right": SpecialStageConstants.ROW_LANE_FAR_RIGHT,
}

var rings: Array[Dictionary] = []
var bombs: Array[Dictionary] = []
var scattered_rings: Array[Dictionary] = []
var emerald: Dictionary = {}

var _spawners: Array[Dictionary] = []
var _timer_guards: Dictionary = {}
var _next_id: int = 1


func reset() -> void:
	rings.clear()
	bombs.clear()
	scattered_rings.clear()
	emerald = {
		"active": false,
		"color": "",
		"depth": SpecialStageConstants.INITIAL_DEPTH,
		"y": SpecialStageConstants.EMERALD_START_Y,
		"scale": 0.0,
	}
	_spawners.clear()
	_timer_guards.clear()
	_next_id = 1


func trigger_marker_spawns(rule: Dictionary, initial_elapsed: float) -> void:
	var timer_var: Variant = rule.get("timer_var", null)
	var initial_timer := float(rule.get("initial_timer", 0))
	if typeof(timer_var) == TYPE_STRING and timer_var != "":
		if float(_timer_guards.get(timer_var, 0.0)) > 0.0:
			return
		_timer_guards[timer_var] = maxf(0.0, initial_timer - initial_elapsed)
	var raw_spawns: Array = rule.get("spawns", [])
	var pending: Array[Dictionary] = []
	for sp_var in raw_spawns:
		pending.append((sp_var as Dictionary).duplicate())
	var spawner := {
		"elapsed": initial_elapsed,
		"pending": pending,
	}
	_fire_due_spawns(spawner)
	if not (spawner["pending"] as Array).is_empty():
		_spawners.append(spawner)


func spawn_emerald(color: String) -> void:
	emerald = {
		"active": true,
		"color": color,
		"depth": SpecialStageConstants.INITIAL_DEPTH,
		"y": SpecialStageConstants.EMERALD_START_Y,
		"scale": (SpecialStageConstants.INITIAL_DEPTH / SpecialStageConstants.EMERALD_SCALE_DIV) * SpecialStageConstants.EMERALD_SCALE_MULT,
	}


func spawn_ring_loss(origin_x: float, origin_y: float, track: int, count: int) -> void:
	var remaining := mini(count, SpecialStageConstants.MAX_SCATTER_RINGS)
	if remaining <= 0:
		return
	var speed := SpecialStageConstants.SCATTER_INIT_SPEED
	var track_offset := float(track) * SpecialStageConstants.SCATTER_TOP_ANGLE_OFFSET_DEG
	while remaining > 0:
		var batch := mini(SpecialStageConstants.SCATTER_RING_BATCH, remaining)
		remaining -= batch
		var flip := 0
		var angle_deg := SpecialStageConstants.SCATTER_BASE_ANGLE_DEG + track_offset
		for _i in batch:
			var rad := deg_to_rad(angle_deg)
			var vx := -sin(rad) * speed if flip == 0 else sin(rad) * speed
			var vy := -cos(rad) * speed
			scattered_rings.append({
				"x": origin_x,
				"y": origin_y,
				"vx": vx,
				"vy": vy,
				"track": track,
				"scale": 1.0,
				"age": 0.0,
			})
			if flip == 1:
				angle_deg += SpecialStageConstants.SCATTER_ANGLE_STEP_DEG
			flip = 1 - flip
		speed -= SpecialStageConstants.SCATTER_STEP_DEC


func step(dt: float, running: bool, player_box: Rect2, can_hit_bomb: bool) -> Dictionary:
	_step_timer_guards(dt)
	_step_spawners(dt)
	var growth := pow(1.0 + SpecialStageConstants.APPROACH_RATE, dt)
	var collected := _step_rings(growth, running, player_box)
	var hit_bombs := _step_bombs(growth, running, player_box, can_hit_bomb)
	_step_scattered_rings(dt)
	_step_emerald(dt, growth, running)
	return {
		"collected_rings": collected,
		"hit_bombs": hit_bombs,
	}


func _step_timer_guards(dt: float) -> void:
	for k in _timer_guards.keys():
		var left := maxf(0.0, float(_timer_guards[k]) - dt)
		if left <= 0.0:
			_timer_guards.erase(k)
		else:
			_timer_guards[k] = left


func _step_spawners(dt: float) -> void:
	var i := _spawners.size() - 1
	while i >= 0:
		var sp: Dictionary = _spawners[i]
		sp["elapsed"] = float(sp["elapsed"]) + dt
		_fire_due_spawns(sp)
		if (sp["pending"] as Array).is_empty():
			_spawners.remove_at(i)
		i -= 1


func _fire_due_spawns(spawner: Dictionary) -> void:
	var elapsed := float(spawner["elapsed"])
	var pending: Array = spawner["pending"]
	var keep: Array[Dictionary] = []
	for entry_var in pending:
		var entry: Dictionary = entry_var
		var target_tick := float(entry.get("tick", 0))
		if elapsed >= target_tick:
			var overshoot := elapsed - target_tick
			var init_depth := SpecialStageConstants.INITIAL_DEPTH * pow(
				1.0 + SpecialStageConstants.APPROACH_RATE,
				overshoot
			)
			_create_object(entry, init_depth)
		else:
			keep.append(entry)
	spawner["pending"] = keep


func _create_object(entry: Dictionary, init_depth: float) -> void:
	var kind := String(entry.get("kind", ""))
	var track_str := String(entry.get("track", "bottom"))
	var track := (
		SpecialStageConstants.TRACK_TOP
		if track_str == "top"
		else SpecialStageConstants.TRACK_BOTTOM
	)
	var lane_str := String(entry.get("lane", "center"))
	var obj_id := _next_id
	_next_id += 1
	if kind == "ring":
		var lane := int(_LANE_MAP.get(lane_str, SpecialStageConstants.LANE_CENTER))
		var ring := {"id": obj_id, "lane": lane, "track": track, "depth": init_depth, "x": 0.0, "y": 0.0, "scale": 0.0}
		_project_ring(ring)
		rings.append(ring)
		return
	var obj_name := String(entry.get("object", ""))
	var is_row := obj_name != "Active 3"
	var lane := (
		int(_ROW_LANE_MAP.get(lane_str, SpecialStageConstants.ROW_LANE_CENTER))
		if is_row
		else int(_LANE_MAP.get(lane_str, SpecialStageConstants.LANE_CENTER))
	)
	var bomb := {
		"id": obj_id,
		"is_row": is_row,
		"lane": lane,
		"track": track,
		"depth": init_depth,
		"x": 0.0,
		"y": 0.0,
		"scale": 0.0,
	}
	_project_bomb(bomb)
	bombs.append(bomb)


func _step_rings(growth: float, running: bool, player_box: Rect2) -> Array[Dictionary]:
	var collected: Array[Dictionary] = []
	var keep: Array[Dictionary] = []
	for ring in rings:
		if running:
			ring["depth"] = float(ring["depth"]) * growth
		_project_ring(ring)
		if _ring_in_contact_window(ring) and _ring_hitbox(ring).intersects(player_box):
			collected.append(ring)
			continue
		if _is_ring_offscreen(ring):
			continue
		keep.append(ring)
	rings = keep
	return collected


func _step_bombs(
	growth: float,
	running: bool,
	player_box: Rect2,
	can_hit_bomb: bool
) -> Array[Dictionary]:
	var hit: Array[Dictionary] = []
	var keep: Array[Dictionary] = []
	for bomb in bombs:
		if running:
			bomb["depth"] = float(bomb["depth"]) * growth
		_project_bomb(bomb)
		if can_hit_bomb and hit.is_empty() and _bomb_in_contact_window(bomb) and _bomb_hitbox(bomb).intersects(player_box):
			hit.append(bomb)
			continue
		if _is_bomb_offscreen(bomb):
			continue
		keep.append(bomb)
	bombs = keep
	return hit


func _step_scattered_rings(dt: float) -> void:
	var scale_growth := pow(SpecialStageConstants.SCATTER_SCALE_GROWTH, dt)
	var keep: Array[Dictionary] = []
	for sr in scattered_rings:
		var grav := (
			-SpecialStageConstants.SCATTER_GRAVITY
			if int(sr["track"]) == SpecialStageConstants.TRACK_TOP
			else SpecialStageConstants.SCATTER_GRAVITY
		)
		var vy_before := float(sr["vy"])
		var vy_after := vy_before + grav * dt
		sr["x"] = float(sr["x"]) + float(sr["vx"]) * dt
		sr["y"] = float(sr["y"]) + (vy_before + vy_after) * 0.5 * dt
		sr["vy"] = vy_after
		sr["age"] = float(sr["age"]) + dt
		sr["scale"] = float(sr["scale"]) * scale_growth
		if float(sr["age"]) >= SpecialStageConstants.SCATTER_MAX_AGE or float(sr["scale"]) > SpecialStageConstants.SCATTER_MAX_SCALE:
			continue
		keep.append(sr)
	scattered_rings = keep


func _step_emerald(dt: float, growth: float, running: bool) -> void:
	if not bool(emerald.get("active", false)):
		return
	var depth := float(emerald["depth"])
	if running and depth < SpecialStageConstants.EMERALD_MAX_DEPTH:
		depth = minf(SpecialStageConstants.EMERALD_MAX_DEPTH, depth * growth)
		emerald["depth"] = depth
		emerald["y"] = float(emerald["y"]) - SpecialStageConstants.EMERALD_RISE_PER_TICK * dt
		emerald["scale"] = (depth / SpecialStageConstants.EMERALD_SCALE_DIV) * SpecialStageConstants.EMERALD_SCALE_MULT


func _project_ring(ring: Dictionary) -> void:
	var depth := float(ring["depth"])
	var lane := int(ring["lane"])
	var track := int(ring["track"])
	var cos_val := 1.0 if lane == SpecialStageConstants.LANE_CENTER else SpecialStageConstants.OBJ_SIDE_COS
	var y_off := cos_val * (depth / SpecialStageConstants.OBJ_DEPTH_Y_DIV)
	ring["y"] = (
		SpecialStageConstants.RING_BASE_Y_TOP - y_off
		if track == SpecialStageConstants.TRACK_TOP
		else SpecialStageConstants.RING_BASE_Y_BOTTOM + y_off
	)
	if lane == SpecialStageConstants.LANE_CENTER:
		ring["x"] = SpecialStageConstants.OBJ_CENTER_X
		ring["scale"] = depth / SpecialStageConstants.RING_SCALE_DIV
	elif lane == SpecialStageConstants.LANE_RIGHT:
		ring["x"] = SpecialStageConstants.OBJ_RIGHT_X0 + depth * SpecialStageConstants.OBJ_SIDE_X_FACTOR
		ring["scale"] = (depth / SpecialStageConstants.RING_SCALE_DIV) * SpecialStageConstants.RING_SIDE_SCALE_MULT
	else:
		ring["x"] = SpecialStageConstants.OBJ_LEFT_X0 - depth * SpecialStageConstants.OBJ_SIDE_X_FACTOR
		ring["scale"] = (depth / SpecialStageConstants.RING_SCALE_DIV) * SpecialStageConstants.RING_SIDE_SCALE_MULT


func _project_bomb(bomb: Dictionary) -> void:
	var depth := float(bomb["depth"])
	var lane := int(bomb["lane"])
	var track := int(bomb["track"])
	if bool(bomb["is_row"]):
		var y_off := depth / SpecialStageConstants.OBJ_DEPTH_Y_DIV
		bomb["y"] = (
			SpecialStageConstants.BOMB_BASE_Y_TOP - y_off
			if track == SpecialStageConstants.TRACK_TOP
			else SpecialStageConstants.BOMB_BASE_Y_BOTTOM + y_off
		)
		var sc := (depth / SpecialStageConstants.BOMB_CENTER_SCALE_DIV) * SpecialStageConstants.BOMB_CENTER_SCALE_MULT
		bomb["scale"] = sc
		bomb["x"] = SpecialStageConstants.OBJ_CENTER_X + float(SpecialStageConstants.BOMB_ROW_CENTER_OFFSETS[lane]) * sc
		return
	var cos_val := 1.0 if lane == SpecialStageConstants.LANE_CENTER else SpecialStageConstants.OBJ_SIDE_COS
	bomb["y"] = SpecialStageConstants.BOMB_BASE_Y_BOTTOM + cos_val * (depth / SpecialStageConstants.OBJ_DEPTH_Y_DIV)
	if lane == SpecialStageConstants.LANE_CENTER:
		bomb["x"] = SpecialStageConstants.OBJ_CENTER_X
		bomb["scale"] = (depth / SpecialStageConstants.BOMB_CENTER_SCALE_DIV) * SpecialStageConstants.BOMB_CENTER_SCALE_MULT
	elif lane == SpecialStageConstants.LANE_RIGHT:
		bomb["x"] = SpecialStageConstants.OBJ_RIGHT_X0 + depth * SpecialStageConstants.OBJ_SIDE_X_FACTOR
		bomb["scale"] = (depth / SpecialStageConstants.BOMB_SIDE_SCALE_DIV) * SpecialStageConstants.BOMB_SIDE_SCALE_MULT
	else:
		bomb["x"] = SpecialStageConstants.OBJ_LEFT_X0 - depth * SpecialStageConstants.OBJ_SIDE_X_FACTOR
		bomb["scale"] = (depth / SpecialStageConstants.BOMB_SIDE_SCALE_DIV) * SpecialStageConstants.BOMB_SIDE_SCALE_MULT


func _ring_in_contact_window(ring: Dictionary) -> bool:
	var depth := float(ring["depth"])
	if int(ring["lane"]) == SpecialStageConstants.LANE_CENTER:
		return depth > SpecialStageConstants.RING_CENTER_MIN_DEPTH and depth < SpecialStageConstants.RING_CENTER_MAX_DEPTH
	return depth > SpecialStageConstants.RING_SIDE_MIN_DEPTH and depth < SpecialStageConstants.RING_SIDE_MAX_DEPTH


func _bomb_in_contact_window(bomb: Dictionary) -> bool:
	var depth := float(bomb["depth"])
	if bool(bomb["is_row"]):
		return depth > SpecialStageConstants.BOMB_ROW_MIN_DEPTH and depth < SpecialStageConstants.BOMB_ROW_MAX_DEPTH
	if int(bomb["lane"]) == SpecialStageConstants.LANE_CENTER:
		return depth > SpecialStageConstants.BOMB_CENTER_MIN_DEPTH and depth < SpecialStageConstants.BOMB_CENTER_MAX_DEPTH
	return depth > SpecialStageConstants.BOMB_SIDE_MIN_DEPTH and depth < SpecialStageConstants.BOMB_SIDE_MAX_DEPTH


func _ring_hitbox(ring: Dictionary) -> Rect2:
	var half := SpecialStageConstants.RING_BASE_SIZE * float(ring["scale"]) * 0.5
	return Rect2(float(ring["x"]) - half, float(ring["y"]) - half, half * 2.0, half * 2.0)


func _bomb_hitbox(bomb: Dictionary) -> Rect2:
	var base := SpecialStageConstants.BOMB_ROW_BASE_SIZE if bool(bomb["is_row"]) else SpecialStageConstants.BOMB_SINGLE_BASE_SIZE
	var half := base * float(bomb["scale"]) * 0.5
	return Rect2(float(bomb["x"]) - half, float(bomb["y"]) - half, half * 2.0, half * 2.0)


func _is_ring_offscreen(ring: Dictionary) -> bool:
	var y := float(ring["y"])
	var half := SpecialStageConstants.RING_BASE_SIZE * float(ring["scale"]) * 0.5
	if int(ring["track"]) == SpecialStageConstants.TRACK_TOP:
		return y + half < -SpecialStageConstants.RING_DESPAWN_MARGIN
	return y - half > SpecialStageConstants.VIEW_HEIGHT + SpecialStageConstants.RING_DESPAWN_MARGIN


func _is_bomb_offscreen(bomb: Dictionary) -> bool:
	var y := float(bomb["y"])
	if int(bomb["track"]) == SpecialStageConstants.TRACK_TOP:
		return y < -SpecialStageConstants.BOMB_DESPAWN_MARGIN_TOP
	return y > SpecialStageConstants.VIEW_HEIGHT + SpecialStageConstants.BOMB_DESPAWN_MARGIN_BOTTOM
