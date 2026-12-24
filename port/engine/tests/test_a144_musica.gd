extends RefCounted
## A144: música de los niveles, reglas por zona, prioridades, jefes, fin de
## acto, Game Over, pausa, volumen de Opciones, salida limpia y precarga en hilo.

const H := preload("res://engine/tests/helpers.gd")
const C := preload("res://engine/physics_constants.gd")


static func _expect(what: String, got: Variant, want: Variant) -> Variant:
	return true if got == want else "%s: %s; esperado %s" % [what, str(got), str(want)]


static func _make_level(rules: ZoneRules, frame: int = 9) -> Level:
	var lv: Level = H.BossLevel.new()
	lv.zone = rules
	lv.load_map(H.flat_floor_map(), null, frame)
	lv.add_player(ReplayInput.new(), 64, 140)
	return lv


func test_zonas_declaran_pista_y_volumen() -> Variant:
	var audio := GameAudio.new()

	# Reglas neutras: sin música.
	var lv_neutral := _make_level(ZoneRules.new(), 9)
	var m := LevelMusic.new()
	m.attach(lv_neutral, audio)
	var res: Variant = _expect("zona neutra", [audio.is_music_playing(), audio.current_music_id()], [false, ""])
	m.detach()
	lv_neutral.free()
	if typeof(res) != TYPE_BOOL:
		m.free()
		audio.free()
		return res

	# Final Fall Acto 1: "Final Fall Act 1" vol 80 en bucle.
	var lv1 := _make_level(FinalFallRules.create(1), 9)
	m.attach(lv1, audio)
	res = _expect("FF1", [audio.current_music_id(), audio.music_volume(), audio.is_music_looping()],
		["final_fall_act_1", 80, true])
	m.detach()
	lv1.free()
	if typeof(res) != TYPE_BOOL:
		m.free()
		audio.free()
		return res

	# Final Fall Acto 2: escena inicial ("Final Fall Act 1" 80) -> "Music transition" 64 (1 vez) -> "Final Fall Zone (2007)" 64 (bucle).
	var lv2 := _make_level(FinalFallRules.create(2), 10)
	var scenes := FinalFallAct2Scenes.new()
	lv2.zone_scenes = scenes
	m.attach(lv2, audio)
	res = _expect("FF2 intro", [audio.current_music_id(), audio.music_volume(), audio.is_music_looping()],
		["final_fall_act_1", 80, true])
	if typeof(res) == TYPE_BOOL:
		scenes.egg_transition_started = true
		m.sync()
		res = _expect("FF2 transición", [audio.current_music_id(), audio.music_volume(), audio.is_music_looping()],
			["music_transition", 64, false])
	if typeof(res) == TYPE_BOOL:
		m.notify_track_finished()
		res = _expect("FF2 principal", [audio.current_music_id(), audio.music_volume(), audio.is_music_looping()],
			["final_fall_zone_2007", 64, true])
	m.detach()
	lv2.free()
	if typeof(res) != TYPE_BOOL:
		m.free()
		audio.free()
		return res

	# The Doomsday: "Doomsday (2007)" vol 64 en bucle (declarada en the_doomsday.gd).
	var dd: Node = (load("res://levels/the_doomsday/flight/the_doomsday.tscn") as PackedScene).instantiate()
	dd.setup()
	var dd_audio := GameAudio.shared()
	res = _expect("The Doomsday", [dd_audio.current_music_id(), dd_audio.music_volume(), dd_audio.is_music_looping()],
		["doomsday_2007", 64, true])
	dd.free()
	if typeof(res) == TYPE_BOOL:
		res = _expect("The Doomsday al salir", dd_audio.is_music_playing(), false)

	# Final Fall Acto 2 real: hasta que termine la escena de Eggman suena la del
	# Acto 1 (A160; el recorrido completo está en test_a160).
	if typeof(res) == TYPE_BOOL:
		var ff2: Node = (load("res://levels/final_fall/act_2/final_fall_2.tscn") as PackedScene).instantiate()
		ff2.setup(Vector2i(426, 240), true, ReplayInput.new())
		var has_cutscebe := false
		for obj in ff2.level.inert_objects:
			if typeof(obj) == TYPE_DICTIONARY and str(obj.get("object", "")) == "cutscebe":
				has_cutscebe = true
				break
		for _i in 60:
			ff2.level.tick()
		var ff2_state := [
			has_cutscebe,
			dd_audio.current_music_id(),
			dd_audio.music_volume(),
			dd_audio.is_music_looping(),
		]
		ff2.free()
		res = _expect("FF2 escena real", ff2_state, [true, "final_fall_act_1", 80, true])
	if typeof(res) == TYPE_BOOL:
		res = _expect("FF2 al salir", dd_audio.is_music_playing(), false)

	m.free()
	audio.free()
	return res


func test_prioridad_y_restauracion() -> Variant:
	var audio := GameAudio.new()
	var lv := _make_level(FinalFallRules.create(1), 9)
	var p := lv.players[0]
	var fang := FangBoss.new()
	lv.fang = fang
	var m := LevelMusic.new()
	m.attach(lv, audio)

	# Activar todos los estados a la vez: ahogo > jefe > Super > invencibilidad > zapatillas > nivel.
	p.speed_shoes = true
	p.speedshoes_time = 600
	p.invincible = true
	p.invincibility_time = 600
	p.set_meta("super", true)
	fang.music_requested.emit("play", C.FANG_MUSIC_BOSS, C.FANG_MUSIC_BOSS_VOLUME)
	p.underwater = true
	p.air_left = C.AIR_COUNTDOWN_START
	m.sync()

	var res: Variant = _expect("1. ahogo manda",
		[audio.current_music_id(), audio.music_volume(), audio.is_music_looping()],
		["drown", 100, false])

	# Termina ahogo -> vuelve jefe.
	if typeof(res) == TYPE_BOOL:
		p.underwater = false
		p.air_left = C.AIR_START
		m.sync()
		res = _expect("2. jefe tras ahogo",
			[audio.current_music_id(), audio.music_volume(), audio.is_music_looping()],
			["fang_boss_1", 90, true])

	# Termina jefe -> vuelve Super ("Preview 4" 100 bucle).
	if typeof(res) == TYPE_BOOL:
		fang.music_requested.emit("stop", C.FANG_MUSIC_BOSS, 0)
		res = _expect("3. Super tras jefe",
			[audio.current_music_id(), audio.music_volume(), audio.is_music_looping()],
			["preview_4", 100, true])

	# Hyper también usa "Preview 4" 100 bucle.
	if typeof(res) == TYPE_BOOL:
		p.set_meta("super", false)
		p.set_meta("hyper", true)
		m.sync()
		res = _expect("3b. Hyper",
			[audio.current_music_id(), audio.music_volume(), audio.is_music_looping()],
			["preview_4", 100, true])

	# Termina Hyper -> vuelve invencibilidad (90, 1 vez).
	if typeof(res) == TYPE_BOOL:
		p.set_meta("hyper", false)
		m.sync()
		res = _expect("4. invencibilidad tras Hyper",
			[audio.current_music_id(), audio.music_volume(), audio.is_music_looping()],
			["demo_invincibility", 90, false])

	# Termina invencibilidad -> vuelve zapatillas (90, 1 vez).
	if typeof(res) == TYPE_BOOL:
		p.invincible = false
		m.sync()
		res = _expect("5. zapatillas tras invencibilidad",
			[audio.current_music_id(), audio.music_volume(), audio.is_music_looping()],
			["demo_speedshoes", 70, false])

	# Terminan zapatillas -> vuelve nivel desde el principio (0.0).
	if typeof(res) == TYPE_BOOL:
		p.speed_shoes = false
		m.sync()
		res = _expect("6. nivel desde el principio",
			[audio.current_music_id(), audio.music_volume(), audio.is_music_looping(), audio.music_start_position()],
			["final_fall_act_1", 80, true, 0.0])

	# D6: restauración del jingle invincibility igual en Acto 1 y Acto 2.
	if typeof(res) == TYPE_BOOL:
		lv.sound_requested.emit(SampleNames.SUPER_FORM_JINGLE)
		var j1 := audio.current_music_id()
		m.notify_track_finished()
		var after1 := [audio.current_music_id(), audio.music_volume()]
		res = _expect("D6 Acto 1", [j1, after1], ["invincibility", ["final_fall_act_1", 80]])
	m.detach()
	lv.free()

	if typeof(res) == TYPE_BOOL:
		var lv2 := _make_level(FinalFallRules.create(2), 10)
		m.attach(lv2, audio)
		lv2.sound_requested.emit(SampleNames.SUPER_FORM_JINGLE)
		var j2 := audio.current_music_id()
		m.notify_track_finished()
		var after2 := [audio.current_music_id(), audio.music_volume()]
		res = _expect("D6 Acto 2", [j2, after2], ["invincibility", ["final_fall_zone_2007", 64]])
		m.detach()
		lv2.free()

	m.free()
	audio.free()
	return res


func test_jefes_fang_y_eggman() -> Variant:
	var audio := GameAudio.new()
	var lv := _make_level(FinalFallRules.create(1), 9)
	var p := lv.players[0]
	var fang := FangBoss.new()
	lv.fang = fang
	var m := LevelMusic.new()
	m.attach(lv, audio)

	# Fang normal: fundido del nivel -> "Fang Boss 1" 90 -> al vencer vuelve con tope 64.
	fang.music_requested.emit("channel_volume", C.FANG_MUSIC_LEVEL, 40)
	var res: Variant = _expect("Fang fundido bajada", audio.music_volume(), 40)
	if typeof(res) == TYPE_BOOL:
		fang.music_requested.emit("channel_volume", C.FANG_MUSIC_LEVEL, 0)
		fang.music_requested.emit("play", C.FANG_MUSIC_BOSS, C.FANG_MUSIC_BOSS_VOLUME)
		res = _expect("Fang combate", [audio.current_music_id(), audio.music_volume()], ["fang_boss_1", 90])
	if typeof(res) == TYPE_BOOL:
		fang.music_requested.emit("stop", C.FANG_MUSIC_BOSS, 0)
		fang.music_requested.emit("channel_volume", C.FANG_MUSIC_LEVEL, 70)
		fang.music_requested.emit("sample_volume", C.FANG_MUSIC_LEVEL, C.FANG_MUSIC_LEVEL_CAP)
		res = _expect("Fang vuelta nivel con tope", [audio.current_music_id(), audio.music_volume()],
			["final_fall_act_1", 64])

	# Fang en Super: pausa "Preview 4" y la reanuda donde iba.
	if typeof(res) == TYPE_BOOL:
		p.set_meta("super", true)
		m.sync()
		# Simular avance de "Preview 4" hasta 12.5 s.
		audio.play_music(SampleNames.SUPER_MUSIC, true, false, 100, 12.5)
		fang.music_requested.emit("play", C.FANG_MUSIC_BOSS, C.FANG_MUSIC_BOSS_VOLUME)
		fang.music_requested.emit("pause", C.FANG_MUSIC_SUPER, 0)
		var during := [audio.current_music_id(), audio.music_volume()]
		fang.music_requested.emit("resume", C.FANG_MUSIC_SUPER, 0)
		fang.music_requested.emit("stop", C.FANG_MUSIC_BOSS, 0)
		res = _expect("Fang Super pausa y reanuda",
			[during, audio.current_music_id(), audio.music_volume(), audio.music_start_position()],
			[["fang_boss_1", 90], "preview_4", 100, 12.5])
	m.detach()
	lv.free()

	# Eggman: "boss" 70 en canal Music en ambos actos (D1 y D2).
	for act_idx: int in [1, 2]:
		if typeof(res) != TYPE_BOOL:
			break
		var frame := 9 if act_idx == 1 else 10
		var lve := _make_level(FinalFallRules.create(act_idx), frame)
		var egg := EggmanBoss.new()
		lve.eggman = egg
		m.attach(lve, audio)
		egg.music_requested.emit("channel_volume", C.EGGMAN_MUSIC_LEVEL, 20)
		var faded := audio.music_volume()
		egg.music_requested.emit("stop", C.EGGMAN_MUSIC_LEVEL, 0)
		egg.music_requested.emit("play", C.EGGMAN_MUSIC_BOSS, C.EGGMAN_MUSIC_BOSS_VOLUME)
		var during_egg := [audio.current_music_id(), audio.music_volume(), audio.music_player().bus]
		egg.music_requested.emit("stop", C.EGGMAN_MUSIC_BOSS, 0)
		var want_track := "final_fall_act_1" if act_idx == 1 else "final_fall_zone_2007"
		var want_vol := 80 if act_idx == 1 else 64
		res = _expect("Eggman acto %d" % act_idx,
			[faded, during_egg, audio.current_music_id(), audio.music_volume()],
			[20, ["boss", 70, GameAudio.BUS_MUSIC], want_track, want_vol])
		m.detach()
		lve.free()

	m.free()
	audio.free()
	return res


func test_fin_de_acto_y_game_over() -> Variant:
	var audio := GameAudio.new()
	var lv := _make_level(FinalFallRules.create(1), 9)
	var la := LevelAudio.new()
	la.attach(lv, audio)

	# Fin de acto: "zoneend" una vez en música, sin duplicarse como efecto, y no vuelve nivel.
	lv.sound_requested.emit(SampleNames.ACT_END)
	var res: Variant = _expect("fin de acto",
		[audio.current_music_id(), audio.is_music_looping(), audio.active_effect_count()],
		["zoneend", false, 0])
	if typeof(res) == TYPE_BOOL:
		la.music.notify_track_finished()
		la.music.sync()
		res = _expect("fin de acto no relanza nivel", audio.is_music_playing(), false)
	la.detach()
	lv.free()

	# Game Over en Level: "00game over" una vez, corta nivel.
	if typeof(res) == TYPE_BOOL:
		var lv2 := _make_level(FinalFallRules.create(2), 10)
		la.attach(lv2, audio)
		lv2.players[0].game_over = true
		la.music.sync()
		res = _expect("Game Over nivel",
			[audio.current_music_id(), audio.is_music_looping()],
			["00game_over", false])
		if typeof(res) == TYPE_BOOL:
			la.music.notify_track_finished()
			la.music.sync()
			res = _expect("Game Over no relanza nivel", audio.is_music_playing(), false)
		la.detach()
		lv2.free()

	# Game Over en FlightLevel (The Doomsday).
	if typeof(res) == TYPE_BOOL:
		var fl := FlightLevel.new()
		fl.setup()
		var fp := fl.add_player(ReplayInput.new())
		la.attach_flight(fl, audio, "Doomsday (2007)", 64)
		fp.game_over = true
		la.music.sync()
		res = _expect("Game Over vuelo",
			[audio.current_music_id(), audio.is_music_looping()],
			["00game_over", false])
		la.detach()
		fl.free()

	la.free()
	audio.free()
	return res


func test_pausa_volumen_y_salida() -> Variant:
	var prev_vol := UserSettings.active().music_volume
	var audio := GameAudio.new()
	var lv := _make_level(FinalFallRules.create(1), 9)
	var fang := FangBoss.new()
	var egg := EggmanBoss.new()
	lv.fang = fang
	lv.eggman = egg
	var la := LevelAudio.new()
	la.attach(lv, audio)

	# Pausa y reanudar: stream_paused en árbol (sin reiniciar pista) y estado lógico fuera del árbol.
	lv.process_mode = Node.PROCESS_MODE_DISABLED
	la.sync_pause()
	var paused_state := [audio.music_paused(), audio.current_music_id()]
	lv.process_mode = Node.PROCESS_MODE_INHERIT
	la.sync_pause()
	var resumed_state := [audio.music_paused(), audio.current_music_id()]
	var res: Variant = _expect("pausa y reanudar", [paused_state, resumed_state],
		[[true, "final_fall_act_1"], [false, "final_fall_act_1"]])

	# En árbol real (GameAudio.shared()): stream_paused cambia y al reanudar sigue donde iba.
	if typeof(res) == TYPE_BOOL:
		var shared := GameAudio.shared()
		var la_tree := LevelAudio.new()
		la_tree.attach(lv, shared)
		shared.play_music(FinalFallRules.MUSIC_ACT_1, true, false, 80, 3.0)
		var pos_before := shared.music_position()
		lv.process_mode = Node.PROCESS_MODE_DISABLED
		la_tree.sync_pause()
		var sp_paused := shared.music_player().stream_paused
		lv.process_mode = Node.PROCESS_MODE_INHERIT
		la_tree.sync_pause()
		var sp_resumed := shared.music_player().stream_paused
		var pos_after := shared.music_position()
		la_tree.free()
		if shared.music_player().is_inside_tree():
			res = _expect("pausa en árbol", [sp_paused, sp_resumed, pos_after >= pos_before], [true, false, true])
		# Volver a conectar la de prueba al audio local.
		la.attach(lv, audio)

	# Respeta volumen de Opciones (bus Music) junto con volumen relativo de la pista (80).
	if typeof(res) == TYPE_BOOL:
		var bus_idx := AudioServer.get_bus_index(GameAudio.BUS_MUSIC)
		var s := UserSettings.active()
		s.music_volume = 0
		s.apply_all(null)
		var muted_at_zero := AudioServer.is_bus_mute(bus_idx)
		s.music_volume = 5
		s.apply_all(null)
		var unmuted_at_5 := not AudioServer.is_bus_mute(bus_idx)
		var bus_db_ok := absf(AudioServer.get_bus_volume_db(bus_idx) - GameAudio.volume_to_db(5)) < 0.05
		var player_db_ok := absf(audio.music_player().volume_db - GameAudio.track_volume_to_db(80)) < 0.05
		res = _expect("volumen Opciones", [muted_at_zero, unmuted_at_5, bus_db_ok, player_db_ok],
			[true, true, true, true])

	# Reiniciar / volver a entrar no deja dos músicas a la vez.
	if typeof(res) == TYPE_BOOL:
		var lv_next := _make_level(FinalFallRules.create(2), 10)
		la.attach(lv_next, audio)
		res = _expect("reinicio sin solapar",
			[audio.current_music_id(), audio.music_volume(), lv.sound_requested.get_connections().size()],
			["final_fall_zone_2007", 64, 0])
		la.free()
		if typeof(res) == TYPE_BOOL:
			res = _expect("salida limpia",
				[audio.is_music_playing(), lv_next.sound_requested.get_connections().size(),
					fang.music_requested.get_connections().size(),
					egg.music_requested.get_connections().size()],
				[false, 0, 0, 0])
		lv_next.free()
	else:
		la.free()

	lv.free()
	audio.free()
	UserSettings.active().music_volume = prev_vol
	UserSettings.active().apply_all(null)
	return res


func test_precarga_en_hilo() -> Variant:
	AudioCatalog.clear_cache()
	var audio := GameAudio.new()
	var lv := _make_level(FinalFallRules.create(2), 10)
	lv.eggman = EggmanBoss.new()
	var m := LevelMusic.new()
	m.attach(lv, audio)

	# Esperar con tope a que terminen las cargas en hilo del nivel.
	var deadline := Time.get_ticks_msec() + 5000
	while AudioCatalog.pending_preload_count() > 0 and Time.get_ticks_msec() < deadline:
		AudioCatalog.poll_preloads()
		OS.delay_msec(5)
	AudioCatalog.poll_preloads()

	var missing: Array = []
	for spec: Array in [
		[FinalFallRules.MUSIC_ACT_2, true],
		[FinalFallRules.MUSIC_ACT_1, true],
		[FinalFallRules.MUSIC_ACT_2_TRANSITION, false],
		[SampleNames.DROWN, false],
		[SampleNames.SUPER_MUSIC, true],
		[SampleNames.INVINCIBLE, false],
		[SampleNames.SPEED_SHOES, false],
		[SampleNames.ACT_END, false],
		[SampleNames.GAME_OVER, false],
		[C.EGGMAN_MUSIC_BOSS, true],
	]:
		if not AudioCatalog.is_cached(str(spec[0]), bool(spec[1])):
			missing.append(spec)
	var pending := AudioCatalog.pending_preload_count()
	m.free()
	lv.free()
	audio.free()
	return _expect("precarga en hilo", [pending, missing], [0, []])
