extends RefCounted
## Pruebas de A561: registro de los últimos segundos de juego (PlayRecorder).

const H := preload("res://engine/tests/helpers.gd")
const TEST_DIR := "user://registro_a561_prueba"
const SCENE_NAME := "a561_prueba"

const F_TICK := PlayRecorder.F_TICK
const F_X_SUB := PlayRecorder.F_X_SUB
const F_Y_SUB := PlayRecorder.F_Y_SUB
const F_GSP := PlayRecorder.F_GSP
const F_XSP := PlayRecorder.F_XSP
const F_YSP := PlayRecorder.F_YSP
const F_GROUND_ANGLE := PlayRecorder.F_GROUND_ANGLE
const F_COLLISION_LAYER := PlayRecorder.F_COLLISION_LAYER
const F_GROUNDED := PlayRecorder.F_GROUNDED
const F_ROLLING := PlayRecorder.F_ROLLING
const F_JUMPING := PlayRecorder.F_JUMPING
const F_HURT := PlayRecorder.F_HURT
const F_MOVE_LOCK := PlayRecorder.F_MOVE_LOCK
const F_INPUT := PlayRecorder.F_INPUT


## Escena mínima con un Level de suelo plano que solo avanza su contador y
## emite ticked, para fijar el estado del jugador sin que la física lo cambie.
class TestScene:
	extends Node
	var level: Level = null


class StepLevel:
	extends Level

	func tick() -> void:
		tick_count = tick_count + 1
		ticked.emit()


func _cleanup() -> void:
	var dir := DirAccess.open(TEST_DIR)
	if dir == null:
		return
	for f in dir.get_files():
		DirAccess.remove_absolute(TEST_DIR.path_join(f))
	dir = null
	DirAccess.remove_absolute(TEST_DIR)


func _path(number: int = 0) -> String:
	return TEST_DIR.path_join(SCENE_NAME + "_" + str(number) + ".csv")


func _data_lines(path: String) -> Array[String]:
	var lines: Array[String] = []
	var file := FileAccess.open(path, FileAccess.READ)
	while not file.eof_reached():
		lines.push_back(file.get_line().strip_edges())
	file.close()
	return lines


func _fail(msg: String) -> bool:
	push_error(msg)
	return false


## Escena pequeña con un Level de suelo plano y el grabador montado por
## DebugLevelReturn en compilación de depuración.
func _make_scene() -> TestScene:
	var prev: Variant = GameProgress.force_debug_build
	GameProgress.force_debug_build = true
	var scene := TestScene.new()
	scene.name = SCENE_NAME
	var lv := StepLevel.new()
	scene.level = lv
	scene.add_child(lv)
	lv.load_map(H.flat_floor_map())
	lv.add_player(ReplayInput.new(), 64, 140)
	DebugLevelReturn.mount_recorder_for_scene(scene)
	var rec := scene.get_node_or_null(PlayRecorder.NODE_NAME) as PlayRecorder
	if rec != null:
		rec.registro_dir = TEST_DIR
		rec.file_counter = 0
	GameProgress.force_debug_build = prev
	return scene


func _place_rolling(p: Player) -> void:
	p.x_sub = 4096
	p.y_sub = 6000
	p.xsp = 7
	p.ysp = -3
	p.gsp = 1024
	p.ground_angle = 45
	p.collision_layer_index = 0
	p.grounded = true
	p.rolling = true
	p.jumping = false
	p.hurt = false
	p.dead = false
	p.move_lock = 0
	p.last_input = InputState.make(true, false, false, false, false, true)


func _stop_rolling(p: Player) -> void:
	p.rolling = false
	p.last_input = InputState.make(false, false, false, false, false, false)


## Dejar de rodar en el suelo con |gsp| > 256 crea, 60 ticks después, un archivo
## con como máximo 600 filas y los valores del jugador en el tick del suceso.
func test_deja_de_rodar_en_suelo_crea_registro() -> bool:
	_cleanup()
	var scene := _make_scene()
	var lv := scene.level
	var p := lv.players[0]
	var rec := scene.get_node_or_null(PlayRecorder.NODE_NAME) as PlayRecorder
	if rec == null:
		scene.free()
		return _fail("DebugLevelReturn no montó PlayRecorder en depuración")
	_place_rolling(p)
	lv.tick()  # tick 1: rodando
	_stop_rolling(p)
	p.gsp = 1024
	lv.tick()  # tick 2: deja de rodar -> suceso
	for t in range(3, 63):
		lv.tick()
	if not FileAccess.file_exists(_path()):
		# tick 2 + 60 = 62; tras el tick 62 debe existir.
		scene.free()
		return _fail("no se creó el archivo de registro al cumplirse 60 ticks")
	var lines := _data_lines(_path())
	scene.free()
	if lines.size() < 3:
		_cleanup()
		return _fail("el archivo no tiene cabecera y filas: %d" % lines.size())
	if lines[0] != "escena,personaje,tamaño_de_vista,versión,motivo":
		_cleanup()
		return _fail("cabecera inesperada: %s" % lines[0])
	var meta := lines[1].split(",")
	if meta.size() < 5 or meta[4] != "rodar":
		_cleanup()
		return _fail("motivo inesperado para rodar: %s" % lines[1])
	var data_count := lines.size() - 2
	if data_count > 600:
		_cleanup()
		return _fail("más de 600 filas de datos: %d" % data_count)
	var found := false
	for i in range(2, lines.size()):
		var v := lines[i].split(",")
		if v.size() == 14 and int(v[F_TICK]) == 2:
			found = true
			var got := [int(v[F_GSP]), int(v[F_ROLLING]), int(v[F_GROUNDED]),
				int(v[F_X_SUB]), int(v[F_Y_SUB]), int(v[F_XSP]), int(v[F_YSP]),
				int(v[F_GROUND_ANGLE]), int(v[F_COLLISION_LAYER]),
				int(v[F_JUMPING]), int(v[F_HURT]), int(v[F_MOVE_LOCK]), int(v[F_INPUT])]
			var want := [1024, 0, 1, 4096, 6000, 7, -3, 45, 0, 0, 0, 0, 0]
			if got != want:
				_cleanup()
				return _fail("valores del suceso: got=%s want=%s" % [str(got), str(want)])
			break
	if not found:
		_cleanup()
		return _fail("no se encontró la fila del suceso (tick 2)")
	_cleanup()
	return true


## Dejar de rodar saltando no dispara el registro.
func test_deja_de_rodar_saltando_no_crea_registro() -> bool:
	_cleanup()
	var scene := _make_scene()
	var lv := scene.level
	var p := lv.players[0]
	_place_rolling(p)
	lv.tick()
	_stop_rolling(p)
	p.gsp = 1024
	p.jumping = true
	p.grounded = false
	for t in 62:
		lv.tick()
	var exists := FileAccess.file_exists(_path())
	scene.free()
	_cleanup()
	return not exists


## Dejar de rodar con daño no dispara el registro.
func test_deja_de_rodar_con_dano_no_crea_registro() -> bool:
	_cleanup()
	var scene := _make_scene()
	var lv := scene.level
	var p := lv.players[0]
	_place_rolling(p)
	lv.tick()
	_stop_rolling(p)
	p.gsp = 1024
	p.hurt = true
	for t in 62:
		lv.tick()
	var exists := FileAccess.file_exists(_path())
	scene.free()
	_cleanup()
	return not exists


## Dejar de rodar a gsp bajo no dispara el registro.
func test_deja_de_rodar_a_gsp_bajo_no_crea_registro() -> bool:
	_cleanup()
	var scene := _make_scene()
	var lv := scene.level
	var p := lv.players[0]
	_place_rolling(p)
	lv.tick()
	_stop_rolling(p)
	p.gsp = 100
	for t in 62:
		lv.tick()
	var exists := FileAccess.file_exists(_path())
	scene.free()
	_cleanup()
	return not exists


func _place_quiet(p: Player) -> void:
	p.x_sub = 4096
	p.y_sub = 6000
	p.xsp = 0
	p.ysp = 0
	p.gsp = 0
	p.ground_angle = 0
	p.collision_layer_index = 0
	p.grounded = true
	p.rolling = false
	p.jumping = false
	p.hurt = false
	p.dead = false
	p.spring_launched = false
	p.move_lock = 0
	p.last_input = InputState.make(false, false, false, false, false, false)


func _motivo_header(path: String) -> String:
	var lines := _data_lines(path)
	if lines.size() < 2:
		return ""
	var meta := lines[1].split(",")
	return meta[4] if meta.size() >= 5 else ""


## Un cambio de 0x500 en (xsp, ysp) sin motivo escribe un archivo con motivo
## "impulso".
func test_impulso_sin_motivo_crea_registro() -> bool:
	_cleanup()
	var scene := _make_scene()
	var lv := scene.level
	var p := lv.players[0]
	_place_quiet(p)
	lv.tick()  # tick 1: velocidad anterior
	p.ysp = 0x500
	lv.tick()  # tick 2: impulso
	for t in range(3, 63):
		lv.tick()
	if not FileAccess.file_exists(_path()):
		scene.free()
		_cleanup()
		return _fail("un impulso de 0x500 sin motivo no creó registro")
	var motivo := _motivo_header(_path())
	scene.free()
	_cleanup()
	if motivo != "impulso":
		return _fail("motivo inesperado para impulso: %s" % motivo)
	return true


func _impulso_con_estado(estado: String) -> bool:
	_cleanup()
	var scene := _make_scene()
	var lv := scene.level
	var p := lv.players[0]
	_place_quiet(p)
	if estado == "aterrizar":
		p.grounded = false
	lv.tick()  # tick 1: anterior
	if estado == "jumping":
		p.jumping = true
	elif estado == "hurt":
		p.hurt = true
	elif estado == "spring":
		p.spring_launched = true
	elif estado == "aterrizar":
		p.grounded = true
	p.ysp = 0x500
	lv.tick()  # tick 2: cambio (no debe contar)
	if estado == "jumping":
		p.jumping = false
	elif estado == "hurt":
		p.hurt = false
	elif estado == "spring":
		p.spring_launched = false
	for t in 62:
		lv.tick()
	var exists := FileAccess.file_exists(_path())
	scene.free()
	_cleanup()
	if exists:
		push_error("el impulso con %s creó registro y no debía" % estado)
		return false
	return true


func test_impulso_saltando_no_crea_registro() -> bool:
	return _impulso_con_estado("jumping")


func test_impulso_con_dano_no_crea_registro() -> bool:
	return _impulso_con_estado("hurt")


func test_impulso_con_resorte_no_crea_registro() -> bool:
	return _impulso_con_estado("spring")


func test_aterrizaje_no_crea_registro() -> bool:
	return _impulso_con_estado("aterrizar")


## En compilación publicada (force_debug_build = false) DebugLevelReturn no
## monta el grabador.
func test_no_monta_en_publicacion() -> bool:
	_cleanup()
	var prev: Variant = GameProgress.force_debug_build
	GameProgress.force_debug_build = false
	var scene := TestScene.new()
	scene.name = SCENE_NAME
	var lv := StepLevel.new()
	scene.level = lv
	scene.add_child(lv)
	lv.load_map(H.flat_floor_map())
	lv.add_player(ReplayInput.new(), 64, 140)
	var rec := DebugLevelReturn.mount_recorder_for_scene(scene)
	var montado := rec != null or scene.get_node_or_null(PlayRecorder.NODE_NAME) != null
	scene.free()
	GameProgress.force_debug_build = prev
	_cleanup()
	return not montado


## En compilación de depuración (force_debug_build = true) DebugLevelReturn
## monta el grabador enganchado al ticked del nivel.
func test_monta_en_depuracion() -> bool:
	_cleanup()
	var prev: Variant = GameProgress.force_debug_build
	GameProgress.force_debug_build = true
	var scene := TestScene.new()
	scene.name = SCENE_NAME
	var lv := StepLevel.new()
	scene.level = lv
	scene.add_child(lv)
	lv.load_map(H.flat_floor_map())
	lv.add_player(ReplayInput.new(), 64, 140)
	var rec := DebugLevelReturn.mount_recorder_for_scene(scene)
	var ok := rec != null and scene.get_node_or_null(PlayRecorder.NODE_NAME) is PlayRecorder
	if ok and rec != null:
		ok = lv.ticked.is_connected(rec._on_level_ticked)
	scene.free()
	GameProgress.force_debug_build = prev
	_cleanup()
	return ok
