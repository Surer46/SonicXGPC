extends ZoneObject
## Pistón de hielo, 'Wrecking Ball base1/2' (A392; A1 #2424-#2425 y #2443-#2458,
## A2 #35-#36 y #54-#69). Los soplos hacia arriba lo levantan, cae hasta su
## 'icerup', aplasta a quien tenga debajo y es un cuenco sólido. La tapa
## ('cover') va siempre encima, por delante de quien está dentro.
##
## Defectos del original corregidos: cada pistón tiene su tapa (allí había una
## sola para todos) y el golpe suena al caer (allí #2447 borraba la marca antes
## de que #2448 la mirara).

## Disparadores del layout que necesita (ZoneRules.trigger_types).
const TRIGGER_TYPES: Array[String] = []

## Pistón -> tapa (#2449 / #2457: van cruzadas).
const COVERS := {"Wrecking Ball base1": "Wrecking Ball cover2",
	"Wrecking Ball base2": "Wrecking Ball cover1"}
## Pistón -> emisor donde se apoya.
const RESTS := {"Wrecking Ball base1": "icerup1", "Wrecking Ball base2": "icerup2"}


class Piston:
	extends ZoneObject
	const HOLLOW := preload("res://engine/simulation/objects/hollow_solid.gd")

	var bowl := HOLLOW.new(C.BOWL_WALL, C.BOWL_DEPTH)
	var cover_id := -1
	## Alterable A (posición) y C (velocidad), en subpíxeles.
	var a_sub := 0
	var c_sub := 0
	## Bandera 1: levantado por un soplo.
	var raised := false
	## Y del hotspot de su 'icerup'.
	var _rest_y := 0
	var _rest_found := false

	func gone_is_static() -> bool:
		return true

	func step(level: Node) -> void:
		if not loaded:
			return
		var lv := level as Level
		y = a_sub >> C.SUBPIXEL_SHIFT
		a_sub += c_sub
		_take_puffs(lv)
		if raised and c_sub < C.ICE_PISTON_MAX_FALL:
			c_sub += C.ICE_PISTON_GRAVITY
		if raised and _touches_rest(lv):
			_land(lv)
		for p: Player in lv.players:
			if _crushes(p):
				PlayerHealth.kill(p)
			bowl.solid(self, p, C.ICE_PISTON_HALF_W + C.PLATFORM_SOLID_EXTRA_W,
				C.ICE_PISTON_HALF_H, C.ICE_PISTON_HALF_H + C.PLATFORM_SOLID_EXTRA_D3)

	## #2443-#2444: un soplo rápido que lo toca se frena; si es fresco, empuja.
	func _take_puffs(level: Level) -> void:
		for o: ZoneObject in level.zone_objects:
			if not o.has_method("rising_puffs"):
				continue
			for puff: Object in o.call("rising_puffs"):
				if puff.speed <= C.ICE_PISTON_PUFF_MIN_SPEED or not _overlaps(puff.x(), puff.y()):
					continue
				puff.speed = C.ICE_PISTON_PUSHED_PUFF_SPEED
				if puff.age < C.ICER_PUFF_FRESH_AGE:
					raised = true
					c_sub -= C.ICE_PISTON_PUSH

	func _overlaps(px: int, py: int) -> bool:
		return absi(px - x) < C.ICE_PISTON_HALF_W + C.ICER_PUFF_HALF \
			and absi(py - y) < C.ICE_PISTON_HALF_H + C.ICER_PUFF_HALF

	func _touches_rest(level: Level) -> bool:
		if not _rest_found:
			_find_rest(level)
		return _rest_found and y + C.ICE_PISTON_HALF_H > _rest_y

	func _find_rest(level: Level) -> void:
		for o: ZoneObject in level.zone_objects:
			if o.object_name != RESTS[object_name] or o.spawn_y <= spawn_y:
				continue
			if absi(o.spawn_x - x) < C.ICE_PISTON_EMITTER_HALF_W:
				_rest_y = o.spawn_y
				_rest_found = true
				return

	func _land(level: Level) -> void:
		raised = false
		c_sub = 0
		a_sub = spawn_y << C.SUBPIXEL_SHIFT
		y = spawn_y
		if _near_any(level):
			request_sound(level, C.ICE_PISTON_SOUND_LAND)

	func _near_any(level: Level) -> bool:
		for p: Player in level.players:
			if absi(p.pixel_x() - x) < C.ICE_PISTON_NEAR_X \
					and absi(p.pixel_y() - y) < C.ICE_PISTON_NEAR_Y:
				return true
		return false

	## #2450: en el suelo, bajando y con la cabeza dentro de la base.
	func _crushes(p: Player) -> bool:
		if p.dead or not p.grounded or c_sub <= 0 or is_standing(p):
			return false
		if absi(p.pixel_x() - x) >= C.ICE_PISTON_HALF_W + p.width_radius:
			return false
		var head := p.pixel_y() - p.height_radius
		return head >= y - C.ICE_PISTON_HALF_H and head <= y + C.ICE_PISTON_HALF_H

	## p está sobre la base: un soplo no lo congela (#2435-#2436).
	func carries(p: Player) -> bool:
		if is_standing(p):
			return true
		var feet := p.pixel_y() + p.height_radius
		return absi(p.pixel_x() - x) < C.ICE_PISTON_HALF_W + p.width_radius \
			and feet >= y - C.ICE_PISTON_HALF_H - C.ICE_PISTON_FEET_MARGIN \
			and feet <= y + C.ICE_PISTON_HALF_H

	func reset_spawn() -> void:
		super.reset_spawn()
		a_sub = spawn_y << C.SUBPIXEL_SHIFT
		c_sub = 0
		raised = false
		bowl.reset()

	func layout_ids() -> Array:
		return [id, cover_id]

	func visible_parts() -> Array:
		var out: Array = super.visible_parts()
		out.append({"key": "icecover_%d" % get_instance_id(), "id": cover_id, "x": x, "y": y,
			"shown": true})
		return out


## Crea los objetos de este tipo que haya en `inert` y los quita de la lista.
static func claim(inert: Array, _params: Dictionary) -> Array:
	var covers := {}
	var bases: Array = []
	for e: Dictionary in inert.duplicate():
		var object := str(e["object"])
		if COVERS.has(object):
			bases.append(e)
		elif object in COVERS.values():
			covers[object] = int(e["id"])
		else:
			continue
		inert.erase(e)
	var out: Array = []
	for e: Dictionary in bases:
		# Las de fuera del mapa son plantillas.
		if int(e["x"]) < 0:
			continue
		var piston := Piston.new()
		piston.id = int(e["id"])
		piston.object_name = str(e["object"])
		piston.spawn_x = int(e["x"])
		piston.spawn_y = int(e["y"])
		piston.width_pixels = C.ICE_PISTON_HALF_W
		piston.cover_id = covers.get(COVERS[piston.object_name], -1)
		piston.reset_spawn()
		out.append(piston)
	return out
