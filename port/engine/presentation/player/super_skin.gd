class_name SuperSkin
extends PlayerSkin
## El dibujo de la forma Super (A468; docs/eventos/super-formas.md): otros
## objetos de Fusion y, en algunos estados, otra animación. Lo demás (pies,
## pared, imagen fija) es lo de la ficha normal del personaje. Una instancia por
## personaje, compartida y sin estado de partida.

const C = preload("res://engine/physics_constants.gd")

const SONIC_SUPER_HANDLE := 282      # PlayerSkin_Sonic 2
const KNUCKLES_SUPER_HANDLE := 488   # Super Knuckles
const TAILS_SUPER_HANDLE := 889      # PlayerSkin_SuperTails
const TAILS_SUPER_TAIL_HANDLE := 899 # PlayerSkin_TailsSuperTails

## Estados que en Super llevan otra animación que la normal (F9 #893, #914,
## #915). Ahogo y carrera rápida no tienen fila propia: la de muerte y correr.
const SONIC_ANIMS := {
	PlayerAnimator.ANIM_RUN_FAST: 2,
	PlayerAnimator.ANIM_DROWN: 4,
	PlayerAnimator.ANIM_WALL: 25,
	PlayerAnimator.ANIM_VICTORY: 30,
	PlayerAnimator.ANIM_BAR_SPIN: 26,
	PlayerAnimator.ANIM_FLOAT_SPIN: 27,
	PlayerAnimator.ANIM_BREATHE: 31,
}
const TAILS_ANIMS := {
	PlayerAnimator.ANIM_BREATHE: 35,
}
const KNUCKLES_ANIMS := {
	PlayerAnimator.ANIM_DROWN: 4,
	PlayerAnimator.ANIM_VICTORY: 31,
	PlayerAnimator.ANIM_BAR_SPIN: 33,
	PlayerAnimator.ANIM_BREATHE: 32,
	PlayerAnimator.ANIM_FLOAT_SPIN: 34,
}

static var _forms := {}

var base: PlayerSkin = null
var _anims := {}


static func for_character(character_id: int) -> SuperSkin:
	if not _forms.has(character_id):
		var form := SuperSkin.new()
		form.base = PlayerArt.skin_for(character_id)
		match character_id:
			C.CHARACTER_TAILS:
				form.body_handle = TAILS_SUPER_HANDLE
				form.tail_handle = TAILS_SUPER_TAIL_HANDLE
				form._anims = TAILS_ANIMS
			C.CHARACTER_KNUCKLES:
				form.body_handle = KNUCKLES_SUPER_HANDLE
				form._anims = KNUCKLES_ANIMS
			_:
				form.body_handle = SONIC_SUPER_HANDLE
				form._anims = SONIC_ANIMS
		_forms[character_id] = form
	return _forms[character_id]


## Se ve la forma Super: activa y ya transformado.
static func is_drawn(p: Player) -> bool:
	return p.super_form.active and p.super_form.transform_ticks == 0


## false si el objeto Super no trae la animación del estado (los trucos en
## tabla de Sonic): se sigue viendo la ficha normal.
func covers(state: int) -> bool:
	var data := PlayerAnimationData.for_object(body_handle)
	return data != null and data.has_animation(body_anim(state))


func body_anim(state: int) -> int:
	return _anims[state] if _anims.has(state) else base.body_anim(state)


func tail_anim(state: int) -> int:
	return base.tail_anim(state)


func aligns_feet(state: int) -> bool:
	return base.aligns_feet(state)


func foot_line_override(state: int) -> int:
	return base.foot_line_override(state)


func fixed_frame(p: Player, state: int) -> int:
	return base.fixed_frame(p, state)


func hugs_wall(p: Player, state: int) -> bool:
	return base.hugs_wall(p, state)


func wall_contact_per_frame() -> bool:
	return base.wall_contact_per_frame()


func draw_shift(p: Player, state: int) -> Vector2i:
	return base.draw_shift(p, state)
