extends RefCounted
## Pruebas de A94: The Doomsday, asteroides, anillos, gasto, pérdida y derrota.

const DOOMSDAY_SCENE := preload("res://levels/the_doomsday/flight/the_doomsday.tscn")
const VIEW_16_9 := Vector2i(427, 240)
const VIEW_4_3 := Vector2i(320, 224)


class IdleInput extends InputSource:
	func poll() -> InputState:
		return InputState.new()


class HoldInput extends InputSource:
	var state: InputState = InputState.new()

	func poll() -> InputState:
		return state


static func _make_level(view: Vector2i = VIEW_16_9, inp: InputSource = null, seed_val: int = 94) -> Array:
	var lv := FlightLevel.new()
	lv.auto_step = false
	var hz := FlightHazards.new()
	lv.set_hazards(hz)
	var b := FlightBoss.new()
	b.hazards = hz
	lv.set_boss(b)
	lv.setup(view, seed_val)
	lv.set_boss_enabled(false)
	var p := lv.add_player(inp if inp != null else IdleInput.new())
	return [lv, p]


static func _advance_past_entry(lv: FlightLevel, p: FlightPlayer) -> void:
	var guard := 0
	while p.state == FlightPlayer.State.ENTERING and guard < 120:
		lv.tick()
		guard += 1


func test_asteroides_tamanos_ritmos_parada_y_borrado() -> Variant:
	var pair := _make_level(VIEW_4_3, IdleInput.new(), 42)
	var lv: FlightLevel = pair[0]
	var p: FlightPlayer = pair[1]
	# Mantener a Sonic fuera de colisiones mientras medimos nacimientos puros.
	p.state = FlightPlayer.State.DEFEATED
	p.gone = true
	p.game_over = true

	var spawn_ticks := {
		FlightHazards.AsteroidSize.SMALL: [],
		FlightHazards.AsteroidSize.MEDIUM: [],
		FlightHazards.AsteroidSize.LARGE: [],
	}
	var bad_spawn := [""]
	lv.hazards.asteroid_spawned.connect(func(_id: int, sz: int, x_px: float, y_px: float) -> void:
		if not lv.hazards.spawning_enabled:
			return
		(spawn_ticks[sz] as Array).append(lv.tick_count + 1)
		var expected_x := VIEW_4_3.x + (23 if sz == FlightHazards.AsteroidSize.SMALL else 73)
		if int(roundi(x_px)) != expected_x:
			bad_spawn[0] = "x inicial inválida para tamaño %d: %s (esperaba %d)" % [sz, str(x_px), expected_x]
		if y_px < 0.0 or y_px >= float(VIEW_4_3.y):
			bad_spawn[0] = "y sin recortar en 224 de alto: %s" % str(y_px)
	)

	for _t in 1500:
		lv.tick()

	# Parar nacimientos y verificar que no nace ninguno nuevo y todos se borran en x < -150.
	lv.set_spawning_enabled(false)
	var count_at_stop: int = lv.hazards.total_asteroids_spawned
	for _t in 180:
		lv.tick()
	var count_after_stop: int = lv.hazards.total_asteroids_spawned
	var remaining_ast: int = lv.hazards.asteroids.size()

	# Verificar radios y velocidades exactas por tamaño.
	var a_s: Dictionary = lv.hazards.spawn_asteroid_at(FlightHazards.AsteroidSize.SMALL, 200.0, 100.0)
	var a_m: Dictionary = lv.hazards.spawn_asteroid_at(FlightHazards.AsteroidSize.MEDIUM, 200.0, 100.0)
	var a_l: Dictionary = lv.hazards.spawn_asteroid_at(FlightHazards.AsteroidSize.LARGE, 200.0, 100.0)
	var specs_ok := (
		int(a_s["radius_px"]) == 12 and int(a_s["speed_sub"]) == 5 * 256 and int(a_s["debris_count"]) == 4
		and int(a_m["radius_px"]) == 20 and int(a_m["speed_sub"]) == 6 * 256 and int(a_m["debris_count"]) == 7
		and int(a_l["radius_px"]) == 34 and int(a_l["speed_sub"]) == 7 * 256 and int(a_l["debris_count"]) == 11
	)

	# Verificar borrado exacto en x < -150.
	lv.hazards.asteroids.clear()
	lv.hazards.spawn_asteroid_at(FlightHazards.AsteroidSize.SMALL, -145.0, 100.0)
	lv.tick() # pasa a -150 -> aún vivo
	var alive_at_m150: int = lv.hazards.asteroids.size()
	lv.tick() # pasa a -155 -> borrado
	var alive_below_m150: int = lv.hazards.asteroids.size()

	# Verificar trozos visuales en FlightHazardsView (788/792): 4/7/11, vx in [-9,-3], caen y borran en y > 260.
	var assets := FlightSceneAssets.load_from_json("res://assets/doomsday/escena.json")
	var dd_script := load("res://levels/the_doomsday/flight/the_doomsday.gd") as GDScript
	var hv := FlightHazardsView.new()
	var hv_ok := hv.setup(assets, lv, p, dd_script.call("hazards_view_config"), 94)
	lv.hazards.asteroid_broken.emit(999, FlightHazards.AsteroidSize.LARGE, 200.0, 120.0, 11)
	var debris_count := hv.debris_entries.size()
	var vx_ok := true
	var vy0: float = float(hv.debris_entries[0]["vy"]) if debris_count > 0 else 0.0
	for e in hv.debris_entries:
		var vx := float(e["vx"])
		if vx > -3.0 or vx < -9.0:
			vx_ok = false
	hv.tick()
	var vy1: float = float(hv.debris_entries[0]["vy"]) if hv.debris_entries.size() > 0 else 0.0
	for _i in 120:
		hv.tick()
	var debris_after := hv.debris_entries.size()

	hv.free()
	lv.free()

	if bad_spawn[0] != "":
		return bad_spawn[0]
	if not specs_ok:
		return "radios, velocidades o trozos de asteroides no coinciden con la especificación"
	if count_after_stop != count_at_stop or remaining_ast != 0:
		return "parada de nacimientos falló: stop=%d after=%d rem=%d" % [count_at_stop, count_after_stop, remaining_ast]
	if alive_at_m150 != 1 or alive_below_m150 != 0:
		return "borrado en x < -150 falló: at_-150=%d below=%d" % [alive_at_m150, alive_below_m150]
	if not hv_ok or debris_count != 11 or not vx_ok or vy1 <= vy0 or debris_after != 0:
		return "trozos visuales inválidos: ok=%s cnt=%d vx_ok=%s vy0=%s vy1=%s after=%d" % [
			str(hv_ok), debris_count, str(vx_ok), str(vy0), str(vy1), debris_after
		]

	# Validar rangos de intervalos para cada tamaño.
	var s_arr: Array = spawn_ticks[FlightHazards.AsteroidSize.SMALL]
	var m_arr: Array = spawn_ticks[FlightHazards.AsteroidSize.MEDIUM]
	var l_arr: Array = spawn_ticks[FlightHazards.AsteroidSize.LARGE]
	if s_arr.size() < 20 or m_arr.size() < 10 or l_arr.size() < 6:
		return "pocos asteroides nacidos en 1500 ticks: s=%d m=%d l=%d" % [s_arr.size(), m_arr.size(), l_arr.size()]
	if int(s_arr[0]) < 20 or int(s_arr[0]) > 49:
		return "primer asteroide chico fuera de [20..49]: %d" % int(s_arr[0])
	for i in range(1, s_arr.size()):
		var dt := int(s_arr[i]) - int(s_arr[i - 1])
		if dt < 20 or dt > 49:
			return "intervalo chico fuera de [20..49]: %d" % dt
	if int(m_arr[0]) < 75 or int(m_arr[0]) > 149:
		return "primer asteroide mediano fuera de [75..149]: %d" % int(m_arr[0])
	for i in range(1, m_arr.size()):
		var dt := int(m_arr[i]) - int(m_arr[i - 1])
		if dt < 50 or dt > 99:
			return "intervalo mediano fuera de [50..99]: %d" % dt
	if int(l_arr[0]) < 100 or int(l_arr[0]) > 224:
		return "primer asteroide grande fuera de [100..224]: %d" % int(l_arr[0])
	for i in range(1, l_arr.size()):
		var dt := int(l_arr[i]) - int(l_arr[i - 1])
		if dt < 75 or dt > 174:
			return "intervalo grande fuera de [75..174]: %d" % dt
	return true


func test_choque_empujes_exactos_y_borde_izquierdo() -> Variant:
	var pair := _make_level(VIEW_16_9, IdleInput.new(), 10)
	var lv: FlightLevel = pair[0]
	var p: FlightPlayer = pair[1]
	lv.set_spawning_enabled(false)
	_advance_past_entry(lv, p)

	# 1. Chico: 4 trozos, sin empuje, no quita anillos.
	var broken_debris: Array[int] = []
	lv.hazards.asteroid_broken.connect(func(_id: int, _sz: int, _x: float, _y: float, d: int) -> void:
		broken_debris.append(d)
	)
	p.x_sub = 250 * 256
	p.y_sub = 120 * 256
	p.rings = 50
	lv.hazards.spawn_asteroid_at(FlightHazards.AsteroidSize.SMALL, 255.0, p.collision_y_px())
	lv.tick()
	var small_push := p.external_push_x_sub
	var small_rings := p.rings

	# 2. Mediano: 7 trozos, no quita anillos, empuje 4x12, 3x3, 2x4, 1x4 (23 ticks).
	p.x_sub = 350 * 256
	p.xsp_sub = 0
	lv.hazards.spawn_asteroid_at(FlightHazards.AsteroidSize.MEDIUM, 356.0, p.collision_y_px())
	lv.tick()
	var med_rings := p.rings
	var med_hurt := p.hurt_timer
	var med_profile: Array[int] = []
	for _i in 24:
		med_profile.append(p.external_push_x_sub / 256)
		p.x_sub = 350 * 256 # mantener lejos del borde izquierdo para medir el perfil entero
		lv.tick()

	# 3. Grande: 11 trozos, no quita anillos, empuje 4x17, 3x8, 2x11 (36 ticks).
	p.x_sub = 350 * 256
	p.xsp_sub = 0
	lv.hazards.spawn_asteroid_at(FlightHazards.AsteroidSize.LARGE, 357.0, p.collision_y_px())
	lv.tick()
	var large_rings := p.rings
	var large_hurt := p.hurt_timer
	var large_profile: Array[int] = []
	for _i in 37:
		large_profile.append(p.external_push_x_sub / 256)
		p.x_sub = 350 * 256
		lv.tick()

	# 4. Llegar a x = 20 corta el empuje.
	p.x_sub = 23 * 256
	p.xsp_sub = 0
	p.start_push(FlightPlayer.PushKind.LARGE)
	lv.tick()
	var cut_x := p.x_sub / 256
	var cut_push := p.external_push_x_sub
	var cut_timer := p.push_timer

	lv.free()

	if broken_debris != [4, 7, 11]:
		return "conteo de trozos al romper asteroides inválido: %s" % str(broken_debris)
	if small_push != 0 or small_rings != 50 or med_rings != 50 or large_rings != 50 or med_hurt != 0 or large_hurt != 0:
		return "asteroide chico empujó, algún asteroide quitó anillos o activó el golpe: sp=%d rings=(%d,%d,%d) hurt=(%d,%d)" % [
			small_push, small_rings, med_rings, large_rings, med_hurt, large_hurt
		]

	var exp_med: Array[int] = []
	for _i in 12:
		exp_med.append(-4)
	for _i in 3:
		exp_med.append(-3)
	for _i in 4:
		exp_med.append(-2)
	for _i in 4:
		exp_med.append(-1)
	exp_med.append(0)
	if med_profile != exp_med:
		return "empuje mediano distinto al esperado: %s" % str(med_profile)

	var exp_large: Array[int] = []
	for _i in 17:
		exp_large.append(-4)
	for _i in 8:
		exp_large.append(-3)
	for _i in 11:
		exp_large.append(-2)
	exp_large.append(0)
	if large_profile != exp_large:
		return "empuje grande distinto al esperado: %s" % str(large_profile)

	if cut_x != 20 or cut_push != 0 or cut_timer != 0:
		return "borde izquierdo x=20 no cortó el empuje: x=%d push=%d timer=%d" % [cut_x, cut_push, cut_timer]
	return true


func test_ciclo_anillos_3416_recogida_y_altura_224() -> Variant:
	var events_16_9: Array = []
	var events_4_3: Array = []
	for cfg in [
		{"view": VIEW_16_9, "out": events_16_9},
		{"view": VIEW_4_3, "out": events_4_3},
	]:
		var view: Vector2i = cfg["view"]
		var out: Array = cfg["out"]
		var pair := _make_level(view, IdleInput.new(), 5)
		var lv: FlightLevel = pair[0]
		var p: FlightPlayer = pair[1]
		p.state = FlightPlayer.State.DEFEATED
		p.gone = true
		p.game_over = true
		lv.hazards.ring_spawned.connect(func(_id: int, x_px: float, y_px: float) -> void:
			out.append([lv.tick_count + 1, int(roundi(x_px)) - view.x, int(roundi(y_px))])
		)
		for _t in PhysicsConstants.FLIGHT_RING_CYCLE_TICKS:
			lv.tick()
		lv.free()

	# Construir el ciclo esperado a mano (42 anillos en 3416 ticks).
	var expected: Array = []
	var groups := [
		[22, [120, 120, 120], [10, 15, 20]],
		[48, [180, 180, 180], [10, 15, 20]],
		[49, [60, 60, 60], [10, 15, 20]],
		[72, [180, 180, 180], [10, 15, 20]],
		[101, [60, 60, 60], [10, 15, 20]],
		[126, [120, 120, 120], [10, 15, 20]],
		[153, [130, 110, 130, 110, 130, 110], [10, 13, 16, 19, 22, 25]],
		[180, [180, 180, 180], [10, 15, 20]],
		[209, [60, 60, 60], [10, 15, 20]],
		[236, [120, 120, 120], [10, 15, 20]],
		[267, [120, 120, 120], [10, 15, 20]],
		[299, [180, 180, 180], [10, 15, 20]],
		[300, [60, 60, 60], [10, 15, 20]],
	]
	for g in groups:
		var base_tick: int = int(g[0]) * 8 + 1
		var ys: Array = g[1]
		var ds: Array = g[2]
		for i in ds.size():
			expected.append([base_tick + int(ds[i]), 33, int(ys[i])])
	expected.sort_custom(func(a: Array, b: Array) -> bool:
		if int(a[0]) != int(b[0]):
			return int(a[0]) < int(b[0])
		return int(a[2]) < int(b[2])
	)

	if events_16_9.size() != 42 or events_16_9 != expected:
		return "ciclo de anillos 16:9 no coincide: got=%d exp=%d" % [events_16_9.size(), expected.size()]
	if events_4_3 != expected:
		return "ciclo de anillos 4:3 difiere del ciclo estándar"

	# Recogida (+1 anillo y destello 761) y alcanzabilidad en 224 de alto (y=60 y y=180).
	var pair2 := _make_level(VIEW_4_3, IdleInput.new(), 7)
	var lv2: FlightLevel = pair2[0]
	var p2: FlightPlayer = pair2[1]
	lv2.set_spawning_enabled(false)
	_advance_past_entry(lv2, p2)
	var assets := FlightSceneAssets.load_from_json("res://assets/doomsday/escena.json")
	var dd_script := load("res://levels/the_doomsday/flight/the_doomsday.gd") as GDScript
	var hv := FlightHazardsView.new()
	hv.setup(assets, lv2, p2, dd_script.call("hazards_view_config"), 7)

	p2.rings = 50
	p2.x_sub = 160 * 256
	p2.y_sub = 60 * 256
	lv2.hazards.spawn_ring_at(165.0, 60.0)
	lv2.tick()
	hv.tick()
	var rings_after_60 := p2.rings
	var sparkles_now := hv.sparkle_entries.size()

	p2.x_sub = 160 * 256
	p2.y_sub = 180 * 256
	lv2.hazards.spawn_ring_at(165.0, 180.0)
	lv2.tick()
	hv.tick()
	var rings_after_180 := p2.rings
	for _i in 30:
		hv.tick()
	var sparkles_end := hv.sparkle_entries.size()

	hv.free()
	lv2.free()

	if rings_after_60 != 51 or rings_after_180 != 52:
		return "recogida en y=60/180 (224 de alto) falló: r60=%d r180=%d" % [rings_after_60, rings_after_180]
	if sparkles_now < 1 or sparkles_end != 0:
		return "destello 761 de anillo inválido: now=%d end=%d" % [sparkles_now, sparkles_end]
	return true


func test_gasto_y_perdida_de_5_anillos() -> Variant:
	var pair := _make_level(VIEW_16_9, IdleInput.new(), 11)
	var lv: FlightLevel = pair[0]
	var p: FlightPlayer = pair[1]
	lv.set_spawning_enabled(false)
	_advance_past_entry(lv, p)

	var assets := FlightSceneAssets.load_from_json("res://assets/doomsday/escena.json")
	var dd_script := load("res://levels/the_doomsday/flight/the_doomsday.gd") as GDScript
	var hv := FlightHazardsView.new()
	hv.setup(assets, lv, p, dd_script.call("hazards_view_config"), 11)

	# Primeros 59 ticks tras tomar el control sin gasto; en el 60 baja a 49 y en el 120 a 48.
	var early_drain_tick := -1
	for t in range(1, 60):
		lv.tick()
		if p.rings != 50:
			early_drain_tick = t
			break
	lv.tick()
	var rings_at_60 := p.rings
	for _t in 60:
		lv.tick()
	var rings_at_120 := p.rings

	# Perder 5 anillos: baja de 48 a 43, crea 5 anillos visuales 736 en círculo y no se recogen.
	var lost := p.lose_rings()
	var rings_after_loss := p.rings
	var visual_lost := hv.lost_ring_entries.size()
	var speed0 := 0.0
	if visual_lost > 0:
		var vx0 := float(hv.lost_ring_entries[0]["vx"])
		var vy0 := float(hv.lost_ring_entries[0]["vy"])
		speed0 = sqrt(vx0 * vx0 + vy0 * vy0)
	hv.tick()
	var vx1 := float(hv.lost_ring_entries[0]["vx"]) if hv.lost_ring_entries.size() > 0 else 0.0
	var vy1 := float(hv.lost_ring_entries[0]["vy"]) if hv.lost_ring_entries.size() > 0 else 0.0
	lv.tick()
	var rings_not_recollected := p.rings

	# Con 3 anillos, lose_rings() baja a 0 sin quedar negativo y dispara derrota.
	p.rings = 3
	var lost_clamp := p.lose_rings()
	var rings_zero := p.rings
	var state_defeated := p.state

	# Tras derrota y reinicio, vuelve a valer el mismo calendario (50 hasta 59, 49 en 60, 48 en 120).
	var guard := 0
	while p.state != FlightPlayer.State.ENTERING and guard < 300:
		lv.tick()
		guard += 1
	var restarted_ok := p.state == FlightPlayer.State.ENTERING and p.rings == 50
	_advance_past_entry(lv, p)
	var restart_early_drain := -1
	for t in range(1, 60):
		lv.tick()
		if p.rings != 50:
			restart_early_drain = t
			break
	lv.tick()
	var restart_rings_at_60 := p.rings
	for _t in 60:
		lv.tick()
	var restart_rings_at_120 := p.rings

	hv.free()
	lv.free()

	if early_drain_tick >= 0 or rings_at_60 != 49 or rings_at_120 != 48:
		return "gasto de anillos inválido: early=%d t60=%d t120=%d" % [early_drain_tick, rings_at_60, rings_at_120]
	if not restarted_ok or restart_early_drain >= 0 or restart_rings_at_60 != 49 or restart_rings_at_120 != 48:
		return "gasto tras reinicio inválido: ok=%s early=%d t60=%d t120=%d" % [
			str(restarted_ok), restart_early_drain, restart_rings_at_60, restart_rings_at_120
		]
	if lost != 5 or rings_after_loss != 43 or visual_lost != 5:
		return "pérdida de 5 anillos inválida: lost=%d after=%d vis=%d" % [lost, rings_after_loss, visual_lost]
	if absf(speed0 - 3.0) > 0.01 or absf(vx1 - 3.0 * 0.99) > 0.02 or absf(vy1 - 0.17) > 0.02:
		return "física visual de anillos perdidos inválida: spd0=%s vx1=%s vy1=%s" % [str(speed0), str(vx1), str(vy1)]
	if rings_not_recollected != 43:
		return "anillos perdidos fueron recogidos: %d" % rings_not_recollected
	if lost_clamp != 3 or rings_zero != 0 or state_defeated != FlightPlayer.State.DEFEATED:
		return "pérdida con <5 anillos inválida: lost=%d rings=%d state=%d" % [lost_clamp, rings_zero, state_defeated]
	return true


func test_derrota_caida_fundido_vidas_y_reinicio() -> Variant:
	var hold := HoldInput.new()
	hold.state = InputState.make(false, true, true, false)
	var pair := _make_level(VIEW_16_9, hold, 15)
	var lv: FlightLevel = pair[0]
	var p: FlightPlayer = pair[1]
	lv.set_spawning_enabled(false)
	_advance_past_entry(lv, p)

	var assets := FlightSceneAssets.load_from_json("res://assets/doomsday/escena.json")
	var dd_script := load("res://levels/the_doomsday/flight/the_doomsday.gd") as GDScript
	var pv := FlightPlayerView.new()
	pv.setup(assets, p, 768, 727)
	var hv := FlightHazardsView.new()
	hv.setup(assets, lv, p, dd_script.call("hazards_view_config"), 15)

	# Forzar 1 anillo y drenaje inmediato -> derrota.
	p.rings = 1
	p.ring_drain_timer = 1
	lv.tick()
	pv.tick()
	hv.tick()

	var defeated_now := p.state == FlightPlayer.State.DEFEATED
	var anim_death := pv.current_anim == FlightPlayerView.ANIM_DEFEAT
	var x_at_defeat := p.x_sub
	var y_start := p.y_sub
	lv.tick()
	pv.tick()
	var x_ignored_input := p.x_sub == x_at_defeat
	var dy1 := p.y_sub - y_start
	lv.tick()
	var dy2 := p.y_sub - (y_start + dy1)

	# Dejar caer hasta pasar el borde inferior -> gone, lives 3 -> 2, restart_countdown = 60.
	var restarted := [0]
	lv.level_restarted.connect(func() -> void: restarted[0] += 1)
	var guard := 0
	while not p.gone and guard < 200:
		lv.tick()
		pv.tick()
		hv.tick()
		guard += 1
	var lives_after_fall := p.lives
	var cd_after_fall := p.restart_countdown
	var sprite_hidden_gone := not pv.sprite.visible

	# Avanzar 30 ticks de fundido -> fade_alpha cerca de 0.5.
	for _i in 30:
		lv.tick()
		hv.tick()
	var mid_fade := hv.fade_alpha

	# Completar fundido -> reinicia el nivel conservando 2 vidas y restaurando 50 anillos.
	for _i in 35:
		lv.tick()
		pv.tick()
		hv.tick()
		if restarted[0] > 0:
			break
	var state_after_restart := p.state
	var rings_after_restart := p.rings
	var lives_after_restart := p.lives
	var fade_after_restart := hv.fade_alpha

	# Con 1 vida restante: al caer queda en game_over con 0 vidas y NO reinicia.
	_advance_past_entry(lv, p)
	p.lives = 1
	p.trigger_defeat()
	var guard2 := 0
	while not p.gone and guard2 < 200:
		lv.tick()
		guard2 += 1
	var go_lives := p.lives
	var go_flag := p.game_over
	var go_cd := p.restart_countdown
	var restarts_before_wait: int = int(restarted[0])
	for _i in 70:
		lv.tick()
	var restarts_after_wait: int = int(restarted[0])

	hv.free()
	pv.free()
	lv.free()

	if not defeated_now or not anim_death or not x_ignored_input:
		return "estado/sprite de derrota inválido: def=%s anim=%s ign=%s" % [
			str(defeated_now), str(anim_death), str(x_ignored_input)
		]
	if dy1 != PhysicsConstants.FLIGHT_DEFEAT_GRAVITY_SUB or dy2 != 2 * PhysicsConstants.FLIGHT_DEFEAT_GRAVITY_SUB:
		return "gravedad de caída inválida: dy1=%d dy2=%d" % [dy1, dy2]
	if lives_after_fall != 2 or cd_after_fall != PhysicsConstants.RESTART_COUNTDOWN or not sprite_hidden_gone:
		return "caída fuera de pantalla inválida: lives=%d cd=%d hidden=%s" % [
			lives_after_fall, cd_after_fall, str(sprite_hidden_gone)
		]
	if mid_fade <= 0.3 or mid_fade >= 0.7:
		return "fundido a mitad inesperado: %s" % str(mid_fade)
	if restarted[0] != 1 or state_after_restart != FlightPlayer.State.ENTERING or rings_after_restart != 50 or lives_after_restart != 2 or fade_after_restart != 0.0:
		return "reinicio inválido: cnt=%d state=%d rings=%d lives=%d fade=%s" % [
			restarted[0], state_after_restart, rings_after_restart, lives_after_restart, str(fade_after_restart)
		]
	if go_lives != 0 or not go_flag or go_cd != 0 or restarts_after_wait != restarts_before_wait:
		return "game over con 0 vidas inválido: lives=%d go=%s cd=%d r=%d->%d" % [
			go_lives, str(go_flag), go_cd, restarts_before_wait, restarts_after_wait
		]
	return true


static func _make_boss_entry_level(inp: InputSource, seed_val: int) -> Array:
	var lv := FlightLevel.new()
	lv.auto_step = false
	var hz := FlightHazards.new()
	lv.set_hazards(hz)
	var b := FlightBoss.new()
	b.hazards = hz
	lv.set_boss(b)
	lv.setup(VIEW_16_9, seed_val)
	lv.set_boss_enabled(true)
	lv.set_spawning_enabled(false)
	lv.hazards.asteroids.clear()
	lv.hazards.rings.clear()
	var p := lv.add_player(inp)
	return [lv, p]


static func _entry_trace(lv: FlightLevel, p: FlightPlayer, inject: bool) -> Array:
	var broken_sizes: Array[int] = []
	var broken_debris: Array[int] = []
	var collected := [0]
	if inject:
		lv.hazards.asteroid_broken.connect(func(_id: int, sz: int, _x: float, _y: float, deb: int) -> void:
			broken_sizes.append(sz)
			broken_debris.append(deb)
		)
		lv.hazards.ring_collected.connect(func(_id: int, _player: FlightPlayer, _x: float, _y: float) -> void:
			collected[0] += 1
		)
	var trace: Array = []
	var spawned_out := false
	var spawned_reb := false
	var guard := 0
	while p.state == FlightPlayer.State.ENTERING and guard < 500:
		if inject:
			if p.entry_phase == FlightPlayer.EntryPhase.FLYING_IN and p.x_px() > 0.0 and not spawned_out:
				spawned_out = true
				# Sonic va hacia la derecha a 5 px/tick y los peligros a 5..7 a la
				# izquierda: 10 px delante quedan sobre Sonic tras el tick y fuera
				# del borde de borrado de anillos (x = -32).
				for sz in [
					FlightHazards.AsteroidSize.SMALL,
					FlightHazards.AsteroidSize.MEDIUM,
					FlightHazards.AsteroidSize.LARGE,
				]:
					lv.hazards.spawn_asteroid_at(sz, p.x_px() + 10.0, p.collision_y_px())
				lv.hazards.spawn_ring_at(p.x_px() + 10.0, p.collision_y_px())
			elif p.entry_phase == FlightPlayer.EntryPhase.REBOUNDING and not spawned_reb:
				spawned_reb = true
				for sz in [
					FlightHazards.AsteroidSize.SMALL,
					FlightHazards.AsteroidSize.MEDIUM,
					FlightHazards.AsteroidSize.LARGE,
				]:
					lv.hazards.spawn_asteroid_at(sz, p.x_px(), p.collision_y_px())
				lv.hazards.spawn_ring_at(p.x_px(), p.collision_y_px())
		lv.tick()
		guard += 1
		trace.append([
			p.x_sub, p.y_sub, p.xsp_sub, p.ysp_sub, p.state, p.entry_phase,
			p.bob_angle_deg, p.act_time, p.external_push_x_sub, p.push_timer,
			p.hurt_timer, p.boost_timer,
		])
	if inject:
		trace.append(broken_sizes)
		trace.append(broken_debris)
		trace.append(collected[0])
		trace.append(spawned_out)
		trace.append(spawned_reb)
	return trace


func test_entrada_rompe_asteroides_y_recoge_anillos_sin_cambiar_trayectoria() -> Variant:
	var clean := _make_boss_entry_level(IdleInput.new(), 270)
	var lv_clean: FlightLevel = clean[0]
	var p_clean: FlightPlayer = clean[1]
	var trace_clean := _entry_trace(lv_clean, p_clean, false)
	var clean_state := p_clean.state
	var clean_x := p_clean.x_sub
	var calm_done: bool = lv_clean.hazards.asteroids.is_empty() and lv_clean.hazards.rings.is_empty()
	lv_clean.free()

	var hazard := _make_boss_entry_level(IdleInput.new(), 270)
	var lv_haz: FlightLevel = hazard[0]
	var p_haz: FlightPlayer = hazard[1]
	var trace_haz := _entry_trace(lv_haz, p_haz, true)
	var haz_state := p_haz.state
	var haz_x := p_haz.x_sub
	var haz_rings := p_haz.rings
	var haz_act_time := p_haz.act_time
	var haz_ast_left: int = lv_haz.hazards.asteroids.size()
	var haz_rings_left: int = lv_haz.hazards.rings.size()
	lv_haz.free()

	if not calm_done or clean_state != FlightPlayer.State.ACTIVE or clean_x != PhysicsConstants.FLIGHT_ENTRY_TARGET_X_SUB:
		return "entrada de referencia invAlida: done=%s state=%d x=%d" % [str(calm_done), clean_state, clean_x]
	var n_common := trace_clean.size()
	if trace_haz.size() != n_common + 5:
		return "entrada con peligros durA3 %d ticks, sin peligros %d" % [trace_haz.size() - 5, n_common]
	for i in n_common:
		if trace_clean[i] != trace_haz[i]:
			return "trayectoria de entrada cambiA3 en tick %d: limpia=%s con_peligros=%s" % [
				i, str(trace_clean[i]), str(trace_haz[i])
			]
	var broken_sizes: Array = trace_haz[n_common]
	var broken_debris: Array = trace_haz[n_common + 1]
	var collected: int = int(trace_haz[n_common + 2])
	var spawned_out: bool = bool(trace_haz[n_common + 3])
	var spawned_reb: bool = bool(trace_haz[n_common + 4])
	if not spawned_out or not spawned_reb:
		return "no se probaron ida y rebote: out=%s reb=%s" % [str(spawned_out), str(spawned_reb)]
	if broken_sizes.size() != 6 or broken_debris != [4, 7, 11, 4, 7, 11]:
		return "asteroides de entrada no rotos por tamano: sizes=%s debris=%s" % [str(broken_sizes), str(broken_debris)]
	if collected != 2 or haz_rings != 52 or haz_ast_left != 0 or haz_rings_left != 0:
		return "anillos de entrada no recogidos: collected=%d rings=%d ast=%d ring=%d" % [
			collected, haz_rings, haz_ast_left, haz_rings_left
		]
	if haz_state != FlightPlayer.State.ACTIVE or haz_x != PhysicsConstants.FLIGHT_ENTRY_TARGET_X_SUB or haz_act_time != 0:
		return "fin de entrada con peligros invAlido: state=%d x=%d time=%d" % [haz_state, haz_x, haz_act_time]

	# Esperando al jefe fuera de pantalla no toca nada; la consulta refleja los estados.
	var wait_pair := _make_boss_entry_level(IdleInput.new(), 271)
	var lv_w: FlightLevel = wait_pair[0]
	var p_w: FlightPlayer = wait_pair[1]
	var wait_broken := [0]
	var wait_collected := [0]
	lv_w.hazards.asteroid_broken.connect(func(_id: int, _sz: int, _x: float, _y: float, _d: int) -> void:
		wait_broken[0] += 1
	)
	lv_w.hazards.ring_collected.connect(func(_id: int, _player: FlightPlayer, _x: float, _y: float) -> void:
		wait_collected[0] += 1
	)
	var waiting := p_w.entry_phase == FlightPlayer.EntryPhase.WAITING_BOSS and not p_w.touches_hazards()
	lv_w.hazards.spawn_asteroid_at(FlightHazards.AsteroidSize.SMALL, p_w.x_px() - 5.0, p_w.collision_y_px())
	lv_w.hazards.spawn_asteroid_at(FlightHazards.AsteroidSize.MEDIUM, p_w.x_px() - 5.0, p_w.collision_y_px())
	lv_w.hazards.spawn_asteroid_at(FlightHazards.AsteroidSize.LARGE, p_w.x_px() - 5.0, p_w.collision_y_px())
	# El anillo no puede estar en x < -32 (se borra antes de la colisión): a
	# +20 px queda en -32 tras el tick y a distancia de sobra de Sonic (-47).
	lv_w.hazards.spawn_ring_at(p_w.x_px() + 20.0, p_w.collision_y_px())
	lv_w.tick()
	var wait_rings := p_w.rings
	var wait_ast_left: int = lv_w.hazards.asteroids.size()
	var wait_rings_left: int = lv_w.hazards.rings.size()
	p_w.set_entry_waits_for_boss(false)
	var direct_touches := p_w.entry_phase == FlightPlayer.EntryPhase.DIRECT and p_w.touches_hazards()
	p_w.trigger_victory()
	var victory_touches := p_w.touches_hazards()
	p_w.trigger_defeat()
	var defeat_touches := p_w.touches_hazards()
	lv_w.free()

	if not waiting:
		return "en WAITING_BOSS no debe tocar peligros"
	if wait_broken[0] != 0 or wait_collected[0] != 0 or wait_rings != 50 or wait_ast_left != 3 or wait_rings_left != 1:
		return "esperando al jefe se tocaron peligros: broken=%d collected=%d rings=%d ast=%d ring=%d" % [
			wait_broken[0], wait_collected[0], wait_rings, wait_ast_left, wait_rings_left
		]
	if not direct_touches or victory_touches or defeat_touches:
		return "touches_hazards() invAlido por estado: direct=%s victory=%s defeat=%s" % [
			str(direct_touches), str(victory_touches), str(defeat_touches)
		]
	return true


func test_determinismo_y_jugador_quieto_pierde() -> Variant:
	# 1. Determinismo con la misma semilla (con asteroides y anillos activos).
	var traces: Array = []
	for _run in 2:
		var pair := _make_level(VIEW_16_9, IdleInput.new(), 2026)
		var lv: FlightLevel = pair[0]
		var p: FlightPlayer = pair[1]
		var tr: Array = []
		for _t in 600:
			lv.tick()
			tr.append([
				p.x_sub, p.y_sub, p.rings, p.external_push_x_sub,
				lv.hazards.asteroids.size(), lv.hazards.rings.size(),
				lv.hazards.total_asteroids_spawned, lv.hazards.total_rings_spawned,
			])
		lv.free()
		traces.append(tr)
	if traces[0] != traces[1]:
		return "misma semilla produjo trazas distintas con peligros activos"

	# 2. Un jugador quieto (sin entrada) pierde por quedarse sin anillos.
	var pair_idle := _make_level(VIEW_16_9, IdleInput.new(), 94)
	var lv_idle: FlightLevel = pair_idle[0]
	var p_idle: FlightPlayer = pair_idle[1]
	var defeated_tick := -1
	for t in 7200:
		lv_idle.tick()
		if p_idle.state == FlightPlayer.State.DEFEATED:
			defeated_tick = t + 1
			break
	var rings_at_defeat := p_idle.rings
	lv_idle.free()

	if defeated_tick < 0 or rings_at_defeat != 0:
		return "un jugador quieto no perdió en 120 s (defeated_tick=%d rings=%d)" % [defeated_tick, rings_at_defeat]
	return true
