extends RefCounted
## A366: cargando el spindash sobre la plataforma de piedra y pasto, la imagen
## sigue siendo la de la carga mientras la plataforma cae y al llegar al suelo.

const C := preload("res://engine/physics_constants.gd")
const ACT := "res://levels/final_fall/act_1/final_fall_1.tscn"
const TICKS := 200


func test_la_carga_se_ve_mientras_cae() -> Variant:
	for moves: CharacterMoves in [SonicMoves.new(), TailsMoves.new(), KnucklesMoves.new()]:
		var act: Node = load(ACT).instantiate()
		act.setup(Vector2i(384, 240), true, ReplayInput.new())
		var level: Level = act.level
		var p: Player = act.player
		var src := ReplayInput.new()
		p.input_source = src
		p.character = moves
		var block: CrumblingBlock = level.platforms.filter(func(o: LevelObject) -> bool: return o is CrumblingBlock)[0]
		PlayerHealth.respawn(p, block.x, block.y - C.CRUMBLING_BLOCK_Y_RADIUS - p.height_radius - 8)
		level.camera.reset_to_target()
		var in_air := 0
		var err := ""
		for t in TICKS:
			var down := p.on_object or p.spindash
			src.frames = [InputState.make(false, false, false, down, p.ducking)] as Array[InputState]
			src.cursor = 0
			level.tick()
			if p.spindash and not p.grounded:
				in_air += 1
				if PlayerTail.angle_for(p, false) != 0 or PlayerTail.direction_for(p) != PlayerAnimator.DIR_RIGHT:
					err = "tick %d: las colas giran como en bola" % t
					break
			if p.spindash and PlayerAnimator.anim_for(p) != PlayerAnimator.ANIM_SPINDASH:
				err = "personaje %d, tick %d: se ve la anim %d cargando" % [p.character_id, t, PlayerAnimator.anim_for(p)]
				break
		act.free()
		if err != "":
			return err
		if in_air == 0:
			return "la plataforma no cayó con el spindash cargando"
	return true
