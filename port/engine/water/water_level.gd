class_name WaterLevel
extends RefCounted
## Nivel del agua de un acto (bloque A4). Es del NIVEL, no del jugador: hay
## uno por acto (o ninguno: water_level = null), avanza una vez por tick ANTES
## de la física de los jugadores (update()) y cada jugador guarda una
## referencia, igual que collision_map.
##
## Sonic 2 (s2disasm, s2.asm):
## - El agua vive en PÍXELES enteros (Water_Level_1/2/3 son words de RAM con
##   la Y en píxeles; Sonic_Water compara Water_Level_1 con y_pos, también en
##   píxeles). Aquí igual: level_y y target_y son píxeles.
## - Level_MainLoop llama a WaterEffects -> DynamicWater ANTES de RunObjects:
##   primero la rutina del acto fija el objetivo (Water_Level_3; p. ej.
##   DynamicWaterCPZ2 lo decide por Camera_X_pos) y después Water_Level_2 se
##   mueve hacia Water_Level_3 de Water_on (= 1) píxel por frame
##   ("sub.w (Water_Level_2).w,d0 / beq / bcc / neg.w d1 / add.w d1,(Water_Level_2).w").
## - DynamicWater no corre con Deform_lock puesto (lo pone el jugador 1 al
##   ahogarse) ni con la rutina del jugador >= 6 (muerto): aquí, si el primer
##   jugador de la lista se está ahogando o murió ahogado, el agua no se mueve.
## - Water_Level_1 = Water_Level_2 + (Oscillating_Data >> 1) (oscilación de la
##   superficie, salvo ARZ). NO se porta: level_y = Water_Level_2. Queda como
##   decisión para Zuy (entrega A4).
##
## Objetivo (semántica provisional del orquestador, prompt A4):
## - Los cambios player_x_ge / player_x_le de water.json son condiciones
##   CONTINUAS: en cada tick el objetivo es el target_y (y su velocidad) del
##   PRIMER cambio player_x_* (en el orden del arreglo) que cumpla algún
##   jugador (x del centro, en píxeles; Fusion compara Player.X). Si ninguno
##   cumple y ya hubo uno activo, se mantiene el ÚLTIMO objetivo activo (y su
##   velocidad): en Fusion los eventos "fijar agua" solo actúan cuando se
##   cumplen, así que el agua se queda donde estaba (corrección del
##   orquestador, docs/DECISIONES.md, "Peak Panic Act 2, x = 14600 exacto",
##   bloque A5). Si nunca hubo uno activo, el objetivo es el base:
##   initial_level_y o el de set_target().
## - Los cambios "other" (interruptores, grupos de eventos) son de la Fase 3:
##   solo se cargan como datos (changes) y se expone set_target(y, speed).
## - speed_px_per_frame null = instantáneo (el nivel salta al objetivo en el
##   mismo tick). Con velocidad entera s >= 1 se mueve s píxeles por tick sin
##   pasarse (con s = 1, lo único que usa S2, es idéntico a DynamicWater).
##
## load_json() lee res://assets/water/water.json (tools/fusion, bloque B4):
## valida schema_version 1 y que exista el frame; ante cualquier error llama a
## push_error y devuelve null. Un acto sin agua (has_water false) también
## devuelve null: el jugador con water_level null nunca está bajo el agua.

const JSON_SCHEMA_VERSION := 1
const PATH := "res://assets/water/water.json"
## Velocidad interna "instantáneo" (speed_px_per_frame null).
const INSTANT := 0

## Cambios que se descartan al cargar (defectos del original, regla 11b).
## Hydro Haven acto 2 (frame 24), grupo 1, evento 31: lo dispara el
## interruptor "switch 3", que está fuera del mapa en (9061, -53) y nunca se
## alcanza (subiría el agua a 650). Decisión del orquestador registrada en
## docs/DECISIONES.md, "Defectos del original" / "Agua (bloque B4, 2026-12-04)".
const DISCARDED_CHANGES := [
	{"frame_index": 24, "group": 1, "event": 31},
]

const TRIGGER_X_GE := "player_x_ge"
const TRIGGER_X_LE := "player_x_le"
const TRIGGER_OTHER := "other"

var frame_index := -1
var frame_name := ""
var initial_level_y := 0
## Nivel actual (Water_Level_1 sin oscilación), en píxeles. Es el que usa la
## física (Sonic_Water).
var level_y := 0
## Objetivo resuelto en el último update() (Water_Level_3).
var target_y := 0
## Objetivo base (sin cambios player_x_* activos) y su velocidad (INSTANT o >= 1).
var base_target_y := 0
var base_speed := INSTANT
## Último cambio player_x_* que cumplió (A5): se mantiene mientras ninguno
## cumpla. set_target() lo borra (el objetivo nuevo pasa a ser el base).
var has_last_active := false
var last_active_target_y := 0
var last_active_speed := INSTANT
## Cambios cargados (sin los descartados), en el orden del JSON. Cada uno:
## {kind, value, detail, target_y, speed (INSTANT o >= 1), group, event}.
var changes: Array[Dictionary] = []


## Agua fija en y (sin cambios), para pruebas y niveles armados a mano.
static func create(y: int) -> WaterLevel:
	var w := WaterLevel.new()
	w.initial_level_y = y
	w.level_y = y
	w.target_y = y
	w.base_target_y = y
	return w


## Carga el agua del frame frame_index desde el JSON (por defecto water.json).
## null si el acto no tiene agua o si hay cualquier error (con push_error).
static func load_json(frame: int, path := PATH) -> WaterLevel:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		push_error("WaterLevel.load_json: no se pudo abrir %s" % path)
		return null
	var data: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	return from_data(data, frame, path)


## Para el nivel (A5): distingue "acto sin agua" de "error". Devuelve
## [ok, agua]: [true, null] si el frame existe y no tiene agua, [true, agua] si
## la tiene y cargó, [false, null] ante cualquier error (con push_error).
static func load_for_level(frame: int, path := PATH) -> Array:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		push_error("WaterLevel.load_for_level: no se pudo abrir %s" % path)
		return [false, null]
	var data: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(data) == TYPE_DICTIONARY and typeof(data.get("frames")) == TYPE_ARRAY:
		for e in data["frames"]:
			if typeof(e) == TYPE_DICTIONARY and e.has("frame_index") and int(e["frame_index"]) == frame \
					and not e.get("has_water", false) and int(data.get("schema_version", -1)) == JSON_SCHEMA_VERSION:
				return [true, null]
	var w := from_data(data, frame, path)
	return [w != null, w]


## Igual que load_json() pero desde el JSON ya parseado.
static func from_data(data: Variant, frame: int, source := "(datos)") -> WaterLevel:
	if typeof(data) != TYPE_DICTIONARY or not data.has("schema_version") or not data.has("frames"):
		push_error("WaterLevel(%s): falta schema_version o frames" % source)
		return null
	if int(data["schema_version"]) != JSON_SCHEMA_VERSION:
		push_error("WaterLevel(%s): schema_version %s (se espera %d)" % [source, str(data["schema_version"]), JSON_SCHEMA_VERSION])
		return null
	if typeof(data["frames"]) != TYPE_ARRAY:
		push_error("WaterLevel(%s): frames no es un arreglo" % source)
		return null
	var fr: Variant = null
	for e in data["frames"]:
		if typeof(e) == TYPE_DICTIONARY and e.has("frame_index") and int(e["frame_index"]) == frame:
			fr = e
			break
	if fr == null:
		push_error("WaterLevel(%s): no existe el frame %d" % [source, frame])
		return null
	if not fr.get("has_water", false):
		return null
	if typeof(fr.get("initial_level_y")) != TYPE_FLOAT and typeof(fr.get("initial_level_y")) != TYPE_INT:
		push_error("WaterLevel(%s): frame %d sin initial_level_y" % [source, frame])
		return null
	var w := create(int(fr["initial_level_y"]))
	w.frame_index = frame
	w.frame_name = str(fr.get("frame_name", ""))
	var err := w._load_changes(fr.get("changes", []))
	if err != "":
		push_error("WaterLevel(%s), frame %d: %s" % [source, frame, err])
		return null
	return w


func _load_changes(list: Variant) -> String:
	if typeof(list) != TYPE_ARRAY:
		return "changes no es un arreglo"
	for i in list.size():
		var c: Variant = list[i]
		if typeof(c) != TYPE_DICTIONARY or not c.has("trigger") or not c.has("target_y"):
			return "cambio %d incompleto" % i
		var trig: Variant = c["trigger"]
		if typeof(trig) != TYPE_DICTIONARY:
			return "cambio %d: trigger no es un objeto" % i
		var kind := str(trig.get("kind", ""))
		if kind not in [TRIGGER_X_GE, TRIGGER_X_LE, TRIGGER_OTHER]:
			return "cambio %d: kind '%s' desconocido" % [i, kind]
		if kind != TRIGGER_OTHER and not _is_whole(trig.get("value")):
			return "cambio %d: value no es un entero" % i
		if not _is_whole(c["target_y"]):
			return "cambio %d: target_y no es un entero" % i
		var sp: Variant = c.get("speed_px_per_frame")
		var speed := INSTANT
		if sp != null:
			if not _is_whole(sp) or int(sp) < 1:
				return "cambio %d: speed_px_per_frame %s (se espera null o un entero >= 1)" % [i, str(sp)]
			speed = int(sp)
		var ref: Variant = c.get("event_ref", {})
		var group := -1
		var event := -1
		if typeof(ref) == TYPE_DICTIONARY:
			group = int(ref["group"]) if _is_whole(ref.get("group")) else -1
			event = int(ref["event"]) if _is_whole(ref.get("event")) else -1
		if _is_discarded(frame_index, group, event):
			continue
		changes.append({
			"kind": kind,
			"value": int(trig["value"]) if kind != TRIGGER_OTHER else 0,
			"detail": str(trig.get("detail", "")),
			"target_y": int(c["target_y"]),
			"speed": speed,
			"group": group,
			"event": event,
		})
	return ""


static func _is_whole(v: Variant) -> bool:
	if typeof(v) == TYPE_INT:
		return true
	return typeof(v) == TYPE_FLOAT and is_finite(v) and float(v) == floorf(v)


static func _is_discarded(frame: int, group: int, event: int) -> bool:
	for d in DISCARDED_CHANGES:
		if d["frame_index"] == frame and d["group"] == group and d["event"] == event:
			return true
	return false


## Fija el objetivo base (lo que pedirán los cambios "other" en la Fase 3).
## speed null = instantáneo; si no, píxeles por tick (entero >= 1). Un cambio
## player_x_* que cumpla tiene prioridad sobre el base (semántica provisional).
## Borra el último objetivo player_x_* mantenido: lo más reciente manda.
func set_target(y: int, speed: Variant = null) -> void:
	base_target_y = y
	base_speed = INSTANT if speed == null else maxi(int(speed), 1)
	has_last_active = false


## Avanza un tick. players: los jugadores del nivel; el primero hace de
## jugador 1 (Deform_lock al ahogarse). Llamar una vez por tick, antes de
## step() de los jugadores.
func update(players: Array) -> void:
	if not players.is_empty():
		var p1: Variant = players[0]
		if p1 != null and (p1.drowning or p1.dead):
			return
	var t := base_target_y
	var s := base_speed
	if has_last_active:
		t = last_active_target_y
		s = last_active_speed
	for c in changes:
		if c["kind"] == TRIGGER_OTHER:
			continue
		if _any_player_matches(players, c):
			t = c["target_y"]
			s = c["speed"]
			has_last_active = true
			last_active_target_y = t
			last_active_speed = s
			break
	target_y = t
	if s == INSTANT:
		level_y = t
	elif level_y < t:
		level_y = mini(level_y + s, t)
	elif level_y > t:
		level_y = maxi(level_y - s, t)


static func _any_player_matches(players: Array, c: Dictionary) -> bool:
	for p in players:
		if p == null:
			continue
		var x: int = p.pixel_x()
		if c["kind"] == TRIGGER_X_GE and x >= c["value"]:
			return true
		if c["kind"] == TRIGGER_X_LE and x <= c["value"]:
			return true
	return false
