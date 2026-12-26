class_name PlayerTail
extends Sprite2D
## Las colas como dibujo aparte (PlayerSkin_Tails'Tails): detrás del cuerpo, en
## su misma posición, con su propia animación (F9 G103 #847, G104 #852-#856,
## G110 #948-#952). SOLO DIBUJO: la mueve PlayerAnimator una vez por tick.

## Animación, imagen y dirección que se dibujan (solo lectura desde fuera).
var anim := PlayerSkin.NO_ANIM
var image := 0
var direction := PlayerAnimator.DIR_RIGHT
## Giro, en unidades de ángulo (0..255, horario en pantalla).
var angle := 0
var _accumulator := 0


func _init() -> void:
	name = "Tail"
	centered = false
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	visible = false


## Un tick. state es el estado de PlayerAnimator y at la posición del sprite del
## cuerpo; shown es false en los ticks ocultos del parpadeo. advance es false en
## la pose inicial (A155), que no avanza la animación.
func update(p: Player, skin: PlayerSkin, state: int, at: Vector2, shown: bool,
		classic: bool, advance: bool) -> void:
	var next := skin.tail_anim(state)
	var changed := next != anim
	if changed:
		anim = next
		image = 0
		_accumulator = 0
	if anim == PlayerSkin.NO_ANIM:
		visible = false
		return
	direction = direction_for(p)
	var d := PlayerAnimationData.for_object(skin.tail_handle).get_direction(anim, direction)
	if advance and not changed:
		_accumulator += d.speed
		while _accumulator >= PlayerAnimator.FRAME_STEP:
			_accumulator -= PlayerAnimator.FRAME_STEP
			image = (image + 1) % d.frame_count()
	texture = d.textures[image]
	offset = Vector2(-d.hotspots[image])
	position = at
	angle = angle_for(p, classic)
	rotation = angle * TAU / PlayerAnimator.ANGLE_FULL
	visible = shown


## En bola por el aire. Cargando el spindash mientras cae el suelo, las colas
## siguen como en el suelo (A366).
static func _ball_in_air(p: Player) -> bool:
	return not p.grounded and not p.spindash


## #854-#856: en bola por el aire siempre miran a la derecha (el giro da el
## lado); rodando, según el signo de la velocidad; cargando el spindash (o
## parado), como el cuerpo.
static func direction_for(p: Player) -> int:
	if _ball_in_air(p):
		return PlayerAnimator.DIR_RIGHT
	if not p.spindash and p.gsp != 0:
		return PlayerAnimator.DIR_RIGHT if p.gsp > 0 else PlayerAnimator.DIR_LEFT
	return PlayerAnimator.DIR_LEFT if p.facing_left else PlayerAnimator.DIR_RIGHT


## En el suelo, el ángulo del suelo (#948), con el mismo margen de suelo llano
## que el cuerpo; en el aire, el de la velocidad (#951, como las colas
## direccionales de Sonic 3). En clásico, en pasos de 45°.
static func angle_for(p: Player, classic: bool) -> int:
	var a := p.ground_angle & PlayerAnimator.ANGLE_MASK
	if _ball_in_air(p):
		var radians := atan2(float(p.ysp), float(p.xsp))
		a = roundi(radians * PlayerAnimator.ANGLE_FULL / TAU) & PlayerAnimator.ANGLE_MASK
	if classic:
		return ClassicTilt.sector_from_angle(a) << ClassicTilt.SECTOR_SHIFT
	if not _ball_in_air(p) and (a <= PlayerAnimator.FLAT_ANGLE_MAX
			or a >= PlayerAnimator.ANGLE_FULL - PlayerAnimator.FLAT_ANGLE_MAX):
		return 0
	return a
