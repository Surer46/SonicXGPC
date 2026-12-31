extends ZoneObject
## Cintas transportadoras (`ConveyerRight`, `ConveyerLeft` y variantes; la del
## jefe va con el jefe). Guía: wood-works-objetos.md §1.
##
## Sólidas, y con el jugador encima lo desplazan sin tocar su velocidad. Las
## contiguas forman un solo sólido (lo lleva la primera de la fila): con una caja
## por cinta, pasar de una a otra soltaría al jugador un tick y lo desenrollaría.
## En `x`, `y` se guarda el centro de la caja; `hotspot` es el punto que se dibuja.

const TRIGGER_TYPES: Array[String] = []

## Punto del layout (hotspot).
var hotspot := Vector2i.ZERO
## false = su caja la lleva otra cinta de la fila.
var leads := true
var half_height := 0
var push := 0


static func claim(inert: Array, _params: Dictionary) -> Array:
	var out: Array = []
	var keep: Array = []
	for e: Dictionary in inert:
		var name := str(e["object"])
		if not C.CONVEYOR_SPECS.has(name):
			keep.append(e)
			continue
		var spec: Array = C.CONVEYOR_SPECS[name]
		var o: ZoneObject = new()
		o.id = int(e["id"])
		o.object_name = name
		o.kind = str(e.get("kind", "platform"))
		o.hotspot = Vector2i(int(e["x"]), int(e["y"]))
		o.half_height = int(spec[1]) / 2
		o.push = int(spec[4])
		out.append(o)
	inert.assign(keep)
	_join_rows(out)
	return out


## Reparte la caja de cada fila de cintas iguales que se tocan.
static func _join_rows(belts: Array) -> void:
	var sorted := belts.duplicate()
	sorted.sort_custom(func(a: ZoneObject, b: ZoneObject) -> bool:
		if a.object_name != b.object_name:
			return a.object_name < b.object_name
		if a.hotspot.y != b.hotspot.y:
			return a.hotspot.y < b.hotspot.y
		return a.hotspot.x < b.hotspot.x)
	var first: ZoneObject = null
	var left := 0
	var right := 0
	for o: ZoneObject in sorted:
		var spec: Array = C.CONVEYOR_SPECS[o.object_name]
		var from: int = o.hotspot.x - int(spec[2])
		var to: int = from + int(spec[0])
		if first != null and first.object_name == o.object_name \
				and first.hotspot.y == o.hotspot.y and from <= right:
			o.leads = false
			right = maxi(right, to)
		else:
			first = o
			left = from
			right = to
		o._place(from, to)
		first._place(left, right)


## Centra la caja en [from, to) sobre la altura de la cinta.
func _place(from: int, to: int) -> void:
	var spec: Array = C.CONVEYOR_SPECS[object_name]
	width_pixels = (to - from) / 2
	spawn_x = from + width_pixels
	spawn_y = hotspot.y - int(spec[3]) + half_height
	x = spawn_x
	y = spawn_y


func gone_is_static() -> bool:
	return true


func mark_obj_gone(camera_x: int, view_width := C_OBJ.OBJ_GONE_BASE_WIDTH) -> void:
	var out := span_out_of_range(spawn_x - width_pixels, spawn_x + width_pixels,
			camera_x, view_width)
	if loaded and out:
		loaded = false
		reset_spawn()
	elif not loaded and not out:
		loaded = true
	update_near_view(camera_x, view_width)


func draw_range_x() -> Vector2i:
	var spec: Array = C.CONVEYOR_SPECS[object_name]
	var left: int = hotspot.x - int(spec[2])
	return Vector2i(left, left + int(spec[0]))


func visible_parts() -> Array:
	if not near_view:
		return []
	return [{"key": get_instance_id(), "id": id, "x": hotspot.x, "y": hotspot.y,
		"shown": active}]


func step(level: Node) -> void:
	if not loaded or not leads:
		return
	for p: Player in level.players:
		if object_name == C.CONVEYOR_ONE_WAY_NAME:
			SolidObject.top_solid(self, p, width_pixels, half_height, half_height)
			continue
		SolidObject.solid_always(self, p, width_pixels + C.PLATFORM_SOLID_EXTRA_W,
				half_height, half_height + C.PLATFORM_SOLID_EXTRA_D3)
		if is_standing(p) and not p.dead and not p.drowning:
			_carry(p)


## #1603-#1606: solo mira el sensor del lado hacia el que empuja.
func _carry(p: Player) -> void:
	var dir := signi(push)
	var room := p.wall_room(dir)
	p.x_sub += (dir * clampi(room, 0, absi(push))) << C.SUBPIXEL_SHIFT
