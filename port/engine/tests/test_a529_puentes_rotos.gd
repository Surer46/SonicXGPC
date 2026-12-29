extends RefCounted
## A529: puentes rotos conservan estado al descargarse, en ambos actos.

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


func _make_bridge(px: int, py: int) -> ZoneObject:
	var inert := [{"id": 1, "object": "collapsebridge", "kind": "platform", "x": px, "y": py}]
	return BRIDGE.claim(inert, {})[0]


func _bridge_survives_unload(act: int, broken_by_icicle: bool) -> Variant:
	var level := _load_act(act)
	var p := level.add_player(ReplayInput.new(), 160, 185)
	var br := _make_bridge(100, 200)
	level.zone_objects.append(br)
	if broken_by_icicle:
		var ic: ZoneObject = ICICLE.new()
		ic.x = br.rect().position.x + C.PP_BRIDGE_HALF_W
		ic.y = br.rect().position.y
		ic.falling = true
		ic.y_sub = ic.y << C.SUBPIXEL_SHIFT
		ic.vy_sub = C.PP_ICICLE_GRAVITY_AIR
		level.zone_objects.append(ic)
		ic.step(level)
	else:
		br.collapse(level)
	if not br.collapsed:
		level.free()
		return "act %d: bridge did not collapse" % act
	br.mark_obj_gone(br.spawn_x + C.OBJ_GONE_RANGE + 100)
	if br.loaded or br.debris.is_empty():
		level.free()
		return "act %d: unload state loaded=%s debris=%d" % [act, br.loaded, br.debris.size()]
	for _i in 240:
		br.step(level)
	br.mark_obj_gone(br.spawn_x)
	p.set_pixel_position(br.x, br.y - C.PP_BRIDGE_HALF_H - p.height_radius)
	p.grounded = false
	br.step(level)
	var ok: bool = (br.loaded and br.collapsed and not br.active and br.debris.is_empty()
		and br.visible_parts()[0]["shown"] == false and not p.grounded)
	var msg := "act %d: loaded=%s collapsed=%s active=%s debris=%d grounded=%s" % [
		act, br.loaded, br.collapsed, br.active, br.debris.size(), p.grounded]
	br.reset_spawn()
	p.set_pixel_position(br.x, br.y - C.PP_BRIDGE_HALF_H - p.height_radius)
	p.grounded = false
	br.step(level)
	ok = ok and br.active and not br.collapsed and p.grounded and p.standing_on == br
	level.free()
	return true if ok else msg


func test_collapse_keeps_state_after_unload_both_acts() -> Variant:
	for act in [1, 2]:
		var result: Variant = _bridge_survives_unload(act, false)
		if typeof(result) != TYPE_BOOL or result != true:
			return result
	return true


func test_icicle_break_keeps_state_after_unload_both_acts() -> Variant:
	for act in [1, 2]:
		var result: Variant = _bridge_survives_unload(act, true)
		if typeof(result) != TYPE_BOOL or result != true:
			return result
	return true


func test_intact_bridge_loads_and_unloads_normally() -> Variant:
	var br := _make_bridge(100, 200)
	br.mark_obj_gone(br.spawn_x + C.OBJ_GONE_RANGE + 100)
	if br.loaded or br.collapsed:
		return "intact bridge did not unload"
	br.mark_obj_gone(br.spawn_x)
	return true if br.loaded and br.active and not br.collapsed else "intact bridge did not reload"
