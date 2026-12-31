extends ZoneObject
## Estela al correr sobre el agua en el tramo de `Active 118` (Acto 1, id 820).
## Eventos de `ev13.txt`:
## - #48: si Int(vx) >= 8 y `Player_SensorBottomBig` toca `Active 118`, crea
##   `snowtrailright 2` en el jugador + (0, 16). Solo hacia la derecha.
## - #45: su Y es siempre la del agua (`Master_Level.B`).
## - #46: su AltVal A sube 4 por tick y controla la semitransparencia
##   (0 opaco, 128 invisible).
## - #47: con A >= 128 se destruye (32 ticks).

const TRIGGER_TYPES: Array[String] = []
const OBJECT_NAME := "Active 118"
const BEHAVIOR := "slide_spray_zone"

## `snowtrailright 2` (frame 13, image 5152, 31x25, hotspot 17,24, 1 fotograma).
const HANDLE_TRAIL := 1921
## Misma capa que la estela de `snowboard.gd` ("Level (MiddleFront) Layer").
const LAYER_TRAIL := 2

## Estelas activas de la más vieja a la más nueva: {key, x, y, fade}.
var trails: Array[Dictionary] = []
var _made := 0
var _zone := Rect2i()


static func claim(inert: Array, params: Dictionary) -> Array:
	var out: Array = []
	for e: Dictionary in inert.duplicate():
		var data: Dictionary = params.get(int(e["id"]), {})
		if str(e["object"]) != OBJECT_NAME \
				or str(data.get("behavior", "")) != BEHAVIOR:
			continue
		var o := new()
		o.id = int(e["id"])
		o.object_name = OBJECT_NAME
		o.kind = str(e["kind"])
		o.x = int(e["x"])
		o.y = int(e["y"])
		o.spawn_x = o.x
		o.spawn_y = o.y
		o._zone = Rect2i(
			Vector2i(o.x, o.y) + C.WATER_TRAIL_ZONE_BOX.position,
			C.WATER_TRAIL_ZONE_BOX.size
		)
		inert.erase(e)
		out.append(o)
	return out


func gone_is_static() -> bool:
	return true


func draw_range_x() -> Vector2i:
	return Vector2i(
		spawn_x + C.WATER_TRAIL_ZONE_BOX.position.x,
		spawn_x + C.WATER_TRAIL_ZONE_BOX.end.x
	)


func reset_spawn() -> void:
	super.reset_spawn()
	trails.clear()


func step(level: Node) -> void:
	var lv := level as Level
	var has_water := lv.water_level != null
	var water_y := lv.water_level.level_y if has_water else 0
	if not trails.is_empty():
		for t: Dictionary in trails:
			t["fade"] = int(t["fade"]) + C.WATER_TRAIL_FADE_STEP
			if has_water:
				t["y"] = water_y
		while not trails.is_empty() and int(trails[0]["fade"]) >= C.WATER_TRAIL_FADE_END:
			trails.pop_front()
	for p: Player in lv.players:
		if p.dead or p.xsp < C.WATER_TRAIL_MIN_VX:
			continue
		if BossCombat.bottom_sensor(p).intersects(_zone):
			var ty := water_y if has_water else p.pixel_y() + C.WATER_TRAIL_SPAWN_DY
			trails.append({
				"key": _next_key(),
				"x": p.pixel_x(),
				"y": ty,
				"fade": 0,
			})


func _next_key() -> String:
	_made += 1
	return "wtrail%d_%d" % [get_instance_id(), _made]


func layout_ids() -> Array:
	return []


func extra_handles() -> Array:
	return [HANDLE_TRAIL]


func visible_parts() -> Array:
	if not near_view or trails.is_empty():
		return []
	var out: Array = []
	for t: Dictionary in trails:
		out.append({
			"key": t["key"],
			"handle": HANDLE_TRAIL,
			"layer": LAYER_TRAIL,
			"x": t["x"],
			"y": t["y"],
			"alpha": 1.0 - float(t["fade"]) / C.WATER_TRAIL_FADE_END,
		})
	return out
