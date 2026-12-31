extends ZoneObject
## Bloque flotante (`floatingblock`, Peak Panic Acto 1; eventos #53–#61).
##
## Original:
## - #53: guarda Y inicial en AltVal A, C = 2, B = Random(360).
## - #54–#56: Flag 1 ON mientras el jugador esté en el suelo sobre el bloque.
## - #57–#58: Flag 1 OFF -> C = 2; Flag 1 ON -> C = 0 (detiene el vaivén).
## - #59: D > 0 y Flag 1 OFF -> D -= 1, A -= 1 (sube 1 px/tick).
## - #60: Flag 1 ON y sin topar con terreno -> D += 1, A += 1 (baja 1 px/tick).
## - #61: B = (B + C) mod 360, Y = A + cos(B) * 3.
## Calificador 14 -> sólido por todos lados (SolidObject.solid_always).
##
## Imagen 3441: 32 x 64, hotspot (16, 16). Internamente (x, y) es el centro de
## la caja sólida; visible_parts() devuelve el hotspot (y - 16).

## Disparadores del layout que necesita (ZoneRules.trigger_types).
const TRIGGER_TYPES: Array[String] = []

## AltVal A: altura base (centro Y) sin el desplazamiento del vaivén.
var base_y := 0
## AltVal B: fase del coseno en grados [0, 359].
var phase_deg := 0
## AltVal C: avance angular por tick (2 en reposo, 0 con jugador encima).
var phase_step := C.FLOATING_BLOCK_PHASE_STEP
## AltVal D: píxeles hundidos respecto a la altura inicial.
var depth := 0
## Flag 1: hay al menos un jugador en el suelo sobre el bloque.
var riding := false
## La fase inicial aleatoria se pide en el primer step() con Level.next_random().
var _initialized := false


## Crea los objetos de este tipo que haya en `inert` y los quita de la lista.
static func claim(inert: Array, _params: Dictionary) -> Array:
	var out: Array = []
	for i in range(inert.size() - 1, -1, -1):
		var e: Dictionary = inert[i]
		if str(e["object"]) != C.FLOATING_BLOCK_OBJECT_NAME:
			continue
		var block := new()
		var cx := int(e["x"])
		var cy := int(e["y"]) + C.FLOATING_BLOCK_HOTSPOT_TO_CENTER_Y
		block.id = int(e["id"])
		block.object_name = str(e["object"])
		block.kind = str(e["kind"])
		block.x = cx
		block.y = cy
		block.spawn_x = cx
		block.spawn_y = cy
		block.base_y = cy
		block.width_pixels = C.FLOATING_BLOCK_WIDTH_PIXELS
		out.append(block)
		inert.remove_at(i)
	out.reverse()
	return out


func gone_is_static() -> bool:
	return true


func reset_spawn() -> void:
	super.reset_spawn()
	base_y = spawn_y
	phase_deg = 0
	phase_step = C.FLOATING_BLOCK_PHASE_STEP
	depth = 0
	riding = false
	_initialized = false
	active = true


func visible_parts() -> Array:
	return [{
		"key": get_instance_id(),
		"id": id,
		"x": x,
		"y": y - C.FLOATING_BLOCK_HOTSPOT_TO_CENTER_Y,
		"shown": active,
	}]


func step(level: Node) -> void:
	if not loaded or not active:
		return
	if not _initialized:
		_initialized = true
		phase_deg = level.next_random(C.FLOATING_BLOCK_PHASE_CYCLE)

	var any_standing := false
	for p: Player in level.players:
		if is_standing(p) and p.grounded:
			any_standing = true
			break
	riding = any_standing

	if riding:
		phase_step = 0
		if not _hits_floor(level):
			depth += C.FLOATING_BLOCK_SINK_STEP
			base_y += C.FLOATING_BLOCK_SINK_STEP
	else:
		phase_step = C.FLOATING_BLOCK_PHASE_STEP
		if depth > 0:
			depth -= C.FLOATING_BLOCK_RISE_STEP
			base_y -= C.FLOATING_BLOCK_RISE_STEP

	phase_deg = (phase_deg + phase_step) % C.FLOATING_BLOCK_PHASE_CYCLE
	y = base_y + int(cos(deg_to_rad(float(phase_deg))) * float(C.FLOATING_BLOCK_BOB_AMP))

	var d1 := width_pixels + C.PLATFORM_SOLID_EXTRA_W
	var d2 := C.FLOATING_BLOCK_Y_RADIUS
	var d3 := C.FLOATING_BLOCK_Y_RADIUS + C.PLATFORM_SOLID_EXTRA_D3
	for p: Player in level.players:
		SolidObject.solid_always(self, p, d1, d2, d3)


func _hits_floor(level: Node) -> bool:
	var map: LevelCollisionMap = level.collision_map
	if map == null:
		return false
	return TileSensor.object_floor_dist(map, LevelCollisionMap.Layer.A, x, y, C.FLOATING_BLOCK_Y_RADIUS) <= 0
