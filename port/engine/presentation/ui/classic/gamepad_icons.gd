class_name GamepadIcons
extends RefCounted
## Detección de marca de mando y rutas de iconos compartidas (A78 / A85).
##
## Usado por la pestaña CONTROLS de Opciones y por las ayudas de entrada en PC
## (UiInputHints) para elegir los iconos de Xbox, PlayStation o Nintendo según
## el mando conectado.

enum Brand { XBOX, PLAYSTATION, NINTENDO }

const MANDO_DIR := "res://assets/ui/tactil/mando/"
const ICON_SIZE := 20

## Sobrescrituras para pruebas (null = usar detección real).
static var joy_name_override: Variant = null
static var force_connected: Variant = null


static func reset_overrides() -> void:
	joy_name_override = null
	force_connected = null


static func has_connected_gamepad() -> bool:
	if typeof(force_connected) == TYPE_BOOL:
		return bool(force_connected)
	if typeof(joy_name_override) == TYPE_STRING and str(joy_name_override) != "":
		return true
	return not Input.get_connected_joypads().is_empty()


static func detect_brand(joy_name: String = "") -> Brand:
	var name_str := joy_name
	if name_str == "":
		if typeof(joy_name_override) == TYPE_STRING:
			name_str = str(joy_name_override)
		else:
			var pads := Input.get_connected_joypads()
			if not pads.is_empty():
				name_str = Input.get_joy_name(pads[0])
	var lower := name_str.to_lower()
	for kw in ["nintendo", "switch", "joy-con", "joycon", "pro controller", "wii", "gamecube", "snes", "nes"]:
		if lower.contains(kw):
			return Brand.NINTENDO
	for kw in ["playstation", "dualshock", "dualsense", "ps3", "ps4", "ps5", "sony", "sixaxis"]:
		if lower.contains(kw):
			return Brand.PLAYSTATION
	return Brand.XBOX


## Textura del icono; null si no hay ruta o el archivo no existe.
static func load_icon(path: String) -> Texture2D:
	if path == "" or not ResourceLoader.exists(path):
		return null
	return load(path) as Texture2D


## Ruta del icono del botón según posición física y marca del mando.
## En Nintendo, A/B y X/Y están invertidos respecto a Xbox (posición física).
static func icon_path_for_button(button_index: int, brand: Brand) -> String:
	match button_index:
		JOY_BUTTON_DPAD_UP:
			return MANDO_DIR + "cruceta_arriba.png"
		JOY_BUTTON_DPAD_DOWN:
			return MANDO_DIR + "cruceta_abajo.png"
		JOY_BUTTON_DPAD_LEFT:
			return MANDO_DIR + "cruceta_izquierda.png"
		JOY_BUTTON_DPAD_RIGHT:
			return MANDO_DIR + "cruceta_derecha.png"
		JOY_BUTTON_A:
			match brand:
				Brand.PLAYSTATION: return MANDO_DIR + "ps_cruz.png"
				Brand.NINTENDO: return MANDO_DIR + "nintendo_b.png"
				_: return MANDO_DIR + "xbox_a.png"
		JOY_BUTTON_B:
			match brand:
				Brand.PLAYSTATION: return MANDO_DIR + "ps_circulo.png"
				Brand.NINTENDO: return MANDO_DIR + "nintendo_a.png"
				_: return MANDO_DIR + "xbox_b.png"
		JOY_BUTTON_X:
			match brand:
				Brand.PLAYSTATION: return MANDO_DIR + "ps_cuadrado.png"
				Brand.NINTENDO: return MANDO_DIR + "nintendo_y.png"
				_: return MANDO_DIR + "xbox_x.png"
		JOY_BUTTON_Y:
			match brand:
				Brand.PLAYSTATION: return MANDO_DIR + "ps_triangulo.png"
				Brand.NINTENDO: return MANDO_DIR + "nintendo_x.png"
				_: return MANDO_DIR + "xbox_y.png"
		_:
			return ""
