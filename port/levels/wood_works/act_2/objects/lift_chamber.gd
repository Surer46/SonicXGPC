extends ZoneObject
## Ascensor de agua (`liftchamber`, Acto 2): plataforma sólida que sube 1 px por
## tick a la par que el agua y mata a quien aplasta contra el techo (A2 #7,
## #189). Guía: wood-works-objetos.md §10.
##
## (x, y) es el centro de la caja sólida; el hotspot es su esquina.

const TRIGGER_TYPES: Array[String] = []
const OBJECT_NAME := "liftchamber"


static func claim(inert: Array, _params: Dictionary) -> Array:
	var out: Array = []
	for e: Dictionary in inert.duplicate():
		if str(e["object"]) != OBJECT_NAME:
			continue
		var o := new()
		o.id = int(e["id"])
		o.object_name = OBJECT_NAME
		o.kind = str(e["kind"])
		o.x = int(e["x"]) + C.LIFT_CHAMBER_HALF_W
		o.y = int(e["y"]) + C.LIFT_CHAMBER_HALF_H
		o.spawn_x = o.x
		o.spawn_y = o.y
		o.width_pixels = C.LIFT_CHAMBER_HALF_W
		inert.erase(e)
		out.append(o)
	return out


## Sigue subiendo aunque la cámara esté lejos; el dibujo solo se actualiza cerca de la vista.
func mark_obj_gone(camera_x: int, view_width := C_OBJ.OBJ_GONE_BASE_WIDTH) -> void:
	update_near_view(camera_x, view_width)


func draw_range_x() -> Vector2i:
	return Vector2i(x - C.LIFT_CHAMBER_HALF_W, x + C.LIFT_CHAMBER_HALF_W)


func step(level: Node) -> void:
	_rise(level)
	var d1 := width_pixels + C.PLATFORM_SOLID_EXTRA_W
	var d2 := C.LIFT_CHAMBER_HALF_H
	var d3 := C.LIFT_CHAMBER_HALF_H + C.PLATFORM_SOLID_EXTRA_D3
	for p: Player in level.players:
		SolidObject.solid_always(self, p, d1, d2, d3)
		if not p.dead and is_standing(p) and p.standing_on == self and _crushed(p):
			p.on_object = false
			p.standing_on = null
			p.grounded = false
			set_standing(p, false)
			PlayerHealth.kill(p)


## Lo que ha subido el agua desde el inicio es lo que ha subido el ascensor.
func _rise(level: Node) -> void:
	var water: WaterLevel = level.water_level
	if water == null or water.target_y != C.LIFT_CHAMBER_WATER_Y:
		return
	for p: Player in level.players:
		if not p.dead and p.pixel_x() < C.LIFT_CHAMBER_STOP_X:
			if y > spawn_y - (water.initial_level_y - water.level_y):
				y -= C.LIFT_CHAMBER_SPEED
			return


## La cabeza del jugador entra en terreno sólido.
## ESTIMADO: tres puntos en lo alto de la caja en lugar del sensor `TopBig`.
func _crushed(p: Player) -> bool:
	if p.collision_map == null:
		return false
	var head := p.pixel_y() - p.height_radius
	for dx: int in [-p.width_radius, 0, p.width_radius]:
		if PlayerTerrain.solid_at(p, p.pixel_x() + dx, head):
			return true
	return false


func visible_parts() -> Array:
	return [{"key": get_instance_id(), "id": id, "x": x - C.LIFT_CHAMBER_HALF_W,
		"y": y - C.LIFT_CHAMBER_HALF_H, "shown": active}]
