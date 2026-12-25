extends RefCounted
## A145: ajustes de sonido de The Doomsday (asteroide vs láser, cohete),
## petición de Special Stage y umbral único de frenazo/choque.

const H := preload("res://engine/tests/helpers.gd")
const C := preload("res://engine/physics_constants.gd")


func _setup_flight() -> Dictionary:
	var audio := GameAudio.new()
	var lv := FlightLevel.new()
	var hz := FlightHazards.new()
	lv.set_hazards(hz)
	var b := FlightBoss.new()
	b.hazards = hz
	lv.set_boss(b)
	lv.setup()
	lv.hazards.set_spawning_enabled(false)
	var p := lv.add_player(ReplayInput.new())
	var node := LevelAudio.new()
	node.attach_flight(lv, audio)
	return {"audio": audio, "lv": lv, "p": p, "node": node}


func _teardown_flight(ctx: Dictionary) -> void:
	ctx["node"].free()
	ctx["lv"].free()
	ctx["audio"].free()


func test_asteroide_choca_sonic_pide_39short() -> Variant:
	var ctx := _setup_flight()
	var audio: GameAudio = ctx["audio"]
	var lv: FlightLevel = ctx["lv"]
	var p: FlightPlayer = ctx["p"]
	p.state = FlightPlayer.State.ACTIVE
	lv.hazards.spawn_asteroid_at(FlightHazards.AsteroidSize.SMALL, p.x_px(), p.collision_y_px())
	lv.hazards.tick(lv, Vector2i(320, 240), lv.players)
	var short_n := audio.sample_count(SampleNames.FLIGHT_EXPLOSION_SHORT)
	var lo_n := audio.sample_count(SampleNames.FLIGHT_EXPLOSION)
	_teardown_flight(ctx)
	if short_n != 1 or lo_n != 0:
		return "esperaba 39short=1 y 39lo=0, obtuve 39short=%d 39lo=%d" % [short_n, lo_n]
	return true


func test_asteroide_roto_por_laser_pide_39lo() -> Variant:
	var ctx := _setup_flight()
	var audio: GameAudio = ctx["audio"]
	var lv: FlightLevel = ctx["lv"]
	lv.hazards.spawn_asteroid_at(FlightHazards.AsteroidSize.SMALL, 150.0, 120.0)
	var broken: int = lv.hazards.break_asteroids_in_band(100.0, 140.0, 100.0, 200.0)
	var short_n := audio.sample_count(SampleNames.FLIGHT_EXPLOSION_SHORT)
	var lo_n := audio.sample_count(SampleNames.FLIGHT_EXPLOSION)
	_teardown_flight(ctx)
	if broken != 1 or lo_n != 1 or short_n != 0:
		return "esperaba broken=1 39lo=1 39short=0, obtuve broken=%d 39lo=%d 39short=%d" % [broken, lo_n, short_n]
	return true


func test_cohete_lanzado_pide_dash() -> Variant:
	var ctx := _setup_flight()
	var audio: GameAudio = ctx["audio"]
	var lv: FlightLevel = ctx["lv"]
	lv.boss.rocket_spawned.emit(1, 280.0, 120.0, 180)
	var dash_n := audio.sample_count(SampleNames.DASH)
	_teardown_flight(ctx)
	if dash_n != 1:
		return "esperaba dash=1 al lanzar cohete, obtuve %d" % dash_n
	return true


## A311: EnterSS suena 30 ticks después (EmeraldDeparture, en levels/); el
## motor solo emite la petición, una por toque.
func test_captura_solo_pide_la_fase_especial() -> Variant:
	var level_scene := preload("res://engine/simulation/level/level.tscn")
	var lv: Level = level_scene.instantiate()
	lv.screen_size_override = Vector2i(320, 224)
	lv.load_map(H.flat_floor_map(), null, 9)
	var p := lv.add_player(H.hold(false, false, 120), 50, 141)
	var asked: Array[String] = []
	lv.sound_requested.connect(func(n: String) -> void: asked.append(n))
	lv.capture_for_special_stage(p, 9, 42)
	lv.capture_for_special_stage(p, 9, 42)
	lv.free()
	if not asked.is_empty():
		return "la captura no debe pedir sonidos, pidió %s" % str(asked)
	return true


func test_umbral_frenazo_en_physics_constants() -> Variant:
	if C.SKID_MIN_SPEED != 0x400:
		return "esperaba SKID_MIN_SPEED=0x400, obtuve %d" % C.SKID_MIN_SPEED
	return true
