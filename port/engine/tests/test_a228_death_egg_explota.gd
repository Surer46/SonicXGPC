extends RefCounted
## A228: cinemática The Destruction of Angel Island tras Final Fall Acto 2.

const VIEW_320 := Vector2i(320, 240)
const VIEW_427 := Vector2i(427, 240)
const VIEW_520 := Vector2i(520, 240)
const VIEW_576 := Vector2i(576, 240)


static func _make_scene(size: Vector2i = VIEW_427, mobile: bool = false, seed_val: int = 2007) -> AngelIslandDestruction:
	var sc := AngelIslandDestruction.new()
	sc.auto_change_scene = false
	sc.auto_step = false
	sc.setup(size, mobile, GameAudio.shared(), seed_val)
	return sc


static func _key(keycode: Key) -> InputEventKey:
	var ev := InputEventKey.new()
	ev.physical_keycode = keycode
	ev.keycode = keycode
	ev.pressed = true
	ev.echo = false
	return ev


static func _joy(btn: JoyButton) -> InputEventJoypadButton:
	var ev := InputEventJoypadButton.new()
	ev.button_index = btn
	ev.pressed = true
	return ev


static func _touch(pos: Vector2) -> InputEventScreenTouch:
	var ev := InputEventScreenTouch.new()
	ev.position = pos
	ev.pressed = true
	return ev


func test_determinismo_misma_semilla() -> Variant:
	var snaps_a: Array[Dictionary] = []
	var snaps_b: Array[Dictionary] = []
	for run in 2:
		var sim := AngelIslandDestructionSim.new()
		sim.reset(2007)
		for t in 1100:
			sim.step()
			if t % 60 == 0 or sim.is_finished():
				if run == 0:
					snaps_a.append(sim.timeline_snapshot())
				else:
					snaps_b.append(sim.timeline_snapshot())
			if sim.is_finished():
				break
	if snaps_a != snaps_b:
		return "la simulación no es determinista con la misma semilla"
	if snaps_a.is_empty() or not bool(snaps_a[snaps_a.size() - 1]["finished"]):
		return "la cinemática no terminó en 1100 ticks: %s" % str(snaps_a.back() if not snaps_a.is_empty() else {})
	return true


func test_linea_de_tiempo_y_tornado_sale_antes_del_resplandor() -> Variant:
	var sim := AngelIslandDestructionSim.new()
	sim.reset(2007)
	sim.set_view_width(float(VIEW_576.x))
	var sounds: Array[String] = []
	sim.sound_requested.connect(func(s: String) -> void: sounds.append(s))

	var depart_tick := -1
	var exp_tick := -1
	var exit_tick := -1
	var glow_tick := -1
	var whiteout_tick := -1
	var prev_state := sim.tornado_state()

	for t in 1100:
		sim.step()
		var st := sim.tornado_state()
		if depart_tick < 0 and st == AngelIslandDestructionSim.TornadoState.LEG_1:
			depart_tick = t
		if exp_tick < 0 and st == AngelIslandDestructionSim.TornadoState.LEG_2_DAMAGED:
			exp_tick = t
		if exit_tick < 0 and st == AngelIslandDestructionSim.TornadoState.EXITED:
			exit_tick = t
		if glow_tick < 0 and sim.glow_started_tick() >= 0:
			glow_tick = sim.glow_started_tick()
		if whiteout_tick < 0 and sim.whiteout_tick() >= 0:
			whiteout_tick = sim.whiteout_tick()
		prev_state = st
		if sim.is_finished():
			break

	if prev_state != AngelIslandDestructionSim.TornadoState.EXITED:
		return "Tornado no salió de la vista: state=%d" % prev_state
	if sim.tornado_explosion_count() != 1:
		return "Tornado debe explotar exactamente 1 vez, dio %d" % sim.tornado_explosion_count()
	# A333: 44 px a la misma velocidad que el resto de la salida.
	if exp_tick - depart_tick != 71:
		return "Tornado tramo 1 debe durar 71 ticks a 0,625 px/tick: dio %d" % (exp_tick - depart_tick)
	if exit_tick < 0 or glow_tick < 0 or exit_tick >= glow_tick:
		return "Tornado debe salir antes del resplandor: exit=%d glow=%d" % [exit_tick, glow_tick]
	if whiteout_tick <= glow_tick or not sim.is_finished():
		return "orden resplandor -> blanco -> fin inválido: glow=%d white=%d fin=%s" % [
			glow_tick, whiteout_tick, str(sim.is_finished())
		]
	if not sounds.has(SampleNames.AID_FRAGMENT) or not sounds.has(SampleNames.AID_TORNADO_BOOM) \
			or not sounds.has(SampleNames.AID_GLOW) or not sounds.has(SampleNames.AID_FINAL_FLASH):
		return "faltan sonidos requeridos: %s" % str(sounds)
	return true


func test_vistas_320_a_576_y_redimension_en_marcha() -> Variant:
	var sc := _make_scene(VIEW_320, false, 2007)
	var preloaded := sc.view().preloaded_texture_count()
	if preloaded <= 0:
		sc.free()
		return "no se precargaron texturas usadas"

	for sz: Vector2i in [VIEW_320, VIEW_427, VIEW_520, VIEW_576]:
		sc.resize_view(sz)
		sc.step()
		var bg := sc.view().background_rect()
		var wo := sc.view().whiteout_rect()
		if bg.size != Vector2(sz) or wo.size != Vector2(sz):
			var msg := "fondo/blanco no cubren %s: bg=%s wo=%s" % [str(sz), str(bg.size), str(wo.size)]
			sc.free()
			return msg
		var tiles := sc.view().cloud_tiles("cloud_1")
		if tiles.is_empty():
			sc.free()
			return "no hay tiles de nube para %s" % str(sz)
		var min_x := 99999.0
		var max_x := -99999.0
		for sp in tiles:
			if not sp.visible or sp.texture == null:
				continue
			var tile_w := sp.region_rect.size.x if sp.region_enabled else float(sp.texture.get_width())
			min_x = minf(min_x, sp.position.x)
			max_x = maxf(max_x, sp.position.x + tile_w)
		if min_x > 0.0 or max_x < float(sz.x):
			var msg := "nubes con huecos en %s: [%.1f..%.1f]" % [str(sz), min_x, max_x]
			sc.free()
			return msg
		var persp := sc.view().perspective_rect()
		if persp == null or persp.size != Vector2(sz):
			var msg := "perspectiva no cubre %s" % str(sz)
			sc.free()
			return msg
		if bg.color != AngelIslandDestructionData.SKY_COLOR:
			sc.free()
			return "color de fondo no coincide con SKY_COLOR"
	if not (AngelIslandDestructionData.HANDLE_BAR_AO5 in AngelIslandDestructionView.FULLSCREEN_HANDLES):
		sc.free()
		return "bar_ao5 (858) debe estar en FULLSCREEN_HANDLES"

	sc.free()
	return true


func test_efectos_bolas_rayos_y_estelas() -> Variant:
	var sim := AngelIslandDestructionSim.new()
	sim.reset(2007)
	var max_smokes := 0
	var smoke_lifetimes: Dictionary = {}
	var seen_smoke_scales: Array[float] = []
	var streek_offsets: Dictionary = {}
	var non_zero_streek := false
	var streek_drift := false
	var exp_near_latest := 0
	var exp_total := 0
	var seen_exps: Dictionary = {}
	for _t in 400:
		var de := sim._get_actor("death_egg")
		sim.step()
		if de == null:
			continue
		var smoke_count := 0
		var latest_frag: AngelIslandDestructionActor = null
		for a in sim.actors():
			if a.handle == AngelIslandDestructionData.HANDLE_FRAGMENT_AO6:
				latest_frag = a
			elif a.handle == AngelIslandDestructionData.HANDLE_SMOKE_AO19:
				smoke_count += 1
				smoke_lifetimes[a.id] = int(smoke_lifetimes.get(a.id, 0)) + 1
				if a.alt_z == 15:
					seen_smoke_scales.append(a.scale)
			elif a.handle == AngelIslandDestructionData.HANDLE_STREEK:
				var off := Vector2(a.x - de.x, a.y - de.y)
				if off.length() > 1.0:
					non_zero_streek = true
				if streek_offsets.has(a.id):
					if (off - (streek_offsets[a.id] as Vector2)).length() > 0.01:
						streek_drift = true
				else:
					streek_offsets[a.id] = off
			elif a.handle == AngelIslandDestructionData.HANDLE_BOSS_EXPLOSION and not seen_exps.has(a.id):
				seen_exps[a.id] = true
				exp_total += 1
				if latest_frag != null and absf(a.x - latest_frag.x) <= 9.0 and absf(a.y - latest_frag.y) <= 8.0:
					exp_near_latest += 1
		max_smokes = maxi(max_smokes, smoke_count)
	var max_life := 0
	for life_var in smoke_lifetimes.values():
		max_life = maxi(max_life, int(life_var))
	if max_life < 60 or max_smokes < 8:
		return "bolas blancas (861) duran poco o hay pocas: life=%d max=%d" % [max_life, max_smokes]
	if seen_smoke_scales.is_empty() or seen_smoke_scales[0] >= 0.99 or seen_smoke_scales[0] <= 0.1:
		return "bolas blancas (861) no encogen de forma continua: %s" % str(seen_smoke_scales.slice(0, 5))
	if not non_zero_streek:
		return "todos los rayos (853) nacieron en el centro del Death Egg"
	if streek_drift:
		return "un rayo (853) no conservó su separación respecto al Death Egg"
	if exp_total == 0 or exp_near_latest < exp_total - 2:
		return "estelas (860) no siguen al fragmento más reciente: %d/%d" % [exp_near_latest, exp_total]
	return true


func test_skip_pc_mando_tactil() -> Variant:
	for cfg in [
		{"tag": "key_p", "ev": _key(KEY_P), "mobile": false, "saved": MenuRoutes.DATA_SELECT_SCENE, "expected": MenuRoutes.DATA_SELECT_SCENE},
		{"tag": "pad_start", "ev": _joy(JOY_BUTTON_START), "mobile": false, "saved": MenuRoutes.ACT_SELECT_SCENE, "expected": MenuRoutes.ACT_SELECT_SCENE},
		{"tag": "touch", "ev": _touch(Vector2(100, 100)), "mobile": true, "saved": "", "expected": MenuRoutes.MAIN_MENU_SCENE},
	]:
		MenuRoutes.set_cutscene_return(str(cfg["saved"]))
		var sc := _make_scene(VIEW_427, bool(cfg["mobile"]), 2007)
		var req: Array[String] = []
		sc.next_scene_requested.connect(func(p: String) -> void: req.append(p))
		sc._input(cfg["ev"])
		var fin := sc.is_finished()
		sc.free()
		var expected := str(cfg["expected"])
		if not fin or req != [expected]:
			return "SKIP (%s) falló: fin=%s req=%s exp=%s" % [str(cfg["tag"]), str(fin), str(req), expected]
	return true


func test_flujo_final_fall_2_y_fuera_de_act_select() -> Variant:
	if ActCatalog.is_catalog_scene(AngelIslandDestruction.SCENE_PATH):
		return "la cinemática no debe aparecer en ActCatalog / Act Select"
	if ActCatalog.cutscene_after(AngelIslandDestruction.FINAL_FALL_2_SCENE) != AngelIslandDestruction.SCENE_PATH:
		return "ActCatalog no declara la cinemática tras Final Fall 2"
	MenuRoutes.reset_character_session()
	var session := LevelSession.new()
	var dummy_level := _DummyLevel.new()
	session.auto_change_scene = false
	session.in_session = false
	session._level = dummy_level
	session._scene_path = AngelIslandDestruction.FINAL_FALL_2_SCENE
	var req: Array[String] = []
	session.scene_requested.connect(func(p: String) -> void: req.append(p))
	session._on_act_finished(0)
	var target := session._target
	var fade := session.fade_rect()
	var is_white := fade != null and is_equal_approx(fade.color.r, 1.0) \
		and is_equal_approx(fade.color.g, 1.0) and is_equal_approx(fade.color.b, 1.0)
	for _i in LevelSession.FADE_OUT_TICKS:
		session.step()
	var ret := MenuRoutes.consume_cutscene_return()
	session.free()
	dummy_level.free()
	if target != AngelIslandDestruction.SCENE_PATH or req != [AngelIslandDestruction.SCENE_PATH]:
		return "Final Fall 2 no fue a la cinemática: target=%s req=%s" % [target, str(req)]
	if ret != "res://levels/peak_panic/act_1/peak_panic_1.tscn":
		return "destino guardado para la cinemática inválido: %s" % ret
	if not is_white:
		return "transición desde Final Fall 2 no es fundido a blanco"
	return true


func test_curva_perspectiva_nubes() -> Variant:
	var sc := _make_scene(VIEW_320, false, 2007)
	var persp := sc.view().perspective_rect()
	if persp == null or not (persp.material is ShaderMaterial):
		sc.free()
		return "PerspectiveClouds no tiene ShaderMaterial"
	var mat := persp.material as ShaderMaterial
	var zoom := float(mat.get_shader_parameter("zoom"))
	var center_y := float(mat.get_shader_parameter("center_y"))
	var code := mat.shader.code if mat.shader != null else ""
	sc.free()

	if center_y < 120.0 / 240.0 or center_y > 140.0 / 240.0:
		return "center_y fuera de [120..140]/240: %.4f" % center_y
	if zoom <= 0.0:
		return "zoom debe ser positivo: %.4f" % zoom
	if not code.contains("center_y + (SCREEN_UV.y - center_y) / factor"):
		return "el shader no usa la fórmula inversa desde center_y"

	var f_edge := 1.0 + zoom
	var top_center := 95.0 / 240.0
	var bot_center := 185.0 / 240.0
	var top_edge := center_y + (top_center - center_y) * f_edge
	var bot_edge := center_y + (bot_center - center_y) * f_edge
	if top_edge >= top_center:
		return "la nube superior debe subir en el borde: centro=%.3f borde=%.3f" % [top_center, top_edge]
	if bot_edge <= bot_center:
		return "la nube inferior debe bajar en el borde: centro=%.3f borde=%.3f" % [bot_center, bot_edge]
	var src_top := center_y + (0.0 - center_y) / f_edge
	var src_bot := center_y + (1.0 - center_y) / f_edge
	if src_top < 0.0 or src_bot > 1.0:
		return "la curva genera huecos en los bordes: src_top=%.3f src_bot=%.3f" % [src_top, src_bot]
	return true



## Nivel ficticio para _on_act_finished: expone players[0].shield sin montar
## una escena de nivel de verdad (un Node vacío lanza SCRIPT ERROR ahí).
class _DummyPlayer:
	var shield: int = 0

class _DummyLevel extends Node:
	var players: Array = [_DummyPlayer.new()]
