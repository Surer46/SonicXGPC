class_name PushSpring
extends Spring
## Pushspring de Final Fall acto 2 (bloque A8). No existe en S2: es un objeto
## del fangame.
##
## Según los eventos del original (frame 10):
## - #1152: tocarlo por arriba (SensorBottomBig, G >= 0) hace G = -10, L = 0,
##   M = 39: es un resorte amarillo hacia arriba. En el port dispara como
##   Spring._fire_up con la fuerza amarilla de S2.
## - #2204 / #2205: con el jugador empujándolo por un lado (animación de
##   empuje), el pushspring y el jugador se mueven 1 px por frame en la
##   dirección del empuje. Se detiene contra los bloques LBlock / RBlock
##   (trigger pushspring_limit_left / pushspring_limit_right del layout).
##   La negación de la condición de solape no se ve en el volcado: se lee como
##   "se mueve mientras NO toca el bloque" (sin confirmar).
##
## En el port "empujar" es: de pie en el suelo, con el bit de empuje que pone
## SolidObject y la dirección hacia el objeto sostenida en la entrada del
## jugador (la del tick, que ya leyó de su fuente intercambiable).
##
## min_x / max_x: límites del centro. NO_LIMIT bloquea ese lado (sin bloque
## en el layout el pushspring no se mueve hacia allá).

const NO_LIMIT := -1

var min_x := NO_LIMIT
var max_x := NO_LIMIT


## Crea un pushspring con centro (px, py) y límites del centro [p_min_x, p_max_x].
static func create_push(p_id: int, p_name: String, px: int, py: int, p_min_x: int, p_max_x: int) -> PushSpring:
	var s := PushSpring.new()
	s.id = p_id
	s.object_name = p_name
	s.kind = "spring"
	s.x = px
	s.y = py
	s.spawn_x = px
	s.spawn_y = py
	s.color = "yellow"
	s.force = C.SPRING_FORCE_YELLOW
	s.dir = Dir.UP
	s.width_pixels = C.PUSH_SPRING_WIDTH_PIXELS
	s.min_x = p_min_x
	s.max_x = p_max_x
	return s


## Límites del centro a partir de los rectángulos de los bloques y del ancho
## de imagen w: con la convención del cargador el centro es izquierda +
## (w + 1) / 2, así que la imagen ocupa [x - (w + 1) / 2, x + w - (w + 1) / 2 - 1].
## Ningún píxel de la imagen entra en un bloque. Rect2i vacío = sin bloque.
static func limits_from_blocks(left_block: Rect2i, right_block: Rect2i, w: int) -> Vector2i:
	var to_left := (w + 1) / 2
	var to_right := w - to_left - 1
	var lo := NO_LIMIT
	var hi := NO_LIMIT
	if left_block.size != Vector2i.ZERO:
		lo = left_block.end.x + to_left
	if right_block.size != Vector2i.ZERO:
		hi = right_block.position.x - 1 - to_right
	return Vector2i(lo, hi)


func step(level: Node) -> void:
	for p: Player in level.players:
		SolidObject.solid_always(self, p, C.PUSH_SPRING_D1, C.PUSH_SPRING_D2, C.PUSH_SPRING_D3)
		if is_standing(p):
			_fire_up(p, level)
		elif is_pushing(p):
			_push(p)
	_animate()


## #2204 / #2205: un paso de C.PUSH_SPRING_STEP px del objeto y del jugador.
func _push(p: Player) -> void:
	if not p.grounded or p.dead or p.hurt:
		return
	var player_left := p.pixel_x() < x
	var step_x := 0
	if player_left and p.last_input.right and not p.last_input.left:
		step_x = C.PUSH_SPRING_STEP
		if max_x == NO_LIMIT or x + step_x > max_x:
			return
	elif not player_left and p.last_input.left and not p.last_input.right:
		step_x = -C.PUSH_SPRING_STEP
		if min_x == NO_LIMIT or x + step_x < min_x:
			return
	else:
		return
	x += step_x
	p.x_sub += step_x << C.SUBPIXEL_SHIFT
