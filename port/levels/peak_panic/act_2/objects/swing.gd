extends ZoneObject
## Columpio del Acto 2 (#1820-#1832): una bola que gira alrededor de un poste y
## baja por él. Quien se sube queda sujeto a su X hasta que salta.
##
## Defecto corregido: en el original la bola ya parada vuelve a sujetar una vez a
## quien la pisa; aquí, terminado el recorrido, es una plataforma quieta.

## Disparadores del layout que necesita (ZoneRules.trigger_types).
const TRIGGER_TYPES: Array[String] = []

const BALL := "Wrecking Ball 3"
## Piezas de cada columpio, junto a su bola: cadenas, bola de reposo (#1832) y
## borde de subida (Wrecking Ball 4, sin dibujo).
const CHAINS: Array[String] = ["Chain Link 4", "Chain Link 5"]
const REST_BALL := "Wrecking Ball 2"
const EDGE := "Wrecking Ball 4"

## Ángulo C (centésimas de grado) y velocidad angular D (centésimas).
var angle := C.PP_SWING_START_ANGLE
var speed := C.PP_SWING_SPEED_START
## Altura B del centro en centésimas de píxel y ticks de bajada E.
var height := 0
var drop_ticks := 0
var moving := false
var finished := false
var _used := false
var _chain_ids: Array[int] = []
var _rest_id := -1
var _rest_pos := Vector2i.ZERO
## Jugadores sujetos, por get_instance_id().
var _held := {}


## Crea los objetos de este tipo que haya en `inert` y los quita de la lista.
static func claim(inert: Array, _params: Dictionary) -> Array:
	var out: Array = []
	for e: Dictionary in inert.filter(func(i: Dictionary) -> bool: return str(i["object"]) == BALL):
		var o := new()
		o.id = int(e["id"])
		o.object_name = BALL
		o.spawn_x = int(e["x"])
		o.spawn_y = int(e["y"])
		inert.erase(e)
		for chain: String in CHAINS:
			var link := _take_nearest(inert, chain, o)
			if not link.is_empty():
				o._chain_ids.append(int(link["id"]))
		var rest := _take_nearest(inert, REST_BALL, o)
		if not rest.is_empty():
			o._rest_id = int(rest["id"])
			o._rest_pos = Vector2i(int(rest["x"]), int(rest["y"]))
		_take_nearest(inert, EDGE, o)
		o.reset_spawn()
		out.append(o)
	return out


## Quita de `inert` y devuelve la pieza `piece` más cercana a la bola ({} si no hay).
static func _take_nearest(inert: Array, piece: String, ball: LevelObject) -> Dictionary:
	var best := {}
	var best_dist := 0
	for e: Dictionary in inert:
		if str(e["object"]) != piece:
			continue
		var dist := Vector2i(int(e["x"]) - ball.spawn_x, int(e["y"]) - ball.spawn_y).length_squared()
		if best.is_empty() or dist < best_dist:
			best = e
			best_dist = dist
	inert.erase(best)
	return best


func reset_spawn() -> void:
	super.reset_spawn()
	angle = C.PP_SWING_START_ANGLE
	speed = C.PP_SWING_SPEED_START
	height = spawn_y * C.PP_SWING_UNIT
	drop_ticks = 0
	moving = false
	finished = false
	_used = false
	_held.clear()


func step(level: Node) -> void:
	if not loaded:
		return
	# #1820: la posición sale del estado anterior al avance de este tick.
	x = _orbit_x(C.PP_SWING_RADIUS)
	y = height / C.PP_SWING_UNIT
	for p: Player in level.players:
		_step_player(p)
	if moving:
		_advance()


func is_held(p: Player) -> bool:
	return _held.has(p.get_instance_id())


func _step_player(p: Player) -> void:
	var key := p.get_instance_id()
	# #1824: en el aire (ha saltado o le han golpeado) deja de estar sujeto.
	if _held.has(key) and (not p.grounded or p.dead or p.hurt):
		_held.erase(key)
	if _held.has(key):
		_pin(p)
	SolidObject.top_solid(self, p, C.PP_SWING_HALF_W, C.PP_SWING_HALF_H, C.PP_SWING_HALF_H)
	# #1822: solo el primer aterrizaje con la bola quieta la pone en marcha.
	if not moving and not finished and is_standing(p):
		moving = true
		_used = true
		_held[key] = true
		_pin(p)


## #1823: X de la bola y sin velocidad horizontal.
func _pin(p: Player) -> void:
	p.set_pixel_x_keep_sub(x)
	p.xsp = 0
	p.gsp = 0


## #1825-#1829.
func _advance() -> void:
	angle = (angle + speed) % C.PP_SWING_TURN
	if speed < C.PP_SWING_SPEED_MAX:
		speed += C.PP_SWING_SPEED_STEP
	if drop_ticks < C.PP_SWING_DROP_TICKS and speed > C.PP_SWING_DROP_MIN_SPEED:
		height += speed - C.PP_SWING_DROP_MIN_SPEED
		drop_ticks += 1
	if angle >= C.PP_SWING_STOP_ANGLE and drop_ticks >= C.PP_SWING_DROP_TICKS:
		moving = false
		finished = true
		angle = 0


## X a `radius` px del poste con el ángulo actual (x0 = spawn_x + 124, #1821).
func _orbit_x(radius: int) -> int:
	var rad := deg_to_rad(float(angle) / C.PP_SWING_UNIT)
	return int(spawn_x + C.PP_SWING_RADIUS + cos(rad) * radius)


func layout_ids() -> Array:
	var out: Array = [id]
	out.append_array(_chain_ids)
	if _rest_id >= 0:
		out.append(_rest_id)
	return out


func visible_parts() -> Array:
	var out: Array = []
	if _rest_id >= 0:
		out.append(_part(_rest_id, _rest_pos.x, _rest_pos.y, not _used))
	var top := height / C.PP_SWING_UNIT - C.PP_SWING_CHAIN_RISE
	for i in _chain_ids.size():
		out.append(_part(_chain_ids[i], _orbit_x(C.PP_SWING_CHAIN_RADII[i]), top, true))
	out.append(_part(id, x, y, true))
	return out


func _part(part_id: int, px: int, py: int, shown: bool) -> Dictionary:
	return {"key": "pp_swing_%d" % part_id, "id": part_id, "x": px, "y": py, "shown": shown}
