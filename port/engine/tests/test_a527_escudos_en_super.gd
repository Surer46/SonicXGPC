extends RefCounted
## A527: los escudos conservan sus efectos pasivos en Super, no sus habilidades.

const H := preload("res://engine/tests/helpers.gd")
const C := preload("res://engine/physics_constants.gd")
const LEVEL_SCENE := preload("res://engine/simulation/level/level.tscn")
const PEAK_PANIC := preload("res://levels/peak_panic/common/peak_panic_rules.gd")
const ICER := preload("res://levels/peak_panic/common/objects/icer.gd")
const BG := preload("res://levels/peak_panic/common/peak_panic_background.gd")
const WATER := "res://assets/water/water.json"


class Pad extends InputSource:
	var state := InputState.new()

	func poll() -> InputState:
		var result := state.duplicate_state()
		state.jump_pressed = false
		state.super_pressed = false
		return result


static func _level(rings: Array = []) -> Level:
	var level: Level = LEVEL_SCENE.instantiate()
	level.screen_size_override = Vector2i(320, 224)
	level.load_map(H.flat_floor_map())
	level.set_objects(rings, [], [])
	return level


static func _super_player(level: Level, shield: int) -> Player:
	var pad := Pad.new()
	var p := level.add_player(pad, 100, 140)
	p.grounded = true
	p.ground_angle = 0
	p.shield = shield
	p.rings = 50
	p.super_allowed = true
	p.super_form.active = true
	return p


func test_electrico_atrae_recoge_y_no_da_salto() -> Variant:
	var ring := Ring.create(1, "Ring", 160, 140)
	var level := _level([ring])
	var p := _super_player(level, PlayerHealth.SHIELD_LIGHTNING)
	level.tick()
	var attracted := level.attracted_rings.size() == 1 and not ring.active
	var pad := p.input_source as Pad
	pad.state.jump_pressed = true
	level.tick()
	var move := p.shield_move
	for i in 30:
		level.tick()
	var got := [attracted, p.rings, move, p.shield]
	level.free()
	return true if got == [true, 51, PlayerShieldMoves.Move.NONE, PlayerHealth.SHIELD_LIGHTNING] \
		else "eléctrico Super: %s" % str(got)


func test_fuego_no_impulsa_ni_congela_y_burbuja_no_activa_habilidad() -> Variant:
	for shield: int in [PlayerHealth.SHIELD_FIRE, PlayerHealth.SHIELD_AQUA]:
		var level := _level()
		var p := _super_player(level, shield)
		var pad := p.input_source as Pad
		pad.state.jump_pressed = true
		level.tick()
		var move := p.shield_move
		var rings := p.rings
		if move != PlayerShieldMoves.Move.NONE or rings != 50:
			level.free()
			return "escudo %d activó habilidad en Super" % shield
		if shield == PlayerHealth.SHIELD_FIRE and p.xsp != 0:
			level.free()
			return "fuego dio impulso en Super"
		level.free()
	return _test_icer_super()


func _test_icer_super() -> Variant:
	var rules := PEAK_PANIC.new(1)
	var level := Level.new()
	level.zone = rules
	level.load_level(rules.collision_path(), WATER, BG.FRAME_ACT_1, rules.start_position, rules.layout_path())
	var p := level.add_start_player(ReplayInput.new())
	var emitter: ICER.Emitter = null
	var block: ICER.Block = null
	for obj: ZoneObject in level.zone_objects:
		if obj is ICER.Emitter and not obj.blows_up:
			emitter = obj
		elif obj is ICER.Block:
			block = obj
	if emitter == null or block == null:
		level.free()
		return "Peak Panic sin respiradero o bloque"
	p.shield = PlayerHealth.SHIELD_FIRE
	p.super_form.active = true
	p.rings = 50
	p.set_pixel_position(emitter.x, emitter.y)
	var puff := ICER.Puff.new()
	puff.x_sub = p.pixel_x() << C.SUBPIXEL_SHIFT
	puff.y_sub = p.pixel_y() << C.SUBPIXEL_SHIFT
	emitter.slots[0] = puff
	block.step(level)
	var got := [p.frozen, p.shield, p.super_form.active]
	level.free()
	return true if got == [false, PlayerHealth.SHIELD_FIRE, true] else "fuego contra hielo Super: %s" % str(got)


func test_normal_se_conserva_al_volver_de_super() -> Variant:
	var level := _level()
	var p := _super_player(level, PlayerHealth.SHIELD_NORMAL)
	p.super_form.revert()
	var got := [p.super_form.active, p.shield]
	level.free()
	return true if got == [false, PlayerHealth.SHIELD_NORMAL] else "escudo normal: %s" % str(got)


func test_anillo_atraido_sigue_entre_transformaciones() -> Variant:
	var level := _level([Ring.create(1, "Ring", 150, 140)])
	var p := _super_player(level, PlayerHealth.SHIELD_LIGHTNING)
	p.super_form.active = false
	level.tick()
	var a: AttractedRing = level.attracted_rings[0]
	var before := a.x_sub
	p.super_form.active = true
	level.tick()
	var during := level.attracted_rings.size() == 1 and a.x_sub < before
	before = a.x_sub
	p.super_form.active = false
	level.tick()
	var after := level.attracted_rings.size() == 1 and a.x_sub < before
	level.free()
	return true if during and after else "anillo en transformaciones: %s, %s" % [during, after]
