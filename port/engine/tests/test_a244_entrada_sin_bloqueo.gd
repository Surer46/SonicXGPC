extends RefCounted
## Pruebas de A244: entrar a un nivel no congela la pantalla (LevelGate,
## ScenePreloader y el montaje repartido de The Doomsday).

const FF1 := "res://levels/final_fall/act_1/final_fall_1.tscn"
const FF2 := "res://levels/final_fall/act_2/final_fall_2.tscn"
const DOOMSDAY := "res://levels/the_doomsday/flight/the_doomsday.tscn"
const SCRIPT_A := "res://menus/menu_routes.gd"
const SCRIPT_B := "res://menus/act_catalog.gd"
const SCRIPT_C := "res://menus/character_catalog.gd"
const MAX_ADVANCES := 20000

## Quien cambia a un nivel o cinemática: todos pasan por LevelGate.
const ENTRANCES := [
	"res://menus/act_select/act_select_screen.gd",
	"res://menus/data_select/data_select_screen.gd",
	"res://menus/main_menu/main_menu_screen.gd",
	"res://levels/shared/level_session.gd",
	"res://levels/shared/level_pause.gd",
	"res://levels/the_doomsday/flight/the_doomsday.gd",
	"res://levels/shared/cutscene_scene.gd",
]

## Las tres cinemáticas delegan el cambio de escena a CutsceneScene.
const CUTSCENE_SCRIPTS := [
	"res://levels/the_doomsday/death_egg_fall/death_egg_fall.gd",
	"res://levels/angel_island_destruction/angel_island_destruction.gd",
	"res://levels/knuckles_cutscene/knuckles_cutscene.gd",
]


static func _clean() -> void:
	LevelGate.reset()
	var i := 0
	while ScenePreloader.is_started() and not ScenePreloader.is_finished() and i < MAX_ADVANCES:
		ScenePreloader.advance()
		OS.delay_msec(1)
		i += 1
	ScenePreloader.reset()


static func _finish_job() -> bool:
	var i := 0
	while not LevelGate.job().is_done() and i < MAX_ADVANCES:
		LevelGate.job().advance()
		OS.delay_msec(1)
		i += 1
	return LevelGate.job().step == LevelGate.Step.READY


func test_a244_nadie_entra_a_un_nivel_bloqueando() -> Variant:
	for path: String in ENTRANCES:
		var source := FileAccess.get_file_as_string(path)
		if not source.contains("LevelGate.go("):
			return "%s no entra por LevelGate" % path
		# Las vueltas a un menú pueden cambiar directo.
		for line in source.split("\n"):
			if line.contains("change_scene_to_file(") and not line.contains("main_menu_scene_path"):
				return "%s cambia de escena sin LevelGate: %s" % [path, line.strip_edges()]
	for path: String in CUTSCENE_SCRIPTS:
		var source := FileAccess.get_file_as_string(path)
		if source == "":
			return "%s no existe o está vacío" % path
		if source.contains("change_scene_to_file"):
			return "%s llama a change_scene_to_file por su cuenta" % path
		if source.contains("LevelGate.go"):
			return "%s llama a LevelGate.go por su cuenta" % path
	return true


func test_a244_la_puerta_espera_sin_cambiar_de_escena() -> Variant:
	_clean()
	var tree := Engine.get_main_loop() as SceneTree
	var before := tree.current_scene
	LevelGate.go(tree, FF1)
	var gates: Array[Node] = []
	for child in tree.root.get_children():
		if child is LevelGate:
			gates.append(child)
	var msg := ""
	if gates.size() != 1:
		msg = "go() no dejó una puerta esperando (%d)" % gates.size()
	elif LevelGate.job().is_done():
		msg = "la escena estaba lista al instante: se cargó bloqueando"
	elif tree.current_scene != before:
		msg = "cambió de escena sin tener nada listo"
	for gate in gates:
		gate.free()
	_clean()
	return true if msg == "" else msg


func test_a244_prepara_escena_datos_e_imagenes() -> Variant:
	_clean()
	LevelZoneCache.enter("")
	LevelGate.prepare(FF2)
	var msg := ""
	if not _finish_job():
		msg = "la preparación no terminó (fase %d)" % LevelGate.job().step
	elif LevelGate.job().scene == null:
		msg = "sin escena"
	elif not LevelDataCache.has_collision_map("res://assets/final_fall/collision/act2.json"):
		msg = "sin mapa de colisión en caché"
	elif not LevelDataCache.has_json("res://assets/final_fall/layout/act2.json"):
		msg = "sin layout en caché"
	_clean()
	return true if msg == "" else msg


func test_a244_precarga_todos_los_niveles() -> Variant:
	var paths := ScenePreloader.default_paths()
	for path in [FF1, FF2, DOOMSDAY,
			"res://levels/angel_island_destruction/angel_island_destruction.tscn",
			MenuRoutes.FLIGHT_CUTSCENE_SCENE]:
		if not paths.has(path):
			return "default_paths sin %s" % path
	return true


func test_a244_prioridad() -> Variant:
	_clean()
	var msg := ""
	ScenePreloader.start([SCRIPT_A, SCRIPT_B, SCRIPT_C], true)
	ScenePreloader.prioritize(SCRIPT_C)
	var expected: Array[String] = [SCRIPT_A, SCRIPT_C, SCRIPT_B]
	if ScenePreloader.requested_paths() != expected:
		msg = "la elegida no pasó delante: %s" % str(ScenePreloader.requested_paths())
	_clean()
	if msg == "":
		# require() antes de start(): start() completa la cola después.
		ScenePreloader.require(SCRIPT_C)
		if not ScenePreloader.start([SCRIPT_A, SCRIPT_C], true):
			msg = "start() tras require() no añadió nada"
		var both: Array[String] = [SCRIPT_C, SCRIPT_A]
		if msg == "" and ScenePreloader.requested_paths() != both:
			msg = "cola tras require(): %s" % str(ScenePreloader.requested_paths())
	_clean()
	return true if msg == "" else msg


func test_a244_doomsday_reparte_el_montaje() -> Variant:
	var sc: Node2D = (load(DOOMSDAY) as PackedScene).instantiate()
	var tree := Engine.get_main_loop() as SceneTree
	tree.root.add_child(sc)
	if not sc.is_node_ready():
		sc._ready()
	var msg := ""
	if sc.level == null or sc.act_card == null:
		msg = "sin simulación o tarjeta en el primer fotograma"
	elif sc.is_staged_setup_complete() or sc.backdrop != null:
		msg = "_ready montó el dibujo de una vez"
	var ticks_before: int = sc.level.ticked.get_connections().size() if msg == "" else 0
	var steps := 0
	while msg == "" and not sc.is_staged_setup_complete() and steps < 20:
		sc.step_staged_setup()
		steps += 1
	if msg == "" and (steps < 2 or sc.backdrop == null or sc.player_view == null \
			or sc.hud == null or sc.touch_controls == null):
		msg = "montaje repartido incompleto tras %d pasos" % steps
	if msg == "" and sc.level.ticked.get_connections().size() <= ticks_before:
		msg = "el dibujo no quedó enganchado a los ticks"
	tree.root.remove_child(sc)
	sc.free()
	return true if msg == "" else msg
