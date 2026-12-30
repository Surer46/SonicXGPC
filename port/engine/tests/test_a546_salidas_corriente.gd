extends RefCounted
## A546: comprueba en los niveles completos de Wood Works las tres salidas de
## corrientes afectadas por la velocidad de 8 px/tick (S1, S2 y S3) con Sonic,
## Tails y Knuckles bajo cuatro entradas: nada, a favor, en contra y salto en
## los últimos 10 ticks.

const ACT := "res://levels/wood_works/act_%d/wood_works_%d.tscn"
const SLIDE := preload("res://levels/wood_works/common/objects/water_slide.gd")
const CHARACTER_IDS := {
	"sonic": PhysicsConstants.CHARACTER_SONIC,
	"tails": PhysicsConstants.CHARACTER_TAILS,
	"knuckles": PhysicsConstants.CHARACTER_KNUCKLES,
}
const CHARACTERS: Array[String] = ["sonic", "tails", "knuckles"]
const INPUTS: Array[String] = ["nada", "favor", "contra", "salto"]

const MIN_REACTION_TICKS := 30
const MAX_REENTRIES := 1
const MAX_SIM_TICKS := 360

const EXITS := {
	"S1": {"act": 1, "start": Vector2i(10791, 1028), "side": 1, "slide_ticks": 53},
	"S2": {"act": 1, "start": Vector2i(8423, 792), "side": 1, "slide_ticks": 31},
	"S3": {"act": 2, "start": Vector2i(9362, 1674), "side": 1, "slide_ticks": 56},
}


class Pad:
	extends InputSource
	var state := InputState.new()

	func poll() -> InputState:
		var out := state.duplicate_state()
		state.jump_pressed = false
		return out


static func _open(act: int, pad: InputSource) -> Node2D:
	var scene: Node2D = (load(ACT % [act, act]) as PackedScene).instantiate()
	var ok: bool = scene.setup(Vector2i(427, 240), false, pad)
	if ok:
		return scene
	_close(scene)
	return null


static func _close(scene: Node2D) -> void:
	scene.free()
	AudioCatalog.set_zone("")


static func _slides(level: Level) -> Array:
	return level.zone_objects.filter(func(o: LevelObject) -> bool: return o.get_script() == SLIDE)


static func _drop(level: Level, p: Player, cid: String, start: Vector2i, side: int, pad: Pad) -> void:
	p.character = CharacterFactory.create(CHARACTER_IDS[cid])
	p.input_source = pad
	p.set_pixel_position(start.x + 20 if side > 0 else start.x - 20, start.y + 10)
	p.rolling = false
	p.jumping = false
	p.spring_launched = false
	p.set_stand_radii()
	p.grounded = false
	p.on_object = false
	p.standing_on = null
	for o: LevelObject in level.platforms + level.zone_objects:
		o.set_standing(p, false)
	p.xsp = 0
	p.ysp = 0
	p.gsp = 0
	p.move_lock = 0
	p.rings = 10
	p.invincible = false
	p.hurt = false
	p.dead = false
	p.drowning = false
	p.sliding = false
	pad.state = InputState.new()
	level.camera.reset_to_target()


static func _run_case(level: Level, p: Player, slide: LevelObject, pad: Pad,
		cid: String, spec: Dictionary, inp: String) -> String:
	var side: int = spec["side"]
	var jump_at: int = maxi(1, int(spec["slide_ticks"]) - 5)
	_drop(level, p, cid, spec["start"], side, pad)
	var entered := false
	var prev_sliding := false
	var slide_ticks := 0
	var left_tick := -1
	var reentries := 0
	var jumped := false
	var rings_prev := p.rings
	var landed := false
	var sprang := false

	for i in MAX_SIM_TICKS:
		if inp == "favor":
			pad.state.right = side > 0
			pad.state.left = side < 0
		elif inp == "contra":
			pad.state.left = side > 0
			pad.state.right = side < 0
		elif inp == "salto" and entered and not jumped and slide_ticks >= jump_at:
			pad.state.jump_pressed = true
			pad.state.jump_held = true
			jumped = true
		level.tick()
		var s_now: bool = slide.is_sliding(p)
		if s_now and not prev_sliding:
			if not entered:
				entered = true
			else:
				reentries += 1
		if prev_sliding and not s_now and left_tick < 0:
			left_tick = i
		if s_now:
			slide_ticks += 1
		prev_sliding = s_now

		if left_tick >= 0:
			var since_exit := i - left_tick
			if p.spring_launched:
				sprang = true
			if (p.hurt or p.dead or p.rings < rings_prev) and since_exit < MIN_REACTION_TICKS:
				return "daño a +%d ticks (<%d) en (%d,%d)" % [
					since_exit, MIN_REACTION_TICKS, p.pixel_x(), p.pixel_y()
				]
			rings_prev = p.rings
			if reentries > MAX_REENTRIES:
				return "bucle de corrientes (reentradas=%d) en (%d,%d)" % [
					reentries, p.pixel_x(), p.pixel_y()
				]
			if p.grounded and not s_now and since_exit > 0:
				landed = true
			if since_exit >= 180:
				break

	if not entered or left_tick < 0:
		return "no entra o no sale de la corriente (entered=%s, left=%d)" % [entered, left_tick]
	if not landed and not sprang:
		return "no aterriza ni toca muelle tras salir (end=%d,%d)" % [p.pixel_x(), p.pixel_y()]
	return ""


func _check_act(act: int, names: Array[String]) -> Variant:
	var pad := Pad.new()
	var scene := _open(act, pad)
	if scene == null:
		return "el acto %d no carga" % act
	var level: Level = scene.level
	var p: Player = scene.player
	var slide: LevelObject = _slides(level)[0]
	var errors: Array[String] = []
	for exit_name: String in names:
		var spec: Dictionary = EXITS[exit_name]
		for cid: String in CHARACTERS:
			for inp: String in INPUTS:
				var err := _run_case(level, p, slide, pad, cid, spec, inp)
				if err != "":
					errors.append("%s %s %s: %s" % [exit_name, cid, inp, err])
	_close(scene)
	return true if errors.is_empty() else "; ".join(errors)


func test_salidas_acto_1() -> Variant:
	return _check_act(1, ["S1", "S2"])


func test_salida_acto_2() -> Variant:
	return _check_act(2, ["S3"])
