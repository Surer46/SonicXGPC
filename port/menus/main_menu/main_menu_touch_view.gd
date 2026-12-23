class_name MainMenuTouchView
extends Node2D
## Vista táctil del menú principal (A210): carrusel de medallones.
##
## Solo dibujo y gestos. Recibe las opciones visibles y la elegida, y avisa con
## señales: no cambia de escena, no suena y no decide qué está bloqueado.

signal option_focused(index: int)
## *_tapped avisa al tocar (para el sonido); las otras, al acabar el parpadeo.
signal option_tapped(index: int)
signal back_tapped
signal option_activated(index: int)
signal back_requested

const ZONE_DIR := "res://assets/ui/zonas/"
const SONIC_PATH := "res://assets/ui/personajes/sonic.png"
const SIGNPOST_PATH := "res://assets/final_fall/images/2437.png"
const SPEED_SHOES_PATH := "res://assets/ui/efectos/zapatillas.png"

## Imagen del medallón de cada opción: miniatura de zona y, encima, un icono
## (ruta de imagen o pieza de piezas.json). CONTINUE trae su miniatura en la opción.
const ART := {
	"start_game": {"zone": "final_fall"},
	"time_attack": {"zone": "palm_paradiso", "icon": SPEED_SHOES_PATH},
	"act_select": {"zone": "peak_panic"},
	"sound_test": {"zone": "cyber_city", "piece": "icono_reproducir"},
	"options": {"zone": "robotic_resort", "piece": "icono_engrane"},
	"quit": {"zone": "desert_dash", "icon": SIGNPOST_PATH},
}
const SONIC_OPTION_ID := "start_game"
const DEFAULT_ZONE := "final_fall"
const LABEL_LOCKED := "LOCKED"

const CENTER_RADIUS := 64
const SIDE_RADIUS := 38
const BACK_RADIUS := 19
## Separación entre centros: la de la maqueta, o menos para que quepan los rótulos.
const MAX_SPACING := 174
const MIN_SPACING := 104
const EDGE_MARGIN := 3
## Alturas medidas desde el borde de abajo del área segura.
const CENTER_FROM_BOTTOM := 138
const TITLE_FROM_BOTTOM := 50
const DOTS_FROM_BOTTOM := 12
const BACK_FROM_CORNER := 27
const HEADER_GAP := 2
## La cinta baja hacia la izquierda: cuánto baja cada vecino respecto al centro.
const LEFT_DROP := 24.0
const RIGHT_DROP := 2.0
const LABEL_DROP := 48
## Vecinos a más de esta distancia (en opciones) no se dibujan.
const VISIBLE_DISTANCE := 1.5
## Puntos de la cinta respecto al centro: alturas y, en separaciones, los codos.
const RIBBON_LEFT_Y := 74
const RIBBON_FLAT_Y := 30
const RIBBON_RIGHT_Y := -12
const RIBBON_LEFT_BEND := 0.49
const RIBBON_RIGHT_BEND := 0.52
## Radio desde el que Sonic se dibuja al doble, y cuánto baja (en radios).
const SONIC_BIG_RADIUS := 54
const SONIC_DROP := 0.4
const SONIC_SHIFT_X := 2

var missing_assets: Array[String] = []
## Igual que en las demás vistas táctiles (mando). Aquí no hay nada que añadir:
## el medallón del centro es estado y siempre se ve elegido.
var show_cursor := false

var _blink := TouchBlink.new()
var _options: Array[Dictionary] = []
## Por opción: {medal, art, sonic, locked_text, label}.
var _items: Array[Dictionary] = []
var _motion := CarouselMotion.new()
var _gesture := TouchGesture.new()
var _view := Vector2i.ZERO
var _safe := Rect2i()
var _header_bottom := 0
var _center := Vector2.ZERO
var _center_radius := CENTER_RADIUS
var _spacing := float(MAX_SPACING)
var _pressed_piece: TouchPiece = null

var _ribbon: TouchRibbon = null
var _medals_root: Node2D = null
var _title: TouchTitle = null
var _dots: TouchDots = null
var _back: TouchRoundButton = null


func _init() -> void:
	_ribbon = TouchRibbon.new()
	_ribbon.name = "Ribbon"
	add_child(_ribbon)
	_medals_root = Node2D.new()
	_medals_root.name = "Medals"
	add_child(_medals_root)
	_title = TouchTitle.new()
	_title.name = "Title"
	_title.set_align(UiText.Align.CENTER)
	add_child(_title)
	_dots = TouchDots.new()
	_dots.name = "Dots"
	add_child(_dots)
	_back = TouchRoundButton.new()
	_back.name = "Back"
	_back.set_radius(BACK_RADIUS)
	_back.set_icon("volver")
	add_child(_back)

	_gesture.pressed.connect(_on_pressed)
	_gesture.tapped.connect(_on_tapped)
	_gesture.drag_started.connect(_on_drag_started)
	_gesture.dragged.connect(_on_dragged)
	_gesture.drag_ended.connect(_on_drag_ended)
	_gesture.cancelled.connect(_on_cancelled)


## options: {id, label, locked[, thumbnail]} de las opciones visibles, en orden.
func set_options(options: Array[Dictionary], selected: int) -> void:
	cancel_gesture()
	_options = options.duplicate(true)
	for child in _medals_root.get_children():
		_medals_root.remove_child(child)
		child.free()
	_items.clear()
	for option in _options:
		_items.append(_build_item(option))
	_motion.configure(_options.size(), _spacing, selected)
	if _view == Vector2i.ZERO:
		_refresh()
	else:
		_apply_spacing()


func set_layout(view_size: Vector2i, header_bottom: int) -> void:
	var safe := ScreenMode.safe_rect(view_size)
	if view_size == _view and safe == _safe and header_bottom == _header_bottom:
		return
	cancel_gesture()
	_view = view_size
	_safe = safe
	_header_bottom = header_bottom

	@warning_ignore("integer_division")
	var cx := safe.position.x + safe.size.x / 2
	_center = Vector2(cx, safe.end.y - CENTER_FROM_BOTTOM)
	_center_radius = SIDE_RADIUS
	for radius in TouchAssets.sizes_of("medallon_aro_", "_normal"):
		if radius <= mini(CENTER_RADIUS, int(_center.y) - header_bottom - HEADER_GAP):
			_center_radius = maxi(_center_radius, radius)

	_title.position = Vector2(cx, safe.end.y - TITLE_FROM_BOTTOM)
	_dots.position = Vector2(cx, safe.end.y - DOTS_FROM_BOTTOM)
	_back.position = Vector2(safe.end - Vector2i(BACK_FROM_CORNER, BACK_FROM_CORNER))
	_apply_spacing()


## Muestra u oculta la vista; al cambiar, el gesto en curso se cancela.
func set_active(value: bool) -> void:
	if visible == value:
		return
	cancel_gesture()
	visible = value


## Cancela el gesto y el parpadeo en curso: la acción no ocurre.
func cancel_gesture() -> void:
	_gesture.cancel()
	_blink.cancel()


func handle_input(event: InputEvent) -> bool:
	if not visible:
		return false
	if _blink.is_running():
		return true
	return _gesture.handle_event(event)


## Mando (A221): izquierda y derecha giran el carrusel; aceptar hace lo mismo que
## tocar el medallón del centro.
func handle_pad(event: InputEvent) -> bool:
	if _blink.is_running() or _options.is_empty():
		return true
	if UiInput.is_back(event):
		back_tapped.emit()
		back_requested.emit()
		return true
	var target := _motion.target_index()
	var delta := -1 if UiInput.is_left(event) else (1 if UiInput.is_right(event) else 0)
	if delta != 0:
		var next := posmod(target + delta, _options.size())
		_motion.go_to(next)
		_refresh()
		option_focused.emit(next)
		return true
	if not UiInput.is_accept(event):
		return false
	_tap_medal(target)
	return true


## La opción del centro se abre (si no está bloqueada).
func _tap_medal(index: int) -> void:
	if bool(_options[index]["locked"]):
		return
	option_tapped.emit(index)
	_blink.start([medal(index)], func() -> void: option_activated.emit(index))


## El cursor del mando sigue a la elegida desde la pantalla.
func set_cursor(index: int) -> void:
	_motion.go_to(index)
	_refresh()


func advance(delta: float) -> void:
	_gesture.advance(delta)
	if _motion.advance(delta):
		_refresh()
	_blink.advance(delta)


func _process(delta: float) -> void:
	advance(delta)


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_PAUSED, NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT, \
		NOTIFICATION_WM_WINDOW_FOCUS_OUT, NOTIFICATION_EXIT_TREE:
			cancel_gesture()


func selected_index() -> int:
	return _motion.target_index()


## Opción que ahora mismo ocupa el centro (cambia mientras se arrastra).
func center_index() -> int:
	if _options.is_empty():
		return -1
	return clampi(roundi(_motion.position_index()), 0, _options.size() - 1)


func medal(index: int) -> TouchMedal:
	return _items[index]["medal"]


func label_node(index: int) -> UiText:
	return _items[index]["label"]


func locked_node(index: int) -> UiText:
	return _items[index]["locked_text"]


func art_node(index: int) -> Sprite2D:
	return _items[index]["art"]


func sonic_node(index: int) -> Sprite2D:
	return _items[index]["sonic"]


func title_node() -> TouchTitle:
	return _title


func dots_node() -> TouchDots:
	return _dots


func back_button() -> TouchRoundButton:
	return _back


## Todo lo legible o tocable que se ve.
func occupied_rects() -> Array[Rect2]:
	var out: Array[Rect2] = []
	if not visible:
		return out
	for item in _items:
		var item_medal: TouchMedal = item["medal"]
		if item_medal.visible:
			out.append(_placed(item_medal))
		var label: UiText = item["label"]
		if label.visible:
			out.append(_text_rect(label))
	out.append(_placed(_title))
	out.append(_placed(_dots))
	out.append(_placed(_back))
	return out


func _apply_spacing() -> void:
	var widest := 0
	for option in _options:
		widest = maxi(widest, UiText.text_width(str(option["label"])))
	@warning_ignore("integer_division")
	var room := _safe.size.x / 2 - widest / 2 - EDGE_MARGIN
	_spacing = float(clampi(room, MIN_SPACING, MAX_SPACING))
	_motion.configure(_options.size(), _spacing, _motion.target_index())

	_ribbon.set_points(PackedVector2Array([
		Vector2(0, _center.y + RIBBON_LEFT_Y),
		Vector2(roundf(_center.x - _spacing * RIBBON_LEFT_BEND), _center.y + RIBBON_FLAT_Y),
		Vector2(roundf(_center.x + _spacing * RIBBON_RIGHT_BEND), _center.y + RIBBON_FLAT_Y),
		Vector2(_view.x, _center.y + RIBBON_RIGHT_Y),
	]))
	_refresh()


func _build_item(option: Dictionary) -> Dictionary:
	var id := str(option["id"])
	var art_def: Dictionary = ART.get(id, {})
	var zone := str(option.get("thumbnail", ""))
	if zone == "":
		zone = ZONE_DIR + str(art_def.get("zone", DEFAULT_ZONE)) + ".png"

	var item_medal := TouchMedal.new()
	item_medal.name = "Medal_%s" % id
	item_medal.set_image(_load_texture(zone))
	item_medal.set_locked(bool(option["locked"]))
	_medals_root.add_child(item_medal)

	var icon: Texture2D = null
	if art_def.has("icon"):
		icon = _load_texture(str(art_def["icon"]))
	elif art_def.has("piece"):
		icon = TouchAssets.texture(str(art_def["piece"]))
	var art := _make_sprite(item_medal, "Art", icon)
	var sonic := _make_sprite(
		item_medal, "Sonic", _load_texture(SONIC_PATH) if id == SONIC_OPTION_ID else null
	)

	var locked_text := UiText.new()
	locked_text.name = "Locked"
	locked_text.text = LABEL_LOCKED
	locked_text.align = UiText.Align.CENTER
	locked_text.position = Vector2(0, -UiStyle.glyph_height())
	locked_text.visible = bool(option["locked"])
	item_medal.add_child(locked_text)

	var label := UiText.new()
	label.name = "Label_%s" % id
	label.text = str(option["label"])
	label.align = UiText.Align.CENTER
	_medals_root.add_child(label)

	return {
		"medal": item_medal, "art": art, "sonic": sonic,
		"locked_text": locked_text, "label": label,
	}


## Coloca medallones, rótulos, título y puntos según la posición del carrusel.
func _refresh() -> void:
	var middle := center_index()
	for i in _items.size():
		var item: Dictionary = _items[i]
		var t := float(i) - _motion.position_index()
		var drop := minf(-t, 1.0) * LEFT_DROP if t < 0.0 else minf(t, 1.0) * RIGHT_DROP
		var at := (_center + Vector2(t * _spacing, drop)).round()
		var item_medal: TouchMedal = item["medal"]
		item_medal.position = at
		item_medal.set_radius(roundi(lerpf(SIDE_RADIUS, _center_radius, _motion.proximity(i))))
		item_medal.set_selected(i == middle)
		item_medal.visible = absf(t) < VISIBLE_DISTANCE
		_place_art(item, item_medal, bool(_options[i]["locked"]))

		var label: UiText = item["label"]
		label.position = at + Vector2(0, LABEL_DROP)
		# El rótulo de un vecino no se enseña cortado.
		label.visible = i != middle and item_medal.visible \
			and Rect2(_safe).encloses(_text_rect(label))

	if middle >= 0:
		_title.set_text(str(_options[middle]["label"]))
		_title.set_silver(bool(_options[middle]["locked"]))
	_dots.set_dots(_options.size(), middle)


func _place_art(item: Dictionary, item_medal: TouchMedal, locked: bool) -> void:
	var radius := item_medal.radius()
	var sink := Vector2(0, TouchMedal.PRESS_SINK if item_medal.is_pressed() else 0.0)
	var tint := TouchMedal.LOCKED_IMAGE if locked else Color.WHITE
	var art: Sprite2D = item["art"]
	art.visible = not locked
	if art.texture != null and art.visible:
		var side := maxi(art.texture.get_width(), art.texture.get_height())
		@warning_ignore("integer_division")
		var k := maxi(1, radius / side)
		art.scale = Vector2(k, k)
		art.position = sink - (art.texture.get_size() * k / 2.0).floor()
		art.modulate = tint
	var sonic: Sprite2D = item["sonic"]
	sonic.visible = not locked
	if sonic.texture != null and sonic.visible:
		var k := 2 if radius >= SONIC_BIG_RADIUS else 1
		sonic.scale = Vector2(k, k)
		var middle := Vector2(SONIC_SHIFT_X, roundf(radius * SONIC_DROP))
		sonic.position = sink + middle - (sonic.texture.get_size() * k / 2.0).floor()
		sonic.modulate = tint


func _piece_at(pos: Vector2) -> TouchPiece:
	if _back.hit_rect().has_point(pos):
		return _back
	# Primero el del centro, que es el que está delante.
	var middle := center_index()
	if middle >= 0 and medal(middle).hit_rect().has_point(pos):
		return medal(middle)
	for i in _items.size():
		if medal(i).visible and medal(i).hit_rect().has_point(pos):
			return medal(i)
	return null


func _set_pressed_piece(piece: TouchPiece) -> void:
	if _pressed_piece != null and is_instance_valid(_pressed_piece):
		_pressed_piece.set_pressed(false)
	_pressed_piece = piece
	if _pressed_piece != null:
		_pressed_piece.set_pressed(true)
	_refresh()


func _on_pressed(pos: Vector2) -> void:
	_set_pressed_piece(_piece_at(pos))


func _on_tapped(pos: Vector2) -> void:
	var piece := _piece_at(pos)
	_set_pressed_piece(null)
	if piece == null:
		return
	if piece == _back:
		back_tapped.emit()
		_blink.start([_back], func() -> void: back_requested.emit())
		return
	for i in _items.size():
		if medal(i) != piece:
			continue
		if i == _motion.target_index():
			_tap_medal(i)
		else:
			_motion.go_to(i)
			option_focused.emit(i)
		return


func _on_drag_started(_pos: Vector2) -> void:
	_set_pressed_piece(null)
	_motion.begin_drag()


func _on_dragged(delta: Vector2) -> void:
	_motion.drag(delta.x)
	_refresh()


func _on_drag_ended(velocity: Vector2) -> void:
	var before := _motion.target_index()
	_motion.end_drag(velocity.x)
	if _motion.target_index() != before:
		option_focused.emit(_motion.target_index())


## Un gesto cancelado no cambia la opción elegida.
func _on_cancelled() -> void:
	_motion.go_to(_motion.target_index())
	_set_pressed_piece(null)


func _load_texture(path: String) -> Texture2D:
	if not ResourceLoader.exists(path):
		missing_assets.append(path)
		push_error("MainMenuTouchView: falta la imagen %s" % path)
		return null
	return load(path) as Texture2D


static func _make_sprite(parent: Node, node_name: String, tex: Texture2D) -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.name = node_name
	sprite.centered = false
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.texture = tex
	parent.add_child(sprite)
	return sprite


static func _placed(piece: TouchPiece) -> Rect2:
	var rect := piece.logical_rect()
	rect.position += piece.position
	return rect


static func _text_rect(text_node: UiText) -> Rect2:
	return Rect2(
		text_node.position + Vector2(text_node.align_offset_x(), 0),
		Vector2(UiText.text_width(text_node.text), UiStyle.glyph_height() + 2 * UiStyle.TEXT_BOX_PAD)
	)
