extends ZoneObject
## Piezas que oscilan (`Active 14`, `60`, `88`-`91`) y el muro `Active 86`.
## Guía: wood-works-objetos.md §13 (A1 #1602, #1604, #1607, #1891, #1892;
## A2 #1784, #2072, #2073).
##
## (x, y) es el centro en las plataformas y el muro, y el hotspot en las demás.
## Las piezas apiladas de `Active 86` son un solo muro: el primer objeto lleva la
## caja de todas y así no quedan uniones donde engancharse.
##
## `Active 93`/`94` no se toman: en el Acto 1 son piezas del jefe y en el 2
## están fuera del mapa.

const TRIGGER_TYPES: Array[String] = []

const WATER := preload("res://levels/wood_works/common/objects/water_triggers.gd")

## Fase B en grados.
var phase := 0
## `Active 86` ya visible y sólido.
var shown := false
## Alturas [arriba, abajo] del muro; vacío en las piezas que no lo llevan.
var wall := PackedInt32Array()
var _wall_hotspot := Vector2i.ZERO
## Disparadores de agua del nivel, buscados en el primer tick (ver `_water_list`).
## Se guarda el nivel en débil y una firma barata de su `zone_objects` para no
## retener el arreglo entero (formaría un ciclo con las piezas).
var _water_level: WeakRef = null
var _water_size := -1
var _water_first_id := 0
var _water_objects: Array = []


static func claim(inert: Array, _params: Dictionary) -> Array:
	var out: Array = []
	var wall_owner: ZoneObject = null
	for e: Dictionary in inert.duplicate():
		var name := str(e["object"])
		if name != C.BOB_WALL_NAME and not C.BOB_SIGNS.has(name):
			continue
		var o := new()
		o.id = int(e["id"])
		o.object_name = name
		o.kind = str(e["kind"])
		var at := Vector2i(int(e["x"]), int(e["y"]))
		if name == C.BOB_WALL_NAME:
			o._wall_hotspot = at
			if wall_owner == null:
				wall_owner = o
			wall_owner.extend_wall(at)
		elif name in C.BOB_PLATFORMS:
			at += Vector2i(C.BOB_PLATFORM_HALF_W, C.BOB_PLATFORM_HALF_H)
			o.width_pixels = C.BOB_PLATFORM_HALF_W
		o.x = at.x
		o.y = at.y
		o.spawn_x = o.x
		o.spawn_y = o.y
		inert.erase(e)
		out.append(o)
	if wall_owner != null:
		wall_owner.place_wall()
	return out


func extend_wall(hotspot: Vector2i) -> void:
	var top := hotspot.y + C.BOB_WALL_OFFSET.y
	var bottom := top + C.BOB_WALL_SIZE.y
	if wall.is_empty():
		wall = PackedInt32Array([top, bottom])
	else:
		wall = PackedInt32Array([mini(wall[0], top), maxi(wall[1], bottom)])


## El objeto del muro pasa a estar en el centro de la caja completa; su dibujo
## sigue en el hotspot del layout.
func place_wall() -> void:
	width_pixels = C.BOB_WALL_SIZE.x / 2
	spawn_x += C.BOB_WALL_OFFSET.x + width_pixels
	x = spawn_x


func is_wall() -> bool:
	return object_name == C.BOB_WALL_NAME


## La fase corre siempre, cargada o no; el dibujo solo se actualiza cerca de la vista.
func mark_obj_gone(camera_x: int, view_width := C_OBJ.OBJ_GONE_BASE_WIDTH) -> void:
	update_near_view(camera_x, view_width)


func draw_range_x() -> Vector2i:
	if is_wall():
		var left := _wall_hotspot.x + C.BOB_WALL_OFFSET.x
		return Vector2i(left, left + C.BOB_WALL_SIZE.x)
	var half := C.BOB_PLATFORM_HALF_W if object_name in C.BOB_PLATFORMS else C.BOB_SAW_RADIUS
	return Vector2i(spawn_x - half, spawn_x + half)


func reset_spawn() -> void:
	super.reset_spawn()
	phase = 0
	shown = false


func step(level: Node) -> void:
	if is_wall():
		_step_wall(level)
		return
	phase = (phase + 1) % C.BOB_PERIOD
	var is_platform := object_name in C.BOB_PLATFORMS
	var amplitude := C.BOB_PLATFORM_AMPLITUDE if is_platform else C.BOB_SAW_AMPLITUDE
	y = spawn_y + roundi(cos(deg_to_rad(float(phase))) * amplitude * int(C.BOB_SIGNS[object_name]))
	if is_platform:
		_collide(level, C.BOB_PLATFORM_HALF_H)
	elif object_name in C.BOB_SAWS and _boss_alive(level as Level):
		_hurt(level as Level)


func _step_wall(level: Node) -> void:
	shown = false
	for o: ZoneObject in _water_list(level):
		if o.touched:
			shown = true
			break
	if not shown or wall.is_empty():
		return
	var half := (wall[1] - wall[0]) / 2
	y = wall[0] + half
	_collide(level, half)


## Lista de objetos con guion WATER del nivel, buscada una vez por pieza y
## rebuscada si cambia el `zone_objects` del nivel.
func _water_list(level: Node) -> Array:
	var zone: Array = level.zone_objects
	var first_id: int = (zone[0] as ZoneObject).get_instance_id() if not zone.is_empty() else 0
	if _water_level != null and _water_level.get_ref() == level \
			and _water_size == zone.size() and _water_first_id == first_id:
		return _water_objects
	_water_level = weakref(level)
	_water_size = zone.size()
	_water_first_id = first_id
	_water_objects = zone.filter(func(o: ZoneObject) -> bool:
		return o.get_script() == WATER)
	return _water_objects


func _collide(level: Node, half_h: int) -> void:
	var d1 := width_pixels + C.PLATFORM_SOLID_EXTRA_W
	for p: Player in level.players:
		SolidObject.solid_always(self, p, d1, half_h, half_h + C.PLATFORM_SOLID_EXTRA_D3)


## `Active 64.O > 0`: el jefe final (el último de la lista) no ha caído.
static func _boss_alive(level: Level) -> bool:
	return level.bosses.is_empty() or not level.bosses.back().is_defeated()


func _hurt(level: Level) -> void:
	for p: Player in level.players:
		if BossCombat.is_super(p):
			continue
		var box := LevelTriggers.character_sensor_box(p)
		var near := Vector2(x, y).clamp(box.position, box.end)
		if near.distance_to(Vector2(x, y)) <= C.BOB_SAW_RADIUS:
			PlayerHealth.touch_chk_hurt2(p, x, level)


func visible_parts() -> Array:
	if not near_view:
		return []
	var at := Vector2i(x, y)
	if is_wall():
		at = _wall_hotspot
	elif object_name in C.BOB_PLATFORMS:
		at -= Vector2i(C.BOB_PLATFORM_HALF_W, C.BOB_PLATFORM_HALF_H)
	return [{"key": get_instance_id(), "id": id, "x": at.x, "y": at.y,
		"shown": shown if is_wall() else active}]
