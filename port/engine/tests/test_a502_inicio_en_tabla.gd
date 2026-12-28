extends RefCounted
## A502: en Peak Panic 2 Sonic aparece ya montado en la tabla, con su música
## desde la tarjeta, y la nieve que levanta es semitransparente.

const C := preload("res://engine/physics_constants.gd")
const RULES := preload("res://levels/peak_panic/common/peak_panic_rules.gd")
const BOARD := preload("res://levels/peak_panic/common/objects/snowboard.gd")
const BG := preload("res://levels/peak_panic/common/peak_panic_background.gd")
const WATER := "res://assets/water/water.json"


## Apunta cada pista que llega a sonar.
class Spy:
	extends GameAudio

	var played: Array[String] = []

	func play_music(sample: String, loop := true, restart := false, volume_percent := 100,
			from_position := 0.0) -> bool:
		var ok := super.play_music(sample, loop, restart, volume_percent, from_position)
		played.append(current_music_id())
		return ok


static func _level(character := C.CHARACTER_SONIC) -> Level:
	var level := Level.new()
	var rules := RULES.new(2)
	level.zone = rules
	level.character_id = character
	level.load_level(rules.collision_path(), WATER, BG.FRAME_ACT_2, rules.start_for(character),
			rules.layout_path())
	return level


static func _rider(level: Level) -> ZoneObject:
	for o: ZoneObject in level.zone_objects:
		if o.get_script() == BOARD.Rider:
			return o
	return null


static func _ticks(level: Level, n: int) -> void:
	for i in n:
		level.players[0].invulnerable_time = 2
		level.tick()


func test_montado_antes_del_primer_tick_al_cargar_y_al_reaparecer() -> Variant:
	var level := _level()
	var p := level.add_start_player(ReplayInput.new())
	var bad: Array = []
	if not p.board.riding or p.board.pose != PlayerBoard.POSE_FLAT or p.facing_left:
		bad.append("al cargar: %s, pose %d" % [p.board.riding, p.board.pose])
	var animator := PlayerAnimator.new()
	animator.target = p
	animator.show_initial_pose()
	if animator.anim != PlayerBoard.POSE_FLAT:
		bad.append("tras la tarjeta se dibuja la animación %d" % animator.anim)
	animator.free()
	_ticks(level, 5)
	p.board.fall(p, "Impact1")
	level._respawn(p)
	if not p.board.riding or p.board.fell or p.board.pose != PlayerBoard.POSE_FLAT:
		bad.append("al reaparecer: %s, pose %d" % [p.board.riding, p.board.pose])
	level.free()
	return true if bad.is_empty() else str(bad)


func test_sin_tabla_tails_knuckles_y_desde_un_poste_posterior() -> Variant:
	var bad: Array = []
	for who: int in [C.CHARACTER_TAILS, C.CHARACTER_KNUCKLES]:
		var level := _level(who)
		var p := level.add_start_player(ReplayInput.new())
		_ticks(level, 100)
		if p.board.riding:
			bad.append("monta el personaje %d" % who)
		level.free()
	for case: Array in [[C.PP_SNOW_START_MAX_X - 1, true], [C.PP_SNOW_START_MAX_X, false]]:
		var level := _level()
		var p := level.add_start_player(ReplayInput.new())
		level.resume_player(p, Vector2i(case[0], p.pixel_y()), 0, null)
		if p.board.riding != case[1]:
			bad.append("x %d: %s" % [case[0], p.board.riding])
		level.free()
	return true if bad.is_empty() else str(bad)


func test_musica_de_la_tabla_desde_la_tarjeta() -> Variant:
	var level := _level()
	var p := level.add_start_player(ReplayInput.new())
	var audio := Spy.new()
	var music := LevelMusic.new()
	music.set_presentation(true)
	music.attach(level, audio)
	music.sync()
	var bad: Array = []
	var board_id := audio.current_music_id()
	if board_id != "snowboard" or audio.music_volume() != C.PP_SNOW_MUSIC_VOLUME:
		bad.append("en la tarjeta %s a %d" % [board_id, audio.music_volume()])
	music.set_presentation(false)
	_ticks(level, 5)
	music.sync()
	level._respawn(p)
	# La escena calla la música al reaparecer: vuelve con la tarjeta.
	audio.stop_music()
	music.set_presentation(true)
	music.sync()
	if audio.current_music_id() != "snowboard":
		bad.append("al reaparecer %s" % audio.current_music_id())
	if audio.played.any(func(id: String) -> bool: return id != "snowboard"):
		bad.append("sonaron %s" % str(audio.played))
	music.set_presentation(false)
	p.gsp = C.PP_SNOW_MIN_SPEED
	p.board.fall(p, "Impact1")
	_ticks(level, C.PP_SNOW_MUSIC_OFF_TICKS)
	music.sync()
	var act := audio.current_music_id()
	if act == "snowboard" or act == "" or audio.music_volume() != level.zone.music_volume:
		bad.append("tras caerse %s a %d" % [act, audio.music_volume()])
	# Desde un poste posterior, la del acto.
	level._respawn(p)
	level.resume_player(p, Vector2i(C.PP_SNOW_START_MAX_X, p.pixel_y()), 0, null)
	music.sync()
	if audio.current_music_id() != act:
		bad.append("sin tabla %s" % audio.current_music_id())
	music.detach()
	music.free()
	audio.free()
	level.free()
	return true if bad.is_empty() else str(bad)


func test_tails_empieza_con_la_musica_del_acto() -> Variant:
	var level := _level(C.CHARACTER_TAILS)
	level.add_start_player(ReplayInput.new())
	var audio := Spy.new()
	var music := LevelMusic.new()
	music.attach(level, audio)
	var heard := audio.played.duplicate()
	music.detach()
	music.free()
	audio.free()
	level.free()
	return true if heard.size() == 1 and heard[0] != "snowboard" else "sonaron %s" % str(heard)


func test_nieve_semitransparente_y_19_ticks() -> Variant:
	var level := _level()
	var p := level.add_start_player(ReplayInput.new())
	_ticks(level, 2)
	var rider := _rider(level)
	p.gsp = C.PP_SNOW_TRAIL_MIN_SPEED + C.PP_SNOW_PUSH
	_ticks(level, 1)
	p.gsp = C.PP_SNOW_MIN_SPEED
	var bad: Array = []
	if rider.trail.size() != 1:
		bad.append("marcas %d" % rider.trail.size())
	var alphas: Array[float] = []
	while not rider.trail.is_empty() and alphas.size() < 40:
		for part: Dictionary in rider.visible_parts():
			alphas.append(part["alpha"])
		_ticks(level, 1)
	if alphas.size() != 19:
		bad.append("vida %d" % alphas.size())
	for i in alphas.size():
		if not is_equal_approx(alphas[i], (128.0 - 54.0 - 4.0 * i) / 128.0):
			bad.append("alfa %d: %f" % [i, alphas[i]])
			break
	level.free()
	return true if bad.is_empty() else str(bad)
