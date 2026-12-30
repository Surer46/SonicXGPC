extends RefCounted
## Carga y caché de texturas de Data Select (A112).
##
## Centraliza los gráficos de port/assets/ui/data_select/, miniaturas de
## ActCatalog y retratos de CharacterCatalog. Añade contorno oscuro de 1 px a
## las flechas blancas para que se lean sobre cielos claros.

const BASE_DIR := "res://assets/ui/data_select/"
const EMERALDS_DIR := BASE_DIR + "esmeraldas/"
const MINI_PORTRAITS_DIR := BASE_DIR + "retratos/"

const HEADER_PATH := BASE_DIR + "encabezado.png"
const MARCO_RANURA_PATH := BASE_DIR + "marco_ranura.png"
const MARCO_NO_SAVE_PATH := BASE_DIR + "marco_no_save.png"
const NUEVO_PATH := BASE_DIR + "nuevo.png"
const ROBOTNIK_DEL_PATH := BASE_DIR + "robotnik_del.png"
const ETIQUETA_NO_SAVE_PATH := BASE_DIR + "etiqueta_no_save.png"
const ETIQUETA_DELETE_PATH := BASE_DIR + "etiqueta_delete.png"
const FLECHA_ARRIBA_PATH := BASE_DIR + "flecha_arriba.png"
const FLECHA_ABAJO_PATH := BASE_DIR + "flecha_abajo.png"
const FLECHA_IZQUIERDA_PATH := BASE_DIR + "flecha_izquierda.png"
const FLECHA_DERECHA_PATH := BASE_DIR + "flecha_derecha.png"
const EMERALD_GREY_PATH := EMERALDS_DIR + "gris.png"

## Orden por fase especial (1 a 7), según docs/eventos/data-select.md.
const EMERALD_PHASE_FILES: Array[String] = [
	"verde.png",
	"roja.png",
	"azul.png",
	"azul_claro.png",
	"morada.png",
	"dorada.png",
	"naranja.png",
]

const OUTLINE_COLOR := Color(0.03, 0.03, 0.06, 1.0)

const _TEX_MARCO_RANURA: Texture2D = preload(MARCO_RANURA_PATH)
const _TEX_MARCO_NO_SAVE: Texture2D = preload(MARCO_NO_SAVE_PATH)
const _TEX_NUEVO: Texture2D = preload(NUEVO_PATH)
const _TEX_ROBOTNIK_DEL: Texture2D = preload(ROBOTNIK_DEL_PATH)
const _TEX_ETIQUETA_NO_SAVE: Texture2D = preload(ETIQUETA_NO_SAVE_PATH)
const _TEX_ETIQUETA_DELETE: Texture2D = preload(ETIQUETA_DELETE_PATH)
const _TEX_CURSOR: Texture2D = preload(UiStyle.CURSOR_PATH)
const _TEX_FLECHA_ARRIBA: Texture2D = preload(FLECHA_ARRIBA_PATH)
const _TEX_FLECHA_ABAJO: Texture2D = preload(FLECHA_ABAJO_PATH)
const _TEX_FLECHA_IZQUIERDA: Texture2D = preload(FLECHA_IZQUIERDA_PATH)
const _TEX_FLECHA_DERECHA: Texture2D = preload(FLECHA_DERECHA_PATH)
const _TEX_EMERALD_GREY: Texture2D = preload(EMERALD_GREY_PATH)
const _TEX_EMERALD_PHASES: Array[Texture2D] = [
	preload(EMERALDS_DIR + "verde.png"),
	preload(EMERALDS_DIR + "roja.png"),
	preload(EMERALDS_DIR + "azul.png"),
	preload(EMERALDS_DIR + "azul_claro.png"),
	preload(EMERALDS_DIR + "morada.png"),
	preload(EMERALDS_DIR + "dorada.png"),
	preload(EMERALDS_DIR + "naranja.png"),
]

static var _outlined_arrow_cache: Dictionary = {}
static var _thumb_cache: Dictionary = {}
static var _portrait_cache: Dictionary = {}

var missing_assets: Array[String] = []

var marco_ranura: Texture2D = null
var marco_no_save: Texture2D = null
var nuevo: Texture2D = null
var robotnik_del: Texture2D = null
var etiqueta_no_save: Texture2D = null
var etiqueta_delete: Texture2D = null
var cursor: Texture2D = null

var arrow_up: Texture2D = null
var arrow_down: Texture2D = null
var arrow_left: Texture2D = null
var arrow_right: Texture2D = null

var emerald_grey: Texture2D = null
var emerald_phases: Array[Texture2D] = []


func load_all() -> void:
	missing_assets.clear()
	marco_ranura = _TEX_MARCO_RANURA
	marco_no_save = _TEX_MARCO_NO_SAVE
	nuevo = _TEX_NUEVO
	robotnik_del = _TEX_ROBOTNIK_DEL
	etiqueta_no_save = _TEX_ETIQUETA_NO_SAVE
	etiqueta_delete = _TEX_ETIQUETA_DELETE
	cursor = _TEX_CURSOR

	arrow_up = _get_outlined_arrow(FLECHA_ARRIBA_PATH, _TEX_FLECHA_ARRIBA)
	arrow_down = _get_outlined_arrow(FLECHA_ABAJO_PATH, _TEX_FLECHA_ABAJO)
	arrow_left = _get_outlined_arrow(FLECHA_IZQUIERDA_PATH, _TEX_FLECHA_IZQUIERDA)
	arrow_right = _get_outlined_arrow(FLECHA_DERECHA_PATH, _TEX_FLECHA_DERECHA)

	emerald_grey = _TEX_EMERALD_GREY
	emerald_phases.assign(_TEX_EMERALD_PHASES)


func emerald_texture(phase_index: int, collected: bool) -> Texture2D:
	if not collected:
		return emerald_grey
	if phase_index < 0 or phase_index >= emerald_phases.size():
		return emerald_grey
	return emerald_phases[phase_index]


func load_thumbnail(path: String) -> Texture2D:
	if path == "":
		return null
	if _thumb_cache.has(path):
		return _thumb_cache[path] as Texture2D
	var tex := _load_tex(path)
	_thumb_cache[path] = tex
	return tex


func load_portrait(path: String) -> Texture2D:
	if path == "":
		return null
	if _portrait_cache.has(path):
		return _portrait_cache[path] as Texture2D
	var tex := _load_tex(path)
	_portrait_cache[path] = tex
	return tex


func load_mini_portrait(character_id: String) -> Texture2D:
	if character_id == "":
		return null
	return load_portrait(MINI_PORTRAITS_DIR + character_id + ".png")


func _load_tex(path: String) -> Texture2D:
	if path == "" or not ResourceLoader.exists(path):
		if path != "" and not missing_assets.has(path):
			missing_assets.append(path)
		push_error("DataSelectAssets: falta la imagen %s" % path)
		return null
	return load(path) as Texture2D


func _get_outlined_arrow(path: String, base: Texture2D) -> Texture2D:
	if _outlined_arrow_cache.has(path):
		return _outlined_arrow_cache[path] as Texture2D
	var tex := _build_outlined_arrow(base)
	_outlined_arrow_cache[path] = tex
	return tex


func _build_outlined_arrow(base: Texture2D) -> Texture2D:
	if base == null:
		return null
	var src := base.get_image()
	if src == null:
		return base
	if src.get_format() != Image.FORMAT_RGBA8:
		src.convert(Image.FORMAT_RGBA8)
	var w := src.get_width()
	var h := src.get_height()
	var out := Image.create(w + 2, h + 2, false, Image.FORMAT_RGBA8)
	out.fill(Color(0.0, 0.0, 0.0, 0.0))
	for y in h:
		for x in w:
			if src.get_pixel(x, y).a > 0.5:
				for oy in [-1, 0, 1]:
					for ox in [-1, 0, 1]:
						if ox == 0 and oy == 0:
							continue
						if abs(ox) + abs(oy) == 1:
							out.set_pixel(x + 1 + ox, y + 1 + oy, OUTLINE_COLOR)
	for y in h:
		for x in w:
			var px := src.get_pixel(x, y)
			if px.a > 0.5:
				out.set_pixel(x + 1, y + 1, px)
	return ImageTexture.create_from_image(out)
