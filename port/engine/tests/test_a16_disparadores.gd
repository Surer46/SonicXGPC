extends RefCounted
## Bloque A16: disparadores (kind "trigger") de Final Fall.

const C = preload("res://engine/physics_constants.gd")
const H = preload("res://engine/tests/helpers.gd")
const LEVEL_SCENE := preload("res://engine/level/level.tscn")


static func _make_level(frame_idx: int = C.FRAME_FINAL_FALL_1) -> Level:
	var lv: Level = LEVEL_SCENE.instantiate()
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
	lt.setup([t_in, t_out, t_in2], C.FRAME_FINAL_FALL_1)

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
	], C.FRAME_FINAL_FALL_2)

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
	], C.FRAME_FINAL_FALL_1)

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
	knux.set_meta("character_id", C.CHARACTER_KNUCKLES)

	var lt := LevelTriggers.new()
	var log := []
	lt.fall_intro_changed.connect(func(p: Player, locked: bool) -> void:
		log.append([p == sonic, locked])
	)
	# Cajas exactas de act1.json: Active 5 (352, -957, 32, 2950) y FlagAllowXto1 (240, 1987, 447, 32).
	lt.setup([
		LevelTriggers.Trigger.create(15, "Active 5", "fall_intro_lock", Rect2i(352, -957, 32, 2950)),
		LevelTriggers.Trigger.create(258, "FlagAllowXto1", "fall_intro_unlock", Rect2i(240, 1987, 447, 32)),
	], C.FRAME_FINAL_FALL_1)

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
	], C.FRAME_FINAL_FALL_1)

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
	if not lt.secret_discovered or found != [[true, 5]] or sounds != [C.TRIGGER_SECRET_SOUND_FF1]:
		lv.free()
		return "Acto 1 secret: disc=%s found=%s sounds=%s" % [str(lt.secret_discovered), str(found), str(sounds)]

	# Acto 2 usa Sample('Secret!').
	sounds.clear()
	found.clear()
	lt.setup([
		LevelTriggers.Trigger.create(1, "Secret Sensor", "zone_secret", Rect2i(200, 80, 32, 421)),
	], C.FRAME_FINAL_FALL_2)
	lt.step(lv)
	lv.free()
	if sounds != [C.TRIGGER_SECRET_SOUND_FF2] or found != [[true, 1]]:
		return "Acto 2 secret: found=%s sounds=%s" % [str(found), str(sounds)]
	return true


func test_knuckles_spring_filter_solo_con_knuckles() -> Variant:
	var lv := _make_level(C.FRAME_FINAL_FALL_1)
	var p := lv.add_player(ReplayInput.new(), 100, 100)
	var s_target := Spring.create(311, "RedSpring_Up 2", 4460, 2235, "red", "up")
	var s_other := Spring.create(202, "RedSpring_Up 2", 1724, 1706, "red", "up")
	lv.set_objects([], [], [s_target, s_other])

	var lt := LevelTriggers.new()
	var filtered := []
	lt.spring_filtered.connect(func(s: Spring, tid: int) -> void: filtered.append([s.id, tid]))
	# Caja exacta de act1.json id 304: pos (4437, 2218), img 825 43x56 hs (-2, -4) -> (4439, 2222, 43, 56).
	lt.setup([
		LevelTriggers.Trigger.create(304, "knuckles destroy", "knuckles_spring_filter", Rect2i(4439, 2222, 43, 56)),
	], C.FRAME_FINAL_FALL_1)

	# Con Sonic: no borra ningún resorte.
	lt.step(lv)
	if lv.springs.size() != 2 or not filtered.is_empty():
		lv.free()
		return "filtró resorte con Sonic: springs=%d filtered=%s" % [lv.springs.size(), str(filtered)]

	# Con Knuckles: borra solo el RedSpring_Up 2 que solapa (311), deja el 202.
	p.set_meta("character_id", C.CHARACTER_KNUCKLES)
	lt.step(lv)
	var rem_ids := []
	for s: Spring in lv.springs:
		rem_ids.append(s.id)
	lv.free()
	if rem_ids != [202] or filtered != [[311, 304]]:
		return "con Knuckles esperado rem=[202] filtered=[[311,304]], obtenido rem=%s filtered=%s" % [str(rem_ids), str(filtered)]
	return true


# --- Paso 4: integración con act1.json, act2.json y Level ---------------------

static func _count_trigger_types(list: Array) -> Dictionary:
	var d := {}
	for t: LevelTriggers.Trigger in list:
		d[t.trigger_type] = int(d.get(t.trigger_type, 0)) + 1
	return d


func test_carga_real_disparadores_act1_y_act2() -> Variant:
	var res1 := ObjectLoader.load_layout("res://assets/final_fall/layout/act1.json")
	if not res1.ok:
		return "act1.json no cargó"
	var want1 := {
		"fall_intro_lock": 1,
		"fall_intro_unlock": 1,
		"bg_outside": 3,
		"bg_inside": 3,
		"bg_inside_2": 1,
		"knuckles_spring_filter": 1,
	}
	var got1 := _count_trigger_types(res1.triggers)
	if got1 != want1 or res1.triggers.size() != 10:
		return "act1 triggers: %s (esperado %s)" % [str(got1), str(want1)]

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
		Level.FINAL_FALL_1_START,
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
	lv.free()
	if not unlocked:
		return "no desbloqueó al aterrizar en frame 219"
	return true
