extends RefCounted
## Pruebas de A93: The Doomsday, vuelo suave, escenario, HUD, tarjeta, catálogo y F1.

const DOOMSDAY_SCENE := preload("res://levels/the_doomsday/flight/the_doomsday.tscn")
const FINAL_FALL_1 := preload("res://levels/final_fall/act_1/final_fall_1.tscn")

const VIEW_16_9 := Vector2i(427, 240)
const VIEW_16_10 := Vector2i(384, 240)
const VIEW_4_3 := Vector2i(320, 224)
const ALL_VIEWS := [VIEW_16_9, VIEW_16_10, VIEW_4_3]


class ScriptedInput extends InputSource:
	var frames: Array = []
	var index: int = 0
	var poll_count: int = 0

	func poll() -> InputState:
		poll_count += 1
		if index < frames.size():
			var s: InputState = frames[index]
			index += 1
			return s
		return InputState.new()


static func _make_level(view: Vector2i = VIEW_16_9, inp: InputSource = null, seed_val: int = 1) -> Array:
	var lv := FlightLevel.new()
	lv.auto_step = false
	lv.setup(view, seed_val)
	lv.set_spawning_enabled(false)
	lv.set_boss_enabled(false)
	var p := lv.add_player(inp if inp != null else ScriptedInput.new())
	return [lv, p]


static func _advance_past_entry(lv: FlightLevel, p: FlightPlayer) -> int:
	var ticks := 0
	while p.state == FlightPlayer.State.ENTERING and ticks < 120:
		lv.tick()
		ticks += 1
	return ticks


static func _key(keycode: Key, pressed := true, echo := false) -> InputEventKey:
	var ev := InputEventKey.new()
	ev.physical_keycode = keycode
	ev.pressed = pressed
	ev.echo = echo
	return ev


func test_velocidades_aceleracion_limites_balanceo_inclinacion_y_empuje() -> Variant:
	var inp := ScriptedInput.new()
	var pair := _make_level(VIEW_16_9, inp)
	var lv: FlightLevel = pair[0]
	var p: FlightPlayer = pair[1]
	_advance_past_entry(lv, p)

	# 1. Aceleración vertical gradual: 0.1875 px/tick (48 sub) hasta -2 (-512).
	inp.frames = []
	inp.index = 0
	for _i in 20:
		inp.frames.append(InputState.make(false, false, true, false))
	lv.tick()
	var ysp_1 := p.ysp_sub
	lv.tick()
	var ysp_2 := p.ysp_sub
	for _i in 18:
		lv.tick()
	var ysp_up_cap := p.ysp_sub

	# 2. Vertical abajo: acelera desde -512 hacia +512 a 48 sub/tick.
	inp.frames = []
	inp.index = 0
	for _i in 30:
		inp.frames.append(InputState.make(false, false, false, true))
	lv.tick()
	var ysp_turn := p.ysp_sub
	for _i in 29:
		lv.tick()
	var ysp_down_cap := p.ysp_sub

	# 3. Sin pulsar vertical: vuelve a 0 gradualmente.
	inp.frames = []
	inp.index = 0
	for _i in 20:
		inp.frames.append(InputState.make())
	lv.tick()
	var ysp_release := p.ysp_sub
	for _i in 19:
		lv.tick()
	var ysp_idle := p.ysp_sub

	# 4. Horizontal: derecha +2 (+512), izquierda -4 (-1024), nada o ambas -1 (-256), acel 0.25 (64).
	p.x_sub = 200 * PhysicsConstants.SUBPIXELS_PER_PIXEL
	p.xsp_sub = 0
	inp.frames = []
	inp.index = 0
	for _i in 12:
		inp.frames.append(InputState.make(false, true))
	lv.tick()
	var xsp_r1 := p.xsp_sub
	for _i in 11:
		lv.tick()
	var xsp_r_cap := p.xsp_sub

	# Izquierda: hacia -1024 a 64/tick.
	p.x_sub = 250 * PhysicsConstants.SUBPIXELS_PER_PIXEL
	p.xsp_sub = 0
	inp.frames = []
	inp.index = 0
	for _i in 20:
		inp.frames.append(InputState.make(true, false))
	lv.tick()
	var xsp_l1 := p.xsp_sub
	for _i in 19:
		lv.tick()
	var xsp_l_cap := p.xsp_sub

	# Ambas teclas a la vez -> deriva -1 (-256).
	p.x_sub = 200 * PhysicsConstants.SUBPIXELS_PER_PIXEL
	p.xsp_sub = 0
	inp.frames = []
	inp.index = 0
	for _i in 10:
		inp.frames.append(InputState.make(true, true))
	for _i in 10:
		lv.tick()
	var xsp_both := p.xsp_sub

	# 5. Límites de pantalla y puesta a 0 de velocidad + empuje externo en x = 20.
	p.x_sub = 22 * PhysicsConstants.SUBPIXELS_PER_PIXEL
	p.xsp_sub = -512
	p.external_push_x_sub = -768
	inp.frames = [InputState.make(true, false)]
	inp.index = 0
	lv.tick()
	var left_x := p.x_sub
	var left_xsp := p.xsp_sub
	var left_push := p.external_push_x_sub

	# Borde derecho (ancho - 17 = 410).
	p.x_sub = 409 * PhysicsConstants.SUBPIXELS_PER_PIXEL
	p.xsp_sub = 512
	inp.frames = [InputState.make(false, true)]
	inp.index = 0
	lv.tick()
	var right_x := p.x_sub
	var right_xsp := p.xsp_sub

	# Borde superior (12) e inferior (240 - 17 = 223): llega frenando (A364).
	p.y_sub = 13 * PhysicsConstants.SUBPIXELS_PER_PIXEL
	p.ysp_sub = -512
	inp.frames = [InputState.make(false, false, true, false)]
	for _i in 12:
		inp.index = 0
		lv.tick()
	var top_y := p.y_sub
	var top_ysp := p.ysp_sub

	p.y_sub = 222 * PhysicsConstants.SUBPIXELS_PER_PIXEL
	p.ysp_sub = 512
	inp.frames = [InputState.make(false, false, false, true)]
	for _i in 12:
		inp.index = 0
		lv.tick()
	var bot_y := p.y_sub
	var bot_ysp := p.ysp_sub

	# 6. Balanceo: solo afecta a collision_y_px(), no modifica y_sub.
	p.y_sub = 100 * PhysicsConstants.SUBPIXELS_PER_PIXEL
	p.ysp_sub = 0
	p.bob_angle_deg = 87 # tras tick pasa a 90 -> sin(90) = 1.0 -> +4 px
	inp.frames = [InputState.make()]
	inp.index = 0
	lv.tick()
	var bob_y_sub := p.y_sub
	var bob_col_y := p.collision_y_px()

	# 7. En The Doomsday el sprite va siempre recto (sin inclinación al subir o bajar).
	var assets := FlightSceneAssets.load_from_json("res://assets/doomsday/escena.json")
	var pv := FlightPlayerView.new()
	var pv_ok := pv.setup(assets, p, 768)
	p.vertical_input = -1
	for _i in 10:
		pv.tick()
	var rot_up := pv.sprite.rotation_degrees if pv.sprite != null else 999.0
	p.vertical_input = 0
	for _i in 10:
		pv.tick()
	var rot_zero := pv.sprite.rotation_degrees if pv.sprite != null else 999.0
	p.vertical_input = 1
	for _i in 10:
		pv.tick()
	var rot_down := pv.sprite.rotation_degrees if pv.sprite != null else 999.0
	var filter_mode := pv.sprite.texture_filter if pv.sprite != null else -1

	pv.free()
	lv.free()

	if ysp_1 != -48 or ysp_2 != -96 or ysp_up_cap != -512:
		return "aceleración vertical arriba inválida: ysp1=%d ysp2=%d cap=%d" % [ysp_1, ysp_2, ysp_up_cap]
	if ysp_turn != -464 or ysp_down_cap != 512:
		return "aceleración vertical abajo inválida: turn=%d cap=%d" % [ysp_turn, ysp_down_cap]
	if ysp_release != 464 or ysp_idle != 0:
		return "frenado vertical inválido: rel=%d idle=%d" % [ysp_release, ysp_idle]
	if xsp_r1 != 64 or xsp_r_cap != 512:
		return "aceleración horizontal derecha inválida: r1=%d cap=%d" % [xsp_r1, xsp_r_cap]
	if xsp_l1 != -64 or xsp_l_cap != -1024:
		return "aceleración horizontal izquierda inválida: l1=%d cap=%d" % [xsp_l1, xsp_l_cap]
	if xsp_both != -256:
		return "deriva con izq+der inválida: %d (esperaba -256)" % xsp_both
	if left_x != 20 * 256 or left_xsp != 0 or left_push != 0:
		return "límite izquierdo/empuje falló: x=%d xsp=%d push=%d" % [left_x, left_xsp, left_push]
	if right_x != 410 * 256 or right_xsp != 0:
		return "límite derecho falló: x=%d xsp=%d" % [right_x, right_xsp]
	if top_y != 12 * 256 or top_ysp != 0 or bot_y != 223 * 256 or bot_ysp != 0:
		return "límites verticales fallaron: top=(%d,%d) bot=(%d,%d)" % [top_y, top_ysp, bot_y, bot_ysp]
	if bob_y_sub != 100 * 256 or absf(bob_col_y - 104.0) > 0.01:
		return "balanceo alteró y_sub o colisión: y_sub=%d col_y=%s" % [bob_y_sub, str(bob_col_y)]
	if not pv_ok or rot_up != 0.0 or rot_zero != 0.0 or rot_down != 0.0:
		return "el sprite en vuelo debe ir siempre recto: ok=%s up=%s zero=%s down=%s" % [
			str(pv_ok), str(rot_up), str(rot_zero), str(rot_down)
		]
	if filter_mode != CanvasItem.TEXTURE_FILTER_NEAREST:
		return "FlightPlayerView no desactiva suavizado (filter=%d)" % filter_mode
	return true


func test_impulso_completo() -> Variant:
	var inp := ScriptedInput.new()
	var pair := _make_level(VIEW_16_9, inp)
	var lv: FlightLevel = pair[0]
	var p: FlightPlayer = pair[1]
	_advance_past_entry(lv, p)

	# 1. Con x >= 160 no activa el impulso.
	p.x_sub = 160 * PhysicsConstants.SUBPIXELS_PER_PIXEL
	inp.frames = [InputState.make(false, false, false, false, true, true)]
	inp.index = 0
	lv.tick()
	var timer_at_160 := p.boost_timer

	# 2. Con x < 160 y salto recién pulsado: 30 ticks sin control horizontal.
	# Tramos tras bajar 1: >20 (9x5=45), >15 (5x4=20), >12 (3x3=9), >8 (4x2=8), >5 (3x1=3), <=5 (6x0=0) -> +85 px.
	p.x_sub = 100 * PhysicsConstants.SUBPIXELS_PER_PIXEL
	p.xsp_sub = -512
	inp.frames = []
	inp.index = 0
	# Incluso pulsando izquierda durante todo el impulso, no hay control X.
	inp.frames.append(InputState.make(true, false, false, false, true, true))
	for _i in 29:
		inp.frames.append(InputState.make(true, false, false, false, false, true))
	# Tick 31 (tras acabar): sin pulsar horizontal, acelera desde 0 -> -64.
	inp.frames.append(InputState.make())

	var deltas: Array[int] = []
	for _i in 30:
		var prev_x := p.x_sub
		lv.tick()
		deltas.append((p.x_sub - prev_x) / PhysicsConstants.SUBPIXELS_PER_PIXEL)
	var x_after_boost := p.x_sub / PhysicsConstants.SUBPIXELS_PER_PIXEL
	var xsp_end := p.xsp_sub
	var timer_end := p.boost_timer
	lv.tick()
	var xsp_next := p.xsp_sub
	lv.free()

	if timer_at_160 != 0:
		return "impulso se activó con x = 160 (timer=%d)" % timer_at_160
	if timer_end != 0 or xsp_end != 0 or x_after_boost != 185:
		return "fin de impulso inválido: x=%d xsp=%d timer=%d" % [x_after_boost, xsp_end, timer_end]
	if deltas[0] != 5 or deltas[8] != 5 or deltas[9] != 4 or deltas[14] != 3 or deltas[17] != 2 or deltas[21] != 1 or deltas[24] != 0 or deltas[29] != 0:
		return "perfil de velocidades de impulso inesperado: %s" % str(deltas)
	if xsp_next != -64:
		return "tras el impulso la velocidad X no siguió desde 0: xsp=%d" % xsp_next
	return true


func test_entrada_tarjeta_y_tiempo() -> Variant:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null:
		return "sin SceneTree"

	var sc: Node2D = DOOMSDAY_SCENE.instantiate()
	tree.root.add_child(sc)
	if not sc.is_node_ready():
		sc._ready()

	var card: ActCard = sc.act_card
	var lv: FlightLevel = sc.level
	var p: FlightPlayer = sc.player
	var paused_with_card := lv.process_mode == Node.PROCESS_MODE_DISABLED
	var card_missing := card.missing_assets.duplicate() if card != null else ["no_card"]
	var zona_node := card.get_node_or_null("Art/Zona") as Sprite2D if card != null else null
	var zona_hidden := zona_node == null or not zona_node.visible
	var title0 := card.get_node_or_null("Art/Titulo0") as Sprite2D if card != null else null
	var title1 := card.get_node_or_null("Art/Titulo1") as Sprite2D if card != null else null
	var title_ok := title0 != null and title1 != null and title0.texture != null and title1.texture != null

	# Avanzar la tarjeta hasta su fin -> reanuda el nivel.
	if card != null:
		card.auto_step = false
		for _i in ActCard.END_TICK:
			card.step()
	var resumed_after_card := lv.process_mode != Node.PROCESS_MODE_DISABLED

	# Comprobar entrada (A95): robot avanza 240 ticks, Sonic entra a 5 px/tick,
	# choca (primer golpe -> 5 restantes), rebota y frena hasta x = 160; tiempo 0 hasta control.
	var start_x := p.x_sub / PhysicsConstants.SUBPIXELS_PER_PIXEL
	var start_y := p.y_sub / PhysicsConstants.SUBPIXELS_PER_PIXEL
	lv.auto_step = false
	p.input_source = ScriptedInput.new()
	for _i in 240:
		lv.tick()
	var x_after_240 := p.x_sub / PhysicsConstants.SUBPIXELS_PER_PIXEL
	lv.tick()
	var step1_dx := (p.x_sub / PhysicsConstants.SUBPIXELS_PER_PIXEL) - x_after_240
	var time_during_entry := p.act_time
	var entry_ticks := 241
	while p.state == FlightPlayer.State.ENTERING and entry_ticks < 450:
		lv.tick()
		entry_ticks += 1
	var end_x := p.x_sub / PhysicsConstants.SUBPIXELS_PER_PIXEL
	var end_xsp := p.xsp_sub
	var boss_hp_after_entry: int = lv.boss.hp if lv.boss != null else -1
	var time_at_control := p.act_time
	lv.tick()
	var time_after_1 := p.act_time

	tree.root.remove_child(sc)
	sc.free()

	if not paused_with_card or not resumed_after_card:
		return "pausa con tarjeta falló: paused=%s resumed=%s" % [str(paused_with_card), str(resumed_after_card)]
	if not card_missing.is_empty() or not zona_hidden or not title_ok:
		return "tarjeta de The Doomsday inválida: missing=%s zona_hidden=%s title_ok=%s" % [
			str(card_missing), str(zona_hidden), str(title_ok)
		]
	if start_x != -47 or start_y != 114 or x_after_240 != -47 or step1_dx != 5:
		return "inicio de entrada inválido: start=(%d,%d) x240=%d dx1=%d" % [start_x, start_y, x_after_240, step1_dx]
	if end_x != 160 or end_xsp != 0 or boss_hp_after_entry != 5 or entry_ticks >= 450:
		return "fin de entrada inválido: x=%d xsp=%d boss_hp=%d ticks=%d" % [end_x, end_xsp, boss_hp_after_entry, entry_ticks]
	if time_during_entry != 0 or time_at_control != 0 or time_after_1 != 1:
		return "act_time debe contar solo tras tomar control: during=%d at=%d after1=%d" % [
			time_during_entry, time_at_control, time_after_1
		]
	return true


func test_determinismo_y_mismo_recorrido_en_427_y_384() -> Variant:
	var seq: Array = []
	for i in 120:
		var up := (i % 20) < 7
		var down := (i % 20) >= 12 and (i % 20) < 17
		var right := (i % 30) < 12
		var left := (i % 30) >= 18 and (i % 30) < 24
		var jp := i == 40
		seq.append(InputState.make(left, right, up, down, jp, jp))

	var traces: Array = []
	for cfg in [
		{"view": VIEW_16_9, "seed": 77},
		{"view": VIEW_16_9, "seed": 77},
		{"view": VIEW_16_10, "seed": 77},
	]:
		var inp := ScriptedInput.new()
		inp.frames = seq.duplicate()
		var pair := _make_level(cfg["view"], inp, int(cfg["seed"]))
		var lv: FlightLevel = pair[0]
		var p: FlightPlayer = pair[1]
		var trace: Array = []
		for _t in 180:
			lv.tick()
			trace.append([p.x_sub, p.y_sub, p.xsp_sub, p.ysp_sub, p.boost_timer, p.act_time, lv.next_random(1000)])
		var polls := inp.poll_count
		lv.free()
		if polls != 180:
			return "poll() no se llamó exactamente una vez por tick: %d" % polls
		traces.append(trace)

	if traces[0] != traces[1]:
		return "misma entrada dio resultados distintos en dos corridas"
	if traces[0] != traces[2]:
		return "recorrido lejos de los bordes difiere entre 427x240 y 384x240"
	return true


func test_fondo_sin_huecos_60s_en_tres_vistas_y_death_egg() -> Variant:
	var assets := FlightSceneAssets.load_from_json("res://assets/doomsday/escena.json")
	if not assets.is_valid():
		return "no se pudo cargar port/assets/doomsday/escena.json"
	var dd_script := load("res://levels/the_doomsday/flight/the_doomsday.gd") as GDScript
	var cfg: Dictionary = dd_script.call("backdrop_config")
	if int(cfg.get("falling_right_margin", 0)) != 70:
		return "falling_right_margin esperado 70, obtenido %d" % int(cfg.get("falling_right_margin", 0))

	for view: Vector2i in ALL_VIEWS:
		var bg := FlightBackdrop.new()
		if not bg.setup(assets, cfg, view, 93):
			bg.free()
			return "FlightBackdrop.setup falló en %s" % str(view)
		var state_at_29s := ""
		var state_at_30s := ""
		var state_at_60s := ""
		var explosions_60s := 0
		var explosions_despues_30s := 0
		var falling_vis_60s := true
		var cov_err := ""
		var pos_inicio := bg.falling_pos
		var pos_30s := Vector2.ZERO
		var x_inicio := bg.falling_pos.x
		var x_60s := 0.0
		for t in 3600:
			bg.tick()
			if t == 0:
				x_inicio = bg.falling_pos.x
			if t % 30 == 0 or t == 3599:
				cov_err = bg.check_coverage()
				if cov_err != "":
					break
			if t == 29 * 60 - 1:
				state_at_29s = bg.falling_state
			elif t == 30 * 60 - 1:
				state_at_30s = bg.falling_state
				pos_30s = bg.falling_pos
			elif t == 30 * 60 + 5:
				explosions_despues_30s = bg.explosions_spawned
		state_at_60s = bg.falling_state
		explosions_60s = bg.explosions_spawned
		falling_vis_60s = bg.falling_sprite.visible if bg.falling_sprite != null else false
		x_60s = bg.falling_pos.x
		var desplazamiento_30s := pos_30s - pos_inicio
		var sky_y0 := int(bg.sky_sprites[0].position.y) if not bg.sky_sprites.is_empty() else -1
		bg.free()

		if cov_err != "":
			return "fondo con hueco en %s: %s" % [str(view), cov_err]
		if sky_y0 != 0:
			return "cielo no empieza en y=0 en %s (y=%d)" % [str(view), sky_y0]
		# Dirección 21 de 32 a 0,1 px/tick: a los 30 s se movió (-100, +150) ±2 px.
		if absf(desplazamiento_30s.x + 100.0) > 2.0 or absf(desplazamiento_30s.y - 150.0) > 2.0:
			return "Death Egg en %s: a los 30 s se movió %s" % [str(view), str(desplazamiento_30s)]
		if state_at_29s != "falling" or state_at_30s != "falling" or state_at_60s != "gone" or falling_vis_60s or explosions_60s <= 0 or explosions_despues_30s <= 0 or x_60s == x_inicio:
			return "Death Egg en %s: 29s=%s 30s=%s 60s=%s vis=%s exp=%d exp30s=%d x_inicio=%s x_60s=%s" % [
				str(view), state_at_29s, state_at_30s, state_at_60s, str(falling_vis_60s), explosions_60s, explosions_despues_30s, str(x_inicio), str(x_60s)
			]
	return true


func test_hud_doomsday_y_final_fall_igual() -> Variant:
	# 1. Final Fall mantiene exactamente el mismo HUD (0 anillos, score 0, vidas 3).
	var ff: Node2D = FINAL_FALL_1.instantiate()
	var ff_ok: bool = ff.setup(VIEW_16_9, true, ScriptedInput.new())
	var ff_hud: LevelHud = ff.hud
	var ff_rings := ff_hud.rings_text if ff_hud != null else ""
	var ff_score := ff_hud.score_text if ff_hud != null else ""
	var ff_lives := ff_hud.lives_text if ff_hud != null else ""
	ff.free()

	# 2. The Doomsday comparte LevelHud, arranca con 50 anillos e is_super sin encender icono.
	var dd: Node2D = DOOMSDAY_SCENE.instantiate()
	var dd_ok: bool = dd.setup(VIEW_16_9, true, ScriptedInput.new())
	var dd_hud: LevelHud = dd.hud
	var dd_rings := dd_hud.rings_text if dd_hud != null else ""
	var dd_effects := LevelHud.active_effects(dd.player)
	var dd_is_super: bool = dd.player.is_super
	var dd_touch := dd.touch_controls != null
	dd.free()

	if not ff_ok or ff_rings != "0" or ff_score != "0" or ff_lives != "3":
		return "HUD de Final Fall cambió: ok=%s rings='%s' score='%s' lives='%s'" % [
			str(ff_ok), ff_rings, ff_score, ff_lives
		]
	if not dd_ok or dd_rings != "50" or not dd_is_super or not dd_effects.is_empty() or not dd_touch:
		return "HUD/táctil de The Doomsday inválido: ok=%s rings='%s' is_super=%s fx=%s touch=%s" % [
			str(dd_ok), dd_rings, str(dd_is_super), str(dd_effects), str(dd_touch)
		]
	return true


func test_catalogo_start_game_y_f1() -> Variant:
	var prev_dbg: Variant = GameProgress.force_debug_build
	var prev_acts: Variant = GameProgress.force_completed_acts
	DebugLevelReturn.cleanup_for_tests()

	# 1. Catálogo: THE DOOMSDAY primero con en_desarrollo=true, START, miniatura 4026.
	GameProgress.force_debug_build = true
	GameProgress.force_completed_acts = 0
	var vis_dbg := ActCatalog.visible_zones()
	GameProgress.force_debug_build = false
	GameProgress.force_completed_acts = 2
	var vis_rel := ActCatalog.visible_zones()
	var start_scene := MenuRoutes.first_level_scene()

	# 2. F1 desde The Doomsday en debug regresa a Act Select.
	var tree := Engine.get_main_loop() as SceneTree
	GameProgress.force_debug_build = true
	var dbg_ret := DebugLevelReturn.arm_for_level(tree)
	var returned: Array[String] = []
	if dbg_ret != null:
		dbg_ret.auto_change_scene = false
		dbg_ret.return_requested.connect(func(p: String) -> void: returned.append(p))
	var f1_ok := dbg_ret != null and dbg_ret.handle_input(_key(KEY_F1, true))

	DebugLevelReturn.cleanup_for_tests()
	GameProgress.force_debug_build = prev_dbg
	GameProgress.force_completed_acts = prev_acts

	if vis_dbg.size() != ActCatalog.ZONES.size() or str(vis_dbg[0]["id"]) != "the_doomsday" or not bool(vis_dbg[0]["jugable"]):
		return "en debug THE DOOMSDAY debe ser la primera zona jugable de %d: %s" % [ActCatalog.ZONES.size(), str(vis_dbg)]
	var dd_acts: Array = vis_dbg[0]["actos"]
	if dd_acts.size() != 1 or str((dd_acts[0] as Dictionary)["nombre"]) != "START":
		return "acto de THE DOOMSDAY debe llamarse START: %s" % str(dd_acts)
	if not FileAccess.file_exists(str(vis_dbg[0]["miniatura"])):
		return "falta miniatura de THE DOOMSDAY: %s" % str(vis_dbg[0]["miniatura"])
	if vis_rel.size() != ActCatalog.ZONES.size() or str(vis_rel[0]["id"]) != "the_doomsday" or not bool(vis_rel[0]["jugable"]) or not bool(vis_rel[1]["jugable"]) or bool(vis_rel[2]["jugable"]):
		return "en publicación con 2 actos THE DOOMSDAY y FINAL FALL deben ser jugables y la 3ª bloqueada: %s" % str(vis_rel)
	if start_scene != "res://levels/the_doomsday/flight/the_doomsday.tscn":
		return "START GAME debe abrir The Doomsday, dio: %s" % start_scene
	if not f1_ok or returned != [MenuRoutes.ACT_SELECT_SCENE]:
		return "F1 en debug no devolvió a Act Select: ok=%s ret=%s" % [str(f1_ok), str(returned)]
	return true
