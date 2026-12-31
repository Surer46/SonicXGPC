class_name ScreenMode
extends RefCounted
## Modo de pantalla (A24, decisión #3): define los tamaños de la vista (el ancho
## de 4:3 viene de PhysicsConstants.VIEW_4_3_MAX_WIDTH). 16:9 (427 x 240,
## decisión #3; A24b) es el principal; 4:3 (320 x 224) es la variante con Ini
## 'stats','aspect' == 1. El original en 16:9 mide 427 x 224
## (docs/INVENTARIO.md): el port ve 16 px más de alto.
##
## "auto" (A167) es el modo adaptativo: alto fijo de 240 y el ancho de la
## proporción de la pantalla o ventana, sin estirar ni recortar.
##
## El modo se elige, por este orden: argumento "--aspect 16:9|16:10|4:3|auto",
## archivo de configuración del usuario (config_path, ver UserFiles) y, si no hay,
## default_aspect() (auto en móvil, 16:9 o 16:10 en PC). project.godot repite el tamaño de 16:9 como tamaño inicial de la ventana
## (test_a24_pantalla comprueba que coinciden).
##
## El motor no pregunta por el modo: la simulación usa
## PixelCamera.is_wide_view() y la presentación usa aspect_for_width() sobre
## PixelCamera.screen_size().x. Así un replay se comporta según la pantalla de su
## archivo. Este es el único sitio que deduce un modo de un ancho.

const C = preload("res://engine/physics_constants.gd")

enum Aspect { ASPECT_16_9, ASPECT_4_3, ASPECT_16_10, ASPECT_AUTO }
enum Scaling { SHARP, FILL }

## Tamaños de los modos fijos. El adaptativo lo calcula auto_size().
const SIZES := {
	Aspect.ASPECT_16_9: Vector2i(427, 240),
	Aspect.ASPECT_4_3: Vector2i(C.VIEW_4_3_MAX_WIDTH, 224),
	Aspect.ASPECT_16_10: Vector2i(384, 240),
}
const NAMES := {
	"16:9": Aspect.ASPECT_16_9,
	"16:10": Aspect.ASPECT_16_10,
	"4:3": Aspect.ASPECT_4_3,
	"auto": Aspect.ASPECT_AUTO,
}
## Vista adaptativa: alto fijo y ancho entre 16:10 y 21,6:9. Fuera de esos
## límites quedan franjas.
const AUTO_HEIGHT := 240
const AUTO_MIN_WIDTH := 384
const AUTO_MAX_WIDTH := 576
const SCALING_NAMES := {"sharp": Scaling.SHARP, "fill": Scaling.FILL}
const DEFAULT_ASPECT := Aspect.ASPECT_16_9
const DEFAULT_SCALING := Scaling.FILL
## Escala entera de la ventana.
const WINDOW_SCALE := 3
const ARGUMENT := "--aspect"
const CONFIG_SECTION := "video"
const CONFIG_KEY := "aspect"

## Archivo de configuración del usuario. Las pruebas lo cambian.
static var config_path := UserFiles.path("settings.cfg")
## Tamaño de pantalla para pruebas; Vector2i.ZERO usa DisplayServer (y en headless da 16:9).
static var screen_size_override := Vector2i.ZERO
## Área segura para pruebas, en píxeles de pantalla; vacía usa DisplayServer.
static var safe_area_override := Rect2i()
## Modo en uso (lo fijan current() y select()).
static var selected: Aspect = DEFAULT_ASPECT


static func select(aspect: Aspect) -> void:
	selected = aspect


## Tamaño de la vista de un modo. screen solo cuenta en el adaptativo; ZERO usa
## la ventana actual.
static func size_of(aspect: Aspect, screen := Vector2i.ZERO) -> Vector2i:
	if aspect == Aspect.ASPECT_AUTO:
		return auto_size(screen if screen != Vector2i.ZERO else window_size())
	return SIZES[aspect]


## Mayor vista que puede dar un modo: tope para validar lo que se guarda por modo,
## que así no depende de la pantalla del momento.
static func storage_size(aspect: Aspect) -> Vector2i:
	if aspect == Aspect.ASPECT_AUTO:
		return Vector2i(AUTO_MAX_WIDTH, AUTO_HEIGHT)
	return SIZES[aspect]


## Vista adaptativa para una pantalla: ancho = 240 * ancho / alto, redondeado a
## par y acotado. Con tamaño nulo o inválido, la de 16:9.
static func auto_size(screen: Vector2i) -> Vector2i:
	if screen.x <= 0 or screen.y <= 0:
		return SIZES[DEFAULT_ASPECT]
	var half := roundi(float(AUTO_HEIGHT) * float(screen.x) / float(screen.y) / 2.0)
	return Vector2i(clampi(half * 2, AUTO_MIN_WIDTH, AUTO_MAX_WIDTH), AUTO_HEIGHT)


## Tamaño de la ventana (o pantalla completa); ZERO en headless sin override.
static func window_size() -> Vector2i:
	if screen_size_override.x > 0 and screen_size_override.y > 0:
		return screen_size_override
	if DisplayServer.get_name() == "headless":
		return Vector2i.ZERO
	return DisplayServer.window_get_size()


## Modo de una vista de ese ancho: 320 o menos, 4:3. Si no, el adaptativo cuando
## es el que está en uso (su ancho puede ser cualquiera, también 384 o 427); si
## no, igual a 384, 16:10, y lo demás, 16:9.
static func aspect_for_width(width: int) -> Aspect:
	if width <= C.VIEW_4_3_MAX_WIDTH:
		return Aspect.ASPECT_4_3
	if selected == Aspect.ASPECT_AUTO:
		return Aspect.ASPECT_AUTO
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


## Aspecto inicial cuando no hay valor guardado. En móvil, el adaptativo; en PC
## headless (y pruebas), 16:9.
static func default_aspect() -> Aspect:
	if TouchAvailability.is_mobile():
		return Aspect.ASPECT_AUTO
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


## Modo vigente según los argumentos de usuario y la configuración; queda como
## modo en uso. Un valor de --aspect que no vale avisa y se ignora.
static func current(args := PackedStringArray()) -> Aspect:
	var i := args.find(ARGUMENT)
	if i >= 0:
		var value := args[i + 1] if i + 1 < args.size() else ""
		if NAMES.has(value):
			select(NAMES[value])
			return selected
		push_warning("ScreenMode: %s necesita 16:9, 16:10, 4:3 o auto, no \"%s\"" % [ARGUMENT, value])
	select(load_config())
	return selected


## Pone la vista en size y la ventana a escala entera. En el adaptativo manda la
## ventana: no se cambia su tamaño.
static func apply(window: Window, size: Vector2i) -> void:
	if window == null:
		return
	window.content_scale_size = size
	if window.mode == Window.MODE_WINDOWED and selected != Aspect.ASPECT_AUTO:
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
		if target_mode == Window.MODE_WINDOWED and selected != Aspect.ASPECT_AUTO:
			window.size = size * WINDOW_SCALE


## Para las escenas jugables, entre ticks: si en el adaptativo la ventana ya pide
## otra vista distinta de view (cambio de tamaño, pantalla completa, giro o
## plegado), la pone en window y la devuelve; si no, ZERO.
static func follow_window(window: Window, view: Vector2i) -> Vector2i:
	var screen := window_size()
	if selected != Aspect.ASPECT_AUTO or screen.x <= 0 or screen.y <= 0:
		return Vector2i.ZERO
	var size := auto_size(screen)
	if size == view:
		return Vector2i.ZERO
	if window != null:
		window.content_scale_size = size
	return size


## Para menús y pausa: la vista que hay que volver a disponer porque cambió su
## tamaño (follow_window) o el área segura aplicada (giro de 180°); si no, ZERO.
static func follow_menu(window: Window, view: Vector2i, applied_safe: Rect2i) -> Vector2i:
	var size := follow_window(window, view)
	if size != Vector2i.ZERO:
		return size
	return view if safe_rect(view) != applied_safe else Vector2i.ZERO


## Mayor margen lateral que pide el área segura: se aplica a los dos lados para
## que lo centrado siga centrado. 0 fuera del adaptativo.
static func side_inset(view: Vector2i) -> int:
	var safe := safe_rect(view)
	return maxi(safe.position.x, view.x - safe.end.x)


## Área segura con el mismo margen horizontal a los dos lados (el mayor de los
## dos), para que las vistas táctiles queden centradas con el título.
static func centered_safe_rect(view: Vector2i) -> Rect2i:
	var safe := safe_rect(view)
	var inset := side_inset(view)
	return Rect2i(inset, safe.position.y, maxi(0, view.x - inset * 2), safe.size.y)


## Parte de la vista (en sus píxeles) libre de cámara y esquinas redondeadas,
## donde van HUD y controles. Solo el adaptativo la recorta.
static func safe_rect(view: Vector2i) -> Rect2i:
	var full := Rect2i(Vector2i.ZERO, view)
	if selected != Aspect.ASPECT_AUTO:
		return full
	var area := _raw_safe_area()
	if not area.has_area():
		return full
	return safe_view_rect(view, window_size(), area)


## Pantalla entera (franjas negras incluidas) en coordenadas de la vista, sin
## la muesca ni las esquinas redondeadas que indique el área segura, para todos
## los aspectos. Sin franjas coincide con safe_rect().
static func controls_rect(view: Vector2i) -> Rect2i:
	var full := Rect2i(Vector2i.ZERO, view)
	var screen := window_size()
	if view.x <= 0 or view.y <= 0 or screen.x <= 0 or screen.y <= 0:
		return full
	var rect := HdLayer.screen_rect(view, screen, _is_integer_scaling())
	if not rect.has_area():
		return full
	var area := _safe_area_for_screen(screen)
	var out := _map_screen_area(view, rect, area)
	return out if out.has_area() else full


## Pasa area (píxeles de pantalla) a píxeles de la vista, centrada en screen y
## escalada sin deformar.
static func safe_view_rect(view: Vector2i, screen: Vector2i, area: Rect2i) -> Rect2i:
	var full := Rect2i(Vector2i.ZERO, view)
	if view.x <= 0 or view.y <= 0 or screen.x <= 0 or screen.y <= 0 or not area.has_area():
		return full
	var rect := HdLayer.screen_rect(view, screen, false)
	if not rect.has_area():
		return full
	var out := full.intersection(_map_screen_area(view, rect, area))
	return out if out.has_area() else full


static func _raw_safe_area() -> Rect2i:
	if safe_area_override.has_area():
		return safe_area_override
	if OS.has_feature("mobile"):
		return DisplayServer.get_display_safe_area()
	return Rect2i()


static func _safe_area_for_screen(screen: Vector2i) -> Rect2i:
	var full_screen := Rect2i(Vector2i.ZERO, screen)
	var area := _raw_safe_area()
	if not area.has_area():
		return full_screen
	var inter := full_screen.intersection(area)
	return inter if inter.has_area() else full_screen


static func _map_screen_area(view: Vector2i, rect: Rect2, area: Rect2i) -> Rect2i:
	var scale := rect.size / Vector2(view)
	var from := Vector2i(((Vector2(area.position) - rect.position) / scale).ceil())
	var to := Vector2i(((Vector2(area.end) - rect.position) / scale).floor())
	return Rect2i(from, to - from)


static func _is_integer_scaling() -> bool:
	var loop := Engine.get_main_loop()
	if loop is SceneTree and (loop as SceneTree).root != null:
		return (loop as SceneTree).root.content_scale_stretch == Window.CONTENT_SCALE_STRETCH_INTEGER
	return UserSettings.active().scaling == Scaling.SHARP
