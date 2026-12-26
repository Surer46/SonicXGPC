class_name LayoutEditorTouchBar
extends LayoutEditorBar
## Botones de LayoutEditor en la interfaz táctil (A343): placas grandes que
## parpadean al tocarlas, como en los demás menús.

const PLATE_WIDTH := 88
## En 4:3, para no tapar los controles de fábrica.
const NARROW_PLATE_WIDTH := 72
const NARROW_VIEW := 360
const PLATE_HEIGHT := 34
const PLATE_GAP := 8

var _plates: Array[TouchPlate] = []
var _blink := TouchBlink.new()
var _focus := -1


func choose(id: String) -> void:
	if is_busy():
		return
	chosen.emit(id)
	_blink.start([_plates[IDS.find(id)]], func() -> void: activated.emit(id), _refresh)


func show_focus(index: int) -> void:
	_focus = index
	_refresh()


func hit_rect(id: String) -> Rect2:
	var index := IDS.find(id)
	return Rect2() if index < 0 else _plates[index].hit_rect()


func is_busy() -> bool:
	return _blink.is_running()


func blocked_rects() -> Array[Rect2]:
	var out: Array[Rect2] = []
	for id in IDS:
		out.append(hit_rect(id))
	return out


func occupied_rects() -> Array[Rect2]:
	return super() + blocked_rects()


func advance(delta: float) -> void:
	_blink.advance(delta)


func _process(delta: float) -> void:
	advance(delta)


func _refresh() -> void:
	for i in _plates.size():
		_plates[i].set_state(TouchPlate.State.SELECTED if i == _focus else TouchPlate.State.NORMAL)
		_texts[i].selected = i == _focus or _blink.lit_for(_plates[i])


func _build_buttons() -> void:
	for id in IDS:
		var plate := TouchPlate.new()
		plate.name = "Plate_%s" % id
		plate.set_size(PLATE_WIDTH, PLATE_HEIGHT)
		add_child(plate)
		_plates.append(plate)


func _buttons_height() -> int:
	return PLATE_HEIGHT


func _layout_buttons(center_x: int, top: int) -> void:
	var width := PLATE_WIDTH if center_x * 2 >= NARROW_VIEW else NARROW_PLATE_WIDTH
	@warning_ignore("integer_division")
	var x := center_x - (width * IDS.size() + PLATE_GAP * (IDS.size() - 1)) / 2
	for i in _plates.size():
		_plates[i].set_size(width, PLATE_HEIGHT)
		_plates[i].position = Vector2(x, top)
		var text_x := TouchPlate.label_center_x(width, UiText.text_width(LABELS[i]))
		_texts[i].align = UiText.Align.CENTER
		@warning_ignore("integer_division")
		_texts[i].position = Vector2(x + text_x, top + (PLATE_HEIGHT - super._buttons_height()) / 2)
		x += width + PLATE_GAP
