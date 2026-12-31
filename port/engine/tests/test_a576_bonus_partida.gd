extends RefCounted
## A576: reglas de la partida de bonus (reloj, cuota, finales, premios y
## récords). Guía: docs/eventos/bonus-stages.md, §1.4, §2.3, §2.4 y §2.6.

const START := Vector2i(1000, 900)


class Script_ extends InputSource:
	var tick := 0

	## Giros, frenadas y acelerones fijos, iguales en cada corrida.
	func poll() -> InputState:
		tick += 1
		var turn := (tick / 40) % 4
		return InputState.make(turn == 1, turn == 3, false, turn == 2,
				tick % 50 == 0, tick % 50 == 0)


static func _phase(objects: Array = [], quota := 1, seconds := 2) -> Dictionary:
	return {
		"phase": 3, "quota": quota, "time_seconds": seconds, "combo_ticks": 60,
		"area": {"left": 0, "right": 4000, "top": 0, "bottom": 2000},
		"start": {"sonic": {"x": START.x, "y": START.y}},
		"objects": objects, "object_types": {},
	}


static func _item(kind: String, at := START) -> Dictionary:
	return {"object": kind, "kind": kind, "x": at.x, "y": at.y}


## Partida quieta (sin velocidad) sobre los objetos dados.
static func _run(phase: Dictionary, rings := 0, shield := 0) -> BonusRun:
	var run := BonusRun.new(phase, {}, {}, 30, PhysicsConstants.CHARACTER_SONIC,
			InputSource.new(), rings, shield)
	run.flight.speed = 0
	return run


## Avanza hasta 'finished'; devuelve [result, ticks dados].
static func _finish(run: BonusRun, limit := 3000) -> Array:
	var out: Array = []
	run.finished.connect(func(result: Dictionary) -> void: out.append(result))
	var n := 0
	while out.is_empty() and n < limit:
		run.step()
		n += 1
	for i in 5:
		run.step()
	if out.size() != 1:
		return [{}, n]
	return [out[0], n]


func test_las_siete_fases_cargan_y_avanzan() -> Variant:
	var states: Array = []
	for number in range(1, 8):
		var first := ""
		for pass_ in 2:
			var run := BonusRun.create(number, number % 3, Script_.new(), 30)
			if run == null or run.phase_number != number:
				return "no carga la fase %d" % number
			if run.quota != 60 or run.time_left <= 0 or run.items.item_count() < 100 \
					or run.hoops.is_empty() or run.hoops[0].sensor_box.size == Vector2i.ZERO:
				return "fase %d mal cargada: q=%d t=%d objetos=%d aros=%d" % [number,
						run.quota, run.time_left, run.items.item_count(), run.hoops.size()]
			var max_hoops := 0
			for i in 600:
				run.step()
				max_hoops = maxi(max_hoops, run.last_tick_hoops)
			var state := str([run.flight.x_sub, run.flight.y_sub, run.flight.speed,
					run.flight.angle_units, run.time_left, run.blue_orbs, run.rings,
					run.score, run.ending, run.combo.count])
			if pass_ == 0:
				first = state
				states.append(state)
			elif state != first:
				return "fase %d no repite: %s / %s" % [number, first, state]
	return true


func test_aros_lejanos_no_se_simulan() -> Variant:
	var run := BonusRun.create(1, PhysicsConstants.CHARACTER_SONIC, InputSource.new())
	run.step()
	var near := 0
	for hoop in run.hoops:
		if absi(hoop.center.x - run.flight.position_px().x) < 400:
			near += 1
	if run.last_tick_hoops >= run.hoops.size() or run.last_tick_hoops < near:
		return "aros avanzados %d de %d (cerca %d)" % [
				run.last_tick_hoops, run.hoops.size(), near]
	return true


func test_boost_dura_30_ticks() -> Variant:
	var run := BonusRun.create(1, PhysicsConstants.CHARACTER_SONIC, InputSource.new())
	run.flight.start_boost_animation()
	for i in 30:
		run.step()
	if run.flight.anim != BonusFlight.ANIM_BOOST:
		return "la animación acaba antes"
	run.step()
	if run.flight.anim != BonusFlight.ANIM_FLY:
		return "la animación no acaba"
	return true


func test_reloj_y_orbe_verde() -> Variant:
	var run := _run(_phase([], 1, 25))
	for i in 59:
		run.step()
	if run.time_left != 25:
		return "antes del segundo: %d" % run.time_left
	run.step()
	if run.time_left != 24:
		return "al segundo: %d" % run.time_left
	var green := _run(_phase([_item("green_orb")], 1, 25))
	green.step()
	if green.time_left != 30:
		return "orbe verde: %d" % green.time_left
	return true


func test_final_orbe_rojo() -> Variant:
	var run := _run(_phase([_item("ring"), _item("shield_fire"), _item("red_orb")]), 7,
			BonusItems.SHIELD_WATER)
	var flashes: Array = []
	# Referencia débil: la lambda no debe retener a la partida que la conecta.
	var weak: WeakRef = weakref(run)
	run.fail_flashed.connect(func() -> void: flashes.append(weak.get_ref().ending_ticks))
	run.flight.speed = 300
	run.step()
	if not run.flight.controls_locked:
		return "el orbe rojo no quita el control"
	if run.ending != BonusRun.END_RED_ORB or run.rings != 8 \
			or run.items.shield != BonusItems.SHIELD_FIRE:
		return "al tocarlo: %s anillos=%d escudo=%d" % [run.ending, run.rings, run.items.shield]
	for i in 37:
		run.step()
	if run.rings != 8:
		return "restaura antes de 38"
	run.step()
	if run.rings != 7 or run.items.shield != BonusItems.SHIELD_WATER:
		return "no restaura en 38"
	var end := _finish(run)
	var result: Dictionary = end[0]
	if run.flight.speed != 300:
		return "al fallar no se para: v=%d" % run.flight.speed
	if flashes != [10] or run.ending_ticks != 120:
		return "esperas: destello %s, salida %d" % [flashes, run.ending_ticks]
	if result["won"] or result["exit_rings"] != 7 or result["entry_rings"] != 7 \
			or result["exit_shield"] != BonusItems.SHIELD_WATER or result["prize"] != 0 \
			or not result["records"].is_empty():
		return "resultado: %s" % result
	return true


func test_final_fuera_del_area() -> Variant:
	var phase := _phase([], 1, 25)
	phase["area"] = {"left": 2000, "right": 3000, "top": 0, "bottom": 2000}
	var run := _run(phase)
	for i in PhysicsConstants.BONUS_AREA_WARNING_TICKS:
		run.step()
	if run.ending != BonusRun.END_NONE:
		return "falla antes de 4500 ms"
	run.step()
	if run.ending != BonusRun.END_OUT_OF_AREA or not run.flight.controls_locked:
		return "no falla fuera: %s" % run.ending
	var end := _finish(run)
	if end[0].get("reason") != BonusRun.END_OUT_OF_AREA or run.ending_ticks != 120:
		return "salida %d %s" % [run.ending_ticks, end[0]]
	return true


func test_final_tiempo_sin_cuota() -> Variant:
	var run := _run(_phase([_item("blue_orb"), _item("ring")], 2, 2), 7)
	var flashes: Array = []
	var weak: WeakRef = weakref(run)
	run.fail_flashed.connect(func() -> void: flashes.append(weak.get_ref().ending_ticks))
	# El reloj llega a 0 en el tick 120 y se decide 59 ticks después.
	for i in 178:
		run.step()
	if run.time_left != 0 or run.ending != BonusRun.END_NONE:
		return "acaba antes de tiempo: t=%d %s" % [run.time_left, run.ending]
	run.flight.speed = 300
	run.step()
	if run.ending != BonusRun.END_TIME or run.results != null:
		return "final: %s" % run.ending
	if run.flight.controls_locked:
		return "el fallo por tiempo no quita el control"
	for i in 87:
		run.step()
	if run.rings != 8:
		return "restaura antes de 88"
	run.step()
	if run.rings != 7:
		return "no restaura en 88"
	var end := _finish(run)
	if end[0].get("won") != false or flashes != [60] or run.ending_ticks != 170 \
			or run.flight.speed != 300:
		return "destello %s salida %d v=%d %s" % [flashes, run.ending_ticks,
				run.flight.speed, end[0]]
	return true


func test_tiempo_espera_al_combo() -> Variant:
	# Orbe recogido en el tick 100, ya con el reloj a 0: cuenta, y su combo
	# (hasta el 160) aplaza la decisión del tick 119 al 179.
	var run := _run(_phase([_item("blue_orb", START + Vector2i(500, 0))], 1, 1))
	for i in 99:
		run.step()
	run.flight.x_sub += 500 * PhysicsConstants.SUBPIXELS_PER_PIXEL
	for i in 79:
		run.step()
	if run.blue_orbs != 1 or run.time_left != 0 or run.ending != BonusRun.END_NONE:
		return "no espera: orbes=%d t=%d %s" % [run.blue_orbs, run.time_left, run.ending]
	run.step()
	if run.ending != BonusRun.END_WON:
		return "en el tick 179: %s" % run.ending
	return true


func test_orbe_verde_tras_el_reloj_a_cero() -> Variant:
	var run := _run(_phase([_item("green_orb", START + Vector2i(500, 0))], 1, 1))
	for i in 99:
		run.step()
	run.flight.x_sub += 500 * PhysicsConstants.SUBPIXELS_PER_PIXEL
	for i in 100:
		run.step()
	if run.ending != BonusRun.END_NONE or run.time_left <= 0:
		return "el reloj no sigue: t=%d %s" % [run.time_left, run.ending]
	return true


func test_cajas_de_todos_los_objetos() -> Variant:
	var phase: Dictionary = JSON.parse_string(
			'{"object_types": {"a": {"images": [1]}, "b": {"images": [2]}}}')
	var manifest: Dictionary = JSON.parse_string('{"images": {' \
			+ '"1": {"width": 16, "height": 80, "hotspot": [8, 40]},' \
			+ '"2": {"width": 10, "height": 12, "hotspot": [1, 2]}}}')
	var boxes := BonusItems.boxes_from_manifest(phase, manifest)
	if boxes != {"a": Rect2i(-8, -40, 16, 80), "b": Rect2i(-1, -2, 10, 12)}:
		return "cajas: %s" % boxes
	return true


func test_victoria_premios_y_records() -> Variant:
	var objects := [_item("blue_orb"), _item("blue_orb"), _item("blue_orb"), _item("ring")]
	var run := _run(_phase(objects, 3, 2), 1, BonusItems.SHIELD_FIRE)
	var marks: Array = []
	for i in 179:
		run.step()
	var res := run.results
	if res == null:
		return "no hay resultados: %s" % run.ending
	# Referencia débil: las lambdas no deben retener a quien las conecta.
	var weak: WeakRef = weakref(res)
	res.fanfare.connect(func() -> void: marks.append(["fanfare", weak.get_ref().t]))
	res.jingle.connect(func() -> void: marks.append(["jingle", weak.get_ref().t]))
	res.flashed.connect(func() -> void: marks.append(["flash", weak.get_ref().t]))
	# 3 orbes (10 + 10 + 20 puntos), 2 anillos, combo máximo 2.
	if run.ending != BonusRun.END_WON or res.orb_bonus != 300 or res.ring_bonus != 200 \
			or res.link_bonus != 200 or res.total != 40:
		return "premios: %s orbes=%d anillos=%d combo=%d total=%d" % [run.ending,
				res.orb_bonus, res.ring_bonus, res.link_bonus, res.total]
	for i in 400:
		run.step()
	if res.total != 40 or res.awarded != 0:
		return "cuenta antes de T > 400"
	run.step()
	run.step()
	run.step()
	if res.link_bonus != 0 or res.ring_bonus != 100 or res.orb_bonus != 300 or res.total != 340:
		return "orden del conteo: %d %d %d %d" % [res.link_bonus, res.ring_bonus,
				res.orb_bonus, res.total]
	var end := _finish(run)
	var result: Dictionary = end[0]
	if marks != [["fanfare", 61], ["jingle", 407], ["flash", 527]] or res.t != 557:
		return "tiempos: %s salida %d" % [marks, res.t]
	if res.total != 740 or result.get("prize") != 700 or result["score"] != 40 \
			or result["exit_rings"] != 2 or result["entry_rings"] != 1 \
			or result["exit_shield"] != BonusItems.SHIELD_FIRE \
			or result["records"] != {"orbs": 3, "link": 2, "score": 740}:
		return "resultado: total=%d %s" % [res.total, result]
	return true


func test_victoria_frena_y_pita() -> Variant:
	var results := BonusResults.new(60, 0, 0, 0)
	var blips := [0]
	results.blip.connect(func() -> void: blips[0] += 1)
	for i in 40:
		results.step()
	if results.flight_stopped:
		return "frena antes de T > 40"
	results.step()
	if not results.flight_stopped:
		return "no frena en T = 41"
	for i in 800:
		results.step()
	# 60 ticks de conteo, un pitido cada 2,4 ticks.
	if blips[0] != 25:
		return "pitidos: %d" % blips[0]
	return true


func test_aro_puntua_y_suma_al_combo() -> Variant:
	var phase := _phase([{"object": "CircleGet", "kind": "hoop", "x": START.x, "y": START.y}],
			1, 25)
	var types := {"CircleGet": {"shape": "vertical", "needs_horizontal": true, "effect": "speed"}}
	phase["object_types"] = {"CircleGet": {"images": [1]}}
	var manifest := {"images": {"1": {"width": 16, "height": 80, "hotspot": [8, 40]}}}
	var run := BonusRun.new(phase, types, manifest, 30, PhysicsConstants.CHARACTER_SONIC,
			InputSource.new())
	run.combo.add()
	run.combo.add()
	run.step()
	if run.score != 200 or run.combo.count != 3:
		return "aro: puntos=%d combo=%d" % [run.score, run.combo.count]
	return true
