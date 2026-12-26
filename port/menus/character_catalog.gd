class_name CharacterCatalog
extends RefCounted
## Catálogo de personajes jugables y pendientes para Act Select (A97).
##
## Portar un personaje nuevo es marcar "listo": true aquí sin rehacer la
## pantalla. Un acto se puede abrir con un personaje listo o, solo en
## depuración, con uno marcado "en_desarrollo" (se ve con la marca DEV).
## "codigo" es el identificador con el que lo conoce la simulación.

const C = preload("res://engine/physics_constants.gd")

const ID_SONIC := "sonic"
const ID_TAILS := "tails"
const ID_KNUCKLES := "knuckles"

const CHARACTERS: Array[Dictionary] = [
	{
		"id": ID_SONIC,
		"nombre": "SONIC",
		"retrato": "res://assets/ui/personajes/sonic.png",
		"codigo": C.CHARACTER_SONIC,
		"listo": true,
	},
	{
		"id": ID_TAILS,
		"nombre": "TAILS",
		"retrato": "res://assets/ui/personajes/tails.png",
		"codigo": C.CHARACTER_TAILS,
		"listo": true,
		"inicio_cinematica": "res://levels/the_doomsday/death_egg_fall/death_egg_fall.tscn",
	},
	{
		"id": ID_KNUCKLES,
		"nombre": "KNUCKLES",
		"retrato": "res://assets/ui/personajes/knuckles.png",
		"codigo": C.CHARACTER_KNUCKLES,
		"listo": true,
		"inicio_cinematica": "res://levels/the_doomsday/death_egg_fall/death_egg_fall.tscn",
		"segunda_cinematica": "res://levels/knuckles_cutscene/knuckles_cutscene.tscn",
	},
]


static func all_characters(source: Array = CHARACTERS) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for entry_var in source:
		if typeof(entry_var) != TYPE_DICTIONARY:
			continue
		var entry: Dictionary = entry_var
		var listo := bool(entry.get("listo", false))
		out.append({
			"id": str(entry.get("id", "")),
			"nombre": str(entry.get("nombre", "")),
			"retrato": str(entry.get("retrato", "")),
			"listo": listo,
			# Se puede elegir. Si es true y "listo" no, lleva la marca DEV.
			"jugable": listo or (bool(entry.get("en_desarrollo", false))
					and GameProgress.is_debug_build()),
			"inicio_cinematica": str(entry.get("inicio_cinematica", "")),
			"segunda_cinematica": str(entry.get("segunda_cinematica", "")),
		})
	return out


static func ready_characters(source: Array = CHARACTERS) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for entry in all_characters(source):
		if bool(entry["listo"]):
			out.append(entry)
	return out


static func find_character(character_id: String, source: Array = CHARACTERS) -> Dictionary:
	if character_id == "":
		return {}
	for entry in all_characters(source):
		if str(entry["id"]) == character_id:
			return entry
	return {}


## ¿Se puede jugar con él en esta compilación? (listo, o en desarrollo en
## depuración).
static func is_ready(character_id: String, source: Array = CHARACTERS) -> bool:
	var entry := find_character(character_id, source)
	return not entry.is_empty() and bool(entry["jugable"])


## C.CHARACTER_* del personaje; sin id (escena abierta sin menú), Sonic.
static func code_of(character_id: String, source: Array = CHARACTERS) -> int:
	for entry: Dictionary in source:
		if str(entry.get("id", "")) == character_id:
			return int(entry.get("codigo", C.CHARACTER_SONIC))
	return C.CHARACTER_SONIC


## Escena de cinemática de comienzo al iniciar una partida nueva con este
## personaje ("" si no tiene).
static func start_cutscene(character_id: String, source: Array = CHARACTERS) -> String:
	var entry := find_character(character_id, source)
	return str(entry.get("inicio_cinematica", "")) if not entry.is_empty() else ""


## Segunda cinemática al iniciar una partida nueva con este personaje ("" si no
## tiene).
static func second_cutscene(character_id: String, source: Array = CHARACTERS) -> String:
	var entry := find_character(character_id, source)
	return str(entry.get("segunda_cinematica", "")) if not entry.is_empty() else ""


static func default_character_id(source: Array = CHARACTERS) -> String:
	var ready := ready_characters(source)
	if not ready.is_empty():
		return str(ready[0]["id"])
	var all := all_characters(source)
	if not all.is_empty():
		return str(all[0]["id"])
	return ""
