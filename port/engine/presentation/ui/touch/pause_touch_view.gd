class_name PauseTouchView
extends Node2D
## Vista táctil de la pausa (A211): placas a la izquierda, la partida congelada
## en un marco inclinado a la derecha y la ventana de confirmación.
##
## Solo dibujo y gestos. PauseMenu le pasa lo que hay que enseñar (show_state) y
## recibe señales: aquí no se decide qué está bloqueado ni se cambia de estado.

## *_tapped avisa al tocar (para el sonido); *_activated, al acabar el parpadeo.
signal option_tapped(id: String)
signal answer_tapped(yes: bool)
signal option_activated(id: String)
signal answer_activated(yes: bool)
signal close_finished
## El cursor del mando se movió (A221).
signal option_focused(id: String)

## HIDDEN: fuera de uso. CAPTURING: espera la imagen de la partida.
enum Phase { HIDDEN, CAPTURING, OPENING, SHOWN, CLOSING }

const OPEN_TIME := 0.35
const CLOSE_TIME := 0.25
## Retraso de cada placa respecto a la anterior.
const PLATE_DELAY := 0.035

const PLATE_WIDTH := 196
const PLATE_MIN_WIDTH := 144
const PLATE_HEIGHT := 31
const PLATE_MARGIN := 10
const PLATE_STAGGER := 2
const SELECT_SHIFT := 6
## Alturas desde el borde de arriba del área segura: primera y última placa.
const PLATES_TOP := 38
const PLATES_SPAN := 148
const TITLE_TOP := 4

const MINI_MIN_WIDTH := 80
const MINI_MAX_WIDTH := 232
const MINI_GAP := 10
const MINI_EDGE := 8
const MINI_CENTER_Y := 114
## Alto de cada lado respecto al alto sin inclinar, y subida del conjunto.
const LEFT_SIDE := 0.885
const RIGHT_SIDE := 1.115
const PLACE_GAP := 10
const PLACE_LINE := 11
const PLACE_SPACE := "  "

var title_texture_path := ""
## () -> Image de la partida congelada. Vacío: se lee la pantalla una vez.
var snapshot_source: Callable = Callable()
## true: enseña la opción elegida (mando). Con el dedo no hay selección fija.
var show_cursor := false:
	set(value):
		show_cursor = value
		if _background != null:
			_apply()

var _blink := TouchBlink.new()
var _phase: Phase = Phase.HIDDEN
var _clock := 0.0
var _view := Vector2i.ZERO
var _safe := Rect2i()
var _snapshot_taken := false
var _animate_after_capture := false

var _rows: Array[String] = []
var _enabled: Dictionary = {}
var _selected := ""
var _confirm := false
var _confirm_yes := false
var _place: Array[String] = []

var _plate_width := PLATE_WIDTH
var _quad := PackedVector2Array()
var _place_region := Rect2()

var _gesture := TouchGesture.new()
var _pressed: Array[TouchPiece] = []

var _background: MenuBackground = null
var _title: Sprite2D = null
var _image: TiltedImage = null
var _place_root: Node2D = null
var _plates: Dictionary = {}
var _labels: Dictionary = {}
var _overlay: TouchConfirm = null


func _init() -> void:
	name = "TouchPause"
	visible = false
	_gesture.pressed.connect(_on_pressed)
	_gesture.tapped.connect(_on_tapped)
	_gesture.drag_started.connect(func(_pos: Vector2) -> void: _release_pressed())
	_gesture.cancelled.connect(_release_pressed)


func phase() -> Phase:
	return _phase


func is_active() -> bool:
	return _phase != Phase.HIDDEN


func set_layout(view_size: Vector2i) -> void:
	_build()
	var safe := ScreenMode.safe_rect(view_size)
	if view_size == _view and safe == _safe:
		return
	_cancel_interaction()
	_view = view_size
	_safe = safe
	_background.view_size = view_size
	_apply()


## rows: ids en orden; labels y enabled por id; place: líneas de zona y acto.
func show_state(rows: Array[String], labels: Dictionary, enabled: Dictionary, selected: String,
		place: Array[String]) -> void:
	_build()
	_rows = rows.duplicate()
	_enabled = enabled.duplicate()
	_selected = selected
	_place = place.duplicate()
	_confirm = false
	for id: String in labels:
		_add_row(id, str(labels[id]))
	_apply()


func show_confirm(title: String, hint: String, yes_selected: bool) -> void:
	_build()
	if not _confirm:
		_gesture.cancel()
	_confirm = true
	_confirm_yes = yes_selected
	_overlay.set_texts(title, hint)
	_apply()


## Pone la vista en uso. Con animate, la partida pasa de pantalla completa al
## marco; si no, aparece ya colocada. La imagen se toma una sola vez.
func activate(animate: bool) -> void:
	if _phase != Phase.HIDDEN:
		return
	_build()
	_animate_after_capture = animate
	if _snapshot_taken:
		_start()
	elif snapshot_source.is_valid():
		_use_snapshot(snapshot_source.call() as Image)
	elif DisplayServer.get_name() == "headless" or not is_inside_tree():
		_use_snapshot(null)
	else:
		# Hasta que se dibuje un cuadro sin la pausa no se enseña nada.
		_phase = Phase.CAPTURING
		RenderingServer.frame_post_draw.connect(_on_frame_drawn, CONNECT_ONE_SHOT)


func deactivate() -> void:
	_cancel_capture()
	_cancel_interaction()
	_phase = Phase.HIDDEN
	visible = false


## Olvida la imagen: la siguiente apertura toma otra.
func forget_snapshot() -> void:
	_snapshot_taken = false
	if _image != null:
		_image.set_texture(null)


## Recorrido de salida. false si no hay nada que animar.
func play_close() -> bool:
	if _phase != Phase.OPENING and _phase != Phase.SHOWN:
		return false
	_cancel_interaction()
	# Cerrando a media entrada, se vuelve desde donde estaba.
	_clock = CLOSE_TIME * (minf(_clock / OPEN_TIME, 1.0) if _phase == Phase.OPENING else 1.0)
	_phase = Phase.CLOSING
	_apply()
	return true


func advance(delta: float) -> void:
	_gesture.advance(delta)
	match _phase:
		Phase.OPENING:
			_clock += delta
			if _clock >= OPEN_TIME:
				_phase = Phase.SHOWN
			_apply()
		Phase.CLOSING:
			_clock -= delta
			if _clock > 0.0:
				_apply()
				return
			deactivate()
			close_finished.emit()
	# Al final: la acción puede empezar la salida, que corre desde el cuadro siguiente.
	_blink.advance(delta)


func is_blinking() -> bool:
	return _blink.is_running()


func _cancel_interaction() -> void:
	_gesture.cancel()
	_blink.cancel()


func _process(delta: float) -> void:
	advance(delta)


func handle_input(event: InputEvent) -> bool:
	if _phase != Phase.SHOWN:
		return false
	if _blink.is_running():
		return true
	return _gesture.handle_event(event)


## Mando (A221): arriba y abajo recorren las placas en el orden en que se ven;
## aceptar hace lo mismo que tocar la elegida.
func handle_pad(event: InputEvent) -> bool:
	if _phase != Phase.SHOWN or _blink.is_running():
		return true
	var vertical := -1 if UiInput.is_up(event) else (1 if UiInput.is_down(event) else 0)
	if _confirm:
		if UiInput.is_accept(event):
			_tap_answer(_confirm_yes)
		return true
	if vertical != 0:
		var usable := _rows.filter(
			func(id: String) -> bool: return bool(_enabled.get(id, true))
		)
		option_focused.emit(usable[posmod(usable.find(_selected) + vertical, usable.size())])
	elif UiInput.is_accept(event):
		_tap_option(_selected)
	return true


func _tap_answer(yes: bool) -> void:
	answer_tapped.emit(yes)
	_blink.start([_overlay.plate(yes)], func() -> void: answer_activated.emit(yes), _apply)


func _tap_option(id: String) -> void:
	option_tapped.emit(id)
	_blink.start([_plates[id]], func() -> void: option_activated.emit(id), _apply)


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_WM_WINDOW_FOCUS_OUT, \
		NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_EXIT_TREE:
			_cancel_interaction()


func plate(id: String) -> TouchPlate:
	return _plates.get(id) as TouchPlate


func answer_plate(yes: bool) -> TouchPlate:
	return _overlay.plate(yes) if _overlay != null else null


func image_node() -> TiltedImage:
	return _image


func background() -> MenuBackground:
	return _background


func plate_hit_rect(id: String) -> Rect2:
	var piece := plate(id)
	return piece.hit_rect() if piece != null and piece.visible else Rect2()


func answer_hit_rect(yes: bool) -> Rect2:
	return _overlay.hit_rect(yes) if _confirm else Rect2()


func thumbnail_rect() -> Rect2:
	return _image.bounds() if _image != null else Rect2()


func place_rects() -> Array[Rect2]:
	var out: Array[Rect2] = []
	for node in _place_root.get_children():
		var text := node as UiText
		if text.visible:
			out.append(Rect2(text.position + Vector2(text.align_offset_x(), 0),
					Vector2(UiText.text_width(text.text), UiStyle.glyph_height() + 2 * UiStyle.TEXT_BOX_PAD)))
	return out


func place_texts() -> Array[String]:
	var out: Array[String] = []
	for node in _place_root.get_children():
		if (node as UiText).visible:
			out.append((node as UiText).text)
	return out


func occupied_rects() -> Array[Rect2]:
	var out: Array[Rect2] = []
	if not visible or _phase == Phase.HIDDEN:
		return out
	if _confirm:
		var panel := _overlay.panel_rect()
		if panel.has_area():
			out.append(panel)
		return out
	if _title != null and _title.visible and _title.texture != null:
		out.append(Rect2(_title.position, _title.texture.get_size()))
	for id: String in _rows:
		var rect := plate_hit_rect(id)
		if rect.has_area():
			out.append(rect)
	var thumb := thumbnail_rect()
	if thumb.has_area():
		out.append(thumb)
	out.append_array(place_rects())
	return out


func _on_frame_drawn() -> void:
	if _phase != Phase.CAPTURING:
		return
	_use_snapshot(get_viewport().get_texture().get_image())


func _cancel_capture() -> void:
	if RenderingServer.frame_post_draw.is_connected(_on_frame_drawn):
		RenderingServer.frame_post_draw.disconnect(_on_frame_drawn)


func _use_snapshot(image: Image) -> void:
	_snapshot_taken = true
	_image.set_texture(ImageTexture.create_from_image(image) if image != null else null)
	_start()


func _start() -> void:
	_phase = Phase.OPENING if _animate_after_capture else Phase.SHOWN
	_clock = 0.0
	visible = true
	_apply()


func _build() -> void:
	if _background != null:
		return
	_background = MenuBackground.new()
	_background.name = "Background"
	add_child(_background)
	_background.setup()
	_title = Sprite2D.new()
	_title.name = "Title"
	_title.centered = false
	_title.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if title_texture_path != "" and ResourceLoader.exists(title_texture_path):
		_title.texture = load(title_texture_path) as Texture2D
	add_child(_title)
	_image = TiltedImage.new()
	_image.name = "Thumbnail"
	add_child(_image)
	_place_root = _group("Place")
	_group("Plates")
	_overlay = TouchConfirm.new()
	add_child(_overlay)


func _group(node_name: String) -> Node2D:
	var node := Node2D.new()
	node.name = node_name
	add_child(node)
	return node


func _text(parent: Node, value: String) -> UiText:
	var text := UiText.new()
	text.align = UiText.Align.CENTER
	text.text = value
	parent.add_child(text)
	return text


## CONTINUE lleva las letras grandes; las demás, la fuente de menú.
func _add_row(id: String, value: String) -> void:
	if _plates.has(id):
		return
	var parent := get_node("Plates")
	var piece := TouchPlate.new()
	piece.name = "Plate_%s" % id
	parent.add_child(piece)
	_plates[id] = piece
	var label: Node2D
	if id == "continue":
		var title := TouchTitle.new()
		title.set_align(UiText.Align.CENTER)
		title.set_text(value)
		parent.add_child(title)
		label = title
	else:
		label = _text(parent, value)
	label.name = "Label_%s" % id
	_labels[id] = label


func _apply() -> void:
	if _view == Vector2i.ZERO:
		return
	_measure()
	var progress := 1.0
	var duration := OPEN_TIME
	if _phase == Phase.OPENING or _phase == Phase.CLOSING:
		duration = OPEN_TIME if _phase == Phase.OPENING else CLOSE_TIME
		progress = clampf(_clock / duration, 0.0, 1.0)
	_apply_image(_ease(progress))
	_apply_plates(progress)
	_apply_place(progress >= 1.0)
	_apply_confirm()
	if _title.texture != null:
		@warning_ignore("integer_division")
		var cx := _safe.position.x + _safe.size.x / 2
		_title.position = Vector2(cx - _title.texture.get_width() / 2.0,
				_safe.position.y + TITLE_TOP).floor()


static func _ease(t: float) -> float:
	return 1.0 - (1.0 - t) * (1.0 - t)


## Se reduce la miniatura antes que las placas.
func _measure() -> void:
	var fixed := PLATE_MARGIN + 4 * PLATE_STAGGER + SELECT_SHIFT
	var right := _safe.end.x - MINI_EDGE
	var room := right - (_safe.position.x + fixed + PLATE_WIDTH + MINI_GAP)
	_plate_width = PLATE_WIDTH
	if room < MINI_MIN_WIDTH:
		_plate_width = maxi(PLATE_MIN_WIDTH, PLATE_WIDTH - ceili((MINI_MIN_WIDTH - room) / 4.0) * 4)
	var left := _safe.position.x + fixed + _plate_width + MINI_GAP
	var width := clampi(right - left, 0, MINI_MAX_WIDTH)
	var x0 := floorf(left + (right - left - width) / 2.0)
	var x1 := x0 + width
	var height := width * float(_view.y) / _view.x
	var cy := float(_safe.position.y + MINI_CENTER_Y)
	_quad = PackedVector2Array([
		Vector2(x0, roundf(cy - height * LEFT_SIDE / 2.0)),
		Vector2(x1, roundf(cy - height * RIGHT_SIDE / 2.0)),
		Vector2(x1, roundf(cy + height * RIGHT_SIDE / 2.0)),
		Vector2(x0, roundf(cy + height * LEFT_SIDE / 2.0)),
	])
	_place_region = Rect2(left - MINI_GAP / 2.0, _quad[2].y + PLACE_GAP,
			_safe.end.x - left + MINI_GAP / 2.0, 0)


func _apply_image(t: float) -> void:
	var full := PackedVector2Array([
		Vector2.ZERO, Vector2(_view.x, 0), Vector2(_view), Vector2(0, _view.y),
	])
	var quad := PackedVector2Array()
	for i in 4:
		quad.append(full[i].lerp(_quad[i], t))
	_image.set_quad(quad)


func _apply_plates(progress: float) -> void:
	for id: String in _plates:
		(_plates[id] as TouchPlate).visible = _rows.has(id)
		(_labels[id] as Node2D).visible = _rows.has(id)
	var count := _rows.size()
	var step := float(PLATES_SPAN) / maxi(1, count - 1)
	var slide := float(_safe.position.x + PLATE_MARGIN + _plate_width + 4 * PLATE_STAGGER + SELECT_SHIFT)
	var duration := CLOSE_TIME if _phase == Phase.CLOSING else OPEN_TIME
	var span := duration - PLATE_DELAY * 4
	for i in count:
		var id := _rows[i]
		var selected := id == _selected
		var enabled := bool(_enabled.get(id, true))
		var local := progress
		if progress < 1.0:
			local = clampf((progress * duration - i * PLATE_DELAY) / span, 0.0, 1.0)
		var piece: TouchPlate = _plates[id]
		var lit := _blink.lit_for(piece)
		var chosen := lit or (show_cursor and selected)
		var x := _safe.position.x + PLATE_MARGIN + (count - 1 - i) * PLATE_STAGGER
		# Solo el cursor del mando saca la placa; el parpadeo no la mueve.
		x += SELECT_SHIFT if show_cursor and selected else 0
		var at := Vector2(roundf(x - (1.0 - _ease(local)) * slide),
				roundf(_safe.position.y + PLATES_TOP + i * step))
		piece.set_size(_plate_width, PLATE_HEIGHT)
		piece.position = at
		if not enabled:
			piece.set_state(TouchPlate.State.LOCKED)
		else:
			piece.set_state(TouchPlate.State.SELECTED if show_cursor and selected else TouchPlate.State.NORMAL)
		var height := piece.logical_rect().size.y
		var label: Node2D = _labels[id]
		if label is TouchTitle:
			var title := label as TouchTitle
			title.set_silver(not (show_cursor or lit))
			title.position = at + Vector2(floorf(_plate_width / 2.0),
					floorf((height - title.logical_rect().size.y) / 2.0))
		else:
			var text := label as UiText
			text.selected = chosen
			text.disabled = not enabled
			text.position = at + Vector2(floorf(_plate_width / 2.0),
					floorf((height - UiStyle.glyph_height() - 2 * UiStyle.TEXT_BOX_PAD) / 2.0))


## Zona y acto bajo la miniatura, en una línea o, si no cabe, repartido.
func _apply_place(shown: bool) -> void:
	var lines: Array[String] = []
	var whole := PLACE_SPACE.join(PackedStringArray(_place))
	if UiText.text_width(whole) <= _place_region.size.x:
		lines.append(whole)
	else:
		for part in _place:
			var line := ""
			for word in part.split(" ", false):
				var longer := word if line == "" else line + " " + word
				if line != "" and UiText.text_width(longer) > _place_region.size.x:
					lines.append(line)
					line = word
				else:
					line = longer
			lines.append(line)
	while _place_root.get_child_count() < lines.size():
		_text(_place_root, "")
	var widest := 0
	for line in lines:
		widest = maxi(widest, UiText.text_width(line))
	# Igual que UiText al centrar: la mitad izquierda es la división entera.
	@warning_ignore("integer_division")
	var half := widest / 2
	var lowest := ceilf(_place_region.position.x) + half
	var center := roundf((_quad[0].x + _quad[1].x) / 2.0)
	center = clampf(center, lowest, maxf(lowest, _safe.end.x - (widest - half)))
	for i in _place_root.get_child_count():
		var text := _place_root.get_child(i) as UiText
		text.visible = shown and i < lines.size() and lines[i] != ""
		if i < lines.size():
			text.text = lines[i]
			text.position = Vector2(center, _place_region.position.y + i * PLACE_LINE)


func _apply_confirm() -> void:
	_overlay.visible = _confirm
	if _confirm:
		_overlay.apply(Vector2(_view), _safe, show_cursor, _confirm_yes, _blink)


## {piezas que se hunden juntas, qué activan}; vacío si no hay nada ahí.
func _target_at(pos: Vector2) -> Dictionary:
	if _confirm:
		var answer := _overlay.answer_at(pos)
		if answer < 0:
			return {}
		var yes := answer == 1
		return {"pieces": [_overlay.plate(yes), _overlay.answer_title(yes)], "yes": yes}
	for id in _rows:
		if plate_hit_rect(id).has_point(pos):
			if not bool(_enabled.get(id, true)):
				return {}
			var pieces: Array = [_plates[id]]
			if _labels[id] is TouchPiece:
				pieces.append(_labels[id])
			return {"pieces": pieces, "id": id}
	if thumbnail_rect().has_point(pos):
		return {"pieces": [], "id": "continue"}
	return {}


func _on_pressed(pos: Vector2) -> void:
	_release_pressed()
	for piece: TouchPiece in _target_at(pos).get("pieces", []):
		piece.set_pressed(true)
		_pressed.append(piece)


func _on_tapped(pos: Vector2) -> void:
	var target := _target_at(pos)
	_release_pressed()
	if target.has("yes"):
		_tap_answer(bool(target["yes"]))
	elif target.has("id"):
		# La miniatura continúa: parpadea la placa CONTINUE.
		_tap_option(str(target["id"]))


func _release_pressed() -> void:
	for piece in _pressed:
		piece.set_pressed(false)
	_pressed.clear()
