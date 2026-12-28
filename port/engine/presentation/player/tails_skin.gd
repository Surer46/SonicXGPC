class_name TailsSkin
extends PlayerSkin
## PlayerSkin_Tails (object_handle 385) y sus colas, PlayerSkin_Tails'Tails
## (325). Índices de los eventos G105 del frame 9 (#859-#914).
##
## Las colas solo se dibujan en bola/rodando (anim 7) y spindash (anim 13): en
## las demás poses las imágenes del cuerpo ya las traen (o G105 pone la 17, que
## es transparente), y dibujarlas otra vez las vería dobles. G227 del original
## las muestra y las vuelve a ocultar por error (docs/personajes/tails.md, 6).

## Estado -> índice de PlayerSkin_Tails.
const BODY := {
	PlayerAnimator.ANIM_IDLE: 0,           # #861
	PlayerAnimator.ANIM_WALK: 1,           # #865
	PlayerAnimator.ANIM_RUN: 2,            # #867
	PlayerAnimator.ANIM_RUN_FAST: 2,       # #866: no tiene carrera rápida
	PlayerAnimator.ANIM_DEATH: 4,          # #893
	PlayerAnimator.ANIM_DROWN: 4,          # sin imagen de ahogo: la de muerte
	PlayerAnimator.ANIM_ROLL: 7,           # #864, #886, #891
	PlayerAnimator.ANIM_HURT: 8,           # #892
	PlayerAnimator.ANIM_DUCK: 10,          # #888
	PlayerAnimator.ANIM_LOOK_UP: 11,       # #887
	PlayerAnimator.ANIM_SPINDASH: 13,      # #890
	PlayerAnimator.ANIM_SPRING_UP: 14,     # #905, #908
	PlayerAnimator.ANIM_HANG: 15,          # #910
	PlayerAnimator.ANIM_SKID: 16,          # #889
	PlayerAnimator.ANIM_FLY: 19,           # #894
	PlayerAnimator.ANIM_FLY_TIRED: 20,     # #895
	PlayerAnimator.ANIM_SWIM: 22,          # #896
	PlayerAnimator.ANIM_SWIM_TIRED: 23,    # #897
	PlayerAnimator.ANIM_SPRING_FALL: 24,   # #906, #909
	PlayerAnimator.ANIM_VICTORY: 25,       # #914
	PlayerAnimator.ANIM_PUSH_RIGHT: 26,    # #859
	PlayerAnimator.ANIM_PUSH_LEFT: 27,     # #860
	PlayerAnimator.ANIM_BALANCE_RIGHT: 28, # #862
	PlayerAnimator.ANIM_BALANCE_LEFT: 29,  # #863
	PlayerAnimator.ANIM_WALL: 15,          # no se agarra a paredes: colgado
	PlayerAnimator.ANIM_TRANSFORM: 30,     # #912
	PlayerAnimator.ANIM_BAR_SPIN: 31,      # Y==50
	PlayerAnimator.ANIM_BREATHE: 36,       # #1106 (cola oculta)
	PlayerAnimator.ANIM_FLOAT_SPIN: 32,    # Y==112
}

## Estado -> índice de PlayerSkin_Tails'Tails.
const TAILS := {
	PlayerAnimator.ANIM_ROLL: 7,           # G105 #864, #886, #891
	PlayerAnimator.ANIM_SPINDASH: 13,      # #890
}

## Donde la medida de la imagen no es la de los pies. Corriendo, las colas en
## hélice bajan hasta 18 px y las zapatillas acaban a 11: sin esto flotaba. En
## la subida del resorte las colas bajan a 22 y lo subían 6 px: queda donde lo
## pone Fusion (height_radius + FLOOR_GAP).
const FOOT_LINES := {
	PlayerAnimator.ANIM_RUN: 12,
	PlayerAnimator.ANIM_RUN_FAST: 12,
	PlayerAnimator.ANIM_SPRING_UP: 16,
}


func _init() -> void:
	body_handle = PlayerArt.TAILS_HANDLE
	tail_handle = PlayerArt.TAILS_TAIL_HANDLE


func body_anim(state: int) -> int:
	return BODY.get(state, BODY[PlayerAnimator.ANIM_IDLE])


func tail_anim(state: int) -> int:
	return TAILS.get(state, NO_ANIM)


func foot_line_override(state: int) -> int:
	return FOOT_LINES.get(state, NO_ANIM)


## Colgado, manda la mano (el hotspot de Fusion), no los pies.
func aligns_feet(state: int) -> bool:
	return super(state) and state != PlayerAnimator.ANIM_HANG
