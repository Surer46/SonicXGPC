class_name BonusSelectView
extends Node2D
## Dibujo del selector de fases de bonus (frame 5): lee BonusSelect y los datos
## de select.json y no los modifica. Todo lo que pinta sale de blits(); las siete
## casillas son piezas táctiles aparte para que puedan parpadear.

## Ancho de vista para el que está compuesto el frame.
const BASE_WIDTH := 427
## Corrimiento de todo lo que no es fondo en pantalla panorámica (C #58). Las
## posiciones del .mfa están centradas en 320.
const WIDE_SHIFT := 50
## Una fase sin su esmeralda: el original no tiene dibujo propio, se oscurece.
const LOCKED_MODULATE := Color(0.25, 0.25, 0.25)
## Aspecto encendido del parpadeo al tocar.
const LIT_MODULATE := Color(2.2, 2.2, 2.2)
## El frame mide menos de alto que la vista: la franja de debajo sigue con el
## blanco del borde inferior de Parallaxer 3.
const BOTTOM_STRIP_COLOR := Color(248 / 255.0, 252 / 255.0, 248 / 255.0)
## Objeto cuyo cuadro lo elige el cursor (C #5, acción 87).
const CURSOR_BACKGROUND := "Parallaxer"
## Récord que enseña cada contador (C #6).
const RECORD_OF := {"bestlink": "best_link", "bestscore": "best_score", "bestorbs": "best_orbs"}


## Casilla de una fase.
class EmeraldSlot extends TouchPiece:
	var texture: Texture2D
	var hotspot := Vector2.ZERO
	var available := false

	func logical_rect() -> Rect2:
		return Rect2(-hotspot, texture.get_size())

	func blits() -> Array[Dictionary]:
		var mod := Color.WHITE if available else LOCKED_MODULATE
		if shows_chosen(false):
			mod = LIT_MODULATE
		var out: Array[Dictionary] = []
		add_blit(out, texture, logical_rect(), Rect2(), mod)
		return out


var view_size := Vector2i.ZERO
## Sin cursor en la vista táctil: no hay nada elegido de forma permanente.
var cursor_visible := true:
	set(value):
		if cursor_visible != value:
			cursor_visible = value
			queue_redraw()

var _select: BonusSelect
var _data: Dictionary
var _images: Dictionary = {}
## Un píxel blanco para pintar rectángulos lisos como un blit más.
var _pixel: ImageTexture
var _slots: Array[EmeraldSlot] = []
var _character := ""
var _blink := TouchBlink.new()
var _tick := 0


## 'data' es select.json; 'character' es PhysicsConstants.CHARACTER_*.
func setup(select: BonusSelect, data: Dictionary, character: int, p_view_size: Vector2i) -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_select = select
	_data = data
	var pixel := Image.create(1, 1, false, Image.FORMAT_RGBA8)
	pixel.fill(Color.WHITE)
	_pixel = ImageTexture.create_from_image(pixel)
	_character = {
		PhysicsConstants.CHARACTER_SONIC: "sonic",
		PhysicsConstants.CHARACTER_TAILS: "tails",
		PhysicsConstants.CHARACTER_KNUCKLES: "knuckles",
	}[character]
	for key: String in data["images"]:
		var info: Dictionary = data["images"][key]
		var hotspot: Array = info["hotspot"]
		_images[int(key)] = {
			"texture": load("res://" + str(info["path"]).trim_prefix("port/")),
			"hotspot": Vector2(hotspot[0], hotspot[1]),
		}
	for object: Dictionary in data["objects"]:
		if object["kind"] != "emerald_slot":
			continue
		var slot := EmeraldSlot.new()
		var image: Dictionary = _images[int(object["animations"]["0"][0]["handle"])]
		slot.texture = image["texture"]
		slot.hotspot = image["hotspot"]
		slot.available = select.is_available(int(object["slot"]))
		slot.set_meta("base", Vector2(object["x"], object["y"]))
		add_child(slot)
		_slots.append(slot)
	resize(p_view_size)


func resize(p_view_size: Vector2i) -> void:
	view_size = p_view_size
	for slot in _slots:
		slot.position = slot.get_meta("base") + Vector2(shift_x(), 0)
	queue_redraw()


## Corrimiento horizontal de la composición: centrada en vistas más anchas que la
## base y, en la de 320, las posiciones originales.
func shift_x() -> int:
	return maxi(0, WIDE_SHIFT + floori((view_size.x - BASE_WIDTH) / 2.0))


## Un tick fijo: fondos, animaciones y parpadeo.
func step() -> void:
	_tick += 1
	_blink.advance(1.0 / Engine.physics_ticks_per_second)
	queue_redraw()


func blink(slot: int) -> void:
	_blink.start([_slots[slot]], func() -> void: pass)


func is_blinking() -> bool:
	return _blink.is_running()


## Casilla (0..6) bajo un punto de la vista, o -1.
func slot_at(pos: Vector2) -> int:
	for i in _slots.size():
		if _slots[i].hit_rect().has_point(pos):
			return i
	return -1


func slot_piece(slot: int) -> TouchPiece:
	return _slots[slot]


## Lo que pinta esta vista, sin las casillas: {tex, rect, mod}, de atrás adelante.
func blits() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var overlays: Array[Dictionary] = []
	var drawn_backgrounds: Array[String] = []
	for object: Dictionary in _data["objects"]:
		var object_name := str(object["object"])
		if int(object["layer"]) == 0:
			if not object.has("speed_x"):
				overlays.append(object)
			elif not drawn_backgrounds.has(object_name):
				drawn_backgrounds.append(object_name)
				_add_background(out, object)
	_add_bottom_strip(out)
	for object in overlays:
		var alpha := (128.0 - float(object["ink_effect_param"])) / 128.0
		_add_image(out, int(object["animations"]["0"][0]["handle"]),
				Vector2(object["x"], object["y"]), Color(1, 1, 1, alpha))
	for object: Dictionary in _data["objects"]:
		if int(object["layer"]) == 1:
			_add_object(out, object)
	return out


func _draw() -> void:
	if _data.is_empty():
		return
	var rgb: Array = _data["frame"]["background_color"]
	draw_rect(Rect2(Vector2.ZERO, view_size), Color8(int(rgb[0]), int(rgb[1]), int(rgb[2])))
	for blit in blits():
		draw_texture_rect(blit["tex"], blit["rect"], false, blit["mod"])


## Las copias del .mfa dan el periodo (la distancia entre las dos); se repiten
## hasta cubrir el ancho de la vista.
func _add_background(out: Array[Dictionary], object: Dictionary) -> void:
	var object_name := str(object["object"])
	var period := 0
	for other: Dictionary in _data["objects"]:
		if other["object"] == object_name:
			period = maxi(period, absi(int(other["x"]) - int(object["x"])))
	var frames: Array = object["animations"]["0"]
	var index := maxi(_select.cursor, 0) if object_name == CURSOR_BACKGROUND else 0
	var image := int(frames[index]["handle"])
	var origin := _origin_of(object_name)
	var x := posmod(floori(origin.x + float(object["speed_x"]) * _tick), period) - period * 2
	while x < view_size.x:
		_add_image(out, image, Vector2(x, origin.y))
		x += period


func _add_bottom_strip(out: Array[Dictionary]) -> void:
	var top := int(_data["frame"]["height"])
	if view_size.y > top:
		out.append({
			"tex": _pixel,
			"rect": Rect2(0, top, view_size.x, view_size.y - top),
			"mod": BOTTOM_STRIP_COLOR,
			"image": -1,
		})


## La copia de la izquierda.
func _origin_of(object_name: String) -> Vector2:
	var origin := Vector2(INF, 0)
	for object: Dictionary in _data["objects"]:
		if object["object"] == object_name and float(object["x"]) < origin.x:
			origin = Vector2(object["x"], object["y"])
	return origin


func _add_object(out: Array[Dictionary], object: Dictionary) -> void:
	var at := Vector2(object["x"] + shift_x(), object["y"])
	match str(object["kind"]):
		"label":
			_add_image(out, _frame(object["animations"]["0"]), at)
		"portrait":
			var anim := str(int(object["character_animations"][_character]))
			_add_image(out, _frame(object["animations"][anim]), at)
		"cursor":
			if cursor_visible and _select.cursor >= 0:
				var slot: Dictionary = _data["cursor_slots"][_select.cursor]
				_add_image(out, _frame(object["animations"]["0"]),
						Vector2(slot["x"] + shift_x(), slot["y"]))
		"emerald_preview":
			if _select.cursor >= 0:
				_add_image(out, _frame(object["animations"][str(_select.cursor)]), at)
		"counter":
			if _select.cursor >= 0:
				var record: int = int(_select.records_of(_select.cursor).get(
						RECORD_OF[object["object"]], 0))
				_add_number(out, object["animations"]["0"], record, at)


## Contador de Fusion: su posición es la esquina inferior derecha; los diez
## primeros cuadros son las cifras.
func _add_number(out: Array[Dictionary], digits: Array, value: int, corner: Vector2) -> void:
	var text := str(maxi(value, 0))
	var x := corner.x
	for i in range(text.length() - 1, -1, -1):
		var image := int(digits[text.unicode_at(i) - "0".unicode_at(0)]["handle"])
		var size: Vector2 = _images[image]["texture"].get_size()
		x -= size.x
		_add_image(out, image, Vector2(x, corner.y - size.y))


## Cuadro de una animación de Fusion: avanza speed/100 cuadros por tick.
func _frame(frames: Array) -> int:
	@warning_ignore("integer_division")
	var index := _tick * int(frames[0]["speed"]) / 100
	return int(frames[index % frames.size()]["handle"])


func _add_image(out: Array[Dictionary], image: int, at: Vector2, mod := Color.WHITE) -> void:
	var info: Dictionary = _images[image]
	var texture: Texture2D = info["texture"]
	out.append({
		"tex": texture,
		"rect": Rect2(at - info["hotspot"], texture.get_size()),
		"mod": mod,
		"image": image,
	})
