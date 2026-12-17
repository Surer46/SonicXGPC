class_name ScreenMode
extends RefCounted
## Modo de pantalla (A24, decisión #3): define los tamaños de la vista (el ancho
## de 4:3 viene de PhysicsConstants.VIEW_4_3_MAX_WIDTH). 16:9 (427 x 240,
## decisión #3; A24b) es el principal; 4:3 (320 x 224) es la variante con Ini
## 'stats','aspect' == 1. El original en 16:9 mide 427 x 224
## (docs/INVENTARIO.md): el port ve 16 px más de alto.
##
## El modo se elige, por este orden: argumento "--aspect 16:9|4:3", archivo de
## configuración del usuario (config_path, en user://) y, si no hay, 16:9.
## project.godot repite el tamaño de 16:9 como tamaño inicial de la ventana
## (test_a24_pantalla comprueba que coinciden).
##
## El motor no pregunta por el modo: la simulación usa
## PixelCamera.is_wide_view() y la presentación usa aspect_for_width() sobre
## PixelCamera.screen_size().x. Así un replay se comporta según la pantalla de su
## archivo.

const C = preload("res://engine/physics_constants.gd")

enum Aspect { ASPECT_16_9, ASPECT_4_3 }
enum Scaling { SHARP, FILL }

const SIZES := {
	Aspect.ASPECT_16_9: Vector2i(427, 240),
	Aspect.ASPECT_4_3: Vector2i(C.VIEW_4_3_MAX_WIDTH, 224),
}
const NAMES := {"16:9": Aspect.ASPECT_16_9, "4:3": Aspect.ASPECT_4_3}
const SCALING_NAMES := {"sharp": Scaling.SHARP, "fill": Scaling.FILL}
const DEFAULT_ASPECT := Aspect.ASPECT_16_9
const DEFAULT_SCALING := Scaling.SHARP
## Escala entera de la ventana.
const WINDOW_SCALE := 3
const ARGUMENT := "--aspect"
const CONFIG_SECTION := "video"
const CONFIG_KEY := "aspect"

## Archivo de configuración del usuario. Las pruebas lo cambian.
static var config_path := "user://settings.cfg"


static func size_of(aspect: Aspect) -> Vector2i:
	return SIZES[aspect]


## Modo de una vista de ese ancho: hasta el de 4:3 es 4:3; más ancha, 16:9.
static func aspect_for_width(width: int) -> Aspect:
	return Aspect.ASPECT_4_3 if width <= C.VIEW_4_3_MAX_WIDTH else Aspect.ASPECT_16_9


## Modo guardado por el usuario; DEFAULT_ASPECT si no hay archivo o no vale.
static func load_config() -> Aspect:
	var cfg := ConfigFile.new()
	if cfg.load(config_path) != OK:
		return DEFAULT_ASPECT
	var value := str(cfg.get_value(CONFIG_SECTION, CONFIG_KEY, ""))
	return NAMES.get(value, DEFAULT_ASPECT)


## Guarda el modo (para un menú futuro) sin tocar el resto del archivo.
static func save_config(aspect: Aspect) -> bool:
	var cfg := ConfigFile.new()
	cfg.load(config_path)
	cfg.set_value(CONFIG_SECTION, CONFIG_KEY, NAMES.find_key(aspect))
	return cfg.save(config_path) == OK


## Modo vigente según los argumentos de usuario y la configuración. Un valor de
## --aspect que no vale avisa y se ignora.
static func current(args := PackedStringArray()) -> Aspect:
	var i := args.find(ARGUMENT)
	if i >= 0:
		var value := args[i + 1] if i + 1 < args.size() else ""
		if NAMES.has(value):
			return NAMES[value]
		push_warning("ScreenMode: %s necesita 16:9 o 4:3, no \"%s\"" % [ARGUMENT, value])
	return load_config()


## Pone la vista en size y la ventana a escala entera.
static func apply(window: Window, size: Vector2i) -> void:
	if window == null:
		return
	window.content_scale_size = size
	if window.mode == Window.MODE_WINDOWED:
		window.size = size * WINDOW_SCALE


## Aplica tamaño de vista, modo de escalado (SHARP entero o FILL proporcional)
## y pantalla completa (solo escritorio) a una ventana.
static func apply_display(window: Window, size: Vector2i, fullscreen: bool, scaling: Scaling, is_mobile := false) -> void:
	if window == null:
		return
	window.content_scale_size = size
	window.content_scale_mode = Window.CONTENT_SCALE_MODE_VIEWPORT
	window.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
	window.content_scale_stretch = (
		Window.CONTENT_SCALE_STRETCH_INTEGER
		if scaling == Scaling.SHARP
		else Window.CONTENT_SCALE_STRETCH_FRACTIONAL
	)
	if not is_mobile:
		var target_mode := Window.MODE_FULLSCREEN if fullscreen else Window.MODE_WINDOWED
		if window.mode != target_mode:
			window.mode = target_mode
		if target_mode == Window.MODE_WINDOWED:
			window.size = size * WINDOW_SCALE
