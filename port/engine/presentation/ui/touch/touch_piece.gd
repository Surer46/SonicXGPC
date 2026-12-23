class_name TouchPiece
extends Node2D
## Base de los componentes de los menús táctiles (A207).
##
## Solo dibujo: no lee entradas; la pantalla le pasa el estado. Cada componente
## describe lo que pinta con una lista de recortes (blits()), que es lo mismo que
## dibuja _draw(), y el tamaño de la pieza sin sombras (logical_rect()).

## Lado mínimo de la zona de toque en píxeles de la vista (unos 7 mm).
const MIN_HIT := 28.0

var _pressed := false
## Aspecto impuesto por el parpadeo: -1 ninguno, 0 normal, 1 elegido.
var _blink := -1


func _init() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func set_pressed(value: bool) -> void:
	if _pressed == value:
		return
	_pressed = value
	queue_redraw()


func is_pressed() -> bool:
	return _pressed


## Impone el aspecto elegido o el normal mientras dura el parpadeo (TouchBlink).
func set_blink(lit: bool) -> void:
	_blink = 1 if lit else 0
	queue_redraw()


func clear_blink() -> void:
	_blink = -1
	queue_redraw()


## Aspecto elegido que toca pintar; own es el que tendría sin parpadeo.
func shows_chosen(own: bool) -> bool:
	return own if _blink < 0 else _blink == 1


## Rectángulo de la pieza en coordenadas locales, sin sombra ni resplandor.
func logical_rect() -> Rect2:
	return Rect2()


## Zona de toque en coordenadas del padre: la pieza, agrandada hasta MIN_HIT.
func hit_rect() -> Rect2:
	var r := logical_rect()
	var grow_x := maxf(0.0, MIN_HIT - r.size.x) / 2.0
	var grow_y := maxf(0.0, MIN_HIT - r.size.y) / 2.0
	r = r.grow_individual(grow_x, grow_y, grow_x, grow_y)
	r.position += position
	return r


## Recortes que se pintan, en orden: {tex, rect, src, mod}.
func blits() -> Array[Dictionary]:
	return []


## Añade a out el recorte src de tex (o entera) en el rectángulo local rect.
static func add_blit(
	out: Array[Dictionary], tex: Texture2D, rect: Rect2, src := Rect2(), mod := Color.WHITE
) -> void:
	if tex == null:
		return
	if not src.has_area():
		src = Rect2(Vector2.ZERO, tex.get_size())
	out.append({"tex": tex, "rect": rect, "src": src, "mod": mod})


## Añade la pieza de piezas.json con su ancla en el punto at.
static func add_piece(
	out: Array[Dictionary], piece: String, at: Vector2, mod := Color.WHITE
) -> void:
	var rect := Rect2(at - TouchAssets.anchor(piece), TouchAssets.size(piece))
	add_blit(out, TouchAssets.texture(piece), rect, Rect2(), mod)


## Avanza las animaciones delta segundos.
func advance(_delta: float) -> void:
	pass


func _process(delta: float) -> void:
	advance(delta)


func _draw() -> void:
	for b in blits():
		draw_texture_rect_region(b["tex"], b["rect"], b["src"], b["mod"])
