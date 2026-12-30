extends RefCounted
## Pruebas de A570: PlayRecorder no anota impulsos normales (soltar Spin Dash o
## Peel Out, resorte horizontal, choque contra pared en el suelo) y sigue
## anotando los cambios de velocidad sin motivo.

const H := preload("res://engine/tests/helpers.gd")
const TEST_DIR := "user://registro_a570_prueba"
const SCENE_NAME := "a570_prueba"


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


func _motivo_header(path: String) -> String:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return ""
	var _cabecera := file.get_line()
	var meta := file.get_line().strip_edges().split(",")
	file.close()
	return meta[4] if meta.size() >= 5 else ""


func _fail(msg: String) -> bool:
	push_error(msg)
	return false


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
	p.spindash = false
	var moves := p.character as SonicMoves
	if moves != null:
		moves.peelout.cancel()
	p.last_input = InputState.make(false, false, false, false, false, false)


## Deja pasar el tick del suceso y los 60 ticks de espera de la escritura.
func _wait_write(lv: Level) -> void:
	for t in 61:
		lv.tick()


## Los tres casos ruidosos no deben crear archivo.
func _no_escribe(preparar: Callable) -> bool:
	_cleanup()
	var scene := _make_scene()
	var lv := scene.level
	var p := lv.players[0]
	_place_quiet(p)
	preparar.call(p, lv)
	_wait_write(lv)
	var exists := FileAccess.file_exists(_path())
	scene.free()
	_cleanup()
	if exists:
		return _fail("se creó registro con un caso normal")
	return true


## Los casos sin motivo must crear archivo con motivo "impulso".
func _si_escribe(preparar: Callable) -> bool:
	_cleanup()
	var scene := _make_scene()
	var lv := scene.level
	var p := lv.players[0]
	_place_quiet(p)
	preparar.call(p, lv)
	_wait_write(lv)
	if not FileAccess.file_exists(_path()):
		scene.free()
		_cleanup()
		return _fail("no se creó registro para un impulso sin motivo")
	var motivo := _motivo_header(_path())
	scene.free()
	_cleanup()
	if motivo != "impulso":
		return _fail("motivo inesperado: %s" % motivo)
	return true


func test_soltar_spindash_no_crea_registro() -> bool:
	return _no_escribe(func(p: Player, lv: Level) -> void:
		p.spindash = true
		lv.tick()
		p.spindash = false
		p.xsp = 2810
		lv.tick())


func test_soltar_peelout_no_crea_registro() -> bool:
	return _no_escribe(func(p: Player, lv: Level) -> void:
		var moves := p.character as SonicMoves
		if moves == null:
			return
		moves.peelout.active = true
		lv.tick()
		moves.peelout.cancel()
		p.xsp = 2810
		lv.tick())


func test_resorte_horizontal_no_crea_registro() -> bool:
	return _no_escribe(func(p: Player, lv: Level) -> void:
		p.xsp = -1979
		p.move_lock = 0
		lv.tick()
		p.xsp = 4096
		p.move_lock = 15
		lv.tick())


func test_choque_pared_suelo_no_crea_registro() -> bool:
	return _no_escribe(func(p: Player, lv: Level) -> void:
		p.xsp = 2832
		lv.tick()
		p.xsp = 0
		lv.tick())


func test_impulso_en_aire_crea_registro() -> bool:
	return _si_escribe(func(p: Player, lv: Level) -> void:
		p.grounded = false
		p.xsp = 300
		p.ysp = -200
		lv.tick()
		p.xsp = 0
		p.ysp = 4096
		lv.tick())


func test_soltar_carga_en_aire_crea_registro() -> bool:
	return _si_escribe(func(p: Player, lv: Level) -> void:
		p.spindash = true
		lv.tick()
		p.spindash = false
		var moves := p.character as SonicMoves
		if moves != null:
			moves.peelout.active = true
		lv.tick()
		if moves != null:
			moves.peelout.cancel()
		p.grounded = false
		p.xsp = 0
		p.ysp = 4096
		lv.tick())


func test_impulso_rodando_en_suelo_crea_registro() -> bool:
	return _si_escribe(func(p: Player, lv: Level) -> void:
		p.grounded = true
		p.rolling = true
		p.xsp = 1500
		p.ysp = 0
		p.gsp = 1500
		lv.tick()
		p.xsp = -3000
		p.ysp = 2000
		lv.tick())
