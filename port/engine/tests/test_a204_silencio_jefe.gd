extends RefCounted
## A204: silencio desde que cae el jefe final de un acto hasta 'zoneend'.

const C := preload("res://engine/physics_constants.gd")
const H := preload("res://engine/tests/helpers.gd")
const BOSS_2 := preload("res://levels/final_fall/act_2/boss/act2_boss.gd")
const SCENE_1 := preload("res://levels/final_fall/act_1/final_fall_1.tscn")
const SCENE_2 := preload("res://levels/final_fall/act_2/final_fall_2.tscn")
const SCREEN := Vector2i(426, 240)


static func _make_level(act: int) -> Level:
	var frame := C.FRAME_FINAL_FALL_1 if act == 1 else C.FRAME_FINAL_FALL_2
	var lv: Level = H.BossLevel.new()
	lv.zone = FinalFallRules.create(act)
	lv.load_map(H.flat_floor_map(), null, frame)
	lv.add_player(ReplayInput.new(), 64, 140)
	return lv


static func _verify_boss_silence(act: int) -> Variant:
	var audio := GameAudio.new()
	var lv := _make_level(act)
	var p := lv.players[0]
	var boss_track := C.EGGMAN_MUSIC_BOSS if act == 1 else C.FF2_BOSS_MUSIC
	var boss_vol := C.EGGMAN_MUSIC_BOSS_VOLUME if act == 1 else C.FF2_BOSS_MUSIC_VOLUME
	var boss: Object
	if act == 1:
		var egg := EggmanBoss.create(84, "Active 64", 900, 591)
		lv.eggman = egg
		boss = egg
	else:
		var zb := BOSS_2.create(243, "Active 64", 13711, 1313)
		lv.zone_boss = zb
		boss = zb

	var la := LevelAudio.new()
	la.attach(lv, audio)
	var m := la.music

	boss.music_requested.emit("play", boss_track, boss_vol)
	var during := [m.current_state(), audio.current_music_id(), audio.is_music_playing()]
	if during != [LevelMusic.State.BOSS, "boss", true]:
		var bad := "acto %d durante pelea: %s" % [act, str(during)]
		la.free()
		lv.free()
		audio.free()
		return bad

	# Simula la señal "stop" del jefe vencido.
	boss.set("defeated", true)
	boss.set("hits_left", 0)
	boss.music_requested.emit("stop", boss_track, 0)

	# Ninguna pista debe sonar durante el silencio, tampoco con Super,
	# jingle de Super, invencibilidad ni zapatillas.
	var errors: Array = []
	for t in 180:
		if t == 20:
			p.speed_shoes = true
			p.speedshoes_time = 600
		elif t == 40:
			p.invincible = true
			p.invincibility_time = 600
		elif t == 60:
			p.set_meta("super", true)
		elif t == 80:
			lv.sound_requested.emit(SampleNames.SUPER_FORM_JINGLE)
		elif t == 100:
			p.set_meta("super", false)
			p.set_meta("hyper", true)
		m.sync()
		if m.current_state() != LevelMusic.State.BOSS_DEFEATED_SILENCE \
				or audio.is_music_playing() or audio.current_music_id() != "":
			errors.append("tick %d: state=%d playing=%s id='%s'" % [
				t, m.current_state(), str(audio.is_music_playing()), audio.current_music_id()])
			break

	# Los efectos de sonido siguen sonando durante el silencio.
	if errors.is_empty():
		var fx_before := audio.active_effect_count()
		lv.sound_requested.emit(C.EGGMAN_SOUND_BOOM)
		if audio.active_effect_count() <= fx_before:
			errors.append("acto %d: SFX no sonó durante el silencio" % act)

	# Al llegar 'zoneend' suena la música de victoria.
	if errors.is_empty():
		lv.sound_requested.emit(SampleNames.ACT_END)
		if m.current_state() != LevelMusic.State.ACT_END or audio.current_music_id() != "zoneend" \
				or not audio.is_music_playing():
			errors.append("acto %d zoneend: state=%d id='%s' playing=%s" % [
				act, m.current_state(), audio.current_music_id(), str(audio.is_music_playing())])

	la.free()
	lv.free()
	audio.free()
	return true if errors.is_empty() else "acto %d: %s" % [act, "; ".join(errors)]


func test_silencio_acto_1_y_2() -> Variant:
	var r1: Variant = _verify_boss_silence(1)
	if typeof(r1) != TYPE_BOOL:
		return r1
	return _verify_boss_silence(2)


func test_salidas_de_silencio() -> Variant:
	var audio := GameAudio.new()
	var lv := _make_level(1)
	var p := lv.players[0]
	var egg := EggmanBoss.create(84, "Active 64", 900, 591)
	lv.eggman = egg
	var m := LevelMusic.new()
	m.attach(lv, audio)

	# 1. Ahogarse rompe el silencio; si vuelve a tener aire sigue en silencio.
	egg.music_requested.emit("play", C.EGGMAN_MUSIC_BOSS, C.EGGMAN_MUSIC_BOSS_VOLUME)
	egg.defeated = true
	egg.hits_left = 0
	egg.music_requested.emit("stop", C.EGGMAN_MUSIC_BOSS, 0)
	p.underwater = true
	p.air_left = C.AIR_COUNTDOWN_START
	m.sync()
	var drown_state := [m.current_state(), audio.current_music_id()]
	p.underwater = false
	p.air_left = C.AIR_START
	m.sync()
	var after_bubble := [m.current_state(), audio.is_music_playing()]

	# 2. Game Over rompe el silencio.
	p.game_over = true
	m.sync()
	var over_state := [m.current_state(), audio.current_music_id()]

	m.free()
	lv.free()
	audio.free()
	var got := [drown_state, after_bubble, over_state]
	var want := [
		[LevelMusic.State.DROWN, "drown"],
		[LevelMusic.State.BOSS_DEFEATED_SILENCE, false],
		[LevelMusic.State.GAME_OVER, "00game_over"],
	]
	return true if got == want else "salidas: %s; esperado %s" % [str(got), str(want)]


func test_reinicio_jefe_y_fang_restauran_musica() -> Variant:
	var audio := GameAudio.new()

	# Reinicio de Eggman (jefe vivo: defeated == false): vuelve la música del nivel.
	var lv1 := _make_level(1)
	var egg := EggmanBoss.create(84, "Active 64", 900, 591)
	lv1.eggman = egg
	lv1.act_end = ActEnd.create(C.FRAME_FINAL_FALL_1)
	var m := LevelMusic.new()
	m.attach(lv1, audio)
	egg.started = true
	egg.hits_left = 3
	egg.music_requested.emit("play", C.EGGMAN_MUSIC_BOSS, C.EGGMAN_MUSIC_BOSS_VOLUME)
	egg.on_player_respawn(lv1.players[0], lv1)
	var after_egg_reset := [m.current_state(), audio.current_music_id(), audio.music_volume()]
	m.detach()
	lv1.free()

	# Reinicio de jefe del Acto 2 (vivo): vuelve la música del nivel.
	var lv2 := _make_level(2)
	var zb := BOSS_2.create(243, "Active 64", 13711, 1313)
	lv2.zone_boss = zb
	lv2.act_end = ActEnd.create(C.FRAME_FINAL_FALL_2)
	m.attach(lv2, audio)
	zb.started = true
	zb.hits_left = 5
	zb.music_requested.emit("play", C.FF2_BOSS_MUSIC, C.FF2_BOSS_MUSIC_VOLUME)
	zb.on_player_respawn(lv2.players[0], lv2)
	var after_zb_reset := [m.current_state(), audio.current_music_id(), audio.music_volume()]
	m.detach()
	lv2.free()

	# Fang vencido no termina el acto: la música del nivel vuelve.
	var lvf := _make_level(1)
	var fang := FangBoss.new()
	lvf.fang = fang
	m.attach(lvf, audio)
	fang.music_requested.emit("play", C.FANG_MUSIC_BOSS, C.FANG_MUSIC_BOSS_VOLUME)
	fang.music_requested.emit("stop", C.FANG_MUSIC_BOSS, 0)
	var after_fang := [m.current_state(), audio.current_music_id(), audio.is_music_playing()]
	m.detach()
	lvf.free()

	m.free()
	audio.free()
	var got := [after_egg_reset, after_zb_reset, after_fang]
	var want := [
		[LevelMusic.State.LEVEL, "final_fall_act_1", 80],
		[LevelMusic.State.LEVEL, "final_fall_zone_2007", 64],
		[LevelMusic.State.LEVEL, "final_fall_act_1", true],
	]
	return true if got == want else "restauraciones: %s; esperado %s" % [str(got), str(want)]


func test_escenas_reales_silencio_tras_derrota() -> Variant:
	var audio := GameAudio.shared()
	var errors: Array = []

	# Acto 1 real: Eggman derrotado -> silencio hasta zoneend.
	var s1: Node = SCENE_1.instantiate()
	s1.setup(SCREEN, true, ReplayInput.new())
	var lv1: Level = s1.level
	var m1: LevelMusic = (s1.get_node("LevelAudio") as LevelAudio).music
	var egg := H.eggman(lv1)
	egg.started = true
	egg.hits_left = 1
	egg.music_requested.emit("play", C.EGGMAN_MUSIC_BOSS, C.EGGMAN_MUSIC_BOSS_VOLUME)
	egg.hits_left = 0
	egg.defeated = true
	egg.defeat_ticks = C.EGGMAN_DEFEAT_FLASH - 1
	for i in 40:
		lv1.tick()
		if m1.current_state() != LevelMusic.State.BOSS_DEFEATED_SILENCE \
				or audio.is_music_playing():
			errors.append("acto 1 real tick %d: state=%d playing=%s id='%s'" % [
				i, m1.current_state(), str(audio.is_music_playing()), audio.current_music_id()])
			break
	lv1.sound_requested.emit(SampleNames.ACT_END)
	if errors.is_empty() and (m1.current_state() != LevelMusic.State.ACT_END \
			or audio.current_music_id() != "zoneend"):
		errors.append("acto 1 real zoneend: state=%d id='%s'" % [
			m1.current_state(), audio.current_music_id()])
	s1.free()

	# Acto 2 real: jefe derrotado -> silencio hasta zoneend.
	if errors.is_empty():
		var s2: Node = SCENE_2.instantiate()
		s2.setup(SCREEN, true, ReplayInput.new())
		var lv2: Level = s2.level
		var m2: LevelMusic = (s2.get_node("LevelAudio") as LevelAudio).music
		var zb: FinalFallAct2Boss = H.zone_boss(lv2)
		zb.started = true
		zb.hits_left = 1
		zb.music_requested.emit("play", C.FF2_BOSS_MUSIC, C.FF2_BOSS_MUSIC_VOLUME)
		zb.hits_left = 0
		zb.defeated = true
		zb.defeat_ticks = C.EGGMAN_DEFEAT_FLASH - 1
		zb.music_requested.emit("stop", C.FF2_BOSS_MUSIC, 0)
		for i in 40:
			lv2.tick()
			if m2.current_state() != LevelMusic.State.BOSS_DEFEATED_SILENCE \
					or audio.is_music_playing():
				errors.append("acto 2 real tick %d: state=%d playing=%s id='%s'" % [
					i, m2.current_state(), str(audio.is_music_playing()), audio.current_music_id()])
				break
		lv2.sound_requested.emit(SampleNames.ACT_END)
		if errors.is_empty() and (m2.current_state() != LevelMusic.State.ACT_END \
				or audio.current_music_id() != "zoneend"):
			errors.append("acto 2 real zoneend: state=%d id='%s'" % [
				m2.current_state(), audio.current_music_id()])
		s2.free()

	return true if errors.is_empty() else "; ".join(errors)
