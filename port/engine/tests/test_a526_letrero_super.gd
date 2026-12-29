extends RefCounted
## A526: Super termina al aterrizar el letrero, no al acabar su espera.

const C = preload("res://engine/physics_constants.gd")
const H = preload("res://engine/tests/helpers.gd")
const LEVEL_SCENE := preload("res://engine/simulation/level/level.tscn")

class Pad extends InputSource:
	var state := InputState.new()

	func poll() -> InputState:
		var s := state.duplicate_state()
		state.super_pressed = false
		return s


static func _map() -> LevelCollisionMap:
	var m := LevelCollisionMap.create(400, 100)
	var full := m.add_tile(TileCollision.make_full())
	m.fill_rect(0, 80, 400, 6, full)
	return m


static func _finish(p: Player, error: String) -> Variant:
	p.free()
	return true if error == "" else error


func test_a_letrero_aterrizado() -> Variant:
	for who in [C.CHARACTER_SONIC, C.CHARACTER_TAILS, C.CHARACTER_KNUCKLES]:
		var lv: Level = LEVEL_SCENE.instantiate()
		lv.load_map(_map())
		lv.save_state.emeralds = 7
		var pad := Pad.new()
		var p := lv.add_player(pad, 200, 200, who)
		p.rings = 50
		p.super_allowed = true
		p.grounded = false
		p.jumping = true
		p.rolling = true
		p.set_roll_radii()
		p.ysp = -0x300
		pad.state.super_pressed = true
		p.step()
		if not p.super_form.active:
			lv.free()
			return "personaje %d: no entró en Super" % who
		var end := ActEnd.create(C.FRAME_FINAL_FALL_1)
		lv.act_end = end
		end.signpost = Signpost.create(200, 100)
		end.signpost.airborne = true
		lv._step_player(p)
		if not p.super_form.active:
			lv.free()
			return "personaje %d: revirtió en el aire" % who
		pad.state.super_pressed = false
		end.signpost.airborne = false
		lv._step_player(p)
		if p.super_form.active:
			lv.free()
			return "personaje %d: no revirtió al aterrizar" % who
		lv.free()
	return true


func test_b_no_retransforma_tras_aterrizar() -> Variant:
	var lv: Level = LEVEL_SCENE.instantiate()
	lv.load_map(_map())
	lv.save_state.emeralds = 7
	var pad := Pad.new()
	var p := lv.add_player(pad, 200, 200, C.CHARACTER_SONIC)
	p.rings = 50
	var end := ActEnd.create(C.FRAME_FINAL_FALL_1)
	lv.act_end = end
	end.signpost = Signpost.create(200, 100)
	end.signpost.airborne = false
	lv._step_player(p)
	if p.super_allowed or p.super_form.active:
		lv.free()
		return "aterrizado: Super permitido o activo"
	lv.free()
	return true
