class_name BonusItems
extends RefCounted
## Orbes, anillos, escudos, vida y peligro de las fases de bonus: simulación
## pura sin dibujo. Guía: docs/eventos/bonus-stages.md, §2.1, §2.2 y §5.2.
##
## Los objetos se agrupan en una rejilla de casillas de 128 px para no recorrer
## los ~900 objetos de la fase en cada tick.

signal blue_orb_collected(points: int, at: Vector2i)
signal red_orb_hit(at: Vector2i)
signal green_orb_collected(seconds: int, at: Vector2i)
signal ring_collected(amount: int, at: Vector2i)
signal shield_collected(shield_type: int, at: Vector2i)
signal life_collected(at: Vector2i)
signal hazard_hit(rings_lost: int, had_shield: bool, at: Vector2i)

const SHIELD_NONE := 0
const SHIELD_FIRE := 2
const SHIELD_MAGNETIC := 3
const SHIELD_WATER := 4

const _C := preload("res://engine/physics_constants.gd")
const _CELL_SHIFT := 7 # 128 px por casilla (mayor que cualquier caja).

const _ITEM_KINDS := {
	"blue_orb": true,
	"red_orb": true,
	"green_orb": true,
	"hazard": true,
	"ring": true,
	"shield_fire": true,
	"shield_water": true,
	"shield_magnetic": true,
	"life": true,
}

var combo: BonusCombo
## Escudo activo del jugador en la fase (valores de Player_Others.B).
var shield := SHIELD_NONE
## Ticks de parpadeo tras tocar un peligro (B1 #69-#72).
var blink_ticks := 0
## Número de candidatos revisados en el último tick (para pruebas de coste).
var last_tick_checked := 0

var _items: Array[Dictionary] = []
var _cells: Dictionary = {}


func _init(p_combo: BonusCombo, p_shield: int = SHIELD_NONE) -> void:
	combo = p_combo
	shield = p_shield


## Construye los objetos recogibles y peligros de una fase de stages.json.
## 'item_boxes' asigna Rect2i relativo al ancla por nombre de objeto (o kind).
static func from_phase(phase: Dictionary, item_boxes: Dictionary,
		p_combo: BonusCombo = null, p_shield: int = SHIELD_NONE) -> BonusItems:
	var c := p_combo
	if c == null:
		c = BonusCombo.new(int(phase.get("combo_ticks", 60)))
	var items := BonusItems.new(c, p_shield)
	var objects: Array = phase.get("objects", [])
	for entry: Dictionary in objects:
		var kind: String = entry.get("kind", "")
		if not _ITEM_KINDS.has(kind):
			continue
		var obj_name: String = entry.get("object", "")
		var box := Rect2i(-8, -8, 16, 16)
		if item_boxes.has(obj_name):
			box = item_boxes[obj_name]
		elif item_boxes.has(kind):
			box = item_boxes[kind]
		items.add_item(kind, Vector2i(int(entry["x"]), int(entry["y"])), box)
	return items


## Saca la caja (Rect2i relativa al hotspot) de cada objeto desde manifest.json.
static func boxes_from_manifest(phase: Dictionary, manifest: Dictionary) -> Dictionary:
	var boxes: Dictionary = {}
	var images: Dictionary = manifest.get("images", {})
	var types: Dictionary = phase.get("object_types", {})
	for obj_name: String in types:
		var type_data: Dictionary = types[obj_name]
		var imgs: Array = type_data.get("images", [])
		if imgs.is_empty():
			continue
		var key := str(int(imgs[0])) # JSON lee 12 como 12.0
		if not images.has(key):
			continue
		var info: Dictionary = images[key]
		var hs: Array = info.get("hotspot", [0, 0])
		boxes[obj_name] = Rect2i(
			-int(hs[0]), -int(hs[1]),
			int(info.get("width", 0)), int(info.get("height", 0))
		)
	return boxes


func add_item(kind: String, pos: Vector2i, box: Rect2i) -> int:
	var idx := _items.size()
	_items.append({
		"kind": kind,
		"pos": pos,
		"box": box,
		"collected": false,
	})
	var world_box := Rect2i(pos + box.position, box.size)
	var min_cx := world_box.position.x >> _CELL_SHIFT
	var max_cx := (world_box.end.x - 1) >> _CELL_SHIFT
	var min_cy := world_box.position.y >> _CELL_SHIFT
	var max_cy := (world_box.end.y - 1) >> _CELL_SHIFT
	for cy in range(min_cy, max_cy + 1):
		for cx in range(min_cx, max_cx + 1):
			var cell := Vector2i(cx, cy)
			if not _cells.has(cell):
				_cells[cell] = []
			_cells[cell].append(idx)
	return idx


## Cantidad total de objetos cargados (recogibles y peligros).
func item_count() -> int:
	return _items.size()


## Método público para que los aros u otro módulo sumen al combo desde fuera.
func add_combo() -> void:
	combo.add()


func is_blinking() -> bool:
	return blink_ticks > 0


## Avanza un tick: descuenta parpadeo y combo, y comprueba los objetos en las
## casillas que pisa la caja del jugador.
func step(flight: BonusFlight, launch: BonusLaunch = null) -> void:
	var launching := launch != null and launch.active
	if blink_ticks > 0:
		blink_ticks -= 1
	combo.step(launching)

	var at := flight.position_px()
	var player_box := Rect2i(at + _C.BONUS_PLAYER_BOX.position, _C.BONUS_PLAYER_BOX.size)
	var min_cx := player_box.position.x >> _CELL_SHIFT
	var max_cx := (player_box.end.x - 1) >> _CELL_SHIFT
	var min_cy := player_box.position.y >> _CELL_SHIFT
	var max_cy := (player_box.end.y - 1) >> _CELL_SHIFT
	var multi := min_cx != max_cx or min_cy != max_cy
	var seen: Dictionary = {}
	last_tick_checked = 0
	for cy in range(min_cy, max_cy + 1):
		for cx in range(min_cx, max_cx + 1):
			var cell := Vector2i(cx, cy)
			if not _cells.has(cell):
				continue
			var bucket: Array = _cells[cell]
			for idx_variant in bucket:
				var idx := int(idx_variant)
				if multi:
					if seen.has(idx):
						continue
					seen[idx] = true
				var item: Dictionary = _items[idx]
				if item["collected"]:
					continue
				last_tick_checked += 1
				var pos: Vector2i = item["pos"]
				var box: Rect2i = item["box"]
				if not player_box.intersects(Rect2i(pos + box.position, box.size)):
					continue
				var kind: String = item["kind"]
				if kind == "hazard" and launching:
					continue
				item["collected"] = true
				_apply_pickup(kind, pos, flight)


func _apply_pickup(kind: String, pos: Vector2i, flight: BonusFlight) -> void:
	match kind:
		"blue_orb":
			var points := _C.BONUS_ORB_BLUE_POINTS * combo.score_multiplier()
			combo.add()
			blue_orb_collected.emit(points, pos)
		"red_orb":
			red_orb_hit.emit(pos)
		"green_orb":
			combo.add()
			green_orb_collected.emit(_C.BONUS_ORB_GREEN_SECONDS, pos)
		"ring":
			ring_collected.emit(1, pos)
		"shield_fire":
			shield = SHIELD_FIRE
			combo.add()
			shield_collected.emit(SHIELD_FIRE, pos)
		"shield_water":
			shield = SHIELD_WATER
			combo.add()
			shield_collected.emit(SHIELD_WATER, pos)
		"shield_magnetic":
			shield = SHIELD_MAGNETIC
			combo.add()
			shield_collected.emit(SHIELD_MAGNETIC, pos)
		"life":
			combo.add()
			life_collected.emit(pos)
		"hazard":
			var had_shield := shield != SHIELD_NONE
			shield = SHIELD_NONE
			combo.reset()
			flight.speed = _C.BONUS_HAZARD_SPEED
			blink_ticks = _C.BONUS_HAZARD_BLINK_TICKS
			hazard_hit.emit(_C.BONUS_HAZARD_RINGS_LOST, had_shield, pos)
