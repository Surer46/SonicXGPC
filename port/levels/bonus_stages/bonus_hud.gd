class_name BonusHud
extends CanvasLayer
## Marcador de las fases de bonus: orbes y cuota, anillos, puntos, cadena, reloj,
## rótulo de inicio, aviso de fuera y tiempo agotado. Solo lee BonusRun. Las
## posiciones salen de la sección 'hud' de stages.json. Guía:
## docs/eventos/bonus-stages.md, §2.5.

## Dibuja la lista de recortes {id, tex, rect, mod} que entrega 'source', de atrás
## adelante. Sin textura es un rectángulo liso. Lo usan también los resultados.
class Canvas extends Node2D:
	var source: Callable

	func _init(p_source: Callable) -> void:
		source = p_source
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

	func _draw() -> void:
		for blit: Dictionary in source.call():
			if blit["tex"] == null:
				draw_rect(blit["rect"], blit["mod"])
			else:
				draw_texture_rect(blit["tex"], blit["rect"], false, blit["mod"])


const LAYER := 5
const _C := preload("res://engine/physics_constants.gd")
## Ancho de vista para el que están las posiciones anchas (B1 #2620).
const BASE_WIDTH := 427
## Las posiciones a la izquierda de LEFT_GROUP_X siguen al borde izquierdo y las
## que pasan de RIGHT_GROUP_X, al derecho; el resto, al centro.
const LEFT_GROUP_X := 100
const RIGHT_GROUP_X := 320
## Cifras de un contador: sus diez primeros cuadros.
const DIGITS := 10
const ORB_ICON_IMAGE := 907
const RING_ICON_IMAGE := 2305
## Transparencia de Fusion: 0 opaco, 128 invisible.
const INVISIBLE := 128
## Rótulo de inicio (B1 #115-#119): entra pasado el tick 160 y sale pasado el 260.
const START_IN_TICK := 160
const START_OUT_TICK := 260
const FADE_STEP := 8
const NOTICE_PAD_X := 6
const NOTICE_PAD_Y := 2
const PLATE_STYLE := "placa"
const DEFAULT_STYLE: StringName = &"demo"
const _STYLES := {
	&"demo": preload("res://levels/bonus_stages/hud/bonus_hud_demo.gd"),
	&"classic": preload("res://levels/bonus_stages/hud/bonus_hud_classic.gd"),
}

@export var style: StringName = DEFAULT_STYLE:
	set(value):
		var resolved := value if _STYLES.has(value) else DEFAULT_STYLE
		if resolved == style:
			return
		style = resolved
		_drawn_state = []
		if canvas != null:
			canvas.queue_redraw()

var character := _C.CHARACTER_SONIC
var view_size := Vector2i.ZERO
var canvas: Canvas

var _run: BonusRun
var _data: Dictionary
var _digits: Array[Dictionary] = []
## Imágenes de los rótulos e iconos, por nombre de pieza.
var _images: Dictionary = {}
var _drawers: Dictionary = {}
var _plate_spec: Dictionary = {}
var _plate_cache: Dictionary = {}
## Transparencia del aviso de fuera (B1 #284-#290).
var _off_course := INVISIBLE
var _drawn_state: Array = []


func _init() -> void:
	name = "BonusHud"
	layer = LAYER


## 'data' es la sección 'hud'; 'image_of' da {texture, hotspot} de una imagen.
## Carga aquí todo lo que se dibuja, para todos los estilos registrados.
func setup(run: BonusRun, data: Dictionary, image_of: Callable, p_view_size: Vector2i,
		p_character := _C.CHARACTER_SONIC) -> void:
	_run = run
	_data = data
	character = p_character
	_digits = digit_images(data, image_of)
	for piece: String in ["Active 10", "Active 25", "Active 68", "Active 76",
			"Active 78", "Active 81"]:
		_images[piece] = image_of.call(int(data[piece]["images"][0]))
	_images["orb_icon"] = image_of.call(ORB_ICON_IMAGE)
	_images["ring_icon"] = image_of.call(RING_ICON_IMAGE)
	var layouts := HudLayout.shared_default()
	if layouts != null:
		_plate_spec = layouts.style(PLATE_STYLE)
	_drawers.clear()
	for style_id: StringName in _STYLES:
		var drawer: RefCounted = (_STYLES[style_id] as GDScript).new()
		drawer.setup(_digits, _images, character, layouts, _plate_texture)
		_drawers[style_id] = drawer
	canvas = Canvas.new(blits)
	add_child(canvas)
	style = UserSettings.hud_theme_name(UserSettings.active().hud_bonus)
	UserSettings.subscribe(self, _apply_settings_from_user)
	resize(p_view_size)


func resize(p_view_size: Vector2i) -> void:
	view_size = p_view_size
	canvas.queue_redraw()


## Un tick fijo.
func step() -> void:
	if _run.flight.ticks > _C.BONUS_AREA_WARNING_TICKS:
		_off_course = clampi(_off_course + (-FADE_STEP if _run.flight.outside_area
				else FADE_STEP), 0, INVISIBLE)
	sync()


## Repinta solo si cambió algo de lo que se ve.
func sync() -> void:
	if canvas == null or _run == null:
		return
	var state := [style, character, UserSettings.is_classic_hud(),
			TouchAvailability.should_show_controls(), view_size,
			_run.blue_orbs, _run.rings, _run.score, _run.time_left,
			_run.combo.link_chain(), _start_alpha(), _off_course, _time_over_alpha()]
	if state != _drawn_state:
		_drawn_state = state
		canvas.queue_redraw()


func blits() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var safe := ScreenMode.safe_rect(view_size)
	var drawer: RefCounted = _drawers.get(style, _drawers[DEFAULT_STYLE])
	drawer.draw(out, _run, view_size, safe, _at, character)
	var with_plates: bool = drawer.wants_notice_plates()
	_add_notice(out, "start", "Active 25", _start_alpha(), with_plates)
	_add_notice(out, "off_course", "Active 78",
			float(INVISIBLE - _off_course) / INVISIBLE, with_plates)
	_add_notice(out, "time_over", "Active 81", _time_over_alpha(), with_plates)
	return out


## Las diez cifras que comparten los contadores de la fase.
static func digit_images(data: Dictionary, image_of: Callable) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for i in DIGITS:
		out.append(image_of.call(int(data["blueorbs"]["images"][i])))
	return out


## Posición de un objeto de 'hud': la ancha si la tiene.
static func position_of(data: Dictionary, object_name: String) -> Vector2:
	var entry: Dictionary = data[object_name]
	var at: Dictionary = entry.get("wide_position", entry["position"])
	return Vector2(at["x"], at["y"])


static func add_image(out: Array[Dictionary], id: String, image: Dictionary,
		at: Vector2, alpha := 1.0) -> void:
	if alpha <= 0.0:
		return
	var texture: Texture2D = image["texture"]
	out.append({
		"id": id,
		"tex": texture,
		"rect": Rect2(at - image["hotspot"], texture.get_size()),
		"mod": Color(1, 1, 1, alpha),
	})


## Contador de Fusion: su posición es la esquina inferior derecha.
static func add_number(out: Array[Dictionary], id: String, digits: Array[Dictionary],
		value: int, corner: Vector2, alpha := 1.0) -> void:
	if alpha <= 0.0:
		return
	var text := str(maxi(value, 0))
	var x := corner.x
	for i in range(text.length() - 1, -1, -1):
		var digit := digits[text.unicode_at(i) - "0".unicode_at(0)]
		var size: Vector2 = digit["texture"].get_size()
		x -= size.x
		add_image(out, id, digit, Vector2(x, corner.y - size.y) + digit["hotspot"], alpha)


func _apply_settings_from_user() -> void:
	style = UserSettings.hud_theme_name(UserSettings.active().hud_bonus)
	sync()


## Posición del original llevada a esta vista.
func _at(object_name: String) -> Vector2:
	var at := position_of(_data, object_name)
	var safe := ScreenMode.safe_rect(view_size)
	if at.x < LEFT_GROUP_X:
		at.x += safe.position.x
	elif at.x > RIGHT_GROUP_X:
		at.x += safe.end.x - BASE_WIDTH
	else:
		at.x += floorf((view_size.x - BASE_WIDTH) / 2.0)
	return at


func _add_notice(out: Array[Dictionary], id: String, object_name: String,
		alpha := 1.0, with_plate := false) -> void:
	if alpha <= 0.0:
		return
	var image: Dictionary = _images[object_name]
	var tex: Texture2D = image["texture"]
	var at := _at(object_name)
	var rect := Rect2(at - image["hotspot"], tex.get_size())
	if with_plate and not _plate_spec.is_empty():
		var px := floori(rect.position.x) - NOTICE_PAD_X
		var py := floori(rect.position.y) - NOTICE_PAD_Y
		var pw := ceili(rect.size.x) + NOTICE_PAD_X * 2
		var ph := ceili(rect.size.y) + NOTICE_PAD_Y * 2
		var plate_rect := Rect2i(px, py, pw, ph)
		out.append({
			"id": id + "_plate",
			"tex": _plate_texture(plate_rect),
			"rect": Rect2(plate_rect),
			"mod": Color(1, 1, 1, alpha),
		})
	add_image(out, id, image, at, alpha)


func _plate_texture(area: Rect2i) -> Texture2D:
	if _plate_spec.is_empty():
		return null
	var key := "%d:%d:%d" % [area.size.x, area.size.y, posmod(area.position.x + area.position.y, 2)]
	if _plate_cache.has(key):
		return _plate_cache[key]
	var tex := ImageTexture.create_from_image(HudPlate.compose(area, _plate_spec))
	_plate_cache[key] = tex
	return tex


func _start_alpha() -> float:
	var ticks := _run.flight.ticks
	var steps := ticks - START_IN_TICK
	var shown := mini(steps * FADE_STEP, INVISIBLE)
	if ticks > START_OUT_TICK:
		shown = INVISIBLE - (ticks - START_OUT_TICK) * FADE_STEP
	return float(clampi(shown, 0, INVISIBLE)) / INVISIBLE


## B1 #104: aparece desde que se decide el fallo por tiempo.
func _time_over_alpha() -> float:
	if _run.ending != BonusRun.END_TIME:
		return 0.0
	return float(mini(_run.ending_ticks * FADE_STEP, INVISIBLE)) / INVISIBLE
