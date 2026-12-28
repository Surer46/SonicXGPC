class_name KnucklesSkin
extends PlayerSkin
## Knuckles (object_handle 227). Índices de los eventos G105 del frame 9
## (#859-#914); sin colas. Sus estados propios (planeo, pared) los elige
## PlayerAnimator a partir de CharacterMoves.pose().
##
## El objeto trae además las animaciones 17 a 19, que son imágenes de Sonic (el
## original las pone en #911): no se usan.

const C = preload("res://engine/physics_constants.gd")

## Estado -> índice de Knuckles.
const BODY := {
	PlayerAnimator.ANIM_IDLE: 0,           # #861
	PlayerAnimator.ANIM_WALK: 1,           # #865
	PlayerAnimator.ANIM_RUN: 2,            # #867
	PlayerAnimator.ANIM_RUN_FAST: 2,       # #866: no tiene carrera rápida
	PlayerAnimator.ANIM_DEATH: 4,          # #893
	PlayerAnimator.ANIM_DROWN: 5,          # la misma imagen que la de muerte
	PlayerAnimator.ANIM_ROLL: 7,           # #864, #886, #891
	PlayerAnimator.ANIM_HURT: 8,           # #892
	PlayerAnimator.ANIM_DUCK: 10,          # #888
	PlayerAnimator.ANIM_LOOK_UP: 11,       # #887
	PlayerAnimator.ANIM_SPINDASH: 13,      # #890
	PlayerAnimator.ANIM_SPRING_UP: 14,     # #905, #908
	PlayerAnimator.ANIM_HANG: 15,          # #910
	PlayerAnimator.ANIM_SKID: 16,          # #889
	PlayerAnimator.ANIM_SPRING_FALL: 20,   # #906, #909
	PlayerAnimator.ANIM_BALANCE_RIGHT: 21, # #862
	PlayerAnimator.ANIM_BALANCE_LEFT: 22,  # #863
	PlayerAnimator.ANIM_PUSH_RIGHT: 23,    # #859
	PlayerAnimator.ANIM_PUSH_LEFT: 24,     # #860
	PlayerAnimator.ANIM_VICTORY: 32,       # #914
	PlayerAnimator.ANIM_TRANSFORM: 31,     # #912
	PlayerAnimator.ANIM_WALL: 28,          # pared: la de trepar
	PlayerAnimator.ANIM_BAR_SPIN: 34,      # Y==50
	PlayerAnimator.ANIM_BREATHE: 33,       # #1106
	PlayerAnimator.ANIM_FLOAT_SPIN: 35,    # Y==112
	# Ni vuela ni nada con imágenes propias: en bola (#894-#897).
	PlayerAnimator.ANIM_FLY: 7,
	PlayerAnimator.ANIM_FLY_TIRED: 7,
	PlayerAnimator.ANIM_SWIM: 7,
	PlayerAnimator.ANIM_SWIM_TIRED: 7,
	PlayerAnimator.ANIM_GLIDE: 25,         # #898
	PlayerAnimator.ANIM_GLIDE_TURN: 35,    # G105 no la usa; son las imágenes del giro
	PlayerAnimator.ANIM_GLIDE_FALL: 26,    # #899
	PlayerAnimator.ANIM_SLIDE: 27,         # #900
	PlayerAnimator.ANIM_LAND: 10,          # sin animación propia: agachado
	PlayerAnimator.ANIM_GET_UP: 30,        # sin animación propia: de rodillas
	PlayerAnimator.ANIM_CLIMB: 28,         # #901; #902 (29) es la 28 al revés
	PlayerAnimator.ANIM_CLIMB_LEDGE: 30,   # #903
}

## Imagen de frente de la animación 35 (la media vuelta de Sonic 3, $C2).
const GLIDE_FRONT_IMAGE := 1
## Animación 30: estirando los brazos (0) y de rodillas (1).
const LEDGE_REACH_IMAGE := 0
const KNEEL_IMAGE := 1
## Pasos del borde en los que aún cuelga de la pared; desde aquí está encima.
const LEDGE_HANG_STEPS := 2
## Línea de los pies de la imagen de rodillas, en px bajo el hotspot.
const KNEEL_FOOT_LINE := 14
## Estados que quedan donde pone el hotspot: en el aire estirado o en la pared.
const FREE_STATES := [PlayerAnimator.ANIM_GLIDE, PlayerAnimator.ANIM_GLIDE_TURN,
		PlayerAnimator.ANIM_CLIMB, PlayerAnimator.ANIM_CLIMB_LEDGE]


func _init() -> void:
	body_handle = PlayerArt.KNUCKLES_HANDLE


func body_anim(state: int) -> int:
	return BODY.get(state, BODY[PlayerAnimator.ANIM_IDLE])


func aligns_feet(state: int) -> bool:
	return super(state) and not FREE_STATES.has(state)


## La medida de la animación 30 es la mediana de sus dos poses: de rodillas
## flotaría.
func foot_line_override(state: int) -> int:
	return KNEEL_FOOT_LINE if state == PlayerAnimator.ANIM_GET_UP else NO_ANIM


func fixed_frame(p: Player, state: int) -> int:
	match state:
		PlayerAnimator.ANIM_GLIDE_TURN:
			return GLIDE_FRONT_IMAGE
		PlayerAnimator.ANIM_GET_UP:
			return KNEEL_IMAGE
		PlayerAnimator.ANIM_CLIMB:
			# Una imagen por fase de la escalada, que lleva la simulación.
			return p.character.pose_frame()
		PlayerAnimator.ANIM_CLIMB_LEDGE:
			return LEDGE_REACH_IMAGE if p.character.pose_frame() < LEDGE_HANG_STEPS else KNEEL_IMAGE
	return NO_ANIM


func hugs_wall(p: Player, state: int) -> bool:
	if state == PlayerAnimator.ANIM_CLIMB_LEDGE:
		return p.character.pose_frame() < LEDGE_HANG_STEPS
	return state == PlayerAnimator.ANIM_CLIMB


## La mano o el pie que toca cambia de una imagen a otra.
func wall_contact_per_frame() -> bool:
	return true


## Subiendo al borde: colgado, se dibuja en la columna de la pared aunque el
## centro ya haya avanzado; arriba, de rodillas en el sitio donde va a acabar.
func draw_shift(p: Player, state: int) -> Vector2i:
	if state != PlayerAnimator.ANIM_CLIMB_LEDGE:
		return Vector2i.ZERO
	var step := p.character.pose_frame()
	if step < LEDGE_HANG_STEPS:
		var moved := 0
		for i in step + 1:
			moved += C.CLIMB_LEDGE_STEPS[i].x
		return Vector2i(-p.character.wall_side() * moved, 0)
	var rest := p.character.pose_offset()
	return rest + Vector2i(0, p.character.height_radius + PlayerAnimator.FLOOR_GAP - KNEEL_FOOT_LINE)
