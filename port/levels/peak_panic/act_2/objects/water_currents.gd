extends ZoneObject
## Corrientes del Acto 2 (#382-#384): Active 55 sube y Active 59 empuja a la
## derecha. Mientras el jugador está en una, salen burbujas (#317, #385-#393).
##
## Las burbujas son decoración con azar propio (no consumen el del nivel). Todas
## las corrientes comparten la misma reserva; la primera la avanza y la dibuja.

## Disparadores del layout que necesita (ZoneRules.trigger_types).
const TRIGGER_TYPES: Array[String] = []

const UPDRAFT := "Active 55"
const SIDE := "Active 59"
const BUBBLE_UP := "tubebubble"
const BUBBLE_SIDE := "tubebubble 2"


## Una burbuja: `anchor` es el eje del vaivén y `pos` lo que se ve.
class Bubble:
	var alive := false
	var pos := Vector2i.ZERO
	var anchor := 0
	var phase := 0
	var radius := 0
	var turn := 0
	var speed := 0


## Reserva de burbujas de un tipo, con huecos fijos para que no cambien de clave.
class Pool:
	var sideways := false
	var model_id := -1
	var bubbles: Array[Bubble] = []

	func alive_count() -> int:
		var n := 0
		for b: Bubble in bubbles:
			if b.alive:
				n += 1
		return n

	func free_slot() -> Bubble:
		if alive_count() >= C.PP_BUBBLE_LIMIT:
			return null
		for b: Bubble in bubbles:
			if not b.alive:
				return b
		bubbles.append(Bubble.new())
		return bubbles.back()


## Burbujas de todo el acto.
class Bubbles:
	var rng := RandomNumberGenerator.new()
	var seed_value := 0
	var up := Pool.new()
	var side := Pool.new()

	func _init() -> void:
		side.sideways = true

	func reset() -> void:
		rng.seed = seed_value
		up.bubbles.clear()
		side.bubbles.clear()

	## #385 / #386 y #387 / #391: nace junto a `at`, en el borde de `view`.
	func spawn(pool: Pool, at: Vector2i, view: Rect2i) -> void:
		var b := pool.free_slot()
		if b == null:
			return
		var offset := C.PP_BUBBLE_SIDE_OFFSET if pool.sideways else C.PP_BUBBLE_UP_OFFSET
		var jitter := rng.randi_range(0, C.PP_BUBBLE_JITTER - 1) - C.PP_BUBBLE_JITTER / 2
		b.alive = true
		b.phase = rng.randi_range(0, C.PP_BUBBLE_PHASE - 1)
		b.radius = C.PP_BUBBLE_RADIUS_BASE + rng.randi_range(0, C.PP_BUBBLE_RADIUS_RAND - 1)
		b.turn = C.PP_BUBBLE_TURN_BASE + rng.randi_range(0, C.PP_BUBBLE_TURN_RAND - 1)
		if pool.sideways:
			b.speed = C.PP_BUBBLE_SIDE_SPEED_BASE + rng.randi_range(0, C.PP_BUBBLE_SIDE_SPEED_RAND - 1)
			b.anchor = at.y + offset.y + jitter
			b.pos = Vector2i(view.position.x - C.PP_BUBBLE_EDGE, b.anchor)
		else:
			b.speed = C.PP_BUBBLE_UP_SPEED_BASE + rng.randi_range(0, C.PP_BUBBLE_UP_SPEED_RAND - 1)
			b.anchor = at.x + offset.x + jitter
			b.pos = Vector2i(b.anchor, view.end.y + C.PP_BUBBLE_EDGE)

	## #388-#390 y #392-#393. water_y: superficie del agua (-1 sin agua).
	func advance(view: Rect2i, water_y: int) -> void:
		for b: Bubble in up.bubbles:
			if not b.alive:
				continue
			b.pos = Vector2i(_sway(b), b.pos.y - b.speed)
			b.alive = b.pos.y >= view.position.y - C.PP_BUBBLE_EDGE \
					and (water_y < 0 or b.pos.y >= water_y + C.PP_BUBBLE_EDGE)
		for b: Bubble in side.bubbles:
			if not b.alive:
				continue
			b.pos = Vector2i(b.pos.x + b.speed, _sway(b))
			b.alive = b.pos.x <= view.end.x + C.PP_BUBBLE_EDGE

	func _sway(b: Bubble) -> int:
		var at := int(b.anchor + cos(deg_to_rad(b.phase)) * b.radius)
		b.phase = (b.phase + b.turn) % C.PP_BUBBLE_PHASE
		return at


var bubbles: Bubbles
var _draws_bubbles := false


## Crea los objetos de este tipo que haya en `inert` y los quita de la lista.
static func claim(inert: Array, _params: Dictionary) -> Array:
	var shared := Bubbles.new()
	var out: Array = []
	for e: Dictionary in inert.duplicate():
		var found := str(e["object"])
		if found == BUBBLE_UP or found == BUBBLE_SIDE:
			# Burbuja del layout, si la hay: solo presta su dibujo.
			(shared.up if found == BUBBLE_UP else shared.side).model_id = int(e["id"])
			inert.erase(e)
		elif found == UPDRAFT or found == SIDE:
			var o := new()
			o.id = int(e["id"])
			o.object_name = found
			o.x = int(e["x"])
			o.y = int(e["y"])
			o.spawn_x = o.x
			o.spawn_y = o.y
			o.bubbles = shared
			inert.erase(e)
			out.append(o)
	if not out.is_empty():
		out[0]._draws_bubbles = true
		shared.seed_value = out[0].id
		shared.reset()
	return out


## Sin estado propio que descargar, y la reserva tiene que seguir avanzando.
func mark_obj_gone(_camera_x: int, _view_width := C_OBJ.OBJ_GONE_BASE_WIDTH) -> void:
	pass


func reset_spawn() -> void:
	super.reset_spawn()
	if _draws_bubbles:
		bubbles.reset()


func step(level: Node) -> void:
	var view := Rect2i(Vector2i(level.camera.cam_x, level.camera.view_y()), level.camera.screen_size())
	if _draws_bubbles:
		if level.tick_count == C.PP_BUBBLE_CLEAR_TICK:
			bubbles.up.bubbles.clear()
			bubbles.side.bubbles.clear()
		bubbles.advance(view, -1 if level.water_level == null else level.water_level.level_y)
	for p: Player in level.players:
		if p.dead or p.hurt or p.drowning or not _touches(p):
			continue
		if object_name == UPDRAFT:
			_lift(p)
			bubbles.spawn(bubbles.up, Vector2i(p.pixel_x(), p.pixel_y()), view)
		else:
			_push(p)
			bubbles.spawn(bubbles.side, Vector2i(p.pixel_x(), p.pixel_y()), view)


func _touches(p: Player) -> bool:
	var box := C.PP_UPDRAFT_BOX if object_name == UPDRAFT else C.PP_SIDE_CURRENT_BOX
	var body := Rect2i(p.pixel_x() - p.width_radius, p.pixel_y() - p.height_radius,
		p.width_radius * 2 + 1, p.height_radius * 2 + 1)
	return Rect2i(Vector2i(x, y) + box.position, box.size).intersects(body)


## #383 / #384: estado normal y empuje hacia arriba, despegando del suelo.
func _lift(p: Player) -> void:
	_normal_state(p)
	if p.grounded:
		if p.on_object and p.standing_on != null:
			(p.standing_on as LevelObject).set_standing(p, false)
		p.standing_on = null
		p.on_object = false
		p.grounded = false
	if p.ysp > C.PP_UPDRAFT_MAX_YSP:
		p.ysp -= C.PP_UPDRAFT_ACCEL


## #382: en el suelo manda gsp.
func _push(p: Player) -> void:
	if p.xsp >= C.PP_SIDE_CURRENT_MAX_XSP:
		return
	_normal_state(p)
	p.xsp += C.PP_SIDE_CURRENT_ACCEL
	if p.grounded:
		p.gsp += C.PP_SIDE_CURRENT_ACCEL


## "Estado 0" del original: se olvida el salto y el resorte.
func _normal_state(p: Player) -> void:
	p.jumping = false
	p.spring_launched = false


func layout_ids() -> Array:
	var out: Array = []
	if _draws_bubbles:
		for pool: Pool in [bubbles.up, bubbles.side]:
			if pool.model_id >= 0:
				out.append(pool.model_id)
	return out


func visible_parts() -> Array:
	var out: Array = []
	if not _draws_bubbles:
		return out
	for pool: Pool in [bubbles.up, bubbles.side]:
		if pool.model_id < 0:
			continue
		for i in pool.bubbles.size():
			var b := pool.bubbles[i]
			out.append({"key": "pp_bubble_%d_%d" % [pool.model_id, i], "id": pool.model_id,
				"x": b.pos.x, "y": b.pos.y, "shown": b.alive})
	return out
