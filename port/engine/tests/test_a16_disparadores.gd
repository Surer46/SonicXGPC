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
