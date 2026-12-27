extends RefCounted
## A190: el bloque central de la rueda de agarres es el dorado en el exterior y
## el de las ruinas en el interior, en las escenas reales de los dos actos.

const SCENE_1 := preload("res://levels/final_fall/act_1/final_fall_1.tscn")
const SCENE_2 := preload("res://levels/final_fall/act_2/final_fall_2.tscn")
const RULES := preload("res://levels/final_fall/common/final_fall_rules.gd")
const SCREEN := Vector2i(400, 240)
const BLOCK := 1022
const OUTSIDE_ANIM := 0
const INSIDE_ANIM := 1


func test_acto1_bloque_segun_el_fondo() -> Variant:
	return _check(SCENE_1, [
		[RULES.BG_STATE_FF1_OUTSIDE, OUTSIDE_ANIM],
		[RULES.BG_STATE_FF1_INSIDE, INSIDE_ANIM],
		[RULES.BG_STATE_FF1_OUTSIDE, OUTSIDE_ANIM],
	])


func test_acto2_bloque_segun_el_fondo() -> Variant:
	return _check(SCENE_2, [
		[RULES.BG_STATE_FF2_OUTSIDE_2, OUTSIDE_ANIM],
		[RULES.BG_STATE_FF2_OUTSIDE, OUTSIDE_ANIM],
		[RULES.BG_STATE_FF2_INSIDE, INSIDE_ANIM],
		[RULES.BG_STATE_FF2_OUTSIDE, OUTSIDE_ANIM],
	])


func test_sin_regla_de_zona_usa_el_dorado() -> Variant:
	var level := Level.new()
	level.triggers.background_state = RULES.BG_STATE_FF2_INSIDE
	var got := level.wheel_block_anim()
	level.free()
	return true if got == OUTSIDE_ANIM else "sin regla: animación %d" % got


## Recorre [estado de fondo, animación] con la rueda a la vista.
func _check(scene: PackedScene, cases: Array) -> Variant:
	var sc: Node2D = scene.instantiate()
	sc.setup(SCREEN, false, ReplayInput.new())
	var level: Level = sc.level
	if level.wheels.is_empty():
		sc.free()
		return "el acto no tiene ruedas"
	var center: Vector2i = level.wheels[0].center
	sc.player.set_pixel_position(center.x + 100, center.y)
	level.camera.reset_to_target()
	var view := LevelObjectsView.new()
	view.culling = false
	view.setup(level)
	var textures: Array = []
	for anim: int in [OUTSIDE_ANIM, INSIDE_ANIM]:
		textures.append(PlayerAnimationData.for_object(BLOCK).get_direction(anim, 0).textures[0])
	var bad: Array = []
	if textures[OUTSIDE_ANIM] == textures[INSIDE_ANIM]:
		bad.append("las animaciones 0 y 1 no se distinguen")
	for c: Array in cases:
		level.triggers.background_state = c[0]
		view.tick()
		var seen := 0
		for fx in view.effects.of_handle(BLOCK):
			if fx.sprite.position != Vector2(center):
				continue
			seen += 1
			if not fx.sprite.visible or fx.sprite.texture != textures[c[1]]:
				bad.append("fondo %d: imagen distinta de la animación %d" % [c[0], c[1]])
		if seen != 1:
			bad.append("fondo %d: %d bloques en la rueda" % [c[0], seen])
	view.free()
	sc.free()
	return true if bad.is_empty() else str(bad)
