class_name DeathEggFallSim
extends DeathEggFallCore
## Simulación pura y determinista de la cinemática Death Egg Fall (A113/A230).
##
## Reproduce la lógica del frame 8 (handle 9) de Clickteam Fusion a 60 Hz fijos
## con un acumulador exacto de 47 Hz para los contadores lógicos del original y
## temporizadores en tiempo real (60 Hz) para Timer y transiciones CCTrans.dll.
## No conoce nodos ni texturas: expone actors(), fade_alpha(), music_volume()
## y señales para que la presentación dibuje la escena.
## Como en Fusion, toda posición asignada por un evento (SetX/SetY) es entera y
## las divisiones entre enteros son enteras; los movimientos integrados (Bouncing
## Ball, Path, pinball) y las nubes conservan decimales.
##
## Hereda de DeathEggFallCore las constantes, el estado de los actores y los
## datos de escena.json. Aquí viven el reloj, el reinicio, el tick lógico (una
## función por etapa numerada del original) y la API que lee la vista.
##
## Decisiones aplicadas: sin Character ni Data.sk, sin humo (#71), Rocket con
## A = 0 (#64), D1-D6 desde el tick 0 (#95-#101), una sola parada de música
## (#110-#112), sin volver el volumen a 100 (#85) y destino Final Fall Acto 1.

signal sound_requested(id: String)
signal music_stopped
signal finished(destino: String)


func _init() -> void:
	_escena = _load_escena()
	_index_escena_metadata()
	reset()


## Banda lateral de la vista; puede cambiar a mitad de la escena.
func set_side_band(band: float) -> void:
	side_band = ceilf(maxf(0.0, band))
	if _tornado.alt_a <= TORNADO_ADVANCE_START_A:
		_tornado.pos.x = _tornado_entry_x(_tornado.alt_a)


## Duración del fundido final a negro en ticks reales.
func set_fade_out_ticks(ticks: int) -> void:
	_fade_out_ticks = maxi(1, ticks)


func fade_out_ticks() -> int:
	return _fade_out_ticks


## Reinicia toda la simulación a su estado inicial determinista (tick 0).
func reset() -> void:
	_rng = RandomNumberGenerator.new()
	_rng.seed = RNG_SEED
	_reset_clock()
	_reset_lists()
	_reset_objects()
	_reset_actors()
	_reset_actors_back()
	_populate_instances_from_escena()


func _reset_clock() -> void:
	_real_tick = 0
	_logic_tick = 0
	_logic_accum = 0
	_exp_ms_accum = 0
	_started = false
	_finished = false
	_music_stopped_emitted = false
	_music_volume = MUSIC_INITIAL_VOLUME
	_fade_in_elapsed = 0
	_fade_out_started = false
	_fade_out_elapsed = 0
	_cloud_speed = 1.0
	_cloud_speed_y = 0.1


func _reset_lists() -> void:
	_clouds.clear()
	_flickies.clear()
	_flickies_started = false
	_debris.clear()
	_debris_alive = true
	_rockets.clear()
	_super_sonic_2_effects.clear()
	_explosions.clear()
	_boss_explosions.clear()
	_emerald_sparkles.clear()
	_next_dyn_id = 1


func _reset_objects() -> void:
	_ao7_flag_0 = false
	_ao7_a = 0
	_laser_1_triggered = false
	_laser_2_triggered = false
	_sensor_mask_flag_0 = false
	_sensor_mask_alt_a = 0
	_sensor_mask_pos = Vector2(166.0, -125.0)


func _reset_actors() -> void:
	var ss := DeathEggActor.SuperSonic.new()
	_fill_actor(ss, "super_sonic", HANDLE_SUPER_SONIC, Vector2(19.0, -21.0), 32, 0, 0)
	ss.alive = true
	ss.alt_a = 0
	_super_sonic = ss

	var a2 := DeathEggActor.new()
	_fill_actor(a2, "active_2", HANDLE_ACTIVE_2, Vector2(166.0, -135.0), 84, 0, 0)
	a2.visible = false
	_active_2 = a2

	var tor := DeathEggActor.Tornado.new()
	_fill_actor(tor, "tornado", HANDLE_TORNADO, Vector2(_tornado_entry_x(0), 193.0), 39, 0, 0)
	tor.alt_a = 0
	tor.alt_b = 0
	tor.alt_c = 193.0
	tor.alt_d = 0
	tor.alt_e = 0
	tor.alt_f = 0
	tor.flag_4 = false
	tor.flag_5 = false
	_tornado = tor

	var rider := DeathEggActor.Rider.new()
	_fill_actor(rider, "sonic_on_tornado", HANDLE_AO5, Vector2(-36.0, 137.0), 44, 0, 0)
	rider.alive = false
	rider.visible = false
	_sonic_rider = rider

	var sur := DeathEggActor.Surprised.new()
	_fill_actor(sur, "sonic_surprised", HANDLE_ACTIVE_3, Vector2(453.0, 374.0), 86, 0, 0)
	sur.visible = false
	sur.falling = false
	sur.vx = 0.0
	sur.vy = 0.0
	_surprised = sur

	var me2 := DeathEggActor.Me2.new()
	_fill_actor(me2, "me_2", HANDLE_ME_2, Vector2(160.0, -39.0), 23, 0, 0)
	me2.alive = true
	me2.alt_a = 0
	me2.alt_h = -39.0
	me2.flag_1 = false
	me2.flag_99 = false
	_me2 = me2

	var me := DeathEggActor.Me.new()
	_fill_actor(me, "me", HANDLE_ME, Vector2(165.0, 302.0), 28, 0, 0)
	me.flag_5 = false
	_me = me

	var dive := DeathEggActor.MetalDive.new()
	_fill_actor(dive, "metal_sonic_dive", HANDLE_AO20, AO20_START, 54, 0, 0)
	dive.active = false
	dive.done = false
	dive.visible = false
	_metal_dive = dive

	var egg := DeathEggActor.DeathEgg.new()
	_fill_actor(egg, "death_egg", HANDLE_DEATH_EGG, Vector2(291.0, 94.0), 53, 0, 0)
	egg.falling = false
	egg.move_vel = _fusion_velocity(DEATH_EGG_INITIAL_DIR, DEATH_EGG_SPEED)
	_death_egg = egg


func _reset_actors_back() -> void:
	var l1 := DeathEggActor.new()
	_fill_actor(l1, "laser_1", HANDLE_LASER_1, LASER_1_START, LASER_1_ORDER, 0, 0)
	l1.visible = false
	_laser_1 = l1
	var l2 := DeathEggActor.new()
	_fill_actor(l2, "laser_2", HANDLE_LASER_2, LASER_2_START, LASER_2_ORDER, 0, 0)
	l2.visible = false
	_laser_2 = l2

	var mme := DeathEggActor.MetalMe.new()
	_fill_actor(mme, "metal_sonic_me", HANDLE_AO44, Vector2(183.0, 321.0), 55, 0, 0)
	mme.alt_a = 321.0
	mme.alt_b = 0
	mme.alt_c = 0
	mme.alt_d = 0
	mme.flag_0 = false
	_metal_me = mme

	var isl := DeathEggActor.new()
	_fill_actor(isl, "island", HANDLE_ISLAND, Vector2(161.0, 289.0), 6, 0, 0)
	isl.visible = false
	_island = isl

	var hint := DeathEggActor.new()
	_fill_actor(hint, "skip_hint", HANDLE_SKIP_HINT, Vector2(17.0, 212.0), 64, 0, 0)
	hint.visible = false
	_skip_hint = hint


## Avanza un tick fijo de 60 Hz.
func step() -> void:
	if _finished:
		return
	if not _started:
		_started = true
		sound_requested.emit(MUSIC_ID)

	_real_tick += 1

	if _fade_in_elapsed < FADE_IN_TICKS:
		_fade_in_elapsed += 1
	if _fade_out_started and _fade_out_elapsed < _fade_out_ticks:
		_fade_out_elapsed += 1

	_skip_hint.visible = (_real_tick >= SKIP_HINT_SHOW_TICKS and _real_tick < SKIP_HINT_HIDE_TICKS)

	_step_real_timers()

	# Acumulador exacto de 47 ticks lógicos por cada 60 ticks reales.
	_logic_accum += LOGICAL_HZ
	while _logic_accum >= REAL_HZ:
		_logic_accum -= REAL_HZ
		_step_logic()
		if _finished:
			return


## Explosiones cada 30 ms reales (#67 cohete, #72 Tornado dañado).
func _step_real_timers() -> void:
	_exp_ms_accum += 1000
	while _exp_ms_accum >= EXPLOSION_INTERVAL_TICKS_MS:
		_exp_ms_accum -= EXPLOSION_INTERVAL_TICKS_MS
		for r: DeathEggActor.Rocket in _rockets:
			var rpos := r.pos
			_spawn_explosion(
				HANDLE_EXPLOSION,
				rpos + Vector2(
					float(_rng.randi_range(-ROCKET_EXPLOSION_SPREAD, ROCKET_EXPLOSION_SPREAD)),
					float(_rng.randi_range(-ROCKET_EXPLOSION_SPREAD, ROCKET_EXPLOSION_SPREAD))
				)
			)
		var tornado_pos := _tornado.pos
		if _tornado.flag_4 and tornado_pos.x > OFFSCREEN_LIMIT_LEFT_X - side_band and tornado_pos.y < OFFSCREEN_LIMIT_Y:
			_spawn_explosion(
				HANDLE_EXPLOSION,
				tornado_pos + TORNADO_EXPLOSION_OFFSET + Vector2(
					float(_rng.randi_range(-TORNADO_EXPLOSION_SPREAD, TORNADO_EXPLOSION_SPREAD)),
					float(_rng.randi_range(-TORNADO_EXPLOSION_SPREAD, TORNADO_EXPLOSION_SPREAD))
				)
			)


## Termina la cinemática en el acto (tecla P / botón de salto).
func skip() -> void:
	if _finished:
		return
	_fade_out_started = true
	_fade_out_elapsed = _fade_out_ticks
	_finish()


func is_finished() -> bool:
	return _finished


## Estado completo de la simulación en este tick, para comparar corridas
## (A230). Los actores se vuelcan con todos sus campos; el azar, con su estado.
func snapshot() -> Array:
	var out: Array = [
		_real_tick, _logic_tick, _logic_accum, _exp_ms_accum, _started, _finished,
		_music_stopped_emitted, _music_volume, _fade_in_elapsed, _fade_out_started,
		_fade_out_elapsed, _cloud_speed, _cloud_speed_y, _rng.seed, _rng.state,
		_sensor_mask_pos, _sensor_mask_flag_0, _sensor_mask_alt_a,
		_ao7_flag_0, _ao7_a, _laser_1_triggered, _laser_2_triggered, _next_dyn_id,
		_debris_alive, _flickies_started,
	]
	var named := [
		["super_sonic", _super_sonic], ["active_2", _active_2], ["tornado", _tornado],
		["sonic_on_tornado", _sonic_rider], ["surprised_sonic", _surprised], ["me_2", _me2],
		["me", _me], ["metal_dive", _metal_dive], ["death_egg", _death_egg],
		["laser_1", _laser_1], ["laser_2", _laser_2], ["metal_me", _metal_me],
		["island", _island], ["skip_hint", _skip_hint],
	]
	for pair in named:
		out.append([pair[0], (pair[1] as DeathEggActor).state()])
	var lists := [
		["clouds", _clouds], ["flickies", _flickies], ["debris", _debris],
		["rockets", _rockets], ["super_sonic_2_effects", _super_sonic_2_effects],
		["explosions", _explosions], ["boss_explosions", _boss_explosions],
		["emerald_sparkles", _emerald_sparkles],
	]
	for pair in lists:
		var states: Array = []
		for a: DeathEggActor in (pair[1] as Array):
			states.append(a.state())
		out.append([pair[0], states])
	return out


func real_tick() -> int:
	return _real_tick


func logic_tick() -> int:
	return _logic_tick


## Opacidad del fundido RGB(0, 0, 8) en [0..1].
func fade_alpha() -> float:
	if _fade_out_started:
		return clampf(float(_fade_out_elapsed) / float(_fade_out_ticks), 0.0, 1.0)
	if _fade_in_elapsed < FADE_IN_TICKS:
		return clampf(1.0 - float(_fade_in_elapsed) / float(FADE_IN_TICKS), 0.0, 1.0)
	return 0.0


## Volumen actual de la música en [0..100].
func music_volume() -> int:
	return _music_volume


## Lista ordenada de actores visibles en este tick (coordenadas del frame 320x480).
func actors() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if _island.visible:
		out.append(_export_actor(_island))
	for c: DeathEggActor.Cloud in _clouds:
		out.append(_export_actor(c))
	if _me2.alive:
		out.append(_export_actor(_me2))
	out.append(_export_actor(_me))
	if _super_sonic.alive:
		out.append(_export_actor(_super_sonic))
	for s: DeathEggActor in _super_sonic_2_effects:
		out.append(_export_actor(s))
	out.append(_export_actor(_tornado))
	if _sonic_rider.alive and _sonic_rider.visible:
		out.append(_export_actor(_sonic_rider))
	for r: DeathEggActor.Rocket in _rockets:
		out.append(_export_actor(r))
	for e: DeathEggActor.Explosion in _explosions:
		out.append(_export_actor(e))
	for be: DeathEggActor.BossExplosion in _boss_explosions:
		out.append(_export_actor(be))
	var egg_pos := _death_egg.pos
	if egg_pos.y < OFFSCREEN_LIMIT_Y:
		out.append(_export_actor(_death_egg))
	for laser: DeathEggActor in [_laser_1, _laser_2]:
		if laser.visible:
			out.append(_export_actor(laser))
	if _metal_dive.visible:
		out.append(_export_actor(_metal_dive))
	out.append(_export_actor(_metal_me))
	for sp: DeathEggActor.Sparkle in _emerald_sparkles:
		out.append(_export_actor(sp))
	if _debris_alive:
		for d: DeathEggActor.Debris in _debris:
			out.append(_export_actor(d))
	if _skip_hint.visible:
		out.append(_export_actor(_skip_hint))
	for f: DeathEggActor.Flicky in _flickies:
		out.append(_export_actor(f))
	if _active_2.visible:
		out.append(_export_actor(_active_2))
	if _surprised.visible:
		out.append(_export_actor(_surprised))
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var oa := int(a["order"])
		var ob := int(b["order"])
		if oa != ob:
			return oa < ob
		return String(a["id"]) < String(b["id"])
	)
	return out


# --- Un tick lógico, una función por etapa numerada del original ----------

func _step_logic() -> void:
	_logic_tick += 1
	_step_clouds()
	_step_tornado_oscillation()
	_step_super_sonic()
	_step_after_sensor_mask()
	var ao9_a := _tornado.alt_a
	_step_flickies(ao9_a)
	_step_tornado_advance(ao9_a)
	_step_sensor_mask_fall()
	_step_me2(ao9_a)
	_step_metal_attack()
	var changed: Array = _step_lasers()
	_advance_tornado_anim(bool(changed[0]))
	_step_sonic_rider()
	_step_surprised_fall()
	_step_damaged_tornado()
	_step_metal_dive()
	_step_rockets()
	_step_debris()
	_step_death_egg()
	_step_emerald_sparkles()
	if _step_finale():
		return
	_advance_animations(bool(changed[1]))


## 1. Nubes con paralaje (#50-#56) y wrap usando dimensiones reales (§6 #52).
func _step_clouds() -> void:
	var wrap_margin := maxf(CLOUD_WRAP_MARGIN, side_band)
	for c: DeathEggActor.Cloud in _clouds:
		var spd := c.speed
		c.pos.x -= spd * _cloud_speed
		c.pos.y -= spd * _cloud_speed_y
		if c.pos.x - c.hotspot_x + c.width < -wrap_margin:
			c.pos.x = FRAME_WIDTH + wrap_margin + c.hotspot_x
		if c.pos.y < CLOUD_WRAP_Y_MIN:
			c.pos.y = CLOUD_WRAP_Y_RESET


## 2. Oscilación base del Tornado (#104).
func _step_tornado_oscillation() -> void:
	_tornado.alt_d = (_tornado.alt_d + TORNADO_OSCILLATION_STEP_DEG) % 360
	_tornado.pos.y = _fusion_int(float(_tornado.alt_c) + sin(deg_to_rad(float(_tornado.alt_d))) * TORNADO_OSCILLATION_AMP)


## 3. Entrada y transformación de Super Sonic (#34-#37).
func _step_super_sonic() -> void:
	if not _super_sonic.alive:
		return
	var ss_pos := _super_sonic.pos
	if ss_pos.x < SUPER_SONIC_TARGET.x or ss_pos.y < SUPER_SONIC_TARGET.y:
		if ss_pos.x < SUPER_SONIC_TARGET.x:
			ss_pos.x += 1.0
		if ss_pos.y < SUPER_SONIC_TARGET.y:
			ss_pos.y += 1.0
		_super_sonic.pos = ss_pos
	else:
		_super_sonic.alt_a += 1
		if _super_sonic.alt_a > SUPER_SONIC_WAIT_LIMIT:
			_sensor_mask_pos = SUPER_SONIC_TARGET
			_spawn_super_sonic_2(SUPER_SONIC_TARGET)
			_super_sonic.alive = false
			_active_2.visible = true
			_active_2.pos = _sensor_mask_pos + ACTIVE_2_OFFSET


## 4. Secuencia tras llegar Sensor - Mask a Y >= 120 (#38-#43, #46-#47).
func _step_after_sensor_mask() -> void:
	if _sensor_mask_pos.y < SUPER_SONIC_TARGET.y:
		return
	_tornado.alt_a += 1
	if _tornado.alt_a < TORNADO_ADVANCE_END_A:
		if _cloud_speed > 0.0:
			_cloud_speed = maxf(0.0, _cloud_speed - CLOUD_SPEED_DECAY)
		if _cloud_speed_y < 1.0:
			_cloud_speed_y = minf(1.0, _cloud_speed_y + CLOUD_SPEED_Y_RISE)


## Flickies que despiertan con el contador A del Tornado.
func _step_flickies(ao9_a: int) -> void:
	if ao9_a >= FLICKY_TRIGGER_A and not _flickies_started:
		_flickies_started = true
		for f: DeathEggActor.Flicky in _flickies:
			var f_dir := 13 + _rng.randi_range(0, 2)
			var f_spd := 8 + _rng.randi_range(0, 3)
			f.dir = f_dir
			f.move_vel = _fusion_velocity(f_dir, float(f_spd))
	if _flickies_started:
		for f: DeathEggActor.Flicky in _flickies:
			f.pos += f.move_vel


## X del Tornado hasta A 250, a 1 px por tick: con banda lateral arranca antes para
## llegar al frame en el mismo tick que en 4:3.
func _tornado_entry_x(ao9_a: int) -> float:
	return TORNADO_START_X - minf(float(TORNADO_ADVANCE_START_A - ao9_a), side_band)


## Avance del Tornado hasta A 450, y su parada al final.
func _step_tornado_advance(ao9_a: int) -> void:
	if ao9_a <= TORNADO_ADVANCE_START_A:
		_tornado.pos.x = _tornado_entry_x(ao9_a)
	elif ao9_a < TORNADO_ADVANCE_END_A:
		_tornado.pos.x += 1.0
		for laser: DeathEggActor in [_laser_1, _laser_2]:
			laser.pos += Vector2.RIGHT

	if ao9_a >= TORNADO_ADVANCE_END_A:
		if not _sonic_rider.alive and not _tornado.flag_5:
			_sonic_rider.alive = true
			_sonic_rider.visible = true
			_active_2.visible = false
		if _tornado.anim == 0:
			if _cloud_speed_y > 0.0:
				_cloud_speed_y = maxf(0.0, _cloud_speed_y - CLOUD_SPEED_Y_FALL)
			if _cloud_speed < 1.0:
				_cloud_speed = minf(1.0, _cloud_speed + CLOUD_SPEED_RISE)


## 5. Caída de Sensor - Mask (#73) y seguimiento de Active 2 (#104).
func _step_sensor_mask_fall() -> void:
	if _sensor_mask_flag_0:
		_sensor_mask_alt_a += 1
		_sensor_mask_pos.y += float(_sensor_mask_alt_a / SENSOR_MASK_FALL_Y_DIV)
		_sensor_mask_pos.x += SENSOR_MASK_FALL_X_STEP
	_active_2.pos = _sensor_mask_pos + ACTIVE_2_OFFSET


## 6. Descenso, oscilación y caída de ME 2 (#58, #60-#61, #75-#76, #78, #93).
func _step_me2(ao9_a: int) -> void:
	if not _me2.alive:
		return
	var ao9_pos := _tornado.pos
	if not _me2.flag_99 and not _me2.flag_1 and ao9_a >= TORNADO_ME_TRIGGER_A and not _tornado.flag_4:
		_me2.pos.x = ao9_pos.x + TORNADO_ME_OFFSET.x
		var target_y := ao9_pos.y + TORNADO_ME_OFFSET.y
		var h := _me2.alt_h
		if h < target_y:
			h += 1.0
		if h >= target_y:
			h = target_y
			_me2.flag_99 = true
		_me2.alt_h = h
		_me2.pos.y = h
	if _me2.flag_99:
		_me2.pos.x = ao9_pos.x + TORNADO_ME_OFFSET.x
		_me2.pos.y = ao9_pos.y + TORNADO_ME_OFFSET.y
		_me2.alt_h = _me2.pos.y
		if _tornado.alt_b < TORNADO_TRIGGER_B:
			_tornado.alt_b += 1
	if _me2.flag_1:
		_me2.alt_a += 1
		_me2.pos.y += float(_me2.alt_a / ME2_FALL_Y_DIV)
		_me2.alt_h = _me2.pos.y
	if _me2.pos.y > ME2_SPARKLE_HANDOFF_Y:
		_me.flag_5 = true
	if _me2.pos.y > ME2_DESTROY_Y:
		_me2.alive = false
		_metal_me.flag_0 = true
		_me.flag_5 = true


## 7. Disparo del ataque de Metal Sonic (#62-#63). La embestida sale antes si hay
## banda lateral que cruzar; el sonido y los láseres, siempre en el mismo tick.
func _step_metal_attack() -> void:
	var dive_step := (AO20_END - AO20_START).normalized() * (AO20_FUSION_SPEED / FUSION_SPEED_DIV)
	var lead := ceili(side_band / dive_step.x)
	if not _metal_dive.active and _tornado.alt_b >= TORNADO_TRIGGER_B - lead:
		_metal_dive.pos = AO20_START - dive_step * lead
		_metal_dive.active = true
		_metal_dive.visible = true
	if _tornado.alt_b >= TORNADO_TRIGGER_B and not _ao7_flag_0:
		_ao7_flag_0 = true
		sound_requested.emit(SFX_METAL_ENTRY)


## 8. Secuencia de ataques, láseres y cohete (#64-#69, #77).
## Devuelve [cambió la animación del Tornado, cambió la de Sonic en Tornado].
func _step_lasers() -> Array:
	var tornado_changed := false
	var rider_changed := false
	# Los rayos avanzan antes de mostrarse para que salgan en su primera imagen.
	for laser: DeathEggActor in [_laser_1, _laser_2]:
		if laser.visible:
			_advance_actor_anim(laser)
	if _ao7_flag_0:
		_ao7_a += 1
		if _ao7_a > AO7_LASER_1_START and not _laser_1_triggered:
			_laser_1_triggered = true
			_laser_1.visible = true
			_set_actor_anim(_tornado, 1, TORNADO_HIT_ANIM_SPEED)
			tornado_changed = true
			_spawn_rocket(_tornado.pos + TORNADO_ROCKET_OFFSET)
			_tornado.flag_5 = true
			if _sonic_rider.alive:
				_set_actor_anim(_sonic_rider, 1)
				rider_changed = true
			sound_requested.emit(SFX_LASER_1)
			sound_requested.emit(SFX_LASER_2)
		if _ao7_a > AO7_LASER_1_END:
			_laser_1.visible = false
		if _ao7_a > AO7_LASER_2_START and not _laser_2_triggered:
			_laser_2_triggered = true
			_laser_2.visible = true
			_tornado.flag_4 = true
			_sensor_mask_flag_0 = true
			_sensor_mask_alt_a = SENSOR_MASK_FALL_INITIAL_A
			_me2.flag_99 = false
			_active_2.visible = false
			sound_requested.emit(SFX_LASER_1)
			sound_requested.emit(SFX_LASER_2)
		if _ao7_a > AO7_LASER_2_END and not _death_egg.falling:
			_laser_2.visible = false
			_me2.flag_1 = true
			_death_egg.falling = true
			_death_egg.move_vel = _fusion_velocity(DEATH_EGG_FALL_DIR, DEATH_EGG_SPEED)
	return [tornado_changed, rider_changed]


## 9. Actualización de animación del Tornado antes de comprobar #45
## (en el tick del cambio de animación no se avanza).
func _advance_tornado_anim(changed: bool) -> void:
	if not changed:
		_advance_actor_anim(_tornado)


## 10. Sonic en Tornado (#59) y cambio a Active 3 sorprendido (#45).
func _step_sonic_rider() -> void:
	if _sonic_rider.alive:
		_sonic_rider.pos = _tornado.pos + TORNADO_AO5_OFFSET
		if _tornado.anim == 1 and _tornado.frame >= TORNADO_SWITCH_FRAME:
			_surprised.pos = _sonic_rider.pos
			_surprised.visible = true
			_surprised.falling = true
			_surprised.order = FRONT_ORDER
			_surprised.vx = SURPRISED_FALL_INITIAL_VX
			_surprised.vy = SURPRISED_FALL_INITIAL_VY
			_sonic_rider.alive = false
			_sonic_rider.visible = false
	if _tornado.flag_5:
		_tornado.alt_f += 1


## 11. Caída parabólica de Active 3 (ESTIMADO, sustituye pinball.mvx).
func _step_surprised_fall() -> void:
	if not _surprised.falling:
		return
	var vy := _surprised.vy + SURPRISED_FALL_GRAVITY
	var vx := _surprised.vx
	_surprised.pos.x += vx
	_surprised.pos.y += vy
	_surprised.vy = vy
	if _surprised.pos.y > OFFSCREEN_LIMIT_Y:
		_surprised.falling = false
		_surprised.visible = false


## 12. Caída del Tornado dañado (#74).
func _step_damaged_tornado() -> void:
	if not _tornado.flag_4:
		return
	_tornado.alt_e += 1
	_tornado.pos.x -= float(_tornado.alt_e / TORNADO_FALL_X_DIV)
	_tornado.alt_c += 1.0
	_tornado.pos.y = _fusion_int(_tornado.alt_c + sin(deg_to_rad(float(_tornado.alt_d))) * TORNADO_OSCILLATION_AMP)


## 13. Metal Sonic embistiendo (#62, Path decodificado).
func _step_metal_dive() -> void:
	if not _metal_dive.active or _metal_dive.done:
		return
	var dir_vec := AO20_END - AO20_START
	var dist := dir_vec.length()
	var step_len := AO20_FUSION_SPEED / FUSION_SPEED_DIV
	var m_pos := _metal_dive.pos + (dir_vec / dist) * step_len
	if (m_pos - AO20_START).dot(dir_vec) >= dist * dist:
		m_pos = AO20_END
		_metal_dive.done = true
		_metal_dive.visible = false
	_metal_dive.pos = m_pos


## 14. Cohetes (#59, Rocket.A nace en 0 según decisión de DECISIONES.md).
func _step_rockets() -> void:
	for i in range(_rockets.size() - 1, -1, -1):
		var r := _rockets[i]
		r.alt_a += 1
		r.pos.y += float(r.alt_a / ROCKET_Y_DIV)
		r.pos.x += float(r.alt_b / ROCKET_X_DIV)
		r.alt_b -= 1
		if r.pos.y > OFFSCREEN_LIMIT_Y or r.pos.x < ROCKET_OFFSCREEN_LEFT_X - side_band:
			_rockets.remove_at(i)


## 15. Trozos D1..D6 desde el tick 0 con Explosion 2 (#95-#101).
func _step_debris() -> void:
	if not _debris_alive:
		return
	var d3_x := 0.0
	for d: DeathEggActor.Debris in _debris:
		d.pos += d.move_vel
		_spawn_explosion(HANDLE_EXPLOSION_2, Vector2(
			_fusion_int(d.pos.x) + DEBRIS_EXPLOSION_MIN + _rng.randi_range(0, DEBRIS_EXPLOSION_RANDOM - 1),
			_fusion_int(d.pos.y) + DEBRIS_EXPLOSION_MIN + _rng.randi_range(0, DEBRIS_EXPLOSION_RANDOM - 1)
		))
		if d.handle == HANDLE_D3:
			d3_x = d.pos.x
	if d3_x > DEBRIS_DESTROY_X:
		_debris_alive = false


## 16. Death Egg: sube desde el tick 0, se detiene al salir por arriba (#94),
## baja tras el segundo láser (#69) y explota cada tick mientras exista (#88).
func _step_death_egg() -> void:
	var egg_vel := _death_egg.move_vel
	var egg_pos := _death_egg.pos + egg_vel
	_death_egg.pos = egg_pos
	if egg_vel.y < 0.0 and egg_pos.y < DEATH_EGG_STOP_Y:
		_death_egg.move_vel = Vector2.ZERO
	_spawn_boss_explosion(Vector2(
		_fusion_int(egg_pos.x) + _rng.randi_range(-BOSS_EXPLOSION_SPREAD, BOSS_EXPLOSION_SPREAD),
		_fusion_int(egg_pos.y) + _rng.randi_range(-BOSS_EXPLOSION_SPREAD, BOSS_EXPLOSION_SPREAD)
	))


## 17. Destellos alrededor de la Master Emerald (#90-#91).
func _step_emerald_sparkles() -> void:
	var sparkle_anchor_active := _me.flag_5 or _me2.alive
	if not sparkle_anchor_active:
		return
	var anchor := _me.pos if _me.flag_5 else _me2.pos
	var sp_pos := anchor + Vector2(
		float(-SPARKLE_SPREAD_HALF + _rng.randi_range(0, SPARKLE_SPREAD_HALF * 2 - 1)),
		float(-SPARKLE_SPREAD_HALF + _rng.randi_range(0, SPARKLE_SPREAD_HALF * 2 - 1))
	)
	_spawn_emerald_sparkle(sp_pos)


## 18. Parte final: Metal Sonic con Master Emerald y Angel Island (#80-#86, #110).
## Devuelve true si la cinemática terminó en este tick.
func _step_finale() -> bool:
	if not _metal_me.flag_0:
		return false
	if _metal_me.alt_c < AO44_ASCEND_TICKS:
		_step_finale_ascend()
	else:
		return _step_finale_exit()
	return false


func _step_finale_ascend() -> void:
	_metal_me.alt_c += 1
	_metal_me.alt_b = (_metal_me.alt_b + AO44_COS_STEP_DEG) % 360
	_metal_me.alt_a -= 1.0
	_metal_me.pos.y = _fusion_int(_metal_me.alt_a + cos(deg_to_rad(float(_metal_me.alt_b))) * AO44_COS_AMP)
	_me.pos.y = _metal_me.pos.y + AO44_ME_OFFSET_Y
	for c: DeathEggActor.Cloud in _clouds:
		c.pos.y -= 1.0
		if c.pos.y < CLOUD_WRAP_Y_MIN:
			c.pos.y = CLOUD_WRAP_Y_RESET
	_island.visible = true
	_island.pos.y = _fusion_int(_island.pos.y - ISLAND_ASCEND_STEP)


func _step_finale_exit() -> bool:
	_metal_me.alt_a += 1.0
	_metal_me.pos.x += 1.0
	_metal_me.pos.y = _fusion_int(_metal_me.alt_a + cos(deg_to_rad(float(_metal_me.alt_b))) * AO44_COS_AMP)
	_me.pos.x += 1.0
	_me.pos.y = _metal_me.pos.y + AO44_ME_OFFSET_Y
	_metal_me.alt_d += 1
	if _metal_me.alt_d > AO44_FADE_TRIGGER_D:
		if not _fade_out_started:
			_fade_out_started = true
			_fade_out_elapsed = 0
		if _music_volume > 0:
			_music_volume = maxi(0, _music_volume - MUSIC_FADE_STEP)
	if _metal_me.alt_d > AO44_STOP_MUSIC_D and not _music_stopped_emitted:
		_music_stopped_emitted = true
		music_stopped.emit()
	if _metal_me.alt_d > AO44_FINISH_D:
		_finish()
		return true
	return false


## 19. Avanzar animaciones restantes y borrar efectos terminados (#89, #92).
func _advance_animations(rider_changed: bool) -> void:
	if _super_sonic.alive:
		_advance_actor_anim(_super_sonic)
	if _me2.alive:
		_advance_actor_anim(_me2)
	_advance_actor_anim(_me)
	if _sonic_rider.alive and not rider_changed:
		_advance_actor_anim(_sonic_rider)
	if _active_2.visible:
		_advance_actor_anim(_active_2)
	if _metal_dive.visible:
		_advance_actor_anim(_metal_dive)
	_advance_actor_anim(_death_egg)
	_advance_actor_anim(_metal_me)
	_advance_actor_anim(_island)
	if _skip_hint.visible:
		_advance_actor_anim(_skip_hint)
	for f: DeathEggActor.Flicky in _flickies:
		_advance_actor_anim(f)
	for r: DeathEggActor.Rocket in _rockets:
		_advance_actor_anim(r)
	_advance_effects()


func _advance_effects() -> void:
	for i in range(_super_sonic_2_effects.size() - 1, -1, -1):
		var s := _super_sonic_2_effects[i]
		_advance_actor_anim(s)
		if s.anim_finished:
			_super_sonic_2_effects.remove_at(i)

	for i in range(_explosions.size() - 1, -1, -1):
		var e := _explosions[i]
		_advance_actor_anim(e)
		if e.anim_finished:
			_explosions.remove_at(i)

	for i in range(_boss_explosions.size() - 1, -1, -1):
		var be := _boss_explosions[i]
		be.pos_accum += be.move_vel
		be.pos = be.pos_accum
		_advance_actor_anim(be)
		if be.frame > BOSS_EXPLOSION_MAX_FRAME or be.anim_finished:
			_boss_explosions.remove_at(i)

	for i in range(_emerald_sparkles.size() - 1, -1, -1):
		var sp := _emerald_sparkles[i]
		_advance_actor_anim(sp)
		if sp.anim_finished:
			_emerald_sparkles.remove_at(i)


func _finish() -> void:
	if _finished:
		return
	_finished = true
	if not _music_stopped_emitted:
		_music_stopped_emitted = true
		music_stopped.emit()
	finished.emit(NEXT_SCENE_PATH)
