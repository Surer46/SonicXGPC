class_name ActCatalog
extends RefCounted
## Catálogo único de zonas y actos en orden de juego (A88 / A97).
##
## Contiene todo el juego con sus escenas previstas aunque aún no existan.
## Portar una zona o acto es crear su escena y quitar "en_desarrollo" cuando
## esté listo, sin tocar Act Select. El estado de cada acto (LISTO,
## EN_DESARROLLO o PENDIENTE) y su jugabilidad se calculan en este único sitio.

enum ActState {
	LISTO,
	EN_DESARROLLO,
	PENDIENTE,
}

const ZONES: Array[Dictionary] = [
	{
		"id": "the_doomsday",
		"nombre": "THE DOOMSDAY",
		"miniatura": "res://assets/ui/zonas/the_doomsday.png",
		"personajes": ["sonic"],
		"actos": [
			{"nombre": "START", "escena": "res://levels/the_doomsday/flight/the_doomsday.tscn"},
		],
	},
	{
		"id": "final_fall",
		"nombre": "FINAL FALL",
		"miniatura": "res://assets/ui/zonas/final_fall.png",
		"actos": [
			{"nombre": "ACT 1", "escena": "res://levels/final_fall/act_1/final_fall_1.tscn"},
			{
				"nombre": "ACT 2",
				"escena": "res://levels/final_fall/act_2/final_fall_2.tscn",
				"cinematica": "res://levels/angel_island_destruction/angel_island_destruction.tscn",
			},
		],
	},
	{
		"id": "peak_panic",
		"nombre": "PEAK PANIC",
		"miniatura": "res://assets/ui/zonas/peak_panic.png",
		"actos": [
			{"nombre": "ACT 1", "escena": "res://levels/peak_panic/act_1/peak_panic_1.tscn"},
			{"nombre": "ACT 2", "escena": "res://levels/peak_panic/act_2/peak_panic_2.tscn"},
		],
	},
	{
		"id": "wood_works",
		"nombre": "WOOD WORKS",
		"miniatura": "res://assets/ui/zonas/wood_works.png",
		"en_desarrollo": true,
		"actos": [
			{"nombre": "ACT 1", "escena": "res://levels/wood_works/act_1/wood_works_1.tscn"},
			{"nombre": "ACT 2", "escena": "res://levels/wood_works/act_2/wood_works_2.tscn"},
		],
	},
	{
		"id": "desert_dash",
		"nombre": "DESERT DASH",
		"miniatura": "res://assets/ui/zonas/desert_dash.png",
		"en_desarrollo": true,
		"actos": [
			{"nombre": "ACT 1", "escena": "res://levels/desert_dash/act_1/desert_dash_1.tscn"},
			{"nombre": "ACT 2", "escena": "res://levels/desert_dash/act_2/desert_dash_2.tscn"},
		],
	},
	{
		"id": "palm_paradiso",
		"nombre": "PALM PARADISO",
		"miniatura": "res://assets/ui/zonas/palm_paradiso.png",
		"actos": [
			{"nombre": "ACT 1", "escena": "res://levels/palm_paradiso/palm_paradiso_1.tscn"},
			{"nombre": "ACT 2", "escena": "res://levels/palm_paradiso/palm_paradiso_2.tscn"},
		],
	},
	{
		"id": "cosmic_chasm",
		"nombre": "COSMIC CHASM",
		"miniatura": "res://assets/ui/zonas/cosmic_chasm.png",
		"actos": [
			{"nombre": "ACT 1", "escena": "res://levels/cosmic_chasm/cosmic_chasm_1.tscn"},
			{"nombre": "ACT 2", "escena": "res://levels/cosmic_chasm/cosmic_chasm_2.tscn"},
		],
	},
	{
		"id": "golden_gate",
		"nombre": "GOLDEN GATE",
		"miniatura": "res://assets/ui/zonas/golden_gate.png",
		"actos": [
			{"nombre": "ACT 1", "escena": "res://levels/golden_gate/golden_gate_1.tscn"},
			{"nombre": "ACT 2", "escena": "res://levels/golden_gate/golden_gate_2.tscn"},
		],
	},
	{
		"id": "hydro_haven",
		"nombre": "HYDRO HAVEN",
		"miniatura": "res://assets/ui/zonas/hydro_haven.png",
		"actos": [
			{"nombre": "ACT 1", "escena": "res://levels/hydro_haven/hydro_haven_1.tscn"},
			{"nombre": "ACT 2", "escena": "res://levels/hydro_haven/hydro_haven_2.tscn"},
		],
	},
	{
		"id": "cyber_city",
		"nombre": "CYBER CITY",
		"miniatura": "res://assets/ui/zonas/cyber_city.png",
		"actos": [
			{"nombre": "ACT 1", "escena": "res://levels/cyber_city/cyber_city_1.tscn"},
		],
	},
	{
		"id": "robotic_resort",
		"nombre": "ROBOTIC RESORT",
		"miniatura": "res://assets/ui/zonas/robotic_resort.png",
		"actos": [
			{"nombre": "ACT 1", "escena": "res://levels/robotic_resort/robotic_resort_1.tscn"},
			{"nombre": "ACT 2", "escena": "res://levels/robotic_resort/robotic_resort_2.tscn"},
		],
	},
	{
		"id": "chaos_central",
		"nombre": "CHAOS CENTRAL",
		"miniatura": "res://assets/ui/zonas/chaos_central.png",
		"actos": [
			{"nombre": "ACT 1", "escena": "res://levels/chaos_central/chaos_central_1.tscn"},
			{"nombre": "ACT 2", "escena": "res://levels/chaos_central/chaos_central_2.tscn"},
		],
	},
	{
		"id": "sunken_star",
		"nombre": "SUNKEN STAR",
		"miniatura": "res://assets/ui/zonas/sunken_star.png",
		"actos": [
			{"nombre": "ACT 1", "escena": "res://levels/sunken_star/sunken_star_1.tscn"},
			{"nombre": "ACT 2", "escena": "res://levels/sunken_star/sunken_star_2.tscn"},
		],
	},
	{
		"id": "furious_finale",
		"nombre": "FURIOUS FINALE",
		"miniatura": "res://assets/ui/zonas/furious_finale.png",
		"actos": [
			{"nombre": "ACT 1", "escena": "res://levels/furious_finale/furious_finale_1.tscn"},
			{"nombre": "ACT 2", "escena": "res://levels/furious_finale/furious_finale_2.tscn"},
			{"nombre": "ACT 3", "escena": "res://levels/furious_finale/furious_finale_3.tscn"},
		],
	},
]


static func scene_exists(path: String) -> bool:
	if path == "":
		return false
	return FileAccess.file_exists(path) or ResourceLoader.exists(path)


## True si la zona admite al personaje indicado. Una zona sin la clave
## "personajes" (o con lista vacía) admite a todos.
static func zone_allows_character(zone: Dictionary, character_id: String) -> bool:
	if character_id == "" or not zone.has("personajes"):
		return true
	var raw_chars: Variant = zone.get("personajes", [])
	if typeof(raw_chars) != TYPE_ARRAY:
		return true
	var chars: Array = raw_chars
	if chars.is_empty():
		return true
	for entry in chars:
		if str(entry) == character_id:
			return true
	return false


## Índice de la primera zona que admite al personaje dado (o -1 si no hay).
static func first_zone_index(character_id: String, source_zones: Array = ZONES) -> int:
	for i in source_zones.size():
		var zone_var: Variant = source_zones[i]
		if typeof(zone_var) == TYPE_DICTIONARY and zone_allows_character(zone_var as Dictionary, character_id):
			return i
	return -1


## Id de la primera zona que admite al personaje dado (o "" si no hay).
static func first_zone_id(character_id: String, source_zones: Array = ZONES) -> String:
	var idx := first_zone_index(character_id, source_zones)
	if idx < 0:
		return ""
	return str((source_zones[idx] as Dictionary).get("id", ""))


## Único lugar que calcula el estado de un acto:
## LISTO (existe y sin "en_desarrollo"), EN_DESARROLLO (existe con la marca)
## o PENDIENTE (la escena no existe o está vacía).
static func act_state(
	act: Dictionary,
	zone_in_development: bool = false,
	check_scene_exists: bool = true
) -> ActState:
	var escena := str(act.get("escena", ""))
	if escena == "":
		return ActState.PENDIENTE
	if check_scene_exists and not scene_exists(escena):
		return ActState.PENDIENTE
	if zone_in_development or bool(act.get("en_desarrollo", false)):
		return ActState.EN_DESARROLLO
	return ActState.LISTO


## Devuelve solo las zonas con al menos un acto existente (LISTO, o también
## EN_DESARROLLO si include_in_development es true). Usado por START GAME y
## progresión lineal de escenas.
static func available_zones(
	source_zones: Array = ZONES,
	check_scene_exists: bool = true,
	include_in_development: bool = false
) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for zone_var in source_zones:
		if typeof(zone_var) != TYPE_DICTIONARY:
			continue
		var zone: Dictionary = zone_var
		var zone_in_dev := bool(zone.get("en_desarrollo", false))
		var raw_acts: Variant = zone.get("actos", [])
		if typeof(raw_acts) != TYPE_ARRAY:
			continue
		var valid_acts: Array[Dictionary] = []
		for act_var in raw_acts:
			if typeof(act_var) != TYPE_DICTIONARY:
				continue
			var act: Dictionary = act_var
			var state := act_state(act, zone_in_dev, check_scene_exists)
			if state == ActState.PENDIENTE:
				continue
			if state == ActState.EN_DESARROLLO and not include_in_development:
				continue
			valid_acts.append({
				"nombre": str(act.get("nombre", "")),
				"escena": str(act.get("escena", "")),
				"estado": state,
				"en_desarrollo": state == ActState.EN_DESARROLLO,
			})
		if valid_acts.is_empty():
			continue
		out.append({
			"id": str(zone.get("id", "")),
			"nombre": str(zone.get("nombre", "")),
			"miniatura": str(zone.get("miniatura", "")),
			"en_desarrollo": zone_in_dev,
			"actos": valid_acts,
		})
	return out


## Devuelve el catálogo completo para Act Select, manteniendo todas las zonas
## (incluso las que no tienen ningún acto jugable) con el estado y jugabilidad
## calculados en un solo lugar:
## - Debug: jugables LISTO y EN_DESARROLLO; PENDIENTE queda bloqueado.
## - Publicación: jugables solo los LISTO alcanzados según GameProgress.
## - Si character_id no es "", una zona que no lo admite queda no jugable y
##   bloqueada (también en depuración).
static func visible_zones(
	source_zones: Array = ZONES,
	check_scene_exists: bool = true,
	character_id: String = ""
) -> Array[Dictionary]:
	var is_debug := GameProgress.is_debug_build()
	var completed := GameProgress.completed_acts()
	var ready_index := 0
	var out: Array[Dictionary] = []

	for zone_var in source_zones:
		if typeof(zone_var) != TYPE_DICTIONARY:
			continue
		var zone: Dictionary = zone_var
		var zone_in_dev := bool(zone.get("en_desarrollo", false))
		var allowed := zone_allows_character(zone, character_id)
		var raw_acts: Variant = zone.get("actos", [])
		if typeof(raw_acts) != TYPE_ARRAY:
			continue
		var built_acts: Array[Dictionary] = []
		var zone_playable := false
		for act_var in raw_acts:
			if typeof(act_var) != TYPE_DICTIONARY:
				continue
			var act: Dictionary = act_var
			var state := act_state(act, zone_in_dev, check_scene_exists)
			var playable := false
			if is_debug:
				playable = allowed and (state == ActState.LISTO or state == ActState.EN_DESARROLLO)
			elif state == ActState.LISTO:
				# El avance cuenta todos los actos listos, admita o no la zona al
				# personaje: completed_acts() los cuenta igual.
				playable = allowed and ready_index < completed
				ready_index += 1
			if playable:
				zone_playable = true
			built_acts.append({
				"nombre": str(act.get("nombre", "")),
				"escena": str(act.get("escena", "")),
				"estado": state,
				"en_desarrollo": state == ActState.EN_DESARROLLO,
				"jugable": playable,
				"bloqueado": not playable,
			})
		if built_acts.is_empty():
			continue
		out.append({
			"id": str(zone.get("id", "")),
			"nombre": str(zone.get("nombre", "")),
			"miniatura": str(zone.get("miniatura", "")),
			"en_desarrollo": zone_in_dev,
			"jugable": zone_playable,
			"bloqueada": not zone_playable,
			"actos": built_acts,
		})
	return out


## Primera escena jugable del catálogo (fuente única para START GAME).
## Salta las zonas/actos marcados con "en_desarrollo": true.
static func first_act_scene(source_zones: Array = ZONES) -> String:
	var avail := available_zones(source_zones, true, false)
	if avail.is_empty():
		return ""
	var acts: Array = avail[0]["actos"]
	if acts.is_empty():
		return ""
	return str((acts[0] as Dictionary)["escena"])


## Lista plana de escenas en orden de juego: los actos terminados, que son los
## que encadena la partida. Con check_scene_exists = false, el recorrido previsto
## entero (también lo que falta por hacer).
static func all_act_scenes(
	source_zones: Array = ZONES,
	check_scene_exists: bool = true
) -> Array[String]:
	var out: Array[String] = []
	for zone in available_zones(source_zones, check_scene_exists, not check_scene_exists):
		var acts: Array = zone["actos"]
		for act in acts:
			out.append(str((act as Dictionary)["escena"]))
	return out


## Devuelve la escena del siguiente acto jugable en el catálogo tras
## current_scene, o "" si no hay siguiente.
static func next_act_scene(
	current_scene: String,
	source_zones: Array = ZONES,
	check_scene_exists: bool = true
) -> String:
	if current_scene == "":
		return ""
	var scenes := all_act_scenes(source_zones, check_scene_exists)
	var idx := scenes.find(current_scene)
	if idx < 0 or idx + 1 >= scenes.size():
		return ""
	return scenes[idx + 1]


## Índice de la zona del acto que sigue a current_scene, o -1 si no hay (A361).
static func zone_index_after(
	current_scene: String,
	source_zones: Array = ZONES,
	check_scene_exists: bool = true
) -> int:
	var next := next_act_scene(current_scene, source_zones, check_scene_exists)
	if next == "":
		return -1
	for i in source_zones.size():
		for act: Dictionary in source_zones[i]["actos"]:
			if str(act.get("escena", "")) == next:
				return i
	return -1


## Devuelve la escena de cinemática declarada tras current_scene, o "".
static func cutscene_after(current_scene: String, source_zones: Array = ZONES) -> String:
	if current_scene == "":
		return ""
	for zone_var in source_zones:
		if typeof(zone_var) != TYPE_DICTIONARY:
			continue
		var raw_acts: Variant = (zone_var as Dictionary).get("actos", [])
		if typeof(raw_acts) != TYPE_ARRAY:
			continue
		for act_var in raw_acts:
			if typeof(act_var) == TYPE_DICTIONARY and str((act_var as Dictionary).get("escena", "")) == current_scene:
				return str((act_var as Dictionary).get("cinematica", ""))
	return ""


static func is_catalog_scene(scene_path: String, source_zones: Array = ZONES) -> bool:
	if scene_path == "":
		return false
	for zone_var in source_zones:
		if typeof(zone_var) != TYPE_DICTIONARY:
			continue
		var raw_acts: Variant = (zone_var as Dictionary).get("actos", [])
		if typeof(raw_acts) != TYPE_ARRAY:
			continue
		for act_var in raw_acts:
			if typeof(act_var) == TYPE_DICTIONARY and str((act_var as Dictionary).get("escena", "")) == scene_path:
				return true
	return false
