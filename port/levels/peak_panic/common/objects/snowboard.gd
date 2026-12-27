extends ZoneObject
## Tabla de nieve. Acto 2: un jinete (Rider) que monta a Sonic y lleva la estela
## y la tabla despedida, las rampas de truco (Ramp) y los obstáculos (Obstacle).
## Acto 1: la escena de la tabla que cae y se clava (Drop). Lo que cambia en el
## jugador está en PlayerBoard.

## Disparadores del layout que necesita (ZoneRules.trigger_types).
const TRIGGER_TYPES: Array[String] = []

const RAMP_BEHAVIOR := "snowboard_trick_ramp"
## Active 20 también es la esfera del jefe del Acto 1: se distingue por su tipo.
const OBSTACLE_HAZARD := "snowboard_obstacle"
const DROP_BEHAVIOR := "snowboard_drop"
const EMBEDDED_BEHAVIOR := "embedded_snowboard"

const SOUND_CRASH := "Impact1"
const SOUND_FALLING := "Something is falling"
const SOUND_STUCK := "S3K_6B"


## Sustituye a SnowValues, que no está en el layout.
class Rider:
	extends ZoneObject
	## {x, y, fade}: estela, de la más vieja a la más nueva.
	var trail: Array[Dictionary] = []
	## {x, y_sub, ysp, angle}: tablas despedidas.
	var thrown: Array[Dictionary] = []

	func step(level: Node) -> void:
		var lv := level as Level
		for p: Player in lv.players:
			_try_mount(p)
			if p.board.dropped:
				p.board.dropped = false
				_throw(lv, p)
			_leave_trail(p)
		_step_trail()
		_step_thrown(lv)

	func _try_mount(p: Player) -> void:
		p.board.age += 1
		if p.board.riding or p.board.fell or p.dead or p.character_id != C.CHARACTER_SONIC:
			return
		if p.board.age > C.PP_SNOW_START_MIN_TICKS and p.board.age < C.PP_SNOW_START_MAX_TICKS \
				and p.pixel_x() < C.PP_SNOW_START_MAX_X:
			p.board.mount(p)

	func _leave_trail(p: Player) -> void:
		if p.board.riding and p.grounded and p.ground_angle == 0 \
				and p.gsp > C.PP_SNOW_TRAIL_MIN_SPEED:
			trail.append({"x": p.pixel_x(),
				"y": p.pixel_y() + p.height_radius + C.PP_SNOW_TRAIL_BELOW_FEET, "fade": 0})

	func _step_trail() -> void:
		for t: Dictionary in trail:
			t["fade"] += C.PP_SNOW_TRAIL_FADE_STEP
		while not trail.is_empty() and trail[0]["fade"] >= C.PP_SNOW_TRAIL_FADE_END:
			trail.pop_front()

	func _throw(lv: Level, p: Player) -> void:
		var speed := C.PP_SNOW_THROWN_SPEED_BASE + lv.next_random(C.PP_SNOW_THROWN_SPEED_RAND)
		thrown.append({"x": p.pixel_x(), "ysp": -(speed << C.SUBPIXEL_SHIFT), "angle": 0,
			"y_sub": p.y_sub + ((p.height_radius + C.PP_SNOW_TRAIL_BELOW_FEET) << C.SUBPIXEL_SHIFT)})

	func _step_thrown(lv: Level) -> void:
		var bottom := lv.camera.view_y() + lv.camera.screen_size().y + C.PP_SNOW_THROWN_MARGIN
		for t: Dictionary in thrown:
			t["y_sub"] += t["ysp"]
			t["ysp"] += C.PP_SNOW_THROWN_GRAVITY
			t["angle"] = (t["angle"] + C.PP_SNOW_THROWN_SPIN_DEG) % 360
		thrown = thrown.filter(func(t: Dictionary) -> bool:
			return t["ysp"] < 0 or (t["y_sub"] >> C.SUBPIXEL_SHIFT) <= bottom)

	## Sigue al jugador: la cámara no lo descarga.
	func mark_obj_gone(_camera_x: int, _view_width := 0) -> void:
		loaded = true

	func reset_spawn() -> void:
		trail.clear()
		thrown.clear()

	func layout_ids() -> Array:
		return []

	func visible_parts() -> Array:
		return []


## Objeto invisible: solo se toca.
class Marker:
	extends ZoneObject

	func layout_ids() -> Array:
		return []

	func visible_parts() -> Array:
		return []


class Ramp:
	extends Marker

	func step(level: Node) -> void:
		var area := Rect2i(x, y, C.PP_SNOW_RAMP_SIZE, C.PP_SNOW_RAMP_SIZE)
		for p: Player in (level as Level).players:
			if p.board.riding and p.last_input.jump_pressed and area.intersects(Rect2i(
					p.pixel_x() - p.width_radius, p.pixel_y() - p.height_radius,
					p.width_radius * 2, p.height_radius * 2)):
				p.board.start_trick(p)


class Obstacle:
	extends Marker

	## De frente: lo toca la mitad delantera del jugador.
	func step(level: Node) -> void:
		var area := Rect2i(x - C.PP_SNOW_OBSTACLE_HALF_W, y - C.PP_SNOW_OBSTACLE_HALF_H,
				C.PP_SNOW_OBSTACLE_HALF_W * 2, C.PP_SNOW_OBSTACLE_HALF_H * 2)
		for p: Player in (level as Level).players:
			if p.board.riding and area.intersects(Rect2i(p.pixel_x(),
					p.pixel_y() - p.height_radius, p.width_radius + 1, p.height_radius * 2)):
				p.board.fall(p, SOUND_CRASH)


## #35-#38: tras el jefe, con Sonic, la tabla cae y queda clavada. La pieza que
## se dibuja es Embedded Snowboard, también mientras cae (el objeto Snowboard
## está fuera del mapa y el layout no lo entrega).
class Drop:
	extends ZoneObject
	enum State { WAITING, FALLING, STUCK }
	var state := State.WAITING
	var target := Vector2i.ZERO
	var _ysp := 0
	var _y_sub := 0

	func step(level: Node) -> void:
		var lv := level as Level
		match state:
			State.WAITING:
				if lv.character_id == C.CHARACTER_SONIC and _boss_beaten(lv):
					state = State.FALLING
					_y_sub = y << C.SUBPIXEL_SHIFT
					request_sound(lv, SOUND_FALLING)
			State.FALLING:
				_y_sub += _ysp
				_ysp += C.PP_SNOW_DROP_GRAVITY
				y = _y_sub >> C.SUBPIXEL_SHIFT
				if y >= target.y - C.PP_SNOW_DROP_LAND_ABOVE:
					state = State.STUCK
					x = target.x
					y = target.y
					request_sound(lv, SOUND_STUCK)

	func _boss_beaten(lv: Level) -> bool:
		return lv.bosses.any(func(b: BossActor) -> bool: return b.ends_act() and b.is_defeated())

	func mark_obj_gone(_camera_x: int, _view_width := 0) -> void:
		loaded = true

	func reset_spawn() -> void:
		x = spawn_x
		y = spawn_y
		state = State.WAITING
		_ysp = 0

	func visible_parts() -> Array:
		return [{"key": get_instance_id(), "id": id, "x": x, "y": y,
			"shown": state != State.WAITING}]


## Crea los objetos de este tipo que haya en `inert` y los quita de la lista.
static func claim(inert: Array, params: Dictionary) -> Array:
	var out: Array = []
	var drop_from := {}
	var embedded := {}
	for e: Dictionary in inert.duplicate():
		var data: Dictionary = params.get(e["id"], {})
		var behavior := str(data.get("behavior", ""))
		var item: ZoneObject = null
		if behavior == RAMP_BEHAVIOR:
			item = Ramp.new()
		elif str(data.get("hazard_type", "")) == OBSTACLE_HAZARD:
			item = Obstacle.new()
		elif behavior == DROP_BEHAVIOR:
			drop_from = e
		elif behavior == EMBEDDED_BEHAVIOR:
			embedded = e
		if item != null:
			_place(item, e)
			out.append(item)
			inert.erase(e)
	if not out.is_empty():
		var rider := Rider.new()
		rider.object_name = "SnowValues"
		rider.id = -1
		out.append(rider)
	if not drop_from.is_empty() and not embedded.is_empty():
		var drop := Drop.new()
		_place(drop, drop_from)
		drop.id = int(embedded["id"])
		drop.target = Vector2i(int(embedded["x"]), int(embedded["y"]))
		inert.erase(drop_from)
		inert.erase(embedded)
		out.append(drop)
	return out


static func _place(item: ZoneObject, e: Dictionary) -> void:
	item.id = int(e["id"])
	item.object_name = str(e["object"])
	item.x = int(e["x"])
	item.y = int(e["y"])
	item.spawn_x = item.x
	item.spawn_y = item.y
