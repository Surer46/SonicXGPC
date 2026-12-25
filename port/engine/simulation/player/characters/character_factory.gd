class_name CharacterFactory
extends RefCounted
## Único sitio que crea la ficha de un personaje a partir de C.CHARACTER_*.

const C = preload("res://engine/physics_constants.gd")


## Ficha nueva (una por jugador, regla 6c).
static func create(character_id: int) -> CharacterMoves:
	match character_id:
		C.CHARACTER_TAILS:
			return TailsMoves.new()
		C.CHARACTER_KNUCKLES:
			return KnucklesMoves.new()
	return SonicMoves.new()
