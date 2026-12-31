extends ZoneObject
## Ascensor de agua (`liftchamber`, Acto 2): plataforma sólida que sube 1 px por
## tick a la par que el agua y mata a quien aplasta contra el techo (A2 #7,
## #189). También emite polvo `Effects_Dust01` cuando un objeto Q98
## (`Active 106`, `Active 108`, `razorleft`, `razorright`, `Active 90`) está
## sobre el agua y solapa el ascensor (A2 #190-#191). Guía: wood-works-objetos.md §10.
##
## (x, y) es el centro de la caja sólida; el hotspot es su esquina.

const TRIGGER_TYPES: Array[String] = []
const OBJECT_NAME := "liftchamber"
const DUST_HANDLE := 462
const DUST_ANIM := 4
const DUST_LAYER := 1
const DUST_SOURCES: Array[String] = [
	"Active 106", "Active 108", "razorleft", "razorright", "Active 90",
]

## Polvo activo de A2 #190: {id, x, y, x8, y8, vx8, vy8, age}.
var dust: Array[Dictionary] = []
var _dust_seq := 0
## `waterrise.A`: píxeles que la vista sube mientras el ascensor va de camino.
var view_rise := 0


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


func extra_handles() -> Array:
	return [DUST_HANDLE]


func reset_spawn() -> void:
	super.reset_spawn()
	dust.clear()
	_dust_seq = 0
	view_rise = 0


func step(level: Node) -> void:
	_rise(level)
	_step_view(level as Level)
	_step_dust(level as Level)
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


func _step_dust(level: Level) -> void:
	var water: WaterLevel = level.water_level
	if water == null:
		return
	var i := dust.size() - 1
	while i >= 0:
		var d: Dictionary = dust[i]
		d["age"] = int(d["age"]) + 1
		d["x8"] = int(d["x8"]) + int(d["vx8"])
		d["y8"] = int(d["y8"]) + int(d["vy8"])
		d["x"] = floori(float(d["x8"]) / 8.0)
		d["y"] = floori(float(d["y8"]) / 8.0)
		if int(d["y"]) > water.level_y or int(d["age"]) >= C.LIFT_DUST_MAX_AGE:
			dust.remove_at(i)
		i -= 1
	if not near_view:
		return
	var box := Rect2i(x - C.LIFT_CHAMBER_HALF_W, y - C.LIFT_CHAMBER_HALF_H,
		C.LIFT_CHAMBER_HALF_W * 2, C.LIFT_CHAMBER_HALF_H * 2)
	for o: ZoneObject in level.zone_objects:
		if not o.active or o.object_name not in DUST_SOURCES or o.y >= water.level_y:
			continue
		var other: Rect2i = o.call("blade_box") if o.has_method("blade_box") \
			else Rect2i(o.x - C.LIFT_DUST_FALLBACK_HALF, o.y - C.LIFT_DUST_FALLBACK_HALF,
				C.LIFT_DUST_FALLBACK_HALF * 2, C.LIFT_DUST_FALLBACK_HALF * 2)
		if not box.intersects(other):
			continue
		var angle := deg_to_rad(float(C.LIFT_DUST_DIR_MIN + level.next_random(C.LIFT_DUST_DIR_COUNT)) * C.FUSION_DIR_STEP_DEG)
		_dust_seq += 1
		dust.append({
			"id": _dust_seq,
			"x": o.x,
			"y": o.y,
			"x8": o.x * 8,
			"y8": o.y * 8,
			"vx8": roundi(cos(angle) * C.LIFT_DUST_SPEED),
			"vy8": -roundi(sin(angle) * C.LIFT_DUST_SPEED),
			"age": 0,
		})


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


## A2 #6, #8, #291, #2119. Si el agua deja de subir antes de llegar arriba, la
## vista también vuelve: no puede quedarse subida.
func _step_view(level: Level) -> void:
	var water: WaterLevel = level.water_level
	if water == null:
		return
	var target_x := level.camera.target_pixel().x
	if target_x > C.LIFT_CHAMBER_STOP_X:
		view_rise = 0
	elif target_x < C.LIFT_CHAMBER_STOP_X:
		if y - C.LIFT_CHAMBER_HALF_H > C.LIFT_VIEW_TOP_Y \
				and water.target_y == C.LIFT_CHAMBER_WATER_Y:
			view_rise = mini(view_rise + C.LIFT_VIEW_STEP, C.LIFT_VIEW_MAX)
		else:
			view_rise = maxi(view_rise - C.LIFT_VIEW_STEP, 0)
	level.camera.object_offset_y = view_rise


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
	var out: Array = [{"key": get_instance_id(), "id": id, "x": x - C.LIFT_CHAMBER_HALF_W,
		"y": y - C.LIFT_CHAMBER_HALF_H, "shown": active}]
	if not near_view or dust.is_empty():
		return out
	var base_key := get_instance_id()
	for d: Dictionary in dust:
		out.append({
			"key": "lift_dust_%d_%d" % [base_key, int(d["id"])],
			"handle": DUST_HANDLE,
			"layer": DUST_LAYER,
			"x": int(d["x"]),
			"y": int(d["y"]),
			"anim": DUST_ANIM,
			"direction": DIR_RIGHT,
			"shown": true,
		})
	return out
