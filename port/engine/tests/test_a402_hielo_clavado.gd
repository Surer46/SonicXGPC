extends RefCounted
## A402: Peak Panic — carámbano clavado que hace daño, trozos del puente y nube transparente.

const C = preload("res://engine/physics_constants.gd")
const PEAK_PANIC := preload("res://levels/peak_panic/common/peak_panic_rules.gd")
const BG := preload("res://levels/peak_panic/common/peak_panic_background.gd")
const ICICLE := preload("res://levels/peak_panic/common/objects/icicle.gd")
const BRIDGE := preload("res://levels/peak_panic/common/objects/collapsing_bridge.gd")
const CLOUD := preload("res://levels/peak_panic/act_2/objects/fluffy_cloud.gd")
const VIEW := preload("res://engine/presentation/level/level_objects_view.gd")
const WATER := "res://assets/water/water.json"


func _load_act(act: int) -> Level:
	var level := Level.new()
	var rules := PEAK_PANIC.new(act)
	level.zone = rules
	var frame := BG.FRAME_ACT_1 if act == 1 else BG.FRAME_ACT_2
	level.load_level(rules.collision_path(), WATER, frame, rules.start_position, rules.layout_path())
	return level


func _first_script(level: Level, script: Script) -> ZoneObject:
	for o: ZoneObject in level.zone_objects:
		if o.get_script() == script:
			return o
	return null


func _make_solid_floor_level(floor_tile_y: int) -> Level:
	var level := Level.new()
	var rules := PEAK_PANIC.new(1)
	level.zone = rules
	var map := LevelCollisionMap.create(40, 40)
	var tile_idx := map.add_tile(TileCollision.make_full())
	map.fill_rect(0, floor_tile_y, 40, 1, tile_idx)
	level.load_map(map, WaterLevel.create(10000), BG.FRAME_ACT_1, Vector2i(100, 100))
	level.has_layout = true
	return level


func _make_icicle(px: int, py: int, id := 1) -> ZoneObject:
	var inert := [{"id": id, "object": "Spike", "kind": "hazard", "x": px, "y": py}]
	return ICICLE.claim(inert, {})[0]


func test_icicle_sticks_and_stays_visible() -> Variant:
	var level := _load_act(1)
	var ic := _first_script(level, ICICLE)
	var spawn := Vector2i(ic.spawn_x, ic.spawn_y)
	# Quitamos puentes para que el carámbano llegue directo al suelo de prueba.
	for o: ZoneObject in level.zone_objects:
		if o.get_script() == BRIDGE:
			o.active = false
	var map := level.collision_map
	var tile_idx := map.add_tile(TileCollision.make_full())
	var tx := (ic.x + C.PP_ICICLE_HALF_W) / 16
	var ty := (ic.y + C.PP_ICICLE_HEIGHT + 8) / 16
	map.set_cell(LevelCollisionMap.Layer.A, tx, ty, tile_idx)

	var sounds: Array[String] = []
	level.sound_requested.connect(func(s: String) -> void: sounds.append(s))
	var view: LevelObjectsView = VIEW.new()
	view.culling = false
	view.setup(level)

	ic.falling = true
	ic.y_sub = ic.y << C.SUBPIXEL_SHIFT
	ic.vy_sub = 0
	for _i in 60:
		ic.step(level)
		if ic.stuck:
			break
	view.tick()
	var sp := view.sprite_of(ic.get_instance_id())
	var stuck_ok: bool = (ic.stuck and not ic.falling and ic.active and ic.vy_sub == 0
		and sounds.has(C.PP_ICICLE_IMPACT_SOUND) and sp != null and sp.visible)
	var msg := "stuck=%s fall=%s act=%s vy=%d sounds=%s sp_vis=%s" % [
		ic.stuck, ic.falling, ic.active, ic.vy_sub, sounds, sp != null and sp.visible]
	ic.reset_spawn()
	var reset_ok: bool = (not ic.stuck and not ic.falling and ic.active
		and ic.x == spawn.x and ic.y == spawn.y and ic.vy_sub == 0)
	if not reset_ok:
		msg += " reset=(stuck=%s fall=%s y=%d/%d)" % [ic.stuck, ic.falling, ic.y, spawn.y]
	view.free()
	level.free()
	return true if (stuck_ok and reset_ok) else msg


func test_stuck_icicle_hurts_grounded_player_underneath() -> Variant:
	var level := _make_solid_floor_level(20)
	var p := level.add_player(ReplayInput.new(), 116, 200)
	p.rings = 5
	p.grounded = true
	var ic := _make_icicle(100, 140)
	ic.stuck = true
	level.zone_objects = [ic]
	# Parte baja del carámbano (y=204) toca la mitad alta de la caja del jugador (180..200).
	ic.step(level)
	var hurt_ok: bool = p.hurt and p.rings == 0
	var msg := "debio herir al jugador en el suelo: hurt=%s rings=%d" % [p.hurt, p.rings]
	level.free()
	return true if hurt_ok else msg


func test_stuck_icicle_ignores_airborne_or_invulnerable() -> Variant:
	var level := _make_solid_floor_level(20)
	var ic := _make_icicle(100, 140)
	ic.stuck = true
	level.zone_objects = [ic]

	var p := level.add_player(ReplayInput.new(), 116, 200)
	p.rings = 5
	# En el aire: no hiere.
	p.grounded = false
	ic.step(level)
	if p.hurt or p.rings != 5:
		var msg := "no debe herir en el aire: hurt=%s rings=%d" % [p.hurt, p.rings]
		level.free()
		return msg

	# Invulnerable temporal: no hiere.
	p.grounded = true
	p.invulnerable_time = 30
	ic.step(level)
	if p.hurt or p.rings != 5:
		var msg := "no debe herir con invulnerable_time: hurt=%s rings=%d" % [p.hurt, p.rings]
		level.free()
		return msg

	# Estrella de invencibilidad: no hiere.
	p.invulnerable_time = 0
	p.invincible = true
	ic.step(level)
	if p.hurt or p.rings != 5:
		var msg := "no debe herir con invincible: hurt=%s rings=%d" % [p.hurt, p.rings]
		level.free()
		return msg

	level.free()
	return true


func test_bridge_debris_drawn_and_removed() -> Variant:
	var level := _load_act(1)
	var br := _first_script(level, BRIDGE)
	var view: LevelObjectsView = VIEW.new()
	view.culling = false
	view.setup(level)
	br.collapse(level)
	view.tick()
	var base_key := br.get_instance_id()
	var shown := 0
	for i in 8:
		var sp := view.sprite_of("%d_d%d" % [base_key, i])
		if sp != null and sp.visible:
			shown += 1
	if shown != 8 or br.debris.size() != 8:
		var msg := "al romper: shown=%d debris=%d (esp 8)" % [shown, br.debris.size()]
		view.free()
		level.free()
		return msg

	for _t in 360:
		br.step(level)
		if br.debris.is_empty():
			break
	view.tick()
	var remaining_sprites := 0
	for i in 8:
		if view.sprite_of("%d_d%d" % [base_key, i]) != null:
			remaining_sprites += 1
	var msg2 := "tras caer: debris=%d sprites=%d (esp 0)" % [br.debris.size(), remaining_sprites]
	var ok: bool = br.debris.is_empty() and remaining_sprites == 0
	view.free()
	level.free()
	return true if ok else msg2


func test_spent_fluffy_cloud_transparent() -> Variant:
	var level := _load_act(2)
	var cl := _first_script(level, CLOUD)
	var view: LevelObjectsView = VIEW.new()
	view.culling = false
	view.setup(level)

	cl.wear = 0
	view.tick()
	var sp := view.sprite_of(cl.get_instance_id())
	var a0 := sp.modulate.a if sp != null else -1.0

	cl.wear = C.FLUFFY_CLOUD_WEAR_MAX / 2
	view.tick()
	var a_half := sp.modulate.a if sp != null else -1.0

	cl.wear = C.FLUFFY_CLOUD_WEAR_MAX
	view.tick()
	var a_spent := sp.modulate.a if sp != null else -1.0
	var vis_spent := sp.visible if sp != null else true

	var ok: bool = (is_equal_approx(a0, 1.0) and is_equal_approx(a_half, 0.5)
		and is_equal_approx(a_spent, 0.0) and not vis_spent)
	var msg := "alpha=(%s, %s, %s) vis_spent=%s" % [a0, a_half, a_spent, vis_spent]
	view.free()
	level.free()
	return true if ok else msg
