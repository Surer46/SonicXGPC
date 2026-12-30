extends RefCounted
## Pruebas de A561: registro de los últimos segundos de juego (PlayRecorder).

const H := preload("res://engine/tests/helpers.gd")
const REGISTRO_DIR := "user://registro"
const SCENE_NAME := "a561_prueba"

const F_TICK := PlayRecorder.F_TICK
const F_GSP := PlayRecorder.F_GSP
const F_GROUNDED := PlayRecorder.F_GROUNDED
const F_ROLLING := PlayRecorder.F_ROLLING

var _files_to_clean: Array[String] = []

func _cleanup() -> void:
	var dir := DirAccess.open(REGISTRO_DIR)
	if dir == null:
		return
	for f in dir.get_files():
		if f.begins_with(SCENE_NAME + "_") and f.ends_with(".csv"):
			DirAccess.remove_absolute(REGISTRO_DIR.path_join(f))

func _new_player() -> Player:
	var p: Player = H.PLAYER_SCENE.instantiate()
	p.x_sub = 0
	p.y_sub = 0
	p.gsp = 0
	p.xsp = 0
	p.ysp = 0
	p.ground_angle = 0
	p.collision_layer_index = 0
	p.grounded = true
	p.rolling = false
	p.jumping = false
	p.hurt = false
	p.dead = false
	p.move_lock = 0
	# input queda por defecto (sin teclas presionadas).
	return p

func _make_recorder() -> PlayRecorder:
	var r := PlayRecorder.new()
	r.begin(SCENE_NAME, Vector2i(427, 240), 1)
	return r

func _path(number: int = 0) -> String:
	return REGISTRO_DIR.path_join(SCENE_NAME + "_" + str(number) + ".csv")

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

## Dejar de rodar en el suelo con |gsp| > 256 crea un archivo con como máximo
## 600 filas y los valores del jugador en el tick del suceso.
func test_deja_de_rodar_en_suelo_crea_registro() -> bool:
	_cleanup()
	var r := _make_recorder()
	var p := _new_player()
	p.grounded = true
	p.rolling = true
	p.gsp = 1024
	p.jumping = false
	p.hurt = false
	p.dead = false
	r.tick([p], 1)  # tick 1: rodando
	p.rolling = false  # tick 2: deja de rodar en suelo con gsp 1024 -> dispara
	for t in range(2, 63):
		r.tick([p], t)  # escritura programada para el tick 62
	var path := _path()
	if not FileAccess.file_exists(path):
		return _fail("no se creó el archivo de registro")
	var lines := _data_lines(path)
	if lines.size() < 2:
		return _fail("el archivo no tiene cabecera ni filas: %d" % lines.size())
	if lines.size() - 1 > 600:
		return _fail("más de 600 filas de datos: %d" % (lines.size() - 1))
	if not lines[0].begins_with("escena,"):
		return _fail("cabecera inesperada: %s" % lines[0])
	var found := false
	for i in range(1, lines.size()):
		var v := lines[i].split(",")
		if v.size() == 14 and int(v[F_TICK]) == 2:
			found = true
			if int(v[F_GSP]) != 1024:
				return _fail("gsp del suceso no es 1024: %s" % v[F_GSP])
			if int(v[F_ROLLING]) != 0:
				return _fail("rolling del suceso no es 0: %s" % v[F_ROLLING])
			if int(v[F_GROUNDED]) != 1:
				return _fail("grounded del suceso no es 1: %s" % v[F_GROUNDED])
			break
	if not found:
		return _fail("no se encontró la fila del suceso (tick 2)")
	return true

## Dejar de rodar saltando no dispara el registro.
func test_deja_de_rodar_saltando_no_crea_registro() -> bool:
	_cleanup()
	var r := _make_recorder()
	var p := _new_player()
	p.grounded = true
	p.rolling = true
	p.gsp = 1024
	r.tick([p], 1)
	p.rolling = false
	p.jumping = true
	p.grounded = false
	for t in range(2, 63):
		r.tick([p], t)
	return not FileAccess.file_exists(_path())

## Dejar de rodar con daño no dispara el registro.
func test_deja_de_rodar_con_dano_no_crea_registro() -> bool:
	_cleanup()
	var r := _make_recorder()
	var p := _new_player()
	p.grounded = true
	p.rolling = true
	p.gsp = 1024
	r.tick([p], 1)
	p.rolling = false
	p.hurt = true
	for t in range(2, 63):
		r.tick([p], t)
	return not FileAccess.file_exists(_path())

## Dejar de rodar a gsp bajo no dispara el registro.
func test_deja_de_rodar_a_gsp_bajo_no_crea_registro() -> bool:
	_cleanup()
	var r := _make_recorder()
	var p := _new_player()
	p.grounded = true
	p.rolling = true
	p.gsp = 100
	r.tick([p], 1)
	p.rolling = false
	for t in range(2, 63):
		r.tick([p], t)
	return not FileAccess.file_exists(_path())

## En compilación publicada (force_debug_build = false) LevelSession no monta
## el grabador.
func test_no_monta_en_publicacion() -> bool:
	var prev: Variant = GameProgress.force_debug_build
	GameProgress.force_debug_build = false
	var scene := Node.new()
	var level := Level.new()
	level.name = "level"
	scene.add_child(level)
	LevelSession.attach(scene)
	var montado := false
	for child in scene.get_children():
		if child is PlayRecorder:
			montado = true
	scene.free()
	GameProgress.force_debug_build = prev
	return not montado

## En compilación de depuración (force_debug_build = true) LevelSession monta
## el grabador.
func test_monta_en_depuracion() -> bool:
	var prev: Variant = GameProgress.force_debug_build
	GameProgress.force_debug_build = true
	var scene := Node.new()
	var level := Level.new()
	level.name = "level"
	scene.add_child(level)
	LevelSession.attach(scene)
	var montado := false
	for child in scene.get_children():
		if child is PlayRecorder:
			montado = true
	scene.free()
	GameProgress.force_debug_build = prev
	return montado
