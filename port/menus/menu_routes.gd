class_name MenuRoutes
extends RefCounted
## Rutas de transición y textos propios de los menús (A76).
##
## Único lugar de port/menus que nombra la escena del primer nivel, el destino
## de START GAME, la escena de opciones y los textos de inicio para PC y móvil.

const TITLE_SCENE := "res://menus/title/title_screen.tscn"
const FIRST_LEVEL_SCENE := "res://levels/final_fall/final_fall_1.tscn"
## Destino de START GAME: cambiará a Data Select cuando exista, sin tocar la pantalla de título.
const START_GAME_SCENE := FIRST_LEVEL_SCENE
const OPTIONS_SCENE := "res://menus/options/options_screen.tscn"

const TITLE_PROMPT_PC := "PRESS ANY BUTTON"
const TITLE_PROMPT_MOBILE := "TOUCH TO START"

## Estado de retorno al título: cuando se vuelve desde opciones, el título
## abre directamente con el menú desplegado.
static var title_open_in_menu: bool = false
static var title_selected_row_id: String = ""


static func request_title_menu(row_id: String = "") -> void:
	title_open_in_menu = true
	title_selected_row_id = row_id


static func consume_title_menu_request() -> Dictionary:
	var out := {
		"open_in_menu": title_open_in_menu,
		"row_id": title_selected_row_id,
	}
	title_open_in_menu = false
	title_selected_row_id = ""
	return out


static func is_mobile_platform() -> bool:
	return OS.has_feature("mobile")


static func title_prompt(is_mobile: bool) -> String:
	return TITLE_PROMPT_MOBILE if is_mobile else TITLE_PROMPT_PC
