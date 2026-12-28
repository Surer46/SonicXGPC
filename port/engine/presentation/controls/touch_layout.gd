class_name TouchLayout
extends RefCounted
## Geometría, lista de datos y constantes visuales de los controles táctiles (A78).
##
## Arte exportado por A81 en res://assets/ui/tactil/ (palanca de Better Touch
## Controls y botones de Refined MTC).
## Posiciones de fábrica en 427x240 (esquina superior izquierda):
##   palanca (16, 160), salto (345, 176), super (308, 203), cambio (361, 140),
##   pausa (355, 16).
## En 384x240 y 320x224 quedan ancladas a los mismos bordes, sin pisar ninguna
## otra pieza ni el HUD movil al 100 %.

enum StickMode { FREE, DIRECTIONAL }

const STICK_MODE_NAMES := {
	"free": StickMode.FREE,
	"directional": StickMode.DIRECTIONAL,
}
const DEFAULT_STICK_MODE := StickMode.FREE
const STICK_HYSTERESIS_DEG := 6.0

const TEXTURE_DIR := "res://assets/ui/tactil/"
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
## Radio interior del aro de la base (arte de A208). La perilla dibujada no se
## monta sobre él: STICK_MAX_TRAVEL + su radio (20) no lo supera.
const STICK_RING_INNER_RADIUS := 26.8
const STICK_MAX_TRAVEL := 6.5
const STICK_DEADZONE := 6.0
## La perilla dibujada recorre el 25 % de lo que le falta por fotograma a 60 Hz
## (ports móviles de Sonic 1 y 2) y se pega al destino bajo 0,25 px (A194).
const STICK_FOLLOW_PER_FRAME := 0.25
const STICK_SNAP_DISTANCE := 0.25

const DEFAULT_BUTTON_SIZE := 100
const MIN_BUTTON_SIZE := 50
const MAX_BUTTON_SIZE := 150
const BUTTON_SIZE_STEP := 5

const DEFAULT_PIECE_SIZE := 100
const MIN_PIECE_SIZE := 50
const MAX_PIECE_SIZE := 200
const PIECE_SIZE_STEP := 5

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

## Lista de datos de los botones táctiles. En el nivel solo se muestran si su
## acción existe en InputMap; en el editor aparecen todos.
const BUTTON_DEFS := [
	{
		"id": "jump",
		"action": &"jump",
		"texture": TEXTURE_DIR + "salto.png",
		"texture_pressed": TEXTURE_DIR + "salto_pulsado.png",
		"size": Vector2i(48, 48),
		"anchor": "abajo_derecha",
		"margin": Vector2i(34, 16),
	},
	{
		"id": "super",
		"action": &"super_transform",
		# En el nivel solo sale cuando el jugador puede transformarse.
		"needs_super": true,
		"texture": TEXTURE_DIR + "super.png",
		"texture_pressed": TEXTURE_DIR + "super_pulsado.png",
		"size": Vector2i(32, 32),
		"anchor": "abajo_derecha",
		"margin": Vector2i(87, 5),
	},
	{
		"id": "cambio",
		"action": &"character_swap",
		"texture": TEXTURE_DIR + "cambio.png",
		"texture_pressed": TEXTURE_DIR + "cambio_pulsado.png",
		# En el nivel solo sale cuando la ficha del jugador le da un uso, con el
		# icono de ese uso.
		"uses": {
			CharacterMoves.SwapUse.FLIGHT_CANCEL: [
				TEXTURE_DIR + "cambio_bola_tails.png",
				TEXTURE_DIR + "cambio_bola_tails_pulsado.png",
			],
		},
		"size": Vector2i(32, 32),
		"anchor": "abajo_derecha",
		"margin": Vector2i(34, 68),
	},
	{
		"id": "pause",
		"action": &"pause",
		"texture": TEXTURE_DIR + "pausa.png",
		"texture_pressed": TEXTURE_DIR + "pausa.png",
		"size": Vector2i(14, 15),
		"anchor": "arriba_derecha",
		"margin": Vector2i(58, 16),
	},
]

## Centrada en la pantalla, no en el área segura: la muesca ocupa un solo lado.
const ANCHOR_TOP_CENTER := "arriba_centro"

const ALL_PIECE_IDS := ["stick", "jump", "super", "cambio", "pause"]
## Piezas que no se mueven ni cambian de tamaño en el editor: siempre en su
## sitio de fábrica (solo las escala BUTTON SIZE).
const FIXED_PIECE_IDS := ["pause"]

## Piezas en alta definición (A208): mismo nombre de archivo que en TEXTURE_DIR.
## piezas.json da la medida lógica y el margen transparente que la rodea.
const HD_DIR := "res://assets/ui/tactil_hd/"
## piezas_personajes.json lo escribe tools/pixel_art/tails_ball.py (A302).
const HD_PIECES_PATHS: Array[String] = [HD_DIR + "piezas.json", HD_DIR + "piezas_personajes.json"]

static var _hd_pieces: Dictionary = {}
static var _hd_loaded := false
## Carpetas de estilo ya leídas: solo se cargan las que se usan (A506).
static var _hd_dirs: Array[String] = []


## {texture, rect} en alta definición de lo que muestra sprite, con rect en sus
## coordenadas locales; vacío si no hay versión (el botón de pausa).
static func hd_piece(sprite: Sprite2D) -> Dictionary:
	if sprite.texture == null:
		return {}
	if not _hd_loaded:
		_load_hd_pieces()
	return _hd_pieces.get(sprite.texture.resource_path, {})


static func _load_hd_pieces() -> void:
	_hd_loaded = true
	for path in HD_PIECES_PATHS:
		if FileAccess.file_exists(path):
			_load_hd_list(path)


## Añade las piezas de una carpeta de estilo (relativa a HD_DIR y TEXTURE_DIR).
static func load_hd_dir(subdir: String) -> void:
	if not _hd_dirs.has(subdir):
		_hd_dirs.append(subdir)
		_load_hd_list(HD_DIR + subdir + "piezas.json", subdir)


static func _load_hd_list(path: String, subdir := "") -> void:
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if typeof(data) != TYPE_DICTIONARY:
		push_error("TouchLayout: no se pudo leer %s" % path)
		return
	for piece: Dictionary in (data["piezas"] as Dictionary).values():
		var file := subdir + str(piece["archivo"])
		if not ResourceLoader.exists(HD_DIR + file):
			push_error("TouchLayout: falta la imagen %s" % (HD_DIR + file))
			continue
		var margin := float(piece["margen"])
		var size := Vector2(float(piece["medida"][0]), float(piece["medida"][1]))
		_hd_pieces[TEXTURE_DIR + file] = {
			"texture": load(HD_DIR + file) as Texture2D,
			"rect": Rect2(Vector2(-margin, -margin), size + Vector2(margin, margin) * 2.0),
		}


## Definiciones adicionales en tiempo de ejecución (p. ej. pruebas o extensiones).
static var extra_button_defs: Array[Dictionary] = []


static func all_button_defs() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for def in BUTTON_DEFS:
		out.append(def)
	for def in extra_button_defs:
		out.append(def)
	return out


static func is_button_enabled(def: Dictionary) -> bool:
	var action: StringName = def.get("action", &"")
	return action != &"" and InputMap.has_action(action)


## Botón que en el nivel depende del estado del jugador.
static func is_situational(def: Dictionary) -> bool:
	return def.has("uses") or def.has("needs_super")


static func editable_piece_ids() -> Array[String]:
	var out: Array[String] = [STICK_ID]
	for def in all_button_defs():
		if not FIXED_PIECE_IDS.has(str(def["id"])):
			out.append(str(def["id"]))
	return out


static func button_def(piece_id: String) -> Dictionary:
	for def in all_button_defs():
		if str(def["id"]) == piece_id:
			return def
	return {}


static func sanitize_piece_size(size_percent: int) -> int:
	var clamped := clampi(size_percent, MIN_PIECE_SIZE, MAX_PIECE_SIZE)
	var snapped := roundi(float(clamped) / float(PIECE_SIZE_STEP)) * PIECE_SIZE_STEP
	return clampi(snapped, MIN_PIECE_SIZE, MAX_PIECE_SIZE)


static func effective_size_percent(global_percent: int, piece_percent: int) -> int:
	var g := clampi(global_percent, MIN_BUTTON_SIZE, MAX_BUTTON_SIZE)
	var p := clampi(piece_percent, MIN_PIECE_SIZE, MAX_PIECE_SIZE)
	return clampi(roundi(float(g) * float(p) / 100.0), MIN_PIECE_SIZE, MAX_PIECE_SIZE)


static func scale_factor(size_percent: int) -> float:
	return float(clampi(size_percent, MIN_PIECE_SIZE, MAX_PIECE_SIZE)) / 100.0


static func _unscaled_rect_for_anchor(base_sz: Vector2i, anchor: String, margin: Vector2i, view: Vector2i) -> Rect2i:
	var pos := Vector2i.ZERO
	match anchor:
		"abajo_derecha":
			pos = Vector2i(view.x - margin.x - base_sz.x, view.y - margin.y - base_sz.y)
		"arriba_derecha":
			pos = Vector2i(view.x - margin.x - base_sz.x, margin.y)
		ANCHOR_TOP_CENTER:
			pos = Vector2i(roundi(float(view.x - base_sz.x) * 0.5) + margin.x, margin.y)
		"abajo_izquierda":
			pos = Vector2i(margin.x, view.y - margin.y - base_sz.y)
		_:
			pos = margin
	return Rect2i(pos, base_sz)


static func _unscaled_base_rect_for(piece_id: String, view: Vector2i) -> Rect2i:
	if piece_id == STICK_ID:
		var pos := Vector2i(STICK_MARGIN.x, view.y - STICK_MARGIN.y - STICK_BASE_SIZE.y)
		return Rect2i(pos, STICK_BASE_SIZE)

	var def := button_def(piece_id)
	if def.is_empty():
		return Rect2i()
	return _unscaled_rect_for_anchor(def["size"], str(def["anchor"]), def["margin"], view)


static func _scale_from_center(ref_rect: Rect2i, size_percent: int) -> Rect2i:
	if ref_rect.size == Vector2i.ZERO:
		return Rect2i()
	var s := scale_factor(size_percent)
	var sz := Vector2i(roundi(float(ref_rect.size.x) * s), roundi(float(ref_rect.size.y) * s))
	# Crece y encoge desde el centro de la pieza sin deformarse.
	var pos := Vector2i(
		roundi(float(ref_rect.position.x) + float(ref_rect.size.x - sz.x) * 0.5),
		roundi(float(ref_rect.position.y) + float(ref_rect.size.y - sz.y) * 0.5)
	)
	return Rect2i(pos, sz)


static func base_rect_for(piece_id: String, view: Vector2i, size_percent: int = DEFAULT_BUTTON_SIZE) -> Rect2i:
	return _scale_from_center(_unscaled_base_rect_for(piece_id, view), size_percent)


static func base_rect_for_anchor(
	piece_id: String,
	anchor: String,
	margin: Vector2i,
	view: Vector2i,
	size_percent: int = DEFAULT_BUTTON_SIZE
) -> Rect2i:
	var base_sz := STICK_BASE_SIZE
	if piece_id != STICK_ID:
		var def := button_def(piece_id)
		if def.is_empty():
			return Rect2i()
		base_sz = def["size"]
	return _scale_from_center(_unscaled_rect_for_anchor(base_sz, anchor, margin, view), size_percent)


static func clamp_offset(base_rect: Rect2i, offset: Vector2i, bounds: Rect2i) -> Vector2i:
	if base_rect.size.x <= 0 or base_rect.size.y <= 0 or bounds.size.x <= 0 or bounds.size.y <= 0:
		return Vector2i.ZERO
	var max_x := maxi(bounds.position.x, bounds.end.x - base_rect.size.x)
	var max_y := maxi(bounds.position.y, bounds.end.y - base_rect.size.y)
	var target_x := clampi(base_rect.position.x + offset.x, bounds.position.x, max_x)
	var target_y := clampi(base_rect.position.y + offset.y, bounds.position.y, max_y)
	return Vector2i(target_x - base_rect.position.x, target_y - base_rect.position.y)
