extends ZoneObject
## Carámbano (`Spike`) de Peak Panic (A1 #2411-#2415; A2 #2586-#2591).
## No confundir con los pinchos fijos `Hazard_Spikes_Up 3`.
##
## Imagen 2923: 32 x 64, hotspot (0, 0). `x`, `y` guardan la esquina superior izquierda.
## Daño al jugador SIN CONFIRMAR en el volcado (ver DUDA); en #2414/#2416 y #2589/#2592
## el daño viene de `Active 9`, que se crea al estrellarse contra el terreno.

const OBJECT_NAME := "Spike"
const TRIGGER_TYPES: Array[String] = []
const COLLAPSING_BRIDGE := preload("res://levels/peak_panic/common/objects/collapsing_bridge.gd")

var falling := false
var y_sub := 0
var vy_sub := 0


static func claim(inert: Array, _params: Dictionary) -> Array:
	var out: Array = []
	var keep: Array = []
	for e: Dictionary in inert:
		if str(e["object"]) == OBJECT_NAME:
			var o: ZoneObject = new()
			o.id = int(e["id"])
			o.object_name = OBJECT_NAME
			o.kind = str(e.get("kind", "hazard"))
			o.x = int(e["x"])
			o.y = int(e["y"])
			o.spawn_x = o.x
			o.spawn_y = o.y
			o.y_sub = o.y << C.SUBPIXEL_SHIFT
			out.append(o)
		else:
			keep.append(e)
	inert.assign(keep)
	return out


func rect() -> Rect2i:
	return Rect2i(x, y, C.PP_ICICLE_WIDTH, C.PP_ICICLE_HEIGHT)


func reset_spawn() -> void:
	super.reset_spawn()
	active = true
	falling = false
	y_sub = y << C.SUBPIXEL_SHIFT
	vy_sub = 0


func step(level: Node) -> void:
	if not loaded or not active:
		return
	if not falling:
		if _player_below(level):
			falling = true
			y_sub = y << C.SUBPIXEL_SHIFT
			vy_sub = 0
		return
	var underwater := _is_underwater(level)
	# A1 #2412-#2413 / A2 #2587-#2588: fija Y con A, luego B += g y A += B.
	y = y_sub >> C.SUBPIXEL_SHIFT
	vy_sub += C.PP_ICICLE_GRAVITY_WATER if underwater else C.PP_ICICLE_GRAVITY_AIR
	y_sub += vy_sub
	if vy_sub > 0 and _hit_bridges(level, underwater):
		return
	if vy_sub > 0 and _hit_terrain(level):
		request_sound(level, C.PP_ICICLE_IMPACT_SOUND)
		active = false


func _player_below(level: Node) -> bool:
	for p: Player in level.players:
		if p.dead:
			continue
		var px := p.pixel_x()
		var py := p.pixel_y()
		if y > py - C.PP_ICICLE_TRIGGER_Y and y < py \
				and x < px + C.PP_ICICLE_TRIGGER_X and x > px - C.PP_ICICLE_TRIGGER_X:
			return true
	return false


func _is_underwater(level: Node) -> bool:
	return level.water_level != null and y >= level.water_level.level_y


func _hit_bridges(level: Node, underwater: bool) -> bool:
	var my_rect := rect()
	var is_act2 := (level is Level and (level as Level).zone.act == 2)
	var hit := false
	for o: ZoneObject in level.zone_objects:
		if o.get_script() == COLLAPSING_BRIDGE and o.active:
			if my_rect.intersects(o.rect()):
				vy_sub = C.PP_ICICLE_BOUNCE_WATER_YSP if (is_act2 and underwater) else C.PP_ICICLE_BOUNCE_AIR_YSP
				request_sound(level, C.PP_ICICLE_BREAK_SOUND)
				o.collapse(level)
				hit = true
	return hit


func _hit_terrain(level: Node) -> bool:
	var map: LevelCollisionMap = level.collision_map
	if map == null:
		return false
	var dist := TileSensor.object_floor_dist(
		map, LevelCollisionMap.Layer.A,
		x + C.PP_ICICLE_HALF_W, y + C.PP_ICICLE_HALF_H, C.PP_ICICLE_HALF_H)
	return dist <= 0
