class_name MenuRoutes
extends RefCounted
## Rutas de transición y textos propios de los menús (A76 / A85).
##
## Único lugar de port/menus que nombra el menú principal, las rutas de menús
## y los textos de inicio para PC y móvil. El primer nivel y START GAME salen
## del catálogo único en ActCatalog.

## Solo al abrir el juego (run/main_scene); los menús vuelven a TITLE_SCENE.
const INTRO_SCENE := "res://menus/intro/intro_screen.tscn"
const TITLE_SCENE :="res://menus/title/title_screen.tscn"
const MAIN_MENU_SCENE := "res://menus/main_menu/main_menu_screen.tscn"
const DATA_SELECT_SCENE := "res://menus/data_select/data_select_screen.tscn"
const TIME_ATTACK_SCENE := ""
const ACT_SELECT_SCENE := "res://menus/act_select/act_select_screen.tscn"
const SOUND_TEST_SCENE := "res://menus/sound_test/sound_test_screen.tscn"
const OPTIONS_SCENE := "res://menus/options/options_screen.tscn"
## Cinemática tras el vuelo (no es un acto: la encadena su propia escena).
const FLIGHT_CUTSCENE_SCENE := "res://levels/the_doomsday/death_egg_fall/death_egg_fall.tscn"
## Segunda cinemática de comienzo (no es un acto: la encadena su propia escena).
const KNUCKLES_CUTSCENE_SCENE := "res://levels/knuckles_cutscene/knuckles_cutscene.tscn"

const TITLE_PROMPT_PC := "PRESS ANY BUTTON"
const TITLE_PROMPT_MOBILE := "TOUCH TO START"

## Estado de retorno al menú principal: cuando se vuelve desde opciones, el
## menú principal abre seleccionado en esa fila.
static var main_menu_selected_row_id: String = ""

## Personaje elegido en sesión (se recuerda mientras el juego esté abierto y se
## entrega al abrir un acto).
static var selected_character_id: String = CharacterCatalog.ID_SONIC
static var launched_act_scene: String = ""
static var launched_character_id: String = ""
## true si el último acto se abrió desde una partida o desde NO SAVE (Data
## Select o CONTINUE), no desde Act Select.
static var launched_from_save: bool = false
## Pantalla de menú desde la que se entró al nivel ("" si se abrió directo).
static var launched_origin_scene: String = ""
## Destino guardado por LevelSession antes de lanzar una cinemática.
static var cutscene_return_scene: String = ""


static func first_level_scene() -> String:
	return ActCatalog.first_act_scene()


## Escenas de juego que existen: actos en orden de juego y sus cinemáticas
## (A244, las precarga ScenePreloader).
static func level_scenes() -> Array[String]:
	var out: Array[String] = []
	for scene in ActCatalog.all_act_scenes():
		out.append(scene)
		var cutscene := ActCatalog.cutscene_after(scene)
		if cutscene != "" and ActCatalog.scene_exists(cutscene):
			out.append(cutscene)
	if ActCatalog.scene_exists(FLIGHT_CUTSCENE_SCENE):
		out.append(FLIGHT_CUTSCENE_SCENE)
	if ActCatalog.scene_exists(KNUCKLES_CUTSCENE_SCENE):
		out.append(KNUCKLES_CUTSCENE_SCENE)
	return out


static func request_main_menu_row(row_id: String = "") -> void:
	main_menu_selected_row_id = row_id


static func consume_main_menu_row() -> String:
	var out := main_menu_selected_row_id
	main_menu_selected_row_id = ""
	return out


static func selected_character() -> String:
	return selected_character_id


static func set_selected_character(character_id: String) -> void:
	if character_id != "":
		selected_character_id = character_id


## origin: menú que lanza el acto; "" = la escena actual, si es un menú.
## form: forma elegida al jugar sin partida (Act Select); una partida usa la suya.
static func register_act_launch(scene_path: String, character_id: String, origin := "", form: Variant = null) -> void:
	launched_act_scene = scene_path
	launched_origin_scene = origin if origin != "" else _current_menu_scene()
	launched_from_save = SaveStore.consume_session_start()
	UserSettings.active().doomsday_form = SaveStore.launch_form(launched_from_save) \
			if launched_from_save or form == null else form
	if character_id != "":
		selected_character_id = character_id
		launched_character_id = character_id
	else:
		launched_character_id = selected_character_id


static func reset_character_session() -> void:
	selected_character_id = CharacterCatalog.ID_SONIC
	launched_act_scene = ""
	launched_character_id = ""
	launched_from_save = false
	launched_origin_scene = ""
	cutscene_return_scene = ""


static func set_cutscene_return(scene_path: String) -> void:
	cutscene_return_scene = scene_path


static func consume_cutscene_return() -> String:
	var out := cutscene_return_scene if cutscene_return_scene != "" else MAIN_MENU_SCENE
	cutscene_return_scene = ""
	return out


## Destino de EXIT desde un nivel.
static func exit_scene() -> String:
	return launched_origin_scene if launched_origin_scene != "" else MAIN_MENU_SCENE


static func _current_menu_scene() -> String:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null or tree.current_scene == null:
		return ""
	var path := tree.current_scene.scene_file_path
	return path if path.begins_with("res://menus/") else ""


static func is_mobile_platform() -> bool:
	return OS.has_feature("mobile")


static func title_prompt(is_mobile: bool) -> String:
	return TITLE_PROMPT_MOBILE if is_mobile else TITLE_PROMPT_PC
