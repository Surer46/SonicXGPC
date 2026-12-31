extends RefCounted
## Pruebas de A113: simulación pura de la cinemática Death Egg Fall.

const SimScript := preload("res://levels/the_doomsday/death_egg_fall/death_egg_fall_sim.gd")
const EXPECTED_DEST := "res://levels/final_fall/act_1/final_fall_1.tscn"
const EXPECTED_SOUNDS := [
	"metal_attacks_cutscene_2007",
	"son3k_028b",
	"son3k_003b",
	"39short",
	"son3k_003b",
	"39short",
]
const MAX_TICKS := 3000
const REQUIRED_ACTOR_KEYS := [
	"id", "handle", "anim", "dir", "frame", "image", "position", "order", "blend", "alpha"
]
const SMOKE_HANDLE := 824

var _cached_trace: Dictionary = {}


func _trace() -> Dictionary:
	if not _cached_trace.is_empty():
		return _cached_trace
	var sim := SimScript.new()
	var sounds: Array[String] = []
	var music_stops: Array[int] = []
	var finishes: Array[String] = []
	sim.sound_requested.connect(func(id: String) -> void:
		sounds.append(id)
	)
	sim.music_stopped.connect(func() -> void:
		music_stops.append(sim.real_tick())
	)
	sim.finished.connect(func(dest: String) -> void:
		finishes.append(dest)
	)
	var init_fade := sim.fade_alpha()
	var init_vol := sim.music_volume()
	var init_actors := sim.actors()
	var frames: Array[Dictionary] = []
	for _i in MAX_TICKS:
		sim.step()
		frames.append({
			"rt": sim.real_tick(),
			"lt": sim.logic_tick(),
			"vol": sim.music_volume(),
			"fa": sim.fade_alpha(),
			"acts": sim.actors(),
			"finished": sim.is_finished(),
		})
		if sim.is_finished():
			break
	_cached_trace = {
		"init_fade": init_fade,
		"init_vol": init_vol,
		"init_actors": init_actors,
		"frames": frames,
		"finished": sim.is_finished(),
		"final_lt": sim.logic_tick(),
		"final_vol": sim.music_volume(),
		"sounds": sounds,
		"music_stops": music_stops,
		"finishes": finishes,
	}
	return _cached_trace


func _logic_to_real_round(t47: int) -> int:
	return roundi(float(t47) * 60.0 / 47.0)


func _find_actor(list: Array[Dictionary], id: String) -> Dictionary:
	for a in list:
		if String(a["id"]) == id:
			return a
	return {}


func _has_handle(list: Array[Dictionary], handle: int) -> bool:
	for a in list:
		if int(a["handle"]) == handle:
			return true
	return false


func _first_by_handle(list: Array[Dictionary], handle: int) -> Dictionary:
	for a in list:
		if int(a["handle"]) == handle:
			return a
	return {}


func test_reloj_47_en_60_exacto() -> Variant:
	var frames: Array[Dictionary] = _trace()["frames"]
	if int(frames[59]["lt"]) != 47:
		return "tras 60 ticks reales logic_tick=%d (esperado 47)" % int(frames[59]["lt"])
	if int(frames[119]["lt"]) != 94:
		return "tras 120 ticks reales logic_tick=%d (esperado 94)" % int(frames[119]["lt"])
	if int(frames[179]["lt"]) != 141:
		return "tras 180 ticks reales logic_tick=%d (esperado 141)" % int(frames[179]["lt"])
	return true


func test_hitos_linea_de_tiempo_y_audio() -> Variant:
	var tr := _trace()
	var frames: Array[Dictionary] = tr["frames"]
	var sounds: Array[String] = tr["sounds"]
	var music_stops: Array[int] = tr["music_stops"]
	var finishes: Array[String] = tr["finishes"]

	if not is_equal_approx(float(tr["init_fade"]), 1.0):
		return "fade_alpha inicial debe ser 1.0, dio %s" % str(tr["init_fade"])

	var t_ss_arrive := -1
	var l_ss_arrive := -1
	var t_transform := -1
	var l_transform := -1
	var t_skip_show := -1
	var t_skip_hide := -1
	var t_flicky_move := -1
	var t_tornado_move := -1
	var l_tornado_move := -1
	var t_tornado_stop := -1
	var l_tornado_stop := -1
	var t_ao5_show := -1
	var l_ao5_show := -1
	var t_me2_descend := -1
	var l_me2_descend := -1
	var t_ao20_show := -1
	var l_ao20_show := -1
	var t_laser1_start := -1
	var l_laser1_start := -1
	var laser1_logic_ticks := 0
	var t_laser2_start := -1
	var l_laser2_start := -1
	var laser2_logic_ticks := 0
	var t_active3_front := -1
	var l_active3_front := -1
	var t_egg_fall := -1
	var l_egg_fall := -1
	var prev_egg_y := 94.0
	var t_ao44_rise := -1
	var l_ao44_rise := -1
	var t_fade_out_start := -1
	var t_fade_out_full := -1
	var t_debris_gone := -1
	var l_debris_gone := -1
	var rocket_first_y := 0.0
	var rocket_later_y := 0.0
	var rocket_seen_logic := 0
	var saw_debris_t1 := false
	var saw_active_2 := false
	var saw_boss_exp := false
	var saw_sparkle := false
	var saw_fade_in_done := false
	var island_initial_y := 289.0
	var island_min_y := 289.0
	var prev_tornado_x := -68.0
	var prev_logic_tick := 0
	var prev_music_vol := int(tr["init_vol"])
	var saw_vol_increase := false
	var saw_me_offset_error := ""

	for fr: Dictionary in frames:
		var rt := int(fr["rt"])
		var lt := int(fr["lt"])
		var logic_delta := lt - prev_logic_tick
		prev_logic_tick = lt

		var vol := int(fr["vol"])
		if vol > prev_music_vol:
			saw_vol_increase = true
		prev_music_vol = vol

		var fa := float(fr["fa"])
		if is_nan(fa) or is_inf(fa) or fa < 0.0 or fa > 1.0:
			return "fade_alpha inválido en tick %d: %s" % [rt, str(fa)]
		if rt == SimScript.FADE_IN_TICKS and is_zero_approx(fa):
			saw_fade_in_done = true

		var acts: Array[Dictionary] = fr["acts"]
		if not _find_actor(acts, "laser_1").is_empty():
			if t_laser1_start < 0:
				t_laser1_start = rt
				l_laser1_start = lt
			laser1_logic_ticks += logic_delta
		if not _find_actor(acts, "laser_2").is_empty():
			if t_laser2_start < 0:
				t_laser2_start = rt
				l_laser2_start = lt
			laser2_logic_ticks += logic_delta

		var prev_order := -999999
		for a in acts:
			for k in REQUIRED_ACTOR_KEYS:
				if not a.has(k):
					return "actor sin clave '%s' en tick %d: %s" % [k, rt, str(a)]
			var p: Vector2 = a["position"]
			if is_nan(p.x) or is_nan(p.y) or is_inf(p.x) or is_inf(p.y):
				return "posición NaN/Inf en actor %s tick %d: %s" % [String(a["id"]), rt, str(p)]
			var o := int(a["order"])
			if o < prev_order:
				return "actors() no está ordenado por order en tick %d" % rt
			prev_order = o
			var h := int(a["handle"])
			if h == SMOKE_HANDLE:
				return "Smoke (824) apareció en actors() en tick %d" % rt
			var bl := String(a["blend"])
			if bl != "normal" and bl != "add" and bl != "or" and bl != "alpha":
				return "blend desconocido '%s' en actor %s" % [bl, String(a["id"])]

		if lt == 1 and _has_handle(acts, SimScript.HANDLE_D3):
			saw_debris_t1 = true
		if t_debris_gone < 0 and lt > 1 and not _has_handle(acts, SimScript.HANDLE_D3):
			t_debris_gone = rt
			l_debris_gone = lt

		var ss := _find_actor(acts, "super_sonic")
		if t_ss_arrive < 0 and not ss.is_empty():
			var ssp: Vector2 = ss["position"]
			if ssp.x >= 160.0 and ssp.y >= 120.0:
				t_ss_arrive = rt
				l_ss_arrive = lt
		if t_transform < 0 and _has_handle(acts, SimScript.HANDLE_SUPER_SONIC_2):
			t_transform = rt
			l_transform = lt
		if _find_actor(acts, "active_2").size() > 0:
			saw_active_2 = true

		var skip_a := _find_actor(acts, "skip_hint")
		if t_skip_show < 0 and not skip_a.is_empty():
			t_skip_show = rt
		if t_skip_show >= 0 and t_skip_hide < 0 and skip_a.is_empty():
			t_skip_hide = rt

		var fl := _find_actor(acts, "flicky_0")
		if t_flicky_move < 0 and not fl.is_empty() and (fl["position"] as Vector2).x < 403.0:
			t_flicky_move = rt

		var tornado := _find_actor(acts, "tornado")
		if not tornado.is_empty():
			var tx := (tornado["position"] as Vector2).x
			if t_tornado_move < 0 and tx > -68.0:
				t_tornado_move = rt
				l_tornado_move = lt
			if t_tornado_move >= 0 and t_tornado_stop < 0 and tx == prev_tornado_x and t_ao5_show < 0 and lt > l_tornado_move + 10:
				t_tornado_stop = rt
				l_tornado_stop = lt
			prev_tornado_x = tx

		if t_ao5_show < 0 and not _find_actor(acts, "sonic_on_tornado").is_empty():
			t_ao5_show = rt
			l_ao5_show = lt

		var me2 := _find_actor(acts, "me_2")
		if t_me2_descend < 0 and not me2.is_empty() and (me2["position"] as Vector2).y > -39.0:
			t_me2_descend = rt
			l_me2_descend = lt

		if t_ao20_show < 0 and not _find_actor(acts, "metal_sonic_dive").is_empty():
			t_ao20_show = rt
			l_ao20_show = lt

		var rocket := _first_by_handle(acts, SimScript.HANDLE_ROCKET)
		if not rocket.is_empty():
			var ry := (rocket["position"] as Vector2).y
			if rocket_seen_logic == 0:
				rocket_first_y = ry
				rocket_seen_logic = lt
			elif lt == rocket_seen_logic + 8:
				rocket_later_y = ry

		var a3 := _find_actor(acts, "sonic_surprised")
		if t_active3_front < 0 and not a3.is_empty() and int(a3["order"]) == SimScript.FRONT_ORDER:
			t_active3_front = rt
			l_active3_front = lt

		var egg := _find_actor(acts, "death_egg")
		if not egg.is_empty():
			var egg_y := (egg["position"] as Vector2).y
			if t_egg_fall < 0 and egg_y > prev_egg_y:
				t_egg_fall = rt
				l_egg_fall = lt
			prev_egg_y = egg_y
		if _has_handle(acts, SimScript.HANDLE_BOSS_EXPLOSION):
			saw_boss_exp = true
		if _has_handle(acts, SimScript.HANDLE_EMERALD_SPARKLE):
			saw_sparkle = true

		var ao44 := _find_actor(acts, "metal_sonic_me")
		var me := _find_actor(acts, "me")
		if not ao44.is_empty():
			var y44 := (ao44["position"] as Vector2).y
			if t_ao44_rise < 0 and y44 < 321.0:
				t_ao44_rise = rt
				l_ao44_rise = lt
			if t_ao44_rise >= 0 and not me.is_empty():
				var expected_me_y := y44 - 18.0
				if absf((me["position"] as Vector2).y - expected_me_y) > 0.01:
					saw_me_offset_error = "ME.y=%s != AO44.y-18=%s en tick %d" % [
						str((me["position"] as Vector2).y), str(expected_me_y), rt
					]

		var isl := _find_actor(acts, "island")
		if not isl.is_empty():
			island_min_y = minf(island_min_y, (isl["position"] as Vector2).y)

		if t_ao44_rise >= 0 and t_fade_out_start < 0 and fa > 0.0:
			t_fade_out_start = rt
		if t_fade_out_start >= 0 and t_fade_out_full < 0 and is_equal_approx(fa, 1.0):
			t_fade_out_full = rt

	if not bool(tr["finished"]):
		return "la cinemática no terminó dentro de %d ticks (lt=%d)" % [MAX_TICKS, int(tr["final_lt"])]
	if finishes != [EXPECTED_DEST]:
		return "finished inválido: %s (esperado [%s])" % [str(finishes), EXPECTED_DEST]
	if music_stops.size() != 1:
		return "music_stopped debe emitirse exactamente 1 vez, dio %d" % music_stops.size()
	if saw_vol_increase:
		return "el volumen de la música subió (no debe volver a 100)"
	if int(tr["final_vol"]) != 0:
		return "el volumen final de música debe ser 0, dio %d" % int(tr["final_vol"])
	if sounds != EXPECTED_SOUNDS:
		return "sonidos en orden inválido: %s (esperado %s)" % [str(sounds), str(EXPECTED_SOUNDS)]
	if not saw_fade_in_done:
		return "fade-in de 500 ms no llegó a 0.0 en el tick 30"
	if t_skip_show != SimScript.SKIP_HINT_SHOW_TICKS or t_skip_hide != SimScript.SKIP_HINT_HIDE_TICKS:
		return "skip_hint tiempos inválidos: show=%d hide=%d (esp %d/%d)" % [
			t_skip_show, t_skip_hide, SimScript.SKIP_HINT_SHOW_TICKS, SimScript.SKIP_HINT_HIDE_TICKS
		]
	if not saw_debris_t1 or l_debris_gone < 115 or l_debris_gone > 135:
		return "D1-D6 fuera de rango: t1=%s gone_l=%d" % [str(saw_debris_t1), l_debris_gone]
	if t_ss_arrive != _logic_to_real_round(141) or l_ss_arrive != 141:
		return "Super Sonic llegó en real=%d logic=%d (esp 180 / 141)" % [t_ss_arrive, l_ss_arrive]
	if absi(l_transform - 192) > 2 or absi(t_transform - _logic_to_real_round(192)) > 2:
		return "transformación fuera de rango: real=%d logic=%d (esp ~245 / ~192)" % [t_transform, l_transform]
	if not saw_active_2:
		return "Active 2 nunca se mostró tras la transformación"
	if t_flicky_move < 0:
		return "Flickies nunca empezaron a volar"
	if absi(l_tornado_move - 442) > 2:
		return "Tornado empezó a avanzar en logic=%d (esp ~442)" % l_tornado_move
	if absi(l_ao5_show - 641) > 2:
		return "AO5 se mostró en logic=%d (esp ~641)" % l_ao5_show
	if absi(l_me2_descend - 691) > 2:
		return "ME 2 empezó a bajar en logic=%d (esp ~691)" % l_me2_descend
	if t_ao20_show < 0 or absi(l_ao20_show - 901) > 8:
		return "AO20 (Metal Sonic) fuera de rango: real=%d logic=%d (esp ~901)" % [t_ao20_show, l_ao20_show]
	if laser1_logic_ticks != 10:
		return "destello láser 1 duró %d ticks lógicos (esperado 10)" % laser1_logic_ticks
	if laser2_logic_ticks != 10:
		return "destello láser 2 duró %d ticks lógicos (esperado 10)" % laser2_logic_ticks
	# Con división entera (A/4) el cohete arranca plano y luego cae.
	if rocket_later_y <= rocket_first_y:
		return "Rocket (A=0) no cayó: y1=%s y2=%s" % [str(rocket_first_y), str(rocket_later_y)]
	if l_laser2_start - l_laser1_start != 60:
		return "segundo láser a %d ticks lógicos del primero (esperado 60)" % (l_laser2_start - l_laser1_start)
	if l_active3_front != l_laser2_start:
		return "Active 3 debe salir con el segundo láser: l_a3=%d l1=%d l2=%d" % [
			l_active3_front, l_laser1_start, l_laser2_start
		]
	if t_egg_fall < 0 or absi(l_egg_fall - (l_laser2_start + 10)) > 1 or not saw_boss_exp:
		return "Death Egg no bajó tras #69: egg_l=%d l2=%d bexp=%s" % [l_egg_fall, l_laser2_start, str(saw_boss_exp)]
	if not saw_sparkle:
		return "nunca se crearon destellos de la Master Emerald (811)"
	if t_ao44_rise < 0:
		return "AO44 (Metal Sonic con ME) nunca subió"
	if saw_me_offset_error != "":
		return saw_me_offset_error
	# #81 guarda Y entera: 120 ticks de 1 px (289 -> 169).
	if island_min_y != island_initial_y - 120.0:
		return "ISLAND debe subir hasta 169, dio %s" % str(island_min_y)
	if t_fade_out_start < 0 or t_fade_out_full < 0:
		return "fade-out final no ocurrió: start=%d full=%d" % [t_fade_out_start, t_fade_out_full]
	if t_fade_out_full - t_fade_out_start != SimScript.FADE_OUT_TICKS - 1:
		return "fade-out no duró ~450 ms (%d ticks): delta=%d" % [
			SimScript.FADE_OUT_TICKS, t_fade_out_full - t_fade_out_start
		]

	return true


func test_explosiones_de_trozos_dispersas() -> Variant:
	var frames: Array[Dictionary] = _trace()["frames"]
	var acts: Array[Dictionary] = []
	for fr: Dictionary in frames:
		if int(fr["lt"]) >= 1:
			acts = fr["acts"]
			break
	var debris: Array[Vector2] = []
	var explosions: Array[Vector2] = []
	for a in acts:
		var h := int(a["handle"])
		if SimScript.DEBRIS_SPECS.has(h):
			debris.append(a["position"])
		elif h == SimScript.HANDLE_EXPLOSION_2:
			explosions.append(a["position"])
	if debris.size() != 6 or explosions.size() != 6:
		return "esperaba 6 trozos y 6 explosiones: %d/%d" % [debris.size(), explosions.size()]
	var displaced := 0
	for e in explosions:
		var near := false
		var exact := false
		for d in debris:
			var off := e - Vector2(int(d.x), int(d.y))
			if off.x >= -15.0 and off.x <= 14.0 and off.y >= -15.0 and off.y <= 14.0:
				near = true
			if off.length() < 1.0:
				exact = true
		if not near:
			return "explosión lejos de todo trozo: %s" % str(e)
		if not exact:
			displaced += 1
	if displaced < 4:
		return "las explosiones salen sobre los trozos (estela): desplazadas=%d" % displaced
	return true


func test_death_egg_se_mueve_y_explota_desde_el_inicio() -> Variant:
	var frames: Array[Dictionary] = _trace()["frames"]
	# Segundo del vídeo -> posición medida.
	var expected := {
		4: Vector2(273, 51),
		8: Vector2(255, 7),
		12: Vector2(240, -30),
		23: Vector2(240, -30),
		26: Vector2(240, -2),
		30: Vector2(240, 45),
	}
	for tick in range(1, 30 * 60 + 1):
		var fr: Dictionary = frames[tick - 1]
		var acts: Array[Dictionary] = fr["acts"]
		if int(fr["lt"]) == 1 and not _has_handle(acts, SimScript.HANDLE_BOSS_EXPLOSION):
			return "el Death Egg no explota desde el primer tick"
		if tick % 60 != 0 or not expected.has(tick / 60):
			continue
		var egg := _find_actor(acts, "death_egg")
		var want: Vector2 = expected[tick / 60]
		if egg.is_empty() or (egg["position"] as Vector2).distance_to(want) > 3.0:
			return "Death Egg en el segundo %d: %s (esperado %s)" % [tick / 60, str(egg.get("position")), str(want)]
		if not _has_handle(acts, SimScript.HANDLE_BOSS_EXPLOSION):
			return "sin explosiones del Death Egg en el segundo %d" % (tick / 60)
	return true


func test_sonic_sale_despedido_hacia_la_izquierda() -> Variant:
	var frames: Array[Dictionary] = _trace()["frames"]
	var start := Vector2.INF
	var start_logic := 0
	var min_y := INF
	for fr: Dictionary in frames:
		var acts: Array[Dictionary] = fr["acts"]
		var a3 := _find_actor(acts, "sonic_surprised")
		if a3.is_empty():
			continue
		var p: Vector2 = a3["position"]
		if start == Vector2.INF:
			if _find_actor(acts, "laser_2").is_empty():
				return "Active 3 salió antes del segundo láser"
			start = p
			start_logic = int(fr["lt"])
		min_y = minf(min_y, p.y)
		if int(fr["lt"]) >= start_logic + 30:
			if p.x > start.x - 50.0:
				return "Active 3 no vuela a la izquierda: %s -> %s" % [str(start), str(p)]
			if min_y > start.y - 20.0:
				return "Active 3 no sube en arco: inicio=%s min_y=%s" % [str(start), str(min_y)]
			return true
	return "Active 3 nunca salió despedido"


func test_determinismo_dos_ejecuciones() -> Variant:
	var frames: Array[Dictionary] = _trace()["frames"]
	var b := SimScript.new()
	for tick in MAX_TICKS:
		b.step()
		if tick >= frames.size():
			return "is_finished difiere en tick %d" % tick
		var fr: Dictionary = frames[tick]
		if bool(fr["finished"]) != b.is_finished():
			return "is_finished difiere en tick %d" % tick
		if int(fr["vol"]) != b.music_volume():
			return "music_volume difiere en tick %d" % tick
		if not is_equal_approx(float(fr["fa"]), b.fade_alpha()):
			return "fade_alpha difiere en tick %d" % tick
		if tick % 30 == 0 or b.is_finished():
			var acts_a: Array[Dictionary] = fr["acts"]
			var acts_b := b.actors()
			if acts_a.size() != acts_b.size():
				return "cantidad de actores difiere en tick %d: %d vs %d" % [tick, acts_a.size(), acts_b.size()]
			for i in range(acts_a.size()):
				var da := acts_a[i]
				var db := acts_b[i]
				if da["id"] != db["id"] or da["image"] != db["image"] or da["position"] != db["position"] or da["order"] != db["order"]:
					return "actor %d difiere en tick %d: %s vs %s" % [i, tick, str(da), str(db)]
		if b.is_finished():
			break
	if not b.is_finished():
		return "simulación no terminó en prueba de determinismo"
	return true


func test_skip_termina_en_el_acto() -> Variant:
	var sim := SimScript.new()
	var finishes: Array[String] = []
	var stops: Array[int] = []
	sim.finished.connect(func(dest: String) -> void:
		finishes.append(dest)
	)
	sim.music_stopped.connect(func() -> void:
		stops.append(sim.real_tick())
	)
	for _i in 25:
		sim.step()
	sim.skip()
	var finished_now := sim.is_finished()
	var fade_now := sim.fade_alpha()
	var tick_after_skip := sim.real_tick()
	sim.step()
	sim.skip()
	if not finished_now or sim.real_tick() != tick_after_skip:
		return "skip() no detuvo la simulación de inmediato"
	if not is_equal_approx(fade_now, 1.0):
		return "fade_alpha tras skip() debe ser 1.0, dio %s" % str(fade_now)
	if stops.size() != 1 or finishes != [EXPECTED_DEST]:
		return "señales tras skip() inválidas: stops=%d finishes=%s" % [stops.size(), str(finishes)]
	return true


func test_boss_explosions_suben() -> Variant:
	var frames: Array[Dictionary] = _trace()["frames"]
	var initial_y := {}
	var initial_dir := {}
	var moved_up := 0
	for i in 120:
		for a: Dictionary in frames[i]["acts"]:
			if int(a["handle"]) != SimScript.HANDLE_BOSS_EXPLOSION:
				continue
			var id := String(a["id"])
			var d := int(a["dir"])
			if not (d in [6, 7, 8, 9, 10]):
				return "Boss Explosion %s con dirección inválida: %d" % [id, d]
			var py := (a["position"] as Vector2).y
			if not initial_y.has(id):
				initial_y[id] = py
				initial_dir[id] = d
			elif py < float(initial_y[id]) - 10.0:
				moved_up += 1
	if moved_up == 0:
		return "ninguna Boss Explosion subió más de 10 px en 120 ticks"
	return true


func test_isla_oculta_hasta_ascenso() -> Variant:
	var tr := _trace()
	for a: Dictionary in tr["init_actors"]:
		if int(a["handle"]) == SimScript.HANDLE_ISLAND:
			return "Angel Island no debe aparecer en tick 0"
	var first_island_y := INF
	var prev_island_y := INF
	for fr: Dictionary in tr["frames"]:
		var isl := _find_actor(fr["acts"], "island")
		if isl.is_empty():
			continue
		var iy := (isl["position"] as Vector2).y
		if first_island_y == INF:
			first_island_y = iy
			if iy >= 289.0:
				return "Angel Island apareció antes de empezar a subir: y=%s" % str(iy)
		elif iy > prev_island_y:
			return "Angel Island bajó tras aparecer: %s -> %s" % [str(prev_island_y), str(iy)]
		prev_island_y = iy
	if first_island_y == INF:
		return "Angel Island nunca apareció durante la cinemática"
	return true


func test_tinta_de_efectos() -> Variant:
	var frames: Array[Dictionary] = _trace()["frames"]
	var found_or := {}
	var found_normal := {}
	for fr: Dictionary in frames:
		for a: Dictionary in fr["acts"]:
			var h := int(a["handle"])
			var bl := String(a["blend"])
			if h in [
				SimScript.HANDLE_SUPER_SONIC_2,
				SimScript.HANDLE_EXPLOSION,
				SimScript.HANDLE_EXPLOSION_2,
				SimScript.HANDLE_BOSS_EXPLOSION,
				SimScript.HANDLE_EMERALD_SPARKLE,
			]:
				found_or[h] = bl
			elif h in [
				SimScript.HANDLE_TORNADO,
				SimScript.HANDLE_SUPER_SONIC,
				SimScript.HANDLE_ME_2,
				SimScript.HANDLE_ISLAND,
			]:
				found_normal[h] = bl
	for h in [
		SimScript.HANDLE_SUPER_SONIC_2,
		SimScript.HANDLE_EXPLOSION,
		SimScript.HANDLE_EXPLOSION_2,
		SimScript.HANDLE_BOSS_EXPLOSION,
		SimScript.HANDLE_EMERALD_SPARKLE,
	]:
		if not found_or.has(h) or found_or[h] != "or":
			return "handle %d debe tener blend 'or', dio %s" % [h, str(found_or.get(h, "AUSENTE"))]
	for h in [
		SimScript.HANDLE_TORNADO,
		SimScript.HANDLE_SUPER_SONIC,
		SimScript.HANDLE_ME_2,
		SimScript.HANDLE_ISLAND,
	]:
		if not found_normal.has(h) or found_normal[h] != "normal":
			return "handle %d debe tener blend 'normal', dio %s" % [h, str(found_normal.get(h, "AUSENTE"))]
	return true
