class_name FormQuestion
extends Node2D
## Pregunta «HYPER o SUPER» que se abre encima de una pantalla (A337), con la
## ventana clásica o la táctil según la vista en uso.
##
## Lee su entrada mientras está abierta y avisa con señales; no lanza ni guarda.

signal answered(form: UserSettings.DoomsdayForm)
signal closed

const TITLE := "CHOOSE YOUR FORM"
## En el orden de las dos respuestas.
const FORMS: Array[UserSettings.DoomsdayForm] = [
	UserSettings.DoomsdayForm.HYPER, UserSettings.DoomsdayForm.SUPER,
]

const CURSOR := preload(UiStyle.CURSOR_PATH)

var hint := ""

var _choice := 0
var _view := Vector2i.ZERO
var _safe := Rect2i()
var _touch_shown := false
var _show_cursor := false
var _classic := ClassicConfirm.new()
var _touch := TouchConfirm.new()
var _back := TouchRoundButton.new()
var _gesture := TouchGesture.new()
var _blink := TouchBlink.new()
var _pressed_piece: TouchPiece = null


static func label(form: UserSettings.DoomsdayForm) -> String:
	return str(UserSettings.DOOMSDAY_FORM_NAMES.find_key(form)).to_upper()


static func answers() -> Array:
	return FORMS.map(label)


func _init() -> void:
	visible = false
	_classic.name = "Classic"
	_classic.setup(CURSOR)
	add_child(_classic)
	_touch.name = "Touch"
	add_child(_touch)
	_back.name = "Back"
	_back.set_icon("volver")
	add_child(_back)
	_gesture.pressed.connect(func(pos: Vector2) -> void: _press(_piece_at(pos)))
	_gesture.tapped.connect(_on_tapped)
	_gesture.drag_started.connect(func(_pos: Vector2) -> void: _press(null))
	_gesture.cancelled.connect(func() -> void: _press(null))


func open(form: UserSettings.DoomsdayForm) -> void:
	_choice = maxi(FORMS.find(form), 0)
	visible = true
	_apply()


func close() -> void:
	_cancel()
	visible = false
	closed.emit()


func is_blinking() -> bool:
	return _blink.is_running()


## back: el botón de volver de la pantalla; el de la pregunta va en su sitio.
func set_layout(view: Vector2i, safe: Rect2i, touch_shown: bool, show_cursor: bool, back: TouchRoundButton) -> void:
	if touch_shown != _touch_shown or view != _view:
		_cancel()
	_view = view
	_safe = safe
	_touch_shown = touch_shown
	_show_cursor = show_cursor
	_back.set_radius(back.radius())
	_back.position = back.position
	_apply()


func handle_input(event: InputEvent) -> bool:
	if _blink.is_running():
		return true
	if TouchAvailability.is_real_touch_event(event):
		return _touch_shown and _gesture.handle_event(event)
	if event is InputEventMouseButton:
		return _click(event)
	if UiInput.is_back(event):
		MenuAudio.back()
		close()
	elif UiInput.is_accept(event):
		_choose(_choice)
	elif UiInput.is_left(event) or UiInput.is_right(event) or UiInput.is_up(event) or UiInput.is_down(event):
		_choice = 1 - _choice
		_apply()
		MenuAudio.cursor()
	else:
		return false
	return true


func advance(delta: float) -> void:
	_gesture.advance(delta)
	_blink.advance(delta)


func _process(delta: float) -> void:
	advance(delta)


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_EXIT_TREE:
			_cancel()


func classic_window() -> ClassicConfirm:
	return _classic


func touch_window() -> TouchConfirm:
	return _touch


func back_button() -> TouchRoundButton:
	return _back


func _click(event: InputEventMouseButton) -> bool:
	if _touch_shown or not event.pressed or event.button_index != MOUSE_BUTTON_LEFT:
		return false
	var answer := _classic.answer_at(event.position)
	if answer < 0:
		return false
	_choose(answer)
	return true


## La ventana táctil parpadea antes de contestar.
func _choose(index: int) -> void:
	MenuAudio.start_game()
	if _touch_shown:
		_blink.start([_touch.plate(index == 1)], _answer.bind(index), _apply)
	else:
		_answer(index)


func _answer(index: int) -> void:
	_cancel()
	visible = false
	answered.emit(FORMS[index])


func _on_tapped(pos: Vector2) -> void:
	_press(null)
	var piece := _piece_at(pos)
	if piece == _back:
		MenuAudio.back()
		_blink.start([_back], close, _apply)
	elif piece != null:
		_choose(1 if piece == _touch.plate(true) else 0)


func _piece_at(pos: Vector2) -> TouchPiece:
	if _back.hit_rect().has_point(pos):
		return _back
	var answer := _touch.answer_at(pos)
	return _touch.plate(answer == 1) if answer >= 0 else null


func _press(piece: TouchPiece) -> void:
	if _pressed_piece != null:
		_pressed_piece.set_pressed(false)
	_pressed_piece = piece
	if piece != null:
		piece.set_pressed(true)


func _cancel() -> void:
	_press(null)
	_gesture.cancel()
	_blink.cancel()


func _apply() -> void:
	if not visible or _view == Vector2i.ZERO:
		return
	_classic.visible = not _touch_shown
	_touch.visible = _touch_shown
	_back.visible = _touch_shown
	if _touch_shown:
		_touch.set_texts(TITLE, hint, answers(), false)
		_touch.apply(Vector2(_view), _safe, _show_cursor, _choice == 1, _blink)
	else:
		_classic.apply(_view, TITLE, hint, answers(), _choice, false)
