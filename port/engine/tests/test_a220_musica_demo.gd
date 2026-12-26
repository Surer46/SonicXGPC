extends RefCounted
## A220: música de invencibilidad y zapatillas de la demo de 2007.

const H := preload("res://engine/tests/helpers.gd")
const C := preload("res://engine/physics_constants.gd")

const SHA_INVINCIBILITY := "50f37c458bc71430dc9dd66c3ca81d66ec8d7907b8c155d43921e80e982be23a"
const SHA_SPEED_SHOES := "8e7eb932d2970ae719bfdfd22d6dcda310837180feeada56f7d01760c66000a4"
const INVINCIBILITY_PATH := "res://assets/audio_demo/musica/demo_invincibility.ogg"
const SPEED_SHOES_PATH := "res://assets/audio_demo/musica/demo_speedshoes.ogg"


static func _expect(what: String, got: Variant, want: Variant) -> Variant:
	return true if got == want else "%s: %s; esperado %s" % [what, str(got), str(want)]


static func _sha256_file(path: String) -> String:
	var bytes := FileAccess.get_file_as_bytes(path)
	if bytes.is_empty():
		return ""
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	ctx.update(bytes)
	return ctx.finish().hex_encode()


static func _make_level(rules: ZoneRules, frame: int = 9) -> Level:
	var lv := Level.new()
	lv.zone = rules
	lv.load_map(H.flat_floor_map(), null, frame)
	lv.add_player(ReplayInput.new(), 64, 140)
	return lv


func test_ogg_sha256_sin_cambios() -> Variant:
	var got_inv := _sha256_file(INVINCIBILITY_PATH)
	if got_inv != SHA_INVINCIBILITY:
		return "sha256 demo_invincibility.ogg: %s; esperado %s" % [got_inv, SHA_INVINCIBILITY]
	var got_spd := _sha256_file(SPEED_SHOES_PATH)
	if got_spd != SHA_SPEED_SHOES:
		return "sha256 demo_speedshoes.ogg: %s; esperado %s" % [got_spd, SHA_SPEED_SHOES]
	return true


func test_catalogo_original_mas_demo_y_sound_test() -> Variant:
	var all_entries := AudioCatalog.all_entries()
	if all_entries.size() != 108:
		return "total catálogo: %d; esperado 108 (102 original + 6 demo)" % all_entries.size()

	var orig_count := 0
	var demo_count := 0
	for entry in all_entries:
		var path := str(entry.get("path", ""))
		if path.begins_with(AudioCatalog.DEMO_AUDIO_DIR):
			demo_count += 1
		elif path.begins_with(AudioCatalog.AUDIO_DIR):
			orig_count += 1
	if orig_count != 102 or demo_count != 6:
		return "reparto catálogo: orig=%d demo=%d; esperado 102 y 6" % [orig_count, demo_count]

	var res: Variant = _expect("SampleNames.INVINCIBLE", SampleNames.INVINCIBLE, "DemoInvincibility")
	if typeof(res) == TYPE_BOOL:
		res = _expect("SampleNames.SPEED_SHOES", SampleNames.SPEED_SHOES, "DemoSpeedShoes")
	if typeof(res) == TYPE_BOOL:
		res = _expect("SampleNames.SUPER_FORM_JINGLE", SampleNames.SUPER_FORM_JINGLE, "invincibility")
	if typeof(res) == TYPE_BOOL:
		res = _expect("SampleNames.SUPER_MUSIC", SampleNames.SUPER_MUSIC, "Preview 4")
	if typeof(res) != TYPE_BOOL:
		return res

	var music_ids: Array[String] = []
	for entry in AudioCatalog.music_entries():
		music_ids.append(str(entry.get("id", "")))
	if not music_ids.has("demo_invincibility") or not music_ids.has("demo_speedshoes"):
		return "faltan pistas demo en music_entries (Sound Test): %s" % str(music_ids)

	for spec: Array in [
		["demo_invincibility", "DemoInvincibility", 25524],
		["demo_speedshoes", "DemoSpeedShoes", 25344],
	]:
		var id := str(spec[0])
		var entry := AudioCatalog.get_entry(id)
		if entry.is_empty():
			return "falta entrada '%s'" % id
		var checks := [
			str(entry.get("nombre", "")),
			str(entry.get("categoria", "")),
			int(entry.get("frecuencia", 0)),
			int(entry.get("canales", 0)),
			int(entry.get("duracion_ms", 0)),
			entry.get("escenas", null),
		]
		var want := [str(spec[1]), AudioCatalog.CATEGORY_MUSIC, 44100, 2, int(spec[2]), []]
		res = _expect("entrada " + id, checks, want)
		if typeof(res) != TYPE_BOOL:
			return res
		var s := AudioCatalog.load_stream(id, false) as AudioStreamOggVorbis
		if s == null:
			return "no cargó stream OGG para '%s'" % id
		if s.loop:
			return "'%s' no debe tener bucle al cargar sin loop" % id
	return true


func test_cajas_super_y_regreso_nivel() -> Variant:
	var audio := GameAudio.new()
	var lv := _make_level(FinalFallRules.create(1), 9)
	var p := lv.players[0]
	var m := LevelMusic.new()
	m.attach(lv, audio)

	# A276: la invencibilidad dura lo que su música (21,9 s = 1314 ticks).
	var res: Variant = _expect("constantes A276", [C.INVINCIBILITY_TIME, C.SPEEDSHOES_TIME], [1314, 1200])

	# 1. Caja de invencibilidad: pista de la demo a vol 90, sin bucle.
	if typeof(res) == TYPE_BOOL:
		PlayerHealth.give_invincibility(p)
		m.sync()
		res = _expect("invencibilidad activa",
			[audio.current_music_id(), audio.music_volume(), audio.is_music_looping()],
			["demo_invincibility", 90, false])

	# A276: sigue activa al tick 1313 y termina en el 1314; al acabar vuelve el nivel.
	if typeof(res) == TYPE_BOOL:
		for _i in C.INVINCIBILITY_TIME - 1:
			PlayerHealth.display_timers(p)
		res = _expect("invencibilidad en tick 1313", p.invincible, true)
	if typeof(res) == TYPE_BOOL:
		PlayerHealth.display_timers(p)
		m.sync()
		res = _expect("regreso tras invencibilidad",
			[p.invincible, audio.current_music_id(), audio.music_volume(), audio.is_music_looping()],
			[false, "final_fall_act_1", 80, true])

	# 2. Caja de zapatillas: pista de la demo a vol 70, sin bucle.
	if typeof(res) == TYPE_BOOL:
		PlayerHealth.give_speed_shoes(p)
		m.sync()
		res = _expect("zapatillas activas",
			[audio.current_music_id(), audio.music_volume(), audio.is_music_looping()],
			["demo_speedshoes", 70, false])

	# Las zapatillas siguen en 1200 ticks: al acabar vuelve el nivel.
	if typeof(res) == TYPE_BOOL:
		for _i in C.SPEEDSHOES_TIME:
			PlayerHealth.display_timers(p)
		m.sync()
		res = _expect("regreso tras zapatillas",
			[p.speed_shoes, audio.current_music_id(), audio.music_volume(), audio.is_music_looping()],
			[false, "final_fall_act_1", 80, true])

	# 3. Super sigue con jingle 'invincibility' y tema 'preview_4' vol 100 bucle.
	if typeof(res) == TYPE_BOOL:
		lv.sound_requested.emit(SampleNames.SUPER_FORM_JINGLE)
		var jingle_id := audio.current_music_id()
		var jingle_loop := audio.is_music_looping()
		m.notify_track_finished()
		p.set_meta("super", true)
		m.sync()
		res = _expect("Super conserva sus pistas",
			[jingle_id, jingle_loop, audio.current_music_id(), audio.music_volume(), audio.is_music_looping()],
			["invincibility", false, "preview_4", 100, true])

	m.detach()
	m.free()
	lv.free()
	audio.free()
	return res


func test_segundo_monitor_reinicia_pista() -> Variant:
	var audio := GameAudio.new()
	var lv := _make_level(FinalFallRules.create(1), 9)
	var p := lv.players[0]
	var m := LevelMusic.new()
	m.attach(lv, audio)

	PlayerHealth.give_invincibility(p)
	m.sync()
	# Consumir 600 ticks y simular que la pista va por 4 s.
	for _i in 600:
		PlayerHealth.display_timers(p)
	audio.play_music(SampleNames.INVINCIBLE, false, false, 90, 4.0)
	m.sync()
	var res: Variant = _expect("sin reinicio sin subir tiempo", audio.music_start_position(), 4.0)

	# Segundo monitor con el efecto activo: tiempo vuelve a 1314 y la pista a 0.
	if typeof(res) == TYPE_BOOL:
		PlayerHealth.give_invincibility(p)
		m.sync()
		res = _expect("segundo monitor reinicia pista",
			[p.invincibility_time, audio.current_music_id(), audio.music_start_position()],
			[1314, "demo_invincibility", 0.0])

	# Un solo reinicio por monitor: otro sync con el mismo tiempo no reinicia otra vez.
	if typeof(res) == TYPE_BOOL:
		audio.play_music(SampleNames.INVINCIBLE, false, false, 90, 2.5)
		m.sync()
		m.sync()
		res = _expect("un solo reinicio", audio.music_start_position(), 2.5)

	# Con otro estado activo (Super), subir el tiempo no reinicia su pista.
	if typeof(res) == TYPE_BOOL:
		p.set_meta("super", true)
		m.sync()
		audio.play_music(SampleNames.SUPER_MUSIC, true, false, 100, 6.0)
		p.invincibility_time = 500
		PlayerHealth.give_invincibility(p)
		m.sync()
		res = _expect("reinicio solo en INVINCIBLE",
			[audio.current_music_id(), audio.music_start_position()], ["preview_4", 6.0])

	m.detach()
	m.free()
	lv.free()
	audio.free()
	return res
