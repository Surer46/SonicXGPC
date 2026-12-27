extends RefCounted
## A388: Peak Panic Acto 1, bloque flotante (`floatingblock`, eventos #53–#61).

const C = preload("res://engine/physics_constants.gd")
const PEAK_PANIC := preload("res://levels/peak_panic/common/peak_panic_rules.gd")
const BG := preload("res://levels/peak_panic/common/peak_panic_background.gd")
const FLOATING_BLOCK := preload("res://levels/peak_panic/act_1/objects/floating_block.gd")
const WATER := "res://assets/water/water.json"


func _load_act1() -> Level:
	var level := Level.new()
	var rules := PEAK_PANIC.new(1)
	level.zone = rules
	level.load_level(rules.collision_path(), WATER, BG.FRAME_ACT_1, rules.start_position, rules.layout_path())
	return level


func _blocks(level: Level) -> Array:
	var out: Array = []
	for o: ZoneObject in level.zone_objects:
		if o.object_name == C.FLOATING_BLOCK_OBJECT_NAME:
			out.append(o)
	return out


func _set_solid_tile(map: LevelCollisionMap, x: int, y: int) -> void:
	var cell := TileCollision.new()
	cell.heights = PackedInt32Array([16, 16, 16, 16, 16, 16, 16, 16, 16, 16, 16, 16, 16, 16, 16, 16])
	cell.widths = PackedInt32Array([16, 16, 16, 16, 16, 16, 16, 16, 16, 16, 16, 16, 16, 16, 16, 16])
	cell.angle = 0
	cell.solidity = TileCollision.Solidity.FULL
	var idx := map.add_tile(cell)
	map.set_cell(LevelCollisionMap.Layer.A, x / C.TILE_SIZE, y / C.TILE_SIZE, idx)


func test_claim_toma_seis_bloques_y_los_quita_de_inertes() -> Variant:
	var level := _load_act1()
	var blocks := _blocks(level)
	var leftover := 0
	for e: Dictionary in level.inert_objects:
		if str(e["object"]) == C.FLOATING_BLOCK_OBJECT_NAME:
			leftover += 1
	var bad: Array = []
	if blocks.size() != 6:
		bad.append("bloques=%d (esperado 6)" % blocks.size())
	if leftover != 0:
		bad.append("quedan %d en inert_objects" % leftover)
	for b in blocks:
		var parts: Array = b.visible_parts()
		if parts.size() != 1:
			bad.append("id %d: visible_parts=%d" % [b.id, parts.size()])
		elif int(parts[0]["y"]) != b.y - C.FLOATING_BLOCK_HOTSPOT_TO_CENTER_Y:
			bad.append("id %d: hotspot y=%d != %d" % [b.id, int(parts[0]["y"]), b.y - C.FLOATING_BLOCK_HOTSPOT_TO_CENTER_Y])
		if b.width_pixels != C.FLOATING_BLOCK_WIDTH_PIXELS:
			bad.append("id %d: width_pixels=%d" % [b.id, b.width_pixels])
	level.free()
	return true if bad.is_empty() else str(bad)


func test_vaiven_inicial_y_paso_a_paso() -> Variant:
	var level := _load_act1()
	var b = _blocks(level)[0]
	b.loaded = true
	b.step(level)
	var bad: Array = []
	if b.phase_deg < 0 or b.phase_deg >= C.FLOATING_BLOCK_PHASE_CYCLE:
		bad.append("fase inicial fuera de rango: %d" % b.phase_deg)
	var prev_phase: int = b.phase_deg
	for i in 180:
		b.step(level)
		var expected_phase := (prev_phase + C.FLOATING_BLOCK_PHASE_STEP) % C.FLOATING_BLOCK_PHASE_CYCLE
		var expected_y: int = b.base_y + int(cos(deg_to_rad(float(expected_phase))) * float(C.FLOATING_BLOCK_BOB_AMP))
		if b.phase_deg != expected_phase:
			bad.append("tick %d: fase=%d esperado %d" % [i, b.phase_deg, expected_phase])
			break
		if b.y != expected_y:
			bad.append("tick %d: y=%d esperado %d" % [i, b.y, expected_y])
			break
		prev_phase = expected_phase
	level.free()
	return true if bad.is_empty() else str(bad)


func test_jugador_encima_hunde_hasta_terreno_y_recupera() -> Variant:
	var level := _load_act1()
	var b = _blocks(level)[0]
	# Aísla un bloque lejos del terreno del acto para controlar la parada exacta.
	b.spawn_x = 1000
	b.spawn_y = 500
	b.reset_spawn()
	b.loaded = true
	level.collision_map = LevelCollisionMap.create(200, 100)
	# Suelo sólido 10 px por debajo de la base del bloque (base = 500 + 32 = 532).
	_set_solid_tile(level.collision_map, 1000, 544)

	var p := level.add_start_player(ReplayInput.new())
	p.set_pixel_position(b.x, b.y - C.FLOATING_BLOCK_Y_RADIUS - p.height_radius)
	p.xsp = 0
	p.ysp = 0
	p.grounded = false

	# Tick 1: el jugador aterriza sobre el bloque (aún no estaba de pie al iniciar).
	b.step(level)
	var bad: Array = []
	if not b.is_standing(p) or p.standing_on != b:
		bad.append("no aterrizo sobre el bloque")
		level.free()
		return str(bad)

	var frozen_phase: int = b.phase_deg
	var start_base_y: int = b.base_y
	var max_depth := 0
	for i in 30:
		b.step(level)
		if b.phase_deg != frozen_phase:
			bad.append("tick %d: fase avanzo con jugador encima (%d != %d)" % [i, b.phase_deg, frozen_phase])
			break
		if b.phase_step != 0:
			bad.append("tick %d: phase_step=%d esperado 0" % [i, b.phase_step])
			break
		if b.depth > max_depth:
			max_depth = b.depth
	if max_depth <= 0 or max_depth >= 30:
		bad.append("hundimiento inesperado ante suelo cercano: depth=%d" % max_depth)
	if b.base_y != start_base_y + max_depth:
		bad.append("base_y=%d != %d" % [b.base_y, start_base_y + max_depth])
	var expected_py: int = b.y - (C.FLOATING_BLOCK_Y_RADIUS + C.PLATFORM_SOLID_EXTRA_D3) - p.height_radius
	if p.pixel_y() != expected_py:
		bad.append("jugador no acompanho al bloque: py=%d esperado=%d" % [p.pixel_y(), expected_py])

	# El jugador salta / se baja.
	p.grounded = false
	p.on_object = false
	p.standing_on = null
	p.set_pixel_position(b.x + 120, b.y - 60)

	var prev_depth: int = b.depth
	for i in max_depth:
		b.step(level)
		if b.depth != prev_depth - 1:
			bad.append("recuperacion tick %d: depth=%d esperado=%d" % [i, b.depth, prev_depth - 1])
			break
		prev_depth = b.depth
	if b.depth != 0 or b.base_y != start_base_y:
		bad.append("no volvio a base: depth=%d base_y=%d esperado=%d" % [b.depth, b.base_y, start_base_y])
	if b.phase_step != C.FLOATING_BLOCK_PHASE_STEP:
		bad.append("no reanudo vaiven: phase_step=%d" % b.phase_step)
	level.free()
	return true if bad.is_empty() else str(bad)


func test_reinicio_al_reaparecer() -> Variant:
	var level := _load_act1()
	var b = _blocks(level)[0]
	var p := level.add_start_player(ReplayInput.new())
	b.loaded = true
	b.depth = 12
	b.base_y = b.spawn_y + 12
	b.riding = true
	b.phase_step = 0
	b.phase_deg = 90
	b.y = b.base_y
	SolidObject.ride(b, p)

	level._respawn(p)
	var bad: Array = []
	if b.base_y != b.spawn_y:
		bad.append("base_y=%d esperado=%d" % [b.base_y, b.spawn_y])
	if b.depth != 0:
		bad.append("depth=%d" % b.depth)
	if b.riding:
		bad.append("riding sigue true")
	if b.phase_step != C.FLOATING_BLOCK_PHASE_STEP:
		bad.append("phase_step=%d" % b.phase_step)
	if b.is_standing(p) or p.standing_on == b:
		bad.append("jugador sigue sujeto al bloque")
	level.free()
	return true if bad.is_empty() else str(bad)
