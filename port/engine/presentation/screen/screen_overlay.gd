class_name ScreenOverlay
extends CanvasLayer
## Capa global sobre todo el juego (A77): scanlines y contador de FPS.
##
## Solo dibujo; nunca modifica la simulación. Lee UserSettings y se actualiza
## al momento cuando el usuario cambia scanlines, FPS o tamaño de vista.
## El contador va en la esquina elegida del área segura y se aparta de lo que
## diga ScreenOccupancy (A243).

const OVERLAY_LAYER := 100
const SCANLINE_COLOR := Color(0.0, 0.0, 0.0, 0.20)
const FPS_MARGIN_X := 4
const FPS_MARGIN_Y := 4
## Hueco entre el contador y la pieza de la que se aparta.
const FPS_GAP := 2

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
				_place_fps_text()

var fps_position: UserSettings.FpsPosition = UserSettings.FpsPosition.BOTTOM_RIGHT:
	set(value):
		if fps_position == value:
			return
		fps_position = value
		_place_fps_text()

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
	# El contador sigue a las piezas también con el nivel en pausa.
	process_mode = Node.PROCESS_MODE_ALWAYS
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
		# Cada cuadro: el HUD, los controles o el área segura pueden moverse.
		_place_fps_text()


func sync_from_settings() -> void:
	var s := UserSettings.active()
	scanlines_enabled = s.scanlines
	fps_position = s.fps_position
	fps_enabled = s.fps_counter
	_sync_view_size()
	_update_layout()


func fps_node() -> UiText:
	return _fps_text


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
	_place_fps_text()


func _place_fps_text() -> void:
	if _fps_text == null:
		return
	var size := Vector2i(
		UiText.text_width(_fps_text.text), UiStyle.glyph_height() + 2 * UiStyle.TEXT_BOX_PAD
	)
	var occupied: Array[Rect2] = []
	if fps_enabled:
		occupied = ScreenOccupancy.rects()
	var rect := place_fps(fps_position, ScreenMode.safe_rect(view_size), size, occupied)
	# El texto está alineado a la derecha: su posición es el borde derecho.
	_fps_text.position = Vector2(rect.end.x, rect.position.y)


## Rectángulo del contador: a FPS_MARGIN de la esquina del área segura; si pisa
## algo, se corre por ese borde hacia el centro lo justo. Sin sitio libre en todo
## el borde, se queda en la esquina.
static func place_fps(
	corner: UserSettings.FpsPosition, safe: Rect2i, size: Vector2i, occupied: Array[Rect2]
) -> Rect2:
	var left := corner == UserSettings.FpsPosition.TOP_LEFT \
			or corner == UserSettings.FpsPosition.BOTTOM_LEFT
	var top := corner == UserSettings.FpsPosition.TOP_LEFT \
			or corner == UserSettings.FpsPosition.TOP_RIGHT
	var home := Rect2(
		safe.position.x + FPS_MARGIN_X if left else safe.end.x - FPS_MARGIN_X - size.x,
		safe.position.y + FPS_MARGIN_Y if top else safe.end.y - FPS_MARGIN_Y - size.y,
		size.x,
		size.y
	)
	var rect := home
	while rect.position.x >= safe.position.x and rect.end.x <= safe.end.x:
		var x := rect.position.x
		for other in occupied:
			if not rect.intersects(other):
				continue
			x = maxf(x, ceilf(other.end.x) + FPS_GAP) if left \
					else minf(x, floorf(other.position.x) - FPS_GAP - size.x)
		if x == rect.position.x:
			return rect
		rect.position.x = x
	return home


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
