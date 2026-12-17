class_name MenuRoutes
extends RefCounted
## Rutas de transición y textos propios de los menús (A76 / A85).
##
## Único lugar de port/menus que nombra la escena del primer nivel, el menú
## principal, el destino de START GAME, ACT SELECT, la escena de opciones y
## los textos de inicio para PC y móvil.

const TITLE_SCENE := "res://menus/title/title_screen.tscn"
const MAIN_MENU_SCENE := "res://menus/main_menu/main_menu_screen.tscn"
const FIRST_LEVEL_SCENE := "res://levels/final_fall/final_fall_1.tscn"
## Destino de START GAME: cambiará a Data Select cuando exista, sin tocar el menú.
const START_GAME_SCENE := FIRST_LEVEL_SCENE
const TIME_ATTACK_SCENE := ""
const ACT_SELECT_SCENE := "res://menus/act_select/act_select_screen.tscn"
const OPTIONS_SCENE := "res://menus/options/options_screen.tscn"

const TITLE_PROMPT_PC := "PRESS ANY BUTTON"
const TITLE_PROMPT_MOBILE := "TOUCH TO START"

## Estado de retorno al menú principal: cuando se vuelve desde opciones, el
## menú principal abre seleccionado en esa fila.
static var main_menu_selected_row_id: String = ""


static func request_main_menu_row(row_id: String = "") -> void:
	main_menu_selected_row_id = row_id


static func consume_main_menu_row() -> String:
	var out := main_menu_selected_row_id
	main_menu_selected_row_id = ""
	return out


static func is_mobile_platform() -> bool:
	return OS.has_feature("mobile")


static func title_prompt(is_mobile: bool) -> String:
	return TITLE_PROMPT_MOBILE if is_mobile else TITLE_PROMPT_PC
