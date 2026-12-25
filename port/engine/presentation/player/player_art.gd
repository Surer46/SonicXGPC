class_name PlayerArt
extends RefCounted
## Objeto de Fusion con el que se dibuja cada personaje, y cuáles están en uso
## (la caché de animaciones los conserva al cambiar de zona).

const C = preload("res://engine/physics_constants.gd")

const SONIC_HANDLE := 372    # PlayerSkin_Sonic
const TAILS_HANDLE := 385    # PlayerSkin_Tails
## Knuckles aún no tiene sus imágenes: se dibuja como Sonic.
const HANDLES := {
	C.CHARACTER_SONIC: SONIC_HANDLE,
	C.CHARACTER_TAILS: TAILS_HANDLE,
	C.CHARACTER_KNUCKLES: SONIC_HANDLE,
}

static var _in_use: Array[int] = [SONIC_HANDLE]


static func handle_for(character_id: int) -> int:
	return int(HANDLES.get(character_id, SONIC_HANDLE))


## Personajes del nivel que se va a montar: sustituye a los anteriores.
static func use(character_ids: Array[int]) -> void:
	_in_use.clear()
	for id in character_ids:
		keep(handle_for(id))


## Añade uno en uso (otro jugador con otro personaje).
static func keep(handle: int) -> void:
	if not _in_use.has(handle):
		_in_use.append(handle)


static func is_in_use(handle: int) -> bool:
	return _in_use.has(handle)
