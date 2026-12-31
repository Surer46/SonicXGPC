class_name TouchScreenView
extends Node2D
## Base de las vistas táctiles a pantalla completa: gesto, parpadeo, disposición,
## visibilidad y pieza hundida.
##
## La subclase dispone sus piezas en _apply_layout() y reacciona al dedo en los
## _on_*(); advance() mueve lo suyo en cada cuadro.

var _blink := TouchBlink.new()
var _gesture := TouchGesture.new()
var _view := Vector2i.ZERO
var _safe := Rect2i()
var _header_bottom := 0
var _pressed_piece: TouchPiece = null


func _init() -> void:
	_gesture.pressed.connect(_on_pressed)
	_gesture.tapped.connect(_on_tapped)
	_gesture.drag_started.connect(_on_drag_started)
	_gesture.dragged.connect(_on_dragged)
	_gesture.drag_ended.connect(_on_drag_ended)
	_gesture.cancelled.connect(_on_cancelled)


func set_layout(view_size: Vector2i, header_bottom: int) -> void:
	var safe := ScreenMode.centered_safe_rect(view_size)
	if view_size == _view and safe == _safe and header_bottom == _header_bottom:
		return
	cancel_gesture()
	_view = view_size
	_safe = safe
	_header_bottom = header_bottom
	_apply_layout()


func is_blinking() -> bool:
	return _blink.is_running()


## Muestra u oculta la vista; al cambiar, el gesto en curso se cancela.
func set_active(value: bool) -> void:
	if visible == value:
		return
	cancel_gesture()
	visible = value
	if value:
		_on_shown()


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


func advance(_delta: float) -> void:
	pass


func _process(delta: float) -> void:
	advance(delta)


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_PAUSED, NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT, \
		NOTIFICATION_WM_WINDOW_FOCUS_OUT, NOTIFICATION_EXIT_TREE:
			cancel_gesture()


func _set_pressed_piece(piece: TouchPiece) -> void:
	if _pressed_piece != null and is_instance_valid(_pressed_piece):
		_pressed_piece.set_pressed(false)
	_pressed_piece = piece
	if _pressed_piece != null:
		_pressed_piece.set_pressed(true)
	_on_pressed_piece_changed()


func _apply_layout() -> void:
	pass


func _on_shown() -> void:
	pass


func _on_pressed_piece_changed() -> void:
	pass


func _on_pressed(_pos: Vector2) -> void:
	pass


func _on_tapped(_pos: Vector2) -> void:
	pass


func _on_drag_started(_pos: Vector2) -> void:
	pass


func _on_dragged(_delta: Vector2) -> void:
	pass


func _on_drag_ended(_velocity: Vector2) -> void:
	pass


func _on_cancelled() -> void:
	pass


## Rectángulo dibujado de una pieza en coordenadas de la vista.
static func _placed(piece: TouchPiece) -> Rect2:
	var rect := piece.logical_rect()
	rect.position += piece.position
	return rect
