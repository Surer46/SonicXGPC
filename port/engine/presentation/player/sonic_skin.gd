class_name SonicSkin
extends PlayerSkin
## PlayerSkin_Sonic (object_handle 372). Los estados de PlayerAnimator llevan
## sus índices, así que la traducción es la identidad de la base, salvo la
## transformación. Sin colas.

const TRANSFORM_ANIM := 25  # F9 #912
## Poses de la tabla que se apoyan en el suelo; la del truco no.
const BOARD_GROUND_POSES: Array[int] = [PlayerBoard.POSE_FLAT, PlayerBoard.POSE_DOWN,
		PlayerBoard.POSE_STEEP, PlayerBoard.POSE_UP]


func _init() -> void:
	body_handle = PlayerArt.SONIC_HANDLE


func rests_on_edge(state: int) -> bool:
	return BOARD_GROUND_POSES.has(state)


func edge_poses() -> Array[int]:
	return BOARD_GROUND_POSES


func body_anim(state: int) -> int:
	return TRANSFORM_ANIM if state == PlayerAnimator.ANIM_TRANSFORM else state
