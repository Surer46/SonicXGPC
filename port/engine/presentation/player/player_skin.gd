class_name PlayerSkin
extends RefCounted
## Lo que cada personaje tiene de propio al dibujarse: sus objetos de Fusion y
## qué animación suya responde a cada estado. El estado lo elige PlayerAnimator
## (anim_for, constantes ANIM_*, numeradas como PlayerSkin_Sonic); aquí se
## traduce. Sin estado: una instancia por personaje, compartida (PlayerArt).

## El objeto no dibuja nada en ese estado.
const NO_ANIM := -1

## PlayerAnimationData.Direction -> edge_line().
static var _edge_lines := {}

## Objeto Active del cuerpo.
var body_handle := PlayerArt.SONIC_HANDLE
## Objeto Active de las colas; 0 = no tiene.
var tail_handle := 0


## Animación del cuerpo para el estado.
func body_anim(state: int) -> int:
	return state


## Animación de las colas para el estado, o NO_ANIM.
func tail_anim(_state: int) -> int:
	return NO_ANIM


## true si el dibujo se baja o sube para apoyar los pies (A23). Si no, queda
## donde lo pone Fusion.
func aligns_feet(state: int) -> bool:
	return state != PlayerAnimator.ANIM_WALL


## Primera fila libre bajo los pies, en px bajo el hotspot; NO_ANIM = la medida
## de la imagen (PlayerAnimator.foot_line).
func foot_line_override(_state: int) -> int:
	return NO_ANIM


## true si en el suelo el dibujo se apoya por la recta de su borde inferior
## (edge_line), girado hasta quedar paralelo a la pendiente (A483: la tabla).
func rests_on_edge(_state: int) -> bool:
	return false


## Recta del borde inferior opaco, en px desde el hotspot: x = pendiente
## (positiva si baja hacia la derecha), y = altura bajo el hotspot (primera fila
## libre, como foot_line). Ajuste por medianas: no lo mueven las puntas.
static func edge_line(d: PlayerAnimationData.Direction) -> Vector2:
	if _edge_lines.has(d):
		return _edge_lines[d]
	var points: Array[Vector2] = []
	var slopes: Array[float] = []
	for i in d.frame_count():
		var bottom := _bottom_points(d, i)
		var half := bottom.size() / 2
		for k in bottom.size() - half:
			var step := bottom[k + half] - bottom[k]
			slopes.append(step.y / step.x)
		points.append_array(bottom)
	slopes.sort()
	var slope := slopes[slopes.size() / 2]
	var heights: Array[float] = []
	for point in points:
		heights.append(point.y - slope * point.x)
	heights.sort()
	var line := Vector2(slope, heights[heights.size() / 2])
	_edge_lines[d] = line
	return line


## Borde inferior de la imagen, un punto por columna opaca, desde el hotspot.
static func _bottom_points(d: PlayerAnimationData.Direction, index: int) -> Array[Vector2]:
	var image := d.textures[index].get_image()
	if image.is_compressed():
		image.decompress()
	var used := image.get_used_rect()
	var origin := Vector2(d.hotspots[index])
	var points: Array[Vector2] = []
	for x in range(used.position.x, used.end.x):
		for y in range(used.end.y - 1, used.position.y - 1, -1):
			if image.get_pixel(x, y).a > 0.0:
				points.append(Vector2(x + 0.5, y + 1) - origin)
				break
	return points


## Imagen que se dibuja en ese estado en lugar de la del ritmo; NO_ANIM = anima.
func fixed_frame(_p: Player, _state: int) -> int:
	return NO_ANIM


## true si el dibujo se arrima a la pared agarrada (CharacterMoves.wall_side).
func hugs_wall(_p: Player, state: int) -> bool:
	return state == PlayerAnimator.ANIM_WALL


## true si se arrima cada imagen por separado; false, todas por la que más sale.
func wall_contact_per_frame() -> bool:
	return false


## Desplazamiento propio del dibujo, en px, además del de los pies y la pared.
func draw_shift(_p: Player, _state: int) -> Vector2i:
	return Vector2i.ZERO


## Objetos cuyas imágenes usa este personaje.
func handles() -> Array[int]:
	var list: Array[int] = [body_handle]
	if tail_handle != 0:
		list.append(tail_handle)
	return list
