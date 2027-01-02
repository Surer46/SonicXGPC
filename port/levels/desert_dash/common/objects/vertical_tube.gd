extends ZoneObject
## Tuberías verticales (`tubeupbegin`, `tubeupbegin 2`, `tubedownbegin`,
## `tubedownbegin 2`, `uppipecover`, `downpipecover`; A1 #1807-#1817,
## A2 #1631-#1641). Guía: docs/eventos/desert-dash-objetos.md §4.
##
## Transporta al jugador en vertical a -6 px/tick (subida) o +7 px/tick (bajada)
## en estado de bola, centrándolo en X sobre la boca de entrada y reproduciendo
## `Sound_Spin`. Cada tapa (`uppipecover` / `downpipecover`) se muestra solo en
## la tubería que se está usando, no en todas las del acto.
##
## Correcciones sobre el original:
## - Estado por jugador (regla 6c) en lugar de `ExtraValues A/B` globales.
## - Deduplica las copias de `downpipecover` en L1/L3 de A2 y las dibuja en L3.
## - Las tapas se emparejan con su propia tubería (el original las oculta y
##   muestra todas a la vez).

const TRIGGER_TYPES: Array[String] = []

enum Kind { UP_ENTRY, UP_EXIT, DOWN_ENTRY, DOWN_EXIT, UP_COVER, DOWN_COVER }

const NODE_KINDS := {
	"tubeupbegin": Kind.UP_ENTRY,
	"tubeupbegin 2": Kind.UP_EXIT,
	"tubedownbegin": Kind.DOWN_ENTRY,
	"tubedownbegin 2": Kind.DOWN_EXIT,
	"uppipecover": Kind.UP_COVER,
	"downpipecover": Kind.DOWN_COVER,
}


## Un tramo completo entrada + salida + tapas asociadas.
class Pipe:
	extends RefCounted
	var pipe_id := 0
	var upward := true
	var entry_x := 0
	var entry_rect := Rect2i()
	var exit_rect := Rect2i()
	var has_exit := false
	## Cantidad de jugadores usando esta tubería (mantener tapas visibles).
	var active_riders := 0


## Estado de viaje por jugador (ExtraValues A/B por jugador).
class Rider:
	extends RefCounted
	var player: Player
	var pipe: Pipe
	var exiting := false
	var saved_control_locked := false


## Estado compartido entre todas las tuberías verticales del acto.
class System:
	extends RefCounted
	var pipes: Array[Pipe] = []
	## instance_id de Player -> Rider.
	var riders := {}


var node_kind: int = Kind.UP_ENTRY
var system: System
var pipe: Pipe = null
var _cover_handle := 0
var _duplicate_cover := false
var _leader := false


static func claim(inert: Array, _params: Dictionary, _p_act := 1) -> Array:
	var shared := System.new()
	var raw_nodes: Array = []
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
		o.system = shared
		if o.node_kind == Kind.UP_COVER:
			o._cover_handle = C.VERTICAL_TUBE_UP_COVER_HANDLE
		elif o.node_kind == Kind.DOWN_COVER:
			o._cover_handle = C.VERTICAL_TUBE_DOWN_COVER_HANDLE
		inert.erase(e)
		out.append(o)
		raw_nodes.append(o)
	if out.is_empty():
		return out
	out[0]._leader = true
	_pair_pipes(shared, raw_nodes)
	return out


static func _pair_pipes(shared: System, nodes: Array) -> void:
	var up_exits: Array = []
	var down_exits: Array = []
	var up_covers: Array = []
	var down_covers: Array = []
	var seen_cover_pos := {}
	for o: ZoneObject in nodes:
		var k: int = o.node_kind
		if k == Kind.UP_EXIT:
			up_exits.append(o)
		elif k == Kind.DOWN_EXIT:
			down_exits.append(o)
		elif k == Kind.UP_COVER or k == Kind.DOWN_COVER:
			var pos_key := Vector3i(k, o.x, o.y)
			if seen_cover_pos.has(pos_key):
				o._duplicate_cover = true
				continue
			seen_cover_pos[pos_key] = true
			if k == Kind.UP_COVER:
				up_covers.append(o)
			else:
				down_covers.append(o)
	var next_id := 0
	for o: ZoneObject in nodes:
		if o.node_kind != Kind.UP_ENTRY and o.node_kind != Kind.DOWN_ENTRY:
			continue
		var upward: bool = o.node_kind == Kind.UP_ENTRY
		var p := Pipe.new()
		p.pipe_id = next_id
		next_id += 1
		p.upward = upward
		p.entry_x = o.x
		p.entry_rect = _mouth_rect(o.x, o.y)
		var exit_node := _find_exit(o, up_exits if upward else down_exits)
		var y_lo: int = o.y
		var y_hi: int = o.y
		if exit_node != null:
			p.exit_rect = _mouth_rect(exit_node.x, exit_node.y)
			p.has_exit = true
			y_lo = mini(o.y, exit_node.y)
			y_hi = maxi(o.y, exit_node.y)
		o.pipe = p
		shared.pipes.append(p)
		_attach_covers(p, o.x, y_lo, y_hi, up_covers if upward else down_covers)


static func _mouth_rect(px: int, py: int) -> Rect2i:
	return Rect2i(Vector2i(px, py) + C.VERTICAL_TUBE_MOUTH_BOX.position,
		C.VERTICAL_TUBE_MOUTH_BOX.size)


static func _find_exit(entry: ZoneObject, exits: Array) -> ZoneObject:
	var best: ZoneObject = null
	var best_dy := 1 << 30
	for ex: ZoneObject in exits:
		if absi(ex.x - entry.x) > C.VERTICAL_TUBE_PAIR_X_TOLERANCE:
			continue
		var dy: int = entry.y - ex.y if entry.node_kind == Kind.UP_ENTRY else ex.y - entry.y
		if dy > 0 and dy < best_dy:
			best_dy = dy
			best = ex
	return best


static func _attach_covers(p: Pipe, entry_x: int, y_lo: int, y_hi: int, covers: Array) -> void:
	for cv: ZoneObject in covers:
		if absi(cv.x - (entry_x - C.VERTICAL_TUBE_COVER_X_OFFSET)) > C.VERTICAL_TUBE_COVER_X_TOLERANCE:
			continue
		if cv.y >= y_lo - C.VERTICAL_TUBE_COVER_Y_MARGIN and cv.y <= y_hi + C.VERTICAL_TUBE_COVER_Y_MARGIN:
			cv.pipe = p


func is_vertical_tube_leader() -> bool:
	return _leader


## true si p viaja por una tubería vertical (ExtraValues A o B == 1).
func is_riding(p: Player) -> bool:
	var r: Rider = system.riders.get(p.get_instance_id())
	return r != null and not r.exiting


## true si la tapa de esta tubería está mostrándose por un viajero activo.
func is_cover_shown() -> bool:
	return pipe != null and pipe.active_riders > 0


## Cantidad de tramos emparejados (útil para pruebas).
func pipe_count() -> int:
	return system.pipes.size()


func gone_is_static() -> bool:
	return true


func mark_obj_gone(camera_x: int, view_width := C_OBJ.OBJ_GONE_BASE_WIDTH) -> void:
	update_near_view(camera_x, view_width)


func draw_range_x() -> Vector2i:
	if _cover_handle == 0 or _duplicate_cover:
		return Vector2i(spawn_x, spawn_x)
	return Vector2i(x + C.VERTICAL_TUBE_COVER_BOX.position.x,
		x + C.VERTICAL_TUBE_COVER_BOX.end.x)


func reset_spawn() -> void:
	super.reset_spawn()
	if not _leader:
		return
	for r: Rider in system.riders.values():
		if is_instance_valid(r.player):
			r.player.control_locked = r.saved_control_locked
	for p: Pipe in system.pipes:
		p.active_riders = 0
	system.riders.clear()


func step(level: Node) -> void:
	if not _leader:
		return
	var lv := level as Level
	for p: Player in lv.players:
		var pid := p.get_instance_id()
		if system.riders.has(pid):
			_step_rider(lv, system.riders[pid] as Rider)
		else:
			_try_enter(lv, p)


## A1 #1807-#1808, #1813-#1814 / A2 #1631-#1632, #1637-#1638.
func _try_enter(level: Level, p: Player) -> void:
	if p.dead or p.hurt or p.drowning or level.is_captured(p):
		return
	if not p.grounded:
		return
	var vx := p.gsp
	if vx <= -C.VERTICAL_TUBE_MAX_ENTRY_SPEED or vx >= C.VERTICAL_TUBE_MAX_ENTRY_SPEED:
		return
	var sensor := BossCombat.bottom_sensor(p)
	for tube: Pipe in system.pipes:
		if not tube.has_exit or not sensor.intersects(tube.entry_rect):
			continue
		_enter_pipe(level, p, tube)
		return


func _enter_pipe(level: Level, p: Player, tube: Pipe) -> void:
	var r := Rider.new()
	r.player = p
	r.pipe = tube
	r.saved_control_locked = p.control_locked
	tube.active_riders += 1
	system.riders[p.get_instance_id()] = r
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
	p.rolling = true
	p.set_roll_radii()
	p.x_sub = tube.entry_x << C.SUBPIXEL_SHIFT
	p.xsp = 0
	p.gsp = 0
	p.ysp = -C.VERTICAL_TUBE_SPEED_UP if tube.upward else C.VERTICAL_TUBE_SPEED_DOWN
	p.sync_position()
	request_sound(level, SampleNames.SPIN)


## A1 #1809-#1811, #1815-#1817 / A2 #1633-#1635, #1639-#1641.
func _step_rider(_level: Level, r: Rider) -> void:
	var p := r.player
	if p.dead or p.hurt or p.drowning:
		_finish_rider(r)
		return
	if r.exiting:
		if p.grounded:
			_finish_rider(r)
		return
	var tube := r.pipe
	p.x_sub = tube.entry_x << C.SUBPIXEL_SHIFT
	p.xsp = 0
	p.sync_position()
	var hit_exit := false
	if tube.upward:
		hit_exit = LevelTriggers.player_box(p).intersects(tube.exit_rect)
	else:
		hit_exit = BossCombat.bottom_sensor(p).intersects(tube.exit_rect)
	if hit_exit:
		r.exiting = true
		p.control_locked = r.saved_control_locked
		return
	p.grounded = false
	p.rolling = true
	p.set_roll_radii()
	p.gsp = 0
	p.ysp = -C.VERTICAL_TUBE_SPEED_UP if tube.upward else C.VERTICAL_TUBE_SPEED_DOWN


func _finish_rider(r: Rider) -> void:
	if is_instance_valid(r.player):
		r.player.control_locked = r.saved_control_locked
	r.pipe.active_riders = maxi(0, r.pipe.active_riders - 1)
	if is_instance_valid(r.player):
		system.riders.erase(r.player.get_instance_id())


func layout_ids() -> Array:
	return []


func extra_handles() -> Array:
	if _cover_handle == 0 or _duplicate_cover:
		return []
	return [_cover_handle]


## Dibuja solo las tapas (`uppipecover` / `downpipecover`) en L3 cuando su
## tubería está siendo usada.
func visible_parts() -> Array:
	if _cover_handle == 0 or _duplicate_cover or not near_view:
		return []
	return [{"key": get_instance_id(), "handle": _cover_handle,
		"layer": C.VERTICAL_TUBE_COVER_LAYER, "x": x, "y": y,
		"shown": active and is_cover_shown()}]
