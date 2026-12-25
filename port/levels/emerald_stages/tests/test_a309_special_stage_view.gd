extends RefCounted
## A309: pruebas del dibujo de las fases especiales (proporción 1:1, orden de
## profundidad, sin modificar la simulación, sin huecos en 427x240/384x240/320x224,
## personajes Sonic/Tails/Knuckles, animaciones, avisos y escena special_stage.tscn).

const VIEW_SIZES: Array[Vector2i] = [
	Vector2i(427, 240),
	Vector2i(384, 240),
	Vector2i(320, 224),
]


class _ScriptedInput extends InputSource:
	var states: Dictionary = {}
	var tick_idx: int = 0

	func poll() -> InputState:
		var st := InputState.new()
		if states.has(tick_idx):
			var cfg: Dictionary = states[tick_idx]
			st.left = bool(cfg.get("left", false))
			st.right = bool(cfg.get("right", false))
			st.up = bool(cfg.get("up", false))
			st.down = bool(cfg.get("down", false))
			st.jump_pressed = bool(cfg.get("jump_pressed", false))
			st.jump_held = bool(cfg.get("jump_held", false))
		tick_idx += 1
		return st


static func _snapshot_run(run: SpecialStageRun) -> Dictionary:
	return {
		"tick": run.tick_count,
		"dist": run.course_distance,
		"running": run.running,
		"rings": run.rings,
		"goal": run.ring_goal,
		"x": run.runner.x,
		"y": run.runner.y,
		"vx": run.runner.vx,
		"vy": run.runner.vy,
		"track": run.runner.track,
		"grounded": run.runner.grounded,
		"hurt": run.runner.hurt_timer,
		"ring_count": run.objects.rings.size(),
		"bomb_count": run.objects.bombs.size(),
		"scatter_count": run.objects.scattered_rings.size(),
		"bottom_fade": run.roads.bottom_fade,
		"top_fade": run.roads.top_fade,
		"outcome": run.outcome,
	}


static func _force_draw(node: SpecialStageEntitiesView) -> void:
	node.build_draw_list()


func test_circles_stay_circles_all_views() -> String:
	for vsize in VIEW_SIZES:
		var inp := _ScriptedInput.new()
		var run := SpecialStageRun.new()
		run.setup(1, inp, 1)
		var view := SpecialStageView.new()
		view.setup(run, PhysicsConstants.CHARACTER_SONIC, vsize)

		# Avanza hasta que haya anillos y bombas en pista y anillos dispersos tras golpe.
		var saw_ring := false
		var saw_bomb := false
		var saw_shadow := false
		var saw_player := false
		for _i in 650:
			run.tick()
			view.step_visual(run.speed_factor)
			if not run.objects.rings.is_empty() and not run.objects.bombs.is_empty():
				_force_draw(view.entities)
				for item in view.entities.last_draw_items():
					var sx := float(item["scale_x"])
					var sy := float(item["scale_y"])
					if not is_equal_approx(sx, sy):
						var err := "Escala no uniforme en %s (%s): sx=%.4f sy=%.4f" % [
							String(item["kind"]), str(vsize), sx, sy
						]
						view.free()
						return err
					match String(item["kind"]):
						"ring": saw_ring = true
						"bomb", "bomb_row": saw_bomb = true
						"ring_shadow", "bomb_shadow", "bomb_row_shadow": saw_shadow = true
						"player": saw_player = true
				if saw_ring and saw_bomb and saw_shadow and saw_player:
					break
		view.free()
		if not (saw_ring and saw_bomb and saw_shadow and saw_player):
			return "Faltaron elementos dibujados en %s (r=%s b=%s sh=%s p=%s)" % [
				str(vsize), str(saw_ring), str(saw_bomb), str(saw_shadow), str(saw_player)
			]
	return ""


func test_view_never_mutates_simulation() -> String:
	var inp_a := _ScriptedInput.new()
	var inp_b := _ScriptedInput.new()
	for t in range(180, 260):
		inp_a.states[t] = {"right": true}
		inp_b.states[t] = {"right": true}
	inp_a.states[210] = {"right": true, "jump_pressed": true, "jump_held": true}
	inp_b.states[210] = {"right": true, "jump_pressed": true, "jump_held": true}

	var run_plain := SpecialStageRun.new()
	run_plain.setup(3, inp_a, 7)

	var run_with_view := SpecialStageRun.new()
	run_with_view.setup(3, inp_b, 7)
	var view := SpecialStageView.new()
	view.setup(run_with_view, PhysicsConstants.CHARACTER_TAILS, Vector2i(427, 240))

	for step_i in 500:
		run_plain.tick()
		run_with_view.tick()
		view.step_visual(run_with_view.speed_factor)
		_force_draw(view.entities)
		var sa := _snapshot_run(run_plain)
		var sb := _snapshot_run(run_with_view)
		if sa != sb:
			var err := "La vista alteró la simulación en tick %d: %s vs %s" % [step_i + 1, str(sa), str(sb)]
			view.free()
			return err
	view.free()
	return ""


func test_no_gaps_and_perspective_coverage_all_views() -> String:
	for vsize in VIEW_SIZES:
		var run := SpecialStageRun.new()
		run.setup(1, _ScriptedInput.new(), 1)
		var view := SpecialStageView.new()
		view.setup(run, PhysicsConstants.CHARACTER_SONIC, vsize)

		var cov := view.backdrop.coverage_report()
		if not bool(cov["space_covers_left"]) or not bool(cov["planet_covers_right"]):
			var err := "Hueco en fondo en %s: %s" % [str(vsize), str(cov)]
			view.free()
			return err
		if int(cov["stars_tiled_width"]) * int(SpecialStageConstants.STARS_TILE_W) < vsize.x:
			view.free()
			return "Estrellas no cubren ancho %d" % vsize.x

		# Pista en shader cubre toda la vista y prolonga su borde por perspectiva (sin corte vertical).
		if view.bottom_road.size != Vector2(float(vsize.x), float(vsize.y)):
			view.free()
			return "BottomRoad no cubre vista %s" % str(vsize)
		if view.top_road.size != Vector2(float(vsize.x), float(vsize.y)):
			view.free()
			return "TopRoad no cubre vista %s" % str(vsize)

		var origin_x := floorf((float(vsize.x) - SpecialStageConstants.BASE_VIEW_WIDTH) * 0.5)
		var origin_y := floorf((float(vsize.y) - SpecialStageConstants.BASE_VIEW_HEIGHT) * 0.5)
		var max_dy := float(vsize.y) - (origin_y + SpecialStageConstants.ROAD_BOTTOM_HORIZON_Y)
		var bottom_half_w := SpecialStageConstants.ROAD_OUTER_BASE_HALF_W + SpecialStageConstants.ROAD_OUTER_SLOPE * max_dy
		var needed_half_w := float(vsize.x) - (origin_x + SpecialStageConstants.OBJ_CENTER_X)
		if bottom_half_w < needed_half_w:
			view.free()
			return "Pista inferior deja hueco lateral en %s (hw=%.1f < %.1f)" % [str(vsize), bottom_half_w, needed_half_w]
		view.free()
	return ""


func test_depth_order_and_player_crossing() -> String:
	var run := SpecialStageRun.new()
	run.setup(1, _ScriptedInput.new(), 1)
	run.running = true
	run.objects.rings.append({
		"id": 1, "lane": SpecialStageConstants.LANE_CENTER, "track": SpecialStageConstants.TRACK_BOTTOM,
		"depth": 100.0, "x": 160.0, "y": 171.0, "scale": 100.0 / 70.0,
	})
	run.objects.rings.append({
		"id": 2, "lane": SpecialStageConstants.LANE_CENTER, "track": SpecialStageConstants.TRACK_BOTTOM,
		"depth": 210.0, "x": 160.0, "y": 208.0, "scale": 210.0 / 70.0,
	})

	var view := SpecialStageView.new()
	view.setup(run, PhysicsConstants.CHARACTER_SONIC, Vector2i(427, 240))
	_force_draw(view.entities)
	var items := view.entities.last_draw_items()

	var idx_shadow := -1
	var idx_far := -1
	var idx_player := -1
	var idx_near := -1
	for i in items.size():
		var it := items[i]
		var kind := String(it["kind"])
		if kind == "ring_shadow" and idx_shadow == -1:
			idx_shadow = i
		elif kind == "ring":
			if idx_far == -1:
				idx_far = i
			else:
				idx_near = i
		elif kind == "player":
			idx_player = i
	view.free()

	if not (idx_shadow >= 0 and idx_far > idx_shadow and idx_player > idx_far and idx_near > idx_player):
		return "Orden de profundidad incorrecto: shadow=%d far=%d player=%d near=%d" % [
			idx_shadow, idx_far, idx_player, idx_near
		]
	return ""


func test_characters_nearest_and_no_node_churn() -> String:
	var handles_seen := {}
	for cid in [
		PhysicsConstants.CHARACTER_SONIC,
		PhysicsConstants.CHARACTER_TAILS,
		PhysicsConstants.CHARACTER_KNUCKLES,
	]:
		var run := SpecialStageRun.new()
		run.setup(1, _ScriptedInput.new(), 1)
		var view := SpecialStageView.new()
		view.setup(run, cid, Vector2i(427, 240))
		if view.texture_filter != CanvasItem.TEXTURE_FILTER_NEAREST:
			view.free()
			return "SpecialStageView sin TEXTURE_FILTER_NEAREST"
		if view.entities.texture_filter != CanvasItem.TEXTURE_FILTER_NEAREST:
			view.free()
			return "Entities sin TEXTURE_FILTER_NEAREST"
		if view.backdrop.texture_filter != CanvasItem.TEXTURE_FILTER_NEAREST:
			view.free()
			return "Backdrop sin TEXTURE_FILTER_NEAREST"

		var initial_children := view.get_child_count()
		for _i in 30:
			run.tick()
			view.step_visual(run.speed_factor)
		if view.get_child_count() != initial_children:
			view.free()
			return "Se crearon o borraron nodos por tick"

		_force_draw(view.entities)
		for it in view.entities.last_draw_items():
			if String(it["kind"]) == "player":
				handles_seen[cid] = String(it["handle"])
		view.free()

	if handles_seen.size() != 3:
		return "Faltó algún personaje: %s" % str(handles_seen)
	if handles_seen[0] == handles_seen[1] or handles_seen[0] == handles_seen[2] or handles_seen[1] == handles_seen[2]:
		return "Los tres personajes deben usar sprites distintos: %s" % str(handles_seen)
	return ""


func test_notices_warnings_hit_and_scene_api() -> String:
	var packed := load(SpecialStageConstants.SCENE_PATH) as PackedScene
	if packed == null:
		return "No se pudo cargar special_stage.tscn"
	var scene := packed.instantiate() as SpecialStage
	var inp := _ScriptedInput.new()
	scene.setup(3, PhysicsConstants.CHARACTER_KNUCKLES, inp, Vector2i(384, 240), 1)

	# Dispara aviso COOL!, aviso de pista superior que desaparece, golpe y explosiones.
	scene.run.rings = 10
	scene.run.roads.show_ring_check_notice(true)
	scene.run.roads.trigger_bottom_destroy()
	scene.run.runner.apply_hit()
	scene.run.objects.spawn_ring_loss(160.0, 188.0, SpecialStageConstants.TRACK_BOTTOM, 5)
	scene.run.bomb_hit.emit(160.0, 188.0, SpecialStageConstants.TRACK_BOTTOM, 5, [Vector2(160, 198), Vector2(162, 196)])
	scene.step()
	_force_draw(scene.view.entities)

	var kinds := {}
	for it in scene.view.entities.last_draw_items():
		kinds[String(it["kind"])] = true
	var warn_alpha := float(scene.view.road_materials()[0].get_shader_parameter("warn_alpha"))
	var has_cool := kinds.has("notice_ring_check")
	var has_scatter := kinds.has("scattered_ring")
	var has_explosion := kinds.has("explosion")
	var scroll_moved := scene.view.road_scroll() >= 0.0
	scene.free()

	if not has_cool:
		return "No se dibujó el aviso COOL!"
	if not has_scatter:
		return "No se dibujaron los anillos perdidos"
	if not has_explosion:
		return "No se dibujaron las explosiones"
	if warn_alpha <= 0.0:
		return "No se activó el aviso de pista que desaparece (warn_alpha=%.3f)" % warn_alpha
	if not scroll_moved:
		return "road_scroll inválido"
	return ""
