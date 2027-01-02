class_name SaveStore
extends RefCounted
## Almacén de partidas de Data Select (A110).
##
## Guarda 8 ranuras persistentes en `save_path` (JSON, schema_version 1) y el
## estado de la sesión activa (ranura 1..8 o NO SAVE = 0). Las rutas de escena,
## personajes y zonas salen siempre de ActCatalog y CharacterCatalog. En modo
## NO SAVE el progreso vive solo en memoria y nunca se escribe en disco.

const SLOT_COUNT := 8
const NO_SAVE := 0
const SCHEMA_VERSION := 1
const DEFAULT_LIVES := 3
const EMERALD_COUNT := 7
const DEFAULT_LAST_SLOT := 1
## Forma (HYPER o SUPER) de la partida: se elige al crearla y no cambia (A334).
const KEY_FORM := "form"
## Récords de los Bonus Stages por fase ("1".."7"), cada uno con
## BONUS_RECORD_FIELDS (A617). Solo mejoran.
const KEY_BONUS_RECORDS := "bonus_records"
const BONUS_PHASES := 7
const BONUS_RECORD_FIELDS: Array[String] = ["best_orbs", "best_link", "best_score"]

## Ruta del archivo de partidas. Las pruebas pueden sobrescribirla.
static var save_path: String = UserFiles.path("saves.json")
## Última ranura jugada (1..8), persistida en el archivo.
static var last_slot: int = DEFAULT_LAST_SLOT
## Ranura de la sesión activa: 0 = NO SAVE; 1..8 = ranura persistente.
static var active_slot: int = NO_SAVE

static var _slots: Array[Dictionary] = []
static var _session: Dictionary = {}
static var _loaded: bool = false
static var _loaded_path: String = ""
## Hay una sesión recién elegida (new_game o start_session) sin nivel abierto.
static var _session_started: bool = false


## true una sola vez tras new_game o start_session: lo usa MenuRoutes para saber
## si el nivel que se abre pertenece a una partida.
static func consume_session_start() -> bool:
	var out := _session_started
	_session_started = false
	return out


## Carga las partidas de save_path. Si el archivo falta, está corrupto o le
## faltan claves o ranuras, usa valores por defecto sin fallar. Devuelve true
## solo si había un archivo válido.
static func load_saves() -> bool:
	_loaded = true
	_loaded_path = save_path
	_session_started = false
	active_slot = NO_SAVE
	_session = _make_empty_slot()
	last_slot = DEFAULT_LAST_SLOT
	_reset_slots()

	if not FileAccess.file_exists(save_path):
		return false

	var f := FileAccess.open(save_path, FileAccess.READ)
	if f == null:
		push_warning("SaveStore: no se pudo abrir %s; usando valores por defecto." % save_path)
		return false
	var text := f.get_as_text()
	f.close()

	var json := JSON.new()
	if json.parse(text) != OK or typeof(json.data) != TYPE_DICTIONARY:
		push_warning("SaveStore: archivo de partidas corrupto en %s; usando valores por defecto." % save_path)
		return false

	var data: Dictionary = json.data
	var raw_schema: Variant = data.get("schema_version", SCHEMA_VERSION)
	if typeof(raw_schema) != TYPE_INT and typeof(raw_schema) != TYPE_FLOAT:
		push_warning("SaveStore: schema_version inválida en %s; usando valores por defecto." % save_path)
		return false
	if int(raw_schema) != SCHEMA_VERSION:
		push_warning("SaveStore: schema_version %d no soportada en %s; usando valores por defecto." % [int(raw_schema), save_path])
		return false

	if data.has("slots") and typeof(data["slots"]) != TYPE_ARRAY:
		push_warning("SaveStore: lista de ranuras corrupta en %s; usando valores por defecto." % save_path)
		return false

	last_slot = clampi(_as_int(data.get("last_slot", DEFAULT_LAST_SLOT), DEFAULT_LAST_SLOT), 1, SLOT_COUNT)
	if data.has("slots"):
		var raw_slots: Array = data["slots"]
		var count := mini(raw_slots.size(), SLOT_COUNT)
		var missing_form := false
		for i in count:
			_slots[i] = _sanitize_slot(raw_slots[i])
			missing_form = missing_form or (bool(_slots[i]["occupied"]) and not (raw_slots[i] as Dictionary).has(KEY_FORM))
		# Partidas anteriores a A334: la forma que tenían se les queda fijada ya.
		if missing_form:
			save()
	return true


## Guarda todas las ranuras y last_slot de forma atómica (temporal + renombrar).
static func save() -> bool:
	_ensure_loaded()
	var slots_out: Array = []
	for slot in _slots:
		slots_out.append(slot.duplicate(true))
	var payload := {
		"schema_version": SCHEMA_VERSION,
		"last_slot": last_slot,
		"slots": slots_out,
	}
	var text := JSON.stringify(payload, "\t")
	var dir := save_path.get_base_dir()
	if dir != "" and not DirAccess.dir_exists_absolute(dir):
		var made := DirAccess.make_dir_recursive_absolute(dir)
		if made != OK:
			return false
	var tmp := save_path + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(text)
	var write_error := f.get_error()
	f.close()
	if write_error != OK:
		DirAccess.remove_absolute(tmp)
		return false
	var renamed := DirAccess.rename_absolute(tmp, save_path)
	if renamed != OK:
		DirAccess.remove_absolute(tmp)
		return false
	return true


## Devuelve una copia independiente de la ranura (0 = sesión NO SAVE).
static func get_slot(slot: int) -> Dictionary:
	_ensure_loaded()
	if slot == NO_SAVE:
		_ensure_session()
		return _session.duplicate(true)
	if slot < 1 or slot > SLOT_COUNT:
		return {}
	return _slots[slot - 1].duplicate(true)


## Crea una partida nueva con un personaje listo en la ranura 1..8. Con
## slot = NO_SAVE (0) inicia una sesión nueva solo en memoria.
static func new_game(slot: int, character_id: String, character_source: Array = CharacterCatalog.CHARACTERS,
		form := UserSettings.DoomsdayForm.HYPER) -> bool:
	_ensure_loaded()
	if slot != NO_SAVE and (slot < 1 or slot > SLOT_COUNT):
		return false
	if not CharacterCatalog.is_ready(character_id, character_source):
		return false
	_session_started = true
	if slot == NO_SAVE:
		active_slot = NO_SAVE
		_session = _make_new_game_slot(character_id, form)
		return true
	_slots[slot - 1] = _make_new_game_slot(character_id, form)
	active_slot = slot
	last_slot = slot
	return save()


## Pone como sesión activa una ranura ocupada (1..8) o NO SAVE (0).
## Con NO SAVE no se toca el archivo ni last_slot.
static func start_session(slot: int) -> bool:
	_ensure_loaded()
	if slot == NO_SAVE:
		active_slot = NO_SAVE
		_session = _make_new_game_slot(CharacterCatalog.default_character_id())
		_session_started = true
		return true
	if slot < 1 or slot > SLOT_COUNT:
		return false
	if not _as_bool(_slots[slot - 1].get("occupied", false), false):
		return false
	_session_started = true
	active_slot = slot
	last_slot = slot
	return save()


## Forma con la que se abre un nivel: la de la partida en curso o, sin partida
## ni forma elegida, la de la última ranura usada.
static func launch_form(from_save: bool) -> UserSettings.DoomsdayForm:
	return slot_form(get_slot(active_slot if from_save else last_slot))


static func slot_form(slot: Dictionary) -> UserSettings.DoomsdayForm:
	return UserSettings.DOOMSDAY_FORM_NAMES.get(slot.get(KEY_FORM), UserSettings.DoomsdayForm.HYPER)


## Limpia la ranura entera (incluido special_rings_used) en una sola operación
## y la guarda en disco.
static func delete(slot: int) -> bool:
	_ensure_loaded()
	if slot < 1 or slot > SLOT_COUNT:
		return false
	_slots[slot - 1] = _make_empty_slot()
	if active_slot == slot:
		active_slot = NO_SAVE
		_session = _make_empty_slot()
	if last_slot == slot:
		last_slot = _first_occupied_slot()
	return save()


## Registra el progreso de la sesión activa. Las claves admitidas en progress
## son zone_id, act_index, last_finished, lives, score, emeralds,
## special_rings_used y bonus_records. max_zone_index, last_finished y los
## récords solo avanzan. Con NO SAVE no escribe en disco.
static func update_progress(progress: Dictionary) -> bool:
	_ensure_loaded()
	var target: Dictionary
	if active_slot == NO_SAVE:
		if not _session.has("occupied") or not _as_bool(_session.get("occupied", false), false):
			_session = _make_new_game_slot(CharacterCatalog.default_character_id())
		target = _session
	elif active_slot >= 1 and active_slot <= SLOT_COUNT:
		target = _slots[active_slot - 1]
		if not _as_bool(target.get("occupied", false), false):
			return false
	else:
		return false

	if progress.has("zone_id"):
		var zone_id := str(progress["zone_id"])
		var zone_index := _zone_index(zone_id)
		if zone_index >= 0:
			target["zone_id"] = zone_id
			var acts := _zone_acts(zone_index)
			var act_index := _as_int(progress.get("act_index", 0), 0)
			target["act_index"] = clampi(act_index, 0, maxi(acts.size() - 1, 0))
			target["max_zone_index"] = maxi(_as_int(target.get("max_zone_index", 0), 0), zone_index)
	if progress.has("act_index") and not progress.has("zone_id"):
		var current_zone := _zone_index(str(target.get("zone_id", "")))
		if current_zone >= 0:
			var current_acts := _zone_acts(current_zone)
			var act_value := _as_int(progress["act_index"], 0)
			target["act_index"] = clampi(act_value, 0, maxi(current_acts.size() - 1, 0))
	if progress.has("lives"):
		target["lives"] = maxi(_as_int(progress["lives"], _as_int(target.get("lives", DEFAULT_LIVES), DEFAULT_LIVES)), 0)
	if progress.has("score"):
		target["score"] = maxi(_as_int(progress["score"], _as_int(target.get("score", 0), 0)), 0)
	if progress.has("emeralds") and typeof(progress["emeralds"]) == TYPE_ARRAY:
		target["emeralds"] = _sanitize_emeralds(progress["emeralds"])
	if progress.has("special_rings_used") and typeof(progress["special_rings_used"]) == TYPE_DICTIONARY:
		target["special_rings_used"] = _sanitize_special_rings(progress["special_rings_used"])
	if progress.has(KEY_BONUS_RECORDS):
		target[KEY_BONUS_RECORDS] = _merge_bonus_records(
				target.get(KEY_BONUS_RECORDS, {}), progress[KEY_BONUS_RECORDS])
	if progress.has("last_finished"):
		var candidate := _sanitize_last_finished(progress["last_finished"])
		if not candidate.is_empty() and _act_position(candidate) > _act_position(target.get("last_finished", {})):
			target["last_finished"] = candidate

	if active_slot == NO_SAVE:
		return true
	return save()


## Escena de inicio de una ranura (0 = sesión NO SAVE) sacada de ActCatalog.
## Si la zona/acto guardados no son válidos, cae a la primera escena jugable.
static func start_scene(slot: int) -> String:
	_ensure_loaded()
	var data: Dictionary
	if slot == NO_SAVE:
		_ensure_session()
		data = _session
	elif slot >= 1 and slot <= SLOT_COUNT:
		data = _slots[slot - 1]
	else:
		return ActCatalog.first_act_scene()
	if not _as_bool(data.get("occupied", false), false):
		return ActCatalog.first_act_scene()
	var ref := pending_act(data) if not is_complete(data) else {
		"zone_id": str(data.get("zone_id", "")),
		"act_index": _as_int(data.get("act_index", 0), 0),
	}
	var zone_index := _zone_index(str(ref.get("zone_id", "")))
	if zone_index >= 0:
		var acts := _zone_acts(zone_index)
		var act_index := clampi(_as_int(ref.get("act_index", 0), 0), 0, maxi(acts.size() - 1, 0))
		if act_index < acts.size() and typeof(acts[act_index]) == TYPE_DICTIONARY:
			var act: Dictionary = acts[act_index]
			var scene_path := str(act.get("escena", ""))
			if scene_path != "" and ActCatalog.scene_exists(scene_path):
				return scene_path
	return ActCatalog.first_act_scene()


## True si last_finished está en el último acto de ActCatalog.all_act_scenes()
## o después, según _act_position. Se calcula siempre; nunca se guarda.
static func is_complete(data: Dictionary) -> bool:
	var finished_pos := _act_position(data.get("last_finished", {}))
	if finished_pos < 0:
		return false
	var last_pos := _last_available_position()
	return last_pos >= 0 and finished_pos >= last_pos


## Acto donde sigue una partida incompleta ({"zone_id", "act_index"}).
## Es el siguiente a last_finished; sin last_finished, el guardado si su zona
## coincide con max_zone_index, y si no, el primero de max_zone_index.
static func pending_act(data: Dictionary) -> Dictionary:
	var finished := _sanitize_last_finished(data.get("last_finished", {}))
	if not finished.is_empty():
		var acts := _zone_acts(_zone_index(str(finished["zone_id"])))
		var scene := str((acts[int(finished["act_index"])] as Dictionary).get("escena", ""))
		var next_scene := ActCatalog.next_act_scene(scene)
		if next_scene != "":
			var ref := _scene_ref(next_scene)
			if not ref.is_empty():
				return ref
		return finished
	var total_zones := ActCatalog.ZONES.size()
	if total_zones <= 0:
		return {}
	var first_zone := clampi(ActCatalog.first_zone_index(str(data.get("character_id", ""))), 0, total_zones - 1)
	var max_zone := clampi(maxi(_as_int(data.get("max_zone_index", first_zone), first_zone), first_zone), 0, total_zones - 1)
	var saved_zone := _zone_index(str(data.get("zone_id", "")))
	if saved_zone == max_zone:
		var saved_acts := _zone_acts(saved_zone)
		var act_index := clampi(_as_int(data.get("act_index", 0), 0), 0, maxi(saved_acts.size() - 1, 0))
		return {"zone_id": str(data["zone_id"]), "act_index": act_index}
	var zone_id := str(ActCatalog.ZONES[max_zone].get("id", ""))
	return {"zone_id": zone_id, "act_index": 0}


## True si al menos una ranura persistente está ocupada.
static func has_save() -> bool:
	_ensure_loaded()
	for slot in _slots:
		if _as_bool(slot.get("occupied", false), false):
			return true
	return false


## Mayor número de actos completados entre las ranuras guardadas.
static func completed_acts() -> int:
	_ensure_loaded()
	var best := 0
	for slot in _slots:
		best = maxi(best, _slot_completed_acts(slot))
	return best


static func _ensure_loaded() -> void:
	if _loaded and _loaded_path == save_path:
		return
	load_saves()


static func _ensure_session() -> void:
	if _session.is_empty():
		_session = _make_empty_slot()


static func _reset_slots() -> void:
	_slots = []
	for i in SLOT_COUNT:
		_slots.append(_make_empty_slot())


static func _empty_emeralds() -> Array:
	var out: Array = []
	for i in EMERALD_COUNT:
		out.append(false)
	return out


static func _make_empty_slot() -> Dictionary:
	return {
		"occupied": false,
		"character_id": "",
		KEY_FORM: _form_name(UserSettings.DoomsdayForm.HYPER),
		"zone_id": "",
		"act_index": 0,
		"max_zone_index": 0,
		"lives": DEFAULT_LIVES,
		"score": 0,
		"emeralds": _empty_emeralds(),
		"special_rings_used": {},
		KEY_BONUS_RECORDS: {},
		"last_finished": {},
	}


static func _form_name(form: UserSettings.DoomsdayForm) -> String:
	return UserSettings.DOOMSDAY_FORM_NAMES.find_key(form)


static func _make_new_game_slot(character_id: String, form := UserSettings.DoomsdayForm.HYPER) -> Dictionary:
	var slot := _make_empty_slot()
	slot["occupied"] = true
	slot["character_id"] = character_id
	slot[KEY_FORM] = _form_name(form)
	var start_zone := ActCatalog.first_zone_id(character_id)
	var zone_index := _zone_index(start_zone)
	if zone_index < 0:
		zone_index = 0
		start_zone = str(ActCatalog.ZONES[0]["id"]) if not ActCatalog.ZONES.is_empty() else ""
	slot["zone_id"] = start_zone
	slot["act_index"] = 0
	slot["max_zone_index"] = maxi(zone_index, 0)
	return slot


static func _sanitize_slot(raw: Variant) -> Dictionary:
	var slot := _make_empty_slot()
	if typeof(raw) != TYPE_DICTIONARY:
		return slot
	var data: Dictionary = raw
	slot["occupied"] = _as_bool(data.get("occupied", false), false)

	var character_id := ""
	var raw_character: Variant = data.get("character_id", "")
	if typeof(raw_character) == TYPE_STRING:
		character_id = str(raw_character)
	if character_id != "" and CharacterCatalog.find_character(character_id).is_empty():
		character_id = ""
	if bool(slot["occupied"]) and character_id == "":
		character_id = CharacterCatalog.default_character_id()
	slot["character_id"] = character_id

	var form: Variant = data.get(KEY_FORM)
	slot[KEY_FORM] = form if UserSettings.DOOMSDAY_FORM_NAMES.has(form) \
			else _form_name(UserSettings.active().doomsday_form)

	var zone_id := ""
	var raw_zone: Variant = data.get("zone_id", "")
	if typeof(raw_zone) == TYPE_STRING and _zone_index(str(raw_zone)) >= 0:
		zone_id = str(raw_zone)
	slot["zone_id"] = zone_id

	slot["act_index"] = maxi(_as_int(data.get("act_index", 0), 0), 0)
	var max_zone := _as_int(data.get("max_zone_index", 0), 0)
	var last_zone_index := maxi(ActCatalog.ZONES.size() - 1, 0)
	slot["max_zone_index"] = clampi(max_zone, 0, last_zone_index)
	slot["lives"] = maxi(_as_int(data.get("lives", DEFAULT_LIVES), DEFAULT_LIVES), 0)
	slot["score"] = maxi(_as_int(data.get("score", 0), 0), 0)
	slot["emeralds"] = _sanitize_emeralds(data.get("emeralds", []))
	slot["special_rings_used"] = _sanitize_special_rings(data.get("special_rings_used", {}))
	slot["last_finished"] = _sanitize_last_finished(data.get("last_finished", {}))
	slot[KEY_BONUS_RECORDS] = _merge_bonus_records({}, data.get(KEY_BONUS_RECORDS, {}))
	return slot


## 'base' con lo que 'raw' mejore, campo a campo. Lo que no sean récords válidos
## se ignora.
static func _merge_bonus_records(base: Dictionary, raw: Variant) -> Dictionary:
	var out := base.duplicate(true)
	if typeof(raw) != TYPE_DICTIONARY:
		return out
	for phase in range(1, BONUS_PHASES + 1):
		var key := str(phase)
		var entry: Variant = (raw as Dictionary).get(key)
		if typeof(entry) != TYPE_DICTIONARY:
			continue
		var best: Dictionary = out.get(key, {})
		for field in BONUS_RECORD_FIELDS:
			best[field] = maxi(_as_int(best.get(field, 0), 0),
					_as_int((entry as Dictionary).get(field, 0), 0))
		out[key] = best
	return out


static func _sanitize_last_finished(raw: Variant) -> Dictionary:
	if typeof(raw) != TYPE_DICTIONARY:
		return {}
	var data: Dictionary = raw
	var raw_zone: Variant = data.get("zone_id", "")
	if typeof(raw_zone) != TYPE_STRING:
		return {}
	var zone_id := str(raw_zone)
	var zone_index := _zone_index(zone_id)
	if zone_index < 0:
		return {}
	var raw_act: Variant = data.get("act_index", null)
	if typeof(raw_act) != TYPE_INT and typeof(raw_act) != TYPE_FLOAT:
		return {}
	var act_index := int(raw_act)
	var acts := _zone_acts(zone_index)
	if acts.is_empty() or act_index < 0 or act_index >= acts.size():
		return {}
	return {"zone_id": zone_id, "act_index": act_index}


static func _act_position(ref: Variant) -> int:
	var clean := _sanitize_last_finished(ref)
	if clean.is_empty():
		return -1
	var zone_index := _zone_index(str(clean["zone_id"]))
	var pos := 0
	for i in zone_index:
		pos += _zone_acts(i).size()
	return pos + int(clean["act_index"])


static func _scene_ref(scene_path: String) -> Dictionary:
	if scene_path == "":
		return {}
	for i in ActCatalog.ZONES.size():
		var acts := _zone_acts(i)
		for a in acts.size():
			if typeof(acts[a]) == TYPE_DICTIONARY and str((acts[a] as Dictionary).get("escena", "")) == scene_path:
				return {"zone_id": str(ActCatalog.ZONES[i].get("id", "")), "act_index": a}
	return {}


static func _last_available_position() -> int:
	var scenes := ActCatalog.all_act_scenes()
	if scenes.is_empty():
		return -1
	var ref := _scene_ref(scenes[scenes.size() - 1])
	return _act_position(ref)


static func _sanitize_emeralds(raw: Variant) -> Array:
	var out: Array = _empty_emeralds()
	# Una cantidad (formato antiguo) marca las primeras fases.
	if typeof(raw) == TYPE_INT or typeof(raw) == TYPE_FLOAT:
		for i in EMERALD_COUNT:
			out[i] = i < int(raw)
	if typeof(raw) != TYPE_ARRAY:
		return out
	var values: Array = raw
	for i in mini(values.size(), EMERALD_COUNT):
		if typeof(values[i]) == TYPE_BOOL:
			out[i] = bool(values[i])
	return out


static func _sanitize_special_rings(raw: Variant) -> Dictionary:
	var out := {}
	if typeof(raw) != TYPE_DICTIONARY:
		return out
	var source: Dictionary = raw
	for key in source.keys():
		var raw_value: Variant = source[key]
		if typeof(raw_value) != TYPE_ARRAY:
			continue
		var indices: Array = []
		for item in (raw_value as Array):
			if typeof(item) != TYPE_INT and typeof(item) != TYPE_FLOAT:
				continue
			var index := int(item)
			if index >= 0 and not indices.has(index):
				indices.append(index)
		out[str(key)] = indices
	return out


static func _as_int(value: Variant, fallback: int) -> int:
	if typeof(value) == TYPE_INT or typeof(value) == TYPE_FLOAT:
		return int(value)
	return fallback


static func _as_bool(value: Variant, fallback: bool) -> bool:
	if typeof(value) == TYPE_BOOL:
		return bool(value)
	return fallback


static func _zone_index(zone_id: String) -> int:
	if zone_id == "":
		return -1
	for i in ActCatalog.ZONES.size():
		var zone: Dictionary = ActCatalog.ZONES[i]
		if str(zone.get("id", "")) == zone_id:
			return i
	return -1


static func _zone_acts(zone_index: int) -> Array:
	if zone_index < 0 or zone_index >= ActCatalog.ZONES.size():
		return []
	var zone: Dictionary = ActCatalog.ZONES[zone_index]
	var raw: Variant = zone.get("actos", [])
	if typeof(raw) != TYPE_ARRAY:
		return []
	return raw as Array


static func _slot_completed_acts(data: Dictionary) -> int:
	if not _as_bool(data.get("occupied", false), false):
		return 0
	var zone_index := _zone_index(str(data.get("zone_id", "")))
	var last_zone_index := maxi(ActCatalog.ZONES.size() - 1, 0)
	var max_zone_index := clampi(_as_int(data.get("max_zone_index", 0), 0), 0, last_zone_index)
	var effective_zone := max_zone_index
	var act_index := 0
	if zone_index >= max_zone_index:
		effective_zone = clampi(zone_index, 0, last_zone_index)
		act_index = maxi(_as_int(data.get("act_index", 0), 0), 0)
	var acts := _zone_acts(effective_zone)
	if not acts.is_empty():
		act_index = clampi(act_index, 0, acts.size() - 1)
	else:
		act_index = 0
	var completed := 0
	for i in effective_zone:
		completed += _zone_acts(i).size()
	completed += act_index
	var finished_pos := _act_position(data.get("last_finished", {}))
	if finished_pos >= 0:
		return maxi(completed, finished_pos + 1)
	# Tails y Knuckles empiezan después de The Doomsday: sin pasar de su primer
	# acto no han terminado ninguno.
	var first_zone := ActCatalog.first_zone_index(str(data.get("character_id", "")))
	var start := 0
	for i in first_zone:
		start += _zone_acts(i).size()
	return completed if completed > start else 0


static func _first_occupied_slot() -> int:
	for i in SLOT_COUNT:
		if _as_bool(_slots[i].get("occupied", false), false):
			return i + 1
	return DEFAULT_LAST_SLOT
