class_name ScreenOverlay
extends CanvasLayer
## Capa global sobre todo el juego (A77): scanlines y contador de FPS.
##
## Solo dibujo; nunca modifica la simulación. Lee UserSettings y se actualiza
## al momento cuando el usuario cambia scanlines, FPS o tamaño de vista.
## El contador va en la esquina elegida del área segura, movido por el usuario
## dentro del campo de esa esquina (A343). Ignora el HUD y los controles del
## nivel; solo se aparta de los menús (ScreenOccupancy, A243).

const OVERLAY_LAYER := 100
const SCANLINE_COLOR := Color(0.0, 0.0, 0.0, 0.20)
const FPS_MARGIN_X := 4
const FPS_MARGIN_Y := 4
## Hueco entre el contador y la pieza de la que se aparta.
const FPS_GAP := 2

## Posición que se está probando en el editor, o null (A343).
static var edit_offset: Variant = null
## Dónde se ve el contador (vacío si está apagado).
static var shown_rect := Rect2()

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
	var size := counter_size(_fps_text.text)
	var offset := UserSettings.active().fps_offset(fps_position)
	var occupied: Array[Rect2] = []
	if edit_offset != null:
		offset = edit_offset
	elif fps_enabled:
		occupied = ScreenOccupancy.rects()
	var rect := place_fps(fps_position, ScreenMode.safe_rect(view_size), size, occupied, offset)
	# El texto está alineado a la derecha: su posición es el borde derecho.
	_fps_text.position = Vector2(rect.end.x, rect.position.y)
	shown_rect = rect if fps_enabled else Rect2()


## Campo por el que se puede mover el contador: el cuarto de pantalla de su esquina.
static func field_rect(corner: UserSettings.FpsPosition, safe: Rect2i) -> Rect2i:
	@warning_ignore("integer_division")
	var half := safe.size / 2
	var at := safe.position
	if not is_left(corner):
		at.x = safe.end.x - half.x
	if not is_top(corner):
		at.y = safe.end.y - half.y
	return Rect2i(at, half)


## Sitio de fábrica: a FPS_MARGIN de la esquina del área segura.
static func corner_rect(corner: UserSettings.FpsPosition, safe: Rect2i, size: Vector2i) -> Rect2i:
	return Rect2i(
		safe.position.x + FPS_MARGIN_X if is_left(corner) else safe.end.x - FPS_MARGIN_X - size.x,
		safe.position.y + FPS_MARGIN_Y if is_top(corner) else safe.end.y - FPS_MARGIN_Y - size.y,
		size.x,
		size.y
	)


static func is_left(corner: UserSettings.FpsPosition) -> bool:
	return corner == UserSettings.FpsPosition.TOP_LEFT \
			or corner == UserSettings.FpsPosition.BOTTOM_LEFT


static func is_top(corner: UserSettings.FpsPosition) -> bool:
	return corner == UserSettings.FpsPosition.TOP_LEFT \
			or corner == UserSettings.FpsPosition.TOP_RIGHT


static func counter_text() -> String:
	return "%d FPS" % roundi(Engine.get_frames_per_second())


static func counter_size(text: String) -> Vector2i:
	return Vector2i(UiText.text_width(text), UiStyle.glyph_height() + 2 * UiStyle.TEXT_BOX_PAD)


## Rectángulo del contador: donde lo dejó el usuario dentro de su campo; si pisa
## los textos de un menú, se corre por ese borde hacia el centro lo justo. Sin
## sitio libre, se queda donde estaba.
static func place_fps(
	corner: UserSettings.FpsPosition, safe: Rect2i, size: Vector2i, occupied: Array[Rect2],
	offset := Vector2i.ZERO
) -> Rect2:
	var left := is_left(corner)
	var base := corner_rect(corner, safe, size)
	var home := Rect2(base)
	home.position += Vector2(TouchLayout.clamp_offset(base, offset, field_rect(corner, safe)))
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
	var fps := roundi(Engine.get_frames_per_second())
	if force or fps != _last_fps:
		_last_fps = fps
		_fps_text.text = counter_text()
