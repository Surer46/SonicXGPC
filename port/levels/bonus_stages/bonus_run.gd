class_name BonusRun
extends RefCounted
## Partida de una fase de bonus: une vuelo, objetos, aros y combo, y pone el
## reloj, la cuota y los finales. Simulación pura: no cambia de escena ni guarda.
## Guía: docs/eventos/bonus-stages.md, §1.3, §1.4, §2.3, §2.4 y §2.6.

## La partida se ha decidido (END_*). Con END_WON, 'results' ya existe.
signal ending_started(reason: StringName)
## Destello y 'S3K_6A' del fallo.
signal fail_flashed
## Momento de salir de la fase. Claves de 'result': phase, won, reason,
## blue_orbs, max_link_chain, score (puntos de orbes y aros), prize (premios de
## §2.6), lives, entry_rings, entry_shield, exit_rings, exit_shield y records
## ({orbs, link, score}; vacío si se falló).
signal finished(result: Dictionary)

const END_NONE := &""
const END_WON := &"won"
const END_RED_ORB := &"red_orb"
const END_OUT_OF_AREA := &"out_of_area"
const END_TIME := &"time"

const STAGES_PATH := "res://assets/bonus_stages/stages.json"
const MANIFEST_PATH := "res://assets/bonus_stages/images/manifest.json"
const ANIMATIONS_PATH := "res://assets/bonus_stages/animations.json"

const _C := preload("res://engine/physics_constants.gd")
const _PLAYER_OBJECT := "sonicflyingspecial"
const _START_KEYS := {
	_C.CHARACTER_SONIC: "sonic",
	_C.CHARACTER_TAILS: "tails",
	_C.CHARACTER_KNUCKLES: "knuckles",
}

var phase_number := 0
var input_source: InputSource
var flight: BonusFlight
var items: BonusItems
var hoops: Array[BonusHoop] = []
var launch := BonusLaunch.new()
var combo: BonusCombo
## Solo existe tras ganar.
var results: BonusResults
## Ancho de la vista, para saber qué aros están cerca. Lo pone quien dibuja.
var view_width := _C.OBJ_GONE_BASE_WIDTH

var quota := 0
## Reloj descendente, en segundos.
var time_left := 0
var blue_orbs := 0
var rings := 0
## bonusscore: puntos de orbes azules y aros.
var score := 0
var lives := 0
var entry_rings := 0
var entry_shield := BonusItems.SHIELD_NONE
var ending := END_NONE
## Ticks desde que se decidió la partida.
var ending_ticks := 0
var done := false
## Aros avanzados en el último tick (para pruebas de coste).
var last_tick_hoops := 0

var _second_ticks := 0
var _red_orb_touched := false


## 'phase' y 'hoop_types' son de stages.json; 'manifest' es el de las imágenes.
func _init(phase: Dictionary, hoop_types: Dictionary, manifest: Dictionary,
		boost_anim_length: int, character: int, p_input_source: InputSource,
		p_entry_rings := 0, p_entry_shield := BonusItems.SHIELD_NONE) -> void:
	phase_number = int(phase["phase"])
	input_source = p_input_source
	quota = int(phase["quota"])
	time_left = int(phase["time_seconds"])
	entry_rings = p_entry_rings
	entry_shield = p_entry_shield
	rings = p_entry_rings
	var area: Dictionary = phase["area"]
	var start: Dictionary = phase["start"][_START_KEYS[character]]
	flight = BonusFlight.new(
			Rect2i(int(area["left"]), int(area["top"]),
					int(area["right"]) - int(area["left"]),
					int(area["bottom"]) - int(area["top"])),
			Vector2i(int(start["x"]), int(start["y"])), boost_anim_length)
	combo = BonusCombo.new(int(phase["combo_ticks"]))
	var boxes := _object_boxes(phase, manifest)
	items = BonusItems.from_phase(phase, boxes, combo, p_entry_shield)
	hoops = BonusHoop.from_phase(phase, hoop_types, boxes)
	flight.boosted.connect(combo.on_boost)
	items.blue_orb_collected.connect(_on_blue_orb)
	items.red_orb_hit.connect(_on_red_orb)
	items.green_orb_collected.connect(_on_green_orb)
	items.ring_collected.connect(_on_ring)
	items.life_collected.connect(_on_life)
	items.hazard_hit.connect(_on_hazard)
	for hoop in hoops:
		hoop.crossed.connect(_on_hoop)


## La fase 'number' (1 a 7) con los datos exportados.
static func create(number: int, character: int, p_input_source: InputSource,
		p_entry_rings := 0, p_entry_shield := BonusItems.SHIELD_NONE) -> BonusRun:
	var stages := _read_json(STAGES_PATH)
	for phase: Dictionary in stages["phases"]:
		if int(phase["phase"]) == number:
			return BonusRun.new(phase, stages["hoop_types"], _read_json(MANIFEST_PATH),
					_boost_anim_length(), character, p_input_source,
					p_entry_rings, p_entry_shield)
	push_error("BonusRun: no existe la fase %d" % number)
	return null


## Un tick, en el orden de los eventos: vuelo, objetos y combo, aros,
## lanzamiento, reloj y finales.
func step() -> void:
	if done:
		return
	flight.step(input_source.poll())
	if ending == END_NONE:
		items.step(flight, launch)
	_step_hoops()
	launch.step(flight)
	if ending == END_NONE:
		_step_clock()
		_check_end()
	elif ending == END_WON:
		_step_victory()
	else:
		_step_failure()


## Las cajas de todos los objetos, de su primera imagen. Se piden de una en una
## y con el identificador entero porque BonusItems.boxes_from_manifest()
## devuelve tras el primer objeto y no casa los números que lee JSON.
static func _object_boxes(phase: Dictionary, manifest: Dictionary) -> Dictionary:
	var boxes := {}
	var types: Dictionary = phase["object_types"]
	for object_name: String in types:
		var images: Array = types[object_name].get("images", [])
		if images.is_empty() or not manifest["images"].has(str(int(images[0]))):
			continue
		var one := {object_name: {"images": [int(images[0])]}}
		boxes.merge(BonusItems.boxes_from_manifest({"object_types": one}, manifest))
	return boxes


## Solo los aros cercanos, con el criterio de los niveles y la vista centrada
## en el jugador. Uno ya recogido sigue hasta desvanecerse.
func _step_hoops() -> void:
	var camera_x := flight.position_px().x - view_width / 2
	last_tick_hoops = 0
	for hoop in hoops:
		if hoop.gone or (not hoop.collected
				and LevelObject.out_of_range(hoop.center.x, camera_x, view_width)):
			continue
		hoop.step(flight, launch)
		last_tick_hoops += 1


func _step_clock() -> void:
	_second_ticks += 1
	if _second_ticks < _C.BONUS_CLOCK_TICKS_PER_SECOND:
		return
	_second_ticks = 0
	time_left = maxi(time_left - 1, 0)


func _check_end() -> void:
	if _red_orb_touched:
		_end(END_RED_ORB)
	elif flight.too_far:
		_end(END_OUT_OF_AREA)
	elif time_left == 0 and combo.timer == 0:
		_end(END_WON if blue_orbs >= quota else END_TIME)


func _end(reason: StringName) -> void:
	ending = reason
	flight.controls_locked = true
	if reason == END_WON:
		results = BonusResults.new(blue_orbs, rings, combo.max_link_chain, score)
	else:
		flight.speed = 0
	ending_started.emit(reason)


func _step_victory() -> void:
	ending_ticks += 1
	results.step()
	if results.flight_stopped:
		flight.speed = 0
	if results.done:
		_finish()


func _step_failure() -> void:
	ending_ticks += 1
	flight.speed = 0
	if ending_ticks == _C.BONUS_FAIL_FLASH_TICKS:
		fail_flashed.emit()
	if ending_ticks == _C.BONUS_FAIL_RESTORE_TICKS:
		rings = entry_rings
		items.shield = entry_shield
	var exit_at := maxi(_C.BONUS_FAIL_EXIT_TICKS,
			_C.BONUS_FAIL_FLASH_TICKS + _C.BONUS_FAIL_SOUND_TICKS)
	if ending == END_TIME:
		exit_at += _C.BONUS_FAIL_TIME_EXTRA_TICKS
	if ending_ticks >= exit_at:
		_finish()


func _finish() -> void:
	done = true
	var won := ending == END_WON
	var records := {}
	if won:
		records = {"orbs": blue_orbs, "link": combo.max_link_chain, "score": score}
	finished.emit({
		"phase": phase_number,
		"won": won,
		"reason": ending,
		"blue_orbs": blue_orbs,
		"max_link_chain": combo.max_link_chain,
		"score": score,
		"prize": results.awarded if won else 0,
		"lives": lives,
		"entry_rings": entry_rings,
		"entry_shield": entry_shield,
		"exit_rings": rings,
		"exit_shield": items.shield,
		"records": records,
	})


func _on_blue_orb(points: int, _at: Vector2i) -> void:
	blue_orbs += 1
	score += points


func _on_red_orb(_at: Vector2i) -> void:
	_red_orb_touched = true


func _on_green_orb(seconds: int, _at: Vector2i) -> void:
	time_left += seconds


func _on_ring(amount: int, _at: Vector2i) -> void:
	rings += amount


func _on_life(_at: Vector2i) -> void:
	lives += 1


func _on_hazard(rings_lost: int, _had_shield: bool, _at: Vector2i) -> void:
	rings = maxi(rings - rings_lost, 0)


## Puntos y eslabón del aro; con la partida decidida ya no cuenta.
func _on_hoop(_hoop_type: String) -> void:
	if ending != END_NONE:
		return
	score += _C.BONUS_HOOP_POINTS * combo.score_multiplier()
	combo.add()


## Ticks de la animación de acelerón: cuadros por repeticiones.
static func _boost_anim_length() -> int:
	for entry: Dictionary in _read_json(ANIMATIONS_PATH)["objects"]:
		if entry["object_name"] != _PLAYER_OBJECT:
			continue
		for anim: Dictionary in entry["animations"]:
			if int(anim["index"]) != BonusFlight.ANIM_BOOST:
				continue
			var direction: Dictionary = anim["directions"][0]
			var per_frame := ceili(float(_C.BONUS_ANIM_SPEED_FULL) / float(direction["max_speed"]))
			return direction["frames"].size() * int(direction["repeat"]) * per_frame
	push_error("BonusRun: falta la animación de acelerón")
	return 0


static func _read_json(path: String) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(path))
