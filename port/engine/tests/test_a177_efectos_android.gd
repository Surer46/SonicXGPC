extends RefCounted
## A177: efectos por SoundPool en Android, con un SoundPool simulado.

const DIR := "user://test_a177_pcm/"


class FakePool:
	extends RefCounted
	## Llamadas registradas, menos load.
	var calls: Array = []
	var loaded: Array[String] = []
	var fail_load := false
	var fail_play := false
	var streams := 0

	func load(path: String, _priority: int) -> int:
		loaded.append(path)
		return 0 if fail_load else loaded.size()

	func play(sound: int, left: float, right: float, priority: int, loop: int, rate: float) -> int:
		if fail_play:
			return 0
		streams += 1
		calls.append(["play", sound, left, right, priority, loop, rate])
		return streams

	func stop(stream: int) -> void:
		calls.append(["stop", stream])

	func pause(stream: int) -> void:
		calls.append(["pause", stream])

	func resume(stream: int) -> void:
		calls.append(["resume", stream])

	func setVolume(stream: int, left: float, right: float) -> void:
		calls.append(["volume", stream, left, right])

	func release() -> void:
		calls.append(["release"])

	func named(name: String) -> Array:
		return calls.filter(func(c: Array) -> bool: return c[0] == name)


## Todo lo que necesita un caso. ready: muestras ya cargadas (1 s cada una).
static func _make(ready: Array = []) -> Dictionary:
	var pool := FakePool.new()
	var time: Array[float] = [10.0]
	var backend := AndroidEffectBackend.new(pool, func() -> float: return time[0])
	for key: String in ready:
		backend.add_sample(AudioCatalog.find_id(key), "user://x.wav", 1.0)
	var settings := UserSettings.active()
	var saved := settings.sfx_volume
	settings.sfx_volume = UserSettings.MAX_VOLUME
	return {"pool": pool, "time": time, "backend": backend,
		"audio": GameAudio.new(backend), "saved": saved}


static func _done(c: Dictionary, result: Variant) -> Variant:
	(c["audio"] as GameAudio).stop_all()
	(c["audio"] as GameAudio).free()
	UserSettings.active().sfx_volume = c["saved"]
	UserSettings.notify_subscribers()
	return result


static func _expect(what: String, got: Variant, want: Variant) -> Variant:
	if got == want:
		return true
	return "%s: %s; esperado %s" % [what, str(got), str(want)]


static func _first_bad(results: Array) -> Variant:
	for r: Variant in results:
		if typeof(r) != TYPE_BOOL:
			return r
	return true


static func _wipe_dir() -> void:
	for f in DirAccess.get_files_at(DIR):
		DirAccess.remove_absolute(DIR + f)
	DirAccess.remove_absolute(DIR)


## Reproductores de Godot que tienen un sonido puesto.
static func _godot_count(audio: GameAudio) -> int:
	return audio.effect_players().filter(
		func(p: AudioStreamPlayer) -> bool: return p.stream != null).size()


func test_lista_suena_una_sola_vez_por_soundpool() -> Variant:
	var c := _make([SampleNames.SKID])
	var audio: GameAudio = c["audio"]
	var pool: FakePool = c["pool"]
	var ok := audio.play_effect(SampleNames.SKID)
	return _done(c, _first_bad([
		_expect("sonó", [ok, pool.named("play").size(), _godot_count(audio)], [true, 1, 0]),
		_expect("cuenta", [audio.sample_count(SampleNames.SKID), audio.active_effect_count(),
			audio.is_effect_playing()], [1, 1, true]),
	]))


func test_sin_cargar_o_con_fallo_suena_por_godot() -> Variant:
	var c := _make()
	var audio: GameAudio = c["audio"]
	var pool: FakePool = c["pool"]
	var backend: AndroidEffectBackend = c["backend"]
	var id := AudioCatalog.find_id(SampleNames.SKID)
	audio.play_effect(SampleNames.SKID)
	var missing := [pool.named("play").size(), _godot_count(audio), audio.sample_count(SampleNames.SKID)]
	audio.stop_effects()
	pool.fail_load = true
	backend.add_sample(id, "user://x.wav", 1.0)
	audio.play_effect(SampleNames.SKID)
	var no_load := [pool.named("play").size(), _godot_count(audio)]
	audio.stop_effects()
	pool.fail_load = false
	pool.fail_play = true
	backend.add_sample(id, "user://x.wav", 1.0)
	audio.play_effect(SampleNames.SKID)
	return _done(c, _first_bad([
		_expect("sin cargar", missing, [0, 1, 1]),
		_expect("load = 0", no_load, [0, 1]),
		_expect("play = 0", [_godot_count(audio), audio.sample_count(SampleNames.SKID)], [1, 1]),
	]))


func test_volumen_silencio_y_volumen_por_efecto() -> Variant:
	var c := _make([SampleNames.SKID])
	var audio: GameAudio = c["audio"]
	var pool: FakePool = c["pool"]
	audio.play_effect(SampleNames.SKID, GameAudio.SIDE_CENTER_CHANNEL, false, 30)
	var first: Array = pool.named("play")[0].slice(2, 4)
	UserSettings.active().sfx_volume = 0
	UserSettings.notify_subscribers()
	var mute: Array = pool.named("volume").back().slice(2, 4)
	audio.play_effect(SampleNames.SKID)
	var muted_play: Array = pool.named("play")[1].slice(2, 4)
	UserSettings.active().sfx_volume = 5
	UserSettings.notify_subscribers()
	var half: Array = pool.named("volume").slice(-2).map(
		func(v: Array) -> Array: return v.slice(2, 4))
	return _done(c, _first_bad([
		_expect("por efecto", first, [0.3, 0.3]),
		_expect("silencio al instante", mute, [0.0, 0.0]),
		_expect("nuevo en silencio", muted_play, [0.0, 0.0]),
		_expect("vuelve", half, [[0.15, 0.15], [0.5, 0.5]]),
	]))


func test_anillos_alternan_izquierda_y_derecha() -> Variant:
	var c := _make([SampleNames.RING])
	var audio: GameAudio = c["audio"]
	var pool: FakePool = c["pool"]
	var level := Level.new()
	var node := LevelAudio.new()
	node.attach_effects(level, audio)
	for i in 3:
		level.sound_requested.emit(SampleNames.RING)
	var sides: Array = pool.named("play").map(func(p: Array) -> Array: return p.slice(2, 4))
	node.free()
	level.free()
	return _done(c, _expect("lados", sides, [[1.0, 0.0], [0.0, 1.0], [1.0, 0.0]]))


func test_bucle_no_se_apila_ni_se_roba() -> Variant:
	var fly: String = SampleNames.LOOPED[0]
	var c := _make([fly, SampleNames.JUMP])
	var audio: GameAudio = c["audio"]
	var pool: FakePool = c["pool"]
	audio.play_effect(fly, GameAudio.SIDE_CENTER_CHANNEL, true)
	audio.play_effect(fly, GameAudio.SIDE_CENTER_CHANNEL, true)
	var plays: Array = pool.named("play")
	var loop_args := [plays.size(), plays[0][4], plays[0][5]]
	for i in AndroidEffectBackend.MAX_STREAMS * 2:
		audio.play_effect(SampleNames.JUMP)
	c["time"][0] += 100.0
	return _done(c, _first_bad([
		_expect("un bucle", loop_args,
			[1, AndroidEffectBackend.PRIORITY_LOOP, AndroidEffectBackend.LOOP_FOREVER]),
		_expect("no se roba ni caduca", [audio.sample_count(fly), audio.sample_count(SampleNames.JUMP),
			pool.named("stop").any(func(s: Array) -> bool: return s[1] == 1)], [1, 0, false]),
	]))


func test_bucle_que_empezo_en_godot_no_se_repite() -> Variant:
	var fly: String = SampleNames.LOOPED[0]
	var c := _make()
	var audio: GameAudio = c["audio"]
	audio.play_effect(fly, GameAudio.SIDE_CENTER_CHANNEL, true)
	(c["backend"] as AndroidEffectBackend).add_sample(AudioCatalog.find_id(fly), "user://x.wav", 1.0)
	audio.play_effect(fly, GameAudio.SIDE_CENTER_CHANNEL, true)
	return _done(c, _expect("uno", [(c["pool"] as FakePool).named("play").size(),
		audio.sample_count(fly)], [0, 1]))


func test_stop_sample_y_stop_effects() -> Variant:
	var c := _make([SampleNames.SKID, SampleNames.JUMP])
	var audio: GameAudio = c["audio"]
	var pool: FakePool = c["pool"]
	audio.play_effect(SampleNames.SKID)
	audio.play_effect(SampleNames.JUMP)
	audio.stop_sample(SampleNames.SKID)
	var one := [pool.named("stop"), audio.sample_count(SampleNames.SKID),
		audio.sample_count(SampleNames.JUMP)]
	audio.stop_effects()
	return _done(c, _first_bad([
		_expect("stop_sample", one, [[["stop", 1]], 0, 1]),
		_expect("stop_effects", [pool.named("stop").back(), audio.active_effect_count(),
			audio.is_effect_playing()], [["stop", 2], 0, false]),
	]))


func test_on_screen_exit_para_los_efectos() -> Variant:
	var c := _make([SampleNames.SKID])
	var audio: GameAudio = c["audio"]
	audio.play_effect(SampleNames.SKID)
	audio.on_screen_exit()
	return _done(c, _expect("salida", [(c["pool"] as FakePool).named("stop").size(),
		audio.active_effect_count()], [1, 0]))


func test_pausa_reanuda_y_no_cuenta_el_tiempo_parado() -> Variant:
	var c := _make([SampleNames.SKID])
	var audio: GameAudio = c["audio"]
	var pool: FakePool = c["pool"]
	audio.play_effect(SampleNames.SKID)
	c["time"][0] += 0.25
	audio.set_gameplay_paused(true)
	c["time"][0] += 5.0
	var held := [pool.named("pause"), audio.sample_count(SampleNames.SKID), audio.last_effect_position()]
	audio.play_effect(SampleNames.SKID)
	var born_paused: int = pool.named("pause").size()
	audio.set_gameplay_paused(false)
	var resumed: int = pool.named("resume").size()
	c["time"][0] += 0.8
	var later: int = audio.sample_count(SampleNames.SKID)
	return _done(c, _first_bad([
		_expect("pausado", held, [[["pause", 1]], 1, 0.25]),
		_expect("nace pausado y reanuda", [born_paused, resumed], [2, 2]),
		_expect("el primero ya acabó", later, 1),
	]))


func test_segundo_plano_pausa_y_no_rompe_la_pausa_del_juego() -> Variant:
	var c := _make([SampleNames.SKID])
	var audio: GameAudio = c["audio"]
	var pool: FakePool = c["pool"]
	audio.play_effect(SampleNames.SKID)
	audio.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	var away: int = pool.named("pause").size()
	audio.notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	var back: int = pool.named("resume").size()
	audio.set_gameplay_paused(true)
	audio.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	audio.notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	var menu := [pool.named("pause").size(), pool.named("resume").size()]
	return _done(c, _first_bad([
		_expect("segundo plano", [away, back], [1, 1]),
		_expect("con el juego en pausa", menu, [2, 1]),
	]))


func test_al_liberar_suelta_el_soundpool() -> Variant:
	var c := _make()
	var pool: FakePool = c["pool"]
	_done(c, true)
	return _expect("release", pool.named("release").size(), 1)


func test_wav_de_skidding_en_48000_mono_16_y_con_sonido() -> Variant:
	var path := AudioCatalog.resource_path(AudioCatalog.find_id(SampleNames.SKID))
	var made := EffectPcm.cached_wav("skid", path, 0.0, DIR)
	if made.is_empty():
		return "no se generó"
	var b := FileAccess.get_file_as_bytes(made["path"])
	var peak := 0
	for i in range(EffectPcm.HEADER_BYTES, b.size(), 2):
		peak = maxi(peak, absi(b.decode_s16(i)))
	var seconds := (load(path) as AudioStream).get_length()
	var again := EffectPcm.cached_wav("skid", path, 0.0, DIR)
	var trimmed := EffectPcm.cached_wav("skid", path, 0.1, DIR)
	var files := DirAccess.get_files_at(DIR)
	_wipe_dir()
	return _first_bad([
		_expect("cabecera", [b.slice(0, 4).get_string_from_ascii(), b.decode_u16(20), b.decode_u16(22),
			b.decode_u32(24), b.decode_u16(34), b.decode_u32(40)],
			["RIFF", 1, 1, 48000, 16, b.size() - EffectPcm.HEADER_BYTES]),
		_expect("duración", [absf(made["seconds"] - seconds) < 0.002,
			absf((b.size() - 44) / 96000.0 - seconds) < 0.002], [true, true]),
		_expect("no está mudo", peak > 3000, true),
		_expect("se reutiliza", again, made),
		_expect("se rehace y borra el viejo", [files.size(), trimmed["path"] != made["path"],
			absf(made["seconds"] - trimmed["seconds"] - 0.1) < 0.002], [1, true, true]),
	])


func test_preparar_convierte_los_efectos_menos_los_jingles() -> Variant:
	var pool := FakePool.new()
	var backend := AndroidEffectBackend.new(pool)
	var want := AudioCatalog.effect_entries().filter(func(e: Dictionary) -> bool:
		return not SampleNames.is_music_sample(str(e["nombre"]))).size()
	backend.prepare_all(DIR)
	var deadline := Time.get_ticks_msec() + 30000
	while pool.loaded.size() < want and Time.get_ticks_msec() < deadline:
		backend.update()
		OS.delay_msec(5)
	var voice := backend.play(AudioCatalog.find_id(SampleNames.SKID), 1.0, 1.0, false)
	var missing := pool.loaded.filter(func(p: String) -> bool: return not FileAccess.file_exists(p))
	backend.release()
	_wipe_dir()
	return _first_bad([
		_expect("cargados", [pool.loaded.size(), missing.size()], [want, 0]),
		_expect("skid listo", voice != 0, true),
	])
