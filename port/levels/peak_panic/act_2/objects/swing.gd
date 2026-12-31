extends ZoneObject
## Columpio del Acto 2 (#1820-#1832): un cuenco que gira alrededor de un poste y
## baja por él. Quien cae dentro queda quieto en su X hasta que salta.
##
## Defecto corregido: en el original la bola ya parada vuelve a sujetar una vez a
## quien la pisa; aquí, terminado el recorrido, es un cuenco quieto.

## Disparadores del layout que necesita (ZoneRules.trigger_types).
const TRIGGER_TYPES: Array[String] = []

const HOLLOW := preload("res://engine/simulation/objects/hollow_solid.gd")

const BALL := "Wrecking Ball 3"
## Piezas de cada columpio, junto a su bola: cadenas, tapa (#1832) y borde de
## subida (Wrecking Ball 4, sin dibujo).
const CHAINS: Array[String] = ["Chain Link 4", "Chain Link 5"]
const COVER := "Wrecking Ball 2"
const EDGE := "Wrecking Ball 4"
## Postes, que son decorado (#1830-#1831).
const POSTS: Array[String] = ["Active 62", "Active 63"]
## Índice de capa del layout que queda por delante del jugador.
const FRONT_LAYER := 3

## Ángulo C (centésimas de grado) y velocidad angular D (centésimas).
var angle := C.PP_SWING_START_ANGLE
var speed := C.PP_SWING_SPEED_START
## Altura B del centro en centésimas de píxel y ticks de bajada E.
var height := 0
var drop_ticks := 0
var moving := false
var finished := false
var bowl := HOLLOW.new(C.BOWL_WALL, C.BOWL_DEPTH, true)
var _chain_ids: Array[int] = []
var _cover_id := -1
var _cover_handle := -1
## Entradas de decorado de sus postes.
var _posts: Array[Dictionary] = []
## Jugadores sujetos: get_instance_id() -> Player.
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
		o.width_pixels = C.PP_SWING_HALF_W
		inert.erase(e)
		for chain: String in CHAINS:
			var link := _take_nearest(inert, chain, o)
			if not link.is_empty():
				o._chain_ids.append(int(link["id"]))
		var cover := _take_nearest(inert, COVER, o)
		if not cover.is_empty():
			o._cover_id = int(cover["id"])
		_take_nearest(inert, EDGE, o)
		o.reset_spawn()
		out.append(o)
	return out


## Completa los columpios de `objects` con lo que solo está en el layout: el
## dibujo de su tapa (que en juego va por delante, en otra capa) y sus postes,
## que son decorado.
static func attach_layout(objects: Array, layout: Dictionary) -> void:
	var handles := {}
	for e: Dictionary in layout["objects"]:
		handles[int(e["id"])] = int(e["object_handle"])
	var decor: Array = layout["decor"]
	var left := decor.filter(func(e: Dictionary) -> bool: return str(e["object"]) in POSTS)
	for o: Object in objects:
		if not o.has_method("is_held"):
			continue
		o._cover_handle = handles.get(o._cover_id, -1)
		for post: String in POSTS:
			var found := _take_nearest(left, post, o as LevelObject)
			if not found.is_empty():
				o._posts.append(found)


## Quita de `entries` y devuelve la pieza `piece` más cercana a la bola ({} si no hay).
static func _take_nearest(entries: Array, piece: String, ball: LevelObject) -> Dictionary:
	var best := {}
	var best_dist := 0
	for e: Dictionary in entries:
		if str(e["object"]) != piece:
			continue
		var dist := Vector2i(int(e["x"]) - ball.spawn_x, int(e["y"]) - ball.spawn_y).length_squared()
		if best.is_empty() or dist < best_dist:
			best = e
			best_dist = dist
	entries.erase(best)
	return best


func gone_is_static() -> bool:
	return true


func reset_spawn() -> void:
	super.reset_spawn()
	angle = C.PP_SWING_START_ANGLE
	speed = C.PP_SWING_SPEED_START
	height = spawn_y * C.PP_SWING_UNIT
	drop_ticks = 0
	moving = false
	finished = false
	bowl.reset()
	for p: Player in _held.values():
		p.held_still = false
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
		p.held_still = false
	bowl.solid(self, p, C.PP_SWING_HALF_W, C.PP_SWING_HALF_H, C.PP_SWING_HALF_H)
	# #1822: solo la primera caída dentro, con la bola quieta, la pone en marcha.
	if not moving and not finished and bowl.is_inside(p) and is_standing(p):
		moving = true
		_held[key] = p
		p.held_still = true
	if _held.has(key):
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
	if _cover_id >= 0:
		out.append(_cover_id)
	return out


func extra_handles() -> Array:
	return _posts.map(func(e: Dictionary) -> int: return int(e["object_handle"]))


## La tapa sigue a la bola. Los postes se ven detrás por el decorado; en la media
## vuelta de delante (#1831) se repiten por encima de todo.
func visible_parts() -> Array:
	if not near_view:
		return []
	var out: Array = []
	var top := height / C.PP_SWING_UNIT - C.PP_SWING_CHAIN_RISE
	for i in _chain_ids.size():
		out.append(_part(_chain_ids[i], _orbit_x(C.PP_SWING_CHAIN_RADII[i]), top))
	out.append(_part(id, x, y))
	if _cover_id >= 0:
		out.append(_front_part(_cover_id, _cover_handle, x, y, true))
	var post_in_front := angle > C.PP_SWING_TURN / 2
	for e: Dictionary in _posts:
		out.append(_front_part(int(e["draw_order"]), int(e["object_handle"]), int(e["x"]),
			int(e["y"]), post_in_front))
	return out


func _part(part_id: int, px: int, py: int) -> Dictionary:
	return {"key": "pp_swing_%d" % part_id, "id": part_id, "x": px, "y": py, "shown": true}


func _front_part(number: int, handle: int, px: int, py: int, shown: bool) -> Dictionary:
	return {"key": "pp_swing_front_%d_%d" % [id, number], "handle": handle, "layer": FRONT_LAYER,
		"x": px, "y": py, "shown": shown}
