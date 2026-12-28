class_name SonicSkin
extends PlayerSkin
## PlayerSkin_Sonic (object_handle 372). Los estados de PlayerAnimator llevan
## sus índices, así que la traducción es la identidad de la base, salvo la
## transformación. Sin colas.

const TRANSFORM_ANIM := 25  # F9 #912


func _init() -> void:
	body_handle = PlayerArt.SONIC_HANDLE


func body_anim(state: int) -> int:
	return TRANSFORM_ANIM if state == PlayerAnimator.ANIM_TRANSFORM else state
