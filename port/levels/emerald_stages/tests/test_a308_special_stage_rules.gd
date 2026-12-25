extends RefCounted
## A308: Pruebas de simulación de las fases especiales (reglas, factor 1,2,
## personaje, pistas, anillos, bombas, controles, 7 fases completas y determinismo).

const C := preload("res://levels/emerald_stages/special_stage_constants.gd")


class ScriptedInput extends InputSource:
	var frames: Array[InputState] = []
	var idx: int = 0
	var default_state: InputState = InputState.new()

	func poll() -> InputState:
		if idx < frames.size():
			var s := frames[idx]
			idx += 1
			return s
		return default_state


class AutopilotInput extends InputSource:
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

		# Huir de pista que va a desaparecer.
		if r.track == C.TRACK_BOTTOM and (rd.bottom_destroying or not rd.bottom_solid) and rd.top_present and r.grounded:
			want_up = true
		elif r.track == C.TRACK_TOP and (rd.top_destroying or not rd.top_present) and rd.bottom_solid and r.grounded:
			want_down = true

		# Decidir pista: cambiar con antelación hacia la pista con anillos próximos,
		# evitando aterrizar sobre una bomba en la otra pista.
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

		# Esquive de bombas: saltar toda bomba cercana en nuestra pista.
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

	func _find_safe_x(track: int, pref_x: float) -> float:
		var candidates := [160.0, 80.0, 240.0, 45.0, 275.0]
		var best_x := -1.0
		var best_dist := 9999.0
		for cx in candidates:
			var ok := true
			for b in run.objects.bombs:
				if int(b["track"]) != track:
					continue
				var d := float(b["depth"])
				if d < 50.0 or d > 210.0:
					continue
				if absf(_bomb_contact_x(b) - cx) < 42.0:
					ok = false
					break
			if ok and absf(cx - pref_x) < best_dist:
				best_dist = absf(cx - pref_x)
				best_x = cx
		return best_x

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


func _advance_to_running(run: SpecialStageRun) -> void:
	var safety := 0
	while not run.running and safety < 300:
		run.tick()
		safety += 1


func test_speed_factor_constant_and_continuous_scaling() -> Variant:
	if not is_equal_approx(C.SPEED_FACTOR, 1.2):
		return "SPEED_FACTOR esperado 1.2, obtenido %s" % str(C.SPEED_FACTOR)

	# Comparar salto sostenido a 1.0 vs 1.2: misma altura máxima y mismo arco en distancia.
	var inp1 := ScriptedInput.new()
	var inp2 := ScriptedInput.new()
	var run1 := SpecialStageRun.new()
	var run2 := SpecialStageRun.new()
	run1.setup(1, inp1, 7, 1.0)
	run2.setup(1, inp2, 7, C.SPEED_FACTOR)
	_advance_to_running(run1)
	_advance_to_running(run2)

	if absf(run1.course_distance - run2.course_distance) > 0.25:
		return "Distancia tras intro difiere entre 1.0 (%.3f) y 1.2 (%.3f)" % [run1.course_distance, run2.course_distance]

	inp1.frames.append(InputState.make(false, true, false, false, true, true))
	inp2.frames.append(InputState.make(false, true, false, false, true, true))
	inp1.default_state = InputState.make(false, true, false, false, false, true)
	inp2.default_state = InputState.make(false, true, false, false, false, true)

	var min_y1 := run1.runner.y
	var min_y2 := run2.runner.y
	var start_d1 := run1.course_distance
	var start_d2 := run2.course_distance
	var ticks1 := 0
	var ticks2 := 0
	for _i in 120:
		run1.tick()
		ticks1 += 1
		min_y1 = minf(min_y1, run1.runner.y)
		if run1.runner.grounded:
			break
	for _i in 120:
		run2.tick()
		ticks2 += 1
		min_y2 = minf(min_y2, run2.runner.y)
		if run2.runner.grounded:
			break

	var height1 := C.BOTTOM_GROUND_Y - min_y1
	var height2 := C.BOTTOM_GROUND_Y - min_y2
	if absf(height1 - height2) > 1.5:
		return "Altura de salto difiere entre 1.0 (%.2f) y 1.2 (%.2f)" % [height1, height2]
	if ticks2 >= ticks1:
		return "A 1.2x el salto debería tardar menos ticks reales (%d vs %d)" % [ticks2, ticks1]
	var ratio := float(ticks1) / float(ticks2)
	if absf(ratio - C.SPEED_FACTOR) > 0.12:
		return "Razón de ticks de salto %.3f lejos de %.2f" % [ratio, C.SPEED_FACTOR]
	var air_dist1 := run1.course_distance - start_d1
	var air_dist2 := run2.course_distance - start_d2
	if absf(air_dist1 - air_dist2) > 0.25:
		return "Distancia de pista en salto difiere: %.3f vs %.3f" % [air_dist1, air_dist2]
	if absf(run1.runner.x - run2.runner.x) > 3.0:
		return "Desplazamiento lateral en salto difiere: %.2f vs %.2f" % [run1.runner.x, run2.runner.x]

	# Verificar que los avisos de texto conservan su duración en tiempo real (1.0 vs 1.2).
	var rd1 := SpecialStageRoads.new()
	var rd2 := SpecialStageRoads.new()
	rd1.reset(false)
	rd2.reset(false)
	rd1.show_ring_goal_notice(0)
	rd2.show_ring_goal_notice(0)
	var nt1 := 0
	var nt2 := 0
	while rd1.ring_goal_notice_active and nt1 < 250:
		rd1.step(1.0)
		nt1 += 1
	while rd2.ring_goal_notice_active and nt2 < 250:
		rd2.step(C.SPEED_FACTOR)
		nt2 += 1
	if nt1 != nt2 or nt1 < 120:
		return "Aviso de texto no conservó duración real: 1.0=%d, 1.2=%d" % [nt1, nt2]
	return true


func test_character_lateral_bounds_and_double_tap_dash() -> Variant:
	var inp := ScriptedInput.new()
	var run := SpecialStageRun.new()
	run.setup(1, inp, 1, 1.0)
	_advance_to_running(run)

	# Mover a la derecha hasta tope 280.
	inp.default_state = InputState.make(false, true)
	for _i in 90:
		run.tick()
	if not is_equal_approx(run.runner.x, C.PLAYER_MAX_X):
		return "Tope derecho falló: x=%.2f" % run.runner.x

	# Mover a la izquierda hasta tope 40.
	inp.default_state = InputState.make(true, false)
	for _i in 150:
		run.tick()
	if not is_equal_approx(run.runner.x, C.PLAYER_MIN_X):
		return "Tope izquierdo falló: x=%.2f" % run.runner.x

	# Doble toque derecho (#417-#424): primer toque, esperar 4 ticks, segundo toque => vx = 5.0.
	inp.default_state = InputState.new()
	for _i in 20:
		run.tick()
	inp.frames.clear()
	inp.idx = 0
	inp.frames.append(InputState.make(false, true))
	for _i in 4:
		inp.frames.append(InputState.new())
	inp.frames.append(InputState.make(false, true))
	var max_vx := 0.0
	for _i in 6:
		run.tick()
		max_vx = maxf(max_vx, run.runner.vx)
	if max_vx < 4.5:
		return "Doble toque lateral (#417-#424) no dio impulso: max_vx=%.2f" % max_vx
	return true


func test_jump_hold_vs_short_and_track_switch() -> Variant:
	var inp_hold := ScriptedInput.new()
	var inp_tap := ScriptedInput.new()
	var r_hold := SpecialStageRun.new()
	var r_tap := SpecialStageRun.new()
	r_hold.setup(3, inp_hold, 1, C.SPEED_FACTOR)
	r_tap.setup(3, inp_tap, 1, C.SPEED_FACTOR)
	_advance_to_running(r_hold)
	_advance_to_running(r_tap)

	inp_hold.frames.append(InputState.make(false, false, false, false, true, true))
	inp_hold.default_state = InputState.make(false, false, false, false, false, true)
	inp_tap.frames.append(InputState.make(false, false, false, false, true, false))
	inp_tap.default_state = InputState.new()

	var min_hold := C.BOTTOM_GROUND_Y
	var min_tap := C.BOTTOM_GROUND_Y
	for _i in 80:
		r_hold.tick()
		r_tap.tick()
		min_hold = minf(min_hold, r_hold.runner.y)
		min_tap = minf(min_tap, r_tap.runner.y)
	if min_hold >= min_tap - 10.0:
		return "Salto mantenido (%.2f) debe ser más alto que corto (%.2f)" % [min_hold, min_tap]

	# Fase 3 empieza con pista superior presente: cambiar arriba y volver abajo.
	var sounds: Array[String] = []
	r_tap.sound_requested.connect(func(sid: String) -> void: sounds.append(sid))
	inp_tap.frames.clear()
	inp_tap.idx = 0
	inp_tap.frames.append(InputState.make(false, false, true, false))
	inp_tap.default_state = InputState.new()
	for _i in 60:
		r_tap.tick()
	if r_tap.runner.track != C.TRACK_TOP or not r_tap.runner.grounded:
		return "No llegó a pista superior: track=%d grounded=%s y=%.2f" % [r_tap.runner.track, str(r_tap.runner.grounded), r_tap.runner.y]
	if not is_equal_approx(r_tap.runner.y, C.TOP_GROUND_Y):
		return "Y en pista superior incorrecta: %.2f" % r_tap.runner.y
	if not sounds.has("track_switch"):
		return "No emitió señal de sonido track_switch"

	inp_tap.frames.clear()
	inp_tap.idx = 0
	inp_tap.frames.append(InputState.make(false, false, false, true))
	for _i in 60:
		r_tap.tick()
	if r_tap.runner.track != C.TRACK_BOTTOM or not r_tap.runner.grounded:
		return "No regresó a pista inferior: track=%d grounded=%s" % [r_tap.runner.track, str(r_tap.runner.grounded)]
	return true


func test_stage3_defect_5rbc_and_single_fire_bombs() -> Variant:
	var s3 := SpecialStageData.get_stage(3)
	var markers: Array = s3["markers"]
	var found_5rbc := false
	for m_var in markers:
		var m: Dictionary = m_var
		if String(m.get("type", "")) == "5RBC" and is_equal_approx(float(m.get("x", 0)), 465.0) and is_equal_approx(float(m.get("y", 0)), 227.0):
			found_5rbc = true
			break
	if not found_5rbc:
		return "El marcador 5RBC (465,227) de fase 3 no fue incluido"

	# BRowBottomAll 2 y TopSidesBombs deben crear exactamente 4 bombas una sola vez.
	var objs := SpecialStageObjects.new()
	objs.reset()
	objs.trigger_marker_spawns(SpecialStageData.get_marker_rule("BRowBottomAll 2"), 0.0)
	if objs.bombs.size() != 4:
		return "BRowBottomAll 2 creó %d bombas, esperadas 4" % objs.bombs.size()
	objs.trigger_marker_spawns(SpecialStageData.get_marker_rule("TopSidesBombs"), 0.0)
	if objs.bombs.size() != 8:
		return "TopSidesBombs no creó exactamente 4 bombas: total=%d" % objs.bombs.size()
	return true


func test_roads_disappear_and_fall_into_void() -> Variant:
	# Fase 4 tiene destroybottomroad: si el jugador no cambia a pista superior, cae al vacío.
	var inp := ScriptedInput.new()
	var run := SpecialStageRun.new()
	run.setup(4, inp, 1, C.SPEED_FACTOR)
	var sounds: Array[String] = []
	var road_events: Array[String] = []
	run.sound_requested.connect(func(sid: String) -> void: sounds.append(sid))
	run.road_state_changed.connect(func(t: int, st: String) -> void: road_events.append("%d:%s" % [t, st]))

	# Dar anillos suficientes para pasar los controles de anillos y llegar al tramo sin pista.
	run.rings = 200
	for _i in 6000:
		run.tick()
		if run.finished:
			break
	if not run.finished or run.outcome != "fail_fall":
		return "Esperado fail_fall al quedarse sin pista en fase 4, obtenido finished=%s outcome=%s" % [str(run.finished), run.outcome]
	if not sounds.has("fall_void"):
		return "Faltó señal de sonido fall_void"
	if not road_events.has("0:warning") or not road_events.has("0:absent"):
		return "Faltaron señales de pista inferior desapareciendo: %s" % str(road_events)
	return true


func test_bomb_hit_loses_rings_and_clears_perfect() -> Variant:
	var inp := ScriptedInput.new()
	var run := SpecialStageRun.new()
	run.setup(1, inp, 42, C.SPEED_FACTOR)
	_advance_to_running(run)
	run.rings = 12
	var hits: Array = []
	var sounds: Array[String] = []
	run.bomb_hit.connect(func(_x: float, _y: float, _t: int, lost: int, exps: Array) -> void:
		hits.append({"lost": lost, "exps": exps})
	)
	run.sound_requested.connect(func(sid: String) -> void: sounds.append(sid))

	# Inyectar bomba central en ventana de contacto.
	run.objects.bombs.append({
		"id": 999,
		"is_row": false,
		"lane": C.LANE_CENTER,
		"track": C.TRACK_BOTTOM,
		"depth": 160.0,
		"x": C.OBJ_CENTER_X,
		"y": C.BOTTOM_GROUND_Y,
		"scale": 1.4,
	})
	run.tick()
	if hits.size() != 1:
		return "Esperado 1 golpe de bomba, registrados %d" % hits.size()
	if int(hits[0]["lost"]) != C.MAX_RINGS_LOST_PER_HIT or run.rings != 7:
		return "Pérdida de anillos incorrecta: lost=%d rings=%d" % [int(hits[0]["lost"]), run.rings]
	if run.is_perfect():
		return "is_perfect() debería ser false tras golpe de bomba"
	if run.objects.scattered_rings.size() != C.MAX_RINGS_LOST_PER_HIT:
		return "Esperados %d anillos dispersos, creados %d" % [C.MAX_RINGS_LOST_PER_HIT, run.objects.scattered_rings.size()]
	if not sounds.has("bomb_hit") or not sounds.has("lose_rings"):
		return "Faltan señales bomb_hit/lose_rings: %s" % str(sounds)
	return true


func test_all_ring_goals_and_perfect_flag_on_win() -> Variant:
	var expected_goals := [30, 50, 75, 100, 150, 200]
	var catalog_goals: Array[int] = []
	for m_type in ["Active object 44", "Active object 28", "Active object 29", "Active object 30", "Active object 31", "Active object 45"]:
		var rule := SpecialStageData.get_marker_rule(m_type)
		catalog_goals.append(int(rule.get("goal", 0)))
	if catalog_goals != expected_goals:
		return "Metas de anillos inesperadas: %s" % str(catalog_goals)

	# Llegar a la esmeralda sin golpe => Perfect = 10000; tras golpe => Perfect = 0.
	for with_hit in [false, true]:
		var run := SpecialStageRun.new()
		run.setup(1, ScriptedInput.new(), 1, C.SPEED_FACTOR)
		run.rings = 60
		if with_hit:
			run.runner.apply_hit()
		run.course_distance = run.finish_distance - 20.0
		while run._next_marker_idx < run._markers.size() and String(run._markers[run._next_marker_idx].get("type", "")) != "emeraldfinish":
			run._next_marker_idx += 1
		for _i in 600:
			run.tick()
			if run.finished:
				break
		if not run.finished or run.outcome != "win":
			return "No llegó a victoria con esmeralda (with_hit=%s)" % str(with_hit)
		var want_perf := 0 if with_hit else C.PERFECT_BONUS
		if run.perfect_bonus != want_perf:
			return "perfect_bonus esperado %d, obtenido %d (with_hit=%s)" % [want_perf, run.perfect_bonus, str(with_hit)]
	return true


func test_fail_each_ring_check() -> Variant:
	# Fallar control 1 (0 anillos en fase 1, meta 30).
	var run1 := SpecialStageRun.new()
	run1.setup(1, ScriptedInput.new(), 1, C.SPEED_FACTOR)
	var checks1: Array[bool] = []
	run1.ring_check_resolved.connect(func(passed: bool, _r: int, _g: int) -> void: checks1.append(passed))
	for _i in 3500:
		run1.tick()
		if run1.finished:
			break
	if not run1.finished or run1.outcome != "fail_rings" or checks1 != [false]:
		return "Control 1 no falló como debía: outcome=%s checks=%s" % [run1.outcome, str(checks1)]

	# Pasar control 1 (>= 30) y fallar control 2 (< 50) en fase 1.
	var run2 := SpecialStageRun.new()
	var pilot2 := AutopilotInput.new(run2)
	run2.setup(1, pilot2, 1, C.SPEED_FACTOR)
	var checks2: Array[bool] = []
	run2.ring_check_resolved.connect(func(passed: bool, _r: int, _g: int) -> void:
		checks2.append(passed)
	)
	var stopped_after_first := false
	for _i in 5000:
		run2.tick()
		if not stopped_after_first and checks2.size() == 1 and checks2[0]:
			stopped_after_first = true
			run2.rings = 30
			run2.input_source = ScriptedInput.new()
			pilot2.run = null
		if run2.finished:
			break
	pilot2.run = null
	if not run2.finished or run2.outcome != "fail_rings" or checks2 != [true, false]:
		return "Control 2 no falló tras pasar el 1: outcome=%s checks=%s rings=%d" % [run2.outcome, str(checks2), run2.rings]
	return true


func test_all_seven_stages_complete_with_autopilot() -> Variant:
	for stage_num in range(1, C.STAGE_COUNT + 1):
		var run := SpecialStageRun.new()
		var pilot := AutopilotInput.new(run)
		run.setup(stage_num, pilot, 100 + stage_num, C.SPEED_FACTOR)
		for _i in 9000:
			run.tick()
			if run.finished:
				break
		pilot.run = null
		if not run.finished or run.outcome != "win":
			return "Fase %d no completada con piloto automático: finished=%s outcome=%s rings=%d goal=%d dist=%.1f/%.1f" % [
				stage_num, str(run.finished), run.outcome, run.rings, run.ring_goal, run.course_distance, run.finish_distance
			]
		if run.ring_bonus != run.rings * C.RING_BONUS_MULT:
			return "Fase %d ring_bonus incorrecto: %d" % [stage_num, run.ring_bonus]
		var expected_perfect := C.PERFECT_BONUS if run.is_perfect() else 0
		if run.perfect_bonus != expected_perfect:
			return "Fase %d perfect_bonus incorrecto: %d vs %d" % [stage_num, run.perfect_bonus, expected_perfect]
	return true


func test_determinism_same_input_same_result() -> Variant:
	var results: Array[Dictionary] = []
	for _attempt in 2:
		var run := SpecialStageRun.new()
		var pilot := AutopilotInput.new(run)
		run.setup(4, pilot, 2026, C.SPEED_FACTOR)
		var sig_log: Array[String] = []
		run.sound_requested.connect(func(sid: String) -> void: sig_log.append(sid))
		run.bomb_hit.connect(func(x: float, y: float, _t: int, lost: int, exps: Array) -> void:
			sig_log.append("hit:%.2f:%.2f:%d:%s" % [x, y, lost, str(exps)])
		)
		for _i in 9000:
			run.tick()
			if run.finished:
				break
		pilot.run = null
		results.append({
			"outcome": run.outcome,
			"rings": run.rings,
			"ticks": run.tick_count,
			"x": run.runner.x,
			"y": run.runner.y,
			"perfect": run.is_perfect(),
			"sigs": sig_log,
		})
	if results[0] != results[1]:
		return "Simulación no determinista: %s != %s" % [str(results[0]), str(results[1])]
	return true
