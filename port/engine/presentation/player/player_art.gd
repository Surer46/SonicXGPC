class_name PlayerArt
extends RefCounted
## Con qué dibujo (PlayerSkin) va cada personaje, y qué objetos de Fusion están
## en uso (la caché de animaciones los conserva al cambiar de zona).

const C = preload("res://engine/physics_constants.gd")

const KNUCKLES_HANDLE := 227    # Knuckles
const SONIC_HANDLE := 372       # PlayerSkin_Sonic
const TAILS_HANDLE := 385       # PlayerSkin_Tails
const TAILS_TAIL_HANDLE := 325  # PlayerSkin_Tails'Tails

static var _in_use: Array[int] = [SONIC_HANDLE]
## character_id -> PlayerSkin.
static var _skins := {}


static func skin_for(character_id: int) -> PlayerSkin:
	if not _skins.has(character_id):
		match character_id:
			C.CHARACTER_TAILS:
				_skins[character_id] = TailsSkin.new()
			C.CHARACTER_KNUCKLES:
				_skins[character_id] = KnucklesSkin.new()
			_:
				_skins[character_id] = SonicSkin.new()
	return _skins[character_id]


## Objeto del cuerpo del personaje.
static func handle_for(character_id: int) -> int:
	return skin_for(character_id).body_handle


## Personajes del nivel que se va a montar: sustituye a los anteriores.
static func use(character_ids: Array[int]) -> void:
	_in_use.clear()
	for id in character_ids:
		for handle in skin_for(id).handles():
			keep(handle)


## Añade uno en uso (otro jugador con otro personaje).
static func keep(handle: int) -> void:
	if not _in_use.has(handle):
		_in_use.append(handle)


static func is_in_use(handle: int) -> bool:
	return _in_use.has(handle)
