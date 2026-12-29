extends BossActor
## Metal Sonic del Acto 2 (A397): persecución con bomba y embestida. Solo con
## Sonic (la persecución es sobre la tabla). No tiene golpes ni puntos.
## Eventos #109-#140, #296, #297, #313-#318, #2731, #2734.
##
## Metal, la entrada ('Active 68') y la bomba se mueven respecto a la vista
## (rel); la onda y los restos, en el mundo. x / y son el hotspot.

## Disparadores del layout que necesita (ZoneRules.trigger_types). Los suyos
## traen `behavior` y no `trigger_type`: llegan por la lista inerte.
const TRIGGER_TYPES: Array[String] = []

const BODY_TYPE := "metal_sonic_bomber"
const BOMB_TYPE := "metal_bomb"
const CHARGE_TYPE := "metal_sonic_charge"
const SPAWN_BEHAVIOR := "metal_sonic_spawn"
const OFF_BEHAVIOR := "metal_sonic_off"
const CHARGE_BEHAVIOR := "metal_sonic_attack_start"
const EXPLOSION_BIG := "Effects_Explosion01"
const EXPLOSION_DEBRIS := "Effects_Explosion01_no_debris"
const EXPLOSION_SMALL := "crabexplode 2"

## ENTER: 'Active 68' cruza el cielo. PLACE: Metal entra con la bomba. BOMB: la
## suelta. TURN: se gira. LEAVE: se va.
enum Phase { IDLE, ENTER, PLACE, BOMB, TURN, LEAVE }

var phase := Phase.IDLE
## Ticks dentro de la fase.
var phase_ticks := 0
## Posición de Metal respecto a la esquina de la vista.
var rel := Vector2i.ZERO
## Cuánto ha subido al irse.
var rise := 0
## Ángulo del vaivén, en grados.
var bob_angle := 0
## Disparadores 'create metal sonic' sin usar.
var spawn_rects: Array[Rect2i] = []
var off_rects: Array[Rect2i] = []
var charge_rects: Array[Rect2i] = []
## {x, y, age} de 'Active 68' o vacío.
var entry := {}
## {dropped, rel_x, rel_y, x, y, vy_5, spin_5, angle_5, angle} o vacío.
var bomb := {}
## {x, y} o vacío.
var blast := {}
var debris: Array[Dictionary] = []
var debris_big_ticks := 0
var debris_small_ticks := 0
## {p, x, y, rise, hit} o vacío.
var charge := {}
var shake_ticks := 0
var shake := Vector2i.ZERO

var _charge_id := -1
var _all_spawns: Array[Rect2i] = []
var _all_charges: Array[Rect2i] = []
var _all_offs: Array[Rect2i] = []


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
			boss._all_offs.append(Rect2i(pos - C.METAL_OFF_HOT, C.METAL_OFF_SIZE))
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


func extra_handles() -> Array[int]:
	return [
		C.METAL_ENTRY_HANDLE,
		C.METAL_BOMB_HANDLE,
		C.METAL_BLAST_HANDLE,
		C.METAL_DEBRIS_HANDLE,
	]


func visible_parts() -> Array:
	var anim := 0
	if phase == Phase.TURN:
		anim = 1
	elif phase == Phase.LEAVE:
		anim = 2
	var out: Array = [{"key": get_instance_id(), "id": id, "x": x, "y": y,
		"shown": phase != Phase.IDLE and phase != Phase.ENTER, "anim": anim,
		"direction": DIR_RIGHT}]
	if _charge_id >= 0:
		out.append({"key": "pp_metal_charge", "id": _charge_id, "x": charge.get("x", 0),
			"y": charge.get("y", 0), "shown": not charge.is_empty(), "direction": DIR_RIGHT,
			"front": true})
	return out


func effect_mirrors() -> Array:
	var out: Array = []
	if not entry.is_empty():
		out.append({"item": entry, "handle": C.METAL_ENTRY_HANDLE, "direction": DIR_RIGHT,
			"x": entry["x"], "y": entry["y"], "age": entry["age"]})
	if not bomb.is_empty():
		out.append({"item": bomb, "handle": C.METAL_BOMB_HANDLE, "direction": DIR_RIGHT,
			"x": bomb["x"], "y": bomb["y"], "angle": bomb["angle"]})
	if not blast.is_empty():
		out.append({"item": blast, "handle": C.METAL_BLAST_HANDLE, "direction": DIR_RIGHT,
			"x": blast["x"], "y": blast["y"]})
	for d: Dictionary in debris:
		out.append({"item": d, "handle": C.METAL_DEBRIS_HANDLE, "direction": DIR_RIGHT,
			"x": d["x"], "y": d["y"], "anim": d["anim"], "angle": d["angle"]})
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
	rise = 0
	bob_angle = 0
	spawn_rects = _all_spawns.duplicate()
	off_rects = _all_offs.duplicate()
	charge_rects = _all_charges.duplicate()
	entry = {}
	bomb = {}
	blast = {}
	debris = []
	debris_big_ticks = 0
	debris_small_ticks = 0
	charge = {}
	shake_ticks = 0
	shake = Vector2i.ZERO


# --- Tick ------------------------------------------------------------------------

func step(level: Node) -> void:
	var view := Rect2i(Vector2i(level.camera.cam_x, level.camera.view_y()),
		level.camera.screen_size())
	_step_triggers(level, view)
	_step_body(view)
	_step_bomb(level, view)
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
				_switch_off()
				break
		# #109: el disparador se gasta aunque Metal ya esté en marcha.
		if _consume(spawn_rects, box) and phase == Phase.IDLE:
			_enter()
		if charge.is_empty() and p.xsp > 0 and _consume(charge_rects, box):
			charge = {"p": p, "x": p.pixel_x(), "y": view.end.y + C.METAL_CHARGE_VIEW_DY,
				"rise": 0, "hit": {}}
			sound_requested.emit(C.METAL_SOUND_ENTRY)


## #139: no habrá más entradas; la que aún cruza el cielo se cancela.
func _switch_off() -> void:
	spawn_rects.clear()
	off_rects.clear()
	if phase == Phase.ENTER:
		entry = {}
		_set_phase(Phase.IDLE)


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


func _enter() -> void:
	_set_phase(Phase.ENTER)
	entry = {"x": 0, "y": 0, "age": 0}
	sound_requested.emit(C.METAL_SOUND_ENTRY)


func _bob() -> float:
	return cos(deg_to_rad(bob_angle)) * C.METAL_BOB_RADIUS


func _step_body(view: Rect2i) -> void:
	bob_angle = (bob_angle + C.METAL_BOB_SPEED) % 360
	if phase == Phase.IDLE:
		return
	phase_ticks += 1
	match phase:
		Phase.ENTER:
			_step_entry(view)
		Phase.PLACE:
			if phase_ticks <= C.METAL_PLACE_TICKS:
				rel.x -= C.METAL_PLACE_SPEED
				bomb["rel_x"] -= C.METAL_PLACE_SPEED
			if phase_ticks >= C.METAL_PLACE_TICKS + C.METAL_DROP_DELAY_TICKS:
				_drop_bomb()
		Phase.BOMB:
			# #120: se gira cuando la bomba empieza a caer (o ya no está).
			if bomb.is_empty() or bomb["vy_5"] > 0:
				_set_phase(Phase.TURN)
		Phase.TURN:
			if phase_ticks >= C.METAL_TURN_TICKS:
				_set_phase(Phase.LEAVE)
		Phase.LEAVE:
			rel.x -= C.METAL_LEAVE_SPEED
			rise += C.METAL_LEAVE_RISE
			if phase_ticks >= C.METAL_LEAVE_TICKS:
				_finish()
	rel.y = floori(C.METAL_BODY_VIEW_DY + _bob()) - rise
	x = view.position.x + rel.x
	y = view.position.y + rel.y


## 'Active 68' cruza el cielo; al acabar salen Metal y la bomba por la derecha.
func _step_entry(view: Rect2i) -> void:
	var at := view.position + C.METAL_ENTRY_OFFSET + C.METAL_ENTRY_STEP * phase_ticks
	entry["x"] = at.x
	entry["y"] = at.y
	entry["age"] = phase_ticks
	if phase_ticks < C.METAL_ENTRY_TICKS:
		return
	entry = {}
	_set_phase(Phase.PLACE)
	rise = 0
	rel.x = view.size.x + C.METAL_BODY_RIGHT_DX
	bomb = {"dropped": false, "rel_x": rel.x + C.METAL_BOMB_HELD_DX, "rel_y": 0, "x": 0, "y": 0,
		"vy_5": 0, "spin_5": 0, "angle_5": 0, "angle": 0}


## #124: tras el último disparador desaparecen también la bomba y la onda.
func _finish() -> void:
	_set_phase(Phase.IDLE)
	if spawn_rects.is_empty():
		bomb = {}
		blast = {}


func _drop_bomb() -> void:
	_set_phase(Phase.BOMB)
	bomb["dropped"] = true
	bomb["vy_5"] = C.METAL_BOMB_VY_START_5
	sound_requested.emit(C.METAL_SOUND_DROP)


func _step_bomb(level: Node, view: Rect2i) -> void:
	if bomb.is_empty():
		return
	if bomb["dropped"]:
		_fall_bomb()
	else:
		bomb["rel_y"] = floori(C.METAL_BOMB_HELD_DY + _bob())
	bomb["x"] = view.position.x + bomb["rel_x"]
	bomb["y"] = view.position.y + bomb["rel_y"]
	if not bomb["dropped"]:
		return
	if bomb["y"] > level.collision_map.height_px:
		bomb = {}
	elif level.collision_map != null and level.collision_map.is_solid_at(bomb["x"], bomb["y"] + C.METAL_BOMB_FOOT):
		_explode(level)


## #118/#119/#127/#128. La posición de Fusion es entera: cada tick trunca.
func _fall_bomb() -> void:
	bomb["rel_x"] -= C.METAL_BOMB_SPEED_X
	bomb["rel_y"] += floori(float(bomb["vy_5"]) / C.METAL_BOMB_Y_UNIT)
	bomb["vy_5"] = mini(bomb["vy_5"] + C.METAL_BOMB_GRAVITY_5, C.METAL_BOMB_VY_MAX_5)
	bomb["spin_5"] = mini(bomb["spin_5"] + C.METAL_BOMB_SPIN_ACCEL_5, C.METAL_BOMB_SPIN_MAX_5)
	bomb["angle_5"] = (bomb["angle_5"] + bomb["spin_5"]) % (360 * C.METAL_BOMB_ANGLE_UNIT)
	# El original resta el giro (horario).
	bomb["angle"] = posmod(-(bomb["angle_5"] / C.METAL_BOMB_ANGLE_UNIT), 360)


## #126: sacudida, sonido, explosión en la bomba, 5 restos en (0, 20) y onda.
func _explode(level: Node) -> void:
	var at := Vector2i(bomb["x"], bomb["y"])
	bomb = {}
	shake_ticks = C.METAL_SHAKE_TICKS
	sound_requested.emit(C.METAL_SOUND_IMPACT)
	# También si el suelo queda algo por debajo de la vista: cuesta abajo, la cámara llega a la explosión un momento después.
	effect_requested.emit(EXPLOSION_BIG, at)
	blast = {"x": at.x, "y": at.y}
	var sy: int = at.y + C.METAL_DEBRIS_SPAWN_DY
	for i in C.METAL_DEBRIS_COUNT:
		var vx: int = level.next_random(C.METAL_DEBRIS_VX_RAND) - C.METAL_DEBRIS_VX_RAND / 2
		var vy: int = C.METAL_DEBRIS_VY_BASE + level.next_random(C.METAL_DEBRIS_VY_RAND)
		var anim: int = level.next_random(C.METAL_DEBRIS_ANIMS)
		var angle: int = level.next_random(C.METAL_DEBRIS_ANGLE_MOD)
		debris.append({"x": at.x, "y": sy, "y_5": sy * C.METAL_DEBRIS_FIFTHS, "vx": vx,
			"vy_5": -vy * C.METAL_DEBRIS_FIFTHS, "anim": anim, "angle": angle})


## #137: la onda lanza al primero que la toca y desaparece.
func _step_blast(level: Node) -> void:
	if blast.is_empty():
		return
	var rect := Rect2i(Vector2i(blast["x"], blast["y"]) - C.METAL_BLAST_HOT, C.METAL_BLAST_SIZE)
	for p: Player in level.players:
		if _touches(p, rect):
			_throw(p, p.xsp, C.METAL_BLAST_LAUNCH_YSP)
			blast = {}
			return


func _step_debris(level: Node, view: Rect2i) -> void:
	var keep: Array[Dictionary] = []
	var visible: Array[Dictionary] = []
	for d: Dictionary in debris:
		d["x"] += d["vx"]
		d["y_5"] += d["vy_5"]
		d["vy_5"] += C.METAL_DEBRIS_GRAVITY_5
		d["y"] = floori(float(d["y_5"]) / C.METAL_DEBRIS_FIFTHS)
		d["angle"] = (int(d["angle"]) + C.METAL_DEBRIS_SPIN) % C.METAL_DEBRIS_ANGLE_MOD
		# Por debajo de la vista solo se borra el que ya cae: el que sube puede entrar.
		var below: bool = d["y"] > view.end.y + C.METAL_DEBRIS_MARGIN and d["vy_5"] > 0
		if not below and d["y"] < level.collision_map.height_px:
			keep.append(d)
			if view.has_point(Vector2i(d["x"], d["y"])):
				visible.append(d)
	debris = keep
	if debris.is_empty():
		debris_big_ticks = 0
		debris_small_ticks = 0
		return
	debris_big_ticks += 1
	if debris_big_ticks >= C.METAL_DEBRIS_BIG_TICKS:
		debris_big_ticks = 0
		for d: Dictionary in visible:
			effect_requested.emit(EXPLOSION_DEBRIS, Vector2i(d["x"], d["y"]))
	debris_small_ticks += 1
	if debris_small_ticks >= C.METAL_DEBRIS_SMALL_TICKS:
		debris_small_ticks = 0
		if not visible.is_empty():
			for i in C.METAL_DEBRIS_SMALL_COUNT:
				var d: Dictionary = visible[i % visible.size()]
				var dx: int = level.next_random(C.METAL_DEBRIS_SMALL_RAND) - C.METAL_DEBRIS_SMALL_RAND / 2
				var dy: int = level.next_random(C.METAL_DEBRIS_SMALL_RAND) - C.METAL_DEBRIS_SMALL_RAND / 2
				effect_requested.emit(EXPLOSION_SMALL, Vector2i(d["x"] + dx, d["y"] + dy))


## #313-#316: 'metal attack!' sube desde abajo en la x del jugador y lo derriba.
func _step_charge(level: Node, view: Rect2i) -> void:
	if charge.is_empty():
		return
	charge["rise"] += C.METAL_CHARGE_SPEED
	if is_instance_valid(charge["p"]):
		charge["x"] = charge["p"].pixel_x()
	charge["y"] = view.end.y + C.METAL_CHARGE_VIEW_DY - charge["rise"]
	var rect := Rect2i(Vector2i(charge["x"], charge["y"]) - C.METAL_CHARGE_HOT, C.METAL_CHARGE_SIZE)
	for p: Player in level.players:
		if p.xsp > 0 and PlayerHealth.can_be_hurt(p) and not charge["hit"].has(p.get_instance_id()) \
				and _touches(p, rect):
			charge["hit"][p.get_instance_id()] = true
			if not p.board.fall(p, C.METAL_SOUND_HURT):
				_throw(p, C.METAL_KNOCK_XSP, C.METAL_KNOCK_YSP)
				sound_requested.emit(C.METAL_SOUND_HURT)
	if charge["y"] < view.position.y - C.METAL_CHARGE_END_MARGIN:
		charge = {}


static func _touches(p: Player, rect: Rect2i) -> bool:
	return _alive(p) and LevelTriggers.character_sensor_box(p).intersects(rect)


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
