extends ZoneObject
## Charcos de aceite (`Oil Ocean`, `oilval`; A1 #278-#286, A2 #62-#70).
## Guía: docs/eventos/desert-dash-objetos.md §2.
##
## Cada instancia dibuja su capa original (L1 detrás, L3/L4 delante; al morir el
## jugador las copias delanteras pasan a L1 como en #286). La simulación corre
## una sola vez por tick en el líder del grupo para no duplicar arrastre ni
## contador de hundimiento donde L1 y L3/L4 se solapan. El estado es por jugador
## (regla 6c) y no reproduce el defecto A2 #66 sobre Active 12.

const TRIGGER_TYPES: Array[String] = []
const OBJECT_NAME := "Oil Ocean"


## Estado compartido entre todas las instancias de Oil Ocean del acto.
class Pools:
	extends RefCounted
	## Rectángulos únicos de cada charco (sin duplicados L1/L3/L4).
	var rects: Array[Rect2i] = []
	## Contador de hundimiento (oilval A) por jugador: instance_id -> int.
	var sink_ticks := {}
	## true si algún jugador está muerto este tick (#286).
	var any_dead := false
	## instance_id de Player -> true mientras mantiene pulsado salto tras sonar.
	var jump_latched := {}


var pools: Pools
var handle := 0
var _leader := false
var _tube_leader: ZoneObject = null
var _tube_looked := false


static func claim(inert: Array, _params: Dictionary, p_act := 1) -> Array:
	var shared := Pools.new()
	var seen_rects := {}
	var out: Array = []
	var pool_handle := C.OIL_POOL_HANDLE_ACT_2 if p_act == 2 else C.OIL_POOL_HANDLE_ACT_1
	for e: Dictionary in inert.duplicate():
		if str(e["object"]) != OBJECT_NAME:
			continue
		var o := new()
		o.id = int(e["id"])
		o.object_name = OBJECT_NAME
		o.kind = str(e["kind"])
		o.x = int(e["x"])
		o.y = int(e["y"])
		o.spawn_x = o.x
		o.spawn_y = o.y
		o.handle = pool_handle
		o.pools = shared
		var rect := Rect2i(Vector2i(o.x, o.y) + C.OIL_POOL_BOX.position, C.OIL_POOL_BOX.size)
		if not seen_rects.has(rect):
			seen_rects[rect] = true
			shared.rects.append(rect)
		inert.erase(e)
		out.append(o)
	if not out.is_empty():
		out[0]._leader = true
	return out


func is_oil_pool_leader() -> bool:
	return _leader


## Ticks de hundimiento acumulados de p (oilval A).
func sink_ticks_of(p: Player) -> int:
	return int(pools.sink_ticks.get(p.get_instance_id(), 0))


## Reinicia el contador de hundimiento de p (al entrar o salir de tubería).
func reset_sink(p: Player) -> void:
	pools.sink_ticks.erase(p.get_instance_id())


## true si p solapa algún charco de aceite.
func touches_oil(p: Player) -> bool:
	var body := LevelTriggers.player_box(p)
	for rect: Rect2i in pools.rects:
		if body.intersects(rect):
			return true
	return false


func gone_is_static() -> bool:
	return true


## La simulación de los charcos siempre corre en el líder; near_view recorta el
## dibujo de cada instancia lejana.
func mark_obj_gone(camera_x: int, view_width := C_OBJ.OBJ_GONE_BASE_WIDTH) -> void:
	update_near_view(camera_x, view_width)


func draw_range_x() -> Vector2i:
	return Vector2i(x + C.OIL_POOL_BOX.position.x, x + C.OIL_POOL_BOX.end.x)


func reset_spawn() -> void:
	super.reset_spawn()
	if _leader:
		pools.sink_ticks.clear()
		pools.any_dead = false
		pools.jump_latched.clear()


func step(level: Node) -> void:
	if not _leader:
		return
	var lv := level as Level
	if not _tube_looked:
		_tube_looked = true
		for o: ZoneObject in lv.zone_objects:
			if o.has_method("is_oil_tube_leader") and o.call("is_oil_tube_leader"):
				_tube_leader = o
				break
	pools.any_dead = false
	for p: Player in lv.players:
		if p.dead:
			pools.any_dead = true
		_step_player(lv, p)


func _step_player(level: Level, p: Player) -> void:
	var pid := p.get_instance_id()
	if not (p.last_input.jump_held or p.last_input.jump_pressed):
		pools.jump_latched.erase(pid)
	if p.dead or p.hurt or p.drowning or level.is_captured(p):
		pools.sink_ticks.erase(pid)
		pools.jump_latched.erase(pid)
		return
	if not touches_oil(p):
		pools.sink_ticks.erase(pid)
		return
	_apply_drag(p)
	_apply_fall_cap(p)
	_try_oil_jump(level, p, pid)
	_update_sink(p, pid)


## #278-#279: si |vx| > 3 px/tick, frena 0,3 px/tick hacia 0.
func _apply_drag(p: Player) -> void:
	if p.grounded:
		if p.gsp > C.OIL_POOL_DRAG_THRESHOLD:
			p.gsp -= C.OIL_POOL_DRAG_STEP
			p.xsp = p.gsp
		elif p.gsp < -C.OIL_POOL_DRAG_THRESHOLD:
			p.gsp += C.OIL_POOL_DRAG_STEP
			p.xsp = p.gsp
	else:
		if p.xsp > C.OIL_POOL_DRAG_THRESHOLD:
			p.xsp -= C.OIL_POOL_DRAG_STEP
		elif p.xsp < -C.OIL_POOL_DRAG_THRESHOLD:
			p.xsp += C.OIL_POOL_DRAG_STEP


## #280: si vy > 1 px/tick, limita a 1 px/tick.
func _apply_fall_cap(p: Player) -> void:
	if not p.grounded and p.ysp > C.OIL_POOL_MAX_FALL_SPEED:
		p.ysp = C.OIL_POOL_MAX_FALL_SPEED


## #281: botón de salto y vy > -1 px/tick -> vy = -5, bola, suelta suelo y 'jump'.
## También bloquea vuelo/planeo dentro del aceite (#789-#790 / A2 #612-#613).
func _try_oil_jump(level: Level, p: Player, pid: int) -> void:
	if p.control_locked or not (p.last_input.jump_held or p.last_input.jump_pressed):
		return
	if p.ysp <= C.OIL_POOL_JUMP_MIN_YSP:
		return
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
	p.character.reset(p)
	p.cancel_shield_move()
	p.rolling = true
	p.set_roll_radii()
	p.jumping = true
	p.rolljumping = false
	p.spring_launched = false
	p.ysp = -C.OIL_POOL_JUMP_SPEED
	var should_sound := p.last_input.jump_pressed or not pools.jump_latched.has(pid)
	pools.jump_latched[pid] = true
	if should_sound:
		request_sound(level, C.SAND_OIL_JUMP_SOUND)


## #282-#285: hundimiento al pisar llano dentro del aceite; > 30 ticks fuera de
## 'oiltube' mata al jugador.
func _update_sink(p: Player, pid: int) -> void:
	if not p.grounded or p.ground_angle != 0:
		pools.sink_ticks.erase(pid)
		return
	var ticks: int = int(pools.sink_ticks.get(pid, 0)) + 1
	pools.sink_ticks[pid] = ticks
	if ticks <= C.OIL_POOL_SINK_TICKS:
		return
	if _tube_leader != null and bool(_tube_leader.call("overlaps_entry", p)):
		return
	pools.sink_ticks.erase(pid)
	PlayerHealth.kill(p)


func layout_ids() -> Array:
	return [id]


func extra_handles() -> Array:
	return [handle] if handle > 0 else []


func visible_parts() -> Array:
	if not near_view:
		return []
	if pools.any_dead and handle > 0:
		return [{"key": "oil_dead_%d" % get_instance_id(), "handle": handle,
			"layer": C.OIL_POOL_DEAD_LAYER, "x": x, "y": y, "shown": active}]
	return super.visible_parts()
