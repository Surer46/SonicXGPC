class_name ActCatalog
extends RefCounted
## Catálogo único de zonas y actos jugables en orden de juego (A88).
##
## Portar una zona nueva es añadir una entrada en ZONES con su nombre,
## miniatura y lista de actos {nombre, escena}. Los actos cuya escena no
## exista no se muestran y las zonas que queden sin actos tampoco.
## START GAME y Act Select leen de aquí: una sola fuente.

const ZONES: Array[Dictionary] = [
	{
		"id": "the_doomsday",
		"nombre": "THE DOOMSDAY",
		"miniatura": "res://assets/ui/zonas/the_doomsday.png",
		"actos": [
			{"nombre": "START", "escena": "res://levels/the_doomsday/the_doomsday.tscn"},
		],
	},
	{
		"id": "final_fall",
		"nombre": "FINAL FALL",
		"miniatura": "res://assets/ui/zonas/final_fall.png",
		"actos": [
			{"nombre": "ACT 1", "escena": "res://levels/final_fall/final_fall_1.tscn"},
			{"nombre": "ACT 2", "escena": "res://levels/final_fall/final_fall_2.tscn"},
		],
	},
]


static func scene_exists(path: String) -> bool:
	if path == "":
		return false
	return FileAccess.file_exists(path) or ResourceLoader.exists(path)


## Devuelve las zonas con al menos un acto válido (cuya escena existe si
## check_scene_exists es true), manteniendo el orden del catálogo. Si
## include_in_development es false, omite las zonas con "en_desarrollo": true.
static func available_zones(
	source_zones: Array = ZONES,
	check_scene_exists: bool = true,
	include_in_development: bool = true
) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for zone_var in source_zones:
		if typeof(zone_var) != TYPE_DICTIONARY:
			continue
		var zone: Dictionary = zone_var
		var in_dev := bool(zone.get("en_desarrollo", false))
		if in_dev and not include_in_development:
			continue
		var raw_acts: Variant = zone.get("actos", [])
		if typeof(raw_acts) != TYPE_ARRAY:
			continue
		var valid_acts: Array[Dictionary] = []
		for act_var in raw_acts:
			if typeof(act_var) != TYPE_DICTIONARY:
				continue
			var act: Dictionary = act_var
			var escena := str(act.get("escena", ""))
			if escena == "":
				continue
			if check_scene_exists and not scene_exists(escena):
				continue
			valid_acts.append({
				"nombre": str(act.get("nombre", "")),
				"escena": escena,
			})
		if valid_acts.is_empty():
			continue
		out.append({
			"id": str(zone.get("id", "")),
			"nombre": str(zone.get("nombre", "")),
			"miniatura": str(zone.get("miniatura", "")),
			"en_desarrollo": in_dev,
			"actos": valid_acts,
		})
	return out


## Filtra el catálogo según GameProgress: en debug muestra todos los actos
## disponibles (incluyendo zonas en desarrollo); en publicación, omite zonas
## en desarrollo y muestra solo los primeros GameProgress.completed_acts().
static func visible_zones(
	source_zones: Array = ZONES,
	check_scene_exists: bool = true
) -> Array[Dictionary]:
	if GameProgress.is_debug_build():
		return available_zones(source_zones, check_scene_exists, true)
	var avail := available_zones(source_zones, check_scene_exists, false)
	var remaining := GameProgress.completed_acts()
	if remaining <= 0:
		return []
	var out: Array[Dictionary] = []
	for zone in avail:
		if remaining <= 0:
			break
		var acts: Array = zone["actos"]
		var take := mini(remaining, acts.size())
		if take <= 0:
			continue
		var subset: Array[Dictionary] = []
		for i in take:
			subset.append((acts[i] as Dictionary).duplicate())
		out.append({
			"id": str(zone["id"]),
			"nombre": str(zone["nombre"]),
			"miniatura": str(zone["miniatura"]),
			"en_desarrollo": bool(zone.get("en_desarrollo", false)),
			"actos": subset,
		})
		remaining -= take
	return out


## Primera escena jugable del catálogo (fuente única para START GAME).
## Salta las zonas marcadas con "en_desarrollo": true.
static func first_act_scene(source_zones: Array = ZONES) -> String:
	var avail := available_zones(source_zones, true, false)
	if avail.is_empty():
		return ""
	var acts: Array = avail[0]["actos"]
	if acts.is_empty():
		return ""
	return str((acts[0] as Dictionary)["escena"])


## Lista plana de escenas disponibles en orden de juego.
static func all_act_scenes(
	source_zones: Array = ZONES,
	check_scene_exists: bool = true
) -> Array[String]:
	var out: Array[String] = []
	for zone in available_zones(source_zones, check_scene_exists):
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
