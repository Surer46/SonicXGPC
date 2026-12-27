extends BossActor
## Metal Sonic del Acto 2 (A397): persecución con bomba y embestida. Solo con
## Sonic (la persecución es sobre la tabla). No tiene golpes ni puntos.
## Eventos #109-#140, #296, #297, #313-#318, #2731, #2734.
##
## Metal y la embestida se mueven respecto a la vista (rel_*); la bomba, la onda
## y los restos, en el mundo. x / y son el hotspot.

## Disparadores del layout que necesita (ZoneRules.trigger_types). Los suyos
## traen `behavior` y no `trigger_type`: llegan por la lista inerte.
const TRIGGER_TYPES: Array[String] = []

const BODY_TYPE := "metal_sonic_bomber"
const BOMB_TYPE := "metal_bomb"
const CHARGE_TYPE := "metal_sonic_charge"
const SPAWN_BEHAVIOR := "metal_sonic_spawn"
const OFF_BEHAVIOR := "metal_sonic_off"
const CHARGE_BEHAVIOR := "metal_sonic_attack_start"

enum Phase { IDLE, ENTER, PLACE, BOMB, LEAVE }

var phase := Phase.IDLE
## Ticks dentro de la fase.
var phase_ticks := 0
## Posición de Metal respecto a la esquina de la vista.
var rel := Vector2i.ZERO
## Disparadores 'create metal sonic' sin usar.
var spawn_rects: Array[Rect2i] = []
var off_rects: Array[Rect2i] = []
var charge_rects: Array[Rect2i] = []
## true tras tocar 'Destroy Metal Sonic'.
var spawns_off := false
## {x, y, y_10, vy_5, spin_5, angle_5, angle} o vacío.
var bomb := {}
## {x, y, ticks, hit} o vacío.
var blast := {}
var debris: Array[Dictionary] = []
## {rel_x, x, y, id, hit} o vacío.
var charge := {}
var shake_ticks := 0
var shake := Vector2i.ZERO

var _charge_id := -1
var _all_spawns: Array[Rect2i] = []
var _all_charges: Array[Rect2i] = []


## Crea el jefe con sus piezas de `inert` y las quita de la lista; [] si no sale.
static func claim(inert: Array, params: Dictionary, character: int) -> Array:
	if character != C.CHARACTER_SONIC:
		return []
	var boss := new()
	var found := false
	var taken: Array = []
	for e: Dictionary in inert:
		var p: Dictionary = params.get(e["id"], {})
		var pos := Vector2i(e["x"], e["y"])
		var behavior := str(p.get("behavior", ""))
		var type := str(p.get("enemy_type", p.get("hazard_type", "")))
		if type == BODY_TYPE:
			boss._place(e)
			found = true
		elif type == CHARGE_TYPE:
			boss._charge_id = e["id"]
		elif behavior == SPAWN_BEHAVIOR:
			boss._all_spawns.append(Rect2i(pos - C.METAL_SPAWN_HOT, C.METAL_SPAWN_SIZE))
		elif behavior == OFF_BEHAVIOR:
			boss.off_rects.append(Rect2i(pos - C.METAL_OFF_HOT, C.METAL_OFF_SIZE))
		elif behavior == CHARGE_BEHAVIOR:
			boss._all_charges.append(Rect2i(pos - C.METAL_CHARGE_TRIGGER_HOT, C.METAL_CHARGE_TRIGGER_SIZE))
		elif type != BOMB_TYPE:
			continue
		taken.append(e)
	if not found:
		return []
	for e: Dictionary in taken:
		inert.erase(e)
	boss.reset_fight()
	return [boss]


func _place(e: Dictionary) -> void:
	id = e["id"]
	object_name = e["object"]
	kind = "enemy"
	x = e["x"]
	y = e["y"]
	spawn_x = x
	spawn_y = y


# --- Interfaz de jefe ----------------------------------------------------------

func ends_act() -> bool:
	return false


func shake_offset() -> Vector2i:
	return shake


func layout_ids() -> Array:
	return [id] if _charge_id < 0 else [id, _charge_id]


func visible_parts() -> Array:
	var out: Array = [{"key": get_instance_id(), "id": id, "x": x, "y": y,
		"shown": phase != Phase.IDLE, "direction": DIR_RIGHT}]
	if _charge_id >= 0:
		out.append({"key": "pp_metal_charge", "id": _charge_id, "x": charge.get("x", 0),
			"y": charge.get("y", 0), "shown": not charge.is_empty(), "direction": DIR_RIGHT,
			"front": true})
	return out


func effect_mirrors() -> Array:
	var out: Array = []
	if not bomb.is_empty():
		out.append({"item": bomb, "handle": C.METAL_BOMB_HANDLE, "direction": DIR_RIGHT,
			"x": bomb["x"], "y": bomb["y"], "angle": bomb["angle"]})
	if not blast.is_empty():
		out.append({"item": blast, "handle": C.METAL_BLAST_HANDLE, "direction": DIR_RIGHT,
			"x": blast["x"], "y": blast["y"]})
	for d: Dictionary in debris:
		out.append({"item": d, "handle": C.METAL_DEBRIS_HANDLE, "direction": DIR_RIGHT,
			"x": d["x"], "y": d["y"]})
	return out


## Con otro jugador vivo la persecución sigue; si no, todo vuelve a la carga.
func on_player_respawn(p: Player, level: Level) -> void:
	for q: Player in level.players:
		if q != p and _alive(q):
			return
	reset_fight()


func reset_fight() -> void:
	reset_spawn()
	phase = Phase.IDLE
	phase_ticks = 0
	rel = Vector2i.ZERO
	spawn_rects = _all_spawns.duplicate()
	charge_rects = _all_charges.duplicate()
	spawns_off = false
	bomb = {}
	blast = {}
	debris = []
	charge = {}
	shake_ticks = 0
	shake = Vector2i.ZERO


# --- Tick ------------------------------------------------------------------------

func step(level: Node) -> void:
	var view := Rect2i(Vector2i(level.camera.cam_x, level.camera.view_y()),
		level.camera.screen_size())
	_step_triggers(level, view)
	_step_body(level, view)
	_step_bomb(level)
	_step_blast(level)
	_step_debris(level, view)
	_step_charge(level, view)
	_step_shake(level)


func _step_triggers(level: Node, view: Rect2i) -> void:
	for p: Player in level.players:
		if not _alive(p):
			continue
		var box := LevelTriggers.player_box(p)
		for r: Rect2i in off_rects:
			if box.intersects(r):
				spawns_off = true
		if not spawns_off and phase == Phase.IDLE and _consume(spawn_rects, box):
			_enter(view)
		if charge.is_empty() and _consume(charge_rects, box):
			charge = {"rel_x": -C.METAL_CHARGE_SIZE.x, "x": view.position.x - C.METAL_CHARGE_SIZE.x,
				"y": view.position.y + C.METAL_CHARGE_VIEW_DY, "hit": {}}


## Quita de rects el primero que toca box. Cada disparador sirve una vez.
static func _consume(rects: Array[Rect2i], box: Rect2i) -> bool:
	for i in rects.size():
		if box.intersects(rects[i]):
			rects.remove_at(i)
			return true
	return false


func _set_phase(next: Phase) -> void:
	phase = next
	phase_ticks = 0


func _enter(view: Rect2i) -> void:
	_set_phase(Phase.ENTER)
	rel = C.METAL_ENTRY_OFFSET
	x = view.position.x + rel.x
	y = view.position.y + rel.y
	sound_requested.emit(C.METAL_SOUND_ENTRY)


## Entrada, colocación, espera de la bomba y retirada.
func _step_body(level: Node, view: Rect2i) -> void:
	if phase == Phase.IDLE:
		return
	phase_ticks += 1
	if phase == Phase.ENTER:
		rel += C.METAL_ENTRY_STEP
	elif phase == Phase.PLACE and phase_ticks <= C.METAL_PLACE_TICKS:
		rel.x -= C.METAL_PLACE_SPEED
	elif phase == Phase.LEAVE:
		rel.x -= C.METAL_LEAVE_SPEED
	x = view.position.x + rel.x
	y = view.position.y + rel.y
	if phase == Phase.ENTER and phase_ticks >= C.METAL_ENTRY_TICKS:
		_set_phase(Phase.PLACE)
	elif phase == Phase.PLACE and phase_ticks >= C.METAL_PLACE_TICKS + C.METAL_DROP_DELAY_TICKS:
		_drop_bomb()
	elif phase == Phase.BOMB and bomb.is_empty():
		# La bomba cayó fuera del mapa sin tocar terreno.
		_set_phase(Phase.LEAVE)
	elif phase == Phase.LEAVE and phase_ticks >= C.METAL_LEAVE_TICKS:
		_set_phase(Phase.IDLE)
	elif phase == Phase.BOMB:
		_check_impact(level)


func _drop_bomb() -> void:
	_set_phase(Phase.BOMB)
	bomb = {"x": x, "y": y, "y_10": y * C.METAL_BOMB_Y_UNIT, "vy_5": C.METAL_BOMB_VY_START_5,
		"spin_5": 0, "angle_5": 0, "angle": 0}
	sound_requested.emit(C.METAL_SOUND_DROP)


func _step_bomb(level: Node) -> void:
	# El tick en que se suelta no se mueve.
	if bomb.is_empty() or (phase == Phase.BOMB and phase_ticks == 0):
		return
	bomb["x"] -= C.METAL_BOMB_SPEED_X
	bomb["y_10"] += bomb["vy_5"]
	bomb["y"] = floori(float(bomb["y_10"]) / C.METAL_BOMB_Y_UNIT)
	bomb["vy_5"] = mini(bomb["vy_5"] + C.METAL_BOMB_GRAVITY_5, C.METAL_BOMB_VY_MAX_5)
	bomb["spin_5"] = mini(bomb["spin_5"] + C.METAL_BOMB_SPIN_ACCEL_5, C.METAL_BOMB_SPIN_MAX_5)
	bomb["angle_5"] = (bomb["angle_5"] + bomb["spin_5"]) % (360 * C.METAL_BOMB_ANGLE_UNIT)
	bomb["angle"] = bomb["angle_5"] / C.METAL_BOMB_ANGLE_UNIT
	if bomb["y"] > level.collision_map.height_px:
		bomb = {}


## Bomba cayendo sobre terreno: sacudida, sonido, restos y onda.
func _check_impact(level: Node) -> void:
	if bomb.is_empty() or bomb["vy_5"] <= 0 or not Signpost.solid_at(level.collision_map,
			bomb["x"], bomb["y"] + C.METAL_BOMB_FOOT):
		return
	var at := Vector2i(bomb["x"], bomb["y"])
	bomb = {}
	shake_ticks = C.METAL_SHAKE_TICKS
	sound_requested.emit(C.METAL_SOUND_IMPACT)
	blast = {"x": at.x, "y": at.y, "ticks": 0, "hit": {}}
	for i in C.METAL_DEBRIS_COUNT:
		var vx: int = level.next_random(C.METAL_DEBRIS_VX_RAND) - C.METAL_DEBRIS_VX_RAND / 2
		var vy: int = C.METAL_DEBRIS_VY_BASE + level.next_random(C.METAL_DEBRIS_VY_RAND)
		debris.append({"x": at.x, "y": at.y, "y_5": at.y * C.METAL_DEBRIS_FIFTHS, "vx": vx,
			"vy_5": -vy * C.METAL_DEBRIS_FIFTHS})
	_set_phase(Phase.LEAVE)


## La onda lanza una vez a cada jugador que la toca.
func _step_blast(level: Node) -> void:
	if blast.is_empty():
		return
	var rect := Rect2i(Vector2i(blast["x"], blast["y"]) - C.METAL_BLAST_HOT, C.METAL_BLAST_SIZE)
	for p: Player in level.players:
		if _touches(p, rect, blast["hit"]):
			_throw(p, p.xsp, C.METAL_BLAST_LAUNCH_YSP)
	blast["ticks"] += 1
	if blast["ticks"] >= C.METAL_BLAST_TICKS:
		blast = {}


func _step_debris(level: Node, view: Rect2i) -> void:
	var keep: Array[Dictionary] = []
	for d: Dictionary in debris:
		d["x"] += d["vx"]
		d["y_5"] += d["vy_5"]
		d["vy_5"] += C.METAL_DEBRIS_GRAVITY_5
		d["y"] = floori(float(d["y_5"]) / C.METAL_DEBRIS_FIFTHS)
		if d["y"] <= view.end.y + C.METAL_DEBRIS_MARGIN and d["y"] < level.collision_map.height_px:
			keep.append(d)
	debris = keep


## 'metal attack!': cruza la vista y derriba a quien toca.
func _step_charge(level: Node, view: Rect2i) -> void:
	if charge.is_empty():
		return
	charge["rel_x"] += C.METAL_CHARGE_SPEED
	charge["x"] = view.position.x + charge["rel_x"]
	charge["y"] = view.position.y + C.METAL_CHARGE_VIEW_DY
	var rect := Rect2i(Vector2i(charge["x"], charge["y"]) - C.METAL_CHARGE_HOT, C.METAL_CHARGE_SIZE)
	for p: Player in level.players:
		if PlayerHealth.can_be_hurt(p) and _touches(p, rect, charge["hit"]):
			_throw(p, C.METAL_KNOCK_XSP, C.METAL_KNOCK_YSP)
			sound_requested.emit(C.METAL_SOUND_HURT)
	if charge["rel_x"] > view.size.x + C.METAL_CHARGE_SIZE.x:
		charge = {}


## true la primera vez que p toca rect; `hit` recuerda a quién ya tocó.
static func _touches(p: Player, rect: Rect2i, hit: Dictionary) -> bool:
	if not _alive(p) or hit.has(p.get_instance_id()) \
			or not LevelTriggers.character_sensor_box(p).intersects(rect):
		return false
	hit[p.get_instance_id()] = true
	return true


static func _throw(p: Player, xsp: int, ysp: int) -> void:
	p.xsp = xsp
	p.ysp = ysp
	p.grounded = false
	p.on_object = false
	p.standing_on = null
	p.cancel_shield_move()


func _step_shake(level: Node) -> void:
	if shake_ticks == 0:
		shake = Vector2i.ZERO
		return
	shake_ticks -= 1
	var sx: int = level.next_random(C.METAL_SHAKE_RAND) - C.METAL_SHAKE_OFFSET
	var sy: int = level.next_random(C.METAL_SHAKE_RAND) - C.METAL_SHAKE_OFFSET
	shake = Vector2i(sx, sy)
