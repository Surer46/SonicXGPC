extends RefCounted
## Bloque A16: disparadores (kind "trigger") de Final Fall.

const C = preload("res://engine/physics_constants.gd")
const H = preload("res://engine/tests/helpers.gd")
const LEVEL_SCENE := preload("res://engine/simulation/level/level.tscn")


class _CountingHoldInput extends InputSource:
	var poll_count := 0
	var hold_left := false
	var hold_right := false
	var hold_jump := false
	var _jump_was_held := false

	func poll() -> InputState:
		poll_count += 1
		var s := InputState.new()
		s.left = hold_left
		s.right = hold_right
		s.jump_held = hold_jump
		s.jump_pressed = s.jump_held and not _jump_was_held
		_jump_was_held = s.jump_held
		return s


static func _make_level(frame_idx: int = C.FRAME_FINAL_FALL_1) -> Level:
	var lv: Level = LEVEL_SCENE.instantiate()
	lv.zone = H.ff_rules(2 if frame_idx == C.FRAME_FINAL_FALL_2 else 1)
	lv.screen_size_override = Vector2i(320, 224)
	lv.load_map(H.flat_floor_map(), null, frame_idx)
	return lv


# --- Paso 2: estado de fondo para A17 (bg_*) ----------------------------------

func test_bg_ff1_cambia_en_tick_exacto_y_no_fuera() -> Variant:
	var lv := _make_level(C.FRAME_FINAL_FALL_1)
	var p := lv.add_player(ReplayInput.new(), 100, 100)
	var lt := LevelTriggers.new()
	var events := []
	lt.background_changed.connect(func(st: int) -> void: events.append(st))
	# Caja bg_inside: [200, 218) x [80, 204). Con Player 28x28 (centro +/-14),
	# en x = 186 la caja del jugador es [172, 200) -> NO solapa; en x = 187 es
	# [173, 201) -> SÍ solapa.
	var t_in := LevelTriggers.Trigger.create(1, "inside", "bg_inside", Rect2i(200, 80, 18, 124))
	var t_out := LevelTriggers.Trigger.create(2, "outside", "bg_outside", Rect2i(300, 80, 18, 124))
	var t_in2 := LevelTriggers.Trigger.create(3, "inside 2", "bg_inside_2", Rect2i(400, 80, 86, 124))
	lt.setup([t_in, t_out, t_in2], H.ff_rules(1))

	# Fuera de la caja (borde exacto x = 186): no cambia.
	p.set_pixel_position(186, 100)
	lt.step(lv)
	if lt.background_state != 0 or events.size() != 0:
		lv.free()
		return "fuera de la caja cambió: st=%d events=%s" % [lt.background_state, str(events)]

	# Entra en bg_inside en el tick exacto (x = 187).
	p.set_pixel_position(187, 100)
	lt.step(lv)
	if lt.background_state != 1 or events != [1]:
		lv.free()
		return "al entrar a bg_inside: st=%d events=%s" % [lt.background_state, str(events)]

	# Sigue dentro: no repite señal.
	lt.step(lv)
	if events != [1]:
		lv.free()
		return "repitió señal sin cambio: %s" % str(events)

	# Sale a bg_outside -> vuelve a 0.
	p.set_pixel_position(305, 100)
	lt.step(lv)
	if lt.background_state != 0 or events != [1, 0]:
		lv.free()
		return "al entrar a bg_outside: st=%d events=%s" % [lt.background_state, str(events)]

	# Entra en bg_inside_2 -> 1.
	p.set_pixel_position(410, 100)
	lt.step(lv)
	lv.free()
	if lt.background_state != 1 or events != [1, 0, 1]:
		return "al entrar a bg_inside_2: st=%d events=%s" % [lt.background_state, str(events)]
	return true


func test_bg_ff2_valores_distintos_por_acto() -> Variant:
	var lv := _make_level(C.FRAME_FINAL_FALL_2)
	var p := lv.add_player(ReplayInput.new(), 100, 100)
	var lt := LevelTriggers.new()
	var events := []
	lt.background_changed.connect(func(st: int) -> void: events.append(st))
	lt.setup([
		LevelTriggers.Trigger.create(1, "outside 2", "bg_outside_2", Rect2i(200, 80, 18, 124)),
		LevelTriggers.Trigger.create(2, "outside", "bg_outside", Rect2i(300, 80, 18, 124)),
		LevelTriggers.Trigger.create(3, "inside", "bg_inside", Rect2i(400, 80, 18, 124)),
		LevelTriggers.Trigger.create(4, "inside 2", "bg_inside_2", Rect2i(500, 80, 18, 124)),
	], H.ff_rules(2))

	# Acto 2 (#2186-#2189): outside -> 1, inside -> 2, outside 2 -> 0, inside 2 -> 2.
	p.set_pixel_position(305, 100)
	lt.step(lv)
	p.set_pixel_position(405, 100)
	lt.step(lv)
	p.set_pixel_position(205, 100)
	lt.step(lv)
	p.set_pixel_position(505, 100)
	lt.step(lv)
	lv.free()
	if lt.background_state != 2 or events != [1, 2, 0, 2]:
		return "Acto 2 bg_* esperado [1, 2, 0, 2], obtenido st=%d events=%s" % [lt.background_state, str(events)]
	return true


func test_bg_dos_jugadores_evaluados_en_orden() -> Variant:
	var lv := _make_level(C.FRAME_FINAL_FALL_1)
	var p1 := lv.add_player(ReplayInput.new(), 100, 100)
	var p2 := lv.add_player(ReplayInput.new(), 100, 100)
	var lt := LevelTriggers.new()
	var events := []
	lt.background_changed.connect(func(st: int) -> void: events.append(st))
	lt.setup([
		LevelTriggers.Trigger.create(1, "inside", "bg_inside", Rect2i(200, 80, 18, 124)),
		LevelTriggers.Trigger.create(2, "outside", "bg_outside", Rect2i(300, 80, 18, 124)),
	], H.ff_rules(1))

	# Solo P2 entra a bg_inside -> cambia a 1.
	p2.set_pixel_position(205, 100)
	lt.step(lv)
	if lt.background_state != 1 or events != [1]:
		lv.free()
		return "P2 en bg_inside: st=%d events=%s" % [lt.background_state, str(events)]

	# P1 en bg_inside y P2 en bg_outside: se evalúan por separado en orden
	# (P1 -> 1, P2 -> 0), gana el último jugador evaluado.
	p1.set_pixel_position(205, 100)
	p2.set_pixel_position(305, 100)
	lt.step(lv)
	lv.free()
	if lt.background_state != 0 or events != [1, 0]:
		return "P1 inside + P2 outside: st=%d events=%s" % [lt.background_state, str(events)]
	return true


# --- Paso 3: disparadores de juego A16 ----------------------------------------

func test_fall_intro_bloquea_y_desbloquea_control_y_ignora_knuckles() -> Variant:
	var lv := _make_level(C.FRAME_FINAL_FALL_1)
	var inp_sonic := ReplayInput.new()
	var sonic := lv.add_player(inp_sonic, 367, 100)
	var inp_knux := ReplayInput.new()
	var knux := lv.add_player(inp_knux, 367, 100)
	var cm := CharacterMoves.new()
	cm.id = C.CHARACTER_KNUCKLES
	knux.character = cm

	var lt := LevelTriggers.new()
	var log := []
	lt.fall_intro_changed.connect(func(p: Player, locked: bool) -> void:
		log.append([p == sonic, locked])
	)
	# Cajas exactas de act1.json: Active 5 (352, -957, 32, 2950) y FlagAllowXto1 (240, 1987, 447, 32).
	lt.setup([
		LevelTriggers.Trigger.create(15, "Active 5", "fall_intro_lock", Rect2i(352, -957, 32, 2950)),
		LevelTriggers.Trigger.create(258, "FlagAllowXto1", "fall_intro_unlock", Rect2i(240, 1987, 447, 32)),
	], H.ff_rules(1))

	# Tick 1: Sonic dentro de Active 5 -> bloqueado; Knuckles ignorado (#2214).
	lt.step(lv)
	if not lt.is_player_intro_locked(sonic) or lt.is_player_intro_locked(knux):
		lv.free()
		return "lock inicial: sonic=%s knux=%s" % [str(lt.is_player_intro_locked(sonic)), str(lt.is_player_intro_locked(knux))]
	if sonic.input_source == inp_sonic or knux.input_source != inp_knux:
		lv.free()
		return "input_source tras lock incorrecto"

	# Sonic aterriza en y = 1968 (borde inferior sensor = 1968 + 20 = 1988 > 1987) -> desbloquea (#2391).
	sonic.set_pixel_position(381, 1968)
	lt.step(lv)
	if lt.is_player_intro_locked(sonic) or sonic.input_source != inp_sonic:
		lv.free()
		return "no desbloqueó al tocar FlagAllowXto1"

	# Volver a entrar en Active 5 tras desbloquear: ya no vuelve a bloquear (una sola vez).
	sonic.set_pixel_position(367, 100)
	lt.step(lv)
	var still_locked := lt.is_player_intro_locked(sonic)
	lv.free()
	if still_locked or log != [[true, true], [true, false]]:
		return "re-bloqueó o señales inesperadas: %s" % str(log)
	return true


func test_zone_secret_una_sola_vez_y_sonido_por_acto() -> Variant:
	var lv := _make_level(C.FRAME_FINAL_FALL_1)
	var p := lv.add_player(ReplayInput.new(), 50, 100)
	var lt := LevelTriggers.new()
	var found := []
	var sounds := []
	lt.zone_secret_found.connect(func(pl: Player, tid: int) -> void: found.append([pl == p, tid]))
	lt.sound_requested.connect(func(s: String) -> void: sounds.append(s))
	lt.setup([
		LevelTriggers.Trigger.create(5, "Secret Sensor", "zone_secret", Rect2i(200, 80, 32, 421)),
	], H.ff_rules(1))

	# Fuera: no dispara.
	p.set_pixel_position(186, 100)
	lt.step(lv)
	if lt.secret_discovered or not found.is_empty():
		lv.free()
		return "disparó fuera de Secret Sensor"

	# Dentro: dispara una sola vez con Sample('54').
	p.set_pixel_position(187, 100)
	lt.step(lv)
	lt.step(lv)
	if not lt.secret_discovered or found != [[true, 5]] or sounds != ["54"]:
		lv.free()
		return "Acto 1 secret: disc=%s found=%s sounds=%s" % [str(lt.secret_discovered), str(found), str(sounds)]

	# Acto 2 usa Sample('Secret!').
	sounds.clear()
	found.clear()
	lt.setup([
		LevelTriggers.Trigger.create(1, "Secret Sensor", "zone_secret", Rect2i(200, 80, 32, 421)),
	], H.ff_rules(2))
	lt.step(lv)
	lv.free()
	if sounds != ["Secret!"] or found != [[true, 1]]:
		return "Acto 2 secret: found=%s sounds=%s" % [str(found), str(sounds)]
	return true


func test_knuckles_spring_filter_solo_con_knuckles() -> Variant:
	var lv := _make_level(C.FRAME_FINAL_FALL_1)
	var p := lv.add_player(ReplayInput.new(), 100, 100)
	var s_target := Spring.create(311, "RedSpring_Up 2", 4460, 2235, "red", "up")
	var s_other_name := Spring.create(312, "YellowSpring_Up", 4460, 2235, "yellow", "up")
	var s_other := Spring.create(202, "RedSpring_Up 2", 1724, 1706, "red", "up")
	lv.set_objects([], [], [s_target, s_other_name, s_other])

	var lt := LevelTriggers.new()
	var filtered := []
	lt.spring_filtered.connect(func(s: Spring, tid: int) -> void: filtered.append([s.id, tid]))
	# Caja exacta de act1.json id 304: pos (4437, 2218), img 825 43x56 hs (-2, -4) -> (4439, 2222, 43, 56).
	lt.setup([
		LevelTriggers.Trigger.create(304, "knuckles destroy", "knuckles_spring_filter", Rect2i(4439, 2222, 43, 56)),
	], H.ff_rules(1))

	# Con Sonic: no borra ningún resorte.
	lt.step(lv)
	if lv.springs.size() != 3 or not filtered.is_empty():
		lv.free()
		return "filtró resorte con Sonic: springs=%d filtered=%s" % [lv.springs.size(), str(filtered)]

	# Con Knuckles: borra solo el RedSpring_Up 2 que solapa (311); conserva
	# YellowSpring_Up solapando la misma caja (312) y el RedSpring_Up 2 lejano (202).
	var cm := CharacterMoves.new()
	cm.id = C.CHARACTER_KNUCKLES
	p.character = cm
	lt.step(lv)
	var rem_ids := []
	for s: Spring in lv.springs:
		rem_ids.append(s.id)
	lv.free()
	if rem_ids != [312, 202] or filtered != [[311, 304]]:
		return "con Knuckles esperado rem=[312, 202] filtered=[[311,304]], obtenido rem=%s filtered=%s" % [str(rem_ids), str(filtered)]
	return true


# --- Paso 4: integración con act1.json, act2.json y Level ---------------------

static func _count_trigger_types(list: Array) -> Dictionary:
	var d := {}
	for t: LevelTriggers.Trigger in list:
		d[t.trigger_type] = int(d.get(t.trigger_type, 0)) + 1
	return d


func test_carga_real_disparadores_act1_y_act2() -> Variant:
	var res1 := ObjectLoader.load_layout("res://assets/final_fall/layout/act1.json",
		C.CHARACTER_SONIC, H.ff_rules(1).trigger_types)
	if not res1.ok:
		return "act1.json no cargó"
	var want1 := {
		"fall_intro_lock": 1,
		"fall_intro_unlock": 1,
		"bg_outside": 3,
		"bg_inside": 3,
		"bg_inside_2": 1,
		"knuckles_spring_filter": 1,
		# A19a: disparadores de la arena de Fang.
		"fang_boss_start": 1,
		"fang_boss_stop": 1,
		"fang_limit_left": 1,
		"fang_limit_right": 1,
		"fang_boss_floor": 1,
		"fang_hitbox": 1,
	}
	var got1 := _count_trigger_types(res1.triggers)
	if got1 != want1 or res1.triggers.size() != 16:
		return "act1 triggers: %s (esperado %s)" % [str(got1), str(want1)]

	# Verificar Rect2i reales de 3 disparadores de act1.json (pos - hotspot, w, h):
	# - id 15 (Active 5): (367, 424) - (15, 1381), 32x2950 -> (352, -957, 32, 2950)
	# - id 258 (FlagAllowXto1): (449, 2002) - (209, 15), 447x32 -> (240, 1987, 447, 32)
	# - id 304 (knuckles destroy): (4437, 2218) - (-2, -4), 43x56 -> (4439, 2222, 43, 56)
	var by_id1 := {}
	for t: LevelTriggers.Trigger in res1.triggers:
		by_id1[t.id] = t
	var want_rects := {
		15: Rect2i(352, -957, 32, 2950),
		258: Rect2i(240, 1987, 447, 32),
		304: Rect2i(4439, 2222, 43, 56),
	}
	for tid: int in want_rects:
		if not by_id1.has(tid):
			return "act1 falta trigger id %d" % tid
		var tr: LevelTriggers.Trigger = by_id1[tid]
		if tr.rect != want_rects[tid]:
			return "act1 trigger id %d rect=%s (esperado %s)" % [tid, str(tr.rect), str(want_rects[tid])]

	var res2 := ObjectLoader.load_layout("res://assets/final_fall/layout/act2.json")
	if not res2.ok:
		return "act2.json no cargó"
	var want2 := {
		"bg_outside_2": 1,
		"bg_inside_2": 1,
		"bg_outside": 3,
		"bg_inside": 2,
		"knuckles_spring_filter": 1,
	}
	var got2 := _count_trigger_types(res2.triggers)
	if got2 != want2 or res2.triggers.size() != 8:
		return "act2 triggers: %s (esperado %s)" % [str(got2), str(want2)]
	return true


func test_integracion_level_caida_act1_y_respawn() -> Variant:
	var lv: Level = LEVEL_SCENE.instantiate()
	lv.screen_size_override = Vector2i(320, 224)
	lv.load_level(
		"res://assets/final_fall/collision/act1.json",
		"res://assets/water/water.json",
		C.FRAME_FINAL_FALL_1,
		H.apply_ff_zone(lv, 1),
		"res://assets/final_fall/layout/act1.json"
	)
	var inp := ReplayInput.new()
	var p := lv.add_start_player(inp)
	# Tick 1: Sonic en (381, -915) cae dentro de Active 5 -> queda bloqueado.
	lv.tick()
	if not lv.triggers.is_player_intro_locked(p):
		lv.free()
		return "no bloqueó al caer en tick 1"
	# Avanzar hasta el aterrizaje (frame 219): debe desbloquearse y restaurar inp.
	for _i in range(218):
		lv.tick()
	var unlocked := not lv.triggers.is_player_intro_locked(p) and p.input_source == inp
	if not unlocked:
		lv.free()
		return "no desbloqueó al aterrizar en frame 219"

	# Simular que el jugador entró en bg_inside (bg = 1), muere sin checkpoint y reaparece en (381, -915).
	lv.triggers._set_background_state(1)
	PlayerHealth.kill(p)
	var respawned := false
	for _i in range(400):
		lv.tick()
		if not p.dead and not p.gone:
			respawned = true
			break
	if not respawned:
		lv.free()
		return "el jugador no reapareció tras morir"
	# Tras respawn en inicio (y = -915 <= 2814): bg debe volver a 0 y fall_intro_lock debe reactivarse.
	var bg_after := lv.triggers.background_state
	lv.tick()
	var relocked := lv.triggers.is_player_intro_locked(p)
	lv.free()
	if bg_after != 0:
		return "tras respawn en inicio (y=-915) bg esperado 0, obtenido %d" % bg_after
	if not relocked:
		return "tras respawn en inicio fall_intro_lock no volvió a bloquear"
	return true


func test_respawn_act1_fondo_segun_y_2814() -> Variant:
	var lv := _make_level(C.FRAME_FINAL_FALL_1)
	var p := lv.add_player(ReplayInput.new(), 100, 100)
	var lt := LevelTriggers.new()
	lt.setup([], H.ff_rules(1))
	lt.step(lv)
	if lt.background_state != 0:
		lv.free()
		return "estado inicial inesperado: %d" % lt.background_state

	# Respawn en Acto 1 por debajo de Y = 2814 (y = 2900) -> background = 1 desde el primer tick.
	p.set_pixel_position(100, 2900)
	lt.on_player_respawn(p)
	lt.step(lv)
	if lt.background_state != 1:
		lv.free()
		return "respawn bajo Y=2814 esperado bg=1, obtenido %d" % lt.background_state

	# Respawn en Acto 1 por encima de Y = 2814 (y = 2000) -> background = 0 desde el primer tick.
	p.set_pixel_position(100, 2000)
	lt.on_player_respawn(p)
	lt.step(lv)
	var bg_above := lt.background_state
	lv.free()
	if bg_above != 0:
		return "respawn sobre Y=2814 esperado bg=0, obtenido %d" % bg_above
	return true


func test_respawn_act2_reinicia_contador_2190() -> Variant:
	var lv := _make_level(C.FRAME_FINAL_FALL_2)
	var p := lv.add_player(ReplayInput.new(), 1698, 100)
	var lt := LevelTriggers.new()
	var t_in := LevelTriggers.Trigger.create(1, "inside", "bg_inside", Rect2i(1680, 80, 40, 40))
	lt.setup([t_in], H.ff_rules(2))
	# Simular que el nivel ya lleva 500 ticks y más de 30 ticks desde carga (independiente de level.tick_count).
	lv.tick_count = 500
	for _i in range(31):
		lt.step(lv)
	if lt.background_state != 2:
		lv.free()
		return "antes del respawn #2190 debía dejar de forzar 1 en tick 31 (bg_inside=2), obtenido %d" % lt.background_state

	# Respawn en Acto 2 con X > 1500: reinicia contador y vuelve a disparar #2190 durante 30 ticks.
	p.set_pixel_position(1698, 100)
	lt.on_player_respawn(p)
	if lt.background_state != 0:
		lv.free()
		return "tras respawn en Acto 2 bg esperado 0, obtenido %d" % lt.background_state

	# Durante los primeros 30 ticks tras el respawn #2190 fuerza 1 sobre bg_inside (2).
	for i in range(30):
		lv.tick_count += 1
		lt.step(lv)
		if lt.background_state != 1:
			lv.free()
			return "#2190 no disparó en tick %d tras respawn: bg=%d" % [i + 1, lt.background_state]

	# En el tick 31 tras el respawn deja de disparar y bg_inside (2) prevalece.
	lv.tick_count += 1
	lt.step(lv)
	var bg_31 := lt.background_state
	lv.free()
	if bg_31 != 2:
		return "#2190 siguió forzando en tick 31 tras respawn: esperado bg=2, obtenido %d" % bg_31
	return true


func test_fall_intro_locked_input_avanza_replay_y_hace_poll() -> Variant:
	# (a) ReplayInput de N ticks: tras 218 ticks bloqueados el cursor avanzó 218.
	var lv: Level = LEVEL_SCENE.instantiate()
	lv.screen_size_override = Vector2i(320, 224)
	lv.load_level(
		"res://assets/final_fall/collision/act1.json",
		"res://assets/water/water.json",
		C.FRAME_FINAL_FALL_1,
		H.apply_ff_zone(lv, 1),
		"res://assets/final_fall/layout/act1.json"
	)
	var inp := ReplayInput.new()
	var neutral := InputState.new()
	var hold_right := InputState.new()
	hold_right.right = true
	hold_right.jump_held = true
	hold_right.jump_pressed = true
	# Tick 1 neutro (antes del lock), ticks 2..219 con right+jump (218 ticks bloqueados),
	# tick 220 neutro (primer tick libre).
	inp.add(neutral, 1)
	inp.add(hold_right, 218)
	inp.add(neutral, 1)
	var p := lv.add_start_player(inp)
	# Tick 1: cae dentro de Active 5 -> bloquea al final del tick 1 (cursor == 1).
	lv.tick()
	if not lv.triggers.is_player_intro_locked(p) or inp.cursor != 1:
		var c0 := inp.cursor
		lv.free()
		return "tick 1: locked=%s cursor=%d" % [str(lv.triggers.is_player_intro_locked(p)), c0]
	var x_at_lock := p.pixel_x()
	# 218 ticks bloqueados hasta aterrizar en el tick 219.
	for _i in range(218):
		lv.tick()
	var cursor_after := inp.cursor
	var x_after := p.pixel_x()
	var xsp_after := p.xsp
	var unlocked := not lv.triggers.is_player_intro_locked(p) and p.input_source == inp
	lv.free()
	if not unlocked:
		return "no desbloqueó tras 218 ticks bloqueados"
	if cursor_after != 219:
		return "ReplayInput.cursor esperado 219 (1 + 218 bloqueados), obtenido %d" % cursor_after
	if x_after != x_at_lock or xsp_after != 0:
		return "la física no ignoró derecha durante el bloqueo: x=%d->%d xsp=%d" % [x_at_lock, x_after, xsp_after]
	return true


func test_fall_intro_fuente_falsa_un_poll_por_tick_y_sin_salto_espurio() -> Variant:
	# (b) Fuente falsa cuenta poll(): exactamente un poll por tick.
	# (c) Mantener salto durante todo el bloqueo no produce jump_pressed en el primer tick libre.
	var lv: Level = LEVEL_SCENE.instantiate()
	lv.screen_size_override = Vector2i(320, 224)
	lv.load_level(
		"res://assets/final_fall/collision/act1.json",
		"res://assets/water/water.json",
		C.FRAME_FINAL_FALL_1,
		H.apply_ff_zone(lv, 1),
		"res://assets/final_fall/layout/act1.json"
	)
	var inp := _CountingHoldInput.new()
	var p := lv.add_start_player(inp)
	# Tick 1 sin pulsar nada: activa el bloqueo.
	lv.tick()
	if inp.poll_count != 1 or not lv.triggers.is_player_intro_locked(p):
		var c1 := inp.poll_count
		lv.free()
		return "tick 1: poll_count=%d locked=%s" % [c1, str(lv.triggers.is_player_intro_locked(p))]

	# Durante los 218 ticks bloqueados se mantiene salto y derecha pulsados.
	inp.hold_jump = true
	inp.hold_right = true
	for _i in range(218):
		lv.tick()
	if inp.poll_count != 219:
		var c2 := inp.poll_count
		lv.free()
		return "poll_count tras 219 ticks esperado 219, obtenido %d" % c2
	if lv.triggers.is_player_intro_locked(p) or p.input_source != inp:
		lv.free()
		return "no restauró la fuente original al aterrizar"
	if not p.grounded:
		lv.free()
		return "debería estar en el suelo tras aterrizar en tick 219"

	# Primer tick libre (tick 220): salto sigue pulsado -> no debe generar jump_pressed ni saltar.
	inp.hold_right = false
	lv.tick()
	var jumped := not p.grounded or p.ysp < 0 or p.jumping
	var c3 := inp.poll_count
	lv.free()
	if c3 != 220:
		return "poll_count en tick 220 esperado 220, obtenido %d" % c3
	if jumped:
		return "mantener salto durante el bloqueo produjo jump_pressed en el primer tick libre"
	return true


func test_evento_2203_borde_y_2814_y_2815() -> Variant:
	# Frame 9 #2203: Start of frame, Y > 2814 -> background = 1.
	# Borde exacto: 2814 no dispara; 2815 sí dispara.
	var lv := _make_level(C.FRAME_FINAL_FALL_1)
	var p := lv.add_player(ReplayInput.new(), 100, 2814)
	var lt := LevelTriggers.new()
	lt.setup([], H.ff_rules(1))
	lt.step(lv)
	if lt.background_state != 0:
		lv.free()
		return "Y=2814 no debe disparar #2203: bg=%d" % lt.background_state

	# Solo aplica al inicio de frame: moverse a 2815 en el tick 2 sin respawn no dispara #2203.
	p.set_pixel_position(100, 2815)
	lt.step(lv)
	if lt.background_state != 0:
		lv.free()
		return "#2203 no debe disparar fuera del inicio de frame: bg=%d" % lt.background_state

	# Inicio de frame en Y = 2815 -> dispara background = 1.
	lt.setup([], H.ff_rules(1))
	lt.step(lv)
	var bg_2815 := lt.background_state
	lv.free()
	if bg_2815 != 1:
		return "Y=2815 debe disparar #2203 (bg=1), obtenido %d" % bg_2815
	return true


func test_evento_2190_bordes_x_1500_y_primeros_30_ticks() -> Variant:
	# Frame 10 #2190: X > 1500 y Timer < 500 ms (primeros 30 ticks: 0..29) -> background = 1.
	# (a) X = 1500 no pone background = 1 en ningún tick (1..31).
	var lv := _make_level(C.FRAME_FINAL_FALL_2)
	var p := lv.add_player(ReplayInput.new(), 1500, 100)
	var lt := LevelTriggers.new()
	lt.setup([], H.ff_rules(2))
	for i in range(31):
		lt.step(lv)
		if lt.background_state != 0:
			lv.free()
			return "X=1500 no debe disparar #2190 en tick %d: bg=%d" % [i + 1, lt.background_state]

	# (b) X = 1501 pone background = 1 desde el 1.er tick (sin triggers).
	p.set_pixel_position(1501, 100)
	lt.setup([], H.ff_rules(2))
	lt.step(lv)
	if lt.background_state != 1:
		lv.free()
		return "X=1501 debe disparar #2190 en el 1.er tick (bg=1), obtenido %d" % lt.background_state

	# (b-c) Con bg_inside (2) solapando en X = 1501: #2190 fuerza 1 en ticks 1..30 (incluidos 1.º y 30.º)
	# y deja de forzar en el 31.º tick, quedando background = 2 por bg_inside.
	var t_in := LevelTriggers.Trigger.create(1, "inside", "bg_inside", Rect2i(1490, 80, 40, 40))
	lt.setup([t_in], H.ff_rules(2))
	for i in range(30):
		lt.step(lv)
		if lt.background_state != 1:
			lv.free()
			return "X=1501 con bg_inside debía forzar bg=1 en tick %d, obtenido %d" % [i + 1, lt.background_state]
	lt.step(lv)
	var bg_31 := lt.background_state
	lv.free()
	if bg_31 != 2:
		return "tick 31 con X=1501 y bg_inside debía quedar bg=2, obtenido %d" % bg_31
	return true


func test_clear_restaura_inputs_y_reinicia_estado() -> Variant:
	var lv := _make_level(C.FRAME_FINAL_FALL_1)
	var inp := ReplayInput.new()
	var p := lv.add_player(inp, 367, 100)
	var lt := LevelTriggers.new()
	lt.setup([
		LevelTriggers.Trigger.create(15, "Active 5", "fall_intro_lock", Rect2i(352, -957, 32, 2950)),
		LevelTriggers.Trigger.create(1, "inside", "bg_inside", Rect2i(350, 80, 40, 40)),
		LevelTriggers.Trigger.create(5, "Secret Sensor", "zone_secret", Rect2i(350, 80, 40, 40)),
	], H.ff_rules(1))
	lt.step(lv)
	if not lt.is_player_intro_locked(p) or p.input_source == inp or lt.background_state != 1 or not lt.secret_discovered:
		lv.free()
		return "estado previo a clear() inesperado"

	lt.clear()
	var restored := p.input_source == inp and not lt.is_player_intro_locked(p)
	var clean := lt.triggers.is_empty() and lt.zone.bg_order.is_empty() and lt.background_state == 0 and not lt.secret_discovered
	lv.free()
	if not restored or not clean:
		return "clear() no restauró/limpió estado: restored=%s clean=%s" % [str(restored), str(clean)]
	return true


func test_bg_solapados_gana_orden_fusion() -> Variant:
	# Frame 9: orden #2211 outside (0) -> #2212 inside (1) -> #2213 inside 2 (1).
	# Aunque bg_inside aparezca antes en la lista, #2212 se evalúa después de #2211 -> gana 1.
	var lv1 := _make_level(C.FRAME_FINAL_FALL_1)
	lv1.add_player(ReplayInput.new(), 210, 100)
	var lt := LevelTriggers.new()
	lt.setup([
		LevelTriggers.Trigger.create(1, "inside", "bg_inside", Rect2i(200, 80, 40, 40)),
		LevelTriggers.Trigger.create(2, "outside", "bg_outside", Rect2i(200, 80, 40, 40)),
	], H.ff_rules(1))
	lt.step(lv1)
	var bg_f9 := lt.background_state
	lv1.free()
	if bg_f9 != 1:
		return "Frame 9 solapados (inside+outside): esperado 1, obtenido %d" % bg_f9

	# Frame 10: orden #2186 outside (1) -> #2187 inside (2) -> #2188 outside 2 (0) -> #2189 inside 2 (2).
	# Solapando outside 2 e inside (en orden inverso en el array): gana #2188 outside 2 (0).
	var lv2 := _make_level(C.FRAME_FINAL_FALL_2)
	lv2.add_player(ReplayInput.new(), 210, 100)
	lt.setup([
		LevelTriggers.Trigger.create(1, "outside 2", "bg_outside_2", Rect2i(200, 80, 40, 40)),
		LevelTriggers.Trigger.create(2, "inside", "bg_inside", Rect2i(200, 80, 40, 40)),
	], H.ff_rules(2))
	lt.step(lv2)
	if lt.background_state != 0:
		lv2.free()
		return "Frame 10 solapados (outside_2+inside): esperado 0, obtenido %d" % lt.background_state

	# Solapando inside 2 y outside 2 (en orden inverso): gana #2189 inside 2 (2).
	lt.setup([
		LevelTriggers.Trigger.create(1, "inside 2", "bg_inside_2", Rect2i(200, 80, 40, 40)),
		LevelTriggers.Trigger.create(2, "outside 2", "bg_outside_2", Rect2i(200, 80, 40, 40)),
	], H.ff_rules(2))
	lt.step(lv2)
	var bg_f10 := lt.background_state
	lv2.free()
	if bg_f10 != 2:
		return "Frame 10 solapados (inside_2+outside_2): esperado 2, obtenido %d" % bg_f10
	return true


func test_bg_outside_2_en_frame9_devuelve_menos_uno() -> Variant:
	var st := H.ff_rules(1).bg_state_for("bg_outside_2")
	if st != -1:
		return "bg_outside_2 en Frame 9 esperado -1, obtenido %d" % st
	# Pisar bg_outside_2 en Frame 9 no cambia background_state.
	var lv := _make_level(C.FRAME_FINAL_FALL_1)
	lv.add_player(ReplayInput.new(), 210, 100)
	var lt := LevelTriggers.new()
	lt.setup([
		LevelTriggers.Trigger.create(1, "inside", "bg_inside", Rect2i(200, 80, 40, 40)),
		LevelTriggers.Trigger.create(2, "outside 2", "bg_outside_2", Rect2i(200, 80, 40, 40)),
	], H.ff_rules(1))
	lt.step(lv)
	var bg := lt.background_state
	lv.free()
	if bg != 1:
		return "bg_outside_2 no debe sobreescribir bg en Frame 9: bg=%d" % bg
	return true


func test_disable_trigger_evento_2160_acto2() -> Variant:
	# Frame 10 #2160: cutscebe.A > 340 desactiva "outside 2" e "inside 2".
	var lv := _make_level(C.FRAME_FINAL_FALL_2)
	var p := lv.add_player(ReplayInput.new(), 100, 100)
	var lt := LevelTriggers.new()
	lt.setup([
		LevelTriggers.Trigger.create(1, "outside 2", "bg_outside_2", Rect2i(200, 80, 40, 40)),
		LevelTriggers.Trigger.create(2, "inside 2", "bg_inside_2", Rect2i(300, 80, 40, 40)),
		LevelTriggers.Trigger.create(3, "outside", "bg_outside", Rect2i(400, 80, 40, 40)),
	], H.ff_rules(2))

	var d_out2 := lt.disable_trigger("outside 2")
	var d_in2 := lt.disable_trigger("inside 2")
	if d_out2 != 1 or d_in2 != 1:
		lv.free()
		return "disable_trigger conteo esperado 1 y 1, obtenido %d y %d" % [d_out2, d_in2]

	# outside (activo) fija bg = 1.
	p.set_pixel_position(410, 100)
	lt.step(lv)
	if lt.background_state != 1:
		lv.free()
		return "outside activo debía fijar bg=1, obtenido %d" % lt.background_state

	# outside 2 e inside 2 desactivados no cambian bg.
	p.set_pixel_position(210, 100)
	lt.step(lv)
	p.set_pixel_position(310, 100)
	lt.step(lv)
	var bg_final := lt.background_state
	lv.free()
	if bg_final != 1:
		return "triggers desactivados cambiaron bg: %d" % bg_final
	return true


func test_level_remove_player_restaura_input_bloqueado() -> Variant:
	var lv: Level = LEVEL_SCENE.instantiate()
	lv.screen_size_override = Vector2i(320, 224)
	lv.load_level(
		"res://assets/final_fall/collision/act1.json",
		"res://assets/water/water.json",
		C.FRAME_FINAL_FALL_1,
		H.apply_ff_zone(lv, 1),
		"res://assets/final_fall/layout/act1.json"
	)
	var inp := ReplayInput.new()
	var p := lv.add_start_player(inp)
	lv.tick()
	if not lv.triggers.is_player_intro_locked(p) or p.input_source == inp:
		lv.free()
		return "el jugador no quedó bloqueado en tick 1"

	lv.remove_player(p)
	var restored := p.input_source == inp and not lv.triggers.is_player_intro_locked(p)
	lv.free()
	if not restored:
		return "Level.remove_player no restauró la fuente original del jugador bloqueado"
	return true
