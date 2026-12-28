extends RefCounted
## A466: Special Stages 5, 6 y 7 comprobadas y activadas en publicación.
## Cubre marcadores y dibujo de fases 5 a 7, victoria de las 7 fases por un
## jugador automático (InputSource sin tocar la física), catálogo publicado y
## recorrido completo de la 7ª esmeralda en HYPER y en SUPER.

const C := preload("res://levels/emerald_stages/special_stage_constants.gd")
const TEST_SAVE := "user://test_a466_saves.json"
const FF1 := "res://levels/final_fall/act_1/final_fall_1.tscn"
const VIEW := Vector2i(427, 240)
const SETTLE_TICKS := 62

const VALID_LANES := ["center", "left", "right"]
const VALID_ROW_LANES := ["far_left", "mid_left", "center", "mid_right", "far_right"]
const VALID_TRACKS := ["bottom", "top"]
const VALID_ROAD_ACTIONS := [
	"top_road_appear",
	"bottom_road_destroy",
	"bottom_road_reappear",
	"top_road_destroy",
]


class _NullInput extends InputSource:
	func poll() -> InputState:
		return InputState.new()


class _AutopilotInput extends InputSource:
	var run: SpecialStageRun
	var _prev_up := false
	var _prev_down := false
	var _prev_jump := false

	func _init(p_run: SpecialStageRun) -> void:
		run = p_run

	func poll() -> InputState:
		var s := InputState.new()
		if run == null or not run.running or run.finished:
			_prev_up = false
			_prev_down = false
			_prev_jump = false
			return s

		var r := run.runner
		var rd := run.roads
		var want_up := false
		var want_down := false
		var want_jump := false

		if r.track == C.TRACK_BOTTOM and (rd.bottom_destroying or not rd.bottom_solid) and rd.top_present and r.grounded:
			want_up = true
		elif r.track == C.TRACK_TOP and (rd.top_destroying or not rd.top_present) and rd.bottom_solid and r.grounded:
			want_down = true

		var cur_ring := _best_ring_on_track(r.track, 1.0, r.x)
		var other_track := C.TRACK_TOP if r.track == C.TRACK_BOTTOM else C.TRACK_BOTTOM
		var other_safe := (
			(rd.top_present and not rd.top_destroying)
			if other_track == C.TRACK_TOP
			else (rd.bottom_solid and not rd.bottom_destroying)
		)
		var other_ring := _best_ring_on_track(other_track, 1.0, r.x) if other_safe else {}
		if not want_up and not want_down and r.grounded and other_safe and not other_ring.is_empty():
			var cur_d := float(cur_ring.get("depth", 0.0))
			var oth_d := float(other_ring.get("depth", 0.0))
			var cur_imminent := cur_d >= 75.0
			var landing_bomb := _has_bomb_in_band(other_track, r.x, 70.0, 155.0)
			if not cur_imminent and not landing_bomb and oth_d >= 15.0 and oth_d <= 125.0 and oth_d > cur_d:
				if other_track == C.TRACK_TOP:
					want_up = true
				else:
					want_down = true

		var target_ring := cur_ring if not cur_ring.is_empty() else other_ring
		var desired_x := r.x
		if not target_ring.is_empty():
			desired_x = _ring_contact_x(target_ring)

		var danger := _nearest_danger_bomb(r.track, r.x, r.vx)
		if not danger.is_empty():
			var bd := float(danger["depth"])
			var is_side := (not bool(danger["is_row"])) and int(danger["lane"]) != C.LANE_CENTER
			var jump_min := 125.0 if is_side else 93.0
			var jump_max := 215.0 if is_side else 188.0
			if r.grounded and bd >= jump_min and bd <= 165.0:
				want_jump = true
			elif not r.grounded and r.vy < 1.5 and bd <= jump_max:
				want_jump = true
			if not r.grounded and bd >= 110.0 and bd <= jump_max:
				var bx := _bomb_contact_x(danger)
				if absf(bx - C.OBJ_CENTER_X) > 25.0 and absf(r.x - C.OBJ_CENTER_X) < 30.0:
					desired_x = C.OBJ_CENTER_X

		if not r.grounded and _has_bomb_in_band(r.track, desired_x, 90.0, 195.0):
			desired_x = r.x
		if desired_x > r.x + 1.5:
			s.right = true
		elif desired_x < r.x - 1.5:
			s.left = true

		s.up = want_up and not _prev_up
		s.down = want_down and not _prev_down
		s.jump_pressed = want_jump and not _prev_jump
		s.jump_held = want_jump
		_prev_up = want_up
		_prev_down = want_down
		_prev_jump = want_jump
		return s

	func _best_ring_on_track(track: int, min_d: float, px: float) -> Dictionary:
		var best: Dictionary = {}
		var best_score := -9999.0
		for ring in run.objects.rings:
			if int(ring["track"]) != track:
				continue
			var d := float(ring["depth"])
			var max_d := C.RING_CENTER_MAX_DEPTH if int(ring["lane"]) == C.LANE_CENTER else C.RING_SIDE_MAX_DEPTH
			if d < min_d or d >= max_d - 3.0:
				continue
			var score := d - absf(_ring_contact_x(ring) - px) * 0.1
			if score > best_score:
				best_score = score
				best = ring
		return best

	func _ring_contact_x(ring: Dictionary) -> float:
		var lane := int(ring["lane"])
		if lane == C.LANE_CENTER:
			return C.OBJ_CENTER_X
		if lane == C.LANE_RIGHT:
			return C.OBJ_RIGHT_X0 + 205.0 * C.OBJ_SIDE_X_FACTOR
		return C.OBJ_LEFT_X0 - 205.0 * C.OBJ_SIDE_X_FACTOR

	func _bomb_contact_x(b: Dictionary) -> float:
		var lane := int(b["lane"])
		if bool(b["is_row"]):
			var sc := (165.0 / C.BOMB_CENTER_SCALE_DIV) * C.BOMB_CENTER_SCALE_MULT
			return C.OBJ_CENTER_X + float(C.BOMB_ROW_CENTER_OFFSETS[lane]) * sc
		if lane == C.LANE_CENTER:
			return C.OBJ_CENTER_X
		if lane == C.LANE_RIGHT:
			return C.OBJ_RIGHT_X0 + 200.0 * C.OBJ_SIDE_X_FACTOR
		return C.OBJ_LEFT_X0 - 200.0 * C.OBJ_SIDE_X_FACTOR

	func _has_bomb_in_band(track: int, px: float, min_d: float, max_d: float) -> bool:
		for b in run.objects.bombs:
			if int(b["track"]) != track:
				continue
			var d := float(b["depth"])
			if d < min_d or d > max_d:
				continue
			if absf(_bomb_contact_x(b) - px) < 42.0:
				return true
		return false

	func _nearest_danger_bomb(track: int, px: float, pvx: float) -> Dictionary:
		var best: Dictionary = {}
		var best_d := -1.0
		var pred_x := px + pvx * 4.0
		for b in run.objects.bombs:
			if int(b["track"]) != track:
				continue
			var d := float(b["depth"])
			var max_d := C.BOMB_SIDE_MAX_DEPTH if (not bool(b["is_row"]) and int(b["lane"]) != C.LANE_CENTER) else C.BOMB_ROW_MAX_DEPTH
			if d < 80.0 or d > max_d:
				continue
			var bx := _bomb_contact_x(b)
			if (absf(bx - px) < 35.0 or absf(bx - pred_x) < 35.0) and d > best_d:
				best_d = d
				best = b
		return best


static func _flags(won: int) -> Array:
	var out: Array = []
	for i in C.STAGE_COUNT:
		out.append(i < won)
	return out


static func _expect(errors: Array, what: String, got: Variant, wanted: Variant) -> void:
	if got != wanted:
		errors.append("%s: %s, se esperaba %s" % [what, got, wanted])


static func _result(errors: Array) -> Variant:
	return true if errors.is_empty() else "; ".join(errors)


static func _remove_temp() -> void:
	for path in [TEST_SAVE, TEST_SAVE + ".tmp"]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)


static func _begin() -> Dictionary:
	var prev := {
		"save_path": SaveStore.save_path,
		"doomsday_form": UserSettings.active().doomsday_form,
	}
	SaveStore.save_path = TEST_SAVE
	_remove_temp()
	SaveStore.load_saves()
	MenuRoutes.reset_character_session()
	EmeraldTrip.reset()
	EmeraldTrip.auto_change_scene = false
	GameAudio.reset_shared()
	return prev


static func _end(prev: Dictionary) -> void:
	_remove_temp()
	SaveStore.save_path = String(prev["save_path"])
	SaveStore.load_saves()
	UserSettings.active().doomsday_form = int(prev["doomsday_form"])
	MenuRoutes.reset_character_session()
	EmeraldTrip.reset()
	GameProgress.reset_overrides()
	TouchAvailability.reset_runtime_state()
	UiInputHints.reset_runtime_state()
	ScreenOccupancy.clear()
	AudioCatalog.set_zone("")
	GameAudio.reset_shared()


static func _ready_scene(path: String) -> Node2D:
	var scene: Node2D = (load(path) as PackedScene).instantiate()
	scene._ready()
	scene.flush_staged_setup()
	return scene


static func _touch_ring(scene: Node2D, ring: GiantRing) -> void:
	var level: Level = scene.level
	for _i in SETTLE_TICKS:
		level.tick()
	scene.player.set_pixel_position(ring.x, ring.y)
	level.tick()


func test_marcadores_y_dibujo_fases_5_a_7() -> Variant:
	var errors: Array = []
	for stage_num: int in [5, 6, 7]:
		var st := SpecialStageData.get_stage(stage_num)
		var finish_dist := float(st.get("finish_distance", 0.0))
		var markers: Array = st.get("markers", [])
		if finish_dist <= 0.0 or markers.is_empty():
			errors.append("fase %d sin recorrido válido" % stage_num)
			continue
		var checks := 0
		var finishes := 0
		for m_var in markers:
			var m: Dictionary = m_var
			var m_type := String(m.get("type", ""))
			var rule := SpecialStageData.get_marker_rule(m_type)
			if rule.is_empty():
				errors.append("fase %d: marcador sin regla %s" % [stage_num, m_type])
				continue
			var dist := float(m.get("distance", -1.0))
			var first_ov := float(m.get("first_overlap_distance", -1.0))
			if dist < 0.0 or first_ov < 0.0:
				errors.append("fase %d: %s con distancia negativa (%.1f / %.1f)" % [stage_num, m_type, dist, first_ov])
			if dist > finish_dist or first_ov > finish_dist:
				errors.append("fase %d: %s tras la meta (%.1f / %.1f > %.1f)" % [stage_num, m_type, dist, first_ov, finish_dist])
			var cat := String(rule.get("category", ""))
			if cat == "rings" or cat == "bombs":
				for sp_var in rule.get("spawns", []):
					var sp: Dictionary = sp_var
					var track := String(sp.get("track", ""))
					var lane := String(sp.get("lane", ""))
					if track not in VALID_TRACKS:
						errors.append("fase %d: %s pista inválida %s" % [stage_num, m_type, track])
					var is_row := String(sp.get("kind", "")) == "bomb" and String(sp.get("object", "")) != "Active 3"
					var allowed: Array = VALID_ROW_LANES if is_row else VALID_LANES
					if lane not in allowed:
						errors.append("fase %d: %s carril inválido %s" % [stage_num, m_type, lane])
			elif cat == "ring_goal":
				var anim_idx := int(rule.get("notice_anim", -1))
				var handle := SpecialStageAssets.get_frame_handle(C.OBJ_NOTICE_RING_GOAL, anim_idx, 0)
				if SpecialStageAssets.get_texture(handle) == null:
					errors.append("fase %d: aviso de meta %d sin textura" % [stage_num, anim_idx])
			elif cat == "road":
				var act := String(rule.get("action", ""))
				if act not in VALID_ROAD_ACTIONS:
					errors.append("fase %d: acción de pista inválida %s" % [stage_num, act])
			elif cat == "ring_check":
				checks += 1
			elif cat == "finish":
				finishes += 1
			else:
				errors.append("fase %d: categoría desconocida %s" % [stage_num, cat])

		if checks < 2:
			errors.append("fase %d: menos de 2 controles de anillos (%d)" % [stage_num, checks])
		if finishes != 1:
			errors.append("fase %d: marcadores de meta = %d" % [stage_num, finishes])

		var idx := stage_num - 1
		var bot_h := SpecialStageAssets.get_frame_handle(C.OBJ_ROAD_BOTTOM, idx, 0)
		var top_h := SpecialStageAssets.get_frame_handle(C.OBJ_ROAD_TOP, idx, 0)
		var em_super_h := SpecialStageAssets.get_frame_handle(C.OBJ_EMERALD, idx, 0)
		var em_hyper_h := SpecialStageAssets.get_frame_handle(String(C.EMERALD_CHAOS_MED_OBJECTS[idx]), 0, 0)
		var em_small_super_h := SpecialStageAssets.get_frame_handle(String(C.EMERALD_SUPER_SMALL_OBJECTS[idx]), 0, 0)
		if SpecialStageAssets.get_texture(bot_h) == null:
			errors.append("fase %d: RoadBottom sin textura" % stage_num)
		if SpecialStageAssets.get_texture(top_h) == null:
			errors.append("fase %d: RoadTop sin textura" % stage_num)
		if SpecialStageAssets.get_texture(em_super_h) == null:
			errors.append("fase %d: esmeralda SUPER sin textura" % stage_num)
		if SpecialStageAssets.get_texture(em_hyper_h) == null:
			errors.append("fase %d: esmeralda HYPER sin textura" % stage_num)
		if SpecialStageAssets.get_texture(em_small_super_h) == null:
			errors.append("fase %d: esmeralda chica SUPER sin textura" % stage_num)
		if SpecialStageAssets.get_small_chaos_emerald_texture(idx) == null:
			errors.append("fase %d: esmeralda chica HYPER sin textura" % stage_num)
	return _result(errors)


func test_catalogo_siete_fases_activas_en_publicacion() -> Variant:
	var errors: Array = []
	GameProgress.force_debug_build = false
	_expect(errors, "cantidad de fases", EmeraldCatalog.STAGES.size(), C.STAGE_COUNT)
	for i in C.STAGE_COUNT:
		if bool(EmeraldCatalog.STAGES[i].get("en_desarrollo", false)):
			errors.append("fase %d sigue marcada en_desarrollo" % (i + 1))
		_expect(errors, "siguiente con %d ganadas" % i, EmeraldCatalog.next_stage(_flags(i)), i + 1)
	_expect(errors, "siguiente con 7 ganadas", EmeraldCatalog.next_stage(_flags(7)), 0)
	GameProgress.reset_overrides()
	return _result(errors)


func test_siete_fases_ganadas_por_piloto_automatico() -> Variant:
	var errors: Array = []
	for stage_num in range(1, C.STAGE_COUNT + 1):
		var stage_data := SpecialStageData.get_stage(stage_num)
		var expected_init_goal := int(stage_data.get("initial_ring_goal", 0))
		var run := SpecialStageRun.new()
		var pilot := _AutopilotInput.new(run)
		run.setup(stage_num, pilot, 200 + stage_num, C.SPEED_FACTOR)
		_expect(errors, "fase %d meta inicial" % stage_num, run.ring_goal, expected_init_goal)
		var check_results: Array = []
		run.ring_check_resolved.connect(func(passed: bool, rings: int, goal: int) -> void:
			check_results.append([passed, rings, goal])
		)
		for _i in 9000:
			run.tick()
			if run.finished:
				break
		pilot.run = null
		if not run.finished or run.outcome != "win":
			errors.append("fase %d no ganada: finished=%s outcome=%s rings=%d/%d dist=%.1f/%.1f" % [
				stage_num, str(run.finished), run.outcome, run.rings, run.ring_goal,
				run.course_distance, run.finish_distance
			])
			continue
		if check_results.size() < 2:
			errors.append("fase %d: controles pasados=%d" % [stage_num, check_results.size()])
		for chk in check_results:
			if not bool(chk[0]) or int(chk[1]) < int(chk[2]):
				errors.append("fase %d: control fallido %s" % [stage_num, str(chk)])
		if run.rings < run.ring_goal:
			errors.append("fase %d: llegó con %d < %d anillos" % [stage_num, run.rings, run.ring_goal])
	return _result(errors)


func test_recorrido_completo_septima_esmeralda_hyper_y_super() -> Variant:
	var prev := _begin()
	var errors: Array = []
	for form_entry in [
		["HYPER", UserSettings.DoomsdayForm.HYPER],
		["SUPER", UserSettings.DoomsdayForm.SUPER],
	]:
		var label := String(form_entry[0])
		UserSettings.active().doomsday_form = int(form_entry[1])
		GameProgress.force_debug_build = false
		_remove_temp()
		SaveStore.load_saves()
		EmeraldTrip.reset()
		EmeraldTrip.auto_change_scene = false

		SaveStore.new_game(1, CharacterCatalog.ID_SONIC)
		SaveStore.update_progress({
			"zone_id": "final_fall",
			"act_index": 0,
			"lives": 4,
			"score": 2000,
			"emeralds": _flags(6),
		})
		SaveStore.start_session(1)
		MenuRoutes.register_act_launch(FF1, CharacterCatalog.ID_SONIC)

		# 1. Acto con 6 esmeraldas: el anillo gigante lleva a la fase 7.
		var act := _ready_scene(FF1)
		var departure := act.get_node_or_null(EmeraldDeparture.NODE_NAME) as EmeraldDeparture
		if departure == null:
			errors.append("%s: el acto no monta EmeraldDeparture con 6 esmeraldas" % label)
			act.free()
			continue
		_expect(errors, "%s: 6 esmeraldas iniciales" % label, act.level.save_state.emeralds, 6)
		_expect(errors, "%s: aún no tiene todas" % label, act.level.save_state.has_all_emeralds(), false)
		var first_ring: GiantRing = act.level.giant_rings[0]
		_touch_ring(act, first_ring)
		_expect(errors, "%s: captura en anillo" % label, act.level.is_captured(act.player), true)
		_expect(errors, "%s: billete fase 7" % label,
				EmeraldTrip.ticket.stage if EmeraldTrip.ticket != null else 0, 7)
		for _i in C.DEPART_CHANGE_TICK:
			departure.step()
		_expect(errors, "%s: pasa a Hidden Palace" % label, EmeraldTrip.requested_scene, EmeraldTrip.PALACE_SCENE)
		act.free()

		# 2. Hidden Palace activa el pedestal 7 y lleva a la fase especial.
		var palace := _ready_scene(EmeraldTrip.PALACE_SCENE)
		_expect(errors, "%s: pedestal 7" % label, palace.room.active_stage(), 7)
		palace.room.stage_chosen.emit(7)
		_expect(errors, "%s: pasa a fase especial" % label, EmeraldTrip.requested_scene, EmeraldTrip.STAGE_SCENE)
		palace.free()

		# 3. Fase 7 ganada: resultados con las 7 y vuelta al acto.
		var stage := (load(EmeraldTrip.STAGE_SCENE) as PackedScene).instantiate() as SpecialStage
		stage.auto_step = false
		stage.input_source = _NullInput.new()
		EmeraldTrip.enter_stage(stage, VIEW, PackedStringArray())
		_expect(errors, "%s: fase abierta 7" % label, stage.stage_number, 7)
		stage.results.start(7, PhysicsConstants.CHARACTER_SONIC, 150, true, stage.owned_emeralds)
		stage.owned_emeralds = stage.results.owned_after.duplicate()
		stage.results_view.sync()
		for _i in 1200:
			stage.results.step()
			stage.results_view.sync()
			if stage.results.completed:
				break
		_expect(errors, "%s: resultados all_seven_owned" % label, stage.results.all_seven_owned, true)
		_expect(errors, "%s: resultados super_message_active" % label, stage.results.super_message_active, true)
		_expect(errors, "%s: vuelve al acto" % label, EmeraldTrip.requested_scene, FF1)
		stage.free()

		# 4. De vuelta en el acto: has_all_emeralds() == true y el siguiente anillo da 50 anillos.
		var back := _ready_scene(FF1)
		_expect(errors, "%s: has_all_emeralds al volver" % label, back.level.save_state.has_all_emeralds(), true)
		_expect(errors, "%s: 7 esmeraldas al volver" % label, back.level.save_state.emeralds, 7)
		var next_ring: GiantRing = null
		for r: GiantRing in back.level.giant_rings:
			if r.active:
				next_ring = r
				break
		if next_ring == null:
			errors.append("%s: no queda otro anillo gigante activo al volver" % label)
		else:
			var rings_before: int = back.player.rings
			_touch_ring(back, next_ring)
			_expect(errors, "%s: no captura con 7" % label, back.level.is_captured(back.player), false)
			_expect(errors, "%s: da 50 anillos" % label, back.player.rings - rings_before,
					PhysicsConstants.GIANT_RING_BONUS_RINGS)
			_expect(errors, "%s: sin billete nuevo" % label, EmeraldTrip.ticket, null)
		back.free()

	_end(prev)
	return _result(errors)
