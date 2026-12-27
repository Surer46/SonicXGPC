extends RefCounted
## A314: pruebas de la sala jugable Hidden Palace (frame 4).
##
## Comprueba entrada con fundido sin tarjeta ni HUD/agua/reloj, cámara #1283
## con punto fijo (521, -61), esmeraldas en HYPER y SUPER por fase ganada,
## brillo y disparo de cada una de las 7 fases, pedestales ajenos inertes,
## cobertura del fondo en 16:9 / 16:10 / 4:3 y que Sonic, Tails y Knuckles
## llegan saltando a los 7 pedestales con su física normal.

const HP_SCENE := preload("res://levels/hidden_palace/hidden_palace.tscn")
const Data := preload("res://levels/hidden_palace/hidden_palace_data.gd")

const SCREEN_16_9 := Vector2i(427, 240)
const SCREEN_16_10 := Vector2i(384, 240)
const SCREEN_4_3 := Vector2i(320, 240)
const STONE_IMAGES := ["368.png", "343.png"]


## Entrada controlada por código para dirigir al jugador saltando por la sala.
class _ScriptInput:
	extends InputSource
	var left := false
	var right := false
	var jump := false
	var _prev_jump := false

	func poll() -> InputState:
		var s := InputState.new()
		s.left = left
		s.right = right
		s.jump_held = jump
		s.jump_pressed = jump and not _prev_jump
		_prev_jump = jump
		return s

	func release_all() -> void:
		left = false
		right = false
		jump = false


static func _make_scene(target: int, won: Array, screen := SCREEN_16_9,
		input: InputSource = null, char_id := "sonic") -> Node2D:
	MenuRoutes.launched_character_id = char_id
	var sc: Node2D = HP_SCENE.instantiate()
	sc.configure(target, won)
	sc.setup(screen, true, input if input != null else InputSource.new())
	return sc


static func _free_scene(sc: Node2D) -> void:
	sc.free()
	AudioCatalog.set_zone("")


static func _tick(sc: Node, n: int) -> void:
	for _i in n:
		sc.level.tick()


static func _is_stone_texture(tex: Texture2D) -> bool:
	if tex == null:
		return false
	var file := tex.resource_path.get_file()
	return STONE_IMAGES.has(file)


func test_entrada_sin_tarjeta_hud_agua_ni_tiempo() -> Variant:
	var prev_char := MenuRoutes.launched_character_id
	var sc := _make_scene(1, [])
	var err := _check_entry(sc)
	_free_scene(sc)
	MenuRoutes.launched_character_id = prev_char
	return true if err == "" else err


func _check_entry(sc: Node2D) -> String:
	sc.present_act()
	if sc.act_card != null:
		return "no debe montar tarjeta de acto"
	if sc.hud != null or sc.has_node("Hud"):
		return "no debe montar HUD"
	if sc.level.water_level != null:
		return "no debe tener agua"
	if sc.touch_controls == null:
		return "faltan los controles táctiles"
	if not sc.level.badniks.is_empty() or not sc.level.rings.is_empty():
		return "no debe haber enemigos ni anillos"
	for e: Dictionary in sc.level.inert_objects:
		var kind := str(e.get("kind", ""))
		if kind == "pedestal_block" or kind == "super_emerald":
			return "quedó un objeto de pedestal en inert_objects: %s" % kind
	var audio := sc.get_node_or_null("LevelAudio") as LevelAudio
	if audio == null or audio.music == null or audio.music._active_track != Data.MUSIC_TRACK:
		return "no suena la música Hidden Palace"
	var entry_rect: ColorRect = sc.room_view.entry_fade_rect()
	if not entry_rect.visible or entry_rect.color != Color.WHITE:
		return "la entrada no empieza en blanco (%s)" % str(entry_rect.color)
	_tick(sc, Data.FADE_IN_TICKS / 2)
	var mid := entry_rect.color
	if not entry_rect.visible or mid.r < 0.99 or mid.g <= 0.05 or mid.g >= 0.95 or mid.b > 0.001:
		return "la entrada no pasa por el naranja (%s)" % str(mid)
	_tick(sc, Data.FADE_IN_TICKS)
	if entry_rect.visible:
		return "la entrada no terminó (%s)" % str(entry_rect.color)
	if sc.player.act_time != 0:
		return "el reloj avanzó en una sala sin tiempo (%d)" % sc.player.act_time
	var pause := LevelPause.attach(sc)
	if pause.menu == null:
		return "LevelPause no pudo crear el menú de pausa"
	return ""


func test_camara_1283_ancla_fija_sin_master_emerald() -> Variant:
	var prev_char := MenuRoutes.launched_character_id
	var sc := _make_scene(1, [])
	var err := _check_camera(sc)
	_free_scene(sc)
	MenuRoutes.launched_character_id = prev_char
	return true if err == "" else err


func _check_camera(sc: Node2D) -> String:
	for e: Dictionary in sc.level.inert_objects:
		if str(e.get("object", "")).contains("Master Emerald"):
			return "no debe instanciarse ninguna Master Emerald"
	if sc.level.camera.target != sc.camera_target:
		return "la cámara no sigue al target de la sala"
	var probes := [Vector2i(532, 555), Vector2i(290, 497), Vector2i(770, 497), Vector2i(370, 432)]
	for pos: Vector2i in probes:
		sc.player.set_pixel_position(pos.x, pos.y)
		sc.player.grounded = true
		sc.player.gsp = 0
		sc.player.xsp = 0
		sc.player.ysp = 0
		_tick(sc, 1)
		var expected_x := int(floor((sc.player.pixel_x() + Data.CAMERA_ANCHOR.x) / 2.0))
		var expected_y: int = sc.player.pixel_y() + sc.player.camera_bias_offset + Data.CAMERA_Y_OFFSET
		var got := Vector2i(sc.camera_target.global_position)
		if got != Vector2i(expected_x, expected_y):
			return "target cámara %s != esperado %s" % [str(got), str(Vector2i(expected_x, expected_y))]
	return ""


func test_formas_hyper_y_super_por_fase_no_por_cantidad() -> Variant:
	var prev_form := UserSettings.active().doomsday_form
	var prev_char := MenuRoutes.launched_character_id
	var won := [2, 5, 7]
	UserSettings.active().doomsday_form = UserSettings.DoomsdayForm.HYPER
	var sc := _make_scene(3, won)
	var err := _check_forms(sc, won)
	_free_scene(sc)
	UserSettings.active().doomsday_form = prev_form
	MenuRoutes.launched_character_id = prev_char
	return true if err == "" else err


func _check_forms(sc: Node2D, won: Array) -> String:
	_tick(sc, 5)
	for stage in range(1, 8):
		var super_sp: Sprite2D = sc.room_view.super_emerald_sprite(stage)
		if super_sp == null:
			return "faltan sprites del pedestal %d" % stage
		var should_have := won.has(stage)
		if (super_sp.texture.resource_path == Data.STONE_PATH) != should_have:
			return "en HYPER la piedra %d no corresponde (%s)" % [stage, super_sp.texture.resource_path]
		if not should_have and not _is_stone_texture(super_sp.texture):
			return "en HYPER la pendiente %d no está apagada (%s)" % [stage, super_sp.texture.resource_path]
	UserSettings.active().doomsday_form = UserSettings.DoomsdayForm.SUPER
	_tick(sc, 5)
	for stage in range(1, 8):
		var super_sp: Sprite2D = sc.room_view.super_emerald_sprite(stage)
		var should_color := won.has(stage)
		var is_stone := _is_stone_texture(super_sp.texture)
		if should_color and is_stone:
			return "en SUPER la esmeralda ganada %d siguió gris (%s)" % [stage, super_sp.texture.resource_path]
		if not should_color and not is_stone:
			return "en SUPER la esmeralda no ganada %d tomó color (%s)" % [stage, super_sp.texture.resource_path]
	return ""


func test_cada_fase_brilla_y_dispara_al_pisar_en_suelo() -> Variant:
	var prev_char := MenuRoutes.launched_character_id
	var prev_form := UserSettings.active().doomsday_form
	UserSettings.active().doomsday_form = UserSettings.DoomsdayForm.HYPER
	var err := ""
	for stage in range(1, 8):
		var inp := _ScriptInput.new()
		var sc := _make_scene(stage, [], SCREEN_16_9, inp)
		err = _check_stage_trigger(sc, inp, stage)
		_free_scene(sc)
		if err != "":
			break
	UserSettings.active().doomsday_form = prev_form
	MenuRoutes.launched_character_id = prev_char
	return true if err == "" else err


## Coloca al jugador de golpe con la cámara ya en su sitio.
static func _put(sc: Node2D, x: int, y: int) -> void:
	sc.player.set_pixel_position(x, y)
	sc.room.sync_camera_target(sc.player)
	sc.level.camera.reset_to_target()
	sc.level._apply_all_bounds()


func _check_stage_trigger(sc: Node2D, inp: _ScriptInput, stage: int) -> String:
	var ped: Dictionary = sc.room.pedestal_for(stage)
	var block: Rect2i = ped["block_rect"]
	var eme_pos: Vector2i = ped["emerald_pos"]
	var sounds: Array[String] = []
	var chosen: Array[int] = []
	sc.level.sound_requested.connect(func(s: String) -> void: sounds.append(s))
	sc.stage_chosen.connect(func(st: int) -> void: chosen.append(st))
	_tick(sc, Data.SPARKLE_INTERVAL_TICKS + 2)
	var glow: Sprite2D = sc.room_view.glow_sprite()
	if not glow.visible:
		return "fase %d: el resplandor no está visible" % stage
	var expected_glow_x := eme_pos.x - 28
	if absi(int(glow.position.x) - expected_glow_x) > 2:
		return "fase %d: resplandor en x=%d (esperado ~%d)" % [stage, int(glow.position.x), expected_glow_x]
	if sc.room_view.sparkle_sprites().is_empty():
		return "fase %d: no nacieron destellos starl 4" % stage
	# En el aire atravesando el bloque NO debe disparar (exige grounded).
	_put(sc, block.position.x + block.size.x / 2, block.position.y - sc.player.height_radius + 1)
	sc.player.grounded = false
	sc.player.ysp = -200
	_tick(sc, 1)
	if sc.room.is_exiting() or not chosen.is_empty():
		return "fase %d: disparó en el aire" % stage
	# De pie sobre el bloque SÍ dispara.
	_put(sc, block.position.x + block.size.x / 2, block.position.y - sc.player.height_radius)
	sc.player.grounded = true
	sc.player.gsp = 512
	sc.player.xsp = 512
	sc.player.ysp = 0
	inp.right = true
	_tick(sc, 1)
	if not sc.room.is_exiting():
		return "fase %d: no disparó al pisar el pedestal en el suelo" % stage
	if sounds.count(SampleNames.SPECIAL_STAGE_ENTER) != 1:
		return "fase %d: esperaba EnterSS=1, obtuve %s" % [stage, str(sounds)]
	if sc.player.gsp != 0 or sc.player.xsp != 0:
		return "fase %d: el jugador no se detuvo" % stage
	var stop_x: int = sc.player.pixel_x()
	_tick(sc, Data.EXIT_FADE_TICKS - 2)
	if not chosen.is_empty():
		return "fase %d: stage_chosen se emitió antes de acabar el fundido" % stage
	var exit_rect: ColorRect = sc.room_view.exit_fade_rect()
	if not exit_rect.visible or exit_rect.color.a <= 0.5:
		return "fase %d: el fundido a blanco no subió (a=%s)" % [stage, str(exit_rect.color.a)]
	if sc.player.pixel_x() != stop_x:
		return "fase %d: el jugador siguió moviéndose durante el fundido" % stage
	_tick(sc, 5)
	if chosen != [stage]:
		return "fase %d: stage_chosen=%s (esperado [%d])" % [stage, str(chosen), stage]
	if exit_rect.color.a < 0.99:
		return "fase %d: el fundido a blanco no llegó a 1.0" % stage
	return ""


func test_pisar_pedestal_que_no_toca_no_hace_nada() -> Variant:
	var prev_char := MenuRoutes.launched_character_id
	var sc := _make_scene(4, [1])
	var err := _check_wrong_pedestals(sc)
	_free_scene(sc)
	MenuRoutes.launched_character_id = prev_char
	return true if err == "" else err


func _check_wrong_pedestals(sc: Node2D) -> String:
	var sounds: Array[String] = []
	var chosen: Array[int] = []
	sc.level.sound_requested.connect(func(s: String) -> void: sounds.append(s))
	sc.stage_chosen.connect(func(st: int) -> void: chosen.append(st))
	for stage in [1, 2, 3, 5, 6, 7]:
		var block: Rect2i = sc.room.pedestal_for(stage)["block_rect"]
		_put(sc, block.position.x + block.size.x / 2, block.position.y - sc.player.height_radius)
		sc.player.grounded = true
		sc.player.ysp = 0
		_tick(sc, 10)
		if sc.room.is_exiting() or not chosen.is_empty() or sounds.has(SampleNames.SPECIAL_STAGE_ENTER):
			return "pedestal %d no tocaba (toca 4) y disparó" % stage
	# Si la fase que toca ya está ganada, tampoco brilla ni dispara.
	sc.configure(1, [1])
	var block1: Rect2i = sc.room.pedestal_for(1)["block_rect"]
	_put(sc, block1.position.x + block1.size.x / 2, block1.position.y - sc.player.height_radius)
	sc.player.grounded = true
	_tick(sc, 10)
	if sc.room_view.glow_sprite().visible:
		return "una fase ya ganada no debe brillar"
	if sc.room.is_exiting() or not chosen.is_empty():
		return "una fase ya ganada no debe disparar"
	return ""


func test_vistas_16_9_16_10_y_4_3_cubiertas_por_parallax() -> Variant:
	var prev_char := MenuRoutes.launched_character_id
	var err := ""
	for view: Vector2i in [SCREEN_16_9, SCREEN_16_10, SCREEN_4_3]:
		var sc := _make_scene(1, [], view)
		err = _check_parallax_coverage(sc, view)
		_free_scene(sc)
		if err != "":
			break
	MenuRoutes.launched_character_id = prev_char
	return true if err == "" else err


func _check_parallax_coverage(sc: Node2D, view: Vector2i) -> String:
	var piece0: LevelParallax.Piece = sc.parallax.piece("Level_Parallax_Piece0")
	if piece0 == null or piece0.sprite == null:
		return "falta Level_Parallax_Piece0"
	var probes := [Vector2i(532, 555), Vector2i(80, 555), Vector2i(815, 555), Vector2i(370, 432)]
	for pos: Vector2i in probes:
		sc.player.set_pixel_position(pos.x, pos.y)
		sc.room.sync_camera_target(sc.player)
		sc.level.camera.reset_to_target()
		sc.parallax.step(sc.level)
		var cam_rect := Rect2(sc.level.camera.cam_x, sc.level.camera.view_y(), view.x, view.y)
		var sp := piece0.sprite
		var cover := Rect2(sp.position, sp.region_rect.size)
		if not cover.encloses(cam_rect):
			return "vista %s en %s sin cubrir por fondo: cam=%s fondo=%s" \
					% [str(view), str(pos), str(cam_rect), str(cover)]
	return ""


func test_cada_personaje_llega_a_todos_los_pedestales_saltando() -> Variant:
	var prev_char := MenuRoutes.launched_character_id
	var err := ""
	for char_id: String in ["sonic", "tails", "knuckles"]:
		var inp := _ScriptInput.new()
		# target=0 para recorrer los 7 pedestales sin disparar salida.
		var sc := _make_scene(0, [], SCREEN_16_9, inp, char_id)
		err = _check_character_reach(sc, inp, char_id)
		_free_scene(sc)
		if err != "":
			break
	MenuRoutes.launched_character_id = prev_char
	return true if err == "" else err


func _check_character_reach(sc: Node2D, inp: _ScriptInput, char_id: String) -> String:
	_tick(sc, 30)
	if not sc.player.grounded:
		return "%s no aterrizó al inicio" % char_id
	# Rutas por escalones: primero inferiores (2, 3, 6, 7), y desde ellos a los
	# superiores (1 desde 2, 4 desde 6, 5 desde 7), igual que jugando.
	var routes := [
		{"stage": 2, "steps": [2]},
		{"stage": 1, "steps": [2, 1]},
		{"stage": 3, "steps": [3]},
		{"stage": 6, "steps": [6]},
		{"stage": 4, "steps": [6, 4]},
		{"stage": 7, "steps": [7]},
		{"stage": 5, "steps": [7, 5]},
	]
	for route: Dictionary in routes:
		var reached := false
		for _retry in 3:
			var ok := true
			for step_stage: int in route["steps"]:
				if not _jump_to_pedestal(sc, inp, step_stage):
					ok = false
					break
			if ok:
				reached = true
				break
		if not reached:
			return "%s no llegó saltando al pedestal %d (quedó en (%d, %d))" % [
				char_id, int(route["stage"]), sc.player.pixel_x(), sc.player.pixel_y()
			]
	return ""


func _jump_to_pedestal(sc: Node2D, inp: _ScriptInput, stage: int) -> bool:
	var block: Rect2i = sc.room.pedestal_for(stage)["block_rect"]
	var target_x := block.position.x + block.size.x / 2
	var p: Player = sc.player
	if sc.room._player_stands_on_block(p, block):
		return true
	var on_stepping_stone := p.grounded and (p.pixel_y() + p.height_radius < 560) and (block.position.y < p.pixel_y() + p.height_radius)
	if on_stepping_stone:
		var dir_right := target_x > p.pixel_x()
		var stand_block := _standing_block(sc, p)
		var edge_x := (stand_block.end.x - 6) if dir_right else (stand_block.position.x + 6)
		for _k in 12:
			if (dir_right and p.pixel_x() >= edge_x) or (not dir_right and p.pixel_x() <= edge_x):
				break
			inp.right = dir_right
			inp.left = not dir_right
			inp.jump = false
			sc.level.tick()
			if not p.grounded:
				break
		return _perform_jump(sc, inp, block, target_x)
	for _attempt in 4:
		for _t in 120:
			var dx := target_x - p.pixel_x()
			if absi(dx) <= 44 and p.grounded:
				break
			inp.left = dx < -8
			inp.right = dx > 8
			inp.jump = false
			sc.level.tick()
		inp.release_all()
		_tick(sc, 10)
		if _perform_jump(sc, inp, block, target_x):
			return true
	return false


func _standing_block(sc: Node2D, p: Player) -> Rect2i:
	for ped: Dictionary in sc.room.pedestals:
		var b: Rect2i = ped["block_rect"]
		if sc.room._player_stands_on_block(p, b):
			return b
	return Rect2i(p.pixel_x() - 10, p.pixel_y(), 20, 14)


func _perform_jump(sc: Node2D, inp: _ScriptInput, block: Rect2i, target_x: int) -> bool:
	var p: Player = sc.player
	if inp._prev_jump:
		inp.jump = false
		sc.level.tick()
	for t in 80:
		var dx := target_x - p.pixel_x()
		var lead := int(float(p.xsp) / 20.0)
		var err := dx - lead
		inp.left = err < -3
		inp.right = err > 3
		inp.jump = t < 35
		sc.level.tick()
		if sc.room._player_stands_on_block(p, block):
			inp.release_all()
			return true
		if t > 10 and p.grounded:
			break
	inp.release_all()
	_tick(sc, 8)
	return sc.room._player_stands_on_block(p, block)


func test_teletransportador_es_un_bache_del_suelo() -> Variant:
	var prev_char := MenuRoutes.launched_character_id
	var err := ""
	for char_id: String in ["sonic", "tails", "knuckles"]:
		var inp := _ScriptInput.new()
		var sc := _make_scene(1, [], SCREEN_16_9, inp, char_id)
		err = _check_teleporter(sc, inp)
		_free_scene(sc)
		if err != "":
			err = "%s: %s" % [char_id, err]
			break
	MenuRoutes.launched_character_id = prev_char
	return true if err == "" else err


func _check_teleporter(sc: Node2D, inp: _ScriptInput) -> String:
	var p: Player = sc.player
	var centre := Data.TELEPORTER_POSITION
	var top := centre.y - Data.TELEPORTER_HEIGHT
	_tick(sc, 30)
	if not p.grounded or p.pixel_y() + p.height_radius != top:
		return "no queda parado encima (pies %d, cara %d)" % [p.pixel_y() + p.height_radius, top]
	for side: int in [-1, 1]:
		p.set_pixel_position(centre.x + side * 60, centre.y - p.height_radius)
		p.gsp = 0
		inp.release_all()
		_tick(sc, 5)
		inp.right = side < 0
		inp.left = side > 0
		var floor_y := p.pixel_y() + p.height_radius
		var highest := floor_y
		var last := floor_y
		for i in 240:
			_tick(sc, 1)
			var feet := p.pixel_y() + p.height_radius
			if not p.grounded:
				return "se despega del suelo en x=%d" % p.pixel_x()
			if absi(feet - last) > 4:
				return "salta de %d a %d en x=%d" % [last, feet, p.pixel_x()]
			highest = mini(highest, feet)
			last = feet
			if (p.pixel_x() - centre.x) * side < -40:
				break
		if highest != top or last != floor_y or (p.pixel_x() - centre.x) * side >= -40:
			return "no lo cruza desde %d: cima %d, pies %d, x %d" % [side, highest, last, p.pixel_x()]
	# Cayendo encima también sostiene.
	inp.release_all()
	p.gsp = 0
	p.xsp = 0
	p.set_pixel_position(centre.x, centre.y - 80)
	p.grounded = false
	_tick(sc, 60)
	if not p.grounded or p.pixel_y() + p.height_radius != top:
		return "no sostiene al caer encima (pies %d)" % (p.pixel_y() + p.height_radius)
	return ""


func test_llegada_sala_vacia_rayo_temblor_y_jugador() -> Variant:
	var prev_char := MenuRoutes.launched_character_id
	MenuRoutes.launched_character_id = "sonic"
	var inp := _ScriptInput.new()
	var sc: Node2D = HP_SCENE.instantiate()
	sc.plays_arrival = true
	sc.configure(1, [])
	sc.setup(SCREEN_16_9, true, inp)
	var err := _check_arrival(sc, inp)
	_free_scene(sc)
	MenuRoutes.launched_character_id = prev_char
	return true if err == "" else err


func _check_arrival(sc: Node2D, inp: InputSource) -> String:
	var shakes: Array[int] = []
	var sounds: Array[String] = []
	sc.room.shake_requested.connect(func(ticks: int) -> void: shakes.append(ticks))
	sc.room.sound_requested.connect(func(sample: String) -> void: sounds.append(sample))
	var beam: Node2D = sc.room_view.get_node("ArrivalBeam")
	var on := 0
	for t in range(1, Data.ARRIVAL_END_TICK):
		_tick(sc, 1)
		on += int(beam.visible)
		if beam.visible and t < Data.ARRIVAL_BEAM_TICK:
			return "el rayo sale antes de tiempo (tick %d)" % t
		if sc.player.visible != (t >= Data.ARRIVAL_APPEAR_TICK):
			return "jugador visible=%s en el tick %d" % [str(sc.player.visible), t]
	if on < 20 or on > 30:
		return "el rayo no parpadea un tick sí y otro no (%d ticks visible)" % on
	if shakes != [Data.ARRIVAL_SHAKE_TICKS] or sounds != [Data.ARRIVAL_SOUND]:
		return "temblor %s, sonidos %s" % [str(shakes), str(sounds)]
	_tick(sc, 2)
	if beam.visible or sc.room.arrival_tick != -1:
		return "la llegada no termina"
	if not sc.player.grounded or sc.player.input_source != inp:
		return "el jugador no recupera el control de pie"
	return ""


## A403: corriendo y saltando sin parar hacia un lado, el jugador nunca sale de
## la vista ni cae fuera del mapa.
class _EdgeInput:
	extends InputSource
	var right := false
	var tick := 0

	func poll() -> InputState:
		tick += 1
		var s := InputState.new()
		s.right = right
		s.left = not right
		s.jump_pressed = tick % 40 == 0
		s.jump_held = tick % 40 < 25
		return s


func test_no_se_sale_del_mapa_por_los_lados() -> Variant:
	for screen: Vector2i in [SCREEN_4_3, SCREEN_16_9, Vector2i(533, 240)]:
		for right: bool in [false, true]:
			var inp := _EdgeInput.new()
			inp.right = right
			var sc := _make_scene(1, [], screen, inp)
			var err := _check_edges(sc, screen.x, right)
			_free_scene(sc)
			if err != "":
				return err
	return true


func _check_edges(sc: Node2D, width: int, right: bool) -> String:
	var p: Player = sc.player
	for t in 500:
		_tick(sc, 1)
		var at := p.pixel_x() - (sc.level.camera as PixelCamera).cam_x
		if at < 0 or at > width or p.dead or p.fell_out:
			return "vista %d, %s: sale en x=%d, y=%d (tick %d)" % [width,
				"derecha" if right else "izquierda", p.pixel_x(), p.pixel_y(), t]
	return ""
