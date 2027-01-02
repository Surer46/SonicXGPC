extends ZoneObject
## Tuberías de aceite (`oiltube`, `tubeleft` a `tubeleft 4`, `tubedown`, `tubeout`;
## A1 #288-#304, A2 #72-#91). Guía: docs/eventos/desert-dash-objetos.md §3.
##
## Captura al jugador mediante Level.capture_player() durante el tramo oculto
## (fases C = 0, 1, 2, 4, 5) sin tocar la física del jugador, y lo libera al
## llegar al codo de salida (`tubeleft 2`, fase C = 3) para que caiga visible a
## +7 px/tick hasta aterrizar. Estado por jugador (regla 6c). No reproduce las
## banderas sobre Active 55/68/69/72/73/75/76/77 (restos de otra zona).

const TRIGGER_TYPES: Array[String] = []

enum Kind { ENTRY, LEFT, EXIT_DOWN, UP, RIGHT, DOWN, OUT_COVER }
enum Phase { CENTER = 0, UP = 1, LEFT = 2, EXIT = 3, RIGHT = 4, DOWN = 5 }

const NODE_KINDS := {
	"oiltube": Kind.ENTRY,
	"tubeleft": Kind.LEFT,
	"tubeleft 2": Kind.EXIT_DOWN,
	"tubeleft 3": Kind.UP,
	"tubeleft 4": Kind.RIGHT,
	"tubedown": Kind.DOWN,
	"tubeout": Kind.OUT_COVER,
}


## Estado de viaje de un jugador dentro de una tubería (oilval B/C por jugador).
class Rider:
	extends RefCounted
	var player: Player
	var phase: int = Phase.CENTER
	var entry_x := 0
	var saved_control_locked := false
	var captured := false


## Nodos y viajeros compartidos de todas las tuberías del acto.
class Tubes:
	extends RefCounted
	## {kind, rect, x} de cada entrada y codo.
	var entries: Array[Dictionary] = []
	var elbows: Array[Dictionary] = []
	## instance_id de Player -> Rider.
	var riders := {}


var node_kind: int = Kind.ENTRY
var tubes: Tubes
var _leader := false
var _pool_leader: ZoneObject = null
var _pool_looked := false
var _level_ref: WeakRef = null


static func claim(inert: Array, _params: Dictionary, p_act := 1) -> Array:
	var shared := Tubes.new()
	var boxes: Dictionary = C.OIL_TUBE_BOXES.get(p_act, C.OIL_TUBE_BOXES[1])
	var out: Array = []
	for e: Dictionary in inert.duplicate():
		var name := str(e["object"])
		if not NODE_KINDS.has(name):
			continue
		var o := new()
		o.id = int(e["id"])
		o.object_name = name
		o.kind = str(e["kind"])
		o.x = int(e["x"])
		o.y = int(e["y"])
		o.spawn_x = o.x
		o.spawn_y = o.y
		o.node_kind = int(NODE_KINDS[name])
		o.tubes = shared
		if boxes.has(name):
			var box: Rect2i = boxes[name]
			var rect := Rect2i(Vector2i(o.x, o.y) + box.position, box.size)
			var item := {"kind": o.node_kind, "rect": rect, "x": o.x}
			if o.node_kind == Kind.ENTRY:
				shared.entries.append(item)
			else:
				shared.elbows.append(item)
		inert.erase(e)
		out.append(o)
	if not out.is_empty():
		out[0]._leader = true
	return out


func is_oil_tube_leader() -> bool:
	return _leader


## true si p solapa alguna entrada `oiltube` del acto.
func overlaps_entry(p: Player) -> bool:
	return _entry_for(p) != null


## true si p viaja actualmente por una tubería de aceite (oilval B == 1).
func is_riding(p: Player) -> bool:
	return tubes.riders.has(p.get_instance_id())


## Fase actual de p (-1 si está fuera).
func phase_of(p: Player) -> int:
	var r: Rider = tubes.riders.get(p.get_instance_id())
	return r.phase if r != null else -1


func gone_is_static() -> bool:
	return true


func mark_obj_gone(camera_x: int, view_width := C_OBJ.OBJ_GONE_BASE_WIDTH) -> void:
	update_near_view(camera_x, view_width)


func draw_range_x() -> Vector2i:
	if node_kind != Kind.OUT_COVER:
		return Vector2i(spawn_x, spawn_x)
	return Vector2i(x + C.OIL_TUBE_OUT_BOX.position.x, x + C.OIL_TUBE_OUT_BOX.end.x)


func reset_spawn() -> void:
	super.reset_spawn()
	if not _leader:
		return
	var lv: Level = _level_ref.get_ref() as Level if _level_ref != null else null
	for r: Rider in tubes.riders.values():
		if is_instance_valid(r.player):
			if r.captured and lv != null:
				lv.release_captured_player(r.player)
			r.player.control_locked = r.saved_control_locked
	tubes.riders.clear()


func step(level: Node) -> void:
	if not _leader:
		return
	var lv := level as Level
	_level_ref = weakref(lv)
	if not _pool_looked:
		_pool_looked = true
		for o: ZoneObject in lv.zone_objects:
			if o.has_method("is_oil_pool_leader") and o.call("is_oil_pool_leader"):
				_pool_leader = o
				break
	for p: Player in lv.players:
		var pid := p.get_instance_id()
		if tubes.riders.has(pid):
			_step_rider(lv, tubes.riders[pid] as Rider)
		else:
			_try_enter(lv, p)


func _try_enter(level: Level, p: Player) -> void:
	if p.dead or p.hurt or p.drowning or level.is_captured(p) or _pool_leader == null:
		return
	if int(_pool_leader.call("sink_ticks_of", p)) <= C.OIL_POOL_SINK_TICKS:
		return
	var entry: Variant = _entry_for(p)
	if entry == null:
		return
	var r := Rider.new()
	r.player = p
	r.phase = Phase.CENTER
	r.entry_x = int((entry as Dictionary)["x"])
	r.saved_control_locked = p.control_locked
	r.captured = true
	_pool_leader.call("reset_sink", p)
	_detach_player(p)
	level.capture_player(p)
	tubes.riders[p.get_instance_id()] = r


func _detach_player(p: Player) -> void:
	if p.on_object and p.standing_on != null:
		(p.standing_on as LevelObject).set_standing(p, false)
	p.standing_on = null
	p.on_object = false
	p.grounded = false
	p.spindash = false
	p.spindash_counter = 0
	p.ducking = false
	p.skidding = false
	p.pushing = false
	p.jumping = false
	p.rolljumping = false
	p.spring_launched = false
	p.character.reset(p)
	p.cancel_shield_move()


func _step_rider(level: Level, r: Rider) -> void:
	var p := r.player
	if r.phase == Phase.EXIT:
		_step_exit(p, r)
		return
	if r.phase == Phase.CENTER:
		_step_center(level, p, r)
		return
	_check_elbows(level, p, r)
	if r.phase == Phase.EXIT:
		return
	match r.phase:
		Phase.UP:
			p.y_sub -= C.OIL_TUBE_SPEED_UP
		Phase.LEFT:
			p.x_sub -= C.OIL_TUBE_SPEED_SIDE
		Phase.RIGHT:
			p.x_sub += C.OIL_TUBE_SPEED_SIDE
		Phase.DOWN:
			p.y_sub += C.OIL_TUBE_SPEED_DOWN


## #289-#290, #292: centra en X hacia oiltube (±2 px/tick) y al entrar en ±3 px
## pasa a subir (C = 1) con Sound_Spindash.
func _step_center(level: Level, p: Player, r: Rider) -> void:
	var px := p.pixel_x()
	if px > r.entry_x + C.OIL_TUBE_CENTER_MOVE_MARGIN:
		p.x_sub -= C.OIL_TUBE_CENTER_STEP
	elif px < r.entry_x - C.OIL_TUBE_CENTER_MOVE_MARGIN:
		p.x_sub += C.OIL_TUBE_CENTER_STEP
	if absi(r.entry_x - p.pixel_x()) < C.OIL_TUBE_CENTER_TOLERANCE:
		r.phase = Phase.UP
		request_sound(level, SampleNames.SPINDASH)


## #294-#298, #302-#303; A2 #78-#84, #89-#90: transiciones de dirección en codos.
func _check_elbows(level: Level, p: Player, r: Rider) -> void:
	var body := LevelTriggers.player_box(p)
	for elbow: Dictionary in tubes.elbows:
		if not body.intersects(elbow["rect"] as Rect2i):
			continue
		var k: int = elbow["kind"]
		if k == Kind.LEFT and r.phase == Phase.UP:
			r.phase = Phase.LEFT
		elif k == Kind.RIGHT and (r.phase == Phase.UP or r.phase == Phase.DOWN):
			r.phase = Phase.RIGHT
		elif k == Kind.UP and (r.phase == Phase.RIGHT or r.phase == Phase.LEFT):
			r.phase = Phase.UP
		elif k == Kind.DOWN and r.phase > Phase.CENTER and r.phase != Phase.DOWN:
			r.phase = Phase.DOWN
		elif k == Kind.EXIT_DOWN and (r.phase == Phase.RIGHT or r.phase == Phase.LEFT):
			_begin_exit(level, p, r)
			return


## #297-#299, A2 #83-#84, #86: codo de salida (`tubeleft 2`) libera la captura
## (vuelve visible), reproduce `dash` y cae a +7 px/tick en bola sin control.
func _begin_exit(level: Level, p: Player, r: Rider) -> void:
	r.phase = Phase.EXIT
	r.captured = false
	level.release_captured_player(p)
	p.control_locked = true
	p.grounded = false
	p.on_object = false
	p.standing_on = null
	p.jumping = false
	p.rolljumping = false
	p.spring_launched = false
	p.rolling = true
	p.set_roll_radii()
	p.xsp = 0
	p.gsp = 0
	p.ysp = C.OIL_TUBE_SPEED_DOWN
	request_sound(level, SampleNames.DASH)


## #299, #301; A2 #86, #88: mantiene vx = 0, vy = +7 hasta tocar suelo.
func _step_exit(p: Player, r: Rider) -> void:
	if p.dead or p.hurt or p.drowning or p.grounded:
		p.control_locked = r.saved_control_locked
		if _pool_leader != null:
			_pool_leader.call("reset_sink", p)
		tubes.riders.erase(p.get_instance_id())
		return
	p.xsp = 0
	p.ysp = C.OIL_TUBE_SPEED_DOWN
	if not p.rolling:
		p.rolling = true
		p.set_roll_radii()


func _entry_for(p: Player) -> Variant:
	var body := LevelTriggers.player_box(p)
	for entry: Dictionary in tubes.entries:
		if body.intersects(entry["rect"] as Rect2i):
			return entry
	return null


func layout_ids() -> Array:
	return []


func extra_handles() -> Array:
	return [C.OIL_TUBE_OUT_HANDLE] if node_kind == Kind.OUT_COVER else []


## Solo `tubeout` se dibuja; pasa a L4 mientras haya alguien en una tubería.
func visible_parts() -> Array:
	if node_kind != Kind.OUT_COVER or not near_view:
		return []
	var draw_layer := C.OIL_TUBE_OUT_FRONT_LAYER \
			if not tubes.riders.is_empty() else C.OIL_TUBE_OUT_BACK_LAYER
	return [{"key": get_instance_id(), "handle": C.OIL_TUBE_OUT_HANDLE,
		"layer": draw_layer, "x": x, "y": y, "shown": active}]
