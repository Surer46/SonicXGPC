class_name PlayerSkin
extends RefCounted
## Lo que cada personaje tiene de propio al dibujarse: sus objetos de Fusion y
## qué animación suya responde a cada estado. El estado lo elige PlayerAnimator
## (anim_for, constantes ANIM_*, numeradas como PlayerSkin_Sonic); aquí se
## traduce. Sin estado: una instancia por personaje, compartida (PlayerArt).

## El objeto no dibuja nada en ese estado.
const NO_ANIM := -1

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
## (BoardRest), girado hasta quedar paralelo a la pendiente (A483: la tabla).
func rests_on_edge(_state: int) -> bool:
	return false


## Poses que se apoyan por su borde inferior en el suelo (para elegir la más
## cercana a la cuesta medida por BoardRest.ground_slope, A521).
func edge_poses() -> Array[int]:
	return []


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
