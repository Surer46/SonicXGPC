class_name KnucklesMoves
extends CharacterMoves
## Ficha de Knuckles: mide como Sonic y salta menos. Todavía sin habilidades.


func _init() -> void:
	id = C.CHARACTER_KNUCKLES
	jump_force = C.JUMP_FORCE_KNUCKLES
	uw_jump_force = C.UW_JUMP_FORCE_KNUCKLES
