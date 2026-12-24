extends RefCounted
## A24 / A24b: pantalla 427 x 240 (16:9) por defecto y modo 4:3 (320 x 224).
## Los tamaños esperados van escritos aquí, no leídos de ScreenMode.
## Ninguna prueba lee la configuración del usuario: port/tests/runner.gd redirige
## ScreenMode.config_path para toda la suite. Las de aquí que escriben
## configuración usan además su propio archivo.

const SESSION := preload("res://engine/replay/replay_session.tscn")
const SCENE := preload("res://levels/final_fall/act_1/final_fall_1.tscn")
const LEVEL_SCENE := preload("res://engine/simulation/level/level.tscn")
const PARALLAX_SCRIPT := preload("res://engine/presentation/level/level_parallax.gd")
const C = preload("res://engine/physics_constants.gd")
const H := preload("res://engine/tests/helpers.gd")
const LAYOUT_1 := "res://assets/final_fall/layout/act1.json"
const LAYOUT_2 := "res://assets/final_fall/layout/act2.json"
const CONFIG := "user://test_a24_settings.cfg"
const REPLAY := "user://test_a24.sxr"
const WIDE := Vector2i(427, 240)
const NARROW := Vector2i(320, 224)
## Grabado con el código de A24 (vista de 427 x 224) y la entrada de
## ff1-ejemplo.sxr, antes de pasar la vista a 240 (A24b).
const OLD_WIDE_REPLAY := "res://engine/tests/a24b-427x224.sxr"
const OLD_WIDE := Vector2i(427, 224)
## Ancho y alto de Final Fall acto 1 en píxeles.
const MAP_WIDTH := 12000
const MAP_HEIGHT := 4000


## Aparta la configuración del usuario; devuelve la ruta que hay que restaurar.
static func _isolate() -> String:
	var previous := ScreenMode.config_path
	ScreenMode.config_path = CONFIG
	DirAccess.remove_absolute(CONFIG)
	return previous


static func _restore(previous: String) -> void:
	DirAccess.remove_absolute(CONFIG)
	ScreenMode.config_path = previous


static func _act(screen: Vector2i) -> Node2D:
	var sc: Node2D = SCENE.instantiate()
	sc.setup(screen, false, ReplayInput.new())
	return sc


static func _args(list: Array) -> PackedStringArray:
	return PackedStringArray(list)


## [pantalla de la sesión, pantalla de su cámara].
static func _session_screen(args: Array) -> Array:
	var s: Node = SESSION.instantiate()
	s.start(_args(args), false, ReplayInput.new())
	var got := [s.screen, s.level.camera.screen_size() if s.level != null else Vector2i.ZERO]
	s.free()
	return got


# A24b: el runner ya apartó la configuración del equipo y no hay archivo, así
# que sin argumentos el modo es 16:9 en cualquier PC.
func test_a_suite_aislada_del_usuario() -> Variant:
	var path := ScreenMode.config_path
	if path == "user://settings.cfg" or FileAccess.file_exists(path):
		return "la suite lee %s (existe: %s)" % [path, str(FileAccess.file_exists(path))]
	if ScreenMode.current() != ScreenMode.Aspect.ASPECT_16_9:
		return "modo %s" % str(ScreenMode.current())
	return true


# a) Sin configuración, 16:9 y 427 x 240; con --aspect 4:3, 320 x 224.
func test_a_modo_por_defecto_y_argumento() -> Variant:
	var previous := _isolate()
	var modes := [ScreenMode.current(), ScreenMode.current(_args(["--aspect", "4:3"])),
		ScreenMode.current(_args(["--aspect", "16:9"]))]
	var sc := _act(Vector2i.ZERO)
	var scene_size: Vector2i = sc.level.camera.screen_size()
	sc.free()
	var plain := _session_screen([])
	var narrow := _session_screen(["--aspect", "4:3"])
	# La configuración del usuario manda si no hay argumento.
	ScreenMode.save_config(ScreenMode.Aspect.ASPECT_4_3)
	var saved := [ScreenMode.current(), ScreenMode.current(_args(["--aspect", "16:9"]))]
	var configured := _act(Vector2i.ZERO)
	var configured_size: Vector2i = configured.level.camera.screen_size()
	configured.free()
	var bad: Node = SESSION.instantiate()
	var bad_ok: bool = bad.start(_args(["--aspect", "21:9"]), false)
	bad.free()
	_restore(previous)
	var wide := ScreenMode.Aspect.ASPECT_16_9
	var tall := ScreenMode.Aspect.ASPECT_4_3
	if modes != [wide, tall, wide] or saved != [tall, wide]:
		return "modos %s, con configuración 4:3 %s" % [str(modes), str(saved)]
	if scene_size != WIDE or configured_size != NARROW:
		return "escena del acto: %s sin configuración, %s con 4:3" % [str(scene_size), str(configured_size)]
	if plain != [WIDE, WIDE] or narrow != [NARROW, NARROW]:
		return "sesión: %s sin argumentos, %s con 4:3" % [str(plain), str(narrow)]
	if bad_ok:
		return "--aspect 21:9 no falló"
	return true


# a) project.godot arranca con el tamaño de 16:9 a escala x3 y apply() cambia
# la vista y la ventana.
func test_a_proyecto_y_ventana() -> Variant:
	var cfg := ConfigFile.new()
	cfg.load("res://project.godot")
	var got := []
	for key: String in ["viewport_width", "viewport_height", "window_width_override", "window_height_override"]:
		got.append(cfg.get_value("display", "window/size/" + key, 0))
	if got != [427, 240, 1281, 720]:
		return "project.godot: %s" % str(got)
	var window := Window.new()
	ScreenMode.apply(window, NARROW)
	var applied := [window.content_scale_size, window.size]
	window.free()
	if applied != [NARROW, Vector2i(960, 672)]:
		return "apply: %s" % str(applied)
	return true


## [cam_x con el jugador en el borde izquierdo, en el derecho, max_x] tras
## colocar la cámara y seguir al jugador unos ticks.
static func _camera_edges(screen: Vector2i) -> Array:
	var sc := _act(screen)
	var lv: Level = sc.level
	var p: Player = sc.player
	var out := []
	for x: int in [20, MAP_WIDTH - 20]:
		p.set_pixel_position(x, p.pixel_y())
		lv.camera.reset_to_target()
		var first := lv.camera.cam_x
		for i in 30:
			lv.camera.tick()
		out.append([first, lv.camera.cam_x])
	out.append(lv.camera.max_x)
	out.append(p.level_right)
	sc.free()
	return out


# b) La cámara se limita al mapa con los dos anchos; el límite derecho del
# jugador sigue siendo el ancho del mapa.
func test_b_camara_dentro_del_mapa() -> Variant:
	var previous := _isolate()
	var wide := _camera_edges(Vector2i.ZERO)
	var narrow := _camera_edges(NARROW)
	_restore(previous)
	if wide != [[0, 0], [11573, 11573], 11573, MAP_WIDTH]:
		return "16:9: %s" % str(wide)
	if narrow != [[0, 0], [11680, 11680], 11680, MAP_WIDTH]:
		return "4:3: %s" % str(narrow)
	return true


## [cam_y inicial, max_y, borde inferior del jugador, y del jugador - cam_y tras
## un reposo en el suelo].
static func _camera_vertical(screen: Vector2i) -> Array:
	var sc := _act(screen)
	var lv: Level = sc.level
	var p: Player = sc.player
	p.set_pixel_position(p.pixel_x(), 2000)
	lv.camera.reset_to_target()
	var out := [lv.camera.cam_y, lv.camera.max_y, p.level_bottom]
	# Suelo y quieto: ScrollVerti lleva al jugador al bias (h / 2 - 16).
	p.grounded = true
	lv.camera.cam_y -= 40
	for i in 30:
		lv.camera.tick()
	out.append(p.pixel_y() - lv.camera.cam_y)
	sc.free()
	return out


# b) A24b: centrado, límite y arrastre verticales salen del alto de la vista:
# bias 104 y max_y 3760 con 240; 96 y 3776 con 224. El borde inferior del
# jugador es el alto del mapa en los dos.
func test_b_camara_vertical() -> Variant:
	var previous := _isolate()
	var wide := _camera_vertical(Vector2i.ZERO)
	var narrow := _camera_vertical(NARROW)
	_restore(previous)
	if wide != [1896, MAP_HEIGHT - 240, MAP_HEIGHT, 104]:
		return "240: %s" % str(wide)
	if narrow != [1904, MAP_HEIGHT - 224, MAP_HEIGHT, 96]:
		return "224: %s" % str(narrow)
	return true


# c) El alcance de carga crece con la vista: 640 en 4:3 (S2) y 768 en 16:9. En
# cualquier posición de cámara, un objeto desde 128 px por detrás hasta 192 px
# por delante de la vista de 427 está cargado.
func test_c_alcance_de_carga() -> Variant:
	var got := [LevelObject.gone_range(320), LevelObject.gone_range(427)]
	if got != [640, 768]:
		return "alcance: %s" % str(got)
	for cam_x in range(1024, 1024 + 256):
		for x: int in [cam_x - 128, cam_x, cam_x + 427, cam_x + 427 + 192]:
			if LevelObject.out_of_range(x, cam_x, 427):
				return "cámara %d: x %d queda descargado" % [cam_x, x]
	return true


# c) En el acto 1, recorrido con la cámara de 16:9: nada dentro de la vista ni
# a menos de 192 px de ella queda sin cargar tras el tick.
func test_c_objetos_cargados_en_el_nivel() -> Variant:
	var previous := _isolate()
	var sc := _act(Vector2i.ZERO)
	_restore(previous)
	var lv: Level = sc.level
	var p: Player = sc.player
	var objects: Array = lv.spikes + lv.spiked_rams + lv.knux_rocks + lv.monitors + lv.platforms + lv.badniks
	var error := ""
	var far := 0
	for x in range(300, MAP_WIDTH - 300, 97):
		p.set_pixel_position(x, p.pixel_y())
		p.invulnerable_time = 600
		lv.camera.reset_to_target()
		lv.tick()
		var cam := lv.camera.cam_x
		for o: LevelObject in objects:
			if o.spawn_x < cam - 128 or o.spawn_x > cam + 427 + 192:
				continue
			if o.spawn_x > cam + 427:
				far += 1
			if not o.loaded and error == "":
				error = "cámara %d: %s en x %d sin cargar" % [cam, o.object_name, o.spawn_x]
	sc.free()
	if error != "":
		return error
	if objects.is_empty() or far == 0:
		return "sin objetos que comprobar (%d, %d por delante)" % [objects.size(), far]
	return true


static func _parallax_level(screen: Vector2i, cam_x: int) -> Level:
	var lv: Level = LEVEL_SCENE.instantiate()
	lv.screen_size_override = screen
	lv._ensure_camera()
	lv.camera.cam_x = cam_x
	lv.camera.cam_y = 1936
	return lv


# d) En 16:9 la columna dorada queda donde en el original (captura s052: cámara
# 835, columna en x = 320 de la pantalla); en los dos modos izq es la cámara.
func test_d_columna_y_borde_de_la_vista() -> Variant:
	var px: Node2D = PARALLAX_SCRIPT.new()
	px.build(LAYOUT_1, C.FRAME_FINAL_FALL_1)
	var lv := _parallax_level(WIDE, 835)
	px.step(lv)
	var screen_x := int(px.piece("Level_Parallax_Piece 4").sprite.position.x) + 512 - 835
	var lefts := [px.original_left(835, 427), px.original_left(835, 320)]
	px.free()
	lv.free()
	if absi(screen_x - 320) > 1 or lefts != [835, 835]:
		return "columna en x %d (320), izq %s" % [screen_x, str(lefts)]
	return true


## Visibilidad de [hp1.2, hp1. 7, hp1.4] del acto 2 con background 1 y luego 2.
static func _ff2_visibility(screen: Vector2i) -> Array:
	var px: Node2D = PARALLAX_SCRIPT.new()
	px.build(LAYOUT_2, C.FRAME_FINAL_FALL_2)
	var lv := _parallax_level(screen, 1000)
	var out := []
	for state: int in [H.FF_RULES.BG_STATE_FF2_OUTSIDE_2, H.FF_RULES.BG_STATE_FF2_OUTSIDE, H.FF_RULES.BG_STATE_FF2_INSIDE]:
		lv.triggers.background_state = state
		px.step(lv)
		out.append([px.piece("hp1.2").sprite.visible, px.piece("hp1. 7").sprite.visible,
			px.piece("hp1.4").sprite.visible])
	px.free()
	lv.free()
	return out


# d) F10: #2177 elige las piezas en 16:9 y #2176 en 4:3; #2178 no nombra
# "hp1. 7", que conserva lo anterior.
func test_d_piezas_segun_el_modo() -> Variant:
	var wide := _ff2_visibility(WIDE)
	var narrow := _ff2_visibility(NARROW)
	if wide != [[false, false, false], [false, true, true], [false, true, false]]:
		return "16:9: %s" % str(wide)
	if narrow != [[false, false, false], [true, false, true], [false, false, false]]:
		return "4:3: %s" % str(narrow)
	return true


## Desplazamientos de los paneles del recuento al acabar sus ventanas.
static func _panels(screen: Vector2i) -> Array:
	var lv := _parallax_level(screen, 0)
	var end := ActEnd.create(C.FRAME_FINAL_FALL_1)
	end.finished = 1
	for i in 230:
		end._step_bonus_tally(lv)
	var out: Array = end.panel_offsets.duplicate()
	lv.free()
	return out


# Paneles del recuento: 20 px por tick en 4:3 (acaban en 0); 23 y 17 en 16:9
# (-300 + 15 * 23 = 45 y 300 - 15 * 17 = 45).
func test_paneles_del_recuento() -> Variant:
	var got := [_panels(NARROW), _panels(WIDE)]
	if got != [[0, 0, 0, 0, 0], [45, 45, 45, 45, 45]]:
		return "paneles: %s" % str(got)
	return true


## Reproduce un archivo: [resultado, pantalla de la sesión, de la cámara].
static func _play(path: String, extra: Array = []) -> Array:
	var s: Node = SESSION.instantiate()
	if not s.start(_args(["--replay", path] + extra), false):
		var why: String = s.error_message
		s.free()
		return [why]
	for i in s.file.frames.size():
		if s.result == "":
			s.level.tick()
	var out := [s.result, s.screen, s.level.camera.screen_size()]
	s.free()
	return out


# e) El replay de ejemplo (grabado en 320 x 224) sigue dando REPLAY OK con el
# proyecto en 16:9 y con --aspect.
func test_e_replay_de_ejemplo() -> Variant:
	var previous := _isolate()
	var path := ProjectSettings.globalize_path("res://").path_join("../tests/replays/ff1-ejemplo.sxr")
	var got := [_play(path), _play(path, ["--aspect", "16:9"])]
	_restore(previous)
	var want := ["REPLAY OK", NARROW, NARROW]
	if got != [want, want]:
		return "ejemplo: %s" % str(got)
	return true


# e) A24b: un replay de 427 x 224 grabado antes del cambio de alto se reproduce
# con su pantalla, no con la del proyecto.
func test_e_replay_anterior_en_427_x_224() -> Variant:
	var previous := _isolate()
	var got := _play(OLD_WIDE_REPLAY)
	_restore(previous)
	if got != ["REPLAY OK", OLD_WIDE, OLD_WIDE]:
		return "reproducción: %s" % str(got)
	return true


# e) Un replay grabado en 16:9 se reproduce en 16:9 aunque la configuración
# esté en 4:3.
func test_e_replay_en_16_9() -> Variant:
	var previous := _isolate()
	var input := ReplayInput.new()
	input.add(InputState.make(), 60)
	input.add(InputState.make(false, true), 240)
	var rec: Node = SESSION.instantiate()
	rec.start(_args(["--grabar", REPLAY]), false, input)
	for i in 300:
		rec.level.tick()
	rec.save_recording()
	rec.free()
	var f := ReplayFile.new()
	var loaded := f.load(REPLAY)
	ScreenMode.save_config(ScreenMode.Aspect.ASPECT_4_3)
	var played := _play(REPLAY)
	DirAccess.remove_absolute(REPLAY)
	_restore(previous)
	if not loaded or f.screen != WIDE:
		return "grabación: %s %s" % [str(f.screen), f.error_message]
	if played != ["REPLAY OK", WIDE, WIDE]:
		return "reproducción con configuración 4:3: %s" % str(played)
	return true
