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

enum Aspect { ASPECT_16_9, ASPECT_4_3, ASPECT_16_10 }
enum Scaling { SHARP, FILL }

const SIZES := {
	Aspect.ASPECT_16_9: Vector2i(427, 240),
	Aspect.ASPECT_4_3: Vector2i(C.VIEW_4_3_MAX_WIDTH, 224),
	Aspect.ASPECT_16_10: Vector2i(384, 240),
}
const NAMES := {
	"16:9": Aspect.ASPECT_16_9,
	"16:10": Aspect.ASPECT_16_10,
	"4:3": Aspect.ASPECT_4_3,
}
const SCALING_NAMES := {"sharp": Scaling.SHARP, "fill": Scaling.FILL}
const DEFAULT_ASPECT := Aspect.ASPECT_16_9
const DEFAULT_SCALING := Scaling.FILL
## Escala entera de la ventana.
const WINDOW_SCALE := 3
const ARGUMENT := "--aspect"
const CONFIG_SECTION := "video"
const CONFIG_KEY := "aspect"

## Archivo de configuración del usuario. Las pruebas lo cambian.
static var config_path := "user://settings.cfg"
## Tamaño de pantalla para pruebas; Vector2i.ZERO usa DisplayServer (y en headless da 16:9).
static var screen_size_override := Vector2i.ZERO


static func size_of(aspect: Aspect) -> Vector2i:
	return SIZES[aspect]


## Modo de una vista de ese ancho: 320 o menos, 4:3; igual a 384, 16:10; lo demás, 16:9.
static func aspect_for_width(width: int) -> Aspect:
	if width <= C.VIEW_4_3_MAX_WIDTH:
		return Aspect.ASPECT_4_3
	if width == SIZES[Aspect.ASPECT_16_10].x:
		return Aspect.ASPECT_16_10
	return Aspect.ASPECT_16_9


## Tamaño en píxeles que ocupa la vista en pantalla completa según el escalado.
static func fitted_size(view: Vector2i, screen: Vector2i, scaling: Scaling) -> Vector2i:
	if view.x <= 0 or view.y <= 0 or screen.x <= 0 or screen.y <= 0:
		return Vector2i.ZERO
	if scaling == Scaling.SHARP:
		@warning_ignore("integer_division")
		var factor := mini(screen.x / view.x, screen.y / view.y)
		if factor >= 1:
			return view * factor
	var scale := minf(float(screen.x) / float(view.x), float(screen.y) / float(view.y))
	return Vector2i(roundi(float(view.x) * scale), roundi(float(view.y) * scale))


## Entre 16:9 y 16:10, la vista de proporción más cercana a screen; nunca 4:3.
## Con tamaño nulo o inválido devuelve 16:9.
static func aspect_for_screen(screen: Vector2i) -> Aspect:
	if screen.x <= 0 or screen.y <= 0:
		return Aspect.ASPECT_16_9
	var ratio := float(screen.x) / float(screen.y)
	var ratio_16_9 := float(SIZES[Aspect.ASPECT_16_9].x) / float(SIZES[Aspect.ASPECT_16_9].y)
	var ratio_16_10 := float(SIZES[Aspect.ASPECT_16_10].x) / float(SIZES[Aspect.ASPECT_16_10].y)
	return Aspect.ASPECT_16_10 if absf(ratio - ratio_16_10) < absf(ratio - ratio_16_9) else Aspect.ASPECT_16_9


## Aspecto inicial cuando no hay valor guardado. En headless (y pruebas) da 16:9.
static func default_aspect() -> Aspect:
	if screen_size_override.x > 0 and screen_size_override.y > 0:
		return aspect_for_screen(screen_size_override)
	if DisplayServer.get_name() == "headless":
		return DEFAULT_ASPECT
	return aspect_for_screen(DisplayServer.screen_get_size())


## Modo guardado por el usuario; default_aspect() si no hay archivo o no vale.
static func load_config(path: String = config_path) -> Aspect:
	var cfg := ConfigFile.new()
	if cfg.load(path) != OK:
		return default_aspect()
	var raw: Variant = cfg.get_value(CONFIG_SECTION, CONFIG_KEY, "")
	if typeof(raw) == TYPE_STRING and NAMES.has(raw):
		return NAMES[raw]
	return default_aspect()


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
		push_warning("ScreenMode: %s necesita 16:9, 16:10 o 4:3, no \"%s\"" % [ARGUMENT, value])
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
