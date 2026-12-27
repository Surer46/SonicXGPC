extends RefCounted
## A387: Peak Panic — carámbano (`Spike`) y puente que se cae (`collapsebridge`).

const C = preload("res://engine/physics_constants.gd")
const PEAK_PANIC := preload("res://levels/peak_panic/common/peak_panic_rules.gd")
const BG := preload("res://levels/peak_panic/common/peak_panic_background.gd")
const ICICLE := preload("res://levels/peak_panic/common/objects/icicle.gd")
const BRIDGE := preload("res://levels/peak_panic/common/objects/collapsing_bridge.gd")
const WATER := "res://assets/water/water.json"


func _load_act(act: int) -> Level:
	var level := Level.new()
	var rules := PEAK_PANIC.new(act)
	level.zone = rules
	var frame := BG.FRAME_ACT_1 if act == 1 else BG.FRAME_ACT_2
	level.load_level(rules.collision_path(), WATER, frame, rules.start_position, rules.layout_path())
	return level


func _count_script(level: Level, script: Script) -> int:
	var n := 0
	for o: ZoneObject in level.zone_objects:
		if o.get_script() == script:
			n += 1
	return n


func _first_script(level: Level, script: Script) -> ZoneObject:
	for o: ZoneObject in level.zone_objects:
		if o.get_script() == script:
			return o
	return null


func _make_icicle(px: int, py: int, id := 1) -> ZoneObject:
	var inert := [{"id": id, "object": "Spike", "kind": "hazard", "x": px, "y": py}]
	var got := ICICLE.claim(inert, {})
	return got[0]


func _make_bridge(px: int, py: int, id := 2) -> ZoneObject:
	var inert := [{"id": id, "object": "collapsebridge", "kind": "platform", "x": px, "y": py}]
	var got := BRIDGE.claim(inert, {})
	return got[0]


func _empty_level(act: int, water_y := 10000) -> Level:
	var level := Level.new()
	var rules := PEAK_PANIC.new(act)
	level.zone = rules
	var map := LevelCollisionMap.create(40, 40)
	var water := WaterLevel.create(water_y)
	level.load_map(map, water, BG.FRAME_ACT_1 if act == 1 else BG.FRAME_ACT_2, Vector2i(100, 100))
	level.has_layout = true
	return level


func test_claim_real_acts() -> Variant:
	for spec in [[1, 10, 15], [2, 15, 18]]:
		var act: int = spec[0]
		var exp_icicles: int = spec[1]
		var exp_bridges: int = spec[2]
		var level := _load_act(act)
		var ic := _count_script(level, ICICLE)
		var br := _count_script(level, BRIDGE)
		var leftover := 0
		for e: Dictionary in level.inert_objects:
			var name := str(e.get("object", ""))
			if name == "Spike" or name == "collapsebridge":
				leftover += 1
		level.free()
		if ic != exp_icicles or br != exp_bridges or leftover != 0:
			return "act %d: icicles=%d (esp %d), bridges=%d (esp %d), leftover=%d" % [
				act, ic, exp_icicles, br, exp_bridges, leftover]
	return true


func test_icicle_trigger_and_gravity_tick_by_tick() -> Variant:
	var level := _empty_level(1, 500)
	var p := level.add_player(ReplayInput.new(), 200, 200)
	var ic := _make_icicle(100, 100)
	level.zone_objects = [ic]
	# Demasiado lejos en X (> 50 px).
	p.set_pixel_position(155, 200)
	ic.step(level)
	if ic.falling:
		level.free()
		return "no debe caer con dx=55"
	# Demasiado lejos en Y (>= 300 px).
	p.set_pixel_position(100, 405)
	ic.step(level)
	if ic.falling:
		level.free()
		return "no debe caer con dy=305"
	# Dentro de rango (±50 px X, < 300 px Y).
	p.set_pixel_position(120, 250)
	ic.step(level)
	if not ic.falling:
		level.free()
		return "debio empezar a caer con dx=20 dy=150"
	# Aire: 3 ticks exactos (orden Fusion: y = y_sub>>8, vy += g, y_sub += vy).
	var exp_y_sub := 100 << C.SUBPIXEL_SHIFT
	var exp_vy := 0
	for t in 3:
		ic.step(level)
		var exp_y := exp_y_sub >> C.SUBPIXEL_SHIFT
		exp_vy += C.PP_ICICLE_GRAVITY_AIR
		exp_y_sub += exp_vy
		if ic.y != exp_y or ic.vy_sub != exp_vy or ic.y_sub != exp_y_sub:
			var msg := "aire tick %d: y=%d vy=%d ys=%d (esp %d %d %d)" % [
				t + 1, ic.y, ic.vy_sub, ic.y_sub, exp_y, exp_vy, exp_y_sub]
			level.free()
			return msg
	# Bajo el agua (y >= 500).
	ic.y = 520
	ic.y_sub = 520 << C.SUBPIXEL_SHIFT
	ic.vy_sub = 0
	ic.step(level)
	if ic.vy_sub != C.PP_ICICLE_GRAVITY_WATER:
		var msg := "agua: vy=%d (esp %d)" % [ic.vy_sub, C.PP_ICICLE_GRAVITY_WATER]
		level.free()
		return msg
	level.free()
	return true


func test_icicle_breaks_bridge_and_bounces() -> Variant:
	for spec in [[1, 500, C.PP_ICICLE_BOUNCE_AIR_YSP], [2, 100, C.PP_ICICLE_BOUNCE_WATER_YSP]]:
		var act: int = spec[0]
		var water_y: int = spec[1]
		var exp_bounce: int = spec[2]
		var level := _empty_level(act, water_y)
		var sounds: Array[String] = []
		level.sound_requested.connect(func(s: String) -> void: sounds.append(s))
		var ic := _make_icicle(120, 200, 1)
		var br := _make_bridge(100, 240, 2)
		ic.falling = true
		ic.vy_sub = C.PP_ICICLE_GRAVITY_AIR
		level.zone_objects = [ic, br]
		ic.step(level)
		var ok: bool = (not br.active and br.collapsed and br.debris.size() == 8
			and ic.vy_sub == exp_bounce and sounds.has(C.PP_ICICLE_BREAK_SOUND))
		var debris_offsets: Array[int] = []
		for d: Dictionary in br.debris:
			debris_offsets.append(int(d["x"]) - 100)
		var msg := "act %d: active=%s collapsed=%s debris=%s vy=%d sounds=%s" % [
			act, br.active, br.collapsed, debris_offsets, ic.vy_sub, sounds]
		level.free()
		if not ok or debris_offsets != C.PP_BRIDGE_DEBRIS_OFFSETS:
			return msg
	return true


func test_bridge_holds_player_without_breaking() -> Variant:
	var level := _empty_level(1)
	var p := level.add_player(ReplayInput.new(), 160, 185)
	var br := _make_bridge(100, 200, 2)
	level.zone_objects = [br]
	p.ysp = 0x100
	p.grounded = false
	br.step(level)
	if not p.grounded or not p.on_object or p.standing_on != br:
		var msg := "no aterrizo: grounded=%s on_object=%s" % [p.grounded, p.on_object]
		level.free()
		return msg
	for _i in 30:
		br.step(level)
	if not br.active or br.collapsed:
		level.free()
		return "el puente no debe romperse al pisarlo"
	br.collapse(level)
	if br.active or p.on_object or p.standing_on != null or p.grounded:
		level.free()
		return "al derrumbarse debe soltar al jugador"
	level.free()
	return true


func test_act2_boss_thresholds() -> Variant:
	var level := _load_act(2)
	var c21 := BRIDGE.collapse_above(level, C.PP_BRIDGE_BOSS_FLAG21_Y)
	var c22 := BRIDGE.collapse_above(level, C.PP_BRIDGE_BOSS_FLAG22_Y)
	var c23 := BRIDGE.collapse_all(level)
	level.free()
	if c21 != 6 or c22 != 5 or c23 != 7:
		return "derrumbes jefe A2: flag21=%d flag22=%d flag23=%d (esp 6, 5, 7)" % [c21, c22, c23]
	return true


func test_respawn_resets_icicle_and_bridge() -> Variant:
	var level := _load_act(1)
	var p := level.add_start_player(ReplayInput.new())
	var ic := _first_script(level, ICICLE)
	var br := _first_script(level, BRIDGE)
	var ic_spawn := Vector2i(ic.spawn_x, ic.spawn_y)
	var br_tl: Vector2i = br.top_left()
	ic.falling = true
	ic.y += 40
	ic.vy_sub = 512
	ic.active = false
	br.collapse(level)
	level._respawn(p)
	var ok: bool = (ic.active and not ic.falling and ic.y == ic_spawn.y and ic.vy_sub == 0
		and br.active and not br.collapsed and br.debris.is_empty() and br.top_left() == br_tl)
	var msg := "ic=(act=%s fall=%s y=%d/%d vy=%d) br=(act=%s col=%s deb=%d)" % [
		ic.active, ic.falling, ic.y, ic_spawn.y, ic.vy_sub,
		br.active, br.collapsed, br.debris.size()]
	level.free()
	return true if ok else msg
