class_name SpecialStageEntitiesView
extends Node2D
## Dibujo de entidades en perspectiva (sombras, objetos ordenados por profundidad,
## personaje, anillos dispersos, destellos, explosiones, avisos y fundidos).
## Solo lee SpecialStageRun; nunca modifica la simulación.

var view_size: Vector2i = Vector2i(
	int(SpecialStageConstants.BASE_VIEW_WIDTH),
	int(SpecialStageConstants.BASE_VIEW_HEIGHT)
)
var origin: Vector2 = Vector2.ZERO
## Altura superior reservada (p. ej. botón táctil de pausa centrado arriba):
## los avisos bajan si su borde superior invadiría esta franja.
var top_clearance_y: float = 0.0

var _run: SpecialStageRun = null
var _character_id: int = PhysicsConstants.CHARACTER_SONIC
var _ring_anim_tick: float = 0.0
var _player_anim_index: int = SpecialStageConstants.ANIM_IDLE
var _player_anim_frame: float = 0.0
var _top_notice_frame: float = 0.0
var _emerald_frame: float = 0.0
var _effects: Array[Dictionary] = []
var _last_draw_items: Array[Dictionary] = []


func setup(p_run: SpecialStageRun, p_character_id: int, p_view_size: Vector2i) -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_run = p_run
	_character_id = p_character_id
	_ring_anim_tick = 0.0
	_player_anim_index = SpecialStageConstants.ANIM_IDLE
	_player_anim_frame = 0.0
	_top_notice_frame = 0.0
	_emerald_frame = 0.0
	_effects.clear()
	_last_draw_items.clear()
	set_view_size(p_view_size)


func set_view_size(p_view_size: Vector2i) -> void:
	view_size = p_view_size
	origin = Vector2(
		floorf((float(view_size.x) - SpecialStageConstants.BASE_VIEW_WIDTH) * 0.5),
		floorf((float(view_size.y) - SpecialStageConstants.BASE_VIEW_HEIGHT) * 0.5)
	)
	queue_redraw()


func spawn_sparkle(x: float, y: float) -> void:
	var anim := SpecialStageAssets.get_animation(
		SpecialStageConstants.OBJ_RING_SPARKLE,
		SpecialStageConstants.SPARKLE_ANIM
	)
	var frames: Array = anim.get("frames", [])
	if frames.is_empty():
		return
	_effects.append({
		"kind": "sparkle",
		"obj_name": SpecialStageConstants.OBJ_RING_SPARKLE,
		"anim_index": SpecialStageConstants.SPARKLE_ANIM,
		"x": x,
		"y": y,
		"frame": 0.0,
		"speed": float(anim.get("max_speed", 15)) / SpecialStageConstants.ANIM_SPEED_SCALE,
		"frame_count": frames.size(),
	})


func spawn_explosions(positions: Array) -> void:
	var anim := SpecialStageAssets.get_animation(
		SpecialStageConstants.OBJ_EXPLOSION,
		SpecialStageConstants.EXPLOSION_ANIM
	)
	var frames: Array = anim.get("frames", [])
	if frames.is_empty():
		return
	var spd := float(anim.get("max_speed", 20)) / SpecialStageConstants.ANIM_SPEED_SCALE
	for p_var in positions:
		var pos: Vector2 = p_var
		_effects.append({
			"kind": "explosion",
			"obj_name": SpecialStageConstants.OBJ_EXPLOSION,
			"anim_index": SpecialStageConstants.EXPLOSION_ANIM,
			"x": pos.x,
			"y": pos.y,
			"frame": 0.0,
			"speed": spd,
			"frame_count": frames.size(),
		})


func step_visual(dt: float) -> void:
	if _run == null:
		return
	_ring_anim_tick += dt
	_step_player_anim(dt)
	_step_top_notice_anim(dt)
	_step_emerald_anim(dt)
	_step_effects(dt)
	queue_redraw()


func last_draw_items() -> Array[Dictionary]:
	return _last_draw_items


func active_effect_count() -> int:
	return _effects.size()


func _step_player_anim(dt: float) -> void:
	var desired := _desired_player_anim()
	if desired != _player_anim_index:
		_player_anim_index = desired
		_player_anim_frame = 0.0
	var obj_name := SpecialStageAssets.character_object_name(_character_id)
	var anim := SpecialStageAssets.get_animation(obj_name, _player_anim_index)
	var frames: Array = anim.get("frames", [])
	if frames.size() <= 1:
		return
	var spd := float(anim.get("max_speed", 40)) / SpecialStageConstants.ANIM_SPEED_SCALE
	_player_anim_frame = fposmod(_player_anim_frame + spd * dt, float(frames.size()))


func _step_top_notice_anim(dt: float) -> void:
	if not _run.roads.top_appear_notice_active:
		_top_notice_frame = 0.0
		return
	var anim := SpecialStageAssets.get_animation(SpecialStageConstants.OBJ_NOTICE_TOP_APPEAR, 0)
	var frames: Array = anim.get("frames", [])
	if frames.size() <= 1:
		return
	var spd := float(anim.get("max_speed", 4)) / SpecialStageConstants.ANIM_SPEED_SCALE
	_top_notice_frame = fposmod(_top_notice_frame + spd * dt, float(frames.size()))


func _step_emerald_anim(dt: float) -> void:
	if not bool(_run.objects.emerald.get("active", false)):
		return
	var stage_idx := _run.stage_number - 1
	var anim: Dictionary
	if _is_hyper_form():
		var obj_name := String(SpecialStageConstants.EMERALD_CHAOS_MED_OBJECTS[stage_idx])
		anim = SpecialStageAssets.get_animation(obj_name, 0)
	else:
		anim = SpecialStageAssets.get_animation(SpecialStageConstants.OBJ_EMERALD, stage_idx)
	var frames: Array = anim.get("frames", [])
	if frames.size() <= 1:
		return
	var spd := float(anim.get("max_speed", 22)) / SpecialStageConstants.ANIM_SPEED_SCALE
	_emerald_frame = fposmod(_emerald_frame + spd * dt, float(frames.size()))


static func _is_hyper_form() -> bool:
	return UserSettings.active().doomsday_form == UserSettings.DoomsdayForm.HYPER


func _step_effects(dt: float) -> void:
	var keep: Array[Dictionary] = []
	for eff in _effects:
		eff["frame"] = float(eff["frame"]) + float(eff["speed"]) * dt
		if int(eff["frame"]) < int(eff["frame_count"]):
			keep.append(eff)
	_effects = keep


func _desired_player_anim() -> int:
	if _run.runner.hurt_timer > 0.0:
		return SpecialStageConstants.ANIM_HURT
	if not _run.running:
		return SpecialStageConstants.ANIM_IDLE
	if not _run.runner.grounded:
		return SpecialStageConstants.ANIM_JUMP
	return SpecialStageConstants.ANIM_RUN


func build_draw_list() -> Array[Dictionary]:
	_last_draw_items.clear()
	if _run == null:
		return _last_draw_items
	var sorted := _sorted_approaching_objects()
	var back_objs: Array[Dictionary] = []
	var front_objs: Array[Dictionary] = []
	for entry in sorted:
		if _is_in_front_of_player(entry):
			front_objs.append(entry)
		else:
			back_objs.append(entry)

	_collect_object_shadows(sorted)
	_collect_player_shadows()
	_collect_emerald()
	_collect_approaching_list(back_objs)
	_collect_player()
	_collect_approaching_list(front_objs)
	_collect_scattered_rings()
	_collect_effects()
	_collect_notices()
	_collect_fades()
	return _last_draw_items


func _draw() -> void:
	var items := build_draw_list()
	for it in items:
		if String(it["kind"]) == "fade":
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			var col: Color = it["color"]
			draw_rect(Rect2(Vector2.ZERO, Vector2(float(view_size.x), float(view_size.y))), col, true)
			continue
		var tex: Texture2D = it["texture"]
		if tex == null:
			continue
		var hs: Vector2 = it["hotspot"]
		var pos := Vector2(float(it["x"]), float(it["y"]))
		var sc := Vector2(float(it["scale_x"]), float(it["scale_y"]))
		var rot := deg_to_rad(float(it["rotation_deg"]))
		var mod: Color = it["color"]
		draw_set_transform(pos, rot, sc)
		draw_texture(tex, -hs, mod)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _sorted_approaching_objects() -> Array[Dictionary]:
	var items: Array[Dictionary] = []
	for r in _run.objects.rings:
		if float(r["depth"]) >= SpecialStageConstants.OBJ_VISIBLE_DEPTH:
			items.append({"kind": "ring", "depth": float(r["depth"]), "data": r})
	for b in _run.objects.bombs:
		if float(b["depth"]) >= SpecialStageConstants.OBJ_VISIBLE_DEPTH:
			items.append({"kind": "bomb", "depth": float(b["depth"]), "data": b})
	items.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return float(a["depth"]) < float(b["depth"])
	)
	return items


func _is_in_front_of_player(entry: Dictionary) -> bool:
	var depth := float(entry["depth"])
	var data: Dictionary = entry["data"]
	if String(entry["kind"]) == "ring":
		var threshold := (
			SpecialStageConstants.FRONT_DEPTH_CENTER
			if int(data["lane"]) == SpecialStageConstants.LANE_CENTER
			else SpecialStageConstants.FRONT_DEPTH_SIDE_RING
		)
		return depth >= threshold
	return depth >= SpecialStageConstants.FRONT_DEPTH_CENTER


func _collect_object_shadows(sorted: Array[Dictionary]) -> void:
	var ring_sh_handle := SpecialStageAssets.get_frame_handle(SpecialStageConstants.OBJ_RING_SHADOW, 0, 0)
	var bomb_sh_handle := SpecialStageAssets.get_frame_handle(SpecialStageConstants.OBJ_BOMB_SHADOW, 0, 0)
	for entry in sorted:
		var data: Dictionary = entry["data"]
		var sc := float(data["scale"])
		if sc <= 0.0:
			continue
		if String(entry["kind"]) == "ring":
			var dir_sign := -1.0 if int(data["track"]) == SpecialStageConstants.TRACK_TOP else 1.0
			var sy := float(data["y"]) + (
				SpecialStageConstants.RING_SHADOW_OFFSET_BASE
				+ SpecialStageConstants.RING_SHADOW_OFFSET_SCALE * sc
			) * dir_sign
			_draw_sprite("ring_shadow", ring_sh_handle, float(data["x"]), sy, sc, 0.0, Color.WHITE)
		elif not bool(data["is_row"]):
			var sy := float(data["y"]) + (
				SpecialStageConstants.BOMB_SHADOW_OFFSET_BASE
				+ SpecialStageConstants.BOMB_SHADOW_OFFSET_SCALE * sc
			)
			_draw_sprite("bomb_shadow", bomb_sh_handle, float(data["x"]), sy, sc, 0.0, Color.WHITE)
		else:
			var lane := int(data["lane"])
			var sh_obj := String(SpecialStageConstants.OBJ_BOMB_ROW_SHADOWS[lane])
			var dir_idx := 16 if int(data["track"]) == SpecialStageConstants.TRACK_TOP else 0
			var sh_handle := SpecialStageAssets.get_frame_handle(sh_obj, 0, 0, dir_idx)
			_draw_sprite(
				"bomb_row_shadow",
				sh_handle,
				SpecialStageConstants.OBJ_CENTER_X,
				float(data["y"]),
				sc,
				0.0,
				Color.WHITE
			)


func _collect_player_shadows() -> void:
	var r := _run.runner
	if r.y < SpecialStageConstants.SHADOW_HIDE_TOP_Y or r.y > SpecialStageConstants.SHADOW_HIDE_BOTTOM_Y:
		return
	var handle := SpecialStageAssets.get_frame_handle(SpecialStageConstants.OBJ_SHADOW_PLAYER, 0, 0)
	var show_both := not r.grounded and r.switch_shadow_timer > 0.0
	if show_both or r.track == SpecialStageConstants.TRACK_BOTTOM:
		var alpha := clampf(
			(SpecialStageConstants.ROAD_FADE_MAX - (SpecialStageConstants.SHADOW_BASE_TRANSP + _run.roads.bottom_fade))
			/ SpecialStageConstants.ROAD_FADE_MAX,
			0.0,
			1.0
		)
		var sc := 1.0 if r.grounded else maxf(0.0, 1.0 - (SpecialStageConstants.SHADOW_BOTTOM_Y - r.y) / SpecialStageConstants.SHADOW_AIR_SCALE_DIV)
		if alpha > 0.0 and sc > 0.0:
			_draw_sprite("player_shadow_bottom", handle, r.x, SpecialStageConstants.SHADOW_BOTTOM_Y, sc, 0.0, Color(1, 1, 1, alpha))
	if show_both or r.track == SpecialStageConstants.TRACK_TOP:
		var alpha := clampf(
			(SpecialStageConstants.ROAD_FADE_MAX - (SpecialStageConstants.SHADOW_BASE_TRANSP + _run.roads.top_fade))
			/ SpecialStageConstants.ROAD_FADE_MAX,
			0.0,
			1.0
		)
		var sc := 1.0 if r.grounded else maxf(0.0, 1.0 - (r.y - SpecialStageConstants.SHADOW_TOP_Y) / SpecialStageConstants.SHADOW_AIR_SCALE_DIV)
		if alpha > 0.0 and sc > 0.0:
			_draw_sprite("player_shadow_top", handle, r.x, SpecialStageConstants.SHADOW_TOP_Y, sc, 0.0, Color(1, 1, 1, alpha))


func _collect_emerald() -> void:
	var em := _run.objects.emerald
	if not bool(em.get("active", false)):
		return
	var sc := float(em.get("scale", 0.0))
	if sc <= 0.0:
		return
	var stage_idx := _run.stage_number - 1
	var handle := ""
	var recolor_purple := false
	if _is_hyper_form():
		var obj_name := String(SpecialStageConstants.EMERALD_CHAOS_MED_OBJECTS[stage_idx])
		handle = SpecialStageAssets.get_frame_handle(obj_name, 0, int(_emerald_frame))
	else:
		handle = SpecialStageAssets.get_frame_handle(
			SpecialStageConstants.OBJ_EMERALD,
			stage_idx,
			int(_emerald_frame)
		)
		recolor_purple = stage_idx == SpecialStageConstants.PURPLE_STAGE_INDEX
	_draw_sprite(
		"emerald",
		handle,
		SpecialStageConstants.OBJ_CENTER_X,
		float(em["y"]),
		sc,
		0.0,
		Color.WHITE,
		recolor_purple
	)


func _collect_approaching_list(entries: Array[Dictionary]) -> void:
	var ring_frame := int(_ring_anim_tick / SpecialStageConstants.RING_ANIM_TICK_DIV) % SpecialStageConstants.RING_ANIM_FRAME_COUNT
	var ring_handle := SpecialStageAssets.get_frame_handle(SpecialStageConstants.OBJ_RING, 0, ring_frame)
	var single_bomb_handle := SpecialStageAssets.get_frame_handle(SpecialStageConstants.OBJ_BOMB_SINGLE, 0, 0)
	for entry in entries:
		var data: Dictionary = entry["data"]
		var sc := float(data["scale"])
		if sc <= 0.0:
			continue
		if String(entry["kind"]) == "ring":
			_draw_sprite("ring", ring_handle, float(data["x"]), float(data["y"]), sc, 0.0, Color.WHITE)
		elif not bool(data["is_row"]):
			_draw_sprite("bomb", single_bomb_handle, float(data["x"]), float(data["y"]), sc, 0.0, Color.WHITE)
		else:
			var lane := int(data["lane"])
			var row_obj := String(SpecialStageConstants.OBJ_BOMB_ROWS[lane])
			var handle := SpecialStageAssets.get_frame_handle(row_obj, 0, 0)
			_draw_sprite(
				"bomb_row",
				handle,
				SpecialStageConstants.OBJ_CENTER_X,
				float(data["y"]),
				sc,
				0.0,
				Color.WHITE
			)


func _collect_player() -> void:
	var r := _run.runner
	var obj_name := SpecialStageAssets.character_object_name(_character_id)
	var handle := SpecialStageAssets.get_frame_handle(obj_name, _player_anim_index, int(_player_anim_frame))
	var rot_deg := _player_rotation_deg()
	var y_off := 0.0
	if _character_id == PhysicsConstants.CHARACTER_TAILS:
		y_off = (
			-SpecialStageConstants.TAILS_OFFSET_Y
			if r.track == SpecialStageConstants.TRACK_TOP
			else SpecialStageConstants.TAILS_OFFSET_Y
		)
	_draw_sprite("player", handle, r.x, r.y + y_off, 1.0, rot_deg, Color.WHITE)


func _player_rotation_deg() -> float:
	var r := _run.runner
	if r.hurt_timer > 0.0:
		return -r.hurt_spin_angle + r.flip_angle
	if not _run.running:
		return r.flip_angle
	if not r.grounded:
		return r.flip_angle
	if r.track == SpecialStageConstants.TRACK_TOP:
		return SpecialStageConstants.FLIP_ANGLE_TOP - r.vx * SpecialStageConstants.PLAYER_TILT_PER_VX
	return r.vx * SpecialStageConstants.PLAYER_TILT_PER_VX


func _collect_scattered_rings() -> void:
	var frame := int(_ring_anim_tick / SpecialStageConstants.RING_ANIM_TICK_DIV) % SpecialStageConstants.RING_ANIM_FRAME_COUNT
	var handle := SpecialStageAssets.get_frame_handle(SpecialStageConstants.OBJ_MOVING_RING, 0, frame)
	for sr in _run.objects.scattered_rings:
		_draw_sprite("scattered_ring", handle, float(sr["x"]), float(sr["y"]), float(sr["scale"]), 0.0, Color.WHITE)


func _collect_effects() -> void:
	for eff in _effects:
		var handle := SpecialStageAssets.get_frame_handle(
			String(eff["obj_name"]),
			int(eff["anim_index"]),
			int(eff["frame"])
		)
		_draw_sprite(String(eff["kind"]), handle, float(eff["x"]), float(eff["y"]), 1.0, 0.0, Color.WHITE)


func _collect_notices() -> void:
	var roads := _run.roads
	if roads.ring_goal_notice_active and roads.ring_goal_notice_alpha > 0:
		var h := SpecialStageAssets.get_frame_handle(
			SpecialStageConstants.OBJ_NOTICE_RING_GOAL,
			roads.ring_goal_notice_anim,
			0
		)
		var a := float(roads.ring_goal_notice_alpha) / float(SpecialStageConstants.NOTICE_FADE_MAX)
		var p := _notice_pos(SpecialStageConstants.NOTICE_RING_GOAL_POS, h)
		_draw_sprite("notice_ring_goal", h, p.x, p.y, 1.0, 0.0, Color(1, 1, 1, a))

	if roads.ring_check_notice_active and roads.ring_check_notice_alpha > 0:
		var anim_idx := 0 if roads.ring_check_notice_passed else 1
		var h := SpecialStageAssets.get_frame_handle(SpecialStageConstants.OBJ_NOTICE_RING_CHECK, anim_idx, 0)
		var a := float(roads.ring_check_notice_alpha) / float(SpecialStageConstants.NOTICE_FADE_MAX)
		var p := _notice_pos(SpecialStageConstants.NOTICE_RING_CHECK_POS, h)
		_draw_sprite("notice_ring_check", h, p.x, p.y, 1.0, 0.0, Color(1, 1, 1, a))

	if roads.top_appear_notice_active and roads.top_appear_notice_alpha > 0:
		var h := SpecialStageAssets.get_frame_handle(
			SpecialStageConstants.OBJ_NOTICE_TOP_APPEAR,
			0,
			int(_top_notice_frame)
		)
		var a := float(roads.top_appear_notice_alpha) / float(SpecialStageConstants.NOTICE_FADE_MAX)
		var p := _notice_pos(SpecialStageConstants.NOTICE_TOP_APPEAR_POS, h)
		_draw_sprite("notice_top_appear", h, p.x, p.y, 1.0, 0.0, Color(1, 1, 1, a))


func _notice_pos(base_pos: Vector2, image_handle: String) -> Vector2:
	if top_clearance_y <= 0.0 or image_handle == "":
		return base_pos
	var hs := SpecialStageAssets.get_hotspot(image_handle)
	var screen_top := origin.y + base_pos.y - hs.y
	if screen_top < top_clearance_y:
		return Vector2(base_pos.x, base_pos.y + (top_clearance_y - screen_top))
	return base_pos


func _collect_fades() -> void:
	var fade_alpha := 0.0
	var start_a := float(SpecialStageConstants.NOTICE_FADE_MAX - _run.roads.start_fade_alpha) / float(SpecialStageConstants.NOTICE_FADE_MAX)
	fade_alpha = maxf(fade_alpha, start_a)
	if _run.failing and _run.fail_ticks >= SpecialStageConstants.FAIL_FADE_TICKS:
		var fail_a := clampf(
			float(_run.fail_ticks - SpecialStageConstants.FAIL_FADE_TICKS) / SpecialStageConstants.FAIL_FADE_DURATION,
			0.0,
			1.0
		)
		fade_alpha = maxf(fade_alpha, fail_a)
	if _run.emerald_reached and _run.end_ticks > SpecialStageConstants.WIN_FADE_TICKS:
		var win_a := float(SpecialStageConstants.NOTICE_FADE_MAX - _run.win_fade_alpha) / float(SpecialStageConstants.NOTICE_FADE_MAX)
		fade_alpha = maxf(fade_alpha, win_a)
	if fade_alpha > 0.0:
		var col := SpecialStageConstants.FADE_COLOR
		col.a = clampf(fade_alpha, 0.0, 1.0)
		_last_draw_items.append({
			"kind": "fade",
			"x": 0.0,
			"y": 0.0,
			"scale_x": 1.0,
			"scale_y": 1.0,
			"rotation_deg": 0.0,
			"alpha": col.a,
			"color": col,
		})


func _draw_sprite(
	kind: String,
	image_handle: String,
	world_x: float,
	world_y: float,
	uniform_scale: float,
	rotation_deg: float,
	modulate_color: Color,
	recolor_purple: bool = false
) -> void:
	if image_handle == "":
		return
	var tex := (
		SpecialStageAssets.get_purple_recolored_texture(image_handle)
		if recolor_purple
		else SpecialStageAssets.get_texture(image_handle)
	)
	if tex == null:
		return
	var hs := SpecialStageAssets.get_hotspot(image_handle)
	var pos := origin + Vector2(world_x, world_y)
	_last_draw_items.append({
		"kind": kind,
		"handle": image_handle,
		"texture": tex,
		"hotspot": hs,
		"x": pos.x,
		"y": pos.y,
		"scale_x": uniform_scale,
		"scale_y": uniform_scale,
		"rotation_deg": rotation_deg,
		"alpha": modulate_color.a,
		"color": modulate_color,
	})
