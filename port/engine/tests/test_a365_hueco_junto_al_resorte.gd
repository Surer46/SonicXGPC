extends RefCounted
## A365: quien cae pegado a una pared junto a un resorte rebota en él; antes
## quedaba metido en la pared, sin poder andar ni saltar.

const C := preload("res://engine/physics_constants.gd")
const ACT := "res://levels/final_fall/act_%d/final_fall_%d.tscn"
## El resorte empuja hasta 27 px de su centro y el jugador mide 10 px a cada lado.
const EDGE := C.SPRING_V_D1
const FALL_SPEEDS := [0, 1024, 2560, 4095]
const TICKS := 40


func test_ningun_hueco_atrapa_al_jugador() -> Variant:
	var gaps := 0
	for act_index: int in [1, 2]:
		var act: Node = load(ACT % [act_index, act_index]).instantiate()
		act.setup(Vector2i(384, 240), true, ReplayInput.new())
		var p: Player = act.player
		p.input_source = ReplayInput.new()
		for s: Spring in act.level.springs:
			if s.dir != Spring.Dir.UP:
				continue
			for side: int in [-1, 1]:
				PlayerHealth.respawn(p, s.x + side * EDGE, s.y - 6)
				var room := PlayerTerrain.wall_room(p, side)
				if room >= 0 or room < -EDGE / 2:
					continue
				gaps += 1
				var err := _drop(act.level, p, s, s.x + side * (EDGE + room), side)
				if err != "":
					act.free()
					return "acto %d, resorte %d,%d lado %d: %s" % [act_index, s.x, s.y, side, err]
		act.free()
	return true if gaps >= 4 else "solo se probaron %d huecos" % gaps


func _drop(level: Level, p: Player, s: Spring, at_x: int, side: int) -> String:
	for speed: int in FALL_SPEEDS:
		PlayerHealth.respawn(p, at_x, s.y - 50)
		p.grounded = false
		p.xsp = 0
		p.gsp = 0
		p.ysp = speed
		var bounced := false
		for t in TICKS:
			level.tick()
			bounced = bounced or p.ysp < 0
			if p.grounded and PlayerTerrain.wall_room(p, side) < 0:
				return "queda dentro de la pared al caer a %d" % speed
		if not bounced:
			return "no rebota al caer a %d (queda en %d,%d)" % [speed, p.pixel_x(), p.pixel_y()]
	return ""
