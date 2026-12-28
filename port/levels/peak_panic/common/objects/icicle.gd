extends ZoneObject
## Carámbano (`Spike`) de Peak Panic (A1 #2411-#2415; A2 #2586-#2591).
## No confundir con los pinchos fijos `Hazard_Spikes_Up 3`.
##
## Imagen 2923: 32 x 64, hotspot (0, 0). `x`, `y` guardan la esquina superior izquierda.
## Al chocar con el terreno queda clavado (`stuck`, equivalente a `Active 9`, misma imagen 2923).
## A1 #2416 / A2 #2592: clavado, hiere con `PlayerHealth.touch_chk_hurt` al jugador en el suelo
## si toca la parte alta de su caja (`Player_SensorTopBig`).

const OBJECT_NAME := "Spike"
const TRIGGER_TYPES: Array[String] = []
const COLLAPSING_BRIDGE := preload("res://levels/peak_panic/common/objects/collapsing_bridge.gd")

var falling := false
var stuck := false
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
			o.width_pixels = C.PP_ICICLE_HALF_W
			o.y_sub = o.y << C.SUBPIXEL_SHIFT
			out.append(o)
		else:
			keep.append(e)
	inert.assign(keep)
	return out


func rect() -> Rect2i:
	return Rect2i(x, y, C.PP_ICICLE_WIDTH, C.PP_ICICLE_HEIGHT)


## Su raíz cuelga por detrás de la pieza del decorado que la sostiene: la vista
## la busca donde nació, también cuando ya cayó.
func visible_parts() -> Array:
	var parts := super.visible_parts()
	for part: Dictionary in parts:
		part["behind_cover"] = Rect2i(spawn_x, spawn_y, C.PP_ICICLE_WIDTH, 1)
	return parts


## Una vez que empezó a caer o se clavó, descargarse fuera de cámara no la
## devuelve a su sitio; solo reset_spawn() (al morir y reaparecer) la sube.
func mark_obj_gone(camera_x: int, view_width := C_OBJ.OBJ_GONE_BASE_WIDTH) -> void:
	if not falling and not stuck:
		super.mark_obj_gone(camera_x, view_width)
		return
	var out := out_of_range(spawn_x, camera_x, view_width)
	if loaded and out:
		loaded = false
		_standing.clear()
		_pushing.clear()
	elif not loaded and not out:
		loaded = true
	update_near_view(camera_x, view_width)


func reset_spawn() -> void:
	super.reset_spawn()
	active = true
	falling = false
	stuck = false
	y_sub = y << C.SUBPIXEL_SHIFT
	vy_sub = 0


func step(level: Node) -> void:
	if not loaded or not active:
		return
	if stuck:
		_step_stuck(level)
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
		_release_riders(level)
		return
	if vy_sub > 0 and _hit_terrain(level):
		request_sound(level, C.PP_ICICLE_IMPACT_SOUND)
		falling = false
		stuck = true
		vy_sub = 0
		_step_stuck(level, true)
		return
	_step_falling(level)


## SolidObject espera (x, y) en el centro de la caja; fuera de esta llamada
## icicle conserva la esquina superior izquierda (hotspot 0, 0).
func _step_falling(level: Node) -> void:
	var tl_x := x
	var tl_y := y
	x = tl_x + C.PP_ICICLE_HALF_W
	y = tl_y + C.PP_ICICLE_HALF_H
	for p: Player in level.players:
		SolidObject.top_solid(self, p, C.PP_ICICLE_HALF_W,
			C.PP_ICICLE_HALF_H, C.PP_ICICLE_HALF_H)
	x = tl_x
	y = tl_y


func _release_riders(level: Node) -> void:
	for p: Player in level.players:
		if is_standing(p):
			SolidObject.release(self, p)


## Clavada: es sólida por los lados y por arriba (`solid_always`), pero quien
## toca la punta desde abajo en el suelo recibe daño de pincho (#2592) en vez
## del aplastamiento de `SolidObject_Squash`. En el tick de impacto cualquier
## jugador en el suelo bajo ella con la cabeza dentro recibe ese daño antes de
## aplicar la solidez.
func _step_stuck(level: Node, on_impact := false) -> void:
	var src_x := x + C.PP_ICICLE_HALF_W
	var tl_x := x
	var tl_y := y
	for p: Player in level.players:
		if (on_impact and _head_in_rect(p)) or _under_tip(p):
			if PlayerHealth.can_be_hurt(p):
				PlayerHealth.touch_chk_hurt(p, src_x, level as Level)
			continue
		x = tl_x + C.PP_ICICLE_HALF_W
		y = tl_y + C.PP_ICICLE_HALF_H
		SolidObject.solid_always(self, p, C.PP_ICICLE_HALF_W + C.PLATFORM_SOLID_EXTRA_W,
			C.PP_ICICLE_HALF_H, C.PP_ICICLE_HALF_H)
		x = tl_x
		y = tl_y


func _head_in_rect(p: Player) -> bool:
	if not p.grounded or is_standing(p):
		return false
	var box := TouchResponse.player_box(p)
	var head := Rect2i(box.position.x, box.position.y, box.size.x, box.size.y / 2)
	return rect().intersects(head)


func _under_tip(p: Player) -> bool:
	if not _head_in_rect(p):
		return false
	var cx := x + C.PP_ICICLE_HALF_W
	var cy := y + C.PP_ICICLE_HALF_H
	var dist_x := C.PP_ICICLE_HALF_W + C.PLATFORM_SOLID_EXTRA_W - absi(p.pixel_x() - cx)
	var dist_y := (cy + C.PP_ICICLE_HALF_H + p.height_radius) - p.pixel_y()
	return dist_x > dist_y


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
