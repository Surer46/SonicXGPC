class_name HudPlate
extends Node2D
## Fondos del HUD dibujados por código. Dos estilos de hud_layouts.json:
##
## "malla" (A29b; placas de fila y barra de efectos): imita la referencia píxel
## a píxel. Un damero de 1 px (gris y fondo visible) con contorno y extremos
## redondeados, descritos fila a fila:
##   "filas_arriba", "fila_centro" (se repite) y "filas_abajo".
##   Cada fila son márgenes en píxeles desde los lados del rectángulo:
##     [contorno_izq, contorno_der]                          fila toda contorno
##     [contorno_izq, relleno_izq, relleno_der, contorno_der]
##   El gris va donde (x + y) mod 2 == "fase", con x, y en píxeles de la vista:
##   el damero queda fijo a la pantalla aunque la placa se mueva o crezca.
##
## Con "textura" (B9: botón de pausa): ese PNG tal cual, sin StyleBoxFlat ni
## barras. Sin "tipo" ni "textura": un StyleBoxFlat con dos barras.

const MESH := "malla"

## Rectángulo que se dibuja, en píxeles de la vista.
var rect := Rect2i():
	set(value):
		if value != rect:
			rect = value
			_rebuild()

## Imagen tal como se dibuja (null si el estilo no tiene imagen).
var texture: Texture2D = null

var _spec := {}
var _box: StyleBox = null
## PNG del estilo ("textura"), compartido entre placas del mismo estilo.
var _png: Texture2D = null
## Color de las barras de pausa; transparente = sin barras.
var _bars := Color.TRANSPARENT


## spec: entrada de "estilos" de hud_layouts.json.
func set_style(spec: Dictionary) -> void:
	_spec = spec
	_box = null
	_png = null
	_bars = Color.html(spec["barras"]) if spec.has("barras") else Color.TRANSPARENT
	if spec.has("textura"):
		_png = load(str(spec["textura"]))
		if _png == null:
			push_error("HudPlate: no se pudo cargar %s" % spec["textura"])
	elif spec.get("tipo", "") != MESH:
		var box := StyleBoxFlat.new()
		box.bg_color = Color.html(spec["fondo"])
		box.border_color = Color.html(spec["borde"])
		box.set_border_width_all(int(spec["grosor"]))
		box.set_corner_radius_all(int(spec["radio"]))
		box.anti_aliasing = false
		_box = box
	_rebuild()


## Imagen de un fondo "malla" para el rectángulo `area` de la vista. Lo que no
## es contorno ni gris queda transparente.
static func compose(area: Rect2i, spec: Dictionary) -> Image:
	var image := Image.create(area.size.x, area.size.y, false, Image.FORMAT_RGBA8)
	var outline := Color.html(spec["contorno"])
	var gray := Color.html(spec["gris"])
	var phase := int(spec["fase"])
	var top: Array = spec["filas_arriba"]
	var bottom: Array = spec["filas_abajo"]
	for y in area.size.y:
		var row: Array = spec["fila_centro"]
		var from_bottom := y - (area.size.y - bottom.size())
		if y < top.size():
			row = top[y]
		elif from_bottom >= 0:
			row = bottom[from_bottom]
		var left := int(row[0])
		var right := area.size.x - int(row[row.size() - 1])
		var fill_left := right
		var fill_right := right
		if row.size() == 4:
			fill_left = int(row[1])
			fill_right = area.size.x - int(row[2])
		for x in range(maxi(left, 0), mini(right, area.size.x)):
			if x < fill_left or x >= fill_right:
				image.set_pixel(x, y, outline)
			elif posmod(area.position.x + x + area.position.y + y, 2) == phase:
				image.set_pixel(x, y, gray)
	return image


func _rebuild() -> void:
	texture = null
	if _png != null:
		texture = _png
	elif _spec.get("tipo", "") == MESH and rect.size.x > 0 and rect.size.y > 0:
		texture = ImageTexture.create_from_image(compose(rect, _spec))
	queue_redraw()


func _draw() -> void:
	if texture != null:
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		draw_texture(texture, Vector2(rect.position))
		return
	if _box == null:
		return
	draw_style_box(_box, Rect2(rect))
	if _bars.a == 0.0:
		return
	var width := rect.size.x / 5
	var height := rect.size.y - 6
	for i in [1, 3]:
		draw_rect(Rect2(rect.position.x + i * width + 1, rect.position.y + 3, width, height), _bars)
