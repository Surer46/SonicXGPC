extends RefCounted
## A368: al morir se detiene toda la música hasta que el jugador reaparece.

const H := preload("res://engine/tests/helpers.gd")
const MAX_TICKS := 600


static func _make_level() -> Level:
	var lv: Level = H.BossLevel.new()
	lv.zone = FinalFallRules.create(1)
	lv.load_map(H.flat_floor_map(), null, 9)
	lv.add_player(ReplayInput.new(), 64, 140)
	return lv


func test_muerte_en_silencio_hasta_reaparecer() -> Variant:
	var audio := GameAudio.new()
	var lv := _make_level()
	var p: Player = lv.players[0]
	p.lives = 9
	var m := LevelMusic.new()
	m.attach(lv, audio)
	var err := ""
	# Con música de nivel, de invencibilidad, de jefe y al ahogarse.
	for case: String in ["nivel", "invencible", "jefe", "ahogado"]:
		if case == "invencible":
			p.invincible = true
			p.invincibility_time = 600
		elif case == "jefe":
			m._on_boss_music("play", SampleNames.SUPER_MUSIC, 70, null)
		m.sync()
		if not audio.is_music_playing():
			err = "%s: no sonaba antes de morir" % case
			break
		if case == "ahogado":
			PlayerWater.drown(p)
		else:
			PlayerHealth.kill(p)
		var t := 0
		while (p.dead or p.gone or p.drowning) and t < MAX_TICKS and err == "":
			m.sync()
			if audio.is_music_playing():
				err = "%s: suena %s en el tick %d tras morir" % [case, audio.current_music_id(), t]
			lv.tick()
			t += 1
		if err == "" and t >= MAX_TICKS:
			err = "%s: no llegó a reaparecer" % case
		if err != "":
			break
		m._on_boss_music("restore", "", 0, null)
		m.sync()
		if audio.current_music_id() != "final_fall_act_1":
			err = "%s: al reaparecer suena «%s»" % [case, audio.current_music_id()]
			break
	m.free()
	lv.free()
	audio.free()
	return true if err == "" else err


func test_game_over_conserva_su_musica_y_otro_jugador_vivo_la_del_nivel() -> Variant:
	var audio := GameAudio.new()
	var lv := _make_level()
	var p: Player = lv.players[0]
	var other := lv.add_player(ReplayInput.new(), 100, 140)
	var m := LevelMusic.new()
	m.attach(lv, audio)
	PlayerHealth.kill(p)
	m.sync()
	var with_partner := audio.current_music_id()
	PlayerHealth.kill(other)
	m.sync()
	var both_down := audio.is_music_playing()
	p.game_over = true
	other.game_over = true
	m.sync()
	var state := m.current_state()
	var playing := audio.is_music_playing()
	m.free()
	lv.free()
	audio.free()
	var got := [with_partner, both_down, state, playing]
	var want := ["final_fall_act_1", false, LevelMusic.State.GAME_OVER, true]
	return true if got == want else "%s; esperado %s" % [str(got), str(want)]


func test_derrota_en_vuelo_en_silencio() -> Variant:
	var audio := GameAudio.new()
	var lv := FlightLevel.new()
	lv.setup()
	var p := lv.add_player(ReplayInput.new())
	var m := LevelMusic.new()
	m.attach_flight(lv, "final_fall_act_1", 64, audio)
	var before := audio.is_music_playing()
	p.trigger_defeat()
	m.sync()
	var after := audio.is_music_playing()
	m.free()
	lv.free()
	audio.free()
	return true if before and not after else "antes %s, tras la derrota %s" % [before, after]
