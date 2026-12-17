class_name ScreenOverlay
extends CanvasLayer
## Capa global sobre todo el juego (A77): scanlines y contador de FPS.
##
## Solo dibujo; nunca modifica la simulación. Lee UserSettings y se actualiza
## al momento cuando el usuario cambia scanlines, FPS o tamaño de vista.

const OVERLAY_LAYER := 100
const SCANLINE_COLOR := Color(0.0, 0.0, 0.0, 0.20)
const FPS_MARGIN_X := 4
const FPS_MARGIN_Y := 4

var scanlines_enabled: bool = false:
	set(value):
		if scanlines_enabled == value:
			return
		scanlines_enabled = value
		if _scanlines_node != null:
			_scanlines_node.visible = value
			_scanlines_node.queue_redraw()

var fps_enabled: bool = false:
	set(value):
		if fps_enabled == value:
			return
		fps_enabled = value
		if _fps_text != null:
			_fps_text.visible = value
			if value:
				_update_fps_text(true)

var view_size: Vector2i = UiStyle.MENU_VIEW_WIDE:
	set(value):
		if value.x <= 0 or value.y <= 0:
			return
		if view_size == value:
			return
		view_size = value
		_update_layout()

var _scanlines_node: _ScanlinesDrawer = null
var _fps_text: UiText = null
var _last_fps: int = -1


class _ScanlinesDrawer extends Node2D:
	var draw_size: Vector2i = UiStyle.MENU_VIEW_WIDE
	var line_color: Color = Color(0.0, 0.0, 0.0, 0.20)

	func _draw() -> void:
		for y in range(1, draw_size.y, 2):
			draw_rect(Rect2(0, y, draw_size.x, 1), line_color)


func _init() -> void:
	layer = OVERLAY_LAYER
	_scanlines_node = _ScanlinesDrawer.new()
	_scanlines_node.name = "Scanlines"
	_scanlines_node.line_color = SCANLINE_COLOR
	_scanlines_node.visible = false
	add_child(_scanlines_node)

	_fps_text = UiText.new()
	_fps_text.name = "FpsCounter"
	_fps_text.align = UiText.Align.RIGHT
	_fps_text.selected = false
	_fps_text.visible = false
	add_child(_fps_text)


func _ready() -> void:
	sync_from_settings()
	UserSettings.subscribe(self, sync_from_settings)
	_sync_view_size()
	_update_layout()


func _process(_delta: float) -> void:
	_sync_view_size()
	if fps_enabled:
		_update_fps_text(false)


func sync_from_settings() -> void:
	var s := UserSettings.active()
	scanlines_enabled = s.scanlines
	fps_enabled = s.fps_counter
	_sync_view_size()
	_update_layout()


func fps_node() -> UiText:
	return _fps_text


func scanlines_node() -> Node2D:
	return _scanlines_node


func _sync_view_size() -> void:
	var win := get_window()
	if win != null and win.content_scale_size.x > 0 and win.content_scale_size.y > 0:
		view_size = win.content_scale_size
	else:
		view_size = ScreenMode.size_of(UserSettings.active().aspect)


func _update_layout() -> void:
	if _scanlines_node != null:
		_scanlines_node.draw_size = view_size
		_scanlines_node.queue_redraw()
	if _fps_text != null:
		var h := UiStyle.glyph_height() + 2 * UiStyle.TEXT_BOX_PAD
		_fps_text.position = Vector2(view_size.x - FPS_MARGIN_X, view_size.y - h - FPS_MARGIN_Y)


func fps_rect() -> Rect2:
	if _fps_text == null or _fps_text.text == "":
		return Rect2()
	var w := UiText.text_width(_fps_text.text)
	var h := UiStyle.glyph_height() + 2 * UiStyle.TEXT_BOX_PAD
	return Rect2(_fps_text.position.x + _fps_text.align_offset_x(), _fps_text.position.y, w, h)


func _update_fps_text(force: bool) -> void:
	if _fps_text == null:
		return
	var fps := int(round(Engine.get_frames_per_second()))
	if force or fps != _last_fps:
		_last_fps = fps
		_fps_text.text = "%d FPS" % fps
