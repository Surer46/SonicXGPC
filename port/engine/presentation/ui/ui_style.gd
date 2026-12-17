class_name UiStyle
extends RefCounted
## Colores, medidas y datos compartidos de la interfaz (A75).
##
## Único lugar donde el motor lee port/assets/ui/fuente/fuente.json y guarda
## las constantes de dibujo comunes de texto, barras y fondo de menú.

const FONT_DIR := "res://assets/ui/fuente/"
const FONT_JSON_PATH := FONT_DIR + "fuente.json"
const CURSOR_PATH := FONT_DIR + "cursor.png"
const LINE_PATH := FONT_DIR + "linea.png"
const LINE_SELECTED_PATH := FONT_DIR + "linea_elegida.png"
const OPTIONS_HEADER_PATH := FONT_DIR + "encabezado_options.png"
const ACT_SELECT_HEADER_PATH := FONT_DIR + "encabezado_act_select.png"
const SOUND_TEST_HEADER_PATH := FONT_DIR + "encabezado_sound_test.png"
const MENU_DIR := "res://assets/ui/menu/"
const MENU_FONDO_PATH := MENU_DIR + "fondo.png"
const MAIN_MENU_HEADER_PATH := MENU_DIR + "encabezado_main_menu.png"
const MENU_ZONE_FRAME_PATH := MENU_DIR + "marco_zona.png"
const MENU_CUADROS_FMT := MENU_DIR + "cuadros_%d.png"

## Color de texto bloqueado (A85).
const COLOR_LOCKED := Color(0x48 / 255.0, 0x48 / 255.0, 0x54 / 255.0, 1.0)

## Margen de 1 px de la caja de fondo alrededor de cada palabra en UiText.
const TEXT_BOX_PAD := 1

## Medidas de la barra de 16 segmentos (UiBar).
const BAR_SEGMENTS := 16
const BAR_SEG_WIDTH := 7
const BAR_SEG_HEIGHT := 10
const BAR_BORDER := 1
const BAR_WIDTH := BAR_SEGMENTS * BAR_SEG_WIDTH
const BAR_HEIGHT := BAR_SEG_HEIGHT

## Vistas soportadas y posición de las cintas del fondo de menú (MenuBackground).
const MENU_VIEW_WIDE := Vector2i(427, 240)
const MENU_VIEW_CLASSIC := Vector2i(320, 224)
const MENU_CUADROS_FRAMES := 8
const MENU_CUADROS_POS_A := Vector2i(95, 88)
const MENU_CUADROS_POS_B := Vector2i(175, 130)

static var _loaded := false
static var _valid := false
static var _glyph_width := 0
static var _glyph_height := 0
static var _glyph_advance := 0
static var _space_width := 0
static var _color_fondo := Color(0, 0, 0, 1)
static var _color_vacio_barra := Color(0, 0, 0, 1)
static var _gradient_selected: Array[Color] = []
static var _gradient_normal: Array[Color] = []
static var _glyph_rects: Dictionary = {}
static var _atlas_path := ""
static var _atlas_image: Image = null


static func ensure_loaded() -> bool:
	if _loaded:
		return _valid
	_loaded = true
	_valid = false
	if not FileAccess.file_exists(FONT_JSON_PATH):
		push_error("UiStyle: falta %s" % FONT_JSON_PATH)
		return false
	var raw_text := FileAccess.get_file_as_string(FONT_JSON_PATH)
	var parsed: Variant = JSON.parse_string(raw_text)
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("UiStyle: JSON inválido en %s" % FONT_JSON_PATH)
		return false
	var data: Dictionary = parsed
	_glyph_width = int(data.get("ancho", 0))
	_glyph_height = int(data.get("alto", 0))
	_glyph_advance = int(data.get("avance", 0))
	_space_width = int(data.get("espacio", 0))
	_color_fondo = _parse_hex(str(data.get("fondo", "000000")))
	_color_vacio_barra = _parse_hex(str(data.get("vacio_barra", "000000")))
	_gradient_selected = _parse_gradient(data.get("elegido", []))
	_gradient_normal = _parse_gradient(data.get("normal", []))

	_glyph_rects.clear()
	var glyphs_raw: Variant = data.get("glifos", {})
	if typeof(glyphs_raw) == TYPE_DICTIONARY:
		var glyphs_dict: Dictionary = glyphs_raw
		for key in glyphs_dict.keys():
			var entry: Variant = glyphs_dict[key]
			if typeof(entry) == TYPE_DICTIONARY:
				var d: Dictionary = entry
				_glyph_rects[str(key)] = Rect2i(
					int(d.get("x", 0)),
					int(d.get("y", 0)),
					int(d.get("w", _glyph_width)),
					int(d.get("h", _glyph_height))
				)

	var atlas_file := str(data.get("atlas", "atlas.png"))
	_atlas_path = FONT_DIR + atlas_file
	_atlas_image = _load_image(_atlas_path)
	if _atlas_image == null:
		push_error("UiStyle: falta la imagen del atlas %s" % _atlas_path)
		return false

	_valid = (
		_glyph_width > 0
		and _glyph_height > 0
		and _gradient_selected.size() == _glyph_height
		and _gradient_normal.size() == _glyph_height
		and not _glyph_rects.is_empty()
	)
	if not _valid:
		push_error("UiStyle: datos incompletos en %s" % FONT_JSON_PATH)
	return _valid


static func _parse_hex(hex_text: String) -> Color:
	var clean := hex_text.strip_edges()
	if not clean.begins_with("#"):
		clean = "#" + clean
	return Color.from_string(clean, Color(0, 0, 0, 1))


static func _parse_gradient(raw: Variant) -> Array[Color]:
	var out: Array[Color] = []
	if typeof(raw) != TYPE_ARRAY:
		return out
	var arr: Array = raw
	for item in arr:
		out.append(_parse_hex(str(item)))
	return out


static func _load_image(res_path: String) -> Image:
	if ResourceLoader.exists(res_path):
		var tex := load(res_path) as Texture2D
		if tex != null:
			var img := tex.get_image()
			if img != null:
				if img.get_format() != Image.FORMAT_RGBA8:
					img.convert(Image.FORMAT_RGBA8)
				return img
	if FileAccess.file_exists(res_path):
		var abs_path := ProjectSettings.globalize_path(res_path)
		var img := Image.load_from_file(abs_path)
		if img != null:
			if img.get_format() != Image.FORMAT_RGBA8:
				img.convert(Image.FORMAT_RGBA8)
			return img
	return null


static func glyph_width() -> int:
	ensure_loaded()
	return _glyph_width


static func glyph_height() -> int:
	ensure_loaded()
	return _glyph_height


static func glyph_advance() -> int:
	ensure_loaded()
	return _glyph_advance


static func space_width() -> int:
	ensure_loaded()
	return _space_width


static func color_fondo() -> Color:
	ensure_loaded()
	return _color_fondo


static func color_vacio_barra() -> Color:
	ensure_loaded()
	return _color_vacio_barra


static func gradient_selected() -> Array[Color]:
	ensure_loaded()
	return _gradient_selected


static func gradient_normal() -> Array[Color]:
	ensure_loaded()
	return _gradient_normal


static func has_glyph(ch: String) -> bool:
	ensure_loaded()
	return _glyph_rects.has(ch)


static func glyph_rect(ch: String) -> Rect2i:
	ensure_loaded()
	if not _glyph_rects.has(ch):
		return Rect2i()
	return _glyph_rects[ch]


static func atlas_image() -> Image:
	ensure_loaded()
	return _atlas_image
