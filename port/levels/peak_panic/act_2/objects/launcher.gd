extends ZoneObject
## Lanzadera del Acto 2 (`Active 58`; #375-#378, #1033-#1037): retiene al jugador
## que la cruza con velocidad vertical y lo dispara con vez y media de esa
## velocidad. El contador y la recarga son del jugador (SuperNewValues), comunes
## a todas las lanzaderas.

## Disparadores del layout que necesita (ZoneRules.trigger_types).
const TRIGGER_TYPES: Array[String] = []

const PAD := "Active 58"


## Lo que comparten las lanzaderas, por get_instance_id() del jugador.
class State:
	## {pad, tick, ysp} de quien está retenido.
	var held := {}
	## {pad, tick}: recién disparado; no se recoge antes de `tick`.
	var cooldown := {}


var state: State


## Crea los objetos de este tipo que haya en `inert` y los quita de la lista.
static func claim(inert: Array, _params: Dictionary) -> Array:
	var shared := State.new()
	var out: Array = []
	for e: Dictionary in inert.filter(func(i: Dictionary) -> bool: return str(i["object"]) == PAD):
		var o := new()
		o.id = int(e["id"])
		o.object_name = PAD
		o.x = int(e["x"])
		o.y = int(e["y"])
		o.spawn_x = o.x
		o.spawn_y = o.y
		o.state = shared
		inert.erase(e)
		out.append(o)
	return out


func mark_obj_gone(camera_x: int, view_width := C.OBJ_GONE_BASE_WIDTH) -> void:
	super.mark_obj_gone(camera_x, view_width)
	if not loaded:
		_release_held()


func reset_spawn() -> void:
	super.reset_spawn()
	_release_held()
	for key: int in state.cooldown.keys():
		if state.cooldown[key]["pad"] == id:
			state.cooldown.erase(key)


func _release_held() -> void:
	for key: int in state.held.keys():
		var entry: Dictionary = state.held[key]
		if entry["pad"] != id:
			continue
		var p: Player = (entry["player"] as WeakRef).get_ref() as Player
		if p != null and is_instance_valid(p):
			p.bar_spin = false
		state.held.erase(key)


func step(level: Node) -> void:
	if not loaded:
		return
	for p: Player in level.players:
		var key := p.get_instance_id()
		if not state.held.has(key):
			_try_catch(level, p)
		if state.held.has(key) and state.held[key]["pad"] == id:
			_hold(level, p)


func _try_catch(level: Node, p: Player) -> void:
	var key := p.get_instance_id()
	if p.dead or p.hurt or p.drowning or absi(p.ysp) < C.PP_LAUNCHER_MIN_YSP:
		return
	# tick_count vuelve a 0 al recargar el acto: la recarga solo mira hacia delante.
	if state.cooldown.has(key) and level.tick_count < state.cooldown[key]["tick"]:
		return
	if not _touches(p):
		return
	state.held[key] = {"pad": id, "tick": level.tick_count, "ysp": p.ysp, "player": weakref(p)}
	if p.on_object and p.standing_on != null:
		(p.standing_on as LevelObject).set_standing(p, false)
	p.standing_on = null
	p.on_object = false
	p.jumping = false
	p.rolljumping = false
	p.spindash = false
	p.spring_launched = false
	p.bar_spin = true
	request_sound(level, SampleNames.PP_LAUNCHER_GRAB)


func _hold(level: Node, p: Player) -> void:
	var key := p.get_instance_id()
	if p.dead or p.hurt or p.drowning:
		p.bar_spin = false
		state.held.erase(key)
		return
	p.grounded = false
	p.xsp = 0
	p.ysp = 0
	p.gsp = 0
	p.set_pixel_y_keep_sub(y)
	if level.tick_count - state.held[key]["tick"] >= C.PP_LAUNCHER_HOLD_TICKS:
		_launch(level, p, state.held[key]["ysp"])
		state.held.erase(key)


## #1035 / #1036 / #1037.
func _launch(level: Node, p: Player, saved: int) -> void:
	p.bar_spin = false
	p.ysp = clampi(saved * C.PP_LAUNCHER_BOOST_NUM / C.PP_LAUNCHER_BOOST_DEN,
		C.PP_LAUNCHER_MAX_UP, C.PP_LAUNCHER_MAX_DOWN)
	p.spring_launched = true
	p.cancel_shield_move()
	state.cooldown[p.get_instance_id()] = {"pad": id,
		"tick": level.tick_count + C.PP_LAUNCHER_COOLDOWN_TICKS + 1}


func _touches(p: Player) -> bool:
	var body := Rect2i(p.pixel_x() - p.width_radius, p.pixel_y() - p.height_radius,
		p.width_radius * 2 + 1, p.height_radius * 2 + 1)
	return Rect2i(Vector2i(x, y) + C.PP_LAUNCHER_BOX.position, C.PP_LAUNCHER_BOX.size).intersects(body)
