extends RefCounted
## A411: tabla de nieve (música, estela y tabla despedida) y la nieve que cae.

const C := preload("res://engine/physics_constants.gd")
const RULES := preload("res://levels/peak_panic/common/peak_panic_rules.gd")
const BOARD := preload("res://levels/peak_panic/common/objects/snowboard.gd")
const SNOWFALL := preload("res://levels/peak_panic/common/objects/snowfall.gd")
const BG := preload("res://levels/peak_panic/common/peak_panic_background.gd")
const WATER := "res://assets/water/water.json"
const VIEW := Vector2i(640, 240)


static func _level() -> Level:
	var level := Level.new()
	var rules := RULES.new(2)
	level.zone = rules
	level.load_level(rules.collision_path(), WATER, BG.FRAME_ACT_2, rules.start_position,
			rules.layout_path())
	level.add_start_player(ReplayInput.new())
	level.camera.screen_size_override = VIEW
	level.camera.reset_to_target()
	return level


static func _of(level: Level, kind: Script) -> ZoneObject:
	for o: ZoneObject in level.zone_objects:
		if o.get_script() == kind:
			return o
	return null


static func _ticks(level: Level, n: int) -> void:
	for i in n:
		level.players[0].invulnerable_time = 2
		level.tick()


## Aparece montado: un tick para asentarse.
static func _mount(level: Level) -> Player:
	_ticks(level, 1)
	return level.players[0]


static func _heard(audio: GameAudio) -> Array:
	return [audio.current_music_id(), audio.music_volume()]


func test_musica_al_montar_apagado_y_vuelta() -> Variant:
	var level := _level()
	var audio := GameAudio.new()
	var music := LevelMusic.new()
	music.attach(level, audio)
	var errors := ""
	var own: Array = ["peak_panic_act_2", RULES.MUSIC_VOLUME]
	var p := _mount(level)
	if not p.board.riding or _heard(audio) != ["snowboard", 64]:
		errors += "al montar %s; " % [_heard(audio)]
	p.invincible = true
	p.invincibility_time = 600
	music.sync()
	if audio.current_music_id() == "snowboard":
		errors += "la tabla tapa la invencibilidad; "
	p.invincible = false
	music.sync()
	if _heard(audio) != ["snowboard", 64]:
		errors += "tras invencibilidad %s; " % [_heard(audio)]
	p.gsp = C.PP_SNOW_MIN_SPEED
	p.board.fall(p, "Impact1")
	var heard: Array = []
	for n: int in [1, 9, 30, 39, 1]:
		_ticks(level, n)
		heard.append(_heard(audio))
	var want := [["snowboard", 62], ["snowboard", 44], ["snowboard", 0], ["snowboard", 0], own]
	if heard != want:
		errors += "apagado %s, esperado %s; " % [heard, want]
	level._respawn(p)
	_mount(level)
	if audio.current_music_id() != "snowboard":
		errors += "al volver a montar %s; " % [_heard(audio)]
	level.resume_player(p, Vector2i(C.PP_SNOW_START_MAX_X, p.pixel_y()), 0, null)
	music.sync()
	if _heard(audio) != own:
		errors += "al reaparecer %s; " % [_heard(audio)]
	music.detach()
	music.free()
	audio.free()
	level.free()
	return true if errors.is_empty() else errors


func test_estela_tabla_y_copos_se_dibujan() -> Variant:
	var level := _level()
	var p := _mount(level)
	p.gsp = C.PP_SNOW_TRAIL_MIN_SPEED + C.PP_SNOW_PUSH
	_ticks(level, 10)
	var rider := _of(level, BOARD.Rider)
	var trail: Array = rider.visible_parts()
	p.board.fall(p, "Impact1")
	_ticks(level, 2)
	var view := LevelObjectsView.new()
	view.effects_enabled = false
	view.culling = false
	if not view.setup(level):
		view.free()
		level.free()
		return "la vista no arma"
	var errors := ""
	var parts: Array = rider.visible_parts()
	var flakes: Array = _of(level, SNOWFALL).visible_parts()
	var thrown := parts.filter(func(d: Dictionary) -> bool: return d.has("angle"))
	if trail.is_empty() or thrown.size() != 1 or parts.size() < 2 or flakes.is_empty():
		errors += "piezas: estela %d, tabla %d, copos %d; " % [trail.size(), thrown.size(), flakes.size()]
	for d: Dictionary in parts + flakes:
		var s := view.sprite_of(d["key"])
		if s == null or not s.visible or s.texture == null or s.position != Vector2(d["x"], d["y"]):
			errors += "%s sin sprite; " % d["key"]
			continue
		if d.has("alpha") and (not is_equal_approx(s.modulate.a, d["alpha"]) or s.z_index >= 0
				or d["alpha"] >= 1.0):
			errors += "estela %s alfa %f z %d; " % [d["key"], s.modulate.a, s.z_index]
		if d.has("angle") and (d["angle"] == 0
				or not is_equal_approx(s.rotation, -deg_to_rad(d["angle"]))):
			errors += "tabla sin giro %f; " % s.rotation
		if d["handle"] == SNOWFALL.HANDLE_SNOW and s.z_index <= 0:
			errors += "copo detrás; "
	view.free()
	level.free()
	return true if errors.is_empty() else errors


func test_tope_de_copos_y_ninguno_bajo_el_agua() -> Variant:
	var level := _level()
	var snow := _of(level, SNOWFALL)
	var errors := ""
	var most := 0
	for i in C.PP_SNOWFALL_EVERY_TICKS * (C.PP_SNOWFALL_MAX + 10):
		_ticks(level, 1)
		most = maxi(most, snow.flakes.size())
	if most != C.PP_SNOWFALL_MAX:
		errors += "máximo %d; " % most
	# Con vista ancha se reparten más allá de los 427 del original.
	var left := level.camera.cam_x
	if not snow.flakes.any(func(f: Dictionary) -> bool: return f["x"] > left + 427):
		errors += "no llegan al borde derecho; "
	var water := level.camera.view_y() + VIEW.y / 2
	level.set_water(WaterLevel.create(water))
	var wet := false
	for i in 200:
		_ticks(level, 1)
		water = level.water_level.level_y
		wet = wet or snow.flakes.any(func(f: Dictionary) -> bool: return f["y"] > water)
	if wet:
		errors += "copos bajo el agua; "
	snow.flakes.clear()
	level.set_water(WaterLevel.create(level.players[0].pixel_y() - C.PP_SNOWFALL_WATER_MARGIN - 200))
	_ticks(level, 20)
	if not snow.flakes.is_empty():
		errors += "nieva con el jugador sumergido: %d; " % snow.flakes.size()
	level.free()
	return true if errors.is_empty() else errors


func test_la_nieve_no_gasta_el_azar_del_nivel() -> Variant:
	var draws: Array = []
	var flakes := 0
	for with_snow: bool in [true, false]:
		var level := _level()
		var snow := _of(level, SNOWFALL)
		if not with_snow:
			level.zone_objects.erase(snow)
		_ticks(level, 120)
		if with_snow:
			flakes = snow.flakes.size()
		draws.append(level.next_random(1000000))
		level.free()
	return true if flakes > 0 and draws[0] == draws[1] else "copos %d, azar %s" % [flakes, draws]
