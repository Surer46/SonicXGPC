class_name TouchLayout
extends RefCounted
## Geometría, lista de datos y constantes visuales de los controles táctiles (A78).
##
## Arte exportado por A81 en res://assets/ui/tactil/ (palanca de Better Touch
## Controls y botones de Refined MTC).
## Posiciones de fábrica en 427x240 (esquina superior izquierda):
##   palanca (16, 160), salto (359, 176), super (322, 190), cambio (379, 140).
## En 320x224 quedan ancladas a los mismos bordes.

const TEXTURE_DIR := "res://assets/ui/tactil/"
const PAUSE_TEXTURE_PATH := TEXTURE_DIR + "pausa.png"
const VACIO_TEXTURE_PATH := TEXTURE_DIR + "vacio.png"
const VACIO_PRESSED_TEXTURE_PATH := TEXTURE_DIR + "vacio_pulsado.png"

const MENU_REPEAT_DELAY_TICKS := 20
const MENU_REPEAT_INTERVAL_TICKS := 6

const MENU_BUTTON_DEFS := [
	{
		"id": "ok",
		"layout_id": "jump",
		"label": "OK",
		"action": &"menu_accept",
		"texture": TEXTURE_DIR + "salto.png",
		"texture_pressed": TEXTURE_DIR + "salto_pulsado.png",
	},
	{
		"id": "back",
		"layout_id": "super",
		"label": "BACK",
		"action": &"menu_back",
		"texture": VACIO_TEXTURE_PATH,
		"texture_pressed": VACIO_PRESSED_TEXTURE_PATH,
	},
]

const STICK_ID := "stick"
const STICK_BASE_SIZE := Vector2i(64, 64)
const STICK_KNOB_SIZE := Vector2i(40, 40)
const STICK_MARGIN := Vector2i(16, 16)
const STICK_MAX_TRAVEL := 10.0
const STICK_DEADZONE := 6.0

const DEFAULT_BUTTON_SIZE := 100
const MIN_BUTTON_SIZE := 50
const MAX_BUTTON_SIZE := 150
const BUTTON_SIZE_STEP := 5

const DEFAULT_OPACITY := 85
const MIN_OPACITY := 0
const MAX_OPACITY := 100
const OPACITY_STEP := 5

const STICK_TEXTURES := {
	"base": TEXTURE_DIR + "palanca_base.png",
	"knob": TEXTURE_DIR + "palanca_perilla.png",
	"up": TEXTURE_DIR + "palanca_flecha_arriba.png",
	"down": TEXTURE_DIR + "palanca_flecha_abajo.png",
	"left": TEXTURE_DIR + "palanca_flecha_izquierda.png",
	"right": TEXTURE_DIR + "palanca_flecha_derecha.png",
}

## Lista de datos de los botones táctiles. Solo se muestran si su acción existe
## en InputMap (hoy solo "jump").
const BUTTON_DEFS := [
	{
		"id": "jump",
		"action": &"jump",
		"texture": TEXTURE_DIR + "salto.png",
		"texture_pressed": TEXTURE_DIR + "salto_pulsado.png",
		"size": Vector2i(48, 48),
		"anchor": "abajo_derecha",
		"margin": Vector2i(20, 16),
	},
	{
		"id": "super",
		"action": &"super_transform",
		"texture": TEXTURE_DIR + "super.png",
		"texture_pressed": TEXTURE_DIR + "super_pulsado.png",
		"size": Vector2i(32, 32),
		"anchor": "abajo_derecha",
		"margin": Vector2i(73, 18),
	},
	{
		"id": "cambio",
		"action": &"character_swap",
		"texture": TEXTURE_DIR + "cambio.png",
		"texture_pressed": TEXTURE_DIR + "cambio_pulsado.png",
		"size": Vector2i(32, 32),
		"anchor": "abajo_derecha",
		"margin": Vector2i(16, 68),
	},
	{
		"id": "pause",
		"action": &"pause",
		"texture": TEXTURE_DIR + "pausa.png",
		"texture_pressed": TEXTURE_DIR + "pausa.png",
		"size": Vector2i(14, 15),
		"anchor": "arriba_derecha",
		"margin": Vector2i(16, 16),
	},
]

const ALL_PIECE_IDS := ["stick", "jump", "super", "cambio", "pause"]


static func is_button_enabled(def: Dictionary) -> bool:
	var action: StringName = def.get("action", &"")
	return action != &"" and InputMap.has_action(action)


static func enabled_button_defs() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for def in BUTTON_DEFS:
		if is_button_enabled(def):
			out.append(def)
	return out


static func editable_piece_ids() -> Array[String]:
	var out: Array[String] = [STICK_ID]
	for def in enabled_button_defs():
		out.append(str(def["id"]))
	return out


static func button_def(piece_id: String) -> Dictionary:
	for def in BUTTON_DEFS:
		if str(def["id"]) == piece_id:
			return def
	return {}


static func scale_factor(size_percent: int) -> float:
	return float(clampi(size_percent, MIN_BUTTON_SIZE, MAX_BUTTON_SIZE)) / 100.0


static func base_rect_for(piece_id: String, view: Vector2i, size_percent: int = DEFAULT_BUTTON_SIZE) -> Rect2i:
	var s := scale_factor(size_percent)
	if piece_id == STICK_ID:
		var sz := Vector2i(roundi(float(STICK_BASE_SIZE.x) * s), roundi(float(STICK_BASE_SIZE.y) * s))
		var pos := Vector2i(STICK_MARGIN.x, view.y - STICK_MARGIN.y - sz.y)
		return Rect2i(pos, sz)

	var def := button_def(piece_id)
	if def.is_empty():
		return Rect2i()
	var base_sz: Vector2i = def["size"]
	var margin: Vector2i = def["margin"]
	var anchor := str(def["anchor"])
	var sz := Vector2i(roundi(float(base_sz.x) * s), roundi(float(base_sz.y) * s))
	var pos := Vector2i.ZERO
	match anchor:
		"abajo_derecha":
			pos = Vector2i(view.x - margin.x - sz.x, view.y - margin.y - sz.y)
		"arriba_derecha":
			pos = Vector2i(view.x - margin.x - sz.x, margin.y)
		"abajo_izquierda":
			pos = Vector2i(margin.x, view.y - margin.y - sz.y)
		_:
			pos = margin
	return Rect2i(pos, sz)


static func clamp_offset(base_rect: Rect2i, offset: Vector2i, bounds: Rect2i) -> Vector2i:
	if base_rect.size.x <= 0 or base_rect.size.y <= 0 or bounds.size.x <= 0 or bounds.size.y <= 0:
		return Vector2i.ZERO
	var max_x := maxi(bounds.position.x, bounds.end.x - base_rect.size.x)
	var max_y := maxi(bounds.position.y, bounds.end.y - base_rect.size.y)
	var target_x := clampi(base_rect.position.x + offset.x, bounds.position.x, max_x)
	var target_y := clampi(base_rect.position.y + offset.y, bounds.position.y, max_y)
	return Vector2i(target_x - base_rect.position.x, target_y - base_rect.position.y)
