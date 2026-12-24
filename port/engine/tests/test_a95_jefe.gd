extends RefCounted
## Pruebas de A95: The Doomsday, robot de Eggman, cohetes, láser, victoria y catálogo.

const DOOMSDAY_SCENE := preload("res://levels/the_doomsday/flight/the_doomsday.tscn")
const VIEW_16_9 := Vector2i(427, 240)
const VIEW_16_10 := Vector2i(384, 240)
const VIEW_4_3 := Vector2i(320, 224)
const ALL_VIEWS := [VIEW_16_9, VIEW_16_10, VIEW_4_3]


class IdleInput extends InputSource:
	func poll() -> InputState:
		return InputState.new()


class HoldInput extends InputSource:
	var state: InputState = InputState.new()

	func poll() -> InputState:
		return state


class AutoBossInput extends InputSource:
	var level: FlightLevel = null
	var player: FlightPlayer = null

	func poll() -> InputState:
		if level == null or player == null or level.boss == null:
			return InputState.new()
		var b := level.boss as FlightBoss
		var up := false
		var down := false
		var left := false
		var right := false
		var jump := false
		var py := player.collision_y_px()
		var px := player.x_px()

		# Si hay láser en aviso o activo, apartarse de su banda vertical.
		if not b.lasers.is_empty():
			var l: Dictionary = b.lasers[0]
			var ly := float(l["y_px"])
			if int(l["phase"]) != FlightBoss.LaserPhase.TRACKING:
				if py >= ly - 16.0 and py <= ly + 66.0:
					if ly > 100.0:
						up = true
					else:
						down = true
				return InputState.make(left, right, up, down, jump, jump)

		# Cuando el jefe espera o se acerca, volar hacia él para golpearlo.
		if b.state == FlightBoss.State.WAITING_HIT or b.state == FlightBoss.State.APPROACHING:
			var by := b.collision_y_px()
			if py < by - 6.0:
				down = true
			elif py > by + 6.0:
				up = true
			if px < b.x_px():
				right = true
				if px < 155.0 and player.boost_timer == 0:
					jump = true
		else:
			# Mientras el jefe está fuera, mantener altura centrada para recoger anillos.
			if py < 114.0:
				down = true
			elif py > 126.0:
				up = true
			if px < 140.0:
				right = true
		return InputState.make(left, right, up, down, jump, jump)


static func _make_level(view: Vector2i = VIEW_16_9, inp: InputSource = null, seed_val: int = 95) -> Array:
	var lv := FlightLevel.new()
	lv.auto_step = false
	var hz := FlightHazards.new()
	lv.set_hazards(hz)
	var b := FlightBoss.new()
	b.hazards = hz
	lv.set_boss(b)
	lv.setup(view, seed_val)
	lv.set_spawning_enabled(false)
	var p := lv.add_player(inp if inp != null else IdleInput.new())
	return [lv, p]


static func _advance_past_entry(lv: FlightLevel, p: FlightPlayer) -> int:
	var ticks := 0
	while p.state == FlightPlayer.State.ENTERING and ticks < 480:
		lv.tick()
		ticks += 1
	return ticks


func test_entrada_primer_golpe_y_rebote_sin_teletransporte() -> Variant:
	for view: Vector2i in ALL_VIEWS:
		var pair := _make_level(view, IdleInput.new(), 95)
		var lv: FlightLevel = pair[0]
		var p: FlightPlayer = pair[1]
		var b := lv.boss as FlightBoss

		var rest_x := int(roundi(b.x_px()))
		var base_y := int(roundi(b.y_px()))
		var hp0 := b.hp

		# Primeros 240 ticks: robot avanza 1 px/tick, Sonic espera en -47.
		for _i in 240:
			lv.tick()
		var bx_240 := int(roundi(b.x_px()))
		var px_240 := int(roundi(p.x_px()))
		var bob_deg_240 := b.bob_angle_deg
		var state_240 := b.state

		# Siguiente tick: Sonic empieza a entrar a 5 px/tick.
		lv.tick()
		var dx_entry_1 := int(roundi(p.x_px())) - px_240

		# Continuar hasta que Sonic tome el control; vigilar que no haya teletransporte.
		var max_step := 0.0
		var prev_px := p.x_px()
		var saw_rebound := false
		var ticks := 241
		while p.state == FlightPlayer.State.ENTERING and ticks < 480:
			lv.tick()
			ticks += 1
			var step := absf(p.x_px() - prev_px)
			if step > max_step:
				max_step = step
			prev_px = p.x_px()
			if p.entry_phase == FlightPlayer.EntryPhase.REBOUNDING:
				saw_rebound = true

		var final_px := int(roundi(p.x_px()))
		var final_xsp := p.xsp_sub
		var hp_after := b.hp
		var b_state_after := b.state
		lv.free()

		if rest_x != view.x + 120 or base_y != 113 or hp0 != 6:
			return "reposo inicial inválido en %s: pos=(%d,%d) hp=%d" % [str(view), rest_x, base_y, hp0]
		if bx_240 != view.x + 120 - 240 or px_240 != -47 or state_240 != FlightBoss.State.ENTRY_WAIT_HIT:
			return "tras 240 ticks en %s: bx=%d px=%d st=%d" % [str(view), bx_240, px_240, state_240]
		if bob_deg_240 != (240 * 2) % 360:
			return "balanceo del robot incorrecto: deg=%d" % bob_deg_240
		if dx_entry_1 != 5:
			return "Sonic no entró a 5 px/tick en %s: dx=%d" % [str(view), dx_entry_1]
		if not saw_rebound or max_step > 5.5:
			return "rebote con teletransporte en %s: rebound=%s max_step=%s" % [str(view), str(saw_rebound), str(max_step)]
		if final_px != 160 or final_xsp != 0 or hp_after != 5 or ticks >= 480:
			return "fin de entrada en %s: x=%d xsp=%d hp=%d ticks=%d st=%d" % [
				str(view), final_px, final_xsp, hp_after, ticks, b_state_after
			]
	return true


func test_ciclo_por_cada_numero_de_golpes_y_sin_golpe_en_retroceso() -> Variant:
	var pair := _make_level(VIEW_16_9, IdleInput.new(), 11)
	var lv: FlightLevel = pair[0]
	var p: FlightPlayer = pair[1]
	var b := lv.boss as FlightBoss
	_advance_past_entry(lv, p)

	# Tras el golpe de entrada quedan 5 golpes y el robot está retrocediendo.
	# Verificar que tocarlo durante el retroceso NO quita golpes.
	var hp_before_retreat_touch := b.hp
	var retreat_touch_tested := false
	var retreat_steps: Array[int] = []
	var guard := 0
	while b.state == FlightBoss.State.RETREATING and guard < 200:
		var prev_bx := b.x_sub
		if not retreat_touch_tested:
			p.x_sub = b.x_sub
			p.y_sub = b.y_sub
			retreat_touch_tested = true
		lv.tick()
		retreat_steps.append(b.x_sub - prev_bx)
		guard += 1
	var hp_after_retreat_touch := b.hp
	if not retreat_touch_tested or hp_after_retreat_touch != hp_before_retreat_touch:
		var msg := "el robot recibió golpe mientras retrocedía: antes=%d después=%d" % [
			hp_before_retreat_touch, hp_after_retreat_touch
		]
		lv.free()
		return msg

	# Verificar aceleración del retroceso (pasos estrictamente crecientes mientras no llega al borde).
	if retreat_steps.size() < 4 or retreat_steps[1] <= retreat_steps[0]:
		var msg := "el retroceso no acelera: %s" % str(retreat_steps.slice(0, 5))
		lv.free()
		return msg

	# Recorrer cada ciclo de golpes restantes: 5, 4, 3, 2, 1.
	for expected_hp: int in [5, 4, 3, 2, 1]:
		if b.hp != expected_hp:
			var msg := "hp esperado %d, actual %d" % [expected_hp, b.hp]
			lv.free()
			return msg
		# Esperar a que termine OFFSCREEN_WAIT y medir su duración exacta.
		var wait_ticks := 0
		# Mantener a Sonic lejos de cohetes/láseres para no morir durante la medición del ciclo.
		while b.state == FlightBoss.State.OFFSCREEN_WAIT and wait_ticks < 700:
			p.rings = 50
			p.x_sub = 40 * 256
			p.y_sub = 20 * 256
			lv.tick()
			wait_ticks += 1
		var expected_wait := 240 + (6 - expected_hp) * 60
		if wait_ticks != expected_wait:
			var msg := "espera fuera de vista para hp=%d: dio %d, esperaba %d" % [expected_hp, wait_ticks, expected_wait]
			lv.free()
			return msg

		# Acercamiento a 1 px/tick hasta x = 220 en 427.
		var approach_ticks := 0
		var first_step_dx := 0
		while b.state == FlightBoss.State.APPROACHING and approach_ticks < 450:
			var prev_bx := b.x_sub
			p.rings = 50
			p.x_sub = 40 * 256
			lv.tick()
			if approach_ticks == 0:
				first_step_dx = prev_bx - b.x_sub
			approach_ticks += 1
		var fight_x := int(roundi(b.x_px()))
		if first_step_dx != 256 or fight_x != 220 or b.state != FlightBoss.State.WAITING_HIT:
			var msg := "acercamiento inválido para hp=%d: step=%d x=%d st=%d" % [expected_hp, first_step_dx, fight_x, b.state]
			lv.free()
			return msg

		# Golpear al robot y comprobar empuje mediano (si no es el sexto golpe).
		p.rings = 50
		p.clear_push()
		p.hit_stun_timer = 0
		p.hit_push_x_sub = 0
		p.x_sub = (fight_x - 30) * 256
		p.y_sub = b.y_sub
		lv.tick()
		if expected_hp > 1:
			if b.hp != expected_hp - 1 or b.state != FlightBoss.State.RETREATING or p.push_kind != FlightPlayer.PushKind.MEDIUM:
				var msg := "golpe %d falló: hp=%d st=%d push=%d" % [expected_hp, b.hp, b.state, p.push_kind]
				lv.free()
				return msg
			# Intentar golpear otra vez mientras retrocede: no debe bajar hp.
			var hp_check := b.hp
			p.x_sub = b.x_sub
			p.y_sub = b.y_sub
			lv.tick()
			if b.hp != hp_check:
				var msg := "recibió segundo golpe en retroceso en ciclo hp=%d" % expected_hp
				lv.free()
				return msg
			# Avanzar hasta que vuelva a OFFSCREEN_WAIT.
			var rguard := 0
			while b.state == FlightBoss.State.RETREATING and rguard < 200:
				p.rings = 50
				p.x_sub = 40 * 256
				lv.tick()
				rguard += 1
		else:
			if b.hp != 0 or b.state != FlightBoss.State.DEFEATED or not lv.victory:
				var msg := "sexto golpe no disparó victoria: hp=%d st=%d vic=%s" % [b.hp, b.state, str(lv.victory)]
				lv.free()
				return msg

	lv.free()
	return true


func test_tabla_de_ataques_completa_y_reinicio_contador() -> Variant:
	var expected := {
		5: {"rockets": [60, 120, 180, 240, 300], "lasers": []},
		4: {"rockets": [60, 120, 180, 240, 300, 360], "lasers": []},
		3: {"rockets": [60, 120], "lasers": [180]},
		2: {"rockets": [60, 120, 350, 410], "lasers": [180]},
		1: {"rockets": [60, 120, 180, 240, 300, 360, 420, 480], "lasers": [120, 320]},
	}
	for hp_val in [5, 4, 3, 2, 1]:
		var pair := _make_level(VIEW_16_9, IdleInput.new(), 20 + hp_val)
		var lv: FlightLevel = pair[0]
		var p: FlightPlayer = pair[1]
		var b := lv.boss as FlightBoss
		p.state = FlightPlayer.State.ACTIVE
		b.hp = hp_val
		b.state = FlightBoss.State.OFFSCREEN_WAIT
		b.x_sub = FlightBoss.rest_x_sub(VIEW_16_9)
		b.offscreen_wait_ticks = FlightBoss.wait_ticks_for_hp(hp_val)
		b.attack_tick = 0

		var r_ticks: Array[int] = []
		var l_ticks: Array[int] = []
		b.rocket_spawned.connect(func(_id: int, _x: float, _y: float, _a: int) -> void:
			r_ticks.append(b.attack_tick)
		)
		b.laser_started.connect(func(_id: int, _y: float) -> void:
			l_ticks.append(b.attack_tick)
		)

		var w := b.offscreen_wait_ticks
		for _t in w:
			p.rings = 50
			p.x_sub = 30 * 256
			p.y_sub = 20 * 256
			lv.tick()
		# Avanzar hasta que el robot entre en vista y verificar reinicio de attack_tick a 0.
		for _t in 20:
			p.rings = 50
			lv.tick()
		var atk_after_enter := b.attack_tick
		lv.free()

		var exp_r: Array = expected[hp_val]["rockets"]
		var exp_l: Array = expected[hp_val]["lasers"]
		if r_ticks != exp_r or l_ticks != exp_l:
			return "ataques incorrectos para hp=%d: rockets=%s (exp %s) lasers=%s (exp %s)" % [
				hp_val, str(r_ticks), str(exp_r), str(l_ticks), str(exp_l)
			]
		if atk_after_enter != 0:
			return "attack_tick no volvió a 0 al entrar en vista (hp=%d): %d" % [hp_val, atk_after_enter]
	return true


func test_cohete_nacimiento_curva_humo_explosiones_y_golpe() -> Variant:
	var hold := HoldInput.new()
	var pair := _make_level(VIEW_16_9, hold, 55)
	var lv: FlightLevel = pair[0]
	var p: FlightPlayer = pair[1]
	var b := lv.boss as FlightBoss
	p.state = FlightPlayer.State.ACTIVE
	p.x_sub = 200 * 256
	p.y_sub = 120 * 256
	b.hp = 5
	b.state = FlightBoss.State.OFFSCREEN_WAIT
	b.x_sub = FlightBoss.rest_x_sub(VIEW_16_9)
	b.offscreen_wait_ticks = 600
	b.attack_tick = 59

	var assets := FlightSceneAssets.load_from_json("res://assets/doomsday/escena.json")
	var dd_script := load("res://levels/the_doomsday/flight/the_doomsday.gd") as GDScript
	var bv := FlightBossView.new()
	var bv_ok := bv.setup(assets, lv, dd_script.call("boss_view_config"), 95)

	# 1. Nacimiento aleatorio: x = ancho + 20 (447, no 400), y = 120, ángulo en [-35..34].
	var spawn_info := []
	b.rocket_spawned.connect(func(_id: int, rx: float, ry: float, ang: int) -> void:
		spawn_info.append([int(roundi(rx)), int(roundi(ry)), ang])
	)
	lv.tick() # attack_tick -> 60 -> nace cohete
	var spawn_ok := spawn_info.size() == 1 \
		and int(spawn_info[0][0]) == VIEW_16_9.x + 20 \
		and int(spawn_info[0][1]) == 120 \
		and int(spawn_info[0][2]) >= -35 and int(spawn_info[0][2]) <= 34

	# 2. Curva determinista: ángulo +20 -> corrige -1 deg/tick, velocidad +1%/tick, deja humo.
	b.rockets.clear()
	bv.clear_visuals()
	var r := b.spawn_rocket_at(447.0, 120.0, 20)
	var spd0 := float(r["speed_px"])
	var y_prev := 120.0
	var went_down := false
	var later_went_up := false
	for _t in 32:
		p.x_sub = 30 * 256
		p.y_sub = 20 * 256
		lv.tick()
		bv.tick()
		if b.rockets.is_empty():
			break
		var cur_y := float(int(b.rockets[0]["y_sub"])) / 256.0
		if cur_y > y_prev:
			went_down = true
		elif went_down and cur_y < y_prev:
			later_went_up = true
		y_prev = cur_y
	var spd_after := float(b.rockets[0]["speed_px"]) if not b.rockets.is_empty() else 0.0
	var ang_after := int(b.rockets[0]["angle_deg"]) if not b.rockets.is_empty() else 999
	var smoke_count := bv.smoke_entries.size()

	# 3. Impacto con Sonic: 4 explosiones (765), animación 1, empuje -3 px/tick y baja 0,2/tick,
	#    sin control horizontal y sin recibir otro golpe hasta acabar.
	b.rockets.clear()
	bv.clear_visuals()
	var expl_counts: Array[int] = []
	b.rocket_exploded.connect(func(_id: int, _x: float, _y: float, cnt: int) -> void:
		expl_counts.append(cnt)
	)
	p.x_sub = 250 * 256
	p.y_sub = 120 * 256
	p.rings = 50
	hold.state = InputState.make(false, true) # intenta ir a la derecha durante el golpe
	b.spawn_rocket_at(260.0, p.collision_y_px(), 0)
	lv.tick()
	bv.tick()
	var rings_after_rocket := p.rings
	var expl_view_count := bv.explosion_entries.size()
	var hurt_active := p.hurt_timer > 0 and p.hit_stun_timer == PhysicsConstants.FLIGHT_HIT_STUN_TICKS

	# Intentar golpear con otro cohete mientras dura el golpe -> ignorado.
	b.spawn_rocket_at(p.x_px() + 4.0, p.collision_y_px(), 0)
	var x_before_push := p.x_sub
	lv.tick()
	var dx_during_stun := p.x_sub - x_before_push # debe ser -768 (-3 px/tick), ignorando hold right
	var second_hit_blocked := expl_counts.size() == 1

	# Avanzar el resto del stun (39 ticks) y comprobar el decaimiento de 0,2 px/tick (51 sub/tick).
	for _i in 39:
		p.x_sub = 300 * 256
		lv.tick()
	var push_decay_start := p.hit_push_x_sub
	lv.tick()
	var push_decay_step1 := p.hit_push_x_sub
	for _i in 20:
		p.x_sub = 300 * 256
		lv.tick()
	var invuln_after_end := p.is_hit_invulnerable()

	bv.free()
	lv.free()

	if not bv_ok or not spawn_ok:
		return "nacimiento de cohete inválido: bv_ok=%s spawn=%s" % [str(bv_ok), str(spawn_info)]
	if not went_down or not later_went_up or spd_after <= spd0 or ang_after >= 0:
		return "curva de cohete inválida: down=%s up=%s spd0=%s spd=%s ang=%d" % [
			str(went_down), str(later_went_up), str(spd0), str(spd_after), ang_after
		]
	if smoke_count <= 0:
		return "el cohete no generó humo (743)"
	if expl_counts != [4] or expl_view_count != 4 or rings_after_rocket != 50 or not hurt_active:
		return "impacto de cohete inválido: expl=%s view=%d rings=%d hurt=%s" % [
			str(expl_counts), expl_view_count, rings_after_rocket, str(hurt_active)
		]
	if dx_during_stun != -768 or not second_hit_blocked:
		return "empuje o invulnerabilidad de golpe falló: dx=%d blocked=%s" % [dx_during_stun, str(second_hit_blocked)]
	if push_decay_start != -768 or push_decay_step1 != -768 + PhysicsConstants.FLIGHT_HIT_PUSH_DECAY_SUB or invuln_after_end:
		return "decaimiento de empuje inválido: start=%d step1=%d invuln_end=%s" % [
			push_decay_start, push_decay_step1, str(invuln_after_end)
		]
	return true


func test_laser_fases_dano_unico_y_rotura_asteroides() -> Variant:
	var pair := _make_level(VIEW_16_9, IdleInput.new(), 77)
	var lv: FlightLevel = pair[0]
	var p: FlightPlayer = pair[1]
	var b := lv.boss as FlightBoss
	p.state = FlightPlayer.State.ACTIVE
	p.x_sub = 160 * 256
	p.y_sub = 120 * 256
	p.rings = 50
	b.state = FlightBoss.State.OFFSCREEN_WAIT
	b.x_sub = FlightBoss.rest_x_sub(VIEW_16_9)
	b.offscreen_wait_ticks = 999
	b.attack_tick = 0

	var assets := FlightSceneAssets.load_from_json("res://assets/doomsday/escena.json")
	var dd_script := load("res://levels/the_doomsday/flight/the_doomsday.gd") as GDScript
	var bv := FlightBossView.new()
	bv.setup(assets, lv, dd_script.call("boss_view_config"), 95)

	var l := b.spawn_laser([p])
	var lid := int(l["id"])

	# Ticks 0..99: sigue a Sonic (y - 20).
	for t in 100:
		p.rings = 50
		p.x_sub = 160 * 256
		p.y_sub = (100 + (t % 30)) * 256
		lv.tick()
		bv.tick()
	var y_at_100 := float(b.lasers[0]["y_px"])
	var rings_at_100 := p.rings

	# Ticks 100..129: quieto como aviso, medio transparente (alpha 0.5), no daña ni rompe asteroides.
	lv.hazards.spawn_asteroid_at(FlightHazards.AsteroidSize.LARGE, 300.0, y_at_100 + 25.0)
	p.y_sub = 30 * 256 # Sonic se mueve lejos; el láser NO debe seguirlo.
	lv.tick()
	bv.tick()
	var y_in_warn := float(b.lasers[0]["y_px"])
	var warn_alpha := (bv.laser_nodes[lid]["root"] as Node2D).modulate.a
	var ast_during_warn: int = lv.hazards.asteroids.size()
	for _t in 29:
		p.rings = 50
		p.x_sub = 160 * 256
		lv.tick()
		bv.tick()

	# Ticks 130..169: opaco (alpha 1.0), daña UNA SOLA VEZ (-5 anillos + golpe) y rompe asteroides.
	var broken_ast := [0]
	lv.hazards.asteroid_broken.connect(func(_id: int, _sz: int, _x: float, _y: float, _d: int) -> void:
		broken_ast[0] += 1
	)
	lv.hazards.asteroids.clear()
	lv.hazards.spawn_asteroid_at(FlightHazards.AsteroidSize.MEDIUM, 280.0, y_at_100 + 25.0)
	p.rings = 50
	p.x_sub = 220 * 256
	p.y_sub = int(roundi(y_at_100 + 25.0)) * 256
	lv.tick() # tick 130 (primer tick activo)
	bv.tick()
	var active_alpha := (bv.laser_nodes[lid]["root"] as Node2D).modulate.a
	var rings_after_hit1 := p.rings
	var stunned_after_hit1 := p.hit_stun_timer > 0
	var ast_after_active: int = lv.hazards.asteroids.size()

	# Permanecer dentro del láser el resto de los 39 ticks activos: no debe quitar otros 5 anillos.
	for _t in 39:
		p.x_sub = 220 * 256
		p.y_sub = int(roundi(y_at_100 + 25.0)) * 256
		lv.tick()
		bv.tick()
	var rings_at_end := p.rings
	var lasers_left := b.lasers.size()

	bv.free()
	lv.free()

	if rings_at_100 != 50 or not is_equal_approx(y_in_warn, y_at_100):
		return "fase de seguimiento/aviso inválida: rings=%d y100=%s ywarn=%s" % [rings_at_100, str(y_at_100), str(y_in_warn)]
	if not is_equal_approx(warn_alpha, 0.5) or ast_during_warn != 1:
		return "aviso del láser inválido: alpha=%s ast=%d" % [str(warn_alpha), ast_during_warn]
	if not is_equal_approx(active_alpha, 1.0) or rings_after_hit1 != 45 or not stunned_after_hit1:
		return "láser activo inválido: alpha=%s rings=%d stun=%s" % [str(active_alpha), rings_after_hit1, str(stunned_after_hit1)]
	if broken_ast[0] != 1 or ast_after_active != 0:
		return "láser opaco no rompió el asteroide: broken=%d rem=%d" % [broken_ast[0], ast_after_active]
	if rings_at_end != 45 or lasers_left != 0:
		return "daño único o fin del láser falló: rings_end=%d lasers_left=%d" % [rings_at_end, lasers_left]
	return true


func test_victoria_automatica_piezas_esmeralda_y_paso_a_final_fall() -> Variant:
	var sc := DOOMSDAY_SCENE.instantiate()
	var auto_inp := AutoBossInput.new()
	sc.auto_change_scene = false
	sc.setup(VIEW_16_9, true, auto_inp)
	sc.level.auto_step = false
	auto_inp.level = sc.level
	auto_inp.player = sc.player

	var requested_scenes: Array[String] = []
	sc.next_scene_requested.connect(func(path: String) -> void:
		requested_scenes.append(path)
	)

	var victory_tick := -1
	var rings_at_victory := -1
	var ast_at_victory := -1
	var pieces_count := 0
	var emerald_present := false
	var piece_y0 := 0.0
	var emerald_y0 := 0.0
	var piece_y30 := 0.0
	var emerald_y30 := 0.0
	var explosions_on_pieces := 0
	var sonic_x_at_59 := 0.0
	var sonic_x_at_90 := 0.0
	var sonic_y_at_59 := 0.0
	var sonic_y_at_90 := 0.0

	var max_ticks := 6000
	for t in max_ticks:
		sc.level.tick()
		if sc.level.victory and victory_tick < 0:
			victory_tick = t
			rings_at_victory = sc.player.rings
			ast_at_victory = sc.level.hazards.total_asteroids_spawned
			pieces_count = sc.boss_view.defeat_piece_entries.size()
			emerald_present = not sc.boss_view.emerald_entry.is_empty()
			if pieces_count > 0:
				piece_y0 = float(sc.boss_view.defeat_piece_entries[0]["y"])
			if emerald_present:
				emerald_y0 = float(sc.boss_view.emerald_entry["y"])
		if victory_tick >= 0:
			var dt := t - victory_tick
			if dt == 30:
				if not sc.boss_view.defeat_piece_entries.is_empty():
					piece_y30 = float(sc.boss_view.defeat_piece_entries[0]["y"])
				if not sc.boss_view.emerald_entry.is_empty():
					emerald_y30 = float(sc.boss_view.emerald_entry["y"])
				explosions_on_pieces = sc.boss_view.explosion_entries.size()
			elif dt == 59:
				sonic_x_at_59 = sc.player.x_px()
				sonic_y_at_59 = sc.player.y_px()
			elif dt == 90:
				sonic_x_at_90 = sc.player.x_px()
				sonic_y_at_90 = sc.player.y_px()
		if not requested_scenes.is_empty():
			break

	var boss_vis_end: bool = sc.boss_view.boss_sprite.visible
	var rings_end: int = sc.player.rings
	var ast_end: int = sc.level.hazards.total_asteroids_spawned
	var fade_end: float = sc.hazards_view.fade_alpha
	var next_from_catalog := ActCatalog.next_act_scene("res://levels/the_doomsday/flight/the_doomsday.tscn")
	sc.free()

	if victory_tick < 0:
		return "la entrada automática no derrotó al jefe en %d ticks" % max_ticks
	if pieces_count != 5 or not emerald_present or boss_vis_end:
		return "despiece del jefe inválido: pieces=%d emerald=%s boss_vis=%s" % [
			pieces_count, str(emerald_present), str(boss_vis_end)
		]
	if (emerald_y30 - emerald_y0) >= (piece_y30 - piece_y0) or explosions_on_pieces <= 0:
		return "caída de piezas/esmeralda inválida: d_piece=%s d_emerald=%s exp=%d" % [
			str(piece_y30 - piece_y0), str(emerald_y30 - emerald_y0), explosions_on_pieces
		]
	if rings_end != rings_at_victory or ast_end != ast_at_victory:
		return "tras victoria siguieron gastándose anillos o naciendo asteroides: rings=%d->%d ast=%d->%d" % [
			rings_at_victory, rings_end, ast_at_victory, ast_end
		]
	# Del tick 61 al 120 de victoria, Sonic baja y avanza a la derecha (1 px/tick) sin pasar el límite derecho.
	var max_x_px := float(VIEW_16_9.x - PhysicsConstants.FLIGHT_BOUND_RIGHT_MARGIN_PX)
	if sonic_y_at_90 < sonic_y_at_59 + 25.0 or sonic_x_at_90 <= sonic_x_at_59 or sonic_x_at_90 > max_x_px:
		return "Sonic no bajó hacia la derecha tras 60 ticks (sin pasar max_x=%s): x59=%s x90=%s y59=%s y90=%s" % [
			str(max_x_px), str(sonic_x_at_59), str(sonic_x_at_90), str(sonic_y_at_59), str(sonic_y_at_90)
		]
	if not is_equal_approx(fade_end, 1.0):
		return "fundido a negro de victoria no llegó a 1.0: %s" % str(fade_end)
	if requested_scenes != ["res://levels/the_doomsday/death_egg_fall/death_egg_fall.tscn"] or next_from_catalog != "res://levels/final_fall/act_1/final_fall_1.tscn":
		return "no abrió death_egg_fall.tscn tras la victoria (ni mantuvo final_fall_1 en catálogo): req=%s cat=%s" % [str(requested_scenes), next_from_catalog]
	return true


func test_derrota_con_robot_en_pantalla_y_reinicio() -> Variant:
	var sc := DOOMSDAY_SCENE.instantiate()
	sc.auto_change_scene = false
	sc.setup(VIEW_16_9, true, IdleInput.new())
	sc.level.auto_step = false
	var lv: FlightLevel = sc.level
	var p: FlightPlayer = sc.player
	var b := lv.boss as FlightBoss

	_advance_past_entry(lv, p)
	# Colocar al robot en pantalla (WAITING_HIT) con un proyectil activo y vaciar anillos.
	b.state = FlightBoss.State.WAITING_HIT
	b.x_sub = FlightBoss.fight_x_sub(VIEW_16_9)
	b.hp = 3
	b.spawn_rocket_at(350.0, 120.0, 0)
	lv.tick()
	var boss_vis_before: bool = sc.boss_view.boss_sprite.visible
	var restarted := [0]
	lv.level_restarted.connect(func() -> void: restarted[0] += 1)

	p.rings = 5
	p.lose_rings(5)
	var guard := 0
	while restarted[0] == 0 and guard < 400:
		lv.tick()
		guard += 1

	var hp_after := b.hp
	var st_after := b.state
	var bx_after := int(roundi(b.x_px()))
	var rockets_after := b.rockets.size()
	var lasers_after := b.lasers.size()
	var p_lives := p.lives
	var p_state := p.state
	sc.free()

	if not boss_vis_before or restarted[0] != 1:
		return "no se produjo reinicio tras perder con el robot en pantalla: vis=%s rest=%d" % [str(boss_vis_before), restarted[0]]
	if hp_after != 6 or st_after != FlightBoss.State.ENTRY_ADVANCE or bx_after != VIEW_16_9.x + 120:
		return "el robot no se reinició completo: hp=%d st=%d x=%d" % [hp_after, st_after, bx_after]
	if rockets_after != 0 or lasers_after != 0 or p_lives != 2 or p_state != FlightPlayer.State.ENTERING:
		return "estado tras reinicio inválido: rockets=%d lasers=%d lives=%d p_st=%d" % [
			rockets_after, lasers_after, p_lives, p_state
		]
	return true


func test_determinismo_y_tres_vistas() -> Variant:
	var traces := []
	for _run in 2:
		var pair := _make_level(VIEW_16_9, IdleInput.new(), 950)
		var lv: FlightLevel = pair[0]
		var p: FlightPlayer = pair[1]
		lv.set_spawning_enabled(true)
		var trace := []
		for _t in 700:
			lv.tick()
			trace.append([
				p.x_sub, p.y_sub, p.rings,
				lv.boss.x_sub, lv.boss.hp, lv.boss.state,
				lv.boss.total_rockets_spawned, lv.boss.total_lasers_spawned,
			])
		lv.free()
		traces.append(trace)

	if traces[0] != traces[1]:
		return "el combate con jefe no es determinista con la misma semilla"

	for view: Vector2i in ALL_VIEWS:
		var sc := DOOMSDAY_SCENE.instantiate()
		sc.auto_change_scene = false
		var ok: bool = sc.setup(view, true, IdleInput.new())
		sc.level.auto_step = false
		var fight_x := FlightBoss.fight_x_sub(view) / PhysicsConstants.SUBPIXELS_PER_PIXEL
		var rest_x := int(roundi(sc.level.boss.x_px()))
		var has_boss_view := sc.boss_view != null and sc.boss_view.boss_sprite != null
		for _t in 10:
			sc.level.tick()
		sc.free()
		if not ok or not has_boss_view:
			return "escena con jefe falló en vista %s" % str(view)
		if rest_x != view.x + 120 or fight_x != view.x - 207:
			return "geometría del jefe incorrecta en %s: rest=%d fight=%d" % [str(view), rest_x, fight_x]
	return true
