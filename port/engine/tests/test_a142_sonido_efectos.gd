extends RefCounted
## A142: camino único del sonido (jugador y objetos -> Level -> LevelAudio ->
## GameAudio), nombres de Fusion, alternado de anillos, parar, bucles, pausa y
## salida del nivel.

const H := preload("res://engine/tests/helpers.gd")
const C := preload("res://engine/physics_constants.gd")


class Log:
	extends RefCounted
	var asked: Array = []
	var stopped: Array = []


static func _watch(source: Object) -> Log:
	var l := Log.new()
	source.connect("sound_requested", func(n: String) -> void: l.asked.append(n))
	source.connect("sound_stopped", func(n: String) -> void: l.stopped.append(n))
	return l


static func _input(l: bool, r: bool, u: bool, d: bool, jp: bool, jh: bool) -> InputState:
	return InputState.make(l, r, u, d, jp, jh)


static func _player(r: ReplayInput, map: LevelCollisionMap = null) -> Player:
	return H.make_player(map if map != null else H.flat_floor_map(), r)


static func _run(p: Player, ticks: int) -> void:
	for i in ticks:
		p.step()


static func _expect(what: String, got: Variant, want: Variant) -> Variant:
	return true if got == want else "%s: %s; esperado %s" % [what, str(got), str(want)]


func test_todas_las_muestras_existen_por_nombre() -> Variant:
	var names: Array = [SampleNames.JUMP, SampleNames.SPIN, SampleNames.SKID, SampleNames.SPINDASH,
		SampleNames.SPINDASH_RELEASE, SampleNames.HURT, SampleNames.HURT_UNDERWATER, SampleNames.LOSE_RINGS,
		ObjectSampleNames.BUMPER,
		SampleNames.WATER_SPLASH, SampleNames.AIR_BELLS, SampleNames.DROWN, SampleNames.WALL_HIT,
		SampleNames.RING, SampleNames.DASH, SampleNames.FLIGHT_HIT, SampleNames.FLIGHT_EXPLOSION,
		SampleNames.FLIGHT_BOSS_DEFEAT, SampleNames.FLIGHT_DEFEAT, SampleNames.FLIGHT_LASER_CHARGE,
		SampleNames.FLIGHT_LASER_SHOT, C.PEELOUT_CHARGE_SOUND, C.PEELOUT_DASH_SOUND,
		C.WALLJUMP_STICK_SOUND, C.WALLJUMP_LEAP_SOUND, C.ROTATE_GRAB_SOUND,
		C.KNUX_ROCK_BREAK_SOUND, C.FANG_SOUND_SHOT, C.FANG_SOUND_TAUNT, C.FANG_SOUND_HIT,
		C.FANG_SOUND_BOOM, C.GIANT_RING_SOUND, C.EGGMAN_SOUND_SHOT, C.EGGMAN_SOUND_HIT,
		C.EGGMAN_SOUND_BOOM, "Sound_Destroy", "twinkie star", "zoneend", "Blip", "Jingle", "boss",
		"54", "Secret!"]
	names.append_array(SampleNames.LOOPED)
	var missing: Array = []
	for n: String in names:
		if AudioCatalog.find_id(n) == "":
			missing.append(n)
	if AudioCatalog.find_id("Sound_Jump") != "sound_jump" or AudioCatalog.find_id("sound_jump") != "sound_jump":
		return "el índice por nombre o por id falla"
	if AudioCatalog.resolve("no existe a142") != "" or AudioCatalog.load_stream("no existe a142") != null:
		return "un nombre desconocido no debe resolverse"
	return _expect("muestras fuera del catálogo", missing, [])


func test_salto_una_sola_vez() -> Variant:
	var r := ReplayInput.new()
	r.add(_input(false, false, false, false, true, true), 1)
	r.add(_input(false, false, false, false, false, true), 20)
	var p := _player(r)
	var l := _watch(p)
	_run(p, 20)
	p.free()
	return _expect("salto", l.asked, [SampleNames.JUMP])


func test_rodar_frenar_y_chocar_una_vez() -> Variant:
	var r := ReplayInput.new()
	r.add(_input(false, false, false, true, false, false), 6)
	var p := _player(r)
	p.gsp = 0x400
	var l := _watch(p)
	_run(p, 6)
	var res: Variant = _expect("rodar", [l.asked, l.stopped], [[SampleNames.SPIN], [SampleNames.SPIN]])
	p.free()
	if typeof(res) != TYPE_BOOL:
		return res
	var r2 := ReplayInput.new()
	r2.add(_input(true, false, false, false, false, false), 8)
	p = _player(r2)
	p.gsp = 0x600
	l = _watch(p)
	_run(p, 8)
	res = _expect("frenazo", l.asked, [SampleNames.SKID])
	p.free()
	if typeof(res) != TYPE_BOOL:
		return res
	var m := H.flat_floor_map()
	m.fill_rect(8, 0, 1, 10, m.add_tile(TileCollision.make_full()))
	var r3 := ReplayInput.new()
	r3.add(_input(false, true, false, false, false, false), 60)
	p = _player(r3, m)
	p.gsp = 0x600
	l = _watch(p)
	_run(p, 60)
	res = _expect("choque", [l.asked, p.pushing], [[SampleNames.WALL_HIT], true])
	p.free()
	return res


func test_spindash_carga_recarga_y_suelta() -> Variant:
	var r := ReplayInput.new()
	r.add(_input(false, false, false, true, false, false), 2)
	r.add(_input(false, false, false, true, true, true), 1)
	r.add(_input(false, false, false, true, false, false), 3)
	r.add(_input(false, false, false, true, true, true), 1)
	r.add(InputState.new(), 4)
	var p := _player(r)
	var l := _watch(p)
	_run(p, 11)
	p.free()
	var want_asked := [SampleNames.SPINDASH, SampleNames.SPINDASH, SampleNames.SPINDASH_RELEASE]
	var want_stopped := [SampleNames.SPINDASH, SampleNames.SPINDASH, SampleNames.SPINDASH]
	return _expect("spindash", [l.asked, l.stopped], [want_asked, want_stopped])


func test_dano_muerte_y_ahogo() -> Variant:
	var p := _player(ReplayInput.new())
	var l := _watch(p)
	p.rings = 5
	PlayerHealth.hurt(p, 0, null)
	PlayerHealth.hurt(p, 0, null)
	var res: Variant = _expect("daño", l.asked, [SampleNames.HURT])
	l.asked.clear()
	PlayerHealth.kill(p)
	PlayerHealth.kill(p)
	if typeof(res) == TYPE_BOOL:
		res = _expect("muerte", l.asked, [SampleNames.HURT])
	p.free()
	if typeof(res) != TYPE_BOOL:
		return res
	var m := H.flat_floor_map()
	p = _player(ReplayInput.new(), m)
	p.water_level = WaterLevel.new()
	p.water_level.level_y = 0
	# En el aire: entra al agua cayendo, así que salpica.
	p.set_pixel_position(64, 80)
	p.grounded = false
	p.ysp = 0x400
	l = _watch(p)
	_run(p, (C.AIR_START + 2) * (C.AIR_SECOND_RELOAD + 1) + C.DROWN_FREEZE_FRAMES + 5)
	res = _expect("ahogo", [l.asked.count(SampleNames.WATER_SPLASH), l.asked.count(SampleNames.AIR_BELLS),
		l.asked.count(SampleNames.DROWN), l.asked.count(SampleNames.HURT), p.dead], [1, 3, 1, 0, true])
	p.free()
	return res


func test_nivel_reune_jugador_perder_anillos_y_objetos() -> Variant:
	var lv := Level.new()
	lv.load_map(H.flat_floor_map())
	var p := lv.add_player(ReplayInput.new(), 64, 140)
	var l := _watch(lv)
	p.sound_requested.emit("a")
	p.sound_stopped.emit("b")
	lv.triggers.sound_requested.emit("c")
	lv.spill_rings(64, 140, 3)
	var rock := KnuxRock.new()
	var ring := GiantRing.new()
	lv.set_objects([], [], [], [], [], [], [], [], [], [rock], [], [ring])
	rock.sound_requested.emit("d")
	ring.sound_requested.emit("e")
	var res: Variant = _expect("camino", [l.asked, l.stopped], [["a", "c", SampleNames.LOSE_RINGS, "d", "e"], ["b"]])
	lv.remove_player(p)
	l.asked.clear()
	p.sound_requested.emit("f")
	if typeof(res) == TYPE_BOOL:
		res = _expect("jugador quitado", l.asked, [])
	p.free()
	lv.free()
	return res


func test_level_audio_anillos_parar_bucle_y_salida() -> Variant:
	var audio := GameAudio.new()
	var lv := Level.new()
	lv.load_map(H.flat_floor_map(), null, 9)
	var node := LevelAudio.new()
	node.attach(lv, audio)
	var res: Variant = true
	if not AudioCatalog.is_cached(SampleNames.JUMP):
		res = "el efecto del nivel no quedó precargado"
	var buses: Array = []
	for i in 3:
		lv.sound_requested.emit(SampleNames.RING)
	for player in audio.effect_players():
		if player.stream != null:
			buses.append(player.bus)
	if typeof(res) == TYPE_BOOL:
		res = _expect("alternado", buses,
			[GameAudio.BUS_EFFECTS_LEFT, GameAudio.BUS_EFFECTS_RIGHT, GameAudio.BUS_EFFECTS_LEFT])
	lv.sound_requested.emit(SampleNames.SPINDASH)
	lv.sound_stopped.emit(SampleNames.SPINDASH)
	lv.sound_requested.emit(SampleNames.SPINDASH)
	if typeof(res) == TYPE_BOOL:
		res = _expect("reinicio sin apilar", audio.sample_count(SampleNames.SPINDASH), 1)
	var fly: String = SampleNames.LOOPED[0]
	lv.sound_requested.emit(fly)
	lv.sound_requested.emit(fly)
	for i in GameAudio.EFFECT_PLAYER_COUNT * 2:
		lv.sound_requested.emit(SampleNames.JUMP)
	if typeof(res) == TYPE_BOOL:
		res = _expect("un bucle, que no se roba", audio.sample_count(fly), 1)
	lv.sound_stopped.emit(fly)
	if typeof(res) == TYPE_BOOL:
		res = _expect("bucle parado", audio.sample_count(fly), 0)
	lv.process_mode = Node.PROCESS_MODE_DISABLED
	node.sync_pause()
	# stream_paused del reproductor solo existe con reproducción real (en árbol).
	var paused := audio.effects_paused()
	lv.process_mode = Node.PROCESS_MODE_INHERIT
	node.sync_pause()
	if typeof(res) == TYPE_BOOL:
		res = _expect("pausa", [paused, audio.effects_paused()], [true, false])
	node.free()
	if typeof(res) == TYPE_BOOL:
		res = _expect("salida", [audio.active_effect_count(), lv.sound_requested.get_connections().size(),
			lv.sound_stopped.get_connections().size()], [0, 0, 0])
	lv.free()
	audio.free()
	return res


func test_escenas_montan_el_audio() -> Variant:
	for path: String in ["res://levels/final_fall/act_1/final_fall_1.tscn",
			"res://levels/final_fall/act_2/final_fall_2.tscn", "res://levels/the_doomsday/flight/the_doomsday.tscn"]:
		var sc: Node = (load(path) as PackedScene).instantiate()
		sc.setup()
		var has := sc.get_node_or_null("LevelAudio") != null
		sc.free()
		if not has:
			return "%s sin LevelAudio" % path
	return true


func test_vuelo_derrota_laser_y_jefe() -> Variant:
	var audio := GameAudio.new()
	var lv := FlightLevel.new()
	var b := FlightBoss.new()
	lv.set_boss(b)
	lv.setup()
	var p := lv.add_player(ReplayInput.new())
	var node := LevelAudio.new()
	node.attach_flight(lv, audio)
	lv.boss.laser_started.emit(1, 0.0)
	var firing := audio.sample_count(SampleNames.FLIGHT_LASER_CHARGE)
	# Se corta a mano para comprobar que WARNING no vuelve a pedirlo.
	audio.stop_sample(SampleNames.FLIGHT_LASER_CHARGE)
	lv.boss.laser_phase_changed.emit(1, FlightBoss.LaserPhase.WARNING, 0.0)
	var early := audio.sample_count(SampleNames.FLIGHT_LASER_SHOT)
	lv.boss.laser_phase_changed.emit(1, FlightBoss.LaserPhase.ACTIVE, 0.0)
	var shot := audio.sample_count(SampleNames.FLIGHT_LASER_SHOT)
	var refired := audio.sample_count(SampleNames.FLIGHT_LASER_CHARGE)
	lv.boss.laser_started.emit(2, 0.0)
	lv.boss.laser_ended.emit(1)
	var still_firing := audio.sample_count(SampleNames.FLIGHT_LASER_CHARGE)
	# El segundo se cancela mientras carga: calla la carga y no dispara.
	lv.boss.laser_ended.emit(2)
	var res: Variant = _expect("láser", [firing, refired, early, shot, still_firing,
		audio.sample_count(SampleNames.FLIGHT_LASER_CHARGE),
		audio.sample_count(SampleNames.FLIGHT_LASER_SHOT)], [1, 0, 0, 1, 1, 0, 1])
	p.trigger_defeat()
	p.trigger_defeat()
	lv.boss.boss_defeated.emit(0.0, 0.0)
	if typeof(res) == TYPE_BOOL:
		res = _expect("derrota y jefe", [audio.sample_count(SampleNames.FLIGHT_DEFEAT),
			audio.sample_count(SampleNames.FLIGHT_BOSS_DEFEAT)], [1, 1])
	node.free()
	lv.free()
	audio.free()
	return res
