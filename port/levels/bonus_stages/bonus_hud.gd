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
## 'Active 12' del frame: el orbe junto a la cuenta.
const ORB_ICON_POS := Vector2(21, 44)
const RING_ICON_IMAGE := 2305
## El original tiene su contador de anillos oculto (B1 #298): va sobre los orbes.
const RING_ICON_POS := Vector2(21, 22)
const RINGS_CORNER := Vector2(60, 29)
## Transparencia de Fusion: 0 opaco, 128 invisible.
const INVISIBLE := 128
## Rótulo de inicio (B1 #115-#119): entra pasado el tick 160 y sale pasado el 260.
const START_IN_TICK := 160
const START_OUT_TICK := 260
const FADE_STEP := 8

var view_size := Vector2i.ZERO
var canvas: Canvas

var _run: BonusRun
var _data: Dictionary
var _digits: Array[Dictionary] = []
## Imágenes de los rótulos e iconos, por nombre de pieza.
var _images: Dictionary = {}
## Transparencia del aviso de fuera (B1 #284-#290).
var _off_course := INVISIBLE
var _drawn_state: Array = []


func _init() -> void:
	name = "BonusHud"
	layer = LAYER


## 'data' es la sección 'hud'; 'image_of' da {texture, hotspot} de una imagen.
## Carga aquí todo lo que se dibuja.
func setup(run: BonusRun, data: Dictionary, image_of: Callable, p_view_size: Vector2i) -> void:
	_run = run
	_data = data
	_digits = digit_images(data, image_of)
	for piece: String in ["Active 10", "Active 25", "Active 68", "Active 76",
			"Active 78", "Active 81"]:
		_images[piece] = image_of.call(int(data[piece]["images"][0]))
	_images["orb_icon"] = image_of.call(ORB_ICON_IMAGE)
	_images["ring_icon"] = image_of.call(RING_ICON_IMAGE)
	canvas = Canvas.new(blits)
	add_child(canvas)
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
	var state := [_run.blue_orbs, _run.rings, _run.score, _run.time_left,
			_run.combo.link_chain(), _start_alpha(), _off_course, _time_over_alpha()]
	if state != _drawn_state:
		_drawn_state = state
		canvas.queue_redraw()


func blits() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var safe := ScreenMode.safe_rect(view_size)
	var left := Vector2(safe.position.x, 0)
	add_image(out, "orb_icon", _images["orb_icon"], ORB_ICON_POS + left)
	add_number(out, "orbs", _digits, _run.blue_orbs, _at("blueorbs"))
	add_number(out, "quota", _digits, _run.quota, _at("finalmaskbonustime 2"))
	add_image(out, "ring_icon", _images["ring_icon"], RING_ICON_POS + left)
	add_number(out, "rings", _digits, _run.rings, RINGS_CORNER + left)
	_add_label(out, "score_label", "Active 76")
	add_number(out, "score", _digits, _run.score, _at("bonusscore"))
	_add_label(out, "hourglass", "Active 68")
	add_number(out, "clock", _digits, _run.time_left, _at("finalmaskmilli 2"))
	if _run.time_left < _C.BONUS_CLOCK_PADDED_BELOW_S:
		add_number(out, "clock_zero", _digits, 0, _at("finalmaskseconds 2"))
	if _run.combo.link_chain() > 0:
		_add_label(out, "chain_label", "Active 10")
		add_number(out, "chain", _digits, _run.combo.link_chain(), _at("linkchain"))
	_add_label(out, "start", "Active 25", _start_alpha())
	_add_label(out, "off_course", "Active 78",
			float(INVISIBLE - _off_course) / INVISIBLE)
	_add_label(out, "time_over", "Active 81", _time_over_alpha())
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


func _add_label(out: Array[Dictionary], id: String, object_name: String, alpha := 1.0) -> void:
	add_image(out, id, _images[object_name], _at(object_name), alpha)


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
