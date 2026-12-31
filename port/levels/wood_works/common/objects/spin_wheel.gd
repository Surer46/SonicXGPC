extends ZoneObject
## Ruedas que lanzan (`spinwheelleft`, `spinwheelright`) y que aceleran en el
## suelo (`spinwheelright 2`, `spinwheelrleft 2`). Guía: wood-works-objetos.md §2.
## No son sólidas: actúan al tocar los sensores del jugador.

const TRIGGER_TYPES: Array[String] = []

const LAUNCHERS := {
	"spinwheelleft": C.SPIN_WHEEL_LEFT_LAUNCHES,
	"spinwheelright": C.SPIN_WHEEL_RIGHT_LAUNCHES,
}
## Sentido de cada acelerador.
const BOOSTERS := {"spinwheelright 2": 1, "spinwheelrleft 2": -1}

## Enfriamiento B por jugador.
var _cooldown := {}
## Jugadores que ya recibieron el impulso en este contacto.
var _boosted := {}


static func claim(inert: Array, _params: Dictionary) -> Array:
	var out: Array = []
	var keep: Array = []
	for e: Dictionary in inert:
		var name := str(e["object"])
		if not LAUNCHERS.has(name) and not BOOSTERS.has(name):
			keep.append(e)
			continue
		var o: ZoneObject = new()
		o.id = int(e["id"])
		o.object_name = name
		o.kind = str(e.get("kind", "platform"))
		o.spawn_x = int(e["x"])
		o.spawn_y = int(e["y"])
		o.x = o.spawn_x
		o.y = o.spawn_y
		out.append(o)
	inert.assign(keep)
	return out


func gone_is_static() -> bool:
	return true


func reset_spawn() -> void:
	super.reset_spawn()
	_cooldown.clear()
	_boosted.clear()


## Ticks que faltan para que vuelva a lanzar a p.
func cooldown_of(p: Player) -> int:
	return int(_cooldown.get(p.get_instance_id(), 0))


func step(level: Node) -> void:
	if not loaded:
		return
	for p: Player in level.players:
		var key := p.get_instance_id()
		var usable := not (p.dead or p.hurt or p.drowning or p.control_locked)
		if BOOSTERS.has(object_name):
			if usable:
				_boost(level, p, int(BOOSTERS[object_name]))
			continue
		if usable and cooldown_of(p) == 0:
			_try_launch(level, p)
		# #110-#111 corren después de los lanzamientos, en el mismo tick.
		if cooldown_of(p) > 0:
			_cooldown[key] = cooldown_of(p) - 1


func _try_launch(level: Node, p: Player) -> void:
	for row: Array in LAUNCHERS[object_name]:
		if bool(row[1]) and p.ysp < 0:
			continue
		if (row[0] as Array).all(func(s: String) -> bool: return touches(p, s)):
			_launch(level, p, int(row[2]), int(row[3]))
			return


## M = 0, L = 0, Y = 8 (bola): vuela como bola sin ser un salto, así soltar el
## botón no recorta la subida.
func _launch(level: Node, p: Player, vx: int, vy: int) -> void:
	_cooldown[p.get_instance_id()] = C.SPIN_WHEEL_COOLDOWN_TICKS
	if p.on_object and p.standing_on != null:
		(p.standing_on as LevelObject).set_standing(p, false)
	p.on_object = false
	p.standing_on = null
	p.grounded = false
	p.jumping = false
	p.rolljumping = false
	p.spindash = false
	p.spring_launched = false
	p.rolling = true
	p.set_roll_radii()
	p.xsp = vx * C.SUBPIXELS_PER_PIXEL
	p.ysp = vy * C.SUBPIXELS_PER_PIXEL
	p.gsp = p.xsp
	p.cancel_shield_move()
	request_sound(level, C.SPIN_WHEEL_SOUND)


## #59-#63: en suelo plano y con los pies sobre la rueda.
func _boost(level: Node, p: Player, dir: int) -> void:
	var key := p.get_instance_id()
	if not (p.grounded and p.ground_angle == 0 and touches(p, "bottom")):
		_boosted.erase(key)
		return
	var speed := p.gsp * dir
	speed = maxi(speed, C.SPIN_WHEEL_BOOST_MIN_SPEED * C.SUBPIXELS_PER_PIXEL)
	if not _boosted.has(key) and speed > C.SPIN_WHEEL_BOOST_ABOVE * C.SUBPIXELS_PER_PIXEL:
		_boosted[key] = true
		speed += C.SPIN_WHEEL_BOOST_ADD * C.SUBPIXELS_PER_PIXEL
		if dir > 0:
			request_sound(level, C.SPIN_WHEEL_SOUND)
	p.gsp = speed * dir
	p.xsp = p.gsp


## Si el sensor `sensor` de p solapa el disco de la rueda.
func touches(p: Player, sensor: String) -> bool:
	var box := sensor_box(p, sensor)
	var near := Vector2i(clampi(x, box.position.x, box.end.x),
			clampi(y, box.position.y, box.end.y))
	return near.distance_squared_to(Vector2i(x, y)) <= C.SPIN_WHEEL_RADIUS * C.SPIN_WHEEL_RADIUS


static func sensor_box(p: Player, sensor: String) -> Rect2i:
	var at := Vector2i(p.pixel_x(), p.pixel_y())
	var feet := at.y + p.height_radius
	match sensor:
		"bottom":
			var half := C.SPIN_WHEEL_BOTTOM_HALF
			return Rect2i(at.x - half.x, feet - half.y, half.x * 2, half.y * 2)
		"left_edge", "right_edge":
			var edge := C.SPIN_WHEEL_EDGE_HALF
			var ex := at.x + (p.width_radius if sensor == "right_edge" else -p.width_radius)
			return Rect2i(ex - edge, feet - edge, edge * 2, edge * 2)
		"left", "right":
			var off := C.SPIN_WHEEL_SIDE_OFFSET
			var side := C.SPIN_WHEEL_SIDE_HALF
			var sx := at.x + (off.x if sensor == "right" else -off.x)
			return Rect2i(sx - side.x, at.y + off.y - side.y, side.x * 2, side.y * 2)
		_:
			return Rect2i(at - C.ROTATE_SENSOR_HOT + Vector2i(0, C.ROTATE_SENSOR_OFFSET_Y),
					C.ROTATE_SENSOR_SIZE)
